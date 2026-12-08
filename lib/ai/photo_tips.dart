/// "Make it great": edit values worth trying on a photo, computed from the
/// measurements the analysis already made, so they cost nothing extra.
/// Values are for Pick's editor (photo_editor.dart); in other editors they
/// are close starting points.
library;

import 'dart:math' as math;

import '../models/photo_analysis.dart';
import 'horizon.dart';
import 'photo_editor.dart';

class PhotoTip {
  const PhotoTip(this.adjustment, this.value, this.reason);

  final Adjustment adjustment;
  final int value;

  /// Plain-language why, e.g. "Light looks flat".
  final String reason;

  String get valueLabel => value > 0 ? '+$value' : '$value';
}

/// Below this size a change isn't worth suggesting.
const int kMinTip = 5;

/// Suggested edits for [photo], most important first.
List<PhotoTip> suggestTips(PhotoAnalysis photo) {
  final q = photo.quality;
  final s = photo.scores;
  final tips = <PhotoTip>[];

  void add(Adjustment a, num value, String reason) {
    final v = value.round().clamp(a.min, a.max);
    if (v.abs() >= kMinTip) tips.add(PhotoTip(a, v, reason));
  }

  // Brightness: move the average part of the way to a normal level (0.48),
  // not all the way: dark night shots and bright beach shots are partly
  // intentional. Inverts photo_editor's gamma curve.
  final mean = q.meanLuma.clamp(0.02, 0.98);
  if (mean < 0.36 || mean > 0.62) {
    final target = mean + (0.48 - mean) * 0.6;
    final gamma = math.log(target) / math.log(mean);
    add(Adjustment.brightness, -math.log(gamma) / math.ln2 * 100,
        mean < 0.36 ? 'Photo is a bit dark' : 'Photo is a bit bright');
  }

  // Highlights: blown-out bright areas, usually the sky.
  if (q.highlightClip > 0.02) {
    add(Adjustment.highlights, -(q.highlightClip * 1000).clamp(15, 60),
        'Bright areas are washed out');
  }

  // Shadows: crushed dark areas, unless the whole photo is a night shot.
  if (q.shadowClip > 0.05 && q.meanLuma > 0.2) {
    add(Adjustment.shadows, (q.shadowClip * 400).clamp(10, 50),
        'Dark areas lose detail');
  }

  // Contrast: halfway towards a lively spread of tones.
  if (q.stdLuma < 0.15) {
    add(Adjustment.contrast, ((0.2 / math.max(q.stdLuma, 0.02)) - 1) * 50,
        'Light looks flat');
  } else if (q.stdLuma > 0.33) {
    add(Adjustment.contrast, ((0.28 / q.stdLuma) - 1) * 100,
        'Light is a bit harsh');
  }

  // Saturation: halfway towards normal colour for dull photos.
  if (q.colorfulness < 22) {
    add(Adjustment.saturation,
        ((35 / math.max(q.colorfulness, 5)) - 1) * 50, 'Colours look dull');
  }

  // Warmth: cancel most of a colour cast. Warm light (sunsets) is often the
  // point, so only a strong warm cast is corrected; a blue cast (shade,
  // indoor light) is corrected sooner.
  if (q.colorCast > 0.12 || q.colorCast < -0.06) {
    add(Adjustment.warmth, -q.colorCast / (2 * kWarmthShift) * 100 * 0.7,
        q.colorCast > 0 ? 'Looks too yellow' : 'Looks too blue');
  }

  // Sharpen: a little soft but not blurry (blurry can't be fixed).
  if (!s.flags.contains(PhotoFlag.blurry) && s.sharpness < 0.5) {
    add(Adjustment.sharpen, 10 + (0.5 - s.sharpness) / 0.25 * 40,
        'A little soft');
  }

  // Strongest changes first.
  tips.sort((a, b) => b.value.abs().compareTo(a.value.abs()));
  return tips;
}

/// Degrees to turn the photo to level it (positive = clockwise), or null
/// when it isn't noticeably tilted or has no line to measure.
double? suggestStraighten(PhotoAnalysis photo) {
  final tilt = photo.quality.tilt;
  if (tilt.abs() < kMinTilt || tilt.abs() > kMaxTilt) return null;
  return -(tilt * 10).round() / 10;
}

/// "-2.5°" style label for a rotation.
String degreesLabel(double d) =>
    '${d > 0 ? '+' : ''}${d.toStringAsFixed(d == d.roundToDouble() ? 0 : 1)}°';

/// The tips as editor values, to open the edit screen with.
Adjustments adjustmentsFor(List<PhotoTip> tips) =>
    Adjustments({for (final t in tips) t.adjustment: t.value});
