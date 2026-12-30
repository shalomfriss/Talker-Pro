import 'package:flutter/foundation.dart';

import 'speech_service.dart';

/// In-memory [SpeechService] used for development (Phase 2), widget tests and
/// headless/CI environments where no platform TTS engine exists.
///
/// It records spoken utterances so tests can assert the *exact* phrase was
/// spoken (acceptance test 1) and simulates serialized speak/stop semantics.
class FakeSpeechService implements SpeechService {
  FakeSpeechService({this.available = true});

  /// Toggles availability to exercise the missing-voice error path (test 7).
  bool available;

  final List<String> spoken = <String>[];
  String? currentUtterance;
  bool _initialised = false;

  String? lastVoiceId;
  String? lastLocale;
  double rate = 0.5;
  double pitch = 1.0;

  @override
  Future<void> init() async => _initialised = true;

  @override
  Future<void> speak(String text) async {
    if (!available) {
      throw const SpeechException('No installed voice available');
    }
    // Replace any in-progress utterance (serialized semantics).
    currentUtterance = text;
    spoken.add(text);
    if (kDebugMode) {
      debugPrint('[FakeSpeech] speak: "$text"');
    }
  }

  @override
  Future<void> stop() async => currentUtterance = null;

  @override
  Future<List<SpeechVoice>> voices() async => available
      ? const [
          SpeechVoice(id: 'fake-en-1', name: 'Test Voice (US)', locale: 'en-US'),
          SpeechVoice(id: 'fake-en-2', name: 'Test Voice (UK)', locale: 'en-GB'),
        ]
      : const [];

  @override
  Future<void> configure({
    String? voiceId,
    String? locale,
    double? rate,
    double? pitch,
  }) async {
    lastVoiceId = voiceId ?? lastVoiceId;
    lastLocale = locale ?? lastLocale;
    this.rate = rate ?? this.rate;
    this.pitch = pitch ?? this.pitch;
  }

  @override
  Future<bool> isAvailable() async => available && _initialised;

  @override
  Future<void> dispose() async {
    currentUtterance = null;
  }
}
