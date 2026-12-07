/// Face alignment for the face-recognition model (SFace): moves the eyes,
/// nose and mouth onto a standard 112 x 112 face template with a similarity
/// transform (rotation + scale + shift), the way OpenCV's FaceRecognizerSF
/// does. Pure Dart, so it runs in a background isolate and in unit tests.
library;

import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models/photo_analysis.dart';

/// Side of the aligned face the model expects.
const int kFaceSize = 112;

/// Standard 5-point face template for 112 x 112 (ArcFace / OpenCV SFace):
/// left eye, right eye, nose, left mouth corner, right mouth corner, as seen
/// in the image.
const List<double> kFaceTemplate = [
  38.2946, 51.6963, //
  73.5318, 51.5014,
  56.0252, 71.7366,
  41.5493, 92.3655,
  70.7299, 92.2041,
];

/// x' = a·x − b·y + tx,  y' = b·x + a·y + ty
class Similarity {
  const Similarity(this.a, this.b, this.tx, this.ty);

  final double a;
  final double b;
  final double tx;
  final double ty;

  (double, double) apply(double x, double y) =>
      (a * x - b * y + tx, b * x + a * y + ty);

  /// Maps a point of the output back to the source image.
  (double, double) invert(double u, double v) {
    final k = a * a + b * b;
    final du = u - tx;
    final dv = v - ty;
    return ((a * du + b * dv) / k, (-b * du + a * dv) / k);
  }
}

/// Least-squares similarity transform taking [src] points onto [dst] points
/// (both flat x,y lists of the same length).
Similarity fitSimilarity(List<double> src, List<double> dst) {
  assert(src.length == dst.length && src.length >= 4 && src.length.isEven);
  final n = src.length ~/ 2;
  var msx = 0.0, msy = 0.0, mdx = 0.0, mdy = 0.0;
  for (var i = 0; i < n; i++) {
    msx += src[2 * i];
    msy += src[2 * i + 1];
    mdx += dst[2 * i];
    mdy += dst[2 * i + 1];
  }
  msx /= n;
  msy /= n;
  mdx /= n;
  mdy /= n;

  var numA = 0.0, numB = 0.0, den = 0.0;
  for (var i = 0; i < n; i++) {
    final sx = src[2 * i] - msx, sy = src[2 * i + 1] - msy;
    final dx = dst[2 * i] - mdx, dy = dst[2 * i + 1] - mdy;
    numA += sx * dx + sy * dy;
    numB += sx * dy - sy * dx;
    den += sx * sx + sy * sy;
  }
  if (den == 0) den = 1e-9;
  final a = numA / den;
  final b = numB / den;
  return Similarity(a, b, mdx - (a * msx - b * msy), mdy - (b * msx + a * msy));
}

/// Puts ML Kit's landmarks in template order. ML Kit names eyes and mouth
/// corners from the person's point of view, so sort each pair by x instead.
List<double> orderLandmarks(List<double> l) {
  List<double> byX(int i, int j) => l[2 * i] <= l[2 * j]
      ? [l[2 * i], l[2 * i + 1], l[2 * j], l[2 * j + 1]]
      : [l[2 * j], l[2 * j + 1], l[2 * i], l[2 * i + 1]];
  return [...byX(0, 1), l[4], l[5], ...byX(3, 4)];
}

/// Landmarks to align with: the real ones when ML Kit found them all,
/// otherwise the template placed inside the face box (rough but usable).
List<double> landmarksFor(FaceBox box) {
  final l = box.landmarks;
  if (l != null && l.length == 10) return orderLandmarks(l);
  return [
    for (var i = 0; i < 5; i++) ...[
      box.left + kFaceTemplate[2 * i] / kFaceSize * box.width,
      box.top + kFaceTemplate[2 * i + 1] / kFaceSize * box.height,
    ],
  ];
}

class AlignedFace {
  const AlignedFace(this.chw, this.rgb);

  /// Model input: 3 x 112 x 112 floats, RGB, 0..255 (no normalisation).
  final Float32List chw;

  /// The same face as interleaved RGB bytes, for the person's avatar.
  final Uint8List rgb;
}

/// Aligns one face of an RGB image ([rgb] is width·height·3 bytes).
AlignedFace alignFace(
    Uint8List rgb, int width, int height, List<double> landmarks) {
  final t = fitSimilarity(landmarks, kFaceTemplate);
  const n = kFaceSize * kFaceSize;
  final chw = Float32List(3 * n);
  final out = Uint8List(3 * n);

  double sample(int x, int y, int c) =>
      (x < 0 || y < 0 || x >= width || y >= height)
          ? 0 // black outside the photo, like OpenCV's warpAffine
          : rgb[(y * width + x) * 3 + c].toDouble();

  for (var v = 0; v < kFaceSize; v++) {
    for (var u = 0; u < kFaceSize; u++) {
      final (x, y) = t.invert(u.toDouble(), v.toDouble());
      final x0 = x.floor(), y0 = y.floor();
      final fx = x - x0, fy = y - y0;
      final i = v * kFaceSize + u;
      for (var c = 0; c < 3; c++) {
        final value = sample(x0, y0, c) * (1 - fx) * (1 - fy) +
            sample(x0 + 1, y0, c) * fx * (1 - fy) +
            sample(x0, y0 + 1, c) * (1 - fx) * fy +
            sample(x0 + 1, y0 + 1, c) * fx * fy;
        chw[c * n + i] = value;
        out[i * 3 + c] = value.round().clamp(0, 255);
      }
    }
  }
  return AlignedFace(chw, out);
}

/// Work for one photo, sent to a background isolate.
class FaceAlignJob {
  const FaceAlignJob(this.jpeg, this.landmarks);

  /// The 720 px analysis thumbnail the face boxes were measured on.
  final Uint8List jpeg;

  /// One landmark list (10 numbers, template order) per face.
  final List<List<double>> landmarks;
}

/// Entry point for `compute()`: decode the thumbnail and align every face.
List<AlignedFace> alignFacesInImage(FaceAlignJob job) {
  final decoded = img.decodeImage(job.jpeg);
  if (decoded == null) return const [];
  final rgbImage = decoded.numChannels == 3 && decoded.bitsPerChannel == 8
      ? decoded
      : decoded.convert(numChannels: 3, format: img.Format.uint8);
  final rgb = rgbImage.getBytes(order: img.ChannelOrder.rgb);
  return [
    for (final l in job.landmarks)
      alignFace(rgb, rgbImage.width, rgbImage.height, l),
  ];
}

/// Small JPEG of an aligned face, for the people row.
Uint8List faceAvatarJpeg(Uint8List rgb) {
  final face = img.Image.fromBytes(
    width: kFaceSize,
    height: kFaceSize,
    bytes: rgb.buffer,
    numChannels: 3,
  );
  return img.encodeJpg(face, quality: 85);
}
