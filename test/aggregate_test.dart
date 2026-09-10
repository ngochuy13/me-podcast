import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:me_podcast/models/podcast.dart';
import 'package:me_podcast/services/aggregate/aggregated_podcasts.dart';
import 'package:me_podcast/services/aggregate/backend_pool.dart';
import 'package:me_podcast/services/aggregate/podcast_merge.dart';
import 'package:me_podcast/services/podcast/podcast_capabilities.dart';
import 'package:me_podcast/services/podcast/podcast_source.dart';
import 'package:me_podcast/services/podcast_backend.dart';
import 'package:me_podcast/services/prefs.dart';

/// Backend giả trả một danh sách cố định; [fail] thì ném như nguồn chết.
class _Fake extends PodcastBackend {
  _Fake(this.items, {this.fail = false});

  final List<Podcast> items;
  final bool fail;

  @override
  Future<PodcastList> fetchFresh() async {
    if (fail) throw Exception('nguồn chết');
    return PodcastList(items: items);
  }

  @override
  Future<PodcastList> fetchMore({String? cursor}) async => PodcastList.empty();
  @override
  Future<PodcastList> search(String keyword) async {
    if (fail) throw Exception('nguồn chết');
    return PodcastList(items: items);
  }

  @override
  Future<Podcast> fetchPodcast(String id) async => Podcast.unknown;
  @override
  Future<EpisodeList> fetchEpisodes(String podcastId) async =>
      EpisodeList.empty();
  @override
  Future<CategoryList> fetchCategories() async => CategoryList.empty();
}

Podcast channel(
  String name, {
  String author = 'Đài A',
  String? id,
  DateTime? updatedAt,
}) => Podcast(
  id: id ?? name,
  name: name,
  slug: name,
  description: '',
  author: author,
  episodeCount: 0,
  artwork: const PodcastArtwork(),
  updatedAt: updatedAt,
);

PodcastSource fakeSource(
  String id, {
  List<Podcast> items = const [],
  bool fail = false,
  bool search = true,
}) => PodcastSource(
  id: id,
  label: id,
  host: '$id.test',
  description: '',
  capabilities: PodcastCapabilities(search: search),
  build: () => _Fake(items, fail: fail),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  BackendPool poolFor(PodcastSource primary) =>
      BackendPool(primarySource: primary, primary: primary.build());

  group('PodcastMerger', () {
    Podcast from(String source, String name, {String author = 'Đài A'}) =>
        channel(name, author: author, id: '$source-id').withOrigin(source);

    test('cùng tên + cùng đài ở nhiều nguồn -> một thẻ', () {
      final merged = PodcastMerger().take([
        from('rss', 'Chuyện Đêm Khuya'),
        from('itunes', 'Chuyện Đêm Khuya'),
      ]);

      expect(merged, hasLength(1));
      expect(merged.single.sourceCount, 2);
      expect(merged.single.mirrors.single.sourceId, 'itunes');
    });

    test('khác dấu / khác dấu câu vẫn là một kênh', () {
      final merged = PodcastMerger().take([
        from('rss', 'Chuyện Đêm Khuya'),
        from('itunes', 'chuyen dem khuya!!!'),
      ]);

      expect(merged, hasLength(1));
    });

    test('đài chưa có dữ liệu thì không coi là mâu thuẫn', () {
      final merged = PodcastMerger().take([
        from('rss', 'Sách Nói', author: 'VOV'),
        from('itunes', 'Sách Nói', author: 'Đang cập nhật'),
      ]);

      expect(merged, hasLength(1));
    });

    test('đài khác hẳn -> hai kênh khác nhau', () {
      final merged = PodcastMerger().take([
        from('rss', 'Trùng Tên', author: 'VOV'),
        from('itunes', 'Trùng Tên', author: 'BBC'),
      ]);

      expect(merged, hasLength(2));
    });

    test('nguồn ưu tiên đứng làm bản đại diện', () {
      final merged = PodcastMerger(preferredSourceId: 'itunes').take([
        from('rss', 'Podcast X'),
        from('itunes', 'Podcast X'),
      ]).single;

      expect(merged.sourceId, 'itunes');
    });

    test('kênh không tên thì không gộp với nhau', () {
      final merged = PodcastMerger().take([
        from('rss', ''),
        from('itunes', '???'),
      ]);

      expect(merged, hasLength(2));
    });
  });

  group('AggregatedPodcasts', () {
    test('trộn xen kẽ vòng tròn giữa các nguồn', () async {
      final a = fakeSource('a', items: [channel('A1'), channel('A2')]);
      final b = fakeSource('b', items: [channel('B1'), channel('B2')]);

      final result = await AggregatedPodcasts(
        pool: poolFor(fakeSource('primary')),
        sources: [a, b],
        preferred: null,
      ).fresh();

      expect(result.items.map((p) => p.name), ['A1', 'B1', 'A2', 'B2']);
      expect(result.scope.total, 2);
      expect(result.scope.failed, 0);
    });

    test('một nguồn chết không làm hỏng lượt gom, và được đếm', () async {
      final ok = fakeSource('ok', items: [channel('Còn Sống')]);
      final dead = fakeSource('dead', fail: true);

      final result = await AggregatedPodcasts(
        pool: poolFor(fakeSource('primary')),
        sources: [ok, dead],
        preferred: null,
      ).fresh();

      expect(result.items.map((p) => p.name), ['Còn Sống']);
      expect(result.scope.failed, 1);
      expect(result.scope.live, 1);
      expect(result.scope.degraded, isTrue);
    });

    test('mọi kênh đều gắn nguồn nó đến từ', () async {
      final a = fakeSource('a', items: [channel('A1')]);

      final result = await AggregatedPodcasts(
        pool: poolFor(fakeSource('primary')),
        sources: [a],
        preferred: null,
      ).fresh();

      expect(result.items.single.sourceId, 'a');
    });

    test('tìm kiếm bỏ qua nguồn không hỗ trợ tìm', () async {
      final searchable = fakeSource('yes', items: [channel('Tìm Được')]);
      final blind = fakeSource('no', items: [channel('Không')], search: false);

      final result = await AggregatedPodcasts(
        pool: poolFor(fakeSource('primary')),
        sources: [searchable, blind],
        preferred: null,
      ).search('x');

      expect(result.items.map((p) => p.name), ['Tìm Được']);
      expect(
        result.scope.total,
        1,
        reason: 'con số "gom từ N nguồn" phải nói đúng sự thật',
      );
    });

    test('bản trùng giữa hai nguồn gộp thành một thẻ', () async {
      final rss = fakeSource('rss', items: [channel('Chung')]);
      final itunes = fakeSource('itunes', items: [channel('Chung')]);

      final result = await AggregatedPodcasts(
        pool: poolFor(fakeSource('primary')),
        sources: [rss, itunes],
        preferred: null,
      ).fresh();

      expect(result.items, hasLength(1));
      expect(result.items.single.sourceCount, 2);
    });
  });

  group('sắp theo ngày phát hành', () {
    DateTime day(int d) => DateTime(2026, 9, d);

    test('mới nhất lên đầu; kênh không có ngày giữ nguyên chỗ', () async {
      final a = fakeSource('a', items: [
        channel('a-cũ', updatedAt: day(1)),
        channel('a-mới', updatedAt: day(9)),
      ]);
      // Nguồn không trả ngày không được vì thế mà biến mất khỏi trang chủ.
      final b = fakeSource('b', items: [channel('b-1'), channel('b-2')]);

      final result = await AggregatedPodcasts(
        pool: poolFor(fakeSource('primary')),
        sources: [a, b],
        preferred: null,
      ).fresh();

      expect(result.items.map((p) => p.name), ['a-mới', 'b-1', 'a-cũ', 'b-2']);
    });
  });

  group('Prefs.activeSources', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('tắt một nguồn thì nó rời phạm vi gom và bắn tín hiệu', () async {
      final prefs = await Prefs.load();
      final victim = prefs.activeSources.firstWhere(
        (s) => s.id != prefs.sourceId,
      );
      var beats = 0;
      prefs.activeSourcesRevision.addListener(() => beats++);

      await prefs.setSourceHidden(victim.id, true);

      expect(beats, 1);
      expect(
        prefs.activeSources.map((s) => s.id),
        isNot(contains(victim.id)),
      );
    });
  });
}
