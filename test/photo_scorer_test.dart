import 'package:flutter_test/flutter_test.dart';
import 'package:pick/ai/face_analyzer.dart';
import 'package:pick/ai/photo_scorer.dart';
import 'package:pick/models/photo_analysis.dart';

import 'helpers.dart';

void main() {
  const scorer = PhotoScorer();

  test('sharpness curve: ~20 is blurry, ~500 is sharp', () {
    expect(PhotoScorer.sharpnessFromVariance(19), closeTo(0, 0.01));
    expect(PhotoScorer.sharpnessFromVariance(500), closeTo(1, 0.01));
    expect(PhotoScorer.sharpnessFromVariance(100), inExclusiveRange(0.2, 0.8));
  });

  test('well exposed photo gets full exposure score', () {
    expect(scorer.exposure(metrics()), 1);
  });

  test('dark, clipped photo scores low on exposure and is flagged', () {
    final q = metrics(meanLuma: 0.1, shadowClip: 0.3);
    expect(scorer.exposure(q), lessThan(0.3));
    final s = scorer.score(
        quality: q, faces: FaceMetrics.none, width: 4000, height: 3000);
    expect(s.flags, contains(PhotoFlag.tooDark));
  });

  test('blurry photo is flagged and ranks below a sharp one', () {
    final blurry = scorer.score(
        quality: metrics(lapVarGlobal: 10, lapVarMaxTile: 15),
        faces: FaceMetrics.none,
        width: 4000,
        height: 3000);
    final sharp = scorer.score(
        quality: metrics(), faces: FaceMetrics.none, width: 4000, height: 3000);
    expect(blurry.flags, contains(PhotoFlag.blurry));
    expect(sharp.flags, isEmpty);
    expect(sharp.overall, greaterThan(blurry.overall + 0.3));
  });

  test('closed eyes are flagged and penalised', () {
    const open = FaceMetrics(count: 2, eyesOpen: 0.95, smile: 0.8);
    const closed = FaceMetrics(count: 2, eyesOpen: 0.1, smile: 0.8);
    final a = scorer.score(
        quality: metrics(), faces: open, width: 4000, height: 3000);
    final b = scorer.score(
        quality: metrics(), faces: closed, width: 4000, height: 3000);
    expect(b.flags, contains(PhotoFlag.eyesClosed));
    expect(a.overall, greaterThan(b.overall));
  });

  test('portrait landscape shot is a better wallpaper than a landscape one', () {
    final portrait = scorer.score(
        quality: metrics(), faces: FaceMetrics.none, width: 3000, height: 4000);
    final landscape = scorer.score(
        quality: metrics(), faces: FaceMetrics.none, width: 4000, height: 3000);
    expect(portrait.forUseCase(UseCase.wallpaper),
        greaterThan(landscape.forUseCase(UseCase.wallpaper)));
  });

  test('low resolution hurts print score', () {
    final big = scorer.score(
        quality: metrics(), faces: FaceMetrics.none, width: 4000, height: 3000);
    final small = scorer.score(
        quality: metrics(), faces: FaceMetrics.none, width: 800, height: 600);
    expect(big.forUseCase(UseCase.print),
        greaterThan(small.forUseCase(UseCase.print)));
  });

  test('all scores stay within 0..1', () {
    final s = scorer.score(
        quality: metrics(
            lapVarGlobal: 1e6,
            lapVarMaxTile: 1e6,
            meanLuma: 1,
            stdLuma: 0.5,
            highlightClip: 1,
            colorfulness: 500),
        faces: const FaceMetrics(count: 1, eyesOpen: 1, smile: 1),
        width: 1,
        height: 1);
    for (final v in [s.sharpness, s.exposure, s.contrast, s.colorful, s.overall,
        ...s.useCases.values]) {
      expect(v, inInclusiveRange(0, 1));
    }
  });

  group('face summary', () {
    test('small background faces are ignored', () {
      final m = FaceAnalyzer.summarize(const [
        DetectedFace(area: 10000, leftEyeOpen: 0.9, rightEyeOpen: 0.9, smiling: 0.8),
        DetectedFace(area: 500, leftEyeOpen: 0.0, rightEyeOpen: 0.0, smiling: 0.0),
      ]);
      expect(m.count, 1);
      expect(m.eyesOpen, closeTo(0.9, 1e-9));
    });

    test('one person blinking sets eyesOpen for the group', () {
      final m = FaceAnalyzer.summarize(const [
        DetectedFace(area: 10000, leftEyeOpen: 0.9, rightEyeOpen: 0.9),
        DetectedFace(area: 9000, leftEyeOpen: 0.1, rightEyeOpen: 0.2),
      ]);
      expect(m.count, 2);
      expect(m.eyesOpen, closeTo(0.15, 1e-9));
    });

    test('no faces', () {
      expect(FaceAnalyzer.summarize(const []).hasFaces, isFalse);
    });
  });
}
