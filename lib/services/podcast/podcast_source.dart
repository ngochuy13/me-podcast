import '../../models/podcast.dart';
import '../../models/episode.dart';
import '../../models/category.dart';
import '../podcast_backend.dart';
import 'podcast_capabilities.dart';

/// Mô tả một nguồn podcast: nhãn hiển thị, khả năng, và cách dựng client.
///
/// Là **hằng số** nên UI đọc được nhãn/khả năng của mọi nguồn mà không phải
/// khởi tạo client nào. Thêm nguồn = khai một [PodcastSource] cạnh client của
/// nó rồi thêm vào `SourceRegistry.all`.
class PodcastSource {
  /// Khoá bền, dùng làm khoá lưu (nguồn đang chọn).
  /// **Không đổi** sau khi phát hành — đổi là người dùng mất cấu hình.
  final String id;

  /// Tên hiển thị trong bộ chọn nguồn.
  final String label;

  /// Host API — hiện dưới nhãn cho người dùng biết đang lấy dữ liệu ở đâu.
  final String host;

  /// Mô tả ngắn nội dung nguồn.
  final String description;

  final PodcastCapabilities capabilities;

  /// Dựng client mới. Facade gọi mỗi lần đổi nguồn.
  final PodcastBackend Function() build;

  const PodcastSource({
    required this.id,
    required this.label,
    required this.host,
    required this.description,
    required this.build,
    this.capabilities = const PodcastCapabilities(),
  });

  @override
  bool operator ==(Object other) => other is PodcastSource && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Danh sách kênh (kết quả home/feed/tìm kiếm).
class PodcastList {
  final List<Podcast> items;
  final int? total;

  const PodcastList({required this.items, this.total});

  factory PodcastList.empty() =>
      const PodcastList(items: <Podcast>[]);
}

/// Danh sách tập của một kênh.
class EpisodeList {
  final List<Episode> items;
  final int? total;

  const EpisodeList({required this.items, this.total});

  factory EpisodeList.empty() =>
      const EpisodeList(items: <Episode>[]);
}

/// Danh sách thể loại.
class CategoryList {
  final List<Category> items;

  const CategoryList({required this.items});

  factory CategoryList.empty() =>
      const CategoryList(items: <Category>[]);
}
