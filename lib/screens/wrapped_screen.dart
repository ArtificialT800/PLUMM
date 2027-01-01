import 'package:plumm/theme.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/utils/date_utils.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';

class WrappedScreen extends StatefulWidget {
  const WrappedScreen({super.key});

  @override
  State<WrappedScreen> createState() => _WrappedScreenState();
}

class _WrappedScreenState extends State<WrappedScreen>
    with TickerProviderStateMixin {
  Map<String, dynamic>? _stats;
  bool _loading = true;
  List<Widget> _cards = [];
  List<String> _slideTypes = [];
  final int _year = DatabaseHelper.wrappedYear(DateTime.now());
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _showWatermark = true;
  late AnimationController _slideAnimController;
  late Animation<Offset> _slideAnim;
  late Animation<double> _fadeAnim;
  // Set once a preview plays, so closing early leaves the music alone.
  double? _previousVolume;
  PlayerController? _playerController;

  @override
  void initState() {
    super.initState();
    _slideAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero)
        .animate(CurvedAnimation(parent: _slideAnimController, curve: Curves.easeOutCubic));
    _fadeAnim = Tween<double>(begin: 0, end: 1)
        .animate(CurvedAnimation(parent: _slideAnimController, curve: Curves.easeOut));
    _loadStats();
    _loadPrefs();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _playerController ??= context.read<PlayerController>();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _showWatermark = prefs.getBool('wrapped_watermark') ?? true);
  }

  Future<void> _saveWatermarkPref(bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('wrapped_watermark', val);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _slideAnimController.dispose();
    final previous = _previousVolume;
    if (previous != null) {
      _playerController?.setVolume(previous);
      _playerController?.pause();
    }
    super.dispose();
  }

  Future<void> _loadStats() async {
    final stats = await DatabaseHelper.getWrappedStats(_year);
    if (!mounted) return;

    final totalSeconds = (stats['total_seconds'] as num?)?.toInt() ?? 0;
    final totalPlays = (stats['total_plays'] as num?)?.toInt() ?? 0;
    final topSongs = (stats['top_songs'] as List).cast<Map<String, dynamic>>();
    final topArtists = (stats['top_artists'] as List).cast<Map<String, dynamic>>();
    final topMonth = stats['top_month'] as Map<String, dynamic>?;
    final topGenres = (stats['top_genres'] as List? ?? []).cast<Map<String, dynamic>>();
    final topSong = topSongs.isNotEmpty ? topSongs.first : null;
    final topArtist = topArtists.isNotEmpty ? topArtists.first : null;
    final peakHour = stats['peak_hour'] as Map<String, dynamic>?;
    final topGenre = topGenres.isNotEmpty ? topGenres.first : null;

    final cards = <Widget>[];
    final types = <String>[];
    void add(String type, Widget card) { types.add(type); cards.add(card); }

    add('intro', _buildIntroCard());
    add('totalPlays', _buildTotalPlaysCard(totalPlays));
    if (totalSeconds > 0) add('totalTime', _buildTotalTimeCard(totalSeconds));
    if (topSong != null) add('topSong', _buildTopSongCard(topSong));
    if (topArtist != null) add('topArtist', _buildTopArtistCard(topArtist));
    if (topSongs.length > 1) add('topSongsList', _buildTopSongsListCard(topSongs));
    if (topArtists.length > 1) add('topArtistsList', _buildTopArtistsListCard(topArtists));
    if (topGenre != null) add('topGenre', _buildTopGenreCard(topGenres));
    if (topMonth != null) add('topMonth', _buildTopMonthCard(topMonth));
    if (peakHour != null) add('peakHour', _buildPeakHourCard(peakHour));
    add('closing', _buildClosingCard(totalPlays, totalSeconds, topSongs, topArtists, topGenres));

    setState(() {
      _stats = stats;
      _cards = cards;
      _slideTypes = types;
      _loading = false;
    });
    _slideAnimController.forward();
  }

  String _formatTime(int seconds) {
    if (seconds < 60) return '$seconds sec';
    if (seconds < 3600) return '${seconds ~/ 60} min';
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    return m > 0 ? '${h}h ${m}m' : '${h}h';
  }


  String _personalityTag(String genre) {
    final g = genre.toLowerCase();
    if (g.contains('hip') || g.contains('rap')) return 'The Trendsetter';
    if (g.contains('pop')) return 'The Crowd Pleaser';
    if (g.contains('rock') || g.contains('metal')) return 'The Head Banger';
    if (g.contains('jazz')) return 'The Sophisticate';
    if (g.contains('classical')) return 'The Purist';
    if (g.contains('r&b') || g.contains('soul')) return 'The Feeler';
    if (g.contains('electronic') || g.contains('edm')) return 'The Night Runner';
    if (g.contains('indie') || g.contains('alternative')) return 'The Deep Diver';
    if (g.contains('country')) return 'The Storyteller';
    if (g.contains('latin')) return 'The Life of the Party';
    return 'The Music Lover';
  }

  Future<void> _playPreviewSong(Map<String, dynamic>? songData) async {
    if (songData == null) return;
    final controller = _playerController!;
    final song = Song(
      id: songData['Song_id'] as int,
      title: songData['Title'] as String,
      artist: songData['Artist'] as String,
      genre: '',
      assetPath: (songData['Asset_path'] as String?) ?? '',
    );
    if (song.assetPath.isEmpty) return;
    _previousVolume ??= controller.volume;
    await controller.loadSong([song], 0);
    // The Windows player applies a cubic curve, so the same loudness needs a higher value.
    await controller.setVolume(Platform.isWindows ? 0.7 : 0.4);
  }

  void _onPageChanged(int index) {
    setState(() => _currentPage = index);
    HapticFeedback.lightImpact();
    _slideAnimController.reset();
    _slideAnimController.forward();

    if (index >= _slideTypes.length) return;
    final type = _slideTypes[index];

    if (type == 'closing') {
      _playerController!.pause();
      return;
    }

    final stats = _stats!;
    final topSongs = (stats['top_songs'] as List).cast<Map<String, dynamic>>();
    final topArtistSong = stats['top_artist_song'] as Map<String, dynamic>?;
    final topSong = topSongs.isNotEmpty ? topSongs.first : null;

    if (type == 'topSong' && topSong != null) {
      _playPreviewSong(topSong);
    } else if (type == 'topArtist' && topArtistSong != null) {
      _playPreviewSong(topArtistSong);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // The cards are designed for a phone, so a desktop window shows them in a column.
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: Platform.isWindows ? 520 : double.infinity),
              child: PageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                onPageChanged: _onPageChanged,
                itemCount: _cards.length,
                itemBuilder: (context, index) => SlideTransition(
                  position: _slideAnim,
                  child: FadeTransition(
                    opacity: _fadeAnim,
                    child: _cards[index],
                  ),
                ),
              ),
            ),
          ),

          // Page indicator
          Positioned(
            right: 14,
            top: 0, bottom: 0,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(_cards.length, (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  width: 5,
                  height: _currentPage == i ? 22 : 5,
                  decoration: BoxDecoration(
                    color: _currentPage == i ? Colors.white : Colors.white24,
                    borderRadius: BorderRadius.circular(3),
                  ),
                )),
              ),
            ),
          ),

          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 8,
            child: const BackButton(color: Colors.white),
          ),

          // Watermark toggle (only on last card)
          if (_currentPage == _cards.length - 1)
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              right: 40,
              child: GestureDetector(
                onTap: () {
                  setState(() => _showWatermark = !_showWatermark);
                  _saveWatermarkPref(_showWatermark);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black38,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _showWatermark ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                        color: Colors.white54, size: 14,
                      ),
                      const SizedBox(width: 4),
                      const Text('PLUMM tag', style: TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _cardBase({required List<Color> colors, required Widget child, AlignmentGeometry begin = Alignment.topLeft, AlignmentGeometry end = Alignment.bottomRight}) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: begin, end: end),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 56, 28, 48),
          child: child,
        ),
      ),
    );
  }

  Widget _label(String text) => Text(
    text,
    style: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: Colors.white.withOpacity(0.5),
      letterSpacing: 1.5,
    ),
  );

  Widget _bigNumber(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 100,
      fontWeight: FontWeight.w900,
      color: Colors.white,
      height: 0.9,
    ),
  );

  Widget _buildIntroCard() => _cardBase(
    colors: [const Color(0xFF0D0020), const Color(0xFF3D0066), AppTheme.primary],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Spacer(),
        Text(
          '$_year',
          style: TextStyle(
            fontSize: 120,
            fontWeight: FontWeight.w900,
            color: Colors.white.withOpacity(0.08),
            height: 1,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Your\nMusic\nWrapped.',
          style: TextStyle(fontSize: 60, fontWeight: FontWeight.w900, color: Colors.white, height: 1.0),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.12),
            borderRadius: BorderRadius.circular(AppTheme.radiusFull),
            border: Border.all(color: Colors.white24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.keyboard_arrow_up_rounded, color: Colors.white70, size: 18),
              const SizedBox(width: 6),
              Text('Swipe up to begin', style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.7), fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        const Spacer(),
      ],
    ),
  );

  Widget _buildTotalPlaysCard(int totalPlays) => _cardBase(
    colors: [const Color(0xFF001A0D), const Color(0xFF003320), const Color(0xFF00C853)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _label('THIS YEAR YOU PLAYED'),
        const SizedBox(height: 16),
        _bigNumber('$totalPlays'),
        const SizedBox(height: 8),
        const Text('songs.', style: TextStyle(fontSize: 52, fontWeight: FontWeight.w900, color: Colors.white, height: 1)),
        const SizedBox(height: 32),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(AppTheme.radiusFull),
          ),
          child: Text(
            totalPlays > 500 ? "That's seriously impressive" :
            totalPlays > 200 ? "You've been busy" :
            "Every song counts",
            style: const TextStyle(fontSize: 14, color: Colors.white70, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  Widget _buildTotalTimeCard(int seconds) {
    final hours = seconds ~/ 3600;
    final days = (hours / 24).toStringAsFixed(1);
    return _cardBase(
      colors: [const Color(0xFF1A0040), const Color(0xFF4A0080), AppTheme.primary],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _label('TIME SPENT LISTENING'),
          const SizedBox(height: 16),
          Text(
            _formatTime(seconds),
            style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1),
          ),
          const SizedBox(height: 12),
          Text(
            'of music this year.',
            style: TextStyle(fontSize: 22, color: Colors.white.withOpacity(0.6), fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 32),
          if (hours > 24)
            Text(
              "That's $days full days of music.",
              style: TextStyle(fontSize: 16, color: Colors.white.withOpacity(0.5)),
            ),
        ],
      ),
    );
  }

  Widget _buildTopSongCard(Map<String, dynamic> song) => _cardBase(
    colors: [const Color(0xFF1A0020), const Color(0xFF600040), AppTheme.secondary],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _label('YOUR #1 SONG'),
        const SizedBox(height: 28),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
          child: CachedArtwork(songId: song['Song_id'] as int, size: 220, borderRadius: 0),
        ),
        const SizedBox(height: 28),
        Text(
          song['Title'] as String,
          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Colors.white, height: 1.05),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),
        Text(
          song['Artist'] as String,
          style: TextStyle(fontSize: 18, color: Colors.white.withOpacity(0.6), fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            _statChip('${(song['play_count'] as num?)?.toInt() ?? 0} plays'),
            if (((song['total_seconds'] as num?)?.toInt() ?? 0) > 0) ...[
              const SizedBox(width: 8),
              _statChip(_formatTime((song['total_seconds'] as num).toInt())),
            ],
          ],
        ),
      ],
    ),
  );

  Widget _buildTopArtistCard(Map<String, dynamic> artist) => _cardBase(
    colors: [const Color(0xFF001030), const Color(0xFF003080), const Color(0xFF0060FF)],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _label('YOUR #1 ARTIST'),
        const SizedBox(height: 24),
        Text(
          artist['Artist'] as String,
          style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w900, color: Colors.white, height: 1.05),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 20),
        _statChip('${(artist['play_count'] as num?)?.toInt() ?? 0} plays this year'),
        const SizedBox(height: 40),
        Text(
          'You really went off. 🎤',
          style: TextStyle(fontSize: 16, color: Colors.white.withOpacity(0.45)),
        ),
      ],
    ),
  );

  Widget _buildTopSongsListCard(List<Map<String, dynamic>> songs) => _cardBase(
    colors: [const Color(0xFF0A0A1A), const Color(0xFF1A1A40), const Color(0xFF3333AA)],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _label('YOUR TOP SONGS'),
        const SizedBox(height: 8),
        const Text('Top 5', style: TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Colors.white, height: 1)),
        const SizedBox(height: 28),
        ...songs.take(5).toList().asMap().entries.map((e) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text('${e.key + 1}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white.withOpacity(0.2))),
              ),
              const SizedBox(width: 8),
              CachedArtwork(songId: e.value['Song_id'] as int, size: 42, borderRadius: AppTheme.radiusSmall),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.value['Title'] as String, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(e.value['Artist'] as String, style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.5)), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Text('${(e.value['play_count'] as num?)?.toInt() ?? 0}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white.withOpacity(0.4))),
            ],
          ),
        )),
      ],
    ),
  );

  Widget _buildTopArtistsListCard(List<Map<String, dynamic>> artists) => _cardBase(
    colors: [const Color(0xFF1A0A00), const Color(0xFF4A1A00), const Color(0xFFFF6600)],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _label('YOUR TOP ARTISTS'),
        const SizedBox(height: 8),
        const Text('Top 5', style: TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Colors.white, height: 1)),
        const SizedBox(height: 28),
        ...artists.take(5).toList().asMap().entries.map((e) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text('${e.key + 1}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white.withOpacity(0.2))),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(e.value['Artist'] as String, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              Text('${(e.value['play_count'] as num?)?.toInt() ?? 0} plays', style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.45))),
            ],
          ),
        )),
      ],
    ),
  );

  Widget _buildTopGenreCard(List<Map<String, dynamic>> genres) {
    final genre = genres.first['Genre'] as String;
    final tag = _personalityTag(genre);
    return _cardBase(
      colors: [const Color(0xFF002020), const Color(0xFF005050), const Color(0xFF00CCCC)],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _label('YOUR SOUND'),
          const SizedBox(height: 16),
          Text(genre, style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w900, color: Colors.white, height: 1)),
          const SizedBox(height: 8),
          Text('was your top genre.', style: TextStyle(fontSize: 20, color: Colors.white.withOpacity(0.55), fontWeight: FontWeight.w600)),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                const Text('🎭', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('That makes you', style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.5))),
                      Text(tag, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (genres.length > 1) ...[
            const SizedBox(height: 24),
            ...genres.skip(1).take(3).map((g) {
              final pct = (g['play_count'] as num).toDouble() / (genres.first['play_count'] as num).toDouble();
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(width: 80, child: Text(g['Genre'] as String, style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.5)), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                        child: LinearProgressIndicator(value: pct, minHeight: 3, backgroundColor: Colors.white12, valueColor: const AlwaysStoppedAnimation(Colors.white30)),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildTopMonthCard(Map<String, dynamic> month) => _cardBase(
    colors: [const Color(0xFF001A1A), const Color(0xFF004444), const Color(0xFF00AA88)],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _label('YOUR BIGGEST MONTH'),
        const SizedBox(height: 16),
        Text(
          monthName(month['month'] as int),
          style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: Colors.white, height: 1),
        ),
        const SizedBox(height: 12),
        Text('was when you\nlistened the most.', style: TextStyle(fontSize: 22, color: Colors.white.withOpacity(0.6), fontWeight: FontWeight.w600, height: 1.3)),
        const SizedBox(height: 24),
        _statChip('${(month['play_count'] as num?)?.toInt() ?? 0} songs that month'),
      ],
    ),
  );

  Widget _buildPeakHourCard(Map<String, dynamic> peakHour) {
    final hour = (peakHour['hour'] as num).toInt();
    final label = peakHourLabel(hour);
    final desc = peakHourDescription(hour);
    final displayHour = hour == 0 ? '12 AM' : hour < 12 ? '$hour AM' : hour == 12 ? '12 PM' : '${hour - 12} PM';
    return _cardBase(
      colors: [const Color(0xFF0A001A), const Color(0xFF200040), const Color(0xFF7C4DFF)],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _label('WHEN YOU LISTEN MOST'),
          const SizedBox(height: 16),
          Text(displayHour, style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w900, color: Colors.white, height: 1)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                const Text('🎧', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("You're a", style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.5))),
                      Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(desc, style: TextStyle(fontSize: 16, color: Colors.white.withOpacity(0.45), height: 1.5)),
        ],
      ),
    );
  }

  Widget _buildClosingCard(
    int totalPlays,
    int totalSeconds,
    List<Map<String, dynamic>> topSongs,
    List<Map<String, dynamic>> topArtists,
    List<Map<String, dynamic>> topGenres,
  ) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0D0020), Color(0xFF1A0040), Color(0xFF2D0060)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 56, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              //Header
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$_year', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white.withOpacity(0.4), letterSpacing: 2)),
                        const Text('Your Year\nin Music', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1)),
                      ],
                    ),
                  ),
                  if (_showWatermark)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [AppTheme.primary, AppTheme.secondary]),
                        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                      ),
                      child: const Text('PLUMM', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                ],
              ),

              const SizedBox(height: 24),
              Container(height: 1, color: Colors.white10),
              const SizedBox(height: 20),

              //artists + songs
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label('TOP ARTISTS'),
                        const SizedBox(height: 10),
                        ...topArtists.take(5).toList().asMap().entries.map((e) => Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Row(
                            children: [
                              Text('${e.key + 1}. ', style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.3), fontWeight: FontWeight.w700)),
                              Expanded(child: Text(e.value['Artist'] as String, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis)),
                            ],
                          ),
                        )),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 130, color: Colors.white10, margin: const EdgeInsets.symmetric(horizontal: 12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label('TOP SONGS'),
                        const SizedBox(height: 10),
                        ...topSongs.take(5).toList().asMap().entries.map((e) => Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Row(
                            children: [
                              Text('${e.key + 1}. ', style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.3), fontWeight: FontWeight.w700)),
                              Expanded(child: Text(e.value['Title'] as String, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis)),
                            ],
                          ),
                        )),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),
              Container(height: 1, color: Colors.white10),
              const SizedBox(height: 16),

              // Stats row
              Row(
                children: [
                  Expanded(child: _statBlock('SONGS PLAYED', '$totalPlays')),
                  Expanded(child: _statBlock('TIME LISTENED', _formatTime(totalSeconds))),
                  if (topGenres.isNotEmpty)
                    Expanded(child: _statBlock('TOP GENRE', topGenres.first['Genre'] as String)),
                ],
              ),

              const Spacer(),

              // Done button
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [AppTheme.primary, AppTheme.secondary]),
                    borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                    boxShadow: [BoxShadow(color: AppTheme.primary.withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 6))],
                  ),
                  child: const Center(
                    child: Text('That\'s a wrap', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _statChip(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(0.12),
      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
      border: Border.all(color: Colors.white12),
    ),
    child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
  );

  Widget _statBlock(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white.withOpacity(0.4), letterSpacing: 1)),
      const SizedBox(height: 4),
      Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
    ],
  );
}