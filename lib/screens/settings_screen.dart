import 'package:plumm/theme.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/utils/snack_bar_utils.dart';
import 'package:plumm/utils/slide_up_route.dart';
import 'package:plumm/utils/storage_paths.dart';
import 'package:plumm/screens/wrapped_screen.dart';
import 'package:plumm/screens/monthly_stats_screen.dart';
import 'package:plumm/screens/credits_screen.dart';
import 'package:plumm/screens/folders_screen.dart';
import 'package:plumm/screens/transfer_screen.dart';
import 'package:plumm/screens/hidden_songs_screen.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final int _year = DateTime.now().year;
  // Reads the version the app was built with, which comes from pubspec.yaml.
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: PageAppBar(AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
      )),
      body: PageGutter(builder: (context, gutter) => ListView(
        padding: EdgeInsets.symmetric(horizontal: 16 + gutter, vertical: 16),
        children: [
          _sectionHeader('Stats'),
          if (DateTime.now().month >= 11)
            _settingsTile(
              icon: Icons.auto_awesome_rounded,
              title: '$_year Wrapped',
              subtitle: 'Your year in music',
              onTap: () => Navigator.push(context, SlideUpRoute(page: const WrappedScreen())),
            ),

          _settingsTile(
            icon: Icons.bar_chart_rounded,
            title: 'Monthly Stats',
            subtitle: 'Top songs and artists by month',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const MonthlyStatsScreen())),
          ),

          const SizedBox(height: 24),
          _sectionHeader('App'),
          _settingsTile(
            icon: Icons.folder_open_rounded,
            title: 'Music Folders',
            subtitle: 'Choose what folders to scan',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FoldersScreen())),
          ),
          
          _settingsTile(
            icon: Icons.wifi_rounded,
            title: 'WiFi Transfer',
            subtitle: 'Send songs from your PC over WiFi',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TransferScreen())),
          ),
          
          _settingsTile(
            icon: Icons.visibility_off_rounded,
            title: 'Hidden Songs',
            subtitle: 'Manage Hidden Songs from your Library',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HiddenSongsScreen())),
          ),
          
          _settingsTile(
            icon: Icons.backup_rounded,
            title: 'Backup Data',
            subtitle: 'Export playlists and history to a backup file',
            onTap: () async {
              final success = await DatabaseHelper.backupDatabase();
              if (!mounted) return;
              plummSnackBar(context, success ? 'Backup saved' : 'Backup failed', color: success ? AppTheme.primary : Colors.red);
            },
          ),
          
          _settingsTile(
            icon: Icons.restore_rounded,
            title: 'Restore Data',
            subtitle: 'Restore playlists and history from a backup',
            onTap: () async {
              final sdk = await getSdkVersion();
              if (!mounted) return;
              bool success = false;
              
              if (sdk < 30) {
                final hasBackup = await DatabaseHelper.hasBackup();
                if (!mounted) return;
                if (!hasBackup) {
                  plummSnackBar(context, 'No backup found', color: Colors.red);
                  return;
                }
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    backgroundColor: AppTheme.surface,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLarge)),
                    title: const Text('Restore Data', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    content: const Text('This will replace your current playlists and history with the backup. This cannot be undone.', style: TextStyle(color: Colors.white60, fontSize: 14, height: 1.6)),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel', style: TextStyle(color: Colors.white38)),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Restore', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                );
                if (confirm != true) return;
                if (!mounted) return;
                success = await DatabaseHelper.restoreDatabase();
              } else {
                plummSnackBar(context, 'Pick your backup file', color: AppTheme.primary);
                
                final file = await openFile();
                if (!mounted) return;
                if (file == null) return;
                final nameLower = file.name.toLowerCase();
                final pathLower = file.path.toLowerCase();
                final validExtension = nameLower.endsWith('.db') || nameLower.endsWith('.bin') || pathLower.endsWith('.db') || pathLower.endsWith('.bin');
                
                if (!validExtension) {
                  plummSnackBar(context, 'Invalid file', color: Colors.red);
                  return;
                }
                success = await DatabaseHelper.restoreDatabaseFromXFile(file);
              }
          
              if (!mounted) return;
              plummSnackBar(context, success ? 'Data restored!' : 'Restore failed', color: success ? AppTheme.primary : Colors.red);
            },
          ),
          
          _settingsTile(
            icon: Icons.save_rounded,
            title: 'Before Uninstalling',
            subtitle: 'Tap to learn how to keep your data',
            onTap: () => showDialog(
              context: context,
              builder: (_) => AlertDialog(
                backgroundColor: AppTheme.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusLarge)),
                title: const Text('Keep Your PLUMM Data', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                content: const Text('Before uninstalling, go to Settings and tap Backup Data.\n\nWhen you reinstall and reach the storage permission screen, tap Restore and pick your backup file from Downloads/PLUMM/.', style: TextStyle(color: Colors.white, fontSize: 14, height: 1.6)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Got it', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),
          _sectionHeader('About'),
          _settingsTile(
            icon: Icons.blur_on_rounded,
            title: 'Credits',
            subtitle: 'The people behind PLUMM',
            onTap: () => Navigator.push(context, SlideUpRoute(page: const CreditsScreen())),
          ),

          FutureBuilder<PackageInfo>(
            future: _packageInfo,
            builder: (context, snapshot) => _settingsTile(
              icon: Icons.info_outline_rounded,
              title: 'App Version',
              subtitle: snapshot.hasData ? 'Version ${snapshot.data!.version}' : 'Version',
              onTap: () {},
            ),
          ),
          _settingsTile(
            icon: Icons.open_in_new_rounded,
            title: 'Privacy Policy',
            subtitle: 'PLUMM - Privacy Policy',
            onTap: () => launchUrl(
              Uri.parse('https://gist.githubusercontent.com/ArtificialT800/c1ab944ff89a22a3cd7785a2b0c990d9/raw/feb5f0e4c0dfda2a09e4eff9ea649bba21b4bff9/PlummPolicy.md'),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ],
      )),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.primary, letterSpacing: 1)),
    );
  }

  Widget _settingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? color,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        ),
        child: Row(
          children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                color: (color ?? AppTheme.primary).withOpacity(0.15),
              ),
              child: Icon(icon, color: color ?? AppTheme.primary, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color ?? Colors.white)),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.white38)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white24, size: 20),
          ],
        ),
      ),
    );
  }
}