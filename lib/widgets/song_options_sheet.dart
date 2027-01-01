import 'package:plumm/theme.dart';
import 'package:plumm/utils/snack_bar_utils.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/song_option_tile.dart';
import 'package:plumm/widgets/playlist_cover.dart';
import 'package:plumm/screens/lyrics_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_media_delete/flutter_media_delete.dart';
import 'dart:io';

class _DragHandle extends StatelessWidget {
  final EdgeInsets margin;
  const _DragHandle({this.margin = const EdgeInsets.only(top: 12, bottom: 4)});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      width: 36,
      height: 4,
      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
    );
  }
}

class _SheetSongHeader extends StatelessWidget {
  final Song song;
  final double size;
  const _SheetSongHeader({required this.song, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CachedArtwork(songId: song.id, size: size, borderRadius: AppTheme.radiusSmall),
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
    );
  }
}

Future<void> showSongOptionsSheet(BuildContext context, Song song) async {
  final playerController = context.read<PlayerController>();
  final playlists = await DatabaseHelper.getPlaylists();
  if (!context.mounted) return;
  
  await showModalBottomSheet(
    context: context,
    backgroundColor: AppTheme.surface,
    useRootNavigator: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXL)),
    ),
    builder: (sheetCtx) => _SongOptionsContent(
      song: song,
      playlists: playlists,
      playerController: playerController,
      outerContext: context,
    ),
  );
}

class _SongOptionsContent extends StatelessWidget {
  final Song song;
  final List<Map<String, dynamic>> playlists;
  final PlayerController playerController;
  final BuildContext outerContext;
  
  const _SongOptionsContent({
    required this.song,
    required this.playlists,
    required this.playerController,
    required this.outerContext,
  });
  
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        
        const _DragHandle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: _SheetSongHeader(song: song, size: 48),
        ),
        const Divider(color: Colors.white10, height: 24),

        SongOptionTile(icon: Icons.playlist_play_rounded, label: 'Play next', onTap: () {
          Navigator.pop(context);
          playerController.playNext(song);
          plummSnackBar(outerContext, '${song.title} will play next');
        }),

        SongOptionTile(icon: Icons.queue_music_rounded, label: 'Add to playlist', onTap: () {
          Navigator.pop(context);
          _showPlaylistPicker(outerContext, song, playlists);
        }),

        SongOptionTile(icon: Icons.lyrics_outlined, label: 'View lyrics', onTap: () {
          Navigator.pop(context);
          Navigator.push(outerContext, MaterialPageRoute(builder: (_) => LyricsScreen(song: song)));
        }),

        SongOptionTile(icon: Icons.info_outline_rounded, label: 'Song info', onTap: () {
          Navigator.pop(context);
          _showSongInfo(outerContext, song);
        }),
        
        SongOptionTile(icon: Icons.sell_outlined, label: 'Edit genre', onTap: () {
          Navigator.pop(context);
          _showEditGenreSheet(outerContext, song, playerController);
        }),
        
        SongOptionTile(icon: Icons.remove_circle_outline_rounded, label: 'Remove from library', color: Colors.red, onTap: () {
          Navigator.pop(context);
          _showRemoveSheet(outerContext, song, playerController);
        }),

        const SizedBox(height: 16),
      ],
    );
  }
}

void _showPlaylistPicker(BuildContext context, Song song, List<Map<String, dynamic>> playlists) {
  showModalBottomSheet(
    context: context,
    backgroundColor: AppTheme.surface,
    useRootNavigator: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXL)),
    ),
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _DragHandle(),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Align(alignment: Alignment.centerLeft,
            child: Text('Add to playlist', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white))),
        ),
        if (playlists.isEmpty)
          const Padding(padding: EdgeInsets.all(20),
            child: Text('No playlists yet — create one first!', style: TextStyle(color: Colors.white38)))
        else
          ...playlists.map((playlist) => ListTile(
            leading: PlaylistCover(path: playlist['Cover_path'] as String?, size: 38, borderRadius: AppTheme.radiusSmall),
            title: Text(playlist['Name'] as String, style: const TextStyle(color: Colors.white)),
            onTap: () async {
              try {
                await DatabaseHelper.addSongToPlaylist(playlist['ID'] as int, song);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  plummSnackBar(context, 'Added to ${playlist['Name']}');
                }
              } catch (_) {}
            },
          )),
        const SizedBox(height: 16),
      ],
    ),
  );
}

void _showSongInfo(BuildContext context, Song song) {
  showModalBottomSheet(
    context: context,
    backgroundColor: AppTheme.surface,
    useRootNavigator: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXL)),
    ),
    builder: (_) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _DragHandle(margin: const EdgeInsets.only(bottom: 16)),
          Row(
            children: [
              CachedArtwork(songId: song.id, size: 72, borderRadius: AppTheme.radiusMedium),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(song.artist, style: const TextStyle(fontSize: 13, color: AppTheme.primary)),
                    const SizedBox(height: 4),
                    Text(song.assetPath.split('/').last, style: const TextStyle(fontSize: 11, color: Colors.white24), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    ),
  );
}

void _showEditGenreSheet(BuildContext context, Song song, PlayerController playerController) {
  final currentGenre = playerController.genreOf(song.id) ?? '';
  final controller = TextEditingController(text: currentGenre);
  
  showModalBottomSheet(
    context: context,
    backgroundColor: AppTheme.surface,
    isScrollControlled: true,
    useRootNavigator: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXL)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _DragHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: _SheetSongHeader(song: song),
          ),
          const Divider(color: Colors.white10, height: 1),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(color: Colors.white, fontSize: 15),
              decoration: InputDecoration(
                labelText: 'Genre',
                labelStyle: const TextStyle(color: Colors.white38),
                hintText: 'e.g. Pop, Jazz, Hip-Hop',
                hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
                filled: true,
                fillColor: Colors.white.withOpacity(0.07),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium), borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.6))),
                suffixIcon: IconButton(icon: const Icon(Icons.clear, color: Colors.white24, size: 18), onPressed: () => controller.clear()),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: Row(
              children: [
                Expanded(child: GestureDetector(
                  onTap: () async {
                    await DatabaseHelper.clearGenreOverride(song.id);
                    if (!ctx.mounted) return;
                    playerController.updateGenreOverride(song.id, null);
                    Navigator.pop(ctx);
                    plummSnackBar(context, 'Genre reset to original', color: AppTheme.surface);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.07), borderRadius: BorderRadius.circular(AppTheme.radiusFull)),
                    child: const Center(child: Text('Reset', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white54))),
                  ),
                )),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: GestureDetector(
                  onTap: () async {
                    final newGenre = controller.text.trim();
                    if (newGenre.isEmpty) {
                      await DatabaseHelper.clearGenreOverride(song.id);
                      if (!ctx.mounted) return;
                      playerController.updateGenreOverride(song.id, null);
                    } else {
                      await DatabaseHelper.saveGenreOverride(song.id, newGenre);
                      if (!ctx.mounted) return;
                      playerController.updateGenreOverride(song.id, newGenre);
                    }
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    plummSnackBar(context, newGenre.isEmpty ? 'Genre reset' : 'Genre updated to "$newGenre"');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [AppTheme.primary, AppTheme.secondary], begin: Alignment.centerLeft, end: Alignment.centerRight),
                      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                    ),
                    child: const Center(child: Text('Save', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white))),
                  ),
                )),
              ],
            ),
          ),
        ],
      ),
    ),
  ).whenComplete(() => controller.dispose());
}

void _showRemoveSheet(BuildContext context, Song song, PlayerController playerController) {
  showModalBottomSheet(
    context: context,
    backgroundColor: AppTheme.surface,
    useRootNavigator: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXL)),
    ),
    builder: (sheetCtx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _DragHandle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: _SheetSongHeader(song: song),
        ),

        const Divider(color: Colors.white10, height: 24),
        SongOptionTile(icon: Icons.visibility_off_rounded, label: 'Hide from library', onTap: () async {
          Navigator.pop(sheetCtx);
          final confirm = await _confirmDialog(context,
            title: 'Hide song?',
            message: 'This song will be hidden from your library. The file stays on your device.',
            confirmLabel: 'Hide',
            confirmColor: Colors.orange,
          );
          if (!confirm || !context.mounted) return;
          await DatabaseHelper.hideSong(song.id);
          await playerController.reloadSongs();
          if (!context.mounted) return;
          plummSnackBar(context, '${song.title} hidden', color: AppTheme.surface);
        }),

        SongOptionTile(icon: Icons.delete_forever_rounded, label: 'Delete from device', color: Colors.red, onTap: () async {
          Navigator.pop(sheetCtx);
          final confirm = await _confirmDialog(context,
            title: 'Delete permanently?',
            message: 'This will delete "${song.title}" from your device. This cannot be undone.',
            confirmLabel: 'Delete',
            confirmColor: Colors.red,
          );
          if (!confirm || !context.mounted) return;
          try {
            await FlutterMediaDelete.deleteMediaFile(song.assetPath);
            await DatabaseHelper.deleteSongCompletely(song.id);
            if (!context.mounted) return;
            await playerController.reloadSongs();
            if (!context.mounted) return;
            plummSnackBar(context, '${song.title} deleted', color: Colors.red.shade900);
          } catch (e) {
            if (!context.mounted) return;
            plummSnackBar(context, 'Could not delete file', color: Colors.red);
          }
        }),

        const SizedBox(height: 16),
      ],
    ),
  );
}

Future<bool> _confirmDialog(BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required Color confirmColor,
}) async {
  return await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLarge)),
      title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
      content: Text(message, style: const TextStyle(color: Colors.white54, fontSize: 14, height: 1.5)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel', style: TextStyle(color: Colors.white38))),
        TextButton(onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel, style: TextStyle(color: confirmColor, fontWeight: FontWeight.w800))),
      ],
    ),
  ) ?? false;
}