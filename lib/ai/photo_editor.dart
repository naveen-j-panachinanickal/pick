/// Pick's photo editor: the adjustments behind "Make it great". Pure Dart,
/// so it runs in a background isolate and in unit tests. Every value is on
/// the -100..+100 scale phone editors use; the suggestion engine
/// (photo_tips.dart) computes values for exactly this math.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

enum Adjustment {
  brightness('Brightness'),
  contrast('Contrast'),
  highlights('Highlights'),
  shadows('Shadows'),
  saturation('Saturation'),
  warmth('Warmth'),
  sharpen('Sharpen');

  const Adjustment(this.label);
  final String label;

  /// Sharpening only adds; the others go both ways.
  int get min => this == Adjustment.sharpen ? 0 : -100;
  int get max => 100;
}

/// A set of adjustment values, -100..+100 (sharpen 0..100). Missing = 0.
class Adjustments {
  const Adjustments([this.values = const {}]);

  static const none = Adjustments();

  final Map<Adjustment, int> values;

  int operator [](Adjustment a) => values[a] ?? 0;

  bool get isNone => values.values.every((v) => v == 0);

  Adjustments withValue(Adjustment a, int v) =>
      Adjustments({...values, a: v.clamp(a.min, a.max)});

  /// The non-zero values, in editor order.
  List<(Adjustment, int)> get active => [
        for (final a in Adjustment.values)
          if (this[a] != 0) (a, this[a]),
      ];
}

// How strongly one slider step moves the image. Kept as constants so the
// suggestion engine can invert them.

/// Brightness is a gamma curve: v' = v ^ (2 ^ (-brightness / 100)).
double gammaFor(int brightness) => math.pow(2, -brightness / 100).toDouble();

/// Warmth adds this much to red and takes it from blue at ±100.
const double kWarmthShift = 0.08;

/// Shadows/highlights lift or lower their tonal range by up to this at ±100.
const double kToneShift = 0.35;

/// Applies [a] to interleaved RGB bytes (width·height·3). Returns new bytes.
Uint8List applyAdjustments(Uint8List rgb, int width, int height, Adjustments a) {
  final out = Uint8List(rgb.length);
  final gamma = gammaFor(a[Adjustment.brightness]);
  // Brightness as a lookup table: one pow() per level, not per pixel.
  final lut = Float64List(256);
  for (var i = 0; i < 256; i++) {
    lut[i] = math.pow(i / 255, gamma).toDouble();
  }
  final contrast = 1 + a[Adjustment.contrast] / 100;
  final highlights = a[Adjustment.highlights] / 100 * kToneShift;
  final shadows = a[Adjustment.shadows] / 100 * kToneShift;
  final saturation = 1 + a[Adjustment.saturation] / 100;
  final warmth = a[Adjustment.warmth] / 100 * kWarmthShift;

  for (var i = 0; i < rgb.length; i += 3) {
    var r = lut[rgb[i]] + warmth;
    var g = lut[rgb[i + 1]];
    var b = lut[rgb[i + 2]] - warmth;

    final l = 0.299 * r + 0.587 * g + 0.114 * b;
    var tone = 0.0;
    if (l < 0.5) {
      final w = (0.5 - l) / 0.5;
      tone += shadows * w * w;
    } else {
      final w = (l - 0.5) / 0.5;
      tone += highlights * w * w;
    }
    r = (r + tone - 0.5) * contrast + 0.5;
    g = (g + tone - 0.5) * contrast + 0.5;
    b = (b + tone - 0.5) * contrast + 0.5;

    final l2 = 0.299 * r + 0.587 * g + 0.114 * b;
    r = l2 + (r - l2) * saturation;
    g = l2 + (g - l2) * saturation;
    b = l2 + (b - l2) * saturation;

    out[i] = (r * 255).round().clamp(0, 255);
    out[i + 1] = (g * 255).round().clamp(0, 255);
    out[i + 2] = (b * 255).round().clamp(0, 255);
  }

  final sharpen = a[Adjustment.sharpen];
  return sharpen > 0 ? _unsharp(out, width, height, sharpen / 100 * 1.5) : out;
}

/// Unsharp mask with a 3x3 box blur: v + amount·(v − blur).
Uint8List _unsharp(Uint8List rgb, int w, int h, double amount) {
  final out = Uint8List.fromList(rgb);
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      for (var c = 0; c < 3; c++) {
        var sum = 0;
        for (var dy = -1; dy <= 1; dy++) {
          final row = (y + dy) * w;
          for (var dx = -1; dx <= 1; dx++) {
            sum += rgb[(row + x + dx) * 3 + c];
          }
        }
        final i = (y * w + x) * 3 + c;
        final v = rgb[i] + amount * (rgb[i] - sum / 9);
        out[i] = v.round().clamp(0, 255);
      }
    }
  }
  return out;
}

/// Work for a background isolate: decode, straighten EXIF orientation,
/// shrink to [maxSide], apply [adjustments], encode as JPEG.
class EditJob {
  const EditJob(this.bytes, this.adjustments,
      {this.maxSide = 1080, this.quality = 90});

  final Uint8List bytes;
  final Adjustments adjustments;
  final int maxSide;
  final int quality;
}

/// Entry point for `compute()`. Returns null if the image can't be decoded.
Uint8List? renderEdit(EditJob job) {
  final decoded = img.decodeImage(job.bytes);
  if (decoded == null) return null;
  var image = img.bakeOrientation(decoded);
  if (math.max(image.width, image.height) > job.maxSide) {
    image = image.width >= image.height
        ? img.copyResize(image,
            width: job.maxSide, interpolation: img.Interpolation.average)
        : img.copyResize(image,
            height: job.maxSide, interpolation: img.Interpolation.average);
  }
  if (image.numChannels != 3 || image.bitsPerChannel != 8) {
    image = image.convert(numChannels: 3, format: img.Format.uint8);
  }
  final rgb = image.getBytes(order: img.ChannelOrder.rgb);
  final edited =
      applyAdjustments(rgb, image.width, image.height, job.adjustments);
  final result = img.Image.fromBytes(
    width: image.width,
    height: image.height,
    bytes: edited.buffer,
    numChannels: 3,
  );
  return img.encodeJpg(result, quality: job.quality);
}
