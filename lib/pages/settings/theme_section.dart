import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../theme/tokens.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/section_header.dart';

/// Chọn chế độ giao diện: theo hệ thống / sáng / tối.
///
/// Nghe [notifier] thay vì nhận thẳng giá trị: đổi chế độ là đổi ở tầng app,
/// dựng lại cả tab Cài đặt chỉ để tô lại một dấu tích là phí.
class ThemeSection extends StatelessWidget {
  final ValueListenable<ThemeMode?> notifier;
  final ValueChanged<ThemeMode?> onChanged;

  const ThemeSection({
    super.key,
    required this.notifier,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ValueListenableBuilder<ThemeMode?>(
      valueListenable: notifier,
      builder: (context, mode, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: 'Giao diện'),
          Semantics(
            container: true,
            label: 'Giao diện: ${_label(mode)}',
            child: GlassCard(
              padding: EdgeInsets.zero,
              // GlassCard tự vẽ nền, mà ListTile lại vẽ nền + gợn chạm lên
              // Material gần nhất -> không có lớp Material riêng thì gợn chạm
              // bị nền của card nuốt mất (Flutter assert đúng chỗ này).
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    _option(context, palette, 'Theo hệ thống', null, mode),
                    _option(context, palette, 'Sáng', ThemeMode.light, mode),
                    _option(context, palette, 'Tối', ThemeMode.dark, mode),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _label(ThemeMode? mode) => mode == null
      ? 'theo hệ thống'
      : mode == ThemeMode.light
      ? 'sáng'
      : 'tối';

  static IconData _icon(ThemeMode? value) => value == null
      ? Icons.brightness_auto_outlined
      : value == ThemeMode.light
      ? Icons.light_mode_outlined
      : Icons.dark_mode_outlined;

  Widget _option(
    BuildContext context,
    AppPalette palette,
    String label,
    ThemeMode? value,
    ThemeMode? current,
  ) {
    final selected = value == current;
    return ListTile(
      dense: true,
      leading: Icon(
        _icon(value),
        color: selected ? palette.accentOnSurface : palette.textFaint,
      ),
      title: Text(label),
      trailing: selected
          ? Icon(Icons.check_rounded, color: palette.accentOnSurface)
          : null,
      onTap: () => onChanged(value),
    );
  }
}
