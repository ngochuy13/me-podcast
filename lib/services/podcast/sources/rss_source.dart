import '../podcast_capabilities.dart';
import '../podcast_source.dart';
import 'rss_backend.dart';

/// Nguồn RSS — đọc feed podcast **thật** từ các nhà đài VN (VnExpress, VOV,
/// VietNamNet, Vietcetera...). Mỗi kênh có feed thật đã probe 200; demo feed
/// nhúng chỉ còn là fallback ngoại tuyến (không mạng vẫn phát được), không bao
/// giờ là đường chính.
///
/// Là nguồn mặc định: khi ngoại tuyến (hoặc chưa cấu hình kênh) vẫn có dữ liệu
/// xem được nhờ bộ demo feed nhúng trong [RssBackend].
const PodcastSource rssSource = PodcastSource(
  id: 'rss',
  label: 'RSS Podcast',
  host: 'chuẩn RSS',
  description: 'Đọc feed podcast thật từ các nhà đài Việt Nam',
  build: RssBackend.new,
  capabilities: PodcastCapabilities(search: true, categories: true),
);
