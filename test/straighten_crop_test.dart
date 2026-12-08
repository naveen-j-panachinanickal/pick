import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pick/ai/horizon.dart';
import 'package:pick/ai/photo_editor.dart';
import 'package:pick/ai/photo_scorer.dart';
import 'package:pick/ai/photo_tips.dart';
import 'package:pick/models/photo_analysis.dart';

import 'helpers.dart';

/// Bright sky over dark sea, the horizon tilted by [degrees] (positive =
/// going down to the right), as luma 0..1.
Float64List horizon(int w, int h, double degrees) {
  final t = math.tan(degrees * math.pi / 180);
  final luma = Float64List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final line = h / 2 + (x - w / 2) * t;
      luma[y * w + x] = y < line ? 0.8 : 0.3;
    }
  }
  return luma;
}

/// The same scene as RGB bytes.
Uint8List horizonRgb(int w, int h, double degrees) {
  final luma = horizon(w, h, degrees);
  final rgb = Uint8List(w * h * 3);
  for (var i = 0; i < luma.length; i++) {
    rgb.fillRange(i * 3, i * 3 + 3, (luma[i] * 255).round());
  }
  return rgb;
}

Float64List lumaOf(Uint8List rgb) => Float64List.fromList(
    [for (var i = 0; i < rgb.length; i += 3) rgb[i] / 255]);

PhotoAnalysis tilted(double tilt) {
  final q = metrics(tilt: tilt);
  return PhotoAnalysis(
    id: 'p',
    takenAt: DateTime(2026),
    width: 4000,
    height: 3000,
    quality: q,
    faces: FaceMetrics.none,
    scores: const PhotoScorer()
        .score(quality: q, faces: FaceMetrics.none, width: 4000, height: 3000),
  );
}

void main() {
  group('tilt', () {
    test('a level horizon reads as level', () {
      expect(detectTilt(horizon(256, 192, 0), 256, 192), 0);
    });

    test('a tilted horizon is measured, both ways', () {
      expect(detectTilt(horizon(256, 192, 3), 256, 192), closeTo(3, 0.3));
      expect(detectTilt(horizon(256, 192, -2), 256, 192), closeTo(-2, 0.3));
    });

    test('no long line means no tilt', () {
      final rnd = math.Random(1);
      final noise =
          Float64List.fromList([for (var i = 0; i < 256 * 192; i++) rnd.nextDouble()]);
      expect(detectTilt(noise, 256, 192), 0);
    });

    test('straighten is suggested only for a noticeable, small tilt', () {
      expect(suggestStraighten(tilted(3)), -3);
      expect(suggestStraighten(tilted(0.5)), isNull);
      expect(suggestStraighten(tilted(0)), isNull);
    });
  });

  group('rotate and crop', () {
    test('straightening levels the horizon', () {
      const w = 256, h = 192;
      final out = applyGeometry(
          horizonRgb(w, h, 3), w, h, const Geometry(rotate: -3));
      final tilt = detectTilt(lumaOf(out.rgb), out.width, out.height);
      expect(tilt.abs(), lessThanOrEqualTo(0.25));
    });

    test('rotating crops in so no empty corners show', () {
      final out = applyGeometry(Uint8List(400 * 300 * 3), 400, 300,
          const Geometry(rotate: 5));
      expect(out.width, lessThan(400));
      expect(out.width / out.height, closeTo(400 / 300, 0.02));
      expect(straightenScale(400, 300, 0), 1);
    });

    test('crop shapes have the right ratio', () {
      for (final c in [CropShape.insta, CropShape.story, CropShape.square]) {
        final out = applyGeometry(
            Uint8List(400 * 300 * 3), 400, 300, Geometry(crop: c));
        expect(out.width / out.height, closeTo(c.ratioFor(400, 300)!, 0.01));
      }
      final print = applyGeometry(
          Uint8List(400 * 300 * 3), 400, 300, const Geometry(crop: CropShape.print));
      expect(print.width / print.height, closeTo(3 / 2, 0.01));
    });

    test('a crop keeps the face in the frame', () {
      // Wide photo, white face area on the far right.
      const w = 400, h = 200;
      final rgb = Uint8List(w * h * 3);
      for (var y = 80; y < 120; y++) {
        for (var x = 340; x < 380; x++) {
          rgb.fillRange((y * w + x) * 3, (y * w + x) * 3 + 3, 255);
        }
      }
      final out = applyGeometry(rgb, w, h, const Geometry(crop: CropShape.square),
          faces: const [FaceArea(0.85, 0.4, 0.95, 0.6)]);
      expect(out.width, 200);
      expect(out.rgb.where((v) => v == 255).length, 40 * 40 * 3);
    });

    test('no geometry leaves the photo as it is', () {
      final rgb = Uint8List.fromList(List.generate(4 * 4 * 3, (i) => i));
      final out = applyGeometry(rgb, 4, 4, Geometry.none);
      expect(out.rgb, rgb);
    });
  });
}
