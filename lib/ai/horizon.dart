/// Finds a tilted horizon (or any long, nearly level line: sea, table,
/// rooftop) so "Make it great" can suggest straightening the photo.
/// Pure Dart; runs on the 256 px brightness image the analysis already has.
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// Lines are searched within this many degrees of level. A bigger tilt is
/// usually on purpose.
const double kMaxTilt = 10;

/// Smaller tilts aren't noticeable, so they aren't suggested.
const double kMinTilt = 1;

const double _step = 0.25;

/// Brightness step (Sobel, luma 0..1) that counts as an edge.
const double _edge = 0.3;

/// How far the strongest nearly level line is from level, in degrees.
/// Positive: the line goes down to the right (the photo is turned
/// clockwise). Returns 0 when there is no long, clear line to measure.
double detectTilt(Float64List luma, int w, int h) {
  if (w < 16 || h < 16) return 0;

  // Edge pixels of nearly horizontal edges: the brightness changes mostly
  // from top to bottom.
  final xs = <int>[];
  final ys = <int>[];
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final i = y * w + x;
      final gx = (luma[i - w + 1] + 2 * luma[i + 1] + luma[i + w + 1]) -
          (luma[i - w - 1] + 2 * luma[i - 1] + luma[i + w - 1]);
      final gy = (luma[i + w - 1] + 2 * luma[i + w] + luma[i + w + 1]) -
          (luma[i - w - 1] + 2 * luma[i - w] + luma[i - w + 1]);
      if (gy.abs() > _edge && gy.abs() > 3 * gx.abs()) {
        xs.add(x);
        ys.add(y);
      }
    }
  }
  if (xs.length < w ~/ 2) return 0;

  // Hough transform over angles near level: each edge pixel votes for the
  // line through it at each angle. The angle whose best line has the most
  // votes wins.
  final steps = (kMaxTilt / _step).round();
  final pad = (w * math.tan(kMaxTilt * math.pi / 180)).ceil() + 2;
  final bins = h + 2 * pad;
  final acc = Int32List(bins);
  var bestVotes = 0;
  var bestAngle = 0.0;
  for (var s = -steps; s <= steps; s++) {
    final a = s * _step * math.pi / 180;
    final sin = math.sin(a), cos = math.cos(a);
    acc.fillRange(0, bins, 0);
    for (var j = 0; j < xs.length; j++) {
      final rho = (ys[j] * cos - xs[j] * sin).round() + pad;
      acc[rho]++;
    }
    // Edges are about two pixels thick, so count two neighbouring bins.
    var peak = 0;
    for (var b = 0; b < bins - 1; b++) {
      final v = acc[b] + acc[b + 1];
      if (v > peak) peak = v;
    }
    // Prefer level on a tie, so a straight photo reads as straight.
    if (peak > bestVotes || (peak == bestVotes && s.abs() < bestAngle.abs() / _step)) {
      bestVotes = peak;
      bestAngle = s * _step;
    }
  }

  // The line must cross a good part of the photo (votes ≈ 2 per column).
  if (bestVotes < 0.7 * w) return 0;
  return bestAngle;
}
