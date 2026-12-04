
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NovaApp());
}

class NovaApp extends StatelessWidget {
  const NovaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'NOVA AI',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF03040A),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF39CFFF),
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
    with TickerProviderStateMixin {
  late AnimationController _orbController;
  late AnimationController _pulseController;

  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  final TextEditingController _input = TextEditingController();

  bool _available = false;
  bool _listening = false;
  bool _speaking = false;

  String _status = 'NOVA IS READY';
  String _recognizedText = '';
  String _response = 'Hello! I am NOVA. How can I help you?';

  @override
  void initState() {
    super.initState();

    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
      lowerBound: 0.85,
      upperBound: 1.12,
    )..repeat(reverse: true);

    _initializeVoice();
  }

  Future<void> _initializeVoice() async {
    _available = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (mounted) {
            setState(() {
              _listening = false;
            });
          }
        }
      },
      onError: (error) {
        if (mounted) {
          setState(() {
            _listening = false;
            _status = 'VOICE ERROR';
          });
        }
      },
    );

    await _tts.setLanguage('en-IN');
    await _tts.setSpeechRate(0.45);
    await _tts.setPitch(1.0);

    _tts.setStartHandler(() {
      if (mounted) {
        setState(() {
          _speaking = true;
          _status = 'NOVA IS SPEAKING';
        });
      }
    });

    _tts.setCompletionHandler(() {
      if (mounted) {
        setState(() {
          _speaking = false;
          _status = 'NOVA IS READY';
        });
      }
    });

    if (mounted) setState(() {});
  }

  Future<void> _startListening() async {
    if (!_available) {
      setState(() => _status = 'VOICE NOT AVAILABLE');
      return;
    }

    await _tts.stop();

    setState(() {
      _listening = true;
      _speaking = false;
      _recognizedText = '';
      _status = 'LISTENING...';
    });

    await _speech.listen(
      localeId: 'en_IN',
      onResult: (result) {
        if (mounted) {
          setState(() {
            _recognizedText = result.recognizedWords;
          });

          if (result.finalResult) {
            _processCommand(result.recognizedWords);
          }
        }
      },
    );
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    if (mounted) {
      setState(() {
        _listening = false;
        _status = 'NOVA IS READY';
      });
    }
  }

  Future<void> _processCommand(String command) async {
    if (command.trim().isEmpty) return;

    await _speech.stop();

    setState(() {
      _listening = false;
      _status = 'THINKING...';
      _recognizedText = command;
    });

    // Local command engine - basic commands
    final lower = command.toLowerCase();
    String answer;

    if (lower.contains('hello') || lower.contains('hi')) {
      answer = 'Hello! I am NOVA. How can I help you?';
    } else if (lower.contains('your name')) {
      answer = 'My name is NOVA, your personal mobile assistant.';
    } else if (lower.contains('time')) {
      final now = TimeOfDay.now();
      answer = 'The time is ${now.format(context)}.';
    } else if (lower.contains('youtube')) {
      answer = 'Opening YouTube.';
      await _openApp('com.google.android.youtube');
    } else if (lower.contains('calculator')) {
      answer = 'Please open your calculator from the phone apps.';
    } else if (lower.contains('stop')) {
      answer = 'Okay. I am ready.';
    } else {
      answer = 'I heard you say: $command. My advanced local AI brain is not connected yet.';
    }

    if (!mounted) return;

    setState(() {
      _response = answer;
      _status = 'NOVA IS READY';
    });

    await _speak(answer);
  }

  Future<void> _openApp(String packageName) async {
    const channel = MethodChannel('nova/device');
    try {
      await channel.invokeMethod('openApp', {
        'packageName': packageName,
      });
    } on PlatformException {
      // Native Android integration will be added separately.
    } on MissingPluginException {
      // Available after Kotlin integration is added.
    }
  }

  Future<void> _speak(String text) async {
    await _tts.stop();
    await _tts.speak(text);
  }

  Future<void> _sendText() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;

    _input.clear();
    await _processCommand(text);
  }

  @override
  void dispose() {
    _orbController.dispose();
    _pulseController.dispose();
    _input.dispose();
    _speech.stop();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, -0.1),
                    radius: 1.1,
                    colors: [
                      Color(0xFF10152C),
                      Color(0xFF060914),
                      Color(0xFF020308),
                    ],
                  ),
                ),
              ),
            ),

            Column(
              children: [
                _header(),

                const SizedBox(height: 12),

                Expanded(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([
                      _orbController,
                      _pulseController,
                    ]),
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _listening
                            ? _pulseController.value
                            : 1.0,
                        child: CustomPaint(
                          painter: NovaOrbPainter(
                            progress: _orbController.value,
                            intensity: _speaking
                                ? 1.0
                                : _listening
                                    ? 0.9
                                    : 0.55,
                          ),
                          child: const SizedBox(
                            width: double.infinity,
                            height: double.infinity,
                          ),
                        ),
                      );
                    },
                  ),
                ),

                Text(
                  _status,
                  style: const TextStyle(
                    color: Color(0xFF73DFFF),
                    fontSize: 12,
                    letterSpacing: 4,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 14),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 25),
                  child: Text(
                    _recognizedText.isNotEmpty
                        ? _recognizedText
                        : _response,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                _voiceButton(),

                const SizedBox(height: 24),

                _messageBox(),

                const SizedBox(height: 12),

                _bottomNavigation(),

                const SizedBox(height: 12),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'N O V A',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 5,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'PERSONAL AI SYSTEM',
                style: TextStyle(
                  fontSize: 9,
                  color: Color(0xFF62CFFF),
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
          IconButton(
            onPressed: () {
              showAboutDialog(
                context: context,
                applicationName: 'NOVA AI',
                applicationVersion: '2.0',
                applicationLegalese: 'Personal Mobile AI',
              );
            },
            icon: const Icon(
              Icons.settings_outlined,
              color: Color(0xFF91DFFF),
              size: 27,
            ),
          ),
        ],
      ),
    );
  }

  Widget _voiceButton() {
    return GestureDetector(
      onTap: _listening ? _stopListening : _startListening,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF0C1C30),
          border: Border.all(
            color: _listening
                ? const Color(0xFFB06BFF)
                : const Color(0xFF36CFFF),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: _listening
                  ? const Color(0xFFB06BFF).withOpacity(0.4)
                  : const Color(0xFF36CFFF).withOpacity(0.3),
              blurRadius: 24,
              spreadRadius: 4,
            ),
          ],
        ),
        child: Icon(
          _listening ? Icons.stop : Icons.mic_none,
          size: 32,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _messageBox() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF101827).withOpacity(0.9),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: const Color(0xFF28516C),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.chat_bubble_outline,
              color: Color(0xFF72CFFF),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _input,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                ),
                decoration: const InputDecoration(
                  hintText: 'Talk to NOVA...',
                  hintStyle: TextStyle(color: Colors.white38),
                  border: InputBorder.none,
                ),
                onSubmitted: (_) => _sendText(),
              ),
            ),
            IconButton(
              onPressed: _sendText,
              icon: const Icon(
                Icons.send_rounded,
                color: Color(0xFF52D8FF),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomNavigation() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(Icons.home_rounded, 'HOME', true),
          _navItem(Icons.apps_rounded, 'APPS', false),
          _navItem(Icons.history_rounded, 'HISTORY', false),
          _navItem(Icons.settings_rounded, 'SETTINGS', false),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, String title, bool selected) {
    return Column(
      children: [
        Icon(
          icon,
          size: 22,
          color: selected
              ? const Color(0xFF52D8FF)
              : Colors.white38,
        ),
        const SizedBox(height: 5),
        Text(
          title,
          style: TextStyle(
            fontSize: 8,
            letterSpacing: 1,
            color: selected
                ? const Color(0xFF52D8FF)
                : Colors.white38,
          ),
        ),
      ],
    );
  }
}

// --------------------------------------------------
// NOVA 3D-STYLE PARTICLE WIREFRAME CORE
// --------------------------------------------------

class NovaOrbPainter extends CustomPainter {
  final double progress;
  final double intensity;

  NovaOrbPainter({
    required this.progress,
    required this.intensity,
  });

  final Random random = Random(42);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width * 0.43, size.height * 0.39);

    final nodes = <Offset>[];
    final depth = <double>[];

    const rows = 17;
    const columns = 30;

    final rotation = progress * pi * 2;

    // Create a distorted 3D particle mesh.
    for (int i = 0; i <= rows; i++) {
      final latitude = -pi / 2 + pi * i / rows;

      for (int j = 0; j < columns; j++) {
        final longitude = 2 * pi * j / columns;

        final wave = sin(longitude * 3 + rotation * 2) *
                cos(latitude * 4 + rotation) *
                0.09 +
            sin(longitude * 5 - rotation) * 0.035;

        final distortion = 1 + wave * intensity;

        final x = radius *
            cos(latitude) *
            cos(longitude + rotation * 0.35) *
            distortion;

        final y = radius *
            sin(latitude) *
            distortion;

        final z = radius *
            cos(latitude) *
            sin(longitude + rotation * 0.35) *
            distortion;

        final perspective = 1 / (1.7 - z / (radius * 3));

        nodes.add(
          Offset(
            center.dx + x * perspective,
            center.dy + y * perspective,
          ),
        );

        depth.add(z / radius);
      }
    }

    // Outer soft energy glow.
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF327DFF).withOpacity(0.12),
          const Color(0xFF903CFF).withOpacity(0.09),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(center: center, radius: radius * 1.45),
      );

    canvas.drawCircle(center, radius * 1.45, glowPaint);

    // Mesh lines.
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65;

    for (int i = 0; i <= rows; i++) {
      for (int j = 0; j < columns; j++) {
        final index = i * columns + j;
        final next = i * columns + (j + 1) % columns;

        linePaint.color = Color.lerp(
          const Color(0xFF36DFFF),
          const Color(0xFFA05CFF),
          (depth[index] + 1) / 2,
        )!.withOpacity(
          0.20 + (depth[index] + 1) * 0.18,
        );

        canvas.drawLine(nodes[index], nodes[next], linePaint);

        if (i < rows) {
          final below = (i + 1) * columns + j;

          linePaint.color = const Color(0xFF68BFFF)
              .withOpacity(0.25 + (depth[index] + 1) * 0.12);

          canvas.drawLine(nodes[index], nodes[below], linePaint);
        }
      }
    }

    // Glowing particles.
    for (int i = 0; i < nodes.length; i++) {
      final opacity = (0.35 + (depth[i] + 1) * 0.28)
          .clamp(0.0, 1.0);

      final particlePaint = Paint()
        ..color = Color.lerp(
          const Color(0xFF48E7FF),
          const Color(0xFFB56CFF),
          (depth[i] + 1) / 2,
        )!.withOpacity(opacity)
        ..maskFilter = const MaskFilter.blur(
          BlurStyle.normal,
          1.5,
        );

      canvas.drawCircle(
        nodes[i],
        depth[i] > 0 ? 1.5 : 0.8,
        particlePaint,
      );
    }

    // Floating energy particles around the core.
    for (int i = 0; i < 65; i++) {
      final angle = i * 2.399 + rotation;
      final distance = radius * (1.1 + (i % 9) * 0.055);

      final x = center.dx + cos(angle) * distance;
      final y = center.dy +
          sin(angle * 1.4 + rotation) * distance * 0.7;

      final paint = Paint()
        ..color = (i % 3 == 0
                ? const Color(0xFFBD78FF)
                : const Color(0xFF50DFFF))
            .withOpacity(0.25 + (i % 5) * 0.12)
        ..maskFilter = const MaskFilter.blur(
          BlurStyle.normal,
          2,
        );

      canvas.drawCircle(
        Offset(x, y),
        1.0 + (i % 3) * 0.45,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant NovaOrbPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.intensity != intensity;
  }
}
