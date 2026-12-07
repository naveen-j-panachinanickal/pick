/// Sharing photos through Android's share sheet (WhatsApp, Instagram, ...).
/// Pick never uploads anything itself: the app the user picks does.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';

/// Shares the original photo, untouched.
Future<void> shareOriginal(AssetEntity asset) async {
  final file = await asset.originFile;
  if (file == null) throw StateError('Couldn\'t read the photo');
  await SharePlus.instance.share(ShareParams(
    files: [XFile(file.path, mimeType: asset.mimeType ?? 'image/jpeg')],
  ));
}

/// Shares an edited JPEG. It is written to the app's cache (cleared by
/// Android when space is low; the old one is replaced each time).
Future<void> shareJpeg(Uint8List jpeg, String name) async {
  final dir = Directory('${(await getTemporaryDirectory()).path}/share');
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  dir.createSync(recursive: true);
  final file = File('${dir.path}/$name');
  await file.writeAsBytes(jpeg, flush: true);
  await SharePlus.instance.share(ShareParams(
    files: [XFile(file.path, mimeType: 'image/jpeg')],
  ));
}
