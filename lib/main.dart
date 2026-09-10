import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'pages/home_page.dart';
import 'pages/listening_page.dart';
import 'pages/player_page.dart';
import 'pages/settings_page.dart';
import 'pages/source_page.dart';
import 'services/aggregate/backend_pool.dart';
import 'services/download/download_service.dart';
import 'services/library/library_store.dart';
import 'services/player/audio_player_controller.dart';
import 'services/player/podcast_audio_handler.dart';
import 'services/podcast/podcast_source.dart';
import 'services/podcast_backend.dart';
import 'services/podcast/source_registry.dart';
import 'services/prefs.dart';
import 'services/sync/sync_service.dart';
import 'theme/app_theme.dart';
import 'utils/responsive.dart';

import 'widgets/app_logo.dart';
import 'widgets/mini_player.dart';
import 'widgets/offline_banner.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Dựng foreground service *trước* runApp: Android bắt phải khai báo phiên
  // phát ngay từ đầu, dựng muộn thì tập đầu tiên vẫn tắt tiếng khi khoá máy.
  // Trên desktop/web hàm này trả về handler trần, không tốn gì.
  final handler = await PodcastAudioHandler.create();
  runApp(MePodcastApp(handler: handler));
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
  /// Cầu nối ra thông báo / màn hình khoá, dựng một lần ở [main].
  final PodcastAudioHandler? handler;

  const MePodcastApp({super.key, this.handler});

  @override
  State<MePodcastApp> createState() => _MePodcastAppState();
}

class _MePodcastAppState extends State<MePodcastApp>
    with WidgetsBindingObserver {
  Prefs? _prefs;
  AudioPlayerController? _player;
  LibraryStore? _library;
  DownloadService? _downloads;
  int _epoch = 0; // đổi để dựng lại toàn bộ khi chuyển nguồn

  /// Chế độ giao diện hiện tại — tab "Tài khoản" nghe để hiện đúng ô đang chọn.
  late final ValueNotifier<ThemeMode?> _themeMode = ValueNotifier(null);

  /// Sống ngoài RootShell (vốn bị dựng lại khi đổi nguồn) nên snackbar báo nguồn
  /// mới không biến mất ngay sau khi remount toàn app.
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  /// App quay lại foreground -> kéo về xem máy khác đã nghe tới đâu.
  ///
  /// Đây là nửa còn thiếu của đồng bộ: nửa "đẩy" đã có hẹn giờ sau mỗi lần ghi
  /// thư viện, nhưng lúc đó máy này đang là máy đang nghe. Cái người dùng thực
  /// sự thấy là mở app lên và tập đã ở đúng phút vừa nghe dở trên máy kia.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _pullSync();
  }

  void _pullSync() {
    if (!SyncService.instance.enabled) return;
    SyncService.instance
        .syncNow()
        .then((r) {
          // Kéo về được gì thì kho phải nạp lại — BackupService ghi thẳng vào
          // Prefs nên state trong bộ nhớ đang là ảnh cũ.
          if (!r.pulled.isEmpty) _library?.reloadFromPrefs();
        })
        .catchError((_) {});
  }

  Future<void> _bootstrap() async {
    final prefs = await Prefs.load();
    if (!mounted) return;
    // Đổ chế độ giao diện lưu máy vào bộ đếm chung — MaterialApp và tab Tài
    // khoản cùng đọc một chỗ, tránh lệch giữa chỗ đang chọn với màu nền.
    _themeMode.value = prefs.themeMode;
    final library = LibraryStore.instance(prefs);
    final downloads = DownloadService.instance(prefs);
    await downloads.load();
    if (!mounted) return;
    SyncService.instance.configure(prefs: prefs);
    // Một lượt lúc mở app: đây là lúc dễ lệch nhất (máy khác nghe trong khi máy
    // này đang tắt). Chạy nền, hỏng thì thôi — nút "Đồng bộ ngay" trong tab
    // "Tài khoản" sẽ báo lỗi tử tế.
    setState(() {
      _prefs = prefs;
      _library = library;
      _downloads = downloads;
      _player = AudioPlayerController.instance(
        prefs,
        library: library,
        downloads: downloads,
        handler: widget.handler,
      );
    });
    _pullSync();
  }

  /// Đổi chế độ giao diện từ tab Tài khoản — ghi pref + cập nhật bộ đếm, làm
  /// [MaterialApp] (theo notifier) và tab Tài khoản (nghe notifier) đổi đồng bộ.
  void _setThemeMode(ThemeMode? mode) {
    _prefs?.setThemeMode(mode);
    _themeMode.value = mode;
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
    WidgetsBinding.instance.removeObserver(this);
    _player?.dispose();
    _library?.dispose();
    _downloads?.dispose();
    _themeMode.dispose();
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
            themeMode: _themeMode,
            onThemeMode: _setThemeMode,
          );
    return ValueListenableBuilder<ThemeMode?>(
      valueListenable: _themeMode,
      builder: (context, mode, _) => MaterialApp(
        title: 'Mê Podcast',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messengerKey,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        // Chế độ tối: mặc định theo hệ thống; người dùng có thể ghim ở tab
        // "Tài khoản". `null` = không ghim -> tự bám brightness hệ thống.
        themeMode: mode ?? ThemeMode.system,
        scrollBehavior: const AppScrollBehavior(),
        home: home,
      ),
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

  /// Bộ đếm chế độ giao diện — tab Tài khoản đọc để hiện đúng ô đang chọn.
  final ValueNotifier<ThemeMode?> themeMode;

  /// Đổi chế độ giao diện (ghi pref + cập nhật bộ đếm).
  final ValueChanged<ThemeMode?> onThemeMode;

  const RootShell({
    super.key,
    required this.prefs,
    required this.player,
    required this.library,
    required this.downloads,
    required this.onSwitchSource,
    required this.themeMode,
    required this.onThemeMode,
  });

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  late final PodcastSource _source = SourceRegistry.byId(widget.prefs.sourceId);
  late final PodcastBackend backend = _source.build();

  /// Kho backend theo nguồn — trang chủ và tìm kiếm gom kênh từ **mọi** nguồn
  /// đang bật, không chỉ nguồn đang chọn.
  late final BackendPool pool = BackendPool(
    primarySource: _source,
    primary: backend,
  );

  int _index = 0;
  final Set<int> _built = {0}; // chỉ dựng tab đã mở -> đỡ gọi API tab chưa xem

  /// Tab "Đang nghe" mở lại thì revalidate ngầm để thấy tập vừa phát/đọc mới.
  final ValueNotifier<int> _listeningRefresh = ValueNotifier(0);

  /// Vị trí tab "Đang nghe" — chỗ treo chấm đỏ báo có tập mới.
  static const int _listeningTab = 1;

  static const _destinations = [
    (icon: Icons.home_outlined, active: Icons.home, label: 'Mới'),
    (
      icon: Icons.headphones_outlined,
      active: Icons.headphones,
      label: 'Đang nghe',
    ),
    (icon: Icons.storage_outlined, active: Icons.storage, label: 'Nguồn'),
    (icon: Icons.settings_outlined, active: Icons.settings, label: 'Cài đặt'),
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
      pool: pool,
      player: widget.player,
      library: widget.library,
      prefs: widget.prefs,
    ),
    1 => ListeningPage(
      backend: backend,
      pool: pool,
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
      backend: backend,
      onSwitch: widget.onSwitchSource,
    ),
    _ => SettingsPage(
      library: widget.library,
      player: widget.player,
      downloads: widget.downloads,
      prefs: widget.prefs,
      themeMode: widget.themeMode,
      onThemeMode: widget.onThemeMode,
      // Chưa có gì trong thư viện thì nút thoát ngõ cụt phải đưa về tab Mới.
      onExplore: () => _select(0),
    ),
  };

  @override
  void initState() {
    super.initState();
    // Thư viện bị ghi từ nhiều phía (lưu kênh, trộn sao lưu, lượt soát tập mới)
    // — nghe thẳng kho thay vì đoán lúc nào cần vẽ lại chấm đỏ.
    widget.library.addListener(_onLibraryChanged);
  }

  void _onLibraryChanged() {
    if (mounted) setState(() {});
  }

  /// Bọc icon tab "Đang nghe" bằng chấm đỏ đếm số kênh vừa ra tập mới. Các tab
  /// khác trả về icon trần.
  Widget _icon(int i, IconData icon) {
    final count = i == _listeningTab ? widget.library.freshCount : 0;
    if (count <= 0) return Icon(icon);
    return Badge.count(count: count, child: Icon(icon));
  }

  @override
  void dispose() {
    widget.library.removeListener(_onLibraryChanged);
    _listeningRefresh.dispose();
    backend.clearCache();
    pool.clearCache();
    super.dispose();
  }

  void _openPlayer() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerPage(
          player: widget.player,
          library: widget.library,
          backend: backend,
        ),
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

    // Băng mất mạng nằm trên cùng nội dung, dưới mọi vành — cả bản cổ điển lẫn
    // bản rộng. Ẩn khi có mạng trở lại.
    final offlineBanner = const OfflineBanner();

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
                for (var i = 0; i < _destinations.length; i++)
                  NavigationRailDestination(
                    icon: _icon(i, _destinations[i].icon),
                    selectedIcon: _icon(i, _destinations[i].active),
                    label: Text(_destinations[i].label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                children: [
                  offlineBanner,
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
          offlineBanner,
          Expanded(child: content),
          miniPlayer,
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: [
          for (var i = 0; i < _destinations.length; i++)
            NavigationDestination(
              icon: _icon(i, _destinations[i].icon),
              selectedIcon: _icon(i, _destinations[i].active),
              label: _destinations[i].label,
            ),
        ],
      ),
    );
  }
}
