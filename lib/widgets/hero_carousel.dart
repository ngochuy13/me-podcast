import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/podcast.dart';
import '../utils/image_cache.dart';

/// Banner "Nổi bật" quay vòng ở đầu trang chủ — cùng nhịp với hero của
/// `me-truyen-chu`: PageView viewportFraction 0.92, tự lật 5s, tạm dừng khi
/// người dùng chạm, hàng chấm trạng thái tách state riêng.
class HeroCarousel extends StatefulWidget {
  final List<Podcast> podcasts;
  final ValueChanged<Podcast> onTap;

  const HeroCarousel({super.key, required this.podcasts, required this.onTap});

  @override
  State<HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<HeroCarousel> {
  final _controller = PageController(viewportFraction: 0.92);

  /// Để PageView điều khiển dot active ở widget con [_HeroDots] mà không phải
  /// setState cả subtree PageView (đang dựng các _HeroCard nặng) mỗi lần vuốt —
  /// chỉ hàng dot được rebuild.
  final _dotsKey = GlobalKey<_HeroDotsState>();

  Timer? _autoTimer;

  /// Tạm dừng khi người dùng rê/vuốt để không tranh với tay họ — nối lại chu kỳ
  /// ở lần dừng trang kế tiếp qua onPageChanged.
  bool _paused = false;

  /// Chỉ tự lật khi có trên 1 trang; một bìa thì quay làm gì.
  bool get _canAuto => widget.podcasts.length > 1;

  void _restartTimer() {
    _autoTimer?.cancel();
    if (!_canAuto) return;
    _autoTimer = Timer(const Duration(seconds: 5), _autoAdvance);
  }

  Future<void> _autoAdvance() async {
    if (!mounted || _paused || !_canAuto) return;
    final next = (_controller.page?.round() ?? 0) + 1;
    await _controller.animateToPage(
      next % widget.podcasts.length,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleInteraction(ScrollStartNotification n) {
    if (n.dragDetails == null) return; // chỉ khi do người dùng kéo/rê
    _paused = true;
    _autoTimer?.cancel();
  }

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.podcasts.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        const SizedBox(height: 8),
        SizedBox(
          height: 176,
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n is ScrollStartNotification) _handleInteraction(n);
              return false;
            },
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.podcasts.length,
              onPageChanged: (i) {
                _paused = false;
                _restartTimer();
                _dotsKey.currentState?._setIndex(i);
              },
              itemBuilder: (context, i) {
                final p = widget.podcasts[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: _HeroCard(podcast: p, onTap: () => widget.onTap(p)),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        _HeroDots(key: _dotsKey, count: widget.podcasts.length),
      ],
    );
  }
}

/// Hàng chấm trạng thái — giữ riêng state active để vuốt carousel chỉ rebuild
/// hàng chấm, không kéo theo PageView đang dựng card nặng.
class _HeroDots extends StatefulWidget {
  final int count;
  const _HeroDots({super.key, required this.count});

  @override
  State<_HeroDots> createState() => _HeroDotsState();
}

class _HeroDotsState extends State<_HeroDots> {
  int _index = 0;

  void _setIndex(int i) {
    if (i != _index) setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      // Hàng chấm chỉ là trang trí — không để TalkBack đọc từng chấm.
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < widget.count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _index ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == _index ? scheme.primary : scheme.outlineVariant,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final Podcast podcast;
  final VoidCallback onTap;

  const _HeroCard({required this.podcast, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = podcast.artwork.url;
    return Semantics(
      // Gộp toàn thẻ thành một mục bấm được. Không để TalkBack đọc rời rạc
      // từng dòng chữ/gradient trên ảnh.
      button: true,
      label: 'Mở kênh ${podcast.name}',
      hint: 'Xem chi tiết và nghe',
      excludeSemantics: true,
      child: Material(
        color: scheme.surfaceContainerHigh,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (url != null && url.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.cover,
                  memCacheWidth: decodeWidth(context, 720),
                  errorWidget: (_, _, _) => const SizedBox.shrink(),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [Color(0xE6000000), Color(0x33000000)],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      // onPrimary thay vì hardcode trắng: primary có thể sáng
                      // trong dark theme -> chữ trắng tụt tương phản.
                      child: Text(
                        'Nổi bật',
                        style: TextStyle(
                          color: scheme.onPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      podcast.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "Tác giả · N tập" — bỏ vế trống để không ra dấu chấm lơ lửng.
  String get _subtitle {
    final parts = <String>[
      if (podcast.author.isNotEmpty) podcast.author,
      if (podcast.episodeCount > 0) '${podcast.episodeCount} tập',
    ];
    return parts.join(' · ');
  }
}
