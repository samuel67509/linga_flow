
import 'dart:convert';
import 'package:flutter/services.dart';

import '../models/lesson.dart';

class LessonRepository {
  static const String _basePath = 'assets/content/es';

  static const List<String> _levels = [
    'a1',
    'a2',
    'b1',
    'b2',
    'c1',
  ];

  // --------------------------------------------------
  // CACHES
  // --------------------------------------------------

  /// Per-level cache: level -> list of lessons.
  static final Map<String, List<Lesson>> _levelCache = {};

  /// Flattened cache across all levels.
  static List<Lesson>? _allCache;

  /// Flat index: lessonId -> position in _allCache.
  static Map<String, int>? _indexCache;

  /// Clears all caches.
  static void clearCache() {
    _levelCache.clear();
    _allCache = null;
    _indexCache = null;
  }

  // --------------------------------------------------
  // PUBLIC API
  // --------------------------------------------------

  /// Loads all lessons for a single level.
  /// Uses lowercase filenames: a1.json, a2.json, etc.
  Future<List<Lesson>> loadLessons(String level) async {
    final key = level.toLowerCase();

    if (!_levels.contains(key)) {
      throw ArgumentError('Unsupported lesson level: $level');
    }

    final cached = _levelCache[key];

    if (cached != null) return cached;

    final filePath = '$_basePath/$key.json';

    try {
      final jsonString = await rootBundle.loadString(filePath);

      if (jsonString.trim().isEmpty) {
        throw FormatException('The JSON file is empty: $filePath');
      }

      final Map<String, dynamic> data =
          jsonDecode(jsonString) as Map<String, dynamic>;

      final course = data['course'] as Map<String, dynamic>;
      final units = data['units'] as List<dynamic>;

      final courseLevel = course['level'] as String;

      final lessons = units.map((unit) {
        return Lesson.fromJson(
          unit as Map<String, dynamic>,
          level: courseLevel,
        );
      }).toList();

      _levelCache[key] = lessons;

      return lessons;
    } catch (e) {
      throw Exception(
        'Failed to load $filePath. '
        'Please check the file exists and contains valid JSON. '
        'Error: $e',
      );
    }
  }

  /// Loads all lessons across all levels, in level order.
  /// Also builds the lesson ID index.
  Future<List<Lesson>> loadAllLessons() async {
    final cached = _allCache;

    if (cached != null) return cached;

    final results = await Future.wait(
      _levels.map(loadLessons),
    );

    final flat = results.expand((lessons) => lessons).toList();

    _allCache = flat;

    _indexCache = {
      for (var i = 0; i < flat.length; i++)
        flat[i].id: i,
    };

    return flat;
  }

  /// Loads a single lesson by ID.
  /// Returns null if the lesson is not found.
  Future<Lesson?> loadLessonById(String id) async {
    final all = await loadAllLessons();

    final idx = _indexCache?[id];

    if (idx == null || idx < 0 || idx >= all.length) {
      return null;
    }

    return all[idx];
  }

  /// Returns the next lesson ID, or null if unavailable.
  Future<String?> nextLessonId(String id) async {
    final all = await loadAllLessons();

    final idx = _indexCache?[id];

    if (idx == null || idx >= all.length - 1) {
      return null;
    }

    return all[idx + 1].id;
  }

  /// Returns the previous lesson ID, or null if unavailable.
  Future<String?> previousLessonId(String id) async {
    final all = await loadAllLessons();

    final idx = _indexCache?[id];

    if (idx == null || idx <= 0) {
      return null;
    }

    return all[idx - 1].id;
  }
}
