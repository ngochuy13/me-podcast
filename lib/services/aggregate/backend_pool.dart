import '../podcast/podcast_source.dart';
import '../podcast/source_registry.dart';
import '../podcast_backend.dart';

/// Kho backend theo nguồn: mỗi `PodcastSource.id` một [PodcastBackend] dựng sẵn.
///
/// Trang chủ và tìm kiếm đọc **cùng lúc** mọi nguồn đang bật, nên chỗ giữ
/// backend phải là một: dựng lại backend là dựng lại client HTTP và mất sạch bộ
/// nhớ đệm (bìa, feed) của nguồn đó.
///
/// [primary] là backend của nguồn **đang chọn** — trả thẳng ra chứ không nhân
/// bản, để nguồn đó chỉ có một client duy nhất.
class BackendPool {
  BackendPool({required PodcastSource primarySource, required PodcastBackend primary})
    : _primaryId = primarySource.id,
      // ignore: prefer_initializing_formals — tham số public, field private
      _primary = primary;

  String _primaryId;
  PodcastBackend _primary;

  final Map<String, PodcastBackend> _backends = {};

  /// Đổi nguồn đang chọn: backend chính trỏ sang nguồn khác, nên bản dựng riêng
  /// cho nguồn đó (nếu có) phải bỏ đi, kẻo hai backend cùng một nguồn chạy song
  /// song với hai bộ nhớ đệm lệch nhau.
  void rebind(PodcastSource source, PodcastBackend primary) {
    _primaryId = source.id;
    _primary = primary;
    _backends.remove(source.id)?.clearCache();
  }

  /// Backend của [source]. Đây là lối vào **chuẩn**: người gọi đã cầm sẵn
  /// `PodcastSource` thì không việc gì phải đi vòng qua id rồi tra ngược lại —
  /// tra ngược là chỗ id lạ bị lùi về nguồn mặc định (xem [of]).
  PodcastBackend forSource(PodcastSource source) {
    if (source.id == _primaryId) return _primary;
    return _backends.putIfAbsent(source.id, source.build);
  }

  /// Backend theo [sourceId] — cho nơi chỉ còn cái id (`Podcast.sourceId` đọc
  /// lên từ thư viện đã lưu).
  ///
  /// Id rỗng = bản của nguồn đang chọn (đường một-nguồn cũ). Id lạ lùi về nguồn
  /// mặc định theo `SourceRegistry.byId` — **chỉ** dùng khi thật sự không có
  /// `PodcastSource` trong tay.
  PodcastBackend of(String? sourceId) {
    if (sourceId == null || sourceId.isEmpty) return _primary;
    return forSource(SourceRegistry.byId(sourceId));
  }

  /// Dọn bộ nhớ đệm của mọi backend phụ. **Không** đụng backend chính — nó
  /// thuộc về app, không thuộc về kho này.
  void clearCache() {
    for (final b in _backends.values) {
      b.clearCache();
    }
    _backends.clear();
  }
}
