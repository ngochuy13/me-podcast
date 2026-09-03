import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/episode.dart';
import '../models/podcast.dart';
import '../services/library/library_store.dart';
import '../services/player/audio_player_controller.dart';
import '../services/podcast_backend.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../utils/image_cache.dart';
import '../utils/responsive.dart';
import '../widgets/download_action.dart';
import '../widgets/player_episode_sheet.dart';
import '../widgets/pill_choice.dart';
import '../widgets/section_header.dart';
import '../widgets/status_views.dart';

/// Màn hình player toàn màn hình: bìa lớn, thanh seek, play/pause, chuyển tập,
/// chỉnh tốc độ, mô tả tập và danh sách hàng đợi. Mở từ mini-player hoặc sau
/// khi bấm phát một tập.
///
/// Bàn phím (desktop/web): Space phát/dừng, ←/→ lùi 15s / tiến 30s, N tập sau.
class PlayerPage extends StatefulWidget {
  final AudioPlayerController player;
  final LibraryStore? library;

  /// Nguồn dữ liệu để sheet danh sách tập nạp toàn bộ tập của kênh đang phát.
  /// Có thể bỏ `null` (gọi từ nơi không có backend) — sheet chỉ hiện hàng đợi.
  final PodcastBackend? backend;
  const PlayerPage({
    super.key,
    required this.player,
    this.library,
    this.backend,
  });

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  AudioPlayerController get p => widget.player;

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): () => p.playPause(),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => p.back15(),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            p.skipForward(),
        const SingleActivator(LogicalKeyboardKey.keyN): () => p.skipNext(),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              p.podcast?.name ?? 'Đang phát',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              ListenableBuilder(
                listenable: p,
                builder: (context, _) {
                  final pod = p.podcast;
                  final ep = p.episode;
                  if (pod == null || ep == null) return const SizedBox.shrink();
                  return DownloadAction(
                    podcast: pod,
                    episode: ep,
                    compact: true,
                  );
                },
              ),
              if (widget.library != null)
                _FavoriteAction(player: p, library: widget.library!),
              IconButton(
                tooltip: 'Danh sách tập',
                icon: const Icon(Icons.format_list_bulleted_rounded),
                onPressed: _openEpisodeList,
              ),
              IconButton(
                tooltip: 'Tuỳ chọn phát',
                icon: const Icon(Icons.tune_rounded),
                onPressed: _openSettings,
              ),
            ],
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, c) {
                // Màn rộng (tablet, cửa sổ desktop) đủ chỗ xếp bìa cạnh phần
                // điều khiển. Ép một cột 560px ở đó là bìa phình to giữa màn
                // còn hai bên trống hơ.
                final side = c.maxWidth >= Breakpoints.medium;
                return ContentWidth(
                  maxWidth: side ? 980 : 560,
                  child: ListenableBuilder(
                    listenable: p,
                    builder: (context, _) => _body(side),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(bool sideBySide) {
    final episode = p.episode;
    if (episode == null) {
      return const EmptyView(
        icon: Icons.headphones_outlined,
        message: 'Chưa có tập đang phát',
        hint: 'Chọn một tập từ trang kênh để bắt đầu nghe.',
      );
    }
    if (sideBySide) {
      return Padding(
        padding: const EdgeInsets.all(AppSpace.section),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 320,
              child: _BigArtwork(url: p.podcast?.artwork.url),
            ),
            const SizedBox(width: AppSpace.section),
            Expanded(child: _column(episode, showArtwork: false)),
          ],
        ),
      );
    }
    return _column(episode, showArtwork: true);
  }

  /// Cột nội dung (tiêu đề → seek → nút → mô tả → hàng đợi). Dùng chung cho
  /// cả bố cục một cột lẫn cột phải của bố cục hai cột.
  Widget _column(Episode episode, {required bool showArtwork}) {
    final theme = Theme.of(context);
    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: showArtwork ? AppSpace.section : 0,
        vertical: showArtwork ? AppSpace.loose : 0,
      ),
      children: [
        if (showArtwork) ...[
          _BigArtwork(url: p.podcast?.artwork.url),
          const SizedBox(height: AppSpace.section),
        ],
        Text(
          episode.name,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if ((p.podcast?.author ?? '').isNotEmpty) ...[
          const SizedBox(height: AppSpace.tight),
          Text(
            p.podcast!.author,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.palette.textSecondary,
            ),
          ),
        ],
        if (p.errorMessage != null) ...[
          const SizedBox(height: AppSpace.loose),
          _PlaybackErrorBanner(message: p.errorMessage!, onRetry: p.retry),
        ],
        const SizedBox(height: AppSpace.section),
        _SeekSlider(controller: p),
        const SizedBox(height: AppSpace.normal + 4),
        _Controls(controller: p),
        const SizedBox(height: AppSpace.loose),
        _StatusRow(controller: p, onOpenSettings: _openSettings),
        const SizedBox(height: AppSpace.section),
        if (episode.description.isNotEmpty) ...[
          const SectionHeader(title: 'Mô tả tập'),
          Text(
            episode.description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.palette.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpace.loose),
        ],
        _QueueList(controller: p),
        const SizedBox(height: AppSpace.section),
      ],
    );
  }

  /// Bảng tuỳ chọn phát — tốc độ + hẹn giờ tắt. Nhóm vào một sheet để cụm nút
  /// chính bên dưới bìa không bị loãng.
  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _PlaybackSheet(controller: p),
    );
  }

  /// Mở danh sách tập ngay trong màn phát — nhảy bất kỳ tập nào của kênh mà
  /// không phải thoát ra trang kênh (bổ sung cho hàng đợi "Sắp phát").
  void _openEpisodeList() {
    showPlayerEpisodeSheet(context, player: p, backend: widget.backend);
  }
}

/// Băng báo lỗi phát — nói rõ lỗi và cho thử lại tại chỗ.
class _PlaybackErrorBanner extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;
  const _PlaybackErrorBanner({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpace.normal + 4),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(AppCard.radius),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: scheme.onErrorContainer),
          const SizedBox(width: AppSpace.normal + 4),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onErrorContainer),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Thử lại')),
        ],
      ),
    );
  }
}

/// Dòng trạng thái dưới cụm nút: tốc độ đang dùng + hẹn giờ còn lại.
class _StatusRow extends StatelessWidget {
  final AudioPlayerController controller;
  final VoidCallback onOpenSettings;
  const _StatusRow({required this.controller, required this.onOpenSettings});

  @override
  Widget build(BuildContext context) {
    final sleep = controller.sleepRemaining;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpace.normal,
      runSpacing: AppSpace.normal,
      children: [
        PillChoice(
          label: '${_speedLabel(controller.speed)} tốc độ',
          selected: false,
          icon: Icons.speed_rounded,
          showChevron: true,
          onTap: onOpenSettings,
        ),
        if (sleep != null)
          PillChoice(
            label: 'Tắt sau ${_mmss(sleep)}',
            selected: true,
            icon: Icons.bedtime_rounded,
            onTap: controller.cancelSleepTimer,
          )
        else if (controller.sleepAtEndOfEpisode)
          PillChoice(
            label: 'Tắt khi hết tập',
            selected: true,
            icon: Icons.bedtime_rounded,
            onTap: controller.cancelSleepTimer,
          )
        else
          PillChoice(
            label: 'Hẹn giờ tắt',
            selected: false,
            icon: Icons.bedtime_outlined,
            showChevron: true,
            onTap: onOpenSettings,
          ),
      ],
    );
  }
}

String _speedLabel(double s) =>
    s == s.roundToDouble() ? '${s.toInt()}x' : '${s}x';

String _mmss(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// Sheet tuỳ chọn phát: tốc độ (0.5x → 2x) và hẹn giờ tắt.
class _PlaybackSheet extends StatelessWidget {
  final AudioPlayerController controller;
  const _PlaybackSheet({required this.controller});

  static const _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
  static const _sleeps = [5, 10, 15, 30, 45, 60];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.loose,
              0,
              AppSpace.loose,
              AppSpace.section,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const SectionHeader(title: 'Tốc độ phát'),
                Wrap(
                  spacing: AppSpace.normal,
                  runSpacing: AppSpace.normal,
                  children: [
                    for (final s in _speeds)
                      PillChoice(
                        label: _speedLabel(s),
                        selected: (controller.speed - s).abs() < 0.01,
                        onTap: () => controller.setSpeed(s),
                      ),
                  ],
                ),
                const SectionHeader(title: 'Hẹn giờ tắt'),
                Wrap(
                  spacing: AppSpace.normal,
                  runSpacing: AppSpace.normal,
                  children: [
                    PillChoice(
                      label: 'Tắt',
                      selected:
                          controller.sleepRemaining == null &&
                          !controller.sleepAtEndOfEpisode,
                      onTap: controller.cancelSleepTimer,
                    ),
                    for (final m in _sleeps)
                      PillChoice(
                        label: '$m phút',
                        selected: _isActiveMinutes(controller, m),
                        onTap: () =>
                            controller.startSleepTimer(Duration(minutes: m)),
                      ),
                    PillChoice(
                      label: 'Hết tập này',
                      selected: controller.sleepAtEndOfEpisode,
                      icon: Icons.done_all_rounded,
                      onTap: controller.sleepAfterCurrentEpisode,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Hẹn giờ đếm ngược liên tục nên không so bằng nhau tuyệt đối: coi là đang
  /// chọn mốc [minutes] khi thời gian còn lại nằm trong khoảng của mốc đó.
  bool _isActiveMinutes(AudioPlayerController c, int minutes) {
    final left = c.sleepRemaining;
    if (left == null) return false;
    return left.inSeconds <= minutes * 60 &&
        left.inSeconds > (minutes - 1) * 60;
  }
}

/// Nút lưu / bỏ lưu tập đang phát (chỉ khi có thư viện).
class _FavoriteAction extends StatelessWidget {
  final AudioPlayerController player;
  final LibraryStore library;
  const _FavoriteAction({required this.player, required this.library});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([player, library]),
      builder: (context, _) {
        final episode = player.episode;
        if (episode == null) return const SizedBox.shrink();
        final saved = library.isEpisodeSaved(episode.id);
        return IconButton(
          tooltip: saved ? 'Bỏ lưu tập này' : 'Lưu tập này',
          icon: Icon(saved ? Icons.bookmark : Icons.bookmark_outline),
          onPressed: () {
            final pod = player.podcast;
            if (pod == null) return;
            library.toggleEpisodeSaved(podcast: pod, episode: episode);
          },
        );
      },
    );
  }
}

/// Danh sách hàng đợi phát — bấm để nhảy tới tập đó.
class _QueueList extends StatelessWidget {
  final AudioPlayerController controller;
  const _QueueList({required this.controller});

  @override
  Widget build(BuildContext context) {
    final queue = controller.queue;
    if (queue.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: 'Sắp phát', trailingText: '${queue.length} tập'),
        for (final e in queue)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Icon(Icons.music_note, color: scheme.primary),
            title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: e.duration > Duration.zero
                ? Text(formatDuration(e.duration))
                : null,
            onTap: () => controller.playEpisode(
              podcast: controller.podcast ?? Podcast.unknown,
              episode: e,
              // Nhảy tới tập này: các tập còn lại trong queue PHÍA SAU nó mới
              // là "sắp phát" tiếp (khớp bất biến: queue không chứa tập đang phát).
              queue: queue.skip(queue.indexOf(e) + 1).toList(),
            ),
          ),
      ],
    );
  }
}

/// Bìa lớn.
class _BigArtwork extends StatelessWidget {
  final String? url;
  const _BigArtwork({required this.url});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget fallback() => Container(
      color: scheme.surfaceContainerHighest,
      child: Icon(Icons.podcasts, size: 90, color: scheme.onSurfaceVariant),
    );
    return Center(
      child: ConstrainedBox(
        // Màn hình thấp (điện thoại nằm ngang) thì bìa vuông theo bề ngang sẽ
        // đẩy hết nút xuống dưới màn — chặn theo chiều cao khả dụng.
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.42,
        ),
        child: AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: url == null || url!.isEmpty
                ? fallback()
                : CachedNetworkImage(
                    imageUrl: url!,
                    fit: BoxFit.cover,
                    memCacheWidth: decodeWidth(context, 480),
                    errorWidget: (_, _, _) => fallback(),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Thanh seek + thời gian.
///
/// Trong lúc kéo, thumb chạy theo **ngón tay** chứ không theo stream vị trí:
/// bản trước seek ngay mỗi onChanged nên player bắn vị trí mới về giữa chừng,
/// làm thumb giật ngược lại chỗ cũ. Chỉ seek một lần khi thả tay.
class _SeekSlider extends StatefulWidget {
  final AudioPlayerController controller;
  const _SeekSlider({required this.controller});

  @override
  State<_SeekSlider> createState() => _SeekSliderState();
}

class _SeekSliderState extends State<_SeekSlider> {
  /// Vị trí đang kéo (ms). `null` = không kéo, bám theo player.
  double? _dragMs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = widget.controller;
    final duration = controller.duration;
    final maxMs = duration.inMilliseconds.toDouble();
    final known = maxMs > 0;

    final positionMs =
        _dragMs ??
        controller.position.inMilliseconds
            .clamp(0, duration.inMilliseconds)
            .toDouble();
    final shown = Duration(milliseconds: positionMs.round());
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      color: context.palette.textSecondary,
    );

    return Column(
      children: [
        Slider(
          value: known ? positionMs.clamp(0, maxMs) : 0,
          max: known ? maxMs : 1,
          // Nhãn thời điểm hiện ngay trên thumb khi kéo — biết mình đang nhảy
          // tới đâu trước khi thả.
          label: formatDuration(shown),
          // Không có dòng này thì trình đọc màn hình đọc ra "543210" (mili
          // giây) — vô nghĩa với người đang tua bằng tai.
          semanticFormatterCallback: (v) =>
              formatDuration(Duration(milliseconds: v.round())),
          divisions: known ? 1000 : null,
          onChanged: known ? (v) => setState(() => _dragMs = v) : null,
          onChangeEnd: known
              ? (v) {
                  controller.seek(Duration(milliseconds: v.round()));
                  setState(() => _dragMs = null);
                }
              : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.normal),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(formatDuration(shown), style: labelStyle),
              Text(
                known ? '-${formatDuration(duration - shown)}' : '--:--',
                style: labelStyle,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Cụm nút điều khiển chính.
class _Controls extends StatelessWidget {
  final AudioPlayerController controller;
  const _Controls({required this.controller});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isPlaying = controller.isPlaying;
    final isLoading = controller.state == PlaybackState.loading;
    final hasError = controller.state == PlaybackState.error;
    final canSkip = controller.queue.isNotEmpty;

    // Thứ tự phải khớp hướng thời gian: lùi ở trái, phát ở giữa, tiến ở phải.
    // Bản trước xếp "tiến 30s" **bên trái** nút phát — ngón cái quen bấm bên
    // phải để tua tới thì lại bấm trúng nút tập sau.
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Lùi 15 giây',
          onPressed: isLoading ? null : controller.back15,
          iconSize: 36,
          // Icon phải khớp con số thật của back15() — replay_10 nói dối 10 giây.
          icon: const Icon(Icons.replay_rounded),
        ),
        const SizedBox(width: AppSpace.normal),
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: hasError ? scheme.error : scheme.primary,
          ),
          child: IconButton(
            tooltip: hasError
                ? 'Thử phát lại'
                : isPlaying
                ? 'Tạm dừng'
                : 'Phát',
            // Lỗi thì nút chính trở thành "thử lại" — playPause() từ chối chạy
            // ở trạng thái lỗi, để nguyên sẽ thành nút chết.
            onPressed: isLoading
                ? null
                : hasError
                ? controller.retry
                : controller.playPause,
            iconSize: 44,
            color: hasError ? scheme.onError : scheme.onPrimary,
            icon: isLoading
                ? SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: scheme.onPrimary,
                    ),
                  )
                : Icon(
                    hasError
                        ? Icons.refresh_rounded
                        : isPlaying
                        ? Icons.pause
                        : Icons.play_arrow,
                  ),
          ),
        ),
        const SizedBox(width: AppSpace.normal),
        IconButton(
          tooltip: 'Tiến 30 giây',
          onPressed: isLoading ? null : controller.skipForward,
          iconSize: 36,
          icon: const Icon(Icons.forward_30),
        ),
        const SizedBox(width: AppSpace.normal),
        IconButton(
          tooltip: canSkip ? 'Tập sau' : 'Không còn tập nào trong hàng đợi',
          onPressed: canSkip ? controller.skipNext : null,
          iconSize: 36,
          icon: const Icon(Icons.skip_next),
        ),
      ],
    );
  }
}
