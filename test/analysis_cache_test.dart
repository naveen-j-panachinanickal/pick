import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pick/ai/analysis_cache.dart';
import 'package:pick/ai/photo_scorer.dart';
import 'package:pick/models/photo_analysis.dart';

import 'helpers.dart';

void main() {
  late Directory dir;
  late File file;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pick_cache_test');
    file = File('${dir.path}/analysis_cache.json');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  CachedPhoto photo({int modifiedMs = 1000, int dHash = 0}) => CachedPhoto(
        modifiedMs: modifiedMs,
        takenAt: DateTime.fromMillisecondsSinceEpoch(1765000000000),
        width: 4000,
        height: 3000,
        quality: metrics(dHash: dHash, colorCast: 0.12, tilt: -2.5),
        faces: const FaceMetrics(count: 2, eyesOpen: 0.8, smile: 0.6),
        faceBoxes: const [
          FaceBox(left: 10, top: 20, width: 30, height: 40),
          FaceBox(
              left: 100,
              top: 120,
              width: 50,
              height: 60,
              landmarks: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]),
        ],
      );

  test('a saved photo comes back the same after reloading', () async {
    final cache = AnalysisCache(file)
      ..put('a', photo(dHash: -0x7123456789abcdef));
    await cache.save();

    final again = AnalysisCache(file);
    await again.load();
    final p = again.get('a', modifiedMs: 1000)!;
    expect(p.takenAt, DateTime.fromMillisecondsSinceEpoch(1765000000000));
    expect((p.width, p.height), (4000, 3000));
    expect(p.quality.dHash, -0x7123456789abcdef); // all 64 bits kept
    expect(p.quality.lapVarGlobal, 400);
    expect(p.quality.colorCast, 0.12);
    expect(p.quality.tilt, -2.5);
    expect((p.faces.count, p.faces.eyesOpen, p.faces.smile), (2, 0.8, 0.6));
    expect(p.faceBoxes, hasLength(2));
    expect(p.faceBoxes[0].landmarks, isNull);
    expect(p.faceBoxes[1].left, 100);
    expect(p.faceBoxes[1].landmarks, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
  });

  test('scores are worked out fresh, the same as a first analysis', () {
    const scorer = PhotoScorer();
    final p = photo();
    final fresh = scorer.score(
        quality: p.quality, faces: p.faces, width: p.width, height: p.height);
    final loaded = p.toAnalysis('a', scorer);
    expect(loaded.id, 'a');
    expect(loaded.scores.overall, fresh.overall);
    expect(loaded.scores.flags, fresh.flags);
  });

  test('a photo edited since it was measured is measured again', () async {
    final cache = AnalysisCache(file)..put('a', photo(modifiedMs: 1000));
    await cache.save();
    final again = AnalysisCache(file);
    await again.load();
    expect(again.get('a', modifiedMs: 2000), isNull);
    expect(again.get('b', modifiedMs: 1000), isNull);
  });

  test('a file from another cache version is ignored', () async {
    final cache = AnalysisCache(file)..put('a', photo());
    await cache.save();
    final json = jsonDecode(await file.readAsString()) as Map;
    json['version'] = kAnalysisCacheVersion + 1;
    await file.writeAsString(jsonEncode(json));

    final again = AnalysisCache(file);
    await again.load();
    expect(again.length, 0);
  });

  test('a broken file is ignored, not an error', () async {
    await file.writeAsString('{"version": 1, "photos": {"a": ');
    final cache = AnalysisCache(file);
    await cache.load();
    expect(cache.length, 0);
  });

  test('one bad entry is skipped and the rest are kept', () async {
    final good = photo().toJson();
    await file.writeAsString(jsonEncode({
      'version': kAnalysisCacheVersion,
      'photos': {
        'good': good,
        'bad': {'m': 'not a number'},
      },
    }));
    final cache = AnalysisCache(file);
    await cache.load();
    expect(cache.length, 1);
    expect(cache.get('good', modifiedMs: 1000), isNotNull);
  });

  test('no file yet means an empty cache', () async {
    final cache = AnalysisCache(file);
    await cache.load();
    expect(cache.length, 0);
  });

  test('saving leaves no temporary file behind', () async {
    await (AnalysisCache(file)..put('a', photo())).save();
    await (AnalysisCache(file)..put('b', photo())).save(); // over an old file
    expect(await file.exists(), isTrue);
    expect(await File('${file.path}.tmp').exists(), isFalse);
  });

  test('scores and face fingerprints are never stored', () async {
    await (AnalysisCache(file)..put('a', photo())).save();
    final entry = (jsonDecode(await file.readAsString())['photos'] as Map)['a']
        as Map;
    expect(entry.keys.toSet(), {'m', 't', 'w', 'h', 'q', 'd', 'f', 'b'});
  });
}
