import 'package:plumm/models/song.dart';
import 'package:plumm/models/missing_track.dart';
import 'package:plumm/utils/storage_paths.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:flutter/foundation.dart';
import 'package:file_selector/file_selector.dart';
import 'dart:io';
import 'dart:typed_data';

class DatabaseHelper {
  static Database? _db;

  // Goes up whenever a playlist or its songs change, so open lists can reload.
  static final ValueNotifier<int> playlistsChanged = ValueNotifier<int>(0);
  
  static Future<Database> get database async {
    if (_db != null) return _db!;
    try {
      _db = await _initDB();
    } catch (e) {
      debugPrint('DB init Error: $e');
      rethrow;
    }
    return _db!;
  }
  
  static const _missingTracksTable = '''
    CREATE TABLE IF NOT EXISTS MissingTracks (
      ID INTEGER PRIMARY KEY AUTOINCREMENT,
      Playlist_id INTEGER NOT NULL,
      Title TEXT NOT NULL,
      Artist TEXT NOT NULL,
      Added_at INTEGER NOT NULL)
  ''';

  static Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'plumm.db');

    return await openDatabase(
      path,
      version: 10,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE History (
            ID INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,
            Song_id INTEGER NOT NULL,
            Title TEXT NOT NULL,
            Artist TEXT NOT NULL,
            Genre TEXT,
            Asset_path TEXT,
            Played_at INTEGER NOT NULL,
            Duration_listened INTEGER DEFAULT 0)
        ''');
        await db.execute('''
          CREATE TABLE Playlists (
            ID INTEGER PRIMARY KEY AUTOINCREMENT,
            Name TEXT NOT NULL,
            Cover_path TEXT,
            Description TEXT,
            Created_at INTEGER NOT NULL)
        ''');
        await db.execute('''
          CREATE TABLE PlaylistSongs (
            ID INTEGER PRIMARY KEY AUTOINCREMENT,
            Playlist_id INTEGER NOT NULL,
            Song_id INTEGER NOT NULL,
            Title TEXT NOT NULL,
            Artist TEXT NOT NULL,
            Asset_path TEXT NOT NULL,
            Added_at INTEGER NOT NULL)
        ''');
        await db.execute('''
          CREATE TABLE LyricsCache (
            song_id INTEGER PRIMARY KEY,
            lyrics TEXT,
            cached_at INTEGER,
            offset_ms INTEGER DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE ArtistImages (
            artist TEXT PRIMARY KEY,
            image_url TEXT,
            cached_at INTEGER
          )
        ''');
        await db.execute('''
          CREATE TABLE SongTagOverrides (
            song_id INTEGER PRIMARY KEY,
            genre TEXT NOT NULL,
            updated_at INTEGER
          )
        ''');
        await db.execute('''
          CREATE TABLE HiddenSongs (
          song_id INTEGER PRIMARY KEY,
          hidden_at INTEGER NOT NULL
          )
        ''');
        await db.execute(_missingTracksTable);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE History ADD COLUMN Asset_path TEXT');
        }
        if (oldVersion < 5) {
          await db.execute('ALTER TABLE History ADD COLUMN Genre TEXT');
        }

        await db.execute('''
          CREATE TABLE IF NOT EXISTS LyricsCache (
            song_id INTEGER PRIMARY KEY,
            lyrics TEXT,
            cached_at INTEGER,
            offset_ms INTEGER DEFAULT 0
          )
        ''');
        if (oldVersion < 6) {
          try {
            await db.execute(
              'ALTER TABLE LyricsCache ADD COLUMN offset_ms INTEGER DEFAULT 0',
            );
          } catch (_) {}
        }

        if (oldVersion < 7) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS ArtistImages (
              artist TEXT PRIMARY KEY,
              image_url TEXT,
              cached_at INTEGER
            )
          ''');
        }

        if (oldVersion < 8) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS SongTagOverrides (
              song_id INTEGER PRIMARY KEY,
              genre TEXT NOT NULL,
              updated_at INTEGER
            )
          ''');
        }

        if (oldVersion < 9) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS HiddenSongs (
              song_id INTEGER PRIMARY KEY,
              hidden_at INTEGER NOT NULL
            )
          ''');
        }

        if (oldVersion < 10) {
          await db.execute(_missingTracksTable);
        }
      },
    );
  }
  
  static Future<void> reconcileSongIds(Map<String, int> pathToCurrentId) async {
    if (pathToCurrentId.isEmpty) return;
    final db = await database;
    final historyRows = await db.rawQuery(
      'SELECT DISTINCT Song_id, Asset_path FROM History WHERE Asset_path IS NOT NULL',
    );

    final filenameCounts = <String, int>{};
    for (final path in pathToCurrentId.keys) {
      final filename = path.split('/').last;
      filenameCounts[filename] = (filenameCounts[filename] ?? 0) + 1;
    }
    final unambiguousFilenameToPath = <String, String>{};
    for (final path in pathToCurrentId.keys) {
      final filename = path.split('/').last;
      if (filenameCounts[filename] == 1) {
        unambiguousFilenameToPath[filename] = path;
      }
    }

    final toReconcile = <({int storedId, int currentId, String oldPath, String newPath})>[];

    for (final row in historyRows) {
      final storedId = row['Song_id'] as int;
      final oldPath = row['Asset_path'] as String;
      final currentId = pathToCurrentId[oldPath];

      if (currentId != null && currentId != storedId) {
        toReconcile.add((
          storedId: storedId,
          currentId: currentId,
          oldPath: oldPath,
          newPath: oldPath,
        ));
        
      } else if (currentId == null) {
        final filename = oldPath.split('/').last;
        final newPath = unambiguousFilenameToPath[filename];
        if (newPath != null && newPath != oldPath) {
          final newId = pathToCurrentId[newPath]!;
          toReconcile.add((
            storedId: storedId,
            currentId: newId,
            oldPath: oldPath,
            newPath: newPath,
          ));
        }
      }
    }

    if (toReconcile.isEmpty) return;

    await db.transaction((txn) async {
      for (final entry in toReconcile) {
        await txn.rawUpdate(
          'UPDATE History SET Song_id = ?, Asset_path = ? WHERE Song_id = ? AND Asset_path = ?',
          [entry.currentId, entry.newPath, entry.storedId, entry.oldPath],
        );
        await txn.rawUpdate(
          'UPDATE PlaylistSongs SET Song_id = ?, Asset_path = ? WHERE Song_id = ? AND Asset_path = ?',
          [entry.currentId, entry.newPath, entry.storedId, entry.oldPath],
        );
        await txn.rawUpdate(
          'UPDATE LyricsCache SET song_id = ? WHERE song_id = ?',
          [entry.currentId, entry.storedId],
        );
        await txn.rawUpdate(
          'UPDATE SongTagOverrides SET song_id = ? WHERE song_id = ?',
          [entry.currentId, entry.storedId],
        );
        await txn.rawUpdate(
          'UPDATE HiddenSongs SET song_id = ? WHERE song_id = ?',
          [entry.currentId, entry.storedId],
        );
      }
    });
  }
  
  static Future<Map<int, String>> getAllGenreOverrides() async {
    final db = await database;
    final results = await db.query('SongTagOverrides');
    return {
      for (final row in results)
        row['song_id'] as int: row['genre'] as String,
    };
  }

  static Future<void> saveGenreOverride(int songId, String genre) async {
    final db = await database;
    await db.insert(
      'SongTagOverrides',
      {
        'song_id': songId,
        'genre': genre,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> clearGenreOverride(int songId) async {
    final db = await database;
    await db.delete(
      'SongTagOverrides',
      where: 'song_id = ?',
      whereArgs: [songId],
    );
  }

  static Future<String?> getArtistImage(String artist) async {
    final db = await database;
    final results = await db.query(
      'ArtistImages',
      where: 'artist = ?',
      whereArgs: [artist],
    );
    if (results.isEmpty) return null; 
    return results.first['image_url'] as String?;
  }
  
  static Future<void> cacheArtistImage(String artist, String imageUrl) async {
    final db = await database;
    await db.insert(
      'ArtistImages',
      {
        'artist': artist,
        'image_url': imageUrl,
        'cached_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
  
  static Future<String?> getCachedLyrics(int songId) async {
    final db = await database;
    final results = await db.query(
      'LyricsCache',
      where: 'song_id = ?',
      whereArgs: [songId],
    );
    if (results.isEmpty) return null;
    return results.first['lyrics'] as String?;
  }
  
  // Both lyrics writes add the row if it is missing and then update it. The one
  // statement form (ON CONFLICT DO UPDATE) fails on Android 10 and older.
  static Future<void> cacheLyrics(int songId, String lyrics) async {
    final db = await database;
    await db.insert('LyricsCache', {'song_id': songId, 'offset_ms': 0}, conflictAlgorithm: ConflictAlgorithm.ignore);
    await db.update('LyricsCache', {'lyrics': lyrics, 'cached_at': DateTime.now().millisecondsSinceEpoch}, where: 'song_id = ?', whereArgs: [songId]);
  }

  static Future<int> getLyricsOffset(int songId) async {
    final db = await database;
    final results = await db.query(
      'LyricsCache',
      columns: ['offset_ms'],
      where: 'song_id = ?',
      whereArgs: [songId],
    );
    if (results.isEmpty) return 0;
    return (results.first['offset_ms'] as int?) ?? 0;
  }

  static Future<void> saveLyricsOffset(int songId, int offsetMs) async {
    final db = await database;
    await db.insert('LyricsCache', {'song_id': songId, 'cached_at': DateTime.now().millisecondsSinceEpoch}, conflictAlgorithm: ConflictAlgorithm.ignore);
    await db.update('LyricsCache', {'offset_ms': offsetMs}, where: 'song_id = ?', whereArgs: [songId]);
  }

  static Future<void> hideSong(int songId) async {
    final db = await database;
    await db.insert('HiddenSongs', {
      'song_id': songId,
      'hidden_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> unhideSong(int songId) async {
    final db = await database;
    await db.delete('HiddenSongs', where: 'song_id = ?', whereArgs: [songId]);
  }

  static Future<Set<int>> getHiddenSongIds() async {
    final db = await database;
    final results = await db.query('HiddenSongs', columns: ['song_id']);
    return results.map((r) => r['song_id'] as int).toSet();
  }

  static Future<void> removeSongFromAllPlaylists(int songId) async {
    final db = await database;
    await db.delete('PlaylistSongs', where: 'Song_id = ?', whereArgs: [songId]);
    playlistsChanged.value++;
  }

  static Future<void> recordPlay(Song song) async {
    final db = await database;
    try {
      await db.insert('History', {
        'Song_id': song.id,
        'Title': song.title,
        'Artist': song.artist,
        'Genre': song.genre,
        'Asset_path': song.assetPath,
        'Played_at': DateTime.now().millisecondsSinceEpoch,
        'Duration_listened': 0,
      });
    } catch (e) {
      debugPrint('Error while Playback: $e');
    }
  }
  
  // Plays saved without a genre get the one the song has now.
  static Future<void> fillMissingGenres(Map<int, String?> genres) async {
    final db = await database;
    try {
      final rows = await db.rawQuery("SELECT DISTINCT Song_id FROM History WHERE Genre IS NULL OR Genre = ''");
      final batch = db.batch();
      for (final row in rows) {
        final id = row['Song_id'] as int;
        final genre = genres[id];
        if (genre == null) continue;
        batch.update('History', {'Genre': genre}, where: "Song_id = ? AND (Genre IS NULL OR Genre = '')", whereArgs: [id]);
      }
      await batch.commit(noResult: true);
    } catch (e) {
      debugPrint('Genre fill error: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getHistory() async {
    final db = await database;
    return await db.query('History', orderBy: 'Played_at DESC', limit: 50);
  }

  static Future<List<Map<String, dynamic>>> getRecentSongs({int limit = 15}) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT h.Song_id, h.Title, h.Artist, h.Asset_path, MAX(h.Played_at) as Played_at
      FROM History h
      LEFT JOIN HiddenSongs hs ON hs.song_id = h.Song_id
      WHERE h.Asset_path IS NOT NULL
        AND hs.song_id IS NULL
      GROUP BY h.Song_id
      ORDER BY MAX(h.Played_at) DESC
      LIMIT ?
    ''', [limit]);
  }

  static Future<List<Map<String, dynamic>>> getRecentArtists({int limit = 8}) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT h.Artist, MAX(h.Played_at) as last_played, h.Song_id as first_song_id
      FROM History h
      LEFT JOIN HiddenSongs hs ON hs.song_id = h.Song_id
      WHERE hs.song_id IS NULL
      GROUP BY h.Artist
      ORDER BY MAX(h.Played_at) DESC
      LIMIT ?
    ''', [limit]);
  }

  static Future<List<Map<String, dynamic>>> getRecentPlaylists({int limit = 8}) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT DISTINCT p.ID, p.Name, p.Cover_path, p.Description, MAX(ps.Added_at) as last_added
      FROM Playlists p
      JOIN PlaylistSongs ps ON ps.Playlist_id = p.ID
      GROUP BY p.ID
      ORDER BY last_added DESC
      LIMIT ?
    ''', [limit]);
  }

  static Future<List<Map<String, dynamic>>> getTopSongs({int limit = 10}) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT Song_id, Title, Artist, COUNT(*) as play_count,
        SUM(Duration_listened) as total_seconds
      FROM History
      WHERE Duration_listened >= 5
      GROUP BY Song_id
      ORDER BY play_count DESC
      LIMIT ?
    ''', [limit]);
  }

  static Future<List<Map<String, dynamic>>> getTopArtists({int limit = 5}) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT Artist, COUNT(*) as play_count
      FROM History
      GROUP BY Artist
      ORDER BY play_count DESC
      LIMIT ?
    ''', [limit]);
  }

  static Future<void> updateDurationListened(int songId, int seconds) async {
    final db = await database;
    try {
      await db.rawUpdate('''
        UPDATE History
        SET Duration_listened = Duration_listened + ?
        WHERE ID = (
          SELECT ID FROM History
          WHERE Song_id = ?
          ORDER BY Played_at DESC
          LIMIT 1
        )
      ''', [seconds, songId]);
    } catch (e) {
      debugPrint('Error while updating duration: $e');
    }
  }

  static Future<int> createPlaylist(String name, {String? description}) async {
    final db = await database;
    final id = await db.insert('Playlists', {
      'Name': name,
      'Cover_path': null,
      'Description': description,
      'Created_at': DateTime.now().millisecondsSinceEpoch,
    });
    playlistsChanged.value++;
    return id;
  }

  static Future<void> updatePlaylist(int id,
      {String? name, String? coverPath, String? description}) async {
    final db = await database;
    final updates = <String, dynamic>{};
    if (name != null) updates['Name'] = name;
    if (coverPath != null) updates['Cover_path'] = coverPath;
    if (description != null) updates['Description'] = description;
    if (updates.isEmpty) return;
    await db.update('Playlists', updates, where: 'ID = ?', whereArgs: [id]);
    playlistsChanged.value++;
  }

  static Future<List<Map<String, dynamic>>> getPlaylists() async {
    final db = await database;
    return await db.rawQuery('''
      SELECT p.*, COUNT(ps.ID) as song_count
      FROM Playlists p
      LEFT JOIN PlaylistSongs ps ON ps.Playlist_id = p.ID
      GROUP BY p.ID
      ORDER BY p.Created_at DESC
    ''');
  }

  static Future<void> addSongToPlaylist(int playlistId, Song song, {int? addedAt}) async {
    final db = await database;
    await db.insert('PlaylistSongs', {
      'Playlist_id': playlistId,
      'Song_id': song.id,
      'Title': song.title,
      'Artist': song.artist,
      'Asset_path': song.assetPath,
      'Added_at': addedAt ?? DateTime.now().millisecondsSinceEpoch,
    });
    playlistsChanged.value++;
  }

  static Future<void> addMissingTracks(int playlistId, List<MissingTrack> tracks) async {
    final db = await database;
    final batch = db.batch();
    for (final track in tracks) {
      batch.insert('MissingTracks', {
        'Playlist_id': playlistId,
        'Title': track.title,
        'Artist': track.artist,
        'Added_at': track.addedAt,
      });
    }
    await batch.commit(noResult: true);
  }

  static Future<List<MissingTrack>> getMissingTracks(int playlistId) async {
    final db = await database;
    final rows = await db.query('MissingTracks', where: 'Playlist_id = ?', whereArgs: [playlistId], orderBy: 'Added_at ASC');
    return rows.map((row) => MissingTrack(
      id: row['ID'] as int,
      title: row['Title'] as String,
      artist: row['Artist'] as String,
      addedAt: row['Added_at'] as int,
    )).toList();
  }

  static Future<void> removeMissingTrack(int id) async {
    final db = await database;
    await db.delete('MissingTracks', where: 'ID = ?', whereArgs: [id]);
  }

  // Puts the picked song where the missing track was, without adding it twice.
  static Future<void> resolveMissingTrack(int playlistId, MissingTrack track, Song song) async {
    final db = await database;
    final existing = await db.query('PlaylistSongs', columns: ['ID'], where: 'Playlist_id = ? AND Song_id = ?', whereArgs: [playlistId, song.id]);
    if (existing.isEmpty) await addSongToPlaylist(playlistId, song, addedAt: track.addedAt);
    await removeMissingTrack(track.id!);
  }

  static Future<List<Song>> getPlaylistSongs(int playlistId) async {
    final db = await database;
    final results = await db.rawQuery('''
      SELECT ps.Song_id, ps.Title, ps.Artist, ps.Asset_path,
             sto.genre AS override_genre
      FROM PlaylistSongs ps
      LEFT JOIN SongTagOverrides sto ON sto.song_id = ps.Song_id
      WHERE ps.Playlist_id = ?
      ORDER BY ps.Added_at ASC
    ''', [playlistId]);
    return results.map((row) => Song(
      id: row['Song_id'] as int,
      title: row['Title'] as String,
      artist: row['Artist'] as String,
      genre: row['override_genre'] as String?,
      assetPath: row['Asset_path'] as String,
    )).toList();
  }

  static Future<void> deletePlaylist(int playlistId) async {
    final db = await database;
    await db.delete('Playlists', where: 'ID = ?', whereArgs: [playlistId]);
    await db.delete('PlaylistSongs', where: 'Playlist_id = ?', whereArgs: [playlistId]);
    await db.delete('MissingTracks', where: 'Playlist_id = ?', whereArgs: [playlistId]);
    playlistsChanged.value++;
  }

  static Future<void> removeSongFromPlaylist(int playlistId, int songId) async {
    final db = await database;
    await db.delete(
      'PlaylistSongs',
      where: 'Playlist_id = ? AND Song_id = ?',
      whereArgs: [playlistId, songId],
    );
    playlistsChanged.value++;
  }

  static Future<void> deleteSongCompletely(int songId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('History', where: 'Song_id = ?', whereArgs: [songId]);
      await txn.delete('PlaylistSongs', where: 'Song_id = ?', whereArgs: [songId]);
      await txn.delete('LyricsCache', where: 'song_id = ?', whereArgs: [songId]);
      await txn.delete('SongTagOverrides', where: 'song_id = ?', whereArgs: [songId]);
      await txn.delete('HiddenSongs', where: 'song_id = ?', whereArgs: [songId]);
    });
    playlistsChanged.value++;
  }

  // Wrapped counts from 1 November to 31 October and is named after the year it ends.
  // It is offered in November and December, so it shows the period that just closed.
  static int wrappedYear(DateTime now) => now.year; // TEMP TEST

  static Future<Map<String, dynamic>> getWrappedStats(int year) async {
    final db = await database;
    final startOfYear = DateTime(year - 1, 11).millisecondsSinceEpoch;
    final endOfYear = DateTime(year, 11).millisecondsSinceEpoch;

    final totalSeconds = Sqflite.firstIntValue(await db.rawQuery(
          'SELECT SUM(Duration_listened) FROM History WHERE Played_at >= ? AND Played_at < ?',
          [startOfYear, endOfYear],
        )) ?? 0;

    final totalPlays = Sqflite.firstIntValue(await db.rawQuery(
      'SELECT COUNT(*) FROM History WHERE Played_at >= ? AND Played_at < ? AND Duration_listened >= 5',
      [startOfYear, endOfYear],
    )) ?? 0;

    final topSongs = await db.rawQuery('''
      SELECT Song_id, Title, Artist, COUNT(*) as play_count,
        SUM(Duration_listened) as total_seconds
      FROM History
      WHERE Played_at >= ? AND Played_at < ?
        AND Duration_listened >= 5
      GROUP BY Song_id
      ORDER BY play_count DESC
      LIMIT 5
    ''', [startOfYear, endOfYear]);

    final topArtists = await db.rawQuery('''
      SELECT Artist, COUNT(*) as play_count
      FROM History
      WHERE Played_at >= ? AND Played_at < ?
      GROUP BY Artist
      ORDER BY play_count DESC
      LIMIT 5
    ''', [startOfYear, endOfYear]);

    final topGenres = await getTopGenres(limit: 5, startMs: startOfYear, endMs: endOfYear);

    final monthlyPlays = await db.rawQuery('''
      SELECT
        CAST(strftime('%m', datetime(Played_at/1000, 'unixepoch', 'localtime')) AS INTEGER) as month,
        COUNT(*) as play_count
      FROM History
      WHERE Played_at >= ? AND Played_at < ?
      GROUP BY month
      ORDER BY play_count DESC
      LIMIT 1
    ''', [startOfYear, endOfYear]);

    final peakHour = await db.rawQuery('''
      SELECT
        CAST(strftime('%H', datetime(Played_at/1000, 'unixepoch', 'localtime')) AS INTEGER) as hour,
        COUNT(*) as play_count
      FROM History
      WHERE Played_at >= ? AND Played_at < ?
      GROUP BY hour
      ORDER BY play_count DESC
      LIMIT 1
    ''', [startOfYear, endOfYear]);

    final topArtistSong = topArtists.isNotEmpty ? await db.rawQuery('''
      SELECT Song_id, Title, Artist, Asset_path
      FROM History
      WHERE Artist = ? AND Played_at >= ? AND Played_at < ?
        AND Asset_path IS NOT NULL
      GROUP BY Song_id
      ORDER BY COUNT(*) DESC
      LIMIT 1
    ''', [topArtists.first['Artist'], startOfYear, endOfYear]) : [];

    return {
      'total_plays': totalPlays,
      'total_seconds': totalSeconds,
      'top_songs': topSongs,
      'top_artists': topArtists,
      'top_month': monthlyPlays.isNotEmpty ? monthlyPlays.first : null,
      'top_genres': topGenres,
      'peak_hour': peakHour.isNotEmpty ? peakHour.first : null,
      'top_artist_song': topArtistSong.isNotEmpty ? topArtistSong.first : null,
    };
  }

  static Future<List<Map<String, dynamic>>> getTopGenres({
    int limit = 5,
    int? startMs,
    int? endMs,
  }) async {
    final db = await database;
    final where = (startMs != null && endMs != null)
        ? "WHERE Genre IS NOT NULL AND Genre != '' AND Duration_listened >= 5 AND Played_at >= $startMs AND Played_at < $endMs"
        : "WHERE Genre IS NOT NULL AND Genre != '' AND Duration_listened >= 5";
    return await db.rawQuery('''
      SELECT Genre, COUNT(*) as play_count
      FROM History
      $where
      GROUP BY Genre
      ORDER BY play_count DESC
      LIMIT $limit
    ''');
  }

  static Future<Map<String, dynamic>> getMonthlyStats(int year, int month) async {
    final db = await database;
    final startOfMonth = DateTime(year, month).millisecondsSinceEpoch;
    final endOfMonth = DateTime(year, month + 1).millisecondsSinceEpoch;

    final totalPlays = Sqflite.firstIntValue(await db.rawQuery(
          'SELECT COUNT(*) FROM History WHERE Played_at >= ? AND Played_at < ? AND Duration_listened >= 5',
          [startOfMonth, endOfMonth],
        )) ?? 0;

    final topSongs = await db.rawQuery('''
      SELECT Song_id, Title, Artist, COUNT(*) as play_count
      FROM History
      WHERE Played_at >= ? AND Played_at < ? AND Duration_listened >= 5
      GROUP BY Song_id
      ORDER BY play_count DESC
      LIMIT 5
    ''', [startOfMonth, endOfMonth]);

    final topArtists = await db.rawQuery('''
      SELECT Artist, COUNT(*) as play_count
      FROM History
      WHERE Played_at >= ? AND Played_at < ? AND Duration_listened >= 5
      GROUP BY Artist
      ORDER BY play_count DESC
      LIMIT 5
    ''', [startOfMonth, endOfMonth]);

    return {
      'total_plays': totalPlays,
      'top_songs': topSongs,
      'top_artists': topArtists,
    };
  }

  static Future<String> _getBackupPath() async {
    final downloadsDir = await getDownloadsDir();
    return '$downloadsDir/PLUMM/plumm_backup.db';
  }

  static Future<bool> backupDatabase() async {
    try {
      final dbPath = await getDatabasesPath();
      final sourceDb = File(p.join(dbPath, 'plumm.db'));
      if (!await sourceDb.exists()) return false;
      
      final sdk = await getSdkVersion();
      
      if (sdk < 29) {
        final backupPath = await _getBackupPath();
        await Directory(File(backupPath).parent.path).create(recursive: true);
        await sourceDb.copy(backupPath);
      } else {
        final bytes = await sourceDb.readAsBytes();
        final success = await saveToDownloads('plumm_backup.db', bytes);
        if (!success) return false;
      }

      return true;
    } catch (e) {
      debugPrint('DB backup failed: $e');
      return false;
    }
  }
  
  static Future<bool> restoreDatabase() async {
    try {
      final backupPath = await _getBackupPath();
      final backup = File(backupPath);
      if (!await backup.exists()) return false;
      final dbPath = await getDatabasesPath();
      await _db?.close();
      _db = null;
      await backup.copy(p.join(dbPath, 'plumm.db'));
      playlistsChanged.value++;
      return true;
    } catch (e) {
      debugPrint('DB restore failed: $e');
      return false;
    }
  }

  static Future<bool> hasBackup() async {
    final backupPath = await _getBackupPath();
    return File(backupPath).exists();
  }

  static Future<bool> restoreDatabaseFromXFile(XFile sourceFile) async {
    try {
      final dbPath = await getDatabasesPath();
      final targetDb = File(p.join(dbPath, 'plumm.db'));

      await _db?.close();
      _db = null;

      // bypasses the errno 13 POSIX block
      final bytes = await sourceFile.readAsBytes();
      
      // writes the bytes directly into the app's private data folder
      await targetDb.writeAsBytes(bytes, flush: true);
      playlistsChanged.value++;

      return true;
    } catch (e) {
      debugPrint('DB restore from XFile failed: $e');
      return false;
    }
  }
}