import 'vocabulary.dart';

/// A single practice question.
class PracticeQuestion {
  const PracticeQuestion({
    required this.vocabulary,
    required this.options,
    required this.correctIndex,
    this.mode = PracticeMode.reading,
  });

  final Vocabulary vocabulary;
  final List<String> options;
  final int correctIndex;
  final PracticeMode mode;
}

/// The kind of practice being run.
enum PracticeMode {
  /// See Spanish, pick English.
  reading,

  /// Hear the word (TTS), pick Spanish.
  listening,

  /// See English, pick Spanish.
  reverse,
  speaking,
}

/// A self-contained practice run.
class PracticeSession {
  const PracticeSession({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.mode,
    required this.questions,
  });

  final String id;
  final String title;
  final String subtitle;
  final PracticeMode mode;
  final List<PracticeQuestion> questions;

  bool get isEmpty => questions.isEmpty;
  int get total => questions.length;
  int get requiredCorrect => (questions.length * 0.6).ceil();
}