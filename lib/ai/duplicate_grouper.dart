/// Groups bursts and near-duplicate shots, and marks the best one per group.
library;

import '../models/photo_analysis.dart';
import 'quality_analyzer.dart';

class DuplicateGrouper {
  const DuplicateGrouper({
    this.maxGap = const Duration(seconds: 90),
    this.maxHashDistance = 12,
  });

  /// Max time between consecutive photos in the same group.
  final Duration maxGap;

  /// Max dHash Hamming distance (of 64) to the group's first photo.
  final int maxHashDistance;

  /// Assigns [PhotoAnalysis.groupId] and [PhotoAnalysis.isBestInGroup].
  /// Returns the number of groups.
  int group(List<PhotoAnalysis> photos) {
    if (photos.isEmpty) return 0;
    final sorted = [...photos]..sort((a, b) => a.takenAt.compareTo(b.takenAt));

    var groupId = 0;
    var anchor = sorted.first;
    var previous = sorted.first;
    anchor.groupId = 0;

    for (final p in sorted.skip(1)) {
      final closeInTime = p.takenAt.difference(previous.takenAt) <= maxGap;
      final looksSame =
          hammingDistance(p.quality.dHash, anchor.quality.dHash) <=
              maxHashDistance;
      if (!(closeInTime && looksSame)) {
        groupId++;
        anchor = p;
      }
      p.groupId = groupId;
      previous = p;
    }

    // Best of each group = highest overall score.
    final best = <int, PhotoAnalysis>{};
    for (final p in sorted) {
      final current = best[p.groupId];
      if (current == null || p.scores.overall > current.scores.overall) {
        best[p.groupId] = p;
      }
    }
    for (final p in sorted) {
      p.isBestInGroup = identical(best[p.groupId], p);
    }
    return groupId + 1;
  }
}
