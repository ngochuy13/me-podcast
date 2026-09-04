import 'package:flutter_test/flutter_test.dart';
import 'package:me_podcast/services/podcast/sources/itunes_backend.dart';
import 'package:me_podcast/services/podcast/sources/rss_backend.dart';
import 'package:me_podcast/services/podcast/sources/rss_feed_catalog.dart';

/// Smoke test thật — chạy khi có mạng, chỉ assert "có dữ liệu và không rỗng".
/// Mục tiêu là bắt các feed chết (404/đổi URL/chặn) chứ không test logic sâu.
void main() {
  test('RSS live: fetchFresh trả kênh thật trên mạng', () async {
    final backend = RssBackend();
    final list = await backend.fetchFresh();
    expect(list.items, isNotEmpty);
    expect(backend.healthy.value, isTrue);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('RSS live: một kênh cụ thể có tập audio thật', () async {
    final spec = RssFeedCatalog.channels.firstWhere((c) => c.id == 'vnexpress');
    final backend = RssBackend(channels: [spec]);
    final eps = await backend.fetchEpisodes(spec.id);
    expect(eps.items, isNotEmpty);
    expect(eps.items.first.isPlayable, isTrue);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('iTunes live: search trả kênh từ API thật', () async {
    final backend = ItunesBackend();
    final list = await backend.search('vnexpress');
    expect(list.items, isNotEmpty);
    expect(backend.healthy.value, isTrue);
  }, timeout: const Timeout(Duration(seconds: 30)));
}
