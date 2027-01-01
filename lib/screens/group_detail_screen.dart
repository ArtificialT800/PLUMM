import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/theme.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/screens/now_playing_screen.dart';
import 'package:plumm/screens/lyrics_screen.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/widgets/song_list_tile.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/artist_avatar.dart';
import 'package:plumm/widgets/detail_view.dart';
import 'package:plumm/database/database_helper.dart';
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

    if (isWideLayout(context)) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: _WideGroup(name: name, isArtist: isArtist, songs: songs),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Column(
        children: [
          Expanded(
            child: PageGutter(builder: (context, gutter) => CustomScrollView(
              slivers: [
                if (isArtist)
                  SliverToBoxAdapter(child: _ArtistHeader(name: name, fallbackSongId: songs.first.id))
                else
                  SliverToBoxAdapter(
                    child: SafeArea(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(8 + gutter, 8, 16 + gutter, 0),
                        child: Row(
                          children: [
                            const BackButton(),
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
                  padding: EdgeInsets.symmetric(horizontal: 12 + gutter),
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
            )),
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
            child: const BackButton(color: Colors.white),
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

// A wide window would stretch the photo into a thin strip and crop the face,
// so it gets a round picture and a blurred backdrop, with the songs in columns.
class _WideGroup extends StatefulWidget {
  final String name;
  final bool isArtist;
  final List<Song> songs;

  const _WideGroup({required this.name, required this.isArtist, required this.songs});

  @override
  State<_WideGroup> createState() => _WideGroupState();
}

class _WideGroupState extends State<_WideGroup> {
  Map<int, int> _plays = {};

  @override
  void initState() {
    super.initState();
    _loadPlays();
  }

  Future<void> _loadPlays() async {
    final plays = await DatabaseHelper.getPlayCounts([for (final song in widget.songs) song.id]);
    if (mounted) setState(() => _plays = plays);
  }

  Widget _picture(double size) {
    final songId = widget.songs.first.id;
    if (widget.isArtist) return ArtistAvatar(artistName: widget.name, fallbackSongId: songId, size: size);
    return CachedArtwork(songId: songId, size: size, borderRadius: AppTheme.radiusMedium);
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<PlayerController>().allSongs;
    final songs = widget.songs;
    final played = _plays.values.fold(0, (sum, count) => sum + count);
    final subtitle = [
      '${songs.length} ${songs.length == 1 ? 'song' : 'songs'}',
      if (played > 0) '$played ${played == 1 ? 'play' : 'plays'} by you',
      totalLength(songs, library),
    ].join(', ');

    return DetailView(
      backdrop: widget.isArtist
          ? ArtistAvatar(artistName: widget.name, fallbackSongId: songs.first.id, size: 32, circular: false, radius: 0)
          : CachedArtwork(songId: songs.first.id, size: 32, borderRadius: 0),
      cover: _picture,
      title: widget.name,
      subtitle: subtitle,
      songs: songs,
      showAlbum: widget.isArtist,
      plays: _plays,
      onOptions: (song) => showSongOptionsSheet(context, song),
    );
  }
}