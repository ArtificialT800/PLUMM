// Matching that ignores the ways a downloaded file name or tag differs from a
// playlist entry: punctuation, accents, "feat." notes, suffixes and file names.
const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u',
  'ñ': 'n', 'ç': 'c', 'ý': 'y', 'ÿ': 'y',
};

// These words mean a different recording, so both sides must agree on them.
const _versionWords = ['sped up', 'slowed', 'reverb', 'remix', 'live', 'acoustic', 'instrumental', 'karaoke', 'nightcore', 'demo', 'cover'];

final _featInBrackets = RegExp(r'[\(\[]\s*(feat\.?|ft\.?|with)\s[^\)\]]*[\)\]]');
final _featAtEnd = RegExp(r'\s(feat\.?|ft\.?)\s.*$');
final _brackets = RegExp(r'[\(\[\{][^\)\]\}]*[\)\]\}]');
final _dashSuffix = RegExp(r'\s+-\s*.*$');
final _notWord = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);
final _artistSplit = RegExp(r'\s*(?:,|;|&|/|\sfeat\.?\s|\sft\.?\s|\sx\s|\sand\s|\swith\s)\s*');

String _fold(String input) => input.toLowerCase().split('').map((c) => _accents[c] ?? c).join();

String looseKey(String input) {
  return _fold(input)
      .replaceAll(RegExp('[\'\u2018\u2019\u2032`]'), '')
      .replaceAll(_notWord, ' ')
      .trim();
}

String _fullTitle(String title) => looseKey(_fold(title).replaceAll(_featInBrackets, ' ').replaceAll(_featAtEnd, ''));

String _baseTitle(String title) => looseKey(_fold(title).replaceAll(_featAtEnd, '').replaceAll(_brackets, ' ').replaceAll(_dashSuffix, ''));

String _versionOf(String title) {
  final padded = ' ${looseKey(title)} ';
  return _versionWords.where((word) => padded.contains(' $word ')).join(',');
}

Set<String> _artistNames(String artist) {
  final folded = _fold(artist);
  if (folded.trim().isEmpty || folded.contains('<unknown>') || folded.trim() == 'unknown artist' || folded.trim() == 'unknown') return {};
  return folded.split(_artistSplit).map(looseKey).where((name) => name.isNotEmpty).toSet();
}

bool _sharesArtist(Set<String> a, Set<String> b) {
  return a.any((left) => b.any((right) => left == right || ' $left '.contains(' $right ') || ' $right '.contains(' $left ')));
}

class LocalSong<T> {
  final T song;
  final String title;
  final String artist;
  final String fileStem;

  const LocalSong(this.song, {required this.title, required this.artist, required this.fileStem});
}

class SongMatcher<T> {
  final List<_Keys<T>> _songs;

  SongMatcher(Iterable<LocalSong<T>> songs) : _songs = songs.map(_Keys<T>.new).toList();

  // Returns a song only when it is safe to add without asking.
  T? match(String title, String artist) {
    final full = _fullTitle(title);
    if (full.isEmpty) return null;
    final base = _baseTitle(title);
    final version = _versionOf(title);
    final artists = _artistNames(artist);

    for (final s in _songs) {
      if (s.full == full && _sharesArtist(s.artists, artists)) return s.local.song;
    }
    if (base.isNotEmpty) {
      for (final s in _songs) {
        if (s.base == base && s.version == version && _sharesArtist(s.artists, artists)) return s.local.song;
      }
    }
    final artistKey = looseKey(artist);
    if (artistKey.isNotEmpty) {
      final names = {'$artistKey $full', '$full $artistKey'};
      for (final s in _songs) {
        if (names.contains(s.stem)) return s.local.song;
      }
    }
    // A title alone is trusted only when one song has it and one side names no artist.
    final sameTitle = _songs.where((s) => s.full == full || s.stem == full).toList();
    if (sameTitle.length == 1 && (artists.isEmpty || sameTitle.first.artists.isEmpty)) return sameTitle.first.local.song;
    return null;
  }

  // Likely songs for a track that was not matched, best first, for the user to pick from.
  List<T> suggestions(String title, String artist, {int limit = 3}) {
    final base = _baseTitle(title).isEmpty ? _fullTitle(title) : _baseTitle(title);
    final words = base.split(' ').where((w) => w.isNotEmpty).toSet();
    if (words.isEmpty) return const [];
    final artists = _artistNames(artist);
    final scored = <(double, T)>[];
    for (final s in _songs) {
      final other = {...s.full.split(' '), ...s.stem.split(' ')}..remove('');
      final titleWords = s.base.split(' ').toSet()..remove('');
      final shared = words.intersection(other).length;
      if (shared == 0) continue;
      var score = shared / words.union(titleWords).length;
      if (' ${s.full} '.contains(' $base ') || ' ${s.stem} '.contains(' $base ')) score += 0.4;
      if (_sharesArtist(s.artists, artists)) score += 0.3;
      if (score >= 0.5) scored.add((score, s.local.song));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return scored.take(limit).map((e) => e.$2).toList();
  }
}

class _Keys<T> {
  final LocalSong<T> local;
  final String full;
  final String base;
  final String stem;
  final String version;
  final Set<String> artists;

  _Keys(this.local)
      : full = _fullTitle(local.title),
        base = _baseTitle(local.title),
        stem = looseKey(local.fileStem),
        version = _versionOf(local.title),
        artists = _artistNames(local.artist);
}