/// Remembers each photo's raw measurements, so a trip opened again is ready
/// at once instead of being analysed from scratch.
///
/// Only raw metrics, face boxes and photo facts are stored, never scores:
/// scores are worked out again on load, so a scoring change in a new version
/// applies to old trips too. Face fingerprints and names are never stored.
/// No new packages: one JSON file in the app's private storage.
library;

import 'dart:convert';
import 'dart:io';

import '../models/photo_analysis.dart';
import 'photo_scorer.dart';

/// Bump when the meaning of a stored measurement changes (for example a new
/// way of measuring blur). An old file is then ignored and rebuilt.
const int kAnalysisCacheVersion = 1;

/// Most photos remembered; the oldest entries are dropped past this.
const int kAnalysisCacheMaxEntries = 20000;

/// Name of the cache file in the app's private storage.
const String kAnalysisCacheFileName = 'analysis_cache.json';

/// Raw measurements of one photo, as remembered between runs.
class CachedPhoto {
  const CachedPhoto({
    required this.modifiedMs,
    required this.takenAt,
    required this.width,
    required this.height,
    required this.quality,
    required this.faces,
    required this.faceBoxes,
  });

  /// The photo's last-modified time when it was measured. A photo edited
  /// since then no longer matches and is measured again.
  final int modifiedMs;
  final DateTime takenAt;
  final int width;
  final int height;
  final QualityMetrics quality;
  final FaceMetrics faces;
  final List<FaceBox> faceBoxes;

  factory CachedPhoto.of(PhotoAnalysis p, {required int modifiedMs}) =>
      CachedPhoto(
        modifiedMs: modifiedMs,
        takenAt: p.takenAt,
        width: p.width,
        height: p.height,
        quality: p.quality,
        faces: p.faces,
        faceBoxes: p.faceBoxes,
      );

  /// The full analysis, with scores worked out fresh by [scorer].
  PhotoAnalysis toAnalysis(String id, PhotoScorer scorer) => PhotoAnalysis(
        id: id,
        takenAt: takenAt,
        width: width,
        height: height,
        quality: quality,
        faces: faces,
        faceBoxes: faceBoxes,
        scores: scorer.score(
            quality: quality, faces: faces, width: width, height: height),
      );

  Map<String, Object?> toJson() => {
        'm': modifiedMs,
        't': takenAt.millisecondsSinceEpoch,
        'w': width,
        'h': height,
        'q': [
          quality.lapVarGlobal,
          quality.lapVarMaxTile,
          quality.meanLuma,
          quality.stdLuma,
          quality.highlightClip,
          quality.shadowClip,
          quality.colorfulness,
          quality.colorCast,
          quality.tilt,
        ],
        // The 64-bit hash as text: JSON numbers can't hold all 64 bits safely.
        'd': quality.dHash.toString(),
        'f': [faces.count, faces.eyesOpen, faces.smile],
        'b': [
          for (final b in faceBoxes)
            {
              'r': [b.left, b.top, b.width, b.height],
              if (b.landmarks != null) 'l': b.landmarks,
            }
        ],
      };

  /// Throws on anything malformed; the caller drops that entry.
  factory CachedPhoto.fromJson(Map<String, Object?> j) {
    double d(Object? v) => (v as num).toDouble();
    final q = (j['q'] as List).map(d).toList();
    final f = j['f'] as List;
    return CachedPhoto(
      modifiedMs: j['m'] as int,
      takenAt: DateTime.fromMillisecondsSinceEpoch(j['t'] as int),
      width: j['w'] as int,
      height: j['h'] as int,
      quality: QualityMetrics(
        lapVarGlobal: q[0],
        lapVarMaxTile: q[1],
        meanLuma: q[2],
        stdLuma: q[3],
        highlightClip: q[4],
        shadowClip: q[5],
        colorfulness: q[6],
        colorCast: q[7],
        tilt: q[8],
        dHash: int.parse(j['d'] as String),
      ),
      faces: FaceMetrics(count: f[0] as int, eyesOpen: d(f[1]), smile: d(f[2])),
      faceBoxes: [
        for (final b in j['b'] as List)
          () {
            final box = b as Map<String, Object?>;
            final r = (box['r'] as List).map(d).toList();
            final l = box['l'] as List?;
            return FaceBox(
              left: r[0],
              top: r[1],
              width: r[2],
              height: r[3],
              landmarks: l?.map(d).toList(),
            );
          }(),
      ],
    );
  }
}

/// The remembered photos, kept in one JSON file.
class AnalysisCache {
  AnalysisCache(this.file);

  /// Where the cache lives, e.g. `<app support>/analysis_cache.json`.
  final File file;
  final Map<String, CachedPhoto> _entries = {};

  int get length => _entries.length;

  /// Reads the file. A missing, unreadable or older-version file just means
  /// an empty cache, and a bad entry is skipped: the cache must never stop
  /// Pick from working.
  Future<void> load() async {
    _entries.clear();
    try {
      if (!await file.exists()) return;
      final json = jsonDecode(await file.readAsString());
      if (json is! Map || json['version'] != kAnalysisCacheVersion) return;
      final photos = json['photos'];
      if (photos is! Map) return;
      for (final e in photos.entries) {
        try {
          _entries[e.key as String] =
              CachedPhoto.fromJson((e.value as Map).cast<String, Object?>());
        } catch (_) {
          // One bad entry: that photo is simply measured again.
        }
      }
    } catch (_) {
      _entries.clear();
    }
  }

  /// The remembered measurements of photo [id], or null if it was never
  /// measured or has been modified since.
  CachedPhoto? get(String id, {required int modifiedMs}) {
    final hit = _entries[id];
    return hit != null && hit.modifiedMs == modifiedMs ? hit : null;
  }

  void put(String id, CachedPhoto photo) {
    _entries.remove(id); // Re-adding moves it to the newest end.
    _entries[id] = photo;
  }

  void remove(String id) => _entries.remove(id);

  /// Writes the file: first to a temporary file, then renamed over the old
  /// one, so a crash mid-write never leaves a half-written cache.
  Future<void> save() async {
    while (_entries.length > kAnalysisCacheMaxEntries) {
      _entries.remove(_entries.keys.first);
    }
    final text = jsonEncode({
      'version': kAnalysisCacheVersion,
      'photos': {for (final e in _entries.entries) e.key: e.value.toJson()},
    });
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename(file.path);
  }
}
