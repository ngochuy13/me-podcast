import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../../widgets/glass_card.dart';

/// Đầu trang hồ sơ — card tiêu điểm duy nhất của màn Tài khoản.
///
/// Podcast không có backend đăng nhập nên đây là **hồ sơ local** (người dùng
/// thiết bị này), giữ đúng kiểu hero card như bản me-truyen-chu.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return GlassCard(
      style: GlassCardStyle.hero,
      padding: const EdgeInsets.all(AppSpace.section - 4),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: palette.accentMuted,
            child: const Icon(Icons.podcasts, size: 30, color: Colors.white),
          ),
          const SizedBox(width: AppSpace.loose),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mê Podcast',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpace.tight - 2),
                Text(
                  'Nghe trên thiết bị này · không cần tài khoản',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
