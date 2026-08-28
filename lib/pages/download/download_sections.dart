import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../models/podcast.dart';
import '../../services/download/download_service.dart';
import '../../services/library/downloaded_episode.dart';
import '../../services/player/audio_player_controller.dart';
import '../../theme/tokens.dart';
import '../../utils/format.dart';
import '../../widgets/status_views.dart';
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
        SectionTitle('Đang tải', trailingText: '${active.length}'),
        for (final ad in active) _DownloadingTile(ad: ad, service: service),
        const SizedBox(height: AppSpace.normal),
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
    final p = context.palette;
    final percent = (ad.progress * 100).toStringAsFixed(0);
    return Semantics(
      label:
          'Đang tải ${ad.episode.name}, kênh ${ad.podcast.name}, $percent phần trăm',
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        // Vòng tròn **có giá trị**, không phải vòng xoay vô định: người dùng
        // cần biết còn bao lâu chứ không chỉ biết "đang bận".
        leading: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            value: ad.progress <= 0 ? null : ad.progress,
            strokeWidth: 2.5,
          ),
        ),
        title: Text(
          ad.episode.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${ad.podcast.name} · $percent%',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: IconButton(
          tooltip: 'Huỷ tải',
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.close, color: p.textFaint),
          onPressed: () => service.cancel(ad.episode.id),
        ),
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
          const SectionTitle('Đã tải'),
          const EmptyView(
            icon: Icons.download_for_offline_outlined,
            message: 'Chưa có tập nào tải xuống',
            hint: 'Mở một kênh rồi bấm nút tải trên từng tập để nghe offline.',
            compact: true,
          ),
        ],
      );
    }
    String size(int bytes) {
      if (bytes >= 1 << 20) {
        return '${(bytes / (1 << 20)).toStringAsFixed(1)} MB';
      }
      if (bytes >= 1 << 10) {
        return '${(bytes / (1 << 10)).toStringAsFixed(0)} KB';
      }
      return '$bytes B';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          'Đã tải',
          // Số tập **và** tổng dung lượng: người vào tab này thường vì máy hết
          // chỗ, con số tập không trả lời được câu hỏi đó.
          trailingText:
              '${items.length} · ${size(items.fold<int>(0, (a, d) => a + d.sizeBytes))}',
        ),
        for (final d in items)
          _DownloadedTile(
            d: d,
            service: service,
            player: player,
            sizeLabel: size(d.sizeBytes),
          ),
        const SizedBox(height: AppSpace.normal),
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
    final p = context.palette;
    final meta =
        '${d.podcastName} · ${d.episode.duration > Duration.zero ? formatDuration(d.episode.duration) : ''} · $sizeLabel'
            .replaceAll(' ·  · ', ' · ');
    return Semantics(
      label: 'Đã tải ${d.episode.name}, $meta',
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.check_circle, color: p.online),
        title: Text(
          d.episode.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis),
        // Hai nút đều compact: trên máy hẹp, tên tập dài cộng hai nút cỡ
        // thường là đẩy tiêu đề cụt còn vài chữ.
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Phát offline',
              visualDensity: VisualDensity.compact,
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
              icon: Icon(Icons.delete_outline, color: p.textFaint),
              onPressed: () => service.delete(d.episode.id),
            ),
          ],
        ),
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
            const SizedBox(width: AppSpace.normal),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : onImport,
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Nhập file'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.tight),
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
        const SizedBox(height: AppSpace.normal),
        OutlinedButton.icon(
          onPressed: onDeleteAll,
          icon: const Icon(Icons.delete_sweep_outlined, size: 18),
          label: const Text('Xoá tất cả tập đã tải'),
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.colorScheme.error,
          ),
        ),
        const SizedBox(height: AppSpace.tight),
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
            const SizedBox(height: AppSpace.normal),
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
