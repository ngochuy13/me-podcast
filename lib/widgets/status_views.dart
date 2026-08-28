import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Trạng thái rỗng: icon + tiêu đề + mô tả + **một lối ra**.
///
/// Kiểu *chưa có gì* → kèm [action] để người dùng làm bước đầu tiên; *không
/// khớp bộ lọc* → [EmptyView.noMatches]. Mỗi trạng thái rỗng phải nói được
/// **làm gì tiếp**. Màu lấy từ token (`context.palette`), không hardcode.
class EmptyView extends StatelessWidget {
  final String message;

  /// Câu phụ nói rõ bước kế tiếp.
  final String? hint;
  final IconData icon;
  final Widget? action;

  /// Bản gọn cho vùng hẹp (trong card, cột phụ).
  final bool compact;

  const EmptyView({
    super.key,
    required this.message,
    this.hint,
    this.icon = Icons.inbox_outlined,
    this.action,
    this.compact = false,
  });

  /// Có dữ liệu nhưng bộ lọc không khớp — không có action, đổi bộ lọc là xong.
  const EmptyView.noMatches({super.key, this.hint})
    : message = 'Không có kênh nào khớp bộ lọc.',
      icon = Icons.filter_alt_off_outlined,
      action = null,
      compact = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.section),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 32 : 44, color: p.textFaint),
            SizedBox(height: compact ? AppSpace.normal : AppSpace.loose),
            Text(
              message,
              textAlign: TextAlign.center,
              style: compact
                  ? theme.textTheme.bodyMedium
                  : theme.textTheme.titleSmall,
            ),
            if (hint != null) ...[
              const SizedBox(height: AppSpace.tight + 2),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: p.textFaint),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpace.loose),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Lỗi kèm lối ra: câu người-đọc-hiểu + nút thử lại.
///
/// Nguồn podcast là RSS/HTTP nên lỗi hay gặp là mất mạng hoặc feed hỏng —
/// [friendly] dịch các lỗi đó sang tiếng Việt thay vì phơi `SocketException`
/// ra màn hình. Lỗi lạ dùng câu chung, không lộ stack/internals.
class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  /// Nhãn nút — mặc định "Thử lại".
  final String retryLabel;

  const ErrorView({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel = 'Thử lại',
  });

  /// Rút message thân thiện từ lỗi bất kỳ — dùng cho [ErrorView] lẫn [EmptyView].
  static String friendly(Object e) {
    if (e is SocketException) {
      return 'Không có kết nối mạng. Kiểm tra Wi-Fi hoặc dữ liệu di động.';
    }
    if (e is TimeoutException) {
      return 'Nguồn phản hồi quá lâu. Thử lại giúp nhé.';
    }
    if (e is HttpException) {
      return 'Nguồn podcast đang lỗi. Thử lại sau ít phút.';
    }
    if (e is FormatException) {
      return 'Dữ liệu nguồn không đọc được (feed có thể đang hỏng).';
    }
    return 'Có lỗi xảy ra. Vui lòng thử lại sau.';
  }

  @override
  Widget build(BuildContext context) {
    return EmptyView(
      icon: Icons.cloud_off_outlined,
      message: message,
      action: OutlinedButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh_rounded, size: AppControl.iconSize),
        label: Text(retryLabel),
      ),
    );
  }
}
