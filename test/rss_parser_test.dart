import 'package:flutter_test/flutter_test.dart';
import 'package:me_podcast/services/podcast/sources/rss_feed_catalog.dart';
import 'package:me_podcast/services/podcast/sources/rss_parser.dart';

void main() {
  group('RssParser', () {
    test('parses demo feed into podcast + episodes', () {
      final spec = RssFeedCatalog.channels.first;
      final result = RssParser.parse(spec.demoFeed, spec);
      expect(result, isNotNull);

      final p = result!.podcast;
      expect(p.name, isNotEmpty);
      expect(p.author, isNotEmpty);
      expect(p.episodeCount, greaterThan(0));
      expect(p.artwork.url, isNotNull);

      expect(result.episodes, isNotEmpty);
      final first = result.episodes.first;
      expect(first.name, isNotEmpty);
      expect(first.audioUrl, isNotEmpty);
      expect(first.isPlayable, isTrue);
      // Thứ tự tập tăng dần.
      expect(result.episodes.first.index, 1);
      expect(result.episodes.last.index, result.episodes.length);
    });

    test('each demo channel is playable (has audio url + duration)', () {
      for (final spec in RssFeedCatalog.channels) {
        final result = RssParser.parse(spec.demoFeed, spec);
        expect(result, isNotNull, reason: 'channel ${spec.id}');
        expect(result!.episodes, isNotEmpty);
        for (final e in result.episodes) {
          expect(e.isPlayable, isTrue, reason: 'episode ${e.id}');
        }
      }
    });

    test('returns null on non-RSS garbage', () {
      expect(
        RssParser.parse('not xml at all', RssFeedCatalog.channels.first),
        isNull,
      );
    });

    test('parses itunes:duration variants', () {
      // Dùng parser trực tiếp qua 1 feed giả.
      const feed = '''
        <rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd">
          <channel>
            <title>A</title><description>d</description>
            <item>
              <title>E1</title>
              <enclosure url="https://x/a.mp3" type="audio/mpeg" />
              <itunes:duration>01:02:03</itunes:duration>
            </item>
            <item>
              <title>E2</title>
              <enclosure url="https://x/b.mp3" type="audio/mpeg" />
              <itunes:duration>04:05</itunes:duration>
            </item>
            <item>
              <title>E3</title>
              <enclosure url="https://x/c.mp3" type="audio/mpeg" />
              <itunes:duration>90</itunes:duration>
            </item>
          </channel>
        </rss>''';
      final r = RssParser.parse(feed, RssFeedCatalog.channels.first)!;
      expect(
        r.episodes[0].duration,
        const Duration(hours: 1, minutes: 2, seconds: 3),
      );
      expect(r.episodes[1].duration, const Duration(minutes: 4, seconds: 5));
      expect(r.episodes[2].duration, const Duration(seconds: 90));
    });
  });
}
