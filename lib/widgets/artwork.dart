import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../utils/image_cache.dart';

/// Ảnh bìa kênh/tập — bo góc, cắt vừa khung, có ảnh thay thế khi thiếu/hỏng.
///
/// Trước đây mỗi màn tự dựng một `_Artwork` riêng (mini-player, nghe tiếp, thư
/// viện, chi tiết): bo góc và ảnh thay thế lệch nhau, và không chỗ nào giải mã
/// ảnh đúng cỡ. Gom về một widget để bìa ở mọi nơi trông như nhau và luôn
/// decode theo kích thước hiển thị.
class Artwork extends StatelessWidget {
  final String? url;

  /// Cạnh của ô vuông bìa.
  final double size;

  /// Bo góc; mặc định theo cỡ: bìa nhỏ bo ít, bìa lớn bo nhiều.
  final double? radius;

  const Artwork({
    super.key,
    required this.url,
    required this.size,
    this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final r = radius ?? (size >= 96 ? AppCard.radius : AppCard.insetRadius);

    Widget fallback() => Container(
      width: size,
      height: size,
      color: scheme.surfaceContainerHighest,
      child: Icon(
        Icons.podcasts,
        // Icon co theo ô để bìa 40px không bị icon chiếm hết.
        size: (size * 0.42).clamp(14.0, 90.0),
        color: scheme.onSurfaceVariant,
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(r),
      child: url == null || url!.isEmpty
          ? fallback()
          : CachedNetworkImage(
              imageUrl: url!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              memCacheWidth: decodeWidth(context, size),
              placeholder: (_, _) => Container(
                width: size,
                height: size,
                color: scheme.surfaceContainerHighest,
              ),
              errorWidget: (_, _, _) => fallback(),
            ),
    );
  }
}
