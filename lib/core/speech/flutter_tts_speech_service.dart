import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'speech_service.dart';

SpeechService createSpeechService() => FlutterTtsSpeechService();

/// [SpeechService] backed by the platform's on-device TTS via `flutter_tts`.
///
/// Requests are serialized: an explicit [speak] first stops any in-progress
/// utterance (so the newest phrase replaces the old), and [stop] cancels
/// immediately. The engine is on-device; this adapter never performs network
/// requests (FR-11).
class FlutterTtsSpeechService implements SpeechService {
  FlutterTtsSpeechService([FlutterTts? tts]) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  bool _initialised = false;
  String _locale = 'en-US';

  // Serializes overlapping speak()/stop() calls so they never interleave.
  Future<void> _lock = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  @override
  Future<void> init() async {
    if (_initialised) return;
    try {
      await _tts.awaitSpeakCompletion(false);
      // iOS: allow speech to mix / duck appropriately and play in silent mode.
      await _tts.setSharedInstance(true);
      _initialised = true;
    } catch (e) {
      // Platform without TTS (e.g. test host): mark initialised so the UI can
      // still surface a graceful "no voice" error instead of crashing.
      if (kDebugMode) debugPrint('[TTS] init failed: $e');
      _initialised = true;
    }
  }

  @override
  Future<void> speak(String text) => _serialized(() async {
        if (text.trim().isEmpty) return;
        try {
          await _tts.stop();
          final result = await _tts.speak(text);
          // flutter_tts returns 1 on success on most platforms.
          if (result == 0) {
            throw const SpeechException('The speech engine rejected the request');
          }
        } on SpeechException {
          rethrow;
        } catch (e) {
          throw SpeechException('Could not speak: $e');
        }
      });

  @override
  Future<void> stop() => _serialized(() async {
        try {
          await _tts.stop();
        } catch (_) {/* best-effort */}
      });

  @override
  Future<List<SpeechVoice>> voices() async {
    try {
      final raw = await _tts.getVoices as List<dynamic>?;
      if (raw == null) return const [];
      return raw.whereType<Map>().map((m) {
        final name = (m['name'] ?? '').toString();
        final locale = (m['locale'] ?? '').toString();
        return SpeechVoice(id: name, name: name, locale: locale);
      }).where((v) => v.name.isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> configure({
    String? voiceId,
    String? locale,
    double? rate,
    double? pitch,
  }) =>
      _serialized(() async {
        try {
          if (locale != null && locale.isNotEmpty) {
            _locale = locale;
            await _tts.setLanguage(locale);
          }
          if (rate != null) await _tts.setSpeechRate(rate.clamp(0.0, 1.0));
          if (pitch != null) await _tts.setPitch(pitch.clamp(0.5, 2.0));
          if (voiceId != null && voiceId.isNotEmpty) {
            await _tts.setVoice({'name': voiceId, 'locale': _locale});
          }
        } catch (e) {
          if (kDebugMode) debugPrint('[TTS] configure failed: $e');
        }
      });

  @override
  Future<bool> isAvailable() async {
    try {
      final langs = await _tts.getLanguages as List<dynamic>?;
      if (langs == null || langs.isEmpty) return false;
      // Prefer confirming the configured locale is installed when possible.
      final available = await _tts.isLanguageAvailable(_locale);
      return available == true || langs.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> dispose() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
