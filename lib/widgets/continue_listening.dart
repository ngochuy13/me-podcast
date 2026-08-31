import 'package:flutter/material.dart';

import '../models/podcast.dart';
import '../services/library/library_models.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import 'artwork.dart';
import 'glass_card.dart';
import 'section_header.dart';
import 'status_views.dart';

/// Hàng "Nghe tiếp" — các tập chưa phát xong, bấm để phát lại từ vị trí đã lưu.
/// Dùng cho Home (dọc) và Thư viện. Khi rỗng thì tự co thành không có gì.
///
/// Vuốt trái để **ẩn** chứ không xoá: vị trí nghe dở còn nguyên và nhóm "Đã ẩn"
/// luôn mở lại được.
///
/// Phát tiếp phải đi lấy audioUrl thật từ feed nên có độ trễ: thẻ đang mở hiện
/// vòng quay riêng, và nếu hỏng thì báo bằng SnackBar + nút thử lại — bản trước
/// nuốt lỗi nên bấm vào là *không có gì xảy ra*.
class ContinueListening extends StatefulWidget {
  final LibraryStore library;
  final AudioPlayerController player;
  final PodcastBackend backend;

  /// Số mục tối đa hiển thị (Home để ngắn, Thư viện có thể mở rộng).
  final int max;

  const ContinueListening({
    super.key,
    required this.library,
    required this.player,
    required this.backend,
    this.max = 5,
  });

  @override
  State<ContinueListening> createState() => _ContinueListeningState();
}

class _ContinueListeningState extends State<ContinueListening> {
  /// keyId của mục đang được mở — để khoá bấm trùng và hiện vòng quay đúng thẻ.
  String? _busyKey;

  /// Có đang mở nhóm "Đã ẩn" ra xem không.
  bool _showHidden = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.library,
      builder: (context, _) {
        final entries = widget.library.continueListening;
        final hiddenCount = widget.library.hiddenCount;
        // Còn tập đang giấu thì khối này phải ở lại dù danh sách rỗng: ẩn hết
        // rồi mà thanh "Đang ẩn" cũng biến mất thì không còn lối nào lấy lại.
        if (entries.isEmpty && hiddenCount == 0) return const SizedBox.shrink();
        final shown = entries.take(widget.max).toList();
        final hidden = widget.library.hiddenListening;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'Nghe tiếp',
              trailingText: entries.length > shown.length
                  ? '${shown.length}/${entries.length}'
                  : null,
            ),
            if (hiddenCount > 0) _hiddenBar(hiddenCount),
            for (final e in shown)
              Dismissible(
                key: ValueKey(e.keyId),
                direction: DismissDirection.endToStart,
                background: const _DismissBackground(),
                onDismissed: (_) => _hide(e),
                child: _ListeningTile(
                  entry: e,
                  busy: _busyKey == e.keyId,
                  onTap: () => _resume(e),
                ),
              ),
            if (_showHidden)
              for (final e in hidden)
                _ListeningTile(
                  entry: e,
                  busy: _busyKey == e.keyId,
                  onTap: () => _resume(e),
                  onRestore: () => _restore(e),
                ),
            const SizedBox(height: AppSpace.normal),
          ],
        );
      },
    );
  }

  /// Thanh "Đang ẩn N tập" — lối vào duy nhất để lấy lại đồ đã giấu, nên nó
  /// phải nằm ngay trên danh sách chứ không nấp trong menu cài đặt.
  Widget _hiddenBar(int count) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.normal),
      child: Row(
        children: [
          Icon(
            Icons.visibility_off_rounded,
            size: 16,
            color: palette.textFaint,
          ),
          const SizedBox(width: AppSpace.tight + 2),
          Expanded(
            child: Text(
              'Đang ẩn $count tập',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textFaint),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _showHidden = !_showHidden),
            child: Text(_showHidden ? 'Thu lại' : 'Xem'),
          ),
        ],
      ),
    );
  }

  /// Giấu một tập khỏi "Nghe tiếp", kèm nút hoàn tác.
  ///
  /// Giấu chứ không xoá: vị trí nghe dở còn nguyên, đổi ý là nghe tiếp đúng chỗ
  /// cũ. Xoá hẳn thì máy kia vẫn giữ bản cũ và dựng tập đó dậy ở vòng đồng bộ
  /// sau — dọn mãi không sạch.
  Future<void> _hide(ListenEntry e) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await widget.library.setListenHidden(e.keyId, true)) return;
    if (!mounted) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('Đã ẩn “${e.episodeName}” khỏi Nghe tiếp'),
          action: SnackBarAction(
            label: 'Hoàn tác',
            onPressed: () => _restore(e),
          ),
        ),
      );
  }

  /// Hiện lại một tập đã giấu.
  Future<void> _restore(ListenEntry e) =>
      widget.library.setListenHidden(e.keyId, false);

  Future<void> _resume(ListenEntry e) async {
    if (_busyKey != null) return; // đang mở một mục khác
    setState(() => _busyKey = e.keyId);
    final messenger = ScaffoldMessenger.of(context);
    try {
      // Lấy audioUrl thật từ kênh rồi phát từ vị trí đã lưu.
      final episodes = (await widget.backend.fetchEpisodes(e.podcastId)).items;
      final target = episodes.where((x) => x.id == e.episodeId).firstOrNull;
      if (target == null) {
        // Feed còn sống nhưng tập đã bị gỡ — nói thẳng, đừng im lặng.
        messenger.showSnackBar(
          SnackBar(
            content: const Text('Tập này không còn trong feed của kênh.'),
            action: SnackBarAction(
              label: 'Ẩn khỏi danh sách',
              onPressed: () => widget.library.setListenHidden(e.keyId, true),
            ),
          ),
        );
        return;
      }

      // Thiếu thông tin kênh chỉ làm mất tên/bìa ở màn phát, không đáng chặn
      // việc phát -> lỗi ở đây nuốt riêng, khác với lỗi lấy danh sách tập.
      Podcast podcast;
      try {
        podcast = await widget.backend.fetchPodcast(e.podcastId);
      } catch (_) {
        podcast = Podcast.unknown;
      }

      await widget.player.playEpisode(
        podcast: podcast,
        episode: target,
        queue: episodes.skip(episodes.indexOf(target) + 1).toList(),
        startAt: e.position,
      );
    } catch (err) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(ErrorView.friendly(err)),
          action: SnackBarAction(label: 'Thử lại', onPressed: () => _resume(e)),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }
}

/// Nền hiện ra khi vuốt — có **chữ** chứ không mỗi icon: người vuốt nửa chừng
/// cần biết chắc mình đang ẩn chứ không phải xoá mất chỗ nghe dở.
class _DismissBackground extends StatelessWidget {
  const _DismissBackground();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.normal),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.loose),
      alignment: Alignment.centerRight,
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(AppCard.radius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.visibility_off_rounded, color: scheme.onErrorContainer),
          const SizedBox(width: AppSpace.tight),
          Text(
            'Ẩn',
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onErrorContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ListeningTile extends StatelessWidget {
  final ListenEntry entry;
  final bool busy;
  final VoidCallback onTap;

  /// Có thì thẻ này thuộc nhóm "Đã ẩn": mờ đi và đổi nút phát thành nút hiện
  /// lại. Thẻ ẩn không vuốt được nữa — vuốt tiếp thì ẩn cái đã ẩn.
  final VoidCallback? onRestore;

  const _ListeningTile({
    required this.entry,
    required this.busy,
    required this.onTap,
    this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = context.palette;
    final percent = (entry.progress * 100).round();
    return Opacity(
      opacity: onRestore == null ? 1 : 0.6,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.normal),
        child: Semantics(
          // Gộp cả thẻ thành một mục bấm được, đọc kèm tiến độ — thay vì để
          // TalkBack đọc rời từng dòng chữ và cả thanh progress.
          button: true,
          label: 'Nghe tiếp ${entry.episodeName}, ${entry.podcastName}',
          value: 'đã nghe $percent phần trăm',
          excludeSemantics: true,
          child: GlassCard(
            onTap: busy ? null : onTap,
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Artwork(url: entry.artworkUrl, size: 48),
                const SizedBox(width: AppSpace.normal + 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.episodeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        entry.podcastName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: entry.progress,
                          minHeight: 4,
                          backgroundColor: palette.accentWash,
                        ),
                      ),
                      const SizedBox(height: AppSpace.tight),
                      Text(
                        '${formatDuration(entry.position)} / '
                        '${formatDuration(entry.duration)} · còn '
                        '${formatDuration(entry.duration - entry.position)}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: palette.textFaint,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.normal),
                SizedBox(
                  width: 28,
                  height: 28,
                  child: busy
                      ? const Padding(
                          padding: EdgeInsets.all(4),
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : onRestore != null
                      ? IconButton(
                          tooltip: 'Hiện lại',
                          padding: EdgeInsets.zero,
                          iconSize: 22,
                          icon: const Icon(Icons.visibility_rounded),
                          onPressed: onRestore,
                        )
                      : Icon(Icons.play_circle_fill, color: scheme.primary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
