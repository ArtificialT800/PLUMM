import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';

enum SortOption {titleAsc, titleDesc, artistAsc, artistDesc, dateAsc, dateDesc}

class Song {
  final int id;
  final String title;
  final String artist;
  final String assetPath;
  final String? genre;

  const Song({required this.id, required this.title, required this.artist, required this.assetPath, this.genre});

  factory Song.fromModel(SongModel model, {String? genre}) {
    return Song(
      id: model.id,
      title: model.title ?? 'Unknown',
      artist: model.artist ?? 'Unknown',
      assetPath: model.data ?? '',
      genre: genre,
    );
  }

  Song copyWith({String? title, String? artist, String? assetPath, String? genre}) {
    return Song(
      id: id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      assetPath: assetPath ?? this.assetPath,
      genre: genre ?? this.genre,
    );
  }
}