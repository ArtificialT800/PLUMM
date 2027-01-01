import 'package:plumm/database/database_helper.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:io';

class DeezerService {
  DeezerService._();

  static Future<String?> getArtistImage(String artistName) async {
    final cached = await DatabaseHelper.getArtistImage(artistName);

    if (cached != null) {
      return cached.isEmpty ? null : cached.replaceFirst('/500x500-', '/1000x1000-');
    }

    final imageUrl = await _fetchFromDeezer(artistName);
    await DatabaseHelper.cacheArtistImage(artistName, imageUrl ?? '');
    return imageUrl;
  }

  static String? _buildDirectCdnUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    final match = RegExp(
      r'images/(artist|cover)/([a-f0-9]+)/',
    ).firstMatch(url);
    if (match != null) {
      final type = match.group(1)!;
      final md5 = match.group(2)!;
      return 'https://cdns-images.dzcdn.net/images/$type/$md5/1000x1000-000000-80-0-0.jpg';
    }
    return url;
  }

  static Future<String?> _fetchFromDeezer(String artistName) async {
    try {
      final encoded = Uri.encodeComponent(artistName);
      final uri = Uri.parse(
        'https://api.deezer.com/search/artist?q=$encoded&limit=5',
      );

      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 8);
      try {
        final request = await client.getUrl(uri);
        request.headers.set('Accept', 'application/json');
        final response = await request.close();

        if (response.statusCode != 200) {
          debugPrint('Deezer returned ${response.statusCode} for: $artistName');
          return null;
        }

        final body = await response.transform(utf8.decoder).join();
        final data = jsonDecode(body) as Map<String, dynamic>;
        final results = data['data'] as List<dynamic>?;

        if (results == null || results.isEmpty) return null;

        for (final result in results) {
          final returnedName = (result['name'] as String? ?? '').toLowerCase();
          if (_artistMatch(artistName.toLowerCase(), returnedName)) {
            final rawUrl = result['picture_xl'] as String?
                ?? result['picture_big'] as String?
                ?? result['picture_medium'] as String?;

            final url = _buildDirectCdnUrl(rawUrl);
            if (url != null && url.isNotEmpty) {
              debugPrint('Deezer artist image found for $artistName');
              return url;
            }
          }
        }
        return null;
      } finally {
        client.close();
      }
    } catch (e) {
      debugPrint('Deezer fetch error for $artistName: $e');
      return null;
    }
  }

  static bool _artistMatch(String searched, String returned) {
    final stopWords = {'the', 'a', 'an', 'and', 'feat', 'ft', 'vs', 'x'};

    Set<String> words(String s) => s
        .split(RegExp(r'\W+'))
        .where((w) => w.length > 2 && !stopWords.contains(w))
        .toSet();

    final s = words(searched);
    final r = words(returned);

    if (s.isEmpty) return true;
    return s.intersection(r).isNotEmpty;
  }
}