import 'dart:convert';

import 'library/downloaded_episode.dart';
import 'library/library_models.dart';
import 'prefs.dart';

/// Lỗi định dạng file sao lưu — báo cụ thể để không nhập nhầm file khác.
class BackupFormatException implements Exception {
  final String message;
  BackupFormatException(this.message);
  @override
  String toString() => message;
}

/// Sao lưu & phục hồi dữ liệu người dùng dưới dạng một file JSON.
///
/// Giữ đúng tinh thần bản me-truyen-chu: xuất ra file mang đi máy khác rồi trộn
/// vào (merge, không đè mất). Không chứa file âm thanh đã tải (quá lớn) hay
/// thông tin nhạy cảm — chỉ metadata thư viện + cài đặt.
class BackupService {
  BackupService(this._prefs);
  final Prefs _prefs;

  static const _version = 1;
  static const _format = 'me-podcast';

  /// Tên file mặc định khi xuất, VD: `me-podcast-backup-20260828.json`.
  static String fileNameFor(DateTime now) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'me-podcast-backup-${now.year}${two(now.month)}${two(now.day)}.json';
  }

  /// Đóng gói toàn bộ dữ liệu người dùng thành chuỗi JSON.
  String exportJson() => jsonEncode(export());

  /// Đóng gói dữ liệu người dùng thành map — dạng thô cho luồng đồng bộ, vốn
  /// mã hoá gói này chứ không ghi ra file.
  Map<String, dynamic> export() {
    return {
      'format': _format,
      'version': _version,
      'exportedAt': DateTime.now().toIso8601String(),
      // Cài đặt
      'source': _prefs.sourceId,
      'playbackSpeed': _prefs.playbackSpeed,
      'searchHistory': _prefs.searchHistory,
      'hiddenSources': _prefs.hiddenSources.toList()..sort(),
      'hiddenSourcesAt': _prefs.hiddenSourcesAt,
      // Thư viện
      'savedChannels': _prefs.savedChannelIds,
      'channelMarks': {
        for (final e in _prefs.channelMarks.entries) e.key: e.value.toJson(),
      },
      'savedEpisodes': _prefs.savedEpisodes.map((e) => e.toJson()).toList(),
      'listenHistory': _prefs.listenHistory.map((e) => e.toJson()).toList(),
      // Metadata tải xuống (chỉ đường dẫn lẫn tập — máy khác có thể chưa có file)
      'downloaded': _prefs.downloadedEpisodes
          .map(
            (d) => DownloadedEpisode(
              podcastId: d.podcastId,
              podcastName: d.podcastName,
              artworkUrl: d.artworkUrl,
              episode: d.episode,
              filePath: '',
              sizeBytes: 0,
            ).toJson(),
          )
          .toList(),
    };
  }

  /// Giải mã + kiểm định dạng file sao lưu. Ném [BackupFormatException] nếu
  /// không phải file sao lưu hợp lệ.
  static Map<String, dynamic> decode(String raw) {
    final dynamic data;
    try {
      data = jsonDecode(raw);
    } on FormatException {
      throw BackupFormatException('File không phải văn bản JSON hợp lệ.');
    }
    if (data is! Map || data['format'] != _format) {
      throw BackupFormatException(
        'Không phải file sao lưu Mê Podcast (sai định dạng).',
      );
    }
    return data.cast<String, dynamic>();
  }

  /// Trộn dữ liệu từ file [data] vào máy này. Trả tóm tắt những gì đã làm.
  ///
  /// Kênh/tập đã lưu + lịch sử nghe: trộn — vẫn giữ thứ có trên máy này, thêm
  /// cái máy kia chưa có. Cài đặt (nguồn, tốc độ, lịch sử tìm): chỉ áp dụng
  /// nếu [restoreSettings]. Riêng **danh sách nguồn đã giấu** luôn được trộn:
  /// feed chết là chết ở mọi máy.
  Future<ImportReport> import(
    Map<String, dynamic> data, {
    bool restoreSettings = false,
  }) async {
    var channelsAdded = 0;
    var savedAdded = 0;
    var historyUpdated = 0;
    var hiddenSources = 0;

    // Kênh đã lưu — trộn.
    final incomingChannels =
        (data['savedChannels'] as List?)?.map((e) => e.toString()) ?? const [];
    final mergedChannels = <String>[..._prefs.savedChannelIds];
    for (final id in incomingChannels) {
      if (!mergedChannels.contains(id)) {
        mergedChannels.add(id);
        channelsAdded++;
      }
    }
    _prefs.setSavedChannels(mergedChannels);

    // Mốc "đã thấy tới đâu" của từng kênh — giữ mốc **cao hơn**, để máy này đã
    // xem tới đâu thì sang máy kia không bị báo lại chỗ đã xem.
    final incomingMarks = data['channelMarks'];
    if (incomingMarks is Map) {
      final merged = <String, ChannelMark>{..._prefs.channelMarks};
      for (final e in incomingMarks.entries) {
        if (e.value is! Map) continue;
        final id = '${e.key}';
        final mark = ChannelMark.fromJson(
          (e.value as Map).cast<String, dynamic>(),
        );
        final own = merged[id];
        merged[id] = own == null
            ? mark
            : ChannelMark(
                seen: own.seen > mark.seen ? own.seen : mark.seen,
                total: own.total > mark.total ? own.total : mark.total,
                checkedAt: own.checkedAt,
              );
      }
      await _prefs.setChannelMarks(merged);
    }

    // Tập đã lưu — trộn theo episodeId.
    final incomingEpisodes =
        (data['savedEpisodes'] as List?)
            ?.whereType<Map>()
            .map((e) => SavedEpisode.fromJson(e.cast<String, dynamic>()))
            .toList() ??
        const <SavedEpisode>[];
    final byEid = <String, SavedEpisode>{
      for (final e in _prefs.savedEpisodes) e.episode.id: e,
    };
    for (final e in incomingEpisodes) {
      if (!byEid.containsKey(e.episode.id)) {
        byEid[e.episode.id] = e;
        savedAdded++;
      }
    }
    _prefs.setSavedEpisodes(byEid.values.toList());

    // Lịch sử nghe — trộn theo keyId, giữ sắp theo lúc cập nhật mới nhất.
    final incomingHistory =
        (data['listenHistory'] as List?)
            ?.whereType<Map>()
            .map((e) => ListenEntry.fromJson(e.cast<String, dynamic>()))
            .toList() ??
        const <ListenEntry>[];
    final byKey = <String, ListenEntry>{
      for (final e in _prefs.listenHistory) e.keyId: e,
    };
    for (final e in incomingHistory) {
      final cur = byKey[e.keyId];
      if (cur == null) {
        byKey[e.keyId] = e;
        historyUpdated++;
        continue;
      }
      // **Hai trục độc lập:** tiến độ nghe đi theo `updatedAt`, cờ giấu đi theo
      // `hiddenAt`. Máy A nghe thêm nửa tập còn máy B giấu tập đó thì kết quả
      // phải là *cả hai* — gộp chung một dấu thì lượt nào tới sau cũng xoá việc
      // của lượt kia. Hoà dấu giấu (file của bản app cũ, chưa có dấu) thì *giấu*
      // thắng: bên kia đã cố ý dọn danh sách, máy này chỉ là chưa nghe tin.
      final takeIn = e.updatedAt.isAfter(cur.updatedAt);
      final hidden = e.hiddenAt > cur.hiddenAt
          ? e.hidden
          : e.hiddenAt < cur.hiddenAt
          ? cur.hidden
          : cur.hidden || e.hidden;
      final hiddenAt = e.hiddenAt > cur.hiddenAt ? e.hiddenAt : cur.hiddenAt;
      if (!takeIn && hidden == cur.hidden && hiddenAt == cur.hiddenAt) continue;
      byKey[e.keyId] = (takeIn ? e : cur).copyWith(
        hidden: hidden,
        hiddenAt: hiddenAt,
      );
      historyUpdated++;
    }
    final mergedHistory = byKey.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _prefs.setListenHistory(mergedHistory);

    // Metadata tải xuống: chỉ trộn bản ghi còn giữ file (filePath không rỗng)
    // và chưa có trên máy này — máy kia có file thật mới đáng đi theo.
    final incomingDown =
        (data['downloaded'] as List?)
            ?.whereType<Map>()
            .map((e) => DownloadedEpisode.fromJson(e.cast<String, dynamic>()))
            .where((d) => d.filePath.isNotEmpty)
            .toList() ??
        const <DownloadedEpisode>[];
    final byFile = <String, DownloadedEpisode>{
      for (final d in _prefs.downloadedEpisodes) d.filePath: d,
    };
    for (final d in incomingDown) {
      if (!byFile.containsKey(d.filePath)) byFile[d.filePath] = d;
    }
    _prefs.setDownloadedEpisodes(byFile.values.toList());

    // Cài đặt — chỉ khi người dùng chọn "lấy cả cài đặt".
    if (restoreSettings) {
      _prefs.setSource(data['source']?.toString() ?? _prefs.sourceId);
      final speed = (data['playbackSpeed'] as num?)?.toDouble();
      if (speed != null && speed > 0) _prefs.setPlaybackSpeed(speed);
      // Khôi phục lịch sử tìm: addSearchTerm prepend + dedup nên thêm ngược
      // để tái dựng đúng thứ tự (từ mới nhất).
      final history =
          (data['searchHistory'] as List?)?.map((e) => e.toString()).toList() ??
          const <String>[];
      _prefs.clearSearchHistory();
      for (final t in history.reversed) {
        _prefs.addSearchTerm(t);
      }
      // Khoá thiếu (file của bản app cũ) thì giữ nguyên danh sách đang có.
      final hidden = data['hiddenSources'];
      if (hidden is List) {
        final rawAt = data['hiddenSourcesAt'];
        _prefs.setHiddenSources(hidden.map((e) => e.toString()), {
          if (rawAt is Map)
            for (final e in rawAt.entries)
              '${e.key}': int.tryParse('${e.value}') ?? 0,
        });
      }
    } else {
      // Nguồn đã giấu đi theo file kể cả khi **không** lấy cài đặt: feed chết
      // là chết ở mọi máy, còn tốc độ phát hay nguồn đang nghe thì mỗi máy một
      // khác. Trộn theo dấu thời gian từng nguồn nên bỏ giấu ở máy này không bị
      // file cũ của máy kia giấu lại.
      hiddenSources = await _prefs.mergeHiddenSources(data);
    }

    return ImportReport(
      channelsAdded: channelsAdded,
      savedAdded: savedAdded,
      historyUpdated: historyUpdated,
      settingsRestored: restoreSettings,
      hiddenSources: hiddenSources,
    );
  }
}

/// Tóm tắt kết quả nhập file sao lưu.
class ImportReport {
  final int channelsAdded;
  final int savedAdded;

  /// Số mục lịch sử nghe được đẩy tiến (máy kia nghe xa hơn).
  final int historyUpdated;

  final bool settingsRestored;

  /// Số nguồn được giấu / hiện lại theo bản của máy kia.
  final int hiddenSources;
  const ImportReport({
    required this.channelsAdded,
    required this.savedAdded,
    this.historyUpdated = 0,
    required this.settingsRestored,
    this.hiddenSources = 0,
  });

  /// Không có gì đổi trên máy này — dùng để đồng bộ biết khi nào nên im lặng
  /// thay vì khoe một câu tóm tắt toàn số 0.
  bool get isEmpty =>
      channelsAdded == 0 &&
      savedAdded == 0 &&
      historyUpdated == 0 &&
      !settingsRestored &&
      hiddenSources == 0;

  String get summary {
    final parts = <String>[
      'Đã nhập: $channelsAdded kênh, $savedAdded tập đã lưu.',
    ];
    if (historyUpdated > 0) parts.add('$historyUpdated mục nghe dở.');
    if (hiddenSources > 0) parts.add('$hiddenSources nguồn đã ẩn.');
    if (settingsRestored) parts.add('Đã lấy cài đặt.');
    return parts.join(' ');
  }
}
