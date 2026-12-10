import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:simple_calculator/services/calculator_service.dart';
import 'package:simple_calculator/services/shared_preferences_service.dart';

KeyDownEvent _keyDown(
  LogicalKeyboardKey logicalKey, {
  String? character,
  PhysicalKeyboardKey physicalKey = PhysicalKeyboardKey.enter,
}) {
  return KeyDownEvent(
    physicalKey: physicalKey,
    logicalKey: logicalKey,
    character: character,
    timeStamp: Duration.zero,
  );
}

void main() {
  late CalculatorService calc;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPreferencesService.init();
  });

  setUp(() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    calc = CalculatorService();
  });

  group('history', () {
    test('starts empty', () {
      expect(calc.history, isEmpty);
    });

    test('chained operations make one row per calculation, newest first', () {
      calc.pushDigit('1');
      calc.pushOperator('+');
      calc.pushDigit('1');
      calc.pushOperator('+');
      calc.pushDigit('2');
      calc.pushEqual();

      expect(calc.history.map((e) => e.encode()), ['2 + 2 4', '1 + 1 2']);
    });

    test('equal without an operator is not recorded', () {
      calc.pushDigit('5');
      calc.pushEqual();
      expect(calc.history, isEmpty);
    });

    test('division by zero is recorded as NaN', () {
      calc.pushDigit('1');
      calc.pushOperator('/');
      calc.pushDigit('0');
      calc.pushEqual();
      expect(calc.history.single.result, 'NaN');
    });

    test('keeps at most 30 entries', () {
      calc.pushDigit('1');
      calc.pushOperator('+');
      for (int i = 0; i < 40; i++) {
        calc.pushEqual();
      }
      expect(calc.history.length, CalculatorService.maxHistoryLength);
      expect(calc.history.first.result, '41');
    });

    test('removes one row and persists it', () {
      calc.pushDigit('1');
      calc.pushOperator('+');
      calc.pushDigit('1');
      calc.pushOperator('+');
      calc.pushDigit('2');
      calc.pushEqual();

      calc.removeFromHistory(0);
      expect(calc.history.map((e) => e.encode()), ['1 + 1 2']);
      expect(CalculatorService().history.map((e) => e.encode()), ['1 + 1 2']);
    });

    test('is persisted and reloaded', () {
      calc.pushDigit('3');
      calc.pushOperator('*');
      calc.pushDigit('4');
      calc.pushEqual();

      final reloaded = CalculatorService();
      expect(reloaded.history.single.encode(), '3 * 4 12');
    });
  });

  group('initial state', () {
    test('starts at 0', () {
      expect(calc.currentDisplay, '0');
      expect(calc.operationState, OperationState.nb1);
    });
  });

  group('pushDigit', () {
    test('replaces the leading zero', () {
      calc.pushDigit('5');
      expect(calc.currentDisplay, '5');
    });

    test('appends digits to build a multi-digit number', () {
      calc.pushDigit('1');
      calc.pushDigit('2');
      calc.pushDigit('3');
      expect(calc.currentDisplay, '123');
    });

    test('ignores non-digit input', () {
      calc.pushDigit('+');
      expect(calc.currentDisplay, '0');
    });

    test('starts a fresh number after an operator', () {
      calc.pushDigit('1');
      calc.pushOperator('+');
      calc.pushDigit('2');
      expect(calc.currentDisplay, '2');
      expect(calc.nb1, '1');
    });

    test('starts a fresh number after an equal', () {
      calc.pushDigit('1');
      calc.pushOperator('+');
      calc.pushDigit('2');
      calc.pushEqual();
      calc.pushDigit('9');
      expect(calc.currentDisplay, '9');
      expect(calc.operationState, OperationState.nb1);
    });
  });

  group('pushComma', () {
    test('adds a decimal point once', () {
      calc.pushDigit('1');
      calc.pushComma();
      calc.pushComma();
      calc.pushDigit('5');
      expect(calc.currentDisplay, '1.5');
    });

    test('starts the second operand at 0 with a decimal point', () {
      calc.pushDigit('1');
      calc.pushOperator('+');
      calc.pushComma();
      calc.pushDigit('5');
      expect(calc.currentDisplay, '0.5');
      expect(calc.operationState, OperationState.nb2);
    });
  });

  group('arithmetic', () {
    test('adds', () {
      calc.pushDigit('2');
      calc.pushOperator('+');
      calc.pushDigit('3');
      calc.pushEqual();
      expect(calc.currentDisplay, '5');
    });

    test('subtracts', () {
      calc.pushDigit('5');
      calc.pushOperator('-');
      calc.pushDigit('8');
      calc.pushEqual();
      expect(calc.currentDisplay, '-3');
    });

    test('multiplies', () {
      calc.pushDigit('4');
      calc.pushOperator('*');
      calc.pushDigit('6');
      calc.pushEqual();
      expect(calc.currentDisplay, '24');
    });

    test('divides', () {
      calc.pushDigit('9');
      calc.pushOperator('/');
      calc.pushDigit('2');
      calc.pushEqual();
      expect(calc.currentDisplay, '4.5');
    });

    test('dividing by zero shows an error instead of crashing', () {
      calc.pushDigit('9');
      calc.pushOperator('/');
      calc.pushDigit('0');
      calc.pushEqual();
      expect(calc.currentDisplay, 'NaN');
    });

    test('chains operations, reusing the previous result', () {
      calc.pushDigit('2');
      calc.pushOperator('+');
      calc.pushDigit('3');
      calc.pushOperator('+');
      calc.pushDigit('4');
      calc.pushEqual();
      expect(calc.currentDisplay, '9');
    });

    test('switching operator before entering the second operand keeps nb1', () {
      calc.pushDigit('2');
      calc.pushOperator('+');
      calc.pushOperator('-');
      calc.pushDigit('3');
      calc.pushEqual();
      expect(calc.currentDisplay, '-1');
    });

    test('pressing equal again repeats the last operation', () {
      calc.pushDigit('2');
      calc.pushOperator('+');
      calc.pushDigit('3');
      calc.pushEqual();
      calc.pushEqual();
      expect(calc.currentDisplay, '8');
    });
  });

  group('pushRemove', () {
    test('deletes the last digit', () {
      calc.pushDigit('1');
      calc.pushDigit('2');
      calc.pushRemove();
      expect(calc.currentDisplay, '1');
    });

    test('falls back to 0 once the number is empty', () {
      calc.pushDigit('7');
      calc.pushRemove();
      expect(calc.currentDisplay, '0');
    });

    test('drops the whole exponent of a scientific display', () {
      calc.currentDisplay = '1.23e+18';
      calc.pushRemove();
      expect(calc.currentDisplay, '123');
    });
  });

  group('pushReset', () {
    test('clears everything back to the initial state', () {
      calc.pushDigit('1');
      calc.pushOperator('+');
      calc.pushDigit('2');
      calc.pushReset();
      expect(calc.currentDisplay, '0');
      expect(calc.nb1, '0');
      expect(calc.nb2, '0');
      expect(calc.operator, '+');
      expect(calc.operationState, OperationState.nb1);
    });
  });

  group('formatForDisplay / removeTrailingZeros', () {
    test('removeTrailingZeros strips leading and trailing zeros', () {
      expect(CalculatorService.removeTrailingZeros('010.0'), '10');
      expect(CalculatorService.removeTrailingZeros('10.01000'), '10.01');
      expect(CalculatorService.removeTrailingZeros('000'), '0');
    });

    test('switches to scientific notation for very large results', () {
      calc.pushDigit('9');
      calc.pushOperator('*');
      calc.pushDigit('9');
      for (int i = 0; i < 17; i++) {
        calc.pushDigit('9');
      }
      calc.pushEqual();
      expect(calc.currentDisplay, contains('e+'));
    });
  });

  group('push (keyboard)', () {
    test('digit characters push a digit', () {
      expect(
        calc.push(_keyDown(LogicalKeyboardKey.digit7, character: '7')),
        isTrue,
      );
      expect(calc.currentDisplay, '7');
    });

    test('operator characters push an operator', () {
      calc.push(_keyDown(LogicalKeyboardKey.digit2, character: '2'));
      calc.push(_keyDown(LogicalKeyboardKey.add, character: '+'));
      calc.push(_keyDown(LogicalKeyboardKey.digit3, character: '3'));
      calc.push(_keyDown(LogicalKeyboardKey.enter));
      expect(calc.currentDisplay, '5');
    });

    test('numpad decimal pushes a comma', () {
      calc.push(_keyDown(LogicalKeyboardKey.digit1, character: '1'));
      calc.push(_keyDown(LogicalKeyboardKey.numpadDecimal));
      calc.push(_keyDown(LogicalKeyboardKey.digit5, character: '5'));
      expect(calc.currentDisplay, '1.5');
    });

    test('backspace removes the last digit', () {
      calc.push(_keyDown(LogicalKeyboardKey.digit1, character: '1'));
      calc.push(_keyDown(LogicalKeyboardKey.digit2, character: '2'));
      calc.push(_keyDown(LogicalKeyboardKey.backspace));
      expect(calc.currentDisplay, '1');
    });

    test('escape resets the calculator', () {
      calc.push(_keyDown(LogicalKeyboardKey.digit1, character: '1'));
      calc.push(_keyDown(LogicalKeyboardKey.escape));
      expect(calc.currentDisplay, '0');
    });

    test('an unrelated key is not consumed', () {
      expect(
        calc.push(_keyDown(LogicalKeyboardKey.keyA, character: 'a')),
        isFalse,
      );
    });

    test('flashes pressedKeyId then clears it shortly after', () async {
      calc.push(_keyDown(LogicalKeyboardKey.digit7, character: '7'));
      expect(calc.pressedKeyId, '7');

      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(calc.pressedKeyId, isNull);
    });
  });
}
