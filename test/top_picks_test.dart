import 'package:flutter_test/flutter_test.dart';
import 'package:pick/ai/top_picks.dart';
import 'package:pick/models/photo_analysis.dart';

import 'helpers.dart';

PhotoAnalysis shot(String id, double overall,
        {int dHash = 0, Set<PhotoFlag> flags = const {}}) =>
    PhotoAnalysis(
      id: id,
      takenAt: DateTime(2026, 12, 1),
      width: 4000,
      height: 3000,
      quality: metrics(dHash: dHash),
      faces: FaceMetrics.none,
      scores: PhotoScores(
        sharpness: 1,
        exposure: 1,
        contrast: 1,
        colorful: 1,
        faces: null,
        overall: overall,
        useCases: const {},
        flags: flags,
      ),
    );

/// Hashes far apart from each other (16 bits differ), for i = 0..6.
int far(int i) => 0xFF << (8 * i);

void main() {
  test('keeps the best photos, best first', () {
    final picks = TopPicks(size: 3);
    for (final (i, s) in [0.5, 0.9, 0.2, 0.7, 0.8].indexed) {
      picks.offer(shot('$i', s, dHash: far(i)));
    }
    expect(picks.photos.map((p) => p.id), ['1', '4', '3']);
  });

  test('blurry and eyes-closed photos never get in', () {
    final picks = TopPicks()
      ..offer(shot('blur', 0.9, flags: {PhotoFlag.blurry}))
      ..offer(shot('eyes', 0.9, flags: {PhotoFlag.eyesClosed}))
      ..offer(shot('dark', 0.9, flags: {PhotoFlag.tooDark}));
    expect(picks.photos.map((p) => p.id), ['dark']);
  });

  test('of two near-identical shots only the better one is shown', () {
    final picks = TopPicks()
      ..offer(shot('a', 0.6, dHash: 0x0F))
      ..offer(shot('b', 0.8, dHash: 0x0E)) // 1 bit off: same scene, better
      ..offer(shot('c', 0.7, dHash: 0x0C)); // same scene, worse than b
    expect(picks.photos.map((p) => p.id), ['b']);
  });

  test('tells when the list changed', () {
    final picks = TopPicks(size: 1);
    expect(picks.offer(shot('a', 0.5, dHash: far(0))), isTrue);
    expect(picks.offer(shot('b', 0.4, dHash: far(5))), isFalse);
    expect(picks.offer(shot('c', 0.9, dHash: far(7))), isTrue);
    expect(picks.photos.single.id, 'c');
  });
}
