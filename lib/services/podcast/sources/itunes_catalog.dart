import 'rss_feed_catalog.dart';

/// Nối kết quả tìm kiếm iTunes Search với danh mục kênh **thật** của app.
///
/// iTunes Search trả các kênh trên toàn thế giới; phần lớn không nằm trong
/// danh mục tinh gọn của app. Map dưới đây gom đúng các kênh mà danh mục đã
/// có (so theo `collectionId` ổn định của Apple) để khi bấm vào, app lấy được
/// tập thật từ feed RSS — tái dùng [RssFeedCatalog] thay vì viết backend RSS
/// riêng cho iTunes.
///
/// `collectionId` là khoá bền của Apple, không đổi theo thời gian.
class ItunesCatalog {
  ItunesCatalog._();

  /// collectionId của Apple -> id kênh trong [RssFeedCatalog].
  static const Map<String, String> _byAppleId = {
    '1751444063': 'vnexpress', // VnExpress Hôm nay
    '1448565355': 'vov', // VOV Chương trình Thời sự
    '1695535499': 'vietnamnet', // Podcast VietNamNet
    '6786851465': 'chandlernguyen', // DIALØGUE Tiếng Việt
    '1492729631': 'nguoiviet', // NGƯỜI VIỆT NEWS
    '1552132023': 'vietnam-innovators', // Vietnam Innovators (Tiếng Việt)
    '1540283905': 'have-a-sip', // Have A Sip
    '1734766380': 'khang-thuong', // Kháng Thương
  };

  /// Kênh danh mục tương ứng với [appleCollectionId], hoặc null nếu chưa nối.
  static RssChannelSpec? byAppleId(String appleCollectionId) {
    final id = _byAppleId[appleCollectionId];
    if (id == null) return null;
    return RssFeedCatalog.byId(id);
  }

  /// Kênh danh mục tương ứng với chính [podcastId] (nếu nó vốn là id kênh).
  static RssChannelSpec? byId(String podcastId) =>
      RssFeedCatalog.byId(podcastId);

  /// Thứ tự kênh nổi bật hiện trên màn khởi động tìm kiếm (chưa gõ gì).
  static const List<String> featuredIds = [
    'vnexpress',
    'vov',
    'vietnamnet',
    'chandlernguyen',
    'vietnam-innovators',
    'have-a-sip',
    'nguoiviet',
    'noxmag',
    'khang-thuong',
  ];
}
