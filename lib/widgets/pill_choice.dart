import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Pill chọn-một cho thanh công cụ.
///
/// Chọn = fill `accent` + **chữ trắng** + shadow; không chọn = mặt kính +
/// `textSecondary`. **Đừng tự chế pill nữa** — mọi thanh lọc dùng lại widget
/// này để cả hàng cùng chiều cao [AppControl.pillHeight] và cùng hành vi.
class PillChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  /// Glyph nhỏ trước nhãn (icon của bộ lọc).
  final IconData? icon;

  /// Mũi tên xuống cho pill mở menu.
  final bool showChevron;

  const PillChoice({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.icon,
    this.showChevron = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final glass = context.glass;
    final fg = selected ? Colors.white : palette.textSecondary;

    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: AppMotion.hover,
        curve: AppMotion.curve,
        height: AppControl.pillHeight,
        decoration: BoxDecoration(
          color: selected ? palette.accent : glass.surfaceFill,
          borderRadius: BorderRadius.circular(AppControl.pillRadius),
          border: Border.all(color: selected ? palette.accent : glass.hair),
          boxShadow: selected ? glass.cardShadow : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppControl.pillRadius),
            child: Padding(
              padding: AppControl.padding,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: AppControl.iconSizeChip, color: fg),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      color: fg,
                      fontSize: AppControl.pillFontSize,
                      fontWeight: AppControl.fontWeight,
                    ),
                  ),
                  if (showChevron) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.expand_more_rounded,
                      size: AppControl.iconSizeChip + 3,
                      color: fg,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hàng pill cuộn ngang. Một hàng phải đọc như **một dải** — cùng chiều cao,
/// cùng khoảng cách.
class PillBar extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets padding;

  const PillBar({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpace.loose),
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i != children.length - 1)
              const SizedBox(width: AppSpace.normal),
          ],
        ],
      ),
    );
  }
}

/// Chip một bộ lọc đang active — bấm để xoá đúng chiều đó. Nền accent wash +
/// chữ accent: nhìn là biết "đây là điều đang giới hạn danh sách".
class ActiveFilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onClear;

  const ActiveFilterChip({
    super.key,
    required this.label,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = BorderRadius.circular(AppControl.pillRadius);
    return Material(
      color: palette.accentWash,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onClear,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: AppControl.pillFontSize - 1,
                  fontWeight: FontWeight.w600,
                  color: palette.accentOnSurface,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.close_rounded,
                size: 13,
                color: palette.accentOnSurface,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
