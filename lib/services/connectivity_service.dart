import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Theo dõi trạng thái mạng của máy và phơi ra [online] để UI vẽ banner "mất
/// mạng". Một instance toàn app, dựng lười lần đầu đọc.
///
/// `online == true` nghĩa là máy có mạng — **không** nghĩa là host của một
/// nguồn cụ thể còn sống (cái đó là [PodcastBackend.healthy]). Hai cờ bổ sung
/// nhau: banner mất mạng nói "máy này đang offline", cờ sức khoẻ nói "nguồn
/// đang lỗi".
class ConnectivityService {
  ConnectivityService._() {
    _init();
  }

  static final ConnectivityService instance = ConnectivityService._();

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _sub;

  /// `true` = có mạng (theo kết quả cuối cùng của hệ thống).
  final ValueNotifier<bool> online = ValueNotifier(true);

  Future<void> _init() async {
    _sub = _connectivity.onConnectivityChanged.listen(_apply);
    // Lần đầu đọc ngay trạng thái hiện có, không chờ sự kiện đổi trạng thái.
    try {
      _apply(await _connectivity.checkConnectivity());
    } catch (_) {
      // Plugin trả lỗi (hiếm gặp trên một số nền tảng) thì giữ mặc định "có
      // mạng" — đừng làm cả app báo offline oan.
    }
  }

  void _apply(List<ConnectivityResult> results) {
    online.value = results.any((r) => r != ConnectivityResult.none);
  }

  void dispose() {
    _sub?.cancel();
    online.dispose();
  }
}
