import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pick/services/trip_history.dart';

void main() {
  late Directory dir;
  late File file;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pick_trips_test');
    file = File('${dir.path}/trips.json');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Trip trip(String album, List<String> photos,
          {int day = 1, String? cover}) =>
      Trip(
        albumId: album,
        albumName: 'Album $album',
        from: DateTime(2026, 12, day),
        to: DateTime(2026, 12, day + 3),
        analysedAt: DateTime(2026, 12, 8, 10),
        photoIds: photos,
        coverId: cover,
      );

  test('trips come back the same after reloading, newest first', () async {
    final h = TripHistory(file)
      ..add(trip('a', ['1', '2'], cover: '2'))
      ..add(trip('b', ['3']));
    await h.save();

    final again = TripHistory(file);
    await again.load();
    expect(again.trips.map((t) => t.albumId), ['b', 'a']);
    final a = again.trips[1];
    expect(a.albumName, 'Album a');
    expect(a.from, DateTime(2026, 12, 1));
    expect(a.to, DateTime(2026, 12, 4));
    expect(a.photoIds, ['1', '2']);
    expect(a.photoCount, 2);
    expect(a.coverId, '2');
    expect(again.trips[0].coverId, isNull);
  });

  test('analysing the same trip again replaces it and moves it to the top',
      () {
    final h = TripHistory(file)
      ..add(trip('a', ['1']))
      ..add(trip('b', ['2']))
      ..add(trip('a', ['1', '4']));
    expect(h.trips.map((t) => t.albumId), ['a', 'b']);
    expect(h.trips.first.photoIds, ['1', '4']);
  });

  test('same album with other dates is another trip', () {
    final h = TripHistory(file)
      ..add(trip('a', ['1'], day: 1))
      ..add(trip('a', ['2'], day: 10));
    expect(h.trips, hasLength(2));
  });

  test('forgetting a trip keeps photos another trip still uses', () {
    final a = trip('a', ['1', '2', '3']);
    final h = TripHistory(file)
      ..add(a)
      ..add(trip('b', ['3', '4']));
    expect(h.forget(a), {'1', '2'});
    expect(h.trips.map((t) => t.albumId), ['b']);
  });

  test('only the newest trips are kept', () {
    final h = TripHistory(file);
    for (var i = 0; i < kMaxTrips + 5; i++) {
      h.add(trip('$i', ['$i']));
    }
    expect(h.trips, hasLength(kMaxTrips));
    expect(h.trips.first.albumId, '${kMaxTrips + 4}');
  });

  test('a missing or broken file means no trips, not an error', () async {
    final h = TripHistory(file);
    await h.load();
    expect(h.trips, isEmpty);
    await file.writeAsString('{"trips": [{"album": 3}');
    await h.load();
    expect(h.trips, isEmpty);
  });

  test('one bad trip is skipped and the rest are kept', () async {
    await file.writeAsString('{"trips": [{"album": 3}, '
        '{"album": "a", "name": "A", "from": 0, "to": 0, "at": 0, '
        '"photos": ["1"]}]}');
    final h = TripHistory(file);
    await h.load();
    expect(h.trips.map((t) => t.albumId), ['a']);
  });
}
