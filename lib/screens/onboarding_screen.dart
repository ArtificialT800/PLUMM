import 'package:plumm/theme.dart';
import 'package:plumm/screens/song_list_screen.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/utils/snack_bar_utils.dart';
import 'package:plumm/utils/storage_paths.dart';
import 'package:plumm/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_selector/file_selector.dart';
import 'dart:io';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  final TextEditingController _nameController = TextEditingController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_complete', true);
    await prefs.setString('user_name', _nameController.text.trim());

    if (!mounted) return;

    final restore = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLarge)),
        title: const Text('Restore Backup', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: const Text('Do you have a PLUMM backup file you want to restore?', style: TextStyle(color: Colors.white60, fontSize: 14, height: 1.6)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Start fresh', style: TextStyle(color: Colors.white38)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );

    if (restore == true) {
      final sdk = await getSdkVersion();
      if (!mounted) return;
      bool success = false;

      if (sdk < 30) {
        success = await DatabaseHelper.restoreDatabase();
        if (!mounted) return;
        plummSnackBar(context,success ? 'Data restored!' : 'Restore failed', color: success ? AppTheme.primary : Colors.red);
      } else {
        plummSnackBar(context, 'Pick your backup file', color: AppTheme.primary);
        final file = await openFile();
        if (!mounted) return;
        if (file != null) {
          final nameLower = file.name.toLowerCase();
          final pathLower = file.path.toLowerCase();
          final validExtension = nameLower.endsWith('.db') || nameLower.endsWith('.bin') || pathLower.endsWith('.db') || pathLower.endsWith('.bin');
          
          if (!validExtension) {
            plummSnackBar(context, 'Invalid file. Starting fresh.', color: Colors.red);
          } else {
            success = await DatabaseHelper.restoreDatabaseFromXFile(file);
            if (!mounted) return;
            plummSnackBar(context, success ? 'Data restored!' : 'Restore failed', color: success ? AppTheme.primary : Colors.red);
          }
        }
      }
    }

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => SongListScreen(userName: _nameController.text.trim()),
      ),
    );
  }
  
  Future<void> _requestPermissionAndFinish() async {
    // Windows needs no storage permission.
    if (Platform.isWindows) {
      await _finish();
      return;
    }
    final sdk = await getSdkVersion();
    final permission = sdk >= 33 ? Permission.audio : Permission.storage;

    if (!await permission.isGranted) {
      final status = await permission.request();
      if (!mounted) return;
      if (!status.isGranted) {
        plummSnackBar(
          context,
          'Storage permission is required to find your music files.',
          color: Colors.red.shade800,
          textStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          action: SnackBarAction(label: 'Settings', textColor: Colors.white, onPressed: () => openAppSettings()),
        );
        return;
      }
    }
    await _finish();
  }

  void _nextPage() {
    _pageController.nextPage(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // background blobs
          Positioned(
            top: -80, right: -80,
            child: Container(
              width: 300, height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primary.withOpacity(0.15),
              ),
            ),
          ),
          Positioned(
            bottom: -60, left: -60,
            child: Container(
              width: 250, height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.secondary.withOpacity(0.1),
              ),
            ),
          ),

          Column(
            children: [
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: Platform.isWindows ? 520 : double.infinity),
                    child: PageView(
                      controller: _pageController,
                      onPageChanged: (i) => setState(() => _currentPage = i),
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _buildWelcomePage(),
                        _buildNamePage(),
                        _buildPermissionPage(),
                      ],
                    ),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(bottom: 48),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _currentPage == i ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _currentPage == i ? AppTheme.primary : Colors.white24,
                      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                    ),
                  )),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomePage() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 0, 36, 0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              colors: [AppTheme.primary, AppTheme.secondary],
            ).createShader(bounds),
            child: const Text(
              'PLUMM',
              style: TextStyle(
                fontSize: 72,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 2,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Your music.\nYour way.',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Local. Private. No ads. No limits.',
            style: TextStyle(fontSize: 16, color: Colors.white.withOpacity(0.5)),
          ),
          const SizedBox(height: 64),
          AppButton(label: 'Get started', onTap: _nextPage),
        ],
      ),
    );
  }

  Widget _buildNamePage() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 0, 36, 0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'What should\nwe call you?',
            style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Colors.white, height: 1.2),
          ),
          const SizedBox(height: 8),
          Text(
            'Just a first name is fine.',
            style: TextStyle(fontSize: 16, color: Colors.white.withOpacity(0.5)),
          ),
          const SizedBox(height: 36),
          TextField(
            controller: _nameController,
            autofocus: false,
            textCapitalization: TextCapitalization.words,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Your name...',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
              filled: true,
              fillColor: Colors.white.withOpacity(0.07),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                borderSide: BorderSide(color: AppTheme.primary.withOpacity(0.6)),
              ),
            ),
            onSubmitted: (_) => _nextPage(),
          ),
          const SizedBox(height: 24),
          AppButton(label: 'Continue', onTap: _nextPage),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _nextPage,
            child: Center(
              child: Text(
                'Skip',
                style: TextStyle(fontSize: 14, color: Colors.white.withOpacity(0.3)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionPage() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 0, 36, 0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64, height: 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
              gradient: const LinearGradient(
                colors: [AppTheme.primary, AppTheme.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(Icons.folder_open_rounded, color: Colors.white, size: 32),
          ),
          const SizedBox(height: 28),
          const Text(
            'Find your\nmusic',
            style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Colors.white, height: 1.2),
          ),
          const SizedBox(height: 12),
          Text(
            'PLUMM needs access to your storage to find and play your local music files. Your data never leaves your device.',
            style: TextStyle(fontSize: 15, color: Colors.white.withOpacity(0.5), height: 1.5),
          ),
          const SizedBox(height: 48),
          AppButton(label: 'Grant access', onTap: _requestPermissionAndFinish),
        ],
      ),
    );
  }
}