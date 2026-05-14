import 'package:plumm/models/upload_entry.dart';
import 'package:plumm/utils/storage_paths.dart';
import 'package:flutter/services.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:shelf/shelf.dart' as shelf;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'dart:io';
import 'dart:async';
import 'dart:convert';

class TransferService {
  static const int port = 7777;
  static const String _logoAssetPath = 'assets/icon/icon.png';
  final _audioQuery = OnAudioQuery();
  HttpServer? _server;
  bool get isRunning => _server != null;
  final _uploadController = StreamController<UploadEntry>.broadcast();
  Stream<UploadEntry> get uploads => _uploadController.stream;
  Future<void> Function()? onSongsAdded;
  Future<void> Function(String jsonContent, String filename)? onPlaylistReceived;
  String? _destinationFolder;
  String get destinationFolder => _destinationFolder ?? '';
  
  Future<void> resolveDestination() async {
    final prefs = await SharedPreferences.getInstance();
    final manualMode = prefs.getBool('folders_manual_mode') ?? false;
    final musicDir = await getMusicDir();
    final defaultFolder = '$musicDir/PLUMM';

    if (!manualMode) {
      _destinationFolder = defaultFolder;
    } else {
      final selected = prefs.getStringList('selected_folders') ?? [defaultFolder];
      _destinationFolder = selected.contains(defaultFolder)
          ? defaultFolder
          : selected.isNotEmpty
              ? selected.first
              : defaultFolder;
    }
    
    await Directory(_destinationFolder!).create(recursive: true);
  }
  
  Future<String?> getLocalIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        if (name.contains('wlan') || name.contains('en')) {
          for (final addr in iface.addresses) {
            if (!addr.isLoopback) return addr.address;
          }
        }
      }
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback) return addr.address;
        }
      }
    } catch (_) {}
    return null;
  }
  
  String? _sanitizeFilename(String raw) {
    String name;

    try {
      name = Uri.decodeComponent(raw);
    } catch (_) {
      name = raw;
    }

    name = name.split(RegExp(r'[/\\]')).last;
    name = name.replaceAll(RegExp(r'[\x00<>:"/\\|?*]'), '_');
    name = name.replaceFirst(RegExp(r'^\.+'), '');

    final lower = name.toLowerCase();
    String ext = '.mp3';

    if (lower.endsWith('.mp3')) {
      ext = '.mp3';
      name = name.substring(0, name.length - 4);
    } else if (lower.endsWith('.m4a')) {
      ext = '.m4a';
      name = name.substring(0, name.length - 4);
    } else {
      if (lower.endsWith('.plumm')) return name;
      return null;
    }

    name = name.trim();

    if (name.isEmpty) {
      name = 'unnamed_audio_${DateTime.now().millisecondsSinceEpoch}';
    }

    const maxLength = 200;
    if (name.length > maxLength) {
      name = name.substring(0, maxLength);
    }
    return '$name$ext';
  }
  
  Future<String> _buildHtml() async {
    final htmlTemplate = await rootBundle.loadString('assets/transfer_page.html');

    String logoBase64 = '';
    try {
      final logoBytes = await rootBundle.load(_logoAssetPath);
      logoBase64 = base64Encode(logoBytes.buffer.asUint8List());
    } catch (_) {}
    return htmlTemplate.replaceFirst('__LOGO_BASE64__', logoBase64);
  }
  
  Future<String?> start() async {
    if (isRunning) return null;

    final ip = await getLocalIp();
    if (ip == null) return null;

    final html = await _buildHtml();
    final sdk = await getSdkVersion();
    final router = Router();

    router.get('/', (shelf.Request req) {
      return shelf.Response.ok(
        html,
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });

    router.post('/upload', (shelf.Request req) async {
      final rawName = req.headers['x-file-name'] ?? '';
      final filename = _sanitizeFilename(rawName);

      if (filename == null) {
        return shelf.Response(400,
            body: jsonEncode({'status': 'error', 'message': 'Invalid filename'}),
            headers: _jsonHeaders());
      }

      if (filename.toLowerCase().endsWith('.plumm')) {
        try {
          final bytes = await req.read().expand((e) => e).toList();
          final jsonContent = utf8.decode(bytes);
          jsonDecode(jsonContent);
          _uploadController.add(UploadEntry(filename, TransferStatus.done));
          await onPlaylistReceived?.call(jsonContent, filename);
          return shelf.Response.ok(
              jsonEncode({'status': 'done'}),
              headers: _jsonHeaders());
        } catch (e) {
          _uploadController.add(UploadEntry(filename, TransferStatus.error, e.toString()));
          return shelf.Response.internalServerError(
              body: jsonEncode({'status': 'error', 'message': e.toString()}),
              headers: _jsonHeaders());
        }
      }

      await Directory(_destinationFolder!).create(recursive: true);

      final destPath = '$_destinationFolder/$filename';

      if (await File(destPath).exists()) {
        _uploadController.add(UploadEntry(filename, TransferStatus.skipped, 'Already exists'));
        return shelf.Response.ok(
            jsonEncode({'status': 'skipped', 'message': 'Already exists'}),
            headers: _jsonHeaders());
      }

      try {
        final sink = File(destPath).openWrite();
        try {
          await req.read().cast<List<int>>().pipe(sink);
        } finally {
          await sink.close();
        }
        if (sdk < 30) {
          await _audioQuery.scanMedia(destPath);
        }
        _uploadController.add(UploadEntry(filename, TransferStatus.done));
        await onSongsAdded?.call();
        return shelf.Response.ok(
            jsonEncode({'status': 'done'}),
            headers: _jsonHeaders());
      } catch (e) {
        try { await File(destPath).delete(); } catch (_) {}
        _uploadController.add(UploadEntry(filename, TransferStatus.error, e.toString()));
        return shelf.Response.internalServerError(
            body: jsonEncode({'status': 'error', 'message': e.toString()}),
            headers: _jsonHeaders());
      }
    });

    router.options('/upload', (shelf.Request req) {
      return shelf.Response.ok('');
    });
    
    router.post('/upload-playlist', (shelf.Request req) async {
      final rawName = req.headers['x-file-name'] ?? 'playlist.plumm';
      final filename = rawName.split(RegExp(r'[/\\]')).last;

      if (!filename.toLowerCase().endsWith('.plumm')) {
        return shelf.Response(400,
            body: jsonEncode({'status': 'error', 'message': 'Not a .plumm file'}),
            headers: _jsonHeaders());
      }

      try {
        final bytes = await req.read().expand((e) => e).toList();
        final jsonContent = utf8.decode(bytes);

        jsonDecode(jsonContent);

        _uploadController.add(UploadEntry(filename, TransferStatus.done));
        await onPlaylistReceived?.call(jsonContent, filename);

        return shelf.Response.ok(
            jsonEncode({'status': 'done'}),
            headers: _jsonHeaders());
      } catch (e) {
        _uploadController.add(UploadEntry(filename, TransferStatus.error, e.toString()));
        return shelf.Response.internalServerError(
            body: jsonEncode({'status': 'error', 'message': e.toString()}),
            headers: _jsonHeaders());
      }
    });

    router.options('/upload-playlist', (shelf.Request req) {
      return shelf.Response.ok('');
    });

    final handler = const shelf.Pipeline()
        .addMiddleware(_corsMiddleware())
        .addHandler(router.call);
    
    _server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
    await WakelockPlus.enable();
    return ip;
  }
  
  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
    await WakelockPlus.disable();
  }
  
  void dispose() {
    stop();
    _uploadController.close();
  }
  
  Map<String, String> _jsonHeaders() => {
    'content-type': 'application/json',
  };
  
  shelf.Middleware _corsMiddleware() {
    return (shelf.Handler handler) {
      return (shelf.Request req) async {
        final response = await handler(req);
        return response.change(headers: {
          'access-control-allow-origin': '*',
          'access-control-allow-methods': 'POST, OPTIONS',
          'access-control-allow-headers': 'content-type, x-file-name',
        });
      };
    };
  }
}