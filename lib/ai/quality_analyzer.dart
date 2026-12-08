/// Pure-Dart pixel analysis: sharpness, exposure, contrast, colorfulness and a
/// perceptual hash. Safe to run inside a background isolate.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models/photo_analysis.dart';
import 'horizon.dart';

/// Longest side the image is downscaled to before measuring.
const int kAnalysisSize = 256;

/// RGB pixels in 0..1, row-major. Decoupled from the `image` package so the
/// math can be unit-tested with synthetic frames.
class RgbFrame {
  RgbFrame(this.width, this.height, this.r, this.g, this.b)
      : assert(r.length == width * height),
        assert(g.length == width * height),
        assert(b.length == width * height);

  final int width;
  final int height;
  final Float64List r;
  final Float64List g;
  final Float64List b;
}

/// Entry point for `compute()`: decode encoded image bytes (JPEG/PNG/...)
/// and measure them. Returns null if the bytes can't be decoded.
QualityMetrics? analyzeImageBytes(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  return analyzeFrame(frameFromImage(decoded));
}

/// Downscale an `image` package image and convert it to an [RgbFrame].
RgbFrame frameFromImage(img.Image source) {
  final img.Image small;
  if (math.max(source.width, source.height) <= kAnalysisSize) {
    small = source;
  } else if (source.width >= source.height) {
    small = img.copyResize(source,
        width: kAnalysisSize, interpolation: img.Interpolation.average);
  } else {
    small = img.copyResize(source,
        height: kAnalysisSize, interpolation: img.Interpolation.average);
  }

  final w = small.width;
  final h = small.height;
  final maxV = small.maxChannelValue.toDouble();
  final r = Float64List(w * h);
  final g = Float64List(w * h);
  final b = Float64List(w * h);
  var i = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = small.getPixel(x, y);
      r[i] = p.r / maxV;
      g[i] = p.g / maxV;
      b[i] = p.b / maxV;
      i++;
    }
  }
  return RgbFrame(w, h, r, g, b);
}

/// Measure all raw quality metrics of a frame.
QualityMetrics analyzeFrame(RgbFrame f) {
  final w = f.width;
  final h = f.height;
  final n = w * h;
  final luma = Float64List(n);

  // Brightness statistics + colorfulness accumulators.
  var sumL = 0.0, sumL2 = 0.0;
  var hi = 0, lo = 0;
  var sumRg = 0.0, sumRg2 = 0.0, sumYb = 0.0, sumYb2 = 0.0;
  var sumCast = 0.0;
  var castCount = 0;
  for (var i = 0; i < n; i++) {
    final r = f.r[i], g = f.g[i], b = f.b[i];
    final l = 0.299 * r + 0.587 * g + 0.114 * b;
    luma[i] = l;
    sumL += l;
    sumL2 += l * l;
    if (l > 0.97) hi++;
    if (l < 0.03) lo++;
    // Colour cast from mid-tones only: very dark or blown pixels say little.
    if (l > 0.15 && l < 0.9) {
      sumCast += r - b;
      castCount++;
    }

    // Hasler & Süsstrunk colorfulness, in 0..255 space.
    final rg = (r - g) * 255;
    final yb = (0.5 * (r + g) - b) * 255;
    sumRg += rg;
    sumRg2 += rg * rg;
    sumYb += yb;
    sumYb2 += yb * yb;
  }
  final meanL = sumL / n;
  final stdL = math.sqrt(math.max(0.0, sumL2 / n - meanL * meanL));
  final meanRg = sumRg / n, meanYb = sumYb / n;
  final varRg = math.max(0.0, sumRg2 / n - meanRg * meanRg);
  final varYb = math.max(0.0, sumYb2 / n - meanYb * meanYb);
  final colorfulness = math.sqrt(varRg + varYb) +
      0.3 * math.sqrt(meanRg * meanRg + meanYb * meanYb);

  final sharp = _laplacianVariance(luma, w, h);

  return QualityMetrics(
    lapVarGlobal: sharp.global,
    lapVarMaxTile: sharp.maxTile,
    meanLuma: meanL,
    stdLuma: stdL,
    highlightClip: hi / n,
    shadowClip: lo / n,
    colorfulness: colorfulness,
    dHash: differenceHash(luma, w, h),
    colorCast: castCount == 0 ? 0 : sumCast / castCount,
    tilt: detectTilt(luma, w, h),
  );
}

/// Variance of the 4-neighbour Laplacian, globally and per tile (4x4 grid).
/// Values are scaled to 0..255 units so the thresholds match the usual
/// OpenCV "variance of Laplacian" rule of thumb.
({double global, double maxTile}) _laplacianVariance(
    Float64List luma, int w, int h) {
  if (w < 3 || h < 3) return (global: 0, maxTile: 0);
  const tiles = 4;
  final tSum = Float64List(tiles * tiles);
  final tSum2 = Float64List(tiles * tiles);
  final tCount = Int32List(tiles * tiles);
  var sum = 0.0, sum2 = 0.0;
  var count = 0;

  for (var y = 1; y < h - 1; y++) {
    final ty = (y * tiles) ~/ h;
    for (var x = 1; x < w - 1; x++) {
      final i = y * w + x;
      final lap = (4 * luma[i] -
              luma[i - 1] -
              luma[i + 1] -
              luma[i - w] -
              luma[i + w]) *
          255;
      sum += lap;
      sum2 += lap * lap;
      count++;
      final t = ty * tiles + (x * tiles) ~/ w;
      tSum[t] += lap;
      tSum2[t] += lap * lap;
      tCount[t]++;
    }
  }

  double variance(double s, double s2, int c) {
    if (c == 0) return 0;
    final m = s / c;
    return math.max(0.0, s2 / c - m * m);
  }

  var maxTile = 0.0;
  for (var t = 0; t < tiles * tiles; t++) {
    maxTile = math.max(maxTile, variance(tSum[t], tSum2[t], tCount[t]));
  }
  return (global: variance(sum, sum2, count), maxTile: maxTile);
}

/// 64-bit difference hash: shrink to 9x8 grayscale, then each bit says
/// whether a pixel is brighter than its right neighbour.
int differenceHash(Float64List luma, int w, int h) {
  const cols = 9, rows = 8;
  final small = Float64List(cols * rows);
  for (var ry = 0; ry < rows; ry++) {
    final y0 = (ry * h) ~/ rows;
    final y1 = math.max(y0 + 1, ((ry + 1) * h) ~/ rows);
    for (var rx = 0; rx < cols; rx++) {
      final x0 = (rx * w) ~/ cols;
      final x1 = math.max(x0 + 1, ((rx + 1) * w) ~/ cols);
      var s = 0.0;
      var c = 0;
      for (var y = y0; y < y1 && y < h; y++) {
        for (var x = x0; x < x1 && x < w; x++) {
          s += luma[y * w + x];
          c++;
        }
      }
      small[ry * cols + rx] = c == 0 ? 0 : s / c;
    }
  }

  var hash = 0;
  var bit = 0;
  for (var ry = 0; ry < rows; ry++) {
    for (var rx = 0; rx < cols - 1; rx++) {
      if (small[ry * cols + rx] > small[ry * cols + rx + 1]) {
        hash |= 1 << bit;
      }
      bit++;
    }
  }
  return hash;
}

/// Number of differing bits between two 64-bit hashes.
int hammingDistance(int a, int b) {
  final x = a ^ b;
  var c = 0;
  for (var i = 0; i < 64; i++) {
    if ((x >> i) & 1 == 1) c++;
  }
  return c;
}
