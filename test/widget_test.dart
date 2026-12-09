import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:simple_calculator/home.dart';
import 'package:simple_calculator/services/calculator_service.dart';
import 'package:simple_calculator/services/shape_service.dart';
import 'package:simple_calculator/services/shared_preferences_service.dart';
import 'package:simple_calculator/services/themes_service.dart';

/// The display's own [Text], as opposed to a button sharing the same label
/// (e.g. the display showing '7' while a '7' button is also on screen).
String display(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(FittedBox),
    matching: find.byType(Text),
  );
  return tester.widget<Text>(finder).data!;
}

Future<void> pumpCalculator(WidgetTester tester) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ShapeService()),
        ChangeNotifierProvider(create: (_) => CalculatorService()),
        ChangeNotifierProvider(create: (_) => ThemesService()),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ),
  );
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPreferencesService.init();
  });

  testWidgets('shows 0 on launch', (tester) async {
    await pumpCalculator(tester);

    expect(display(tester), '0');
  });

  testWidgets('tapping digits, an operator and equal computes the result', (
    tester,
  ) async {
    await pumpCalculator(tester);

    await tester.tap(find.text('7'));
    await tester.pump();
    expect(display(tester), '7');

    await tester.tap(find.text('+'));
    await tester.pump();
    await tester.tap(find.text('3'));
    await tester.pump();
    await tester.tap(find.text('='));
    await tester.pump();

    expect(display(tester), '10');
  });

  testWidgets('AC resets the display back to 0', (tester) async {
    await pumpCalculator(tester);

    await tester.tap(find.text('5'));
    await tester.pump();
    expect(display(tester), '5');

    await tester.tap(find.text('AC'));
    await tester.pump();
    expect(display(tester), '0');
  });

  testWidgets('the backspace button deletes the last digit', (tester) async {
    await pumpCalculator(tester);

    await tester.tap(find.text('1'));
    await tester.pump();
    await tester.tap(find.text('2'));
    await tester.pump();
    expect(display(tester), '12');

    await tester.tap(find.byIcon(Icons.backspace_rounded));
    await tester.pump();
    expect(display(tester), '1');
  });
}
