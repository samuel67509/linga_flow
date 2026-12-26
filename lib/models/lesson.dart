
import 'vocabulary.dart';

class Lesson {
  final String id;
  final String title;
  final String description;
  final String level;
  final List<Vocabulary> vocabulary;

  const Lesson({
    required this.id,
    required this.title,
    required this.description,
    required this.level,
    required this.vocabulary,
  });

  factory Lesson.fromJson(
    Map<String, dynamic> json, {
    required String level,
  }) {
    return Lesson(
      id: '${level.toLowerCase()}-${json['id']}',
      title: json['title'] as String,
      description: json['description'] as String,
      level: level,
      vocabulary: (json['vocabulary'] as List<dynamic>? ?? [])
          .map(
            (item) => Vocabulary.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .toList(),
    );
  }
}
