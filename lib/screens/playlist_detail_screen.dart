import 'package:plumm/theme.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/models/missing_track.dart';
import 'package:plumm/widgets/missing_tracks_sheet.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/widgets/song_list_tile.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/animated_equalizer.dart';
import 'package:plumm/widgets/song_option_tile.dart';
import 'package:plumm/widgets/mini_player.dart';
import 'package:plumm/widgets/playlist_cover.dart';
import 'package:plumm/widgets/detail_view.dart';
import 'package:plumm/utils/snack_bar_utils.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/screens/now_playing_screen.dart';
import 'package:plumm/screens/lyrics_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class PlaylistDetailScreen extends StatefulWidget {
  final int playlistId;
  final String playlistName;
  final String? coverPath;
  final String? description;
  final Future<void> Function()? onUpdated;

  const PlaylistDetailScreen({super.key, required this.playlistId, required this.playlistName, this.coverPath, this.description, this.onUpdated});

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  List<Song> _songs = [];
  List<MissingTrack> _missing = [];
  // Held here so the header changes as soon as an edit is saved.
  late String _name = widget.playlistName;
  late String? _coverPath = widget.coverPath;
  late String? _description = widget.description;

  @override
  void initState() {
    super.initState();
    _loadSongs();
  }

  Future<void> _loadSongs() async {
    try {

      if (!mounted) return;

      final songs = await DatabaseHelper.getPlaylistSongs(widget.playlistId);
      final missing = await DatabaseHelper.getMissingTracks(widget.playlistId);
      if (!mounted) return;
      setState(() {
        _songs = songs;
        _missing = missing;
      });
    } catch (e) {
      debugPrint('Error loading playlist songs: $e');
    }
  }
  
  void _showSongOptions(BuildContext context, Song song) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: AppTheme.bottomSheetShape,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 4),
            width: 36, height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Row(
              children: [
                CachedArtwork(songId: song.id, size: 48, borderRadius: AppTheme.radiusSmall),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(song.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(song.artist, style: const TextStyle(fontSize: 12, color: Colors.white38), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white10, height: 24),

          SongOptionTile(icon: Icons.remove_circle_outline, label: 'Remove from playlist', color: Colors.red, onTap: () async {
            Navigator.pop(context);
            try {
              await DatabaseHelper.removeSongFromPlaylist(widget.playlistId, song.id);
              await _loadSongs();
            } catch (e) {
              debugPrint('Error removing song: $e');
            }
          }),
          SongOptionTile(icon: Icons.play_arrow_rounded, label: 'Play now', onTap: () {
            Navigator.pop(context);
            context.read<PlayerController>().loadSong(_songs, _songs.indexOf(song));
            Navigator.push(context, SlideUpRoute(page: const NowPlayingScreen()));
          }),
          SongOptionTile(icon: Icons.playlist_play_rounded, label: 'Play next', onTap: () {
            Navigator.pop(context);
            context.read<PlayerController>().playNext(song);
            plummSnackBar(context, '${song.title} will play next');
          }),
          SongOptionTile(icon: Icons.lyrics_outlined, label: 'View lyrics', onTap: () {
            Navigator.pop(context);
            Navigator.push(context, MaterialPageRoute(builder: (context) => LyricsScreen(song: song)));
          }),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Future<void> _editPlaylist(BuildContext context, Map<String, dynamic> playlist) async {
    final nameController = TextEditingController(text: playlist['Name'] as String);
    final descController = TextEditingController(text: playlist['Description'] as String? ?? '');
    String? coverPath = playlist['Cover_path'] as String?;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Container(
            decoration: const BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXL)),
            ),
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // handle
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 20),
                      width: 36, height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // icon + title
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [AppTheme.primary.withOpacity(0.3), AppTheme.secondary.withOpacity(0.2)],
                          ),
                          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                        ),
                        child: const Icon(Icons.edit_rounded, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 14),
                      const Text(
                        'Edit Playlist',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),
                  // cover picker
                  const Text('Cover', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white54, letterSpacing: 1)),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () async {
                      final picker = ImagePicker();
                      final image = await picker.pickImage(source: ImageSource.gallery);
                      if (image != null) setSheetState(() => coverPath = image.path);
                    },
                    child: PlaylistCover(path: coverPath, size: 80, borderRadius: AppTheme.radiusMedium),
                  ),

                  const SizedBox(height: 20),
                  // name field
                  const Text('Name', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white54, letterSpacing: 1)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameController,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      hintText: 'Playlist name...',
                      hintStyle: const TextStyle(color: Colors.white24),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.06),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                        borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                        borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.6), width: 1.5),
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium)),
                    ),
                  ),

                  const SizedBox(height: 16),
                  // description field
                  const Text('Description', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white54, letterSpacing: 1)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: descController,
                    style: const TextStyle(color: Colors.white),
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: 'Optional...',
                      hintStyle: const TextStyle(color: Colors.white24),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.06),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                        borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                        borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.6), width: 1.5),
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium)),
                    ),
                  ),

                  const SizedBox(height: 28),
                  // buttons
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                            ),
                            child: const Center(
                              child: Text('Cancel', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w600)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: GestureDetector(
                          onTap: () async {
                            if (nameController.text.trim().isEmpty) return;
                            await DatabaseHelper.updatePlaylist(
                              playlist['ID'] as int,
                              name: nameController.text.trim(),
                              coverPath: coverPath,
                              description: descController.text.trim().isEmpty ? null : descController.text.trim(),
                            );

                            if (mounted) {
                              setState(() {
                                _name = nameController.text.trim();
                                _coverPath = coverPath;
                                if (descController.text.trim().isNotEmpty) _description = descController.text.trim();
                              });
                            }

                            if (widget.onUpdated != null) {
                              await widget.onUpdated!();
                            }

                            if (mounted) Navigator.pop(context);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppTheme.primary, AppTheme.secondary],
                              ),
                              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primary.withOpacity(0.4),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Text('Save', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openEditor() {
    _editPlaylist(context, {
      'ID': widget.playlistId,
      'Name': _name,
      'Cover_path': _coverPath,
      'Description': _description,
    });
  }

  Widget _notFoundButton(EdgeInsets padding) {
    return TextButton.icon(
      style: TextButton.styleFrom(padding: padding, foregroundColor: Colors.white54),
      icon: const Icon(Icons.help_outline_rounded, size: 16),
      label: Text('${_missing.length} not found', style: const TextStyle(fontSize: 12)),
      onPressed: () => showMissingTracksSheet(context, playlistId: widget.playlistId, onChanged: _loadSongs),
    );
  }

  Widget _buildWide(PlayerController controller) {
    final count = '${_songs.length} ${_songs.length == 1 ? 'song' : 'songs'}';
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: DetailView(
        backdrop: PlaylistCover(path: _coverPath, size: 32, borderRadius: 0),
        cover: (size) => PlaylistCover(path: _coverPath, size: size, borderRadius: AppTheme.radiusMedium),
        title: _name,
        subtitle: '$count, ${totalLength(_songs, controller.allSongs)}',
        description: _description,
        songs: _songs,
        extraAction: _missing.isEmpty ? null : _notFoundButton(const EdgeInsets.symmetric(horizontal: 8)),
        topAction: IconButton(icon: const Icon(Icons.edit_rounded, color: Colors.white70, size: 20), tooltip: 'Edit playlist', onPressed: _openEditor),
        emptyMessage: 'No songs yet\nRight click any song to add it',
        onOptions: (song) => _showSongOptions(context, song),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PlayerController>();
    if (isWideLayout(context)) return _buildWide(controller);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: PageAppBar(AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded, color: Colors.white38, size: 20),
            onPressed: _openEditor,
          ),
        ],
      )),
      body: PageGutter(builder: (context, gutter) => Column(
        children: [
          // header
          Padding(
            padding: EdgeInsets.fromLTRB(20 + gutter, 0, 20 + gutter, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // cover art
                PlaylistCover(path: _coverPath, size: 90, borderRadius: AppTheme.radiusMedium),

                const SizedBox(width: 16),
                // name + description
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _name,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (_description != null && _description!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          _description!,
                          style: const TextStyle(fontSize: 13, color: Colors.white38),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        '${_songs.length} ${_songs.length == 1 ? 'song' : 'songs'}',
                        style: TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600),
                      ),
                      if (_missing.isNotEmpty)
                        _notFoundButton(EdgeInsets.zero),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(color: Colors.white10, height: 1),
          // songs
          Expanded(
            child: _songs.isEmpty ? const Center(
              child: Text('No songs yet\nTap ··· on any song to add it', style: TextStyle(color: Colors.white38), textAlign: TextAlign.center)) : ListView.builder(
                padding: EdgeInsets.symmetric(horizontal: 12 + gutter, vertical: 8),
                itemCount: _songs.length,
                itemBuilder: (context, index) {
                  final song = _songs[index];
                  final isPlaying = controller.currentSong?.id == song.id;
                  return SongListTile(
                    song: song,
                    isPlaying: isPlaying,
                    onTap: () {
                      controller.loadSong(_songs, index);
                      Navigator.push(context, SlideUpRoute(page: const NowPlayingScreen()));
                    },
                    onOptions: () => _showSongOptions(context, song),
                  );
                },
              ),
          ),
          const MiniPlayer(),
        ],
      )),
    );
  }
}