import '../../models/episode.dart';

/// Một tập đã tải về máy (phát offline). Metadata gọn để tái lập thành
/// [Episode] khi phát mở lại — không cần lấy lại từ nguồn.
class DownloadedEpisode {
  final String podcastId;
  final String podcastName;
  final String? artworkUrl;
  final Episode episode;

  /// Đường dẫn file âm thanh đã lưu (trong thư mục app documents).
  final String filePath;

  /// Kích thước file (bytes) — hiển thị dung lượng đã dùng.
  final int sizeBytes;

  const DownloadedEpisode({
    required this.podcastId,
    required this.podcastName,
    required this.artworkUrl,
    required this.episode,
    required this.filePath,
    required this.sizeBytes,
  });

  Map<String, dynamic> toJson() => {
        'pid': podcastId,
        'pname': podcastName,
        'art': artworkUrl,
        'eid': episode.id,
        'ename': episode.name,
        'ei': episode.index,
        'url': episode.audioUrl,
        'dur': episode.duration.inMilliseconds,
        'file': filePath,
        'size': sizeBytes,
      };

  factory DownloadedEpisode.fromJson(Map<String, dynamic> m) {
    final episode = Episode(
      id: m['eid']?.toString() ?? '',
      name: m['ename']?.toString() ?? '',
      index: (m['ei'] as num?)?.toInt() ?? 0,
      audioUrl: m['url']?.toString() ?? '',
      duration: Duration(milliseconds: (m['dur'] as num?)?.toInt() ?? 0),
    );
    return DownloadedEpisode(
      podcastId: m['pid']?.toString() ?? '',
      podcastName: m['pname']?.toString() ?? '',
      artworkUrl: m['art']?.toString(),
      episode: episode,
      filePath: m['file']?.toString() ?? '',
      sizeBytes: (m['size'] as num?)?.toInt() ?? 0,
    );
  }
}
