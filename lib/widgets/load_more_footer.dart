import 'package:flutter/material.dart';

/// Footer cho danh sách phân trang — **không im lặng** khi tải thêm: spinner
/// khi đang tải, nút thử lại khi load-more thất bại, "— Đã hết —" khi cuối
/// danh sách, và khoảng trống nhỏ khi còn trang.
class LoadMoreFooter extends StatelessWidget {
  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  /// Đã tải hết danh sách — hiện vạch kết thúc thay vì khoảng trống câm.
  final bool ended;

  const LoadMoreFooter({
    super.key,
    required this.loading,
    required this.error,
    required this.onRetry,
    this.ended = false,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Tải thêm thất bại — thử lại'),
          ),
        ),
      );
    }
    if (ended) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Text(
            '— Đã hết —',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    }
    return const SizedBox(height: 24);
  }
}
