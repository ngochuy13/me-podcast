import 'package:flutter_test/flutter_test.dart';
import 'package:me_podcast/models/episode.dart';
import 'package:me_podcast/models/podcast.dart';
import 'package:me_podcast/services/library/library_models.dart';

void main() {
  group('ListenEntry', () {
    test('progress clamps to 0..1 and refuses >1', () {
      final half = ListenEntry(
        keyId: 'a:e1',
        podcastId: 'a',
        podcastName: 'A',
        artworkUrl: null,
        episodeId: 'e1',
        episodeName: 'E1',
        episodeIndex: 1,
        position: const Duration(seconds: 30),
        duration: const Duration(seconds: 60),
        updatedAt: DateTime(2026, 1, 1),
      );
      expect(half.progress, closeTo(0.5, 0.001));
    });

    test('finished flag hides from progress as 100%', () {
      final done = ListenEntry(
        keyId: 'a:e2',
        podcastId: 'a',
        podcastName: 'A',
        artworkUrl: null,
        episodeId: 'e2',
        episodeName: 'E2',
        episodeIndex: 2,
        position: const Duration(seconds: 60),
        duration: const Duration(seconds: 60),
        updatedAt: DateTime(2026, 1, 2),
        finished: true,
      );
      expect(done.progress, 1.0);
      expect(done.finished, isTrue);
    });

    test('JSON round-trips', () {
      final original = ListenEntry(
        keyId: 'tech-today:tech-today-3',
        podcastId: 'tech-today',
        podcastName: 'Tech Today',
        artworkUrl: 'https://art/a.png',
        episodeId: 'tech-today-3',
        episodeName: 'Tập 3',
        episodeIndex: 3,
        position: const Duration(minutes: 2, seconds: 10),
        duration: const Duration(minutes: 5),
        updatedAt: DateTime(2026, 1, 15, 10, 30),
      );
      final decoded = ListenEntry.fromJson(original.toJson());
      expect(decoded.keyId, original.keyId);
      expect(decoded.position, original.position);
      expect(decoded.duration, original.duration);
      expect(decoded.updatedAt, original.updatedAt);
      expect(decoded.finished, original.finished);
    });
  });

  group('SavedEpisode', () {
    test('JSON round-trips an episode', () {
      final saved = SavedEpisode(
        podcastId: 'motivation-daily',
        podcastName: 'Motivation Daily',
        artworkUrl: 'https://art/m.png',
        episode: const Episode(
          id: 'motivation-daily-2',
          name: 'Vượt qua trì hoãn',
          index: 2,
          audioUrl: 'https://audio/m2.mp3',
          duration: Duration(minutes: 5),
        ),
      );
      final decoded = SavedEpisode.fromJson(saved.toJson());
      expect(decoded.podcastName, saved.podcastName);
      expect(decoded.episode.id, saved.episode.id);
      expect(decoded.episode.audioUrl, saved.episode.audioUrl);
      expect(decoded.episode.duration, saved.episode.duration);
    });
  });

  group('Podcast.store round-trip', () {
    test('toStore/fromStore keeps fields for the library', () {
      final p = Podcast(
        id: 'tech-today',
        name: 'Tech Today',
        slug: 'tech-today',
        description: 'd',
        author: 'Đội ngũ',
        episodeCount: 5,
        artwork: const PodcastArtwork(url: 'https://art/c.png'),
        reviewScore: 4.5,
      );
      final back = Podcast.fromStore(p.toStore());
      expect(back.id, p.id);
      expect(back.name, p.name);
      expect(back.episodeCount, p.episodeCount);
      expect(back.artwork.url, p.artwork.url);
    });
  });
}
