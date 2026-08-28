import 'dart:async';

import 'package:flutter/material.dart';

import '../models/podcast.dart';
import '../services/library/library_store.dart';
import '../services/podcast_backend.dart';
import '../services/player/audio_player_controller.dart';
import '../services/prefs.dart';
import '../widgets/podcast_card.dart';

/// Trang Tìm kiếm — ô tìm theo tên/tác giả, lịch sử tìm gần đây, kết quả lưới.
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
  Future<List<Podcast>>? _results;
  late List<String> _history;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _history = widget.prefs.searchHistory;
    _query.addListener(_onQueryChanged);
  }

  void _onQueryChanged() {
    // Tìm theo từng từ khoá — gom gõ nhanh lại bằng debounce ngắn, tránh bắn
    // một request cho mỗi ký tự.
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _search(_query.text.trim());
    });
  }

  /// Đổi từ khoá đang tìm, cập nhật kết quả (nếu rỗng thì về màn lịch sử).
  void _search(String term) {
    if (!mounted) return;
    setState(() {
      _results = term.isEmpty
          ? null
          : widget.backend
              .search(term)
              .then((l) => l.items)
              .catchError((_) => <Podcast>[]);
    });
  }

  /// Nộp tìm kiếm (Enter / chọn từ lịch sử) — chạy ngay, lưu vào lịch sử.
  Future<void> _submit(String term) async {
    if (term.isEmpty) return;
    _debounce?.cancel();
    _query.text = term;
    _query.selection = TextSelection.collapsed(offset: term.length);
    _search(term);
    setState(() => _history = widget.prefs.searchHistory);
    await widget.prefs.addSearchTerm(term);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _query,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Tìm kênh podcast…',
            prefixIcon: Icon(Icons.search),
            border: InputBorder.none,
            filled: false,
          ),
          onSubmitted: _submit,
        ),
      ),
      body: _results == null
          ? _SearchHome(
              history: _history,
              onSelect: _submit,
              onClearHistory: () async {
                await widget.prefs.clearSearchHistory();
                setState(() => _history = const []);
              },
            )
          : _Results(
              future: _results!,
              backend: widget.backend,
              player: widget.player,
              library: widget.library,
            ),
    );
  }
}

/// Trạng thái chưa nhập gì: hiện lịch sử tìm gần đây (nếu có).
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
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('Nhập từ khoá để tìm kênh theo tên hoặc tác giả'),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Gần đây',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            TextButton(
              onPressed: onClearHistory,
              child: const Text('Xoá'),
            ),
          ],
        ),
        for (final t in history)
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(t),
            onTap: () => onSelect(t),
          ),
      ],
    );
  }
}

/// Kết quả tìm kiếm dạng lưới thẻ.
class _Results extends StatelessWidget {
  final Future<List<Podcast>> future;
  final PodcastBackend backend;
  final AudioPlayerController player;
  final LibraryStore? library;
  const _Results({
    required this.future,
    required this.backend,
    required this.player,
    this.library,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Podcast>>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snap.data ?? const [];
        if (items.isEmpty) {
          return const Center(child: Text('Không tìm thấy kênh nào'));
        }
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 320,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            childAspectRatio: 0.78,
          ),
          itemCount: items.length,
          itemBuilder: (context, i) => PodcastCard(
            podcast: items[i],
            backend: backend,
            player: player,
            library: library,
          ),
        );
      },
    );
  }
}
