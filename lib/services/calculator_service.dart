import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:decimal/decimal.dart';

import 'package:simple_calculator/services/shared_preferences_service.dart';

/// Enum to know the state of the operation
/// States normal lifecycle (no AC): nb1 -> ope -> nb2 -> eq -> nb1
enum OperationState { nb1, ope, nb2, eq }

/// One past calculation, e.g. nb1: '1', operator: '+', nb2: '1', result: '2'
class HistoryEntry {
  const HistoryEntry({
    required this.nb1,
    required this.operator,
    required this.nb2,
    required this.result,
  });

  final String nb1;
  final String operator;
  final String nb2;
  final String result;

  /// Stored as 'nb1 operator nb2 result', none of them containing a space
  String encode() => '$nb1 $operator $nb2 $result';

  static HistoryEntry? decode(String s) {
    final parts = s.split(' ');
    if (parts.length != 4) {
      return null;
    }
    return HistoryEntry(
      nb1: parts[0],
      operator: parts[1],
      nb2: parts[2],
      result: parts[3],
    );
  }
}

class CalculatorService with ChangeNotifier {
  CalculatorService() {
    _history =
        SharedPreferencesService.getStringList(
          SharedPreferencesService.historyKey,
        )?.map(HistoryEntry.decode).nonNulls.toList() ??
        [];
  }

  static const int maxHistoryLength = 30;
  static const String possibleOperators = '+-*/';
  static const String possibleDigits = '0123456789';

  static const List<LogicalKeyboardKey> commaKeys = [
    LogicalKeyboardKey.comma,
    LogicalKeyboardKey.period,
    LogicalKeyboardKey.numpadComma,
    LogicalKeyboardKey.numpadDecimal,
  ];
  static const List<LogicalKeyboardKey> equalKeys = [
    LogicalKeyboardKey.equal,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEqual,
    LogicalKeyboardKey.numpadEnter,
  ];
  static const List<LogicalKeyboardKey> removeKeys = [
    LogicalKeyboardKey.delete,
    LogicalKeyboardKey.backspace,
  ];

  /// Ids used by [CalcButton]s to know a matching physical key was just
  /// typed, so they can show themselves as pressed.
  static const String removeKeyId = 'remove';
  static const String resetKeyId = 'AC';

  String _currentDisplay = '0';
  String nb1 = '0';
  String nb2 = '0';
  String operator = '+';
  OperationState operationState = OperationState.nb1;

  /// Id of the button matching the last physical key typed, briefly set so
  /// the on-screen button can flash a pressed effect, then cleared again.
  String? pressedKeyId;
  Timer? _pressedKeyTimer;

  void _flashKey(String keyId) {
    pressedKeyId = keyId;
    notifyListeners();

    _pressedKeyTimer?.cancel();
    _pressedKeyTimer = Timer(const Duration(milliseconds: 100), () {
      pressedKeyId = null;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _pressedKeyTimer?.cancel();
    super.dispose();
  }

  /// Past calculations, newest first
  List<HistoryEntry> get history => List.unmodifiable(_history);
  List<HistoryEntry> _history = [];

  void _addToHistory(String result) {
    _history.insert(
      0,
      HistoryEntry(
        nb1: _formatOperand(nb1),
        operator: operator,
        nb2: _formatOperand(nb2),
        result: result,
      ),
    );
    if (_history.length > maxHistoryLength) {
      _history = _history.sublist(0, maxHistoryLength);
    }

    _saveHistory();
  }

  void removeFromHistory(int index) {
    _history.removeAt(index);
    _saveHistory();
    notifyListeners();
  }

  void _saveHistory() {
    SharedPreferencesService.setValue(
      SharedPreferencesService.historyKey,
      _history.map((e) => e.encode()).toList(),
    );
  }

  /// nb1/nb2 can be raw (e.g. '1.' or a 1024 digits division result)
  static String _formatOperand(String nb) {
    final Decimal? d = Decimal.tryParse(nb);
    return d == null ? nb : formatForDisplay(d);
  }

  String get currentDisplay => _currentDisplay;

  set currentDisplay(String val) {
    _currentDisplay = val;
    notifyListeners();

    debugPrint('currentDisplay: $_currentDisplay');
    debugPrint('nb1: $nb1');
    debugPrint('nb2: $nb2');
    debugPrint('operator: $operator');
    debugPrint('operationState: ${operationState.toString()}');
  }

  void pushDigit(String digit) {
    /// Not a digit
    if (!possibleDigits.contains(digit)) {
      return;
    }

    switch (operationState) {
      case OperationState.nb1:
        nb1 = nb1 == '0' ? digit : nb1 + digit;
        currentDisplay = nb1;
        break;
      case OperationState.ope:
        operationState = OperationState.nb2;
        nb2 = digit;
        currentDisplay = nb2;
        break;
      case OperationState.nb2:
        nb2 = nb2 == '0' ? digit : nb2 + digit;
        currentDisplay = nb2;
        break;
      case OperationState.eq:
        pushReset();
        nb1 = digit;
        currentDisplay = nb1;
        break;
    }
  }

  void pushOperator(String newOperator) {
    /// After a division by zero, wait for a new number
    if (currentDisplay == 'NaN') {
      return;
    }

    if (operationState == OperationState.nb2) {
      pushEqual();
    } else {
      nb2 = '0';
    }
    operationState = OperationState.ope;
    operator = newOperator;
  }

  void pushEqual() {
    if (!possibleOperators.contains(operator)) {
      return;
    }

    /// e.g. '9 =' or '9 + =': no full calculation typed (or the result was
    /// edited), nothing to compute
    if (operationState == OperationState.nb1 ||
        operationState == OperationState.ope) {
      return;
    }

    /// Handles nb1/0
    if (operator == '/' && removeTrailingZeros(nb2) == '0') {
      _addToHistory('NaN');
      currentDisplay = 'NaN';
      operationState = OperationState.eq;
      return;
    }

    Decimal d1 = Decimal.parse(nb1);
    Decimal d2 = Decimal.parse(nb2);
    Decimal res = Decimal.parse('0');

    switch (operator) {
      case '+':
        res = d1 + d2;
        break;
      case '-':
        res = d1 - d2;
        break;
      case '*':
        res = d1 * d2;
        break;
      case '/':
        res = (d1 / d2).toDecimal(scaleOnInfinitePrecision: 1024);
        break;
    }

    final String formatted = formatForDisplay(res);
    _addToHistory(formatted);

    nb1 = res.toString();
    currentDisplay = formatted;
    operationState = OperationState.eq;
  }

  static String formatForDisplay(Decimal value) {
    final abs = value.abs();

    /// If the absolute value is too large or too small, use scientific notation
    if (abs != Decimal.zero &&
        (abs >= Decimal.parse('1e18') || abs < Decimal.parse('1e-15'))) {
      final s = value.toStringAsExponential(9);
      final i = s.indexOf('e');
      return '${removeTrailingZeros(s.substring(0, i))}${s.substring(i)}';
    }

    return removeTrailingZeros(value.round(scale: 16).toString());
  }

  void pushComma() {
    /// After a result, start a fresh '0.' like a digit would
    if (operationState == OperationState.eq) {
      pushReset();
    }

    if (operationState == OperationState.nb1) {
      if (!nb1.contains('.')) {
        nb1 += '.';
        currentDisplay = nb1;
      }
      operationState = OperationState.nb1;
    } else if (!nb2.contains('.')) {
      nb2 += '.';
      currentDisplay = nb2;
      operationState = OperationState.nb2;
    }
  }

  void pushRemove() {
    String nb = currentDisplay;
    if (nb == 'NaN') {
      pushReset();
      return;
    }

    /// '-4' -> '0', not a lone '-'
    if (nb.isEmpty ||
        nb.length == 1 ||
        nb == '-' ||
        nb.length == 2 && nb[0] == '-') {
      nb = '0';
    } else if (nb.contains('e')) {
      if (nb.contains('+')) {
        nb = nb.replaceAll('.', '');
      }
      nb = nb.substring(0, nb.indexOf('e'));
    } else {
      nb = nb.substring(0, nb.length - 1);
    }

    currentDisplay = nb;
    if (operationState == OperationState.nb2) {
      nb2 = nb;

      /// Second number fully deleted, back to waiting for it ('9 + 2 ⌫')
      if (nb == '0') {
        operationState = OperationState.ope;
      }
    } else {
      nb1 = nb;
      operationState = OperationState.nb1;
    }
  }

  void pushReset() {
    currentDisplay = '0';
    nb1 = '0';
    nb2 = '0';
    operator = '+';
    operationState = OperationState.nb1;
  }

  /// Returns whether the event matched a calculator key, so the caller
  /// knows whether to consume it or let it fall through (e.g. to the OS'
  /// own shortcuts such as cmd+w).
  bool push(KeyEvent event) {
    String? char = event.character;
    if (char != null && possibleDigits.contains(char)) {
      pushDigit(char);
      _flashKey(char);
    } else if (char != null && possibleOperators.contains(char)) {
      pushOperator(char);
      _flashKey(char);
    } else if (commaKeys.contains(event.logicalKey) ||
        char == '.' ||
        char == ',') {
      pushComma();
      _flashKey('.');
    } else if (equalKeys.contains(event.logicalKey) || char == '=') {
      pushEqual();
      _flashKey('=');
    } else if (removeKeys.contains(event.logicalKey)) {
      pushRemove();
      _flashKey(removeKeyId);
    } else if (event.logicalKey == LogicalKeyboardKey.escape) {
      pushReset();
      _flashKey(resetKeyId);
    } else {
      return false;
    }
    return true;
  }

  /// Ex: 010.0 -> 010 ; 10.01000 -> 10.01
  static String removeTrailingZeros(String nb) {
    /// Zeros above
    nb = nb.replaceFirst(RegExp('^0+'), '');
    if (nb.isEmpty || nb[0] == '.') {
      nb = '0$nb';
    }

    /// Zeros beyond
    if (nb.contains('.')) {
      nb = nb.replaceFirst(RegExp('0+\$'), '');
      if (nb[nb.length - 1] == '.') {
        nb = nb.substring(0, nb.length - 1);
      }
    }

    return nb;
  }
}
