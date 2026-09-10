import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import 'library/downloaded_episode.dart';
import 'library/library_models.dart';
import 'podcast/podcast_source.dart';
import 'podcast/source_registry.dart';
import 'sync/sync_store.dart';

/// Lưu/đọc tuỳ chọn người dùng qua [SharedPreferences].
class Prefs {
  Prefs._(this._sp);

  final SharedPreferences _sp;

  static const _kSource = 'podcast_source';
  static const _kThemeMode = 'theme_mode';
  static const _kSearchHistory = 'search_history';
  static const _kHiddenSources = 'hidden_sources';
  static const _kHiddenSourcesAt = 'hidden_sources_at';
  static const _kPlaybackSpeed = 'playback_speed';
  static const _kResume =
      'resume_episode'; // {podcastId, episodeIndex, position}

  // Thư viện — chuỗi JSON của mảng.
  static const _kSavedChannels = 'saved_channels'; // [podcastId]
  static const _kSavedEpisodes = 'saved_episodes'; // [SavedEpisode]
  static const _kChannelMarks = 'channel_marks'; // {podcastId: ChannelMark}
  static const _kListenHistory = 'listen_history'; // [ListenEntry]
  static const _kDownloadedEpisodes =
      'downloaded_episodes'; // [DownloadedEpisode]

  // ----- Đồng bộ nhiều máy -----
  //
  // Chỉ giữ *trạng thái* đồng bộ (mã, phiên, lần chạy cuối). Dữ liệu đem đồng
  // bộ vẫn là các kho ở trên, gói lại bởi `BackupService`.

  late final SyncStore sync = SyncStore(_sp);

  static Future<Prefs> load() async {
    final sp = await SharedPreferences.getInstance();
    return Prefs._(sp);
  }

  // ----- Nguồn podcast -----

  String get sourceId => _sp.getString(_kSource) ?? SourceRegistry.defaultId;

  /// Lấy nguồn đang chọn (luôn trả nguồn hợp lệ, fallback về mặc định).
  PodcastSource get source {
    final id = sourceId;
    for (final s in SourceRegistry.all) {
      if (s.id == id) return s;
    }
    return SourceRegistry.all.first;
  }

  Future<void> setSource(String id) => _sp.setString(_kSource, id);

  // ----- Giao diện -----

  /// Chế độ tối: `null` = theo hệ thống, ngược lại là chủ động sáng/tối.
  ThemeMode? get themeMode {
    final v = _sp.getString(_kThemeMode);
    if (v == null) return null;
    return ThemeMode.values.asNameMap()[v];
  }

  Future<void> setThemeMode(ThemeMode? m) =>
      _sp.setString(_kThemeMode, m == null ? '' : m.name);

  /// Id các nguồn người dùng đã giấu khỏi màn chọn nguồn.
  ///
  /// Nguồn là feed ngoài: có feed chết hẳn, có feed đổi địa chỉ rồi không bao
  /// giờ trả dữ liệu nữa. Bỏ hẳn khỏi registry thì người khác mất nguồn còn
  /// sống, nên chỉ **giấu khỏi danh sách của máy này** — và luôn hiện lại được.
  Set<String> get hiddenSources =>
      (_sp.getStringList(_kHiddenSources) ?? const []).toSet();

  /// Báo mỗi lần tập nguồn đang bật thay đổi (bấm công tắc, hoặc một vòng đồng
  /// bộ nền kéo về trạng thái từ máy khác).
  ///
  /// Cần thiết vì khung app giữ các tab sống trong `IndexedStack`: tắt một
  /// nguồn ở tab Nguồn **không** dựng lại trang chủ.
  final ValueNotifier<int> activeSourcesRevision = ValueNotifier(0);

  /// Các nguồn **đang bật** — cả danh bạ trừ nguồn đã tắt.
  ///
  /// Đây là phạm vi trang chủ và tìm kiếm gom dữ liệu: tắt một nguồn nghĩa là
  /// "đừng lấy kênh ở đây nữa". Nguồn đang chọn luôn có mặt (nó không tắt
  /// được, xem [setSourceHidden]) nên danh sách không bao giờ rỗng.
  List<PodcastSource> get activeSources {
    final hidden = hiddenSources;
    return [
      for (final s in SourceRegistry.all)
        if (!hidden.contains(s.id)) s,
    ];
  }

  /// Giấu / hiện lại một nguồn. Trả về `false` khi không có gì đổi.
  ///
  /// Nguồn **đang dùng** không giấu được: giấu xong thì màn chọn nguồn trỏ vào
  /// một dòng không còn ở đó, và người dùng hết đường đổi lại.
  Future<bool> setSourceHidden(String id, bool hidden) async {
    if (hidden && id == sourceId) return false;
    final next = hiddenSources;
    if (hidden ? !next.add(id) : !next.remove(id)) return false;
    final stamps = hiddenSourcesAt;
    // Dấu phải **luôn tiến**: bấm giấu rồi bấm hiện lại trong cùng một mili-giây
    // (hoặc đồng hồ máy chạy lùi) mà hai dấu bằng nhau thì luật hoà "giấu
    // thắng" sẽ nuốt mất lượt hiện lại.
    final now = DateTime.now().millisecondsSinceEpoch;
    final prev = stamps[id] ?? 0;
    await _writeHidden(next, {...stamps, id: now > prev ? now : prev + 1});
    return true;
  }

  /// Lần cuối **máy này** đổi trạng thái giấu của từng nguồn (millis).
  ///
  /// Ghi cả lượt *hiện lại* chứ không chỉ lượt giấu: không có dấu cho lượt hiện
  /// lại thì máy kia (vẫn đang giấu nguồn đó) sẽ giấu lại ở lần nhập sau, và
  /// người dùng không bao giờ bỏ giấu được.
  Map<String, int> get hiddenSourcesAt {
    final raw = _sp.getString(_kHiddenSourcesAt);
    if (raw == null || raw.isEmpty) return const {};
    final Object? parsed;
    try {
      parsed = jsonDecode(raw);
    } on FormatException {
      return const {}; // prefs hỏng -> coi như chưa có dấu, đừng làm sập app
    }
    if (parsed is! Map) return const {};
    return {
      for (final e in parsed.entries)
        if (_stamp(e.value) > 0) '${e.key}': _stamp(e.value),
    };
  }

  Future<void> _writeHidden(Set<String> ids, Map<String, int> stamps) async {
    await _sp.setStringList(_kHiddenSources, ids.toList()..sort());
    // Chỉ giữ dấu của id còn nghĩa lý: id đang giấu, hoặc id từng giấu rồi hiện
    // lại (bia mộ — thứ giữ cho lượt hiện lại thắng máy kia).
    await _sp.setString(
      _kHiddenSourcesAt,
      jsonEncode({
        for (final id in (stamps.keys.toList()..sort()))
          if (stamps[id]! > 0) id: stamps[id]!,
      }),
    );
    // Mọi đường ghi (bấm công tắc lẫn trộn từ đồng bộ) đều đi qua đây, nên đây
    // là chỗ duy nhất phải bắn tín hiệu.
    activeSourcesRevision.value++;
  }

  /// Ghi đè danh sách giấu (dùng khi phục hồi sao lưu kèm cài đặt).
  ///
  /// Đóng dấu thời gian cho mọi id — không có dấu thì lần nhập/đồng bộ sau sẽ
  /// lôi nguyên trạng thái cũ trở lại.
  Future<void> setHiddenSources(
    Iterable<String> ids, [
    Map<String, int> stamps = const {},
  ]) async {
    final clean = ids.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
    final now = DateTime.now().millisecondsSinceEpoch;
    await _writeHidden(clean, {
      for (final id in {...clean, ...hiddenSourcesAt.keys})
        id: (stamps[id] ?? 0) > 0 ? stamps[id]! : now,
    });
  }

  /// Trộn danh sách giấu từ gói sao lưu của máy khác. Trả về **số nguồn đổi
  /// trạng thái**.
  ///
  /// Trộn theo dấu thời gian **từng id**, không phải cả danh sách: hai máy giấu
  /// hai nguồn khác nhau thì giữ cả hai, còn giấu/hiện cùng một nguồn thì bên ra
  /// tay sau thắng. Hoà (cả hai cùng chưa có dấu — file của bản app cũ) thì
  /// *giấu* thắng: bên kia biết feed đã chết, máy này chỉ là chưa nghe tin.
  Future<int> mergeHiddenSources(Map<String, dynamic> data) async {
    final rawIds = data['hiddenSources'];
    if (rawIds is! List) return 0;
    final remote = rawIds
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    final rawAt = data['hiddenSourcesAt'];
    final remoteAt = <String, int>{
      if (rawAt is Map)
        for (final e in rawAt.entries)
          if (_stamp(e.value) > 0) '${e.key}': _stamp(e.value),
    };

    final local = hiddenSources;
    final localAt = hiddenSourcesAt;
    final ids = {...local, ...remote, ...localAt.keys, ...remoteAt.keys};

    final merged = <String>{};
    final mergedAt = <String, int>{};
    var changed = 0;
    for (final id in ids) {
      final lAt = localAt[id] ?? 0;
      final rAt = remoteAt[id] ?? 0;
      final lHidden = local.contains(id);
      final rHidden = remote.contains(id);
      final takeRemote = rAt > lAt || (rAt == lAt && rHidden);
      final hidden = takeRemote ? rHidden : lHidden;
      if (hidden) merged.add(id);
      final at = takeRemote ? rAt : lAt;
      if (at > 0) mergedAt[id] = at;
      if (hidden != lHidden) changed++;
    }
    if (changed == 0 && mergedAt.length == localAt.length) return 0;
    await _writeHidden(merged, mergedAt);
    return changed;
  }

  static int _stamp(Object? v) => switch (v) {
    final int v => v,
    final num v => v.toInt(),
    final String v => int.tryParse(v) ?? 0,
    _ => 0,
  };

  /// Các nguồn hiện ra ở màn chọn nguồn. Nguồn đang dùng luôn có mặt kể cả khi
  /// nằm trong danh sách giấu — file sao lưu từ máy khác có thể giấu đúng nguồn
  /// máy này đang chạy.
  List<PodcastSource> get visibleSources {
    final hidden = hiddenSources;
    final current = sourceId;
    return [
      for (final s in SourceRegistry.all)
        if (s.id == current || !hidden.contains(s.id)) s,
    ];
  }

  // ----- Tìm kiếm -----

  List<String> get searchHistory =>
      _sp.getStringList(_kSearchHistory) ?? const [];

  Future<void> addSearchTerm(String term) async {
    final current = searchHistory.where((t) => t != term).toList();
    await _sp.setStringList(
      _kSearchHistory,
      [term, ...current].take(20).toList(),
    );
  }

  /// Xoá đúng một từ khoá — gõ nhầm một lần thì không phải dọn sạch cả lịch sử.
  Future<void> removeSearchTerm(String term) async {
    final items = searchHistory;
    if (!items.contains(term)) return;
    await _sp.setStringList(
      _kSearchHistory,
      items.where((t) => t != term).toList(),
    );
  }

  Future<void> clearSearchHistory() => _sp.remove(_kSearchHistory);

  // ----- Phát lại -----

  double get playbackSpeed => _sp.getDouble(_kPlaybackSpeed) ?? 1.0;

  Future<void> setPlaybackSpeed(double speed) =>
      _sp.setDouble(_kPlaybackSpeed, speed);

  /// Vị trí phát đã lưu để resume: {podcastId, episodeIndex, positionMs}.
  Map<String, dynamic>? get resumeState {
    final raw = _sp.getString(_kResume);
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {
      return null;
    }
  }

  Future<void> setResumeState(Map<String, dynamic> state) =>
      _sp.setString(_kResume, jsonEncode(state));

  Future<void> clearResumeState() => _sp.remove(_kResume);

  // ----- Thư viện: kênh/tập đã lưu + lịch sử đang nghe -----

  List<String> get savedChannelIds => _sp.getStringList(_kSavedChannels) ?? [];

  Future<void> setSavedChannels(List<String> ids) =>
      _sp.setStringList(_kSavedChannels, ids);

  List<SavedEpisode> get savedEpisodes {
    final raw = _sp.getString(_kSavedEpisodes);
    if (raw == null) return [];
    try {
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      return list.map(SavedEpisode.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> setSavedEpisodes(List<SavedEpisode> list) => _sp.setString(
    _kSavedEpisodes,
    jsonEncode(list.map((e) => e.toJson()).toList()),
  );

  /// Mốc "đã thấy tới đâu" của từng kênh đã lưu — nền của huy hiệu "N tập mới".
  Map<String, ChannelMark> get channelMarks {
    final raw = _sp.getString(_kChannelMarks);
    if (raw == null) return {};
    try {
      final map = jsonDecode(raw) as Map;
      return {
        for (final e in map.entries)
          if (e.value is Map)
            '${e.key}': ChannelMark.fromJson(
              (e.value as Map).cast<String, dynamic>(),
            ),
      };
    } catch (_) {
      return {}; // dữ liệu hỏng -> bỏ, dựng lại mốc từ lượt hỏi sau
    }
  }

  Future<void> setChannelMarks(Map<String, ChannelMark> marks) => _sp.setString(
    _kChannelMarks,
    jsonEncode({for (final e in marks.entries) e.key: e.value.toJson()}),
  );

  List<ListenEntry> get listenHistory {
    final raw = _sp.getString(_kListenHistory);
    if (raw == null) return [];
    try {
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      return list.map(ListenEntry.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> setListenHistory(List<ListenEntry> list) => _sp.setString(
    _kListenHistory,
    jsonEncode(list.map((e) => e.toJson()).toList()),
  );

  // ----- Tập đã tải (offline) -----

  List<DownloadedEpisode> get downloadedEpisodes {
    final raw = _sp.getString(_kDownloadedEpisodes);
    if (raw == null) return [];
    try {
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      return list.map(DownloadedEpisode.fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> setDownloadedEpisodes(List<DownloadedEpisode> list) =>
      _sp.setString(
        _kDownloadedEpisodes,
        jsonEncode(list.map((e) => e.toJson()).toList()),
      );
}
