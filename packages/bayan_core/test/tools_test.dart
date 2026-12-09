import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';
import 'test_helper.dart';

void main() {
  final tools = loadGolden('tools.json') as Map<String, dynamic>;

  group('Financial & accounting tools (golden)', () {
    for (final key in tools.keys) {
      final cases = (tools[key] as List).cast<Map<String, dynamic>>();
      group(key, () {
        for (var i = 0; i < cases.length; i++) {
          final c = cases[i];
          final inp = c['input'] as Map<String, dynamic>;
          final hasKnownIssue = c.containsKey('known_issue');

          test('case $i', () {
            if (c['ok'] == true) {
              final actual = runTool(key, inp);
              if (hasKnownIssue && key == 'ROUND') {
                final numVal = (inp['num'] as num).toDouble();
                if (numVal == 1.005) {
                  // Decimal expects 1.01 instead of Python's float artefact 1.00
                  expect(actual[1], equals(['2 decimal places', '1.01']));
                } else if (numVal == 0.015) {
                  expect(actual[1], equals(['2 decimal places', '0.02']));
                }
              } else {
                expect(actual, equals(c['out']));
              }
            } else {
              final expectedCat = mapPythonError(c['error'] as String);
              expect(
                () => runTool(key, inp),
                throwsCalcError(expectedCat),
              );
            }
          });
        }
      });
    }
  });
}
