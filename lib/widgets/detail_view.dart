import 'package:plumm/theme.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/animated_equalizer.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/screens/now_playing_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'dart:ui' as ui;

const double _expandedHeight = 290;
const double _compactHeight = 96;
const double _rowHeight = 56;

// The wide Windows layout for an artist, album or playlist: a tinted header that
// shrinks to a slim bar as the song list scrolls.
class DetailView extends StatefulWidget {
  // A very small picture, stretched and blurred behind the header.
  final Widget backdrop;
  final Widget Function(double size) cover;
  final String title;
  final String subtitle;
  final String? description;
  final List<Song> songs;
  // The column after the title: the artist in a playlist, the album on an artist page.
  final bool showAlbum;
  final Widget? extraAction;
  final Widget? topAction;
  final String emptyMessage;
  final ValueChanged<Song> onOptions;

  const DetailView({
    super.key,
    required this.backdrop,
    required this.cover,
    required this.title,
    required this.subtitle,
    this.description,
    required this.songs,
    this.showAlbum = false,
    this.extraAction,
    this.topAction,
    this.emptyMessage = 'No songs yet',
    required this.onOptions,
  });

  @override
  State<DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends State<DetailView> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // The whole list becomes the queue, even when the search is hiding part of it.
  void _play(Song song) {
    final controller = context.read<PlayerController>();
    controller.loadSong(List<Song>.from(widget.songs), widget.songs.indexOf(song));
    Navigator.push(context, SlideUpRoute(page: const NowPlayingScreen()));
  }

  void _playAll({bool shuffled = false}) {
    if (widget.songs.isEmpty) return;
    final queue = List<Song>.from(widget.songs);
    if (shuffled) queue.shuffle();
    context.read<PlayerController>().loadSong(queue, 0);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PlayerController>();
    final library = <int, SongModel>{for (final s in controller.allSongs) s.id: s};
    final query = _search.text.trim().toLowerCase();
    final shown = query.isEmpty
        ? widget.songs
        : widget.songs.where((s) => s.title.toLowerCase().contains(query) || s.artist.toLowerCase().contains(query)).toList();

    return PageGutter(builder: (context, gutter) => CustomScrollView(
      slivers: [
        SliverPersistentHeader(pinned: true, delegate: _HeaderDelegate(view: widget, search: _searchField(), gutter: gutter, onPlay: () => _playAll(), onShuffle: () => _playAll(shuffled: true))),
        SliverPersistentHeader(pinned: true, delegate: _ColumnsDelegate(showAlbum: widget.showAlbum, gutter: gutter)),
        if (shown.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text(widget.songs.isEmpty ? widget.emptyMessage : 'No matches', style: const TextStyle(color: Colors.white38), textAlign: TextAlign.center)),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16 + gutter, 4, 16 + gutter, 8),
            sliver: SliverFixedExtentList(
              itemExtent: _rowHeight,
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final song = shown[index];
                  final info = library[song.id];
                  return _TrackRow(
                    number: index + 1,
                    song: song,
                    isCurrent: controller.currentSong?.id == song.id,
                    second: widget.showAlbum ? (info?.album ?? '') : song.artist,
                    length: _clock(info?.duration),
                    onTap: () => _play(song),
                    onOptions: () => widget.onOptions(song),
                  );
                },
                childCount: shown.length,
              ),
            ),
          ),
      ],
    ));
  }

  Widget _searchField() {
    return TextField(
      controller: _search,
      onChanged: (_) => setState(() {}),
      style: const TextStyle(fontSize: 13, color: Colors.white),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'Search these songs',
        hintStyle: const TextStyle(fontSize: 13, color: Colors.white38),
        prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Colors.white38),
        suffixIcon: _search.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white54),
                onPressed: () => setState(_search.clear),
              ),
        filled: true,
        fillColor: Colors.black.withOpacity(0.3),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusFull), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusFull), borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.6))),
      ),
    );
  }
}

String _clock(int? milliseconds) {
  if (milliseconds == null || milliseconds <= 0) return '';
  final total = Duration(milliseconds: milliseconds);
  return '${total.inMinutes}:${(total.inSeconds % 60).toString().padLeft(2, '0')}';
}

// "42 min" or "2 hr 14 min" for a list of songs.
String totalLength(List<Song> songs, List<SongModel> library) {
  final durations = <int, int>{for (final s in library) s.id: s.duration ?? 0};
  var milliseconds = 0;
  for (final song in songs) {
    milliseconds += durations[song.id] ?? 0;
  }
  final minutes = milliseconds ~/ 60000;
  return minutes < 60 ? '$minutes min' : '${minutes ~/ 60} hr ${minutes % 60} min';
}

class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  final DetailView view;
  final Widget search;
  final double gutter;
  final VoidCallback onPlay;
  final VoidCallback onShuffle;

  _HeaderDelegate({required this.view, required this.search, required this.gutter, required this.onPlay, required this.onShuffle});

  @override
  double get maxExtent => _expandedHeight;

  @override
  double get minExtent => _compactHeight;

  @override
  bool shouldRebuild(_HeaderDelegate oldDelegate) => true;

  // Both layouts stay in the tree, so the search field keeps focus while scrolling.
  Widget _layer({required double opacity, required bool active, required double height, required Widget child}) {
    return Positioned(
      left: gutter,
      right: gutter,
      bottom: 0,
      height: height,
      child: ExcludeFocus(
        excluding: !active,
        child: IgnorePointer(ignoring: !active, child: Opacity(opacity: opacity, child: child)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final canGoBack = Navigator.canPop(context);
    return LayoutBuilder(builder: (context, constraints) {
      final content = constraints.maxWidth - gutter * 2;
      final searchWidth = (content * 0.28).clamp(150.0, 240.0);
      final searchRight = view.topAction == null ? 24.0 : 72.0;
      return Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: AppTheme.background),
          // The tint sits inside the picture's clip and overhangs it. Drawn to the
          // same edges, it only half covers the edge pixels at scales like 125%,
          // and the bright picture shows through as a thin line.
          ClipRect(
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                RepaintBoundary(
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: 36, sigmaY: 36, tileMode: TileMode.clamp),
                    child: FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: 32, height: 32, child: view.backdrop)),
                  ),
                ),
                Positioned(
                  left: -2,
                  top: -2,
                  right: -2,
                  bottom: -2,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AppTheme.background.withOpacity(0.45), AppTheme.background.withOpacity(0.9)],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _layer(
            opacity: (1 - t * 1.8).clamp(0.0, 1.0),
            active: t < 0.5,
            height: maxExtent,
            child: _expanded(content >= 700 ? 2 : 1),
          ),
          _layer(
            opacity: ((t - 0.5) * 2).clamp(0.0, 1.0),
            active: t >= 0.5,
            height: minExtent,
            child: _compact(canGoBack, searchWidth + searchRight + 12),
          ),
          if (canGoBack)
            Positioned(left: gutter + 12, top: ui.lerpDouble(12, 24, t), child: const BackButton(color: Colors.white)),
          if (view.topAction != null)
            Positioned(right: gutter + 16, top: ui.lerpDouble(12, 24, t), child: view.topAction!),
          Positioned(right: gutter + searchRight, top: ui.lerpDouble(16, 28, t), width: searchWidth, height: 40, child: search),
        ],
      );
    });
  }

  Widget _expanded(int titleLines) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 0, 28, 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          view.cover(190),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(view.title, style: const TextStyle(fontSize: 44, height: 1.15, fontWeight: FontWeight.w800, color: Colors.white), maxLines: titleLines, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Text(view.subtitle, style: const TextStyle(fontSize: 13, color: Colors.white70), maxLines: 1, overflow: TextOverflow.ellipsis),
                if (view.description != null && view.description!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(view.description!, style: const TextStyle(fontSize: 13, color: Colors.white54), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(style: FilledButton.styleFrom(foregroundColor: Colors.white), onPressed: view.songs.isEmpty ? null : onPlay, icon: const Icon(Icons.play_arrow_rounded, size: 20), label: const Text('Play')),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white30)),
                      onPressed: view.songs.isEmpty ? null : onShuffle,
                      icon: const Icon(Icons.shuffle_rounded, size: 18),
                      label: const Text('Shuffle'),
                    ),
                    if (view.extraAction != null) view.extraAction!,
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _compact(bool canGoBack, double reserved) {
    return Padding(
      padding: EdgeInsets.only(left: canGoBack ? 68 : 24, right: reserved),
      child: Row(
        children: [
          view.cover(64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(view.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(view.subtitle, style: const TextStyle(fontSize: 12, color: Colors.white54), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          IconButton.filled(color: Colors.white, onPressed: view.songs.isEmpty ? null : onPlay, icon: const Icon(Icons.play_arrow_rounded), tooltip: 'Play'),
          IconButton(onPressed: view.songs.isEmpty ? null : onShuffle, icon: const Icon(Icons.shuffle_rounded, size: 20), color: Colors.white70, tooltip: 'Shuffle'),
        ],
      ),
    );
  }
}

// The one set of column widths shared by the labels and the rows.
Widget _columns({required Widget number, required Widget title, required Widget second, required Widget length, required Widget options}) {
  return Row(
    children: [
      SizedBox(width: 40, child: Center(child: number)),
      const SizedBox(width: 8),
      Expanded(flex: 5, child: title),
      const SizedBox(width: 12),
      Expanded(flex: 3, child: second),
      SizedBox(width: 64, child: Align(alignment: Alignment.centerRight, child: length)),
      SizedBox(width: 48, child: Center(child: options)),
    ],
  );
}

class _ColumnsDelegate extends SliverPersistentHeaderDelegate {
  final bool showAlbum;
  final double gutter;

  _ColumnsDelegate({required this.showAlbum, required this.gutter});

  @override
  double get maxExtent => 34;

  @override
  double get minExtent => 34;

  @override
  bool shouldRebuild(_ColumnsDelegate oldDelegate) => oldDelegate.gutter != gutter || oldDelegate.showAlbum != showAlbum;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    const style = TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white54);
    // A pinned header has to be exactly as tall as it says it is.
    return SizedBox.expand(
      child: Container(
        color: AppTheme.background,
        padding: EdgeInsets.symmetric(horizontal: 16 + gutter),
        child: Container(
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
          child: _columns(
            number: const Text('#', style: style),
            title: const Text('Title', style: style),
            second: Text(showAlbum ? 'Album' : 'Artist', style: style),
            length: const Text('Length', style: style),
            options: const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

class _TrackRow extends StatelessWidget {
  final int number;
  final Song song;
  final bool isCurrent;
  final String second;
  final String length;
  final VoidCallback onTap;
  final VoidCallback onOptions;

  const _TrackRow({required this.number, required this.song, required this.isCurrent, required this.second, required this.length, required this.onTap, required this.onOptions});

  @override
  Widget build(BuildContext context) {
    const faint = TextStyle(fontSize: 12, color: Colors.white54);
    return Material(
      color: isCurrent ? AppTheme.primary.withOpacity(0.15) : Colors.transparent,
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        onTap: onTap,
        onSecondaryTap: onOptions,
        child: _columns(
          number: isCurrent ? const AnimatedEqualizer() : Text('$number', style: faint),
          title: Row(
            children: [
              CachedArtwork(songId: song.id, size: 40, borderRadius: AppTheme.radiusSmall),
              const SizedBox(width: 12),
              Expanded(child: Text(song.title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isCurrent ? AppTheme.primary : Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          ),
          second: Text(second, style: faint, maxLines: 1, overflow: TextOverflow.ellipsis),
          length: Text(length, style: faint),
          options: IconButton(icon: const Icon(Icons.more_vert_rounded, size: 18), color: Colors.white38, onPressed: onOptions, tooltip: 'More'),
        ),
      ),
    );
  }
}