// Smoke test: the app boots to a seeded board with no onboarding (FR-01).
import 'package:flutter_test/flutter_test.dart';

import 'helpers/pump_app.dart';

void main() {
  testWidgets('boots to a seeded board without onboarding', (tester) async {
    await pumpApp(tester);

    // The core board title and seeded words are visible immediately.
    expect(find.text('My Speech Board'), findsOneWidget);
    expect(find.text('I'), findsWidgets);
    expect(find.text('want'), findsWidgets);

    // Persistent quick controls are present on the board (FR-06).
    expect(find.text('Yes'), findsWidgets);
    expect(find.text('Help'), findsWidgets);
  });
}
