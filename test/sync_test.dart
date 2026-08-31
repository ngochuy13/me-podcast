import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:me_podcast/models/episode.dart';
import 'package:me_podcast/services/firebase_auth_rest.dart';
import 'package:me_podcast/services/library/library_models.dart';
import 'package:me_podcast/services/podcast/source_registry.dart';
import 'package:me_podcast/services/prefs.dart';
import 'package:me_podcast/services/sync/firestore_doc.dart';
import 'package:me_podcast/services/sync/sync_code.dart';
import 'package:me_podcast/services/sync/sync_crypto.dart';
import 'package:me_podcast/services/sync/sync_service.dart';

Episode _episode(String id, {String name = 'Tập', int index = 1}) => Episode(
  id: id,
  name: name,
  index: index,
  audioUrl: 'https://example.test/$id.mp3',
  duration: const Duration(minutes: 40),
);

ListenEntry _entry(
  String podcastId,
  Episode episode, {
  String podcastName = 'Kênh',
  Duration position = const Duration(minutes: 5),
  DateTime? at,
  bool finished = false,
}) => ListenEntry(
  keyId: '$podcastId:${episode.id}',
  podcastId: podcastId,
  podcastName: podcastName,
  artworkUrl: null,
  episodeId: episode.id,
  episodeName: episode.name,
  episodeIndex: episode.index,
  position: position,
  duration: const Duration(minutes: 40),
  updatedAt: at ?? DateTime.now(),
  finished: finished,
);

SavedEpisode _saved(String podcastId, Episode episode) => SavedEpisode(
  podcastId: podcastId,
  podcastName: 'Kênh',
  artworkUrl: null,
  episode: episode,
);

/// Firestore + Identity Toolkit giả, đủ đúng khuôn REST để test bắt được lỗi
/// sai định dạng chứ không chỉ sai logic.
class _FakeCloud {
  /// docId -> các trường đã gỡ nhãn kiểu.
  final Map<String, Map<String, dynamic>> docs = {};

  /// Body thô của mọi lần PATCH — dùng để soi xem cái bay lên mạng có bị lộ
  /// chữ nào không.
  final List<String> writtenBodies = [];

  int anonymousSignUps = 0;
  int refreshes = 0;
  int reads = 0;

  /// Bấy nhiêu lần gọi Firestore kế tiếp sẽ trả 401 (giả cảnh token hết hạn).
  int expireNext = 0;

  http.Client get client => MockClient(_handle);

  Future<http.Response> _handle(http.Request req) async {
    final url = req.url.toString();
    if (url.contains('identitytoolkit') && url.contains(':signUp')) {
      anonymousSignUps++;
      return _json({
        'idToken': 'id-$anonymousSignUps',
        'refreshToken': 'refresh-$anonymousSignUps',
        'localId': 'anon-$anonymousSignUps',
      });
    }
    if (url.contains('securetoken')) {
      refreshes++;
      return _json({
        'id_token': 'id-refreshed-$refreshes',
        'refresh_token': 'refresh-kept',
        'user_id': 'anon-1',
      });
    }
    if (url.contains('firestore')) {
      if (req.headers['authorization']?.startsWith('Bearer ') != true) {
        return _json({
          'error': {'message': 'MISSING_TOKEN'},
        }, 403);
      }
      if (expireNext > 0) {
        expireNext--;
        return _json({
          'error': {'message': 'EXPIRED'},
        }, 401);
      }
      final docId = req.url.pathSegments.last;
      if (req.method == 'GET') {
        reads++;
        final doc = docs[docId];
        if (doc == null) {
          return _json({
            'error': {'message': 'NOT_FOUND'},
          }, 404);
        }
        return _json({
          'name': 'projects/test/documents/sync/$docId',
          'fields': {
            'blob': {'stringValue': doc['blob']},
            'updatedAt': {'integerValue': doc['updatedAt'].toString()},
            'device': {'stringValue': doc['device']},
          },
        });
      }
      if (req.method == 'PATCH') {
        writtenBodies.add(req.body);
        final fields =
            (jsonDecode(req.body) as Map)['fields'] as Map<String, dynamic>;
        docs[docId] = {
          'blob': fields['blob']['stringValue'],
          'updatedAt': int.parse(fields['updatedAt']['integerValue'] as String),
          'device': fields['device']['stringValue'],
        };
        return _json({'name': 'projects/test/documents/sync/$docId'});
      }
    }
    return _json({
      'error': {'message': 'UNEXPECTED ${req.method} $url'},
    }, 500);
  }

  int get writes => writtenBodies.length;

  static http.Response _json(Map<String, dynamic> body, [int code = 200]) =>
      http.Response(
        jsonEncode(body),
        code,
        headers: {'content-type': 'application/json'},
      );
}

/// Một "máy" — SharedPreferences là biến toàn cục trong test nên hai máy không
/// sống song song được; [_activate] nạp lại kho của máy đó, [_park] chụp lại.
class _Device {
  _Device(this.label);
  final String label;
  Map<String, Object> _data = {};
  late SharedPreferences sp;
  late Prefs prefs;
}

late _FakeCloud _cloud;

Future<Prefs> _activate(_Device d) async {
  SharedPreferences.setMockInitialValues(d._data);
  d.sp = await SharedPreferences.getInstance();
  d.prefs = await Prefs.load();
  SyncService.instance.configure(
    prefs: d.prefs,
    auth: FirebaseAuthRest(client: _cloud.client, apiKey: 'test-key'),
    firestore: FirestoreDoc(client: _cloud.client, projectId: 'test-project'),
  );
  return d.prefs;
}

void _park(_Device d) {
  d._data = {for (final k in d.sp.getKeys()) k: d.sp.get(k)!};
}

void main() {
  setUp(() {
    _cloud = _FakeCloud();
    SyncService.instance.resetForTest();
  });

  group('SyncCode', () {
    test('sinh mã 20 ký tự toàn nằm trong bảng chữ', () {
      for (var i = 0; i < 50; i++) {
        final code = SyncCode.generate();
        expect(code.normalized, hasLength(SyncCode.length));
        for (final ch in code.normalized.split('')) {
          expect(SyncCode.alphabet, contains(ch));
        }
      }
    });

    test('sinh hai lần không trùng nhau', () {
      final codes = {
        for (var i = 0; i < 200; i++) SyncCode.generate().normalized,
      };
      expect(codes, hasLength(200));
    });

    test('gõ thường, có gạch, lẫn O/I/L đều ra cùng một mã', () {
      final canonical = SyncCode.parse('0123456789ABCDEFGHJK');
      expect(
        SyncCode.parse('0123-4567-89ab-cdef-ghjk'),
        canonical,
        reason: 'gạch nối và chữ thường chỉ để nhìn',
      );
      expect(
        SyncCode.parse('o123 4567 89AB CDEF GHJK').normalized,
        canonical.normalized,
        reason: 'O đọc thành 0 theo Crockford',
      );
      expect(
        SyncCode.parse('0i23456789ABCDEFGHJK').normalized,
        '0123456789ABCDEFGHJK',
        reason: 'I đọc thành 1',
      );
      expect(
        SyncCode.parse('0L23456789ABCDEFGHJK').normalized,
        '0123456789ABCDEFGHJK',
        reason: 'L đọc thành 1',
      );
    });

    test('từ chối mã sai độ dài hoặc có ký tự lạ', () {
      expect(() => SyncCode.parse('ABC'), throwsA(isA<SyncCodeException>()));
      expect(
        () => SyncCode.parse('0123456789ABCDEFGHJKMN'),
        throwsA(isA<SyncCodeException>()),
      );
      // U bị loại khỏi Crockford và không có luật sửa hộ -> phải báo lỗi.
      expect(
        () => SyncCode.parse('U123456789ABCDEFGHJK'),
        throwsA(isA<SyncCodeException>()),
      );
      expect(SyncCode.tryParse('ABC'), isNull);
    });

    test('docId là 32 hex và không lộ khoá', () {
      final code = SyncCode.generate();
      expect(code.docId, hasLength(32));
      expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(code.docId), isTrue);
      expect(code.keyBytes, hasLength(32));
      // Hai lần băm khác vùng -> biết docId vẫn không suy ra được khoá.
      final keyHex = code.keyBytes
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      expect(keyHex, isNot(contains(code.docId)));
      expect(code.docId, isNot(contains(keyHex.substring(0, 32))));
    });

    test('mã khác nhau -> document khác nhau', () {
      final a = SyncCode.parse('0123456789ABCDEFGHJK');
      final b = SyncCode.parse('0123456789ABCDEFGHJM');
      expect(a.docId, isNot(b.docId));
      expect(a.keyBytes, isNot(b.keyBytes));
    });

    test('cùng một mã ở app khác vẫn ra document khác', () {
      // Vùng băm riêng theo app: Mê Podcast dùng chung project Firebase với các
      // app cùng nhà, nhưng không app nào đọc được dữ liệu của app kia. Tính
      // lại đúng công thức với tiền tố của app kia để so.
      final code = SyncCode.parse('0123456789ABCDEFGHJK');
      String docIdWithDomain(String domain) => sha256
          .convert(utf8.encode('$domain|${code.normalized}'))
          .toString()
          .substring(0, 32);

      expect(code.docId, docIdWithDomain('mepodcast.sync.doc.v1'));
      expect(code.docId, isNot(docIdWithDomain('metruyen.sync.doc.v1')));
      expect(code.docId, isNot(docIdWithDomain('mephim.sync.doc.v1')));
    });

    test('pretty chia nhóm 4 cho dễ đọc qua điện thoại', () {
      expect(
        SyncCode.parse('0123456789ABCDEFGHJK').pretty,
        '0123-4567-89AB-CDEF-GHJK',
      );
    });
  });

  group('SyncCrypto', () {
    final key = SyncCode.generate().keyBytes;

    test('mã hoá rồi giải ra đúng chuỗi gốc (kể cả tiếng Việt có dấu)', () {
      const plain = '{"kênh":"Chuyện Đêm Khuya 夜","tập":42}';
      expect(SyncCrypto.open(SyncCrypto.seal(plain, key), key), plain);
    });

    test('mỗi lần mã hoá ra một chuỗi khác — IV mới mỗi lượt', () {
      const plain = 'cùng một nội dung';
      expect(SyncCrypto.seal(plain, key), isNot(SyncCrypto.seal(plain, key)));
    });

    test('sai khoá thì không mở được', () {
      final sealed = SyncCrypto.seal('bí mật', key);
      expect(
        () => SyncCrypto.open(sealed, SyncCode.generate().keyBytes),
        throwsA(isA<SyncCryptoException>()),
      );
    });

    test('sửa một byte trong gói là bị phát hiện, không trả ra rác', () {
      final sealed = SyncCrypto.seal('bí mật', key);
      final bytes = base64.decode(sealed);
      bytes[bytes.length - 1] ^= 0xFF; // đụng vào thẻ xác thực GCM
      expect(
        () => SyncCrypto.open(base64.encode(bytes), key),
        throwsA(isA<SyncCryptoException>()),
      );
    });

    test('gói quá ngắn hoặc không phải base64 -> báo lỗi rõ ràng', () {
      expect(
        () => SyncCrypto.open('###', key),
        throwsA(isA<SyncCryptoException>()),
      );
      expect(
        () => SyncCrypto.open(base64.encode([1, 2, 3]), key),
        throwsA(isA<SyncCryptoException>()),
      );
    });
  });

  group('đồng bộ hai máy', () {
    late SyncCode code;
    late _Device a;
    late _Device b;

    setUp(() {
      code = SyncCode.generate();
      a = _Device('A');
      b = _Device('B');
    });

    test('máy A đẩy lên, máy B trắng kéo về đủ kênh và chỗ nghe dở', () async {
      final prefsA = await _activate(a);
      final ep = _episode('e3', name: 'Đêm Khuya', index: 3);
      await prefsA.setSavedChannels(['p1']);
      await prefsA.setSavedEpisodes([_saved('p1', ep)]);
      await prefsA.setListenHistory([
        _entry('p1', ep, position: const Duration(minutes: 11)),
      ]);
      final pushA = await SyncService.instance.enableWith(code);
      expect(pushA.pushed, isTrue);
      expect(_cloud.docs, hasLength(1));
      expect(_cloud.docs.keys.single, code.docId);
      _park(a);

      final prefsB = await _activate(b);
      expect(prefsB.savedChannelIds, isEmpty);
      final pullB = await SyncService.instance.enableWith(code);

      expect(pullB.pulled.channelsAdded, 1);
      expect(pullB.pulled.savedAdded, 1);
      expect(pullB.pulled.historyUpdated, 1);
      expect(prefsB.savedChannelIds, ['p1']);
      expect(prefsB.savedEpisodes.single.episode.name, 'Đêm Khuya');
      final got = prefsB.listenHistory.single;
      expect(got.episodeId, 'e3');
      expect(got.position, const Duration(minutes: 11));
      // Cài đặt là chuyện riêng từng máy -> không bị máy kia đè.
      expect(pullB.pulled.settingsRestored, isFalse);
    });

    test('máy nghe xa hơn không bị dữ liệu cũ trên mạng kéo lùi', () async {
      final ep = _episode('e1');
      final prefsA = await _activate(a);
      await prefsA.setListenHistory([
        _entry(
          'p1',
          ep,
          position: const Duration(minutes: 2),
          at: DateTime.now().subtract(const Duration(days: 2)),
        ),
      ]);
      await SyncService.instance.enableWith(code);
      _park(a);

      final prefsB = await _activate(b);
      await prefsB.setListenHistory([
        _entry('p1', ep, position: const Duration(minutes: 30)),
      ]);
      final result = await SyncService.instance.enableWith(code);

      expect(result.pulled.historyUpdated, 0, reason: 'trên mạng cũ hơn');
      expect(prefsB.listenHistory.single.position, const Duration(minutes: 30));
      expect(result.pushed, isTrue, reason: 'B phải đẩy phần mới của nó lên');
      _park(b);

      // A quay lại -> nhận đúng phút 30 của B.
      final prefsA2 = await _activate(a);
      await SyncService.instance.syncNow();
      expect(
        prefsA2.listenHistory.single.position,
        const Duration(minutes: 30),
      );
    });

    test('hai máy nghe hai kênh khác nhau -> vòng sau cả hai có đủ', () async {
      final prefsA = await _activate(a);
      await prefsA.setSavedChannels(['p1']);
      await SyncService.instance.enableWith(code);
      _park(a);

      final prefsB = await _activate(b);
      await prefsB.setSavedChannels(['p2']);
      await SyncService.instance.enableWith(code);
      expect(prefsB.savedChannelIds, containsAll(['p1', 'p2']));
      _park(b);

      final prefsA2 = await _activate(a);
      await SyncService.instance.syncNow();
      expect(prefsA2.savedChannelIds, containsAll(['p1', 'p2']));
    });

    test(
      'mốc "đã thấy tới đâu" giữ số cao hơn, không báo lại tập cũ',
      () async {
        final prefsA = await _activate(a);
        await prefsA.setSavedChannels(['p1']);
        await prefsA.setChannelMarks({
          'p1': ChannelMark(seen: 12, total: 20, checkedAt: DateTime.now()),
        });
        await SyncService.instance.enableWith(code);
        _park(a);

        final prefsB = await _activate(b);
        await prefsB.setChannelMarks({
          'p1': ChannelMark(seen: 5, total: 20, checkedAt: DateTime.now()),
        });
        await SyncService.instance.enableWith(code);

        expect(prefsB.channelMarks['p1']!.seen, 12);
        expect(prefsB.channelMarks['p1']!.total, 20);
      },
    );

    test('không có gì mới thì không ghi lên mạng nữa', () async {
      final prefsA = await _activate(a);
      await prefsA.setSavedChannels(['p1']);
      await SyncService.instance.enableWith(code);
      expect(_cloud.writes, 1);

      final second = await SyncService.instance.syncNow();
      expect(second.pushed, isFalse);
      expect(_cloud.writes, 1, reason: 'dấu vân tay chặn lượt ghi thừa');

      // Lưu thêm một kênh -> lại phải đẩy.
      await prefsA.setSavedChannels(['p1', 'p2']);
      final third = await SyncService.instance.syncNow();
      expect(third.pushed, isTrue);
      expect(_cloud.writes, 2);
    });

    test('nội dung bay lên mạng đã được mã hoá — không lộ tên kênh', () async {
      final prefsA = await _activate(a);
      await prefsA.setListenHistory([
        _entry('p1', _episode('e1'), podcastName: 'Kênh Bí Mật'),
      ]);
      await SyncService.instance.enableWith(code);

      expect(_cloud.writtenBodies, hasLength(1));
      final body = _cloud.writtenBodies.single;
      expect(body, isNot(contains('Kênh Bí Mật')));
      expect(body, isNot(contains('me-podcast')));
      // Mã đồng bộ cũng không được đi kèm — chỉ có bản băm của nó làm tên doc.
      expect(body, isNot(contains(code.normalized)));
      expect(
        base64.decode(_cloud.docs[code.docId]!['blob'] as String).length,
        greaterThan(SyncCrypto.ivLength),
      );
    });

    test('máy gõ sai mã thì không mở được dữ liệu, báo lỗi rõ', () async {
      final prefsA = await _activate(a);
      await prefsA.setSavedChannels(['p1']);
      await SyncService.instance.enableWith(code);
      _park(a);

      // Máy B dùng *đúng* docId (nghĩa là gõ đúng mã) nhưng ta thay blob bằng
      // gói của một mã khác -> giống hệt tình huống đụng phải dữ liệu lạ.
      _cloud.docs[code.docId]!['blob'] = SyncCrypto.seal(
        '{}',
        SyncCode.generate().keyBytes,
      );

      await _activate(b);
      await expectLater(
        SyncService.instance.enableWith(code),
        throwsA(isA<SyncCryptoException>()),
      );
      expect(SyncService.instance.status.value.phase, SyncPhase.error);
      expect(SyncService.instance.status.value.message, contains('mã đồng bộ'));
    });

    test('token hết hạn giữa chừng -> tự làm mới và chạy tiếp', () async {
      final prefsA = await _activate(a);
      await prefsA.setSavedChannels(['p1']);
      _cloud.expireNext = 1; // lượt GET đầu bị 401

      final result = await SyncService.instance.enableWith(code);

      expect(result.pushed, isTrue, reason: 'thử lại rồi chạy trọn lượt');
      expect(_cloud.reads, 1);
      expect(_cloud.writes, 1);
    });

    test('lần sau dùng lại phiên cũ, không đẻ thêm user ẩn danh', () async {
      await _activate(a);
      await SyncService.instance.enableWith(code);
      expect(_cloud.anonymousSignUps, 1);
      _park(a);

      // Mở lại app trên đúng máy đó.
      await _activate(a);
      await SyncService.instance.syncNow();
      expect(
        _cloud.anonymousSignUps,
        1,
        reason: 'phải xài refresh token đã lưu',
      );
      expect(_cloud.refreshes, greaterThanOrEqualTo(1));
    });

    test('tắt đồng bộ chỉ quên mã, không đụng tới thư viện', () async {
      final prefsA = await _activate(a);
      await prefsA.setSavedChannels(['p1']);
      await SyncService.instance.enableWith(code);
      expect(SyncService.instance.enabled, isTrue);

      await SyncService.instance.disable();

      expect(SyncService.instance.enabled, isFalse);
      expect(SyncService.instance.status.value.phase, SyncPhase.off);
      expect(prefsA.savedChannelIds, ['p1']);
      expect(_cloud.docs, hasLength(1), reason: 'máy khác vẫn đang dùng');
    });

    test('chưa bật thì hẹn giờ không làm gì và syncNow báo lỗi', () async {
      await _activate(a);
      SyncService.instance.schedule(); // không được ném, không được gọi mạng
      await expectLater(
        SyncService.instance.syncNow(),
        throwsA(isA<SyncNetworkException>()),
      );
      expect(_cloud.writes, 0);
      expect(_cloud.reads, 0);
    });
  });

  /// Nguồn chết là chết ở **mọi máy** — nên danh sách đã ẩn đi theo đồng bộ,
  /// khác với tốc độ phát hay nguồn đang nghe (chuyện riêng từng máy). Cái khó
  /// nằm ở lượt *hiện lại*: trộn kiểu hợp hai tập thì máy kia sẽ ẩn lại ở vòng
  /// sau và người dùng không bao giờ bỏ ẩn được.
  group('đồng bộ nguồn đã ẩn', () {
    late SyncCode code;
    late _Device a;
    late _Device b;

    /// Một nguồn thật (không phải nguồn đang dùng) + một id của nguồn đã bị gỡ
    /// khỏi catalog — đúng thứ còn sót lại trong máy người dùng.
    final dead = [
      SourceRegistry.all.firstWhere((s) => s.id != SourceRegistry.defaultId).id,
      'nguon-da-go',
    ];

    setUp(() {
      code = SyncCode.generate();
      a = _Device('A');
      b = _Device('B');
    });

    test('A ẩn một nguồn, B kéo về là mất nguồn đó khỏi danh sách', () async {
      final prefsA = await _activate(a);
      await prefsA.setSourceHidden(dead[0], true);
      await SyncService.instance.enableWith(code);
      _park(a);

      final prefsB = await _activate(b);
      final pull = await SyncService.instance.enableWith(code);

      expect(pull.pulled.hiddenSources, 1);
      expect(pull.pulled.summary, contains('1 nguồn đã ẩn'));
      expect(prefsB.hiddenSources, {dead[0]});
      expect(prefsB.visibleSources.map((s) => s.id), isNot(contains(dead[0])));
      // Cài đặt còn lại vẫn là chuyện riêng của B.
      expect(pull.pulled.settingsRestored, isFalse);
    });

    test('B hiện lại thì A cũng hiện lại, không bị ẩn lại vòng sau', () async {
      final prefsA = await _activate(a);
      await prefsA.setSourceHidden(dead[0], true);
      await SyncService.instance.enableWith(code);
      _park(a);

      final prefsB = await _activate(b);
      await SyncService.instance.enableWith(code);
      await prefsB.setSourceHidden(dead[0], false);
      await SyncService.instance.syncNow();
      expect(prefsB.hiddenSources, isEmpty);
      _park(b);

      final prefsA2 = await _activate(a);
      await SyncService.instance.syncNow();
      expect(
        prefsA2.hiddenSources,
        isEmpty,
        reason: 'lượt hiện lại phải thắng',
      );
      _park(a);

      // Vòng nữa: cả hai máy phải đứng yên chứ không kéo qua kéo lại.
      final prefsB2 = await _activate(b);
      await SyncService.instance.syncNow();
      expect(prefsB2.hiddenSources, isEmpty);
    });

    test('hai máy ẩn hai nguồn khác nhau thì gộp lại đủ cả hai', () async {
      final prefsA = await _activate(a);
      await prefsA.setSourceHidden(dead[0], true);
      await SyncService.instance.enableWith(code);
      _park(a);

      final prefsB = await _activate(b);
      await prefsB.setSourceHidden(dead[1], true);
      await SyncService.instance.enableWith(code);
      expect(prefsB.hiddenSources, {dead[0], dead[1]});
      _park(b);

      final prefsA2 = await _activate(a);
      await SyncService.instance.syncNow();
      expect(prefsA2.hiddenSources, {dead[0], dead[1]});
    });

    test('nguồn máy kia ẩn mà máy này đang dùng thì vẫn hiện ra', () async {
      // Không có luật này thì B mất luôn dòng đang chọn và hết đường đổi nguồn.
      final prefsA = await _activate(a);
      await prefsA.setSource(dead[0]);
      // Nguồn đang dùng không tự ẩn được -> A đổi sang nguồn khác rồi mới ẩn
      // nguồn mặc định, để B (đang dùng nguồn mặc định) gặp đúng tình huống.
      await prefsA.setSourceHidden(SourceRegistry.defaultId, true);
      await prefsA.setSourceHidden(dead[1], true);
      await SyncService.instance.enableWith(code);
      _park(a);

      final prefsB = await _activate(b);
      expect(prefsB.sourceId, SourceRegistry.defaultId);
      await SyncService.instance.enableWith(code);

      // Danh sách giấu vẫn trộn đủ (máy A có lý của nó), nhưng màn chọn nguồn
      // của B phải chừa lại đúng dòng B đang chạy.
      expect(prefsB.hiddenSources, {SourceRegistry.defaultId, dead[1]});
      expect(
        prefsB.visibleSources.map((s) => s.id),
        contains(SourceRegistry.defaultId),
      );
    });

    test('không có gì đổi thì không ghi thêm lên Firestore', () async {
      final prefsA = await _activate(a);
      await prefsA.setSourceHidden(dead[0], true);
      await SyncService.instance.enableWith(code);
      final writes = _cloud.writes;

      await SyncService.instance.syncNow();
      expect(
        _cloud.writes,
        writes,
        reason: 'gói không đổi -> khỏi tốn lượt ghi',
      );
    });
  });
}
