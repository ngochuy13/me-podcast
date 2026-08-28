import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'pages/account_page.dart';
import 'pages/download_page.dart';
import 'pages/home_page.dart';
import 'pages/listening_page.dart';
import 'pages/player_page.dart';
import 'pages/source_page.dart';
import 'services/download/download_service.dart';
import 'services/library/library_store.dart';
import 'services/player/audio_player_controller.dart';
import 'services/podcast/podcast_source.dart';
import 'services/podcast_backend.dart';
import 'services/podcast/source_registry.dart';
import 'services/prefs.dart';
import 'theme/app_theme.dart';
import 'utils/responsive.dart';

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
  LibraryStore? _library;
  DownloadService? _downloads;
  int _epoch = 0; // đổi để dựng lại toàn bộ khi chuyển nguồn

  /// Sống ngoài RootShell (vốn bị dựng lại khi đổi nguồn) nên snackbar báo nguồn
  /// mới không biến mất ngay sau khi remount toàn app.
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final prefs = await Prefs.load();
    if (!mounted) return;
    final library = LibraryStore.instance(prefs);
    final downloads = DownloadService.instance(prefs);
    await downloads.load();
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      _library = library;
      _downloads = downloads;
      _player = AudioPlayerController.instance(
        prefs,
        library: library,
        downloads: downloads,
      );
    });
  }

  void _switchSource(PodcastSource source) {
    final prefs = _prefs;
    if (prefs == null) return;
    prefs.setSource(source.id);
    // Đổi nguồn -> dựng lại toàn app (home feed theo nguồn mới) + bỏ cache bìa
    // để không hiện ảnh nguồn cũ một frame.
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    if (mounted) {
      setState(() => _epoch++);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text('Đã chuyển sang nguồn "${source.label}".')),
        );
      });
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    _library?.dispose();
    _downloads?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    final player = _player;
    final library = _library;
    final downloads = _downloads;
    final home =
        (prefs == null ||
            player == null ||
            library == null ||
            downloads == null)
        ? const _PrefSplash()
        : RootShell(
            // Đổi key để dựng lại toàn bộ shell (giống bản chữ khi đổi nguồn).
            key: ValueKey(_epoch),
            prefs: prefs,
            player: player,
            library: library,
            downloads: downloads,
            onSwitchSource: _switchSource,
          );
    return MaterialApp(
      title: 'Mê Podcast',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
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

/// Khung điều hướng chính — mô phỏng đúng me-truyen-chu: Desktop dùng thanh
/// bên (NavigationRail), điện thoại dùng thanh dưới cùng (NavigationBar); tab
/// chỉ dựng lần đầu mở để không gọi API cho tab chưa xem; mini-player nổi trên
/// thanh điều hướng.
class RootShell extends StatefulWidget {
  final Prefs prefs;
  final AudioPlayerController player;
  final LibraryStore library;
  final DownloadService downloads;
  final ValueChanged<PodcastSource> onSwitchSource;
  const RootShell({
    super.key,
    required this.prefs,
    required this.player,
    required this.library,
    required this.downloads,
    required this.onSwitchSource,
  });

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  late final PodcastBackend backend = SourceRegistry.byId(
    widget.prefs.sourceId,
  ).build();

  int _index = 0;
  final Set<int> _built = {0}; // chỉ dựng tab đã mở -> đỡ gọi API tab chưa xem

  /// Tab "Đang nghe" mở lại thì revalidate ngầm để thấy tập vừa phát/đọc mới.
  final ValueNotifier<int> _listeningRefresh = ValueNotifier(0);

  static const _destinations = [
    (icon: Icons.home_outlined, active: Icons.home, label: 'Mới'),
    (
      icon: Icons.headphones_outlined,
      active: Icons.headphones,
      label: 'Đang nghe',
    ),
    (icon: Icons.storage_outlined, active: Icons.storage, label: 'Nguồn'),
    (icon: Icons.person_outline, active: Icons.person, label: 'Tài khoản'),
    (icon: Icons.download_outlined, active: Icons.download, label: 'Tải xuống'),
  ];

  void _select(int i) {
    // Mở lại tab "Đang nghe" -> revalidate ngầm. Tính TRƯỚC setState: không
    // chạy side effect trong updater (updater còn chạy lại dưới hot reload).
    final revalidate = i == 1 && _index != 1;
    setState(() {
      _built.add(i);
      _index = i;
    });
    if (revalidate) _listeningRefresh.value++;
  }

  Widget _pageAt(int i) => switch (i) {
    0 => HomePage(
      backend: backend,
      player: widget.player,
      library: widget.library,
      prefs: widget.prefs,
    ),
    1 => ListeningPage(
      backend: backend,
      player: widget.player,
      library: widget.library,
      refreshTrigger: _listeningRefresh,
      // Thư viện trống thì nút "Khám phá kênh" phải thật sự đưa về tab
      // Mới — shell giữ chỉ số tab nên phải truyền xuống.
      onExplore: () => _select(0),
    ),
    2 => SourcePage(
      prefs: widget.prefs,
      current: SourceRegistry.byId(widget.prefs.sourceId),
      onSwitch: widget.onSwitchSource,
    ),
    3 => AccountPage(
      library: widget.library,
      // Chưa có gì trong thư viện thì nút thoát ngõ cụt phải đưa về tab Mới.
      onExplore: () => _select(0),
    ),
    _ => DownloadPage(
      library: widget.library,
      player: widget.player,
      downloads: widget.downloads,
      prefs: widget.prefs,
      backend: backend,
    ),
  };

  @override
  void dispose() {
    _listeningRefresh.dispose();
    backend.clearCache();
    super.dispose();
  }

  void _openPlayer() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            PlayerPage(player: widget.player, library: widget.library),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Tab chưa mở lần nào là ô rỗng (không chạy initState/gọi API). IndexedStack
    // giữ nguyên tab đã dựng nên chuyển qua lại không mất trạng thái.
    final pages = IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < _destinations.length; i++)
          _built.contains(i) ? _pageAt(i) : const SizedBox.shrink(),
      ],
    );

    // Nút Back khi đang ở tab khác: quay về tab "Mới" thay vì thoát app.
    final content = PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) setState(() => _index = 0);
      },
      child: pages,
    );

    // Mini-player nằm ở đáy cột nội dung — phía trên thanh điều hướng ở mọi
    // form factor; khi chưa có tập nào nó tự co thành không có gì.
    final miniPlayer = MiniPlayer(
      controller: widget.player,
      onOpenPlayer: _openPlayer,
    );

    // Desktop / tablet ngang: điều hướng dạng thanh bên (NavigationRail).
    if (Breakpoints.isWide(context)) {
      final extended = MediaQuery.sizeOf(context).width >= Breakpoints.expanded;
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              extended: extended,
              minExtendedWidth: 208,
              selectedIndex: _index,
              onDestinationSelected: _select,
              labelType: extended
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              leading: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: extended ? 16 : 0,
                  vertical: 12,
                ),
                child: AppLogo(size: 40, showText: extended),
              ),
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.active),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                children: [
                  Expanded(child: content),
                  miniPlayer,
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Điện thoại: thanh điều hướng dưới cùng; mini-player nằm trên nó.
    return Scaffold(
      body: Column(
        children: [
          Expanded(child: content),
          miniPlayer,
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: [
          for (final d in _destinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.active),
              label: d.label,
            ),
        ],
      ),
    );
  }
}
