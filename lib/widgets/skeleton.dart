import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Bộ khung tải (skeleton) thay cho vòng quay đặc cả màn hình lúc chưa có dữ
/// liệu. Vẽ khối nền phẳng theo tông [AppPalette.cardBg], nhấp nháy nhẹ bằng
/// opacity — gợi "đang tải" mà không thêm dependency shimmer. Giữ **đúng dáng**
/// card/danh sách thật để khi dữ liệu về không nhảy layout.

/// Một khối xương: chữ nhật bo góc, màu nền card, opacity nhấp nháy.
class SkeletonBox extends StatefulWidget {
  final double width;
  final double height;
  final BorderRadius? borderRadius;

  const SkeletonBox({
    super.key,
    this.width = double.infinity,
    this.height = 14,
    this.borderRadius,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    lowerBound: 0.35,
    upperBound: 0.75,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.palette.cardBg;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) => Opacity(opacity: _ctrl.value, child: child),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: base,
          borderRadius:
              widget.borderRadius ?? BorderRadius.circular(AppControl.radius),
        ),
      ),
    );
  }
}

/// Nền ảnh bìa kênh — giữ nguyên tông placeholder của artwork thật để khi đổi
/// từ skeleton sang ảnh không đổi tông.
class ArtworkSkeletonBody extends StatelessWidget {
  const ArtworkSkeletonBody({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.surfaceContainerHighest, scheme.surfaceContainerHigh],
        ),
      ),
      child: Icon(Icons.podcasts, color: scheme.outline, size: 24),
    );
  }
}

/// Khối xương cho artwork vuông (1:1 — chuẩn ảnh bìa podcast).
class ArtworkSkeleton extends StatelessWidget {
  final double? width;
  final double? height;
  final double radius;

  const ArtworkSkeleton({
    super.key,
    this.width,
    this.height,
    this.radius = AppControl.radius,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: const ArtworkSkeletonBody(),
      ),
    );
  }
}

/// Khung một ô [PodcastCard] trong lưới — bìa co giãn + 3 dòng chữ, khớp
/// `childAspectRatio` của lưới thật.
class PodcastCardSkeleton extends StatelessWidget {
  const PodcastCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppCard.radius),
      child: Container(
        color: context.palette.cardBg.withValues(alpha: 0.5),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: ArtworkSkeletonBody()),
            Padding(
              padding: EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(height: 15),
                  SizedBox(height: 6),
                  SkeletonBox(width: 110, height: 12),
                  SizedBox(height: 6),
                  SkeletonBox(width: 60, height: 11),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Khung một dòng tập (episode tile) — artwork nhỏ + tiêu đề + phụ đề.
class EpisodeTileSkeleton extends StatelessWidget {
  const EpisodeTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.palette.cardBg.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppControl.cardRadius),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ArtworkSkeleton(width: 56, height: 56),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(height: 15),
                SizedBox(height: 8),
                SkeletonBox(width: 140, height: 12),
                SizedBox(height: 10),
                SkeletonBox(width: 80, height: 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Khung trang chủ: thanh pill lọc + tiêu đề mục + lưới kênh — khớp lưới thật
/// theo [columns] để dữ liệu về không nhảy cột.
class HomeSkeleton extends StatelessWidget {
  final int columns;
  const HomeSkeleton({super.key, this.columns = 2});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpace.loose),
      children: [
        const Row(
          children: [
            SkeletonBox(
              width: 82,
              height: AppControl.pillHeight,
              borderRadius: BorderRadius.all(Radius.circular(11)),
            ),
            SizedBox(width: 8),
            SkeletonBox(
              width: 104,
              height: AppControl.pillHeight,
              borderRadius: BorderRadius.all(Radius.circular(11)),
            ),
            SizedBox(width: 8),
            SkeletonBox(
              width: 92,
              height: AppControl.pillHeight,
              borderRadius: BorderRadius.all(Radius.circular(11)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const SkeletonBox(width: 150, height: 16),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: AppSpace.loose,
            crossAxisSpacing: AppSpace.loose,
            childAspectRatio: 0.78,
          ),
          itemCount: columns * 3,
          itemBuilder: (_, _) => const PodcastCardSkeleton(),
        ),
      ],
    );
  }
}

/// Khung trang chi tiết kênh: header (bìa + tên + nút) + danh sách tập.
class DetailSkeleton extends StatelessWidget {
  const DetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: const [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ArtworkSkeleton(width: 132, height: 132),
            SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(height: 20),
                  SizedBox(height: 10),
                  SkeletonBox(width: 150, height: 14),
                  SizedBox(height: 26),
                  SkeletonBox(
                    width: 120,
                    height: AppControl.primaryButtonHeight,
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 24),
        SkeletonBox(width: 110, height: 16),
        SizedBox(height: 12),
        EpisodeTileSkeleton(),
        SizedBox(height: 10),
        EpisodeTileSkeleton(),
        SizedBox(height: 10),
        EpisodeTileSkeleton(),
        SizedBox(height: 10),
        EpisodeTileSkeleton(),
      ],
    );
  }
}

/// Khung danh sách dòng (kết quả tìm kiếm, "đang nghe").
class ListSkeleton extends StatelessWidget {
  final int count;
  const ListSkeleton({super.key, this.count = 6});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpace.loose),
      itemCount: count,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => const EpisodeTileSkeleton(),
    );
  }
}
