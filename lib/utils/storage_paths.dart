import 'package:flutter/services.dart';

const _channel = MethodChannel('com.plumm.app/storage');

Future<String> getMusicDir() async =>
  await _channel.invokeMethod<String>('getMusicDir') as String;

Future<String> getDownloadsDir() async =>
  await _channel.invokeMethod<String>('getDownloadsDir') as String;

Future<int> getSdkVersion() async =>
  await _channel.invokeMethod<int>('getSdkVersion') as int;

Future<bool> saveToDownloads(String filename, Uint8List bytes) async {
  final result = await _channel.invokeMethod<bool>('saveToDownloads', {
    'filename': filename,
    'bytes': bytes,
  });
  return result ?? false;
}