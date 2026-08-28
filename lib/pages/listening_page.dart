import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/podcast.dart';
import '../services/library/library_models.dart';
import '../services/library/library_store.dart';
import '../services/podcast_backend.dart';
import '../services/player/audio_player_controller.dart';
import '../utils/format.dart';
import '../widgets/continue_listening.dart';
import 'detail_page.dart';
import 'player_page.dart';

/// Tab "Đang nghe" — "nghe tiếp", kênh đã lưu, tập đã lưu. Mô phỏng tab "Đang
/// đọc" của me-truyen-chu: mở lại thì revalidate ngầm để thấy thứ vừa phát mới.
class ListeningPage extends StatefulWidget {
  final PodcastBackend backend;
  final AudioPlayerController player;
  final LibraryStore library;
  final ValueNotifier<int> refreshTrigger;
  const ListeningPage({
    super.key,
    required this.backend,
    required this.player,
    required this.library,
    required this.refreshTrigger,
  });

  @override
  State<ListeningPage> createState() => _ListeningPageState();
}

class _ListeningPageState extends State<ListeningPage> {
  @override
  void initState() {
    super.initState();
    // Mở lại tab -> cập nhật lại trạng thái đang nghe (đã là ChangeNotifier
    // nên UI tự lắng nghe; trigger chỉ để báo "tab vừa được chọn lại").
    widget.refreshTrigger.addListener(_onRefresh);
  }

  void _onRefresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.refreshTrigger.removeListener(_onRefresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Đang nghe')),
      body: ListenableBuilder(
        listenable: widget.library,
        builder: (context, _) {
          final library = widget.library;
          final player = widget.player;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ContinueListening(
                library: library,
                player: player,
                backend: widget.backend,
              ),
              const SizedBox(height: 8),
              if (library.savedChannelIds.isNotEmpty) ...[
                const _SectionTitle('Kênh đã lưu'),
                for (final id in library.savedChannelIds)
                  _SavedChannelTile(
                    id: id,
                    backend: widget.backend,
                    player: player,
                    library: library,
                  ),
                const SizedBox(height: 8),
              ],
              if (library.savedEpisodes.isNotEmpty) ...[
                const _SectionTitle('Tập đã lưu'),
                for (final s in library.savedEpisodes)
                  _SavedEpisodeTile(
                    saved: s,
                    player: player,
                    library: library,
                  ),
              ],
              if (library.savedChannelIds.isEmpty &&
                  library.savedEpisodes.isEmpty)
                const _EmptyLibrary(),
            ],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Kênh đã lưu — bấm mở chi tiết, nút gỡ bỏ lưu.
class _SavedChannelTile extends StatelessWidget {
  final String id;
  final PodcastBackend backend;
  final AudioPlayerController player;
  final LibraryStore library;
  const _SavedChannelTile({
    required this.id,
    required this.backend,
    required this.player,
    required this.library,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Podcast>(
      future: backend.fetchPodcast(id),
      builder: (context, snap) {
        final p = snap.data;
        if (p == null || p.id.isEmpty) return const SizedBox.shrink();
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: _Artwork(url: p.artwork.url, size: 48),
          title: Text(p.name),
          subtitle: Text('${p.episodeCount} tập'),
          trailing: IconButton(
            icon: const Icon(Icons.bookmark, color: Colors.redAccent),
            tooltip: 'Bỏ lưu kênh',
            onPressed: () => library.toggleChannelSaved(p),
          ),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => DetailPage(
                podcast: p,
                backend: backend,
                player: player,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Tập đã lưu — bấm phát, nút gỡ bỏ lưu.
class _SavedEpisodeTile extends StatelessWidget {
  final SavedEpisode saved;
  final AudioPlayerController player;
  final LibraryStore library;
  const _SavedEpisodeTile({
    required this.saved,
    required this.player,
    required this.library,
  });

  @override
  Widget build(BuildContext context) {
    final e = saved.episode;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: _Artwork(url: saved.artworkUrl, size: 48),
      title: Text(e.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        e.duration > Duration.zero
            ? '${saved.podcastName} · ${formatDuration(e.duration)}'
            : saved.podcastName,
      ),
      trailing: IconButton(
        icon: const Icon(Icons.bookmark, color: Colors.redAccent),
        tooltip: 'Bỏ lưu tập',
        onPressed: () => library.toggleEpisodeSaved(
          podcast: Podcast(
            id: saved.podcastId,
            name: saved.podcastName,
            slug: saved.podcastId,
            author: '',
            description: '',
            episodeCount: 0,
            artwork: PodcastArtwork(url: saved.artworkUrl),
          ),
          episode: e,
        ),
      ),
      onTap: () => _play(context),
    );
  }

  Future<void> _play(BuildContext context) async {
    final podcast = Podcast(
      id: saved.podcastId,
      name: saved.podcastName,
      slug: saved.podcastId,
      author: '',
      description: '',
      episodeCount: 0,
      artwork: PodcastArtwork(url: saved.artworkUrl),
    );
    await player.playEpisode(podcast: podcast, episode: saved.episode);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerPage(player: player, library: library),
      ),
    );
  }
}

/// Trạng thái rỗng cho Thư viện.
class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Icon(
            Icons.library_music_outlined,
            size: 56,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          const Text('Thư viện còn trống'),
          const SizedBox(height: 4),
          Text(
            'Lưu kênh và tập bạn yêu thích để nghe lại nhanh hơn.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

/// Bìa kênh/tập nhỏ.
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
