import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/alarm_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';
import 'screens/home_screen.dart';
import 'screens/lock_screen.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0F172A),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  await StorageService.init();
  await AlarmService.init(rootNavigatorKey);

  runApp(const RoutineApp());
}

class RoutineApp extends StatefulWidget {
  const RoutineApp({super.key});

  @override
  State<RoutineApp> createState() => _RoutineAppState();
}

class _RoutineAppState extends State<RoutineApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Open AlarmRingingScreen immediately if app was launched from a ringing alarm
      AlarmService.checkAndShowActiveAlarm();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AlarmService.syncCompletedOnceRoutines();
      AlarmService.checkAndShowActiveAlarm();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasPin = StorageService.getUserPin() != null;
    final bool isSecurityOn = StorageService.isSecurityEnabled();

    final Widget initialScreen =
        (isSecurityOn && hasPin) ? const LockScreen() : const HomeScreen();

    return MaterialApp(
      title: 'Routine',
      debugShowCheckedModeBanner: false,
      navigatorKey: rootNavigatorKey,
      theme: AppTheme.darkTheme,
      home: initialScreen,
    );
  }
}
