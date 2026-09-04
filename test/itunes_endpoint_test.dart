import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:me_podcast/services/podcast/sources/itunes_backend.dart';
import 'package:me_podcast/services/podcast/sources/itunes_catalog.dart';

/// Đọc response JSON thật của iTunes Search API (fixture bước 1).
String _fixture() =>
    File('test/fixtures/itunes_search.json').readAsStringSync();

/// Trả [body] qua byte UTF-8 — mock trả chuỗi sẽ mã hoá latin1, làm hỏng tiếng
/// Việt khi backend gọi `utf8.decode(bodyBytes)`.
http.Response _json(String body) => http.Response.bytes(
  utf8.encode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  group('ItunesBackend', () {
    test('search gọi đúng endpoint + URL, map kết quả thành kênh', () async {
      Uri? called;
      final client = MockClient((req) async {
        called = req.url;
        return _json(_fixture());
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
      final spec = ItunesCatalog.byId('khang-thuong');
      expect(spec, isNotNull);

      final client = MockClient((req) async {
        final url = req.url.toString();
        // request RSS của kênh -> trả fixture XML thật của Kháng Thương.
        if (url == spec!.feedUrl) {
          final body = File(
            'test/fixtures/khang_thuong.xml',
          ).readAsStringSync();
          return http.Response.bytes(utf8.encode(body), 200);
        }
        // còn lại là search iTunes -> trả fixture JSON.
        return _json(_fixture());
      });

      final backend = ItunesBackend(client: client);
      final detail = await backend.fetchPodcast('khang-thuong');
      expect(detail.id, 'khang-thuong');
      expect(detail.name, contains('Kháng Thương'));

      final eps = await backend.fetchEpisodes('khang-thuong');
      expect(eps.items, isNotEmpty);
      expect(eps.items.first.audioUrl, isNot(contains('soundhelix')));
    });

    test('kênh lạ ngoài catalog trả rỗng, không ném', () async {
      final backend = ItunesBackend(
        client: MockClient((_) async => _json(_fixture())),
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
