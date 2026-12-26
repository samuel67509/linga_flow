import 'dart:math';

import '../data/lesson_repository.dart';
import '../models/lesson.dart';
import '../models/practice_session.dart';
import '../models/saved_words.dart';
import '../models/vocabulary.dart';

/// Builds practice sessions:
///   • saved-words drill  — from SavedWordsService
///   • lesson drill       — from a single lesson's vocabulary
///   • listening drill    — from a lesson's vocabulary, TTS prompt
class PracticeService {
  PracticeService._();

  static final PracticeService instance = PracticeService._();

  static const int _maxQuestions = 12;

  /// Reading drill: see Spanish, pick English.
  PracticeSession savedWordsReading(List<SavedWord> words) {
    final pool = words.map((w) => w.vocabulary).toList();
    return _build(
      id: 'saved-reading',
      title: 'Saved words drill',
      subtitle: '${pool.length} word${pool.length == 1 ? '' : 's'} from your list',
      mode: PracticeMode.reading,
      pool: pool,
      promptIsSpanish: true,
    );
  }

  /// Reverse drill: see English, pick Spanish.
  PracticeSession savedWordsReverse(List<SavedWord> words) {
    final pool = words.map((w) => w.vocabulary).toList();
    return _build(
      id: 'saved-reverse',
      title: 'Reverse drill',
      subtitle: 'Recall the Spanish for each English word',
      mode: PracticeMode.reverse,
      pool: pool,
      promptIsSpanish: false,
    );
  }

  /// Listening drill: hear a word, pick the Spanish you heard.
  PracticeSession savedWordsListening(List<SavedWord> words) {
    final pool = words.map((w) => w.vocabulary).toList();
    return _build(
      id: 'saved-listening',
      title: 'Listening drill',
      subtitle: 'Hear the word, pick what you heard',
      mode: PracticeMode.listening,
      pool: pool,
      promptIsSpanish: true,
      showPromptText: false,
    );
  }
  /// Speaking drill: hear the word, repeat it, get a score.
PracticeSession savedWordsSpeaking(List<SavedWord> words) {
  final pool = words.map((w) => w.vocabulary).toList();
  return _build(
    id: 'saved-speaking',
    title: 'Speak it',
    subtitle: 'Say each word out loud and get a score',
    mode: PracticeMode.speaking,
    pool: pool,
    promptIsSpanish: true,
  );
}

  /// Lesson drill from a single lesson's vocabulary.
  PracticeSession lessonDrill(Lesson lesson, {PracticeMode mode = PracticeMode.reading}) {
    return _build(
      id: 'lesson-${lesson.id}-${mode.name}',
      title: lesson.title,
      subtitle: '${lesson.level} · ${lesson.vocabulary.length} words',
      mode: mode,
      pool: lesson.vocabulary,
      promptIsSpanish: mode != PracticeMode.reverse,
      showPromptText: mode != PracticeMode.listening,
    );
  }

  /// Loads every lesson so the view can list drill-able lessons.
  Future<List<Lesson>> loadLessons() async {
    return LessonRepository().loadAllLessons();
  }

  // --------------------------------------------------

  PracticeSession _build({
    required String id,
    required String title,
    required String subtitle,
    required PracticeMode mode,
    required List<Vocabulary> pool,
    required bool promptIsSpanish,
    bool showPromptText = true,
  }) {
    if (pool.isEmpty) {
      return PracticeSession(
        id: id,
        title: title,
        subtitle: subtitle,
        mode: mode,
        questions: const [],
      );
    }

    final rng = Random();
    final deduped = <Vocabulary>[];
    final seen = <String>{};
    for (final v in pool) {
      if (seen.add(v.spanish)) deduped.add(v);
    }

    final questions = <PracticeQuestion>[];
    for (final vocab in deduped) {
      final answer = promptIsSpanish ? vocab.english : vocab.spanish;

      final distractors = deduped
          .where((v) => v.spanish != vocab.spanish)
          .map((v) => promptIsSpanish ? v.english : v.spanish)
          .where((w) => w != answer)
          .toSet()
          .toList()
        ..shuffle(rng);

      final options = [answer, ...distractors.take(3)]..shuffle(rng);

      questions.add(
        PracticeQuestion(
          vocabulary: vocab,
          options: options,
          correctIndex: options.indexOf(answer),
          mode: mode,
        ),
      );
    }

    questions.shuffle(rng);
    final capped = questions.length > _maxQuestions
        ? questions.take(_maxQuestions).toList()
        : questions;

    return PracticeSession(
      id: id,
      title: title,
      subtitle: subtitle,
      mode: mode,
      questions: capped,
    );
  }
}