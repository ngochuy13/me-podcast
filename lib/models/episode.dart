/// Một tập audio trong podcast.
///
/// Model thuần dữ liệu — mỗi nguồn tự dịch qua mapper của nó.
class Episode {
  final String id;
  final String name;
  final int index; // thứ tự tập trong kênh, 1-based
  final String description;
  final Duration duration;
  final DateTime? publishedAt;
  final String audioUrl; // link file âm thanh để phát
  final double reviewScore;

  const Episode({
    required this.id,
    required this.name,
    required this.index,
    required this.audioUrl,
    this.description = '',
    this.duration = Duration.zero,
    this.publishedAt,
    this.reviewScore = 0,
  });

  /// Có đủ thông tin để phát được không.
  bool get isPlayable => audioUrl.isNotEmpty;
}

/// Mục rút gọn cho danh sách phát — đủ để điều hướng tập trước/sau.
class EpisodeNavItem {
  final String id;
  final int number;
  final String name;
  final String audioUrl;

  const EpisodeNavItem({
    required this.id,
    required this.number,
    required this.name,
    required this.audioUrl,
  });

  factory EpisodeNavItem.fromEpisode(Episode e) => EpisodeNavItem(
    id: e.id,
    number: e.index,
    name: e.name,
    audioUrl: e.audioUrl,
  );
}
