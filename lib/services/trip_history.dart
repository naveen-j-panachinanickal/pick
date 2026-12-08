/// The trips the user has picked from, newest first, so they can be opened
/// again from the home screen. One JSON file in the app's private storage.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// A file in the app's private storage (not visible to other apps).
Future<File> privateFile(String name) async =>
    File('${(await getApplicationSupportDirectory()).path}/$name');

const String kTripHistoryFileName = 'trips.json';

/// Most trips kept; the oldest are dropped past this.
const int kMaxTrips = 50;

class Trip {
  const Trip({
    required this.albumId,
    required this.albumName,
    required this.from,
    required this.to,
    required this.analysedAt,
    required this.photoIds,
    this.coverId,
  });

  final String albumId;
  final String albumName;

  /// First and last day of the trip, as chosen on the home screen.
  final DateTime from;
  final DateTime to;
  final DateTime analysedAt;

  /// Every photo analysed for this trip, to forget them with the trip.
  final List<String> photoIds;

  /// The trip's best photo, shown on its card.
  final String? coverId;

  int get photoCount => photoIds.length;

  /// Same album and same dates = the same trip.
  String get key =>
      '$albumId|${from.millisecondsSinceEpoch}|${to.millisecondsSinceEpoch}';

  Map<String, Object?> toJson() => {
        'album': albumId,
        'name': albumName,
        'from': from.millisecondsSinceEpoch,
        'to': to.millisecondsSinceEpoch,
        'at': analysedAt.millisecondsSinceEpoch,
        'photos': photoIds,
        if (coverId != null) 'cover': coverId,
      };

  factory Trip.fromJson(Map<String, Object?> j) => Trip(
        albumId: j['album'] as String,
        albumName: j['name'] as String,
        from: DateTime.fromMillisecondsSinceEpoch(j['from'] as int),
        to: DateTime.fromMillisecondsSinceEpoch(j['to'] as int),
        analysedAt: DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
        photoIds: (j['photos'] as List).cast<String>(),
        coverId: j['cover'] as String?,
      );
}

class TripHistory {
  TripHistory(this.file);

  final File file;
  final List<Trip> _trips = [];

  /// Newest first.
  List<Trip> get trips => List.unmodifiable(_trips);

  /// A missing or broken file just means no trips yet; a bad trip is skipped.
  Future<void> load() async {
    _trips.clear();
    try {
      if (!await file.exists()) return;
      final json = jsonDecode(await file.readAsString());
      if (json is! Map || json['trips'] is! List) return;
      for (final t in json['trips'] as List) {
        try {
          _trips.add(Trip.fromJson((t as Map).cast<String, Object?>()));
        } catch (_) {}
      }
    } catch (_) {
      _trips.clear();
    }
  }

  /// Adds [trip] at the top, replacing the same trip analysed before.
  void add(Trip trip) {
    _trips
      ..removeWhere((t) => t.key == trip.key)
      ..insert(0, trip);
    if (_trips.length > kMaxTrips) _trips.removeRange(kMaxTrips, _trips.length);
  }

  /// Removes [trip] and returns the ids of its photos that no other trip
  /// still uses, so their remembered measurements can be forgotten too.
  Set<String> forget(Trip trip) {
    _trips.removeWhere((t) => t.key == trip.key);
    final stillUsed = {for (final t in _trips) ...t.photoIds};
    return trip.photoIds.toSet().difference(stillUsed);
  }

  /// Written to a temporary file first, then renamed, so it's never half
  /// written.
  Future<void> save() async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(
        jsonEncode({'trips': [for (final t in _trips) t.toJson()]}),
        flush: true);
    await tmp.rename(file.path);
  }
}
