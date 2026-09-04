import 'package:flutter/material.dart';

import '../models/episode.dart';
import '../models/podcast.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import 'section_header.dart';
import 'status_views.dart';

/// Sheet danh sách tập mở **ngay trong màn phát** — nhảy tới tập nào không
/// phải thoát ra trang kênh. Bổ sung cho hàng đợi "Sắp phát": hàng đợi chỉ giữ
/// các tập phía sau tập đang chạy, sheet này hiện toàn bộ tập của kênh.
///
/// Mở là hiện nhanh hàng đợi hiện có (sẵn trong controller, không cần mạng);
/// phần "tất cả tập của kênh" tải nền qua [backend] — hỏng mạng thì vẫn dùng
/// được phần hàng đợi, không cho cả sheet chết theo.
Future<void> showPlayerEpisodeSheet(
  BuildContext context, {
  required AudioPlayerController player,
  required PodcastBackend? backend,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PlayerEpisodeSheet(player: player, backend: backend),
  );
}

class _PlayerEpisodeSheet extends StatefulWidget {
  final AudioPlayerController player;
  final PodcastBackend? backend;

  const _PlayerEpisodeSheet({required this.player, required this.backend});

  @override
  State<_PlayerEpisodeSheet> createState() => _PlayerEpisodeSheetState();
}

class _PlayerEpisodeSheetState extends State<_PlayerEpisodeSheet> {
  /// Đang tải "tất cả tập của kênh" từ [backend] chưa.
  bool _loading = false;
  Object? _error;
  List<Episode> _all = const [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final backend = widget.backend;
    final pod = widget.player.podcast;
    if (backend == null || pod == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await backend.fetchEpisodes(pod.id);
      if (!mounted) return;
      setState(() {
        _all = list.items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  void _play(Episode e) {
    final source = _all;
    final idx = source.indexWhere((x) => x.id == e.id);
    widget.player.playEpisode(
      podcast: widget.player.podcast ?? Podcast.unknown,
      episode: e,
      // Các tập phía sau tập được chọn (trong thứ tự kênh) thành hàng đợi mới.
      queue: idx < 0 ? const [] : source.skip(idx + 1).toList(),
    );
    // Đóng sheet để người dùng thấy màn phát thay đổi, không phải ngồi nhìn
    // sheet cũ trong lúc tập mới nạp.
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final current = widget.player.episode;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Header(),
            if (current != null) _CurrentTile(episode: current),
            const Divider(height: 1),
            Expanded(child: _Body(child: _buildList(context))),
          ],
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context) {
    final current = widget.player.episode;
    final queue = widget.player.queue;
    // Đang tải tập kênh -> hiện khối cho hãy kiên nhẫn (danh sách có thể dài).
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      // Lỗi mạng phần tập kênh: sheet vẫn mở với hàng đợi hiện tại — không chết
      // toàn bộ vì một lần tải hỏng.
      return SizedBox(
        height: 220,
        child: ErrorView(
          message: ErrorView.friendly(_error!),
          onRetry: _loadAll,
        ),
      );
    }
    final list = _all;
    if (list.isEmpty) {
      // Chưa có danh sách kênh (không truyền backend) — chỉ còn hàng đợi.
      return ListView(
        children: [
          SectionHeader(title: 'Sắp phát', trailingText: '${queue.length} tập'),
          for (final e in queue)
            _QueueEntry(episode: e, onTap: () => _queuePlay(e)),
          const SizedBox(height: AppSpace.section),
        ],
      );
    }
    // Có đủ tập kênh — hiện danh sách gộp: hàng đợi sắp phát + toàn bộ tập kênh.
    return ListView(
      children: [
        if (queue.isNotEmpty)
          SectionHeader(title: 'Sắp phát', trailingText: '${queue.length} tập'),
        for (final e in queue)
          _QueueEntry(episode: e, onTap: () => _queuePlay(e)),
        const SizedBox(height: AppSpace.normal),
        SectionHeader(title: 'Tất cả tập', trailingText: '${list.length} tập'),
        for (final e in list)
          _EpisodeEntry(
            episode: e,
            isCurrent: e.id == current?.id,
            onTap: () => _play(e),
          ),
        const SizedBox(height: AppSpace.section),
      ],
    );
  }

  void _queuePlay(Episode e) {
    // Nhảy tới tập trong hàng đợi hiện có — giữ bất biến: các tập phía sau nó
    // thành "sắp phát" tiếp.
    final q = widget.player.queue;
    final idx = q.indexWhere((x) => x.id == e.id);
    widget.player.playEpisode(
      podcast: widget.player.podcast ?? Podcast.unknown,
      episode: e,
      queue: idx < 0 ? const [] : q.skip(idx + 1).toList(),
    );
    Navigator.of(context).pop();
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.section,
        6,
        AppSpace.loose,
        0,
      ),
      child: Row(
        children: [
          Text(
            'Danh sách tập',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Đóng',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}

/// Dòng nổi bật cho tập đang phát — đầu sheet, dễ nhìn thấy đang nghe tới đâu.
class _CurrentTile extends StatelessWidget {
  final Episode episode;
  const _CurrentTile({required this.episode});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    return ListTile(
      leading: const Icon(Icons.graphic_eq, color: Color(0xFF2F5BEA)),
      title: Text(episode.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('Đang phát', style: theme.textTheme.labelSmall),
      trailing: Icon(Icons.play_circle, color: p.accentOnSurface),
    );
  }
}

/// Một tập trong hàng đợi (chưa phát, sắp tới).
class _QueueEntry extends StatelessWidget {
  final Episode episode;
  final VoidCallback onTap;
  const _QueueEntry({required this.episode, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
      leading: const Icon(Icons.music_note, size: 20),
      title: Text(episode.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: episode.duration > Duration.zero
          ? Text(formatDuration(episode.duration))
          : null,
      onTap: onTap,
    );
  }
}

/// Một tập trong danh sách đầy đủ của kênh.
class _EpisodeEntry extends StatelessWidget {
  final Episode episode;
  final bool isCurrent;
  final VoidCallback onTap;
  const _EpisodeEntry({
    required this.episode,
    required this.isCurrent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      selected: isCurrent,
      selectedTileColor: context.palette.accentWash,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
      leading: _IndexBox(index: episode.index, isCurrent: isCurrent),
      title: Text(episode.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: episode.duration > Duration.zero
          ? Text(formatDuration(episode.duration))
          : null,
      trailing: isCurrent
          ? const Icon(Icons.play_arrow, size: 18)
          : const Icon(Icons.chevron_right, size: 18),
      onTap: onTap,
    );
  }
}

class _IndexBox extends StatelessWidget {
  final int index;
  final bool isCurrent;
  const _IndexBox({required this.index, required this.isCurrent});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isCurrent ? p.accentWash : context.surface.selectedFill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$index',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: isCurrent ? p.accentOnSurface : p.textSecondary,
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final Widget child;
  const _Body({required this.child});

  @override
  Widget build(BuildContext context) {
    return Flexible(child: child);
  }
}
