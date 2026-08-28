import '../../models/episode.dart';

/// Mục "đang nghe / đã nghe" — một tập người dùng đã phát, kèm tiến độ để
/// resume và hiển thị thanh "Nghe tiếp".
class ListenEntry {
  final String keyId; // 'podcastId:episodeId' — khoá duy nhất
  final String podcastId;
  final String podcastName;
  final String? artworkUrl;
  final String episodeId;
  final String episodeName;
  final int episodeIndex;
  final Duration position;
  final Duration duration;
  final DateTime updatedAt;

  /// Đã phát hết tập (>= 98%) — không còn nằm trong "Nghe tiếp" nữa.
  final bool finished;

  const ListenEntry({
    required this.keyId,
    required this.podcastId,
    required this.podcastName,
    required this.artworkUrl,
    required this.episodeId,
    required this.episodeName,
    required this.episodeIndex,
    required this.position,
    required this.duration,
    required this.updatedAt,
    this.finished = false,
  });

  double get progress {
    if (duration.inMilliseconds <= 0) return 0;
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  ListenEntry copyWith({
    Duration? position,
    Duration? duration,
    DateTime? updatedAt,
    bool? finished,
  }) =>
      ListenEntry(
        keyId: keyId,
        podcastId: podcastId,
        podcastName: podcastName,
        artworkUrl: artworkUrl,
        episodeId: episodeId,
        episodeName: episodeName,
        episodeIndex: episodeIndex,
        position: position ?? this.position,
        duration: duration ?? this.duration,
        updatedAt: updatedAt ?? this.updatedAt,
        finished: finished ?? this.finished,
      );

  Map<String, dynamic> toJson() => {
        'key': keyId,
        'pid': podcastId,
        'pname': podcastName,
        'art': artworkUrl,
        'eid': episodeId,
        'ename': episodeName,
        'ei': episodeIndex,
        'pos': position.inMilliseconds,
        'dur': duration.inMilliseconds,
        'at': updatedAt.millisecondsSinceEpoch,
        'fin': finished,
      };

  factory ListenEntry.fromJson(Map<String, dynamic> m) => ListenEntry(
        keyId: m['key']?.toString() ?? '',
        podcastId: m['pid']?.toString() ?? '',
        podcastName: m['pname']?.toString() ?? '',
        artworkUrl: m['art']?.toString(),
        episodeId: m['eid']?.toString() ?? '',
        episodeName: m['ename']?.toString() ?? '',
        episodeIndex: (m['ei'] as num?)?.toInt() ?? 0,
        position: Duration(milliseconds: (m['pos'] as num?)?.toInt() ?? 0),
        duration: Duration(milliseconds: (m['dur'] as num?)?.toInt() ?? 0),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (m['at'] as num?)?.toInt() ?? 0,
        ),
        finished: m['fin'] == true,
      );
}

/// Một tập người dùng lưu nhớ (đánh dấu) để phát lại sau.
class SavedEpisode {
  final String podcastId;
  final String podcastName;
  final String? artworkUrl;
  final Episode episode;

  const SavedEpisode({
    required this.podcastId,
    required this.podcastName,
    required this.artworkUrl,
    required this.episode,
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
      };

  factory SavedEpisode.fromJson(Map<String, dynamic> m) => SavedEpisode(
        podcastId: m['pid']?.toString() ?? '',
        podcastName: m['pname']?.toString() ?? '',
        artworkUrl: m['art']?.toString(),
        episode: Episode(
          id: m['eid']?.toString() ?? '',
          name: m['ename']?.toString() ?? '',
          index: (m['ei'] as num?)?.toInt() ?? 0,
          audioUrl: m['url']?.toString() ?? '',
          duration:
              Duration(milliseconds: (m['dur'] as num?)?.toInt() ?? 0),
        ),
      );
}
