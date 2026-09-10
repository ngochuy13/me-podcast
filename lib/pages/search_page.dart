import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/podcast.dart';
import '../services/aggregate/aggregated_podcasts.dart';
import '../services/podcast/source_registry.dart';
import '../services/aggregate/backend_pool.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/podcast_card.dart';
import '../widgets/section_header.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_views.dart';

/// Trang Tìm kiếm — ô tìm theo tên/tác giả, lịch sử tìm gần đây, kết quả lưới.
///
/// Gõ tới đâu tìm tới đó (debounce 350ms). Mỗi lượt tìm mang một số thứ tự nên
/// kết quả về trễ của từ khoá cũ bị bỏ, không đè lên từ khoá mới — lỗi kinh
/// điển của tìm kiếm gõ-tới-đâu-tìm-tới-đó.
class SearchPage extends StatefulWidget {
  final PodcastBackend backend;

  /// Kho backend theo nguồn — mở kênh bằng đúng nguồn nó đến từ.
  final BackendPool pool;
  final AudioPlayerController player;
  final Prefs prefs;
  final LibraryStore? library;
  const SearchPage({
    super.key,
    required this.backend,
    required this.pool,
    required this.player,
    required this.prefs,
    this.library,
  });

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _query = TextEditingController();
  final FocusNode _fieldFocus = FocusNode();
  Timer? _debounce;

  late List<String> _history;

  /// Từ khoá của kết quả đang hiển thị. Rỗng = chưa tìm gì, hiện màn lịch sử.
  String _term = '';
  List<Podcast> _results = const [];
  bool _loading = false;
  Object? _error;

  /// Số thứ tự lượt tìm — chỉ lượt mới nhất được phép ghi vào state.
  int _generation = 0;

  /// Ô tìm có chữ hay không — chỉ để bật/tắt nút xoá trong ô.
  bool _hasText = false;

  /// Kênh gợi ý cho màn khởi động. Lần đầu mở app lịch sử rỗng, mà một trang
  /// tìm kiếm trắng trơn thì không gợi được gì để gõ.
  List<Podcast> _suggestions = const [];

  /// Bộ gom đa nguồn: tìm kiếm chạy khắp mọi nguồn đang bật, không chỉ nguồn
  /// đang chọn.
  late final AggregatedPodcasts _aggregated = AggregatedPodcasts(
    pool: widget.pool,
    sources: widget.prefs.activeSources,
    preferred: SourceRegistry.byId(widget.prefs.sourceId),
  );

  @override
  void initState() {
    super.initState();
    _history = widget.prefs.searchHistory;
    _query.addListener(_onQueryChanged);
    _loadSuggestions();
  }

  /// Gợi ý là phần **phụ**: hỏng thì màn khởi động chỉ còn lịch sử, không báo
  /// lỗi — người dùng vào đây để gõ, không phải để xem gợi ý.
  Future<void> _loadSuggestions() async {
    try {
      final result = await _aggregated.fresh();
      if (!mounted) return;
      setState(() => _suggestions = result.items.take(8).toList());
    } catch (_) {
      // Bỏ qua.
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _fieldFocus.dispose();
    super.dispose();
  }

  void _onQueryChanged() {
    // Nút "xoá" trong ô phải hiện/ẩn ngay theo phím gõ, không đợi hết debounce
    // -> rebuild riêng khi trạng thái rỗng đổi (không rebuild mỗi ký tự).
    final has = _query.text.isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);

    // Gom gõ nhanh lại bằng debounce ngắn, tránh bắn một request mỗi ký tự.
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => _search(_query.text.trim()),
    );
  }

  Future<void> _search(String term) async {
    if (!mounted) return;
    if (term.isEmpty) {
      _generation++; // huỷ mọi lượt đang bay
      setState(() {
        _term = '';
        _results = const [];
        _loading = false;
        _error = null;
      });
      return;
    }

    final gen = ++_generation;
    setState(() {
      _term = term;
      _loading = true;
      _error = null;
    });
    try {
      final list = (await _aggregated.search(term)).items;
      if (!mounted || gen != _generation) return; // kết quả đã cũ
      setState(() {
        _results = list;
        _loading = false;
      });
      if (mounted) prefetchArtwork(context, list, count: 8);
    } catch (e) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  /// Nộp tìm kiếm (Enter / chọn từ lịch sử) — chạy ngay, lưu vào lịch sử.
  Future<void> _submit(String term) async {
    term = term.trim();
    if (term.isEmpty) return;
    _debounce?.cancel();
    _query.text = term;
    _query.selection = TextSelection.collapsed(offset: term.length);
    await _search(term);
    await widget.prefs.addSearchTerm(term);
    if (!mounted) return;
    setState(() => _history = widget.prefs.searchHistory);
  }

  void _clear() {
    _debounce?.cancel();
    _query.clear(); // listener sẽ gọi _search('') sau debounce
    _search('');
    _fieldFocus.requestFocus();
  }

  Future<void> _clearHistory() async {
    await widget.prefs.clearSearchHistory();
    if (!mounted) return;
    setState(() => _history = const []);
  }

  Future<void> _removeTerm(String term) async {
    await widget.prefs.removeSearchTerm(term);
    if (!mounted) return;
    setState(() => _history = widget.prefs.searchHistory);
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      // Esc xoá ô tìm (và trả focus về ô) — thói quen bàn phím trên desktop/web.
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.escape): _ClearSearchIntent(),
      },
      child: Actions(
        actions: {
          _ClearSearchIntent: CallbackAction<_ClearSearchIntent>(
            onInvoke: (_) {
              _clear();
              return null;
            },
          ),
        },
        child: Scaffold(
          appBar: AppBar(
            title: TextField(
              controller: _query,
              focusNode: _fieldFocus,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Tìm kênh podcast…',
                prefixIcon: const Icon(Icons.search),
                border: InputBorder.none,
                filled: false,
                suffixIcon: !_hasText
                    ? null
                    : IconButton(
                        tooltip: 'Xoá từ khoá',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _clear,
                      ),
              ),
              onSubmitted: _submit,
            ),
          ),
          body: ContentWidth(maxWidth: 1200, child: _body()),
        ),
      ),
    );
  }

  Widget _body() {
    if (_term.isEmpty) {
      return _SearchHome(
        history: _history,
        suggestions: _suggestions,
        columns: Breakpoints.podcastColumns(_width),
        backend: widget.backend,
        pool: widget.pool,
        player: widget.player,
        library: widget.library,
        onSelect: _submit,
        onRemove: _removeTerm,
        onClearHistory: _clearHistory,
      );
    }
    if (_loading) {
      return ListSkeleton(count: Breakpoints.podcastColumns(_width) * 2);
    }
    if (_error != null) {
      return ErrorView(
        message: ErrorView.friendly(_error!),
        onRetry: () => _search(_term),
      );
    }
    if (_results.isEmpty) {
      return EmptyView(
        icon: Icons.search_off_rounded,
        message: 'Không tìm thấy kênh nào cho “$_term”.',
        hint: 'Thử từ khoá ngắn hơn, hoặc tên tác giả.',
        action: TextButton.icon(
          onPressed: _clear,
          icon: const Icon(Icons.close_rounded),
          label: const Text('Xoá từ khoá'),
        ),
      );
    }
    return _grid();
  }

  /// Bề rộng **nội dung**, không phải bề rộng màn hình: lưới nằm trong
  /// [ContentWidth] 1200px, đo theo màn 1600px là chia 5 cột vào chỗ chỉ vừa 4.
  double get _width =>
      MediaQuery.sizeOf(context).width.clamp(0, 1200).toDouble();

  Widget _grid() {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.loose,
            AppSpace.loose,
            AppSpace.loose,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Kết quả',
              trailingText: '${_results.length} kênh',
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.loose,
            0,
            AppSpace.loose,
            AppSpace.section,
          ),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: Breakpoints.podcastColumns(_width),
              mainAxisSpacing: AppSpace.loose,
              crossAxisSpacing: AppSpace.loose,
              childAspectRatio: 0.78,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, i) => PodcastCard(
                podcast: _results[i],
                backend: widget.backend,
                pool: widget.pool,
                player: widget.player,
                library: widget.library,
              ),
              childCount: _results.length,
            ),
          ),
        ),
      ],
    );
  }
}

/// Ý định "xoá ô tìm" — tách ra để gắn được vào phím Esc.
class _ClearSearchIntent extends Intent {
  const _ClearSearchIntent();
}

/// Màn khởi động (chưa gõ gì): lịch sử tìm gần đây + gợi ý kênh.
///
/// Một mạch cuộn duy nhất bằng sliver — lưới gợi ý tự là một viewport dọc, lồng
/// nó trong `ListView` là ném thẳng "Vertical viewport was given unbounded
/// height".
class _SearchHome extends StatelessWidget {
  final List<String> history;
  final List<Podcast> suggestions;
  final int columns;
  final PodcastBackend backend;

  /// Kho backend theo nguồn — thẻ gợi ý có thể đến từ nguồn khác.
  final BackendPool pool;
  final AudioPlayerController player;
  final LibraryStore? library;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onRemove;
  final VoidCallback onClearHistory;

  const _SearchHome({
    required this.history,
    required this.suggestions,
    required this.columns,
    required this.backend,
    required this.pool,
    required this.player,
    required this.library,
    required this.onSelect,
    required this.onRemove,
    required this.onClearHistory,
  });

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty && suggestions.isEmpty) {
      return const EmptyView(
        icon: Icons.search_rounded,
        message: 'Nhập từ khoá để tìm kênh',
        hint: 'Tìm theo tên chương trình hoặc tên tác giả.',
      );
    }
    return CustomScrollView(
      slivers: [
        if (history.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.loose,
              0,
              AppSpace.loose,
              AppSpace.normal,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(
                    title: 'Gần đây',
                    onSeeAll: onClearHistory,
                    seeAllLabel: 'Xoá hết',
                  ),
                  Wrap(
                    spacing: AppSpace.normal,
                    runSpacing: AppSpace.normal,
                    children: [
                      // InputChip chứ không phải pill: mỗi từ khoá có dấu "x"
                      // riêng — gõ nhầm một lần không phải dọn sạch lịch sử.
                      for (final t in history)
                        InputChip(
                          label: Text(t),
                          avatar: const Icon(Icons.history_rounded, size: 16),
                          onPressed: () => onSelect(t),
                          onDeleted: () => onRemove(t),
                          deleteIconColor: context.palette.textFaint,
                          tooltip: 'Tìm lại "$t"',
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (suggestions.isNotEmpty) ...[
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.tight),
              child: SectionHeader(title: 'Gợi ý cho bạn'),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.loose,
              0,
              AppSpace.loose,
              AppSpace.section,
            ),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: AppSpace.loose,
                crossAxisSpacing: AppSpace.loose,
                childAspectRatio: 0.78,
              ),
              itemCount: suggestions.length,
              itemBuilder: (context, i) => PodcastCard(
                podcast: suggestions[i],
                backend: backend,
                pool: pool,
                player: player,
                library: library,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
