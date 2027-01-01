import 'package:plumm/models/song.dart';
import 'package:plumm/models/missing_track.dart';
import 'package:plumm/utils/song_match.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/theme.dart';
import 'package:plumm/widgets/playlist_cover.dart';
import 'package:flutter/material.dart';
import 'dart:convert';

typedef PlaylistImportResult = ({String name, List<Song> matched, List<MissingTrack> unmatched, String? coverUrl});

Future<PlaylistImportResult?> importPlaylistFromJson(String jsonContent, PlayerController controller) async {
  Map<String, dynamic> data;
  try {
    data = jsonDecode(jsonContent) as Map<String, dynamic>;
  } catch (_) {
    return null;
  }
  
  final playlistName = (data['name'] as String?)?.trim() ?? 'Imported Playlist';
  final description = data['description'] as String?;
  final coverUrl = data['cover_url'] as String?;
  final rawSongs = (data['songs'] as List<dynamic>?) ?? [];
  
  if (!controller.songsLoaded) {
    await controller.loadAllSongs();
  }
  
  final allSongs = controller.allSongs
      .map((s) => Song.fromModel(s, genre: controller.songModelToSong(s).genre))
      .toList();
  
  final exactIndex = <String, Song>{};
  final strippedIndex = <String, Song>{};
  
  for (final s in allSongs) {
    final normTitle = _n(s.title);
    final normArtist = _n(s.artist ?? '');
    final strippedTitle = _n(_strip(s.title));
    final strippedArtist = _n(_strip(s.artist ?? ''));
    exactIndex['$normTitle|||$normArtist'] = s;
    strippedIndex['$strippedTitle|||$strippedArtist'] = s;
  }
  
  final matcher = songMatcherFor(allSongs);
  final matched = <Song>[];
  final unmatched = <MissingTrack>[];
  // Each entry keeps its place in the list, so songs matched later slot back in.
  final addedAt = <int, int>{};
  final base = DateTime.now().millisecondsSinceEpoch;
  
  for (final (index, entry) in rawSongs.indexed) {
    final csvTitle = (entry['title'] as String?) ?? '';
    final csvArtist = (entry['artist'] as String?) ?? '';
    final normTitle = _n(csvTitle);
    final normArtist = _n(csvArtist);
    final strippedTitle = _n(_strip(csvTitle));
    final strippedArtist = _n(_strip(csvArtist));

    Song? match;
    match ??= exactIndex['$normTitle|||$normArtist'];
    match ??= strippedIndex['$strippedTitle|||$normArtist'];
    match ??= strippedIndex['$strippedTitle|||$strippedArtist'];
    if (match == null && normArtist.length <= 3) {
      match = exactIndex.entries
          .where((e) => e.key.startsWith('$normTitle|||'))
          .firstOrNull
          ?.value;
    }
    match ??= matcher.match(csvTitle, csvArtist);
    
    if (match != null) {
      matched.add(match);
      addedAt.putIfAbsent(match.id, () => base + index);
    } else {
      unmatched.add(MissingTrack(title: csvTitle, artist: csvArtist, addedAt: base + index));
    }
  }
  
  final seen = <int>{};
  final dedupedMatched = matched.where((s) => seen.add(s.id)).toList();

  if (dedupedMatched.isNotEmpty) {
    final playlistId = await DatabaseHelper.createPlaylist(
      playlistName,
      description: description,
    );
    if (coverUrl != null && coverUrl.isNotEmpty) {
      await DatabaseHelper.updatePlaylist(
        playlistId,
        name: playlistName,
        coverPath: coverUrl,
      );
    }
    for (final song in dedupedMatched) {
      await DatabaseHelper.addSongToPlaylist(playlistId, song, addedAt: addedAt[song.id]);
    }
    await DatabaseHelper.addMissingTracks(playlistId, unmatched);
  }
  
  return (
    name: playlistName,
    matched: dedupedMatched,
    unmatched: unmatched,
    coverUrl: coverUrl,
  );
}

void showPlaylistImportResultSheet(BuildContext context, PlaylistImportResult result) {
  showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    backgroundColor: AppTheme.surface,
    isScrollControlled: true,
    shape: AppTheme.bottomSheetShape,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      minChildSize: 0.35,
      maxChildSize: 0.85,
      builder: (context, scrollController) => Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 4),
            width: 36, height: 4,
            decoration: BoxDecoration(
                color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Row(
              children: [
                PlaylistCover(path: result.coverUrl, size: 44, borderRadius: AppTheme.radiusSmall),
                
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(result.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        result.matched.isEmpty
                            ? 'No songs found locally'
                            : '${result.matched.length} added${result.unmatched.isNotEmpty ? ', ${result.unmatched.length} not found' : ''}',
                        style: TextStyle(
                            fontSize: 12,
                            color: result.matched.isEmpty
                                ? Colors.red.shade300
                                : AppTheme.primary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white10, height: 1),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                if (result.matched.isNotEmpty) ...[
                  _resultSectionHeader('${result.matched.length} added', AppTheme.primary, Icons.check_circle_outline_rounded),
                  
                  const SizedBox(height: 8),
                  ...result.matched
                      .map((s) => _resultRow(s.title, s.artist ?? '', true)),
                ],
                if (result.unmatched.isNotEmpty) ...[
                  
                  const SizedBox(height: 20),
                  _resultSectionHeader('${result.unmatched.length} not found locally', Colors.white38, Icons.help_outline_rounded),
                  
                  const SizedBox(height: 4),
                  Text(
                    result.matched.isEmpty
                        ? 'Download these with the Plum companion app first'
                        : 'Already have some of these? Open the playlist and tap "not found" to pick them by hand.',
                    style: const TextStyle(fontSize: 12, color: Colors.white38),
                  ),
                  
                  const SizedBox(height: 8),
                  ...result.unmatched.map((t) => _resultRow(t.title, t.artist, false)),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _resultSectionHeader(String label, Color color, IconData icon) {
  return Row(
    children: [
      Icon(icon, color: color, size: 16),
      const SizedBox(width: 6),
      Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)),
    ],
  );
}

Widget _resultRow(String title, String artist, bool found) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Icon(found ? Icons.music_note_rounded : Icons.music_off_rounded, size: 16, color: found ? Colors.white38 : Colors.white12),
        
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: found ? Colors.white : Colors.white38), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(artist, style: const TextStyle(fontSize: 11, color: Colors.white24), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    ),
  );
}

SongMatcher<Song> songMatcherFor(List<Song> songs) {
  return SongMatcher(songs.map((song) {
    final name = song.assetPath.split('/').last;
    final dot = name.lastIndexOf('.');
    return LocalSong(song, title: song.title, artist: song.artist, fileStem: dot > 0 ? name.substring(0, dot) : name);
  }));
}

String _n(String input) {
  var s = input.toLowerCase().trim();
  s = s.replaceAll('\u2019', "'").replaceAll('\u2018', "'")
      .replaceAll('\u201c', '"').replaceAll('\u201d', '"')
      .replaceAll('\u2032', "'");
  s = s.replaceAll('\u2013', '-').replaceAll('\u2014', '-')
      .replaceAll('\u2012', '-').replaceAll('\u2015', '-');
  s = s.replaceAll(
    RegExp(r'\s*[\(\[](feat\.?|ft\.?|with)[^\)\]]*[\)\]]', caseSensitive: false), '');
  const accentMap = {
    'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a',
    'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
    'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
    'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
    'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
    'ñ': 'n', 'ç': 'c', 'ý': 'y', 'ÿ': 'y',
  };
  s = s.splitMapJoin('', onNonMatch: (ch) => accentMap[ch] ?? ch);
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  s = s.replaceAll(RegExp(r'-+$'), '').trim();
  return s;
}

String _strip(String input) {
  return input
      .replaceAll(RegExp(r'\s*[\(\[][^\)\]]*[\)\]]'), '')
      .replaceAll(RegExp(
          r'\s*-\s*(remaster(ed)?|re-?record(ed)?|anniversary|deluxe|edition|version|mix|edit|radio)\b.*$',
          caseSensitive: false), '')
      .trim();
}