import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';
import 'test_helper.dart';

void main() {
  final cases =
      (loadGolden('convert.json') as List).cast<Map<String, dynamic>>();

  group('convertUnit (golden)', () {
    for (var i = 0; i < cases.length; i++) {
      final c = cases[i];
      final cat = c['cat'] as String;
      final value = (c['value'] as num).toDouble();
      final from = c['from'] as String;
      final to = c['to'] as String;

      test('case $i: $cat $value $from -> $to', () {
        final actual = convertUnit(cat, value, from, to);
        expect(actual, closeTo((c['out'] as num).toDouble(), 1e-12));
      });
    }
  });
}
