import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path_provider_windows/path_provider_windows.dart';

const _channel = MethodChannel('com.plumm.app/storage');
// Windows known folder ID for Music. The named constant for it is not used
// because the analyzer resolves a stub without it and reports a false error.
const _musicFolderId = '{4BD8D571-6D19-48D3-BE97-422220080E43}';

Future<String> getMusicDir() async {
  if (Platform.isWindows) {
    final path = await PathProviderWindows().getPath(_musicFolderId);
    return _windowsPath(path, 'Music');
  }
  return await _channel.invokeMethod<String>('getMusicDir') as String;
}

Future<String> getDownloadsDir() async {
  if (Platform.isWindows) return _windowsPath((await getDownloadsDirectory())?.path, 'Downloads');
  return await _channel.invokeMethod<String>('getDownloadsDir') as String;
}

Future<int> getSdkVersion() async {
  // Windows has no Android SDK level. 30 picks the file dialog restore path.
  if (Platform.isWindows) return 30;
  return await _channel.invokeMethod<int>('getSdkVersion') as int;
}

Future<bool> saveToDownloads(String filename, Uint8List bytes) async {
  if (Platform.isWindows) {
    try {
      final dir = Directory('${await getDownloadsDir()}/PLUMM');
      await dir.create(recursive: true);
      await File('${dir.path}/$filename').writeAsBytes(bytes, flush: true);
      return true;
    } on FileSystemException catch (e) {
      debugPrint('Save to Downloads failed: $e');
      return false;
    }
  }
  final result = await _channel.invokeMethod<bool>('saveToDownloads', {
    'filename': filename,
    'bytes': bytes,
  });
  return result ?? false;
}

String _windowsPath(String? path, String name) {
  if (path == null) throw FileSystemException('Windows folder not found', name);
  return path.replaceAll('\\', '/');
}