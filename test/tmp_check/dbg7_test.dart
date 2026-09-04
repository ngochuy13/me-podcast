import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:me_podcast/services/podcast/sources/itunes_backend.dart';
import 'package:me_podcast/services/podcast/sources/itunes_catalog.dart';

http.Response _json(String body) =>
    http.Response.bytes(utf8.encode(body), 200);

void main() {
  test('debug itunes eps (as in real test)', () async {
    final spec = ItunesCatalog.byId('khang-thuong')!;
    final client = MockClient((req) async {
      final url = req.url.toString();
      print('MOCK url="${url}" isFeed=${url == spec.feedUrl}');
      if (url == spec.feedUrl) {
        final body = File('test/fixtures/khang_thuong.xml').readAsStringSync();
        return http.Response.bytes(utf8.encode(body), 200);
      }
      return _json(File('test/fixtures/itunes_search.json').readAsStringSync());
    });
    final backend = ItunesBackend(client: client);
    final detail = await backend.fetchPodcast('khang-thuong');
    print('detail.name=${detail.name} id=${detail.id}');
    final eps = await backend.fetchEpisodes('khang-thuong');
    print('eps=${eps.items.length} first=${eps.items.isNotEmpty ? eps.items.first.audioUrl : 'NA'}');
  });
}
