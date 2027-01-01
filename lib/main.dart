import 'package:plumm/theme.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/utils/keyboard_shortcuts.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/screens/onboarding_screen.dart';
import 'package:plumm/screens/song_list_screen.dart';
import 'package:plumm/services/audio_handler.dart';
import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows) await _initWindows();
  // Flutter keeps up to 100 MB of decoded pictures by default.
  if (Platform.isWindows) PaintingBinding.instance.imageCache.maximumSizeBytes = 64 << 20;

  PlummAudioHandler? audioHandler;
  try {
    audioHandler = await AudioService.init<PlummAudioHandler>(
      builder: () => PlummAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.example.plumm.channel.audio',
        androidNotificationChannelName: 'PLUMM Playback',
        androidNotificationOngoing: true,
        androidShowNotificationBadge: true,
        androidNotificationIcon: 'drawable/ic_notification',
        notificationColor: AppTheme.primary,
      ),
    );
  } catch (e) {
    debugPrint('Audio Service init failed: $e');
  }

  if (audioHandler == null) {
    runApp(const _AudioInitErrorApp());
    return;
  }
  final PlummAudioHandler handler = audioHandler;
  if (Platform.isWindows) installKeyboardShortcuts(navigatorKey);

  final prefs = await SharedPreferences.getInstance();
  final bool onboardingDone = prefs.getBool('onboarding_complete') ?? false;
  final String userName = prefs.getString('user_name') ?? '';

  runApp(MyApp(
    audioHandler: handler,
    onboardingDone: onboardingDone,
    userName: userName,
  ));
}

Future<void> _initWindows() async {
  JustAudioMediaKit.title = 'PLUMM';
  JustAudioMediaKit.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final support = await getApplicationSupportDirectory();
  await databaseFactory.setDatabasesPath(support.path);
}

class _AudioInitErrorApp extends StatelessWidget {
  const _AudioInitErrorApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: AppTheme.background,
      ),
      home: const Scaffold(
        body: Center(
          child: Text('Failed to initialise audio service.\nPlease restart the app.', textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatelessWidget {
  final PlummAudioHandler audioHandler;
  final bool onboardingDone;
  final String userName;

  const MyApp({
    super.key,
    required this.audioHandler,
    required this.onboardingDone,
    required this.userName,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => PlayerController(audioHandler),
      child: MaterialApp(
        title: 'PLUMM',
        debugShowCheckedModeBanner: false,
        navigatorKey: navigatorKey,
        scrollBehavior: Platform.isWindows ? const DesktopScrollBehavior() : null,
        theme: ThemeData.dark().copyWith(
          scaffoldBackgroundColor: AppTheme.background,
          colorScheme: const ColorScheme.dark(primary: AppTheme.primary),
          actionIconTheme: ActionIconThemeData(backButtonIconBuilder: (context) => const Icon(Icons.arrow_back_rounded)),
          // Stops app bars turning a lighter purple once a list scrolls under them.
          appBarTheme: Platform.isWindows ? const AppBarTheme(scrolledUnderElevation: 0) : null,
        ),
        home: onboardingDone ? SongListScreen(userName: userName) : const OnboardingScreen(),
      ),
    );
  }
}