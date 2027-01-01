import 'package:plumm/theme.dart';
import 'package:plumm/widgets/app_button.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/utils/lyrics.dart';
import 'package:plumm/models/song.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class LyricsScreen extends StatefulWidget {
  final Song song;
  const LyricsScreen({super.key, required this.song});
  
  @override
  State<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends State<LyricsScreen> {
  late Song _activeSong;
  List<LyricLine>? _lines;
  bool _loading = true;
  bool _synced = false;
  int _offsetMs = 0;
  int _lastScrolledIdx = -1;
  final ScrollController _scrollController = ScrollController();
  final List<GlobalKey> _lineKeys = [];
  PlayerController? _playerController;
  
  @override
  void initState() {
    super.initState();
    _activeSong = widget.song;
    _loadLyrics();
    _loadOffset();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = context.read<PlayerController>();
    if (controller != _playerController) {
      _playerController?.removeListener(_onSongChanged);
      _playerController = controller;
      _playerController!.addListener(_onSongChanged);
    }
  }

  void _onSongChanged() {
    final current = _playerController?.currentSong;
    if (current != null && current.id != _activeSong.id) {
      _activeSong = current;
      _lastScrolledIdx = -1;
      _offsetMs = 0;
      _loadOffset();
      _loadLyrics(_activeSong);
    }
  }
  
  @override
  void dispose() {
    _playerController?.removeListener(_onSongChanged);
    _scrollController.dispose();
    super.dispose();
  }
  
  Future<void> _loadLyrics([Song? song]) async {
    final target = song ?? _activeSong;
    final lines = await LrcParser.load(
      target.assetPath,
      target.title,
      target.artist,
      target.id,
    );

    // The song can change while the lyrics are still loading.
    if (!mounted || target.id != _activeSong.id) return;
    setState(() {
      _lines = lines;
      _synced = lines != null && lines.any((l) => l.time != null);
      _loading = false;
      _lineKeys.clear();
      if (lines != null) {
        _lineKeys.addAll(List.generate(lines.length, (_) => GlobalKey()));
      }
    });
  }
  
  Future<void> _loadOffset() async {
    final songId = _activeSong.id;
    final offset = await DatabaseHelper.getLyricsOffset(songId);
    if (mounted && songId == _activeSong.id) setState(() => _offsetMs = offset);
  }
  
  Future<void> _saveOffset(int songId, int offsetMs) async {
    await DatabaseHelper.saveLyricsOffset(songId, offsetMs);
  }
  
  void _showSyncSheet() {
    // The slider belongs to the song it was opened on, even if the next one starts.
    final songId = _activeSong.id;
    double draft = _offsetMs / 1000.0;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXL)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 16),
                width: 36, height: 4,
                decoration: BoxDecoration(
                    color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
              Row(
                children: [
                  const Icon(Icons.tune_rounded, color: AppTheme.primary, size: 20),
                  const SizedBox(width: 10),
                  const Text('Sync Lyrics',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                  const Spacer(),
                  if (draft != 0)
                    GestureDetector(
                      onTap: () => setSheet(() => draft = 0),
                      child: const Text('Reset', style: TextStyle(fontSize: 13, color: AppTheme.primary, fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const Text('If lyrics feel early or late, drag the slider to adjust.', style: TextStyle(fontSize: 13, color: Colors.white38, height: 1.4)),
              const SizedBox(height: 24),
              Text(
                draft == 0
                    ? 'No offset'
                    : draft > 0
                        ? '+${draft.toStringAsFixed(1)}s  (lyrics run ahead - shifting back)'
                        : '${draft.toStringAsFixed(1)}s  (lyrics run behind - shifting forward)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: draft == 0 ? Colors.white38 : AppTheme.primary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Slider(
                value: draft.clamp(-30.0, 30.0),
                min: -30.0,
                max: 30.0,
                divisions: 120,
                activeColor: AppTheme.primary,
                inactiveColor: Colors.white12,
                onChanged: (v) => setSheet(() => draft = v),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Text('-30s', style: TextStyle(fontSize: 11, color: Colors.white24)),
                    Text('0', style: TextStyle(fontSize: 11, color: Colors.white24)),
                    Text('+30s', style: TextStyle(fontSize: 11, color: Colors.white24)),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              AppButton(
                label: 'Save',
                verticalPadding: 14,
                onTap: () async {
                  final newOffsetMs = (draft * 1000).round();
                  if (songId == _activeSong.id) setState(() => _offsetMs = newOffsetMs);
                  await _saveOffset(songId, newOffsetMs);
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  int _currentIndex(Duration position) {
    if (_lines == null) return 0;

    final adjusted = position + Duration(milliseconds: _offsetMs);
    int idx = 0;
    for (int i = 0; i < _lines!.length; i++) {
      if (_lines![i].time != null && _lines![i].time! <= adjusted) idx = i;
    }
    return idx;
  }
  
  void _scrollToCurrent(int index) {
    if (!_scrollController.hasClients) return;
    final key = _lineKeys[index];
    final ctx = key.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        alignment: 0.4);
  }
  
  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PlayerController>();
    final position = controller.position;

    if (_loading) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        appBar: _appBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_lines == null) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        appBar: _appBar(),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lyrics_outlined, size: 64, color: Colors.white12),
              const SizedBox(height: 16),
              const Text('No lyrics found',
                  style: TextStyle(color: Colors.white38, fontSize: 16)),
              const SizedBox(height: 8),
              const Text(
                'Add a .lrc or .txt file\nnext to your mp3 with the same name',
                style: TextStyle(color: Colors.white24, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final currentIdx = _synced ? _currentIndex(position) : -1;
    if (_synced && currentIdx >= 0 && currentIdx != _lastScrolledIdx) {
      _lastScrolledIdx = currentIdx;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent(currentIdx));
    }
    
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: _appBar(),
      body: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 120),
        itemCount: _lines!.length,
        itemBuilder: (context, index) {
          final line = _lines![index];
          final isActive = _synced && index == currentIdx;
          final isPast = _synced && index < currentIdx;
 
          return GestureDetector(
            onTap: _synced && line.time != null
                ? () {
                    final seekTarget =
                        line.time! - Duration(milliseconds: _offsetMs);
                    controller.seekTo(
                        seekTarget < Duration.zero ? Duration.zero : seekTarget);
                  }
                : null,
            child: Container(
              key: _lineKeys.isNotEmpty ? _lineKeys[index] : null,
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                line.text,
                style: TextStyle(
                  fontSize: isActive ? 22 : 17,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                  color: isActive
                      ? Colors.white
                      : isPast
                          ? Colors.white24
                          : Colors.white38,
                  height: 1.4,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
  
  AppBar _appBar() => AppBar(
    backgroundColor: Colors.transparent,
    elevation: 0,
    leading: IconButton(
      icon: const Icon(Icons.keyboard_arrow_down, size: 32),
      onPressed: () => Navigator.pop(context),
    ),
    title: Column(
      children: [
        Text(_activeSong.title,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        Text(_activeSong.artist,
            style: TextStyle(fontSize: 11, color: AppTheme.primary)),
      ],
    ),
    centerTitle: true,
    actions: [
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              icon: Icon(Icons.tune_rounded,
                  color: _offsetMs != 0 ? AppTheme.primary : Colors.white38,
                  size: 20),
              tooltip: 'Sync lyrics',
              onPressed: _synced ? _showSyncSheet : null,
            ),
            if (_offsetMs != 0)
              Positioned(
                top: 8, right: 8,
                child: Container(
                  width: 6, height: 6,
                  decoration: const BoxDecoration(
                      color: AppTheme.primary, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}