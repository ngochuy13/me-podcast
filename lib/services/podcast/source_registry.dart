import 'podcast_source.dart';
import 'sources/rss_source.dart';
import 'sources/rss_source_v2.dart';

/// Đăng ký toàn bộ nguồn podcast của app. Thêm nguồn = thêm vào đây.
class SourceRegistry {
  SourceRegistry._();

  /// Nguồn mặc định — luôn có, chạy offline (feed demo nhúng sẵn).
  static const String defaultId = 'rss';

  static final List<PodcastSource> all = [
    rssSource,
    rssSourceV2,
  ];

  static PodcastSource byId(String id) {
    for (final s in all) {
      if (s.id == id) return s;
    }
    return all.first;
  }
}
