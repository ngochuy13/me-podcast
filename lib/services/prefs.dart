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
