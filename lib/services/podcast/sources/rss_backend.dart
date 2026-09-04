import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../models/podcast.dart';
import '../../../models/episode.dart';
import '../../../models/category.dart';
import '../../podcast_backend.dart';
import '../../podcast/podcast_source.dart';
import 'rss_feed_catalog.dart';
import 'rss_parser.dart';

/// Backend nguồn RSS: tải feed http (hoặc dùng demo feed nhúng khi offline),
/// parse chuẩn RSS 2.0 + iTunes namespace thành [Podcast]/[Episode].
///
/// Nhận danh mục kênh qua constructor để nhiều nguồn RSS khác nhau (mỗi nguồn
/// một bộ kênh) dùng chung một client — giống plugin nguồn của bản chữ.
class RssBackend extends PodcastBackend {
  RssBackend({List<RssChannelSpec>? channels, http.Client? client})
    : channels = channels ?? RssFeedCatalog.channels,
      _client = client ?? http.Client();

  final List<RssChannelSpec> channels;
  final http.Client _client;
  static const _timeout = Duration(seconds: 12);

  @override
  void clearCache() {}

  /// Nguồn RSS không "phân trang" kiểu API — mỗi kênh là một feed. Home feed
  /// gộp vài kênh demo lại thành dòng chảy, và [fetchMore] chỉ chạy một lần rồi
  /// trả rỗng (không có trang sau).
  bool _fetched = false;

  @override
  Future<PodcastList> fetchFresh() async {
    final loaded = await Future.wait(channels.map(_loadChannel));
    _fetched = true;
    return PodcastList(items: loaded.whereType<Podcast>().toList());
  }

  @override
  Future<PodcastList> fetchMore({String? cursor}) async {
    if (_fetched) return PodcastList.empty();
    return fetchFresh();
  }

  /// Đọc feed của một kênh: tải http, thất bại (mạng/body sai/CORS) thì dùng
  /// bản demo nhúng sẵn để app luôn có dữ liệu hiển thị & phát được.
  Future<String> _loadFeed(RssChannelSpec spec) async {
    final raw = await _fetch(spec.feedUrl);
    if (raw == null) return spec.demoFeed;
    final parsed = RssParser.parse(raw, spec);
    if (parsed == null) return spec.demoFeed;
    return raw;
  }

  /// Đọc một kênh từ feed RSS. Trả null khi không parse được (lỗi dữ liệu).
  Future<Podcast?> _loadChannel(RssChannelSpec spec) async {
    final raw = await _loadFeed(spec);
    final parsed = RssParser.parse(raw, spec);
    return parsed?.podcast;
  }

  /// Parse kênh thành [Podcast] **không đụng mạng** — dùng bản nhúng demo nếu
  /// chưa/không tải được feed. Trả [Podcast.unknown] nếu body cũng hỏng nốt.
  ///
  /// Dùng bởi [ItunesBackend] để dựng bìa/nhãn kênh nổi bật từ danh mục nhanh,
  /// không phải chờ mạng.
  Podcast channelPodcast(RssChannelSpec spec) {
    final parsed = RssParser.parse(spec.demoFeed, spec);
    return parsed?.podcast ?? Podcast.unknown;
  }

  Future<String?> _fetch(String url) async {
    try {
      final res = await _client.get(Uri.parse(url)).timeout(_timeout);
      if (res.statusCode != 200) {
        healthy.value = false;
        return null;
      }
      healthy.value = true;
      return utf8.decode(res.bodyBytes);
    } catch (_) {
      healthy.value = false;
      return null;
    }
  }

  RssChannelSpec? channelsById(String id) {
    for (final s in channels) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Future<Podcast> fetchPodcast(String id) async {
    final spec = channelsById(id);
    if (spec == null) return Podcast.unknown;
    final raw = await _loadFeed(spec);
    final parsed = RssParser.parse(raw, spec);
    return parsed?.podcast ?? Podcast.unknown;
  }

  @override
  Future<EpisodeList> fetchEpisodes(String podcastId) async {
    final spec = channelsById(podcastId);
    if (spec == null) return EpisodeList.empty();
    final raw = await _loadFeed(spec);
    final parsed = RssParser.parse(raw, spec);
    if (parsed == null) return EpisodeList.empty();
    return EpisodeList(items: parsed.episodes);
  }

  @override
  Future<PodcastList> search(String keyword) async {
    final kw = keyword.trim().toLowerCase();
    if (kw.isEmpty) return PodcastList.empty();
    final results = <Podcast>[];
    for (final spec in channels) {
      final p = await _loadChannel(spec);
      if (p == null) continue;
      if (p.name.toLowerCase().contains(kw) ||
          p.author.toLowerCase().contains(kw)) {
        results.add(p);
      }
    }
    return PodcastList(items: results);
  }

  @override
  Future<CategoryList> fetchCategories() async {
    final set = <String>{};
    for (final spec in channels) {
      set.addAll(spec.genres);
    }
    return CategoryList(
      items: [
        const Category(id: '', name: 'Thể loại', slug: ''),
        for (final g in set)
          Category(id: g.toLowerCase(), name: g, slug: g.toLowerCase()),
      ],
    );
  }
}
