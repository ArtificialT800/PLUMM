import 'package:plumm/theme.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/widgets/playlist_cover.dart';
import 'package:plumm/screens/playlist_detail_screen.dart';
import 'package:plumm/utils/desktop_route.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';

// The Windows sidebar: the three main pages, every playlist, and Settings at the bottom.
class AppSidebar extends StatefulWidget {
  // Null on artist and playlist pages, where no main page is showing.
  final int? currentTab;
  final int? openPlaylistId;
  final ValueChanged<int> onSelectTab;

  const AppSidebar({super.key, required this.currentTab, this.openPlaylistId, required this.onSelectTab});

  @override
  State<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends State<AppSidebar> {
  // Kept between pages, so opening one does not blank the list or lose its scroll position.
  static List<Map<String, dynamic>> _lastPlaylists = [];
  static double _lastOffset = 0;

  List<Map<String, dynamic>> _playlists = _lastPlaylists;
  late final ScrollController _scroll = ScrollController(initialScrollOffset: _lastOffset);
  Timer? _reload;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _lastOffset = _scroll.offset);
    DatabaseHelper.playlistsChanged.addListener(_onPlaylistsChanged);
    _load();
  }

  @override
  void dispose() {
    DatabaseHelper.playlistsChanged.removeListener(_onPlaylistsChanged);
    _reload?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  // An import writes hundreds of rows in a row, so wait for them to settle.
  void _onPlaylistsChanged() {
    _reload?.cancel();
    _reload = Timer(const Duration(milliseconds: 250), _load);
  }

  Future<void> _load() async {
    final playlists = await DatabaseHelper.getPlaylists();
    _lastPlaylists = playlists;
    if (mounted) setState(() => _playlists = playlists);
  }

  void _openPlaylist(Map<String, dynamic> playlist) {
    final id = playlist['ID'] as int;
    if (id == widget.openPlaylistId) return;
    final controller = context.read<PlayerController>();
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    navigator.push(desktopRoute(
      PlaylistDetailScreen(
        playlistId: id,
        playlistName: playlist['Name'] as String,
        coverPath: playlist['Cover_path'] as String?,
        description: playlist['Description'] as String?,
        onUpdated: () async => controller.notifyPlaylistsChanged(),
      ),
      openPlaylistId: id,
    ));
  }

  Future<void> _createPlaylist() async {
    final controller = context.read<PlayerController>();
    final text = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('New playlist'),
        content: TextField(
          controller: text,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Name'),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, text.text), child: const Text('Create')),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    await DatabaseHelper.createPlaylist(name.trim());
    controller.notifyPlaylistsChanged();
  }

  Widget _row(IconData icon, IconData selectedIcon, String label, int tab) {
    final selected = widget.currentTab == tab;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? AppTheme.primary.withOpacity(0.3) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          onTap: () => widget.onSelectTab(tab),
          child: SizedBox(
            height: 40,
            child: Row(
              children: [
                const SizedBox(width: 12),
                Icon(selected ? selectedIcon : icon, size: 20, color: selected ? Colors.white : Colors.white60),
                const SizedBox(width: 12),
                Text(label, style: TextStyle(fontSize: 14, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? Colors.white : Colors.white60)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _playlistsHeader() {
    final selected = widget.currentTab == 3;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: selected ? AppTheme.primary.withOpacity(0.3) : Colors.transparent,
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                onTap: () => widget.onSelectTab(3),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  child: Text('YOUR PLAYLISTS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.4, color: selected ? Colors.white : Colors.white54)),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: _createPlaylist,
            icon: const Icon(Icons.add_rounded, size: 20),
            color: Colors.white70,
            tooltip: 'New playlist',
          ),
        ],
      ),
    );
  }

  Widget _playlistRow(Map<String, dynamic> playlist) {
    final selected = playlist['ID'] == widget.openPlaylistId;
    final count = playlist['song_count'] as int;
    return Material(
      color: selected ? AppTheme.primary.withOpacity(0.3) : Colors.transparent,
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        onTap: () => _openPlaylist(playlist),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              PlaylistCover(path: playlist['Cover_path'] as String?, size: 40, borderRadius: AppTheme.radiusSmall),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(playlist['Name'] as String, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('$count ${count == 1 ? 'song' : 'songs'}', style: const TextStyle(fontSize: 11, color: Colors.white38)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width >= 1200 ? 250.0 : 220.0;
    return Material(
      color: AppTheme.surface,
      child: SafeArea(
        right: false,
        bottom: false,
        child: SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 16, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 0, 12, 14),
                  child: Text('PLUMM', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 6, color: Colors.white)),
                ),
                _row(Icons.home_outlined, Icons.home_rounded, 'Home', 0),
                _row(Icons.music_note_outlined, Icons.music_note, 'Songs', 1),
                _row(Icons.search_outlined, Icons.search_rounded, 'Search', 2),
                const Divider(color: Colors.white12, height: 20),
                _playlistsHeader(),
                Expanded(
                  child: ListView.builder(
                    controller: _scroll,
                    padding: EdgeInsets.zero,
                    itemCount: _playlists.length,
                    itemBuilder: (context, index) => _playlistRow(_playlists[index]),
                  ),
                ),
                const Divider(color: Colors.white12, height: 12),
                _row(Icons.settings_outlined, Icons.settings, 'Settings', 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}