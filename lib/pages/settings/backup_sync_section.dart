import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/backup.dart';
import '../../services/download/download_service.dart';
import '../../services/library/library_store.dart';
import '../../services/prefs.dart';
import '../../theme/tokens.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/sync_section.dart';
import '../download/download_sections.dart';

/// Khối "Sao lưu & đồng bộ" của tab Cài đặt: xuất/nhập file **và** đồng bộ
/// bằng mã, đặt cạnh nhau.
///
/// Hai thứ này cùng trả lời một câu hỏi — "làm sao có lại dữ liệu ở máy khác?"
/// — chỉ khác thủ công với tự động. Trước kia chúng nằm ở hai tab khác nhau,
/// đó chính là chỗ khó hiểu.
///
/// Tự giữ cờ bận thay vì đẩy lên trang: chỉ mấy nút ở đây bị khoá khi đang
/// xuất/nhập, trang không cần biết.
class BackupSyncSection extends StatefulWidget {
  final Prefs prefs;
  final DownloadService downloads;
  final LibraryStore library;

  const BackupSyncSection({
    super.key,
    required this.prefs,
    required this.downloads,
    required this.library,
  });

  @override
  State<BackupSyncSection> createState() => _BackupSyncSectionState();
}

class _BackupSyncSectionState extends State<BackupSyncSection> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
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
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    setState(() => _busy = true);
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
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      BackupSection(busy: _busy, onExport: _export, onImport: _import),
      const SizedBox(height: AppSpace.normal),
      GlassCard(child: SyncSection(onChanged: widget.library.reloadFromPrefs)),
    ],
  );
}
