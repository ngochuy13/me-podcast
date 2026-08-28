import 'package:flutter_test/flutter_test.dart';
import 'package:me_podcast/services/library/library_models.dart';
import 'package:me_podcast/services/library/library_store.dart';
import 'package:me_podcast/services/prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Các phép tra cứu mà trang Chi tiết và trang Tài khoản dựa vào. Đây là logic
/// thuần trên danh sách lịch sử — test được mà không cần dựng widget nào.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ListenEntry entry(
    String podcastId,
    String episodeId, {
    int position = 30,
    int duration = 60,
    bool finished = false,
    DateTime? at,
  }) => ListenEntry(
    keyId: '$podcastId:$episodeId',
    podcastId: podcastId,
    podcastName: podcastId.toUpperCase(),
    artworkUrl: null,
    episodeId: episodeId,
    episodeName: 'Tập $episodeId',
    episodeIndex: 1,
    position: Duration(seconds: position),
    duration: Duration(seconds: duration),
    updatedAt: at ?? DateTime(2026, 1, 1),
    finished: finished,
  );

  Future<LibraryStore> storeWith(List<ListenEntry> history) async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();
    await prefs.setListenHistory(history);
    return LibraryStore(prefs);
  }

  group('progressOf', () {
    test('gom mọi tập của kênh, kể cả tập đã nghe xong', () async {
      final store = await storeWith([
        entry('a', 'e1', finished: true),
        entry('a', 'e2', position: 10),
        entry('b', 'e9'),
      ]);
      final map = store.progressOf('a');
      expect(map.keys, containsAll(['e1', 'e2']));
      expect(map.containsKey('e9'), isFalse);
      expect(map['e1']!.finished, isTrue);
    });

    test('id rỗng trả map rỗng thay vì quét cả lịch sử', () async {
      final store = await storeWith([entry('a', 'e1')]);
      expect(store.progressOf(''), isEmpty);
    });
  });

  group('lastUnfinishedOf', () {
    test('lấy tập dở **mới nhất**, bỏ qua tập đã xong', () async {
      final store = await storeWith([
        entry('a', 'e1', at: DateTime(2026, 1, 1)),
        entry('a', 'e2', at: DateTime(2026, 3, 1)),
        entry('a', 'e3', at: DateTime(2026, 6, 1), finished: true),
      ]);
      expect(store.lastUnfinishedOf('a')!.episodeId, 'e2');
    });

    test('nghe xong hết thì không có gì để nghe tiếp', () async {
      final store = await storeWith([entry('a', 'e1', finished: true)]);
      expect(store.lastUnfinishedOf('a'), isNull);
    });
  });

  group('totalListened', () {
    // Lỗi cũ: cộng trên continueListening nên nghe xong một tập là tổng **tụt
    // xuống**. Test này giữ cho nó không quay lại.
    test('cộng cả tập đã nghe xong', () async {
      final store = await storeWith([
        entry('a', 'e1', position: 60, duration: 60, finished: true),
        entry('a', 'e2', position: 30, duration: 60),
      ]);
      expect(store.totalListened, const Duration(seconds: 90));
      expect(store.continueListening.length, 1);
    });

    test('tập đã xong nhưng đã tua về đầu vẫn tính đủ thời lượng', () async {
      final store = await storeWith([
        entry('a', 'e1', position: 0, duration: 120, finished: true),
      ]);
      expect(store.totalListened, const Duration(seconds: 120));
    });

    test('lịch sử rỗng là 0, không phải null', () async {
      final store = await storeWith(const []);
      expect(store.totalListened, Duration.zero);
      expect(store.finishedCount, 0);
    });
  });

  test('finishedCount đếm đúng số tập đã nghe hết', () async {
    final store = await storeWith([
      entry('a', 'e1', finished: true),
      entry('b', 'e2', finished: true),
      entry('b', 'e3'),
    ]);
    expect(store.finishedCount, 2);
  });
}
