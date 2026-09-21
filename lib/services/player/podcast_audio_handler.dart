import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// Cầu nối giữa [AudioPlayer] và hệ điều hành: thông báo phát nhạc trên
/// Android, màn hình khoá / Control Center trên iOS, nút trên tai nghe.
///
/// **Vì sao phải có:** `just_audio` một mình thì tiếng tắt ngay khi app bị đẩy
/// xuống nền — Android thu hồi tiến trình không có foreground service. Podcast
/// mà không nghe được lúc khoá màn hình thì coi như không dùng được. Lớp này
/// dựng foreground service đó và vẽ khay điều khiển.
///
/// **Ai là não:** vẫn là `AudioPlayerController`. Ở đây chỉ cầm [player] và
/// **chuyển tiếp** lệnh từ hệ điều hành về controller qua các callback
/// [onSkipNext]/[onRewind]/[onFastForward] — controller mới biết queue tập kế,
/// mới ghi được tiến độ vào thư viện. Nếu tự xử ở đây thì bấm nút trên màn hình
/// khoá sẽ không lưu chỗ nghe dở, mà bấm trong app thì có: đúng loại lỗi lệch
/// trạng thái khó tìm nhất.
class PodcastAudioHandler extends BaseAudioHandler with SeekHandler {
  PodcastAudioHandler._() {
    player.playbackEventStream.listen(_broadcast, onError: (_) {});
  }

  /// Máy phát dùng chung: controller phát bằng đúng instance này, nên trạng thái
  /// trong app và trên khay thông báo không thể lệch nhau.
  final AudioPlayer player = AudioPlayer();

  /// Hệ điều hành xin sang tập kế (nút ⏭ / tai nghe bấm 2 lần).
  Future<void> Function()? onSkipNext;

  /// Nút lùi trên khay — controller lùi 15 giây *và* ghi tiến độ.
  Future<void> Function()? onRewind;

  /// Nút tiến trên khay — controller tiến 30 giây *và* ghi tiến độ.
  Future<void> Function()? onFastForward;

  /// Nút play/pause — đi qua controller để lượt tạm dừng cũng lưu chỗ nghe dở.
  Future<void> Function()? onPlayPause;

  /// Người dùng gạt bỏ thông báo / bấm dừng ngoài khay. Phải báo về controller,
  /// không thì app vẫn còn thanh mini-player của một tập đã tắt tiếng.
  Future<void> Function()? onStop;

  /// Dựng handler và (nếu nền tảng có hỗ trợ) bật foreground service.
  ///
  /// Chỉ Android/iOS/macOS mới có khay điều khiển thật; Windows, Linux và web
  /// gọi [AudioService.init] là ném. Nên ở đó ta trả về handler trần: app vẫn
  /// phát bình thường, chỉ là không có gì để vẽ ra ngoài — vốn cũng đúng, vì
  /// desktop không đẩy app xuống nền rồi giết tiến trình.
  static Future<PodcastAudioHandler> create() async {
    final handler = PodcastAudioHandler._();
    if (!_hasSystemControls) return handler;
    try {
      return await AudioService.init(
        builder: () => handler,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'ai.autonomous.mepodcast.audio',
          androidNotificationChannelName: 'Đang phát',
          androidNotificationChannelDescription:
              'Điều khiển tập podcast đang nghe',
          // Thông báo bám theo lượt phát: dừng hẳn thì tự biến mất, còn tạm
          // dừng thì ở lại để bấm phát tiếp — người ta pause để nghe người khác
          // nói một câu, không phải để đóng app.
          androidStopForegroundOnPause: true,
          // Tua bằng cách kéo thanh trong thông báo — podcast dài, không có
          // thanh này thì muốn nhảy 20 phút phải mở app.
          androidNotificationOngoing: false,
        ),
      );
    } catch (e) {
      // Không dựng được service (thiếu khai báo trong manifest, máy lạ) thì
      // thà nghe được trong app còn hơn không mở nổi app.
      debugPrint('Không bật được điều khiển hệ thống: $e');
      return handler;
    }
  }

  static bool get _hasSystemControls {
    if (kIsWeb) return false;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      _ => false,
    };
  }

  /// Đưa tập đang phát lên khay: tên tập, tên kênh, ảnh bìa, thời lượng.
  void setNowPlaying({
    required String id,
    required String title,
    required String album,
    String? artUrl,
    Duration? duration,
  }) {
    mediaItem.add(
      MediaItem(
        id: id,
        title: title,
        album: album,
        // Ảnh bìa http mới hiện được; file cục bộ của tập đã tải thì không có
        // ảnh riêng, để trống còn hơn đưa đường dẫn hệ thống không đọc nổi.
        artUri: (artUrl != null && artUrl.startsWith('http'))
            ? Uri.tryParse(artUrl)
            : null,
        duration: duration,
      ),
    );
  }

  /// Cập nhật thời lượng khi `just_audio` đọc xong metadata — lúc bắt đầu phát
  /// thường chưa biết, mà thanh tua trên khay cần số này mới kéo được.
  void updateDuration(Duration duration) {
    final current = mediaItem.value;
    if (current == null || current.duration == duration) return;
    mediaItem.add(current.copyWith(duration: duration));
  }

  /// Xoá khay khi không còn gì đang phát.
  void clearNowPlaying() => mediaItem.add(null);

  // ----- Lệnh từ hệ điều hành -----

  @override
  Future<void> play() async {
    final hook = onPlayPause;
    if (hook != null && !player.playing) return hook();
    await player.play();
  }

  @override
  Future<void> pause() async {
    final hook = onPlayPause;
    if (hook != null && player.playing) return hook();
    await player.pause();
  }

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> stop() async {
    final hook = onStop;
    if (hook != null) {
      // Controller lo lưu chỗ nghe dở rồi mới gọi ngược [clearNowPlaying].
      await hook();
    } else {
      await player.stop();
      clearNowPlaying();
    }
    await super.stop();
  }

  @override
  Future<void> skipToNext() async => onSkipNext?.call();

  @override
  Future<void> rewind() async =>
      onRewind?.call() ?? seek(_shift(-const Duration(seconds: 15)));

  @override
  Future<void> fastForward() async =>
      onFastForward?.call() ?? seek(_shift(const Duration(seconds: 30)));

  @override
  Future<void> setSpeed(double speed) => player.setSpeed(speed);

  Duration _shift(Duration by) {
    final target = player.position + by;
    if (target < Duration.zero) return Duration.zero;
    final total = player.duration;
    if (total != null && target > total) return total;
    return target;
  }

  /// Dịch trạng thái `just_audio` sang thứ khay thông báo hiểu được.
  void _broadcast(PlaybackEvent event) {
    final playing = player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        // Thứ tự nút trên khay Android: lùi 15 - play/pause - tiến 30 - tập kế.
        // Podcast nghe theo tập dài nên tua quan trọng hơn "bài trước".
        controls: [
          MediaControl.rewind,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.fastForward,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        // Ba nút hiện ở thông báo thu gọn (Android chỉ cho 3).
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: event.currentIndex,
      ),
    );
  }
}
