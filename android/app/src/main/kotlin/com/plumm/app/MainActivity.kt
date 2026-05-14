package com.plumm.app

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(
      flutterEngine.dartExecutor.binaryMessenger,
      "com.plumm.app/storage"
    ).setMethodCallHandler { call, result ->
      when (call.method) {
        "getMusicDir" -> result.success(
          Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC).absolutePath
        )
        "getDownloadsDir" -> result.success(
          Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS).absolutePath
        )
        "getSdkVersion" -> result.success(Build.VERSION.SDK_INT)
        "saveToDownloads" -> {
          val filename = call.argument<String>("filename")
          val bytes = call.argument<ByteArray>("bytes")
          if (filename == null || bytes == null) {
            result.error("INVALID_ARGS", "filename and bytes are required", null)
            return@setMethodCallHandler
          }
          try {
            val values = ContentValues().apply {
              put(MediaStore.Downloads.DISPLAY_NAME, filename)
              put(MediaStore.Downloads.MIME_TYPE, "application/octet-stream")
              put(MediaStore.Downloads.RELATIVE_PATH, "Download/PLUMM")
              put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val resolver = applicationContext.contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            if (uri == null) {
              result.success(false)
              return@setMethodCallHandler
            }
            resolver.openOutputStream(uri)?.use { stream -> stream.write(bytes) }
            values.clear()
            values.put(MediaStore.Downloads.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            result.success(true)
          } catch (e: Exception) {
            result.error("SAVE_FAILED", e.message, null)
          }
        }
        else -> result.notImplemented()
      }
    }
  }
}