import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/player/audio_player_controller.dart';
import '../utils/format.dart';

/// Màn hình player toàn màn hình: bìa lớn, thanh seek, play/pause, chuyển tập,
/// chỉnh tốc độ. Mở từ mini-player hoặc sau khi bấm phát một tập.
class PlayerPage extends StatefulWidget {
  final AudioPlayerController player;
  const PlayerPage({super.key, required this.player});

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  AudioPlayerController get p => widget.player;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(p.podcast?.name ?? 'Đang phát')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: p,
          builder: (context, _) {
            final episode = p.episode;
            if (episode == null) {
              return const Center(child: Text('Chưa có tập đang phát'));
            }
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BigArtwork(url: p.podcast?.artwork.url),
                  const SizedBox(height: 24),
                  Text(
                    episode.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p.podcast?.author ?? '',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const Spacer(),
                  _SeekSlider(controller: p),
                  const Spacer(),
                  _Controls(controller: p),
                  const SizedBox(height: 8),
                  _SpeedControl(controller: p),
                ],
              ),
            );
          },
        ),
      ),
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
    return Center(
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: url == null
              ? Container(
                  color: scheme.surfaceContainerHighest,
                  child: Icon(
                    Icons.podcasts,
                    size: 90,
                    color: scheme.onSurfaceVariant,
                  ),
                )
              : CachedNetworkImage(
                  imageUrl: url!,
                  fit: BoxFit.cover,
                  errorWidget: (_, _, _) => Container(
                    color: scheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.podcasts,
                      size: 90,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Thanh seek + thời gian.
class _SeekSlider extends StatelessWidget {
  final AudioPlayerController controller;
  const _SeekSlider({required this.controller});

  @override
  Widget build(BuildContext context) {
    final themed = Theme.of(context);
    final duration = controller.duration;
    final position = controller.position;
    final max =
        duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 0.0;
    final value = position.inMilliseconds
        .clamp(0, duration.inMilliseconds)
        .toDouble();

    return Column(
      children: [
        Slider(
          value: max == 0 ? 0 : value,
          max: max == 0 ? 1 : max,
          onChanged: max == 0
              ? null
              : (v) => controller.seek(Duration(milliseconds: v.round())),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatDuration(position),
                style: themed.textTheme.labelMedium?.copyWith(
                  color: themed.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                formatDuration(duration),
                style: themed.textTheme.labelMedium?.copyWith(
                  color: themed.colorScheme.onSurfaceVariant,
                ),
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
    final canSkip = controller.queue.isNotEmpty;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Lùi 15 giây',
          onPressed: isLoading ? null : () => controller.back15(),
          iconSize: 36,
          icon: const Icon(Icons.replay_10),
        ),
        const SizedBox(width: 8),
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.primary,
          ),
          child: IconButton(
            tooltip: isPlaying ? 'Tạm dừng' : 'Phát',
            onPressed: isLoading ? null : () => controller.playPause(),
            iconSize: 44,
            color: scheme.onPrimary,
            icon: isLoading
                ? const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    isPlaying
                        ? Icons.pause
                        : Icons.play_arrow,
                  ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Tập sau',
          onPressed: canSkip ? () => controller.skipNext() : null,
          iconSize: 36,
          icon: const Icon(Icons.skip_next),
        ),
      ],
    );
  }
}

/// Điều khiển tốc độ phát (0.5x → 2x).
class _SpeedControl extends StatelessWidget {
  final AudioPlayerController controller;
  const _SpeedControl({required this.controller});

  static const _speeds = [1.0, 1.25, 1.5, 1.75, 2.0];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: [
        for (final s in _speeds)
          ChoiceChip(
            label: Text(_label(s)),
            selected: (controller.speed - s).abs() < 0.01,
            onSelected: (_) => controller.setSpeed(s),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }

  String _label(double s) {
    if (s == s.roundToDouble()) return '${s.toInt()}x';
    return '${s}x';
  }
}
