import 'package:xml/xml.dart' as xml;

import '../../../models/podcast.dart';
import '../../../models/episode.dart';
import 'rss_feed_catalog.dart';

/// Kết quả parse một feed: kênh + danh sách tập.
class RssParseResult {
  final Podcast podcast;
  final List<Episode> episodes;

  const RssParseResult({required this.podcast, required this.episodes});
}

/// Parse chuẩn RSS 2.0 podcast (kèm namespace `itunes:`).
class RssParser {
  RssParser._();

  /// Parse body RSS về [RssParseResult]. Trả null nếu body không phải RSS hợp
  /// lệ (không có element `channel`).
  static RssParseResult? parse(String body, RssChannelSpec spec) {
    final xml.XmlDocument doc;
    try {
      doc = xml.XmlDocument.parse(body);
    } catch (_) {
      return null;
    }
    final channel = doc.findAllElements('channel').firstOrNull;
    if (channel == null) return null;

    final name = _text(channel, 'title') ?? spec.fallbackName;
    final author = _text(channel, 'itunes:author') ??
        _text(channel, 'author') ??
        spec.fallbackAuthor;
    final description = _text(channel, 'description') ??
        _text(channel, 'itunes:summary') ??
        '';
    final rawArtwork = _imageUrl(channel);

    final podcast = Podcast(
      id: spec.id,
      name: name,
      slug: spec.id,
      description: description,
      author: author,
      episodeCount: channel.findElements('item').length,
      updatedAt: _rfc822ToDate(_text(channel, 'lastBuildDate')),
      artwork: PodcastArtwork(url: rawArtwork ?? spec.fallbackArtwork),
      genres: spec.genres,
      feedUrl: spec.feedUrl,
    );

    final episodes = <Episode>[];
    var idx = 1;
    for (final item in channel.findElements('item')) {
      final audioUrl = _enclosureUrl(item) ?? _text(item, 'link') ?? '';
      if (audioUrl.isEmpty) continue;
      episodes.add(
        Episode(
          id: '${spec.id}-$idx',
          name: _text(item, 'title') ?? 'Tập $idx',
          index: idx,
          description: _text(item, 'description') ??
              _text(item, 'itunes:summary') ??
              '',
          duration: _parseDuration(_text(item, 'itunes:duration')),
          publishedAt: _rfc822ToDate(_text(item, 'pubDate')),
          audioUrl: audioUrl,
        ),
      );
      idx++;
    }

    return RssParseResult(podcast: podcast, episodes: episodes);
  }

  static String? _text(xml.XmlElement parent, String tag) {
    final el = parent.findElements(tag).firstOrNull;
    return el?.innerText.trim();
  }

  static String? _imageUrl(xml.XmlElement channel) {
    final itunes = channel.findElements('itunes:image').firstOrNull;
    final href = itunes?.getAttribute('href');
    if (href != null && href.isNotEmpty) return href;
    final img = channel.findElements('image').firstOrNull;
    return _text(img ?? channel, 'url');
  }

  static String? _enclosureUrl(xml.XmlElement item) {
    // Thẻ <enclosure url="..." type="audio/...">.
    final enc = item
        .findElements('enclosure')
        .where((e) => _isAudioType(e.getAttribute('type')))
        .firstOrNull;
    final url = enc?.getAttribute('url');
    if (url != null && url.isNotEmpty) return url;

    // Fallback: <enclosure> không có type, chỉ có url.
    final any = item.findElements('enclosure').firstOrNull;
    final anyUrl = any?.getAttribute('url');
    return (anyUrl != null && anyUrl.isNotEmpty) ? anyUrl : null;
  }

  static bool _isAudioType(String? type) {
    if (type == null || type.isEmpty) return true; // không rõ -> chấp nhận
    final t = type.toLowerCase();
    return t.contains('audio') ||
        t.endsWith('/mpeg') ||
        t.endsWith('/mp4') ||
        t.endsWith('/aac') ||
        t.endsWith('/ogg') ||
        t.endsWith('/wav');
  }

  /// Parse `itunes:duration` (H:MM:SS, MM:SS, hoặc giây). Trả Duration.zero khi
  /// không đọc được.
  static Duration _parseDuration(String? raw) {
    if (raw == null || raw.isEmpty) return Duration.zero;
    final parts = raw.trim().split(':');
    try {
      if (parts.length == 3) {
        final h = int.parse(parts[0]);
        final m = int.parse(parts[1]);
        final s = int.parse(parts[2]);
        return Duration(hours: h, minutes: m, seconds: s);
      }
      if (parts.length == 2) {
        final m = int.parse(parts[0]);
        final s = int.parse(parts[1]);
        return Duration(minutes: m, seconds: s);
      }
      return Duration(seconds: int.parse(parts[0]));
    } catch (_) {
      return Duration.zero;
    }
  }

  /// Parse ngày RFC 822 (dùng cho RSS) về [DateTime]. Trả null nếu sai định dạng.
  static DateTime? _rfc822ToDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw) ??
        DateTime.tryParse(raw.replaceFirst('GMT', '+0000'));
  }
}
