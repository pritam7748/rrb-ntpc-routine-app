import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../services/alarm_service.dart';
import '../services/storage_service.dart';
import 'lock_screen.dart';

class SettingsScreen extends StatefulWidget {
  final VoidCallback? onSettingsChanged;

  const SettingsScreen({
    super.key,
    this.onSettingsChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool _securityEnabled = false;
  bool _biometricEnabled = true;
  bool _vibrateEnabled = true;
  String _goalLabel = '';
  AlarmPermissionStatus _permissions = AlarmPermissionStatus.unknown();

  final AudioPlayer _previewPlayer = AudioPlayer();
  StreamSubscription<void>? _completeSub;
  bool _isPlayingPreview = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _securityEnabled = StorageService.isSecurityEnabled();
    _biometricEnabled = StorageService.isBiometricEnabled();
    _vibrateEnabled = StorageService.isVibrateEnabled();
    _goalLabel = StorageService.getGoalLabel();
    _completeSub = _previewPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _isPlayingPreview = false);
    });
    _refreshPermissions();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _completeSub?.cancel();
    _previewPlayer.dispose();
    super.dispose();
  }

  Future<void> _refreshPermissions() async {
    final status = await AlarmService.getPermissionStatus();
    if (mounted) {
      setState(() => _permissions = status);
    }
  }

  Future<void> _toggleSoundPreview() async {
    if (_isPlayingPreview) {
      await _previewPlayer.stop();
      if (mounted) setState(() => _isPlayingPreview = false);
    } else {
      try {
        await _previewPlayer.setReleaseMode(ReleaseMode.loop);
        await _previewPlayer.setVolume(1.0);
        await _previewPlayer.play(AssetSource('audio/classic_alarm.wav'));
        if (mounted) setState(() => _isPlayingPreview = true);
      } catch (_) {
        if (mounted) setState(() => _isPlayingPreview = false);
      }
    }
  }

  Future<void> _editGoalDialog() async {
    final controller = TextEditingController(text: _goalLabel);
    const presets = [
      'Daily Study & Routine',
      'SSC CGL / CHSL',
      'Railway Exams',
      'Banking / IBPS',
      'UPSC / WBCS / PSC',
      'NEET / JEE',
      'School / Board Exams',
      'College / University',
    ];

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('আপনার লক্ষ্য / পরীক্ষা সেট করুন'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  hintText: 'যেমন: SSC, WBCS, NEET, Semester...',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: presets
                    .map(
                      (p) => ActionChip(
                        label: Text(p, style: const TextStyle(fontSize: 11)),
                        backgroundColor: const Color(0xFF0F172A),
                        onPressed: () => controller.text = p,
                      ),
                    )
                    .toList(),
              ),
            ],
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
      if (mounted) {
        setState(() => _goalLabel = result);
      }
      widget.onSettingsChanged?.call();
    }
  }

  Widget _buildPermissionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool granted,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        color: granted ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
      ),
      title: Text(title, style: const TextStyle(fontSize: 14)),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
      ),
      trailing: granted
          ? const Icon(Icons.check_circle_rounded,
              color: Color(0xFF10B981), size: 22)
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: const Text(
                'Fix',
                style: TextStyle(
                  color: Color(0xFFFBBF24),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Goal / Exam Profile
          const Text(
            'লক্ষ্য / পরীক্ষা (YOUR GOAL)',
            style: TextStyle(
              color: Color(0xFF06B6D4),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              leading: const Icon(Icons.flag_rounded, color: Color(0xFF06B6D4)),
              title: Text(_goalLabel),
              subtitle: const Text(
                'যেকোনো পরীক্ষা বা ডেইলি রুটিনের নাম পরিবর্তন করুন',
                style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
              trailing:
                  const Icon(Icons.edit_outlined, color: Color(0xFF94A3B8)),
              onTap: _editGoalDialog,
            ),
          ),

          const SizedBox(height: 22),

          // Classic Alarm & Sound Section
          const Text(
            'ক্লাসিক অ্যালার্ম ও সাউন্ড (ALARM CLOCK)',
            style: TextStyle(
              color: Color(0xFFF59E0B),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.alarm_rounded,
                      color: Color(0xFFF59E0B)),
                  title: const Text('Classic Twin-Bell Alarm'),
                  subtitle: const Text(
                    'পুরনো মেকানিক্যাল অ্যালার্ম ঘড়ির সাউন্ড (একটানা বাজবে)',
                    style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                  ),
                  trailing: ElevatedButton.icon(
                    onPressed: _toggleSoundPreview,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isPlayingPreview
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF6366F1),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                    icon: Icon(
                      _isPlayingPreview ? Icons.stop : Icons.play_arrow,
                      size: 18,
                    ),
                    label: Text(_isPlayingPreview ? 'Stop' : 'Play'),
                  ),
                ),
                const Divider(height: 1, color: Color(0xFF334155)),
                SwitchListTile(
                  secondary: const Icon(Icons.vibration_rounded,
                      color: Color(0xFF06B6D4)),
                  title: const Text('Alarm Vibration'),
                  subtitle: const Text('অ্যালার্ম বাজার সময় ফোন ভাইব্রেট করবে'),
                  value: _vibrateEnabled,
                  activeColor: const Color(0xFF06B6D4),
                  onChanged: (val) async {
                    await StorageService.setVibrateEnabled(val);
                    await AlarmService.setVibrateEnabled(val);
                    if (mounted) setState(() => _vibrateEnabled = val);
                  },
                ),
                const Divider(height: 1, color: Color(0xFF334155)),
                ListTile(
                  leading: const Icon(Icons.play_circle_outline_rounded,
                      color: Color(0xFFEF4444)),
                  title: const Text('Test Background Alarm (5s)'),
                  subtitle: const Text(
                    'চাপ দিয়ে অ্যাপ কেটে দিন — ঠিক ৫ সেকেন্ডে অ্যালার্ম বাজবে',
                    style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                  ),
                  trailing: const Icon(Icons.chevron_right,
                      color: Color(0xFF94A3B8)),
                  onTap: () async {
                    await AlarmService.scheduleTestAlarm(
                      5,
                      title: 'Routine Test Alarm',
                      category: 'Background Alarm Check',
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            '⏰ ৫ সেকেন্ডে অ্যালার্ম বাজবে! অ্যাপ কেটে দিয়ে টেস্ট করুন।',
                          ),
                          backgroundColor: Color(0xFF6366F1),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // Background Alarm Permissions Health Check
          const Text(
            'ব্যাকগ্রাউন্ড অ্যালার্ম পারমিশন (RELIABILITY)',
            style: TextStyle(
              color: Color(0xFF10B981),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                _buildPermissionTile(
                  icon: Icons.notifications_active_rounded,
                  title: 'Notifications',
                  subtitle: 'অ্যালার্ম অ্যালার্ট ও Stop বাটন দেখানোর জন্য',
                  granted: _permissions.notification,
                  onTap: () async {
                    await AlarmService.requestNotificationPermission();
                    await _refreshPermissions();
                  },
                ),
                const Divider(height: 1, color: Color(0xFF334155)),
                _buildPermissionTile(
                  icon: Icons.access_alarm_rounded,
                  title: 'Exact Alarms',
                  subtitle: 'এক সেকেন্ডও দেরি না করে ঠিক সময়ে বাজানোর জন্য',
                  granted: _permissions.exactAlarm,
                  onTap: () => AlarmService.openExactAlarmSettings(),
                ),
                const Divider(height: 1, color: Color(0xFF334155)),
                _buildPermissionTile(
                  icon: Icons.fullscreen_rounded,
                  title: 'Full-Screen Alarm Alert',
                  subtitle: 'ফোন লক থাকলেও স্ক্রিন অন করে অ্যালার্ম দেখাবে',
                  granted: _permissions.fullScreenIntent,
                  onTap: () => AlarmService.openFullScreenIntentSettings(),
                ),
                const Divider(height: 1, color: Color(0xFF334155)),
                _buildPermissionTile(
                  icon: Icons.battery_charging_full_rounded,
                  title: 'Unrestricted Battery',
                  subtitle:
                      'অ্যাপ ব্যাকগ্রাউন্ড থেকে কেটে দিলেও অ্যালার্ম বন্ধ হবে না',
                  granted: _permissions.batteryOptimization,
                  onTap: () => AlarmService.requestIgnoreBatteryOptimizations(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // Security Section
          const Text(
            'নিরাপত্তা ও প্রাইভেসি (SECURITY)',
            style: TextStyle(
              color: Color(0xFF6366F1),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary:
                      const Icon(Icons.security, color: Color(0xFF6366F1)),
                  title: const Text('App Lock (PIN Security)'),
                  subtitle: const Text('অ্যাপ খোলার সময় ৪-ডিজিট পিন লক চাইবে'),
                  value: _securityEnabled,
                  activeColor: const Color(0xFF6366F1),
                  onChanged: (val) async {
                    if (val && StorageService.getUserPin() == null) {
                      final saved = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const LockScreen(
                            isInitialSetup: true,
                            returnOnComplete: true,
                          ),
                        ),
                      );
                      if (saved == true && mounted) {
                        setState(() => _securityEnabled = true);
                      }
                    } else {
                      await StorageService.setSecurityEnabled(val);
                      if (mounted) setState(() => _securityEnabled = val);
                    }
                  },
                ),
                const Divider(height: 1, color: Color(0xFF334155)),
                SwitchListTile(
                  secondary:
                      const Icon(Icons.fingerprint, color: Color(0xFF06B6D4)),
                  title: const Text('Fingerprint / Biometric'),
                  subtitle: const Text('আঙ্গুলের ছাপ দিয়ে এক ক্লিকে আনলক'),
                  value: _biometricEnabled,
                  activeColor: const Color(0xFF06B6D4),
                  onChanged: (val) async {
                    await StorageService.setBiometricEnabled(val);
                    if (mounted) setState(() => _biometricEnabled = val);
                  },
                ),
                const Divider(height: 1, color: Color(0xFF334155)),
                ListTile(
                  leading: const Icon(Icons.pin, color: Colors.amber),
                  title: const Text('Change Security PIN'),
                  subtitle: const Text('নতুন ৪-সংখ্যার পাসকোড সেট করুন'),
                  trailing: const Icon(Icons.chevron_right,
                      color: Color(0xFF94A3B8)),
                  onTap: () async {
                    final saved = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const LockScreen(
                          isInitialSetup: true,
                          returnOnComplete: true,
                        ),
                      ),
                    );
                    if (saved == true && mounted) {
                      setState(() =>
                          _securityEnabled = StorageService.isSecurityEnabled());
                    }
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // About Routine
          const Text(
            'অ্যাপ ইনফো (ABOUT)',
            style: TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          'assets/icons/app_icon.png',
                          width: 40,
                          height: 40,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Routine',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Version 2.0.0',
                            style: TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'যেকোনো পরীক্ষা বা দৈনন্দিন কাজের জন্য ইউনিভার্সাল রুটিন, ক্লাসিক অ্যালার্ম ক্লক এবং স্টাডি ট্র্যাকার।',
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.alarm_on_rounded,
                            color: Color(0xFF10B981), size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Native AlarmClock ইঞ্জিন: অ্যাপ কেটে দিলেও সময়মতো বাজবে এবং ফোন রিস্টার্ট হলেও রুটিন সেভ থাকবে।',
                            style: TextStyle(
                                color: Color(0xFFCBD5E1), fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
