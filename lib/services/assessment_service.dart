import 'dart:math';

import '../data/lesson_repository.dart';
import '../models/assessment.dart';
import '../models/lesson.dart';
import '../models/vocabulary.dart';

/// Builds level assessments by pooling vocabulary from every lesson
/// in a level and generating multiple-choice questions.
class AssessmentService {
  AssessmentService._();

  static final AssessmentService instance = AssessmentService._();

  static const List<String> levels = ['A1', 'A2', 'B1', 'B2', 'C1'];

  /// Builds an assessment for [level] from the given [lessons].
  ///
  /// Each vocabulary word becomes one question with 4 options
  /// (the correct English meaning + 3 distractors drawn from the
  /// same pool). Questions are shuffled.
  Assessment buildAssessment({
    required String level,
    required List<Lesson> lessons,
    int? questionCount,
  }) {
    final pool = <Vocabulary>[];
    for (final lesson in lessons) {
      if (lesson.level.toUpperCase() == level.toUpperCase()) {
        pool.addAll(lesson.vocabulary);
      }
    }

    if (pool.isEmpty) {
      return Assessment(
        level: level,
        questions: const [],
        requiredCorrect: 0,
      );
    }

    final rng = Random();

    // Build a question for every word, then cap at questionCount.
    final allQuestions = <AssessmentQuestion>[];
    for (final vocab in pool) {
      final distractors = pool
          .where((v) => v.spanish != vocab.spanish)
          .map((v) => v.english)
          .where((word) => word != vocab.english)
          .toSet()
          .toList()
        ..shuffle(rng);

      final options = [vocab.english, ...distractors.take(3)]..shuffle(rng);

      allQuestions.add(
        AssessmentQuestion(
          vocabulary: vocab,
          options: options,
          correctIndex: options.indexOf(vocab.english),
        ),
      );
    }

    allQuestions.shuffle(rng);

    final questions = questionCount != null &&
            questionCount < allQuestions.length
        ? allQuestions.take(questionCount).toList()
        : allQuestions;

    final requiredCorrect = (questions.length * 0.6).ceil();

    return Assessment(
      level: level,
      questions: questions,
      requiredCorrect: requiredCorrect,
    );
  }

  /// Convenience: loads the catalogue and builds an assessment for
  /// [level]. Used when the view needs a fresh build.
  Future<Assessment> buildForLevel(String level) async {
    final lessons = await LessonRepository().loadAllLessons();
    return buildAssessment(level: level, lessons: lessons);
  }
}