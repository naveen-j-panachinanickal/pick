/// "Find people": runs after the analysis, on demand. Turns every face that
/// matters into a fingerprint with the SFace model (on the phone, never
/// uploaded) and groups the fingerprints into people.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import 'face_align.dart';
import 'people_grouper.dart';
import 'pipeline.dart';

/// OpenCV Zoo SFace, int8 (Apache 2.0, see docs/09-licences.md).
const String kFaceModelAsset =
    'assets/models/face_recognition_sface_2021dec_int8.onnx';

class FaceEmbedder {
  OrtSession? _session;

  Future<void> open() async {
    _session ??= await OnnxRuntime().createSessionFromAsset(kFaceModelAsset);
  }

  /// Fingerprint of one aligned face (3 x 112 x 112, RGB 0..255).
  Future<List<double>> embed(Float32List chw) async {
    final session = _session!;
    final input =
        await OrtValue.fromList(chw, const [1, 3, kFaceSize, kFaceSize]);
    try {
      final outputs = await session.run({session.inputNames.first: input});
      try {
        final values = await outputs.values.first.asFlattenedList();
        return [for (final v in values) (v as num).toDouble()];
      } finally {
        for (final o in outputs.values) {
          await o.dispose();
        }
      }
    } finally {
      await input.dispose();
    }
  }

  Future<void> close() async {
    await _session?.close();
    _session = null;
  }
}

class PeopleFinder {
  PeopleFinder({this.grouper = const PeopleGrouper()});

  final PeopleGrouper grouper;
  bool _cancelled = false;

  void cancel() => _cancelled = true;

  Future<PeopleResult> run(
    AnalysisResult result, {
    void Function(int done, int total)? onProgress,
  }) async {
    _cancelled = false;
    final withFaces =
        result.photos.where((p) => p.faceBoxes.isNotEmpty).toList();
    final embedder = FaceEmbedder();
    final refs = <FaceRef>[];
    final sw = Stopwatch()..start();
    var errors = 0;

    try {
      await embedder.open();
      for (var i = 0; i < withFaces.length; i++) {
        if (_cancelled) break;
        final photo = withFaces[i];
        try {
          final asset = result.assets[photo.id];
          final thumb =
              asset == null ? null : await thumbnailOf(asset, kThumbnailSize);
          if (thumb == null) continue;
          final aligned = await compute(
            alignFacesInImage,
            FaceAlignJob(thumb, [for (final b in photo.faceBoxes) landmarksFor(b)]),
          );
          for (var j = 0; j < aligned.length; j++) {
            final embedding = await embedder.embed(aligned[j].chw);
            refs.add(FaceRef(
              photoId: photo.id,
              faceIndex: j,
              embedding: embedding,
              area: photo.faceBoxes[j].area,
              avatar: faceAvatarJpeg(aligned[j].rgb),
            ));
          }
        } catch (e) {
          if (errors++ == 0) debugPrint('Pick: people step failed on a photo: $e');
        } finally {
          onProgress?.call(i + 1, withFaces.length);
        }
      }
    } finally {
      await embedder.close();
    }

    final people = grouper.group(
      refs,
      faceCounts: {for (final p in withFaces) p.id: p.faceBoxes.length},
    );
    debugPrint('Pick people: ${refs.length} faces in ${withFaces.length} '
        'photos -> ${people.people.length} people '
        '(${people.visible().length} in 2+ photos) in '
        '${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} s, '
        '$errors errors');
    return people;
  }
}
