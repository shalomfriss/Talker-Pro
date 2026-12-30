import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speakeasy/features/board/presentation/widgets/tile_button.dart';

import 'helpers/pump_app.dart';

void main() {
  testWidgets('AT8: the board renders at 200% text scale without exceptions',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpApp(tester);

    // Seeded board still shows at 2x text scale; no overflow exception thrown.
    expect(find.text('My Speech Board'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AT9: tiles expose button semantics with meaningful labels',
      (tester) async {
    await pumpApp(tester);

    final semantics = tester.getSemantics(
      find.descendant(of: find.byType(TileButton), matching: find.text('I')),
    );
    // The accessible label names the word and its role for screen readers.
    expect(semantics.label, contains('I'));
    expect(semantics.label, contains('word'));
  });

  testWidgets('communication tiles meet the 72px minimum target', (tester) async {
    await pumpApp(tester);
    final size = tester.getSize(find.widgetWithText(TileButton, 'I').first);
    expect(size.height, greaterThanOrEqualTo(72));
    expect(size.width, greaterThanOrEqualTo(72));
  });
}
