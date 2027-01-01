import 'package:plumm/database/database_helper.dart';
import 'package:plumm/theme.dart';
import 'package:plumm/utils/storage_paths.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/services/audio_handler.dart';
import 'package:plumm/services/windows_library.dart';
import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:audiotags/audiotags.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:math';
import 'dart:io';

enum PlayerRepeatMode {off, all, one}

class PlayerController extends ChangeNotifier {
  final PlummAudioHandler handler;
  AudioPlayer get player => handler.player;
  double volume = 1.0;
  List<Song> _queue = [];
  int _currentIndex = 0;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  bool isPlaying = false;
  bool shuffle = false;
  PlayerRepeatMode repeat = PlayerRepeatMode.off;
  List<Song> get queue => _queue;
  int get currentIndex => _currentIndex;
  DateTime? _songStartTime;
  Song? get currentSong => _queue.isEmpty ? null : _queue[_currentIndex];
  Timer? _sleepTimer;
  int? _sleepMinutesRemaining;
  int? get sleepMinutesRemaining => _sleepMinutesRemaining;
  List<SongModel> _allSongs = [];
  bool _songsLoaded = false;
  List<SongModel> get allSongs => _allSongs;
  List<SongModel> _hiddenSongs = [];
  List<SongModel> get hiddenSongs => _hiddenSongs;
  bool get songsLoaded => _songsLoaded;
  bool _isManualSkip = false;
  final Map<int, String?> _genreCache = {};
  List<Song> _originalQueue = [];
  String? _plummFolder;
  bool _playRecorded = false;
  Song? _trackingSong;
  int _lastNotifiedSecond = -1;
  int _playlistVersion = 0;
  int get playlistVersion => _playlistVersion;

  PlayerController(this.handler) {
    handler.onSkipToNext = () => skipNext(fromUser: true);
    handler.onSkipToPrevious = () => skipPrev(fromUser: true);

    player.playerStateStream.listen((state) {
      isPlaying = state.playing;
      notifyListeners();

      if (state.processingState == ProcessingState.ready) {
        _isManualSkip = false;
      }

      if (state.processingState == ProcessingState.completed) {
        if (_isManualSkip) {
          _isManualSkip = false;
          return;
        }
        skipNext();
      }
    });

    player.positionStream.listen((pos) {
      position = pos;
      if (pos.inSeconds != _lastNotifiedSecond) {
        _lastNotifiedSecond = pos.inSeconds;
        notifyListeners();
      }

      if (!_playRecorded && pos.inSeconds >= 5 && _queue.isNotEmpty) {
        _playRecorded = true;
        _recordPlay(_queue[_currentIndex]).catchError((e) {
          debugPrint('Record Play Error: $e');
        });
      }
    });

    player.durationStream.listen((dur) {
      duration = dur ?? Duration.zero;
      notifyListeners();
    });
  }

  void notifyPlaylistsChanged() {
    _playlistVersion++;
    notifyListeners();
  }

  void _startTracking(Song song) {
    _playRecorded = false;
    _resumeTracking(song);
  }

  // Times the listening again after a pause without counting a new play.
  void _resumeTracking(Song song) {
    _songStartTime = DateTime.now();
    _trackingSong = song;
  }

  Future<void> loadAllSongs() async {
    if (_songsLoaded) return;

    if (Platform.isAndroid) {
      final audio = await Permission.audio.request();
      final storage = await Permission.storage.request();
      if (!audio.isGranted && !storage.isGranted) return;
    }

    final musicDir = await getMusicDir();
    _plummFolder = '$musicDir/PLUMM';

    final List<String> defaultFolders;
    if (Platform.isWindows) {
      defaultFolders = await windowsDefaultFolders();
    } else {
      final plummDir = Directory(_plummFolder!);
      if (!await plummDir.exists()) {
        await plummDir.create(recursive: true);
      }
      defaultFolders = [_plummFolder!];
    }

    final prefs = await SharedPreferences.getInstance();
    final manualMode = prefs.getBool('folders_manual_mode') ?? false;
    final selectedFolders = prefs.getStringList('selected_folders') ?? defaultFolders;
    final folders = manualMode && selectedFolders.isNotEmpty ? selectedFolders : defaultFolders;

    final songs = Platform.isWindows
        ? await scanWindowsSongs(folders)
        : await OnAudioQuery().querySongs(
            sortType: SongSortType.TITLE,
            orderType: OrderType.ASC_OR_SMALLER,
            uriType: UriType.EXTERNAL,
            ignoreCase: true,
          );

    final hiddenIds = await DatabaseHelper.getHiddenSongIds();
    _hiddenSongs = songs.where((song) => hiddenIds.contains(song.id)).toList();

    _allSongs = songs.where((song) {
      final length = song.duration;
      // Untagged files have no duration on Windows, so only known short ones are skipped there.
      final tooShort = Platform.isWindows ? length != null && length < 30000 : (length ?? 0) < 30000;
      if (tooShort) return false;
      if (hiddenIds.contains(song.id)) return false;
      // The Windows scan only visits the chosen folders.
      if (Platform.isWindows) return true;
      final path = song.data ?? '';
      return folders.any((folder) => path.startsWith(folder));
    }).toList();

    final pathToId = <String, int>{};
    for (final song in _allSongs) {
      if (song.data != null) pathToId[song.data!] = song.id;
    }
    await DatabaseHelper.reconcileSongIds(pathToId);

    _resolveGenresInBackground();
    _songsLoaded = true;
    notifyListeners();
  }

  Future<void> reloadSongs() async {
    _songsLoaded = false;
    _allSongs = [];
    notifyListeners();

    if (Platform.isAndroid) {
      try {
        if (_plummFolder == null) {
          final musicDir = await getMusicDir();
          _plummFolder = '$musicDir/PLUMM';
        }

        final prefs = await SharedPreferences.getInstance();
        final manualMode = prefs.getBool('folders_manual_mode') ?? false;
        final selectedFolders = prefs.getStringList('selected_folders') ?? [_plummFolder!];
        final audioQuery = OnAudioQuery();

        if (manualMode) {
          final folders = selectedFolders.isEmpty ? [_plummFolder!] : selectedFolders;
          for (final folder in folders) {
            await audioQuery.scanMedia(folder);
          }
        } else {
          await audioQuery.scanMedia(_plummFolder!);
        }
      } catch (e) {
        debugPrint('Media scan error: $e');
      }
    }

    await loadAllSongs();
  }

  void _resolveGenresInBackground() async {
    final overrides = await DatabaseHelper.getAllGenreOverrides();
    final songsNeedingDiskRead = <SongModel>[];
    for (final song in _allSongs) {
      if (_genreCache.containsKey(song.id)) continue;
      if (overrides.containsKey(song.id)) {
        _genreCache[song.id] = overrides[song.id];
      } else {
        songsNeedingDiskRead.add(song);
      }
    }
    const batchSize = 8;
    for (var i = 0; i < songsNeedingDiskRead.length; i += batchSize) {
      final batch = songsNeedingDiskRead.skip(i).take(batchSize);
      await Future.wait(batch.map((song) async {
        _genreCache[song.id] = await _resolveGenre(song);
      }));
    }
    await DatabaseHelper.fillMissingGenres(_genreCache);
  }

  String? genreOf(int songId) => _genreCache[songId];

  // The genre is looked up when the play is saved, so it does not matter whether
  // the screen that built the queue filled it in.
  Future<void> _recordPlay(Song song) async {
    final genre = await _genreFor(song);
    await DatabaseHelper.recordPlay(Song(id: song.id, title: song.title, artist: song.artist, assetPath: song.assetPath, genre: genre));
  }

  // Reads the genre now if the background pass has not reached this song yet.
  Future<String?> _genreFor(Song song) async {
    if (!_genreCache.containsKey(song.id)) {
      for (final model in _allSongs.followedBy(_hiddenSongs)) {
        if (model.id != song.id) continue;
        final overrides = await DatabaseHelper.getAllGenreOverrides();
        _genreCache[song.id] = overrides[song.id] ?? await _resolveGenre(model);
        break;
      }
    }
    return _genreCache.containsKey(song.id) ? _genreCache[song.id] : song.genre;
  }

  Future<String?> _resolveGenre(SongModel song) async {
    final oaqGenre = song.genre;
    if (oaqGenre != null && oaqGenre.trim().isNotEmpty) {
      return oaqGenre.trim();
    }
    try {
      final path = song.data;
      if (path == null) return null;
      final ext = path.split('.').last.toLowerCase();
      if (ext == 'aac' || ext == 'm4a') return null;
      final tag = await AudioTags.read(path);
      final genre = tag?.genre?.trim();
      if (genre != null && genre.isNotEmpty) return genre;
    } catch (e) {
      debugPrint('Error while resolving genre: $e');
    }
    return null;
  }

  void updateGenreOverride(int songId, String? genre) {
    if (genre == null || genre.isEmpty) {
      // Forgotten rather than stored as empty, so the file's genre is read again.
      _genreCache.remove(songId);
      _resolveGenresInBackground();
    } else {
      _genreCache[songId] = genre;
    }
    notifyListeners();
  }

  Future<void> _saveListenDuration() async {
    if (_songStartTime == null || _trackingSong == null) return;
    final listened = DateTime.now().difference(_songStartTime!).inSeconds;
    if (listened < 5) {
      _songStartTime = null;
      _trackingSong = null;
      return;
    }
    final song = _trackingSong!;
    _songStartTime = null;
    _trackingSong = null;
    try {
      await DatabaseHelper.updateDurationListened(song.id, listened);
    } catch (e) {
      debugPrint('Duration save error: $e');
    }
  }

  void setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    _sleepMinutesRemaining = minutes;
    notifyListeners();
    _sleepTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      _sleepMinutesRemaining = (_sleepMinutesRemaining ?? 1) - 1;
      notifyListeners();
      if (_sleepMinutesRemaining! <= 0) {
        cancelSleepTimer();
        handler.pause();
      }
    });
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepMinutesRemaining = null;
    notifyListeners();
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    if (shuffle && _queue.isNotEmpty) {
      _originalQueue = List.from(_queue);
      final current = _queue[_currentIndex];
      final playNextSongs = <Song>[];
      final rest = <Song>[];
      for (int i = 0; i < _queue.length; i++) {
        if (i == _currentIndex) continue;
        rest.add(_queue[i]);
      }
      rest.shuffle();
      _queue = [current, ...rest];
      _currentIndex = 0;
    } else if (!shuffle && _originalQueue.isNotEmpty) {
      final current = _queue[_currentIndex];
      _queue = List.from(_originalQueue);
      _currentIndex = _queue.indexWhere((s) => s.id == current.id);
      if (_currentIndex < 0) _currentIndex = 0;
      _originalQueue = [];
    }
    notifyListeners();
  }

  void toggleRepeat() {
    switch (repeat) {
      case PlayerRepeatMode.off:
        repeat = PlayerRepeatMode.all;
        break;
      case PlayerRepeatMode.all:
        repeat = PlayerRepeatMode.one;
        break;
      case PlayerRepeatMode.one:
        repeat = PlayerRepeatMode.off;
        break;
    }
    notifyListeners();
  }

  void playNext(Song song) {
    if (_queue.isEmpty) return;
    _queue.insert(_currentIndex + 1, song);
    notifyListeners();
  }

  Future<void> setVolume(double val) async {
    volume = val;
    await player.setVolume(val);
    notifyListeners();
  }

  Future<void> loadSong(List<Song> queue, int index) async {
    await _saveListenDuration();
    _queue = queue;
    _currentIndex = index;
    final song = _queue[_currentIndex];

    try {
      final artUri = await handler.getArtworkUri(song.id);

      await handler.playSong(
        Uri.file(song.assetPath),
        MediaItem(
          id: song.id.toString(),
          title: song.title,
          artist: song.artist,
          album: 'PLUMM',
          artUri: artUri,
        ),
      );

      await player.setVolume(volume);
      _startTracking(song);
      notifyListeners();
    } catch (e) {
      debugPrint('Load Song Error: $e');
    }
  }

  void reorderQueue(int oldIndex, int newIndex) {
    final song = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, song);
    if (oldIndex == _currentIndex) {
      _currentIndex = newIndex;
    } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
      _currentIndex--;
    } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
      _currentIndex++;
    }
    notifyListeners();
  }

  Future<void> pause() async {
    await _saveListenDuration();
    await handler.pause();
  }

  Future<void> togglePlay() async {    if (player.playing) {
      await _saveListenDuration();
      await handler.pause();
    } else {
      if (currentSong != null) _resumeTracking(currentSong!);
      await handler.play();
    }
  }

  Future<void> skipNext({bool fromUser = false}) async {
    if (fromUser) _isManualSkip = true;
    if (_queue.isEmpty) return;

    if (repeat == PlayerRepeatMode.one) {
      await player.seek(Duration.zero);
      await handler.play();
      return;
    }

    final isLastSong = _currentIndex == _queue.length - 1;

    if (isLastSong && repeat == PlayerRepeatMode.off) {
      await _saveListenDuration();
      await handler.pause();
      await player.seek(Duration.zero);
      // Pressing play again replays the last song, which counts as a new play.
      _playRecorded = false;
      return;
    }

    final nextIndex = (_currentIndex + 1) % _queue.length;
    await loadSong(_queue, nextIndex);
  }

  Future<void> skipPrev({bool fromUser = false}) async {
    if (fromUser) _isManualSkip = true;
    if (_queue.isEmpty) return;
    if (position.inSeconds > 3) {
      await player.seek(Duration.zero);
      return;
    }
    final prevIndex = (_currentIndex - 1 + _queue.length) % _queue.length;
    await loadSong(_queue, prevIndex);
  }

  Future<void> seekTo(Duration position) async {
    await handler.seek(position);
  }

  Song songModelToSong(SongModel model) => Song.fromModel(model, genre: _genreCache[model.id]);

  String format(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    player.dispose();
    super.dispose();
  }
}