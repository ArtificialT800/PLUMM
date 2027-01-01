import 'package:plumm/theme.dart';
import 'package:plumm/utils/desktop.dart';
import 'package:plumm/utils/snack_bar_utils.dart';
import 'package:plumm/controllers/player_controller.dart';
import 'package:plumm/utils/storage_paths.dart';
import 'package:plumm/services/windows_library.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_selector/file_selector.dart';
import 'dart:io';

class FoldersScreen extends StatefulWidget {
  const FoldersScreen({super.key});

  @override
  State<FoldersScreen> createState() => _FoldersScreenState();
}

class _FoldersScreenState extends State<FoldersScreen> {
  List<String> _defaultFolders = [];
  bool _manualMode = false;
  List<String> _selectedFolders = [];
  List<String> _availableFolders = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _initialiseData();
  }

  Future<void> _initialiseData() async {
    await _initialiseDefaultFolder();
    await _loadPrefs();
  }

  Future<void> _initialiseDefaultFolder() async {
    if (Platform.isWindows) {
      _defaultFolders = await windowsDefaultFolders();
      return;
    }
    final baseMusicDir = await getMusicDir();
    final plummPath = '$baseMusicDir/PLUMM';
    final directory = Directory(plummPath);

    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    
    _defaultFolders = [plummPath];
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final manual = prefs.getBool('folders_manual_mode') ?? false;
    final selected = prefs.getStringList('selected_folders') ?? [..._defaultFolders];
    final controller = context.read<PlayerController>();
    final currentFolders = controller.allSongs
        .map((s) {
          final path = s.data ?? '';
          final parts = path.split('/');
          parts.removeLast();
          return parts.join('/');
        })
        .toSet()
        .toList();

    final allFolders = <String>{
      ..._defaultFolders,
      ...currentFolders,
      ...prefs.getStringList('all_known_folders') ?? [],
    }.toList()..sort();

    await prefs.setStringList('all_known_folders', allFolders);
    
    if (!mounted) return;

    setState(() {
      _manualMode = manual;
      _selectedFolders = selected;
      _availableFolders = allFolders;
      _loading = false;
    });
  }
  
  Future<void> _saveAndRescan() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('folders_manual_mode', _manualMode);
    await prefs.setStringList('selected_folders', _selectedFolders);

    if (!mounted) return;
    final controller = context.read<PlayerController>();
    await controller.reloadSongs();

    if (!mounted) return;
    plummSnackBar(
      context,
      'Library Updated!!',
      color: AppTheme.surface,
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
    );
  }
  
  Future<void> _removeFolder(String folder) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = _availableFolders.where((f) => f != folder).toList();
    await prefs.setStringList('all_known_folders', updated);
    setState(() {
      _availableFolders = updated;
      _selectedFolders.remove(folder);
    });
  }
  
  void _showAddFolderSheet() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppTheme.surface,
      shape: AppTheme.bottomSheetShape,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 4),
            width: 36, height: 4,
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Add Folder', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
          ),
          const Divider(color: Colors.white10, height: 1),
          ListTile(
            leading: Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.15),
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              ),
              child: const Icon(Icons.folder_open_rounded, color: AppTheme.primary, size: 18),
            ),
            title: const Text('Browse device', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            subtitle: const Text('Pick a folder from your storage', style: TextStyle(color: Colors.white38, fontSize: 12)),
            onTap: () async {
              Navigator.pop(context);
              await _pickFolderFromDevice();
            },
          ),
          ListTile(
            leading: Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.15),
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              ),
              child: const Icon(Icons.list_rounded, color: AppTheme.primary, size: 18),
            ),
            title: const Text('Choose from known folders', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            subtitle: const Text('Folders found on your device', style: TextStyle(color: Colors.white38, fontSize: 12)),
            onTap: () {
              Navigator.pop(context);
              _showKnownFoldersSheet();
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
  
  Future<void> _pickFolderFromDevice() async {
    try {
      final String? picked = await getDirectoryPath();
      if (picked == null) return;
      // The Windows picker returns backslashes, the rest of the app uses forward slashes.
      final path = picked.replaceAll('\\', '/');
      final prefs = await SharedPreferences.getInstance();
      final allFolders = {..._availableFolders, path}.toList()..sort();
      await prefs.setStringList('all_known_folders', allFolders);
      setState(() {
        _availableFolders = allFolders;
        if (!_selectedFolders.contains(path)) {
          _selectedFolders.add(path);
        }
      });
    } catch (e) {
      debugPrint('Folder picker error: $e');
    }
  }
  
  void _showKnownFoldersSheet() {
    final unselected = _availableFolders
        .where((f) => !_selectedFolders.contains(f))
        .toList();

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppTheme.surface,
      shape: AppTheme.bottomSheetShape,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 4),
            width: 36, height: 4,
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Known Folders', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
          ),
          const Divider(color: Colors.white10, height: 1),
          if (unselected.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('All known folders are already added.', style: TextStyle(color: Colors.white38)),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.4,
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: unselected.length,
                itemBuilder: (context, index) {
                  final folder = unselected[index];
                  return ListTile(
                    leading: const Icon(Icons.folder_rounded, color: Colors.white38, size: 20),
                    title: Text(folder.split('/').last, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(folder, style: const TextStyle(color: Colors.white24, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () {
                      setState(() {
                        if (!_selectedFolders.contains(folder)) {
                          _selectedFolders.add(folder);
                        }
                      });
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
  
  String _folderDisplayName(String path) => path.split('/').last;
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: PageAppBar(AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Music Folders', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
      )),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : PageGutter(builder: (context, gutter) => ListView(
              padding: EdgeInsets.symmetric(horizontal: 16 + gutter, vertical: 16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Scan mode', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
                      const SizedBox(height: 4),
                      Text(
                        _manualMode
                            ? 'Only scanning selected folders'
                            : Platform.isWindows
                                ? 'Auto-scanning Music/PLUMM and Downloads/Plum'
                                : 'Auto-scanning PLUMM folder on device',
                        style: const TextStyle(fontSize: 12, color: Colors.white38),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _modeChip('Auto', !_manualMode, () => setState(() => _manualMode = false)),
                          const SizedBox(width: 8),
                          _modeChip('Manual', _manualMode, () => setState(() => _manualMode = true)),
                        ],
                      ),
                    ],
                  ),
                ),

                if (_manualMode) ...[
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'SELECT FOLDERS',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.primary, letterSpacing: 1.2),
                    ),
                  ),
                  if (_availableFolders.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                      ),
                      child: const Text(
                        'No folders found. Make sure the app has scanned your library first.',
                        style: TextStyle(color: Colors.white38, fontSize: 13),
                      ),
                    )
                  else
                    ..._availableFolders.map((folder) {
                      final isSelected = _selectedFolders.contains(folder);
                      final isDefault = _defaultFolders.contains(folder);
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isSelected) {
                              _selectedFolders.remove(folder);
                            } else {
                              _selectedFolders.add(folder);
                            }
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppTheme.primary.withOpacity(0.15)
                                : Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                            border: isSelected
                                ? Border.all(color: AppTheme.primary.withOpacity(0.4))
                                : null,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36, height: 36,
                                decoration: BoxDecoration(
                                  color: (isSelected ? AppTheme.primary : Colors.white).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                                ),
                                child: Icon(
                                  Icons.folder_rounded,
                                  color: isSelected ? AppTheme.primary : Colors.white38,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _folderDisplayName(folder),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: isSelected ? AppTheme.primary : Colors.white,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      folder,
                                      style: const TextStyle(fontSize: 11, color: Colors.white24),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                const Icon(Icons.check_circle_rounded, color: AppTheme.primary, size: 20),
                              // default folder cannot be removed - it is the app's own directory
                              if (!isDefault) ...[
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () => _removeFolder(folder),
                                  behavior: HitTestBehavior.opaque,
                                  child: const Padding(
                                    padding: EdgeInsets.all(4),
                                    child: Icon(Icons.remove_circle_outline_rounded, color: Colors.white24, size: 18),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                ],

                const SizedBox(height: 32),
                GestureDetector(
                  onTap: _showAddFolderSheet,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                      border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_rounded, color: AppTheme.primary, size: 18),
                        SizedBox(width: 8),
                        Text('Add Folder', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.primary)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: _saveAndRescan,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.primary, AppTheme.secondary],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                    ),
                    child: const Center(
                      child: Text('Apply & Rescan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
                ),
              ],
            )),
    );
  }
  
  Widget _modeChip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(AppTheme.radiusFull),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: selected ? Colors.white : Colors.white38),
        ),
      ),
    );
  }
}