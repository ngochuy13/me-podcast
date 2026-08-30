import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:me_podcast/services/backup.dart';
import 'package:me_podcast/services/prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Tạo một "máy" riêng (reset mock) để mỗi Prefs độc lập như thiết bị khác.
  Future<Prefs> fakeDevice() async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    return Prefs.load();
  }

  setUp(() {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
  });

  test('round-trip: export rồi nhập lại giữ nguyên dữ liệu', () async {
    final p = await fakeDevice();
    await p.setSavedChannels(['c1', 'c2']);
    await p.addSearchTerm('tin tức');
    p.setPlaybackSpeed(1.5);

    final json = BackupService(p).exportJson();
    final decoded = jsonDecode(json);
    expect(decoded['format'], 'me-podcast');
    expect(decoded['savedChannels'], contains('c1'));

    // Nhập vào một Prefs mới (mô phỏng máy khác).
    final p2 = await fakeDevice();
    final report = await BackupService(
      p2,
    ).import(decoded.cast<String, dynamic>(), restoreSettings: true);
    expect(p2.savedChannelIds, containsAll(['c1', 'c2']));
    expect(p2.playbackSpeed, 1.5);
    expect(p2.searchHistory, contains('tin tức'));
    expect(report.channelsAdded, 2);
  });

  test('import #trộn# không đè mất dữ liệu sẵn có', () async {
    final p = await fakeDevice();
    await p.setSavedChannels(['local']);

    final backup = await fakeDevice();
    await backup.setSavedChannels(['other']);
    final data = BackupService(backup).exportJson();
    final decoded = jsonDecode(data) as Map<String, dynamic>;

    final report = await BackupService(p).import(decoded);
    expect(p.savedChannelIds, containsAll(['local', 'other']));
    expect(report.channelsAdded, 1);
  });

  test('decode báo lỗi nếu không phải file sao lưu', () {
    expect(
      () => BackupService.decode('{"foo":1}'),
      throwsA(isA<BackupFormatException>()),
    );
  });
}
