import '../podcast_capabilities.dart';
import '../podcast_source.dart';
import 'rss_backend.dart';

/// Nguồn RSS — đọc feed podcast chuẩn từ nhiều kênh công khai + demo feed nhúng.
///
/// Là nguồn mặc định: khi ngoại tuyến (hoặc chưa cấu hình kênh) vẫn có dữ liệu
/// xem được nhờ bộ feed demo nhúng sẵn trong [RssBackend].
const PodcastSource rssSource = PodcastSource(
  id: 'rss',
  label: 'RSS Podcast',
  host: 'chuẩn RSS',
  description: 'Đọc feed podcast công khai + demo feed nhúng sẵn',
  build: RssBackend.new,
  capabilities: PodcastCapabilities(search: true, categories: true),
);
