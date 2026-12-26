import 'vocabulary.dart';

/// A single question in an assessment, derived from a vocabulary word.
class AssessmentQuestion {
  const AssessmentQuestion({
    required this.vocabulary,
    required this.options,
    required this.correctIndex,
  });

  final Vocabulary vocabulary;
  final List<String> options;
  final int correctIndex;
}

/// A level checkpoint: a mixed quiz drawn from every lesson in a level.
class Assessment {
  const Assessment({
    required this.level,
    required this.questions,
    required this.requiredCorrect,
  });

  final String level;
  final List<AssessmentQuestion> questions;

  /// Number of correct answers needed to pass (60% by default).
  final int requiredCorrect;

  bool get isEmpty => questions.isEmpty;
  int get total => questions.length;
}