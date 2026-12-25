import 'dart:async';
import 'package:flutter/material.dart';
import '../models/routine_item.dart';
import '../models/study_log.dart';
import '../services/alarm_service.dart';
import '../services/storage_service.dart';
import '../widgets/routine_hero_card.dart';
import '../widgets/study_stat_card.dart';
import 'routine_screen.dart';
import 'study_log_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  int _dataVersion = 0;

  @override
  void initState() {
    super.initState();
    AlarmService.onDataChanged = _bumpVersion;
  }

  @override
  void dispose() {
    if (AlarmService.onDataChanged == _bumpVersion) {
      AlarmService.onDataChanged = null;
    }
    super.dispose();
  }

  void _bumpVersion() {
    if (mounted) {
      setState(() => _dataVersion++);
    }
  }

  void _selectTab(int index) {
    setState(() {
      _currentIndex = index;
      _dataVersion++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      DashboardTab(
        refreshVersion: _dataVersion,
        onSelectTab: _selectTab,
      ),
      RoutineScreen(
        refreshVersion: _dataVersion,
        onRoutinesChanged: _bumpVersion,
      ),
      StudyLogScreen(
        onLogsChanged: _bumpVersion,
      ),
      SettingsScreen(
        onSettingsChanged: _bumpVersion,
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF1E293B),
          border: Border(top: BorderSide(color: Color(0xFF334155), width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          backgroundColor: Colors.transparent,
          indicatorColor: const Color(0xFF6366F1).withOpacity(0.25),
          onDestinationSelected: _selectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon:
                  Icon(Icons.dashboard_rounded, color: Color(0xFF6366F1)),
              label: 'হোম',
            ),
            NavigationDestination(
              icon: Icon(Icons.alarm_outlined),
              selectedIcon: Icon(Icons.alarm_rounded, color: Color(0xFF6366F1)),
              label: 'রুটিন',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon:
                  Icon(Icons.menu_book_rounded, color: Color(0xFF6366F1)),
              label: 'স্টাডি লগ',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon:
                  Icon(Icons.settings_rounded, color: Color(0xFF6366F1)),
              label: 'সেটিংস',
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardTab extends StatefulWidget {
  final int refreshVersion;
  final ValueChanged<int> onSelectTab;

  const DashboardTab({
    super.key,
    required this.refreshVersion,
    required this.onSelectTab,
  });

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  List<RoutineItem> _routines = [];
  List<StudyLog> _logs = [];
  int _streak = 0;
  String _goalLabel = 'Daily Study & Routine';
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _refreshData();
    _countdownTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant DashboardTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshVersion != widget.refreshVersion) {
      _refreshData();
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _refreshData() {
    setState(() {
      _routines = StorageService.getRoutines();
      _logs = StorageService.getStudyLogs();
      _streak = StorageService.getStreakCount();
      _goalLabel = StorageService.getGoalLabel();
    });
  }

  RoutineItem? get _nextRoutine {
    final enabled = _routines.where((r) => r.isEnabled).toList();
    if (enabled.isEmpty) return null;
    enabled.sort(
      (a, b) => AlarmService.getNextTriggerTime(a)
          .compareTo(AlarmService.getNextTriggerTime(b)),
    );
    return enabled.first;
  }

  Future<void> _editGoal() async {
    final controller = TextEditingController(text: _goalLabel);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('আপনার লক্ষ্য / পরীক্ষা'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'যেমন: SSC, WBCS, Banking, NEET, JEE, Board Exam...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      await StorageService.setGoalLabel(result);
      _refreshData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayLogs = _logs.where(
      (e) =>
          e.date.year == now.year &&
          e.date.month == now.month &&
          e.date.day == now.day,
    );
    final totalMinutesToday =
        todayLogs.fold<int>(0, (sum, e) => sum + e.durationMinutes);
    final totalQuestionsToday =
        todayLogs.fold<int>(0, (sum, e) => sum + e.questionsSolved);
    final activeRoutinesCount = _routines.where((r) => r.isEnabled).length;
    final next = _nextRoutine;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Image.asset(
                'assets/icons/app_icon.png',
                width: 26,
                height: 26,
              ),
            ),
            const SizedBox(width: 9),
            const Text('Routine'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refreshData,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refreshData(),
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          children: [
            RoutineHeroCard(
              goalLabel: _goalLabel,
              streakDays: _streak,
              onEditGoal: _editGoal,
            ),
            const SizedBox(height: 18),

            // Next Upcoming Alarm Card or Quick Set CTA
            if (next != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFF6366F1).withOpacity(0.45),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withOpacity(0.18),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.alarm_rounded,
                        color: Color(0xFFFBBF24),
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'পরবর্তী অ্যালার্ম • ${AlarmService.formatCountdown(AlarmService.getNextTriggerTime(next).difference(now))} পরে',
                            style: const TextStyle(
                              color: Color(0xFF06B6D4),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            next.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${next.formattedTime} • ${next.category}',
                            style: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.play_circle_fill_rounded,
                        color: Color(0xFFEF4444),
                        size: 32,
                      ),
                      tooltip: 'Test Alarm (3s)',
                      onPressed: () async {
                        await AlarmService.scheduleTestAlarm(
                          3,
                          title: next.title,
                          category: next.category,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                '⏰ ৩ সেকেন্ডে অ্যালার্ম বাজবে! অ্যাপ কেটে দিলেও বাজবে।',
                              ),
                              backgroundColor: Color(0xFF6366F1),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFF6366F1).withOpacity(0.45),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6366F1).withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.alarm_add_rounded,
                        color: Color(0xFF818CF8),
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'কোনো অ্যালার্ম চালু নেই',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'রুটিন ট্যাব থেকে নিজের সময়মতো অ্যালার্ম অন করুন।',
                            style: TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () => widget.onSelectTab(1),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                      ),
                      child: const Text('Set Now',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 18),

            // Statistics Grid
            Row(
              children: [
                Expanded(
                  child: StudyStatCard(
                    title: 'অ্যাক্টিভ অ্যালার্ম',
                    value: '$activeRoutinesCount',
                    subtitle: 'Routines',
                    icon: Icons.alarm_rounded,
                    accentColor: const Color(0xFFF59E0B),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StudyStatCard(
                    title: 'আজকের পড়া',
                    value:
                        '${totalMinutesToday ~/ 60}h ${totalMinutesToday % 60}m',
                    subtitle: 'Today',
                    icon: Icons.timer_rounded,
                    accentColor: const Color(0xFF06B6D4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: StudyStatCard(
                    title: 'আজকের প্রশ্ন',
                    value: '$totalQuestionsToday',
                    subtitle: 'Practice',
                    icon: Icons.assignment_turned_in_rounded,
                    accentColor: const Color(0xFF10B981),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StudyStatCard(
                    title: 'সেভড টপিক',
                    value: '${_logs.length}',
                    subtitle: 'Total Logs',
                    icon: Icons.bookmarks_rounded,
                    accentColor: const Color(0xFF6366F1),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // Recent Study Entries
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'সাম্প্রতিক স্টাডি লগ',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                TextButton(
                  onPressed: () => widget.onSelectTab(2),
                  child: const Text('সব দেখুন'),
                ),
              ],
            ),

            if (_logs.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: const Center(
                  child: Text(
                    'আজকের পড়ার কোনো তথ্য এখনো যোগ করেননি।\n"স্টাডি লগ" ট্যাবে গিয়ে সহজে সেভ করুন!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                  ),
                ),
              )
            else
              ..._logs.take(3).map((item) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          const Color(0xFF6366F1).withOpacity(0.2),
                      child: const Icon(Icons.book,
                          color: Color(0xFF6366F1), size: 18),
                    ),
                    title: Text(
                      item.topic,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    subtitle: Text(
                      '${item.subject} • ${item.durationText} • ${item.questionsSolved} Qs',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF94A3B8)),
                    ),
                    trailing: Text(
                      item.formattedDate.split(',').last.trim(),
                      style: const TextStyle(
                          fontSize: 10, color: Color(0xFF64748B)),
                    ),
                  ),
                );
              }),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
