import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../models/podcast.dart';
import '../../models/episode.dart';
import '../prefs.dart';

/// Trạng thái phát đang hiển thị ra UI.
enum PlaybackState { idle, loading, playing, paused, error }

/// Điều khiển phát audio. Là singleton — sống xuyên các màn hình để mini-player
/// và màn player dùng chung đúng một trạng thái.
///
/// Quan sát bằng [addListener] (ChangeNotifier).
class AudioPlayerController extends ChangeNotifier {
  AudioPlayerController(this._prefs) {
    _init();
  }

  factory AudioPlayerController.instance(Prefs prefs) =>
      AudioPlayerController(prefs);

  final Prefs _prefs;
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
  Future<void> _onCompleted() async {
    final current = _episode;
    if (current == null) return;
    _saveResume(current);
    final idx = _indexOf(current);
    if (idx == null || idx + 1 >= _queue.length) return;
    // Queue còn tập kế — chạy tiếp. `playEpisode` tự lo race/seq.
    unawaited(
      playEpisode(
        podcast: _podcast ?? Podcast.unknown,
        episode: _queue[idx + 1],
        queue: _queue.skip(idx + 2).toList(),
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

    // Đang nạp sẵn đúng tập này (và không nhảy vị trí) -> chỉ cần play, không
    // reload. Tránh giật tiếng khi người dùng chạm lại tập đang phát.
    if (_loadedEpisodeId == episode.id &&
        _loadedUrl == episode.audioUrl &&
        (startAt == null || startAt <= Duration.zero)) {
      await _player.play();
      return;
    }

    _state = PlaybackState.loading;
    notifyListeners();
    try {
      await _player.setUrl(episode.audioUrl);
      if (!_isCurrentRequest(seq)) return;
      _loadedUrl = episode.audioUrl;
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

  /// Chuyển sang tập kế tiếp trong queue.
  Future<void> skipNext() async {
    final current = _episode;
    final idx = _indexOf(current);
    if (idx == null || idx + 1 >= _queue.length) return;
    final e = _queue[idx + 1];
    await playEpisode(
      podcast: _podcast ?? Podcast.unknown,
      episode: e,
      queue: _queue.skip(idx + 2).toList(),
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
    await seek(target < Duration.zero ? Duration.zero : target);
  }

  Future<void> playPause() async {
    if (_state == PlaybackState.error || !hasCurrent) return;
    if (_player.playing) {
      _saveResume(_episode);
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

  int? _indexOf(Episode? e) {
    if (e == null) return null;
    for (var i = 0; i < _queue.length; i++) {
      if (_queue[i].id == e.id) return i;
    }
    return null;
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
