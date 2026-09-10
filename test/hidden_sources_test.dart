import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:me_podcast/models/podcast.dart';
import 'package:me_podcast/pages/source_page.dart';
import 'package:me_podcast/services/backup.dart';
import 'package:me_podcast/services/podcast/source_registry.dart';
import 'package:me_podcast/services/podcast/podcast_source.dart';
import 'package:me_podcast/services/podcast_backend.dart';
import 'package:me_podcast/services/prefs.dart';

/// Backend rỗng cho màn Nguồn — màn này chỉ đọc cờ sức khoẻ, không gọi
/// phương thức nào khác.
class _StubBackend extends PodcastBackend {
  @override
  Future<PodcastList> fetchFresh() async => PodcastList.empty();
  @override
  Future<PodcastList> fetchMore({String? cursor}) async => PodcastList.empty();
  @override
  Future<Podcast> fetchPodcast(String id) async => Podcast.unknown;
  @override
  Future<EpisodeList> fetchEpisodes(String podcastId) async =>
      EpisodeList.empty();
  @override
  Future<PodcastList> search(String keyword) async => PodcastList.empty();
  @override
  Future<CategoryList> fetchCategories() async => CategoryList.empty();
}

const _hideTip = 'Tắt — bỏ nguồn này khỏi trang chủ và tìm kiếm';
const _showTip = 'Bật lại — lấy kênh từ nguồn này';

Future<Prefs> _prefs() async {
  SharedPreferences.resetStatic();
  SharedPreferences.setMockInitialValues({});
  return Prefs.load();
}

/// Nguồn là feed ngoài: có feed chết hẳn, có feed đổi địa chỉ rồi không bao giờ
/// trả dữ liệu nữa. Người dùng giấu chúng đi cho gọn — nên hai điều phải đúng
/// tuyệt đối: **giấu được thứ chết**, và **không bao giờ tự nhốt mình** vào một
/// danh sách rỗng hay một nguồn đang dùng mà không thấy đâu.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final a = SourceRegistry.all[0];
  final b = SourceRegistry.all[1];

  group('giấu / hiện lại nguồn', () {
    test('mặc định không giấu gì', () async {
      final p = await _prefs();
      expect(p.hiddenSources, isEmpty);
      expect(p.visibleSources.length, SourceRegistry.all.length);
    });

    test('giấu rồi thì biến khỏi danh sách, hiện lại thì quay về', () async {
      final p = await _prefs();
      await p.setSource(a.id);

      expect(await p.setSourceHidden(b.id, true), isTrue);
      expect(p.visibleSources.map((s) => s.id), isNot(contains(b.id)));

      expect(await p.setSourceHidden(b.id, false), isTrue);
      expect(p.visibleSources.map((s) => s.id), contains(b.id));
    });

    test('giấu hai lần liên tiếp không ghi thêm gì', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      expect(await p.setSourceHidden(b.id, true), isTrue);
      expect(await p.setSourceHidden(b.id, true), isFalse);
      expect(p.hiddenSources, {b.id});
    });

    test('không giấu được nguồn đang dùng', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      expect(await p.setSourceHidden(a.id, true), isFalse);
      expect(p.visibleSources.map((s) => s.id), contains(a.id));
    });

    test('nguồn đang dùng vẫn hiện dù nằm trong danh sách giấu', () async {
      // Xảy ra thật khi phục hồi sao lưu của máy khác: máy đó giấu đúng nguồn
      // máy này đang chạy. Giấu nốt thì hết đường đổi sang nguồn khác.
      final p = await _prefs();
      await p.setSource(a.id);
      await p.setSourceHidden(b.id, true);
      await p.setSource(b.id);
      expect(p.visibleSources.map((s) => s.id), contains(b.id));
    });

    test('luôn còn ít nhất một nguồn hiện ra dù giấu sạch', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      for (final s in SourceRegistry.all) {
        await p.setSourceHidden(s.id, true);
      }
      expect(p.visibleSources.map((s) => s.id), [a.id]);
    });
  });

  group('sao lưu', () {
    test('mang danh sách đã giấu sang máy khác', () async {
      final p1 = await _prefs();
      await p1.setSource(a.id);
      await p1.setSourceHidden(b.id, true);
      final data =
          jsonDecode(BackupService(p1).exportJson()) as Map<String, dynamic>;
      expect(data['hiddenSources'], [b.id]);

      final p2 = await _prefs();
      await BackupService(p2).import(data, restoreSettings: true);
      expect(p2.hiddenSources, {b.id});
    });

    test('file cũ không có khoá thì giữ nguyên cái đang có', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      await p.setSourceHidden(b.id, true);
      await BackupService(p).import({}, restoreSettings: true);
      expect(p.hiddenSources, {b.id});
    });
  });

  /// Trộn theo dấu thời gian **từng nguồn** — chạy ở mọi lượt nhập file, kể cả
  /// khi người dùng không tick "lấy cả cài đặt".
  group('đồng bộ nguồn đã giấu', () {
    /// Gói sao lưu như máy kia xuất ra.
    Map<String, dynamic> pack(
      List<String> ids, [
      Map<String, int> at = const {},
    ]) => {
      'format': 'me-podcast',
      'version': 1,
      'hiddenSources': ids,
      'hiddenSourcesAt': at,
    };

    test('xuất file có kèm dấu thời gian', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      await p.setSourceHidden(b.id, true);
      final data =
          jsonDecode(BackupService(p).exportJson()) as Map<String, dynamic>;
      expect((data['hiddenSourcesAt'] as Map)[b.id], greaterThan(0));
    });

    test('nhận nguồn máy kia đã giấu dù không lấy cài đặt', () async {
      // Feed chết là chết ở mọi máy — khác với tốc độ phát hay nguồn đang nghe.
      final p = await _prefs();
      await p.setSource(a.id);
      final report = await BackupService(p).import(pack([b.id], {b.id: 100}));
      expect(p.hiddenSources, {b.id});
      expect(report.hiddenSources, 1);
    });

    test('hai máy giấu hai nguồn khác nhau thì giữ cả hai', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      await p.setSourceHidden(b.id, true);
      // Nguồn máy kia giấu là một feed đã gỡ khỏi bản này — id lạ vẫn phải theo
      // file sang, không thì lúc gỡ bản cập nhật ra là danh sách giấu mất sạch.
      await BackupService(
        p,
      ).import(pack(['feed-cu-da-chet'], {'feed-cu-da-chet': 100}));
      expect(p.hiddenSources, {b.id, 'feed-cu-da-chet'});
    });

    test('vừa hiện lại ở máy này thì file cũ không giấu lại được', () async {
      // Đây là chỗ "trộn kiểu hợp hai tập" hỏng: máy kia vẫn đang giấu nguồn đó
      // nên lượt sau nó giấu lại, người dùng không bao giờ bỏ giấu được.
      final p = await _prefs();
      await p.setSource(a.id);
      await p.setSourceHidden(b.id, true);
      final hiddenAt = p.hiddenSourcesAt[b.id]!;
      await p.setSourceHidden(b.id, false);

      await BackupService(p).import(pack([b.id], {b.id: hiddenAt}));
      expect(p.hiddenSources, isEmpty);
    });

    test('máy kia ra tay sau thì máy kia thắng', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      await p.setSourceHidden(b.id, true);
      await p.setSourceHidden(b.id, false);
      final later = p.hiddenSourcesAt[b.id]! + 1000;

      await BackupService(p).import(pack([b.id], {b.id: later}));
      expect(p.hiddenSources, {b.id});
    });

    test('file của bản app cũ không lôi lại thứ vừa hiện lại', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      await p.setSourceHidden(b.id, true);
      await p.setSourceHidden(b.id, false);
      await BackupService(p).import(pack([b.id]));
      expect(p.hiddenSources, isEmpty);
    });

    test('nhập lại đúng file đó thì không đổi gì thêm', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      final data = pack([b.id], {b.id: 100});
      expect((await BackupService(p).import(data)).hiddenSources, 1);
      expect((await BackupService(p).import(data)).hiddenSources, 0);
      expect(p.hiddenSources, {b.id});
    });

    test('nhánh đè cũng đặt dấu cho lượt đồng bộ sau', () async {
      // Không có dấu thì lượt "đè" thua ngay lượt nhập kế: file của máy kia còn
      // giữ dấu cũ và sẽ kéo nguyên trạng thái cũ trở lại.
      final p = await _prefs();
      await p.setSource(a.id);
      await BackupService(p).import(pack([b.id]), restoreSettings: true);
      expect(p.hiddenSourcesAt[b.id], greaterThan(0));
    });
  });

  group('màn Nguồn', () {
    Future<Prefs> pump(WidgetTester tester) async {
      final prefs = await _prefs();
      await prefs.setSource(a.id);
      await tester.pumpWidget(
        MaterialApp(
          home: SourcePage(
            prefs: prefs,
            current: a,
            backend: _StubBackend(),
            onSwitch: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      return prefs;
    }

    testWidgets('ẩn một nguồn thì nó rời danh sách, Hoàn tác lấy lại', (
      tester,
    ) async {
      final prefs = await pump(tester);
      expect(find.text(b.label), findsOneWidget);

      await tester.tap(find.byTooltip(_hideTip));
      await tester.pumpAndSettle();
      expect(prefs.hiddenSources, {b.id});
      expect(find.text(b.label), findsNothing);

      // Bấm nhầm nút mắt là chuyện thường — lối về phải nằm ngay đó.
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(prefs.hiddenSources, isEmpty);
      expect(find.text(b.label), findsOneWidget);
    });

    testWidgets('nguồn đang dùng không có nút ẩn', (tester) async {
      await pump(tester);
      // Chỉ nguồn b (không phải nguồn đang dùng) mới có nút ẩn.
      expect(find.byTooltip(_hideTip), findsOneWidget);
    });

    testWidgets('"Xem" mở lại nhóm đã ẩn để hiện từng nguồn', (tester) async {
      final prefs = await pump(tester);
      await tester.tap(find.byTooltip(_hideTip));
      await tester.pumpAndSettle();

      expect(find.text('Đang tắt 1 nguồn'), findsOneWidget);
      await tester.tap(find.text('Xem'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip(_showTip));
      await tester.pumpAndSettle();
      expect(prefs.hiddenSources, isEmpty);
      expect(find.text('Đang tắt 1 nguồn'), findsNothing);
    });
  });
}
