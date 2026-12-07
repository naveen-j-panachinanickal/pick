import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pick/ai/face_align.dart';
import 'package:pick/ai/people_grouper.dart';
import 'package:pick/models/photo_analysis.dart';

/// A fake fingerprint near [base] (unit-ish), with a little noise.
List<double> near(List<double> base, int seed, {double noise = 0.15}) {
  final r = math.Random(seed);
  return [for (final v in base) v + (r.nextDouble() - 0.5) * noise];
}

List<double> randomVector(int seed, {int dims = 128}) {
  final r = math.Random(seed);
  return [for (var i = 0; i < dims; i++) r.nextDouble() * 2 - 1];
}

FaceRef face(String photo, int index, List<double> e, {double area = 100}) =>
    FaceRef(photoId: photo, faceIndex: index, embedding: e, area: area);

void main() {
  group('face alignment', () {
    test('fitSimilarity recovers a known rotation, scale and shift', () {
      const t = Similarity(1.3, 0.4, 12, -7);
      final src = [10.0, 20.0, 50.0, 22.0, 30.0, 40.0, 15.0, 60.0, 45.0, 61.0];
      final dst = <double>[];
      for (var i = 0; i < 5; i++) {
        final (x, y) = t.apply(src[2 * i], src[2 * i + 1]);
        dst..add(x)..add(y);
      }
      final fit = fitSimilarity(src, dst);
      expect(fit.a, closeTo(1.3, 1e-9));
      expect(fit.b, closeTo(0.4, 1e-9));
      expect(fit.tx, closeTo(12, 1e-9));
      expect(fit.ty, closeTo(-7, 1e-9));
    });

    test('invert undoes apply', () {
      const t = Similarity(0.8, -0.3, 5, 9);
      final (u, v) = t.apply(33, 44);
      final (x, y) = t.invert(u, v);
      expect(x, closeTo(33, 1e-9));
      expect(y, closeTo(44, 1e-9));
    });

    test('orderLandmarks sorts eyes and mouth corners left to right', () {
      // ML Kit order: person's left eye (image right) first.
      final l = [80.0, 50.0, 40.0, 50.0, 60.0, 70.0, 75.0, 90.0, 45.0, 90.0];
      expect(orderLandmarks(l),
          [40.0, 50.0, 80.0, 50.0, 60.0, 70.0, 45.0, 90.0, 75.0, 90.0]);
    });

    test('a face already on the template is copied unchanged', () {
      const w = kFaceSize, h = kFaceSize;
      final rgb = Uint8List(w * h * 3);
      for (var i = 0; i < rgb.length; i++) {
        rgb[i] = (i * 7) % 256;
      }
      final aligned = alignFace(rgb, w, h, kFaceTemplate);
      expect(aligned.rgb, rgb);
      expect(aligned.chw[0], rgb[0].toDouble()); // R of pixel 0
      expect(aligned.chw[kFaceSize * kFaceSize], rgb[1].toDouble()); // G
    });

    test('missing landmarks fall back to the template inside the box', () {
      const box = FaceBox(left: 100, top: 200, width: 112, height: 112);
      final l = landmarksFor(box);
      expect(l[0], closeTo(100 + kFaceTemplate[0], 1e-9));
      expect(l[1], closeTo(200 + kFaceTemplate[1], 1e-9));
    });
  });

  group('people grouping', () {
    final ram = randomVector(1);
    final sree = randomVector(2);

    test('faces of two people form two groups', () {
      final faces = [
        face('p1', 0, near(ram, 10)),
        face('p2', 0, near(ram, 11)),
        face('p3', 0, near(ram, 12)),
        face('p4', 0, near(sree, 20)),
        face('p5', 0, near(sree, 21)),
      ];
      final result = const PeopleGrouper().group(faces);
      expect(result.people.length, 2);
      expect(result.people[0].photoIds, {'p1', 'p2', 'p3'});
      expect(result.people[1].photoIds, {'p4', 'p5'});
    });

    test('two faces in the same photo are never the same person', () {
      // Identical fingerprints, but in one photo: must stay two people.
      final faces = [face('p1', 0, ram), face('p1', 1, near(ram, 3))];
      final result = const PeopleGrouper().group(faces);
      expect(result.people.length, 2);
    });

    group('filters', () {
      // p1: Ram alone. p2: Sree alone. p3: Ram + Sree. p4: Ram + stranger.
      final stranger = randomVector(3);
      final result = const PeopleGrouper().group([
        face('p1', 0, near(ram, 1)),
        face('p2', 0, near(sree, 2)),
        face('p3', 0, near(ram, 3)),
        face('p3', 1, near(sree, 4)),
        face('p4', 0, near(ram, 5)),
        face('p4', 1, near(stranger, 6)),
      ]);
      final ramId = result.people.firstWhere((p) => p.photoIds.contains('p1')).id;
      final sreeId =
          result.people.firstWhere((p) => p.photoIds.contains('p2')).id;
      List<String> show(Set<int> ids, PeopleMode mode) => [
            for (final p in ['p1', 'p2', 'p3', 'p4', 'p5'])
              if (result.matches(p, ids, mode)) p,
          ];

      test('Ram alone', () {
        expect(show({ramId}, PeopleMode.only), ['p1']);
      });
      test('includes Ram', () {
        expect(show({ramId}, PeopleMode.includes), ['p1', 'p3', 'p4']);
      });
      test('Ram and Sree together, just them', () {
        expect(show({ramId, sreeId}, PeopleMode.only), ['p3']);
      });
      test('badges: people in a photo, ignoring one-photo strangers', () {
        expect(result.peopleIn('p3').map((p) => p.id).toSet(), {ramId, sreeId});
        expect(result.peopleIn('p4').map((p) => p.id), [ramId]);
      });
      test('person page: all photos of Ram, or Ram alone', () {
        final ram = result.people[ramId];
        expect(result.photosOf(ram, PeopleMode.includes).toSet(),
            {'p1', 'p3', 'p4'});
        expect(result.photosOf(ram, PeopleMode.only), ['p1']);
      });
      test('nothing selected shows every photo', () {
        expect(show({}, PeopleMode.only).length, 5);
      });
    });
  });
}
