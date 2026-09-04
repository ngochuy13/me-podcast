import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../models/podcast.dart';
import '../../podcast_backend.dart';
import '../podcast_source.dart';
import 'itunes_parser.dart';
import 'itunes_catalog.dart';
import 'rss_backend.dart';
import 'rss_feed_catalog.dart';

/// Backend provider: tìm kênh podcast qua **Apple iTunes Search API**.
///
/// Đây là "thư mục nhà cung cấp" — người dùng gõ từ khoá, API trả về các kênh
/// thật. Không phải backend RSS: không tự tải feed, chỉ map kết quả tìm kiếm
/// thành [Podcast].
///
/// Khi bấm vào một kênh đã nối trong [ItunesCatalog] (gom theo `collectionId`),
/// chi tiết/tập được lấy từ chính RSS feed thật qua [RssBackend] — tái dùng
/// parser + http sẵn có, không viết lại. Kênh lạ ngoài danh mục thì trả rỗng
/// (provider directory, không chế parser tràn cho toàn vũ trụ).
class ItunesBackend extends PodcastBackend {
  final http.Client _client;
  final RssBackend _rss;
  static const _base = 'https://itunes.apple.com/search';
  static const _timeout = Duration(seconds: 12);

  ItunesBackend({http.Client? client})
    : _client = client ?? http.Client(),
      _rss = RssBackend(client: client);

  @override
  void clearCache() => _rss.clearCache();

  @override
  Future<PodcastList> fetchFresh() => search('');

  @override
  Future<PodcastList> fetchMore({String? cursor}) async => PodcastList.empty();

  @override
  Future<PodcastList> search(String keyword) async {
    final term = keyword.trim();
    // Gõ rỗng (home/màn khởi động) thì trả các kênh nổi bật của danh mục thay
    // vì query chung chung ra nhiễu — xem gì gần gũi ngay.
    final results = term.isEmpty
        ? _curatedPodcasts()
        : await _searchRemote(term);
    return PodcastList(items: results);
  }

  Future<List<Podcast>> _searchRemote(String term) async {
    final uri = Uri.parse(_base).replace(
      queryParameters: {
        'term': term,
        'media': 'podcast',
        'entity': 'podcast',
        'limit': '20',
      },
    );
    final body = await _get(uri);
    if (body == null) return const [];
    final found = ItunesParser.parseResults(body);
    // Kết quả nào trùng kênh đã nối thì thêm dữ liệu tập/ảnh thật từ danh mục.
    return found.map((p) {
      final spec = ItunesCatalog.byAppleId(p.id);
      if (spec == null || p.artwork.url != null) return p;
      return p.fillGapsFrom(_podcastOf(spec));
    }).toList();
  }

  /// Các kênh danh mục nổi bật làm gợi ý khi chưa gõ gì.
  List<Podcast> _curatedPodcasts() {
    final out = <Podcast>[];
    for (final id in ItunesCatalog.featuredIds) {
      final spec = ItunesCatalog.byId(id);
      if (spec != null) out.add(_podcastOf(spec));
    }
    return out;
  }

  /// Dựng [Podcast] từ kênh danh mục — dùng id kênh (không phải collectionId)
  /// để mọi đường chi tiết sau đó đi thẳng vào feed RSS thật.
  Podcast _podcastOf(RssChannelSpec spec) {
    final r = _rss.channelPodcast(spec);
    return Podcast(
      id: spec.id,
      name: r.name,
      slug: spec.id,
      description: r.description,
      author: spec.fallbackAuthor,
      episodeCount: r.episodeCount,
      updatedAt: r.updatedAt,
      artwork: r.artwork,
      genres: spec.genres,
      feedUrl: spec.feedUrl,
    );
  }

  @override
  Future<Podcast> fetchPodcast(String id) async {
    final spec = ItunesCatalog.byId(id);
    if (spec == null) return Podcast.unknown;
    return _podcastOf(spec);
  }

  @override
  Future<EpisodeList> fetchEpisodes(String podcastId) async {
    final spec = ItunesCatalog.byId(podcastId);
    if (spec == null) return EpisodeList.empty();
    return _rss.fetchEpisodes(spec.id);
  }

  @override
  Future<CategoryList> fetchCategories() => Future.value(CategoryList.empty());

  Future<String?> _get(Uri uri) async {
    try {
      final res = await _client.get(uri).timeout(_timeout);
      healthy.value = res.statusCode == 200;
      if (res.statusCode != 200) return null;
      return utf8.decode(res.bodyBytes);
    } catch (_) {
      healthy.value = false;
      return null;
    }
  }
}
