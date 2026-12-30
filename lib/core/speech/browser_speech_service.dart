import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'speech_service.dart';

SpeechService createSpeechService() => BrowserSpeechService();

class BrowserSpeechService implements SpeechService {
  web.SpeechSynthesis? _engine;
  String? _voiceId;
  String _locale = 'en-US';
  double _rate = 0.5;
  double _pitch = 1;

  @override
  Future<void> init() async {
    if (web.window.has('speechSynthesis')) {
      _engine = web.window.speechSynthesis;
      _engine?.getVoices();
    }
  }

  Iterable<web.SpeechSynthesisVoice> get _localVoices =>
      _engine?.getVoices().toDart.where((voice) => voice.localService) ?? [];

  @override
  Future<bool> isAvailable() async => _localVoices.isNotEmpty;

  @override
  Future<List<SpeechVoice>> voices() async => [
    for (final voice in _localVoices)
      SpeechVoice(id: voice.voiceURI, name: voice.name, locale: voice.lang),
  ];

  @override
  Future<void> configure({
    String? voiceId,
    String? locale,
    double? rate,
    double? pitch,
  }) async {
    _voiceId = voiceId;
    if (locale != null && locale.isNotEmpty) _locale = locale;
    if (rate != null) _rate = 2 * rate.clamp(0.05, 1.0);
    if (pitch != null) _pitch = pitch.clamp(0.5, 2.0);
  }

  @override
  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    final voices = _localVoices.toList();
    if (voices.isEmpty) {
      throw const SpeechException('No local speech voice is available');
    }

    final voice =
        voices.where((voice) => voice.voiceURI == _voiceId).firstOrNull ??
        voices.where((voice) => voice.lang == _locale).firstOrNull ??
        voices.first;
    _engine!
      ..cancel()
      ..speak(
        web.SpeechSynthesisUtterance(text)
          ..voice = voice
          ..lang = voice.lang
          ..rate = _rate
          ..pitch = _pitch,
      );
  }

  @override
  Future<void> stop() async => _engine?.cancel();

  @override
  Future<void> dispose() => stop();
}
