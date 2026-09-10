import 'dart:async';
import 'dart:math' as math;

import '../../models/podcast.dart';
import '../podcast/podcast_source.dart';
import '../podcast_backend.dart';
import 'backend_pool.dart';
import 'podcast_merge.dart';

/// Kết quả một lượt gom: danh sách đã trộn + tình hình các nguồn.
class AggregatedResult {
  final List<Podcast> items;
  final FeedScope scope;

  const AggregatedResult({required this.items, required this.scope});
}

/// Tình hình một lượt gom đa nguồn.
class FeedScope {
  /// Số nguồn tham gia lượt gom này.
  final int total;

  /// Số nguồn đã bỏ cuộc (lỗi mạng hoặc quá hạn chờ).
  final int failed;

  const FeedScope({required this.total, required this.failed});

  /// Số nguồn còn trả được dữ liệu.
  int get live => total - failed;

  /// Có nguồn nào đang hỏng không — trang chủ treo cảnh báo.
  bool get degraded => failed > 0;
}

/// Gom danh sách kênh từ **mọi nguồn đang bật** thành một danh sách duy nhất.
///
/// Cố tình **không** có đệm/con trỏ trang như các app anh em: app này không hề
/// phân trang. `PodcastBackend.fetchMore` tồn tại trong hợp đồng nhưng không
/// màn nào gọi, và cả hai nguồn hiện có đều trả trọn danh sách ngay ở
/// [PodcastBackend.fetchFresh]. Dựng máy móc phân trang cho một đường không
/// chạy chỉ tạo ra code không ai kiểm được.
///
/// Nên ở đây là fan-out một lượt: gọi song song (giới hạn [_kConcurrency]), trộn
/// xen kẽ vòng tròn để các nguồn nằm đều nhau, rồi gộp bản trùng.
class AggregatedPodcasts {
  AggregatedPodcasts({
    required this.pool,
    required this.sources,
    required this.preferred,
  });

  final BackendPool pool;

  /// Các nguồn đang bật (`Prefs.activeSources`).
  final List<PodcastSource> sources;

  /// Nguồn người dùng chọn ở tab Nguồn — làm bản đại diện của thẻ gộp.
  final PodcastSource? preferred;

  /// Số request song song tối đa.
  static const int _kConcurrency = 6;

  /// Hạn chờ riêng cho mỗi nguồn: một nguồn ì không được giữ cả trang chủ.
  static const Duration _kTimeout = Duration(seconds: 12);

  /// Danh sách kênh cho trang chủ — sắp theo ngày phát hành tập mới nhất.
  Future<AggregatedResult> fresh() => _gather(
    (backend) => backend.fetchFresh().then((l) => l.items),
    sortByDate: true,
  );

  /// Tìm kiếm, gom mọi nguồn đang bật **có hỗ trợ tìm**.
  Future<AggregatedResult> search(String keyword) => _gather(
    (backend) => backend.search(keyword).then((l) => l.items),
    only: (s) => s.capabilities.search,
  );

  Future<AggregatedResult> _gather(
    Future<List<Podcast>> Function(PodcastBackend backend) load, {
    bool Function(PodcastSource source)? only,
    bool sortByDate = false,
  }) async {
    final lanes = [
      for (final s in sources)
        if (only == null || only(s)) s,
    ];
    final results = List<List<Podcast>?>.filled(lanes.length, null);

    Future<void> fetch(int i) async {
      try {
        final list = await load(pool.forSource(lanes[i])).timeout(_kTimeout);
        // Gắn nguồn ngay tại đây: mọi thứ phía sau (mở chi tiết, tra referer,
        // huy hiệu "N nguồn") đều dựa vào nó.
        results[i] = [for (final p in list) p.withOrigin(lanes[i].id)];
      } catch (_) {
        // Một nguồn chết không được phép làm hỏng cả trang chủ.
        results[i] = null;
      }
    }

    for (var i = 0; i < lanes.length; i += _kConcurrency) {
      final end = math.min(i + _kConcurrency, lanes.length);
      await Future.wait([for (var j = i; j < end; j++) fetch(j)]);
    }

    final failed = results.where((r) => r == null).length;
    final items = PodcastMerger(
      preferredSourceId: preferred?.id,
    ).take(_interleave(results));
    if (sortByDate) _applyDateOrder(items);
    return AggregatedResult(
      items: items,
      scope: FeedScope(total: lanes.length, failed: failed),
    );
  }

  /// Sắp theo **ngày phát hành tập mới nhất**.
  ///
  /// Chỉ đảo chỗ những kênh *có* ngày, và trả chúng về đúng những ô mà chúng
  /// đang chiếm; kênh không có ngày giữ nguyên vị trí xen kẽ vòng tròn.
  ///
  /// Vì sao không làm kiểu "có ngày lên trước, không ngày xuống cuối": nguồn
  /// nào không trả ngày sẽ bị đẩy xuống đáy, tức là biến mất khỏi trang chủ —
  /// đúng cái việc gom đa nguồn sinh ra để tránh.
  static void _applyDateOrder(List<Podcast> batch) {
    final slots = <int>[];
    final dated = <Podcast>[];
    for (var i = 0; i < batch.length; i++) {
      if (batch[i].updatedAt == null) continue;
      slots.add(i);
      dated.add(batch[i]);
    }
    dated.sort((a, b) => b.updatedAt!.compareTo(a.updatedAt!));
    for (var i = 0; i < slots.length; i++) {
      batch[slots[i]] = dated[i];
    }
  }

  /// Trộn xen kẽ vòng tròn: mỗi nguồn góp một kênh rồi tới lượt nguồn sau.
  ///
  /// Đây là thứ quyết định **thứ tự** hiển thị — nối đuôi nhau thì trang chủ là
  /// trọn nguồn A rồi mới tới nguồn B, và nguồn B coi như không tồn tại với ai
  /// không chịu cuộn.
  static List<Podcast> _interleave(List<List<Podcast>?> lanes) {
    final out = <Podcast>[];
    final live = [
      for (final l in lanes)
        if (l != null && l.isNotEmpty) l,
    ];
    if (live.isEmpty) return out;
    final longest = live.fold(0, (m, l) => math.max(m, l.length));
    for (var i = 0; i < longest; i++) {
      for (final lane in live) {
        if (i < lane.length) out.add(lane[i]);
      }
    }
    return out;
  }
}
