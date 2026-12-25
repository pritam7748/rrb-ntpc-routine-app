import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../services/alarm_service.dart';
import '../widgets/animated_pulse_ring.dart';
import 'study_log_screen.dart';

class AlarmRingingScreen extends StatefulWidget {
  final String title;
  final String category;

  const AlarmRingingScreen({
    super.key,
    required this.title,
    required this.category,
  });

  @override
  State<AlarmRingingScreen> createState() => _AlarmRingingScreenState();
}

class _AlarmRingingScreenState extends State<AlarmRingingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _bellController;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();
  late int num1;
  late int num2;
  late int solution;
  final TextEditingController _mathAnswerController = TextEditingController();
  bool _showMathChallenge = false;
  String? _mathError;
  bool _isStopping = false;

  @override
  void initState() {
    super.initState();
    AlarmService.isRingingScreenOpen = true;

    _bellController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 110),
    )..repeat(reverse: true);

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });

    _generateMathChallenge();
  }

  void _generateMathChallenge() {
    final rand = Random();
    num1 = rand.nextInt(20) + 10;
    num2 = rand.nextInt(20) + 5;
    solution = num1 + num2;
  }

  @override
  void dispose() {
    AlarmService.isRingingScreenOpen = false;
    _clockTimer?.cancel();
    _bellController.dispose();
    _mathAnswerController.dispose();
    super.dispose();
  }

  Future<void> _dismissAlarm({bool openStudyLog = false}) async {
    if (_isStopping) return;
    _isStopping = true;
    await AlarmService.stopAlarm();
    AlarmService.isRingingScreenOpen = false;

    if (!mounted) return;
    if (openStudyLog) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => StudyLogScreen(
            onLogsChanged: AlarmService.onDataChanged,
          ),
        ),
      );
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _checkMathAnswer() {
    final val = int.tryParse(_mathAnswerController.text.trim());
    if (val == solution) {
      _dismissAlarm(openStudyLog: true);
    } else {
      setState(() {
        _mathError = 'ভুল উত্তর! আবার চেষ্টা করুন ($num1 + $num2 = ?)';
        _mathAnswerController.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hourDisplay =
        _now.hour > 12 ? _now.hour - 12 : (_now.hour == 0 ? 12 : _now.hour);
    final minDisplay = _now.minute.toString().padLeft(2, '0');
    final amPm = _now.hour >= 12 ? 'PM' : 'AM';

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF1E1B4B), Color(0xFF0F172A), Color(0xFF3B1122)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  // Status Badge
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withOpacity(0.18),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFF59E0B)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.alarm_on_rounded,
                            color: Color(0xFFFBBF24), size: 16),
                        SizedBox(width: 6),
                        Text(
                          'ALARM RINGING',
                          style: TextStyle(
                            color: Color(0xFFFBBF24),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Big Live Clock Display
                  Text(
                    '$hourDisplay:$minDisplay',
                    style: const TextStyle(
                      fontSize: 58,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 1.5,
                    ),
                  ),
                  Text(
                    amPm,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF94A3B8),
                    ),
                  ),

                  const Spacer(),

                  // Pulsing Shaking Classic Twin-Bell Alarm Icon
                  AnimatedPulseRing(
                    pulseColor: const Color(0xFFF59E0B),
                    maxRadius: 118,
                    child: AnimatedBuilder(
                      animation: _bellController,
                      builder: (context, child) {
                        final angle = (_bellController.value - 0.5) * 0.36;
                        return Transform.rotate(
                          angle: angle,
                          child: Container(
                            width: 126,
                            height: 126,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const RadialGradient(
                                colors: [Color(0xFFF59E0B), Color(0xFFDC2626)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      const Color(0xFFEF4444).withOpacity(0.5),
                                  blurRadius: 32,
                                  spreadRadius: 8,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.alarm_rounded,
                              size: 68,
                              color: Colors.white,
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const Spacer(),

                  // Routine Information Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFF334155)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          widget.category.toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFF06B6D4),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'পুরনো অ্যালার্ম ঘড়ির মতো একটানা বাজবে — বন্ধ না করা পর্যন্ত থামবে না!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // Optional Wake-Up Math Challenge
                  if (_showMathChallenge) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF334155).withOpacity(0.55),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Solve to Wake Up: $num1 + $num2 = ?',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _mathAnswerController,
                                  keyboardType: TextInputType.number,
                                  autofocus: true,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  decoration: const InputDecoration(
                                    hintText: 'Answer',
                                    contentPadding: EdgeInsets.symmetric(
                                      vertical: 10,
                                      horizontal: 10,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              ElevatedButton(
                                onPressed: _checkMathAnswer,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF10B981),
                                ),
                                child: const Text('Confirm'),
                              ),
                            ],
                          ),
                          if (_mathError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Text(
                                _mathError!,
                                style: const TextStyle(
                                  color: Color(0xFFEF4444),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _dismissAlarm(openStudyLog: false),
                          icon: const Icon(Icons.alarm_off_rounded,
                              color: Colors.white),
                          label: const Text('বন্ধ করুন (Stop)'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFEF4444),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _dismissAlarm(openStudyLog: true),
                          icon: const Icon(Icons.menu_book_rounded,
                              color: Colors.white),
                          label: const Text('পড়তে বসুন (Log)'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (!_showMathChallenge)
                    TextButton.icon(
                      onPressed: () {
                        setState(() => _showMathChallenge = true);
                      },
                      icon: const Icon(Icons.calculate_outlined,
                          color: Color(0xFF94A3B8), size: 16),
                      label: const Text(
                        'Wake-up Math Challenge',
                        style:
                            TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
