import 'package:flutter/material.dart';

import '../../widgets/section_header.dart';

/// Tiêu đề một khối section trong trang Tải xuống.
/// Tiêu đề mục trong tab Tải xuống.
///
/// Chỉ là lớp mỏng trên [SectionHeader] để tab này có **cùng nhịp tiêu đề**
/// (padding, cỡ chữ, chỗ đặt nhãn phụ) với Trang chủ/Chi tiết, thay vì tự dựng
/// một kiểu tiêu đề riêng.
class SectionTitle extends StatelessWidget {
  final String text;

  /// Nhãn phụ bên phải (vd: số lượng, dung lượng).
  final String? trailingText;

  const SectionTitle(this.text, {super.key, this.trailingText});

  @override
  Widget build(BuildContext context) =>
      SectionHeader(title: text, trailingText: trailingText);
}
