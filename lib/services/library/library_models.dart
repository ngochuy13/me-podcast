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
  }) => ListenEntry(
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
      duration: Duration(milliseconds: (m['dur'] as num?)?.toInt() ?? 0),
    ),
  );
}

/// Mốc "đã thấy tới đâu" của một kênh đã lưu.
///
/// App biết người dùng lưu kênh nào nhưng **không bao giờ tự biết kênh đã ra
/// thêm tập** — phải đi hỏi lại nguồn rồi so với con số lần trước. [seen] là số
/// tập lúc người dùng mở kênh ra lần gần nhất; [total] là số tập lần hỏi gần
/// nhất thấy được.
///
/// [seen] `== 0` nghĩa là chưa có mốc: không mốc thì không bao giờ báo "tập
/// mới" — báo bừa một lần là lần sau không ai tin cái huy hiệu nữa.
class ChannelMark {
  final int seen;
  final int total;

  /// Lần gần nhất đi hỏi nguồn — `null` là chưa hỏi lần nào.
  final DateTime? checkedAt;

  const ChannelMark({this.seen = 0, this.total = 0, this.checkedAt});

  /// Số tập vừa ra thêm kể từ lần mở kênh gần nhất.
  int get fresh {
    if (seen <= 0) return 0;
    return total <= seen ? 0 : total - seen;
  }

  ChannelMark copyWith({int? seen, int? total, DateTime? checkedAt}) =>
      ChannelMark(
        seen: seen ?? this.seen,
        total: total ?? this.total,
        checkedAt: checkedAt ?? this.checkedAt,
      );

  Map<String, dynamic> toJson() => {
    'seen': seen,
    'total': total,
    'at': checkedAt?.millisecondsSinceEpoch,
  };

  factory ChannelMark.fromJson(Map<String, dynamic> m) => ChannelMark(
    seen: (m['seen'] as num?)?.toInt() ?? 0,
    total: (m['total'] as num?)?.toInt() ?? 0,
    checkedAt: m['at'] is num
        ? DateTime.fromMillisecondsSinceEpoch((m['at'] as num).toInt())
        : null,
  );
}
