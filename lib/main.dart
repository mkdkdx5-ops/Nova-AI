
import 'dart:math' as math;
import 'package:flutter/material.dart';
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
      title: 'NOVA AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF03050B),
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

  final ScrollController chatController =
      ScrollController();

  late AnimationController ringController;
  late AnimationController pulseController;

  NovaMode mode = NovaMode.idle;

  bool speechReady = false;
  bool isHindi = true;
  bool showChat = false;
  bool isProcessing = false;

  double soundLevel = 0;

  String status = 'SYSTEM ONLINE';
  String currentText = 'Your personal AI assistant';
  String languageCode = 'hi-IN';

  final List<NovaMessage> messages = [];

  Color get activeColor {
    switch (mode) {
      case NovaMode.listening:
        return const Color(0xFF00E5FF);
      case NovaMode.thinking:
        return const Color(0xFFB77AFF);
      case NovaMode.speaking:
        return const Color(0xFF398DFF);
      case NovaMode.idle:
        return const Color(0xFF19CFFF);
    }
  }

  String get modeLabel {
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
  void initState() {
    super.initState();

    ringController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat();

    pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    initializeNova();
  }

  Future<void> initializeNova() async {
    try {
      speechReady = await speech.initialize(
        onStatus: (value) {
          if (!mounted) return;

          if (value == 'notListening' &&
              mode == NovaMode.listening &&
              !isProcessing) {
            setMode(NovaMode.idle, 'SYSTEM ONLINE');
          }
        },
        onError: (error) {
          if (!mounted) return;

          setMode(NovaMode.idle, 'VOICE ERROR');

          setState(() {
            currentText = 'Voice recognition is unavailable.';
          });
        },
      );

      await tts.setLanguage(languageCode);
      await tts.setSpeechRate(0.44);
      await tts.setPitch(1.0);
      await tts.awaitSpeakCompletion(true);

      await selectAvailableVoice();

      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          status = 'VOICE INITIALIZATION FAILED';
        });
      }
    }
  }

  Future<void> selectAvailableVoice() async {
    try {
      final voices = await tts.getVoices;

      if (voices is! List) return;

      for (final item in voices) {
        if (item is! Map) continue;

        final name = (item['name'] ?? '')
            .toString()
            .toLowerCase();

        final locale = (item['locale'] ?? '')
            .toString();

        final matchesLanguage =
            isHindi
                ? locale.toLowerCase().startsWith('hi')
                : locale.toLowerCase().startsWith('en');

        final soundsMale =
            name.contains('male') ||
            name.contains('man') ||
            name.contains('masculine');

        if (matchesLanguage && soundsMale) {
          await tts.setVoice({
            'name': item['name'].toString(),
            'locale': locale,
          });
          return;
        }
      }
    } catch (_) {
      // The device's default voice will be used.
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

    languageCode = isHindi ? 'hi-IN' : 'en-US';

    await tts.setLanguage(languageCode);
    await selectAvailableVoice();

    if (!mounted) return;

    setState(() {
      currentText = isHindi
          ? 'आपका व्यक्तिगत AI सहायक'
          : 'Your personal AI assistant';
    });
  }

  Future<void> startListening() async {
    if (mode == NovaMode.speaking) {
      await tts.stop();
    }

    if (!speechReady) {
      await initializeNova();
    }

    if (!speechReady) {
      setMode(NovaMode.idle, 'MICROPHONE UNAVAILABLE');
      return;
    }

    isProcessing = false;
    soundLevel = 0;

    setMode(NovaMode.listening, 'LISTENING TO YOU');

    setState(() {
      currentText = isHindi
          ? 'मैं सुन रहा हूँ...'
          : 'I am listening...';
    });

    try {
      await speech.listen(
        localeId: languageCode,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 4),
        onSoundLevel: (level) {
          if (!mounted) return;

          setState(() {
            soundLevel =
                ((level + 2) / 12).clamp(0.0, 1.0);
          });
        },
        onResult: (result) {
          if (!mounted) return;

          setState(() {
            currentText = result.recognizedWords;
          });

          if (result.finalResult &&
              result.recognizedWords.trim().isNotEmpty &&
              !isProcessing) {
            isProcessing = true;
            processMessage(result.recognizedWords);
          }
        },
      );
    } catch (_) {
      setMode(NovaMode.idle, 'VOICE ERROR');
    }
  }

  Future<void> stopListening() async {
    await speech.stop();

    isProcessing = false;
    soundLevel = 0;

    setMode(NovaMode.idle, 'SYSTEM ONLINE');
  }

  Future<void> processMessage(String input) async {
    final command = input.trim();

    if (command.isEmpty) return;

    isProcessing = true;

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
      const Duration(milliseconds: 500),
    );

    final answer = await getLocalAnswer(command);

    addMessage(answer, false);

    await speakAnswer(answer);

    isProcessing = false;
  }

  Future<String> getLocalAnswer(String command) async {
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
          ? 'मेरा नाम NOVA है। मैं आपका व्यक्तिगत सहायक हूँ।'
          : 'My name is NOVA. I am your personal assistant.';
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

    if (text.contains('day') ||
        text.contains('कौन सा दिन')) {
      const days = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];

      final day = days[now.weekday - 1];

      return isHindi
          ? 'आज $day है।'
          : 'Today is $day.';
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
          ? 'मैं NOVA हूँ, आपका व्यक्तिगत AI assistant।'
          : 'I am NOVA, your personal AI assistant.';
    }

    if (text.contains('open settings') ||
        text.contains('सेटिंग खोलो')) {
      return isHindi
          ? 'फोन की Settings खोलने के लिए Android native integration जोड़ना बाकी है।'
          : 'Android native integration is needed to open phone settings.';
    }

    if (text.contains('battery') ||
        text.contains('बैटरी')) {
      return isHindi
          ? 'बैटरी की जानकारी दिखाने के लिए Android integration जोड़ना होगा।'
          : 'Android integration is needed to read battery information.';
    }

    if (text.contains('stop') ||
        text.contains('चुप') ||
        text.contains('बंद करो')) {
      return isHindi
          ? 'ठीक है। मैं तैयार हूँ।'
          : 'Okay. I am ready.';
    }

    return isHindi
        ? 'मैंने आपकी बात सुनी: $command। इस सवाल का बेहतर जवाब देने के लिए NOVA के local AI model को जोड़ना बाकी है।'
        : 'I heard you say: $command. NOVA still needs its local AI model to answer this question intelligently.';
  }

  Future<void> speakAnswer(String answer) async {
    setMode(NovaMode.speaking, 'NOVA SPEAKING');

    setState(() {
      currentText = answer;
    });

    try {
      await tts.setLanguage(languageCode);
      await tts.speak(answer);
    } catch (_) {
      // Keep the text response visible.
    }

    if (mounted) {
      setMode(NovaMode.idle, 'SYSTEM ONLINE');
    }
  }

  Future<void> sendText() async {
    final text = messageController.text.trim();

    if (text.isEmpty || isProcessing) return;

    messageController.clear();

    await processMessage(text);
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
      if (chatController.hasClients) {
        chatController.animateTo(
          chatController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    ringController.dispose();
    pulseController.dispose();
    messageController.dispose();
    chatController.dispose();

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
                  center: Alignment(0, -0.15),
                  radius: 1.1,
                  colors: [
                    Color(0xFF111D32),
                    Color(0xFF070B15),
                    Color(0xFF02040A),
                  ],
                ),
              ),
            ),
          ),

          Positioned.fill(
            child: CustomPaint(
              painter: NovaBackgroundPainter(),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                buildHeader(),

                Expanded(
                  child: showChat
                      ? buildChat()
                      : buildVoiceScreen(),
                ),

                buildBottomPanel(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 17, 17, 8),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'N O V A',
                style: TextStyle(
                  fontSize: 22,
                  letterSpacing: 6,
                  fontWeight: FontWeight.w300,
                  color: Color(0xFFEAF8FF),
                ),
              ),

              const SizedBox(height: 5),

              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFF39E6B8),
                      shape: BoxShape.circle,
                    ),
                  ),

                  const SizedBox(width: 7),

                  Text(
                    status,
                    style: const TextStyle(
                      fontSize: 9,
                      letterSpacing: 2,
                      color: Color(0xFF8CB6CE),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const Spacer(),

          IconButton(
            tooltip: 'Change language',
            onPressed: changeLanguage,
            icon: const Icon(
              Icons.translate_rounded,
              color: Color(0xFF8DDBFF),
            ),
          ),

          IconButton(
            tooltip: 'Chat',
            onPressed: () {
              setState(() {
                showChat = !showChat;
              });
            },
            icon: Icon(
              showChat
                  ? Icons.graphic_eq_rounded
                  : Icons.chat_bubble_outline_rounded,
              color: const Color(0xFF8DDBFF),
            ),
          ),

          IconButton(
            tooltip: 'Information',
            onPressed: () {
              showAboutDialog(
                context: context,
                applicationName: 'NOVA AI',
                applicationVersion: '3.0',
                applicationLegalese:
                    'Personal voice assistant',
              );
            },
            icon: const Icon(
              Icons.more_vert,
              color: Color(0xFF8DDBFF),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildVoiceScreen() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Spacer(),

        SizedBox(
          width: 340,
          height: 340,
          child: AnimatedBuilder(
            animation: Listenable.merge([
              ringController,
              pulseController,
            ]),
            builder: (context, child) {
              return CustomPaint(
                painter: VoiceRingPainter(
                  progress: ringController.value,
                  pulse: pulseController.value,
                  soundLevel: soundLevel,
                  mode: mode,
                  color: activeColor,
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 18),

        Text(
          modeLabel,
          style: TextStyle(
            color: activeColor,
            fontSize: 11,
            letterSpacing: 5,
            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 19),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Text(
              currentText,
              key: ValueKey(currentText),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFC5D9E9),
                fontSize: 14,
                height: 1.6,
                fontWeight: FontWeight.w300,
              ),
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
          child: messages.isEmpty
              ? const Center(
                  child: Text(
                    'Your conversation with NOVA will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF8299AA),
                    ),
                  ),
                )
              : ListView.builder(
                  controller: chatController,
                  padding: const EdgeInsets.all(18),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final item = messages[index];

                    return Align(
                      alignment: item.isUser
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
                          color: item.isUser
                              ? const Color(0xFF102C43)
                              : const Color(0xFF121A2B),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: item.isUser
                                ? const Color(0xFF23668A)
                                : const Color(0xFF293B54),
                          ),
                        ),
                        child: Text(
                          item.text,
                          style: const TextStyle(
                            color: Color(0xFFE1F3FF),
                            height: 1.5,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget buildBottomPanel() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 5, 20, 20),
      child: Column(
        children: [
          Container(
            height: 53,
            decoration: BoxDecoration(
              color: const Color(0xFF0D1725),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: const Color(0xFF234056),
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
                  onPressed: isProcessing ? null : sendText,
                  icon: const Icon(
                    Icons.arrow_upward_rounded,
                    color: Color(0xFF35D8FF),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          GestureDetector(
            onTap: () {
              if (mode == NovaMode.listening) {
                stopListening();
              } else if (!isProcessing) {
                startListening();
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0C1B2A),
                border: Border.all(
                  color: activeColor,
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: activeColor.withOpacity(0.28),
                    blurRadius: 24,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Icon(
                mode == NovaMode.listening
                    ? Icons.stop_rounded
                    : Icons.mic_none_rounded,
                color: activeColor,
                size: 29,
              ),
            ),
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

class VoiceRingPainter extends CustomPainter {
  final double progress;
  final double pulse;
  final double soundLevel;
  final NovaMode mode;
  final Color color;

  VoiceRingPainter({
    required this.progress,
    required this.pulse,
    required this.soundLevel,
    required this.mode,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(
      size.width / 2,
      size.height / 2,
    );

    const count = 112;
    const innerRadius = 91.0;

    final listening = mode == NovaMode.listening;
    final speaking = mode == NovaMode.speaking;
    final thinking = mode == NovaMode.thinking;

    final level = soundLevel.clamp(0.0, 1.0);

    // Soft circular background glow.
    final glow = Paint()
      ..color = color.withOpacity(0.13)
      ..maskFilter = const MaskFilter.blur(
        BlurStyle.normal,
        28,
      );

    canvas.drawCircle(
      center,
      110 + pulse * 5,
      glow,
    );

    // Rotating circular equalizer bars.
    for (int i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2;

      final wave1 = math.sin(
        progress * math.pi * 2 * 2.2 + i * 0.32,
      );

      final wave2 = math.cos(
        progress * math.pi * 2 * 1.5 + i * 0.19,
      );

      double length;

      if (listening) {
        length = 5 +
            (level * 57) *
                (0.18 + wave1.abs() * 0.82);
      } else if (speaking) {
        length = 8 +
            (pulse * 35) *
                (0.25 + wave1.abs() * 0.75);
      } else if (thinking) {
        length = 5 +
            wave1.abs() * 23 +
            wave2.abs() * 7;
      } else {
        length = 4 +
            wave1.abs() * 9 +
            pulse * 3;
      }

      final start = Offset(
        center.dx + math.cos(angle) * innerRadius,
        center.dy + math.sin(angle) * innerRadius,
      );

      final endRadius = innerRadius + length;

      final end = Offset(
        center.dx + math.cos(angle) * endRadius,
        center.dy + math.sin(angle) * endRadius,
      );

      final barColor = i % 9 == 0
          ? const Color(0xFFB67AFF)
          : i % 5 == 0
              ? const Color(0xFF73EFFF)
              : color;

      final paint = Paint()
        ..color = barColor.withOpacity(0.88)
        ..strokeWidth = i % 4 == 0 ? 3.5 : 2.6
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(start, end, paint);
    }

    // Inner circular core.
    final centerPaint = Paint()
      ..color = const Color(0xFF071321);

    canvas.drawCircle(center, 79, centerPaint);

    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color.withOpacity(0.65);

    canvas.drawCircle(center, 79, border);

    final innerBorder = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = const Color(0xFF8D68FF).withOpacity(0.5);

    canvas.drawCircle(center, 68, innerBorder);

    // NOVA title.
    final title = TextPainter(
      text: const TextSpan(
        text: 'NOVA',
        style: TextStyle(
          color: Color(0xFFEAF8FF),
          fontSize: 25,
          letterSpacing: 5,
          fontWeight: FontWeight.w300,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    title.layout();

    title.paint(
      canvas,
      Offset(
        center.dx - title.width / 2,
        center.dy - 17,
      ),
    );

    // Core subtitle.
    final subtitle = TextPainter(
      text: TextSpan(
        text: thinking
            ? 'THINKING'
            : listening
                ? 'LISTENING'
                : speaking
                    ? 'SPEAKING'
                    : 'VOICE CORE',
        style: TextStyle(
          color: color,
          fontSize: 8,
          letterSpacing: 2.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    subtitle.layout();

    subtitle.paint(
      canvas,
      Offset(
        center.dx - subtitle.width / 2,
        center.dy + 15,
      ),
    );
  }

  @override
  bool shouldRepaint(
    covariant VoiceRingPainter oldDelegate,
  ) {
    return oldDelegate.progress != progress ||
        oldDelegate.pulse != pulse ||
        oldDelegate.soundLevel != soundLevel ||
        oldDelegate.mode != mode ||
        oldDelegate.color != color;
  }
}

class NovaBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(77);

    for (int i = 0; i < 125; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;

      final paint = Paint()
        ..color = const Color(0xFF8ACBFF).withOpacity(
          random.nextDouble() * 0.22,
        );

      canvas.drawCircle(
        Offset(x, y),
        random.nextDouble() * 1.1,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(
    covariant NovaBackgroundPainter oldDelegate,
  ) {
    return false;
  }
}
