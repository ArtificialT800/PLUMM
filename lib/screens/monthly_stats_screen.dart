import 'package:plumm/theme.dart';
import 'package:plumm/database/database_helper.dart';
import 'package:plumm/utils/date_utils.dart';
import 'package:plumm/widgets/cached_artwork.dart';
import 'package:flutter/material.dart';

class MonthlyStatsScreen extends StatefulWidget {
  const MonthlyStatsScreen({super.key});

  @override
  State<MonthlyStatsScreen> createState() => _MonthlyStatsScreenState();
}

class _MonthlyStatsScreenState extends State<MonthlyStatsScreen> {
  Map<String, dynamic>? _stats;
  bool _loading = true;
  late int _selectedMonth;
  late int _selectedYear;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = now.month;
    _selectedYear = now.year;
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _loading = true);
    final stats = await DatabaseHelper.getMonthlyStats(_selectedYear, _selectedMonth);
    setState(() {
      _stats = stats;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down, size: 32),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Monthly Stats', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
      ),
      body: Column(
        children: [
          // month selector
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () {
                    setState(() {
                      if (_selectedMonth == 1) {
                        _selectedMonth = 12;
                        _selectedYear--;
                      } else {
                        _selectedMonth--;
                      }
                    });
                    _loadStats();
                  },
                  icon: const Icon(Icons.chevron_left_rounded, color: Colors.white54),
                ),
                Text(
                  '${monthName(_selectedMonth)} $_selectedYear',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                IconButton(
                  onPressed: () {
                    final now = DateTime.now();
                    if (_selectedYear == now.year && _selectedMonth == now.month) return;
                    setState(() {
                      if (_selectedMonth == 12) {
                        _selectedMonth = 1;
                        _selectedYear++;
                      } else {
                        _selectedMonth++;
                      }
                    });
                    _loadStats();
                  },
                  icon: Icon(Icons.chevron_right_rounded,
                    color: (_selectedYear == DateTime.now().year && _selectedMonth == DateTime.now().month)
                        ? Colors.white12 : Colors.white54,
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white10, height: 1),

          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else
            Expanded(
              child: _stats!['total_plays'] == 0
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.music_off_rounded, size: 64, color: Colors.white12),
                          const SizedBox(height: 16),
                          const Text('No listening data', style: TextStyle(color: Colors.white38, fontSize: 16)),
                          const SizedBox(height: 6),
                          const Text('Play some songs this month!', style: TextStyle(color: Colors.white24, fontSize: 13)),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        // total plays card
                        Container(
                          padding: const EdgeInsets.all(20),
                          margin: const EdgeInsets.only(bottom: 24),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                            gradient: LinearGradient(
                              colors: [AppTheme.primary.withOpacity(0.3), AppTheme.secondary.withOpacity(0.2)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
                          ),
                          child: Row(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Songs played', style: TextStyle(fontSize: 13, color: Colors.white54)),
                                  Text('${_stats!['total_plays']}', style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Colors.white)),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // top songs
                        if ((_stats!['top_songs'] as List).isNotEmpty) ...[
                          const Text('Top Songs', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                          const SizedBox(height: 12),
                          ...(_stats!['top_songs'] as List<Map<String, dynamic>>).asMap().entries.map((e) =>
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                              ),
                              child: Row(
                                children: [
                                  Text('${e.key + 1}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white.withOpacity(0.2),)),
                                  const SizedBox(width: 12),
                                  CachedArtwork(songId: e.value['Song_id'] as int, size: 44, borderRadius: AppTheme.radiusSmall),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(e.value['Title'] as String, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                                        Text(e.value['Artist'] as String, style: const TextStyle(fontSize: 12, color: Colors.white38), maxLines: 1, overflow: TextOverflow.ellipsis),
                                      ],
                                    ),
                                  ),
                                  Text('${e.value['play_count']} plays', style: TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],

                        // top artists
                        if ((_stats!['top_artists'] as List).isNotEmpty) ...[
                          const Text('Top Artists', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                          const SizedBox(height: 12),
                          ...(_stats!['top_artists'] as List<Map<String, dynamic>>).asMap().entries.map((e) =>
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                              ),
                              child: Row(
                                children: [
                                  Text('${e.key + 1}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white.withOpacity(0.2),)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(e.value['Artist'] as String, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ),
                                  Text('${e.value['play_count']} plays', style: TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}