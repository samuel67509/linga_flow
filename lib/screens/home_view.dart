import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:linga_flow/theme/app_colors.dart';
import 'package:provider/provider.dart';

import '../data/lesson_repository.dart';
import '../models/lesson.dart';
import '../services/progress_service.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> with TickerProviderStateMixin {
  List<Lesson> _lessons = [];
  bool _loading = true;
  String? _loadError;
  String _selectedLevel = 'A1';

  static const List<String> _levels = ['A1', 'A2', 'B1', 'B2', 'C1'];

  late final AnimationController _orbController;
  late final AnimationController _pulseController;
  late final AnimationController _shimmerController;
  late final ScrollController _scrollController;

  double _scrollOffset = 0;

  @override
  void initState() {
    super.initState();

    _orbController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    _scrollController = ScrollController()
      ..addListener(() {
        setState(() => _scrollOffset = _scrollController.offset);
      });

    _loadDashboard();
  }

  @override
  void dispose() {
    _orbController.dispose();
    _pulseController.dispose();
    _shimmerController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    try {
      final lessons = await LessonRepository().loadAllLessons();
      if (!mounted) return;
      setState(() {
        _lessons = lessons;
        _loadError = null;
        _loading = false;
        if (!_lessons.any(
          (lesson) => lesson.level.toUpperCase() == _selectedLevel,
        )) {
          _selectedLevel = _levels.firstWhere(
            (level) => _lessons.any(
              (lesson) => lesson.level.toUpperCase() == level,
            ),
            orElse: () => 'A1',
          );
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _loading = false;
      });
      debugPrint('Dashboard error: $e');
    }
  }

  Future<void> _retryLoading() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    await _loadDashboard();
  }

  Future<void> _openLesson(String id) async {
    await context.push('/lesson/$id');
  }

  Set<String> get _completedSet => context.read<ProgressService>().completed;

  List<Lesson> get _levelLessons => _lessons
      .where((lesson) => lesson.level.toUpperCase() == _selectedLevel)
      .toList();

  int get _completedCount {
    final completed = _completedSet;
    return _levelLessons.where((lesson) => completed.contains(lesson.id)).length;
  }

  double get _progress {
    if (_levelLessons.isEmpty) return 0;
    return _completedCount / _levelLessons.length;
  }

  bool get _allCompleted =>
      _levelLessons.isNotEmpty && _completedCount == _levelLessons.length;

  Lesson? get _currentLesson {
    if (_levelLessons.isEmpty) return null;
    final completed = _completedSet;
    for (final lesson in _levelLessons) {
      if (!completed.contains(lesson.id)) return lesson;
    }
    return _levelLessons.first;
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  // --------------------------------------------------
  // BUILD
  // --------------------------------------------------
  @override
  Widget build(BuildContext context) {
    context.watch<ProgressService>();

    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 760;

    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.accent),
      );
    }

    if (_loadError != null) {
      return _buildErrorScreen();
    }

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      color: AppColors.accent,
      child: SingleChildScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _buildHeroBand(isMobile: isMobile),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 18 : 44,
                vertical: isMobile ? 26 : 36,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: _buildHomeBody(isMobile: isMobile),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeBody({required bool isMobile}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Entrance(index: 0, child: _buildCurrentLesson(isMobile: isMobile)),
        const SizedBox(height: 40),
        _Entrance(index: 1, child: _buildCurriculumHeader()),
        const SizedBox(height: 16),
        _Entrance(index: 2, child: _buildProgressCard()),
        const SizedBox(height: 14),
        _Entrance(index: 3, child: _buildCurriculum()),
        const SizedBox(height: 40),
        _Entrance(index: 4, child: _buildFooter()),
      ],
    );
  }

  // --------------------------------------------------
  // HERO BAND
  // --------------------------------------------------
  Widget _buildHeroBand({required bool isMobile}) {
    final parallax = -_scrollOffset * 0.35;

    return ClipRRect(
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFEDF0FF),
              Color(0xFFF6F0FF),
              AppColors.canvas,
            ],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _DotGridPainter())),
            Positioned(
              top: -140 + parallax,
              right: -100,
              child: AnimatedBuilder(
                animation: _orbController,
                builder: (_, __) {
                  final t = _orbController.value * 2 * math.pi;
                  return Transform.translate(
                    offset: Offset(math.sin(t) * 16, math.cos(t * 0.8) * 14),
                    child: Container(
                      height: 360,
                      width: 360,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppColors.violet.withOpacity(0.22),
                            AppColors.violet.withOpacity(0.0),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              bottom: -160 + parallax,
              left: -80,
              child: AnimatedBuilder(
                animation: _orbController,
                builder: (_, __) {
                  final t = _orbController.value * 2 * math.pi;
                  return Transform.translate(
                    offset: Offset(math.cos(t * 0.7) * 18, math.sin(t) * 12),
                    child: Container(
                      height: 300,
                      width: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppColors.pink.withOpacity(0.16),
                            AppColors.pink.withOpacity(0.0),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 18 : 44,
                isMobile ? 28 : 36,
                isMobile ? 18 : 44,
                isMobile ? 28 : 36,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.8),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppColors.accent.withOpacity(0.15),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  height: 6,
                                  width: 6,
                                  decoration: const BoxDecoration(
                                    color: AppColors.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    '${_greeting.toUpperCase()} · SPANISH $_selectedLevel',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.accent,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          _buildLevelSelector(),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.end,
                        children: [
                          Text(
                            'Learn a language,\nfind your ',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: isMobile ? 30 : 42,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.4,
                              height: 1.08,
                            ),
                          ),
                          ShimmerGradientText(
                            text: 'flow',
                            controller: _shimmerController,
                            fontSize: isMobile ? 30 : 42,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.4,
                          ),
                          Text(
                            '.',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: isMobile ? 30 : 42,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.4,
                              height: 1.08,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Text(
                          'Bite-sized lessons, real progress. Keep the momentum going and watch your Spanish come to life.',
                          style: TextStyle(
                            color: AppColors.inkSoft,
                            fontSize: isMobile ? 13 : 14,
                            height: 1.55,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _heroStat(
                            icon: Icons.menu_book_rounded,
                            label: '${_levelLessons.length} lessons',
                            tint: AppColors.accent,
                            bg: AppColors.accentSoft,
                          ),
                          _heroStat(
                            icon: Icons.check_circle_rounded,
                            label: '$_completedCount completed',
                            tint: AppColors.mint,
                            bg: AppColors.mintSoft,
                          ),
                          _heroStat(
                            icon: Icons.bolt_rounded,
                            label: '${(_progress * 100).round()}% this level',
                            tint: AppColors.amber,
                            bg: AppColors.amberSoft,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLevelSelector() {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.line),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedLevel,
          borderRadius: BorderRadius.circular(12),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.muted,
            size: 18,
          ),
          items: _levels.map((level) {
            final available = _lessons.any(
              (lesson) => lesson.level.toUpperCase() == level,
            );
            return DropdownMenuItem(
              value: level,
              enabled: available,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🇪🇸', style: TextStyle(fontSize: 13)),
                  const SizedBox(width: 8),
                  Text(
                    'Spanish $level',
                    style: TextStyle(
                      fontSize: 12,
                      color: available ? AppColors.ink : AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (value) {
            if (value == null) return;
            setState(() => _selectedLevel = value);
          },
        ),
      ),
    );
  }

  Widget _heroStat({
    required IconData icon,
    required String label,
    required Color tint,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.85),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 22,
            width: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, size: 12, color: tint),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // CURRENT LESSON
  // --------------------------------------------------
  Widget _buildCurrentLesson({required bool isMobile}) {
    final lesson = _currentLesson;
    if (lesson == null) return _buildEmptyState();

    final completed = _completedSet.contains(lesson.id);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.accent, AppColors.violet, AppColors.pink],
          stops: [0.0, 0.6, 1.0],
        ),
        borderRadius: BorderRadius.circular(AppColors.radius),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withOpacity(0.30),
            blurRadius: 34,
            offset: const Offset(0, 16),
          ),
          BoxShadow(
            color: AppColors.pink.withOpacity(0.18),
            blurRadius: 40,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -60,
            right: -40,
            child: Container(
              height: 220,
              width: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.10),
              ),
            ),
          ),
          Positioned(
            bottom: -80,
            left: -40,
            child: Container(
              height: 180,
              width: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.06),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(isMobile ? 22 : 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedBuilder(
                            animation: _pulseController,
                            builder: (_, __) {
                              final t = _pulseController.value;
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white
                                      .withOpacity(0.18 + 0.08 * t),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white
                                        .withOpacity(0.25 + 0.15 * t),
                                  ),
                                ),
                                child: const Text(
                                  'UP NEXT',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'SPANISH $_selectedLevel',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.85),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 58,
                      width: 58,
                      child: CustomPaint(
                        painter: _ProgressRingPainter(
                          progress: _progress,
                          trackColor: Colors.white.withOpacity(0.22),
                          progressColor: Colors.white,
                        ),
                        child: Center(
                          child: Text(
                            '${(_progress * 100).round()}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  lesson.title,
                  style: TextStyle(
                    fontSize: isMobile ? 22 : 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    height: 1.18,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Text(
                    lesson.description,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.86),
                      fontSize: 13,
                      height: 1.55,
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                _buildLearningPath(),
                const SizedBox(height: 26),
                Row(
                  children: [
                    _PressScaleButton(
                      onPressed: () => _openLesson(lesson.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 15,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.12),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              completed ? 'Review lesson' : 'Continue lesson',
                              style: const TextStyle(
                                color: AppColors.accent,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: AppColors.accent,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    if (_allCompleted)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.25),
                          ),
                        ),
                        child: const Text(
                          'Level completed!',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLearningPath() {
    const stages = [
      ('Learn', 'Vocabulary'),
      ('Listen', 'Audio practice'),
      ('Practise', 'Exercises'),
      ('Review', 'Lesson test'),
    ];

    return Column(
      children: [
        Row(
          children: [
            for (int i = 0; i < stages.length; i++) ...[
              Container(
                height: 20,
                width: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i == 0
                      ? Colors.white
                      : Colors.white.withOpacity(0.18),
                ),
                child: Icon(
                  i == 0 ? Icons.check_rounded : Icons.circle,
                  color: i == 0
                      ? AppColors.accent
                      : Colors.white.withOpacity(0.55),
                  size: i == 0 ? 13 : 6,
                ),
              ),
              if (i != stages.length - 1)
                Expanded(
                  child: Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    color: Colors.white.withOpacity(0.18),
                  ),
                ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final stage in stages)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stage.$1,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      stage.$2,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.72),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  // --------------------------------------------------
  // CURRICULUM
  // --------------------------------------------------
  Widget _buildCurriculumHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your curriculum',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              SizedBox(height: 5),
              Text(
                'Follow your learning journey lesson by lesson.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '${_levelLessons.length} lessons',
            style: const TextStyle(
              color: AppColors.accent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                'Level progress',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mintSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${(_progress * 100).round()}%',
                  style: const TextStyle(
                    color: AppColors.mint,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: _progress),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (_, value, __) => LinearProgressIndicator(
                value: value,
                minHeight: 7,
                backgroundColor: const Color(0xFFEDF0F6),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.accent,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                '$_completedCount completed',
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
              const Spacer(),
              Text(
                '${_levelLessons.length - _completedCount} remaining',
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCurriculum() {
    final lessons = _levelLessons;
    if (lessons.isEmpty) return _buildEmptyState();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          for (int i = 0; i < lessons.length; i++)
            _buildLessonRow(lesson: lessons[i], index: i, lessons: lessons),
        ],
      ),
    );
  }

  Widget _buildLessonRow({
    required Lesson lesson,
    required int index,
    required List<Lesson> lessons,
  }) {
    final completed = _completedSet.contains(lesson.id);
    final locked = lessons
        .take(index)
        .any((previous) => !_completedSet.contains(previous.id));
    final active = !completed && !locked;

    final Color statusColor =
        completed ? AppColors.mint : active ? AppColors.accent : AppColors.muted;
    final Color statusBg = completed
        ? AppColors.mintSoft
        : active
            ? AppColors.accentSoft
            : const Color(0xFFF1F3F8);
    final String status =
        completed ? 'Completed' : active ? 'In progress' : 'Locked';
    final IconData statusIcon = completed
        ? Icons.check_rounded
        : active
            ? Icons.play_arrow_rounded
            : Icons.lock_rounded;

    return _HoverLift(
      enabled: !locked,
      accent: active,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: locked ? null : () => _openLesson(lesson.id),
          borderRadius: BorderRadius.circular(13),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            decoration: BoxDecoration(
              color: active ? const Color(0xFFFAFBFF) : Colors.transparent,
              border: Border(
                bottom: BorderSide(
                  color: index == lessons.length - 1
                      ? Colors.transparent
                      : AppColors.line,
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  height: 34,
                  width: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lesson.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: locked ? AppColors.muted : AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        lesson.description,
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
                const SizedBox(width: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: 26,
                      width: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: statusBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(statusIcon, color: statusColor, size: 14),
                    ),
                    if (MediaQuery.sizeOf(context).width > 520) ...[
                      const SizedBox(width: 8),
                      Text(
                        status,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // EMPTY / ERROR / FOOTER
  // --------------------------------------------------
  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(AppColors.radius),
        boxShadow: AppColors.cardShadow,
      ),
      child: const Column(
        children: [
          Icon(Icons.menu_book_rounded, color: AppColors.accent, size: 38),
          SizedBox(height: 12),
          Text(
            'No lessons available',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'There are currently no lessons for this level.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorScreen() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 45,
              color: AppColors.amber,
            ),
            const SizedBox(height: 15),
            const Text(
              'Unable to load LingaFlow',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _loadError ?? 'An unexpected error occurred.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _retryLoading,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Text(
          'LINGAFLOW  •  LEARN LANGUAGES. FIND YOUR FLOW.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFFB0B7C3),
            fontSize: 9,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// SHIMMER GRADIENT TEXT
// --------------------------------------------------
class ShimmerGradientText extends StatelessWidget {
  const ShimmerGradientText({
    super.key,
    required this.text,
    required this.controller,
    required this.fontSize,
    required this.fontWeight,
    required this.letterSpacing,
  });

  final String text;
  final AnimationController controller;
  final double fontSize;
  final FontWeight fontWeight;
  final double letterSpacing;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        final t = controller.value;
        final shift = (t * 2) - 1;
        return ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(-1 + shift, 0),
            end: Alignment(1 + shift, 0),
            colors: const [
              AppColors.accent,
              AppColors.violet,
              AppColors.pink,
              AppColors.violet,
              AppColors.accent,
            ],
            stops: const [0.0, 0.3, 0.5, 0.7, 1.0],
          ).createShader(bounds),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: fontWeight,
              letterSpacing: letterSpacing,
              height: 1.08,
            ),
          ),
        );
      },
    );
  }
}

// --------------------------------------------------
// STAGGERED ENTRANCE
// --------------------------------------------------
class _Entrance extends StatelessWidget {
  const _Entrance({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + index * 90),
      curve: Curves.easeOutCubic,
      builder: (_, value, __) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 18),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

// --------------------------------------------------
// PRESS SCALE BUTTON
// --------------------------------------------------
class _PressScaleButton extends StatefulWidget {
  const _PressScaleButton({required this.onPressed, required this.child});

  final VoidCallback onPressed;
  final Widget child;

  @override
  State<_PressScaleButton> createState() => _PressScaleButtonState();
}

class _PressScaleButtonState extends State<_PressScaleButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

// --------------------------------------------------
// HOVER LIFT
// --------------------------------------------------
class _HoverLift extends StatefulWidget {
  const _HoverLift({
    required this.child,
    this.enabled = true,
    this.accent = false,
  });

  final Widget child;
  final bool enabled;
  final bool accent;

  @override
  State<_HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<_HoverLift> {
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hover ? -1.5 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          border: Border(
            left: BorderSide(
              color: widget.accent && _hover
                  ? AppColors.accent
                  : Colors.transparent,
              width: 3,
            ),
          ),
          boxShadow: _hover
              ? [
                  BoxShadow(
                    color: AppColors.ink.withOpacity(0.06),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: widget.child,
      ),
    );
  }
}

// --------------------------------------------------
// PROGRESS RING
// --------------------------------------------------
class _ProgressRingPainter extends CustomPainter {
  _ProgressRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 5.0;
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (size.width - stroke) / 2;

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    final arc = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, track);

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        arc,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter old) {
    return old.progress != progress ||
        old.trackColor != trackColor ||
        old.progressColor != progressColor;
  }
}

// --------------------------------------------------
// DOT GRID PAINTER
// --------------------------------------------------
class _DotGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x144F46E5)
      ..style = PaintingStyle.fill;

    const spacing = 26.0;
    const dot = 1.4;

    for (double x = 0; x < size.width; x += spacing) {
      for (double y = 0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), dot, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}