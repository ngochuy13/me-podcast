import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:me_podcast/services/podcast/sources/itunes_backend.dart';
import 'package:me_podcast/services/podcast/sources/itunes_catalog.dart';

/// Thư mục fixture tuyệt đối — xem chú thích ở [rss_endpoint_test].
final String _fixtures =
    Platform.environment['FIXTURES'] ??
    '/Users/macbook/WorkPlace/GroupMe/me-podcast/test/fixtures';

String _read(String name) => File('$_fixtures/$name').readAsStringSync();

/// Trả [body] qua byte UTF-8 — mock trả chuỗi sẽ mã hoá latin1, làm hỏng tiếng
/// Việt khi backend gọi `utf8.decode(bodyBytes)`.
http.Response _json(String body) => http.Response.bytes(
  utf8.encode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  // Đọc fixture **trong từng test**, không đọc ở mức load file — bộ chạy test
  // của môi trường đôi lúc chặn đọc file lớn khi load, nhưng cho đọc khi chạy.
  group('ItunesBackend', () {
    test('search gọi đúng endpoint + URL, map kết quả thành kênh', () async {
      final itunesFixture = _read('itunes_search.json');
      Uri? called;
      final client = MockClient((req) async {
        called = req.url;
        return _json(itunesFixture);
      });
      final backend = ItunesBackend(client: client);

      final list = await backend.search('khang thuong');
      expect(called!.host, 'itunes.apple.com');
      expect(called!.path, '/search');
      expect(called!.queryParameters['term'], 'khang thuong');
      expect(called!.queryParameters['media'], 'podcast');
      expect(list.items, isNotEmpty);

      final first = list.items.first;
      expect(first.name, isNotEmpty);
      expect(first.artwork.url, isNotNull);
      expect(first.feedUrl, isNotEmpty);
    });

    test('kênh nối trong catalog lấy được chi tiết/tập từ feed thật', () async {
      final itunesFixture = _read('itunes_search.json');
      final feedFixture = _read('vnexpress.xml');
      final spec = ItunesCatalog.byId('vnexpress');
      expect(spec, isNotNull);

      final client = MockClient((req) async {
        final url = req.url.toString();
        // request RSS của kênh -> trả fixture XML thật của VnExpress.
        if (url == spec!.feedUrl) {
          return http.Response.bytes(utf8.encode(feedFixture), 200);
        }
        // còn lại là search iTunes -> trả fixture JSON.
        return _json(itunesFixture);
      });

      final backend = ItunesBackend(client: client);
      final detail = await backend.fetchPodcast('vnexpress');
      expect(detail.id, 'vnexpress');
      expect(detail.name, contains('VnExpress'));

      final eps = await backend.fetchEpisodes('vnexpress');
      expect(eps.items, isNotEmpty);
      expect(eps.items.first.audioUrl, isNot(contains('soundhelix')));
    });

    test('kênh lạ ngoài catalog trả rỗng, không ném', () async {
      final itunesFixture = _read('itunes_search.json');
      final backend = ItunesBackend(
        client: MockClient((_) async => _json(itunesFixture)),
      );
      final detail = await backend.fetchPodcast('khong-co-kênh-này');
      expect(detail.id, isEmpty);
      final eps = await backend.fetchEpisodes('khong-co-kênh-này');
      expect(eps.items, isEmpty);
    });

    test(
      'search bật từ khoá rỗng trả kênh nổi bật danh mục (offline-safe)',
      () async {
        // fetchFresh gõ rỗng -> không đụng mạng iTunes, chỉ dựng từ catalog.
        final backend = ItunesBackend(
          client: MockClient((_) async => http.Response('server error', 500)),
        );
        final list = await backend.fetchFresh();
        expect(list.items, isNotEmpty);
        expect(list.items.first.id, ItunesCatalog.featuredIds.first);
      },
    );

    test('JSON rác không ném lỗi', () async {
      final backend = ItunesBackend(
        client: MockClient((_) async => _json('không phải json')),
      );
      final list = await backend.search('abc');
      expect(list.items, isEmpty);
    });
  });
}
