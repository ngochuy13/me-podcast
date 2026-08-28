import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/podcast.dart';
import '../services/library/library_store.dart';
import '../services/podcast_backend.dart';
import '../services/player/audio_player_controller.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/responsive.dart';
import '../widgets/continue_listening.dart';
import '../widgets/podcast_card.dart';
import 'search_page.dart';

/// Tab "Mới" — mô phỏng trang chủ me-truyen-chu: app bar có nút tìm kiếm,
/// bộ lọc thể loại dạng pill, hàng "Nghe tiếp", rồi lưới kênh mới cập nhật.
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
  late Future<List<Podcast>> _future;
  List<Category> _categories = const [];
  String? _filterId; // category id; null = tất cả

  @override
  void initState() {
    super.initState();
    _load();
    _loadCategories();
  }

  void _load() {
    _future = widget.backend
        .fetchFresh()
        .then((list) => list.items)
        .catchError((_) => <Podcast>[]);
  }

  Future<void> _loadCategories() async {
    final cats = await widget.backend
        .fetchCategories()
        .then((l) => l.items)
        .catchError((_) => <Category>[]);
    if (!mounted) return;
    setState(() => _categories = cats);
  }

  List<Podcast> _applyFilter(List<Podcast> all) {
    final id = _filterId;
    if (id == null || id.isEmpty) return all;
    return all.where((p) => p.genres.any((g) => g.toLowerCase() == id)).toList();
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
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.podcasts, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            const Text('Mê Podcast'),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _openSearch,
            icon: const Icon(Icons.search_rounded),
            tooltip: 'Tìm kênh',
          ),
          IconButton(
            onPressed: () => setState(_load),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Làm mới',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: FutureBuilder<List<Podcast>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const _HomeSkeleton();
          }
          final podcasts = _applyFilter(snap.data ?? const []);
          return RefreshIndicator(
            onRefresh: () async {
              setState(_load);
              await _future;
            },
            child: ContentWidth(
              maxWidth: 1200,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.loose,
                  vertical: AppSpace.normal,
                ),
                children: [
                  ContinueListening(
                    library: widget.library,
                    player: widget.player,
                    backend: widget.backend,
                  ),
                  const SizedBox(height: 4),
                  if (_categories.length > 1) _genreFilterBar(),
                  const SizedBox(height: 8),
                  Text(
                    'Kênh mới cập nhật',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 320,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: podcasts.length,
                    itemBuilder: (context, i) => PodcastCard(
                      podcast: podcasts[i],
                      backend: widget.backend,
                      player: widget.player,
                      library: widget.library,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Thanh pill chọn thể loại (giống bản chữ) — có thêm "Tất cả".
  Widget _genreFilterBar() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _PillChoice(
            label: 'Tất cả',
            selected: _filterId == null,
            onTap: () => setState(() => _filterId = null),
          ),
          for (final c in _categories.where((c) => c.id.isNotEmpty))
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _PillChoice(
                label: c.name,
                selected: _filterId == c.id,
                onTap: () => setState(() => _filterId = c.id),
              ),
            ),
        ],
      ),
    );
  }
}

/// Thanh pill lựa chọn (sao chép tinh gọn từ `PillChoice` của bản chữ).
class _PillChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _PillChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
      backgroundColor: scheme.surfaceContainerLow,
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
