import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/podcast.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/app_logo.dart';
import '../widgets/collapsing_hero.dart';
import '../widgets/continue_listening.dart';
import '../widgets/hero_carousel.dart';
import '../widgets/pill_choice.dart';
import '../widgets/podcast_card.dart';
import '../widgets/section_header.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_views.dart';
import 'detail_page.dart';
import 'search_page.dart';

/// Tab "Mới" — cùng nhịp trang chủ `me-truyen-chu`: app bar có logo + mốc làm
/// mới, hero quay vòng thu gọn khi cuộn, thanh pill lọc thể loại kèm chip
/// "đang lọc", rồi lưới kênh mới cập nhật.
///
/// Trạng thái tải/lỗi/rỗng đều có mặt và đều có **lối ra** — không nuốt lỗi
/// mạng thành lưới trống câm như bản trước.
class HomePage extends StatefulWidget {
  final PodcastBackend backend;
  final AudioPlayerController player;
  final LibraryStore library;
  final Prefs prefs;

  const HomePage({
    super.key,
    required this.backend,
    required this.player,
    required this.library,
    required this.prefs,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ScrollController _scroll = ScrollController();

  List<Podcast> _podcasts = const [];
  List<Category> _categories = const [];
  String? _filterId; // category id; null = tất cả

  bool _loading = true;

  /// Lỗi của lượt nạp danh sách chính. Giữ nguyên object để [ErrorView.friendly]
  /// dịch sang câu người đọc hiểu — **không** nuốt thành list rỗng.
  Object? _error;

  DateTime? _lastRefreshed;

  @override
  void initState() {
    super.initState();
    _load();
    _loadCategories();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Nạp danh sách kênh. Lỗi được **giữ lại** để hiện ErrorView + nút thử lại.
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.backend.fetchFresh();
      if (!mounted) return;
      setState(() {
        _podcasts = list.items;
        _loading = false;
        _lastRefreshed = DateTime.now();
      });
      // Nạp sẵn bìa hero + hàng đầu để cuộn tới không nháy placeholder.
      if (mounted) prefetchArtwork(context, list.items);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  /// Thể loại chỉ là tuỳ chọn — tải lỗi thì ẩn thanh lọc, danh sách vẫn chạy.
  Future<void> _loadCategories() async {
    try {
      final cats = await widget.backend.fetchCategories();
      if (!mounted) return;
      setState(() => _categories = cats.items);
    } catch (_) {
      // Không sao — bộ lọc thể loại là phụ.
    }
  }

  List<Podcast> get _visible {
    final id = _filterId;
    if (id == null || id.isEmpty) return _podcasts;
    return _podcasts
        .where((p) => p.genres.any((g) => g.toLowerCase() == id))
        .toList();
  }

  /// Sáu kênh đầu làm banner nổi bật — chỉ hiện khi có đủ dữ liệu để quay.
  List<Podcast> get _heroItems => _podcasts.take(6).toList();

  bool get _filterActive => _filterId != null && _filterId!.isNotEmpty;

  void _applyFilter(String? id) {
    if (id == _filterId) return;
    setState(() => _filterId = id);
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  String _labelOf(String id) => _categories
      .firstWhere(
        (c) => c.id == id,
        orElse: () => Category(id: id, name: id, slug: id),
      )
      .name;

  void _openDetail(Podcast podcast) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailPage(
          podcast: podcast,
          backend: widget.backend,
          player: widget.player,
          library: widget.library,
        ),
      ),
    );
  }

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchPage(
          backend: widget.backend,
          player: widget.player,
          prefs: widget.prefs,
          library: widget.library,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contentWidth = MediaQuery.sizeOf(
      context,
    ).width.clamp(0, 1200).toDouble();
    final columns = Breakpoints.podcastColumns(contentWidth);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ContentWidth(
          maxWidth: 1200,
          child: CustomScrollView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              _appBar(context),
              if (_loading && _podcasts.isEmpty)
                // hasScrollBody để mặc định (true): HomeSkeleton là ListView,
                // tức một viewport. Đặt false thì SliverFillRemaining đo
                // intrinsic height của con và RenderViewport ném lỗi.
                SliverFillRemaining(child: HomeSkeleton(columns: columns))
              else if (_error != null && _podcasts.isEmpty)
                SliverFillRemaining(
                  child: ErrorView(
                    message: ErrorView.friendly(_error!),
                    onRetry: _load,
                  ),
                )
              else ...[
                if (_heroItems.length > 1)
                  SliverPersistentHeader(
                    delegate: CollapsingHeroDelegate(
                      height: _heroHeight,
                      child: HeroCarousel(
                        podcasts: _heroItems,
                        onTap: _openDetail,
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: ContinueListening(
                    library: widget.library,
                    player: widget.player,
                    backend: widget.backend,
                  ),
                ),
                SliverToBoxAdapter(child: _listControls()),
                if (_visible.isEmpty)
                  SliverFillRemaining(child: _empty())
                else
                  _grid(columns),
                SliverToBoxAdapter(child: _footer(context)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Cao đúng một hero: 8 + 176 (PageView) + 8 + 6 (hàng chấm) + 2 dự phòng.
  static const double _heroHeight = 200;

  Widget _appBar(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SliverAppBar(
      floating: true,
      titleSpacing: 16,
      toolbarHeight: 68,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      title: Row(
        children: [
          const AppLogo(size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Mê Podcast', style: theme.textTheme.titleMedium),
                Text(
                  _lastRefreshed == null
                      ? 'Kênh hay mỗi ngày'
                      : 'Làm mới lúc ${clockHm(_lastRefreshed!)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          onPressed: _openSearch,
          icon: const Icon(Icons.search_rounded),
          tooltip: 'Tìm kênh',
        ),
        // Lượt nạp trước lỗi nhưng vẫn còn dữ liệu cũ trên màn -> cảnh báo ngay
        // trên app bar, bấm để thử lại, thay vì để người dùng tự đoán.
        if (_error != null && _podcasts.isNotEmpty)
          IconButton(
            tooltip: 'Nguồn đang lỗi — bấm để thử lại',
            onPressed: _load,
            icon: Icon(Icons.cloud_off_rounded, color: context.palette.warn),
          ),
        IconButton(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Làm mới',
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  /// Khối điều khiển lọc — tiêu đề mục + thanh pill thể loại + chip đang lọc.
  Widget _listControls() {
    final cats = _categories.where((c) => c.id.isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: _filterActive ? _labelOf(_filterId!) : 'Kênh mới cập nhật',
          trailingText: _visible.isEmpty ? null : '${_visible.length} kênh',
        ),
        if (cats.isNotEmpty) ...[
          PillBar(
            children: [
              PillChoice(
                label: 'Tất cả',
                selected: _filterId == null,
                onTap: () => _applyFilter(null),
              ),
              for (final c in cats)
                PillChoice(
                  label: c.name,
                  selected: _filterId == c.id,
                  onTap: () => _applyFilter(c.id),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (_filterActive) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.loose),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActiveFilterChip(
                  label: _labelOf(_filterId!),
                  onClear: () => _applyFilter(null),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 2),
      ],
    );
  }

  Widget _grid(int columns) {
    final items = _visible;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.loose),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: AppSpace.loose,
          crossAxisSpacing: AppSpace.loose,
          childAspectRatio: 0.78,
        ),
        itemCount: items.length,
        itemBuilder: (context, i) => PodcastCard(
          podcast: items[i],
          backend: widget.backend,
          player: widget.player,
          library: widget.library,
        ),
      ),
    );
  }

  /// Rỗng vì lọc -> cho xoá lọc ngay tại chỗ; rỗng thật -> nói cách làm mới.
  Widget _empty() {
    if (_filterActive) {
      return EmptyView(
        icon: Icons.filter_alt_off_outlined,
        message: 'Không có kênh nào thuộc "${_labelOf(_filterId!)}".',
        hint: 'Thử bỏ lọc để xem toàn bộ kênh.',
        action: OutlinedButton.icon(
          onPressed: () => _applyFilter(null),
          icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
          label: const Text('Xoá bộ lọc'),
        ),
      );
    }
    return EmptyView(
      icon: Icons.podcasts_outlined,
      message: 'Chưa có kênh nào.',
      hint: 'Kéo xuống hoặc bấm làm mới để tải lại nguồn.',
      action: OutlinedButton.icon(
        onPressed: _load,
        icon: const Icon(Icons.refresh_rounded, size: 16),
        label: const Text('Làm mới'),
      ),
    );
  }

  /// Đáy danh sách: nguồn RSS trả trọn một lượt nên không có "tải thêm" —
  /// nói rõ đã hết thay vì để khoảng trống câm.
  Widget _footer(BuildContext context) {
    if (_visible.isEmpty) return const SizedBox(height: 24);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: Text('— Đã hết —', style: Theme.of(context).textTheme.bodySmall),
      ),
    );
  }
}
