/// Một chương trình podcast (kênh), chuẩn hoá về dạng dùng chung cho mọi nguồn.
///
/// Model thuần dữ liệu — việc dịch JSON/RSS của từng nguồn nằm ở mapper.
class Podcast {
  final String id;
  final String name;
  final String slug;
  final String description;

  /// Tác giả/nhà sản xuất kênh.
  final String author;

  /// Số tập tải được (nếu nguồn cho biết).
  final int episodeCount;

  final DateTime? updatedAt; // ngày phát hành tập mới nhất
  final PodcastArtwork artwork; // ảnh bìa kênh

  // Thống kê hiển thị.
  final int subscriberCount;
  final double reviewScore;
  final List<String> genres;

  final String feedUrl; // link nguồn gốc (RSS/web) để mở ngoài app nếu cần

  const Podcast({
    required this.id,
    required this.name,
    required this.slug,
    required this.description,
    required this.author,
    required this.episodeCount,
    required this.artwork,
    this.updatedAt,
    this.subscriberCount = 0,
    this.reviewScore = 0,
    this.genres = const [],
    this.feedUrl = '',
  });

  /// Kênh rỗng — dùng khi nguồn trả thiếu thông tin.
  static const Podcast unknown = Podcast(
    id: '',
    name: '',
    slug: '',
    description: '',
    author: '',
    episodeCount: 0,
    artwork: PodcastArtwork(),
  );

  /// Vá những trường [other] có mà bản này thiếu (trang chi tiết mỏng hơn list).
  Podcast fillGapsFrom(Podcast other) => Podcast(
    id: id,
    name: name.isEmpty ? other.name : name,
    slug: slug.isEmpty ? other.slug : slug,
    description: description.isEmpty ? other.description : description,
    author: author.isEmpty ? other.author : author,
    episodeCount: episodeCount == 0 ? other.episodeCount : episodeCount,
    artwork: artwork.url == null ? other.artwork : artwork,
    updatedAt: updatedAt ?? other.updatedAt,
    subscriberCount: subscriberCount == 0
        ? other.subscriberCount
        : subscriberCount,
    reviewScore: reviewScore == 0 ? other.reviewScore : reviewScore,
    genres: genres.isEmpty ? other.genres : genres,
    feedUrl: feedUrl.isEmpty ? other.feedUrl : feedUrl,
  );

  DateTime? get tileDate => updatedAt;

  // ----- Lưu gọn cho lịch sử local (chỉ giữ trường cần render/mở lại) -----

  Map<String, dynamic> toStore() => {
    'id': id,
    'name': name,
    'slug': slug,
    'author': author,
    'cover': artwork.url,
    'episodes': episodeCount,
    'rate': reviewScore,
  };

  factory Podcast.fromStore(Map<String, dynamic> m) => Podcast(
    id: m['id']?.toString() ?? '',
    name: m['name']?.toString() ?? '',
    slug: m['slug']?.toString() ?? '',
    description: '',
    author: m['author']?.toString() ?? '',
    episodeCount: (m['episodes'] as num?)?.toInt() ?? 0,
    reviewScore: (m['rate'] as num?)?.toDouble() ?? 0,
    artwork: PodcastArtwork(url: m['cover']?.toString()),
  );
}

/// Ảnh bìa kênh/tập. Các nguồn trả nhiều dạng -> mapper quy về một url.
class PodcastArtwork {
  final String? url;

  const PodcastArtwork({this.url});

  String? get list => url;
  String? get cover => url;
}
