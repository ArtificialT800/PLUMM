import 'package:plumm/theme.dart';
import 'package:plumm/utils/snack_bar_utils.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:on_audio_query/on_audio_query.dart';

class HiddenSongsScreen extends StatefulWidget {
  const HiddenSongsScreen({super.key});

  @override
  State<HiddenSongsScreen> createState() => _HiddenSongsScreenState();
}

class _HiddenSongsScreenState extends State<HiddenSongsScreen> {
  List<SongModel> _hiddenSongs = [];
  bool _loading = true;
  
  @override
  void initState() {
    super.initState();
    _load();
  }
  
  Future<void> _load() async {
    final hiddenIds = await DatabaseHelper.getHiddenSongIds();
    final allSongs = context.read<PlayerController>().allSongs;

    // allSongs already filters hidden ones out — need to get them from full scan
    final audioQuery = OnAudioQuery();
    final allScanned = await audioQuery.querySongs();
    final hidden = allScanned.where((s) => hiddenIds.contains(s.id)).toList();

    if (!mounted) return;
    setState(() {
      _hiddenSongs = hidden;
      _loading = false;
    });
  }
  
  Future<void> _unhide(SongModel song) async {
    await DatabaseHelper.unhideSong(song.id);
    await context.read<PlayerController>().reloadSongs();
    if (!mounted) return;
    setState(() => _hiddenSongs.removeWhere((s) => s.id == song.id));
    plummSnackBar(context, '${song.title} restored to library');
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Hidden Songs', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
      ),
      body: _loading ? const Center(child: CircularProgressIndicator()) : _hiddenSongs.isEmpty ? const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.visibility_off_rounded, size: 64, color: Colors.white12),
            SizedBox(height: 16),
            Text('No hidden songs', style: TextStyle(color: Colors.white38, fontSize: 16)),
            SizedBox(height: 8),
            Text('Songs you hide will appear here',
                style: TextStyle(color: Colors.white24, fontSize: 13)),
          ],
        ),
      ) : ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _hiddenSongs.length,
        itemBuilder: (context, index) {
          final song = _hiddenSongs[index];
          return Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              color: Colors.white.withOpacity(0.05),
            ),
            child: Row(
              children: [
                CachedArtwork(songId: song.id, size: 48, borderRadius: AppTheme.radiusSmall),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(song.title,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(song.artist ?? 'Unknown Artist',
                          style: const TextStyle(fontSize: 12, color: Colors.white38),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                TextButton(onPressed: () => _unhide(song), child: const Text('Unhide', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w700, fontSize: 13)),
                ),
              ],
            ),
          );
        },
      ),  
    );
  }
}