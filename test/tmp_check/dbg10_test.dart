import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:me_podcast/services/podcast/sources/rss_backend.dart';
import 'package:me_podcast/services/podcast/sources/rss_feed_catalog.dart';
import 'package:me_podcast/services/podcast/sources/rss_parser.dart';

void main() {
  test('trace fetch', () async {
    final spec = RssFeedCatalog.byId('khang-thuong')!;
    final body = File('test/fixtures/khang_thuong.xml').readAsStringSync();
    print('disk body len=${body.length}');
    final client = MockClient((req) async {
      // read again to mimic
      final b = File('test/fixtures/khang_thuong.xml').readAsStringSync();
      print('in-mock body len=${b.length} respBites=${utf8.encode(b).length}');
      return http.Response.bytes(utf8.encode(b), 200);
    });
    final b = RssBackend(channels: [spec], client: client);
    final eps = await b.fetchEpisodes(spec.id);
    print('eps=${eps.items.length}');
  });
}
