import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakeasy/features/board/presentation/widgets/tile_button.dart';

import 'helpers/pump_app.dart';

/// Taps the board tile (not a composer chip) whose label matches [label].
Finder _tile(String label) => find.descendant(
      of: find.byType(TileButton),
      matching: find.text(label),
    );

void main() {
  group('Board + composer (Phase 2 acceptance)', () {
    testWidgets('AT1: compose I → want → water and speak the exact phrase',
        (tester) async {
      final h = await pumpApp(tester);

      await tester.tap(_tile('I'));
      await tester.pump();
      await tester.tap(_tile('want'));
      await tester.pump();

      // "water" lives in the Food & drink category.
      await tester.tap(find.text('Categories').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Food & drink'));
      await tester.pumpAndSettle();
      await tester.tap(_tile('water'));
      await tester.pump();

      await tester.tap(find.text('Speak'));
      await tester.pump();

      expect(h.speech.spoken.last, 'I want water');
    });

    testWidgets('AT2: navigating categories preserves the composed phrase',
        (tester) async {
      await pumpApp(tester);

      await tester.tap(_tile('I'));
      await tester.pump();
      await tester.tap(_tile('want'));
      await tester.pump();

      await tester.tap(find.text('Categories').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Feelings'));
      await tester.pumpAndSettle();

      // The composer chips survived navigation (FR-07): two chips remain.
      expect(find.widgetWithText(InkWell, 'I'), findsWidgets);
      expect(find.text('want'), findsWidgets);
    });

    testWidgets('AT3: undo removes last word; clear empties the composer',
        (tester) async {
      await pumpApp(tester);

      await tester.tap(_tile('I'));
      await tester.pump();
      await tester.tap(_tile('want'));
      await tester.pump();

      // Two chips in the composer (each chip carries a remove/close icon).
      expect(find.byIcon(Icons.close), findsNWidgets(2));

      // Undo removes the last word only → one chip remains.
      await tester.tap(find.byTooltip('Undo last word'));
      await tester.pump();
      expect(find.byIcon(Icons.close), findsOneWidget);

      // Clear empties everything and the empty hint returns.
      await tester.tap(find.byTooltip('Clear sentence'));
      await tester.pump();
      expect(find.byIcon(Icons.close), findsNothing);
      expect(find.text('Tap tiles to build a sentence'), findsOneWidget);
    });

    testWidgets('AT4: quick controls speak immediately and preserve the draft',
        (tester) async {
      final h = await pumpApp(tester);

      await tester.tap(_tile('I'));
      await tester.pump();

      await tester.tap(find.text('Yes'));
      await tester.pump();

      // "Yes" was spoken and the in-progress word "I" is untouched.
      expect(h.speech.spoken.last, 'Yes');
      expect(find.text('I'), findsWidgets);
    });

    testWidgets('AT11: rapid taps keep every word and never duplicate speech',
        (tester) async {
      final h = await pumpApp(tester);

      await tester.tap(_tile('I'));
      await tester.tap(_tile('want'));
      await tester.tap(_tile('more'));
      await tester.pump();

      await tester.tap(find.text('Speak'));
      await tester.pump();

      expect(h.speech.spoken.last, 'I want more');
      // Exactly one utterance for one Speak press (no duplicate).
      expect(h.speech.spoken.where((s) => s == 'I want more').length, 1);
    });

    testWidgets('AT7: missing voice surfaces an error and keeps the phrase',
        (tester) async {
      final h = await pumpApp(tester);
      h.speech.available = false; // Simulate no installed voice.

      await tester.tap(_tile('I'));
      await tester.pump();
      await tester.tap(find.text('Speak'));
      await tester.pumpAndSettle();

      // Non-blocking error shown; the word is still present.
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('I'), findsWidgets);
    });
  });
}
