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

/// Crop shapes for where the photo is going.
enum CropShape {
  original('Original'),
  insta('4:5 Instagram'),
  story('9:16 Story'),
  square('1:1 Square'),
  print('4×6 Print');

  const CropShape(this.label);
  final String label;

  /// Width / height for a photo of [w]×[h], or null to keep its shape.
  /// Prints follow the photo: 3:2 for landscape, 2:3 for portrait.
  double? ratioFor(int w, int h) => switch (this) {
        CropShape.original => null,
        CropShape.insta => 4 / 5,
        CropShape.story => 9 / 16,
        CropShape.square => 1,
        CropShape.print => w >= h ? 3 / 2 : 2 / 3,
      };
}

/// Where a face is, as fractions (0..1) of the photo's width and height.
class FaceArea {
  const FaceArea(this.left, this.top, this.right, this.bottom);
  final double left, top, right, bottom;
}

/// Rotation and crop. [rotate] is in degrees, positive = clockwise.
class Geometry {
  const Geometry({this.rotate = 0, this.crop = CropShape.original});

  static const none = Geometry();

  final double rotate;
  final CropShape crop;

  bool get isNone => rotate == 0 && crop == CropShape.original;
}

/// How much a [w]×[h] photo turned by [degrees] must shrink (same shape) so
/// no empty corners show.
double straightenScale(int w, int h, double degrees) {
  final a = degrees.abs() * math.pi / 180;
  final c = math.cos(a), s = math.sin(a);
  return math.min(w / (w * c + h * s), h / (w * s + h * c));
}

/// Rotates and crops interleaved RGB bytes. The crop is centred on [faces]
/// when there are any, so people stay in the frame.
({Uint8List rgb, int width, int height}) applyGeometry(
    Uint8List rgb, int w, int h, Geometry g,
    {List<FaceArea> faces = const []}) {
  if (g.isNone) return (rgb: rgb, width: w, height: h);
  final theta = g.rotate * math.pi / 180;
  final cos = math.cos(theta), sin = math.sin(theta);

  // The straightened area, then the crop shape inside it.
  final k = straightenScale(w, h, g.rotate);
  final areaW = w * k, areaH = h * k;
  final ratio = g.crop.ratioFor(w, h);
  var cw = areaW, ch = areaH;
  if (ratio != null) {
    if (areaW / areaH > ratio) {
      cw = areaH * ratio;
    } else {
      ch = areaW / ratio;
    }
  }

  // Centre on the faces (turned with the photo), but stay inside the area.
  var ox = 0.0, oy = 0.0;
  if (faces.isNotEmpty) {
    var l = 1.0, t = 1.0, r = 0.0, b = 0.0;
    for (final f in faces) {
      l = math.min(l, f.left);
      t = math.min(t, f.top);
      r = math.max(r, f.right);
      b = math.max(b, f.bottom);
    }
    final fx = ((l + r) / 2 - 0.5) * w, fy = ((t + b) / 2 - 0.5) * h;
    ox = (cos * fx - sin * fy).clamp(-(areaW - cw) / 2, (areaW - cw) / 2);
    oy = (sin * fx + cos * fy).clamp(-(areaH - ch) / 2, (areaH - ch) / 2);
  }

  final outW = math.max(1, cw.round()), outH = math.max(1, ch.round());
  final out = Uint8List(outW * outH * 3);

  if (g.rotate == 0) {
    // Crop only: copy the rows.
    final x0 = (w / 2 + ox - outW / 2).round().clamp(0, w - outW);
    final y0 = (h / 2 + oy - outH / 2).round().clamp(0, h - outH);
    for (var y = 0; y < outH; y++) {
      final from = ((y0 + y) * w + x0) * 3;
      out.setRange(y * outW * 3, (y + 1) * outW * 3, rgb, from);
    }
    return (rgb: out, width: outW, height: outH);
  }

  // Each output pixel, turned back into the photo, sampled bilinearly.
  var o = 0;
  for (var y = 0; y < outH; y++) {
    final v = y + 0.5 - outH / 2 + oy;
    for (var x = 0; x < outW; x++) {
      final u = x + 0.5 - outW / 2 + ox;
      final sx = (cos * u + sin * v + w / 2 - 0.5).clamp(0.0, w - 1.0);
      final sy = (-sin * u + cos * v + h / 2 - 0.5).clamp(0.0, h - 1.0);
      final x0 = sx.floor(), y0 = sy.floor();
      final x1 = math.min(x0 + 1, w - 1), y1 = math.min(y0 + 1, h - 1);
      final fx = sx - x0, fy = sy - y0;
      final i00 = (y0 * w + x0) * 3, i01 = (y0 * w + x1) * 3;
      final i10 = (y1 * w + x0) * 3, i11 = (y1 * w + x1) * 3;
      for (var c = 0; c < 3; c++) {
        final top = rgb[i00 + c] + (rgb[i01 + c] - rgb[i00 + c]) * fx;
        final bot = rgb[i10 + c] + (rgb[i11 + c] - rgb[i10 + c]) * fx;
        out[o++] = (top + (bot - top) * fy).round();
      }
    }
  }
  return (rgb: out, width: outW, height: outH);
}

/// Work for a background isolate: decode, straighten EXIF orientation,
/// shrink to [maxSide], rotate and crop, apply [adjustments], encode as JPEG.
class EditJob {
  const EditJob(this.bytes, this.adjustments,
      {this.geometry = Geometry.none,
      this.faces = const [],
      this.maxSide = 1080,
      this.quality = 90});

  final Uint8List bytes;
  final Adjustments adjustments;
  final Geometry geometry;
  final List<FaceArea> faces;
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
  final shaped = applyGeometry(
    image.getBytes(order: img.ChannelOrder.rgb),
    image.width,
    image.height,
    job.geometry,
    faces: job.faces,
  );
  final edited = applyAdjustments(
      shaped.rgb, shaped.width, shaped.height, job.adjustments);
  final result = img.Image.fromBytes(
    width: shaped.width,
    height: shaped.height,
    bytes: edited.buffer,
    numChannels: 3,
  );
  return img.encodeJpg(result, quality: job.quality);
}
