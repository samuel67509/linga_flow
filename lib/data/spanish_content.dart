import '../models/lesson.dart';
import '../models/vocabulary.dart';

final List<Lesson> spanishLessons = [
  Lesson(
    id: 'greetings_1',
    title: 'Basic Greetings',
    description: 'Learn common Spanish greetings',
    level: 'Beginner',
    vocabulary: const [
      Vocabulary(spanish: 'Hola', english: 'Hello', pronunciation: 'OH-lah'),
      Vocabulary(spanish: 'Buenos días', english: 'Good morning', pronunciation: 'BWEH-nos DEE-as'),
      Vocabulary(spanish: 'Buenas tardes', english: 'Good afternoon'),
      Vocabulary(spanish: 'Buenas noches', english: 'Good evening/night'),
      Vocabulary(spanish: 'Adiós', english: 'Goodbye'),
    ],
  ),
  Lesson(
    id: 'numbers_1',
    title: 'Numbers 1–10',
    description: 'Count from one to ten in Spanish',
    level: 'Beginner',
    vocabulary: const [
      Vocabulary(spanish: 'Uno', english: 'One'),
      Vocabulary(spanish: 'Dos', english: 'Two'),
      Vocabulary(spanish: 'Tres', english: 'Three'),
      Vocabulary(spanish: 'Cuatro', english: 'Four'),
      Vocabulary(spanish: 'Cinco', english: 'Five'),
    ],
  ),
];