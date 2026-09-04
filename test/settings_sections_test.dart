import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:me_podcast/pages/settings/library_section.dart';
import 'package:me_podcast/pages/settings/theme_section.dart';
import 'package:me_podcast/services/library/library_store.dart';
import 'package:me_podcast/services/prefs.dart';

/// Hai khối tách ra từ tab "Tài khoản" cũ khi gộp về tab "Cài đặt". Test ở mức
/// widget vì cái đáng hỏng là *hiện đúng gì cho người dùng*, không phải logic.
Future<LibraryStore> _store() async {
  SharedPreferences.resetStatic();
  SharedPreferences.setMockInitialValues({});
  return LibraryStore(await Prefs.load());
}

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  testWidgets(
    'Thư viện: thư viện rỗng thì có lối đi tiếp, không phải bảng số 0',
    (tester) async {
      var explored = 0;
      await _pump(
        tester,
        LibrarySection(library: await _store(), onExplore: () => explored++),
      );
      expect(find.text('Chưa có gì trong thư viện'), findsOneWidget);
      await tester.tap(find.text('Tìm kênh để nghe'));
      expect(explored, 1, reason: 'nút thoát ngõ cụt phải chạy');
    },
  );

  testWidgets('Giao diện: đủ 3 lựa chọn và bấm là báo lên trên', (
    tester,
  ) async {
    final mode = ValueNotifier<ThemeMode?>(null);
    ThemeMode? picked;
    var called = false;
    await _pump(
      tester,
      ThemeSection(
        notifier: mode,
        onChanged: (v) {
          picked = v;
          called = true;
        },
      ),
    );
    expect(find.text('Theo hệ thống'), findsOneWidget);
    expect(find.text('Sáng'), findsOneWidget);
    expect(find.text('Tối'), findsOneWidget);

    await tester.tap(find.text('Tối'));
    expect(called, isTrue);
    expect(picked, ThemeMode.dark);
    mode.dispose();
  });
}
