import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/lesson_repository.dart';
import '../models/lesson.dart';
import '../models/saved_words.dart';
import '../models/vocabulary.dart';
import '../services/progress_service.dart';
import '../services/saved_words_service.dart';
import '../services/settings_service.dart';
import '../services/tts_service.dart';
import '../theme/app_colors.dart';

// --------------------------------------------------
// LESSON FLOW STAGES
// --------------------------------------------------

enum _Stage { warmUp, teach, guided, quiz, review, summary }

enum _HapticKind { selection, light, medium, heavy }

class LessonScreen extends StatefulWidget {
  final String lessonId;

  const LessonScreen({super.key, required this.lessonId});

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen>
    with TickerProviderStateMixin {
  // --------------------------------------------------
  // STATE
  // --------------------------------------------------

  late Future<Lesson> _lessonFuture;

  _Stage _stage = _Stage.warmUp;
  int _currentIndex = 0;
  String? _nextLessonId;

  // Quiz
  int? _selectedAnswer;
  bool _answered = false;
  List<String> _quizOptions = [];
  int _correctIndex = -1;
  final List<int> _wrongIndices = [];

  // Gamification
  int _streak = 0;
  int _bestStreak = 0;
  int _xp = 0;
  int _hearts = 3;
  int _correctCount = 0;
  int _totalQuizzes = 0;
  int _comboMultiplier = 1;

  // TTS
  bool _speaking = false;

  // Card flip
  bool _cardFlipped = false;
  late final AnimationController _flipController;

  // Confetti
  late final AnimationController _confettiController;
  final List<_ConfettiParticle> _particles = [];

  // Pulse
  late final AnimationController _pulseController;

  // Matching game
  int? _selectedSpanishIndex;
  int? _selectedEnglishIndex;
  Set<int> _matchedPairs = {};

  // Warm-up
  int _warmUpIndex = 0;

  // --------------------------------------------------
  // SETTINGS / HAPTICS / AUTOPLAY HELPERS
  // --------------------------------------------------

  SettingsService get _settings => context.read<SettingsService>();

  void _haptic(_HapticKind kind) {
    if (!mounted) return;
    if (!_settings.haptics) return;
    switch (kind) {
      case _HapticKind.selection:
        HapticFeedback.selectionClick();
      case _HapticKind.light:
        HapticFeedback.lightImpact();
      case _HapticKind.medium:
        HapticFeedback.mediumImpact();
      case _HapticKind.heavy:
        HapticFeedback.heavyImpact();
    }
  }

  /// Auto-play the word if the user enabled autoplay.
  /// No-op while another utterance is already playing.
  void _maybeAutoPlay(Vocabulary vocab) {
    if (!mounted) return;
    if (_speaking) return;
    if (!_settings.autoPlay) return;
    _speak(vocab);
  }

  /// Vocabulary slice used for the graded quiz, capped by the
  /// "questions per session" setting.
  List<Vocabulary> _quizVocabulary(Lesson lesson) {
    final cap = _settings.questionsPerSession;
    if (cap <= 0 || cap >= lesson.vocabulary.length) {
      return lesson.vocabulary;
    }
    return lesson.vocabulary.take(cap).toList();
  }

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..addListener(() => setState(() {}));

    _lessonFuture = _loadLesson();
  }

  @override
  void didUpdateWidget(covariant LessonScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.lessonId != widget.lessonId) {
      _stage = _Stage.warmUp;
      _currentIndex = 0;
      _nextLessonId = null;
      _selectedAnswer = null;
      _answered = false;
      _quizOptions = [];
      _correctIndex = -1;
      _wrongIndices.clear();
      _streak = 0;
      _bestStreak = 0;
      _xp = 0;
      _hearts = 3;
      _correctCount = 0;
      _totalQuizzes = 0;
      _comboMultiplier = 1;
      _speaking = false;
      _cardFlipped = false;
      _selectedSpanishIndex = null;
      _selectedEnglishIndex = null;
      _matchedPairs.clear();
      _warmUpIndex = 0;

      _flipController.reset();
      _confettiController.reset();
      _pulseController.stop();
      _particles.clear();

      _lessonFuture = _loadLesson();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _flipController.dispose();
    _confettiController.dispose();
    TtsService.instance.stop();
    super.dispose();
  }

  // --------------------------------------------------
  // DATA
  // --------------------------------------------------

  Future<Lesson> _loadLesson() async {
    final repository = LessonRepository();
    final lesson = await repository.loadLessonById(widget.lessonId);
    if (lesson == null) {
      throw Exception('Lesson "${widget.lessonId}" was not found.');
    }
    _resolveNextLessonId();
    if (lesson.vocabulary.isNotEmpty) {
      _prepareQuiz(lesson.vocabulary[0], lesson);
    }
    return lesson;
  }

  Future<void> _resolveNextLessonId() async {
    try {
      final id = await LessonRepository().nextLessonId(widget.lessonId);
      if (!mounted) return;
      setState(() => _nextLessonId = id);
    } catch (e) {
      debugPrint('Could not resolve next lesson: $e');
    }
  }

  void _prepareQuiz(Vocabulary vocab, Lesson lesson) {
    final pool = _quizVocabulary(lesson);
    final distractors = pool
        .where((v) => v.spanish != vocab.spanish)
        .map((v) => v.english)
        .where((word) => word != vocab.english)
        .toSet()
        .toList()
      ..shuffle();

    _quizOptions = [vocab.english, ...distractors.take(3)]..shuffle(Random());
    _correctIndex = _quizOptions.indexOf(vocab.english);
  }

  // --------------------------------------------------
  // STAGE HELPERS
  // --------------------------------------------------

  void _goToStage(_Stage stage, {Lesson? lesson}) {
    setState(() {
      _stage = stage;
      _selectedAnswer = null;
      _answered = false;
      _cardFlipped = false;
      _flipController.reset();

      if (stage == _Stage.quiz && lesson != null) {
        _currentIndex = 0;
        _streak = 0;
        _comboMultiplier = 1;
        final quizVocab = _quizVocabulary(lesson);
        if (quizVocab.isNotEmpty) {
          _prepareQuiz(quizVocab[0], lesson);
        }
      }
      if (stage == _Stage.teach) _currentIndex = 0;
    });
    _haptic(_HapticKind.selection);

    // Kick off autoplay for the first word of the new stage.
    if (lesson != null && _settings.autoPlay) {
      if (stage == _Stage.teach && lesson.vocabulary.isNotEmpty) {
        _maybeAutoPlay(lesson.vocabulary[_currentIndex]);
      } else if (stage == _Stage.quiz) {
        final quizVocab = _quizVocabulary(lesson);
        if (quizVocab.isNotEmpty) _maybeAutoPlay(quizVocab[0]);
      }
    }
  }

  void _advance() {
    switch (_stage) {
      case _Stage.warmUp:
        if (_warmUpIndex < 2) {
          setState(() => _warmUpIndex++);
        } else {
          _goToStage(_Stage.teach);
        }
        break;
      case _Stage.teach:
        _goToStage(_Stage.guided);
        break;
      case _Stage.guided:
        break;
      case _Stage.quiz:
        _goToStage(_Stage.review);
        break;
      case _Stage.review:
        _goToStage(_Stage.summary);
        break;
      case _Stage.summary:
        break;
    }
  }

  // --------------------------------------------------
  // SAVED WORDS
  // --------------------------------------------------

  Future<void> _toggleSaved(Lesson lesson, Vocabulary vocab) async {
    final service = context.read<SavedWordsService>();
    final word = SavedWord(
      vocabulary: vocab,
      lessonId: lesson.id,
      lessonTitle: lesson.title,
      savedAt: DateTime.now(),
    );
    final nowSaved = await service.toggle(word);
    if (!mounted) return;

    _haptic(_HapticKind.selection);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            nowSaved
                ? 'Saved "${vocab.spanish}" to your words.'
                : 'Removed "${vocab.spanish}" from saved words.',
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1400),
          backgroundColor: AppColors.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  // --------------------------------------------------
  // CONFETTI
  // --------------------------------------------------

  void _fireConfetti({int count = 40}) {
    final rng = Random();
    _particles.clear();
    for (var i = 0; i < count; i++) {
      _particles.add(_ConfettiParticle(
        x: rng.nextDouble(),
        y: 0.1 + rng.nextDouble() * 0.15,
        vx: (rng.nextDouble() - 0.5) * 0.9,
        vy: -0.6 - rng.nextDouble() * 0.8,
        color: [
          AppColors.accent,
          AppColors.violet,
          AppColors.pink,
          AppColors.mint,
          AppColors.amber,
        ][rng.nextInt(5)],
        size: 6 + rng.nextDouble() * 8,
        rotation: rng.nextDouble() * pi * 2,
        rotationSpeed: (rng.nextDouble() - 0.5) * 10,
        shape: rng.nextInt(3),
      ));
    }
    _confettiController.forward(from: 0);
  }

  void _celebrate() {
    _fireConfetti(count: 60);
    _haptic(_HapticKind.heavy);
  }

  // --------------------------------------------------
  // TTS — driven by SettingsService
  // --------------------------------------------------

  Future<void> _speak(Vocabulary vocab) async {
    if (_speaking) {
      await TtsService.instance.stop();
      if (mounted) {
        setState(() => _speaking = false);
        _pulseController.stop();
      }
      return;
    }

    if (mounted) {
      setState(() => _speaking = true);
      _pulseController.repeat(reverse: true);
    }

    final settings = _settings;
    // Prefer the user's global locale. Fall back to the word's
    // own locale only if the setting is empty (shouldn't happen,
    // but safe against a misconfigured service).
    final locale = settings.ttsLocale.isNotEmpty
        ? settings.ttsLocale
        : (vocab.ttsLocale ?? 'es-ES');

    try {
      await TtsService.instance.speak(
        text: vocab.ttsText ?? vocab.spanish,
        locale: locale,
        speechRate: settings.speechRate,
        pitch: settings.pitch,
        volume: 1.0,
      );
    } finally {
      if (mounted) {
        setState(() => _speaking = false);
        _pulseController.stop();
      }
    }
  }

  // --------------------------------------------------
  // QUIZ LOGIC
  // --------------------------------------------------

  void _selectAnswer(int index, Vocabulary vocab) {
    if (_answered) return;
    final isCorrect = index == _correctIndex;

    setState(() {
      _selectedAnswer = index;
      _answered = true;
      _totalQuizzes++;

      if (isCorrect) {
        _correctCount++;
        _streak++;
        _bestStreak = max(_bestStreak, _streak);
        _comboMultiplier = 1 + (_streak ~/ 3);
        _xp += (10 * _comboMultiplier);
        _haptic(_HapticKind.medium);
        _fireConfetti(count: 25 + _streak * 4);
      } else {
        _streak = 0;
        _comboMultiplier = 1;
        _hearts = max(0, _hearts - 1);
        _wrongIndices.add(_currentIndex);
        _haptic(_HapticKind.heavy);
      }
    });
  }

  void _nextQuizOrAdvance(Lesson lesson) {
    final quizVocab = _quizVocabulary(lesson);
    if (_currentIndex < quizVocab.length - 1) {
      setState(() {
        _currentIndex++;
        _selectedAnswer = null;
        _answered = false;
        _prepareQuiz(quizVocab[_currentIndex], lesson);
      });
      _maybeAutoPlay(quizVocab[_currentIndex]);
    } else {
      _goToStage(_Stage.review);
    }
  }

  // --------------------------------------------------
  // RESET FOR PRACTICE AGAIN
  // --------------------------------------------------

  void _resetForPractice() {
    setState(() {
      _stage = _Stage.teach;
      _currentIndex = 0;
      _selectedAnswer = null;
      _answered = false;
      _hearts = 3;
      _streak = 0;
      _bestStreak = 0;
      _xp = 0;
      _correctCount = 0;
      _totalQuizzes = 0;
      _comboMultiplier = 1;
      _wrongIndices.clear();
      _matchedPairs.clear();
      _selectedSpanishIndex = null;
      _selectedEnglishIndex = null;
      _warmUpIndex = 0;
      _cardFlipped = false;
      _flipController.reset();
    });
  }

  // --------------------------------------------------
  // BUILD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Watch both services so the UI reacts to settings changes
    // and bookmark toggles without an external rebuild.
    context.watch<SavedWordsService>();
    context.watch<SettingsService>();

    return FutureBuilder<Lesson>(
      future: _lessonFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildShell(
            child: const Center(
              child: CircularProgressIndicator(color: AppColors.accent),
            ),
          );
        }
        if (snapshot.hasError) return _buildError(snapshot.error);
        if (!snapshot.hasData) {
          return _buildShell(
            child: const Center(child: Text('Lesson not found.')),
          );
        }

        final lesson = snapshot.data!;
        if (lesson.vocabulary.isEmpty) return _buildEmpty(lesson);

        return _buildShell(
          showClose: true,
          child: Stack(
            children: [
              _buildStageBody(lesson),
              _buildConfettiOverlay(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildShell({required Widget child, bool showClose = false}) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(showClose: showClose),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar({required bool showClose}) {
    final stageLabel = switch (_stage) {
      _Stage.warmUp => 'Warm up',
      _Stage.teach => 'Learn',
      _Stage.guided => 'Practice',
      _Stage.quiz => 'Quiz',
      _Stage.review => 'Review',
      _Stage.summary => 'Summary',
    };

    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.surface.withOpacity(0.86),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          _CircleIconButton(
            icon: Icons.close_rounded,
            tooltip: 'Close lesson',
            onTap: showClose
                ? () async {
                    await TtsService.instance.stop();
                    if (mounted) context.pop();
                  }
                : null,
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              stageLabel.toUpperCase(),
              style: const TextStyle(
                color: AppColors.accent,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (_stage == _Stage.quiz || _stage == _Stage.summary)
            _StatPill(
              icon: Icons.bolt_rounded,
              value: '$_xp XP',
              color: AppColors.amber,
              bg: AppColors.amberSoft,
            ),
          if (_streak > 0 && _stage == _Stage.quiz) ...[
            const SizedBox(width: 6),
            _StatPill(
              icon: Icons.local_fire_department_rounded,
              value: '$_streak${_comboMultiplier > 1 ? ' x$_comboMultiplier' : ''}',
              color: AppColors.pink,
              bg: const Color(0xFFFDE7F1),
            ),
          ],
          const Spacer(),
          if (_stage == _Stage.quiz)
            Row(
              children: List.generate(3, (i) {
                final filled = i < _hearts;
                return Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: AnimatedScale(
                    scale: filled ? 1.0 : 0.85,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      filled
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: filled
                          ? AppColors.danger
                          : AppColors.muted.withOpacity(0.5),
                      size: 20,
                    ),
                  ),
                );
              }),
            ),
          const SizedBox(width: 8),
          _CircleIconButton(
            icon: Icons.home_rounded,
            tooltip: 'Back to home',
            onTap: () => context.pop(),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // STAGE ROUTER
  // --------------------------------------------------

  Widget _buildStageBody(Lesson lesson) {
    return switch (_stage) {
      _Stage.warmUp => _buildWarmUp(lesson),
      _Stage.teach => _buildTeach(lesson),
      _Stage.guided => _buildGuided(lesson),
      _Stage.quiz => _buildQuiz(lesson),
      _Stage.review => _buildReview(lesson),
      _Stage.summary => _buildSummary(lesson),
    };
  }

  // --------------------------------------------------
  // STAGE 1: WARM-UP
  // --------------------------------------------------

  Widget _buildWarmUp(Lesson lesson) {
    final prompts = [
      (
        icon: Icons.wb_sunny_rounded,
        title: 'Welcome to "${lesson.title}"',
        body:
            'Today we will learn ${lesson.vocabulary.length} new Spanish words. '
            'We will start by looking at each word, then practice matching them, '
            'and finish with a short quiz.',
      ),
      (
        icon: Icons.lightbulb_rounded,
        title: 'How to learn a word',
        body:
            '1. See the Spanish word and hear it spoken.\n'
            '2. Flip the card to reveal the English meaning.\n'
            '3. Practice matching Spanish to English.\n'
            '4. Test yourself with a quiz.\n\n'
            'Active recall is the fastest way to remember.',
      ),
      (
        icon: Icons.flag_rounded,
        title: 'Your goal',
        body:
            'Aim for at least ${(_settings.passThreshold * 100).round()}% accuracy on the quiz to pass. '
            'You earn XP for every correct answer. Wrong answers cost a heart.',
      ),
    ];

    final p = prompts[_warmUpIndex.clamp(0, prompts.length - 1)];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: _Entrance(
            key: ValueKey('warmup-$_warmUpIndex'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppColors.radius),
                    border: Border.all(color: AppColors.line),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 44,
                        width: 44,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: AppColors.accentSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(p.icon, color: AppColors.accent, size: 22),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        p.title,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        p.body,
                        style: const TextStyle(
                          color: AppColors.inkSoft,
                          fontSize: 14,
                          height: 1.55,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: _GradientButton(
                    label: _warmUpIndex < 2 ? 'Continue' : 'Start learning',
                    icon: Icons.arrow_forward_rounded,
                    onTap: _advance,
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    '${_warmUpIndex + 1} of 3',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // STAGE 2: TEACH
  // --------------------------------------------------

  Widget _buildTeach(Lesson lesson) {
    final vocab = lesson.vocabulary[_currentIndex];
    final isLast = _currentIndex == lesson.vocabulary.length - 1;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildProgressHeader(
                lesson,
                (_currentIndex + 1) / lesson.vocabulary.length,
              ),
              const SizedBox(height: 20),
              _Entrance(
                key: ValueKey('teach-${vocab.spanish}-$_currentIndex'),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () {
                        if (_cardFlipped) {
                          _flipController.reverse();
                        } else {
                          _flipController.forward();
                          _haptic(_HapticKind.selection);
                        }
                        setState(() => _cardFlipped = !_cardFlipped);
                      },
                      child: AnimatedBuilder(
                        animation: _flipController,
                        builder: (_, __) {
                          final angle = _flipController.value * pi;
                          final showFront = angle < pi / 2;
                          return Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..setEntry(3, 2, 0.001)
                              ..rotateY(angle),
                            child: showFront
                                ? _buildCardFront(lesson, vocab)
                                : Transform(
                                    alignment: Alignment.center,
                                    transform: Matrix4.identity()
                                      ..rotateY(pi),
                                    child: _buildCardBack(vocab),
                                  ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.touch_app_rounded,
                          size: 14,
                          color: AppColors.muted.withOpacity(0.7),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _cardFlipped
                              ? 'Tap to see Spanish again'
                              : 'Tap card to reveal meaning',
                          style: TextStyle(
                            color: AppColors.muted.withOpacity(0.8),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _TeacherNote(
                      text:
                          'Teacher\'s note: "${vocab.spanish}" means "${vocab.english}". '
                          '${vocab.pronunciation != null ? 'Pronounced "${vocab.pronunciation}". ' : ''}'
                          'Say it aloud three times before continuing.',
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: _GradientButton(
                        label: isLast ? 'Continue to practice' : 'Next word',
                        icon: Icons.arrow_forward_rounded,
                        onTap: () {
                          if (isLast) {
                            _goToStage(_Stage.guided);
                          } else {
                            setState(() {
                              _currentIndex++;
                              _cardFlipped = false;
                              _flipController.reset();
                            });
                            _haptic(_HapticKind.light);
                            _maybeAutoPlay(lesson.vocabulary[_currentIndex]);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardFront(Lesson lesson, Vocabulary vocab) {
    final saved =
        context.watch<SavedWordsService>().isSaved(lesson.id, vocab.spanish);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
        ),
        borderRadius: BorderRadius.circular(AppColors.radius),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withOpacity(0.28),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                height: 6,
                width: 6,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'NEW WORD',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  vocab.spanish,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.4,
                    height: 1.1,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              _PlayButton(
                speaking: _speaking,
                pulse: _pulseController,
                onTap: () => _speak(vocab),
                inverted: true,
              ),
              const SizedBox(width: 8),
              _BookmarkButton(
                saved: saved,
                inverted: true,
                onTap: () => _toggleSaved(lesson, vocab),
              ),
            ],
          ),
          if (vocab.pronunciation != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.16),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.25)),
              ),
              child: Text(
                vocab.pronunciation!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.visibility_off_rounded,
                    color: Colors.white, size: 14),
                SizedBox(width: 6),
                Text(
                  'Meaning hidden',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardBack(Vocabulary vocab) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.radius),
        border: Border.all(color: AppColors.line),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          Container(
            height: 6,
            width: 6,
            decoration: const BoxDecoration(
              color: AppColors.mint,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'MEANING',
            style: TextStyle(
              color: AppColors.mint,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            vocab.english,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.0,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 20),
          Container(height: 1, width: 60, color: AppColors.line),
          const SizedBox(height: 16),
          Text(
            vocab.spanish,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // STAGE 3: GUIDED PRACTICE
  // --------------------------------------------------

  Widget _buildGuided(Lesson lesson) {
    final vocab = lesson.vocabulary;
    final spanishItems = List.generate(vocab.length, (i) => i)..shuffle(Random(42));
    final englishItems = List.generate(vocab.length, (i) => i)..shuffle(Random(7));

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.extension_rounded,
                      color: AppColors.accent, size: 20),
                  const SizedBox(width: 8),
                  const Text(
                    'Match the pairs',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_matchedPairs.length} / ${vocab.length}',
                    style: const TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Tap a Spanish word, then tap its English meaning.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: spanishItems.map((i) {
                        final v = vocab[i];
                        final matched = _matchedPairs.contains(i);
                        final selected = _selectedSpanishIndex == i;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MatchTile(
                            label: v.spanish,
                            matched: matched,
                            selected: selected,
                            color: AppColors.accent,
                            onTap: matched
                                ? null
                                : () {
                                    _haptic(_HapticKind.selection);
                                    setState(() {
                                      _selectedSpanishIndex = i;
                                      _tryMatch(vocab);
                                    });
                                  },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      children: englishItems.map((i) {
                        final v = vocab[i];
                        final matched = _matchedPairs.contains(i);
                        final selected = _selectedEnglishIndex == i;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MatchTile(
                            label: v.english,
                            matched: matched,
                            selected: selected,
                            color: AppColors.violet,
                            onTap: matched
                                ? null
                                : () {
                                    _haptic(_HapticKind.selection);
                                    setState(() {
                                      _selectedEnglishIndex = i;
                                      _tryMatch(vocab);
                                    });
                                  },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: _GradientButton(
                  label: 'I\'m ready for the quiz',
                  icon: Icons.arrow_forward_rounded,
                  onTap: () => _goToStage(_Stage.quiz, lesson: lesson),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _tryMatch(List<Vocabulary> vocab) {
    if (_selectedSpanishIndex == null || _selectedEnglishIndex == null) return;

    final s = _selectedSpanishIndex!;
    final e = _selectedEnglishIndex!;

    if (s == e) {
      _matchedPairs.add(s);
      _xp += 5;
      _haptic(_HapticKind.medium);
      _fireConfetti(count: 12);
      setState(() {
        _selectedSpanishIndex = null;
        _selectedEnglishIndex = null;
      });
      if (_matchedPairs.length == vocab.length) _celebrate();
    } else {
      _streak = 0;
      _haptic(_HapticKind.light);
      setState(() {
        _selectedSpanishIndex = null;
        _selectedEnglishIndex = null;
      });
    }
  }

  // --------------------------------------------------
  // STAGE 4: QUIZ
  // --------------------------------------------------

  Widget _buildQuiz(Lesson lesson) {
    final quizVocab = _quizVocabulary(lesson);
    final vocab = quizVocab[_currentIndex];
    final isLast = _currentIndex == quizVocab.length - 1;
    final saved =
        context.watch<SavedWordsService>().isSaved(lesson.id, vocab.spanish);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildProgressHeader(
                lesson,
                (_currentIndex + 1) / quizVocab.length,
              ),
              const SizedBox(height: 20),
              _Entrance(
                key: ValueKey('quiz-${vocab.spanish}-$_currentIndex'),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                        ),
                        borderRadius: BorderRadius.circular(AppColors.radius),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accent.withOpacity(0.28),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.25)),
                            ),
                            child: const Text(
                              'QUIZ',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  vocab.spanish,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1.0,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              _PlayButton(
                                speaking: _speaking,
                                pulse: _pulseController,
                                onTap: () => _speak(vocab),
                                inverted: true,
                              ),
                              const SizedBox(width: 8),
                              _BookmarkButton(
                                saved: saved,
                                inverted: true,
                                onTap: () => _toggleSaved(lesson, vocab),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'What does this word mean?',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.85),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...List.generate(_quizOptions.length, (i) {
                      final isSelected = _selectedAnswer == i;
                      final isCorrect = i == _correctIndex;

                      Color borderColor = AppColors.line;
                      Color bgColor = AppColors.surface;
                      Color badgeBg = AppColors.canvas;
                      Color badgeFg = AppColors.inkSoft;
                      IconData? trailingIcon;
                      Color? trailingColor;

                      if (_answered) {
                        if (isCorrect) {
                          borderColor = AppColors.mint;
                          bgColor = AppColors.mintSoft;
                          badgeBg = AppColors.mint;
                          badgeFg = Colors.white;
                          trailingIcon = Icons.check_circle_rounded;
                          trailingColor = AppColors.mint;
                        } else if (isSelected) {
                          borderColor = AppColors.danger;
                          bgColor = AppColors.dangerSoft;
                          badgeBg = AppColors.danger;
                          badgeFg = Colors.white;
                          trailingIcon = Icons.cancel_rounded;
                          trailingColor = AppColors.danger;
                        } else {
                          bgColor = AppColors.surface.withOpacity(0.6);
                          badgeFg = AppColors.muted;
                        }
                      }

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _QuizOption(
                          label: _quizOptions[i],
                          index: i,
                          enabled: !_answered,
                          borderColor: borderColor,
                          bgColor: bgColor,
                          badgeBg: badgeBg,
                          badgeFg: badgeFg,
                          trailingIcon: trailingIcon,
                          trailingColor: trailingColor,
                          onTap: () => _selectAnswer(i, vocab),
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    if (_answered)
                      _TeacherNote(
                        text: _selectedAnswer == _correctIndex
                            ? 'Correct! "${vocab.spanish}" means "${vocab.english}". '
                                '${_streak >= 2 ? 'You\'re on a $_streak-word streak — keep it going!' : 'Nice work.'}'
                            : 'Not quite. "${vocab.spanish}" means "${vocab.english}". '
                                'We\'ll review this word at the end.',
                        success: _selectedAnswer == _correctIndex,
                      ),
                    const SizedBox(height: 14),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      child: _answered
                          ? SizedBox(
                              key: const ValueKey('next'),
                              width: double.infinity,
                              child: _GradientButton(
                                label: isLast ? 'See review' : 'Next question',
                                icon: Icons.arrow_forward_rounded,
                                onTap: () => _nextQuizOrAdvance(lesson),
                              ),
                            )
                          : const SizedBox(
                              key: ValueKey('empty'), height: 0),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // STAGE 5: REVIEW
  // --------------------------------------------------

  Widget _buildReview(Lesson lesson) {
    final wrong = _wrongIndices.toSet().toList();
    final accuracy =
        _totalQuizzes == 0 ? 0.0 : (_correctCount / _totalQuizzes);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Review',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                wrong.isEmpty
                    ? 'You got every word right. Let\'s look at the summary.'
                    : 'You missed ${wrong.length} word${wrong.length == 1 ? '' : 's'}. Let\'s review them before finishing.',
                style: const TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              if (wrong.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.mintSoft,
                    borderRadius: BorderRadius.circular(AppColors.radius),
                    border: Border.all(color: AppColors.mint.withOpacity(0.3)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.emoji_events_rounded,
                          color: AppColors.mint, size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Perfect quiz! You earned every point.',
                          style: TextStyle(
                            color: AppColors.mint,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...wrong.map((i) {
                  final v = lesson.vocabulary[i];
                  final saved = context
                      .watch<SavedWordsService>()
                      .isSaved(lesson.id, v.spanish);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.line),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Row(
                        children: [
                          Container(
                            height: 36,
                            width: 36,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: AppColors.dangerSoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.refresh_rounded,
                                color: AppColors.danger, size: 18),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  v.spanish,
                                  style: const TextStyle(
                                    color: AppColors.ink,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  v.english,
                                  style: const TextStyle(
                                    color: AppColors.inkSoft,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _PlayButton(
                            speaking: _speaking,
                            pulse: _pulseController,
                            onTap: () => _speak(v),
                          ),
                          const SizedBox(width: 6),
                          _BookmarkButton(
                            saved: saved,
                            onTap: () => _toggleSaved(lesson, v),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.insights_rounded,
                        color: AppColors.accent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Quiz accuracy: ${(accuracy * 100).round()}%  •  '
                        'Best streak: $_bestStreak  •  XP: $_xp',
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: _GradientButton(
                  label: 'See my summary',
                  icon: Icons.arrow_forward_rounded,
                  onTap: _advance,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // STAGE 6: SUMMARY
  // --------------------------------------------------

  Widget _buildSummary(Lesson lesson) {
    final accuracy =
        _totalQuizzes == 0 ? 0.0 : (_correctCount / _totalQuizzes);

    // Pass threshold now comes from SettingsService.
    final threshold = _settings.passThreshold;
    final requiredCorrect = (lesson.vocabulary.length * threshold).ceil();
    final passed = _correctCount >= requiredCorrect;
    final hasNext = _nextLessonId != null;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            children: [
              _Entrance(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                    ),
                    borderRadius: BorderRadius.circular(AppColors.radius),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.accent.withOpacity(0.28),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        height: 64,
                        width: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          passed
                              ? Icons.emoji_events_rounded
                              : Icons.school_rounded,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        passed ? 'Lesson complete!' : 'Good effort!',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        lesson.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.85),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppColors.radius),
                  border: Border.all(color: AppColors.line),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Column(
                  children: [
                    const Text(
                      'REPORT CARD',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _ReportStat(
                            label: 'XP earned',
                            value: '$_xp',
                            icon: Icons.bolt_rounded,
                            color: AppColors.amber,
                          ),
                        ),
                        Expanded(
                          child: _ReportStat(
                            label: 'Accuracy',
                            value: '${(accuracy * 100).round()}%',
                            icon: Icons.track_changes_rounded,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _ReportStat(
                            label: 'Best streak',
                            value: '$_bestStreak',
                            icon: Icons.local_fire_department_rounded,
                            color: AppColors.pink,
                          ),
                        ),
                        Expanded(
                          child: _ReportStat(
                            label: 'Hearts left',
                            value: '$_hearts/3',
                            icon: Icons.favorite_rounded,
                            color: AppColors.danger,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Correct: $_correctCount / $_totalQuizzes  •  '
                      'Need: $requiredCorrect  •  '
                      'Next: ${_nextLessonId ?? "none"}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _TeacherNote(
                text: passed
                    ? 'Well done. You answered $_correctCount of $_totalQuizzes quiz questions correctly. '
                        'Review the missed words once more tomorrow — spaced repetition is what makes them stick.'
                    : 'You answered $_correctCount of $_totalQuizzes quiz questions correctly. '
                        'You need $requiredCorrect correct to pass. Try again.',
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _SecondaryButton(
                      label: 'Practice again',
                      icon: Icons.refresh_rounded,
                      onTap: () async {
                        await TtsService.instance.stop();
                        _resetForPractice();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _GradientButton(
                      label: hasNext ? 'Next lesson' : 'Finish lesson',
                      icon: hasNext
                          ? Icons.arrow_forward_rounded
                          : Icons.check_rounded,
                      onTap: () async {
                        if (!passed) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'You need $requiredCorrect correct to pass. '
                                'You got $_correctCount.',
                              ),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                          return;
                        }

                        TtsService.instance.stop();

                        await context
                            .read<ProgressService>()
                            .markLessonComplete(lesson.id);

                        if (!mounted) return;

                        _celebrate();
                        await Future.delayed(
                            const Duration(milliseconds: 400));
                        if (!mounted) return;

                        if (hasNext) {
                          context.pushReplacement('/lesson/$_nextLessonId');
                        } else {
                          context.pop();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // PROGRESS HEADER
  // --------------------------------------------------

  Widget _buildProgressHeader(Lesson lesson, double progress) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.accentSoft,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          lesson.level,
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Spanish',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${_currentIndex + 1} / ${_quizVocabulary(lesson).length}',
              style: const TextStyle(
                color: AppColors.inkSoft,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
            builder: (_, value, __) => Stack(
              children: [
                Container(
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEDF0F6),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: value,
                  child: Container(
                    height: 7,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.accent, AppColors.violet],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // CONFETTI OVERLAY
  // --------------------------------------------------

  Widget _buildConfettiOverlay() {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _confettiController,
        builder: (_, __) {
          if (_confettiController.value == 0) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(
              particles: _particles,
              progress: _confettiController.value,
            ),
          );
        },
      ),
    );
  }

  // --------------------------------------------------
  // ERROR / EMPTY
  // --------------------------------------------------

  Widget _buildError(Object? error) {
    return _buildShell(
      showClose: true,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppColors.radius),
                border: Border.all(color: AppColors.line),
                boxShadow: AppColors.cardShadow,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 52,
                    width: 52,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.dangerSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.error_outline_rounded,
                        color: AppColors.danger, size: 26),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Unable to load this lesson',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error?.toString() ?? 'Something went wrong.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: _GradientButton(
                      label: 'Go back',
                      icon: Icons.arrow_back_rounded,
                      onTap: () => context.pop(),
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

  Widget _buildEmpty(Lesson lesson) {
    return _buildShell(
      showClose: true,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppColors.radius),
                border: Border.all(color: AppColors.line),
                boxShadow: AppColors.cardShadow,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 52,
                    width: 52,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.accentSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.menu_book_rounded,
                        color: AppColors.accent, size: 24),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    lesson.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'No vocabulary available in this lesson yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: _GradientButton(
                      label: 'Go back',
                      icon: Icons.arrow_back_rounded,
                      onTap: () => context.pop(),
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

// --------------------------------------------------
// CONFETTI
// --------------------------------------------------

class _ConfettiParticle {
  double x, y, vx, vy, size, rotation, rotationSpeed;
  final Color color;
  final int shape;

  _ConfettiParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.size,
    required this.rotation,
    required this.rotationSpeed,
    required this.shape,
  });
}

class _ConfettiPainter extends CustomPainter {
  final List<_ConfettiParticle> particles;
  final double progress;

  _ConfettiPainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in particles) {
      final t = progress;
      final gravity = 1.2;
      final px = (p.x + p.vx * t) * size.width;
      final py = (p.y + p.vy * t + 0.5 * gravity * t * t) * size.height;
      final opacity = (1 - t).clamp(0.0, 1.0);

      paint.color = p.color.withOpacity(opacity);

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(p.rotation + p.rotationSpeed * t);

      if (p.shape == 0) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.6,
          ),
          paint,
        );
      } else if (p.shape == 1) {
        canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
      } else {
        final path = Path()
          ..moveTo(0, -p.size * 0.5)
          ..lineTo(p.size * 0.5, p.size * 0.5)
          ..lineTo(-p.size * 0.5, p.size * 0.5)
          ..close();
        canvas.drawPath(path, paint);
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

// --------------------------------------------------
// WIDGETS
// --------------------------------------------------

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.icon,
    required this.value,
    required this.color,
    required this.bg,
  });

  final IconData icon;
  final String value;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _TeacherNote extends StatelessWidget {
  const _TeacherNote({required this.text, this.success = true});

  final String text;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final color = success ? AppColors.accent : AppColors.amber;
    final bg = success ? AppColors.accentSoft : AppColors.amberSoft;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            success ? Icons.school_rounded : Icons.info_outline_rounded,
            color: color,
            size: 16,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportStat extends StatelessWidget {
  const _ReportStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}

class _MatchTile extends StatefulWidget {
  const _MatchTile({
    required this.label,
    required this.matched,
    required this.selected,
    required this.color,
    this.onTap,
  });

  final String label;
  final bool matched;
  final bool selected;
  final Color color;
  final VoidCallback? onTap;

  @override
  State<_MatchTile> createState() => _MatchTileState();
}

class _MatchTileState extends State<_MatchTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          transform: Matrix4.translationValues(
            0,
            _hover && !widget.matched ? -1.5 : 0,
            0,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: widget.matched
                ? AppColors.mintSoft
                : widget.selected
                    ? widget.color.withOpacity(0.12)
                    : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: widget.matched
                  ? AppColors.mint
                  : widget.selected
                      ? widget.color
                      : AppColors.line,
              width: 1.5,
            ),
            boxShadow: _hover && !widget.matched
                ? [
                    BoxShadow(
                      color: widget.color.withOpacity(0.12),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    color: widget.matched ? AppColors.mint : AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ),
              if (widget.matched)
                const Icon(Icons.check_circle_rounded,
                    color: AppColors.mint, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.canvas,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            height: 38,
            width: 38,
            child: Icon(icon, size: 18, color: AppColors.ink),
          ),
        ),
      ),
    );
  }
}

class _BookmarkButton extends StatelessWidget {
  const _BookmarkButton({
    required this.saved,
    required this.onTap,
    this.inverted = false,
  });

  final bool saved;
  final VoidCallback onTap;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final icon =
        saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded;

    if (inverted) {
      return Tooltip(
        message: saved ? 'Remove from saved words' : 'Save this word',
        child: Material(
          color: Colors.white.withOpacity(0.16),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              height: 40,
              width: 40,
              child: Icon(icon, size: 20, color: Colors.white),
            ),
          ),
        ),
      );
    }

    return Tooltip(
      message: saved ? 'Remove from saved words' : 'Save this word',
      child: Material(
        color: saved ? AppColors.accentSoft : AppColors.canvas,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            height: 40,
            width: 40,
            child: Icon(
              icon,
              size: 20,
              color: saved ? AppColors.accent : AppColors.inkSoft,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.speaking,
    required this.pulse,
    required this.onTap,
    this.inverted = false,
  });

  final bool speaking;
  final AnimationController pulse;
  final VoidCallback onTap;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulse,
      builder: (_, __) {
        final t = pulse.value;
        final ringScale = 1 + 0.25 * t;
        final ringOpacity = speaking ? 0.35 * (1 - t) : 0.0;

        return SizedBox(
          height: 56,
          width: 56,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (speaking)
                Transform.scale(
                  scale: ringScale,
                  child: Container(
                    height: 56,
                    width: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: (inverted ? Colors.white : AppColors.accent)
                          .withOpacity(ringOpacity),
                    ),
                  ),
                ),
              GestureDetector(
                onTap: onTap,
                child: Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: inverted
                        ? null
                        : const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                          ),
                    color: inverted
                        ? Colors.white.withOpacity(0.18)
                        : null,
                    border: inverted
                        ? Border.all(color: Colors.white.withOpacity(0.25))
                        : null,
                    boxShadow: inverted
                        ? null
                        : [
                            BoxShadow(
                              color: AppColors.accent.withOpacity(0.35),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                  ),
                  child: Icon(
                    speaking
                        ? Icons.stop_rounded
                        : Icons.volume_up_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _QuizOption extends StatefulWidget {
  const _QuizOption({
    required this.label,
    required this.index,
    required this.enabled,
    required this.borderColor,
    required this.bgColor,
    required this.badgeBg,
    required this.badgeFg,
    required this.onTap,
    this.trailingIcon,
    this.trailingColor,
  });

  final String label;
  final int index;
  final bool enabled;
  final Color borderColor;
  final Color bgColor;
  final Color badgeBg;
  final Color badgeFg;
  final VoidCallback onTap;
  final IconData? trailingIcon;
  final Color? trailingColor;

  @override
  State<_QuizOption> createState() => _QuizOptionState();
}

class _QuizOptionState extends State<_QuizOption> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        if (widget.enabled) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(
            0,
            _hover && widget.enabled ? -1.5 : 0,
            0,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: widget.bgColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _hover && widget.enabled
                  ? AppColors.accent.withOpacity(0.4)
                  : widget.borderColor,
              width: 1.5,
            ),
            boxShadow: _hover && widget.enabled
                ? [
                    BoxShadow(
                      color: AppColors.accent.withOpacity(0.10),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                height: 32,
                width: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: widget.badgeBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  String.fromCharCode(65 + widget.index),
                  style: TextStyle(
                    color: widget.badgeFg,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  widget.label,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ),
              if (widget.trailingIcon != null) ...[
                const SizedBox(width: 10),
                Icon(
                  widget.trailingIcon,
                  color: widget.trailingColor,
                  size: 20,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GradientButton extends StatefulWidget {
  const _GradientButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<_GradientButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: AppColors.accent.withOpacity(0.32),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
              const SizedBox(width: 8),
              Icon(widget.icon, color: Colors.white, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecondaryButton extends StatefulWidget {
  const _SecondaryButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_SecondaryButton> createState() => _SecondaryButtonState();
}

class _SecondaryButtonState extends State<_SecondaryButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.line, width: 1.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(widget.icon, color: AppColors.inkSoft, size: 18),
              const SizedBox(width: 8),
              Text(
                widget.label,
                style: const TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Entrance extends StatelessWidget {
  const _Entrance({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
      builder: (_, value, __) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 16),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}