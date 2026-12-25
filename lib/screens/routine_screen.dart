import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/routine_item.dart';
import '../services/alarm_service.dart';
import '../services/storage_service.dart';

class RoutineScreen extends StatefulWidget {
  final VoidCallback? onRoutinesChanged;
  final int refreshVersion;

  const RoutineScreen({
    super.key,
    this.onRoutinesChanged,
    this.refreshVersion = 0,
  });

  @override
  State<RoutineScreen> createState() => _RoutineScreenState();
}

class _RoutineScreenState extends State<RoutineScreen>
    with WidgetsBindingObserver {
  List<RoutineItem> _routines = [];
  AlarmPermissionStatus _permissions = AlarmPermissionStatus.unknown();
  Timer? _countdownTimer;

  final List<String> _categories = const [
    'General Routine',
    'Study',
    'Mathematics',
    'Reasoning',
    'GK & Current Affairs',
    'Science',
    'English',
    'Language',
    'Mock Test',
    'Revision',
    'Health & Break',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadRoutines();
    _checkPermissions();
    _countdownTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant RoutineScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshVersion != widget.refreshVersion) {
      _loadRoutines();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermissions();
      _loadRoutines();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkPermissions() async {
    final status = await AlarmService.getPermissionStatus();
    if (mounted) {
      setState(() => _permissions = status);
    }
  }

  void _loadRoutines() {
    final list = StorageService.getRoutines();
    list.sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
    if (mounted) {
      setState(() => _routines = list);
    }
  }

  Color _getCategoryColor(String cat) {
    switch (cat) {
      case 'Mathematics':
        return const Color(0xFF6366F1);
      case 'Reasoning':
        return const Color(0xFFF59E0B);
      case 'GK & Current Affairs':
        return const Color(0xFF06B6D4);
      case 'Science':
        return const Color(0xFF10B981);
      case 'English':
        return const Color(0xFF3B82F6);
      case 'Language':
        return const Color(0xFF14B8A6);
      case 'Mock Test':
        return const Color(0xFFEF4444);
      case 'Revision':
        return const Color(0xFFA855F7);
      case 'Health & Break':
        return const Color(0xFF22C55E);
      case 'Study':
        return const Color(0xFF818CF8);
      default:
        return const Color(0xFF8B5CF6);
    }
  }

  Future<void> _runTestAlarm() async {
    if (!_permissions.notification) {
      await AlarmService.requestNotificationPermission();
      await _checkPermissions();
    }
    await AlarmService.scheduleTestAlarm(
      5,
      title: 'Routine Test Alarm',
      category: 'Classic Alarm Clock Test',
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '⏰ ঠিক ৫ সেকেন্ডে পুরনো ঘড়ির মতো অ্যালার্ম বাজবে! এখন অ্যাপটি ব্যাকগ্রাউন্ড থেকে কেটে দিয়ে টেস্ট করুন।',
          ),
          backgroundColor: Color(0xFF6366F1),
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  void _openAddRoutineSheet([RoutineItem? existingItem]) {
    final formKey = GlobalKey<FormState>();
    String title = existingItem?.title ?? '';
    String category = existingItem != null &&
            _categories.contains(existingItem.category)
        ? existingItem.category
        : _categories[1];
    TimeOfDay selectedTime = existingItem != null
        ? TimeOfDay(hour: existingItem.hour, minute: existingItem.minute)
        : const TimeOfDay(hour: 7, minute: 0);
    bool isPersistentAlarm = existingItem?.isPersistentAlarm ?? true;
    List<int> repeatDays = existingItem != null
        ? List<int>.from(existingItem.repeatDays)
        : [1, 2, 3, 4, 5, 6, 7];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final previewItem = RoutineItem(
              id: 'preview',
              title: title,
              category: category,
              hour: selectedTime.hour,
              minute: selectedTime.minute,
              repeatDays: repeatDays,
            );
            final nextDt = AlarmService.getNextTriggerTime(previewItem);
            final diffText =
                AlarmService.formatCountdown(nextDt.difference(DateTime.now()));
            final isEveryDay = repeatDays.length == 7;
            final isWeekdays = repeatDays.length == 5 &&
                [1, 2, 3, 4, 5].every((d) => repeatDays.contains(d));
            final isOnce = repeatDays.isEmpty;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            existingItem == null
                                ? 'নতুন রুটিন যোগ করুন'
                                : 'রুটিন এডিট করুন',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          IconButton(
                            icon:
                                const Icon(Icons.close, color: Colors.white70),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                      const Divider(color: Color(0xFF334155)),
                      const SizedBox(height: 12),

                      // Routine Title
                      const Text(
                        'রুটিনের নাম (Routine Title):',
                        style:
                            TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        initialValue: title,
                        decoration: const InputDecoration(
                          hintText:
                              'e.g. Morning Study, Math Practice, Revision, Mock Test',
                        ),
                        validator: (val) => val == null || val.trim().isEmpty
                            ? 'রুটিনের নাম লিখুন'
                            : null,
                        onSaved: (val) => title = val!.trim(),
                      ),
                      const SizedBox(height: 14),

                      // Category
                      const Text(
                        'ক্যাটেগরি (Category):',
                        style:
                            TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        value: category,
                        dropdownColor: const Color(0xFF1E293B),
                        items: _categories
                            .map((c) =>
                                DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() => category = val);
                          }
                        },
                      ),
                      const SizedBox(height: 16),

                      // Time Selector + Live Countdown Preview
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'অ্যালার্মের সময় (Time):',
                                style: TextStyle(
                                    color: Color(0xFF94A3B8), fontSize: 13),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'বাজবে $diffText পরে',
                                style: const TextStyle(
                                  color: Color(0xFF06B6D4),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          InkWell(
                            onTap: () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: selectedTime,
                              );
                              if (picked != null) {
                                setModalState(() => selectedTime = picked);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color:
                                    const Color(0xFF6366F1).withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: const Color(0xFF6366F1)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.access_time_rounded,
                                      color: Color(0xFF6366F1), size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    selectedTime.format(context),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Classic Persistent Alarm Switch
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isPersistentAlarm
                              ? const Color(0xFFF59E0B).withOpacity(0.12)
                              : const Color(0xFF334155).withOpacity(0.3),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isPersistentAlarm
                                ? const Color(0xFFF59E0B)
                                : const Color(0xFF475569),
                          ),
                        ),
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'ক্লাসিক অ্যালার্ম মোড (Loop Until Stopped)',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: const Text(
                            'অ্যাপ কেটে দিলেও পুরনো ঘড়ির মতো একটানা বাজবে, বন্ধ না করা পর্যন্ত থামবে না',
                            style: TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 11,
                            ),
                          ),
                          value: isPersistentAlarm,
                          activeColor: const Color(0xFFF59E0B),
                          onChanged: (val) {
                            setModalState(() => isPersistentAlarm = val);
                          },
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Repeat Days + Quick Presets
                      const Text(
                        'দিন নির্বাচন করুন (Repeat Days):',
                        style:
                            TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildPresetChip(
                            label: 'Every day',
                            selected: isEveryDay,
                            onTap: () => setModalState(
                                () => repeatDays = [1, 2, 3, 4, 5, 6, 7]),
                          ),
                          const SizedBox(width: 8),
                          _buildPresetChip(
                            label: 'Weekdays',
                            selected: isWeekdays,
                            onTap: () => setModalState(
                                () => repeatDays = [1, 2, 3, 4, 5]),
                          ),
                          const SizedBox(width: 8),
                          _buildPresetChip(
                            label: 'Once',
                            selected: isOnce,
                            onTap: () => setModalState(() => repeatDays = []),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildDayChip('M', 1, repeatDays, setModalState),
                          _buildDayChip('T', 2, repeatDays, setModalState),
                          _buildDayChip('W', 3, repeatDays, setModalState),
                          _buildDayChip('T', 4, repeatDays, setModalState),
                          _buildDayChip('F', 5, repeatDays, setModalState),
                          _buildDayChip('S', 6, repeatDays, setModalState),
                          _buildDayChip('S', 7, repeatDays, setModalState),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Save Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            if (formKey.currentState!.validate()) {
                              formKey.currentState!.save();
                              final sortedDays = List<int>.from(repeatDays)
                                ..sort();
                              final item = RoutineItem(
                                id: existingItem?.id ?? const Uuid().v4(),
                                title: title,
                                category: category,
                                hour: selectedTime.hour,
                                minute: selectedTime.minute,
                                isPersistentAlarm: isPersistentAlarm,
                                repeatDays: sortedDays,
                                isEnabled: true,
                                colorHex: _getCategoryColor(category).value,
                              );
                              if (existingItem == null) {
                                await StorageService.addRoutine(item);
                              } else {
                                await StorageService.updateRoutine(item);
                              }
                              await AlarmService.scheduleRoutine(item);
                              _loadRoutines();
                              widget.onRoutinesChanged?.call();

                              final messenger = ScaffoldMessenger.of(context);
                              if (context.mounted) {
                                Navigator.pop(context);
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '⏰ অ্যালার্ম সেট হয়েছে! (${item.formattedTime} • $diffText পরে বাজবে)',
                                    ),
                                    backgroundColor: const Color(0xFF10B981),
                                    duration: const Duration(seconds: 3),
                                  ),
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.check_rounded),
                          label: Text(existingItem == null
                              ? 'রুটিন ও অ্যালার্ম সেভ করুন'
                              : 'আপডেট করুন'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPresetChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF6366F1).withOpacity(0.28)
              : const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color:
                selected ? const Color(0xFF6366F1) : const Color(0xFF334155),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : const Color(0xFF94A3B8),
            fontSize: 11,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildDayChip(
    String label,
    int dayNum,
    List<int> days,
    StateSetter setModalState,
  ) {
    final isSelected = days.contains(dayNum);
    return GestureDetector(
      onTap: () {
        setModalState(() {
          if (isSelected) {
            days.remove(dayNum);
          } else {
            days.add(dayNum);
          }
        });
      },
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF6366F1) : const Color(0xFF334155),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : const Color(0xFF94A3B8),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget? _buildPermissionBanner() {
    if (_permissions.allCriticalGranted) return null;

    String message;
    VoidCallback action;
    String actionText;

    if (!_permissions.notification) {
      message = 'ব্যাকগ্রাউন্ড অ্যালার্ম দেখাতে Notification পারমিশন Allow করুন।';
      action = () async {
        await AlarmService.requestNotificationPermission();
        await _checkPermissions();
      };
      actionText = 'Allow';
    } else if (!_permissions.exactAlarm) {
      message =
          'ঠিক সময়ে অ্যালার্ম বাজার জন্য Alarms & reminders পারমিশন চালু করুন।';
      action = () => AlarmService.openExactAlarmSettings();
      actionText = 'Enable';
    } else {
      message =
          'অ্যাপ কেটে দিলেও অ্যালার্ম বাজাতে Battery Optimization বন্ধ (Unrestricted) করুন।';
      action = () => AlarmService.requestIgnoreBatteryOptimizations();
      actionText = 'Fix';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withOpacity(0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.6)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: Color(0xFFFBBF24), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: action,
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: const Color(0xFF0F172A),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              actionText,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final banner = _buildPermissionBanner();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Routine Alarms'),
        actions: [
          TextButton.icon(
            onPressed: _runTestAlarm,
            icon: const Icon(Icons.alarm_on_rounded,
                color: Color(0xFFF59E0B), size: 18),
            label: const Text(
              'Test (5s)',
              style: TextStyle(color: Color(0xFFF59E0B), fontSize: 12),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddRoutineSheet(),
        backgroundColor: const Color(0xFF6366F1),
        icon: const Icon(Icons.alarm_add_rounded, color: Colors.white),
        label: const Text(
          'নতুন রুটিন+',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: _routines.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.alarm_off_rounded,
                    size: 64,
                    color: const Color(0xFF64748B).withOpacity(0.5),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'কোনো রুটিন এখনো যোগ করেননি',
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'নিচের "+ নতুন রুটিন+" বাটনে ক্লিক করে অ্যালার্ম সেট করুন',
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(
                left: 16,
                right: 16,
                top: 12,
                bottom: 90,
              ),
              children: [
                if (banner != null) banner,
                ..._routines.map((item) {
                  final catColor = _getCategoryColor(item.category);
                  final countdown = item.isEnabled
                      ? AlarmService.formatCountdown(
                          AlarmService.getNextTriggerTime(item)
                              .difference(DateTime.now()),
                        )
                      : null;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      item.formattedTime,
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.bold,
                                        color: item.isEnabled
                                            ? Colors.white
                                            : const Color(0xFF64748B),
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: catColor.withOpacity(0.18),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                            color: catColor.withOpacity(0.45)),
                                      ),
                                      child: Text(
                                        item.category,
                                        style: TextStyle(
                                          color: catColor,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (countdown != null)
                                      Text(
                                        'in $countdown',
                                        style: const TextStyle(
                                          color: Color(0xFF06B6D4),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: item.isEnabled,
                                activeColor: const Color(0xFF6366F1),
                                onChanged: (val) async {
                                  item.isEnabled = val;
                                  await StorageService.updateRoutine(item);
                                  if (val) {
                                    await AlarmService.scheduleRoutine(item);
                                  } else {
                                    await AlarmService.cancelRoutine(item);
                                  }
                                  _loadRoutines();
                                  widget.onRoutinesChanged?.call();
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: item.isEnabled
                                  ? const Color(0xFFE2E8F0)
                                  : const Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  if (item.isPersistentAlarm) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF59E0B)
                                            .withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Row(
                                        children: [
                                          Icon(Icons.volume_up_rounded,
                                              size: 12,
                                              color: Color(0xFFFBBF24)),
                                          SizedBox(width: 4),
                                          Text(
                                            'Classic Alarm',
                                            style: TextStyle(
                                              color: Color(0xFFFBBF24),
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Text(
                                    item.daysSummary,
                                    style: const TextStyle(
                                      color: Color(0xFF94A3B8),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined,
                                        size: 18, color: Color(0xFF94A3B8)),
                                    onPressed: () => _openAddRoutineSheet(item),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 18, color: Color(0xFF94A3B8)),
                                    onPressed: () async {
                                      await AlarmService.cancelRoutine(item);
                                      await StorageService.deleteRoutine(
                                          item.id);
                                      _loadRoutines();
                                      widget.onRoutinesChanged?.call();
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
