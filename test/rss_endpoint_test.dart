import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:me_podcast/services/podcast/sources/rss_backend.dart';
import 'package:me_podcast/services/podcast/sources/rss_feed_catalog.dart';

/// Thư mục fixture tuyệt đối — test runner bên cạnh máy ảo của môi trường đôi
/// lúc không nhìn thấy đường dẫn tương đối tới file lớn trong `test/fixtures`,
/// nên dùng đường dẫn tuyệt đối cho ổn định.
final String _fixtures =
    Platform.environment['FIXTURES'] ??
    '/Users/macbook/WorkPlace/GroupMe/me-podcast/test/fixtures';

/// Đọc fixture XML thật đã probe từ bước 1.
String _fixture(String name) => File('$_fixtures/$name.xml').readAsStringSync();

/// Client giả trả feed thật cho đúng URL của kênh, còn lại ném lỗi — test chỉ
/// được nói chuyện với đúng feed đã cấu hình.
http.Client _clientFor(RssChannelSpec spec, {String? body}) =>
    MockClient((req) async {
      if (req.url.toString() == spec.feedUrl) {
        final b = body ?? _fixture(spec.id);
        return http.Response.bytes(
          utf8.encode(b),
          200,
          headers: {'content-type': 'application/xml; charset=utf-8'},
        );
      }
      return http.Response('not found', 404);
    });

void main() {
  group('RssBackend với feed thật', () {
    test('mọi kênh trong catalog đều có feed thật (không example.invalid)', () {
      final bad = RssFeedCatalog.channels.where(
        (c) => c.feedUrl.contains('example.invalid'),
      );
      expect(bad, isEmpty, reason: 'feedUrl phải là URL thật đã probe');
      expect(RssFeedCatalog.channels, isNotEmpty);
    });

    test('parse feed real thành kênh + tập + enclosure hợp lệ', () async {
      final spec = RssFeedCatalog.channels.firstWhere(
        (c) => c.id == 'vnexpress',
      );
      final backend = RssBackend(channels: [spec], client: _clientFor(spec));

      final p = await backend.fetchPodcast(spec.id);
      expect(p.id, spec.id);
      expect(p.name, contains('VnExpress'));
      expect(p.artwork.url, isNotNull);
      expect(p.feedUrl, spec.feedUrl);

      final eps = await backend.fetchEpisodes(spec.id);
      expect(eps.items, isNotEmpty);
      final first = eps.items.first;
      expect(first.isPlayable, isTrue);
      // Media là audio thật của VnExpress, KHÔNG phải SoundHelix demo.
      expect(first.audioUrl, isNot(contains('soundhelix')));
      expect(first.audioUrl, startsWith('https://'));
    });

    test('feed anchor (CDATA, single-line) parse đúng', () async {
      // VOV: <title><![CDATA[...]]></title> — xác nhận innerText xử lý CDATA.
      final spec = RssFeedCatalog.channels.firstWhere((c) => c.id == 'vov');
      final backend = RssBackend(channels: [spec], client: _clientFor(spec));

      final p = await backend.fetchPodcast(spec.id);
      expect(p.name, contains('VOV'));
      final eps = await backend.fetchEpisodes(spec.id);
      expect(eps.items, isNotEmpty);
      expect(eps.items.first.audioUrl, isNot(contains('soundhelix')));
    });

    test('fetchFresh gộp toàn bộ kênh catalog', () async {
      final backend = RssBackend(
        client: _clientFor(RssFeedCatalog.channels.first),
      );
      final list = await backend.fetchFresh();
      // client giả chỉ trả 200 cho kênh vnexpress, còn lại 404 -> rơi demo feed.
      expect(list.items, isNotEmpty);
    });

    test('mọi kênh có demoFeed (fallback offline) + feedUrl thật', () {
      for (final spec in RssFeedCatalog.channels) {
        expect(spec.demoFeed, isNotEmpty, reason: spec.id);
        expect(spec.feedUrl.startsWith('example.'), isFalse, reason: spec.id);
      }
    });

    test('feed rỗng/garbage không ném lỗi', () async {
      final spec = RssFeedCatalog.channels.first;
      final backend = RssBackend(
        channels: [spec],
        client: _clientFor(spec, body: 'không phải xml'),
      );
      // Feed hỏng -> backend rơi về demo nhúng (fallback), không null/không ném.
      final p = await backend.fetchPodcast(spec.id);
      expect(p.name, isNotEmpty);
      final eps = await backend.fetchEpisodes(spec.id);
      expect(eps.items, isNotEmpty);
    });
  });
}
