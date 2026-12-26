import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/lesson.dart';
import '../data/lesson_repository.dart';
import '../services/progress_service.dart';
import '../theme/app_colors.dart';
import '../widgets/section_empty_state.dart';

/// Body for the "All Lessons" sidebar section.
/// Rendered inside AppShell's content slot — no Scaffold of its own.
class AllLessonsView extends StatefulWidget {
  const AllLessonsView({super.key});

  @override
  State<AllLessonsView> createState() => _AllLessonsViewState();
}

class _AllLessonsViewState extends State<AllLessonsView> {
  List<Lesson> _lessons = [];
  bool _loading = true;
  String? _error;

  static const List<String> _levels = ['A1', 'A2', 'B1', 'B2', 'C1'];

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

  @override
  Widget build(BuildContext context) {
    context.watch<ProgressService>();
    final completed = context.read<ProgressService>().completed;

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
        title: 'Unable to load lessons',
        message: _error!,
      );
    }

    if (_lessons.isEmpty) {
      return const SectionEmptyState(
        icon: Icons.menu_book_rounded,
        title: 'No lessons yet',
        message: 'There are no lessons in the catalogue.',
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
              for (final level in _levels)
                if (_lessons.any((l) => l.level.toUpperCase() == level))
                  _buildLevelGroup(level, completed),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLevelGroup(String level, Set<String> completed) {
    final levelLessons = _lessons
        .where((l) => l.level.toUpperCase() == level)
        .toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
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
                  level,
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${levelLessons.length} lessons',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.line),
              boxShadow: AppColors.cardShadow,
            ),
            child: Column(
              children: [
                for (int i = 0; i < levelLessons.length; i++)
                  _LessonTile(
                    lesson: levelLessons[i],
                    index: i,
                    isLast: i == levelLessons.length - 1,
                    completed: completed.contains(levelLessons[i].id),
                    onTap: () =>
                        context.push('/lesson/${levelLessons[i].id}'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.lesson,
    required this.index,
    required this.isLast,
    required this.completed,
    required this.onTap,
  });

  final Lesson lesson;
  final int index;
  final bool isLast;
  final bool completed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isLast ? Colors.transparent : AppColors.line,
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
                  color: completed
                      ? AppColors.mintSoft
                      : AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    color: completed ? AppColors.mint : AppColors.accent,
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
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 3),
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
              const SizedBox(width: 10),
              Icon(
                completed
                    ? Icons.check_circle_rounded
                    : Icons.chevron_right_rounded,
                color: completed ? AppColors.mint : AppColors.muted,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}