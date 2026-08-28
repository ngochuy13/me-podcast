import 'package:flutter/material.dart';

/// Tiêu đề một mục ở màn hình chính: title + link "Xem thêm" (tuỳ chọn).
class SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;

  /// Nhãn phụ bên phải tiêu đề (vd: số lượng).
  final String? trailingText;

  /// Chữ trên nút hành động bên phải — không phải mục nào cũng là "Xem thêm"
  /// (vd: "Xoá" cho lịch sử tìm kiếm).
  final String seeAllLabel;

  const SectionHeader({
    super.key,
    required this.title,
    this.onSeeAll,
    this.trailingText,
    this.seeAllLabel = 'Xem thêm',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 10),
      child: Row(
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          if (trailingText != null) ...[
            const SizedBox(width: 8),
            Text(trailingText!, style: theme.textTheme.bodySmall),
          ],
          const Spacer(),
          if (onSeeAll != null)
            TextButton(onPressed: onSeeAll, child: Text(seeAllLabel)),
        ],
      ),
    );
  }
}
