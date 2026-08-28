import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'podcast/podcast_source.dart';
import 'podcast/source_registry.dart';

/// Lưu/đọc tuỳ chọn người dùng qua [SharedPreferences].
class Prefs {
  Prefs._(this._sp);

  final SharedPreferences _sp;

  static const _kSource = 'podcast_source';
  static const _kSearchHistory = 'search_history';
  static const _kPlaybackSpeed = 'playback_speed';
  static const _kResume = 'resume_episode'; // {podcastId, episodeIndex, position}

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
    await _sp.setStringList(_kSearchHistory, [term, ...current].take(20).toList());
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
}

