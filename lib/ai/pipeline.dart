/// Orchestrates the full analysis of a trip: thumbnails → quality (isolate) →
/// faces (ML Kit) → scores → duplicate groups.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/photo_analysis.dart';
import 'duplicate_grouper.dart';
import 'face_analyzer.dart';
import 'photo_scorer.dart';
import 'quality_analyzer.dart';

/// Longest side of the thumbnail used for analysis.
const int kThumbnailSize = 720;

class PipelineProgress {
  const PipelineProgress(this.done, this.total, {this.lastThumbnail});
  final int done;
  final int total;
  final Uint8List? lastThumbnail;
  double get fraction => total == 0 ? 1 : done / total;
}

class AnalysisResult {
  AnalysisResult({
    required this.photos,
    required this.assets,
    required this.groupCount,
    required this.skipped,
  });

  final List<PhotoAnalysis> photos;
  final Map<String, AssetEntity> assets;
  final int groupCount;

  /// Photos that couldn't be read (e.g. iCloud-only originals without thumbnail).
  final int skipped;

  /// Skipped = a better similar shot exists, or blurry, or eyes closed.
  /// (Dark/overexposed photos stay in the ranking: they're just scored lower,
  /// since night and sunset shots can be intentional.)
  static bool isSkipped(PhotoAnalysis p) =>
      !p.isBestInGroup ||
      p.scores.flags.contains(PhotoFlag.blurry) ||
      p.scores.flags.contains(PhotoFlag.eyesClosed);

  /// Group-best, non-skipped photos ranked for [useCase].
  List<PhotoAnalysis> ranked(UseCase useCase) {
    return photos.where((p) => !isSkipped(p)).toList()
      ..sort((a, b) =>
          b.scores.forUseCase(useCase).compareTo(a.scores.forUseCase(useCase)));
  }

  /// Photos Pick suggests skipping, worst first.
  List<PhotoAnalysis> rejected() {
    return photos.where(isSkipped).toList()
      ..sort((a, b) => a.scores.overall.compareTo(b.scores.overall));
  }

  List<PhotoAnalysis> similarTo(PhotoAnalysis photo) => photos
      .where((p) => p.groupId == photo.groupId && p.id != photo.id)
      .toList()
    ..sort((a, b) => b.scores.overall.compareTo(a.scores.overall));
}

class AnalysisPipeline {
  AnalysisPipeline({
    this.scorer = const PhotoScorer(),
    this.grouper = const DuplicateGrouper(),
  });

  final PhotoScorer scorer;
  final DuplicateGrouper grouper;
  bool _cancelled = false;

  void cancel() => _cancelled = true;

  /// Analyses [assets], reporting progress through [onProgress].
  Future<AnalysisResult> run(
    List<AssetEntity> assets, {
    void Function(PipelineProgress)? onProgress,
  }) async {
    _cancelled = false;
    final faceAnalyzer = FaceAnalyzer();
    final tmpDir = await getTemporaryDirectory();
    final faceInput = File('${tmpDir.path}/pick_face_input.jpg');

    final photos = <PhotoAnalysis>[];
    final byId = <String, AssetEntity>{};
    var skipped = 0;

    try {
      for (var i = 0; i < assets.length; i++) {
        if (_cancelled) break;
        final asset = assets[i];
        Uint8List? thumb;
        try {
          thumb = await _thumbnail(asset);
          if (thumb == null) {
            skipped++;
            continue;
          }

          final quality = await compute(analyzeImageBytes, thumb);
          if (quality == null) {
            skipped++;
            continue;
          }

          await faceInput.writeAsBytes(thumb, flush: true);
          final faces = await faceAnalyzer.analyzeFile(faceInput.path);

          final w = asset.orientatedWidth;
          final h = asset.orientatedHeight;
          photos.add(PhotoAnalysis(
            id: asset.id,
            takenAt: asset.createDateTime,
            width: w,
            height: h,
            quality: quality,
            faces: faces,
            scores: scorer.score(
                quality: quality, faces: faces, width: w, height: h),
          ));
          byId[asset.id] = asset;
        } catch (e, st) {
          debugPrint('Pick: failed to analyse ${asset.id}: $e\n$st');
          skipped++;
        } finally {
          onProgress?.call(
              PipelineProgress(i + 1, assets.length, lastThumbnail: thumb));
        }
      }
    } finally {
      await faceAnalyzer.dispose();
      if (await faceInput.exists()) await faceInput.delete();
    }

    final groups = grouper.group(photos);
    return AnalysisResult(
      photos: photos,
      assets: byId,
      groupCount: groups,
      skipped: skipped,
    );
  }

  /// Thumbnail with the longest side = [kThumbnailSize], keeping aspect ratio.
  Future<Uint8List?> _thumbnail(AssetEntity asset) {
    final w = math.max(1, asset.orientatedWidth);
    final h = math.max(1, asset.orientatedHeight);
    final scale = kThumbnailSize / math.max(w, h);
    final size = scale >= 1
        ? ThumbnailSize(w, h)
        : ThumbnailSize((w * scale).round(), (h * scale).round());
    return asset.thumbnailDataWithSize(size, quality: 90);
  }
}
