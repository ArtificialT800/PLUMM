import 'package:flutter/foundation.dart';
import 'package:plumm/services/windows_library.dart';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:async';
import 'dart:io';

class PlummAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer player = AudioPlayer(handleInterruptions: false);
  final OnAudioQuery _audioQuery = OnAudioQuery();

  PlummAudioHandler() {
    player.playerStateStream.listen(_broadcastState);
    
    player.durationStream.listen((dur) {
      if (dur != null) {
        final current = mediaItem.value;
        if (current != null) {
          mediaItem.add(current.copyWith(duration: dur));
        }
      }
    });

    player.playingStream.listen((_) => _broadcastState(player.playerState));
  }

  void _broadcastState(PlayerState state) {
    final playing = state.playing;
    final processingState = {
      ProcessingState.idle: AudioProcessingState.idle,
      ProcessingState.loading: AudioProcessingState.loading,
      ProcessingState.buffering: AudioProcessingState.buffering,
      ProcessingState.ready: AudioProcessingState.ready,
      ProcessingState.completed: AudioProcessingState.completed,
    }[state.processingState] ?? AudioProcessingState.idle;

    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: processingState,
      playing: playing,
      updatePosition: player.position,
      updateTime: DateTime.now(),
      speed: player.speed,
    ));
  }

  Future<void> playSong(Uri uri, MediaItem item) async {
    mediaItem.add(item);
    await player.setAudioSource(
      AudioSource.uri(uri, tag: item),
    );
    await player.play();
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    await player.seek(position);
    _broadcastState(player.playerState);
  }

  @override
  Future<void> skipToNext() async {
    onSkipToNext?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    onSkipToPrevious?.call();
  }

  VoidCallback? onSkipToNext;
  VoidCallback? onSkipToPrevious;

  Future<Uri?> getArtworkUri(int songId) async {
    try {
      if (Platform.isWindows) {
        final path = await windowsArtworkPath(songId);
        return path == null ? null : Uri.file(path);
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/artwork_$songId.jpg');
      if (!await file.exists()) {
        final artwork = await _audioQuery.queryArtwork(
          songId,
          ArtworkType.AUDIO,
          format: ArtworkFormat.JPEG,
          size: 200,
          quality: 75,
        );
        if (artwork == null) return null;
        await file.writeAsBytes(artwork);
      }
      return Uri.file(file.path);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> onTaskRemoved() async {
    await player.stop();
    await super.onTaskRemoved();
  }
}