import 'package:flutter/material.dart';

import '../services/connectivity_service.dart';
import '../theme/tokens.dart';

/// Băng báo mất mạng ở đầu nội dung — nhắc người dùng rằng mọi thứ mới mẻ sẽ
/// không tải được, còn thư viện đã lưu/tải vẫn xem bình thường.
///
/// Ẩn khi có mạng lại. Nhẹ (một dòng, không nút) để không cướp sự chú ý khỏi
/// nội dung vốn vẫn dùng được.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ConnectivityService.instance.online,
      builder: (context, online, _) {
        if (online) return const SizedBox.shrink();
        final palette = context.palette;
        return Container(
          width: double.infinity,
          color: palette.warn.withValues(alpha: 0.14),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.loose,
            vertical: 8,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off_rounded, size: 16, color: palette.warn),
              const SizedBox(width: AppSpace.tight),
              Expanded(
                child: Text(
                  'Mất kết nối mạng — nội dung đã tải vẫn dùng được.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
