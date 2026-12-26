import 'vocabulary.dart';

/// A vocabulary word the learner has bookmarked, together with the
/// lesson it came from so the Saved Words screen can show context.
class SavedWord {
  const SavedWord({
    required this.vocabulary,
    required this.lessonId,
    required this.lessonTitle,
    required this.savedAt,
  });

  final Vocabulary vocabulary;
  final String lessonId;
  final String lessonTitle;
  final DateTime savedAt;

  /// Stable key for dedupe/lookup — a word is identified by its
  /// Spanish text within a lesson.
  String get key => '$lessonId::${vocabulary.spanish}';

  Map<String, dynamic> toJson() => {
        'vocabulary': vocabulary.toJson(),
        'lessonId': lessonId,
        'lessonTitle': lessonTitle,
        'savedAt': savedAt.toIso8601String(),
      };

  factory SavedWord.fromJson(Map<String, dynamic> json) => SavedWord(
        vocabulary:
            Vocabulary.fromJson(json['vocabulary'] as Map<String, dynamic>),
        lessonId: json['lessonId'] as String,
        lessonTitle: json['lessonTitle'] as String,
        savedAt: DateTime.parse(json['savedAt'] as String),
      );
}