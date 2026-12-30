// End-to-end integration test. Runs on a device/emulator with:
//   flutter test integration_test/app_test.dart
//
// Uses the in-memory repository and fake speech service so it is fully offline
// and deterministic (mirrors acceptance tests 1–4). The on-device TTS path is
// verified manually (see README device checklist).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakeasy/app/app.dart';
import 'package:speakeasy/app/providers.dart';
import 'package:speakeasy/core/data/in_memory_app_repository.dart';
import 'package:speakeasy/core/speech/fake_speech_service.dart';
import 'package:speakeasy/features/board/presentation/widgets/tile_button.dart';

Finder _tile(String label) => find.descendant(
      of: find.byType(TileButton),
      matching: find.text(label),
    );

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('full flow: seeded board → compose → navigate → speak',
      (tester) async {
    final repo = InMemoryAppRepository();
    final speech = FakeSpeechService();
    await repo.ensureSeeded();
    await speech.init();
    final activeId = await repo.getActiveProfileId();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appRepositoryProvider.overrideWithValue(repo),
          speechServiceProvider.overrideWithValue(speech),
          initialProfileIdProvider.overrideWithValue(activeId),
        ],
        child: const SpeakEasyApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Seeded board visible with no onboarding.
    expect(find.text('My Speech Board'), findsOneWidget);

    // Compose I → want, then navigate to Food & drink and add water.
    await tester.tap(_tile('I'));
    await tester.pump();
    await tester.tap(_tile('want'));
    await tester.pump();

    await tester.tap(find.text('Categories').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Food & drink'));
    await tester.pumpAndSettle();
    await tester.tap(_tile('water'));
    await tester.pump();

    // Speak the exact phrase.
    await tester.tap(find.text('Speak'));
    await tester.pump();
    expect(speech.spoken.last, 'I want water');

    // Quick controls remain available and preserve the draft.
    await tester.tap(find.text('Help'));
    await tester.pump();
    expect(speech.spoken.last, 'Help');
    expect(find.byIcon(Icons.close), findsNWidgets(3)); // still 3 chips
  });
}
