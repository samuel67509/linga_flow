import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists assessment results: best score per level and whether
/// the level has been passed (>= 60%).
class AssessmentProgressService extends ChangeNotifier {
  static const String _storageKey = 'assessment_progress_v1';

  final Map<String, _LevelResult> _results = {};

  bool _loaded = false;
  bool get isLoaded => _loaded;

  Map<String, int> get bestScores =>
      {for (final e in _results.entries) e.key: e.value.bestCorrect};

  bool isPassed(String level) {
    return _results[level]?.passed ?? false;
  }

  int? bestScore(String level) => _results[level]?.bestCorrect;

  int? bestTotal(String level) => _results[level]?.total;

  /// Records a completed attempt. Keeps the best result.
  Future<void> recordResult({
    required String level,
    required int correct,
    required int total,
    required bool passed,
  }) async {
    final existing = _results[level];

    if (existing == null || correct > existing.bestCorrect) {
      _results[level] = _LevelResult(
        bestCorrect: correct,
        total: total,
        passed: existing?.passed == true || passed,
      );
      notifyListeners();
      await _persist();
    } else if (passed && existing.passed != true) {
      _results[level] = _LevelResult(
        bestCorrect: existing.bestCorrect,
        total: existing.total,
        passed: true,
      );
      notifyListeners();
      await _persist();
    }
  }

  Future<void> load() async {
    if (_loaded) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          _results[entry.key] = _LevelResult.fromJson(
            entry.value as Map<String, dynamic>,
          );
        }
      }
    } catch (e) {
      debugPrint('AssessmentProgressService load error: $e');
    }

    _loaded = true;
    notifyListeners();
  }

  /// Clears every stored assessment result from memory and storage.
  ///
  /// Used by SettingsView → "Clear assessment results".
  Future<void> clear() async {
    _results.clear();
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (e) {
      debugPrint('AssessmentProgressService clear error: $e');
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        {for (final e in _results.entries) e.key: e.value.toJson()},
      );
      await prefs.setString(_storageKey, encoded);
    } catch (e) {
      debugPrint('AssessmentProgressService persist error: $e');
    }
  }
}

class _LevelResult {
  const _LevelResult({
    required this.bestCorrect,
    required this.total,
    required this.passed,
  });

  final int bestCorrect;
  final int total;
  final bool passed;

  Map<String, dynamic> toJson() => {
        'bestCorrect': bestCorrect,
        'total': total,
        'passed': passed,
      };

  factory _LevelResult.fromJson(Map<String, dynamic> json) => _LevelResult(
        bestCorrect: json['bestCorrect'] as int? ?? 0,
        total: json['total'] as int? ?? 0,
        passed: json['passed'] as bool? ?? false,
      );
}