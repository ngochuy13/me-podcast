import 'package:flutter/material.dart';

import '../models/episode.dart';
import '../models/podcast.dart';
import '../services/aggregate/backend_pool.dart';
import '../services/library/library_models.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import '../widgets/artwork.dart';
import '../widgets/download_action.dart';
import '../widgets/section_header.dart';
import '../widgets/skeleton.dart';
import '../widgets/related_channels.dart';
import '../widgets/status_views.dart';
import 'player_page.dart';

/// Trang chi tiết kênh podcast: header (bìa, tên, thống kê) + tóm tắt mở rộng
/// + danh sách tập. Nút chính hoá thành "Nghe tiếp" khi còn tập nghe dở.
///
/// Ba trạng thái tách bạch như bản chuẩn: khung xương khi tải, [ErrorView] kèm
/// nút thử lại khi lỗi, [EmptyView] khi kênh thật sự chưa có tập — trước đây
/// lỗi mạng bị nuốt và hiện nhầm thành "chưa có tập nào".
class DetailPage extends StatefulWidget {
  final Podcast podcast;
  final PodcastBackend backend;

  /// Kho backend theo nguồn — mở kênh bằng đúng nguồn nó đến từ.
  final BackendPool pool;
  final AudioPlayerController player;
  final LibraryStore? library;

  const DetailPage({
    super.key,
    required this.podcast,
    required this.backend,
    required this.pool,
    required this.player,
    this.library,
  });

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  List<Episode> _episodes = const [];
  bool _loading = true;
  Object? _error;

  /// Feed dài mới cần ô tìm + nút đảo thứ tự; dưới ngưỡng này nhìn hết trong
  /// một màn rồi, thêm điều khiển chỉ tổ chật.
  static const int _toolsThreshold = 12;

  /// Lọc tập theo số/tên. Feed podcast dài vài trăm tập là chuyện thường.
  String _query = '';

  /// Feed RSS trả tập mới trước. Người nghe podcast dạng series thì muốn ngược
  /// lại — nhớ lựa chọn trong phiên, không bắt bấm lại mỗi lần vào kênh.
  bool _oldestFirst = false;

  /// Kênh sau khi vá thêm trường mà trang danh sách không có (mô tả, số tập).
  late Podcast _podcast = widget.podcast;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    // Bản kênh đến từ trang danh sách thường thiếu mô tả/thống kê -> xin bản
    // đầy đủ song song với danh sách tập. Hỏng phần này chỉ mất phần "Giới
    // thiệu", nên nuốt lỗi riêng ở đây thay vì cho cả trang chết theo.
    final detail = widget.backend
        .fetchPodcast(_podcast.id)
        .then<Podcast?>((v) => v)
        .catchError((_) => null);

    try {
      final list = await widget.backend.fetchEpisodes(_podcast.id);
      final full = await detail;
      if (!mounted) return;
      setState(() {
        if (full != null) _podcast = _podcast.fillGapsFrom(full);
        _episodes = list.items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  /// Danh sách sau lọc + sắp xếp — mọi chỗ đếm/hiện đều đọc cái này để con số
  /// trên tiêu đề luôn khớp với thứ đang thấy.
  List<Episode> get _visible {
    final q = _query.trim().toLowerCase();
    final out = <Episode>[
      for (final e in _episodes)
        if (q.isEmpty || '${e.index}' == q || e.name.toLowerCase().contains(q))
          e,
    ];
    return _oldestFirst ? out.reversed.toList() : out;
  }

  /// Phát từ một tập, xếp phần **sau nó trong thứ tự đang hiện** vào hàng đợi.
  ///
  /// Lấy theo `_episodes` chứ không theo `_visible`: đang lọc "tập 12" mà bấm
  /// phát thì hàng đợi phải là tập 13, 14… chứ không phải rỗng.
  Future<void> _playOne(Episode e) async {
    final source = _oldestFirst ? _episodes.reversed.toList() : _episodes;
    final idx = source.indexWhere((x) => x.id == e.id);
    await widget.player.playEpisode(
      podcast: _podcast,
      episode: e,
      queue: idx < 0 ? const [] : source.skip(idx + 1).toList(),
    );
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerPage(
          player: widget.player,
          library: widget.library,
          // Trang chi tiết có sẵn backend — truyền để player sheet nạp được
          // toàn bộ tập của kênh.
          backend: widget.backend,
        ),
      ),
    );
  }

  /// Tập mà nút chính sẽ phát: tập nghe dở gần nhất, không có thì tập đầu.
  Episode? _primaryEpisode(ListenEntry? resume) {
    if (resume != null) {
      for (final e in _episodes) {
        if (e.id == resume.episodeId) return e;
      }
    }
    return _episodes.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final library = widget.library;
    // Thư viện đổi (nghe xong một tập, lưu một tập) là danh sách phải vẽ lại
    // dấu tiến độ — nghe ở đây thay vì mỗi dòng tự nghe.
    return ListenableBuilder(
      listenable: library ?? const AlwaysStoppedAnimation(0),
      builder: (context, _) => _scaffold(library),
    );
  }

  Widget _scaffold(LibraryStore? library) {
    final p = _podcast;
    return Scaffold(
      appBar: AppBar(
        title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (library != null)
            IconButton(
              tooltip: library.isChannelSaved(p.id)
                  ? 'Bỏ lưu kênh'
                  : 'Lưu kênh',
              icon: Icon(
                library.isChannelSaved(p.id)
                    ? Icons.bookmark
                    : Icons.bookmark_outline,
              ),
              onPressed: () => library.toggleChannelSaved(p),
            ),
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
      ),
      body: ContentWidth(
        maxWidth: 900,
        child: RefreshIndicator(onRefresh: _load, child: _body(library)),
      ),
    );
  }

  Widget _body(LibraryStore? library) {
    // Lần đầu chưa có gì: khung xương đúng dáng trang thật, không spinner trống.
    if (_loading && _episodes.isEmpty) return const DetailSkeleton();

    final progress = library?.progressOf(_podcast.id) ?? const {};
    final resume = library?.lastUnfinishedOf(_podcast.id);
    final visible = _visible;
    final showTools = _episodes.length > _toolsThreshold;

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.loose,
            AppSpace.loose,
            AppSpace.loose,
            0,
          ),
          sliver: SliverList.list(
            children: [
              _Header(podcast: _podcast),
              const SizedBox(height: AppSpace.loose),
              // Lượt làm mới hỏng nhưng danh sách cũ vẫn còn: nói ra ngay trên
              // đầu trang, đừng để người dùng tưởng feed không có tập mới.
              if (_error != null && _episodes.isNotEmpty) ...[
                _StaleBanner(error: _error!, onRetry: _load),
                const SizedBox(height: AppSpace.normal),
              ],
              _playBar(resume),
              if (_podcast.description.isNotEmpty) ...[
                const SizedBox(height: AppSpace.tight),
                _Synopsis(text: _podcast.description),
              ],
              SectionHeader(
                title: 'Tập phát hành',
                trailingText: _episodesCountLabel(visible.length),
              ),
              if (showTools) ...[
                _EpisodeTools(
                  query: _query,
                  onQuery: (v) => setState(() => _query = v),
                  oldestFirst: _oldestFirst,
                  onToggleOrder: () =>
                      setState(() => _oldestFirst = !_oldestFirst),
                ),
                const SizedBox(height: AppSpace.normal),
              ],
            ],
          ),
        ),
        ..._episodeSlivers(visible, progress),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpace.section)),
        // Gợi ý kênh cùng thể loại — tránh người xem hết một kênh là bí lối.
        // Tự ẩn khi không có kênh nào chung thể loại hoặc nạp feed lỗi.
        SliverToBoxAdapter(
          child: RelatedChannels(
            podcast: _podcast,
            backend: widget.backend,
            pool: widget.pool,
            player: widget.player,
            library: widget.library,
          ),
        ),
      ],
    );
  }

  String? _episodesCountLabel(int shown) {
    if (_episodes.isEmpty) return null;
    if (shown == _episodes.length) return '${_episodes.length} tập';
    return '$shown / ${_episodes.length} tập';
  }

  /// Nút phát chính. Chưa có tập thì **disable** thay vì bấm vào không có gì
  /// xảy ra — nút chết im lặng là lỗi UX của bản trước.
  Widget _playBar(ListenEntry? resume) {
    final target = _primaryEpisode(resume);
    final ready = target != null;
    final resuming = ready && resume != null && resume.episodeId == target.id;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.tight),
      child: SizedBox(
        height: AppControl.primaryButtonHeight,
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: ready ? () => _playOne(target) : null,
          icon: Icon(
            resuming ? Icons.play_circle_outline : Icons.play_arrow_rounded,
          ),
          label: Text(
            !ready
                ? 'Phát tất cả'
                : resuming
                ? 'Nghe tiếp: ${_shortName(target.name)}'
                : 'Phát tất cả (${_episodes.length})',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  /// Tên tập trên nút phải ngắn — tên tập podcast hay dài cả câu.
  static String _shortName(String name) =>
      name.length <= 34 ? name : '${name.substring(0, 33)}…';

  List<Widget> _episodeSlivers(
    List<Episode> visible,
    Map<String, ListenEntry> progress,
  ) {
    if (_error != null && _episodes.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: ErrorView(
            message: ErrorView.friendly(_error!),
            onRetry: _load,
          ),
        ),
      ];
    }
    if (_episodes.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: EmptyView(
            icon: Icons.podcasts_outlined,
            message: 'Kênh này chưa có tập nào.',
            hint: 'Kéo xuống để tải lại — feed có thể vừa cập nhật.',
            compact: true,
          ),
        ),
      ];
    }
    if (visible.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyView(
            icon: Icons.search_off_rounded,
            message: 'Không có tập nào khớp "$_query".',
            compact: true,
            action: OutlinedButton(
              onPressed: () => setState(() => _query = ''),
              child: const Text('Xoá tìm kiếm'),
            ),
          ),
        ),
      ];
    }
    // Builder chứ không phải `children:` — feed 500 tập mà dựng hết một lượt
    // là khựng cả giây khi mở kênh.
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.loose),
        sliver: SliverList.builder(
          itemCount: visible.length,
          itemBuilder: (context, i) {
            final e = visible[i];
            return _EpisodeTile(
              episode: e,
              podcast: _podcast,
              library: widget.library,
              entry: progress[e.id],
              onTap: () => _playOne(e),
            );
          },
        ),
      ),
    ];
  }
}

/// Băng "làm mới hỏng nhưng vẫn còn dữ liệu cũ" — nhẹ hơn [ErrorView] vì trang
/// vẫn dùng được, chỉ là số liệu có thể cũ.
class _StaleBanner extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const _StaleBanner({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(AppSpace.normal + 4),
      decoration: BoxDecoration(
        color: p.accentWash,
        borderRadius: BorderRadius.circular(AppCard.radius),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_rounded, size: 18, color: p.warn),
          const SizedBox(width: AppSpace.normal),
          Expanded(
            child: Text(
              ErrorView.friendly(error),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Thử lại')),
        ],
      ),
    );
  }
}

/// Ô tìm tập + nút đảo thứ tự. Chỉ hiện với feed dài.
class _EpisodeTools extends StatefulWidget {
  final String query;
  final ValueChanged<String> onQuery;
  final bool oldestFirst;
  final VoidCallback onToggleOrder;

  const _EpisodeTools({
    required this.query,
    required this.onQuery,
    required this.oldestFirst,
    required this.onToggleOrder,
  });

  @override
  State<_EpisodeTools> createState() => _EpisodeToolsState();
}

class _EpisodeToolsState extends State<_EpisodeTools> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.query,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            onChanged: widget.onQuery,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Tìm trong danh sách tập…',
              prefixIcon: const Icon(Icons.search, size: 18),
              suffixIcon: widget.query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Xoá',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _controller.clear();
                        widget.onQuery('');
                      },
                    ),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.normal),
        IconButton.filledTonal(
          onPressed: widget.onToggleOrder,
          tooltip: widget.oldestFirst
              ? 'Đang xếp tập cũ nhất trước'
              : 'Đang xếp tập mới nhất trước',
          icon: Icon(
            widget.oldestFirst
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            size: 18,
          ),
        ),
      ],
    );
  }
}

/// Tóm tắt kênh — thu gọn 3 dòng, bấm để mở rộng. Mô tả feed RSS thường rất
/// dài; đổ hết ra sẽ đẩy danh sách tập xuống quá sâu.
class _Synopsis extends StatefulWidget {
  final String text;
  const _Synopsis({required this.text});

  @override
  State<_Synopsis> createState() => _SynopsisState();
}

class _SynopsisState extends State<_Synopsis> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Giới thiệu'),
        AnimatedSize(
          duration: AppMotion.swap,
          curve: AppMotion.curve,
          alignment: Alignment.topCenter,
          child: Text(
            widget.text,
            maxLines: _expanded ? null : 3,
            overflow: _expanded ? null : TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.palette.textSecondary,
              height: 1.45,
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _expanded = !_expanded),
            child: Text(_expanded ? 'Thu gọn' : 'Xem thêm'),
          ),
        ),
      ],
    );
  }
}

/// Header chi tiết kênh: bìa + tên + tác giả + hàng thống kê + thể loại.
class _Header extends StatelessWidget {
  final Podcast podcast;
  const _Header({required this.podcast});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final p = podcast;
    // Điện thoại hẹp: bìa 132 ăn hơn một phần ba bề ngang, tên kênh còn lại
    // ba chữ một dòng. Thu bìa lại cho phần chữ thở.
    final artSize = MediaQuery.sizeOf(context).width < 400 ? 96.0 : 132.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Artwork(url: p.artwork.url, size: artSize),
        const SizedBox(width: AppSpace.loose),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.name,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (p.author.isNotEmpty) ...[
                const SizedBox(height: AppSpace.tight),
                Text(
                  p.author,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.normal),
              _StatsRow(podcast: p),
              if (p.genres.isNotEmpty) ...[
                const SizedBox(height: AppSpace.normal),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final g in p.genres.take(3)) _GenreTag(label: g),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Hàng thống kê: số tập · lượt theo dõi · điểm — bỏ vế nguồn không trả về.
class _StatsRow extends StatelessWidget {
  final Podcast podcast;
  const _StatsRow({required this.podcast});

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String)>[
      if (podcast.episodeCount > 0)
        (Icons.playlist_play_rounded, '${podcast.episodeCount} tập'),
      if (podcast.subscriberCount > 0)
        (Icons.people_outline_rounded, '${podcast.subscriberCount}'),
      if (podcast.reviewScore > 0)
        (Icons.star_rounded, podcast.reviewScore.toStringAsFixed(1)),
      if (podcast.updatedAt != null)
        (Icons.update_rounded, formatDate(podcast.updatedAt)),
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    final palette = context.palette;
    final style = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: palette.textSecondary);
    return Wrap(
      spacing: AppSpace.loose,
      runSpacing: AppSpace.tight,
      children: [
        for (final (icon, label) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: AppControl.iconSizeChip,
                color: palette.textFaint,
              ),
              const SizedBox(width: AppSpace.tight),
              Text(label, style: style),
            ],
          ),
      ],
    );
  }
}

/// Nhãn thể loại — accent wash, cùng ngôn ngữ với chip lọc ở trang chủ.
class _GenreTag extends StatelessWidget {
  final String label;
  const _GenreTag({required this.label});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: palette.accentWash,
        borderRadius: BorderRadius.circular(AppControl.pillRadius),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: AppControl.pillFontSize - 1,
          fontWeight: FontWeight.w600,
          color: palette.accentOnSurface,
        ),
      ),
    );
  }
}

/// Một dòng tập — bấm phát, nút tải + lưu bên phải, kèm dấu tiến độ nghe.
class _EpisodeTile extends StatelessWidget {
  final Episode episode;
  final Podcast podcast;
  final LibraryStore? library;

  /// Bản ghi lịch sử của tập này, `null` = chưa đụng tới.
  final ListenEntry? entry;

  final VoidCallback onTap;

  const _EpisodeTile({
    required this.episode,
    required this.podcast,
    required this.library,
    required this.entry,
    required this.onTap,
  });

  bool get _done => entry?.finished ?? false;
  double get _progress => entry?.progress ?? 0;
  bool get _started => _progress > 0 && !_done;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final p = context.palette;
    final lib = library;
    final meta = [
      if (episode.duration > Duration.zero) formatDuration(episode.duration),
      if (episode.publishedAt != null) formatDate(episode.publishedAt),
      if (_started) 'còn ${_remainingLabel()}',
    ].where((s) => s.isNotEmpty).join(' · ');

    return Semantics(
      button: true,
      label: _semanticLabel(meta),
      excludeSemantics: true,
      child: ListTile(
        onTap: onTap,
        contentPadding: EdgeInsets.zero,
        leading: CircleAvatar(
          backgroundColor: _done
              ? p.accentWash
              : scheme.surfaceContainerHighest,
          child: Icon(
            _done ? Icons.check_rounded : Icons.play_arrow,
            color: _done ? p.accentOnSurface : scheme.primary,
          ),
        ),
        title: Text(
          episode.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          // Tập đã nghe xong lùi về màu phụ: feed vài trăm tập mà dòng nào cũng
          // đậm như nhau thì không thấy được mình đang ở đâu.
          style: _done
              ? theme.textTheme.bodyLarge?.copyWith(color: p.textFaint)
              : null,
        ),
        subtitle: meta.isEmpty && !_started
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (meta.isNotEmpty) Text(meta),
                  if (_started) ...[
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: _progress,
                        minHeight: 3,
                      ),
                    ),
                  ],
                ],
              ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DownloadAction(podcast: podcast, episode: episode, compact: true),
            if (lib != null)
              IconButton(
                tooltip: lib.isEpisodeSaved(episode.id)
                    ? 'Bỏ lưu tập'
                    : 'Lưu tập',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  lib.isEpisodeSaved(episode.id)
                      ? Icons.bookmark
                      : Icons.bookmark_outline,
                  color: lib.isEpisodeSaved(episode.id)
                      ? p.accentOnSurface
                      : scheme.onSurfaceVariant,
                ),
                onPressed: () =>
                    lib.toggleEpisodeSaved(podcast: podcast, episode: episode),
              ),
          ],
        ),
      ),
    );
  }

  String _remainingLabel() {
    final e = entry;
    if (e == null) return '';
    final left = e.duration - e.position;
    return formatDuration(left.isNegative ? Duration.zero : left);
  }

  String _semanticLabel(String meta) => [
    episode.name,
    if (meta.isNotEmpty) meta,
    if (_done)
      'đã nghe xong'
    else if (_started)
      'đang nghe ${(_progress * 100).round()} phần trăm',
  ].join(', ');
}
