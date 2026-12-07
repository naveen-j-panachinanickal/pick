/// Turns raw metrics into 0..1 scores, flags and use-case scores.
/// Formulas and thresholds are documented in docs/04-ai-pipeline.md.
library;

import 'dart:math' as math;

import '../models/photo_analysis.dart';

double _clamp01(double v) => v.isNaN ? 0 : v.clamp(0.0, 1.0).toDouble();

class PhotoScorer {
  const PhotoScorer();

  /// Maps a Laplacian variance to 0..1: ~20 → 0 (blurry), ~500 → 1 (sharp).
  static double sharpnessFromVariance(double v) =>
      _clamp01((math.log(v + 1) / math.ln10 - 1.3) / 1.4);

  double sharpness(QualityMetrics q) =>
      0.6 * sharpnessFromVariance(q.lapVarMaxTile) +
      0.4 * sharpnessFromVariance(q.lapVarGlobal);

  double exposure(QualityMetrics q) {
    final dev = (q.meanLuma - 0.48).abs();
    var s = 1 - 2.2 * math.max(0.0, dev - 0.08);
    s -= 3 * q.highlightClip;
    s -= 2 * q.shadowClip;
    return _clamp01(s);
  }

  double contrast(QualityMetrics q) {
    var s = q.stdLuma / 0.2;
    if (q.stdLuma > 0.32) s -= 2 * (q.stdLuma - 0.32);
    return _clamp01(s);
  }

  double colorful(QualityMetrics q) => _clamp01(q.colorfulness / 70);

  double? faceScore(FaceMetrics f) =>
      f.hasFaces ? _clamp01(0.65 * f.eyesOpen + 0.35 * f.smile) : null;

  PhotoScores score({
    required QualityMetrics quality,
    required FaceMetrics faces,
    required int width,
    required int height,
  }) {
    final sharp = sharpness(quality);
    final expo = exposure(quality);
    final contr = contrast(quality);
    final color = colorful(quality);
    final face = faceScore(faces);

    // Weighted average; face weight is redistributed when there are no faces.
    var overall = face == null
        ? (0.35 * sharp + 0.25 * expo + 0.10 * contr + 0.10 * color) / 0.80
        : 0.35 * sharp + 0.25 * expo + 0.10 * contr + 0.10 * color + 0.20 * face;

    final flags = <PhotoFlag>{};
    if (sharp < 0.25) flags.add(PhotoFlag.blurry);
    if (quality.meanLuma < 0.18) flags.add(PhotoFlag.tooDark);
    if (quality.highlightClip > 0.15 || quality.meanLuma > 0.85) {
      flags.add(PhotoFlag.overexposed);
    }
    if (faces.hasFaces && faces.eyesOpen < 0.4) flags.add(PhotoFlag.eyesClosed);

    if (flags.contains(PhotoFlag.eyesClosed)) overall *= 0.6;
    if (flags.contains(PhotoFlag.blurry)) overall *= 0.7;
    overall = _clamp01(overall);

    // Use cases.
    final w = math.max(1, width), h = math.max(1, height);
    final portraitRatio = h / w;
    final portraitFit =
        portraitRatio >= 1.3 ? 1.0 : (portraitRatio >= 1.0 ? 0.6 : 0.35);
    final shortSide = math.min(w, h);
    final res = _clamp01(shortSide / 1080);
    final mp = w * h / 1e6;

    final social = 0.7 * overall + 0.15 * color + 0.15 * (face ?? 0.6);
    final wallpaper =
        (0.5 * overall + 0.2 * color + 0.2 * portraitFit + 0.1 * res) *
            (faces.hasFaces ? 0.7 : 1.0);
    final printScore =
        0.4 * sharp + 0.25 * expo + 0.2 * _clamp01(mp / 12) + 0.15 * overall;

    return PhotoScores(
      sharpness: sharp,
      exposure: expo,
      contrast: contr,
      colorful: color,
      faces: face,
      overall: overall,
      flags: flags,
      useCases: {
        UseCase.best: overall,
        UseCase.social: _clamp01(social),
        UseCase.wallpaper: _clamp01(wallpaper),
        UseCase.print: _clamp01(printScore),
      },
    );
  }
}
