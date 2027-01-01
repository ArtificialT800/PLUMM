import 'package:plumm/utils/desktop_route.dart';
import 'package:plumm/theme.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/models/song.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:plumm/widgets/animated_equalizer.dart';
import 'package:plumm/widgets/song_option_tile.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/screens/lyrics_screen.dart';
import 'package:plumm/screens/group_detail_screen.dart';
import 'package:plumm/widgets/seek_bar.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:io';

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  void _showSleepTimerSheet(BuildContext context, PlayerController controller) {
    final customController = TextEditingController();
    
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface,
      isScrollControlled: true,
      shape: AppTheme.bottomSheetShape,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(24, 20, 24, MediaQuery.of(context).viewInsets.bottom + 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(bottom: 16),
                width: 36, height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
            ),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [AppTheme.primary.withOpacity(0.3), AppTheme.secondary.withOpacity(0.2)]),
                        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                      ),
                      child: const Icon(Icons.bedtime_rounded, color: Colors.white, size: 18),
                    ),
                    const SizedBox(width: 12),
                    const Text('Sleep Timer', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                  ],
                ),
                if (controller.sleepMinutesRemaining != null)
                  GestureDetector(
                    onTap: () {
                      controller.cancelSleepTimer();
                      Navigator.pop(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                        border: Border.all(color: Colors.red.withOpacity(0.3)),
                      ),
                      child: const Text('Cancel', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.red)),
                    ),
                  ),
              ],
            ),

            if (controller.sleepMinutesRemaining != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.timer_rounded, color: AppTheme.primary, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'Stops in ${controller.sleepMinutesRemaining} minute${controller.sleepMinutesRemaining == 1 ? '' : 's'}',
                      style: TextStyle(fontSize: 14, color: AppTheme.primary, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),
            // preset chips
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [5, 10, 15, 20, 30, 45, 60, 90].map((minutes) {
                final isActive = controller.sleepMinutesRemaining == minutes;
                return GestureDetector(
                  onTap: () {
                    controller.setSleepTimer(minutes);
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                      color: isActive ? AppTheme.primary : Colors.white.withOpacity(0.07),
                      border: Border.all(
                        color: isActive ? AppTheme.primary : Colors.white.withOpacity(0.1),
                      ),
                      boxShadow: isActive ? [BoxShadow(color: AppTheme.primary.withOpacity(0.3), blurRadius: 8)] : null,
                    ),
                    child: Text(
                      minutes >= 60 ? '${minutes ~/ 60}h ${minutes % 60 > 0 ? '${minutes % 60}m' : ''}' : '$minutes min',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isActive ? Colors.white : Colors.white60,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 24),
            const Divider(color: Colors.white10),
            const SizedBox(height: 16),

            // custom time input
            const Text('Custom', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white54, letterSpacing: 1)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: customController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      hintText: 'Enter minutes...',
                      hintStyle: const TextStyle(color: Colors.white24),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.06),
                      suffixText: 'min',
                      suffixStyle: const TextStyle(color: Colors.white38),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                        borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                        borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.6), width: 1.5),
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () {
                    final minutes = int.tryParse(customController.text.trim());
                    if (minutes == null || minutes <= 0) return;
                    controller.setSleepTimer(minutes);
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [AppTheme.primary, AppTheme.secondary]),
                      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                      boxShadow: [BoxShadow(color: AppTheme.primary.withOpacity(0.4), blurRadius: 12)],
                    ),
                    child: const Text('Set', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showQueueSheet(BuildContext context, PlayerController controller) {
    final scrollController = ScrollController(
      initialScrollOffset: (controller.currentIndex * 72.0).clamp(0.0, double.infinity),
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface,
      isScrollControlled: true,
      shape: AppTheme.bottomSheetShape,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, _) => Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 36, height: 4,
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                children: [
                  const Text('Queue', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                  const Spacer(),
                  Text('${controller.queue.length} songs', style: const TextStyle(fontSize: 13, color: Colors.white38)),
                ],
              ),
            ),
            const Divider(color: Colors.white10, height: 1),
            Expanded(child: _queueList(context, controller, scrollController)),
          ],
        ),
      ),
    );
  }

  Widget _queueList(BuildContext context, PlayerController controller, ScrollController scrollController) {
    return ReorderableListView.builder(
      scrollController: scrollController,
      buildDefaultDragHandles: !Platform.isWindows,
      padding: const EdgeInsets.only(bottom: 24, top: 8),
      itemCount: controller.queue.length,
      onReorder: (oldIndex, newIndex) {
        if (newIndex > oldIndex) newIndex--;
        controller.reorderQueue(oldIndex, newIndex);
      },
      itemBuilder: (context, index) {
        final song = controller.queue[index];
        final isCurrent = index == controller.currentIndex;

        return ListTile(
          key: ValueKey('${song.id}_$index'),
          onTap: () {
            controller.loadSong(controller.queue, index);
            Navigator.pop(context);
          },
          tileColor: isCurrent ? AppTheme.primary.withOpacity(0.1) : Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMedium)),
          leading: Stack(
            children: [
              CachedArtwork(songId: song.id, size: 44, borderRadius: AppTheme.radiusSmall),
              if (isCurrent)
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                  ),
                  child: const Center(child: AnimatedEqualizer()),
                ),
            ],
          ),
          title: Text(
            song.title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
              color: isCurrent ? AppTheme.primary : Colors.white,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(song.artist, style: const TextStyle(fontSize: 12, color: Colors.white38), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Platform.isWindows
              ? ReorderableDragStartListener(
                  index: index,
                  child: const MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Icon(Icons.drag_handle_rounded, color: Colors.white24),
                  ),
                )
              : const Icon(Icons.drag_handle_rounded, color: Colors.white24),
        );
      },
    );
  }

  // Windows shows the queue as a panel down the right edge of the window.
  void _showQueuePanel(BuildContext context) {
    final controller = context.read<PlayerController>();
    final scrollController = ScrollController(
      initialScrollOffset: (controller.currentIndex * 72.0).clamp(0.0, double.infinity),
    );

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close queue',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, animation, secondaryAnimation) {
        final window = MediaQuery.sizeOf(context).width;
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: AppTheme.surface,
            borderRadius: const BorderRadius.horizontal(left: Radius.circular(AppTheme.radiusXL)),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: window < 460 ? window * 0.9 : 420,
              height: double.infinity,
              child: Consumer<PlayerController>(
                builder: (context, controller, _) => Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
                      child: Row(
                        children: [
                          const Text('Queue', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                          const Spacer(),
                          Text('${controller.queue.length} songs', style: const TextStyle(fontSize: 13, color: Colors.white38)),
                          IconButton(icon: const Icon(Icons.close_rounded, size: 20), color: Colors.white54, tooltip: 'Close', onPressed: () => Navigator.pop(context)),
                        ],
                      ),
                    ),
                    const Divider(color: Colors.white10, height: 1),
                    Expanded(child: _queueList(context, controller, scrollController)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) => SlideTransition(
        position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PlayerController>();
    final song = controller.currentSong;

    if (song == null) return const Scaffold(body: Center(child: Text('No song')));

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Now Playing', style: TextStyle(fontSize: 14, letterSpacing: 2, color: Colors.white54)),
        centerTitle: true,
        actions: [
          GestureDetector(
            onTap: () => _showSleepTimerSheet(context, controller),
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: controller.sleepMinutesRemaining != null ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.5)),
                ),
                child: Text('${controller.sleepMinutesRemaining}m', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.primary),
                ),
              ) : const Icon(Icons.bedtime_outlined, color: Colors.white38, size: 22),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.lyrics_outlined, color: Colors.white38, size: 22),
            onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (context) => LyricsScreen(song: song)),
            ),
          ),
        ],
      ),
      body: Stack(
        children:[
          Positioned(
            top: -60, left: -60,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeInOut,
              width: 250, height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primary.withOpacity(0.25),
              ),
            ),
          ),
          Positioned(
            bottom: 100, right: -40,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeInOut,
              width: 200, height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primary.withOpacity(0.15),
              ),
            ),
          ),
          isWideLayout(context)
              ? _buildWide(context, controller, song)
              : _buildTall(context, controller, song),
          Positioned(
            bottom: 0, left: 0, right: isWideLayout(context) ? 24 : 0,
            child: Align(
              alignment: isWideLayout(context) ? Alignment.bottomRight : Alignment.bottomCenter,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWideLayout(context) ? 320 : Platform.isWindows ? 640 : double.infinity),
                child: GestureDetector(
                  onTap: () => Platform.isWindows ? _showQueuePanel(context) : _showQueueSheet(context, controller),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXL)),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 20, offset: const Offset(0, -4)),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.queue_music_rounded, color: Colors.white38, size: 16),
                        const SizedBox(width: 8),
                        const Text('Next: ', style: TextStyle(fontSize: 13, color: Colors.white38)),
                        Expanded(
                          child: Text(
                            controller.queue.length > controller.currentIndex + 1
                                ? controller.queue[controller.currentIndex + 1].title
                                : 'End of queue',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white70),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.keyboard_arrow_up_rounded, color: Colors.white38, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Phones and narrow desktop windows: everything in one column.
  Widget _buildTall(BuildContext context, PlayerController controller, Song song) {
    if (!Platform.isWindows) return Center(child: _tallColumn(context, controller, song, 260));
    // A short window shrinks the artwork first, then scrolls.
    return LayoutBuilder(
      builder: (context, constraints) {
        final artSize = (constraints.maxHeight - 490).clamp(140.0, 260.0).toDouble();
        return Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: _tallColumn(context, controller, song, artSize),
            ),
          ),
        );
      },
    );
  }

  Widget _tallColumn(BuildContext context, PlayerController controller, Song song, double artSize) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 110),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 24),
          _artwork(song, artSize),
          const SizedBox(height: 36),
          _titles(context, song),
          const SizedBox(height: 36),
          _seekSection(context, controller),
          const SizedBox(height: 24),
          _volumeRow(context, controller),
          _transport(controller),
        ],
      ),
    );
  }

  // Wide desktop windows: artwork on the left, controls on the right.
  Widget _buildWide(BuildContext context, PlayerController controller, Song song) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final byHeight = constraints.maxHeight - 160;
        final byWidth = constraints.maxWidth * 0.38;
        final artSize = (byHeight < byWidth ? byHeight : byWidth).clamp(200.0, 440.0).toDouble();
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(48, 24, 48, 80),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _artwork(song, artSize),
                const SizedBox(width: 56),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _titles(context, song),
                        const SizedBox(height: 32),
                        _seekSection(context, controller),
                        const SizedBox(height: 16),
                        _transport(controller),
                        const SizedBox(height: 16),
                        _volumeRow(context, controller),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _artwork(Song song, double size) {
    return Hero(
      tag: 'artwork_${song.id}',
      child: Container(
        width: size, height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          boxShadow:[BoxShadow(color: AppTheme.primary.withOpacity(0.6), blurRadius: 24, spreadRadius: 2)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          child: CachedArtwork(songId: song.id, size: size, borderRadius: AppTheme.radiusMedium),
        ),
      ),
    );
  }

  Widget _titles(BuildContext context, Song song) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children:[
          Text(song.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: () {
              final controller = context.read<PlayerController>();
              final artistSongs = controller.allSongs
                  .where((s) => (s.artist ?? '') == song.artist)
                  .map((s) => controller.songModelToSong(s))
                  .toList();
              Navigator.push(context, desktopRoute(GroupDetailScreen(name: song.artist, type: 'artist', songs: artistSongs)));
            },
            child: Text(song.artist, style: const TextStyle(fontSize: 15, color: AppTheme.primary), textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }

  Widget _seekSection(BuildContext context, PlayerController controller) {
    if (Platform.isWindows) {
      return const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: SeekBar());
    }
    return Column(
      children:[
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            activeTrackColor: AppTheme.primary,
            inactiveTrackColor: Colors.white12,
            thumbColor: AppTheme.secondary,
          ),
          child: Slider(
            value: controller.position.inSeconds.toDouble().clamp(0.0, controller.duration.inSeconds.toDouble()),
            max: controller.duration.inSeconds.toDouble() < 1 ? 1.0 : controller.duration.inSeconds.toDouble(),
            onChanged: controller.duration.inSeconds > 0 ? (val) {
              controller.seekTo(Duration(seconds: val.toInt()));
            } : null,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children:[
              Text(controller.format(controller.position), style: const TextStyle(fontSize: 12, color: Colors.white38)),
              Text(controller.format(controller.duration), style: const TextStyle(fontSize: 12, color: Colors.white38)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _volumeRow(BuildContext context, PlayerController controller) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Icon(
            controller.volume == 0 ? Icons.volume_off_rounded
            : controller.volume < 0.5 ? Icons.volume_down_rounded
            : Icons.volume_up_rounded,
            color: Colors.white24,
            size: 20,
          ),
          Expanded(
            // Kept out of keyboard focus so the arrow keys always seek.
            child: ExcludeFocus(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                  activeTrackColor: Colors.white38,
                  inactiveTrackColor: Colors.white12,
                  thumbColor: Colors.white54,
                ),
                child: Slider(
                  value: controller.volume,
                  min: 0,
                  max: 1,
                  onChanged: (val) => controller.setVolume(val),
                ),
              ),
            ),
          ),
          const Icon(Icons.volume_up_rounded, color: Colors.white24, size: 20),
        ],
      ),
    );
  }

  Widget _transport(PlayerController controller) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children:[
        IconButton(
          onPressed: controller.toggleShuffle,
          icon: Icon(
            Icons.shuffle_rounded, size: 36, color: controller.shuffle ? AppTheme.primary : Colors.white24,
          ),
        ),
        IconButton(
          onPressed: () => controller.skipPrev(fromUser: true),
          icon: const Icon(Icons.skip_previous, size: 44, color: Colors.white54),
        ),
        const SizedBox(width: 16),
        GestureDetector(
          onTap: controller.togglePlay,
          child: Container(
            width: 72, height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors:[AppTheme.primary, AppTheme.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow:[BoxShadow(color: AppTheme.primary.withOpacity(0.5), blurRadius: 40, spreadRadius: 2)],
            ),
            child: Icon(
              controller.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 38, color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 16),
        IconButton(
          onPressed: () => controller.skipNext(fromUser: true),
          icon: const Icon(Icons.skip_next_rounded, size: 44, color: Colors.white54),
        ),
        IconButton(
          onPressed: controller.toggleRepeat,
          icon: Icon(
            controller.repeat == PlayerRepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded, size: 36, color: controller.repeat == PlayerRepeatMode.off ? Colors.white24 : AppTheme.primary,
          ),
        ),
      ],
    );
  }
}