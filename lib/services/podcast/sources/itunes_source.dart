import '../podcast_capabilities.dart';
import '../podcast_source.dart';
import 'itunes_backend.dart';

/// Nguồn provider: tìm kênh podcast qua **Apple iTunes Search API** (không cần
/// key). Gõ từ khoá là ra kênh thật trên toàn cầu; kênh VN nổi bật được nối sẵn
/// vào danh mục RSS (xem [ItunesBackend]).
const PodcastSource itunesSource = PodcastSource(
  id: 'itunes-search',
  label: 'iTunes Search',
  host: 'Apple iTunes Search',
  description: 'Tra cứu kho podcast toàn cầu của Apple',
  build: ItunesBackend.new,
  // Chỉ search + detail. categories để false vì API không trả danh mục tĩnh.
  capabilities: PodcastCapabilities(search: true, detail: true),
);
