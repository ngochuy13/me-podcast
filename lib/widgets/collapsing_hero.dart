import 'package:flutter/material.dart';

/// Hero **thu gọn** khi cuộn: ghim đầu trang, khi người dùng cuộn xuống thì co
/// dần từ đủ cao về 0 kèm fade + lệch nhẹ lên trên — danh sách chiếm trọn màn
/// hình mà không bị cắt đột ngột như block cố định. Cuộn lên thì hero hiện lại
/// y nguyên.
class CollapsingHeroDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  const CollapsingHeroDelegate({required this.child, required this.height});

  @override
  double get minExtent => 0;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final progress = (shrinkOffset / height).clamp(0.0, 1.0);
    final fade = 1.0 - Curves.easeIn.transform(progress);
    return ClipRect(
      child: Opacity(
        opacity: fade,
        child: Transform.translate(
          offset: Offset(0, -progress * 24),
          // OverflowBox giữ con ở chiều cao full khi header co lại:
          // SliverPersistentHeader truyền maxHeight = maxExtent - shrinkOffset,
          // để Column bị bóp theo thì nó overflow. OverflowBox rót constraint
          // cao cố định để con layout ở kích thước tự nhiên, phần bị co được
          // ClipRect cắt dần — hero co mượt, không lỗi overflow.
          child: OverflowBox(
            alignment: Alignment.bottomCenter,
            minHeight: height,
            maxHeight: height,
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(CollapsingHeroDelegate oldDelegate) =>
      child != oldDelegate.child || height != oldDelegate.height;
}
