import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:plumm/services/windows_library.dart';
import 'dart:io';

final Map<String, Widget> _artworkCache = {};

class CachedArtwork extends StatelessWidget {
  final int songId;
  final double size;
  final double borderRadius;

  const CachedArtwork({
    super.key,
    required this.songId,
    this.size = 48,
    this.borderRadius = 8,
  });

  Widget _placeholder() => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Colors.grey[800],
      borderRadius: BorderRadius.circular(borderRadius),
    ),
    child: Icon(Icons.music_note, size: size.isFinite ? size * 0.4 : 40, color: Colors.grey[600]),
  );

  Widget _windowsArtwork(BuildContext context) {
    // Only the height is fixed when decoding, so a wide cover cropped to a square
    // keeps enough pixels and stays sharp.
    final cacheHeight = size.isFinite ? (size * MediaQuery.devicePixelRatioOf(context)).ceil() : null;
    return FutureBuilder<String?>(
      key: ValueKey(songId),
      future: windowsArtworkPath(songId),
      initialData: windowsArtworkIfReady(songId),
      builder: (context, snapshot) {
        final path = snapshot.data;
        if (path == null) return _placeholder();
        return ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: Image.file(
            File(path),
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheHeight: cacheHeight,
            errorBuilder: (context, error, stackTrace) => _placeholder(),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Platform.isWindows) return _windowsArtwork(context);
    final key = '${songId}_${size}_$borderRadius';
    return _artworkCache.putIfAbsent(key, () => QueryArtworkWidget(
      id: songId,
      type: ArtworkType.AUDIO,
      artworkWidth: size,
      artworkHeight: size,
      artworkQuality: FilterQuality.high,
      artworkFit: BoxFit.cover,
      artworkBorder: BorderRadius.circular(borderRadius),
      size: !size.isFinite ? 1000 : size > 100 ? 500 : 200,
      quality: 100,
      nullArtworkWidget: _placeholder(),
    ));
  }
}