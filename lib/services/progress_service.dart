import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProgressService extends ChangeNotifier {
  static const _completedKey = 'completed_lessons';

  Set<String> _completed = {};
  Set<String> get completed => _completed;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _completed = (prefs.getStringList(_completedKey) ?? []).toSet();
    notifyListeners();
  }

  Future<Set<String>> getCompletedLessons() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_completedKey) ?? []).toSet();
  }

  Future<void> markLessonComplete(String lessonId) async {
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_completedKey) ?? []).toSet();
    current.add(lessonId);
    await prefs.setStringList(_completedKey, current.toList());
    _completed = current;
    notifyListeners();
  }

  /// Clears every completed lesson from memory and storage.
  ///
  /// Used by SettingsView → "Reset lesson progress".
  Future<void> resetAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_completedKey);
    _completed = {};
    notifyListeners();
  }
}