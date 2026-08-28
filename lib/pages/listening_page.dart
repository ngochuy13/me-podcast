import 'package:flutter/material.dart';

import '../models/podcast.dart';
import '../services/library/library_models.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import '../widgets/artwork.dart';
import '../widgets/continue_listening.dart';
import '../widgets/section_header.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_views.dart';
import 'detail_page.dart';
import 'player_page.dart';

/// Tab "Đang nghe" — "nghe tiếp", kênh đã lưu, tập đã lưu. Mô phỏng tab "Đang
/// đọc" của me-truyen-chu: mở lại thì revalidate ngầm để thấy thứ vừa phát mới.
class ListeningPage extends StatefulWidget {
  final PodcastBackend backend;
  final AudioPlayerController player;
  final LibraryStore library;
  final ValueNotifier<int> refreshTrigger;

  /// Chuyển về tab Khám phá — dùng cho lối ra ở trạng thái thư viện trống.
  final VoidCallback? onExplore;

  const ListeningPage({
    super.key,
    required this.backend,
    required this.player,
    required this.library,
    required this.refreshTrigger,
    this.onExplore,
  });

  @override
  State<ListeningPage> createState() => _ListeningPageState();
}

class _ListeningPageState extends State<ListeningPage> {
  /// Kênh đã lưu, nạp **một lần** theo danh sách id.
  ///
  /// Bản trước gọi `fetchPodcast` ngay trong `build` của mỗi dòng: thư viện là
  /// ChangeNotifier và bắn thông báo mỗi lần tiến độ nghe nhích, nên mỗi giây
  /// nghe lại kéo lại toàn bộ kênh đã lưu. Ở đây nạp theo id và giữ trong map.
  final Map<String, Podcast> _channels = {};

  /// Các id nạp hỏng — hiện dòng "không tải được" kèm nút thử lại, thay vì biến
  /// mất im lặng để lại cái tiêu đề trống trơn.
  final Set<String> _failed = {};

  bool _loadingChannels = false;

  @override
  void initState() {
    super.initState();
    // Mở lại tab -> cập nhật lại trạng thái đang nghe.
    widget.refreshTrigger.addListener(_onRefresh);
    widget.library.addListener(_onLibraryChanged);
    _syncChannels();
  }

  @override
  void dispose() {
    widget.refreshTrigger.removeListener(_onRefresh);
    widget.library.removeListener(_onLibraryChanged);
    super.dispose();
  }

  void _onRefresh() {
    if (!mounted) return;
    _channels.clear();
    _failed.clear();
    _syncChannels();
  }

  /// Chỉ nạp phần **thiếu**: lưu thêm một kênh không được kéo lại cả danh sách.
  void _onLibraryChanged() {
    if (mounted) _syncChannels();
  }

  Future<void> _syncChannels() async {
    final ids = widget.library.savedChannelIds
        .where((id) => !_channels.containsKey(id) && !_failed.contains(id))
        .toList();
    // Không thiếu gì thì thôi — hàm này bị gọi lại mỗi khi tiến độ nghe nhích,
    // setState ở đây sẽ dựng lại cả trang một cách vô ích (ListenableBuilder đã
    // lo phần cập nhật rồi).
    if (ids.isEmpty) return;
    setState(() => _loadingChannels = true);
    for (final id in ids) {
      try {
        final p = await widget.backend.fetchPodcast(id);
        if (!mounted) return;
        _channels[id] = p;
      } catch (_) {
        if (!mounted) return;
        _failed.add(id);
      }
    }
    if (!mounted) return;
    setState(() => _loadingChannels = false);
  }

  void _retryChannel(String id) {
    setState(() => _failed.remove(id));
    _syncChannels();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đang nghe'),
        actions: [
          if (widget.library.continueListening.isNotEmpty)
            IconButton(
              tooltip: 'Xoá lịch sử nghe',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: _confirmClearHistory,
            ),
        ],
      ),
      body: ContentWidth(
        maxWidth: 900,
        child: ListenableBuilder(
          listenable: widget.library,
          builder: (context, _) => _body(),
        ),
      ),
    );
  }

  Future<void> _confirmClearHistory() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xoá lịch sử nghe?'),
        content: const Text(
          'Toàn bộ mục "Nghe tiếp" sẽ bị xoá. Kênh và tập đã lưu vẫn giữ nguyên.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok == true) await widget.library.clearHistory();
  }

  Widget _body() {
    final library = widget.library;
    final savedIds = library.savedChannelIds;
    final savedEpisodes = library.savedEpisodes;
    final nothingSaved =
        savedIds.isEmpty &&
        savedEpisodes.isEmpty &&
        library.continueListening.isEmpty;

    if (nothingSaved) return _EmptyLibrary(onExplore: widget.onExplore);

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.loose),
      children: [
        ContinueListening(
          library: library,
          player: widget.player,
          backend: widget.backend,
          max: 8,
        ),
        if (savedIds.isNotEmpty) ...[
          SectionHeader(
            title: 'Kênh đã lưu',
            trailingText: '${savedIds.length}',
          ),
          for (final id in savedIds) _savedChannelRow(id),
        ],
        if (savedEpisodes.isNotEmpty) ...[
          SectionHeader(
            title: 'Tập đã lưu',
            trailingText: '${savedEpisodes.length}',
          ),
          for (final s in savedEpisodes)
            _SavedEpisodeTile(
              saved: s,
              player: widget.player,
              library: library,
            ),
        ],
        const SizedBox(height: AppSpace.section),
      ],
    );
  }

  Widget _savedChannelRow(String id) {
    final p = _channels[id];
    if (p != null) {
      return _SavedChannelTile(
        podcast: p,
        backend: widget.backend,
        player: widget.player,
        library: widget.library,
      );
    }
    if (_failed.contains(id)) {
      return _FailedChannelTile(
        onRetry: () => _retryChannel(id),
        // Bỏ lưu chỉ cần đúng id — kênh không tải được nên không có gì khác
        // để dựng lại.
        onForget: () => widget.library.toggleChannelSaved(
          Podcast(
            id: id,
            name: '',
            slug: id,
            description: '',
            author: '',
            episodeCount: 0,
            artwork: const PodcastArtwork(),
          ),
        ),
      );
    }
    // Chưa nạp xong: khung xương đúng dáng dòng thật.
    return _loadingChannels
        ? const EpisodeTileSkeleton()
        : const SizedBox.shrink();
  }
}

/// Kênh đã lưu — bấm mở chi tiết, nút gỡ bỏ lưu.
class _SavedChannelTile extends StatelessWidget {
  final Podcast podcast;
  final PodcastBackend backend;
  final AudioPlayerController player;
  final LibraryStore library;
  const _SavedChannelTile({
    required this.podcast,
    required this.backend,
    required this.player,
    required this.library,
  });

  @override
  Widget build(BuildContext context) {
    final p = podcast;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Artwork(url: p.artwork.url, size: 48),
      title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          if (p.episodeCount > 0) '${p.episodeCount} tập',
          if (p.author.isNotEmpty) p.author,
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: IconButton(
        icon: const Icon(Icons.bookmark),
        color: context.palette.accentOnSurface,
        tooltip: 'Bỏ lưu kênh',
        onPressed: () => library.toggleChannelSaved(p),
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DetailPage(
            podcast: p,
            backend: backend,
            player: player,
            library: library,
          ),
        ),
      ),
    );
  }
}

/// Kênh đã lưu nhưng nguồn không trả về được — vẫn hiện dòng, kèm lối ra.
class _FailedChannelTile extends StatelessWidget {
  final VoidCallback onRetry;
  final VoidCallback onForget;
  const _FailedChannelTile({required this.onRetry, required this.onForget});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: palette.cardBg,
          borderRadius: BorderRadius.circular(AppCard.insetRadius),
        ),
        child: Icon(Icons.cloud_off_rounded, color: palette.warn, size: 20),
      ),
      title: const Text('Không tải được kênh này'),
      subtitle: Text(
        'Nguồn không phản hồi hoặc feed đã đổi.',
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: palette.textFaint),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Thử lại',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: onRetry,
          ),
          IconButton(
            tooltip: 'Bỏ lưu',
            icon: const Icon(Icons.bookmark_remove_outlined),
            onPressed: onForget,
          ),
        ],
      ),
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

  /// Kênh "mỏng" dựng lại từ bản ghi đã lưu — đủ cho màn phát và nút bỏ lưu.
  Podcast get _podcast => Podcast(
    id: saved.podcastId,
    name: saved.podcastName,
    slug: saved.podcastId,
    author: '',
    description: '',
    episodeCount: 0,
    artwork: PodcastArtwork(url: saved.artworkUrl),
  );

  @override
  Widget build(BuildContext context) {
    final e = saved.episode;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Artwork(url: saved.artworkUrl, size: 48),
      title: Text(e.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        e.duration > Duration.zero
            ? '${saved.podcastName} · ${formatDuration(e.duration)}'
            : saved.podcastName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: IconButton(
        icon: const Icon(Icons.bookmark),
        color: context.palette.accentOnSurface,
        tooltip: 'Bỏ lưu tập',
        onPressed: () =>
            library.toggleEpisodeSaved(podcast: _podcast, episode: e),
      ),
      onTap: () => _play(context),
    );
  }

  Future<void> _play(BuildContext context) async {
    await player.playEpisode(podcast: _podcast, episode: saved.episode);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerPage(player: player, library: library),
      ),
    );
  }
}

/// Trạng thái rỗng cho Thư viện — kèm lối ra sang tab Khám phá.
class _EmptyLibrary extends StatelessWidget {
  final VoidCallback? onExplore;
  const _EmptyLibrary({this.onExplore});

  @override
  Widget build(BuildContext context) {
    return EmptyView(
      icon: Icons.library_music_outlined,
      message: 'Thư viện còn trống',
      hint: 'Lưu kênh và tập bạn yêu thích để nghe lại nhanh hơn.',
      action: onExplore == null
          ? null
          : FilledButton.icon(
              onPressed: onExplore,
              icon: const Icon(Icons.explore_outlined),
              label: const Text('Khám phá kênh'),
            ),
    );
  }
}
