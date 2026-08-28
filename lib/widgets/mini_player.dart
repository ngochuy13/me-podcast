import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/player/audio_player_controller.dart';
import '../utils/format.dart';

/// Thanh mini-player dưới cùng — hiện khi có tập đang phát/dừng. Bấm vào mở
/// màn player, nút play/pause chuyển trạng thái, kéo seek nhanh.
class MiniPlayer extends StatelessWidget {
  final AudioPlayerController controller;
  final VoidCallback onOpenPlayer;

  const MiniPlayer({
    super.key,
    required this.controller,
    required this.onOpenPlayer,
  });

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
        final scheme = Theme.of(context).colorScheme;

        final progress = controller.duration.inMilliseconds == 0
            ? 0.0
            : (controller.position.inMilliseconds /
                      controller.duration.inMilliseconds)
                  .clamp(0.0, 1.0);

        return Material(
          color: scheme.surfaceContainerHigh,
          elevation: 6,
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
                        _Artwork(url: podcast?.artwork.url, size: 44),
                        const SizedBox(width: 12),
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
                                podcast?.name ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        // Vị trí hiện tại / tổng.
                        Text(
                          '${formatDuration(controller.position)}'
                          ' / ${formatDuration(controller.duration)}',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: isPlaying ? 'Tạm dừng' : 'Phát',
                          onPressed: isLoading
                              ? null
                              : () => controller.playPause(),
                          icon: isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  isPlaying
                                      ? Icons.pause_circle_filled
                                      : Icons.play_circle_fill,
                                  size: 38,
                                  color: scheme.primary,
                                ),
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
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Bìa kênh nhỏ với fallback icon.
class _Artwork extends StatelessWidget {
  final String? url;
  final double size;
  const _Artwork({required this.url, required this.size});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (url == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(Icons.podcasts, color: scheme.onSurfaceVariant),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: CachedNetworkImage(
        imageUrl: url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorWidget: (_, _, _) => Container(
          color: scheme.surfaceContainerHighest,
          child: Icon(Icons.podcasts, color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
