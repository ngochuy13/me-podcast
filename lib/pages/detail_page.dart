import 'package:flutter/material.dart';

import '../models/episode.dart';
import '../models/podcast.dart';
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
import '../widgets/status_views.dart';
import 'player_page.dart';

/// Trang chi tiết kênh podcast: header (bìa, tên, thống kê) + tóm tắt mở rộng
/// + danh sách tập. Nút "Phát tất cả" chạy cả danh sách làm hàng đợi.
///
/// Ba trạng thái tách bạch như bản chuẩn: khung xương khi tải, [ErrorView] kèm
/// nút thử lại khi lỗi, [EmptyView] khi kênh thật sự chưa có tập — trước đây
/// lỗi mạng bị nuốt và hiện nhầm thành "chưa có tập nào".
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
  List<Episode> _episodes = const [];
  bool _loading = true;
  Object? _error;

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

  Future<void> _playAll() async {
    final first = _episodes.firstOrNull;
    if (first == null) return;
    await _playOne(first);
  }

  Future<void> _playOne(Episode e) async {
    final idx = _episodes.indexWhere((x) => x.id == e.id);
    await widget.player.playEpisode(
      podcast: _podcast,
      episode: e,
      queue: _episodes.skip(idx + 1).toList(),
    );
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            PlayerPage(player: widget.player, library: widget.library),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _podcast;
    final library = widget.library;
    return Scaffold(
      appBar: AppBar(
        title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (library != null)
            ListenableBuilder(
              listenable: library,
              builder: (context, _) {
                final saved = library.isChannelSaved(p.id);
                return IconButton(
                  tooltip: saved ? 'Bỏ lưu kênh' : 'Lưu kênh',
                  icon: Icon(saved ? Icons.bookmark : Icons.bookmark_outline),
                  onPressed: () => library.toggleChannelSaved(p),
                );
              },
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
        child: RefreshIndicator(onRefresh: _load, child: _body()),
      ),
    );
  }

  Widget _body() {
    // Lần đầu chưa có gì: khung xương đúng dáng trang thật, không spinner trống.
    if (_loading && _episodes.isEmpty) return const DetailSkeleton();

    return ListView(
      padding: const EdgeInsets.all(AppSpace.loose),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        _Header(podcast: _podcast),
        const SizedBox(height: AppSpace.loose),
        _playBar(),
        if (_podcast.description.isNotEmpty) ...[
          const SizedBox(height: AppSpace.tight),
          _Synopsis(text: _podcast.description),
        ],
        SectionHeader(
          title: 'Tập phát hành',
          trailingText: _episodes.isEmpty ? null : '${_episodes.length} tập',
        ),
        ..._episodeSection(),
        const SizedBox(height: AppSpace.section),
      ],
    );
  }

  /// Nút phát chính. Chưa có tập thì **disable** thay vì bấm vào không có gì
  /// xảy ra — nút chết im lặng là lỗi UX của bản trước.
  Widget _playBar() {
    final ready = _episodes.isNotEmpty;
    return SizedBox(
      height: AppControl.primaryButtonHeight,
      child: FilledButton.icon(
        onPressed: ready ? _playAll : null,
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(
          ready ? 'Phát tất cả (${_episodes.length})' : 'Phát tất cả',
        ),
      ),
    );
  }

  List<Widget> _episodeSection() {
    if (_error != null && _episodes.isEmpty) {
      return [ErrorView(message: ErrorView.friendly(_error!), onRetry: _load)];
    }
    if (_episodes.isEmpty) {
      return [
        const EmptyView(
          icon: Icons.podcasts_outlined,
          message: 'Kênh này chưa có tập nào.',
          hint: 'Kéo xuống để tải lại — feed có thể vừa cập nhật.',
          compact: true,
        ),
      ];
    }
    return [
      for (final e in _episodes)
        _EpisodeTile(
          episode: e,
          podcast: _podcast,
          library: widget.library,
          onTap: () => _playOne(e),
        ),
    ];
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Artwork(url: p.artwork.url, size: 132),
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

/// Một dòng tập — bấm phát, nút tải + lưu bên phải.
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
    final meta = [
      if (episode.duration > Duration.zero) formatDuration(episode.duration),
      if (episode.publishedAt != null) formatDate(episode.publishedAt),
    ].where((s) => s.isNotEmpty).join(' · ');

    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: scheme.surfaceContainerHighest,
        child: Icon(Icons.play_arrow, color: scheme.primary),
      ),
      title: Text(episode.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: meta.isEmpty ? null : Text(meta),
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
                    color: saved
                        ? context.palette.accentOnSurface
                        : scheme.onSurfaceVariant,
                  ),
                  onPressed: () => lib.toggleEpisodeSaved(
                    podcast: podcast,
                    episode: episode,
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
