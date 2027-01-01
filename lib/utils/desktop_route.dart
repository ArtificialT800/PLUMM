import 'package:plumm/theme.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/utils/keyboard_shortcuts.dart';
import 'package:plumm/widgets/sidebar.dart';
import 'package:plumm/widgets/mini_player.dart';
import 'package:flutter/material.dart';
import 'dart:io';

// The route for artist and playlist pages. On Windows the sidebar and the mini
// player stay around the page. Android gets the usual page route.
Route<T> desktopRoute<T>(Widget page, {int? openPlaylistId}) {
  if (!Platform.isWindows) return MaterialPageRoute<T>(builder: (context) => page);
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => DesktopShell(openPlaylistId: openPlaylistId, child: page),
    transitionsBuilder: (context, animation, secondaryAnimation, child) => FadeTransition(opacity: animation, child: child),
    transitionDuration: const Duration(milliseconds: 150),
    reverseTransitionDuration: const Duration(milliseconds: 150),
  );
}

class DesktopShell extends StatefulWidget {
  final Widget child;
  final int? openPlaylistId;

  const DesktopShell({super.key, required this.child, this.openPlaylistId});

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  // Keeps the page alive when resizing moves it in or out of the sidebar row.
  final GlobalKey _pageKey = GlobalKey();

  void _selectTab(int tab) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    tabRequest.value = null;
    tabRequest.value = tab;
  }

  @override
  Widget build(BuildContext context) {
    final page = KeyedSubtree(key: _pageKey, child: widget.child);
    if (!isWideLayout(context)) return page;
    // Material, because the mini player's slider and text need one above them.
    return Material(
      color: AppTheme.background,
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSidebar(currentTab: null, openPlaylistId: widget.openPlaylistId, onSelectTab: _selectTab),
                // Pages bring their own mini player, which hides itself in here.
                Expanded(child: InDesktopShell(child: page)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const MiniPlayer(),
        ],
      ),
    );
  }
}

class InDesktopShell extends InheritedWidget {
  const InDesktopShell({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<InDesktopShell>() != null;

  @override
  bool updateShouldNotify(InDesktopShell oldWidget) => false;
}