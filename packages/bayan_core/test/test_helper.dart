import 'dart:convert';
import 'dart:io';
import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';

dynamic loadGolden(String filename) {
  final file = File('test/golden/$filename');
  return jsonDecode(file.readAsStringSync());
}

CalcError mapPythonError(String pyError) {
  if (pyError.startsWith('ZeroDivisionError:')) {
    return CalcError.divZero;
  }
  if (pyError.startsWith('OverflowError:')) {
    return CalcError.overflow;
  }
  if (pyError.startsWith('SyntaxError:')) {
    return CalcError.syntax;
  }
  if (pyError.startsWith('ValueError:')) {
    final msg = pyError.toLowerCase();
    if (msg.contains('math domain') ||
        msg.contains('factorial') ||
        msg.contains('undefined tangent') ||
        msg.contains('too large')) {
      return CalcError.invalid;
    }
    return CalcError.invalid;
  }
  return CalcError.invalid;
}

Matcher throwsCalcError(CalcError expected) => throwsA(
      isA<CalcException>().having((e) => e.code, 'code', expected),
    );
