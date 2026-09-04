import 'dart:convert';

import '../../../models/podcast.dart';

/// Bóc response JSON của Apple iTunes Search API (media=podcast).
///
/// Parse **trong vùng try-catch toàn bộ**: dù đoạn JSON lạ thế nào, trả về list
/// rỗng thay vì ném — gọi từ tìm kiếm là đường phụ, hỏng không được làm sập.
class ItunesParser {
  ItunesParser._();

  static List<Podcast> parseResults(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return const [];
      final list = decoded['results'];
      if (list is! List) return const [];
      final out = <Podcast>[];
      for (final item in list) {
        if (item is! Map<String, dynamic>) continue;
        final p = _fromJson(item);
        if (p != null) out.add(p);
      }
      return out;
    } catch (_) {
      // JSON hỏng/khác shape -> coi như không có kết quả, không ném.
      return const [];
    }
  }

  /// Map một item kết quả của iTunes về [Podcast].
  ///
  /// `id` dùng `collectionId` số ổn định của Apple làm khoá bền; `feedUrl` vẫn
  /// giữ để mở nguồn ngoài app. Thiếu trường bắt buộc thì bỏ qua item đó.
  static Podcast? _fromJson(Map<String, dynamic> item) {
    final id = item['collectionId'];
    final name = item['collectionName']?.toString();
    if (id == null || name == null || name.isEmpty) return null;

    final author = item['artistName']?.toString() ?? '';
    final artwork =
        item['artworkUrl100']?.toString() ?? item['artworkUrl600']?.toString();
    final genre = item['primaryGenreName']?.toString();
    final count = item['trackCount'];

    return Podcast(
      id: id.toString(),
      name: name,
      slug: id.toString(),
      description: '',
      author: author,
      episodeCount: count is num ? count.toInt() : 0,
      updatedAt: _parseDate(item['releaseDate']?.toString()),
      artwork: PodcastArtwork(url: artwork),
      genres: genre == null || genre.isEmpty ? const [] : [genre],
      feedUrl:
          item['feedUrl']?.toString() ??
          item['collectionViewUrl']?.toString() ??
          '',
    );
  }

  /// Ngày release của iTunes dạng `yyyy-MM-ddTHH:mm:ssZ` (UTC).
  static DateTime? _parseDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }
}
