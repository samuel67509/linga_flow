import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User preferences: audio, practice, and app behavior.
///
/// Persists to SharedPreferences. Watched by SettingsView and read by
/// TtsService / PracticeService so changes take effect immediately.
class SettingsService extends ChangeNotifier {
  static const String _keySpeechRate = 'settings_speech_rate';
  static const String _keyPitch = 'settings_pitch';
  static const String _keyLocale = 'settings_locale';
  static const String _keyQuestionsPerSession = 'settings_questions_per_session';
  static const String _keyPassThreshold = 'settings_pass_threshold';
  static const String _keyAutoPlay = 'settings_auto_play';
  static const String _keyHaptics = 'settings_haptics';
  static const String _keyVoiceName = 'settings_voice_name';
  static const String _keyVoiceLocale = 'settings_voice_locale';

  // ---- Audio ----
  double _speechRate = 0.45;
  double _pitch = 1.0;
  String _ttsLocale = 'es-ES';
  bool _autoPlay = false;

  /// Explicit voice chosen by the user. Null means "use the system
  /// default for [_ttsLocale]".
  String? _voiceName;
  String? _voiceLocale;

  // ---- Practice ----
  int _questionsPerSession = 12;
  double _passThreshold = 0.6;

  // ---- Feedback ----
  bool _haptics = true;

  bool _loaded = false;
  bool get isLoaded => _loaded;

  // Getters
  double get speechRate => _speechRate;
  double get pitch => _pitch;
  String get ttsLocale => _ttsLocale;
  bool get autoPlay => _autoPlay;
  int get questionsPerSession => _questionsPerSession;
  double get passThreshold => _passThreshold;
  bool get haptics => _haptics;

  String? get voiceName => _voiceName;
  String? get voiceLocale => _voiceLocale;

  /// True when the user has picked a specific voice (not "system default").
  bool get hasExplicitVoice =>
      _voiceName != null && _voiceLocale != null;

  /// Locale shown in the UI, e.g. "Spanish (Spain)".
  String get ttsLocaleLabel {
    switch (_ttsLocale) {
      case 'es-ES':
        return 'Spanish (Spain)';
      case 'es-MX':
        return 'Spanish (Mexico)';
      case 'es-AR':
        return 'Spanish (Argentina)';
      case 'es-CO':
        return 'Spanish (Colombia)';
      default:
        return _ttsLocale;
    }
  }

  static const List<(String, String)> availableLocales = [
    ('es-ES', 'Spanish (Spain)'),
    ('es-MX', 'Spanish (Mexico)'),
    ('es-AR', 'Spanish (Argentina)'),
    ('es-CO', 'Spanish (Colombia)'),
  ];

  Future<void> load() async {
    if (_loaded) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      _speechRate = prefs.getDouble(_keySpeechRate) ?? 0.45;
      _pitch = prefs.getDouble(_keyPitch) ?? 1.0;
      _ttsLocale = prefs.getString(_keyLocale) ?? 'es-ES';
      _autoPlay = prefs.getBool(_keyAutoPlay) ?? false;
      _questionsPerSession =
          prefs.getInt(_keyQuestionsPerSession) ?? 12;
      _passThreshold = prefs.getDouble(_keyPassThreshold) ?? 0.6;
      _haptics = prefs.getBool(_keyHaptics) ?? true;
      _voiceName = prefs.getString(_keyVoiceName);
      _voiceLocale = prefs.getString(_keyVoiceLocale);
    } catch (e) {
      debugPrint('SettingsService load error: $e');
    }

    _loaded = true;
    notifyListeners();
  }

  Future<void> setSpeechRate(double value) async {
    _speechRate = value.clamp(0.2, 0.6);
    notifyListeners();
    await _persistDouble(_keySpeechRate, _speechRate);
  }

  Future<void> setPitch(double value) async {
    _pitch = value.clamp(0.7, 1.3);
    notifyListeners();
    await _persistDouble(_keyPitch, _pitch);
  }

  Future<void> setTtsLocale(String value) async {
    _ttsLocale = value;
    notifyListeners();
    await _persistString(_keyLocale, value);
  }

  Future<void> setAutoPlay(bool value) async {
    _autoPlay = value;
    notifyListeners();
    await _persistBool(_keyAutoPlay, value);
  }

  Future<void> setQuestionsPerSession(int value) async {
    _questionsPerSession = value.clamp(5, 30);
    notifyListeners();
    await _persistInt(_keyQuestionsPerSession, _questionsPerSession);
  }

  Future<void> setPassThreshold(double value) async {
    _passThreshold = value.clamp(0.4, 0.9);
    notifyListeners();
    await _persistDouble(_keyPassThreshold, _passThreshold);
  }

  Future<void> setHaptics(bool value) async {
    _haptics = value;
    notifyListeners();
    await _persistBool(_keyHaptics, value);
  }

  /// Persists an explicit voice selection.
  Future<void> setVoice(String name, String locale) async {
    _voiceName = name;
    _voiceLocale = locale;
    notifyListeners();
    await _persistString(_keyVoiceName, name);
    await _persistString(_keyVoiceLocale, locale);
  }

  /// Clears any explicit voice selection so the engine falls back
  /// to the locale default.
  Future<void> clearVoice() async {
    _voiceName = null;
    _voiceLocale = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyVoiceName);
      await prefs.remove(_keyVoiceLocale);
    } catch (e) {
      debugPrint('SettingsService clearVoice error: $e');
    }
  }

  Future<void> resetToDefaults() async {
    _speechRate = 0.45;
    _pitch = 1.0;
    _ttsLocale = 'es-ES';
    _autoPlay = false;
    _voiceName = null;
    _voiceLocale = null;
    _questionsPerSession = 12;
    _passThreshold = 0.6;
    _haptics = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keySpeechRate);
    await prefs.remove(_keyPitch);
    await prefs.remove(_keyLocale);
    await prefs.remove(_keyAutoPlay);
    await prefs.remove(_keyQuestionsPerSession);
    await prefs.remove(_keyPassThreshold);
    await prefs.remove(_keyHaptics);
    await prefs.remove(_keyVoiceName);
    await prefs.remove(_keyVoiceLocale);
  }

  // ---- Persistence helpers ----

  Future<void> _persistDouble(String key, double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(key, value);
  }

  Future<void> _persistInt(String key, int value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(key, value);
  }

  Future<void> _persistBool(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  Future<void> _persistString(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }
}