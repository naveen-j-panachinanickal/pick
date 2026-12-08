/// "Set as wallpaper": hands the photo to Android's own wallpaper screen,
/// where the user moves and zooms it and picks home and/or lock screen.
/// No extra library and no wallpaper permission: Android does the setting.
library;

import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';

const _channel = MethodChannel('pick/wallpaper');

/// Opens the wallpaper screen for [asset]. Throws if no app on the phone
/// can set wallpapers.
Future<void> setAsWallpaper(AssetEntity asset) =>
    _channel.invokeMethod<void>('setWallpaper', {'id': asset.id});
