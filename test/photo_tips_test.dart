import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pick/ai/photo_editor.dart';
import 'package:pick/ai/photo_scorer.dart';
import 'package:pick/ai/photo_tips.dart';
import 'package:pick/models/photo_analysis.dart';

import 'helpers.dart';

PhotoAnalysis photoWith(QualityMetrics q) => PhotoAnalysis(
      id: 'p',
      takenAt: DateTime(2026),
      width: 4000,
      height: 3000,
      quality: q,
      faces: FaceMetrics.none,
      scores: const PhotoScorer()
          .score(quality: q, faces: FaceMetrics.none, width: 4000, height: 3000),
    );

int? tipValue(List<PhotoTip> tips, Adjustment a) {
  for (final t in tips) {
    if (t.adjustment == a) return t.value;
  }
  return null;
}

Uint8List solid(int w, int h, int r, int g, int b) {
  final rgb = Uint8List(w * h * 3);
  for (var i = 0; i < rgb.length; i += 3) {
    rgb[i] = r;
    rgb[i + 1] = g;
    rgb[i + 2] = b;
  }
  return rgb;
}

void main() {
  group('suggestions', () {
    test('a good photo needs nothing', () {
      expect(suggestTips(photoWith(metrics())), isEmpty);
    });

    test('a dark photo gets more brightness', () {
      final tips = suggestTips(photoWith(metrics(meanLuma: 0.2)));
      expect(tipValue(tips, Adjustment.brightness), greaterThan(0));
    });

    test('a bright photo gets less brightness', () {
      final tips = suggestTips(photoWith(metrics(meanLuma: 0.75)));
      expect(tipValue(tips, Adjustment.brightness), lessThan(0));
    });

    test('flat light gets more contrast', () {
      final tips = suggestTips(photoWith(metrics(stdLuma: 0.1)));
      expect(tipValue(tips, Adjustment.contrast), 50);
    });

    test('dull colours get more saturation', () {
      final tips = suggestTips(photoWith(metrics(colorfulness: 10)));
      expect(tipValue(tips, Adjustment.saturation), greaterThan(0));
    });

    test('a strong yellow cast is cooled, a mild warm glow is kept', () {
      expect(
          tipValue(suggestTips(photoWith(metrics(colorCast: 0.2))),
              Adjustment.warmth),
          lessThan(0));
      expect(
          tipValue(suggestTips(photoWith(metrics(colorCast: 0.08))),
              Adjustment.warmth),
          isNull);
    });

    test('blown highlights are pulled down', () {
      final tips = suggestTips(photoWith(metrics(highlightClip: 0.05)));
      expect(tipValue(tips, Adjustment.highlights), lessThan(0));
    });

    test('the suggested brightness really reaches its target', () {
      // Mean 0.2 should move 60% of the way to 0.48, i.e. about 0.37.
      final tips = suggestTips(photoWith(metrics(meanLuma: 0.2)));
      final adj = adjustmentsFor(tips)
          .withValue(Adjustment.contrast, 0)
          .withValue(Adjustment.saturation, 0);
      final out = applyAdjustments(solid(4, 4, 51, 51, 51), 4, 4,
          Adjustments({Adjustment.brightness: adj[Adjustment.brightness]}));
      expect(out[0] / 255, closeTo(0.368, 0.01));
    });
  });

  group('editor', () {
    test('no adjustments leave the photo unchanged', () {
      final rgb = solid(4, 4, 10, 120, 240);
      expect(applyAdjustments(rgb, 4, 4, Adjustments.none), rgb);
    });

    test('warmth adds red and removes blue', () {
      final out = applyAdjustments(solid(2, 2, 128, 128, 128), 2, 2,
          const Adjustments({Adjustment.warmth: 50}));
      expect(out[0], greaterThan(128));
      expect(out[2], lessThan(128));
    });

    test('contrast pushes tones away from the middle', () {
      final dark = applyAdjustments(solid(2, 2, 64, 64, 64), 2, 2,
          const Adjustments({Adjustment.contrast: 50}));
      expect(dark[0], lessThan(64));
    });

    test('saturation -100 turns colour grey', () {
      final out = applyAdjustments(solid(2, 2, 200, 100, 50), 2, 2,
          const Adjustments({Adjustment.saturation: -100}));
      expect(out[0], out[1]);
      expect(out[1], out[2]);
    });

    test('sharpening a flat area changes nothing', () {
      final rgb = solid(5, 5, 90, 90, 90);
      expect(
          applyAdjustments(rgb, 5, 5, const Adjustments({Adjustment.sharpen: 80})),
          rgb);
    });
  });
}
