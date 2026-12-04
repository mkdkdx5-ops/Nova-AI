
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NovaApp());
}

enum NovaMode {
  idle,
  listening,
  thinking,
  speaking,
}

class NovaApp extends StatelessWidget {
  const NovaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'NOVA AI',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF02040A),
        fontFamily: 'Roboto',
        useMaterial3: true,
      ),
      home: const NovaHome(),
    );
  }
}

class NovaMessage {
  final String text;
  final bool isUser;
  final DateTime time;

  NovaMessage({
    required this.text,
    required this.isUser,
    required this.time,
  });
}

class NovaHome extends StatefulWidget {
  const NovaHome({super.key});

  @override
  State<NovaHome> createState() => _NovaHomeState();
}

class _NovaHomeState extends State<NovaHome>
    with TickerProviderStateMixin {
  final stt.SpeechToText speech = stt.SpeechToText();
  final FlutterTts tts = FlutterTts();
  final TextEditingController messageController =
      TextEditingController();
  final ScrollController scrollController =
      ScrollController();

  late AnimationController orbController;
  late AnimationController pulseController;

  NovaMode mode = NovaMode.idle;

  bool speechReady = false;
  bool isHindi = true;
  bool showChat = false;
  bool voiceReady = false;

  String status = 'SYSTEM ONLINE';
  String currentText = 'Your personal intelligence system';
  String selectedLanguage = 'hi-IN';

  List<NovaMessage> messages = [];

  static const platform = MethodChannel('nova/device');

  @override
  void initState() {
    super.initState();

    orbController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();

    pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    initializeAssistant();
  }

  Future<void> initializeAssistant() async {
    try {
      speechReady = await speech.initialize(
        onStatus: (value) {
          if (!mounted) return;

          if (value == 'notListening' &&
              mode == NovaMode.listening) {
            setMode(NovaMode.idle, 'SYSTEM ONLINE');
          }
        },
        onError: (error) {
          if (!mounted) return;

          setMode(NovaMode.idle, 'VOICE UNAVAILABLE');
        },
      );

      await tts.setLanguage('hi-IN');
      await tts.setSpeechRate(0.44);
      await tts.setPitch(1.0);
      await tts.awaitSpeakCompletion(true);

      await chooseNaturalVoice();

      voiceReady = true;

      if (mounted) setState(() {});
    } catch (e) {
      voiceReady = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> chooseNaturalVoice() async {
    try {
      final voices = await tts.getVoices;

      if (voices is! List) return;

      for (final voice in voices) {
        if (voice is! Map) continue;

        final name = (voice['name'] ?? '')
            .toString()
            .toLowerCase();

        final locale = (voice['locale'] ?? '')
            .toString();

        final isHindi = locale.startsWith('hi');
        final isEnglish = locale.startsWith('en');

        final soundsMale = name.contains('male') ||
            name.contains('man') ||
            name.contains('masculine');

        if ((isHindi && isHindi) ||
            (isEnglish && !isHindi)) {
          if (soundsMale) {
            await tts.setVoice({
              'name': voice['name'].toString(),
              'locale': locale,
            });
            return;
          }
        }
      }
    } catch (_) {
      // Keep the system's default voice.
    }
  }

  void setMode(NovaMode newMode, String newStatus) {
    if (!mounted) return;

    setState(() {
      mode = newMode;
      status = newStatus;
    });
  }

  Future<void> changeLanguage() async {
    isHindi = !isHindi;
    selectedLanguage = isHindi ? 'hi-IN' : 'en-US';

    await tts.setLanguage(selectedLanguage);

    if (mounted) {
      setState(() {
        currentText = isHindi
            ? 'आपका व्यक्तिगत AI सहायक'
            : 'Your personal intelligence system';
      });
    }
  }

  Future<void> startListening() async {
    if (!speechReady) {
      await initializeAssistant();
    }

    if (!speechReady) {
      setMode(NovaMode.idle, 'MICROPHONE UNAVAILABLE');
      return;
    }

    await tts.stop();

    setMode(NovaMode.listening, 'LISTENING TO YOU');

    setState(() {
      currentText = isHindi
          ? 'मैं सुन रहा हूँ...'
          : 'I am listening...';
    });

    await speech.listen(
      localeId: selectedLanguage,
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 4),
      onResult: (result) {
        if (!mounted) return;

        setState(() {
          currentText = result.recognizedWords;
        });

        if (result.finalResult &&
            result.recognizedWords.trim().isNotEmpty) {
          processMessage(result.recognizedWords);
        }
      },
    );
  }

  Future<void> stopListening() async {
    await speech.stop();
    setMode(NovaMode.idle, 'SYSTEM ONLINE');
  }

  Future<void> processMessage(String text) async {
    final command = text.trim();

    if (command.isEmpty) return;

    await speech.stop();
    await tts.stop();

    addMessage(command, true);

    setMode(NovaMode.thinking, 'PROCESSING');

    setState(() {
      currentText = isHindi
          ? 'आपकी बात समझ रहा हूँ...'
          : 'Understanding your request...';
    });

    await Future.delayed(
      const Duration(milliseconds: 650),
    );

    final answer = await getLocalResponse(command);

    addMessage(answer, false);
    await speakResponse(answer);
  }

  Future<String> getLocalResponse(String command) async {
    final text = command.toLowerCase();

    final now = DateTime.now();

    if (text.contains('hello') ||
        text.contains('hi nova') ||
        text.contains('नमस्ते') ||
        text.contains('हेलो')) {
      return isHindi
          ? 'नमस्ते! मैं NOVA हूँ। बताइए, मैं आपकी क्या मदद कर सकता हूँ?'
          : 'Hello! I am NOVA. How can I help you today?';
    }

    if (text.contains('your name') ||
        text.contains('तुम्हारा नाम')) {
      return isHindi
          ? 'मेरा नाम NOVA है। मैं आपका AI सहायक हूँ।'
          : 'My name is NOVA. I am your personal AI assistant.';
    }

    if (text.contains('time') ||
        text.contains('समय') ||
        text.contains('कितने बजे')) {
      final time =
          '${now.hour.toString().padLeft(2, '0')}:'
          '${now.minute.toString().padLeft(2, '0')}';

      return isHindi
          ? 'अभी समय $time है।'
          : 'The current time is $time.';
    }

    if (text.contains('date') ||
        text.contains('तारीख') ||
        text.contains('आज कौन सा दिन')) {
      final date =
          '${now.day}/${now.month}/${now.year}';

      return isHindi
          ? 'आज की तारीख $date है।'
          : 'Today is $date.';
    }

    if (text.contains('battery') ||
        text.contains('बैटरी')) {
      return isHindi
          ? 'बैटरी की जानकारी के लिए Android battery permission और native integration जोड़ना होगा।'
          : 'Battery information requires Android native integration.';
    }

    if (text.contains('thank') ||
        text.contains('धन्यवाद') ||
        text.contains('शुक्रिया')) {
      return isHindi
          ? 'आपका स्वागत है। मैं आपकी मदद के लिए तैयार हूँ।'
          : 'You are welcome. I am ready to help.';
    }

    if (text.contains('who are you') ||
        text.contains('तुम कौन हो')) {
      return isHindi
          ? 'मैं NOVA हूँ। एक personal assistant जिसे हम आपके फोन के लिए विकसित कर रहे हैं।'
          : 'I am NOVA, a personal assistant being developed for your phone.';
    }

    return isHindi
        ? 'मैंने आपकी बात सुनी: $command। इस सवाल का बुद्धिमान जवाब देने के लिए मेरे local AI brain को जोड़ना बाकी है।'
        : 'I heard you say: $command. My local AI brain still needs to be connected to answer this intelligently.';
  }

  Future<void> speakResponse(String answer) async {
    setMode(NovaMode.speaking, 'NOVA SPEAKING');

    setState(() {
      currentText = answer;
    });

    try {
      await tts.setLanguage(selectedLanguage);
      await tts.speak(answer);
    } catch (_) {
      // Keep the written response visible.
    }

    if (mounted) {
      setMode(NovaMode.idle, 'SYSTEM ONLINE');
    }
  }

  void addMessage(String text, bool isUser) {
    setState(() {
      messages.add(
        NovaMessage(
          text: text,
          isUser: isUser,
          time: DateTime.now(),
        ),
      );
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> sendText() async {
    final text = messageController.text.trim();

    if (text.isEmpty) return;

    messageController.clear();
    await processMessage(text);
  }

  Future<void> stopSpeaking() async {
    await tts.stop();
    setMode(NovaMode.idle, 'SYSTEM ONLINE');
  }

  Color get orbColor {
    switch (mode) {
      case NovaMode.listening:
        return const Color(0xFF00E5FF);
      case NovaMode.thinking:
        return const Color(0xFFA36BFF);
      case NovaMode.speaking:
        return const Color(0xFF438CFF);
      case NovaMode.idle:
        return const Color(0xFF16CFFF);
    }
  }

  String get modeName {
    switch (mode) {
      case NovaMode.listening:
        return 'LISTENING';
      case NovaMode.thinking:
        return 'THINKING';
      case NovaMode.speaking:
        return 'SPEAKING';
      case NovaMode.idle:
        return 'STANDBY';
    }
  }

  @override
  void dispose() {
    orbController.dispose();
    pulseController.dispose();
    messageController.dispose();
    scrollController.dispose();
    speech.stop();
    tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.1),
                  radius: 1.1,
                  colors: [
                    Color(0xFF101A30),
                    Color(0xFF050913),
                    Color(0xFF02040A),
                  ],
                ),
              ),
            ),
          ),

          Positioned.fill(
            child: CustomPaint(
              painter: BackgroundStars(),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                buildHeader(),

                Expanded(
                  child: showChat
                      ? buildChat()
                      : buildMainOrb(),
                ),

                buildBottomControls(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 5),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'N O V A',
                style: TextStyle(
                  fontSize: 21,
                  letterSpacing: 6,
                  fontWeight: FontWeight.w300,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFF36E7C1),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    status,
                    style: const TextStyle(
                      fontSize: 9,
                      letterSpacing: 2,
                      color: Color(0xFF91B9D0),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const Spacer(),

          IconButton(
            onPressed: changeLanguage,
            icon: const Icon(
              Icons.translate_rounded,
              color: Color(0xFF8ADFFF),
            ),
          ),

          IconButton(
            onPressed: () {
              setState(() {
                showChat = !showChat;
              });
            },
            icon: Icon(
              showChat
                  ? Icons.blur_on_rounded
                  : Icons.chat_bubble_outline_rounded,
              color: const Color(0xFF8ADFFF),
            ),
          ),

          IconButton(
            onPressed: () {
              showAboutDialog(
                context: context,
                applicationName: 'NOVA AI',
                applicationVersion: '3.0',
                applicationLegalese:
                    'Personal assistant interface',
              );
            },
            icon: const Icon(
              Icons.more_vert,
              color: Color(0xFF8ADFFF),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildMainOrb() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Spacer(),

        SizedBox(
          width: 360,
          height: 370,
          child: AnimatedBuilder(
            animation: Listenable.merge([
              orbController,
              pulseController,
            ]),
            builder: (context, child) {
              return CustomPaint(
                painter: NovaCorePainter(
                  progress: orbController.value,
                  pulse: pulseController.value,
                  color: orbColor,
                  mode: mode,
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 12),

        Text(
          modeName,
          style: TextStyle(
            color: orbColor,
            fontSize: 11,
            letterSpacing: 5,
            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 16),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 35),
          child: Text(
            currentText,
            maxLines: 3,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFC4D7E7),
              fontSize: 14,
              height: 1.6,
              fontWeight: FontWeight.w300,
            ),
          ),
        ),

        const Spacer(),
      ],
    );
  }

  Widget buildChat() {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: scrollController,
            padding: const EdgeInsets.all(18),
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final message = messages[index];

              return Align(
                alignment: message.isUser
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  constraints: const BoxConstraints(
                    maxWidth: 290,
                  ),
                  margin: const EdgeInsets.symmetric(
                    vertical: 7,
                  ),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: message.isUser
                        ? const Color(0xFF112B42)
                        : const Color(0xFF101525),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: message.isUser
                          ? const Color(0xFF226A8C)
                          : const Color(0xFF29314C),
                    ),
                  ),
                  child: Text(
                    message.text,
                    style: const TextStyle(
                      color: Color(0xFFE2F4FF),
                      height: 1.5,
                      fontSize: 14,
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        if (messages.isEmpty)
          const Padding(
            padding: EdgeInsets.all(25),
            child: Text(
              'Your conversation with NOVA will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF71899F),
              ),
            ),
          ),
      ],
    );
  }

  Widget buildBottomControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 5, 20, 20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0xFF101927),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: const Color(0xFF203D54),
                    ),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 18),
                      Expanded(
                        child: TextField(
                          controller: messageController,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                          decoration: InputDecoration(
                            hintText: isHindi
                                ? 'NOVA से कुछ पूछें...'
                                : 'Ask NOVA anything...',
                            hintStyle: const TextStyle(
                              color: Color(0xFF738A9D),
                              fontSize: 13,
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
                          color: Color(0xFF36D8FF),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () {
                  if (mode == NovaMode.listening) {
                    stopListening();
                  } else {
                    startListening();
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF0C1C2B),
                    border: Border.all(
                      color: orbColor,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: orbColor.withOpacity(0.28),
                        blurRadius: 28,
                        spreadRadius: 3,
                      ),
                    ],
                  ),
                  child: Icon(
                    mode == NovaMode.listening
                        ? Icons.stop_rounded
                        : Icons.mic_none_rounded,
                    color: orbColor,
                    size: 31,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 9),

          Text(
            mode == NovaMode.listening
                ? 'TAP TO STOP'
                : 'TAP TO SPEAK',
            style: const TextStyle(
              color: Color(0xFF7896AA),
              fontSize: 9,
              letterSpacing: 3,
            ),
          ),
        ],
      ),
    );
  }
}

class NovaCorePainter extends CustomPainter {
  final double progress;
  final double pulse;
  final Color color;
  final NovaMode mode;

  NovaCorePainter({
    required this.progress,
    required this.pulse,
    required this.color,
    required this.mode,
  });

  double get speed {
    switch (mode) {
      case NovaMode.listening:
        return 1.7;
      case NovaMode.thinking:
        return 2.1;
      case NovaMode.speaking:
        return 1.45;
      case NovaMode.idle:
        return 1.0;
    }
  }

  double distortion(double lat, double lon, double t) {
    final a = math.sin(lon * 3 + t) *
        math.cos(lat * 4 - t * 0.8);

    final b = math.sin(lon * 5 - lat * 2 + t * 1.4);

    final c = math.cos(lat * 7 + lon * 3 - t);

    return 1 + (a * 0.11) + (b * 0.045) + (c * 0.025);
  }

  Offset project(
    double lat,
    double lon,
    double t,
    Size size,
  ) {
    final r = 116 * distortion(lat, lon, t);

    final x = r * math.cos(lat) * math.sin(lon);
    final y = r * math.sin(lat);
    final z = r * math.cos(lat) * math.cos(lon);

    final rotation = t * 0.23;

    final rx = x * math.cos(rotation) -
        z * math.sin(rotation);

    final rz = x * math.sin(rotation) +
        z * math.cos(rotation);

    final perspective = 470 / (470 + rz);

    return Offset(
      size.width / 2 + rx * perspective,
      size.height / 2 + y * perspective,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress * math.pi * 2 * speed;

    final center = Offset(
      size.width / 2,
      size.height / 2,
    );

    final radius = 100 + pulse * 8;

    final outerGlow = Paint()
      ..color = color.withOpacity(0.12)
      ..maskFilter = const MaskFilter.blur(
        BlurStyle.normal,
        48,
      );

    canvas.drawCircle(center, radius, outerGlow);

    final innerGlow = Paint()
      ..color = const Color(0xFF7849FF).withOpacity(0.07)
      ..maskFilter = const MaskFilter.blur(
        BlurStyle.normal,
        30,
      );

    canvas.drawCircle(center, 65, innerGlow);

    final mesh = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = color.withOpacity(0.48);

    final brightMesh = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = const Color(0xFFB5EFFF).withOpacity(0.72);

    // Organic horizontal mesh lines.
    for (int i = -8; i <= 8; i++) {
      final lat = i * 0.17;
      final path = Path();

      for (int j = 0; j <= 110; j++) {
        final lon = j / 110 * math.pi * 2;
        final p = project(lat, lon, t, size);

        if (j == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }

      canvas.drawPath(path, mesh);
    }

    // Organic vertical mesh lines.
    for (int i = 0; i < 34; i++) {
      final lon = i * math.pi / 17;
      final path = Path();

      for (int j = 0; j <= 90; j++) {
        final lat = -math.pi / 2 +
            j / 90 * math.pi;

        final p = project(lat, lon, t, size);

        if (j == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }

      canvas.drawPath(path, mesh);
    }

    // Fine particles.
    final random = math.Random(2026);

    for (int i = 0; i < 1900; i++) {
      final lat =
          (random.nextDouble() - 0.5) * math.pi;

      final lon =
          random.nextDouble() * math.pi * 2;

      final p = project(lat, lon, t, size);

      final flicker = 0.5 +
          0.5 * math.sin(t * 2 + i * 0.21);

      final particleColor = i % 9 == 0
          ? const Color(0xFFCC82FF)
          : i % 5 == 0
              ? const Color(0xFF78EFFF)
              : color;

      final paint = Paint()
        ..color = particleColor.withOpacity(
          0.2 + flicker.abs() * 0.7,
        );

      canvas.drawCircle(
        p,
        i % 13 == 0 ? 1.35 : 0.65,
        paint,
      );
    }

    // Bright flowing energy strands.
    for (int i = 0; i < 7; i++) {
      final lat = math.sin(t + i * 1.1) * 0.75;
      final path = Path();

      for (int j = 0; j <= 100; j++) {
        final lon = j / 100 * math.pi * 2;
        final p = project(
          lat + math.sin(lon * 2 + t) * 0.08,
          lon,
          t,
          size,
        );

        if (j == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }

      canvas.drawPath(path, brightMesh);
    }
  }

  @override
  bool shouldRepaint(covariant NovaCorePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.pulse != pulse ||
        oldDelegate.color != color ||
        oldDelegate.mode != mode;
  }
}

class BackgroundStars extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(77);

    for (int i = 0; i < 110; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;

      final paint = Paint()
        ..color = const Color(0xFF8ACBFF).withOpacity(
          random.nextDouble() * 0.25,
        );

      canvas.drawCircle(
        Offset(x, y),
        random.nextDouble() * 1.1,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant BackgroundStars oldDelegate) {
    return false;
  }
}
