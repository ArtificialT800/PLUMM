import 'dart:convert';
import 'dart:io';
import 'package:audiotags/audiotags.dart';
import 'package:flutter/foundation.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path_provider/path_provider.dart';
import 'package:plumm/utils/storage_paths.dart';

// Windows replacement for the Android MediaStore that on_audio_query reads.
// It returns the same SongModel type so the screens do not change.
const _audioExtensions = {'mp3', 'm4a', 'flac', 'wav', 'ogg', 'opus', 'aac'};
const _batchSize = 8;

Map<int, String> _pathsById = {};
final Map<int, Future<String?>> _artworkTasks = {};
final Map<int, String?> _artworkReady = {};

Future<List<String>> windowsDefaultFolders() async {
  final folders = [
    '${await getMusicDir()}/PLUMM',
    '${await getDownloadsDir()}/Plum',
  ];
  for (final folder in folders) {
    try {
      await Directory(folder).create(recursive: true);
    } on FileSystemException catch (e) {
      // Controlled Folder Access can block this. The other folder still works.
      debugPrint('Could not create $folder: $e');
    }
  }
  return folders;
}

Future<List<SongModel>> scanWindowsSongs(List<String> folders) async {
  final found = <String, String>{};
  for (final folder in folders) {
    await _collect(Directory(folder), found);
  }
  final paths = found.values.toList();
  final songs = <SongModel>[];
  // The first read runs alone because it also starts the audiotags library,
  // which must not be started twice at the same time.
  var start = 0;
  if (paths.isNotEmpty) {
    final first = await _readSong(paths.first);
    if (first != null) songs.add(first);
    start = 1;
  }
  for (var i = start; i < paths.length; i += _batchSize) {
    final batch = await Future.wait(paths.skip(i).take(_batchSize).map(_readSong));
    songs.addAll(batch.whereType<SongModel>());
  }
  songs.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  _pathsById = {for (final song in songs) song.id: song.data};
  _artworkTasks.clear();
  _artworkReady.clear();
  return songs;
}

// found maps the lowercased path to the real one, so a file reached through
// two selected folders is listed once.
Future<void> _collect(Directory dir, Map<String, String> found) async {
  try {
    await for (final entry in dir.list(followLinks: false)) {
      if (entry is Directory) {
        await _collect(entry, found);
      } else if (entry is File) {
        final path = entry.path.replaceAll('\\', '/');
        if (_audioExtensions.contains(path.split('.').last.toLowerCase())) {
          found.putIfAbsent(path.toLowerCase(), () => path);
        }
      }
    }
  } on FileSystemException catch (e) {
    debugPrint('Could not scan ${dir.path}: $e');
  }
}

Future<SongModel?> _readSong(String path) async {
  try {
    final stat = await File(path).stat();
    Tag? tag;
    try {
      tag = await AudioTags.read(path);
    } catch (e) {
      debugPrint('Could not read tags of $path: $e');
    }
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    final stem = dot > 0 ? name.substring(0, dot) : name;
    final seconds = tag?.duration;
    return SongModel({
      '_id': _idFor(path),
      '_data': path,
      '_display_name': name,
      '_display_name_wo_ext': stem,
      '_size': stat.size,
      'file_extension': name.substring(dot + 1).toLowerCase(),
      'title': _clean(tag?.title) ?? stem,
      'artist': _clean(tag?.trackArtist),
      'album': _clean(tag?.album),
      'genre': _clean(tag?.genre),
      'track': tag?.trackNumber,
      'duration': seconds == null || seconds <= 0 ? null : seconds * 1000,
      // On Windows, FileStat.changed is the file creation time.
      'date_added': stat.changed.millisecondsSinceEpoch ~/ 1000,
      'date_modified': stat.modified.millisecondsSinceEpoch ~/ 1000,
    });
  } on FileSystemException catch (e) {
    debugPrint('Could not open $path: $e');
    return null;
  }
}

String? _clean(String? value) {
  final text = value?.trim();
  return text == null || text.isEmpty ? null : text;
}

// FNV-1a 64 bit hash of the path. Windows paths ignore case, so it is lowercased.
// The mask keeps the value positive for SQLite.
int _idFor(String path) {
  var hash = 0xcbf29ce484222325;
  for (final byte in utf8.encode(path.toLowerCase())) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  return hash & 0x7FFFFFFFFFFFFFFF;
}

String? windowsArtworkIfReady(int songId) => _artworkReady[songId];

// Returns the same Future for the same song, so a rebuild does not read the file again.
Future<String?> windowsArtworkPath(int songId) {
  if (!_pathsById.containsKey(songId)) return Future.value(null);
  return _artworkTasks.putIfAbsent(songId, () => _extractArtwork(songId));
}

Future<String?> _extractArtwork(int songId) async {
  try {
    final source = File(_pathsById[songId]!);
    final dir = Directory('${(await getTemporaryDirectory()).path}/plumm_art');
    await dir.create(recursive: true);
    final target = File('${dir.path}/$songId.img');
    if (!await target.exists() || (await target.lastModified()).isBefore(await source.lastModified())) {
      final pictures = (await AudioTags.read(source.path))?.pictures;
      if (pictures == null || pictures.isEmpty) return null;
      final picture = pictures.firstWhere((p) => p.pictureType == PictureType.coverFront, orElse: () => pictures.first);
      await target.writeAsBytes(picture.bytes, flush: true);
    }
    _artworkReady[songId] = target.path;
    return target.path;
  } catch (e) {
    debugPrint('Artwork error: $e');
    return null;
  }
}