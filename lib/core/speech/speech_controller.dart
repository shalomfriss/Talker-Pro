import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'speech_service.dart';

/// Outcome of a speak request, so the UI can show a non-blocking error while
/// keeping the composed text visible (FR-10) without the controller depending
/// on a BuildContext.
@immutable
class SpeakResult {
  const SpeakResult._(this.ok, this.errorMessage);
  const SpeakResult.success() : this._(true, null);
  const SpeakResult.failure(String message) : this._(false, message);

  final bool ok;
  final String? errorMessage;
}

/// Thin orchestration layer over [SpeechService] that converts thrown
/// [SpeechException]s into values and guarantees Stop/Speak ordering.
class SpeechController {
  SpeechController(this._ref);
  final Ref _ref;

  SpeechService get _service => _ref.read(speechServiceProvider);

  /// Speaks [text]. An empty string is a no-op success (callers disable Speak
  /// on an empty composer per FR-03, this is just defensive).
  Future<SpeakResult> speak(String text) async {
    if (text.trim().isEmpty) return const SpeakResult.success();
    try {
      final available = await _service.isAvailable();
      if (!available) {
        return const SpeakResult.failure(
          'No speech voice is installed. Your text is still here — '
          'install a voice in system settings to hear it.',
        );
      }
      await _service.speak(text);
      return const SpeakResult.success();
    } on SpeechException catch (e) {
      return SpeakResult.failure(e.message);
    } catch (e) {
      return SpeakResult.failure('Speech is unavailable right now ($e).');
    }
  }

  /// Stops any active speech. Separate, clearly-labelled control (FR-06).
  Future<void> stop() => _service.stop();
}

final speechControllerProvider =
    Provider<SpeechController>((ref) => SpeechController(ref));
