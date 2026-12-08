/// Data models for photo analysis. Pure Dart: no Flutter or gallery imports,
/// so they can be used inside isolates and unit tests.
library;

/// Raw pixel measurements of one photo (see docs/04-ai-pipeline.md).
class QualityMetrics {
  const QualityMetrics({
    required this.lapVarGlobal,
    required this.lapVarMaxTile,
    required this.meanLuma,
    required this.stdLuma,
    required this.highlightClip,
    required this.shadowClip,
    required this.colorfulness,
    required this.dHash,
    this.colorCast = 0,
    this.tilt = 0,
  });

  /// Variance of the Laplacian over the whole image (in 0-255 units squared).
  final double lapVarGlobal;

  /// Highest Laplacian variance among the 4x4 tiles: "is anything in focus".
  final double lapVarMaxTile;

  /// Mean brightness, 0..1.
  final double meanLuma;

  /// Standard deviation of brightness, 0..~0.5.
  final double stdLuma;

  /// Fraction of pixels with luma > 0.97.
  final double highlightClip;

  /// Fraction of pixels with luma < 0.03.
  final double shadowClip;

  /// Hasler & Süsstrunk colorfulness, 0..~150.
  final double colorfulness;

  /// 64-bit perceptual difference hash.
  final int dHash;

  /// Average red minus blue over the mid-tones, -1..1: above 0 looks too
  /// warm (yellow/orange), below 0 too cool (blue). Drives the Warmth tip.
  final double colorCast;

  /// Degrees the photo's longest nearly level line (horizon, sea, table) is
  /// off level; positive = turned clockwise. 0 when there is none to measure.
  final double tilt;
}

/// Face measurements from ML Kit.
class FaceMetrics {
  const FaceMetrics({
    required this.count,
    required this.eyesOpen,
    required this.smile,
  });

  static const none = FaceMetrics(count: 0, eyesOpen: 1, smile: 0);

  /// Number of faces that matter (background faces excluded).
  final int count;

  /// Lowest eye-open probability among the faces that matter, 0..1.
  final double eyesOpen;

  /// Average smile probability, 0..1.
  final double smile;

  bool get hasFaces => count > 0;
}

/// One face that matters in a photo (background faces excluded), in the
/// pixels of the 720 px analysis thumbnail. Used to find people.
class FaceBox {
  const FaceBox({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.landmarks,
  });

  final double left;
  final double top;
  final double width;
  final double height;

  /// Two eyes, nose base and two mouth corners as x,y pairs (10 numbers), in
  /// any left/right order; null when ML Kit didn't find them all.
  final List<double>? landmarks;

  double get area => width * height;
}

enum UseCase {
  best('Best'),
  social('Social'),
  wallpaper('Wallpaper'),
  print('Print / Frame');

  const UseCase(this.label);
  final String label;
}

enum PhotoFlag {
  blurry('Blurry'),
  tooDark('Too dark'),
  overexposed('Overexposed'),
  eyesClosed('Eyes closed');

  const PhotoFlag(this.label);
  final String label;
}

/// 0..1 scores derived from the raw metrics by PhotoScorer.
class PhotoScores {
  const PhotoScores({
    required this.sharpness,
    required this.exposure,
    required this.contrast,
    required this.colorful,
    required this.faces,
    required this.overall,
    required this.useCases,
    required this.flags,
  });

  final double sharpness;
  final double exposure;
  final double contrast;
  final double colorful;

  /// Null when the photo has no faces.
  final double? faces;
  final double overall;
  final Map<UseCase, double> useCases;
  final Set<PhotoFlag> flags;

  double forUseCase(UseCase u) => useCases[u] ?? overall;
}

/// Everything Pick knows about one photo.
class PhotoAnalysis {
  PhotoAnalysis({
    required this.id,
    required this.takenAt,
    required this.width,
    required this.height,
    required this.quality,
    required this.faces,
    required this.scores,
    this.faceBoxes = const [],
  });

  final String id;
  final DateTime takenAt;

  /// Orientation-corrected size of the original photo.
  final int width;
  final int height;
  final QualityMetrics quality;
  final FaceMetrics faces;
  final PhotoScores scores;

  /// The faces that matter, for finding people.
  final List<FaceBox> faceBoxes;

  /// Duplicate/burst group this photo belongs to (set by DuplicateGrouper).
  int groupId = -1;

  /// True for the highest-scoring photo of its group.
  bool isBestInGroup = true;

  double get megapixels => width * height / 1e6;
}
