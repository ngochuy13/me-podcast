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
