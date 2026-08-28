/// Khả năng mà một nguồn podcast hỗ trợ — UI dùng để ẩn/hiện chức năng.
class PodcastCapabilities {
  final bool search;
  final bool categories;
  final bool detail;

  const PodcastCapabilities({
    this.search = false,
    this.categories = false,
    this.detail = true,
  });
}
