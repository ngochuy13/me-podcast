import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'pages/home_page.dart';
import 'pages/player_page.dart';
import 'services/player/audio_player_controller.dart';
import 'services/podcast/source_registry.dart';
import 'services/prefs.dart';
import 'theme/app_theme.dart';

import 'widgets/app_logo.dart';
import 'widgets/mini_player.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MePodcastApp());
}

/// Cho phép kéo cuộn bằng chuột & trackpad trên desktop.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

class MePodcastApp extends StatefulWidget {
  const MePodcastApp({super.key});

  @override
  State<MePodcastApp> createState() => _MePodcastAppState();
}

class _MePodcastAppState extends State<MePodcastApp> {
  Prefs? _prefs;
  AudioPlayerController? _player;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final prefs = await Prefs.load();
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      _player = AudioPlayerController.instance(prefs);
    });
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    final player = _player;
    final home = (prefs == null || player == null)
        ? const _PrefSplash()
        : RootShell(
            prefs: prefs,
            player: player,
          );
    return MaterialApp(
      title: 'Mê Podcast',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      scrollBehavior: const AppScrollBehavior(),
      home: home,
    );
  }
}

/// Màn chờ nhẹ trong vài chục ms khi đang đọc prefs.
class _PrefSplash extends StatelessWidget {
  const _PrefSplash();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 72),
            const SizedBox(height: 20),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Khung ứng dụng: home + mini-player nổi dưới cùng.
class RootShell extends StatefulWidget {
  final Prefs prefs;
  final AudioPlayerController player;
  const RootShell({
    super.key,
    required this.prefs,
    required this.player,
  });

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  late final backend = SourceRegistry.byId(
    widget.prefs.sourceId,
  ).build();

  @override
  void dispose() {
    backend.clearCache();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Dùng slot `bottomNavigationBar` để Scaffold tự đẩy body lên đúng chiều
    // cao mini-player khi nó xuất hiện — không đè lên hàng cuối danh sách.
    // Khi chưa có tập nào, widget tự co thành không có gì.
    return Scaffold(
      body: HomePage(backend: backend, player: widget.player),
      bottomNavigationBar: MiniPlayer(
        controller: widget.player,
        onOpenPlayer: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PlayerPage(player: widget.player),
          ),
        ),
      ),
    );
  }
}
