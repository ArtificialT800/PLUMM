import 'package:plumm/utils/desktop_route.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/screens/now_playing_screen.dart';
import 'package:plumm/screens/playlist_detail_screen.dart';
import 'package:plumm/screens/transfer_screen.dart';
import 'package:plumm/theme.dart';
import 'package:plumm/utils/date_utils.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/artist_avatar.dart';
import 'package:plumm/widgets/playlist_cover.dart';
import 'package:plumm/widgets/vinyl_banner.dart';
import 'package:plumm/screens/group_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:io';

class HomeScreen extends StatefulWidget {
  final String userName;
  final void Function(Future<void> Function() refreshFn)? onRefreshReady;
  const HomeScreen({super.key, this.userName = '', this.onRefreshReady});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, dynamic>> _recentSongs = [];
  List<Map<String, dynamic>> _recentArtists = [];
  List<Map<String, dynamic>> _recentPlaylists = [];
  List<Map<String, dynamic>>? _cachedRecentSongs;
  List<Map<String, dynamic>>? _cachedRecentArtists;
  List<Map<String, dynamic>>? _cachedRecentPlaylists;
  bool _homeLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onRefreshReady?.call(_onRefresh);
        _loadHomeData();
      }
    });
  }

  Future<void> _onRefresh() async {
    _cachedRecentSongs = null;
    await _loadHomeData();
  }

  Future<void> refresh() => _onRefresh();

  Future<void> _loadHomeData() async {
    if (_cachedRecentSongs != null) {
      setState(() {
        _recentSongs = _cachedRecentSongs!;
        _recentArtists = _cachedRecentArtists!;
        _recentPlaylists = _cachedRecentPlaylists!;
        _homeLoading = false;
      });
      return;
    }

    try {
      final results = await Future.wait([
        DatabaseHelper.getRecentSongs(limit: 15),
        DatabaseHelper.getRecentArtists(limit: 8),
        DatabaseHelper.getRecentPlaylists(limit: 8),
      ]);

      if (!mounted) return;
      setState(() {
        _recentSongs = results[0];
        _recentArtists = results[1];
        _recentPlaylists = results[2];
        _cachedRecentSongs = results[0];
        _cachedRecentArtists = results[1];
        _cachedRecentPlaylists = results[2];
        _homeLoading = false;
      });
    } catch (e) {
      debugPrint('Home load error: $e');
      if (mounted) setState(() => _homeLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_homeLoading) return const Center(child: CircularProgressIndicator());

    final bool isEmpty =
        _recentSongs.isEmpty && _recentArtists.isEmpty && _recentPlaylists.isEmpty;

    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: AppTheme.primary,
      child: PageGutter(builder: (context, gutter) => ListView(
        padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 24),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
                16, MediaQuery.of(context).padding.top + 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isWideLayout(context))
                  VinylBanner(
                    greeting: '${greetingForHour(DateTime.now().hour)}${widget.userName.isNotEmpty ? ', ${widget.userName}' : ''}',
                    recents: [for (final row in _recentSongs) _songFromRow(row)],
                    fallback: _greetingCard(isEmpty),
                  )
                else
                  _greetingCard(isEmpty),
                const SizedBox(height: 20),
                const Divider(color: Colors.white10, height: 1),
              ],
            ),
          ),

          if (isEmpty) _emptyState(context),

          if (_recentSongs.isNotEmpty) ...[
            _sectionHeader('Recently Played'),
            SizedBox(
              height: 210,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _recentSongs.length,
                itemBuilder: (context, index) => _songCard(context, _recentSongs[index]),
              ),
            ),
            const SizedBox(height: 28),
          ],

          if (_recentArtists.isNotEmpty) ...[
            _sectionHeader('Recent Artists'),
            SizedBox(
              height: 115,
              child: Platform.isWindows ? _artistLine(context) : ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _recentArtists.length,
                itemBuilder: (context, index) =>
                    _artistCard(context, _recentArtists[index]),
              ),
            ),
            const SizedBox(height: 28),
          ],

          if (_recentPlaylists.isNotEmpty) ...[
            _sectionHeader('Recent Playlists'),
            SizedBox(
              height: 180,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _recentPlaylists.length,
                itemBuilder: (context, index) =>
                    _playlistCard(context, _recentPlaylists[index]),
              ),
            ),
          ],
        ],
      )),
    );
  }

  Widget _greetingCard(bool isEmpty) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        gradient: LinearGradient(
          colors: [
            AppTheme.primary.withOpacity(0.2),
            AppTheme.secondary.withOpacity(0.12),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
            color: Colors.white.withOpacity(0.24), width: 2),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.15),
            blurRadius: 32,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${greetingForHour(DateTime.now().hour)}${widget.userName.isNotEmpty ? ', ${widget.userName}' : ''}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isEmpty ? 'Start listening' : 'What are we\nlistening to?',
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  Song _songFromRow(Map<String, dynamic> row) => Song(
        id: row['Song_id'] as int,
        title: row['Title'] as String,
        artist: row['Artist'] as String,
        genre: row['Genre'] as String?,
        assetPath: row['Asset_path'] as String? ?? '',
      );

  Widget _emptyState(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 0),
      child: Column(
        children: [
          const Icon(Icons.music_note_rounded, size: 52, color: Colors.white12),
          const SizedBox(height: 12),
          const Text(
            'No listening history yet',
            style: TextStyle(color: Colors.white38, fontSize: 14),
          ),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TransferScreen()),
            ),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                    ),
                    child: const Icon(Icons.wifi_rounded, color: AppTheme.primary, size: 22),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Transfer music from your PC',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Move your music files to Plumm over WiFi',
                          style: TextStyle(fontSize: 12, color: Colors.white38),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white24, size: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Text(
        title,
        style: const TextStyle(
            fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
      ),
    );
  }

  Widget _songCard(BuildContext context, Map<String, dynamic> song) {
    final controller = context.read<PlayerController>();
    return GestureDetector(
      onTap: () {
        controller.loadSong([_songFromRow(song)], 0);
        Navigator.push(context, SlideUpRoute(page: const NowPlayingScreen()));
      },
      child: Container(
        width: 140,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
          color: AppTheme.surface,
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withOpacity(0.12),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.vertical(
                      top: Radius.circular(AppTheme.radiusLarge)),
                  child: CachedArtwork(
                      songId: song['Song_id'] as int, size: 140, borderRadius: 0),
                ),
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.primary,
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primary.withOpacity(0.5),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: const Icon(Icons.play_arrow_rounded,
                        color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song['Title'] as String,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    song['Artist'] as String,
                    style: const TextStyle(fontSize: 11, color: Colors.white38),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Desktop shows as many artists as fit, spread across the whole line, without scrolling.
  Widget _artistLine(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fit = (constraints.maxWidth / 100).floor().clamp(1, 8);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final artist in _recentArtists.take(fit))
                Expanded(child: Center(child: _artistCard(context, artist, margin: EdgeInsets.zero))),
            ],
          );
        },
      ),
    );
  }

  Widget _artistCard(BuildContext context, Map<String, dynamic> artist, {EdgeInsets margin = const EdgeInsets.only(right: 16)}) {
    final artistName = artist['Artist'] as String;
    final firstSongId = artist['first_song_id'] as int;

    return GestureDetector(
      onTap: () {
        final controller = context.read<PlayerController>();
        final artistSongs = controller.allSongs
            .where((s) => (s.artist ?? '') == artistName)
            .map((s) => Song.fromModel(s, genre: controller.songModelToSong(s).genre))
            .toList();

        Navigator.push(
          context,
          desktopRoute(GroupDetailScreen(
              name: artistName,
              type: 'artist',
              songs: artistSongs,
            )),
        );
      },
      child: Container(
        width: 90,
        margin: margin,
        child: Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withOpacity(0.2),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ArtistAvatar(
                key: ValueKey(artistName),
                artistName: artistName,
                fallbackSongId: firstSongId,
                size: 72,
                circular: true,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              artistName,
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _playlistCard(BuildContext context, Map<String, dynamic> playlist) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        desktopRoute(PlaylistDetailScreen(
            playlistId: playlist['ID'] as int,
            playlistName: playlist['Name'] as String,
            coverPath: playlist['Cover_path'] as String?,
            description: playlist['Description'] as String?,
          ), openPlaylistId: playlist['ID'] as int),
      ),
      child: Container(
        width: 130,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
          color: AppTheme.surface,
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withOpacity(0.1),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PlaylistCover(
              path: playlist['Cover_path'] as String?,
              size: 130,
              borderRadius: AppTheme.radiusLarge,
              topOnly: true,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Text(
                playlist['Name'] as String,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}