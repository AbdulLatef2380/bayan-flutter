import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';
import 'test_helper.dart';

void main() {
  final cases =
      (loadGolden('inventory.json') as List).cast<Map<String, dynamic>>();

  group('evalInventory (golden)', () {
    for (var i = 0; i < cases.length; i++) {
      final c = cases[i];
      final inp = c['input'] as Map<String, dynamic>;
      final lines = inp['lines'] as String;
      final sys = inp['sys'] as String;
      final method = inp['m'] as String;

      test('case $i: $sys / $method', () {
        if (c['ok'] == true) {
          final actual = evalInventory(lines, sys: sys, method: method);
          expect(actual, equals(c['out']));
        } else {
          final expectedCat = mapPythonError(c['error'] as String);
          expect(
            () => evalInventory(lines, sys: sys, method: method),
            throwsCalcError(expectedCat),
          );
        }
      });
    }
  });
}
