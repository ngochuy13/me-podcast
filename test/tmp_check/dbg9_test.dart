import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:me_podcast/services/podcast/sources/rss_backend.dart';
import 'package:me_podcast/services/podcast/sources/rss_feed_catalog.dart';

void main() {
  test('rss backend direct fetch khang', () async {
    final spec = RssFeedCatalog.byId('khang-thuong')!;
    print('FEEDURL="${spec.feedUrl}"');
    final client = MockClient((req) async {
      print('CALLED "${req.url.toString()}"');
      return http.Response.bytes(utf8.encode(File('test/fixtures/khang_thuong.xml').readAsStringSync()), 200);
    });
    final b = RssBackend(channels: [spec], client: client);
    final eps = await b.fetchEpisodes(spec.id);
    print('eps=${eps.items.length}');
  });
}
