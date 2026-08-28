import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../models/episode.dart';
import '../../models/podcast.dart';
import '../library/downloaded_episode.dart';
import '../prefs.dart';

/// Trạng thái tải một tập — để UI hiện tiến trình / nút huỷ.
enum DownloadStatus { idle, downloading, done, error }

/// Một tiến trình tải đang chạy (chưa ghi vào [Prefs] vì chưa xong).
class ActiveDownload {
  final String keyId; // 'podcastId:episodeId' — khoá duy nhất trùng key cached
  final Podcast podcast;
  final Episode episode;

  /// Số bytes đã nhận. [totalBytes] có thể null nếu server không báo; khi
  /// nhận được từ `contentLength` sẽ cập nhật qua `_update`.
  int received;
  int? totalBytes;
  final ActiveTransfer transfer;

  ActiveDownload({
    required this.keyId,
    required this.podcast,
    required this.episode,
    required this.received,
    required this.totalBytes,
    required this.transfer,
  });

  double get progress {
    final total = totalBytes;
    if (total == null || total <= 0) return 0;
    return (received / total).clamp(0.0, 1.0);
  }
}

/// Kênh huỷ cho một vòng tải; set thành true thì dừng ghi file.
class ActiveTransfer {
  bool cancelled = false;
}

/// Tải tập audio về máy để nghe offline.
///
/// Là singleton (như [LibraryStore]) sống xuyên màn hình. Tập xong được lưu
/// metadata vào [Prefs] và ghi file vào thư mục documents của app. Mọi thay đổi
/// đều `notifyListeners()` để tab Tải xuống + nút tải trên Detail/Player phản
/// ánh tức thì.
class DownloadService extends ChangeNotifier {
  static DownloadService? _instance;

  /// Singleton — chỉ khởi tạo một lần ở bootstrap bằng [Prefs] đã load.
  factory DownloadService.instance(Prefs prefs) =>
      _instance ??= DownloadService._(prefs);

  /// Singleton hiện có, hoặc null nếu chưa qua splash. UI sau splash cứ dùng
  /// cái này — tránh lan truyền instance qua hàng loạt widget chỉ để mở Detail.
  static DownloadService? get maybe => _instance;

  DownloadService._(this._prefs);

  final Prefs _prefs;

  List<DownloadedEpisode> _downloaded = [];
  final Map<String, ActiveDownload> _active = {};

  // Bộ nhớ đường dẫn thư mục downloads — tránh gọi path_provider (I/O bất đồng
  // bộ) mỗi lần phát. Lười khởi tạo khi cần tải đầu tiên.
  Directory? _dir;

  // Client HTTP dùng chung cho mọi vòng tải — tránh tạo+release từng vòng
  // (rò rỉ socket). Khởi tạo lười; app chưa bị huỷ nên không cần dispose.
  http.Client? _client;
  http.Client get _sharedClient => _client ??= http.Client();

  /// Danh sách tập đã tải xong.
  List<DownloadedEpisode> get downloaded => List.unmodifiable(_downloaded);

  /// Danh sách tập đang tải.
  Map<String, ActiveDownload> get active => Map.unmodifiable(_active);

  DownloadStatus statusOf(String episodeId) {
    // `_active` khoá theo keyId ('podcastId:episodeId') nên phải dò theo giá trị
    // bằng episode.id chứ không phải containsKey với id trần.
    if (_active.values.any((a) => a.episode.id == episodeId)) {
      return DownloadStatus.downloading;
    }
    if (_downloaded.any((d) => d.episode.id == episodeId)) {
      return DownloadStatus.done;
    }
    return DownloadStatus.idle;
  }

  bool isDownloaded(String episodeId) =>
      _downloaded.any((d) => d.episode.id == episodeId);

  /// Đường dẫn file cục bộ nếu tập đã tải, ngược lại null (phát stream).
  String? localPathFor(String episodeId) {
    for (final d in _downloaded) {
      if (d.episode.id == episodeId) return d.filePath;
    }
    return null;
  }

  /// Nạp danh sách đã tải hiện có (gọi lúc khởi động / sau khi đổi nguồn).
  Future<void> load() async {
    _downloaded = _prefs.downloadedEpisodes;
    notifyListeners();
  }

  /// Bắt đầu tải [episode] — nếu đã tải rồi thì không làm gì.
  Future<void> download({
    required Podcast podcast,
    required Episode episode,
  }) async {
    if (episode.audioUrl.isEmpty) return;
    if (statusOf(episode.id) != DownloadStatus.idle) return;

    // Thư mục lưu: documents/<tên nguồn>/ — lười tạo lần đầu.
    final dir = _dir ??= await _ensureDir();
    final safeName = _safeName('${podcast.id}_${episode.id}');
    // Đuôi lấy từ URL nếu có (mp3/m4a), không thì giữ .mp3 cho player nhận.
    final ext = _extOf(episode.audioUrl);
    final file = File('${dir.path}/$safeName$ext');

    final keyId = '${podcast.id}:${episode.id}';
    final transfer = ActiveTransfer();
    // Dựng object trước khi I/O để key có ngay trong `active` (UI thấy "đang tải").
    final ad = ActiveDownload(
      keyId: keyId,
      podcast: podcast,
      episode: episode,
      received: 0,
      totalBytes: null,
      transfer: transfer,
    );
    _active[keyId] = ad;
    notifyListeners();

    try {
      final request = http.Request('GET', Uri.parse(episode.audioUrl));
      // Client dùng chung (1 cái cho app) thay vì tạo+release mỗi lần tải để
      // không rò rỉ socket. Đóng khi không còn tải nào.
      final streamed = await _sharedClient.send(request).catchError((Object e) {
        throw HttpException('Không mở được nguồn tải: $e');
      });
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        throw HttpException('Nguồn tải trả về lỗi ${streamed.statusCode}');
      }
      final total = streamed.contentLength;
      _update(keyId, received: 0, totalBytes: total);

      final sink = file.openWrite();
      try {
        await for (final chunk in streamed.stream) {
          if (transfer.cancelled) break;
          sink.add(chunk);
          _update(
            keyId,
            received: ad.received + chunk.length,
            totalBytes: total,
          );
        }
      } finally {
        await sink.close();
      }

      if (transfer.cancelled) {
        // Huỷ -> xoá file dở và bỏ khỏi active.
        _active.remove(keyId);
        _lastNotifiedPct.remove(keyId);
        if (file.existsSync()) await file.delete();
        notifyListeners();
        return;
      }

      // Chặn tải lở dang: stream kết thúc sớm mà không báo lỗi (mạng đứt giữa
      // chừng) sẽ cho file cụt. Chỉ chấp nhận khi nhận đủ bytes; không thì coi
      // như lỗi — xoá file dở để không ghi vào "Đã tải" một file hỏng.
      if (total != null && ad.received < total) {
        throw StateError('Tải lở dang: nhận ${ad.received}/$total bytes');
      }
    } catch (e) {
      _active.remove(keyId);
      _lastNotifiedPct.remove(keyId);
      if (file.existsSync()) await file.delete();
      notifyListeners();
      return;
    }

    // Ghi metadata vào prefs (đã xong hẳn).
    final size = await file.length();
    final downloaded = DownloadedEpisode(
      podcastId: podcast.id,
      podcastName: podcast.name,
      artworkUrl: podcast.artwork.url,
      episode: episode,
      filePath: file.path,
      sizeBytes: size,
    );
    _active.remove(keyId);
    _lastNotifiedPct.remove(keyId);
    _downloaded = [..._downloaded, downloaded];
    await _prefs.setDownloadedEpisodes(_downloaded);
    notifyListeners();
  }

  /// Huỷ một vòng tải đang chạy.
  void cancel(String episodeId) {
    final ad = _active.values
        .where((a) => a.episode.id == episodeId)
        .firstOrNull;
    ad?.transfer.cancelled = true;
  }

  /// Xoá một tập đã tải (bỏ metadata + xoá file).
  Future<void> delete(String episodeId) async {
    final d = _downloaded.where((x) => x.episode.id == episodeId).firstOrNull;
    if (d == null) return;
    _downloaded = _downloaded.where((x) => x.episode.id != episodeId).toList();
    await _prefs.setDownloadedEpisodes(_downloaded);
    final f = File(d.filePath);
    if (f.existsSync()) await f.delete();
    notifyListeners();
  }

  /// Xoá toàn bộ tập đã tải.
  Future<void> deleteAll() async {
    for (final d in _downloaded) {
      final f = File(d.filePath);
      if (f.existsSync()) await f.delete();
    }
    _downloaded = [];
    await _prefs.setDownloadedEpisodes(_downloaded);
    notifyListeners();
  }

  /// Lần cuối notify theo phần trăm, để không thông báo mỗi chunk (file lớn
  /// hàng nghìn chunk -> jank). Chỉ notify khi phần trăm đổi >= 1% hoặc lần đầu.
  final Map<String, int> _lastNotifiedPct = {};

  void _update(String keyId, {required int received, int? totalBytes}) {
    final ad = _active[keyId];
    if (ad == null) return;
    ad.received = received;
    if (totalBytes != null) ad.totalBytes = totalBytes;
    final pct = (ad.progress * 100).round();
    final prev = _lastNotifiedPct[keyId];
    if (prev == null || (pct - prev) >= 1) {
      _lastNotifiedPct[keyId] = pct;
      notifyListeners();
    }
  }

  Future<Directory> _ensureDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/downloads');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static String _safeName(String s) =>
      s.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  static String _extOf(String url) {
    final path = Uri.tryParse(url)?.path ?? '';
    final dot = path.lastIndexOf('.');
    if (dot >= 0 && dot < path.length - 1) {
      final ext = path.substring(dot).toLowerCase();
      if (RegExp(r'^\.[a-z0-9]{1,5}$').hasMatch(ext)) return ext;
    }
    return '.mp3';
  }
}
