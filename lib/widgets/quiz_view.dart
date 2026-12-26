import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../models/lesson.dart';
import '../models/vocabulary.dart';
import '../services/progress_service.dart';

class QuizView extends StatelessWidget {
  final Vocabulary vocab;
  final Lesson lesson;
  final int? selectedAnswer;
  final bool answered;
  final ValueChanged<int> onSelect;

  const QuizView({
    super.key,
    required this.vocab,
    required this.lesson,
    required this.selectedAnswer,
    required this.answered,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    // Build 4 options: correct + 3 distractors from the same lesson
    final distractors = lesson.vocabulary
        .where((v) => v.spanish != vocab.spanish)
        .map((v) => v.english)
        .toList()
      ..shuffle();
    final options = <String>[
      vocab.english,
      ...distractors.take(3),
    ]..shuffle();
    final correctIndex = options.indexOf(vocab.english);

    final theme = Theme.of(context);

    return Column(
      children: [
        Text(
          'Quick check',
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'What does "${vocab.spanish}" mean?',
          style: theme.textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),

        // Options
        ...List.generate(options.length, (i) {
          final isSelected = selectedAnswer == i;
          final isCorrect = i == correctIndex;

          Color? borderColor;
          Color? bgColor;
          if (answered) {
            if (isCorrect) {
              borderColor = Colors.green;
              bgColor = Colors.green.withOpacity(0.08);
            } else if (isSelected) {
              borderColor = Colors.red;
              bgColor = Colors.red.withOpacity(0.08);
            }
          }

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GestureDetector(
              onTap: answered ? null : () => onSelect(i),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: bgColor ?? Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: borderColor ?? Colors.grey.shade300,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        options[i],
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                    if (answered && isCorrect)
                      const Icon(Icons.check_circle, color: Colors.green),
                    if (answered && isSelected && !isCorrect)
                      const Icon(Icons.cancel, color: Colors.red),
                  ],
                ),
              ),
            ),
          );
        }),

        const SizedBox(height: 16),

        // Finish button (only after answering)
        if (answered)
          ElevatedButton(
            onPressed: () async {
              await context
                  .read<ProgressService>()
                  .markLessonComplete(lesson.id);
              if (context.mounted) context.pop();
            },
            child: const Text('Finish lesson'),
          ),
      ],
    );
  }
}