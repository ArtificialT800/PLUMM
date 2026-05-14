import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';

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
 
  @override
  Widget build(BuildContext context) {
    final key = '${songId}_${size}_$borderRadius';
    return _artworkCache.putIfAbsent(key, () => QueryArtworkWidget(
      id: songId,
      type: ArtworkType.AUDIO,
      artworkWidth: size,
      artworkHeight: size,
      artworkQuality: FilterQuality.high,
      artworkFit: BoxFit.cover,
      artworkBorder: BorderRadius.circular(borderRadius),
      size: size.isFinite && size > 100 ? 500 : 200,
      quality: 100,
      nullArtworkWidget: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.grey[800],
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: Icon(Icons.music_note, size: size.isFinite ? size * 0.4 : 40, color: Colors.grey[600]),
      ),
    ));
  }
}