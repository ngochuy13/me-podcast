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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.library,
      builder: (context, _) {
        final entries = widget.library.continueListening;
        if (entries.isEmpty) return const SizedBox.shrink();
        final shown = entries.take(widget.max).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'Nghe tiếp',
              trailingText: entries.length > shown.length
                  ? '${shown.length}/${entries.length}'
                  : null,
            ),
            for (final e in shown)
              Dismissible(
                key: ValueKey(e.keyId),
                direction: DismissDirection.endToStart,
                background: const _DismissBackground(),
                onDismissed: (_) => _remove(e),
                child: _ListeningTile(
                  entry: e,
                  busy: _busyKey == e.keyId,
                  onTap: () => _resume(e),
                ),
              ),
            const SizedBox(height: AppSpace.normal),
          ],
        );
      },
    );
  }

  Future<void> _remove(ListenEntry e) async {
    final messenger = ScaffoldMessenger.of(context);
    final removed = await widget.library.removeListenEntry(e.keyId);
    if (removed == null || !mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text('Đã bỏ “${removed.episodeName}” khỏi Nghe tiếp'),
        action: SnackBarAction(
          label: 'Hoàn tác',
          onPressed: () => widget.library.restoreListenEntry(removed),
        ),
      ),
    );
  }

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
              label: 'Bỏ khỏi danh sách',
              onPressed: () => widget.library.removeListenEntry(e.keyId),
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

/// Nền đỏ hiện ra khi vuốt để bỏ một mục.
class _DismissBackground extends StatelessWidget {
  const _DismissBackground();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.normal),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.loose),
      alignment: Alignment.centerRight,
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(AppCard.radius),
      ),
      child: Icon(Icons.delete_outline_rounded, color: scheme.onErrorContainer),
    );
  }
}

class _ListeningTile extends StatelessWidget {
  final ListenEntry entry;
  final bool busy;
  final VoidCallback onTap;
  const _ListeningTile({
    required this.entry,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = context.palette;
    final percent = (entry.progress * 100).round();
    return Padding(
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
                    : Icon(Icons.play_circle_fill, color: scheme.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
