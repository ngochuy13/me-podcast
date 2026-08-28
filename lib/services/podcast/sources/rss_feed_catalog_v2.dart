import 'rss_demo_feed.dart';
import 'rss_feed_catalog.dart';

/// Danh mục kênh demo thứ hai — dùng cho nguồn thứ hai (RSS Nghệ thuật & Đời
/// sống). Khác bộ kênh với [RssFeedCatalog] nên khi đổi nguồn, home feed hiển
/// thị một tập kênh riêng biệt — minh hoạ cơ chế "plugin nguồn" của bản chữ.
class RssFeedCatalogV2 {
  RssFeedCatalogV2._();

  static final List<RssChannelSpec> channels = [
    RssChannelSpec(
      id: 'van-hoc',
      feedUrl: 'https://example.invalid/van-hoc.xml',
      fallbackName: 'Văn học mỗi tuần',
      fallbackAuthor: 'Nguyễn Minh Trí',
      fallbackArtwork: 'https://picsum.photos/seed/vanhoc/400/400',
      genres: ['Văn học', 'Đời sống'],
      demoFeed: RssDemoFeed.feed(
        title: 'Văn học mỗi tuần',
        author: 'Nguyễn Minh Trí',
        description:
            'Kể chuyện và phân tích tác phẩm văn học kinh điển mỗi tuần.',
        artwork: 'https://picsum.photos/seed/vanhoc/400/400',
        genre: 'Văn học',
        items: [
          (RssDemoFeed.item(
            title: 'Truyện kiều và nỗi niềm thế sự',
            desc: 'Đọc lại những dòng thơ đầy cảm xúc của Nguyễn Du.',
            audio: RssDemoFeed.song(9),
            pub: 'Mon, 02 Feb 2026 08:00:00 GMT',
            dur: '00:06:30',
          )),
          (RssDemoFeed.item(
            title: 'Nhật ký trong tù — Hồ Chí Minh',
            desc: 'Vẻ đẹp của ngôn từ giữa gian khổ.',
            audio: RssDemoFeed.song(10),
            pub: 'Mon, 09 Feb 2026 08:00:00 GMT',
            dur: '00:06:30',
          )),
          (RssDemoFeed.item(
            title: 'Chí Phèo và bi kịch con người',
            desc: 'Phân tích nhân vật trong truyện ngắn Nam Cao.',
            audio: RssDemoFeed.song(11),
            pub: 'Mon, 16 Feb 2026 08:00:00 GMT',
            dur: '00:06:30',
          )),
        ],
      ),
    ),
    RssChannelSpec(
      id: 'am-thuc',
      feedUrl: 'https://example.invalid/am-thuc.xml',
      fallbackName: 'Món ngon mỗi ngày',
      fallbackAuthor: 'Lan Phương',
      fallbackArtwork: 'https://picsum.photos/seed/amthuc/400/400',
      genres: ['Ẩm thực'],
      demoFeed: RssDemoFeed.feed(
        title: 'Món ngon mỗi ngày',
        author: 'Lan Phương',
        description: 'Công thức nấu ăn và mẹo nhà bếp cho bữa cơm gia đình.',
        artwork: 'https://picsum.photos/seed/amthuc/400/400',
        genre: 'Ẩm thực',
        items: [
          (RssDemoFeed.item(
            title: 'Phở — tinh hoa ẩm thực Việt',
            desc: 'Bí quyết ninh nước dùng ngon đúng điệu.',
            audio: RssDemoFeed.song(12),
            pub: 'Wed, 04 Feb 2026 22:00:00 GMT',
            dur: '00:05:00',
          )),
          (RssDemoFeed.item(
            title: 'Bánh mì quốc dân',
            desc: 'Biến tấu ổ bánh mì quen thuộc.',
            audio: RssDemoFeed.song(13),
            pub: 'Wed, 11 Feb 2026 22:00:00 GMT',
            dur: '00:05:00',
          )),
          (RssDemoFeed.item(
            title: 'Bún chả Hà Nội',
            desc: 'Nước chấm chua mặn ngọt chuẩn vị Hà thành.',
            audio: RssDemoFeed.song(14),
            pub: 'Wed, 18 Feb 2026 22:00:00 GMT',
            dur: '00:05:00',
          )),
        ],
      ),
    ),
    RssChannelSpec(
      id: 'lich-su',
      feedUrl: 'https://example.invalid/lich-su.xml',
      fallbackName: 'Lịch sử Việt Nam',
      fallbackAuthor: 'Trần Quốc Bảo',
      fallbackArtwork: 'https://picsum.photos/seed/lichsu/400/400',
      genres: ['Lịch sử', 'Giáo dục'],
      demoFeed: RssDemoFeed.feed(
        title: 'Lịch sử Việt Nam',
        author: 'Trần Quốc Bảo',
        description:
            'Những câu chuyện lịch sử qua các triều đại và sự kiện lớn.',
        artwork: 'https://picsum.photos/seed/lichsu/400/400',
        genre: 'Lịch sử',
        items: [
          (RssDemoFeed.item(
            title: 'Quang Trung và chiến thắng Ngọc Hồi',
            desc: 'Cuộc hành quân thần tốc mùa xuân Kỷ Dậu.',
            audio: RssDemoFeed.song(15),
            pub: 'Sat, 07 Feb 2026 09:00:00 GMT',
            dur: '00:07:15',
          )),
          (RssDemoFeed.item(
            title: 'Chợ nổi miền Tây',
            desc: 'Nét văn hoá giao thương trên sông nước.',
            audio: RssDemoFeed.song(16),
            pub: 'Sat, 14 Feb 2026 09:00:00 GMT',
            dur: '00:07:15',
          )),
          (RssDemoFeed.item(
            title: 'Vua Lý Thái Tổ dời đô',
            desc: 'Vì sao Thăng Long trở thành kinh đô.',
            audio: RssDemoFeed.song(17),
            pub: 'Sat, 21 Feb 2026 09:00:00 GMT',
            dur: '00:07:15',
          )),
        ],
      ),
    ),
  ];
}
