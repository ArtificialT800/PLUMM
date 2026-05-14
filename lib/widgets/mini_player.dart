import 'package:plumm/theme.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/animated_equalizer.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/screens/now_playing_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class MiniPlayer extends StatefulWidget {
  const MiniPlayer({super.key});

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> {
  @override
  Widget build(BuildContext context) {
    final currentSong = context.select<PlayerController, Song?>((c) => c.currentSong);
    final isPlaying = context.select<PlayerController, bool>((c) => c.isPlaying);

    if (currentSong == null) return const SizedBox.shrink();

    return GestureDetector(
      onTap: () {
        Navigator.push(context, SlideUpRoute(page: const NowPlayingScreen()));
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors:[
              AppTheme.primary.withOpacity(0.3),
              AppTheme.secondary.withOpacity(0.2),
            ],
          ),
          border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
          boxShadow:[
            BoxShadow(
              color: AppTheme.primary.withOpacity(0.2),
              blurRadius: 20,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children:[
            CachedArtwork(songId: currentSong.id, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children:[
                  Text(currentSong.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), overflow: TextOverflow.ellipsis),
                  Text(currentSong.artist, style: const TextStyle(color: Colors.grey, fontSize: 12), overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            GestureDetector(
              onTap: () => context.read<PlayerController>().skipPrev(fromUser: true),
              child: const Icon(Icons.skip_previous_rounded, size: 32),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => context.read<PlayerController>().togglePlay(),
              child: Icon(isPlaying ? Icons.pause_circle : Icons.play_circle, size: 40, color: AppTheme.primary),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => context.read<PlayerController>().skipNext(fromUser: true),
              child: const Icon(Icons.skip_next, size: 32),
            ),
          ],
        ),
      ),
    );
  }
}