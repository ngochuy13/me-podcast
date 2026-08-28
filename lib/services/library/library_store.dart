import 'package:flutter/foundation.dart';

import '../../models/episode.dart';
import '../../models/podcast.dart';
import '../prefs.dart';
import 'library_models.dart';

/// Thư viện người dùng: kênh/tập đã lưu + lịch sử "đang nghe".
///
/// Là singleton sống xuyên các màn hình (như [AudioPlayerController]) và bền
/// vững qua [Prefs]. Mọi thao tác ghi đều cập nhật [Prefs] rồi `notifyListeners`
/// để UI phản ánh tức thì.
class LibraryStore extends ChangeNotifier {
  LibraryStore(this._prefs) {
    _savedChannelIds = _prefs.savedChannelIds;
    _savedEpisodes = _prefs.savedEpisodes;
    _history = _prefs.listenHistory;
  }

  factory LibraryStore.instance(Prefs prefs) => LibraryStore(prefs);

  final Prefs _prefs;

  late List<String> _savedChannelIds;
  late List<SavedEpisode> _savedEpisodes;
  late List<ListenEntry> _history;

  // ----- Đã lưu -----

  List<String> get savedChannelIds => List.unmodifiable(_savedChannelIds);
  List<SavedEpisode> get savedEpisodes => List.unmodifiable(_savedEpisodes);

  bool isChannelSaved(String id) => _savedChannelIds.contains(id);

  Future<void> toggleChannelSaved(Podcast podcast) async {
    if (_savedChannelIds.contains(podcast.id)) {
      _savedChannelIds = _savedChannelIds
          .where((id) => id != podcast.id)
          .toList();
    } else {
      _savedChannelIds = [podcast.id, ..._savedChannelIds];
    }
    await _prefs.setSavedChannels(_savedChannelIds);
    notifyListeners();
  }

  bool isEpisodeSaved(String episodeId) =>
      _savedEpisodes.any((e) => e.episode.id == episodeId);

  Future<void> toggleEpisodeSaved({
    required Podcast podcast,
    required Episode episode,
  }) async {
    final exists = _savedEpisodes.any((e) => e.episode.id == episode.id);
    if (exists) {
      _savedEpisodes = _savedEpisodes
          .where((e) => e.episode.id != episode.id)
          .toList();
    } else {
      _savedEpisodes = [
        SavedEpisode(
          podcastId: podcast.id,
          podcastName: podcast.name,
          artworkUrl: podcast.artwork.url,
          episode: episode,
        ),
        ..._savedEpisodes,
      ];
    }
    await _prefs.setSavedEpisodes(_savedEpisodes);
    notifyListeners();
  }

  // ----- Lịch sử đang nghe -----

  /// Các mục chưa phát xong, sắp theo lúc phát gần nhất.
  List<ListenEntry> get continueListening {
    final list = _history.where((e) => !e.finished).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return List.unmodifiable(list);
  }

  /// Tổng thời lượng đã nghe — cộng **cả tập đã nghe xong**.
  ///
  /// Không cộng trên [continueListening] được: nó lọc mất tập đã xong, nên con
  /// số sẽ **tụt xuống** đúng lúc người dùng nghe hết một tập — nghe hết mà
  /// thống kê giảm thì thà đừng hiện.
  Duration get totalListened {
    var total = Duration.zero;
    for (final e in _history) {
      // Tập đã xong thì vị trí dừng có thể là 0 (đã tua về đầu): tính theo
      // thời lượng tập mới đúng.
      total += e.finished && e.duration > e.position ? e.duration : e.position;
    }
    return total;
  }

  /// Số tập đã nghe hết — phần "thành tích" của trang Tài khoản.
  int get finishedCount => _history.where((e) => e.finished).length;

  /// Tiến độ **mọi tập đã đụng tới** của một kênh, khoá theo `episodeId`.
  ///
  /// Trang chi tiết cần cả tập đã nghe xong (để gạch đi) lẫn tập đang dở, nên
  /// không dùng được [continueListening] — nó lọc mất phần đã xong. Trả về map
  /// để danh sách 500 tập chỉ quét lịch sử **một lần** thay vì mỗi dòng một lần.
  Map<String, ListenEntry> progressOf(String podcastId) {
    if (podcastId.isEmpty) return const {};
    final out = <String, ListenEntry>{};
    for (final e in _history) {
      if (e.podcastId == podcastId) out[e.episodeId] = e;
    }
    return out;
  }

  /// Tập nghe dở gần nhất của một kênh — để nút chính hoá thành "Nghe tiếp".
  ListenEntry? lastUnfinishedOf(String podcastId) {
    ListenEntry? best;
    for (final e in _history) {
      if (e.podcastId != podcastId || e.finished) continue;
      if (best == null || e.updatedAt.isAfter(best.updatedAt)) best = e;
    }
    return best;
  }

  /// Cập nhật tiến độ một tập đang nghe (upsert theo keyId).
  Future<void> updateListenProgress({
    required String podcastId,
    required String podcastName,
    required String? artworkUrl,
    required Episode episode,
    required Duration position,
    required Duration duration,
  }) async {
    // Khoá định danh bằng đúng podcast + episode — nếu thiếu id thì không thể
    // gom chính xác được, bỏ qua (tránh trộn chéo giữa các kênh rỗng id).
    if (podcastId.isEmpty || episode.id.isEmpty) return;
    final keyId = '$podcastId:${episode.id}';
    final finished = duration > Duration.zero && position >= duration * 0.98;
    final entry = ListenEntry(
      keyId: keyId,
      podcastId: podcastId,
      podcastName: podcastName,
      artworkUrl: artworkUrl,
      episodeId: episode.id,
      episodeName: episode.name,
      episodeIndex: episode.index,
      position: position,
      duration: duration,
      updatedAt: DateTime.now(),
      finished: finished,
    );
    final rest = _history.where((e) => e.keyId != keyId).toList();
    _history = [entry, ...rest].take(100).toList();
    await _prefs.setListenHistory(_history);
    notifyListeners();
  }

  /// Bỏ **một** mục khỏi "Nghe tiếp" — trả lại bản ghi vừa xoá để nơi gọi dựng
  /// được nút "Hoàn tác"; xoá nhầm một mục nghe dở mà không lấy lại được thì
  /// rất khó chịu.
  Future<ListenEntry?> removeListenEntry(String keyId) async {
    final removed = _history.where((e) => e.keyId == keyId).firstOrNull;
    if (removed == null) return null;
    _history = _history.where((e) => e.keyId != keyId).toList();
    await _prefs.setListenHistory(_history);
    notifyListeners();
    return removed;
  }

  /// Đặt lại một mục đã xoá (dùng cho "Hoàn tác").
  Future<void> restoreListenEntry(ListenEntry entry) async {
    if (_history.any((e) => e.keyId == entry.keyId)) return;
    _history = [entry, ..._history].take(100).toList();
    await _prefs.setListenHistory(_history);
    notifyListeners();
  }

  /// Xoá toàn bộ lịch sử đang nghe (hành động rõ ràng của người dùng).
  Future<void> clearHistory() async {
    _history = [];
    await _prefs.setListenHistory(_history);
    notifyListeners();
  }

  /// Nạp lại toàn bộ dữ liệu từ [Prefs] — dùng sau khi nhập file sao lưu
  /// (BackupService ghi thẳng vào Prefs nên state trong bộ nhớ bị lệch).
  Future<void> reloadFromPrefs() async {
    _savedChannelIds = _prefs.savedChannelIds;
    _savedEpisodes = _prefs.savedEpisodes;
    _history = _prefs.listenHistory;
    notifyListeners();
  }
}
