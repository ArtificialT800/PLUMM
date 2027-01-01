import 'dart:async';
import 'package:plumm/utils/desktop_route.dart';
import 'package:plumm/theme.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/utils/snack_bar_utils.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/utils/playlist_import.dart';
import 'package:plumm/screens/playlist_detail_screen.dart';
import 'package:plumm/widgets/song_option_tile.dart';
import 'package:plumm/widgets/playlist_cover.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:convert';

class PlaylistsScreen extends StatefulWidget {
  const PlaylistsScreen({super.key});

  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  List<Map<String, dynamic>> _playlists = [];
  PlayerController? _playerController;
  int _lastPlaylistVersion = 0;
  Timer? _reload;

  @override
  void initState() {
    super.initState();
    _loadPlaylists();
    DatabaseHelper.playlistsChanged.addListener(_onDatabaseChange);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _playerController = context.read<PlayerController>();
      _lastPlaylistVersion = _playerController!.playlistVersion;
      _playerController!.addListener(_onControllerUpdate);
    });
  }

  void _onControllerUpdate() {
    if (!mounted) return;
    final version = _playerController?.playlistVersion ?? 0;
    if (version != _lastPlaylistVersion) {
      _lastPlaylistVersion = version;
      _loadPlaylists();
    }
  }

  // Keeps the song counts right when a playlist is edited from somewhere else.
  void _onDatabaseChange() {
    _reload?.cancel();
    _reload = Timer(const Duration(milliseconds: 250), _loadPlaylists);
  }

  @override
  void dispose() {
    _playerController?.removeListener(_onControllerUpdate);
    DatabaseHelper.playlistsChanged.removeListener(_onDatabaseChange);
    _reload?.cancel();
    super.dispose();
  }

  Future<void> _loadPlaylists() async {
    try {
      final playlists = await DatabaseHelper.getPlaylists();
      if (!mounted) return;
      setState(() => _playlists = playlists);
    } catch (e) {
      debugPrint('Error loading playlists: $e');
    }
  }

  Future<void> _createPlaylist() async {
    final nameController = TextEditingController();
    final descController = TextEditingController();

    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXL)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                    child: const Icon(Icons.queue_music_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 14),
                  const Text(
                    'New Playlist',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ],
              ),

              const SizedBox(height: 24),
              const Text('Name', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white54, letterSpacing: 1)),
              const SizedBox(height: 8),
              TextField(
                controller: nameController,
                autofocus: true,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: 'My Playlist...',
                  hintStyle: const TextStyle(color: Colors.white24),
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.06),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                    borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.3)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                    borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                    borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.6), width: 1.5),
                  ),
                ),
              ),
              
              const SizedBox(height: 16),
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
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                    borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                    borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.6), width: 1.5),
                  ),
                ),
              ),
              
              const SizedBox(height: 28),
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
                        try {
                          await DatabaseHelper.createPlaylist(
                            nameController.text.trim(),
                            description: descController.text.trim().isEmpty ? null : descController.text.trim(),
                          );
                          if (mounted) Navigator.pop(context);
                          await _loadPlaylists();
                        } catch (e) {
                          debugPrint('Error creating playlist: $e');
                        }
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
                          child: Text('Create', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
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
    );
  }

  Future<void> _importPlaylist({String? jsonContent}) async {
    if (jsonContent == null) {
      const typeGroup = XTypeGroup(label: 'Plumm Playlist', extensions: ['plumm']);
      final file = await openFile(acceptedTypeGroups: [typeGroup]);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      jsonContent = utf8.decode(bytes, allowMalformed: true);
    }

    final controller = context.read<PlayerController>();
    final result = await importPlaylistFromJson(jsonContent, controller);
    if (!mounted) return;

    if (result == null) {
      plummSnackBar(context, 'Invalid playlist file', color: Colors.red);
      return;
    }

    if (result.matched.isNotEmpty) {
      await _loadPlaylists();
      if (!mounted) return;
    }

    showPlaylistImportResultSheet(context, result);
  }

  Future<void> _showPlaylistOptions(BuildContext outerContext, Map<String, dynamic> playlist) async {
    showModalBottomSheet(
      context: outerContext,
      useRootNavigator: true,
      backgroundColor: AppTheme.surface,
      shape: AppTheme.bottomSheetShape,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 36, height: 4,
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Text(playlist['Name'] as String, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
          const Divider(color: Colors.white10, height: 1),
          SongOptionTile(icon: Icons.edit_rounded, label: 'Edit playlist', onTap: () {
            Navigator.pop(context);
            _editPlaylist(outerContext, playlist);
          }),
          SongOptionTile(icon: Icons.delete_outline_rounded, label: 'Delete playlist', color: Colors.red, onTap: () {
            Navigator.pop(context);
            _deletePlaylist(playlist['ID'] as int);
          }),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Future<void> _editPlaylist(BuildContext outerContext, Map<String, dynamic> playlist) async {
    final nameController = TextEditingController(text: playlist['Name'] as String);
    final descController = TextEditingController(text: playlist['Description'] as String? ?? '');
    String? coverPath = playlist['Cover_path'] as String?;

    await showModalBottomSheet(
      context: outerContext,
      useRootNavigator: true,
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                          if (mounted) Navigator.pop(context);
                          await _loadPlaylists();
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
    );
  }

  Future<void> _deletePlaylist(int id) async {
    try {
      await DatabaseHelper.deletePlaylist(id);
      await _loadPlaylists();
    } catch (e) {
      debugPrint('Error deleting playlist: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: PageAppBar(AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Playlists', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
        actions: [
          IconButton(
            onPressed: _importPlaylist,
            icon: const Icon(Icons.file_download_outlined, color: AppTheme.primary, size: 24),
            tooltip: 'Import Playlists',
          ),
          IconButton(
            onPressed: _createPlaylist,
            icon: const Icon(Icons.add, color: AppTheme.primary, size: 28),
          ),
        ],
      )),
      body: PageGutter(builder: (context, gutter) => Column(
        children: [
          Expanded(
            child: _playlists.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.queue_music_rounded, size: 64, color: Colors.white12),
                        const SizedBox(height: 16),
                        const Text('No Playlists yet', style: TextStyle(color: Colors.white38)),
                        const SizedBox(height: 8),
                        TextButton(onPressed: _createPlaylist, child: const Text('Create one', style: TextStyle(color: Color(0xFF7C4DFF)))),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadPlaylists,
                    color: AppTheme.primary,
                    backgroundColor: AppTheme.surface,
                    child: ListView.builder(
                      padding: EdgeInsets.symmetric(horizontal: 16 + gutter, vertical: 16),
                      itemCount: _playlists.length,
                      itemBuilder: (context, index) {
                        final playlist = _playlists[index];
                        return GestureDetector(
                          onTap: () async {
                            await Navigator.push(
                              context,
                              desktopRoute(PlaylistDetailScreen(
                                  playlistId: playlist['ID'] as int,
                                  playlistName: playlist['Name'] as String,
                                  coverPath: playlist['Cover_path'] as String?,
                                  description: playlist['Description'] as String?,
                                  onUpdated: _loadPlaylists,
                                ), openPlaylistId: playlist['ID'] as int),
                            );
                            await _loadPlaylists();
                          },
                          onLongPress: () => _showPlaylistOptions(context, playlist),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                              color: AppTheme.surface,
                              border: Border.all(color: AppTheme.primary.withOpacity(0.15)),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primary.withOpacity(0.08),
                                  blurRadius: 16,
                                  spreadRadius: 2,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Stack(
                                  children: [
                                    PlaylistCover(path: playlist['Cover_path'] as String?, size: 90, borderRadius: AppTheme.radiusLarge),
                                    Positioned(
                                      bottom: 6, left: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.black54,
                                          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                                        ),
                                        child: Text('${playlist['song_count'] ?? 0} songs', style: const TextStyle(fontSize: 10, color: Colors.white70, fontWeight: FontWeight.w600)),
                                      ),
                                    ),
                                  ],
                                ),
                                
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(playlist['Name'] as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                                      if (playlist['Description'] != null &&
                                          (playlist['Description'] as String).isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(playlist['Description'] as String, style: const TextStyle(fontSize: 12, color: Colors.white38), maxLines: 2, overflow: TextOverflow.ellipsis),
                                      ] else ...[
                                        
                                        const SizedBox(height: 4),
                                        Text('Long press to edit', style: TextStyle(fontSize: 11, color: Colors.white24, fontStyle: FontStyle.italic)),
                                      ],
                                    ],
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.only(right: 12),
                                  child: Icon(Icons.chevron_right_rounded, color: Colors.white24, size: 20),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      )),
    );
  }
}