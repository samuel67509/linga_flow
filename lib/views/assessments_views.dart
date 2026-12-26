import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/lesson_repository.dart';
import '../models/assessment.dart';
import '../models/lesson.dart';
import '../services/assessment_progress_service.dart';
import '../services/assessment_service.dart';
import '../services/progress_service.dart';
import '../theme/app_colors.dart';
import '../widgets/section_empty_state.dart';

/// Body for the "Assessments" sidebar section.
///
/// Shows one checkpoint per level. A level is unlocked when the
/// learner has completed at least 60% of that level's lessons.
/// Tapping a checkpoint opens the quiz flow for that level.
class AssessmentsView extends StatefulWidget {
  const AssessmentsView({super.key});

  @override
  State<AssessmentsView> createState() => _AssessmentsViewState();
}

class _AssessmentsViewState extends State<AssessmentsView> {
  List<Lesson> _lessons = [];
  bool _loading = true;
  String? _error;

  // The level currently being tested, or null when browsing.
  String? _activeLevel;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final lessons = await LessonRepository().loadAllLessons();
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

  // --------------------------------------------------
  // COMPUTED
  // --------------------------------------------------

  List<Lesson> _lessonsForLevel(String level) {
    return _lessons
        .where((l) => l.level.toUpperCase() == level.toUpperCase())
        .toList();
  }

  /// A level is unlocked when at least 60% of its lessons are done.
  bool _isUnlocked(String level, Set<String> completed) {
    final levelLessons = _lessonsForLevel(level);
    if (levelLessons.isEmpty) return false;
    final done = levelLessons.where((l) => completed.contains(l.id)).length;
    return done / levelLessons.length >= 0.6;
  }

  // --------------------------------------------------
  // BUILD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Watch both services so the list updates when progress or
    // assessment results change.
    context.watch<ProgressService>();
    context.watch<AssessmentProgressService>();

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
        title: 'Unable to load assessments',
        message: _error!,
      );
    }

    if (_activeLevel != null) {
      return _AssessmentRunner(
        level: _activeLevel!,
        lessons: _lessons,
        onExit: () => setState(() => _activeLevel = null),
      );
    }

    return _buildList();
  }

  Widget _buildList() {
    final progress = context.read<ProgressService>().completed;
    final results = context.read<AssessmentProgressService>();

    final hasAnyLevel = AssessmentService.levels.any(
      (level) => _lessonsForLevel(level).isNotEmpty,
    );

    if (!hasAnyLevel) {
      return const SectionEmptyState(
        icon: Icons.assignment_rounded,
        title: 'No assessments yet',
        message:
            'Assessments appear once lessons have been added to a level.',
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
              const _SectionHeader(
                title: 'Level checkpoints',
                subtitle:
                    'Pass a checkpoint with 60% or more to prove your level.',
              ),
              const SizedBox(height: 16),
              for (final level in AssessmentService.levels)
                if (_lessonsForLevel(level).isNotEmpty)
                  _LevelCheckpointCard(
                    level: level,
                    lessonCount: _lessonsForLevel(level).length,
                    unlocked: _isUnlocked(level, progress),
                    passed: results.isPassed(level),
                    bestCorrect: results.bestScore(level),
                    bestTotal: results.bestTotal(level),
                    onStart: () => setState(() => _activeLevel = level),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// LIST PRESENTATION
// --------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
  });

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

class _LevelCheckpointCard extends StatelessWidget {
  const _LevelCheckpointCard({
    required this.level,
    required this.lessonCount,
    required this.unlocked,
    required this.passed,
    required this.bestCorrect,
    required this.bestTotal,
    required this.onStart,
  });

  final String level;
  final int lessonCount;
  final bool unlocked;
  final bool passed;
  final int? bestCorrect;
  final int? bestTotal;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final Color accentColor;
    final Color accentSoft;
    final IconData icon;
    final String statusLabel;

    if (passed) {
      accentColor = AppColors.mint;
      accentSoft = AppColors.mintSoft;
      icon = Icons.verified_rounded;
      statusLabel = 'Passed';
    } else if (unlocked) {
      accentColor = AppColors.accent;
      accentSoft = AppColors.accentSoft;
      icon = Icons.play_arrow_rounded;
      statusLabel = 'Ready';
    } else {
      accentColor = AppColors.muted;
      accentSoft = const Color(0xFFF1F3F8);
      icon = Icons.lock_rounded;
      statusLabel = 'Locked';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: unlocked ? onStart : null,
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
                  height: 44,
                  width: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: accentColor, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Spanish $level',
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accentSoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                color: accentColor,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        unlocked
                            ? bestCorrect != null
                                ? 'Best: $bestCorrect / ${bestTotal ?? 0} correct'
                                : '$lessonCount lessons · mixed quiz'
                            : 'Complete 60% of $level lessons to unlock',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  unlocked
                      ? Icons.chevron_right_rounded
                      : Icons.lock_rounded,
                  color: AppColors.muted,
                  size: 20,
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
// ASSESSMENT RUNNER
// --------------------------------------------------

class _AssessmentRunner extends StatefulWidget {
  const _AssessmentRunner({
    required this.level,
    required this.lessons,
    required this.onExit,
  });

  final String level;
  final List<Lesson> lessons;
  final VoidCallback onExit;

  @override
  State<_AssessmentRunner> createState() => _AssessmentRunnerState();
}

class _AssessmentRunnerState extends State<_AssessmentRunner> {
  late final Assessment _assessment;

  int _currentIndex = 0;
  int? _selectedAnswer;
  bool _answered = false;
  int _correctCount = 0;
  bool _finished = false;
  bool _passed = false;

  @override
  void initState() {
    super.initState();
    _assessment = AssessmentService.instance.buildAssessment(
      level: widget.level,
      lessons: widget.lessons,
    );
  }

  AssessmentQuestion get _question => _assessment.questions[_currentIndex];

  bool get _isLast => _currentIndex == _assessment.questions.length - 1;

  void _selectAnswer(int index) {
    if (_answered) return;

    final isCorrect = index == _question.correctIndex;

    setState(() {
      _selectedAnswer = index;
      _answered = true;
      if (isCorrect) _correctCount++;
    });
  }

  Future<void> _next() async {
    if (_isLast) {
      final passed = _correctCount >= _assessment.requiredCorrect;

      setState(() {
        _finished = true;
        _passed = passed;
      });

      await context.read<AssessmentProgressService>().recordResult(
            level: widget.level,
            correct: _correctCount,
            total: _assessment.total,
            passed: passed,
          );

      return;
    }

    setState(() {
      _currentIndex++;
      _selectedAnswer = null;
      _answered = false;
    });
  }

  void _restart() {
    setState(() {
      _currentIndex = 0;
      _selectedAnswer = null;
      _answered = false;
      _correctCount = 0;
      _finished = false;
      _passed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_assessment.isEmpty) {
      return SectionEmptyState(
        icon: Icons.assignment_rounded,
        title: 'No questions available',
        message:
            'This level has no vocabulary to test yet. Add lessons first.',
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
          tooltip: 'Back to assessments',
          onPressed: widget.onExit,
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppColors.ink),
        ),
        const SizedBox(width: 4),
        Text(
          'Spanish ${widget.level} checkpoint',
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const Spacer(),
        if (!_finished)
          Text(
            '${_currentIndex + 1} / ${_assessment.total}',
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
    final q = _question;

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
          const Text(
            'What does this word mean?',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            q.vocabulary.spanish,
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

  Widget _buildOption(int i, AssessmentQuestion q) {
    final isSelected = _selectedAnswer == i;
    final isCorrect = i == q.correctIndex;

    Color borderColor = AppColors.line;
    Color bgColor = AppColors.surface;
    IconData? trailing;
    Color? trailingColor;

    if (_answered) {
      if (isCorrect) {
        borderColor = AppColors.mint;
        bgColor = AppColors.mintSoft;
        trailing = Icons.check_circle_rounded;
        trailingColor = AppColors.mint;
      } else if (isSelected) {
        borderColor = Colors.red;
        bgColor = AppColors.amberSoft;
        trailing = Icons.cancel_rounded;
        trailingColor = Colors.red;
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _answered ? null : () => _selectAnswer(i),
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: 1.5),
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
    final score = _correctCount;
    final total = _assessment.total;
    final percent = total == 0 ? 0 : (score / total * 100).round();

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
              color: _passed
                  ? AppColors.mintSoft
                  : AppColors.amberSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              _passed
                  ? Icons.emoji_events_rounded
                  : Icons.school_rounded,
              color: _passed ? AppColors.mint : AppColors.amber,
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _passed ? 'Checkpoint passed!' : 'Not quite yet',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'You answered $score of $total correctly ($percent%).',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _passed
                ? 'Keep going — the next level is waiting.'
                : 'You need ${_assessment.requiredCorrect} correct to pass. Try again.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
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
                  label: const Text('Try again'),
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