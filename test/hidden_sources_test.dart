import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:me_podcast/pages/source_page.dart';
import 'package:me_podcast/services/backup.dart';
import 'package:me_podcast/services/podcast/source_registry.dart';
import 'package:me_podcast/services/prefs.dart';

const _hideTip = 'Ẩn nguồn này khỏi danh sách';
const _showTip = 'Hiện lại nguồn này';

Future<Prefs> _prefs() async {
  SharedPreferences.resetStatic();
  SharedPreferences.setMockInitialValues({});
  return Prefs.load();
}

/// Nguồn là feed ngoài: có feed chết hẳn, có feed đổi địa chỉ rồi không bao giờ
/// trả dữ liệu nữa. Người dùng giấu chúng đi cho gọn — nên hai điều phải đúng
/// tuyệt đối: **giấu được thứ chết**, và **không bao giờ tự nhốt mình** vào một
/// danh sách rỗng hay một nguồn đang dùng mà không thấy đâu.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final a = SourceRegistry.all[0];
  final b = SourceRegistry.all[1];

  group('giấu / hiện lại nguồn', () {
    test('mặc định không giấu gì', () async {
      final p = await _prefs();
      expect(p.hiddenSources, isEmpty);
      expect(p.visibleSources.length, SourceRegistry.all.length);
    });

    test('giấu rồi thì biến khỏi danh sách, hiện lại thì quay về', () async {
      final p = await _prefs();
      await p.setSource(a.id);

      expect(await p.setSourceHidden(b.id, true), isTrue);
      expect(p.visibleSources.map((s) => s.id), isNot(contains(b.id)));

      expect(await p.setSourceHidden(b.id, false), isTrue);
      expect(p.visibleSources.map((s) => s.id), contains(b.id));
    });

    test('giấu hai lần liên tiếp không ghi thêm gì', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      expect(await p.setSourceHidden(b.id, true), isTrue);
      expect(await p.setSourceHidden(b.id, true), isFalse);
      expect(p.hiddenSources, {b.id});
    });

    test('không giấu được nguồn đang dùng', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      expect(await p.setSourceHidden(a.id, true), isFalse);
      expect(p.visibleSources.map((s) => s.id), contains(a.id));
    });

    test('nguồn đang dùng vẫn hiện dù nằm trong danh sách giấu', () async {
      // Xảy ra thật khi phục hồi sao lưu của máy khác: máy đó giấu đúng nguồn
      // máy này đang chạy. Giấu nốt thì hết đường đổi sang nguồn khác.
      final p = await _prefs();
      await p.setSource(a.id);
      await p.setSourceHidden(b.id, true);
      await p.setSource(b.id);
      expect(p.visibleSources.map((s) => s.id), contains(b.id));
    });

    test('luôn còn ít nhất một nguồn hiện ra dù giấu sạch', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      for (final s in SourceRegistry.all) {
        await p.setSourceHidden(s.id, true);
      }
      expect(p.visibleSources.map((s) => s.id), [a.id]);
    });
  });

  group('sao lưu', () {
    test('mang danh sách đã giấu sang máy khác', () async {
      final p1 = await _prefs();
      await p1.setSource(a.id);
      await p1.setSourceHidden(b.id, true);
      final data =
          jsonDecode(BackupService(p1).exportJson()) as Map<String, dynamic>;
      expect(data['hiddenSources'], [b.id]);

      final p2 = await _prefs();
      BackupService(p2).import(data, restoreSettings: true);
      expect(p2.hiddenSources, {b.id});
    });

    test('file cũ không có khoá thì giữ nguyên cái đang có', () async {
      final p = await _prefs();
      await p.setSource(a.id);
      await p.setSourceHidden(b.id, true);
      BackupService(p).import({}, restoreSettings: true);
      expect(p.hiddenSources, {b.id});
    });
  });

  group('màn Nguồn', () {
    Future<Prefs> pump(WidgetTester tester) async {
      final prefs = await _prefs();
      await prefs.setSource(a.id);
      await tester.pumpWidget(
        MaterialApp(
          home: SourcePage(prefs: prefs, current: a, onSwitch: (_) {}),
        ),
      );
      await tester.pumpAndSettle();
      return prefs;
    }

    testWidgets('ẩn một nguồn thì nó rời danh sách, Hoàn tác lấy lại', (
      tester,
    ) async {
      final prefs = await pump(tester);
      expect(find.text(b.label), findsOneWidget);

      await tester.tap(find.byTooltip(_hideTip));
      await tester.pumpAndSettle();
      expect(prefs.hiddenSources, {b.id});
      expect(find.text(b.label), findsNothing);

      // Bấm nhầm nút mắt là chuyện thường — lối về phải nằm ngay đó.
      await tester.tap(find.text('Hoàn tác'));
      await tester.pumpAndSettle();
      expect(prefs.hiddenSources, isEmpty);
      expect(find.text(b.label), findsOneWidget);
    });

    testWidgets('nguồn đang dùng không có nút ẩn', (tester) async {
      await pump(tester);
      // Chỉ nguồn b (không phải nguồn đang dùng) mới có nút ẩn.
      expect(find.byTooltip(_hideTip), findsOneWidget);
    });

    testWidgets('"Xem" mở lại nhóm đã ẩn để hiện từng nguồn', (tester) async {
      final prefs = await pump(tester);
      await tester.tap(find.byTooltip(_hideTip));
      await tester.pumpAndSettle();

      expect(find.text('Đang ẩn 1 nguồn'), findsOneWidget);
      await tester.tap(find.text('Xem'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip(_showTip));
      await tester.pumpAndSettle();
      expect(prefs.hiddenSources, isEmpty);
      expect(find.text('Đang ẩn 1 nguồn'), findsNothing);
    });
  });
}
