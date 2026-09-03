import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../services/library/library_store.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../utils/responsive.dart';
import '../widgets/glass_card.dart';
import '../widgets/status_views.dart';
import '../widgets/sync_section.dart';
import 'account/profile_header.dart';
import 'account/stat_row.dart';

/// Tab "Tài khoản" — hồ sơ local (không login thật, podcast không có backend
/// tài khoản) + thống kê thư viện người dùng. Copy style bản me-truyen-chu:
/// hero card + các dòng thông số trong GlassCard.
class AccountPage extends StatelessWidget {
  final LibraryStore library;

  /// Đưa người dùng sang tab Tìm kiếm khi thư viện còn rỗng — màn "chưa có gì"
  /// mà không có lối đi tiếp thì là ngõ cụt.
  final VoidCallback? onExplore;

  /// Chế độ giao diện hiện tại — nghe để đổi lựa chọn theo app.
  final ValueListenable<ThemeMode?>? theme;

  /// Đổi chế độ giao diện (ghi pref + cập nhật notifier ở tầng app).
  final ValueChanged<ThemeMode?>? onThemeMode;

  const AccountPage({
    super.key,
    required this.library,
    this.onExplore,
    this.theme,
    this.onThemeMode,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tài khoản')),
      body: ContentWidth(
        maxWidth: 520,
        child: ListenableBuilder(
          listenable: library,
          builder: (context, _) => _Profile(
            library: library,
            onExplore: onExplore,
            theme: theme,
            onThemeMode: onThemeMode,
          ),
        ),
      ),
    );
  }
}

class _Profile extends StatelessWidget {
  final LibraryStore library;
  final VoidCallback? onExplore;
  final ValueListenable<ThemeMode?>? theme;
  final ValueChanged<ThemeMode?>? onThemeMode;

  const _Profile({
    required this.library,
    this.onExplore,
    this.theme,
    this.onThemeMode,
  });

  @override
  Widget build(BuildContext context) {
    final continueList = library.continueListening;
    final savedChannels = library.savedChannelIds.length;
    final savedEpisodes = library.savedEpisodes.length;
    final finished = library.finishedCount;
    final empty =
        continueList.isEmpty &&
        savedChannels == 0 &&
        savedEpisodes == 0 &&
        finished == 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.loose,
        AppSpace.normal,
        AppSpace.loose,
        AppSpace.section,
      ),
      children: [
        const ProfileHeader(),
        const SizedBox(height: AppSpace.loose),
        // Đặt trên cả thống kê và nằm ngoài nhánh "thư viện rỗng": máy vừa cài
        // xong đúng là máy cần gõ mã đồng bộ nhất, giấu nó sau một màn trống là
        // người dùng phải nghe lại từ đầu.
        GlassCard(child: SyncSection(onChanged: library.reloadFromPrefs)),
        const SizedBox(height: AppSpace.loose),
        if (theme != null && onThemeMode != null) ...[
          _ThemeSection(
            notifier: theme!,
            onChanged: onThemeMode!,
          ),
          const SizedBox(height: AppSpace.loose),
        ],
        // Thư viện rỗng: bảng bốn số 0 không nói lên điều gì, chỉ làm màn hình
        // trông như hỏng. Đưa thẳng một lối đi tiếp thay vì bảng trống.
        if (empty)
          EmptyView(
            icon: Icons.podcasts_outlined,
            message: 'Chưa có gì trong thư viện',
            hint: 'Nghe hoặc lưu một kênh, thống kê sẽ hiện ở đây.',
            action: FilledButton.tonalIcon(
              onPressed: onExplore,
              icon: const Icon(Icons.search, size: AppControl.iconSize),
              label: const Text('Tìm kênh để nghe'),
            ),
          )
        else ...[
          Semantics(
            container: true,
            label:
                'Thống kê thư viện: đang nghe dở ${continueList.length}, '
                'kênh đã lưu $savedChannels, tập đã lưu $savedEpisodes, '
                'đã nghe xong $finished tập, tổng ${formatDuration(library.totalListened)}',
            child: GlassCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  StatRow(
                    icon: Icons.headphones_outlined,
                    label: 'Đang nghe dở',
                    value: '${continueList.length}',
                  ),
                  StatRow(
                    icon: Icons.bookmark_outline,
                    label: 'Kênh đã lưu',
                    value: '$savedChannels',
                  ),
                  StatRow(
                    icon: Icons.bookmark_added_outlined,
                    label: 'Tập đã lưu',
                    value: '$savedEpisodes',
                  ),
                  StatRow(
                    icon: Icons.check_circle_outline,
                    label: 'Đã nghe xong',
                    value: '$finished tập',
                  ),
                  StatRow(
                    icon: Icons.timelapse_rounded,
                    label: 'Tổng thời gian nghe',
                    value: formatDuration(library.totalListened),
                    last: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.section),
          if (continueList.isNotEmpty)
            OutlinedButton.icon(
              onPressed: () => _confirmClearHistory(context),
              icon: const Icon(
                Icons.delete_sweep_outlined,
                size: AppControl.iconSize,
              ),
              label: const Text('Xoá lịch sử đang nghe'),
            ),
        ],
      ],
    );
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xoá lịch sử đang nghe?'),
        content: const Text(
          'Toàn bộ "đang nghe dở" sẽ bị xoá. Kênh và tập đã lưu vẫn còn nguyên.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok == true) await library.clearHistory();
  }
}

/// Chọn chế độ giao diện: theo hệ thống / sáng / tối. Nghe [notifier] để đồng
/// bộ với lựa chọn ở tầng app mà không cần cả tab dựng lại.
class _ThemeSection extends StatelessWidget {
  final ValueListenable<ThemeMode?> notifier;
  final ValueChanged<ThemeMode?> onChanged;
  const _ThemeSection({required this.notifier, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ValueListenableBuilder<ThemeMode?>(
      valueListenable: notifier,
      builder: (context, mode, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Giao diện',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpace.tight),
          Semantics(
            container: true,
            label: 'Giao diện: ${_label(mode)}',
            child: GlassCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _option(context, palette, 'Theo hệ thống', null, mode),
                  _option(context, palette, 'Sáng', ThemeMode.light, mode),
                  _option(context, palette, 'Tối', ThemeMode.dark, mode),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _label(ThemeMode? mode) =>
      mode == null ? 'theo hệ thống' : mode == ThemeMode.light ? 'sáng' : 'tối';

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
        value == null
            ? Icons.brightness_auto_outlined
            : value == ThemeMode.light
            ? Icons.light_mode_outlined
            : Icons.dark_mode_outlined,
        color: selected ? palette.accentOnSurface : palette.textFaint,
      ),
      title: Text(label),
      trailing: selected
          ? Icon(
              Icons.check_rounded,
              color: palette.accentOnSurface,
            )
          : null,
      onTap: () => onChanged(value),
    );
  }
}
