import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/podcast.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/pill_choice.dart';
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
  final AudioPlayerController player;
  final Prefs prefs;
  final LibraryStore? library;
  const SearchPage({
    super.key,
    required this.backend,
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

  @override
  void initState() {
    super.initState();
    _history = widget.prefs.searchHistory;
    _query.addListener(_onQueryChanged);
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
      final list = await widget.backend.search(term);
      if (!mounted || gen != _generation) return; // kết quả đã cũ
      setState(() {
        _results = list.items;
        _loading = false;
      });
      if (mounted) prefetchArtwork(context, list.items, count: 8);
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
        onSelect: _submit,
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

  double get _width => MediaQuery.sizeOf(context).width;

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

/// Trạng thái chưa nhập gì: gợi ý + lịch sử tìm gần đây dạng pill.
class _SearchHome extends StatelessWidget {
  final List<String> history;
  final ValueChanged<String> onSelect;
  final VoidCallback onClearHistory;
  const _SearchHome({
    required this.history,
    required this.onSelect,
    required this.onClearHistory,
  });

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return const EmptyView(
        icon: Icons.search_rounded,
        message: 'Nhập từ khoá để tìm kênh',
        hint: 'Tìm theo tên chương trình hoặc tên tác giả.',
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpace.loose),
      children: [
        SectionHeader(
          title: 'Gần đây',
          onSeeAll: onClearHistory,
          seeAllLabel: 'Xoá',
        ),
        Wrap(
          spacing: AppSpace.normal,
          runSpacing: AppSpace.normal,
          children: [
            for (final t in history)
              PillChoice(
                label: t,
                selected: false,
                icon: Icons.history_rounded,
                onTap: () => onSelect(t),
              ),
          ],
        ),
      ],
    );
  }
}
