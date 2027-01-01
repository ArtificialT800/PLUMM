import 'package:plumm/theme.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/widgets/song_list_tile.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/animated_equalizer.dart';
import 'package:plumm/widgets/mini_player.dart';
import 'package:plumm/widgets/song_option_tile.dart';
import 'package:plumm/widgets/song_options_sheet.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/utils/desktop_route.dart';
import 'package:plumm/widgets/sidebar.dart';
import 'package:plumm/utils/keyboard_shortcuts.dart';
import 'package:plumm/screens/now_playing_screen.dart';
import 'package:plumm/screens/home_screen.dart';
import 'package:plumm/screens/search_screen.dart';
import 'package:plumm/screens/playlists_screen.dart';
import 'package:plumm/screens/settings_screen.dart';
import 'package:plumm/screens/group_detail_screen.dart';
import 'package:plumm/screens/lyrics_screen.dart';
import 'package:plumm/screens/transfer_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:shimmer/shimmer.dart';
import 'dart:async';
import 'dart:io';

class SongListScreen extends StatefulWidget {
  final String userName;
  const SongListScreen({super.key, this.userName = ''});

  @override
  State<SongListScreen> createState() => _SongListScreenState();
}

const _destinations = [
  (icon: Icons.home_outlined, selected: Icons.home_rounded, label: 'Home'),
  (icon: Icons.music_note_outlined, selected: Icons.music_note, label: 'Songs'),
  (icon: Icons.search_outlined, selected: Icons.search_rounded, label: 'Search'),
  (icon: Icons.queue_music_outlined, selected: Icons.queue_music, label: 'Playlists'),
  (icon: Icons.settings_outlined, selected: Icons.settings, label: 'Settings'),
];

class _SongListScreenState extends State<SongListScreen> {
  List<SongModel> _songs = [];
  List<SongModel> _filtered = [];
  String _query = '';
  int _currentNavIndex = 0;
  SortOption _sortOption = SortOption.titleAsc;
  int _libraryTab = 0;
  late String _userName;
  final Map<int, Widget> _builtScreens = {};
  final ScrollController _songsScrollController = ScrollController();
  Future<void> Function()? _homeRefresh;
  // Keeps the pages alive when resizing moves them in or out of the sidebar row.
  final GlobalKey _pagesKey = GlobalKey();
  PlayerController? _controller;
  
  @override
  void initState() {
    super.initState();
    _userName = widget.userName;
    tabRequest.addListener(_onTabRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final controller = context.read<PlayerController>();
      _controller = controller;
      await controller.loadAllSongs();
      if (!mounted) return;
      setState(() {
        _songs = controller.allSongs;
        _filtered = List.from(controller.allSongs);
      });
      _sortSongs();
      controller.addListener(_onControllerUpdated);
    });
  }
  
  void _onControllerUpdated() {
    if (!mounted) return;
    final controller = _controller;
    if (controller == null) return;
    setState(() {
      _songs = controller.allSongs;
      if (_query.isEmpty) _filtered = List.from(controller.allSongs);
    });
    _sortSongs();
  }
  
  @override
  void dispose() {
    _controller?.removeListener(_onControllerUpdated);
    tabRequest.removeListener(_onTabRequest);
    _songsScrollController.dispose();
    super.dispose();
  }
  
  void _onTabRequest() {
    final tab = tabRequest.value;
    if (tab != null && tab != _currentNavIndex) _selectTab(tab);
  }

  // Picking the current tab again refreshes Home or scrolls Songs to the top.
  void _selectTab(int index) {
    if (index == _currentNavIndex) {
      if (index == 0) {
        _homeRefresh?.call();
      } else if (index == 1) {
        if (_songsScrollController.hasClients) {
          _songsScrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      }
      return;
    }
    // A text field on the tab being left must not keep receiving keys.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _currentNavIndex = index);
  }

  Widget _getScreen(int index) {
    if (index == 1) return _buildLibrary();

    if (!_builtScreens.containsKey(index)) {
      _builtScreens[index] = switch (index) {
        0 => HomeScreen(userName: _userName, onRefreshReady: (fn) => _homeRefresh = fn),
        1 => _buildLibrary(),
        2 => const SearchScreen(),
        3 => const PlaylistsScreen(),
        4 => const SettingsScreen(),
        _ => const SizedBox(),
      };
    }
    return _builtScreens[index]!;
  }
  
  Map<String, List<SongModel>> _artistGroups = {};
  Map<String, List<SongModel>> _albumGroups = {};
  
  void _recomputeGroups() {
    final songs = _songs;
    final artistMap = <String, List<SongModel>>{};
    final albumMap = <String, List<SongModel>>{};
    for (final song in songs) {
      artistMap.putIfAbsent(song.artist ?? 'Unknown Artist', () => []).add(song);
      albumMap.putIfAbsent(song.album ?? 'Unknown Album', () => []).add(song);
    }
    _artistGroups = Map.fromEntries(artistMap.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
    _albumGroups = Map.fromEntries(albumMap.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
  }
  
  void _sortSongs() {
    setState(() {
      if (_filtered.isEmpty && _query.isEmpty) {
        _filtered = List.from(context.read<PlayerController>().allSongs);
      }
      switch (_sortOption) {
        case SortOption.titleAsc:
          _filtered.sort((a, b) => a.title.compareTo(b.title));
          break;
        case SortOption.titleDesc:
          _filtered.sort((a, b) => b.title.compareTo(a.title));
          break;
        case SortOption.artistAsc:
          _filtered.sort((a, b) => (a.artist ?? '').compareTo(b.artist ?? ''));
          break;
        case SortOption.artistDesc:
          _filtered.sort((a, b) => (b.artist ?? '').compareTo(a.artist ?? ''));
          break;
        case SortOption.dateAsc:
          _filtered.sort((a, b) => (a.dateAdded ?? 0).compareTo(b.dateAdded ?? 0));
          break;
        case SortOption.dateDesc:
          _filtered.sort((a, b) => (b.dateAdded ?? 0).compareTo(a.dateAdded ?? 0));
          break;
      }
      _recomputeGroups();
    });
  }
  
  void _showSortSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: AppTheme.bottomSheetShape,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 36, height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Sort by', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ),
              const Divider(color: Colors.white10, height: 1),
              ...[
                (SortOption.titleAsc, 'Title (A-Z)', Icons.sort_by_alpha_rounded),
                (SortOption.titleDesc, 'Title (Z-A)', Icons.sort_by_alpha_rounded),
                (SortOption.artistAsc, 'Artist (A-Z)', Icons.person_outline_rounded),
                (SortOption.artistDesc, 'Artist (Z-A)', Icons.person_outline_rounded),
                (SortOption.dateDesc, 'Date added (newest)', Icons.calendar_today_rounded),
                (SortOption.dateAsc, 'Date added (oldest)', Icons.calendar_today_rounded),
              ].map((item) {
                final (option, label, icon) = item;
                final isSelected = _sortOption == option;
                return ListTile(
                  onTap: () {
                    setState(() => _sortOption = option);
                    _sortSongs();
                    Navigator.pop(context);
                  },
                  leading: Icon(icon, color: isSelected ? AppTheme.primary : Colors.white38, size: 20),
                  title: Text(label, style: TextStyle(
                    fontSize: 15,
                    color: isSelected ? AppTheme.primary : Colors.white,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  )),
                  trailing: isSelected ? Icon(Icons.check_rounded, color: AppTheme.primary, size: 20) : null,
                );
              }),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildLibrary() {
    // Read here because select cannot be called inside the layout builder below.
    final currentSongId = context.select<PlayerController, int?>((c) => c.currentSong?.id);
    return PageGutter(builder: (context, gutter) => CustomScrollView(
      controller: _songsScrollController,
      slivers: [
        SliverAppBar(
          backgroundColor: AppTheme.background,
          //surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          //scrolledUnderElevation: 0,
          pinned: true,
          floating: false,
          snap: false,
          automaticallyImplyLeading: false,
          toolbarHeight: kToolbarHeight,
          titleSpacing: 0,
          title: Padding(
            padding: EdgeInsets.fromLTRB(16 + gutter, 0, 4 + gutter, 0),
            child: Row(
              children: [
                Text(
                  'My Songs (${_filtered.length})',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: Colors.white),
                ),
                const Spacer(),
                if (_libraryTab == 0)
                  IconButton(
                    icon: const Icon(Icons.sort_rounded, color: Colors.white54),
                    onPressed: () => _showSortSheet(context),
                  ),
              ],
            ),
          ),
        ),
        SliverAppBar(
          backgroundColor: AppTheme.background,
          //surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          //scrolledUnderElevation: 0,
          pinned: false,
          floating: true,
          snap: true,
          primary: false,
          automaticallyImplyLeading: false,
          toolbarHeight: 48,
          titleSpacing: 0,
          title: Padding(
            padding: EdgeInsets.fromLTRB(16 + gutter, 0, 16 + gutter, 12),
            child: Row(
              children: [
                _libraryTabBtn('Songs', 0),
                const SizedBox(width: 8),
                _libraryTabBtn('Artists', 1),
                const SizedBox(width: 8),
                _libraryTabBtn('Albums', 2),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          sliver: switch (_libraryTab) {
            0 => _buildSongsSliver(currentSongId),
            1 => _buildGroupedSliver(_artistGroups, 'artist'),
            2 => _buildGroupedSliver(_albumGroups, 'album'),
            _ => const SliverToBoxAdapter(child: SizedBox()),
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    ));
  }
  
  Widget _libraryTabBtn(String label, int index) {
    final isSelected = _libraryTab == index;
    return GestureDetector(
      onTap: () => setState(() => _libraryTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary : Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(AppTheme.radiusFull),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : Colors.white38,
          ),
        ),
      ),
    );
  }
  
  Widget _emptyLibraryCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 60, 16, 0),
      child: GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TransferScreen())),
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
                    Text('Transfer music from your PC', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                    
                    SizedBox(height: 3),
                    Text('Move your music files to Plumm over WiFi', style: TextStyle(fontSize: 12, color: Colors.white38)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white24, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSongsSliver(int? currentSongId) {
    if (_filtered.isEmpty) return SliverToBoxAdapter(child: _emptyLibraryCard());
    final controller = context.read<PlayerController>();
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final song = _filtered[index];
            final isPlaying = currentSongId == song.id;
            final songObj = Song.fromModel(song, genre: controller.songModelToSong(song).genre);
            return SongListTile(
              song: songObj,
              isPlaying: isPlaying,
              heroTag: 'artwork_${song.id}',
              onTap: () {
                final queue = _filtered.map((s) => Song.fromModel(s, genre: controller.songModelToSong(s).genre)).toList();
                controller.loadSong(queue, index);
                Navigator.push(context, SlideUpRoute(page: const NowPlayingScreen()));
              },
              onOptions: () => showSongOptionsSheet(context, songObj),
            );
          },
          childCount: _filtered.length,
        ),
      ),
    );
  }
  
  Widget _buildGroupedSliver(Map<String, List<SongModel>> groups, String type) {
    final entries = groups.entries.toList();
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final entry = entries[index];
            final name = entry.key;
            final songs = entry.value;
            final firstSongId = songs.first.id;

        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            desktopRoute(GroupDetailScreen(
              name: name,
              type: type,
              songs: songs.map((s) => Song.fromModel(s)).toList(),
            )),
          ),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              color: Colors.transparent,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 52, height: 48,
                  child: songs.length >= 2
                      ? Stack(
                          children: [
                            Positioned(left: 8, top: 4,
                              child: CachedArtwork(songId: songs[1].id, size: 40, borderRadius: AppTheme.radiusSmall),
                            ),
                            CachedArtwork(songId: firstSongId, size: 40, borderRadius: AppTheme.radiusSmall),
                          ],
                        )
                      : CachedArtwork(songId: firstSongId, size: 40, borderRadius: AppTheme.radiusSmall),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text('${songs.length} ${songs.length == 1 ? 'song' : 'songs'}', style: const TextStyle(fontSize: 12, color: Colors.white38)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white24, size: 20),
              ],
            ),
          ),
        );
      },
          childCount: entries.length,
        ),
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PlayerController>();
    if (!controller.songsLoaded) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: Shimmer.fromColors(
          baseColor: AppTheme.surface,
          highlightColor: Colors.white10,
          child: PageGutter(builder: (context, gutter) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16 + gutter, MediaQuery.of(context).padding.top + 16, 16 + gutter, 24),
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // fake greeting card
                Container(
                  width: double.infinity,
                  height: 100,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                  ),
                ),

                const SizedBox(height: 32),
                // fake section title
                Container(height: 14, width: 140, color: Colors.white),
                const SizedBox(height: 16),
                // fake horizontal scroll row — playlists
                SizedBox(
                  height: 130,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 4,
                    itemBuilder: (_, __) => Container(
                      width: 110,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 32),
                // fake section title
                Container(height: 14, width: 100, color: Colors.white),
                const SizedBox(height: 16),
                // fake horizontal scroll row — artists (circles)
                SizedBox(
                  height: 90,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 5,
                    itemBuilder: (_, __) => Container(
                      width: 70,
                      margin: const EdgeInsets.only(right: 12),
                      child: Column(
                        children: [
                          Container(
                            width: 56, height: 56,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(height: 10, width: 50, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                ),
                
                const SizedBox(height: 32),
                Container(height: 14, width: 120, color: Colors.white),
                
                const SizedBox(height: 16),
                SizedBox(
                  height: 140,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 4,
                    itemBuilder: (_, __) => Container(
                      width: 120,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )),
        ),
      );
    }
    
    final wide = isWideLayout(context);
    final pages = IndexedStack(key: _pagesKey, index: _currentNavIndex, children: List.generate(5, (i) => _getScreen(i)));

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Column(
        children: [
          Expanded(
            child: !wide ? pages : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSidebar(currentTab: _currentNavIndex, onSelectTab: _selectTab),
                Expanded(child: pages),
              ],
            ),
          ),
          if (wide) const SizedBox(height: 8),
          const MiniPlayer(),
        ],
      ),
      bottomNavigationBar: wide ? null : NavigationBar(
        backgroundColor: AppTheme.surface,
        indicatorColor: AppTheme.primary.withOpacity(0.3),
        selectedIndex: _currentNavIndex,
        onDestinationSelected: _selectTab,
        destinations: [
          for (final d in _destinations)
            NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selected), label: d.label),
        ],
      ),
    );
  }
}