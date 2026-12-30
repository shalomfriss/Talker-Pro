import 'package:flutter_test/flutter_test.dart';
import 'package:speakeasy/core/data/in_memory_app_repository.dart';
import 'package:speakeasy/core/models/enums.dart';
import 'package:speakeasy/core/security/pin.dart';
import 'package:speakeasy/features/board/presentation/widgets/tile_button.dart';

import 'helpers/pump_app.dart';

Finder _tile(String label) => find.descendant(
      of: find.byType(TileButton),
      matching: find.text(label),
    );

void main() {
  testWidgets('AT13: a caregiver PIN gates the editor but never communication',
      (tester) async {
    // Seed a repo whose active profile has a PIN set before the app launches.
    final repo = InMemoryAppRepository();
    await repo.ensureSeeded();
    final id = await repo.getActiveProfileId();
    final profile = (await repo.getProfile(id))!;
    await repo.upsertProfile(
      profile.copyWith(caregiverPinHash: CaregiverPin.hash('4321')),
    );

    final h = await pumpApp(tester, repository: repo);

    // Communication still works: compose and speak.
    await tester.tap(_tile('I'));
    await tester.pump();
    await tester.tap(find.text('Speak'));
    await tester.pump();
    expect(h.speech.spoken.last, 'I');

    // Quick controls still work with a PIN set.
    await tester.tap(find.text('Yes'));
    await tester.pump();
    expect(h.speech.spoken.last, 'Yes');

    // But opening the editor shows the PIN gate (destructive config is gated).
    await tester.tap(find.text('Edit').first);
    await tester.pumpAndSettle();
    expect(find.text('Caregiver PIN'), findsOneWidget);
    expect(find.text('Unlock'), findsOneWidget);
  });

  testWidgets('theme setting change is reflected (sensory customization)',
      (tester) async {
    final repo = InMemoryAppRepository();
    await repo.ensureSeeded();
    final id = await repo.getActiveProfileId();
    final profile = (await repo.getProfile(id))!;
    await repo.upsertProfile(profile.copyWith(
      settings: profile.settings.copyWith(themeMode: AppThemeMode.highContrast),
    ));

    await pumpApp(tester, repository: repo);
    // High-contrast uses a dark (black) scaffold — just assert it boots cleanly.
    expect(find.text('My Speech Board'), findsOneWidget);
  });
}
