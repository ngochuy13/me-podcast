import 'package:flutter/foundation.dart';

import '../../models/episode.dart';
import '../../models/podcast.dart';
import '../prefs.dart';
import '../sync/sync_service.dart';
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
    _channelMarks = _prefs.channelMarks;
  }

  factory LibraryStore.instance(Prefs prefs) => LibraryStore(prefs);

  final Prefs _prefs;

  late List<String> _savedChannelIds;
  late List<SavedEpisode> _savedEpisodes;
  late List<ListenEntry> _history;
  late Map<String, ChannelMark> _channelMarks;

  // ----- Đã lưu -----

  List<String> get savedChannelIds => List.unmodifiable(_savedChannelIds);
  List<SavedEpisode> get savedEpisodes => List.unmodifiable(_savedEpisodes);

  bool isChannelSaved(String id) => _savedChannelIds.contains(id);

  Future<void> toggleChannelSaved(Podcast podcast) async {
    if (_savedChannelIds.contains(podcast.id)) {
      _savedChannelIds = _savedChannelIds
          .where((id) => id != podcast.id)
          .toList();
      // Bỏ lưu thì bỏ luôn mốc: lưu lại kênh đó sau nửa năm mà giữ mốc cũ là
      // huy hiệu "300 tập mới" — con số đúng về số học nhưng vô nghĩa với người
      // vừa quay lại.
      if (_channelMarks.remove(podcast.id) != null) {
        await _prefs.setChannelMarks(_channelMarks);
      }
    } else {
      _savedChannelIds = [podcast.id, ..._savedChannelIds];
      // Lưu kênh **lúc đang nhìn thấy nó**: chốt luôn mốc ở số tập hiện có, để
      // lượt soát sau chỉ báo phần ra thêm kể từ giây phút này.
      if (podcast.episodeCount > 0 && !_channelMarks.containsKey(podcast.id)) {
        _channelMarks = {
          ..._channelMarks,
          podcast.id: ChannelMark(
            seen: podcast.episodeCount,
            total: podcast.episodeCount,
            checkedAt: DateTime.now(),
          ),
        };
        await _prefs.setChannelMarks(_channelMarks);
      }
    }
    await _prefs.setSavedChannels(_savedChannelIds);
    notifyListeners();
    _scheduleSync();
  }

  /// Hẹn đẩy thư viện lên cho máy khác (gom 25 giây, im lặng nếu chưa bật).
  ///
  /// Đặt ở kho chứ không rải khắp UI: đây là **đường ghi duy nhất** của thư
  /// viện, mỗi nút bấm ngoài kia rồi cũng chạy qua đây.
  ///
  /// Không gọi từ [noteChannelTotal]: số tập nguồn đang có là kết quả lượt hỏi
  /// riêng của từng máy, nửa tiếng một lần — đẩy nó lên chỉ tốn hạn mức ghi mà
  /// máy kia vẫn tự hỏi lấy.
  void _scheduleSync() => SyncService.instance.schedule();

  // ----- Tập mới của kênh đã lưu -----

  /// Số tập vừa ra thêm của một kênh kể từ lần người dùng mở nó ra.
  int freshEpisodesOf(String podcastId) => _channelMarks[podcastId]?.fresh ?? 0;

  /// Số kênh đang có tập mới — con số trên chấm đỏ tab "Đang nghe".
  int get freshCount =>
      _savedChannelIds.where((id) => freshEpisodesOf(id) > 0).length;

  /// Các kênh đáng đi hỏi nguồn xem đã ra tập mới chưa — bỏ kênh vừa hỏi cách
  /// đây chưa quá [ttl].
  ///
  /// Thư viện có thể có hàng chục kênh trên nhiều nguồn: hỏi hết mỗi lần mở tab
  /// là tự đánh sập mình. [limit] + [ttl] giữ mỗi lượt soát ở mức vài chục
  /// request cách nhau nửa tiếng.
  List<String> dueForCheck({
    required Duration ttl,
    int limit = 20,
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    final out = <String>[];
    for (final id in _savedChannelIds) {
      if (out.length >= limit) break;
      if (id.isEmpty) continue;
      final checked = _channelMarks[id]?.checkedAt;
      if (checked != null && at.difference(checked) < ttl) continue;
      out.add(id);
    }
    return out;
  }

  /// Ghi kết quả một lượt hỏi nguồn: đóng dấu giờ hỏi + cập nhật số tập của
  /// kênh. Trả `true` khi kênh **vừa có thêm tập** so với mốc đã thấy.
  ///
  /// [total] `<= 0` là hỏi hụt (feed lỗi, kênh bị gỡ): vẫn đóng dấu giờ để lượt
  /// sau lùi lại, nhưng không đụng số liệu — feed chết mà cứ hỏi lại mỗi lần mở
  /// tab thì lượt soát nào cũng phải chờ nó.
  Future<bool> noteChannelTotal(
    String podcastId,
    int total, {
    DateTime? now,
  }) async {
    if (podcastId.isEmpty) return false;
    final at = now ?? DateTime.now();
    final old = _channelMarks[podcastId] ?? const ChannelMark();
    if (total <= 0) {
      _channelMarks = {
        ..._channelMarks,
        podcastId: old.copyWith(checkedAt: at),
      };
      await _prefs.setChannelMarks(_channelMarks);
      notifyListeners();
      return false;
    }
    // Lần đầu biết số tập thì lấy làm mốc rồi im: không mốc mà báo thì hoá ra
    // báo cả những tập vốn nằm đó từ trước.
    final seen = old.seen <= 0 ? total : old.seen;
    _channelMarks = {
      ..._channelMarks,
      podcastId: ChannelMark(seen: seen, total: total, checkedAt: at),
    };
    await _prefs.setChannelMarks(_channelMarks);
    notifyListeners();
    return total > seen;
  }

  /// Đánh dấu đã xem hết chỗ mới của một kênh — mốc "đã thấy" nhảy lên bằng số
  /// tập đang biết.
  ///
  /// Gọi khi người dùng **mở kênh ra**, không đợi nghe xong tập: đã nhìn thấy
  /// danh sách tập rồi mà huy hiệu vẫn đỏ thì lần sau không ai tin nó.
  Future<void> markChannelSeen(String podcastId) async {
    final old = _channelMarks[podcastId];
    if (old == null || old.total <= 0 || old.seen >= old.total) return;
    _channelMarks = {
      ..._channelMarks,
      podcastId: old.copyWith(seen: old.total),
    };
    await _prefs.setChannelMarks(_channelMarks);
    notifyListeners();
    _scheduleSync();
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
    _scheduleSync();
  }

  // ----- Lịch sử đang nghe -----

  /// Các mục chưa phát xong, sắp theo lúc phát gần nhất — **không gồm** tập
  /// đang giấu.
  ///
  /// Lọc ngay ở kho chứ không để từng màn tự lọc: kho này là nguồn sự thật cho
  /// cả Home, Thư viện lẫn nút "Nghe tiếp" ở trang kênh — sót một chỗ là chỗ đó
  /// lộ lại tập đã giấu.
  List<ListenEntry> get continueListening =>
      _sortedByRecent(_history.where((e) => !e.finished && !e.hidden));

  /// Riêng các tập đang giấu (và chưa nghe xong) — cho nhóm "Đang ẩn N tập".
  List<ListenEntry> get hiddenListening =>
      _sortedByRecent(_history.where((e) => !e.finished && e.hidden));

  /// Số tập đang bị giấu khỏi "Nghe tiếp".
  int get hiddenCount => _history.where((e) => !e.finished && e.hidden).length;

  static List<ListenEntry> _sortedByRecent(Iterable<ListenEntry> src) {
    final list = src.toList()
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
      // Tập đã giấu thì thôi: người dùng vừa nói "đừng nhắc tôi tập này nữa"
      // mà nút chính vẫn mời nghe tiếp đúng nó thì giấu để làm gì.
      if (e.podcastId != podcastId || e.finished || e.hidden) continue;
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
    // Nghe lại một tập đã giấu là tự nó hiện lại: đang nghe mà "Nghe tiếp"
    // không có nó thì lần mở app sau người dùng mất dấu. Dấu vẫn phải tiến,
    // không thì máy kia giấu lại ở vòng đồng bộ sau.
    final old = _history.where((e) => e.keyId == keyId).firstOrNull;
    final hiddenAt = old == null
        ? 0
        : (old.hidden ? _nextStamp(old.hiddenAt) : old.hiddenAt);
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
      hiddenAt: hiddenAt,
    );
    final rest = _history.where((e) => e.keyId != keyId).toList();
    _history = [entry, ...rest].take(100).toList();
    await _prefs.setListenHistory(_history);
    notifyListeners();
    _scheduleSync();
  }

  /// Giấu / hiện lại **một** tập trong "Nghe tiếp".
  ///
  /// Thay cho xoá hẳn: xoá chỉ dọn được kho của **máy này**, còn máy kia vẫn
  /// giữ bản cũ và dựng tập đó dậy ở vòng đồng bộ sau. Giấu thì mang theo dấu
  /// thời gian nên nó nằm yên trên mọi máy — mà vị trí nghe dở cũng còn nguyên,
  /// đổi ý là nghe tiếp đúng chỗ.
  ///
  /// Trả về `false` khi không có gì đổi (tập không có trong kho, hoặc đã ở đúng
  /// trạng thái đó).
  Future<bool> setListenHidden(String keyId, bool hidden) async {
    final old = _history.where((e) => e.keyId == keyId).firstOrNull;
    if (old == null || old.hidden == hidden) return false;
    _history = [
      for (final e in _history)
        if (e.keyId == keyId)
          e.copyWith(hidden: hidden, hiddenAt: _nextStamp(e.hiddenAt))
        else
          e,
    ];
    await _prefs.setListenHistory(_history);
    notifyListeners();
    _scheduleSync();
    return true;
  }

  /// Dấu mới cho một lượt đổi trạng thái giấu — **luôn tiến**.
  ///
  /// Bấm ẩn rồi bấm hiện lại trong cùng một mili-giây (hoặc đồng hồ máy chạy
  /// lùi) mà hai dấu bằng nhau thì luật hoà "giấu thắng" sẽ nuốt mất lượt hiện
  /// lại.
  static int _nextStamp(int previous) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return now > previous ? now : previous + 1;
  }

  /// Xoá toàn bộ lịch sử đang nghe (hành động rõ ràng của người dùng).
  Future<void> clearHistory() async {
    _history = [];
    await _prefs.setListenHistory(_history);
    notifyListeners();
    _scheduleSync();
  }

  /// Nạp lại toàn bộ dữ liệu từ [Prefs] — dùng sau khi nhập file sao lưu
  /// (BackupService ghi thẳng vào Prefs nên state trong bộ nhớ bị lệch).
  Future<void> reloadFromPrefs() async {
    _savedChannelIds = _prefs.savedChannelIds;
    _savedEpisodes = _prefs.savedEpisodes;
    _history = _prefs.listenHistory;
    _channelMarks = _prefs.channelMarks;
    notifyListeners();
  }
}
