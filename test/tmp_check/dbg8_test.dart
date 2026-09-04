import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:me_podcast/services/podcast/sources/itunes_backend.dart';
import 'package:me_podcast/services/podcast/sources/itunes_catalog.dart';

void main() {
  test('A: episodes only', () async {
    final spec = ItunesCatalog.byId('khang-thuong')!;
    final client = MockClient((req) async {
      if (req.url.toString() == spec.feedUrl) {
        return http.Response.bytes(utf8.encode(File('test/fixtures/khang_thuong.xml').readAsStringSync()), 200);
      }
      return http.Response('x', 404);
    });
    final b = ItunesBackend(client: client);
    final eps = await b.fetchEpisodes('khang-thuong');
    print('A eps=${eps.items.length}');
  });
  test('B: podcast then episodes', () async {
    final spec = ItunesCatalog.byId('khang-thuong')!;
    final client = MockClient((req) async {
      if (req.url.toString() == spec.feedUrl) {
        return http.Response.bytes(utf8.encode(File('test/fixtures/khang_thuong.xml').readAsStringSync()), 200);
      }
      return http.Response('x', 404);
    });
    final b = ItunesBackend(client: client);
    await b.fetchPodcast('khang-thuong');
    final eps = await b.fetchEpisodes('khang-thuong');
    print('B eps=${eps.items.length}');
  });
}
