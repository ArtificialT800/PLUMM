import 'package:plumm/theme.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// The wide Windows Home banner: the current cover as a record sleeve with the
// disc peeking out. Nothing animates, so it costs nothing while idle.
class VinylBanner extends StatelessWidget {
  final String greeting;
  // Recently played songs, offered when nothing is loaded in the player.
  final List<Song> recents;
  // Shown when there is no current song and no history yet.
  final Widget fallback;

  const VinylBanner({super.key, required this.greeting, required this.recents, required this.fallback});

  void _surprise(BuildContext context) {
    final controller = context.read<PlayerController>();
    final queue = controller.allSongs.map(controller.songModelToSong).toList()..shuffle();
    if (queue.isNotEmpty) controller.loadSong(queue, 0);
  }

  @override
  Widget build(BuildContext context) {
    final current = context.select<PlayerController, Song?>((c) => c.currentSong);
    final isPlaying = context.select<PlayerController, bool>((c) => c.isPlaying);
    // Only read while paused, so playback does not rebuild the banner every second.
    final position = context.select<PlayerController, int>((c) => c.isPlaying ? 0 : c.position.inSeconds);

    final song = current ?? (recents.isEmpty ? null : recents.first);
    if (song == null) return fallback;

    final controller = context.read<PlayerController>();
    final String title;
    final String line;
    if (current == null) {
      title = 'Back to this one?';
      line = '${song.title} by ${song.artist}.';
    } else if (isPlaying) {
      title = 'Spinning now';
      line = '${song.title} by ${song.artist}.';
    } else {
      title = 'Still on this one?';
      line = '${song.title} by ${song.artist}. The needle is ${controller.format(Duration(seconds: position))} in.';
    }

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusXL),
        color: AppTheme.primary.withOpacity(0.16),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            _sleeve(song),
            const SizedBox(width: 24),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(greeting.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: Colors.white60), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  Text(title, style: TextStyle(fontSize: constraints.maxWidth >= 640 ? 34 : 26, fontWeight: FontWeight.w900, height: 1.15, color: Colors.white)),
                  const SizedBox(height: 8),
                  Text(line, style: const TextStyle(fontSize: 14, color: Colors.white60), maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(foregroundColor: Colors.white),
                        onPressed: () => current == null ? controller.loadSong(List<Song>.from(recents), 0) : controller.togglePlay(),
                        icon: Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 20),
                        label: Text(isPlaying ? 'Lift the needle' : 'Drop the needle'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white30)),
                        onPressed: () => _surprise(context),
                        icon: const Icon(Icons.shuffle_rounded, size: 18),
                        label: const Text('Surprise me'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sleeve(Song song) {
    return SizedBox(
      width: 272,
      height: 188,
      child: Stack(
        children: [
          const Positioned(left: 94, top: 5, width: 178, height: 178, child: RepaintBoundary(child: CustomPaint(painter: _RecordPainter()))),
          Container(
            decoration: BoxDecoration(
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.45), blurRadius: 24, offset: const Offset(10, 0))],
            ),
            child: CachedArtwork(songId: song.id, size: 188, borderRadius: AppTheme.radiusSmall),
          ),
        ],
      ),
    );
  }
}

class _RecordPainter extends CustomPainter {
  const _RecordPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    canvas.drawCircle(centre, radius, Paint()..color = const Color(0xFF121016));
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFF2A2433);
    for (var r = radius - 4; r > radius * 0.4; r -= 5) {
      canvas.drawCircle(centre, r, groove);
    }
    canvas.drawCircle(centre, radius * 0.34, Paint()..color = AppTheme.secondary);
    canvas.drawCircle(centre, 4, Paint()..color = AppTheme.background);
  }

  @override
  bool shouldRepaint(_RecordPainter oldDelegate) => false;
}