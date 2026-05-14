import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/theme.dart';
import 'package:plumm/screens/now_playing_screen.dart';
import 'package:plumm/screens/lyrics_screen.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/widgets/song_list_tile.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/artist_avatar.dart';
import 'package:plumm/widgets/mini_player.dart';
import 'package:plumm/widgets/animated_equalizer.dart';
import 'package:plumm/widgets/song_options_sheet.dart';
import 'package:plumm/widgets/song_option_tile.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class GroupDetailScreen extends StatelessWidget {
  final String name;
  final String type;
  final List<Song> songs;
  
  const GroupDetailScreen({super.key, required this.name, required this.type, required this.songs});

  @override
  Widget build(BuildContext context) {
    final controller = context.read<PlayerController>();
    final currentSongId = context.select<PlayerController, int?>((c) => c.currentSong?.id);
    final isArtist = type == 'artist';

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                if (isArtist)
                  SliverToBoxAdapter(
                    child: _ArtistHeader(name: name, fallbackSongId: songs.first.id),
                  )
                else
                  SliverToBoxAdapter(
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                        child: Row(
                          children: [
                            IconButton(icon: const Icon(Icons.keyboard_arrow_down, size: 32), onPressed: () => Navigator.pop(context)),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  Text('${songs.length} songs', style: TextStyle(fontSize: 12, color: AppTheme.primary)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final song = songs[index];
                        final isPlaying = currentSongId == song.id;
                        return SongListTile(
                          song: song,
                          isPlaying: isPlaying,
                          onTap: () {
                            controller.loadSong(songs, index);
                            Navigator.push(context, SlideUpRoute(page: const NowPlayingScreen()));
                          },
                          onOptions: () => showSongOptionsSheet(context, song),
                        );
                      },
                      childCount: songs.length,
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
              ],
            ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }
}

class _ArtistHeader extends StatelessWidget {
  final String name;
  final int fallbackSongId;
  
  const _ArtistHeader({required this.name, required this.fallbackSongId});
  
  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    
    return SizedBox(
      height: 260 + topPadding,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ArtistAvatar(
            artistName: name,
            fallbackSongId: fallbackSongId,
            size: double.infinity,
            circular: false,
          ),

          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppTheme.background.withOpacity(0.55),
                  Colors.transparent,
                  Colors.transparent,
                  AppTheme.background.withOpacity(0.85),
                  AppTheme.background,
                ],
                stops: const [0.0, 0.2, 0.55, 0.82, 1.0],
              ),
            ),
          ),

          Positioned(
            top: topPadding + 8,
            left: 4,
            child: IconButton(
              icon: const Icon(Icons.keyboard_arrow_down,
                  size: 32, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
          ),

          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    shadows: [
                      Shadow(
                        color: Colors.black54,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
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
}