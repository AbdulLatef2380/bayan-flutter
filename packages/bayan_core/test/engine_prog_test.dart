import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';
import 'test_helper.dart';

void main() {
  final cases =
      (loadGolden('engine_prog.json') as List).cast<Map<String, dynamic>>();

  group('CalculatorEngine.calculateProg (golden)', () {
    for (var i = 0; i < cases.length; i++) {
      final c = cases[i];
      final expr = c['expr'] as String;
      final base = c['base'] as int;

      test('case $i: "$expr" (base=$base)', () {
        if (c['ok'] == true) {
          final actual = CalculatorEngine.calculateProg(expr, base: base);
          final toBaseMap = c['to_base'] as Map<String, dynamic>;
          expect(actual.toString(), equals(toBaseMap['10']));
          for (final entry in toBaseMap.entries) {
            expect(
              CalculatorEngine.toBase(actual, int.parse(entry.key)),
              equals(entry.value),
            );
          }
        } else {
          final expectedCat = mapPythonError(c['error'] as String);
          expect(
            () => CalculatorEngine.calculateProg(expr, base: base),
            throwsCalcError(expectedCat),
          );
        }
      });
    }
  });
}
