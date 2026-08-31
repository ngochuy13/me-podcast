import 'package:flutter_test/flutter_test.dart';
import 'package:me_podcast/models/episode.dart';
import 'package:me_podcast/services/backup.dart';
import 'package:me_podcast/services/library/library_models.dart';
import 'package:me_podcast/services/library/library_store.dart';
import 'package:me_podcast/services/prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ẩn thay cho xoá: "Nghe tiếp" là lịch sử, mở thử một tập rồi bỏ là chuyện
/// thường. Xoá hẳn thì máy kia dựng tập đó dậy ở vòng đồng bộ sau — nên phải là
/// *ẩn có dấu thời gian*, và vị trí nghe dở luôn lấy lại được.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ListenEntry entry(
    String podcastId,
    String episodeId, {
    int position = 30,
    bool finished = false,
    bool hidden = false,
    int hiddenAt = 0,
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
    duration: const Duration(seconds: 60),
    updatedAt: at ?? DateTime(2026, 1, 1),
    finished: finished,
    hidden: hidden,
    hiddenAt: hiddenAt,
  );

  Future<Prefs> prefsWith(List<ListenEntry> history) async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    final prefs = await Prefs.load();
    await prefs.setListenHistory(history);
    return prefs;
  }

  Future<LibraryStore> storeWith(List<ListenEntry> history) async =>
      LibraryStore(await prefsWith(history));

  test('ẩn → rời "Nghe tiếp" nhưng vị trí nghe dở còn nguyên', () async {
    final store = await storeWith([entry('a', 'e1', position: 42)]);

    expect(await store.setListenHidden('a:e1', true), isTrue);

    expect(store.continueListening, isEmpty);
    expect(store.hiddenCount, 1);
    expect(store.hiddenListening.single.position.inSeconds, 42);
    expect(store.progressOf('a')['e1']!.position.inSeconds, 42);
  });

  test('hiện lại → quay về "Nghe tiếp"', () async {
    final store = await storeWith([entry('a', 'e1')]);
    await store.setListenHidden('a:e1', true);

    expect(await store.setListenHidden('a:e1', false), isTrue);
    expect(store.continueListening, hasLength(1));
    expect(store.hiddenCount, 0);
  });

  test('ẩn tập không có trong kho / ẩn hai lần → không đổi gì', () async {
    final store = await storeWith([entry('a', 'e1')]);

    expect(await store.setListenHidden('không:có', true), isFalse);
    await store.setListenHidden('a:e1', true);
    expect(await store.setListenHidden('a:e1', true), isFalse);
  });

  test('nút "Nghe tiếp" ở trang kênh bỏ qua tập đã ẩn', () async {
    final store = await storeWith([
      entry('a', 'e1', at: DateTime(2026, 1, 1)),
      entry('a', 'e2', at: DateTime(2026, 3, 1)),
    ]);

    await store.setListenHidden('a:e2', true);

    expect(store.lastUnfinishedOf('a')!.episodeId, 'e1');
  });

  test('thống kê vẫn tính tập đã ẩn — nghe rồi là nghe rồi', () async {
    final store = await storeWith([entry('a', 'e1', position: 20)]);
    await store.setListenHidden('a:e1', true);

    expect(store.totalListened, const Duration(seconds: 20));
  });

  test('nghe lại tập đã ẩn → tự hiện lại', () async {
    final store = await storeWith([entry('a', 'e1')]);
    await store.setListenHidden('a:e1', true);

    await store.updateListenProgress(
      podcastId: 'a',
      podcastName: 'A',
      artworkUrl: null,
      episode: const Episode(id: 'e1', name: 'Tập e1', index: 1, audioUrl: 'u'),
      position: const Duration(seconds: 50),
      duration: const Duration(seconds: 120),
    );

    expect(store.hiddenCount, 0);
    expect(store.continueListening.single.position.inSeconds, 50);
  });

  test('máy kia ẩn → máy này ẩn theo, tiến độ vẫn tiến', () async {
    final prefs = await prefsWith([entry('a', 'e1', position: 10)]);
    final store = LibraryStore(prefs);

    // Gói từ máy kia: nghe xa hơn *và* đã giấu tập này.
    final remote = entry(
      'a',
      'e1',
      position: 55,
      at: DateTime(2026, 5, 1),
      hidden: true,
      hiddenAt: DateTime(2026, 5, 1).millisecondsSinceEpoch,
    );
    final report = await BackupService(prefs).import({
      'listenHistory': [remote.toJson()],
    });
    await store.reloadFromPrefs();

    expect(report.historyUpdated, 1);
    // Hai trục độc lập: cờ giấu theo máy kia, tiến độ cũng theo máy kia.
    expect(store.hiddenCount, 1);
    expect(store.hiddenListening.single.position.inSeconds, 55);
  });

  test('vừa hiện lại ở máy này → gói cũ của máy kia không giấu lại', () async {
    final prefs = await prefsWith([entry('a', 'e1')]);
    final store = LibraryStore(prefs);
    await store.setListenHidden('a:e1', true);
    // Bản máy kia chụp lúc còn đang giấu.
    final stale = store.hiddenListening.single.toJson();
    await store.setListenHidden('a:e1', false);

    final report = await BackupService(prefs).import({
      'listenHistory': [stale],
    });
    await store.reloadFromPrefs();

    expect(report.historyUpdated, 0);
    expect(store.hiddenCount, 0);
    expect(store.continueListening, hasLength(1));
  });

  test(
    'gói của bản app cũ (không có dấu giấu) không lộ lại tập đã ẩn',
    () async {
      final prefs = await prefsWith([entry('a', 'e1')]);
      final store = LibraryStore(prefs);
      final old = entry('a', 'e1').toJson()
        ..remove('hid')
        ..remove('hidAt');
      await store.setListenHidden('a:e1', true);

      // Hoà dấu (bản cũ dấu 0 < dấu local) → giữ nguyên trạng thái giấu.
      await BackupService(prefs).import({
        'listenHistory': [old],
      });
      await store.reloadFromPrefs();

      expect(store.hiddenCount, 1);
      expect(store.continueListening, isEmpty);
    },
  );
}
