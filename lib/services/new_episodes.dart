import 'dart:async';

import 'library/library_store.dart';

/// Hỏi nguồn xem kênh [podcastId] hiện có bao nhiêu tập.
///
/// Trả `0` khi không biết — feed lỗi, kênh bị gỡ, hoặc nguồn không cho số tập.
/// Người gọi nuốt lỗi, không ném ra ngoài.
typedef ChannelEpisodeCountProbe = Future<int> Function(String podcastId);

/// Đi soát các kênh đã lưu xem kênh nào vừa ra tập mới.
///
/// App biết người dùng lưu kênh nào nhưng không bao giờ tự biết kênh đã ra thêm
/// tập — phải đi hỏi lại nguồn. Lượt soát vì thế là hàng chục request tới nhiều
/// nguồn khác nhau, nên nó bị siết ba tầng: [ttl] (mỗi kênh nửa tiếng mới hỏi
/// lại), [limit] (mỗi lượt tối đa bằng này kênh) và [concurrency] (bằng này
/// request cùng lúc). Chạy ngầm, hỏng thì im lặng — không soát được không phải
/// là lỗi đáng chặn màn hình.
class NewEpisodeChecker {
  NewEpisodeChecker({
    required this._store,
    required this._probe,
    this.ttl = const Duration(minutes: 30),
    this.limit = 20,
    this.concurrency = 3,
    this.timeout = const Duration(seconds: 8),
  });

  final LibraryStore _store;
  final ChannelEpisodeCountProbe _probe;

  /// Một kênh đã hỏi rồi thì nghỉ chừng này mới hỏi lại.
  final Duration ttl;

  /// Số kênh tối đa của một lượt soát.
  final int limit;

  /// Số request chạy song song.
  final int concurrency;

  /// Hạn chờ mỗi request. Nguồn treo không được phép giữ cả lượt soát.
  final Duration timeout;

  bool _running = false;

  /// Đang có một lượt soát chạy dở hay không — mở đi mở lại tab không đẻ ra
  /// nhiều lượt chồng nhau.
  bool get running => _running;

  /// Chạy một lượt soát. Trả về **số kênh vừa có thêm tập**.
  Future<int> run({DateTime? now}) async {
    if (_running) return 0;
    final due = _store.dueForCheck(ttl: ttl, limit: limit, now: now);
    if (due.isEmpty) return 0;

    _running = true;
    try {
      // Hỏi song song, ghi tuần tự: mỗi lượt ghi là đọc-sửa-lưu nguyên cả bảng
      // mốc, để hai worker cùng ghi thì bản của đứa này đè mất bản của đứa kia.
      final results = <({String id, int total})>[];
      final queue = List.of(due);
      Future<void> worker() async {
        while (queue.isNotEmpty) {
          final id = queue.removeAt(0);
          var total = 0;
          try {
            total = await _probe(id).timeout(timeout);
          } catch (_) {
            total = 0; // hỏi hụt: vẫn đóng dấu giờ để lượt sau lùi lại
          }
          results.add((id: id, total: total));
        }
      }

      await Future.wait([
        for (var i = 0; i < concurrency && i < due.length; i++) worker(),
      ]);

      var fresh = 0;
      for (final r in results) {
        if (await _store.noteChannelTotal(r.id, r.total, now: now)) fresh++;
      }
      return fresh;
    } finally {
      _running = false;
    }
  }
}
