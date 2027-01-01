import 'package:plumm/theme.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/models/missing_track.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/utils/playlist_import.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// Lists the tracks an import could not find, so each can be matched by hand or dropped.
Future<void> showMissingTracksSheet(BuildContext context, {required int playlistId, required Future<void> Function() onChanged}) {
  return showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: AppTheme.surface,
    shape: AppTheme.bottomSheetShape,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.9,
      builder: (context, scrollController) => _MissingTracks(playlistId: playlistId, onChanged: onChanged, scrollController: scrollController),
    ),
  );
}

class _MissingTracks extends StatefulWidget {
  final int playlistId;
  final Future<void> Function() onChanged;
  final ScrollController scrollController;

  const _MissingTracks({required this.playlistId, required this.onChanged, required this.scrollController});

  @override
  State<_MissingTracks> createState() => _MissingTracksState();
}

class _MissingTracksState extends State<_MissingTracks> {
  List<MissingTrack> _tracks = [];
  List<Song> _library = [];
  MissingTrack? _picking;
  List<Song> _suggested = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final controller = context.read<PlayerController>();
    await controller.loadAllSongs();
    final tracks = await DatabaseHelper.getMissingTracks(widget.playlistId);
    if (!mounted) return;
    setState(() {
      _library = controller.allSongs.map(controller.songModelToSong).toList();
      _tracks = tracks;
    });
  }

  void _pick(MissingTrack track) {
    setState(() {
      _picking = track;
      _query = '';
      _suggested = songMatcherFor(_library).suggestions(track.title, track.artist, limit: 5);
    });
  }

  Future<void> _resolve(Song song) async {
    await DatabaseHelper.resolveMissingTrack(widget.playlistId, _picking!, song);
    await _afterChange();
  }

  Future<void> _drop(MissingTrack track) async {
    await DatabaseHelper.removeMissingTrack(track.id!);
    await _afterChange();
  }

  Future<void> _afterChange() async {
    await widget.onChanged();
    if (!mounted) return;
    setState(() => _picking = null);
    await _load();
  }

  Widget _songTile(Song song) {
    return ListTile(
      leading: CachedArtwork(songId: song.id, size: 42, borderRadius: AppTheme.radiusSmall),
      title: Text(song.title, style: const TextStyle(fontSize: 13, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(song.artist, style: const TextStyle(fontSize: 11, color: Colors.white38), maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () => _resolve(song),
    );
  }

  List<Widget> _trackList() {
    return [
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Text('Not found', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
      ),
      if (_tracks.isEmpty)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Text('Every track has been matched.', style: TextStyle(color: Colors.white38)),
        ),
      for (final track in _tracks)
        ListTile(
          title: Text(track.title, style: const TextStyle(fontSize: 13, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(track.artist, style: const TextStyle(fontSize: 11, color: Colors.white38), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white38),
            tooltip: 'Remove from this list',
            onPressed: () => _drop(track),
          ),
          onTap: () => _pick(track),
        ),
    ];
  }

  List<Widget> _pickerList(MissingTrack track) {
    final query = _query.trim().toLowerCase();
    final results = query.isEmpty
        ? _suggested
        : _library.where((s) => s.title.toLowerCase().contains(query) || s.artist.toLowerCase().contains(query)).take(30).toList();
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
        child: Row(
          children: [
            BackButton(onPressed: () => setState(() => _picking = null)),
            Expanded(
              child: Text(
                '${track.title}  |  ${track.artist}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        child: TextField(
          key: ValueKey(track.id),
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(hintText: 'Search your library', prefixIcon: Icon(Icons.search_rounded, size: 20)),
          onChanged: (value) => setState(() => _query = value),
        ),
      ),
      if (results.isEmpty)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Text('Nothing close found. Try searching.', style: TextStyle(color: Colors.white38)),
        ),
      for (final song in results) _songTile(song),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final picking = _picking;
    return ListView(
      controller: widget.scrollController,
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom + 24),
      children: picking == null ? _trackList() : _pickerList(picking),
    );
  }
}