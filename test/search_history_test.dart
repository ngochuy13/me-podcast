import 'package:flutter_test/flutter_test.dart';
import 'package:me_podcast/services/prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Prefs> fresh() async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    return Prefs.load();
  }

  test('từ khoá mới lên đầu, không nhân bản', () async {
    final p = await fresh();
    await p.addSearchTerm('podcast tiếng anh');
    await p.addSearchTerm('tin tức');
    await p.addSearchTerm('podcast tiếng anh');
    expect(p.searchHistory.first, 'podcast tiếng anh');
    expect(
      p.searchHistory.where((t) => t == 'podcast tiếng anh').length,
      1,
      reason: 'tìm lại một từ cũ chỉ đẩy nó lên đầu, không thêm dòng thứ hai',
    );
  });

  group('removeSearchTerm', () {
    test('xoá đúng một từ, giữ nguyên phần còn lại', () async {
      final p = await fresh();
      await p.addSearchTerm('a');
      await p.addSearchTerm('b');
      await p.addSearchTerm('c');
      await p.removeSearchTerm('b');
      expect(p.searchHistory, ['c', 'a']);
    });

    test('xoá từ không có trong lịch sử là không làm gì', () async {
      final p = await fresh();
      await p.addSearchTerm('a');
      await p.removeSearchTerm('không tồn tại');
      expect(p.searchHistory, ['a']);
    });
  });
}
