import 'dart:typed_data';

import 'package:pick/ai/quality_analyzer.dart';
import 'package:pick/models/photo_analysis.dart';

/// Builds a synthetic frame from a per-pixel colour function (values 0..1).
RgbFrame makeFrame(
    int w, int h, (double, double, double) Function(int x, int y) color) {
  final r = Float64List(w * h), g = Float64List(w * h), b = Float64List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final c = color(x, y);
      final i = y * w + x;
      r[i] = c.$1;
      g[i] = c.$2;
      b[i] = c.$3;
    }
  }
  return RgbFrame(w, h, r, g, b);
}

(double, double, double) gray(double v) => (v, v, v);

QualityMetrics metrics({
  double lapVarGlobal = 400,
  double lapVarMaxTile = 800,
  double meanLuma = 0.48,
  double stdLuma = 0.22,
  double highlightClip = 0,
  double shadowClip = 0,
  double colorfulness = 50,
  int dHash = 0,
  double colorCast = 0,
  double tilt = 0,
}) =>
    QualityMetrics(
      colorCast: colorCast,
      tilt: tilt,
      lapVarGlobal: lapVarGlobal,
      lapVarMaxTile: lapVarMaxTile,
      meanLuma: meanLuma,
      stdLuma: stdLuma,
      highlightClip: highlightClip,
      shadowClip: shadowClip,
      colorfulness: colorfulness,
      dHash: dHash,
    );
