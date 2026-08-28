import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/episode.dart';
import '../models/podcast.dart';
import '../services/library/library_models.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import '../utils/format.dart';
import 'glass_card.dart';

/// Hàng "Nghe tiếp" — các tập chưa phát xong, bấm để phát lại từ vị trí đã lưu.
/// Dùng cho Home (dọc) và Thư viện. Khi rỗng thì tự co thành không có gì.
class ContinueListening extends StatelessWidget {
  final LibraryStore library;
  final AudioPlayerController player;
  final PodcastBackend backend;

  const ContinueListening({
    super.key,
    required this.library,
    required this.player,
    required this.backend,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: library,
      builder: (context, _) {
        final entries = library.continueListening;
        if (entries.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Nghe tiếp',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            for (final e in entries.take(5))
              _ListeningTile(entry: e, onTap: () => _resume(e)),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }

  Future<void> _resume(ListenEntry e) async {
    // Lấy audioUrl thật từ kênh rồi phát từ vị trí đã lưu.
    final episodes = await backend
        .fetchEpisodes(e.podcastId)
        .then((l) => l.items)
        .catchError((_) => <Episode>[]);
    final target = episodes.where((x) => x.id == e.episodeId).firstOrNull;
    if (target == null) return;
    await player.playEpisode(
      podcast: await backend.fetchPodcast(e.podcastId).catchError(
            (_) => Podcast.unknown,
          ),
      episode: target,
      queue: episodes
          .skip(episodes.indexOf(target) + 1)
          .toList(),
      startAt: e.position,
    );
  }
}

class _ListeningTile extends StatelessWidget {
  final ListenEntry entry;
  final VoidCallback onTap;
  const _ListeningTile({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            _Artwork(url: entry.artworkUrl, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.episodeName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    entry.podcastName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: entry.progress,
                      minHeight: 4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatDuration(entry.position)} / '
                    '${formatDuration(entry.duration)}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            Icon(Icons.play_circle_fill, color: scheme.primary),
          ],
        ),
      ),
    );
  }
}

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
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(Icons.podcasts, color: scheme.onSurfaceVariant),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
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
