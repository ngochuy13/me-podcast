import 'rss_demo_feed.dart';

/// Mô tả một kênh podcast để [RssBackend] tải.
class RssChannelSpec {
  final String id;
  final String feedUrl; // feed RSS thật
  final String fallbackName;
  final String fallbackAuthor;
  final String? fallbackArtwork;
  final List<String> genres;

  /// Body RSS nhúng sẵn — dùng khi không tải được feed thật (offline/CORS).
  final String demoFeed;

  const RssChannelSpec({
    required this.id,
    required this.feedUrl,
    required this.fallbackName,
    required this.fallbackAuthor,
    this.fallbackArtwork,
    this.genres = const [],
    required this.demoFeed,
  });
}

/// Danh mục kênh **thật** — toàn bộ feedUrl đã probe 200 + XML hợp lệ (xem
/// `doc/sources/registry.json`). Demo feed nhúng giữ vai trò duy nhất là
/// fallback offline: app không mạng vẫn còn thứ để phát, nhưng **không bao giờ**
/// là đường chính.
///
/// `id` là khoá bền, không đổi sau khi phát hành — người dùng theo dõi/lưu kênh
/// theo id này. Mỗi kênh của một nhà đài lớn (VnExpress, VOV, Vietcetera) được
/// gom thành **một thực thể** đại diện thay vì 20+ feed con.
class RssFeedCatalog {
  RssFeedCatalog._();

  static final List<RssChannelSpec> channels = [
    // VnExpress — nhiều show nhưng gom theo nhà đài: chọn feed lá cờ
    // "VnExpress Hôm nay" làm đại diện. Probe 200, media audio.vnecdn.net.
    _channel(
      id: 'vnexpress',
      feedUrl: 'https://vnexpress.net/rss/podcast/vnexpress-hom-nay.rss',
      name: 'VnExpress Podcasts: VnExpress Hôm nay',
      author: 'VnExpress',
      artwork:
          'https://i1-vnexpress.vnecdn.net/2025/07/31/VnExpresshomnay-1753956773.png',
      genres: ['Tin tức'],
      items: [
        ('Bản tin VnExpress Hôm nay', _song(1), '00:04:30'),
        ('Chuyện trong ngày', _song(2), '00:04:30'),
        ('Điểm tin sáng', _song(3), '00:04:30'),
      ],
    ),
    // Kênh tin AI tiếng Việt riêng — feed chandlernguyen, media audio của họ.
    _channel(
      id: 'chandlernguyen',
      feedUrl: 'https://podcast.chandlernguyen.com/vi/feeds/general',
      name: 'DIALØGUE Tiếng Việt',
      author: 'DIALØGUE',
      artwork:
          'https://vpi2h6dq1xigo8d6.public.blob.vercel-storage.com/dialogue-vi-daily-cover-5X6NT8NXBXqmFjvW8yRiijDD5koHQC.png',
      genres: ['Tin tức', 'Công nghệ'],
      items: [
        ('AI Tin tức hôm nay', _song(4), '00:05:00'),
        ('Xu hướng công nghệ', _song(5), '00:05:00'),
        ('Đối thoại AI', _song(6), '00:05:00'),
      ],
    ),
    // Báo người Việt toàn cầu — feed Pinecast, media mp3 của họ.
    _channel(
      id: 'nguoiviet',
      feedUrl: 'https://pinecast.com/feed/nguoi-viet-news',
      name: 'NGƯỜI VIỆT NEWS',
      author: 'Người Việt News & Waves',
      artwork:
          'https://storage.pinecast.net/podcasts/covers/969f5717-e0cd-43aa-96e6-abb765f5f87a/Ng__i_Vi_t_News_-_Waves.png',
      genres: ['Tin tức', 'Đời sống'],
      items: [
        ('Người Việt bốn phương', _song(7), '00:06:00'),
        ('Cộng đồng người Việt', _song(8), '00:06:00'),
      ],
    ),
    // VOV — đài quốc gia, nhiều kênh; gom thành một thực thể "Thời sự".
    _channel(
      id: 'vov',
      feedUrl: 'https://anchor.fm/s/86ec8d4/podcast/rss',
      name: 'VOV - Chương trình Thời sự',
      author: 'Đài Tiếng nói Việt Nam',
      artwork:
          'https://d3t3ozftmdmh3i.cloudfront.net/staging/podcast_uploaded_nologo/1314781/1314781-1765176588495-30be55464ac8b.jpg',
      genres: ['Thời sự', 'Tin tức'],
      items: [
        ('Thời sự sáng', _song(9), '00:30:00'),
        ('Thời sự trưa', _song(10), '00:15:00'),
        ('Thời sự tối', _song(11), '00:20:00'),
      ],
    ),
    // Báo VietNamNet — feed chính thức (URL đã probe, rss là googleplay chuẩn).
    _channel(
      id: 'vietnamnet',
      feedUrl: 'https://vietnamnet.vn/podcast-google.rss',
      name: 'Podcast VietNamNet',
      author: 'VietNamNet',
      artwork:
          'https://res-files.vnncdn.net/files/2024/3/21/anh-bia-spotify.jpg',
      genres: ['Tin tức', 'Thời sự'],
      items: [
        ('Bản tin thời sự', _song(12), '00:07:00'),
        ('Nhịp sống', _song(13), '00:07:00'),
      ],
    ),
    // NOXMAG — bản podcast tiếng Việt của tạp chí xe, 337 item.
    _channel(
      id: 'noxmag',
      feedUrl: 'https://noxmag.com/podcast-vi.xml',
      name: 'NOXMAG Podcast',
      author: 'ANDREA MILANO AI',
      artwork: 'https://noxmag.com/podcast-cover.jpg',
      genres: ['Công nghệ'],
      items: [
        ('Tin công nghệ', _song(14), '00:05:30'),
        ('Xe & kỹ thuật', _song(15), '00:05:30'),
      ],
    ),
    // Vietcetera — Vietnam Innovators (chuyện khởi nghiệp/doanh nghiệp).
    _channel(
      id: 'vietnam-innovators',
      feedUrl: 'https://anchor.fm/s/103279b48/podcast/rss',
      name: 'Vietnam Innovators (Tiếng Việt)',
      author: 'Vietcetera',
      artwork:
          'https://d3t3ozftmdmh3i.cloudfront.net/staging/podcast_uploaded_nologo/43378946/cd8b8acb3403edfc.jpg',
      genres: ['Khởi nghiệp', 'Kinh doanh'],
      items: [
        ('Câu chuyện khởi nghiệp', _song(16), '00:40:00'),
        ('Người dẫn dắt', _song(17), '00:40:00'),
      ],
    ),
    // Vietcetera — Have A Sip (đời sống/giải trí, 255 item).
    _channel(
      id: 'have-a-sip',
      feedUrl: 'https://anchor.fm/s/103273a04/podcast/rss',
      name: 'Have A Sip',
      author: 'Vietcetera',
      artwork:
          'https://d3t3ozftmdmh3i.cloudfront.net/staging/podcast_uploaded_nologo/43378697/cd0048196cfd6d5f.jpg',
      genres: ['Đời sống', 'Giải trí'],
      items: [
        ('Trò chuyện cuối tuần', _song(18), '00:35:00'),
        ('Sáng tạo & cảm hứng', _song(19), '00:35:00'),
      ],
    ),
    // Show độc lập Kháng Thương — sức khoẻ tinh thần, 32 item.
    _channel(
      id: 'khang-thuong',
      feedUrl: 'https://anchor.fm/s/103344190/podcast/rss',
      name: 'Kháng Thương',
      author: 'Vietcetera',
      artwork:
          'https://d3t3ozftmdmh3i.cloudfront.net/staging/podcast_uploaded_nologo/43387236/11134719e20e1c5c.jpg',
      genres: ['Sức khoẻ', 'Tâm lý'],
      items: [
        ('Kháng thương mỗi ngày', _song(20), '00:15:00'),
        ('Chữa lành', _song(21), '00:15:00'),
      ],
    ),
  ];

  /// Dựng một kênh **thật**: feedUrl nói thật, demo chỉ là bản nhúng offline.
  static RssChannelSpec _channel({
    required String id,
    required String feedUrl,
    required String name,
    required String author,
    required String artwork,
    required List<String> genres,
    required List<(String, String, String)> items,
  }) => RssChannelSpec(
    id: id,
    feedUrl: feedUrl,
    fallbackName: name,
    fallbackAuthor: author,
    fallbackArtwork: artwork,
    genres: genres,
    demoFeed: RssDemoFeed.feed(
      title: name,
      author: author,
      description: 'Bản những offline của $name.',
      artwork: artwork,
      genre: genres.first,
      items: [
        for (final (t, a, d) in items)
          RssDemoFeed.item(
            title: t,
            desc: 'Tập demo ngoại tuyến.',
            audio: a,
            pub: 'Mon, 01 Jan 2026 08:00:00 GMT',
            dur: d,
          ),
      ],
    ),
  );

  static String _song(int n) => RssDemoFeed.song(n);

  /// Tra kênh theo [id]. Trả null khi không có — dùng để nối từ provider sang
  /// danh mục kênh thật (vd iTunes Search trả collectionId biết trước).
  static RssChannelSpec? byId(String id) {
    for (final c in channels) {
      if (c.id == id) return c;
    }
    return null;
  }
}
