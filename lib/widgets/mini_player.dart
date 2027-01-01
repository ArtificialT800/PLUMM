import 'package:plumm/theme.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/animated_equalizer.dart';
import 'package:plumm/widgets/seek_bar.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/utils/desktop_route.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/screens/now_playing_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:io';

class MiniPlayer extends StatefulWidget {
  const MiniPlayer({super.key});

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> {
  void _openNowPlaying() {
    Navigator.push(context, SlideUpRoute(page: const NowPlayingScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final currentSong = context.select<PlayerController, Song?>((c) => c.currentSong);
    final isPlaying = context.select<PlayerController, bool>((c) => c.isPlaying);

    // On Windows the shell around artist and playlist pages shows the mini player.
    final hidden = InDesktopShell.of(context);
    if (currentSong == null || hidden) return const SizedBox.shrink();

    final Widget content;
    if (isWideLayout(context)) {
      content = _wideContent(currentSong, isPlaying);
    } else if (Platform.isWindows) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _compactRow(currentSong, isPlaying),
          const SizedBox(height: 4),
          const SeekBar(),
        ],
      );
    } else {
      content = _compactRow(currentSong, isPlaying);
    }

    final player = GestureDetector(
      onTap: _openNowPlaying,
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
        child: content,
      ),
    );

    if (!Platform.isWindows) return player;
    return MouseRegion(cursor: SystemMouseCursors.click, child: player);
  }

  Widget _songText(Song song) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children:[
        Text(song.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
        Text(song.artist, style: const TextStyle(color: Colors.grey, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }

  // The phone layout, also used by a narrow desktop window.
  Widget _compactRow(Song song, bool isPlaying) {
    return Row(
      children:[
        CachedArtwork(songId: song.id, size: 48),
        const SizedBox(width: 12),
        Expanded(child: _songText(song)),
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
    );
  }

  // Three columns: song on the left, transport and seek in the middle, volume on the right.
  Widget _wideContent(Song song, bool isPlaying) {
    final shuffle = context.select<PlayerController, bool>((c) => c.shuffle);
    final repeat = context.select<PlayerController, PlayerRepeatMode>((c) => c.repeat);
    final volume = context.select<PlayerController, double>((c) => c.volume);
    final controller = context.read<PlayerController>();

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Row(
            children: [
              CachedArtwork(songId: song.id, size: 56),
              const SizedBox(width: 14),
              Expanded(child: _songText(song)),
              const SizedBox(width: 12),
            ],
          ),
        ),
        Expanded(
          flex: 5,
          // Clicks between the controls should not open Now Playing.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Shuffle (Ctrl+S)',
                      visualDensity: VisualDensity.compact,
                      onPressed: controller.toggleShuffle,
                      icon: Icon(Icons.shuffle_rounded, size: 20, color: shuffle ? AppTheme.primary : Colors.white38),
                    ),
                    IconButton(
                      tooltip: 'Previous (Ctrl+Left)',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => controller.skipPrev(fromUser: true),
                      icon: const Icon(Icons.skip_previous_rounded, size: 28),
                    ),
                    IconButton(
                      tooltip: isPlaying ? 'Pause (Space)' : 'Play (Space)',
                      visualDensity: VisualDensity.compact,
                      onPressed: controller.togglePlay,
                      icon: Icon(isPlaying ? Icons.pause_circle : Icons.play_circle, size: 36, color: AppTheme.primary),
                    ),
                    IconButton(
                      tooltip: 'Next (Ctrl+Right)',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => controller.skipNext(fromUser: true),
                      icon: const Icon(Icons.skip_next_rounded, size: 28),
                    ),
                    IconButton(
                      tooltip: 'Repeat (Ctrl+R)',
                      visualDensity: VisualDensity.compact,
                      onPressed: controller.toggleRepeat,
                      icon: Icon(
                        repeat == PlayerRepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                        size: 20,
                        color: repeat == PlayerRepeatMode.off ? Colors.white38 : AppTheme.primary,
                      ),
                    ),
                  ],
                ),
                const SeekBar(),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Icon(
                volume == 0 ? Icons.volume_off_rounded : volume < 0.5 ? Icons.volume_down_rounded : Icons.volume_up_rounded,
                color: Colors.white38,
                size: 20,
              ),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: ExcludeFocus(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                        activeTrackColor: Colors.white54,
                        inactiveTrackColor: Colors.white12,
                        thumbColor: Colors.white70,
                      ),
                      child: Slider(value: volume, onChanged: controller.setVolume),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}