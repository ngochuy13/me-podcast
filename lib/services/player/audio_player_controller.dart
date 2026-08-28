// ignore_for_file: prefer_initializing_formals
// AudioPlayerController(this._prefs, {LibraryStore? library}) : _library = library
// — tham số public `library` không thể khai `this._library` (trường private),
// nên dùng initializer list là đúng; tắt lint cho cả tệp.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../models/podcast.dart';
import '../../models/episode.dart';
import '../download/download_service.dart';
import '../library/library_store.dart';
import '../prefs.dart';

/// Trạng thái phát đang hiển thị ra UI.
enum PlaybackState { idle, loading, playing, paused, error }

/// Điều khiển phát audio. Là singleton — sống xuyên các màn hình để mini-player
/// và màn player dùng chung đúng một trạng thái.
///
/// Quan sát bằng [addListener] (ChangeNotifier).
class AudioPlayerController extends ChangeNotifier {
  AudioPlayerController(this._prefs, {LibraryStore? library, DownloadService? downloads})
      : _library = library,
        _downloads = downloads {
    _init();
  }

  factory AudioPlayerController.instance(
    Prefs prefs, {
    LibraryStore? library,
    DownloadService? downloads,
  }) =>
      AudioPlayerController(prefs, library: library, downloads: downloads);

  final Prefs _prefs;

  /// Tham chiếu thư viện (nếu có) — dùng để ghi tiến độ "đang nghe". Nếu
  /// không truyền, player vẫn chạy bình thường nhưng không lưu lịch sử.
  final LibraryStore? _library;

  /// Dịch vụ tải offline — nếu có, khi tập đã tải sẽ phát file cục bộ
  /// thay vì stream từ mạng (nghe được cả khi offline).
  final DownloadService? _downloads;

  final AudioPlayer _player = AudioPlayer();

  // ----- Trạng thái UI -----
  PlaybackState _state = PlaybackState.idle;
  Podcast? _podcast;
  Episode? _episode;
  List<Episode> _queue = [];
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _speed = 1.0;

  /// Tập thực sự đang nạp trong player (URL đã setUrl). Tách khỏi [_episode]
  /// — [_episode] ghi ngay khi người dùng chọn, còn đây là trạng thái thật của
  /// engine; tránh reload nhầm cùng một tập khi người dùng chạm lại nó.
  String? _loadedUrl;
  String? _loadedEpisodeId;

  /// Tăng mỗi lần người dùng yêu cầu phát/chuyển tập. Chỉ lệnh request mới
  /// nhất được phép ghi kết quả — loại bỏ race khi bấm nhanh nhiều tập: kết
  /// quả `setUrl` của lệnh cũ tới muộn sẽ bị bỏ qua.
  int _seq = 0;
  bool _disposed = false;

  /// Ghi tiến độ "đang nghe" tối đa ~1 lần/5s trong lúc phát (giảm ghi SSD).
  int _lastPersistMs = 0;
  static const _persistIntervalMs = 5000;

  // ----- Subs -----
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration?>? _durSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<double>? _speedSub;

  PlaybackState get state => _state;
  Podcast? get podcast => _podcast;
  Episode? get episode => _episode;
  List<Episode> get queue => _queue;
  Duration get position => _position;
  Duration get duration => _duration;
  double get speed => _speed;

  bool get isPlaying => _player.playing;
  bool get hasCurrent => _episode != null;

  void _init() {
    _speed = _prefs.playbackSpeed;
    _player.setSpeed(_speed);

    _posSub = _player.positionStream.listen((p) {
      if (_disposed) return;
      _position = p;
      notifyListeners();
      // Cập nhật thư viện định kỳ trong lúc phát để "đang nghe" phản ánh
      // vị trí mới mà không ghi mỗi frame.
      if (_library != null && p.inMilliseconds - _lastPersistMs >= _persistIntervalMs) {
        _lastPersistMs = p.inMilliseconds;
        _persistProgress();
      }
    });
    _durSub = _player.durationStream.listen((d) {
      if (_disposed) return;
      _duration = d ?? Duration.zero;
      notifyListeners();
    });
    _playerStateSub = _player.playerStateStream.listen((ps) {
      if (_disposed) return;
      _mapPlayerState(ps);
      notifyListeners();
    });
    _speedSub = _player.speedStream.listen((s) {
      if (_disposed) return;
      _speed = s;
      notifyListeners();
    });
  }

  void _mapPlayerState(PlayerState ps) {
    if (ps.processingState == ProcessingState.loading) {
      _state = PlaybackState.loading;
    } else if (ps.processingState == ProcessingState.completed) {
      _state = PlaybackState.paused;
      _onCompleted();
    } else if (ps.playing) {
      _state = PlaybackState.playing;
    } else {
      _state = PlaybackState.paused;
    }
  }

  /// Hết một tập hoặc kênh: tự sang tập kế tiếp trong queue (nếu có), để
  /// "Phát tất cả" chạy liền mạch qua toàn bộ danh sách.
  ///
  /// Bất biến queue: [_queue] chỉ chứa các tập *sắp phát* (KHÔNG chứa tập đang
  /// phát [_episode]); tập kế luôn là `_queue.first`. Giao diện dựng queue theo
  /// đúng quy ước này (sublist sau tập được chọn), nên ở đây chỉ cần bốc đầu.
  Future<void> _onCompleted() async {
    final current = _episode;
    if (current == null) return;
    _saveResume(current);
    // Đánh dấu tập vừa phát hết là "đã xong" (thoát khỏi danh sách nghe tiếp).
    _persistProgress();
    if (_queue.isEmpty) return;
    final next = _queue.first;
    // Queue cho lần kế: bỏ luôn `next` (nó sẽ thành đang phát) — giữ bất biến.
    unawaited(
      playEpisode(
        podcast: _podcast ?? Podcast.unknown,
        episode: next,
        queue: _queue.skip(1).toList(),
      ),
    );
  }

  /// Bắt đầu phát một tập thuộc một kênh. [queue] là các tập tiếp theo để
  /// chuyển bài liền mạch; [startAt] là vị trí bắt đầu (ms) — dùng khi resume.
  Future<void> playEpisode({
    required Podcast podcast,
    required Episode episode,
    List<Episode> queue = const [],
    Duration? startAt,
  }) async {
    final seq = ++_seq;
    _podcast = podcast;
    _episode = episode;
    _queue = queue;
    notifyListeners();

    // Ưu tiên tập đã tải về máy: phát file cục bộ (nghe offline, không cần mạng).
    final src = _downloads?.localPathFor(episode.id) ?? episode.audioUrl;

    // Đang nạp sẵn đúng tập này (và không nhảy vị trí) -> chỉ cần play, không
    // reload. Tránh giật tiếng khi người dùng chạm lại tập đang phát.
    if (_loadedEpisodeId == episode.id &&
        _loadedUrl == src &&
        (startAt == null || startAt <= Duration.zero)) {
      await _player.play();
      return;
    }

    _state = PlaybackState.loading;
    notifyListeners();
    try {
      await _player.setUrl(src);
      if (!_isCurrentRequest(seq)) return;
      _loadedUrl = src;
      _loadedEpisodeId = episode.id;
      await _player.setSpeed(_speed);
      if (startAt != null && startAt > Duration.zero) {
        await _player.seek(startAt);
      }
      if (!_isCurrentRequest(seq)) return;
      await _player.play();
    } catch (_) {
      if (!_isCurrentRequest(seq)) return;
      _state = PlaybackState.error;
      notifyListeners();
    }
  }

  /// Request hiện tại còn là request mới nhất không (không bị request sau chèn).
  bool _isCurrentRequest(int seq) => !_disposed && seq == _seq;

  /// Chuyển sang tập kế tiếp trong queue (đầu queue = tập sắp phát).
  Future<void> skipNext() async {
    if (_queue.isEmpty) return;
    final next = _queue.first;
    await playEpisode(
      podcast: _podcast ?? Podcast.unknown,
      episode: next,
      queue: _queue.skip(1).toList(),
    );
  }

  Future<void> seek(Duration to) async {
    if (to < Duration.zero) to = Duration.zero;
    if (_duration > Duration.zero && to > _duration) to = _duration;
    await _player.seek(to);
  }

  /// Lùi 15 giây — nghe podcast muốn nghe lại đoạn vừa rồi.
  Future<void> back15() async {
    final target = _position - const Duration(seconds: 15);
    final clamped = target < Duration.zero ? Duration.zero : target;
    await seek(clamped);
    // Persist vị trí đích ngay, không chờ stream push (tránh ghi vị trí cũ).
    _persistProgress(at: clamped);
  }

  /// Tiến 30 giây — bỏ qua đoạn không cần nghe.
  Future<void> skipForward() async {
    final target = _position + const Duration(seconds: 30);
    final clamped =
        _duration > Duration.zero && target > _duration ? _duration : target;
    await seek(clamped);
    _persistProgress(at: clamped);
  }

  /// Ghi tiến độ vào thư viện (upsert "đang nghe"). Chạy khi tạm dừng, chuyển
  /// tập, hoặc cách quãng trong lúc phát — để thư viện luôn có vị trí mới nhất.
  ///
  /// [at] cho phép ghi vị trí đích khi vừa seek (vì `_position` chưa kịp cập
  /// nhật từ stream); mặc định dùng [_position].
  void _persistProgress({Duration? at}) {
    final lib = _library;
    final p = _podcast;
    final e = _episode;
    if (lib == null || p == null || e == null) return;
    lib.updateListenProgress(
      podcastId: p.id,
      podcastName: p.name,
      artworkUrl: p.artwork.url,
      episode: e,
      position: at ?? _position,
      duration: _duration,
    );
  }

  Future<void> playPause() async {
    if (_state == PlaybackState.error || !hasCurrent) return;
    if (_player.playing) {
      _saveResume(_episode);
      _persistProgress();
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> setSpeed(double speed) async {
    _speed = speed;
    await _player.setSpeed(speed);
    await _prefs.setPlaybackSpeed(speed);
    notifyListeners();
  }

  /// Lưu vị trí phát để lần sau mở app resume được.
  void _saveResume(Episode? e) {
    final p = _podcast;
    if (p == null || e == null) return;
    _prefs.setResumeState({
      'podcastId': p.id,
      'episodeIndex': e.index,
      'positionMs': _position.inMilliseconds,
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _posSub?.cancel();
    _durSub?.cancel();
    _playerStateSub?.cancel();
    _speedSub?.cancel();
    _player.dispose();
    super.dispose();
  }
}
