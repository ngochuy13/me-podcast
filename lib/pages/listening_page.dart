import 'package:flutter/material.dart';

import '../models/podcast.dart';
import '../services/aggregate/backend_pool.dart';
import '../services/library/library_models.dart';
import '../services/library/library_store.dart';
import '../services/new_episodes.dart';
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

  /// Kho backend theo nguồn — mở kênh bằng đúng nguồn nó đến từ.
  final BackendPool pool;
  final AudioPlayerController player;
  final LibraryStore library;
  final ValueNotifier<int> refreshTrigger;

  /// Chuyển về tab Khám phá — dùng cho lối ra ở trạng thái thư viện trống.
  final VoidCallback? onExplore;

  const ListeningPage({
    super.key,
    required this.backend,
    required this.pool,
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

  /// Lượt soát tập mới cho các kênh **đã nạp rồi** — kênh chưa nạp thì chính
  /// [_syncChannels] đã là lượt hỏi, không cần hỏi thêm lần nữa.
  late final NewEpisodeChecker _checker = NewEpisodeChecker(
    store: widget.library,
    probe: (id) async => (await widget.backend.fetchPodcast(id)).episodeCount,
  );

  /// Lọc trong thư viện. Chỉ hiện ô tìm khi đã đủ nhiều mục để cuộn mỏi tay.
  static const int _searchThreshold = 8;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    // Mở lại tab -> cập nhật lại trạng thái đang nghe.
    widget.refreshTrigger.addListener(_onRefresh);
    widget.library.addListener(_onLibraryChanged);
    _syncChannels().then((_) => _checkNewEpisodes());
  }

  /// Đi hỏi nguồn xem kênh nào ra thêm tập. Chạy ngầm và nuốt lỗi: không soát
  /// được thì màn hình vẫn y nguyên, người dùng không mất gì. Bộ soát tự siết
  /// TTL nên gọi thoải mái mỗi lần mở tab.
  ///
  /// Không cần `setState`: kho bắn thông báo sau mỗi lượt ghi và thân trang nằm
  /// trong `ListenableBuilder` nghe chính nó.
  Future<void> _checkNewEpisodes() async {
    if (!mounted) return;
    await _checker.run();
  }

  @override
  void dispose() {
    widget.refreshTrigger.removeListener(_onRefresh);
    widget.library.removeListener(_onLibraryChanged);
    _searchController.dispose();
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
    // Chính lượt nạp này là lượt hỏi nguồn: giữ số tập lại, nhưng **ghi sau khi
    // nạp xong hết**. Ghi giữa chừng là kho bắn thông báo -> `_onLibraryChanged`
    // gọi lại `_syncChannels` và mấy id còn lại bị kéo hai lần.
    final totals = <String, int>{};
    for (final id in ids) {
      try {
        final p = await widget.backend.fetchPodcast(id);
        if (!mounted) return;
        _channels[id] = p;
        totals[id] = p.episodeCount;
      } catch (_) {
        if (!mounted) return;
        _failed.add(id);
      }
    }
    if (!mounted) return;
    setState(() => _loadingChannels = false);
    for (final e in totals.entries) {
      await widget.library.noteChannelTotal(e.key, e.value);
      if (!mounted) return;
    }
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

    final showSearch =
        savedIds.length + savedEpisodes.length >= _searchThreshold;
    final channels = _filterChannels(savedIds);
    final episodes = _filterEpisodes(savedEpisodes);
    final filtering = _query.trim().isNotEmpty;
    final noMatch = filtering && channels.isEmpty && episodes.isEmpty;

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.loose),
      children: [
        // Đang lọc thì giấu "Nghe tiếp": nó không thuộc kết quả tìm, để lại chỉ
        // làm người dùng tưởng đó là thứ khớp từ khoá.
        if (!filtering)
          ContinueListening(
            library: library,
            player: widget.player,
            backend: widget.backend,
            max: 8,
          ),
        if (showSearch) ...[
          const SizedBox(height: AppSpace.normal),
          _searchField(),
        ],
        if (noMatch)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.section),
            child: EmptyView(
              icon: Icons.search_off_rounded,
              message: 'Không có mục nào khớp "${_query.trim()}"',
              compact: true,
              action: OutlinedButton(
                onPressed: _clearQuery,
                child: const Text('Xoá tìm kiếm'),
              ),
            ),
          ),
        if (channels.isNotEmpty) ...[
          SectionHeader(
            title: 'Kênh đã lưu',
            trailingText: _countLabel(channels.length, savedIds.length),
          ),
          for (final id in channels) _savedChannelRow(id),
        ],
        if (episodes.isNotEmpty) ...[
          SectionHeader(
            title: 'Tập đã lưu',
            trailingText: _countLabel(episodes.length, savedEpisodes.length),
          ),
          for (final s in episodes)
            _SavedEpisodeTile(
              saved: s,
              player: widget.player,
              library: library,
              onRemoved: () => _undoEpisode(s),
            ),
        ],
        const SizedBox(height: AppSpace.section),
      ],
    );
  }

  String _countLabel(int shown, int total) =>
      shown == total ? '$total' : '$shown / $total';

  Widget _searchField() => TextField(
    controller: _searchController,
    onChanged: (v) => setState(() => _query = v),
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      isDense: true,
      hintText: 'Tìm trong thư viện…',
      prefixIcon: const Icon(Icons.search, size: 18),
      suffixIcon: _query.isEmpty
          ? null
          : IconButton(
              tooltip: 'Xoá',
              icon: const Icon(Icons.close, size: 18),
              onPressed: _clearQuery,
            ),
    ),
  );

  void _clearQuery() {
    _searchController.clear();
    setState(() => _query = '');
  }

  /// Kênh chưa nạp xong chưa có tên để so — giữ lại để nó vẫn hiện khung xương
  /// thay vì nhấp nháy biến mất rồi hiện lại khi tải xong.
  List<String> _filterChannels(List<String> ids) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return ids;
    return [
      for (final id in ids)
        if (_channels[id] == null ||
            _channels[id]!.name.toLowerCase().contains(q) ||
            _channels[id]!.author.toLowerCase().contains(q))
          id,
    ];
  }

  List<SavedEpisode> _filterEpisodes(List<SavedEpisode> items) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return items;
    return [
      for (final s in items)
        if (s.episode.name.toLowerCase().contains(q) ||
            s.podcastName.toLowerCase().contains(q))
          s,
    ];
  }

  /// Vuốt bỏ lưu xong mời hoàn tác — bỏ lưu là `toggle`, bấm lại là xong.
  void _undoEpisode(SavedEpisode s) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Đã bỏ lưu "${s.episode.name}".'),
          action: SnackBarAction(
            label: 'Hoàn tác',
            onPressed: () => widget.library.toggleEpisodeSaved(
              podcast: Podcast(
                id: s.podcastId,
                name: s.podcastName,
                slug: s.podcastId,
                author: '',
                description: '',
                episodeCount: 0,
                artwork: PodcastArtwork(url: s.artworkUrl),
              ),
              episode: s.episode,
            ),
          ),
        ),
      );
  }

  void _undoChannel(Podcast p) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Đã bỏ lưu "${p.name}".'),
          action: SnackBarAction(
            label: 'Hoàn tác',
            onPressed: () => widget.library.toggleChannelSaved(p),
          ),
        ),
      );
  }

  Widget _savedChannelRow(String id) {
    final p = _channels[id];
    if (p != null) {
      return _SavedChannelTile(
        podcast: p,
        backend: widget.backend,
        pool: widget.pool,
        player: widget.player,
        library: widget.library,
        onRemoved: () => _undoChannel(p),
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

/// Nền hiện ra khi vuốt một dòng — có **cả icon và chữ**, vì một thùng rác đơn
/// độc không nói được là xoá khỏi thư viện hay xoá khỏi máy.
Widget _dismissBackground(BuildContext context, {required bool fromLeft}) {
  final scheme = Theme.of(context).colorScheme;
  return Container(
    alignment: fromLeft ? Alignment.centerLeft : Alignment.centerRight,
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.loose),
    decoration: BoxDecoration(
      color: scheme.errorContainer,
      borderRadius: BorderRadius.circular(AppCard.insetRadius),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.bookmark_remove_outlined, color: scheme.onErrorContainer),
        const SizedBox(width: AppSpace.normal),
        Text(
          'Bỏ lưu',
          style: TextStyle(
            color: scheme.onErrorContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

/// Kênh đã lưu — bấm mở chi tiết, vuốt hoặc bấm dấu trang để bỏ lưu.
class _SavedChannelTile extends StatelessWidget {
  final Podcast podcast;
  final PodcastBackend backend;

  /// Kho backend theo nguồn — thư viện gom mọi nguồn nên mở kênh phải dùng
  /// đúng nguồn của nó.
  final BackendPool pool;
  final AudioPlayerController player;
  final LibraryStore library;

  /// Gọi sau khi đã bỏ lưu — nơi gọi dựng SnackBar "Hoàn tác".
  final VoidCallback onRemoved;

  const _SavedChannelTile({
    required this.podcast,
    required this.backend,
    required this.pool,
    required this.player,
    required this.library,
    required this.onRemoved,
  });

  @override
  Widget build(BuildContext context) {
    final p = podcast;
    final meta = [
      if (p.episodeCount > 0) '${p.episodeCount} tập',
      if (p.author.isNotEmpty) p.author,
    ].join(' · ');
    final fresh = library.freshEpisodesOf(p.id);
    return Dismissible(
      key: ValueKey('channel:${p.id}'),
      background: _dismissBackground(context, fromLeft: true),
      secondaryBackground: _dismissBackground(context, fromLeft: false),
      onDismissed: (_) {
        library.toggleChannelSaved(p);
        onRemoved();
      },
      child: Semantics(
        button: true,
        // Huy hiệu là thứ vô hình với trình đọc màn hình nếu không nói ra —
        // dòng này đã `excludeSemantics` nên phải gộp vào chính câu mô tả.
        label: [
          'Kênh ${p.name}',
          if (fresh > 0) '$fresh tập mới',
          if (meta.isNotEmpty) meta,
        ].join(', '),
        excludeSemantics: true,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Artwork(url: p.artwork.url, size: 48),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (fresh > 0) ...[
                const SizedBox(width: AppSpace.tight),
                _FreshPill(count: fresh),
              ],
            ],
          ),
          subtitle: meta.isEmpty
              ? null
              : Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            icon: const Icon(Icons.bookmark),
            color: context.palette.accentOnSurface,
            tooltip: 'Bỏ lưu kênh',
            onPressed: () {
              library.toggleChannelSaved(p);
              onRemoved();
            },
          ),
          onTap: () {
            // Mở kênh ra là đã nhìn thấy chỗ mới — tắt huy hiệu ngay, không đợi
            // nghe xong tập. Huy hiệu đỏ mãi sau khi đã xem thì lần sau không
            // ai tin nó.
            library.markChannelSeen(p.id);
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => DetailPage(
                  podcast: p,
                  // Thư viện gom mọi nguồn — mở bằng đúng nguồn của kênh, không
                  // phải nguồn đang chọn.
                  backend: pool.of(p.sourceId),
                  pool: pool,
                  player: player,
                  library: library,
                ),
              ),
            );
          },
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

/// Tập đã lưu — bấm phát, vuốt hoặc bấm dấu trang để bỏ lưu.
class _SavedEpisodeTile extends StatelessWidget {
  final SavedEpisode saved;
  final AudioPlayerController player;
  final LibraryStore library;
  final VoidCallback onRemoved;

  const _SavedEpisodeTile({
    required this.saved,
    required this.player,
    required this.library,
    required this.onRemoved,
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
    final meta = e.duration > Duration.zero
        ? '${saved.podcastName} · ${formatDuration(e.duration)}'
        : saved.podcastName;
    return Dismissible(
      key: ValueKey('episode:${saved.podcastId}:${e.id}'),
      background: _dismissBackground(context, fromLeft: true),
      secondaryBackground: _dismissBackground(context, fromLeft: false),
      onDismissed: (_) {
        library.toggleEpisodeSaved(podcast: _podcast, episode: e);
        onRemoved();
      },
      child: Semantics(
        button: true,
        label: '${e.name}, $meta',
        excludeSemantics: true,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Artwork(url: saved.artworkUrl, size: 48),
          title: Text(e.name, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            icon: const Icon(Icons.bookmark),
            color: context.palette.accentOnSurface,
            tooltip: 'Bỏ lưu tập',
            onPressed: () {
              library.toggleEpisodeSaved(podcast: _podcast, episode: e);
              onRemoved();
            },
          ),
          onTap: () => _play(context),
        ),
      ),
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

/// Viên "N tập mới" — thứ duy nhất trong dòng dùng màu nền đặc, vì nó là lý do
/// người dùng mở lại tab này.
class _FreshPill extends StatelessWidget {
  final int count;
  const _FreshPill({required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count tập mới',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
