import 'package:plumm/controllers/player_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

const _seekStep = Duration(seconds: 5);
const _volumeStep = 0.05;

// The main screen listens to this to switch tabs. Null between requests.
final ValueNotifier<int?> tabRequest = ValueNotifier<int?>(null);
final FocusNode searchFocusNode = FocusNode();
double _volumeBeforeMute = 1.0;

void installKeyboardShortcuts(GlobalKey<NavigatorState> navigatorKey) {
  // An early handler runs before the focused widget, so Space always means
  // play or pause instead of pressing whichever button was clicked last.
  FocusManager.instance.addEarlyKeyEventHandler((event) => _handleKey(event, navigatorKey));
}

bool _isTyping() {
  final context = FocusManager.instance.primaryFocus?.context;
  return context?.findAncestorStateOfType<EditableTextState>() != null;
}

KeyEventResult _handleKey(KeyEvent event, GlobalKey<NavigatorState> navigatorKey) {
  if (event is KeyUpEvent) return KeyEventResult.ignored;
  final key = event.logicalKey;

  if (_isTyping()) {
    if (key != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
    FocusManager.instance.primaryFocus?.unfocus();
    return KeyEventResult.handled;
  }

  final keyboard = HardwareKeyboard.instance;
  if (keyboard.isAltPressed || keyboard.isMetaPressed || keyboard.isShiftPressed) return KeyEventResult.ignored;
  final context = navigatorKey.currentContext;
  if (context == null) return KeyEventResult.ignored;
  final player = context.read<PlayerController>();
  // Held keys repeat only for seeking and volume.
  final first = event is KeyDownEvent;

  if (keyboard.isControlPressed) {
    if (key == LogicalKeyboardKey.arrowRight) {
      if (first) player.skipNext(fromUser: true);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      if (first) player.skipPrev(fromUser: true);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      player.setVolume((player.volume + _volumeStep).clamp(0.0, 1.0));
    } else if (key == LogicalKeyboardKey.arrowDown) {
      player.setVolume((player.volume - _volumeStep).clamp(0.0, 1.0));
    } else if (key == LogicalKeyboardKey.keyS) {
      if (first) player.toggleShuffle();
    } else if (key == LogicalKeyboardKey.keyR) {
      if (first) player.toggleRepeat();
    } else if (key == LogicalKeyboardKey.keyF) {
      if (first) _openSearch(context);
    } else {
      final tab = [
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
        LogicalKeyboardKey.digit4,
        LogicalKeyboardKey.digit5,
      ].indexOf(key);
      if (tab < 0) return KeyEventResult.ignored;
      if (first) _openTab(context, tab);
    }
    return KeyEventResult.handled;
  }

  if (key == LogicalKeyboardKey.space) {
    if (first && player.currentSong != null) player.togglePlay();
  } else if (key == LogicalKeyboardKey.arrowRight) {
    _seekBy(player, _seekStep);
  } else if (key == LogicalKeyboardKey.arrowLeft) {
    _seekBy(player, -_seekStep);
  } else if (key == LogicalKeyboardKey.keyM) {
    if (first) _toggleMute(player);
  } else if (key == LogicalKeyboardKey.escape) {
    if (first) navigatorKey.currentState?.maybePop();
  } else {
    return KeyEventResult.ignored;
  }
  return KeyEventResult.handled;
}

void _seekBy(PlayerController player, Duration step) {
  if (player.currentSong == null || player.duration == Duration.zero) return;
  var target = player.position + step;
  if (target < Duration.zero) target = Duration.zero;
  if (target > player.duration) target = player.duration;
  player.seekTo(target);
}

void _toggleMute(PlayerController player) {
  if (player.volume > 0) {
    _volumeBeforeMute = player.volume;
    player.setVolume(0);
  } else {
    player.setVolume(_volumeBeforeMute);
  }
}

// Closes any open page or sheet first, so the tab is visible.
void _openTab(BuildContext context, int tab) {
  Navigator.of(context).popUntil((route) => route.isFirst);
  tabRequest.value = null;
  tabRequest.value = tab;
}

void _openSearch(BuildContext context) {
  _openTab(context, 2);
  WidgetsBinding.instance.addPostFrameCallback((_) => searchFocusNode.requestFocus());
  // The callback waits for a frame, and nothing redraws if the tab was already open.
  WidgetsBinding.instance.ensureVisualUpdate();
}