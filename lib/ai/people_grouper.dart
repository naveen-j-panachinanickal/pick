/// Groups face fingerprints (embeddings) into people and answers people
/// filters such as "Ram alone" or "Ram and Sree together". Pure Dart.
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// One face that matters, with its fingerprint.
class FaceRef {
  FaceRef({
    required this.photoId,
    required this.faceIndex,
    required List<double> embedding,
    required this.area,
    this.avatar,
  }) : embedding = normalize(embedding);

  final String photoId;

  /// Index into the photo's `faceBoxes`.
  final int faceIndex;

  /// Unit-length fingerprint, so cosine similarity is a dot product.
  final Float32List embedding;

  /// Face size in thumbnail pixels: bigger faces give better fingerprints.
  final double area;

  /// Small JPEG of the face, for the people row.
  final Uint8List? avatar;
}

class Person {
  Person(this.id);

  final int id;

  /// Name given by the user, e.g. "Ram". Kept on the phone only.
  String? name;
  final List<FaceRef> faces = [];
  final Set<String> photoIds = {};

  String get label => name ?? 'Person ${id + 1}';

  /// The clearest face (the largest one) to show as the avatar.
  FaceRef get bestFace =>
      faces.reduce((a, b) => a.area >= b.area ? a : b);
}

/// How selected people are matched.
enum PeopleMode {
  /// Exactly the selected people, nobody else: "Ram alone",
  /// "Ram and Sree together, just them".
  only('Only them'),

  /// The selected people are all in the photo, others may be too.
  includes('Includes');

  const PeopleMode(this.label);
  final String label;
}

class PeopleResult {
  PeopleResult(this.people, this.personIdsByPhoto);

  /// Everyone found, most photos first.
  final List<Person> people;

  /// For each photo with faces: the person id of each face that matters,
  /// or -1 when that face couldn't be fingerprinted.
  final Map<String, List<int>> personIdsByPhoto;

  /// People worth showing in the row: in at least [minPhotos] photos.
  List<Person> visible({int minPhotos = 2}) =>
      people.where((p) => p.photoIds.length >= minPhotos).toList();

  /// The people in a photo worth a badge (in at least [minPhotos] photos),
  /// biggest face first.
  List<Person> peopleIn(String photoId, {int minPhotos = 2}) {
    final ids = personIdsByPhoto[photoId] ?? const [];
    final seen = <int>{};
    return [
      for (final id in ids)
        if (id >= 0 &&
            seen.add(id) &&
            people[id].photoIds.length >= minPhotos)
          people[id],
    ];
  }

  /// Photos of [person], for the person page.
  List<String> photosOf(Person person, PeopleMode mode) => [
        for (final photoId in person.photoIds)
          if (matches(photoId, {person.id}, mode)) photoId,
      ];

  bool matches(String photoId, Set<int> selected, PeopleMode mode) {
    if (selected.isEmpty) return true;
    final ids = personIdsByPhoto[photoId];
    if (ids == null || ids.isEmpty) return false;
    final inPhoto = ids.toSet();
    return switch (mode) {
      PeopleMode.only =>
        inPhoto.length == selected.length && inPhoto.containsAll(selected),
      PeopleMode.includes => inPhoto.containsAll(selected),
    };
  }
}

class PeopleGrouper {
  const PeopleGrouper({this.threshold = 0.36, this.mergeThreshold = 0.42});

  /// Lowest cosine similarity between a face and a person to count as the
  /// same person. OpenCV suggests 0.363 for SFace; to be tuned on real trips.
  final double threshold;

  /// Lowest similarity between two people's average faces to merge them.
  final double mergeThreshold;

  PeopleResult group(List<FaceRef> faces, {Map<String, int>? faceCounts}) {
    // Biggest faces first: they give the most reliable fingerprints, so each
    // person's average starts from good examples.
    final ordered = [...faces]..sort((a, b) => b.area.compareTo(a.area));
    final clusters = <_Cluster>[];

    for (final f in ordered) {
      _Cluster? best;
      var bestSim = threshold;
      for (final c in clusters) {
        // Two faces in one photo are never the same person.
        if (c.photoIds.contains(f.photoId)) continue;
        final s = c.similarity(f.embedding);
        if (s >= bestSim) {
          bestSim = s;
          best = c;
        }
      }
      (best ?? (clusters..add(_Cluster(f.embedding.length))).last).add(f);
    }

    // Merge people that turned out to be the same person.
    var merged = true;
    while (merged) {
      merged = false;
      outer:
      for (var i = 0; i < clusters.length; i++) {
        for (var j = i + 1; j < clusters.length; j++) {
          final a = clusters[i], b = clusters[j];
          if (a.photoIds.any(b.photoIds.contains)) continue;
          if (a.similarityTo(b) >= mergeThreshold) {
            a.absorb(b);
            clusters.removeAt(j);
            merged = true;
            break outer;
          }
        }
      }
    }

    clusters.sort((a, b) => b.photoIds.length.compareTo(a.photoIds.length));
    final people = <Person>[];
    final byPhoto = <String, List<int>>{};
    if (faceCounts != null) {
      for (final e in faceCounts.entries) {
        byPhoto[e.key] = List.filled(e.value, -1);
      }
    }
    for (var i = 0; i < clusters.length; i++) {
      final p = Person(i);
      for (final f in clusters[i].faces) {
        p.faces.add(f);
        p.photoIds.add(f.photoId);
        final ids = byPhoto.putIfAbsent(f.photoId, () => []);
        while (ids.length <= f.faceIndex) {
          ids.add(-1);
        }
        ids[f.faceIndex] = i;
      }
      people.add(p);
    }
    return PeopleResult(people, byPhoto);
  }
}

class _Cluster {
  _Cluster(int dims) : sum = Float64List(dims);

  final Float64List sum;
  final List<FaceRef> faces = [];
  final Set<String> photoIds = {};

  void add(FaceRef f) {
    faces.add(f);
    photoIds.add(f.photoId);
    for (var i = 0; i < sum.length; i++) {
      sum[i] += f.embedding[i];
    }
  }

  void absorb(_Cluster other) {
    for (final f in other.faces) {
      add(f);
    }
  }

  double get _norm {
    var s = 0.0;
    for (final v in sum) {
      s += v * v;
    }
    return math.sqrt(s);
  }

  /// Cosine similarity between this person's average face and [e].
  double similarity(Float32List e) {
    var dot = 0.0;
    for (var i = 0; i < sum.length; i++) {
      dot += sum[i] * e[i];
    }
    final n = _norm;
    return n == 0 ? 0 : dot / n;
  }

  double similarityTo(_Cluster o) {
    var dot = 0.0;
    for (var i = 0; i < sum.length; i++) {
      dot += sum[i] * o.sum[i];
    }
    final n = _norm * o._norm;
    return n == 0 ? 0 : dot / n;
  }
}

/// Scales [v] to unit length.
Float32List normalize(List<double> v) {
  var s = 0.0;
  for (final x in v) {
    s += x * x;
  }
  final n = math.sqrt(s);
  final out = Float32List(v.length);
  for (var i = 0; i < v.length; i++) {
    out[i] = n == 0 ? 0 : v[i] / n;
  }
  return out;
}
