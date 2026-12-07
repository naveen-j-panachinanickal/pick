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
            performanceMode: FaceDetectorMode.fast,
            minFaceSize: 0.08,
          ),
        );

  final FaceDetector _detector;

  /// Analyses an image file (the pipeline writes the thumbnail to a temp file).
  Future<FaceMetrics> analyzeFile(String path) async {
    final faces = await _detector.processImage(InputImage.fromFilePath(path));
    return summarize(faces
        .map((f) => DetectedFace(
              area: f.boundingBox.width * f.boundingBox.height,
              leftEyeOpen: f.leftEyeOpenProbability,
              rightEyeOpen: f.rightEyeOpenProbability,
              smiling: f.smilingProbability,
            ))
        .toList());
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
