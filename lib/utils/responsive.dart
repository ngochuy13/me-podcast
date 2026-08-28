import 'package:flutter/widgets.dart';

/// Ngưỡng bố cục theo bề rộng màn hình.
enum FormFactor { compact, medium, expanded }

class Breakpoints {
  Breakpoints._();
  static const double medium = 720;
  static const double expanded = 1080;

  static FormFactor of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  static FormFactor fromWidth(double w) {
    if (w >= expanded) return FormFactor.expanded;
    if (w >= medium) return FormFactor.medium;
    return FormFactor.compact;
  }

  /// Có dùng bố cục desktop (điều hướng bên, nhiều cột) hay không.
  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= medium;

  /// Số cột lưới kênh podcast theo bề rộng nội dung.
  ///
  /// Artwork podcast **vuông** (không dọc như bìa truyện) nên một ô hẹp vẫn
  /// đọc được -> điện thoại để 2 cột thay vì 1, tận dụng bề ngang. Cap 5 để ô
  /// không bé xíu trên màn siêu rộng.
  static int podcastColumns(double width) {
    if (width >= 1400) return 5;
    if (width >= 1100) return 4;
    if (width >= 820) return 3;
    return 2;
  }

  /// Số cột lưới truyện gợi ý theo bề rộng.
  static int storyColumns(double width) {
    if (width >= 1500) return 5;
    if (width >= 1200) return 4;
    if (width >= 900) return 3;
    if (width >= medium) return 2;
    return 1;
  }
}

/// Giới hạn bề rộng nội dung và canh giữa (dễ đọc trên màn rộng).
class ContentWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const ContentWidth({super.key, required this.child, this.maxWidth = 1200});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
