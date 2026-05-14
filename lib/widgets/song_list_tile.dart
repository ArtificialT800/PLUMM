import 'package:plumm/theme.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/animated_equalizer.dart';
import 'package:flutter/material.dart';

class SongListTile extends StatelessWidget {
  final Song song;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback? onOptions;
  final String? heroTag;

  const SongListTile({
    super.key,
    required this.song,
    required this.isPlaying,
    required this.onTap,
    this.onOptions,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    Widget artwork = CachedArtwork(songId: song.id, size: 48, borderRadius: AppTheme.radiusSmall);
    if (heroTag != null) {
      artwork = Hero(tag: heroTag!, child: artwork);
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          color: isPlaying ? AppTheme.primary.withOpacity(0.15) : Colors.transparent,
          border: isPlaying ? Border.all(color: AppTheme.primary.withOpacity(0.3)) : null,
        ),
        child: Row(
          children: [
            artwork,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(song.title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: isPlaying ? AppTheme.primary : Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(song.artist, style: const TextStyle(fontSize: 12, color: Colors.white38), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if (isPlaying) const AnimatedEqualizer(),
            if (onOptions != null)
              GestureDetector(
                onTap: onOptions,
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.more_vert, color: Colors.white24, size: 20),
                ),
              ),
          ],
        ),
      ),
    );
  }
}