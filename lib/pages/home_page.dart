import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/podcast.dart';
import '../services/podcast_backend.dart';
import '../services/player/audio_player_controller.dart';
import '../widgets/glass_card.dart';
import 'detail_page.dart';

/// Trang chủ — lưới kênh podcast mới cập nhật.
class HomePage extends StatefulWidget {
  final PodcastBackend backend;
  final AudioPlayerController player;
  const HomePage({
    super.key,
    required this.backend,
    required this.player,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<List<Podcast>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = widget.backend
        .fetchFresh()
        .then((list) => list.items)
        .catchError((_) => <Podcast>[]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.podcasts, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            const Text('Mê Podcast'),
          ],
        ),
      ),
      body: FutureBuilder<List<Podcast>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const _HomeSkeleton();
          }
          final podcasts = snap.data ?? const [];
          return RefreshIndicator(
            onRefresh: () async {
              setState(_load);
              await _future;
            },
            child: GridView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 320,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 0.78,
              ),
              itemCount: podcasts.length,
              itemBuilder: (context, i) => _PodcastCard(
                podcast: podcasts[i],
                backend: widget.backend,
                player: widget.player,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Thẻ kênh podcast: bìa + tên + tác giả + số tập.
class _PodcastCard extends StatelessWidget {
  final Podcast podcast;
  final PodcastBackend backend;
  final AudioPlayerController player;
  const _PodcastCard({
    required this.podcast,
    required this.backend,
    required this.player,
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
            child: Container(
              width: double.infinity,
              color: scheme.surfaceContainerHighest,
              child: podcast.artwork.url == null
                  ? const _FallbackArtwork()
                  : CachedNetworkImage(
                      imageUrl: podcast.artwork.url!,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) =>
                          const _FallbackArtwork(),
                    ),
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
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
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
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                      ),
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
          backend: backend,
          player: player,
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

/// Khung chờ cho home.
class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 320,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.78,
      ),
      itemCount: 8,
      itemBuilder: (_, i) => Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
