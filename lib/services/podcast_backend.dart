import 'package:flutter/foundation.dart' show ValueNotifier;

import '../models/podcast.dart';
import 'podcast/podcast_source.dart';

/// Facade mà UI gọi — mỗi nguồn cài client thật xử lý theo cách của nó.
abstract class PodcastBackend {
  /// Cờ nguồn còn sống — `false` khi các request mạng liên tiếp không với tới
  /// được host. UI đọc để báo "nguồn đang lỗi". Sống theo instance backend nên
  /// mỗi nguồn chỉ có cờ riêng, đổi nguồn (build client mới) là tự về `true`.
  final ValueNotifier<bool> healthy = ValueNotifier(true);

  /// Xoá cache (bìa, feed) khi đổi nguồn hoặc bảo trì.
  void clearCache() {}

  // ----- Danh sách chính (home feed) -----

  /// Trang 1 không tham số — chạy được mọi nguồn.
  Future<PodcastList> fetchFresh();

  /// Trang tiếp theo của nguồn (nếu có phân trang). Trả [PodcastList.empty]
  /// nếu hết dữ liệu.
  Future<PodcastList> fetchMore({String? cursor});

  // ----- Chi tiết -----

  Future<Podcast> fetchPodcast(String id);

  /// Danh sách tập của kênh.
  Future<EpisodeList> fetchEpisodes(String podcastId);

  // ----- Tìm kiếm & thể loại (tuỳ nguồn) -----

  Future<PodcastList> search(String keyword);

  Future<CategoryList> fetchCategories();
}
