import 'package:flutter/material.dart';

import '../models/episode.dart';
import '../models/podcast.dart';
import '../services/download/download_service.dart';

/// Nút tải một tập: idle = tải xuống, downloading = tiến trình + huỷ,
/// done = gỡ (đã tải). Lắng nghe [DownloadService.maybe] — dùng singleton nên
/// widget tự lấy service, không cần truyền qua constructor (mọi nơi hoạt động
/// trong app đều có service từ splash).
class DownloadAction extends StatelessWidget {
  final Podcast podcast;
  final Episode episode;

  /// Kiểu hiển thị: icon thu gọn (trailing của tile / appbar) hay nút full.
  final bool compact;

  const DownloadAction({
    super.key,
    required this.podcast,
    required this.episode,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final service = DownloadService.maybe;
    if (service == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final status = service.statusOf(episode.id);
        final scheme = Theme.of(context).colorScheme;
        switch (status) {
          case DownloadStatus.idle:
            if (compact) {
              return IconButton(
                tooltip: 'Tải xuống để nghe offline',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.download_outlined,
                  color: scheme.onSurfaceVariant,
                ),
                onPressed: () =>
                    service.download(podcast: podcast, episode: episode),
              );
            }
            return FilledButton.tonalIcon(
              onPressed: () =>
                  service.download(podcast: podcast, episode: episode),
              icon: const Icon(Icons.download_outlined, size: 18),
              label: const Text('Tải xuống'),
            );
          case DownloadStatus.downloading:
            final ad = service.active.values
                .where((a) => a.episode.id == episode.id)
                .firstOrNull;
            final progress = ad?.progress ?? 0;
            if (compact) {
              return IconButton(
                tooltip:
                    'Đang tải ${(progress * 100).toStringAsFixed(0)}% — bấm để huỷ',
                visualDensity: VisualDensity.compact,
                icon: SizedBox(
                  width: 20,
                  height: 20,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 2.5,
                      ),
                      const Center(child: Icon(Icons.close, size: 12)),
                    ],
                  ),
                ),
                onPressed: () => service.cancel(episode.id),
              );
            }
            return OutlinedButton.icon(
              onPressed: () => service.cancel(episode.id),
              icon: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 2,
                ),
              ),
              label: Text('Đang tải ${(progress * 100).toStringAsFixed(0)}%'),
            );
          case DownloadStatus.done:
            if (compact) {
              return IconButton(
                tooltip: 'Đã tải — bấm để gỡ',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.download_done, color: Colors.green),
                onPressed: () => service.delete(episode.id),
              );
            }
            return OutlinedButton.icon(
              onPressed: () => service.delete(episode.id),
              icon: const Icon(
                Icons.download_done,
                size: 18,
                color: Colors.green,
              ),
              label: const Text('Đã tải'),
            );
          case DownloadStatus.error:
            return const SizedBox.shrink();
        }
      },
    );
  }
}
