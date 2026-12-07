/// On-device face analysis with Google ML Kit.
library;

import 'dart:math' as math;

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../models/photo_analysis.dart';

class FaceAnalyzer {
  FaceAnalyzer()
      : _detector = FaceDetector(
          options: FaceDetectorOptions(
            enableClassification: true, // eyes open + smiling probabilities
            enableLandmarks: true, // eyes, nose, mouth: to align faces for people
            performanceMode: FaceDetectorMode.fast,
            minFaceSize: 0.08,
          ),
        );

  final FaceDetector _detector;

  /// Analyses an image file (the pipeline writes the thumbnail to a temp file).
  Future<FaceResult> analyzeFile(String path) async {
    final faces = await _detector.processImage(InputImage.fromFilePath(path));
    final metrics = summarize(faces
        .map((f) => DetectedFace(
              area: f.boundingBox.width * f.boundingBox.height,
              leftEyeOpen: f.leftEyeOpenProbability,
              rightEyeOpen: f.rightEyeOpenProbability,
              smiling: f.smilingProbability,
            ))
        .toList());
    return FaceResult(metrics, mainFaceBoxes(faces.map(_toBox).toList()));
  }

  static FaceBox _toBox(Face f) {
    const order = [
      FaceLandmarkType.leftEye,
      FaceLandmarkType.rightEye,
      FaceLandmarkType.noseBase,
      FaceLandmarkType.leftMouth,
      FaceLandmarkType.rightMouth,
    ];
    final points = [for (final t in order) f.landmarks[t]?.position];
    final complete = points.every((p) => p != null);
    return FaceBox(
      left: f.boundingBox.left,
      top: f.boundingBox.top,
      width: f.boundingBox.width,
      height: f.boundingBox.height,
      landmarks: complete
          ? [for (final p in points) ...[p!.x.toDouble(), p.y.toDouble()]]
          : null,
    );
  }

  /// The faces that matter: at least 25% of the largest face's area, the
  /// same rule [summarize] uses. Largest first.
  static List<FaceBox> mainFaceBoxes(List<FaceBox> boxes) {
    if (boxes.isEmpty) return const [];
    final largest = boxes.map((b) => b.area).reduce(math.max);
    return boxes.where((b) => b.area >= 0.25 * largest).toList()
      ..sort((a, b) => b.area.compareTo(a.area));
  }

  Future<void> dispose() => _detector.close();

  /// Pure summary logic, kept separate so it is unit-testable.
  static FaceMetrics summarize(List<DetectedFace> faces) {
    if (faces.isEmpty) return FaceMetrics.none;
    final largest =
        faces.map((f) => f.area).reduce((a, b) => a > b ? a : b);
    // Ignore small background faces (strangers in the scene).
    final main = faces.where((f) => f.area >= 0.25 * largest).toList();

    var minEyes = 1.0;
    var smileSum = 0.0;
    var smileCount = 0;
    for (final f in main) {
      final eyes = [f.leftEyeOpen, f.rightEyeOpen].whereType<double>().toList();
      if (eyes.isNotEmpty) {
        final avg = eyes.reduce((a, b) => a + b) / eyes.length;
        minEyes = math.min(minEyes, avg);
      }
      if (f.smiling != null) {
        smileSum += f.smiling!;
        smileCount++;
      }
    }
    return FaceMetrics(
      count: main.length,
      eyesOpen: minEyes,
      smile: smileCount == 0 ? 0.5 : smileSum / smileCount,
    );
  }
}

class FaceResult {
  const FaceResult(this.metrics, this.boxes);

  static const none = FaceResult(FaceMetrics.none, []);

  final FaceMetrics metrics;
  final List<FaceBox> boxes;
}

class DetectedFace {
  const DetectedFace({
    required this.area,
    this.leftEyeOpen,
    this.rightEyeOpen,
    this.smiling,
  });

  final double area;
  final double? leftEyeOpen;
  final double? rightEyeOpen;
  final double? smiling;
}
