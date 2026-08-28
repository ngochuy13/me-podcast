import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/episode.dart';
import '../models/podcast.dart';
import '../services/library/library_store.dart';
import '../services/podcast_backend.dart';
import '../services/player/audio_player_controller.dart';
import '../utils/format.dart';
import '../widgets/download_action.dart';
import 'player_page.dart';

/// Trang chi tiết kênh podcast: header (bìa, mô tả) + danh sách tập.
/// Nút "Phát" chạy toàn bộ danh sách làm hàng đợi.
class DetailPage extends StatefulWidget {
  final Podcast podcast;
  final PodcastBackend backend;
  final AudioPlayerController player;
  final LibraryStore? library;

  const DetailPage({
    super.key,
    required this.podcast,
    required this.backend,
    required this.player,
    this.library,
  });

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  late Future<List<Episode>> _future;
  List<Episode> _cached = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = widget.backend
        .fetchEpisodes(widget.podcast.id)
        .then((list) {
          _cached = list.items;
          return list.items;
        })
        .catchError((_) => <Episode>[]);
  }

  Future<void> _playAll(List<Episode> episodes) async {
    final first = episodes.firstOrNull;
    if (first == null) return;
    await _playOne(first, episodes);
  }

  Future<void> _playOne(Episode e, List<Episode> all) async {
    final idx = all.indexWhere((x) => x.id == e.id);
    await widget.player.playEpisode(
      podcast: widget.podcast,
      episode: e,
      queue: all.skip(idx + 1).toList(),
    );
    if (mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PlayerPage(
            player: widget.player,
            library: widget.library,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.podcast;
    final library = widget.library;
    return Scaffold(
      appBar: AppBar(
        title: Text(p.name),
        actions: [
          if (library != null)
            ListenableBuilder(
              listenable: Listenable.merge([library]),
              builder: (context, _) {
                final saved = library.isChannelSaved(p.id);
                return IconButton(
                  tooltip: saved ? 'Bỏ lưu kênh' : 'Lưu kênh',
                  icon: Icon(
                    saved ? Icons.bookmark : Icons.bookmark_outline,
                  ),
                  onPressed: () => library.toggleChannelSaved(p),
                );
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Header(podcast: p),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _playAll(_cached),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Phát tất cả'),
          ),
          const SizedBox(height: 16),
          Text(
            'Tập phát hành',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<Episode>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final episodes = snap.data ?? const [];
              if (episodes.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('Chưa có tập nào')),
                );
              }
              return Column(
                children: [
                  for (final e in episodes)
                    _EpisodeTile(
                      episode: e,
                      library: widget.library,
                      podcast: widget.podcast,
                      onTap: () => _playOne(e, episodes),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Header chi tiết kênh.
class _Header extends StatelessWidget {
  final Podcast podcast;
  const _Header({required this.podcast});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = podcast;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 120,
            height: 120,
            child: p.artwork.url == null
                ? Container(
                    color: scheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.podcasts,
                      size: 48,
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                : CachedNetworkImage(
                    imageUrl: p.artwork.url!,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => Container(
                      color: scheme.surfaceContainerHighest,
                      child: Icon(
                        Icons.podcasts,
                        size: 48,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.name,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                p.author,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final g in p.genres.take(3))
                    Chip(
                      label: Text(g),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize:
                          MaterialTapTargetSize.shrinkWrap,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Một dòng tập trong danh sách — bấm phát, nút tải + bookmark bên phải.
class _EpisodeTile extends StatelessWidget {
  final Episode episode;
  final Podcast podcast;
  final LibraryStore? library;
  final VoidCallback onTap;
  const _EpisodeTile({
    required this.episode,
    required this.podcast,
    required this.library,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lib = library;
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: scheme.surfaceContainerHighest,
        child: Icon(
          Icons.play_arrow,
          color: scheme.primary,
        ),
      ),
      title: Text(episode.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          if (episode.duration > Duration.zero)
            formatDuration(episode.duration),
          if (episode.publishedAt != null)
            formatDate(episode.publishedAt),
        ].where((s) => s.isNotEmpty).join(' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DownloadAction(podcast: podcast, episode: episode, compact: true),
          if (lib != null)
            ListenableBuilder(
              listenable: lib,
              builder: (context, _) {
                final saved = lib.isEpisodeSaved(episode.id);
                return IconButton(
                  tooltip: saved ? 'Bỏ lưu tập' : 'Lưu tập',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    saved ? Icons.bookmark : Icons.bookmark_outline,
                    color: saved ? Colors.redAccent : scheme.onSurfaceVariant,
                  ),
                  onPressed: () =>
                      lib.toggleEpisodeSaved(podcast: podcast, episode: episode),
                );
              },
            ),
        ],
      ),
    );
  }
}
