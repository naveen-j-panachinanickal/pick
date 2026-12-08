/// Orchestrates the full analysis of a trip: thumbnails → quality (isolate) →
/// faces (ML Kit) → scores → duplicate groups.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/photo_analysis.dart';
import 'analysis_cache.dart';
import 'duplicate_grouper.dart';
import 'face_analyzer.dart';
import 'photo_editor.dart';
import 'photo_scorer.dart';
import 'quality_analyzer.dart';
import 'top_picks.dart';

/// Longest side of the thumbnail used for analysis.
const int kThumbnailSize = 720;

class PipelineProgress {
  const PipelineProgress(this.done, this.total,
      {this.lastThumbnail, this.topPicks = const []});
  final int done;
  final int total;
  final Uint8List? lastThumbnail;

  /// The best photos found so far, best first (see [TopPicks]).
  final List<PhotoAnalysis> topPicks;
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
  ///
  /// [kParallelPhotos] photos are in flight at once: while one waits for the
  /// gallery or the face detector, another uses the CPU.
  Future<AnalysisResult> run(
    List<AssetEntity> assets, {
    void Function(PipelineProgress)? onProgress,
  }) async {
    _cancelled = false;
    final faceAnalyzer = FaceAnalyzer();
    final tmpDir = await getTemporaryDirectory();
    final timing = _StageTiming()..wall.start();
    final cache = AnalysisCache(File(
        '${(await getApplicationSupportDirectory()).path}/$kAnalysisCacheFileName'));
    await cache.load();

    final picks = TopPicks(size: kBestSoFar);
    final photos = <PhotoAnalysis>[];
    final byId = <String, AssetEntity>{};
    var skipped = 0;
    var next = 0; // Dart is single-threaded, so the workers share this safely.
    var done = 0;

    Future<void> worker(int slot) async {
      final faceInput = File('${tmpDir.path}/pick_face_input_$slot.jpg');
      try {
        while (!_cancelled) {
          final i = next++;
          if (i >= assets.length) break;
          final asset = assets[i];
          Uint8List? small;
          try {
            final modifiedMs = asset.modifiedDateTime.millisecondsSinceEpoch;
            final remembered = cache.get(asset.id, modifiedMs: modifiedMs);
            PhotoAnalysis? result;
            if (remembered != null) {
              timing.fromCache++;
              result = remembered.toAnalysis(asset.id, scorer);
            } else {
              result = await _analyseOne(
                  asset, faceAnalyzer, faceInput, timing,
                  onSmallThumbnail: (t) => small = t);
              if (result != null) {
                cache.put(
                    asset.id, CachedPhoto.of(result, modifiedMs: modifiedMs));
              }
            }
            if (result == null) {
              skipped++;
            } else {
              photos.add(result);
              picks.offer(result);
              byId[asset.id] = asset;
            }
          } catch (e, st) {
            debugPrint('Pick: failed to analyse ${asset.id}: $e\n$st');
            skipped++;
          } finally {
            done++;
            onProgress?.call(
                PipelineProgress(done, assets.length,
                lastThumbnail: small, topPicks: picks.photos));
          }
        }
      } finally {
        if (await faceInput.exists()) await faceInput.delete();
      }
    }

    try {
      await Future.wait(List.generate(kParallelPhotos, worker));
    } finally {
      await faceAnalyzer.dispose();
      // Saved even when cancelled, so the photos already measured are kept.
      try {
        await cache.save();
      } catch (e) {
        debugPrint('Pick: could not save the analysis cache: $e');
      }
    }

    final groups = grouper.group(photos);
    timing.wall.stop();
    debugPrint(timing.summary(photos.length, skipped));
    return AnalysisResult(
      photos: photos,
      assets: byId,
      groupCount: groups,
      skipped: skipped,
    );
  }

  /// Full analysis of one photo, or null if it can't be read.
  Future<PhotoAnalysis?> _analyseOne(
    AssetEntity asset,
    FaceAnalyzer faceAnalyzer,
    File faceInput,
    _StageTiming timing, {
    required void Function(Uint8List) onSmallThumbnail,
  }) async {
    // 1. Quality metrics from the 720 px thumbnail, shrunk to 256 px in Dart
    //    with pixel averaging. The thresholds are calibrated for exactly this:
    //    a 256 px thumbnail made by the phone looked sharper (JPEG artifacts
    //    read as detail), so 1.1.0's first build flagged no blurry photos.
    //    The same bytes are reused for the face check, so one fetch per photo.
    var sw = Stopwatch()..start();
    final thumb = await _thumbnail(asset, kThumbnailSize, quality: 90);
    timing.thumbnails += sw.elapsedMilliseconds;
    if (thumb == null) return null;
    onSmallThumbnail(thumb);

    sw = Stopwatch()..start();
    final quality = await compute(analyzeImageBytes, thumb);
    timing.quality += sw.elapsedMilliseconds;
    if (quality == null) return null;

    final w = asset.orientatedWidth;
    final h = asset.orientatedHeight;

    // 2. Faces only when the photo is sharp enough to be a candidate: blurry
    //    photos are skipped whatever their faces look like.
    var found = FaceResult.none;
    final firstPass = scorer.score(
        quality: quality, faces: FaceMetrics.none, width: w, height: h);
    if (firstPass.flags.contains(PhotoFlag.blurry)) {
      timing.facesSkipped++;
    } else {
      sw = Stopwatch()..start();
      try {
        await faceInput.writeAsBytes(thumb, flush: true);
        found = await faceAnalyzer.analyzeFile(faceInput.path);
      } catch (e) {
        // A failed face check must never drop the photo: keep it, scored
        // without faces. Log only the first error to keep the log readable.
        if (timing.faceErrors++ == 0) {
          debugPrint('Pick: face check failed (photo kept): $e');
        }
      }
      timing.faces += sw.elapsedMilliseconds;
    }
    final faces = found.metrics;

    return PhotoAnalysis(
      id: asset.id,
      takenAt: asset.createDateTime,
      width: w,
      height: h,
      quality: quality,
      faces: faces,
      faceBoxes: found.boxes,
      scores: faces.hasFaces
          ? scorer.score(quality: quality, faces: faces, width: w, height: h)
          : firstPass,
    );
  }

  Future<Uint8List?> _thumbnail(AssetEntity asset, int longest,
          {required int quality}) =>
      thumbnailOf(asset, longest, quality: quality);
}

/// Thumbnail with the longest side = [longest], keeping aspect ratio.
/// Face boxes are in the pixels of `thumbnailOf(asset, kThumbnailSize)`, so
/// finding people asks for exactly the same thumbnail again.
Future<Uint8List?> thumbnailOf(AssetEntity asset, int longest,
    {int quality = 90}) {
  final w = math.max(1, asset.orientatedWidth);
  final h = math.max(1, asset.orientatedHeight);
  final scale = longest / math.max(w, h);
  final size = scale >= 1
      ? ThumbnailSize(w, h)
      : ThumbnailSize((w * scale).round(), (h * scale).round());
  return asset.thumbnailDataWithSize(size, quality: quality);
}

/// The photo's main faces as fractions of its width and height, for keeping
/// them inside a crop. Face boxes are in `thumbnailOf(asset, kThumbnailSize)`
/// pixels, so this redoes that thumbnail's size sum.
List<FaceArea> faceAreasOf(PhotoAnalysis photo, AssetEntity asset) {
  final w = math.max(1, asset.orientatedWidth);
  final h = math.max(1, asset.orientatedHeight);
  final scale = kThumbnailSize / math.max(w, h);
  final tw = scale >= 1 ? w : (w * scale).round();
  final th = scale >= 1 ? h : (h * scale).round();
  return [
    for (final b in FaceAnalyzer.mainFaceBoxes(photo.faceBoxes))
      FaceArea(b.left / tw, b.top / th, (b.left + b.width) / tw,
          (b.top + b.height) / th),
  ];
}

/// How many of the best photos so far are passed on while analysing.
const int kBestSoFar = 6;

/// How many photos are analysed at the same time.
const int kParallelPhotos = 3;

/// Time spent in each stage, summed over all workers (so the stages can add
/// up to more than the wall-clock time). Printed to the log after each run.
class _StageTiming {
  final wall = Stopwatch();
  int thumbnails = 0;
  int quality = 0;
  int faces = 0;
  int facesSkipped = 0;
  int faceErrors = 0;
  int fromCache = 0;

  String summary(int analysed, int skipped) {
    final secs = wall.elapsedMilliseconds / 1000;
    final perPhoto =
        analysed == 0 ? 0 : wall.elapsedMilliseconds ~/ analysed;
    return 'Pick timing: $analysed photos ($skipped unreadable) in '
        '${secs.toStringAsFixed(1)} s, $perPhoto ms/photo, '
        '$fromCache remembered | busy time: '
        'thumbnails ${thumbnails ~/ 1000} s, quality ${quality ~/ 1000} s, '
        'faces ${faces ~/ 1000} s | face check skipped on $facesSkipped blurry, '
        'failed on $faceErrors';
  }
}
