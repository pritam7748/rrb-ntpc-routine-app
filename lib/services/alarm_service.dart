import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/routine_item.dart';
import '../screens/alarm_ringing_screen.dart';
import 'storage_service.dart';

class AlarmPermissionStatus {
  final bool notification;
  final bool exactAlarm;
  final bool fullScreenIntent;
  final bool batteryOptimization;

  const AlarmPermissionStatus({
    required this.notification,
    required this.exactAlarm,
    required this.fullScreenIntent,
    required this.batteryOptimization,
  });

  bool get allCriticalGranted =>
      notification && exactAlarm && batteryOptimization;

  bool get allGranted =>
      notification && exactAlarm && fullScreenIntent && batteryOptimization;

  factory AlarmPermissionStatus.unknown() => const AlarmPermissionStatus(
        notification: true,
        exactAlarm: true,
        fullScreenIntent: true,
        batteryOptimization: true,
      );
}

class AlarmService {
  static const MethodChannel _channel = MethodChannel('com.routine.app/alarm');
  static GlobalKey<NavigatorState>? navigatorKey;
  static bool isRingingScreenOpen = false;
  static VoidCallback? onDataChanged;

  static Future<void> init(GlobalKey<NavigatorState> navKey) async {
    navigatorKey = navKey;

    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onAlarmStateChanged') {
        final String? activeJson = call.arguments as String?;
        if (activeJson != null && activeJson.isNotEmpty) {
          _showRingingScreenFromJson(activeJson);
        } else {
          // Alarm was stopped from notification action button
          _closeRingingScreenIfOpen();
        }
        await syncCompletedOnceRoutines();
      }
    });

    await syncCompletedOnceRoutines();
    await setVibrateEnabled(StorageService.isVibrateEnabled());
    await syncAllRoutines();
  }

  static int getAlarmId(String routineId) {
    return ((routineId.hashCode & 0x7FFFFFFF) % 500000) + 1;
  }

  static Future<void> syncCompletedOnceRoutines() async {
    try {
      final dynamic result =
          await _channel.invokeMethod('consumeCompletedOnceIds');
      if (result is List) {
        final ids = result.map((e) => e.toString()).toList();
        if (ids.isNotEmpty) {
          await StorageService.disableRoutinesByIds(ids);
          onDataChanged?.call();
        }
      }
    } catch (e) {
      print('syncCompletedOnceRoutines error: $e');
    }
  }

  static Future<void> syncAllRoutines() async {
    try {
      final routines = StorageService.getRoutines();
      final payload = routines.map((r) {
        final map = r.toJson();
        map['alarmId'] = getAlarmId(r.id);
        return map;
      }).toList();
      await _channel.invokeMethod('syncAlarms', {
        'routinesJson': jsonEncode(payload),
      });
    } catch (e) {
      print('syncAllRoutines error: $e');
    }
  }

  static Future<void> scheduleRoutine(RoutineItem item) async {
    // Re-sync full list so Kotlin AlarmScheduler always stays exact & in sync
    await syncAllRoutines();
  }

  static Future<void> cancelRoutine(RoutineItem item) async {
    try {
      await _channel.invokeMethod('cancelAlarm', {
        'alarmId': getAlarmId(item.id),
      });
    } catch (e) {
      print('cancelRoutine error: $e');
    }
    await syncAllRoutines();
  }

  static Future<void> scheduleTestAlarm(
    int seconds, {
    String? title,
    String? category,
  }) async {
    try {
      await _channel.invokeMethod('scheduleTestAlarm', {
        'seconds': seconds,
        'title': title ?? 'Routine Test Alarm',
        'category': category ?? 'Background Alarm Check',
      });
    } catch (e) {
      print('scheduleTestAlarm error: $e');
    }
  }

  static Future<void> stopAlarm() async {
    try {
      await _channel.invokeMethod('stopAlarm');
    } catch (e) {
      print('stopAlarm error: $e');
    }
  }

  static Future<void> setVibrateEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod('setVibrateEnabled', {'enabled': enabled});
    } catch (e) {
      print('setVibrateEnabled error: $e');
    }
  }

  static Future<String?> getActiveAlarmJson() async {
    try {
      return await _channel.invokeMethod<String>('getActiveAlarm');
    } catch (e) {
      print('getActiveAlarm error: $e');
      return null;
    }
  }

  static Future<void> checkAndShowActiveAlarm() async {
    final activeJson = await getActiveAlarmJson();
    if (activeJson != null && activeJson.isNotEmpty) {
      _showRingingScreenFromJson(activeJson);
    }
  }

  static void _showRingingScreenFromJson(String rawJson) {
    if (isRingingScreenOpen) return;
    final nav = navigatorKey?.currentState;
    if (nav == null) return;

    try {
      final map = jsonDecode(rawJson) as Map<String, dynamic>;
      final title = map['title'] as String? ?? 'Routine Alarm';
      final category = map['category'] as String? ?? 'Daily Routine';

      isRingingScreenOpen = true;
      nav.push(
        MaterialPageRoute(
          fullscreenDialog: true,
          settings: const RouteSettings(name: '/alarm_ringing'),
          builder: (context) => AlarmRingingScreen(
            title: title,
            category: category,
          ),
        ),
      );
    } catch (e) {
      isRingingScreenOpen = false;
      print('_showRingingScreenFromJson error: $e');
    }
  }

  static void _closeRingingScreenIfOpen() {
    if (!isRingingScreenOpen) return;
    final nav = navigatorKey?.currentState;
    if (nav != null && nav.canPop()) {
      nav.popUntil((route) => route.settings.name != '/alarm_ringing');
    }
    isRingingScreenOpen = false;
  }

  // --- PERMISSIONS ---
  static Future<AlarmPermissionStatus> getPermissionStatus() async {
    try {
      final res = await _channel
          .invokeMapMethod<String, dynamic>('getPermissionStatus');
      if (res == null) return AlarmPermissionStatus.unknown();
      return AlarmPermissionStatus(
        notification: res['notification'] == true,
        exactAlarm: res['exactAlarm'] == true,
        fullScreenIntent: res['fullScreenIntent'] == true,
        batteryOptimization: res['batteryOptimization'] == true,
      );
    } catch (_) {
      return AlarmPermissionStatus.unknown();
    }
  }

  static Future<void> requestNotificationPermission() async {
    try {
      await _channel.invokeMethod('requestNotificationPermission');
    } catch (_) {}
  }

  static Future<void> openExactAlarmSettings() async {
    try {
      await _channel.invokeMethod('openExactAlarmSettings');
    } catch (_) {}
  }

  static Future<void> openFullScreenIntentSettings() async {
    try {
      await _channel.invokeMethod('openFullScreenIntentSettings');
    } catch (_) {}
  }

  static Future<void> requestIgnoreBatteryOptimizations() async {
    try {
      await _channel.invokeMethod('requestIgnoreBatteryOptimizations');
    } catch (_) {}
  }

  static Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod('openAppSettings');
    } catch (_) {}
  }

  // --- COUNTDOWN HELPERS ---
  static DateTime getNextTriggerTime(RoutineItem item) {
    final now = DateTime.now();
    DateTime candidate =
        DateTime(now.year, now.month, now.day, item.hour, item.minute);

    if (!candidate.isAfter(now.add(const Duration(seconds: 1)))) {
      candidate = candidate.add(const Duration(days: 1));
    }

    if (item.repeatDays.isNotEmpty && item.repeatDays.length < 7) {
      int guard = 0;
      while (!item.repeatDays.contains(candidate.weekday) && guard < 8) {
        candidate = candidate.add(const Duration(days: 1));
        guard++;
      }
    }
    return candidate;
  }

  static String formatCountdown(Duration d) {
    if (d.isNegative || d.inSeconds < 60) return '< 1m';
    final days = d.inDays;
    final hours = d.inHours % 24;
    final mins = d.inMinutes % 60;
    if (days > 0) {
      return hours > 0 ? '${days}d ${hours}h' : '${days}d';
    }
    if (hours > 0) {
      return mins > 0 ? '${hours}h ${mins}m' : '${hours}h';
    }
    return '${mins}m';
  }
}
