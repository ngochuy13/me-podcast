import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/podcast.dart';
import '../pages/detail_page.dart';
import '../services/aggregate/backend_pool.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import 'glass_card.dart';
import 'source_count_badge.dart';

/// Thẻ kênh podcast dùng chung cho Home / Khám phá / Tìm kiếm: bìa + tên +
/// tác giả + số tập. Bấm vào mở trang chi tiết.
class PodcastCard extends StatelessWidget {
  final Podcast podcast;
  final PodcastBackend backend;

  /// Kho backend theo nguồn — thẻ có thể đến từ nguồn khác nguồn đang chọn.
  final BackendPool pool;
  final AudioPlayerController player;
  final LibraryStore? library;

  const PodcastCard({
    super.key,
    required this.podcast,
    required this.backend,
    required this.pool,
    required this.player,
    this.library,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GlassCard(
      clip: true,
      onTap: () => _openDetail(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  width: double.infinity,
                  color: scheme.surfaceContainerHighest,
                  child: podcast.artwork.url == null
                      ? const _FallbackArtwork()
                      : CachedNetworkImage(
                          imageUrl: podcast.artwork.url!,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => const _FallbackArtwork(),
                        ),
                ),
                if (podcast.sourceCount > 1)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: SourceCountBadge(
                      count: podcast.sourceCount,
                      onCover: true,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  podcast.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  podcast.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${podcast.episodeCount} tập',
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: scheme.primary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openDetail(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailPage(
          podcast: podcast,
          backend: pool.of(podcast.sourceId),
          pool: pool,
          player: player,
          library: library,
        ),
      ),
    );
  }
}

class _FallbackArtwork extends StatelessWidget {
  const _FallbackArtwork();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.podcasts, size: 56, color: scheme.onSurfaceVariant),
      ),
    );
  }
}
