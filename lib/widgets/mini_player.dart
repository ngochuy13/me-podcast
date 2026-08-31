import 'package:flutter/material.dart';

import '../services/player/audio_player_controller.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import 'artwork.dart';

/// Thanh mini-player dưới cùng — hiện khi có tập đang phát/dừng. Bấm vào mở
/// màn player; nút play/pause đổi trạng thái tại chỗ.
///
/// Màn rộng có thêm lùi 15s / tiến 30s và cột thời gian; điện thoại hẹp chỉ giữ
/// nút phát để tên tập còn đủ chỗ đọc.
class MiniPlayer extends StatelessWidget {
  final AudioPlayerController controller;
  final VoidCallback onOpenPlayer;

  const MiniPlayer({
    super.key,
    required this.controller,
    required this.onOpenPlayer,
  });

  /// Dưới ngưỡng này thì bỏ nút tua và cột thời gian.
  static const double _compactWidth = 420;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final episode = controller.episode;
        if (episode == null) return const SizedBox.shrink();

        final podcast = controller.podcast;
        final isPlaying = controller.isPlaying;
        final isLoading = controller.state == PlaybackState.loading;
        final hasError = controller.state == PlaybackState.error;
        final scheme = Theme.of(context).colorScheme;
        final palette = context.palette;
        final wide = MediaQuery.sizeOf(context).width >= _compactWidth;

        final progress = controller.duration.inMilliseconds == 0
            ? 0.0
            : (controller.position.inMilliseconds /
                      controller.duration.inMilliseconds)
                  .clamp(0.0, 1.0);

        return Material(
          color: scheme.surfaceContainerHigh,
          elevation: 6,
          child: Semantics(
            // Gộp cả thanh thành một mục "mở màn phát"; các nút bên trong vẫn
            // giữ semantics riêng của IconButton.
            container: true,
            label: 'Đang phát ${episode.name}',
            child: InkWell(
              onTap: onOpenPlayer,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Artwork(url: podcast?.artwork.url, size: 44),
                          const SizedBox(width: AppSpace.normal + 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  episode.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  // Lỗi phát thì nói ngay ở đây — người dùng
                                  // thường không mở màn player để tự đoán vì
                                  // sao nút phát không ăn.
                                  hasError
                                      ? (controller.errorMessage ??
                                            'Không phát được tập này')
                                      : (podcast?.name ?? ''),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: hasError
                                            ? scheme.error
                                            : palette.textSecondary,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          if (wide && !hasError) ...[
                            Text(
                              '${formatDuration(controller.position)}'
                              ' / ${formatDuration(controller.duration)}',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: palette.textFaint),
                            ),
                            const SizedBox(width: AppSpace.normal),
                            IconButton(
                              tooltip: 'Lùi 15 giây',
                              visualDensity: VisualDensity.compact,
                              onPressed: isLoading ? null : controller.back15,
                              icon: const Icon(Icons.replay_rounded),
                            ),
                            IconButton(
                              tooltip: 'Tiến 30 giây',
                              visualDensity: VisualDensity.compact,
                              onPressed: isLoading
                                  ? null
                                  : controller.skipForward,
                              icon: const Icon(Icons.forward_30),
                            ),
                          ],
                          const SizedBox(width: AppSpace.tight),
                          IconButton(
                            tooltip: hasError
                                ? 'Thử phát lại'
                                : isPlaying
                                ? 'Tạm dừng'
                                : 'Phát',
                            // Ở trạng thái lỗi, playPause() không làm gì cả —
                            // đổi nút thành "thử lại" để không có nút chết.
                            onPressed: isLoading
                                ? null
                                : hasError
                                ? controller.retry
                                : controller.playPause,
                            icon: isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    hasError
                                        ? Icons.refresh_rounded
                                        : isPlaying
                                        ? Icons.pause_circle_filled
                                        : Icons.play_circle_fill,
                                    size: 38,
                                    color: hasError
                                        ? scheme.error
                                        : scheme.primary,
                                  ),
                          ),
                          // Đóng hẳn lượt nghe. Có audio_service rồi thì thông
                          // báo bám lại cả khi tạm dừng — không có nút này thì
                          // cách duy nhất để dẹp nó là gỡ app.
                          IconButton(
                            tooltip: 'Đóng trình phát',
                            visualDensity: VisualDensity.compact,
                            onPressed: controller.stop,
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: 3,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 3,
                            backgroundColor: palette.accentWash,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
