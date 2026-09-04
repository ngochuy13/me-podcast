import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../services/download/download_service.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/responsive.dart';
import 'download/download_sections.dart';
import 'settings/backup_sync_section.dart';
import 'settings/library_section.dart';
import 'settings/theme_section.dart';

/// Tab "Cài đặt" — **một chỗ duy nhất** cho mọi thứ không phải là nghe.
///
/// Trước đây việc này nằm rải hai tab: "Tài khoản" giữ giao diện + đồng bộ,
/// "Tải xuống" giữ danh sách tải + sao lưu + dọn dẹp. Tách kiểu đó thì Sao lưu
/// và Đồng bộ — hai nửa của cùng một câu hỏi ("làm sao có lại dữ liệu ở máy
/// khác?") — nằm ở hai tab khác nhau, còn "Tài khoản" thì hứa một thứ app
/// không có (podcast không đăng nhập). Gộp lại theo đúng khuôn tab Cài đặt của
/// me-truyen-tranh: Giao diện -> Thư viện -> Tải xuống -> Sao lưu & đồng bộ ->
/// Dọn dẹp.
class SettingsPage extends StatefulWidget {
  final LibraryStore library;
  final AudioPlayerController player;
  final DownloadService downloads;
  final Prefs prefs;

  /// Chế độ giao diện hiện tại — nghe để đổi lựa chọn theo app.
  final ValueListenable<ThemeMode?> themeMode;
  final ValueChanged<ThemeMode?> onThemeMode;

  /// Thư viện rỗng thì nút thoát ngõ cụt phải đưa về tab Mới.
  final VoidCallback onExplore;

  const SettingsPage({
    super.key,
    required this.library,
    required this.player,
    required this.downloads,
    required this.prefs,
    required this.themeMode,
    required this.onThemeMode,
    required this.onExplore,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  void _clearImageCache() {
    final cache = PaintingBinding.instance.imageCache;
    final n = cache.currentSize;
    cache.clear();
    cache.clearLiveImages();
    _snack('Đã xoá cache ảnh ($n ảnh).');
  }

  Future<void> _deleteAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Xoá tất cả tập đã tải?'),
        content: const Text(
          'Mọi file âm thanh đã tải sẽ bị xoá, không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await widget.downloads.deleteAll();
    if (mounted) _snack('Đã xoá tất cả tập đã tải.');
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    final downloads = widget.downloads;
    // Lề rộng hơn trên màn lớn: 16px hai bên của điện thoại đặt vào cửa sổ
    // desktop trông như chữ dán sát mép.
    final gutter = Breakpoints.isWide(context)
        ? AppSpace.section
        : AppSpace.loose;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cài đặt'),
        actions: [
          IconButton(
            tooltip: 'Làm mới danh sách tải',
            icon: const Icon(Icons.refresh),
            onPressed: downloads.load,
          ),
        ],
      ),
      body: ContentWidth(
        maxWidth: 900,
        child: ListenableBuilder(
          listenable: downloads,
          builder: (context, _) => ListView(
            padding: EdgeInsets.fromLTRB(
              gutter,
              AppSpace.normal,
              gutter,
              AppSpace.section,
            ),
            children: [
              ThemeSection(
                notifier: widget.themeMode,
                onChanged: widget.onThemeMode,
              ),
              const SizedBox(height: AppSpace.section),
              LibrarySection(
                library: widget.library,
                onExplore: widget.onExplore,
              ),
              const SizedBox(height: AppSpace.section),
              DownloadingSection(service: downloads),
              if (downloads.active.isNotEmpty)
                const SizedBox(height: AppSpace.section),
              DownloadedSection(
                items: downloads.downloaded,
                service: downloads,
                player: widget.player,
              ),
              const SizedBox(height: AppSpace.section),
              BackupSyncSection(
                prefs: widget.prefs,
                downloads: downloads,
                library: widget.library,
              ),
              const SizedBox(height: AppSpace.section),
              CleanupSection(
                onClearImageCache: _clearImageCache,
                onDeleteAll: downloads.downloaded.isEmpty ? null : _deleteAll,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
