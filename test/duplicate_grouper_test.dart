import 'package:flutter_test/flutter_test.dart';
import 'package:pick/ai/duplicate_grouper.dart';
import 'package:pick/ai/photo_scorer.dart';
import 'package:pick/models/photo_analysis.dart';

import 'helpers.dart';

PhotoAnalysis photo(String id, DateTime t, int hash, {double sharpVar = 400}) {
  final q = metrics(dHash: hash, lapVarGlobal: sharpVar, lapVarMaxTile: sharpVar);
  return PhotoAnalysis(
    id: id,
    takenAt: t,
    width: 4000,
    height: 3000,
    quality: q,
    faces: FaceMetrics.none,
    scores: const PhotoScorer()
        .score(quality: q, faces: FaceMetrics.none, width: 4000, height: 3000),
  );
}

void main() {
  final t0 = DateTime(2026, 5, 1, 10);
  const grouper = DuplicateGrouper();

  test('burst of similar shots becomes one group with the sharpest as best', () {
    final photos = [
      photo('a', t0, 0x0F0F, sharpVar: 60),
      photo('b', t0.add(const Duration(seconds: 1)), 0x0F0E, sharpVar: 900),
      photo('c', t0.add(const Duration(seconds: 2)), 0x0F1F, sharpVar: 120),
    ];
    expect(grouper.group(photos), 1);
    expect(photos.where((p) => p.isBestInGroup).single.id, 'b');
  });

  test('same view much later is a new group', () {
    final photos = [
      photo('a', t0, 0x0F0F),
      photo('b', t0.add(const Duration(minutes: 30)), 0x0F0F),
    ];
    expect(grouper.group(photos), 2);
    expect(photos.every((p) => p.isBestInGroup), isTrue);
  });

  test('different scene right after is a new group', () {
    final photos = [
      photo('a', t0, 0),
      photo('b', t0.add(const Duration(seconds: 5)), -1), // all 64 bits differ
    ];
    expect(grouper.group(photos), 2);
  });

  test('input order does not matter', () {
    final photos = [
      photo('late', t0.add(const Duration(seconds: 3)), 0xFF),
      photo('early', t0, 0xFF),
    ];
    expect(grouper.group(photos), 1);
  });

  test('empty list', () {
    expect(grouper.group([]), 0);
  });
}
