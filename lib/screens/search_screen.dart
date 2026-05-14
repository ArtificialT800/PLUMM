import 'package:plumm/theme.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/widgets/song_list_tile.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/animated_equalizer.dart';
import 'package:plumm/widgets/song_option_tile.dart';
import 'package:plumm/widgets/song_options_sheet.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/screens/now_playing_screen.dart';
import 'package:plumm/screens/group_detail_screen.dart';
import 'package:plumm/screens/playlist_detail_screen.dart';
import 'package:plumm/screens/lyrics_screen.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'dart:io';
import 'dart:async';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';
  List<SongModel> _songResults = [];
  List<MapEntry<String, List<SongModel>>> _artistResults = [];
  List<MapEntry<String, List<SongModel>>> _albumResults = [];
  List<Map<String, dynamic>> _playlistResults = [];
  
  @override
  void initState() {
    super.initState();
  }
  
  @override
  void dispose() {
    _searchDebounce?.cancel();
    _controller.dispose();
    super.dispose();
  }
  
  Timer? _searchDebounce;
  
  void _search(String query, List<SongModel> allSongs) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      if (!mounted) return;
      final q = query.toLowerCase().trim();
      setState(() => _query = q);

      if (q.isEmpty) {
        setState(() {
          _songResults = [];
          _artistResults = [];
          _albumResults = [];
          _playlistResults = [];
        });
        return;
      }

      final songResults = allSongs.where((s) =>
        s.title.toLowerCase().contains(q) ||
        (s.artist ?? '').toLowerCase().contains(q)
      ).take(5).toList();

      final artistMap = <String, List<SongModel>>{};
      for (final song in allSongs) {
        final artist = song.artist ?? 'Unknown Artist';
        if (artist.toLowerCase().contains(q)) {
          artistMap.putIfAbsent(artist, () => []).add(song);
        }
      }

      final albumMap = <String, List<SongModel>>{};
      for (final song in allSongs) {
        final album = song.album ?? 'Unknown Album';
        if (album.toLowerCase().contains(q)) {
          albumMap.putIfAbsent(album, () => []).add(song);
        }
      }

      final playlists = await DatabaseHelper.getPlaylists();
      if (!mounted) return;

      setState(() {
        _songResults = songResults;
        _artistResults = artistMap.entries.take(4).toList();
        _albumResults = albumMap.entries.take(4).toList();
        _playlistResults = playlists.where((p) =>
          (p['Name'] as String).toLowerCase().contains(q)
        ).take(4).toList();
      });
    });
  }
  
  @override
  Widget build(BuildContext context) {
    final currentSongId = context.select<PlayerController, int?>((c) => c.currentSong?.id);
    final controller = context.read<PlayerController>();
    final hasResults = _songResults.isNotEmpty || _artistResults.isNotEmpty || _albumResults.isNotEmpty || _playlistResults.isNotEmpty;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 16, 16, 12),
            child: TextField(
              controller: _controller,
              onChanged: (q) => _search(q, context.read<PlayerController>().allSongs),
              autofocus: false,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search songs, artists, albums..',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.search, color: Colors.white38),
                suffixIcon: _query.isNotEmpty
                    ? GestureDetector(
                        onTap: () {
                          _controller.clear();
                          _search('', context.read<PlayerController>().allSongs);
                        },
                        child: const Icon(Icons.clear, color: Colors.white38),
                      )
                    : null,
                filled: true,
                fillColor: Colors.white.withOpacity(0.07),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          Expanded(
            child: _query.isEmpty ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.search_rounded, size: 64, color: Colors.white12),
                  const SizedBox(height: 16),
                  const Text('Search your library', style: TextStyle(color: Colors.white38, fontSize: 16)),
                  const SizedBox(height: 6),
                  const Text('Songs, artists, albums', style: TextStyle(color: Colors.white24, fontSize: 13)),
                ],
              ),
            ) : !hasResults ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.music_off_rounded, size: 64, color: Colors.white12),
                  const SizedBox(height: 16),
                  Text('No results for "$_query"', style: const TextStyle(color: Colors.white38, fontSize: 16)),
                ],
              ),
            ) : ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              children: [
                
                if (_songResults.isNotEmpty) ...[
                  _sectionHeader('Songs'),
                  ..._songResults.map((song) {
                    final isPlaying = currentSongId == song.id;
                    final songObj = Song.fromModel(song);
                    return SongListTile(
                      song: songObj,
                      isPlaying: isPlaying,
                      heroTag: 'artwork_${song.id}',
                      onTap: () {
                        final queue = _songResults.map((s) => Song.fromModel(s)).toList();
                        controller.loadSong(queue, _songResults.indexOf(song));
                        Navigator.push(context, SlideUpRoute(page: const NowPlayingScreen()));
                      },
                      onOptions: () => showSongOptionsSheet(context, songObj),
                    );
                  }),
                ],

                if (_artistResults.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _sectionHeader('Artists'),
                  ..._artistResults.map((entry) => GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => GroupDetailScreen(
                        name: entry.key,
                        type: 'artist',
                        songs: entry.value.map((s) => Song.fromModel(s)).toList(),
                      )),
                    ),
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          ClipOval(
                            child: CachedArtwork(songId: entry.value.first.id, size: 48, borderRadius: 0),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(entry.key, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                                Text('${entry.value.length} songs', style: const TextStyle(fontSize: 12, color: Colors.white38)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, color: Colors.white24, size: 20),
                        ],
                      ),
                    ),
                  )),
                ],

                if (_albumResults.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _sectionHeader('Albums'),
                  ..._albumResults.map((entry) => GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => GroupDetailScreen(
                        name: entry.key,
                        type: 'album',
                        songs: entry.value.map((s) => Song.fromModel(s)).toList(),
                      )),
                    ),
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          CachedArtwork(songId: entry.value.first.id, size: 48, borderRadius: AppTheme.radiusSmall),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(entry.key, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                                Text('${entry.value.length} songs', style: const TextStyle(fontSize: 12, color: Colors.white38)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, color: Colors.white24, size: 20),
                        ],
                      ),
                    ),
                  )),
                ],
                
                if (_playlistResults.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _sectionHeader('Playlists'),
                  ..._playlistResults.map((playlist) => GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => PlaylistDetailScreen(
                        playlistId: playlist['ID'] as int,
                        playlistName: playlist['Name'] as String,
                        coverPath: playlist['Cover_path'] as String?,
                        description: playlist['Description'] as String?,
                      )),
                    ),
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                            child: playlist['Cover_path'] != null
                                ? Image.file(File(playlist['Cover_path'] as String), width: 48, height: 48, fit: BoxFit.cover)
                                : Container(
                                    width: 48, height: 48,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                                      gradient: LinearGradient(colors: [
                                        AppTheme.primary.withOpacity(0.6),
                                        AppTheme.secondary.withOpacity(0.4),
                                      ]),
                                    ),
                                    child: const Icon(Icons.queue_music_rounded, color: Colors.white, size: 22),
                                  ),
                          ),

                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(playlist['Name'] as String, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                          const Icon(Icons.chevron_right_rounded, color: Colors.white24, size: 20),
                        ],
                      ),
                    ),
                  )),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
      child: Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.primary, letterSpacing: 1)),
    );
  }
}