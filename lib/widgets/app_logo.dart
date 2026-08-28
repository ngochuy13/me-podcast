import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Logo thương hiệu: khối bo góc gradient với biểu tượng sách mở.
/// Dùng ở app bar, màn đăng nhập... [showText] để kèm tên app.
class AppLogo extends StatelessWidget {
  final double size;
  final bool showText;

  const AppLogo({super.key, this.size = 40, this.showText = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppTheme.brandGradient,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandColors.first.withValues(alpha: 0.45),
            blurRadius: size * 0.4,
            offset: Offset(0, size * 0.14),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Ánh sáng chéo tạo cảm giác kính bóng.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.3),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.center,
                  colors: [
                    Colors.white.withValues(alpha: 0.35),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Icon(
            Icons.podcasts_rounded,
            color: Colors.white,
            size: size * 0.56,
          ),
        ],
      ),
    );

    if (!showText) return mark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(width: size * 0.32),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Mê Podcast',
              style: TextStyle(
                fontSize: size * 0.46,
                fontWeight: FontWeight.w800,
                height: 1.05,
                color: scheme.onSurface,
              ),
            ),
            Text(
              'NGHE',
              style: TextStyle(
                fontSize: size * 0.26,
                fontWeight: FontWeight.w700,
                letterSpacing: 4,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
