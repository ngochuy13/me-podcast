import '../../podcast_backend.dart';
import '../podcast_capabilities.dart';
import '../podcast_source.dart';
import 'rss_feed_catalog_v2.dart';
import 'rss_backend.dart';

/// Nguồn RSS thứ hai — cùng giao thức RSS nhưng một bộ kênh demo khác (Nghệ
/// thuật & Đời sống). Minh hoạ cơ chế "plugin nguồn": thêm nguồn mới chỉ cần
/// khai thêm một [PodcastSource] vào [SourceRegistry].
const PodcastSource rssSourceV2 = PodcastSource(
  id: 'rss-culture',
  label: 'RSS Nghệ thuật & Đời sống',
  host: 'chuẩn RSS',
  description: 'Kênh demo về văn học, ẩm thực và lịch sử Việt Nam',
  build: _buildV2,
  capabilities: PodcastCapabilities(search: true, categories: true),
);

PodcastBackend _buildV2() {
  return RssBackend(channels: RssFeedCatalogV2.channels);
}
