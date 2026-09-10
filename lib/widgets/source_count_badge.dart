import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Huy hiệu "N nguồn" trên thẻ kênh.
///
/// Trang chủ gom mọi nguồn đang bật, mà cùng một podcast rất hay có mặt ở cả
/// thư mục iTunes lẫn feed RSS trực tiếp. Chúng được gộp thành một thẻ, và huy
/// hiệu này là chỗ duy nhất nói ra chuyện đó.
///
/// Ẩn hẳn khi chỉ có một nguồn: "1 nguồn" dán trên mọi thẻ là nhiễu, không phải
/// thông tin.
class SourceCountBadge extends StatelessWidget {
  /// Số nguồn đang có kênh này (xem `Podcast.sourceCount`).
  final int count;

  /// Nền mờ để đọc được khi nằm đè lên ảnh bìa kênh.
  final bool onCover;

  const SourceCountBadge({super.key, required this.count, this.onCover = false});

  @override
  Widget build(BuildContext context) {
    if (count < 2) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final palette = context.palette;
    final fg = onCover ? Colors.white : palette.textSecondary;
    return Semantics(
      label: 'Có ở $count nguồn',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: onCover
              ? Colors.black.withValues(alpha: 0.45)
              : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.layers_outlined, size: 11, color: fg),
            const SizedBox(width: 3),
            Text(
              '$count nguồn',
              style: theme.textTheme.labelSmall?.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
