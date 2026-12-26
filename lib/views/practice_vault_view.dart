import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/lesson.dart';
import '../models/practice_session.dart';
import '../services/practice_service.dart';
import '../services/saved_words_service.dart';
import '../services/speech_service.dart';
import '../services/tts_service.dart';
import '../theme/app_colors.dart';
import '../widgets/section_empty_state.dart';

/// Body for the "Practice Vault" sidebar section.
///
/// Four real modes:
///   • Saved words drill (reading / reverse / listening / speaking)
///   • Lesson drill (pick a lesson, drill its vocabulary)
///   • Listening practice (TTS prompt, pick the Spanish you heard)
///   • Speaking practice (say the word, get a pronunciation score)
class PracticeVaultView extends StatefulWidget {
  const PracticeVaultView({super.key});

  @override
  State<PracticeVaultView> createState() => _PracticeVaultViewState();
}

class _PracticeVaultViewState extends State<PracticeVaultView> {
  List<Lesson> _lessons = [];
  bool _loading = true;
  String? _error;

  /// Non-null while a session is running.
  PracticeSession? _session;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final lessons = await PracticeService.instance.loadLessons();
      if (!mounted) return;
      setState(() {
        _lessons = lessons;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _start(PracticeSession session) {
    if (session.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('No words to practice yet.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }
    setState(() => _session = session);
  }

  void _exitSession() => setState(() => _session = null);

  @override
  Widget build(BuildContext context) {
    // Rebuild when saved words change so counts stay accurate.
    context.watch<SavedWordsService>();

    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: CircularProgressIndicator(color: AppColors.accent),
        ),
      );
    }

    if (_error != null) {
      return SectionEmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Unable to load practice',
        message: _error!,
      );
    }

    if (_session != null) {
      return _PracticeRunner(
        session: _session!,
        onExit: _exitSession,
      );
    }

    return _buildHub();
  }

  Widget _buildHub() {
    final savedWords = context.read<SavedWordsService>().words;
    final savedCount = savedWords.length;

    final isMobile = MediaQuery.sizeOf(context).width < 760;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 18 : 44,
        vertical: isMobile ? 26 : 36,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const _Header(
                title: 'Practice Vault',
                subtitle: 'Drills built from your words and lessons',
              ),
              const SizedBox(height: 20),

              // ---- Saved words drills ----
              _SectionLabel(
                label: 'FROM YOUR SAVED WORDS',
                count: savedCount,
              ),
              const SizedBox(height: 10),
              if (savedCount < 2)
                const SectionEmptyState(
                  icon: Icons.bookmark_rounded,
                  title: 'Save at least 2 words',
                  message:
                      'Bookmark words while learning, then come back here to '
                      'drill them. You need 2+ saved words for multiple choice.',
                )
              else ...[
                _DrillCard(
                  icon: Icons.style_rounded,
                  title: 'Reading drill',
                  description:
                      'See the Spanish word and pick its English meaning.',
                  color: AppColors.accent,
                  onTap: () => _start(
                    PracticeService.instance.savedWordsReading(savedWords),
                  ),
                ),
                const SizedBox(height: 10),
                _DrillCard(
                  icon: Icons.swap_horiz_rounded,
                  title: 'Reverse drill',
                  description:
                      'See the English word and recall the Spanish.',
                  color: AppColors.violet,
                  onTap: () => _start(
                    PracticeService.instance.savedWordsReverse(savedWords),
                  ),
                ),
                const SizedBox(height: 10),
                _DrillCard(
                  icon: Icons.hearing_rounded,
                  title: 'Listening drill',
                  description:
                      'Hear the word and pick the Spanish you heard.',
                  color: AppColors.pink,
                  onTap: () => _start(
                    PracticeService.instance.savedWordsListening(savedWords),
                  ),
                ),
                const SizedBox(height: 10),
                _DrillCard(
                  icon: Icons.record_voice_over_rounded,
                  title: 'Speak it',
                  description:
                      'Say the word out loud and get instant feedback on your pronunciation.',
                  color: AppColors.mint,
                  onTap: () => _start(
                    PracticeService.instance.savedWordsSpeaking(savedWords),
                  ),
                ),
              ],

              const SizedBox(height: 28),

              // ---- Lesson drills ----
              _SectionLabel(
                label: 'LESSON DRILLS',
                count: _lessons.length,
              ),
              const SizedBox(height: 10),
              if (_lessons.isEmpty)
                const SectionEmptyState(
                  icon: Icons.menu_book_rounded,
                  title: 'No lessons available',
                  message: 'Add lessons to the catalogue to enable drills.',
                )
              else
                for (final lesson in _lessons)
                  _LessonDrillCard(
                    lesson: lesson,
                    onTap: () => _start(
                      PracticeService.instance.lessonDrill(lesson),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// PRESENTATION WIDGETS
// --------------------------------------------------

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              color: AppColors.accent,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _DrillCard extends StatelessWidget {
  const _DrillCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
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
                height: 42,
                width: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.muted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LessonDrillCard extends StatelessWidget {
  const _LessonDrillCard({required this.lesson, required this.onTap});

  final Lesson lesson;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: lesson.vocabulary.isEmpty ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.line),
              boxShadow: AppColors.cardShadow,
            ),
            child: Row(
              children: [
                Container(
                  height: 40,
                  width: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    color: AppColors.accent,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lesson.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${lesson.level} · ${lesson.vocabulary.length} words',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.play_arrow_rounded,
                  color: AppColors.accent,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// RUNNER
// --------------------------------------------------

class _PracticeRunner extends StatefulWidget {
  const _PracticeRunner({
    required this.session,
    required this.onExit,
  });

  final PracticeSession session;
  final VoidCallback onExit;

  @override
  State<_PracticeRunner> createState() => _PracticeRunnerState();
}

class _PracticeRunnerState extends State<_PracticeRunner> {
  int _index = 0;
  int? _selected;
  bool _answered = false;
  int _correct = 0;
  bool _finished = false;
  bool _speaking = false;

  PracticeQuestion get _q => widget.session.questions[_index];
  bool get _isLast => _index == widget.session.questions.length - 1;

  Future<void> _speak() async {
    if (_speaking) {
      await TtsService.instance.stop();
      if (mounted) setState(() => _speaking = false);
      return;
    }
    setState(() => _speaking = true);
    try {
      await TtsService.instance.speak(
        text: _q.vocabulary.ttsText ?? _q.vocabulary.spanish,
        locale: _q.vocabulary.ttsLocale ?? 'es-ES',
        speechRate: 0.45,
        pitch: 1.0,
        volume: 1.0,
      );
    } finally {
      if (mounted) setState(() => _speaking = false);
    }
  }

  void _select(int i) {
    if (_answered) return;
    final correct = i == _q.correctIndex;
    setState(() {
      _selected = i;
      _answered = true;
      if (correct) _correct++;
    });
    HapticFeedback.selectionClick();
    if (correct) HapticFeedback.mediumImpact();
  }

  void _next() {
    if (_isLast) {
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _index++;
      _selected = null;
      _answered = false;
    });
  }

  void _restart() {
    setState(() {
      _index = 0;
      _selected = null;
      _answered = false;
      _correct = 0;
      _finished = false;
    });
  }

  @override
  void dispose() {
    TtsService.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Speaking sessions have their own dedicated runner.
    if (widget.session.mode == PracticeMode.speaking) {
      return _SpeakingRunner(
        session: widget.session,
        onExit: widget.onExit,
      );
    }

    final isMobile = MediaQuery.sizeOf(context).width < 760;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 18 : 44,
        vertical: isMobile ? 26 : 36,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(),
              const SizedBox(height: 18),
              if (_finished) _buildResult() else _buildQuestion(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        IconButton(
          tooltip: 'Back to Practice Vault',
          onPressed: widget.onExit,
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppColors.ink),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.session.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                widget.session.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        if (!_finished)
          Text(
            '${_index + 1} / ${widget.session.total}',
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
  }

  Widget _buildQuestion() {
    final q = _q;
    final isListening = q.mode == PracticeMode.listening;
    final isReverse = q.mode == PracticeMode.reverse;

    final promptText = isReverse
        ? q.vocabulary.english
        : q.vocabulary.spanish;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.radius),
        border: Border.all(color: AppColors.line),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isListening
                      ? 'LISTEN'
                      : isReverse
                          ? 'RECALL SPANISH'
                          : 'READ',
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              const Spacer(),
              if (isListening || !isReverse)
                Material(
                  color: AppColors.accent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _speak,
                    child: SizedBox(
                      height: 36,
                      width: 36,
                      child: Icon(
                        _speaking
                            ? Icons.stop_rounded
                            : Icons.volume_up_rounded,
                        color: Colors.white,
                        size: 17,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (isListening)
            const Text(
              'Tap the speaker, then pick what you heard.',
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            )
          else
            Text(
              promptText,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.0,
                height: 1.15,
              ),
            ),
          const SizedBox(height: 20),
          for (int i = 0; i < q.options.length; i++)
            _buildOption(i, q),
          const SizedBox(height: 14),
          if (_answered)
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _next,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(_isLast ? 'See results' : 'Next question'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOption(int i, PracticeQuestion q) {
    final isSelected = _selected == i;
    final isCorrect = i == q.correctIndex;

    Color border = AppColors.line;
    Color bg = AppColors.surface;
    IconData? trailing;
    Color? trailingColor;

    if (_answered) {
      if (isCorrect) {
        border = AppColors.mint;
        bg = AppColors.mintSoft;
        trailing = Icons.check_circle_rounded;
        trailingColor = AppColors.mint;
      } else if (isSelected) {
        border = Colors.red;
        bg = Colors.red.withOpacity(0.08);
        trailing = Icons.cancel_rounded;
        trailingColor = Colors.red;
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _answered ? null : () => _select(i),
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border, width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  height: 30,
                  width: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    String.fromCharCode(65 + i),
                    style: const TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    q.options[i],
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailing, color: trailingColor, size: 18),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResult() {
    final total = widget.session.total;
    final percent = total == 0 ? 0 : (_correct / total * 100).round();
    final passed = _correct >= widget.session.requiredCorrect;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.radius),
        border: Border.all(color: AppColors.line),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          Container(
            height: 60,
            width: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: passed ? AppColors.mintSoft : AppColors.amberSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              passed
                  ? Icons.emoji_events_rounded
                  : Icons.school_rounded,
              color: passed ? AppColors.mint : AppColors.amber,
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            passed ? 'Drill complete!' : 'Keep practising',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'You answered $_correct of $total correctly ($percent%).',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _restart,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Practice again'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.inkSoft,
                    side: const BorderSide(color: AppColors.line),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: widget.onExit,
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: const Text('Done'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------
// SPEAKING RUNNER
// --------------------------------------------------

class _SpeakingRunner extends StatefulWidget {
  const _SpeakingRunner({
    required this.session,
    required this.onExit,
  });

  final PracticeSession session;
  final VoidCallback onExit;

  @override
  State<_SpeakingRunner> createState() => _SpeakingRunnerState();
}

class _SpeakingRunnerState extends State<_SpeakingRunner> {
  int _index = 0;
  bool _speaking = false;
  bool _listening = false;
  String? _heard;
  double? _score;
  bool _scored = false;
  int _totalScore = 0;
  int _attempts = 0;
  bool _finished = false;
  bool _speechAvailable = true;

  PracticeQuestion get _q => widget.session.questions[_index];
  bool get _isLast => _index == widget.session.questions.length - 1;

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    final ok = await SpeechService.instance.ensureInitialized();
    if (!mounted) return;
    setState(() => _speechAvailable = ok);
  }

  Future<void> _playWord() async {
    if (_speaking) {
      await TtsService.instance.stop();
      if (mounted) setState(() => _speaking = false);
      return;
    }
    if (_listening) await _stopListening();

    setState(() => _speaking = true);
    try {
      await TtsService.instance.speak(
        text: _q.vocabulary.ttsText ?? _q.vocabulary.spanish,
        locale: _q.vocabulary.ttsLocale ?? 'es-ES',
        speechRate: 0.4,
        pitch: 1.0,
        volume: 1.0,
      );
    } finally {
      if (mounted) setState(() => _speaking = false);
    }
  }

  Future<void> _startListening() async {
    if (_listening) {
      await _stopListening();
      return;
    }

    await TtsService.instance.stop();

    if (!_speechAvailable) {
      setState(() {
        _listening = true;
        _heard = null;
        _score = null;
      });
      return;
    }

    setState(() {
      _listening = true;
      _heard = null;
      _score = null;
      _scored = false;
    });

    final transcript = await SpeechService.instance.listen(
      localeId: _localeIdFor(_q.vocabulary.ttsLocale),
    );

    if (!mounted) return;

    setState(() {
      _listening = false;
      _heard = transcript;
    });

    if (transcript != null && transcript.isNotEmpty) {
      _scoreAttempt(transcript);
    }
  }

  Future<void> _stopListening() async {
    if (_speechAvailable) {
      await SpeechService.instance.stop();
    }
    if (mounted) setState(() => _listening = false);
  }

  void _scoreAttempt(String transcript) {
    final score = pronunciationScore(
      _q.vocabulary.spanish,
      transcript,
    );
    setState(() {
      _score = score;
      _scored = true;
      _totalScore += (score * 100).round();
      _attempts++;
    });
    HapticFeedback.mediumImpact();
  }

  void _skip() {
    setState(() {
      _heard = null;
      _score = null;
      _scored = false;
    });
    _next();
  }

  void _next() {
    if (_isLast) {
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _index++;
      _heard = null;
      _score = null;
      _scored = false;
    });
  }

  void _restart() {
    setState(() {
      _index = 0;
      _heard = null;
      _score = null;
      _scored = false;
      _totalScore = 0;
      _attempts = 0;
      _finished = false;
    });
  }

  @override
  void dispose() {
    TtsService.instance.stop();
    SpeechService.instance.stop();
    super.dispose();
  }

  String _localeIdFor(String? ttsLocale) {
    if (ttsLocale == null) return 'es_ES';
    return ttsLocale.replaceAll('-', '_');
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 760;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 18 : 44,
        vertical: isMobile ? 26 : 36,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(),
              const SizedBox(height: 18),
              if (_finished) _buildResult() else _buildPrompt(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        IconButton(
          tooltip: 'Back to Practice Vault',
          onPressed: widget.onExit,
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppColors.ink),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.session.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                widget.session.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        if (!_finished)
          Text(
            '${_index + 1} / ${widget.session.total}',
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
  }

  Widget _buildPrompt() {
    final vocab = _q.vocabulary;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.radius),
        border: Border.all(color: AppColors.line),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mintSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'SPEAK',
                  style: TextStyle(
                    color: AppColors.mint,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              const Spacer(),
              if (!_speechAvailable)
                const Tooltip(
                  message:
                      'Speech recognition unavailable — you can still '
                      'listen and repeat.',
                  child: Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.muted,
                    size: 16,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            vocab.spanish,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.0,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            vocab.english,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (vocab.pronunciation != null) ...[
            const SizedBox(height: 6),
            Text(
              vocab.pronunciation!,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 22),
          _SpeakActionButton(
            icon: _speaking
                ? Icons.stop_rounded
                : Icons.volume_up_rounded,
            label: _speaking ? 'Stop' : 'Hear the word',
            color: AppColors.accent,
            onTap: _playWord,
          ),
          const SizedBox(height: 10),
          _SpeakActionButton(
            icon: _listening
                ? Icons.stop_rounded
                : Icons.mic_rounded,
            label: _listening
                ? 'Listening… tap to stop'
                : _speechAvailable
                    ? 'Tap to speak'
                    : 'Listen & repeat (no scoring)',
            color: _listening ? Colors.red : AppColors.mint,
            filled: _listening,
            onTap: _startListening,
          ),
          if (_heard != null) ...[
            const SizedBox(height: 16),
            _TranscriptCard(
              heard: _heard!,
              score: _score,
            ),
          ],
          if (_scored) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _heard = null;
                        _score = null;
                        _scored = false;
                      });
                    },
                    icon: const Icon(Icons.mic_rounded, size: 16),
                    label: const Text('Try again'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.inkSoft,
                      side: const BorderSide(color: AppColors.line),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _next,
                    icon: const Icon(
                        Icons.arrow_forward_rounded,
                        size: 16),
                    label: Text(_isLast ? 'See results' : 'Next'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _skip,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.muted,
                      side: const BorderSide(color: AppColors.line),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Skip'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResult() {
    final total = widget.session.total;
    final avg = _attempts == 0
        ? 0
        : (_totalScore / _attempts).round();

    final passed = _attempts > 0 && avg >= 60;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.radius),
        border: Border.all(color: AppColors.line),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          Container(
            height: 60,
            width: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: passed ? AppColors.mintSoft : AppColors.amberSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              passed
                  ? Icons.emoji_events_rounded
                  : Icons.school_rounded,
              color: passed ? AppColors.mint : AppColors.amber,
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            passed ? 'Nice speaking!' : 'Keep practising',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _attempts == 0
                ? 'You skipped every word.'
                : 'Average pronunciation score: $avg%  '
                    '(${_attempts} of $total attempted)',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _restart,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Practice again'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.inkSoft,
                    side: const BorderSide(color: AppColors.line),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: widget.onExit,
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: const Text('Done'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SpeakActionButton extends StatelessWidget {
  const _SpeakActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: filled ? color : color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: filled ? Colors.white : color,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: TextStyle(
                    color: filled ? Colors.white : color,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TranscriptCard extends StatelessWidget {
  const _TranscriptCard({required this.heard, required this.score});

  final String heard;
  final double? score;

  @override
  Widget build(BuildContext context) {
    final percent = score == null ? null : (score! * 100).round();
    final Color color;
    final String label;

    if (percent == null) {
      color = AppColors.muted;
      label = 'Heard';
    } else if (percent >= 85) {
      color = AppColors.mint;
      label = 'Excellent';
    } else if (percent >= 60) {
      color = AppColors.accent;
      label = 'Good';
    } else if (percent >= 30) {
      color = AppColors.amber;
      label = 'Close';
    } else {
      color = Colors.red;
      label = 'Try again';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                percent == null
                    ? Icons.hearing_rounded
                    : Icons.graphic_eq_rounded,
                color: color,
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              const Spacer(),
              if (percent != null)
                Text(
                  '$percent%',
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '"$heard"',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}