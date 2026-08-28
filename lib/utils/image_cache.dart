import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';

import '../models/podcast.dart';

/// Cỡ giải mã ảnh (pixel) theo kích thước hiển thị × tỉ lệ điểm ảnh màn hình.
///
/// Truyền vào `CachedNetworkImage(memCacheWidth: ...)` để Flutter giải mã ảnh ở
/// đúng cỡ cần hiển thị thay vì full-res — giảm mạnh RAM + thời gian decode, đỡ
/// giật khi cuộn lưới bìa. Chặn trần để ảnh nguồn nhỏ không bị phóng to vô ích.
int decodeWidth(BuildContext context, double logicalWidth, {int cap = 720}) {
  final px = (logicalWidth * MediaQuery.devicePixelRatioOf(context)).round();
  return px.clamp(1, cap);
}

/// Tải trước artwork vào cache của `cached_network_image` để lưới hiện ngay,
/// không nháy placeholder khi cuộn tới.
///
/// Prefetch các bìa "gần đầu" [podcasts] (hero + hàng đầu thấy ngay khi mở),
/// decode đúng cỡ hiển thị — đỡ RAM so với full-res. Fire-and-forget: nuốt mọi
/// lỗi vì đây chỉ là tối ưu, không được làm hỏng trang.
///
/// Prefetch bằng **cùng công thức [decodeWidth]** mà widget sẽ render, để đụng
/// đúng entry disk/memory cache thay vì lưu thừa một biến thể cỡ khác.
void prefetchArtwork(
  BuildContext context,
  List<Podcast> podcasts, {
  int count = 10,
  int width = 720,
}) {
  if (podcasts.isEmpty) return;
  final decode = decodeWidth(context, width.toDouble());
  final stop = count.clamp(0, podcasts.length);
  for (var i = 0; i < stop; i++) {
    final url = podcasts[i].artwork.url;
    if (url == null || url.isEmpty) continue;
    // resolve() kích hoạt fetch + điền cache của cached_network_image (đúng
    // cache widget dùng). Giữ listener để ImageInfo decode xong nằm lại trong
    // ImageCache của Flutter — bìa hiện ngay khi cuộn tới. Số prefetch có chặn
    // (<=10) nên giữ listener là phù hợp, không lo rò rỉ.
    final stream = CachedNetworkImageProvider(
      url,
      maxWidth: decode,
      errorListener: (_) {},
    ).resolve(const ImageConfiguration());
    stream.addListener(ImageStreamListener((_, _) {}, onError: (_, _) {}));
  }
}
