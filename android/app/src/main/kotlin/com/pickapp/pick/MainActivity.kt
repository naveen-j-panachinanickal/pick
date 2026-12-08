package com.pickapp.pick

import android.app.WallpaperManager
import android.content.ContentUris
import android.content.Intent
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pick/wallpaper")
            .setMethodCallHandler { call, result ->
                if (call.method != "setWallpaper") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val id = call.argument<String>("id")?.toLongOrNull()
                if (id == null) {
                    result.error("bad_id", "Not a gallery photo", null)
                    return@setMethodCallHandler
                }
                try {
                    openWallpaperScreen(id)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("no_wallpaper_app", e.message, null)
                }
            }
    }

    /// Android's own crop-and-set screen; if the phone has none, the
    /// "Set as" chooser (wallpaper apps, contact photo, ...).
    private fun openWallpaperScreen(id: Long) {
        val uri = ContentUris.withAppendedId(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id)
        val intent = try {
            WallpaperManager.getInstance(this).getCropAndSetWallpaperIntent(uri)
        } catch (e: IllegalArgumentException) {
            Intent.createChooser(
                Intent(Intent.ACTION_ATTACH_DATA)
                    .setDataAndType(uri, "image/*")
                    .putExtra("mimeType", "image/*"),
                "Set as wallpaper",
            )
        }
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        startActivity(intent)
    }
}
