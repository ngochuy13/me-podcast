import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/backup.dart';
import '../services/download/download_service.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import '../services/prefs.dart';
import '../theme/tokens.dart';
import '../utils/responsive.dart';
import 'download/download_sections.dart';

/// Tab "Tải xuống": tập đang tải + tập đã tải (phát/gỡ) + Sao lưu & Đồng bộ +
/// Dọn dẹp. Cấu trúc theo bản me-truyen-chu, thích nghi cho podcast audio.
class DownloadPage extends StatefulWidget {
  final LibraryStore library;
  final AudioPlayerController player;
  final DownloadService downloads;
  final PodcastBackend backend;
  final Prefs prefs;

  const DownloadPage({
    super.key,
    required this.library,
    required this.player,
    required this.downloads,
    required this.backend,
    required this.prefs,
  });

  @override
  State<DownloadPage> createState() => _DownloadPageState();
}

class _DownloadPageState extends State<DownloadPage> {
  bool _backupBusy = false;

  // ----- Sao lưu -----

  Future<void> _exportBackup() async {
    setState(() => _backupBusy = true);
    try {
      final json = BackupService(widget.prefs).exportJson();
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Lưu file sao lưu',
        fileName: BackupService.fileNameFor(DateTime.now()),
        bytes: Uint8List.fromList(utf8.encode(json)),
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (!mounted) return;
      if (saved == null) return; // người dùng bấm huỷ
      _snack('Đã lưu sao lưu: $saved');
    } catch (e) {
      if (mounted) _snack('Không xuất được file sao lưu: $e');
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  Future<void> _importBackup() async {
    setState(() => _backupBusy = true);
    try {
      final content = await pickBackupFile();
      if (!mounted || content == null) return; // huỷ
      final data = BackupService.decode(content);
      final restoreSettings = await askRestoreSettings(context);
      if (!mounted || restoreSettings == null) return; // huỷ
      final report = await BackupService(
        widget.prefs,
      ).import(data, restoreSettings: restoreSettings);
      // Sau khi trộn dữ liệu (BackupService ghi thẳng Prefs) -> nạp lại store
      // để thư viện + download service phản ánh dữ liệu mới.
      await widget.downloads.load();
      await widget.library.reloadFromPrefs();
      if (!mounted) return;
      _snack(report.summary);
    } on BackupFormatException catch (e) {
      if (mounted) _snack(e.message);
    } on FormatException {
      if (mounted) _snack('File không phải văn bản JSON.');
    } catch (e) {
      if (mounted) _snack('Không nhập được file sao lưu: $e');
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  // ----- Dọn dẹp -----

  void _clearImageCache() {
    final cache = PaintingBinding.instance.imageCache;
    final n = cache.currentSize;
    cache.clear();
    cache.clearLiveImages();
    _snack('Đã xoá cache ảnh ($n ảnh).');
  }

  Future<void> _deleteAll() async {
    final ok = await _confirm(
      'Xoá tất cả tập đã tải?',
      'Mọi file âm thanh đã tải sẽ bị xoá, không thể hoàn tác.',
    );
    if (ok != true) return;
    await widget.downloads.deleteAll();
    if (mounted) _snack('Đã xoá tất cả tập đã tải.');
  }

  Future<bool?> _confirm(String title, String message) => showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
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
        title: const Text('Tải xuống'),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh),
            onPressed: () => downloads.load(),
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
              DownloadingSection(service: downloads),
              if (downloads.active.isNotEmpty)
                const SizedBox(height: AppSpace.section),
              DownloadedSection(
                items: downloads.downloaded,
                service: downloads,
                player: widget.player,
              ),
              const SizedBox(height: AppSpace.section),
              BackupSection(
                busy: _backupBusy,
                onExport: _exportBackup,
                onImport: _importBackup,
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
