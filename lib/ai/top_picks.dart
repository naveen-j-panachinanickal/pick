/// The best photos found so far, shown while a trip is still being analysed.
library;

import '../models/photo_analysis.dart';
import 'quality_analyzer.dart';

/// Keeps the [size] best-scoring photos seen so far. Blurry and eyes-closed
/// photos never get in, and of two near-identical shots only the better one
/// is kept, so the preview looks like the final picks.
class TopPicks {
  TopPicks({this.size = 6, this.maxHashDistance = 12});

  final int size;

  /// Same rule as the duplicate grouper: hashes this close look the same.
  final int maxHashDistance;

  final List<PhotoAnalysis> _best = [];

  /// Best first.
  List<PhotoAnalysis> get photos => List.unmodifiable(_best);

  /// Considers [p]; returns true if the list changed.
  bool offer(PhotoAnalysis p) {
    final flags = p.scores.flags;
    if (flags.contains(PhotoFlag.blurry) ||
        flags.contains(PhotoFlag.eyesClosed)) {
      return false;
    }
    final score = p.scores.overall;
    final twin = _best.indexWhere((b) =>
        hammingDistance(b.quality.dHash, p.quality.dHash) <= maxHashDistance);
    if (twin >= 0) {
      if (_best[twin].scores.overall >= score) return false;
      _best.removeAt(twin);
    } else if (_best.length >= size && _best.last.scores.overall >= score) {
      return false;
    }
    final at = _best.indexWhere((b) => b.scores.overall < score);
    _best.insert(at < 0 ? _best.length : at, p);
    if (_best.length > size) _best.removeLast();
    return true;
  }
}
