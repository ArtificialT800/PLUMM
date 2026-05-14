import 'package:plumm/database/database_helper.dart';
import 'package:flutter/material.dart';
import 'package:audiotags/audiotags.dart';
import 'dart:convert';
import 'dart:io';


class LyricLine {
  final Duration? time;
  final String text;
  const LyricLine({this.time, required this.text});
}

class LrcParser {
  static Future<List<LyricLine>?> load(String audioPath, String title, String artist, int songId) async {
    try {
      final tag = await AudioTags.read(audioPath);
      final embedded = tag?.lyrics;
      if (embedded != null && embedded.trim().isNotEmpty) {
        if (embedded.contains(RegExp(r'\[\d{2}:\d{2}'))) {
          return _parseLrc(embedded.split('\n'));
        } else {
          return _parseTxt(embedded.split('\n'));
        }
      }
    } catch (e) {
      debugPrint('Embedded lyrics error: $e');
    }

    try {
      final cached = await DatabaseHelper.getCachedLyrics(songId);
      if (cached != null) {
        if (cached.contains(RegExp(r'\[\d{2}:\d{2}'))) {
          return _parseLrc(cached.split('\n'));
        } else {
          return _parseTxt(cached.split('\n'));
        }
      }
    } catch (e) {
      debugPrint('Lyrics cache error: $e');
    }

    try {
      final uri = Uri.https('lrclib.net', '/api/get', {
        'artist_name': artist,
        'track_name': title,
      });
      final client = HttpClient();
      try {
        final request = await client.getUrl(uri);
        final response = await request.close();
        if (response.statusCode == 200) {
          final body = await response.transform(utf8.decoder).join();
          final json = jsonDecode(body);
          final synced = json['syncedLyrics'] as String?;
          final plain = json['plainLyrics'] as String?;
          if (synced != null && synced.trim().isNotEmpty) {
            await DatabaseHelper.cacheLyrics(songId, synced);
            return _parseLrc(synced.split('\n'));
          } else if (plain != null && plain.trim().isNotEmpty) {
            await DatabaseHelper.cacheLyrics(songId, plain);
            return _parseTxt(plain.split('\n'));
          }
        }
      } finally {
        client.close();
      }
    } catch (e) {
      debugPrint('lrclib fetch error: $e');
    }

    return null;
  }

  static List<LyricLine> _parseLrc(List<String> lines) {
    final result = <LyricLine>[];
    final timeRegex = RegExp(r'\[(\d{2}):(\d{2})\.(\d{2,3})\](.*)');

    for (final line in lines) {
      final match = timeRegex.firstMatch(line);
      if (match != null) {
        final min = int.parse(match.group(1)!);
        final sec = int.parse(match.group(2)!);
        final ms = int.parse(match.group(3)!.padRight(3, '0'));
        final text = match.group(4)!.trim();
        if (text.isEmpty) continue;
        result.add(LyricLine(
          time: Duration(minutes: min, seconds: sec, milliseconds: ms),
          text: text,
        ));
      }
    }

    result.sort((a, b) => a.time!.compareTo(b.time!));
    return result;
  }

  static List<LyricLine> _parseTxt(List<String> lines) {
    return lines
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .map((l) => LyricLine(text: l))
        .toList();
  }
}