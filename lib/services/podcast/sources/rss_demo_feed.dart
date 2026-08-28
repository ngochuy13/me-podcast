/// Các bộ dựng demo feed RSS — dùng chung cho mọi nguồn RSS để khỏi lặp.
///
/// Vì Dart không cho mượn hàm private giữa các file, các helper dựng body RSS
/// nhúng của [RssFeedCatalog] được tách ra đây cho nguồn thứ hai dùng lại.
class RssDemoFeed {
  RssDemoFeed._();

  /// Audio mẫu công khai của SoundHelix (CORS-thân thiện) để phát được offline.
  static String song(int n) =>
      'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-$n.mp3';

  static String item({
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

  static String feed({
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
