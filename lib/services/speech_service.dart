import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Wraps speech_to_text with a small API:
///   • available() — whether the device supports speech recognition
///   • listen()    — start listening, returns the final transcript
///   • stop()      — stop listening
///
/// If speech recognition isn't available (permissions denied, no
/// engine, unsupported platform), `available()` returns false and the
/// UI falls back to "listen & repeat" playback-only mode.
class SpeechService {
  SpeechService._();
  static final SpeechService instance = SpeechService._();

  final SpeechToText _speech = SpeechToText();

  bool _initialized = false;
  bool _available = false;

  bool get isAvailable => _available;
  bool get isListening => _speech.isListening;

  Future<bool> ensureInitialized() async {
    if (_initialized) return _available;

    try {
      _available = await _speech.initialize(
        onError: _onError,
        onStatus: _onStatus,
        debugLogging: false,
      );
    } catch (e) {
      debugPrint('SpeechService init error: $e');
      _available = false;
    }

    _initialized = true;
    return _available;
  }

  void _onError(SpeechRecognitionError error) {
    debugPrint('SpeechService error: ${error.errorMsg}');
  }

  void _onStatus(String status) {
    debugPrint('SpeechService status: $status');
  }

  /// Starts listening and returns the final transcript (or null if
  /// cancelled / errored). The future completes when the engine
  /// detects the end of speech.
  Future<String?> listen({
    String localeId = 'es_ES',
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (!await ensureInitialized()) return null;

    final completer = Completer<String?>();
    final buffer = StringBuffer();

    try {
      await _speech.listen(
        localeId: localeId,
        listenFor: timeout,
        pauseFor: const Duration(seconds: 2),
        partialResults: true,
        onResult: (SpeechRecognitionResult result) {
          buffer.clear();
          buffer.write(result.recognizedWords);
          if (result.finalResult && !completer.isCompleted) {
            completer.complete(buffer.toString());
          }
        },
      );

      // If the engine never fires a final result (e.g. silence),
      // resolve with whatever we have when listening stops.
      Future.delayed(timeout + const Duration(seconds: 1), () {
        if (!completer.isCompleted) {
          completer.complete(
            buffer.isEmpty ? null : buffer.toString(),
          );
        }
      });

      return completer.future;
    } catch (e) {
      debugPrint('SpeechService listen error: $e');
      if (!completer.isCompleted) completer.complete(null);
      return completer.future;
    }
  }

  Future<void> stop() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
  }
}

/// Compares two Spanish phrases and returns a 0..1 similarity score.
///
/// Normalization: lowercase, strip accents and punctuation, collapse
/// whitespace. Then we compute a token-level match ratio — good enough
/// to give the learner a meaningful "you got most of it" signal
/// without pulling in a heavy diff library.
double pronunciationScore(String target, String heard) {
  final t = _normalize(target);
  final h = _normalize(heard);
  if (t.isEmpty) return 0;
  if (h.isEmpty) return 0;
  if (t == h) return 1.0;

  final targetWords = t.split(' ');
  final heardWords = h.split(' ');

  var matched = 0;
  final heardSet = heardWords.toSet();
  for (final word in targetWords) {
    if (heardSet.contains(word)) matched++;
  }

  // Length penalty: if the learner said way fewer or way more words,
  // the score should reflect that.
  final lengthRatio =
      (heardWords.length / targetWords.length).clamp(0.0, 1.0);
  final tokenScore = targetWords.isEmpty
      ? 0.0
      : matched / targetWords.length;

  return (tokenScore * 0.7 + lengthRatio * 0.3).clamp(0.0, 1.0);
}

String _normalize(String input) {
  final lower = input.toLowerCase().trim();
  // Strip common Spanish/English punctuation.
  final cleaned = lower.replaceAll(RegExp(r'[^\w\sáéíóúüñ]'), ' ');
  // Replace accented vowels with their base letter so "está" == "esta".
  const accents = {
    'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n',
  };
  var out = cleaned;
  accents.forEach((k, v) => out = out.replaceAll(k, v));
  return out.replaceAll(RegExp(r'\s+'), ' ').trim();
}