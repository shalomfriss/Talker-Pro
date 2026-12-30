import 'package:flutter/foundation.dart';

/// A platform voice option exposed to settings.
@immutable
class SpeechVoice {
  const SpeechVoice({required this.id, required this.name, required this.locale});
  final String id;
  final String name;
  final String locale;
}

/// Thrown when speech cannot be produced (e.g. no installed local voice).
/// The UI catches this and shows a non-blocking error while keeping the text
/// visible (FR-10) — it never silently falls back to network TTS (FR-11).
class SpeechException implements Exception {
  const SpeechException(this.message);
  final String message;
  @override
  String toString() => 'SpeechException: $message';
}

/// Abstraction over text-to-speech so the UI never depends on a concrete
/// engine. Implementations must serialize requests: an explicit [speak]
/// replaces any in-progress utterance, and [stop] cancels it (spec).
abstract class SpeechService {
  /// Initialise the engine. Safe to call more than once.
  Future<void> init();

  /// Speak [text]. Replaces any currently-playing utterance. Resolves when the
  /// utterance has been handed to the engine (not necessarily finished).
  Future<void> speak(String text);

  /// Cancel any active or queued speech immediately.
  Future<void> stop();

  /// Available installed voices for the current locale set.
  Future<List<SpeechVoice>> voices();

  /// Apply speech parameters. Values use the flutter_tts scale
  /// (rate 0..1, pitch 0.5..2.0).
  Future<void> configure({
    String? voiceId,
    String? locale,
    double? rate,
    double? pitch,
  });

  /// Whether a voice is available to speak offline. Used to surface an
  /// accessible error if none is installed (acceptance test 7).
  Future<bool> isAvailable();

  Future<void> dispose();
}
