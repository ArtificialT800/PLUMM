import 'package:plumm/theme.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/utils/snack_bar_utils.dart';
import 'package:plumm/utils/storage_paths.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/models/upload_entry.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/utils/playlist_import.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/services/transfer_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

class TransferScreen extends StatefulWidget {
  const TransferScreen({super.key});
  
  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  final _service = TransferService();
  final List<UploadEntry> _log = [];
  StreamSubscription<UploadEntry>? _uploadSub;
  
  bool _resolving = true;
  Future<String?>? _ipFuture;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _service.resolveDestination();

    _service.onSongsAdded = () async {
      if (mounted) await context.read<PlayerController>().reloadSongs();
    };

    _uploadSub = _service.uploads.listen((entry) {
      if (mounted) setState(() => _log.insert(0, entry));
    });

    setState(() => _resolving = false);
  }

  @override
  void dispose() {
    _uploadSub?.cancel();
    _service.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_service.isRunning) {
      await _service.stop();
      if (mounted) setState(() => _ipFuture = null);
      return;
    }

    final sdk = await getSdkVersion();
    if (sdk < 30) {
      if (!await Permission.storage.isGranted) {
        final status = await Permission.storage.request();
        if (!mounted) return;
        if (!status.isGranted) {
          plummSnackBar(
            context,
            'Storage permission is required to save files.',
            color: Colors.red.shade800,
            textStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            action: SnackBarAction(
              label: 'Settings',
              textColor: Colors.white,
              onPressed: () => openAppSettings(),
            ),
          );
          return;
        }
      }
    }

    _service.onPlaylistReceived = (jsonContent, filename) async {
      if (!mounted) return;
      final playerController = context.read<PlayerController>();
      final result = await importPlaylistFromJson(jsonContent, playerController);
      if (!mounted) return;
      if (result == null) {
        plummSnackBar(context, 'Invalid playlist file', color: Colors.red);
        return;
      }
      if (result.matched.isNotEmpty) {
        playerController.notifyPlaylistsChanged();
      }
      showPlaylistImportResultSheet(context, result);
    };

    final ip = await _service.start();
    if (!mounted) return;

    if (ip == null) {
      plummSnackBar(context, "Couldn't detect WiFi IP. Make sure you're connected to WiFi", color: Colors.red.shade800, textStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600));
      setState(() => _ipFuture = null);
    } else {
      setState(() => _ipFuture = Future.value(ip));
    }
  }

  Widget _destinationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Row(
        children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: const Icon(Icons.folder_rounded, color: AppTheme.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Songs will be saved to',
                    style: TextStyle(fontSize: 12, color: Colors.white38)),
                const SizedBox(height: 2),
                Text(_service.destinationFolder, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggleButton() {
    final running = _service.isRunning;
    return GestureDetector(
      onTap: _toggle,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          gradient: running
              ? const LinearGradient(
                  colors: [Color(0xFF3D1A5C), Color(0xFF1A0533)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                )
              : const LinearGradient(
                  colors: [AppTheme.primary, AppTheme.secondary],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
          borderRadius: BorderRadius.circular(AppTheme.radiusFull),
          border: running
              ? Border.all(color: AppTheme.primary.withOpacity(0.4))
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              running ? Icons.wifi_off_rounded : Icons.wifi_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Text(
              running ? 'Stop Transfer' : 'Start Transfer',
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _connectionCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(color: AppTheme.primary.withOpacity(0.25)),
      ),
      child: Column(
        children: [
          const Text(
            'Open this address in your PC browser',
            style: TextStyle(fontSize: 13, color: Colors.white60),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: AppTheme.background,
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
            ),
            child: FutureBuilder<String?>(
              future: _ipFuture,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Text('Loading..');
                } 
                
                if (snap.hasError || !snap.hasData || snap.hasData== null) {
                  return const Text('No Wifi Connection. Connect to Wifi first');
                }
                return Text('http://${snap.data}:${TransferService.port}');
              }
            ),
          ),
          const SizedBox(height: 20),
          _step('1', 'Make sure your PC is on the same WiFi as your phone'),
          const SizedBox(height: 10),
          _step('2', 'Open any browser on your PC - Chrome, Firefox, Edge, anything'),
          const SizedBox(height: 10),
          _step('3', 'Type the address above into the address bar and press Enter'),
          const SizedBox(height: 10),
          _step('4', 'Drag your MP3 or M4A files onto the page - they\'ll appear in PLUMM automatically'),
        ],
      ),
    );
  }

  Widget _step(String number, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22, height: 22,
          decoration: BoxDecoration(
            color: AppTheme.primary.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(number,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text,
              style: const TextStyle(fontSize: 13, color: Colors.white60, height: 1.4)),
        ),
      ],
    );
  }

  Widget _logHeader() {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        'TRANSFER LOG',
        style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppTheme.primary,
            letterSpacing: 1.2),
      ),
    );
  }

  Widget _logTile(UploadEntry entry) {
    final (icon, color, note) = switch (entry.status) {
      TransferStatus.done    => ('✓', const Color(0xFF4ADE80), 'Added'),
      TransferStatus.error   => ('✕', const Color(0xFFF87171), entry.message ?? 'Failed'),
      TransferStatus.skipped => ('○', const Color(0xFFFB923C), entry.message ?? 'Skipped'),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      ),
      child: Row(
        children: [
          Text(icon,
              style: TextStyle(
                  fontSize: 16, color: color, fontWeight: FontWeight.w800)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              entry.filename,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w500, color: Colors.white),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(note,
              style: TextStyle(fontSize: 11, color: color.withOpacity(0.7))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: PageAppBar(AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('WiFi Transfer',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
      )),
      body: _resolving ? const Center(child: CircularProgressIndicator()) : PageGutter(builder: (context, gutter) => ListView(
        padding: EdgeInsets.symmetric(horizontal: 16 + gutter, vertical: 16),
        children: [
          _destinationCard(),
          const SizedBox(height: 16),
          _toggleButton(),
          if (_service.isRunning && _ipFuture != null) ...[
            const SizedBox(height: 20),
            _connectionCard(),
          ],
          if (_log.isNotEmpty) ...[
            const SizedBox(height: 24),
            _logHeader(),
            ..._log.map(_logTile),
          ],
          const SizedBox(height: 32),
        ],
      )),
    );
  }
}