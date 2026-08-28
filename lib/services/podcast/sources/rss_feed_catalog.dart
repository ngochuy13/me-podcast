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

/// Danh mục các kênh demo. Mỗi kênh có feed thật + bản nhúng offline.
class RssFeedCatalog {
  RssFeedCatalog._();

  static final List<RssChannelSpec> channels = [
    // Demo feed nhúng — phát được ngay cả khi không có mạng (dùng file mẫu
    // công khai của SoundHelix, CORS-thân thiện).
    RssChannelSpec(
      id: 'tech-today',
      feedUrl: 'https://example.invalid/tech-today.xml', // không dùng được
      fallbackName: 'Tech Today',
      fallbackAuthor: 'Đội ngũ Tech Today',
      fallbackArtwork:
          'https://picsum.photos/seed/techtoday/400/400',
      genres: ['Công nghệ', 'Tin tức'],
      demoFeed: _demoFeed(
        title: 'Tech Today',
        author: 'Đội ngũ Tech Today',
        description:
            'Cập nhật công nghệ mỗi ngày: AI, phần mềm và các xu hướng mới.',
        artwork: 'https://picsum.photos/seed/techtoday/400/400',
        genre: 'Công nghệ',
        items: [
          (_item(
            title: 'Tập 1: Giới thiệu Tech Today',
            desc: 'Chúng tôi bắt đầu hành trình công nghệ.',
            audio: _song(1),
            pub: 'Mon, 01 Jan 2026 08:00:00 GMT',
            dur: '00:05:06',
          )),
          (_item(
            title: 'Tập 2: AI trong đời sống',
            desc: 'AI đang thay đổi cách chúng ta làm việc như thế nào.',
            audio: _song(2),
            pub: 'Mon, 08 Jan 2026 08:00:00 GMT',
            dur: '00:05:06',
          )),
          (_item(
            title: 'Tập 3: Xu hướng phần mềm 2026',
            desc: 'Các framework và ngôn ngữ lập trình đáng chú ý.',
            audio: _song(3),
            pub: 'Mon, 15 Jan 2026 08:00:00 GMT',
            dur: '00:05:06',
          )),
          (_item(
            title: 'Tập 4: Bảo mật dữ liệu cá nhân',
            desc: 'Cách bảo vệ thông tin trong thời đại số.',
            audio: _song(4),
            pub: 'Mon, 22 Jan 2026 08:00:00 GMT',
            dur: '00:05:06',
          )),
          (_item(
            title: 'Tập 5: Tương lai của làm việc từ xa',
            desc: 'Làm việc từ xa thay đổi văn hoá doanh nghiệp.',
            audio: _song(5),
            pub: 'Mon, 29 Jan 2026 08:00:00 GMT',
            dur: '00:05:06',
          )),
        ],
      ),
    ),
    RssChannelSpec(
      id: 'motivation-daily',
      feedUrl: 'https://example.invalid/motivation.xml',
      fallbackName: 'Motivation Daily',
      fallbackAuthor: 'Anna Nguyen',
      fallbackArtwork: 'https://picsum.photos/seed/motivation/400/400',
      genres: ['Động lực', 'Tự lực'],
      demoFeed: _demoFeed(
        title: 'Motivation Daily',
        author: 'Anna Nguyen',
        description:
            'Nguồn động lực và năng lượng tích cực mỗi buổi sáng.',
        artwork: 'https://picsum.photos/seed/motivation/400/400',
        genre: 'Động lực',
        items: [
          (_item(
            title: 'Sáng thức dậy tích cực',
            desc: 'Bắt đầu ngày mới với tư duy tích cực.',
            audio: _song(6),
            pub: 'Wed, 03 Jan 2026 22:00:00 GMT',
            dur: '00:05:06',
          )),
          (_item(
            title: 'Vượt qua sự trì hoãn',
            desc: 'Ba bí quyết chống trì hoãn hiệu quả.',
            audio: _song(7),
            pub: 'Wed, 10 Jan 2026 22:00:00 GMT',
            dur: '00:05:06',
          )),
          (_item(
            title: 'Thói quen của người thành công',
            desc: 'Xây dựng thói quen nhỏ, thành công lớn.',
            audio: _song(8),
            pub: 'Wed, 17 Jan 2026 22:00:00 GMT',
            dur: '00:05:06',
          )),
        ],
      ),
    ),
  ];

  static RssChannelSpec? byId(String id) {
    for (final s in channels) {
      if (s.id == id) return s;
    }
    return null;
  }

  // ----- demo helpers -----

  static String _song(int n) =>
      'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-$n.mp3';

  static String _item({
    required String title,
    required String desc,
    required String audio,
    required String pub,
    required String dur,
  }) =>
      '''
      <item>
        <title>${_esc(title)}</title>
        <description>${_esc(desc)}</description>
        <enclosure url="$audio" type="audio/mpeg" length="0" />
        <pubDate>$pub</pubDate>
        <itunes:duration>$dur</itunes:duration>
      </item>''';

  static String _demoFeed({
    required String title,
    required String author,
    required String description,
    required String artwork,
    required String genre,
    required List<String> items,
  }) =>
      '''
      <rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd">
        <channel>
          <title>${_esc(title)}</title>
          <itunes:author>${_esc(author)}</itunes:author>
          <description>${_esc(description)}</description>
          <itunes:summary>${_esc(description)}</itunes:summary>
          <itunes:image href="$artwork" />
          <itunes:category text="$genre" />
          <lastBuildDate>Mon, 29 Jan 2026 08:00:00 GMT</lastBuildDate>
          ${items.join('\n')}
        </channel>
      </rss>''';

  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}
