import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakeasy/app/app.dart';
import 'package:speakeasy/app/providers.dart';
import 'package:speakeasy/core/data/in_memory_app_repository.dart';
import 'package:speakeasy/core/speech/fake_speech_service.dart';

/// Pumps the full app wired to in-memory + fake-speech adapters and returns the
/// handles tests commonly assert against.
class TestHarness {
  TestHarness(this.repository, this.speech);
  final InMemoryAppRepository repository;
  final FakeSpeechService speech;
}

Future<TestHarness> pumpApp(
  WidgetTester tester, {
  InMemoryAppRepository? repository,
  FakeSpeechService? speech,
}) async {
  final repo = repository ?? InMemoryAppRepository();
  final fakeSpeech = speech ?? FakeSpeechService();
  await repo.ensureSeeded();
  await fakeSpeech.init();
  final activeId = await repo.getActiveProfileId();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appRepositoryProvider.overrideWithValue(repo),
        speechServiceProvider.overrideWithValue(fakeSpeech),
        initialProfileIdProvider.overrideWithValue(activeId),
      ],
      child: const SpeakEasyApp(),
    ),
  );
  await tester.pumpAndSettle();
  return TestHarness(repo, fakeSpeech);
}
