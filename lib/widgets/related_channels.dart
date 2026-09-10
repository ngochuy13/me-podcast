import 'package:flutter/material.dart';

import '../models/podcast.dart';
import '../services/aggregate/backend_pool.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import 'podcast_card.dart';
import 'section_header.dart';

/// Dải "Cùng thể loại" dưới trang chi tiết — kênh chia sẻ thể loại với kênh đang
/// xem, tránh để người xem hết một kênh là bí lối (dead-end).
///
/// Nguồn dữ liệu là feed tươi của nguồn, lọc theo thể loại — đủ gần gũi mà không
/// cần thêm endpoint. Lỗi/trống thì ẩn hẳn dải: phần này là phụ, không được làm
/// xấu trang chi tiết.
class RelatedChannels extends StatefulWidget {
  final Podcast podcast;
  final PodcastBackend backend;

  /// Kho backend theo nguồn — dải gợi ý có thể trỏ sang kênh của nguồn khác.
  final BackendPool pool;
  final AudioPlayerController player;
  final LibraryStore? library;

  const RelatedChannels({
    super.key,
    required this.podcast,
    required this.backend,
    required this.pool,
    required this.player,
    this.library,
  });

  @override
  State<RelatedChannels> createState() => _RelatedChannelsState();
}

class _RelatedChannelsState extends State<RelatedChannels> {
  List<Podcast> _related = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final genres = widget.podcast.genres;
    if (genres.isEmpty) return; // không có thể loại -> không có gì để gợi ý
    try {
      final list = await widget.backend.fetchFresh();
      if (!mounted) return;
      final lower = {for (final g in genres) g.toLowerCase()};
      final related = list.items
          .where(
            (p) =>
                p.id != widget.podcast.id &&
                p.genres.any((g) => lower.contains(g.toLowerCase())),
          )
          .take(10)
          .toList();
      if (mounted) setState(() => _related = related);
    } catch (_) {
      // Ẩn dải khi không tải được — gợi ý là phụ.
    }
  }

  @override
  Widget build(BuildContext context) {
    final related = _related;
    if (related.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Cùng thể loại'),
        SizedBox(
          height: 210,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 8),
            itemCount: related.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final pod = related[i];
              return SizedBox(
                width: 140,
                child: PodcastCard(
                  podcast: pod,
                  backend: widget.backend,
                  pool: widget.pool,
                  player: widget.player,
                  library: widget.library,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
