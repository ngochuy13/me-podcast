import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../models/podcast.dart';
import '../../services/download/download_service.dart';
import '../../services/library/downloaded_episode.dart';
import '../../services/player/audio_player_controller.dart';
import '../../utils/format.dart';
import 'section_shared.dart';

/// Khối các tập đang tải — tiến trình + nút huỷ.
class DownloadingSection extends StatelessWidget {
  final DownloadService service;
  const DownloadingSection({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final active = service.active.values.toList();
    if (active.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('Đang tải (${active.length})'),
        for (final ad in active) _DownloadingTile(ad: ad, service: service),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _DownloadingTile extends StatelessWidget {
  final ActiveDownload ad;
  final DownloadService service;
  const _DownloadingTile({required this.ad, required this.service});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percent = (ad.progress * 100).toStringAsFixed(0);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(value: ad.progress, strokeWidth: 2.5),
      ),
      title: Text(ad.episode.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${ad.podcast.name} · $percent%'),
      trailing: IconButton(
        tooltip: 'Huỷ tải',
        visualDensity: VisualDensity.compact,
        icon: Icon(Icons.close, color: theme.colorScheme.outline),
        onPressed: () => service.cancel(ad.episode.id),
      ),
    );
  }
}

/// Khối các tập đã tải xong — phát lại, gỡ, xoá tất cả.
class DownloadedSection extends StatelessWidget {
  final List<DownloadedEpisode> items;
  final DownloadService service;
  final AudioPlayerController player;
  const DownloadedSection({
    super.key,
    required this.items,
    required this.service,
    required this.player,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle('Đã tải (0)'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Chưa có tập nào tải xuống. Mở một kênh, bấm nút tải trên từng tập '
              'để nghe offline.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
          ),
        ],
      );
    }
    String size(int bytes) {
      if (bytes >= 1 << 20) return '${(bytes / (1 << 20)).toStringAsFixed(1)} MB';
      if (bytes >= 1 << 10) return '${(bytes / (1 << 10)).toStringAsFixed(0)} KB';
      return '$bytes B';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('Đã tải (${items.length})'),
        for (final d in items)
          _DownloadedTile(
            d: d,
            service: service,
            player: player,
            sizeLabel: size(d.sizeBytes),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _DownloadedTile extends StatelessWidget {
  final DownloadedEpisode d;
  final DownloadService service;
  final AudioPlayerController player;
  final String sizeLabel;
  const _DownloadedTile({
    required this.d,
    required this.service,
    required this.player,
    required this.sizeLabel,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.check_circle, color: Colors.green),
      title: Text(d.episode.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${d.podcastName} · ${d.episode.duration > Duration.zero ? formatDuration(d.episode.duration) : ''} · $sizeLabel'
            .replaceAll(' ·  · ', ' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Phát offline',
            icon: const Icon(Icons.play_arrow),
            onPressed: () => player.playEpisode(
              podcast: Podcast(
                id: d.podcastId,
                name: d.podcastName,
                slug: d.podcastId,
                author: '',
                description: '',
                episodeCount: 0,
                artwork: PodcastArtwork(url: d.artworkUrl),
              ),
              episode: d.episode,
            ),
          ),
          IconButton(
            tooltip: 'Gỡ tải',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.delete_outline,
              color: Theme.of(context).colorScheme.outline,
            ),
            onPressed: () => service.delete(d.episode.id),
          ),
        ],
      ),
    );
  }
}

/// Khối "Sao lưu & Đồng bộ" — xuất/nhập dữ liệu người dùng.
class BackupSection extends StatelessWidget {
  final VoidCallback onExport;
  final VoidCallback onImport;
  final bool busy;
  const BackupSection({
    super.key,
    required this.onExport,
    required this.onImport,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Sao lưu & đồng bộ'),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : onExport,
                icon: const Icon(Icons.upload_file_outlined, size: 18),
                label: const Text('Xuất file'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : onImport,
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Nhập file'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Xuất kênh/tập đã lưu, "đang nghe dở" và cài đặt ra một file JSON; '
          'chép file sang máy khác rồi Nhập là có lại. Nhập là trộn — không đè '
          'mất dữ liệu sẵn có. File không chứa file âm thanh hay thông tin đăng nhập.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.outline,
          ),
        ),
      ],
    );
  }
}

/// Khối "Dọn dẹp" — xoá cache ảnh + xoá tất cả tập đã tải.
class CleanupSection extends StatelessWidget {
  final VoidCallback onClearImageCache;
  final VoidCallback? onDeleteAll; // null = không có gì để xoá

  const CleanupSection({
    super.key,
    required this.onClearImageCache,
    this.onDeleteAll,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Dọn dẹp'),
        OutlinedButton.icon(
          onPressed: onClearImageCache,
          icon: const Icon(Icons.image_outlined, size: 18),
          label: const Text('Xoá cache ảnh'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onDeleteAll,
          icon: const Icon(Icons.delete_sweep_outlined, size: 18),
          label: const Text('Xoá tất cả tập đã tải'),
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.colorScheme.error,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Xoá cache ảnh giải phóng RAM khi app phình vì lướt nhiều bìa; '
          'xoá tất cả tập đã tải giải phóng dung lượng máy.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.outline,
          ),
        ),
      ],
    );
  }
}

/// Hỏi trước khi nhập: có lấy luôn cài đặt của máy kia không.
/// Trả `null` nếu người dùng huỷ.
Future<bool?> askRestoreSettings(BuildContext context) {
  var restore = false;
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        title: const Text('Nhập dữ liệu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kênh/tập đã lưu, "đang nghe dở" và tập đã tải sẽ được trộn vào '
              'máy này — không mất gì đang có.',
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: restore,
              onChanged: (v) => setState(() => restore = v ?? false),
              title: const Text('Lấy cả cài đặt'),
              subtitle: const Text(
                'Nguồn, tốc độ phát và lịch sử tìm — sẽ đè lên cài đặt của máy này.',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, restore),
            child: const Text('Nhập'),
          ),
        ],
      ),
    ),
  );
}

/// Trợ giúp nhập file sao lưu qua [FilePicker] — tách riêng để test được.
Future<String?> pickBackupFile() async {
  final picked = await FilePicker.pickFiles(
    dialogTitle: 'Chọn file sao lưu',
    type: FileType.custom,
    allowedExtensions: const ['json'],
  );
  if (picked.isEmpty) return null;
  final bytes = await picked.first.readAsBytes();
  return utf8.decode(bytes);
}
