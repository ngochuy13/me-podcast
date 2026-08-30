import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'library/downloaded_episode.dart';
import 'library/library_models.dart';
import 'podcast/podcast_source.dart';
import 'podcast/source_registry.dart';

/// Lưu/đọc tuỳ chọn người dùng qua [SharedPreferences].
class Prefs {
  Prefs._(this._sp);

  final SharedPreferences _sp;

  static const _kSource = 'podcast_source';
  static const _kSearchHistory = 'search_history';
  static const _kHiddenSources = 'hidden_sources';
  static const _kPlaybackSpeed = 'playback_speed';
  static const _kResume =
      'resume_episode'; // {podcastId, episodeIndex, position}

  // Thư viện — chuỗi JSON của mảng.
  static const _kSavedChannels = 'saved_channels'; // [podcastId]
  static const _kSavedEpisodes = 'saved_episodes'; // [SavedEpisode]
  static const _kListenHistory = 'listen_history'; // [ListenEntry]
  static const _kDownloadedEpisodes =
      'downloaded_episodes'; // [DownloadedEpisode]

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

  /// Id các nguồn người dùng đã giấu khỏi màn chọn nguồn.
  ///
  /// Nguồn là feed ngoài: có feed chết hẳn, có feed đổi địa chỉ rồi không bao
  /// giờ trả dữ liệu nữa. Bỏ hẳn khỏi registry thì người khác mất nguồn còn
  /// sống, nên chỉ **giấu khỏi danh sách của máy này** — và luôn hiện lại được.
  Set<String> get hiddenSources =>
      (_sp.getStringList(_kHiddenSources) ?? const []).toSet();

  /// Giấu / hiện lại một nguồn. Trả về `false` khi không có gì đổi.
  ///
  /// Nguồn **đang dùng** không giấu được: giấu xong thì màn chọn nguồn trỏ vào
  /// một dòng không còn ở đó, và người dùng hết đường đổi lại.
  Future<bool> setSourceHidden(String id, bool hidden) async {
    if (hidden && id == sourceId) return false;
    final next = hiddenSources;
    if (hidden ? !next.add(id) : !next.remove(id)) return false;
    await _sp.setStringList(_kHiddenSources, next.toList()..sort());
    return true;
  }

  /// Ghi đè danh sách giấu (dùng khi phục hồi sao lưu).
  Future<void> setHiddenSources(Iterable<String> ids) => _sp.setStringList(
    _kHiddenSources,
    ids.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList()
      ..sort(),
  );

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
