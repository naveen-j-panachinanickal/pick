/// Saves a trip's top picks together in one album, "Pick - Goa", so they are
/// easy to find in the gallery. The originals stay where they are; the album
/// holds copies.
library;

import 'package:photo_manager/photo_manager.dart';

/// Album (folder) name for a trip's picks: "Pick - <trip>", with characters
/// that folder names can't hold removed. Just "Pick" when there's no name.
String pickAlbumName(String? tripName) {
  var name = (tripName ?? '')
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (name.length > 40) name = name.substring(0, 40).trim();
  return name.isEmpty ? 'Pick' : 'Pick - $name';
}

/// Copies [photos] into the album [albumName] under Pictures, keeping each
/// photo's date and title. Returns how many were saved; a photo that can't
/// be read is skipped. [onProgress] gets the number done so far.
Future<int> savePicksToAlbum(
  List<AssetEntity> photos,
  String albumName, {
  void Function(int done)? onProgress,
}) async {
  var saved = 0;
  for (var i = 0; i < photos.length; i++) {
    final asset = photos[i];
    try {
      final file = await asset.originFile;
      if (file != null) {
        await PhotoManager.editor.saveImageWithPath(
          file.path,
          title: asset.title,
          relativePath: 'Pictures/$albumName',
          creationDate: asset.createDateTime,
          latitude: asset.latitude,
          longitude: asset.longitude,
        );
        saved++;
      }
    } catch (_) {
      // One unreadable photo must not stop the rest.
    }
    onProgress?.call(i + 1);
  }
  return saved;
}
