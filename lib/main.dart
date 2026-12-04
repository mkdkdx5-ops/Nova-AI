
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NovaApp());
}

enum NovaState { idle, listening, thinking, speaking }

class NovaApp extends StatelessWidget {
  const NovaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'NOVA AI',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF02040A),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF19CFFF),
        ),
      ),
      home: const NovaHome(),
    );
  }
}

class NovaHome extends StatefulWidget {
  const NovaHome({super.key});

  @override
  State<NovaHome> createState() => _NovaHomeState();
}

class _NovaHomeState extends State<NovaHome>
    with SingleTickerProviderStateMixin {
  final stt.SpeechToText speech = stt.SpeechToText();
  final FlutterTts tts = FlutterTts();
  final TextEditingController inputController = TextEditingController();

  late AnimationController animationController;

  NovaState novaState = NovaState.idle;
  String status = 'NOVA SYSTEM READY';
  String response = 'I am listening whenever you need me.';
  String recognizedText = '';
  bool speechAvailable = false;

  @override
  void initState() {
    super.initState();

    animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    initializeVoice();
  }

  Future<void> initializeVoice() async {
    speechAvailable = await speech.initialize(
      onStatus: (value) {
        if (!mounted) return;

        if (value == 'notListening' &&
            novaState == NovaState.listening) {
          setState(() {
            novaState = NovaState.idle;
            status = 'NOVA SYSTEM READY';
          });
        }
      },
      onError: (error) {
        if (!mounted) return;
        setState(() {
          novaState = NovaState.idle;
          status = 'VOICE ERROR';
          response = 'Voice recognition is unavailable.';
        });
      },
    );

    await tts.setLanguage('en-US');
    await tts.setSpeechRate(0.45);
    await tts.setPitch(1.0);

    if (mounted) setState(() {});
  }

  Future<void> startListening() async {
    if (!speechAvailable) {
      await initializeVoice();
    }

    if (!speechAvailable) {
      setState(() {
        status = 'MICROPHONE NOT AVAILABLE';
        response = 'Please check microphone permission.';
      });
      return;
    }

    setState(() {
      novaState = NovaState.listening;
      status = 'LISTENING...';
      recognizedText = '';
      response = 'Speak now...';
    });

    await speech.listen(
      onResult: (result) {
        if (!mounted) return;

        setState(() {
          recognizedText = result.recognizedWords;
          response = recognizedText;
        });

        if (result.finalResult && recognizedText.isNotEmpty) {
          processCommand(recognizedText);
        }
      },
    );
  }

  Future<void> stopListening() async {
    await speech.stop();

    if (!mounted) return;

    setState(() {
      novaState = NovaState.idle;
      status = 'NOVA SYSTEM READY';
    });
  }

  Future<void> processCommand(String command) async {
    await speech.stop();

    setState(() {
      novaState = NovaState.thinking;
      status = 'PROCESSING...';
      response = 'Understanding your command...';
    });

    await Future.delayed(const Duration(milliseconds: 700));

    final text = command.toLowerCase();
    String answer;

    if (text.contains('hello') || text.contains('hi nova')) {
      answer = 'Hello. NOVA is ready.';
    } else if (text.contains('your name')) {
      answer = 'My name is NOVA. Your personal assistant.';
    } else if (text.contains('time')) {
      final now = TimeOfDay.now();
      answer = 'The time is ${now.format(context)}.';
    } else if (text.contains('date')) {
      final now = DateTime.now();
      answer = 'Today is ${now.day}, ${now.month}, ${now.year}.';
    } else if (text.contains('stop')) {
      answer = 'Okay. I am ready for your next command.';
    } else {
      answer =
          'I received your command: $command. '
          'My local command system is still being developed.';
    }

    await speakAnswer(answer);
  }

  Future<void> speakAnswer(String answer) async {
    if (!mounted) return;

    setState(() {
      novaState = NovaState.speaking;
      status = 'NOVA SPEAKING';
      response = answer;
    });

    await tts.speak(answer);

    if (!mounted) return;

    setState(() {
      novaState = NovaState.idle;
      status = 'NOVA SYSTEM READY';
    });
  }

  Future<void> sendText() async {
    final message = inputController.text.trim();
    if (message.isEmpty) return;

    inputController.clear();
    await processCommand(message);
  }

  Color get orbColor {
    switch (novaState) {
      case NovaState.listening:
        return const Color(0xFF00E5FF);
      case NovaState.thinking:
        return const Color(0xFF9B65FF);
      case NovaState.speaking:
        return const Color(0xFF3A8DFF);
      case NovaState.idle:
        return const Color(0xFF18CFFF);
    }
  }

  @override
  void dispose() {
    animationController.dispose();
    inputController.dispose();
    speech.stop();
    tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 20),

            const Text(
              'N O V A',
              style: TextStyle(
                fontSize: 23,
                letterSpacing: 8,
                fontWeight: FontWeight.w300,
                color: Color(0xFFEAF8FF),
              ),
            ),

            const SizedBox(height: 7),

            Text(
              status,
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 3,
                color: Color(0xFF65B9D8),
              ),
            ),

            Expanded(
              child: Center(
                child: AnimatedBuilder(
                  animation: animationController,
                  builder: (context, child) {
                    return CustomPaint(
                      size: const Size(350, 390),
                      painter: NovaOrbPainter(
                        progress: animationController.value,
                        color: orbColor,
                        state: novaState,
                      ),
                    );
                  },
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 25),
              child: Text(
                response,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: Color(0xFFB6D8E8),
                  fontWeight: FontWeight.w300,
                ),
              ),
            ),

            const SizedBox(height: 22),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: () {
                    if (novaState == NovaState.listening) {
                      stopListening();
                    } else {
                      startListening();
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF071522),
                      border: Border.all(
                        color: orbColor.withOpacity(0.8),
                        width: 1.4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: orbColor.withOpacity(0.25),
                          blurRadius: 24,
                          spreadRadius: 3,
                        ),
                      ],
                    ),
                    child: Icon(
                      novaState == NovaState.listening
                          ? Icons.stop_rounded
                          : Icons.mic_none_rounded,
                      size: 29,
                      color: orbColor,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF08111C),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: const Color(0xFF153448),
                  ),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 18),
                    Expanded(
                      child: TextField(
                        controller: inputController,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Message NOVA...',
                          hintStyle: TextStyle(
                            color: Color(0xFF668092),
                          ),
                          border: InputBorder.none,
                        ),
                        onSubmitted: (_) => sendText(),
                      ),
                    ),
                    IconButton(
                      onPressed: sendText,
                      icon: const Icon(
                        Icons.arrow_upward_rounded,
                        color: Color(0xFF25D5FF),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NovaOrbPainter extends CustomPainter {
  final double progress;
  final Color color;
  final NovaState state;

  NovaOrbPainter({
    required this.progress,
    required this.color,
    required this.state,
  });

  double get speed {
    switch (state) {
      case NovaState.listening:
        return 1.8;
      case NovaState.thinking:
        return 2.5;
      case NovaState.speaking:
        return 1.5;
      case NovaState.idle:
        return 1.0;
    }
  }

  double deform(double latitude, double longitude, double time) {
    final wave1 =
        math.sin(longitude * 3 + time) *
        math.cos(latitude * 4 - time * 0.7);

    final wave2 =
        math.sin(longitude * 5 - time * 1.3 + latitude * 2) *
        0.45;

    final wave3 =
        math.cos(latitude * 7 + longitude * 2 + time * 0.6) *
        0.25;

    return 1 + (wave1 + wave2 + wave3) * 0.105;
  }

  Offset project(
    double latitude,
    double longitude,
    double time,
    Size size,
  ) {
    final radius = 126.0 *
        deform(latitude, longitude, time);

    final x = radius *
        math.cos(latitude) *
        math.sin(longitude);

    final y = radius *
        math.sin(latitude);

    final z = radius *
        math.cos(latitude) *
        math.cos(longitude);

    final rotation = time * 0.24;
    final rotatedX = x * math.cos(rotation) -
        z * math.sin(rotation);

    final rotatedZ = x * math.sin(rotation) +
        z * math.cos(rotation);

    final perspective = 470 / (470 + rotatedZ);

    return Offset(
      size.width / 2 + rotatedX * perspective,
      size.height / 2 + y * perspective,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final time = progress * math.pi * 2 * speed;

    final glowPaint = Paint()
      ..color = color.withOpacity(0.10)
      ..maskFilter = const MaskFilter.blur(
        BlurStyle.normal,
        42,
      );

    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      105,
      glowPaint,
    );

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = color.withOpacity(0.58);

    final brightPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFFB4F5FF).withOpacity(0.58);

    // Curved wireframe lines around the organic orb.
    for (int lat = -7; lat <= 7; lat++) {
      final latitude = lat * 0.19;
      final path = Path();

      for (int step = 0; step <= 100; step++) {
        final longitude =
            step / 100 * math.pi * 2;

        final point = project(
          latitude,
          longitude,
          time,
          size,
        );

        if (step == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }

      canvas.drawPath(path, linePaint);
    }

    for (int lon = 0; lon < 24; lon++) {
      final longitude = lon * math.pi / 12;
      final path = Path();

      for (int step = 0; step <= 90; step++) {
        final latitude =
            -math.pi / 2 + step / 90 * math.pi;

        final point = project(
          latitude,
          longitude,
          time,
          size,
        );

        if (step == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }

      canvas.drawPath(path, linePaint);
    }

    // Fine luminous particles distributed over the mesh.
    final random = math.Random(23);

    for (int i = 0; i < 950; i++) {
      final latitude =
          (random.nextDouble() - 0.5) * math.pi;

      final longitude =
          random.nextDouble() * math.pi * 2;

      final point = project(
        latitude,
        longitude,
        time,
        size,
      );

      final pulse = 0.5 +
          0.5 * math.sin(time * 2 + i * 0.17);

      final particlePaint = Paint()
        ..color = (i % 7 == 0
                ? const Color(0xFFD38CFF)
                : color)
            .withOpacity(0.18 + pulse * 0.65);

      final radius = i % 9 == 0 ? 1.5 : 0.65;

      canvas.drawCircle(
        point,
        radius,
        particlePaint,
      );
    }

    // A few brighter strands give the mesh depth.
    for (int i = 0; i < 5; i++) {
      final latitude =
          math.sin(time + i * 1.3) * 0.65;

      final path = Path();

      for (int step = 0; step <= 100; step++) {
        final longitude =
            step / 100 * math.pi * 2;

        final point = project(
          latitude,
          longitude,
          time,
          size,
        );

        if (step == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }

      canvas.drawPath(path, brightPaint);
    }
  }

  @override
  bool shouldRepaint(covariant NovaOrbPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.state != state;
  }
}
