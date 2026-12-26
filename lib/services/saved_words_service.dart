import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/saved_words.dart';

/// Persists bookmarked vocabulary words.
///
/// Mirrors ProgressService: a ChangeNotifier backed by
/// SharedPreferences, provided via ChangeNotifierProvider in
/// main.dart. Any widget that calls context.watch<SavedWordsService>()
/// rebuilds when a word is saved or removed.
class SavedWordsService extends ChangeNotifier {
  static const String _storageKey = 'saved_words_v1';

  final Map<String, SavedWord> _words = {};

  bool _loaded = false;
  bool get isLoaded => _loaded;

  /// All saved words, newest first.
  List<SavedWord> get words {
    final list = _words.values.toList()
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return list;
  }

  int get count => _words.length;

  bool isSaved(String lessonId, String spanish) {
    return _words.containsKey('$lessonId::$spanish');
  }

  /// Loads persisted words. Called once in main() before runApp.
  Future<void> load() async {
    if (_loaded) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        for (final entry in decoded) {
          final word = SavedWord.fromJson(entry as Map<String, dynamic>);
          _words[word.key] = word;
        }
      }
    } catch (e) {
      debugPrint('SavedWordsService load error: $e');
    }

    _loaded = true;
    notifyListeners();
  }

  /// Toggles a word. Returns true if it is now saved, false if removed.
  Future<bool> toggle(SavedWord word) async {
    final key = word.key;
    final nowSaved = !_words.containsKey(key);

    if (nowSaved) {
      _words[key] = word;
    } else {
      _words.remove(key);
    }

    notifyListeners();
    await _persist();
    return nowSaved;
  }

  Future<void> remove(SavedWord word) async {
    _words.remove(word.key);
    notifyListeners();
    await _persist();
  }

  Future<void> clear() async {
    _words.clear();
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        _words.values.map((w) => w.toJson()).toList(),
      );
      await prefs.setString(_storageKey, encoded);
    } catch (e) {
      debugPrint('SavedWordsService persist error: $e');
    }
  }
}