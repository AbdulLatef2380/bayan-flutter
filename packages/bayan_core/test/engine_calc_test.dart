import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';
import 'test_helper.dart';

void main() {
  final cases =
      (loadGolden('engine_calc.json') as List).cast<Map<String, dynamic>>();

  group('CalculatorEngine.calculate (golden)', () {
    for (var i = 0; i < cases.length; i++) {
      final c = cases[i];
      final expr = c['expr'] as String;
      final angle = c['angle'] as String;
      final ans = c['ans'] as String? ?? '0';
      final prec = c['prec'] as int? ?? 12;

      test('case $i: "$expr" ($angle, prec=$prec)', () {
        CalculatorEngine.prec = prec;
        try {
          if (c['ok'] == true) {
            final actual =
                CalculatorEngine.calculate(expr, angle: angle, ans: ans);
            expect(actual, equals(c['out']));
          } else {
            final expectedCat = mapPythonError(c['error'] as String);
            expect(
              () => CalculatorEngine.calculate(expr, angle: angle, ans: ans),
              throwsCalcError(expectedCat),
            );
          }
        } finally {
          CalculatorEngine.prec = 12;
        }
      });
    }
  });
}
