import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:me_podcast/models/podcast.dart';
import 'package:me_podcast/services/library/library_store.dart';
import 'package:me_podcast/services/new_episodes.dart';
import 'package:me_podcast/services/prefs.dart';

Future<LibraryStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  return LibraryStore(await Prefs.load());
}

Podcast _podcast(String id, {int episodes = 0}) => Podcast(
  id: id,
  name: 'Kênh $id',
  slug: id,
  description: '',
  author: '',
  episodeCount: episodes,
  artwork: const PodcastArtwork(),
);

/// App biết người dùng lưu kênh nào nhưng **không bao giờ tự biết kênh đã ra
/// thêm tập** — phải đi hỏi lại nguồn. Hai điều phải đúng: chỉ báo phần *vừa
/// ra*, và không bao giờ báo bừa khi chưa có mốc để trừ.
void main() {
  group('mốc "đã thấy tới đâu"', () {
    test('lưu kênh lúc đang nhìn thấy nó thì chốt mốc luôn', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x', episodes: 40));
      expect(s.freshEpisodesOf('x'), 0);
    });

    test('chưa có mốc thì không bao giờ báo tập mới', () async {
      // Kênh lưu từ bản cũ (chưa biết số tập) không được phép báo bừa.
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x'));
      expect(s.freshEpisodesOf('x'), 0);
      expect(s.freshCount, 0);
    });

    test('bỏ lưu thì bỏ luôn mốc', () async {
      // Lưu lại kênh sau nửa năm mà giữ mốc cũ là huy hiệu "300 tập mới" —
      // đúng về số học nhưng vô nghĩa với người vừa quay lại.
      final s = await _store();
      final p = _podcast('x', episodes: 40);
      await s.toggleChannelSaved(p);
      await s.noteChannelTotal('x', 45);
      expect(s.freshEpisodesOf('x'), 5);

      await s.toggleChannelSaved(p); // bỏ lưu
      await s.toggleChannelSaved(_podcast('x', episodes: 45)); // lưu lại
      expect(s.freshEpisodesOf('x'), 0);
    });

    test('mốc sống sót qua một lượt nạp lại từ Prefs', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await Prefs.load();
      final s1 = LibraryStore(prefs);
      await s1.toggleChannelSaved(_podcast('x', episodes: 40));
      await s1.noteChannelTotal('x', 43);

      final s2 = LibraryStore(prefs);
      expect(s2.freshEpisodesOf('x'), 3);
    });
  });

  group('ghi kết quả hỏi nguồn', () {
    test('lần đầu biết số tập thì lấy làm mốc, không báo', () async {
      // Không có mốc mà báo thì hoá ra báo cả những tập vốn nằm đó từ trước.
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x'));

      expect(await s.noteChannelTotal('x', 250), isFalse);
      expect(s.freshEpisodesOf('x'), 0);
    });

    test('kênh ra thêm tập thì báo đúng số vừa ra', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x', episodes: 40));
      expect(await s.noteChannelTotal('x', 43), isTrue);
      expect(s.freshEpisodesOf('x'), 3);
    });

    test('hỏi lại mà số không đổi thì thôi', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x', episodes: 40));
      expect(await s.noteChannelTotal('x', 40), isFalse);
      expect(s.freshEpisodesOf('x'), 0);
    });

    test('hỏi hụt (nguồn lỗi) không đụng vào số liệu', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x', episodes: 40));
      await s.noteChannelTotal('x', 43);

      expect(await s.noteChannelTotal('x', 0), isFalse);
      expect(s.freshEpisodesOf('x'), 3); // vẫn còn nguyên
    });

    test('kênh không có id thì bỏ qua', () async {
      final s = await _store();
      expect(await s.noteChannelTotal('', 10), isFalse);
    });

    test('mở kênh ra là tắt huy hiệu, không đợi nghe xong', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x', episodes: 40));
      await s.noteChannelTotal('x', 43);

      await s.markChannelSeen('x');
      expect(s.freshEpisodesOf('x'), 0);
    });

    test('mở kênh chưa có mốc thì không dựng mốc giả', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x'));
      await s.markChannelSeen('x');
      expect(s.freshEpisodesOf('x'), 0);
    });
  });

  group('số đếm cho chấm đỏ', () {
    test('đếm số kênh có tập mới, không phải số tập', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x', episodes: 10));
      await s.toggleChannelSaved(_podcast('y', episodes: 10));
      expect(s.freshCount, 0);

      await s.noteChannelTotal('x', 15); // +5 tập
      await s.noteChannelTotal('y', 11); // +1 tập
      expect(s.freshCount, 2);

      await s.markChannelSeen('x');
      expect(s.freshCount, 1);
    });

    test('kênh đã bỏ lưu không tính vào chấm đỏ', () async {
      final s = await _store();
      final p = _podcast('x', episodes: 10);
      await s.toggleChannelSaved(p);
      await s.noteChannelTotal('x', 15);
      expect(s.freshCount, 1);

      await s.toggleChannelSaved(p);
      expect(s.freshCount, 0);
    });

    test('kho báo cho người nghe mỗi lần đổi', () async {
      // Thanh điều hướng vẽ lại chấm đỏ nhờ tín hiệu này.
      final s = await _store();
      var beats = 0;
      s.addListener(() => beats++);
      await s.toggleChannelSaved(_podcast('x', episodes: 10));
      await s.noteChannelTotal('x', 12);
      expect(beats, 2);
    });
  });

  group('chọn kênh để đi hỏi', () {
    test('bỏ kênh vừa hỏi, giữ kênh đã quá hạn', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x'));
      await s.toggleChannelSaved(_podcast('y'));

      final t0 = DateTime(2026, 1, 1, 12);
      await s.noteChannelTotal('x', 10, now: t0);

      const ttl = Duration(minutes: 30);
      final soon = t0.add(const Duration(minutes: 10));
      expect(s.dueForCheck(ttl: ttl, now: soon), ['y']);

      final later = t0.add(const Duration(minutes: 31));
      expect(s.dueForCheck(ttl: ttl, now: later), containsAll(['x', 'y']));
    });

    test('không hỏi quá số kênh cho phép mỗi lượt', () async {
      final s = await _store();
      for (var i = 0; i < 5; i++) {
        await s.toggleChannelSaved(_podcast('k$i'));
      }
      expect(
        s.dueForCheck(ttl: const Duration(minutes: 30), limit: 2).length,
        2,
      );
    });
  });

  // Lưu kênh là đã đóng dấu giờ hỏi (lúc đó đang nhìn thấy số tập), nên lượt
  // soát ngay sau đó không hỏi lại gì — phải nhảy qua hạn TTL mới có việc.
  group('lượt soát', () {
    final later = DateTime.now().add(const Duration(hours: 1));

    test('hỏi từng kênh rồi báo số kênh vừa ra tập', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x', episodes: 10));
      await s.toggleChannelSaved(_podcast('y', episodes: 20));

      final asked = <String>[];
      final checker = NewEpisodeChecker(
        store: s,
        probe: (id) async {
          asked.add(id);
          return id == 'x' ? 12 : 20;
        },
      );

      expect(await checker.run(now: later), 1);
      expect(asked, containsAll(['x', 'y']));
      expect(s.freshEpisodesOf('x'), 2);
    });

    test('một nguồn chết không làm hỏng cả lượt', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('hong', episodes: 10));
      await s.toggleChannelSaved(_podcast('song', episodes: 10));

      final checker = NewEpisodeChecker(
        store: s,
        probe: (id) async {
          if (id == 'hong') throw Exception('nguồn sập');
          return 13;
        },
      );

      expect(await checker.run(now: later), 1);
      expect(s.freshEpisodesOf('song'), 3);
    });

    test('nguồn treo không giữ cả lượt soát lại', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('treo', episodes: 10));

      final checker = NewEpisodeChecker(
        store: s,
        probe: (_) => Future.delayed(const Duration(seconds: 30), () => 99),
        timeout: const Duration(milliseconds: 20),
      );

      expect(await checker.run(now: later), 0);
      expect(s.freshEpisodesOf('treo'), 0);
    });

    test('lượt sau trong hạn TTL không hỏi lại', () async {
      final s = await _store();
      await s.toggleChannelSaved(_podcast('x', episodes: 10));

      var asked = 0;
      final checker = NewEpisodeChecker(
        store: s,
        probe: (_) async {
          asked++;
          return 10;
        },
      );

      await checker.run(now: later);
      await checker.run(now: later);
      expect(asked, 1);
    });

    test('không hỏi song song quá mức cho phép', () async {
      // Thư viện vài chục kênh, mở tab là bắn hết một lượt — phải có trần.
      final s = await _store();
      for (var i = 0; i < 6; i++) {
        await s.toggleChannelSaved(_podcast('k$i'));
      }

      var live = 0;
      var peak = 0;
      final checker = NewEpisodeChecker(
        store: s,
        probe: (_) async {
          live++;
          peak = peak > live ? peak : live;
          await Future.delayed(const Duration(milliseconds: 5));
          live--;
          return 10;
        },
        concurrency: 2,
      );

      await checker.run();
      expect(peak, lessThanOrEqualTo(2));
    });

    test('thư viện rỗng thì không hỏi gì', () async {
      final s = await _store();
      var asked = 0;
      final checker = NewEpisodeChecker(
        store: s,
        probe: (_) async {
          asked++;
          return 1;
        },
      );
      expect(await checker.run(), 0);
      expect(asked, 0);
    });
  });
}
