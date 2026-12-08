import 'package:flutter_test/flutter_test.dart';
import 'package:pick/services/album_saver.dart';

void main() {
  test('the album is named after the trip', () {
    expect(pickAlbumName('Goa'), 'Pick - Goa');
    expect(pickAlbumName('  Munnar   trip '), 'Pick - Munnar trip');
  });

  test('characters a folder name cannot hold are removed', () {
    expect(pickAlbumName('Goa/Dec: 2026?'), 'Pick - Goa Dec 2026');
    expect(pickAlbumName(r'a\b*c"d<e>f|g'), 'Pick - a b c d e f g');
  });

  test('no name, or nothing left, gives just "Pick"', () {
    expect(pickAlbumName(null), 'Pick');
    expect(pickAlbumName(''), 'Pick');
    expect(pickAlbumName(' /:* '), 'Pick');
  });

  test('long names are shortened', () {
    final name = pickAlbumName('x' * 100);
    expect(name, 'Pick - ${'x' * 40}');
  });
}
