import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/routine_item.dart';
import '../models/study_log.dart';

class StorageService {
  static const _keyRoutines = 'routine_items_v2';
  static const _keyStudyLogs = 'study_logs_v2';
  static const _keyUserPin = 'user_security_pin';
  static const _keyBiometricEnabled = 'is_biometric_enabled';
  static const _keySecurityEnabled = 'is_security_enabled';
  static const _keyStreakCount = 'study_streak_count';
  static const _keyLastStudyDate = 'study_last_date';
  static const _keyGoalLabel = 'user_goal_label';
  static const _keyVibrateEnabled = 'alarm_vibrate_enabled';

  static late SharedPreferences _prefs;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    if (!_prefs.containsKey(_keyRoutines)) {
      await _seedStarterRoutines();
    }
  }

  // --- EXAM / GOAL LABEL (Customizable for any exam or daily goal) ---
  static String getGoalLabel() {
    final val = _prefs.getString(_keyGoalLabel)?.trim();
    if (val == null || val.isEmpty) return 'Daily Study & Routine';
    return val;
  }

  static Future<void> setGoalLabel(String label) async {
    await _prefs.setString(_keyGoalLabel, label.trim());
  }

  // --- VIBRATION ---
  static bool isVibrateEnabled() {
    return _prefs.getBool(_keyVibrateEnabled) ?? true;
  }

  static Future<void> setVibrateEnabled(bool enabled) async {
    await _prefs.setBool(_keyVibrateEnabled, enabled);
  }

  // --- ROUTINES ---
  static List<RoutineItem> getRoutines() {
    final raw = _prefs.getString(_keyRoutines);
    if (raw == null || raw.isEmpty) return [];
    try {
      final List decoded = jsonDecode(raw);
      return decoded
          .map((item) => RoutineItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveRoutines(List<RoutineItem> list) async {
    final raw = jsonEncode(list.map((e) => e.toJson()).toList());
    await _prefs.setString(_keyRoutines, raw);
  }

  static Future<void> addRoutine(RoutineItem item) async {
    final list = getRoutines();
    list.add(item);
    await saveRoutines(list);
  }

  static Future<void> updateRoutine(RoutineItem item) async {
    final list = getRoutines();
    final idx = list.indexWhere((e) => e.id == item.id);
    if (idx != -1) {
      list[idx] = item;
      await saveRoutines(list);
    }
  }

  static Future<void> deleteRoutine(String id) async {
    final list = getRoutines();
    list.removeWhere((e) => e.id == id);
    await saveRoutines(list);
  }

  static Future<void> disableRoutinesByIds(List<String> ids) async {
    if (ids.isEmpty) return;
    final idSet = ids.toSet();
    final list = getRoutines();
    bool changed = false;
    for (final r in list) {
      if (idSet.contains(r.id) && r.isEnabled) {
        r.isEnabled = false;
        changed = true;
      }
    }
    if (changed) {
      await saveRoutines(list);
    }
  }

  static Future<void> _seedStarterRoutines() async {
    const uuid = Uuid();
    final starters = [
      RoutineItem(
        id: uuid.v4(),
        title: 'Morning Wake-up & Quick Revision',
        category: 'Revision',
        hour: 6,
        minute: 30,
        isEnabled: false,
        repeatDays: [1, 2, 3, 4, 5, 6, 7],
        isPersistentAlarm: true,
        colorHex: 0xFF06B6D4,
      ),
      RoutineItem(
        id: uuid.v4(),
        title: 'Focused Study Session',
        category: 'Study',
        hour: 9,
        minute: 30,
        isEnabled: false,
        repeatDays: [1, 2, 3, 4, 5, 6],
        isPersistentAlarm: true,
        colorHex: 0xFF6366F1,
      ),
      RoutineItem(
        id: uuid.v4(),
        title: 'Practice Test / Daily Review',
        category: 'Mock Test',
        hour: 19,
        minute: 30,
        isEnabled: false,
        repeatDays: [1, 2, 3, 4, 5, 6, 7],
        isPersistentAlarm: true,
        colorHex: 0xFFEF4444,
      ),
    ];
    await saveRoutines(starters);
  }

  // --- STUDY LOGS ---
  static List<StudyLog> getStudyLogs() {
    final raw = _prefs.getString(_keyStudyLogs);
    if (raw == null || raw.isEmpty) return [];
    try {
      final List decoded = jsonDecode(raw);
      final list = decoded
          .map((item) => StudyLog.fromJson(item as Map<String, dynamic>))
          .toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      return list;
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveStudyLogs(List<StudyLog> list) async {
    final raw = jsonEncode(list.map((e) => e.toJson()).toList());
    await _prefs.setString(_keyStudyLogs, raw);
  }

  static Future<void> addStudyLog(StudyLog log) async {
    final list = getStudyLogs();
    list.insert(0, log);
    await saveStudyLogs(list);
    await _updateStreak();
  }

  static Future<void> deleteStudyLog(String id) async {
    final list = getStudyLogs();
    list.removeWhere((e) => e.id == id);
    await saveStudyLogs(list);
  }

  // --- STREAK TRACKER ---
  static int getStreakCount() {
    return _prefs.getInt(_keyStreakCount) ?? 0;
  }

  static Future<void> _updateStreak() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayStr = today.toIso8601String().substring(0, 10);
    final lastDateStr = _prefs.getString(_keyLastStudyDate);

    if (lastDateStr == null) {
      await _prefs.setInt(_keyStreakCount, 1);
      await _prefs.setString(_keyLastStudyDate, todayStr);
    } else if (lastDateStr != todayStr) {
      final lastDate = DateTime.parse(lastDateStr);
      final diff = today.difference(lastDate).inDays;
      if (diff == 1) {
        final current = _prefs.getInt(_keyStreakCount) ?? 0;
        await _prefs.setInt(_keyStreakCount, current + 1);
      } else if (diff > 1) {
        await _prefs.setInt(_keyStreakCount, 1);
      }
      await _prefs.setString(_keyLastStudyDate, todayStr);
    }
  }

  // --- SECURITY PIN & BIOMETRICS ---
  static String? getUserPin() {
    return _prefs.getString(_keyUserPin);
  }

  static Future<void> setUserPin(String pin) async {
    await _prefs.setString(_keyUserPin, pin);
    await setSecurityEnabled(true);
  }

  static bool isSecurityEnabled() {
    return _prefs.getBool(_keySecurityEnabled) ?? false;
  }

  static Future<void> setSecurityEnabled(bool enabled) async {
    await _prefs.setBool(_keySecurityEnabled, enabled);
  }

  static bool isBiometricEnabled() {
    return _prefs.getBool(_keyBiometricEnabled) ?? true;
  }

  static Future<void> setBiometricEnabled(bool enabled) async {
    await _prefs.setBool(_keyBiometricEnabled, enabled);
  }
}
