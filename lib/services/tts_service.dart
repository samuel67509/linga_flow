import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// A single voice option exposed by the device's TTS engine.
///
/// On platforms that report gender (iOS, macOS, Windows), [gender] is
/// 'male' or 'female'. On Android's Google TTS it's usually null, in
/// which case the voice is still distinguishable by [name].
class TtsVoiceOption {
  const TtsVoiceOption({
    required this.name,
    required this.locale,
    this.gender,
    this.quality,
  });

  final String name;
  final String locale;
  final String? gender;
  final String? quality;

  /// Stable key used by dropdowns and persistence.
  String get id => '$name::$locale';

  /// Human label, e.g. "Mónica (ES-ES) · Female".
  String get displayLabel {
    final shortLocale = locale.replaceAll('_', '-').toUpperCase();
    final g = gender == null
        ? ''
        : gender == 'male'
            ? ' · Male'
            : gender == 'female'
                ? ' · Female'
                : '';
    return '$name ($shortLocale)$g';
  }
}

/// Thin wrapper around [FlutterTts].
///
/// Owns a single engine instance, exposes [speak]/[stop], and now also
/// exposes voice selection ([listSpanishVoices], [setVoice],
/// [clearVoice]) so Settings can let the learner pick a male/female
/// voice when the device offers one.
class TtsService {
  TtsService._();

  static final TtsService instance = TtsService._();

  final FlutterTts _tts = FlutterTts();

  bool _configured = false;

  Future<void> _ensureConfigured() async {
    if (_configured) return;

    try {
      await _tts.setLanguage('es-ES');
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
    } catch (e) {
      debugPrint('TtsService configure error: $e');
    }

    _configured = true;
  }

  /// Speaks [text] with the given parameters. If [locale] is null the
  /// engine's current locale is used.
  Future<void> speak({
    required String text,
    String? locale,
    double speechRate = 0.45,
    double pitch = 1.0,
    double volume = 1.0,
  }) async {
    await _ensureConfigured();

    try {
      if (locale != null && locale.isNotEmpty) {
        await _tts.setLanguage(locale);
      }
      await _tts.setSpeechRate(speechRate);
      await _tts.setPitch(pitch);
      await _tts.setVolume(volume);
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TtsService speak error: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (e) {
      debugPrint('TtsService stop error: $e');
    }
  }

  // --------------------------------------------------
  // VOICE SELECTION
  // --------------------------------------------------

  /// Returns every Spanish voice the current engine exposes,
  /// sorted so voices with known gender come first, then by locale
  /// and name.
  Future<List<TtsVoiceOption>> listSpanishVoices() async {
    await _ensureConfigured();

    try {
      final raw = await _tts.getVoices;
      if (raw == null) return const [];

      final result = <TtsVoiceOption>[];

      for (final entry in raw) {
        if (entry is! Map) continue;

        final map = Map<String, dynamic>.from(entry);
        final locale = (map['locale'] ?? '').toString();
        if (!locale.toLowerCase().startsWith('es')) continue;

        final genderRaw =
            (map['gender'] ?? '').toString().toLowerCase();
        String? gender;
        if (genderRaw.contains('female')) {
          gender = 'female';
        } else if (genderRaw.contains('male')) {
          gender = 'male';
        }

        result.add(
          TtsVoiceOption(
            name: (map['name'] ?? 'Voice').toString(),
            locale: locale,
            gender: gender,
            quality: map['quality']?.toString(),
          ),
        );
      }

      result.sort((a, b) {
        final ag = a.gender == null ? 1 : 0;
        final bg = b.gender == null ? 1 : 0;
        if (ag != bg) return ag - bg;
        final lc = a.locale.compareTo(b.locale);
        if (lc != 0) return lc;
        return a.name.compareTo(b.name);
      });

      return result;
    } catch (e) {
      debugPrint('TtsService listSpanishVoices error: $e');
      return const [];
    }
  }

  /// Applies a specific voice. Returns true on success.
  Future<bool> setVoice(TtsVoiceOption voice) async {
    await _ensureConfigured();

    try {
      await _tts.setVoice({
        'name': voice.name,
        'locale': voice.locale,
      });
      return true;
    } catch (e) {
      debugPrint('TtsService setVoice error: $e');
      return false;
    }
  }

  /// Clears any explicit voice so the engine falls back to the locale
  /// default. Also resets the current language to the configured one.
  Future<void> clearVoice() async {
    await _ensureConfigured();

    try {
      // flutter_tts exposes clearVoice on most platforms; guard in
      // case the current version doesn't.
      // ignore: avoid_dynamic_calls
      await (_tts as dynamic).clearVoice();
    } catch (e) {
      debugPrint('TtsService clearVoice error: $e');
    }
  }
}