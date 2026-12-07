import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pick/ai/quality_analyzer.dart';

import 'helpers.dart';

void main() {
  group('sharpness', () {
    test('sharp checkerboard beats smooth gradient', () {
      final sharp =
          analyzeFrame(makeFrame(128, 128, (x, y) => gray((x ~/ 2 + y ~/ 2).isEven ? 0.9 : 0.1)));
      final smooth = analyzeFrame(makeFrame(128, 128, (x, y) => gray(x / 128)));
      expect(sharp.lapVarGlobal, greaterThan(1000));
      expect(smooth.lapVarGlobal, lessThan(5));
    });

    test('a small in-focus area is caught by the max tile (bokeh)', () {
      // Detail only in the top-left tile, flat elsewhere.
      final f = analyzeFrame(makeFrame(128, 128, (x, y) {
        if (x < 32 && y < 32) return gray((x + y).isEven ? 0.9 : 0.1);
        return gray(0.5);
      }));
      expect(f.lapVarMaxTile, greaterThan(f.lapVarGlobal * 5));
    });
  });

  group('exposure and colour', () {
    test('black frame is fully in shadow', () {
      final m = analyzeFrame(makeFrame(64, 64, (x, y) => gray(0)));
      expect(m.meanLuma, closeTo(0, 1e-9));
      expect(m.shadowClip, 1);
      expect(m.highlightClip, 0);
    });

    test('white frame is fully clipped', () {
      final m = analyzeFrame(makeFrame(64, 64, (x, y) => gray(1)));
      expect(m.highlightClip, 1);
    });

    test('gray has no colour, red/blue stripes are colourful', () {
      final grayM = analyzeFrame(makeFrame(64, 64, (x, y) => gray(0.5)));
      final vivid = analyzeFrame(makeFrame(
          64, 64, (x, y) => x < 32 ? (1.0, 0.0, 0.0) : (0.0, 0.0, 1.0)));
      expect(grayM.colorfulness, closeTo(0, 1e-6));
      expect(vivid.colorfulness, greaterThan(100));
    });

    test('std of a half black / half white frame is 0.5', () {
      final m = analyzeFrame(makeFrame(64, 64, (x, y) => gray(x < 32 ? 0 : 1)));
      expect(m.stdLuma, closeTo(0.5, 1e-6));
    });
  });

  group('perceptual hash', () {
    (double, double, double) scene(int x, int y) =>
        gray(0.5 + 0.4 * math.sin(x / 9) * math.cos(y / 13));

    test('slightly brighter copy hashes almost the same', () {
      final a = analyzeFrame(makeFrame(128, 96, scene));
      final b = analyzeFrame(makeFrame(128, 96, (x, y) {
        final c = scene(x, y);
        return gray(math.min(1.0, c.$1 + 0.05));
      }));
      expect(hammingDistance(a.dHash, b.dHash), lessThanOrEqualTo(4));
    });

    test('different scene hashes differently', () {
      final a = analyzeFrame(makeFrame(128, 96, (x, y) => gray(x / 128)));
      final b = analyzeFrame(makeFrame(128, 96, (x, y) => gray(1 - x / 128)));
      expect(hammingDistance(a.dHash, b.dHash), greaterThan(40));
    });

    test('hamming distance counts bits, including the sign bit', () {
      expect(hammingDistance(0, 0), 0);
      expect(hammingDistance(0, 7), 3);
      expect(hammingDistance(0, -1), 64);
    });
  });

  test('frameFromImage downsizes to the analysis size', () {
    final image = img.Image(width: 1024, height: 600);
    img.fill(image, color: img.ColorRgb8(200, 100, 50));
    final frame = frameFromImage(image);
    expect(frame.width, kAnalysisSize);
    expect(frame.r.first, closeTo(200 / 255, 0.01));
    expect(frame.b.first, closeTo(50 / 255, 0.01));
  });
}
