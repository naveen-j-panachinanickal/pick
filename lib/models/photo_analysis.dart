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
  });

  final String id;
  final DateTime takenAt;

  /// Orientation-corrected size of the original photo.
  final int width;
  final int height;
  final QualityMetrics quality;
  final FaceMetrics faces;
  final PhotoScores scores;

  /// Duplicate/burst group this photo belongs to (set by DuplicateGrouper).
  int groupId = -1;

  /// True for the highest-scoring photo of its group.
  bool isBestInGroup = true;

  double get megapixels => width * height / 1e6;
}
