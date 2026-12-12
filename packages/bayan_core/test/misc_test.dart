import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:test/test.dart';
import 'test_helper.dart';

void main() {
  final misc = loadGolden('misc.json') as Map<String, dynamic>;

  group('misc (golden)', () {
    final roundCases =
        (misc['round_half_up'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < roundCases.length; i++) {
      final c = roundCases[i];
      final x = (c['x'] as num).toDouble();
      final d = c['d'] as int;
      final isKnownIssue = c.containsKey('known_issue');

      test('round_half_up[$i]: x=$x, d=$d', () {
        final actual =
            roundHalfUpDecimal(Decimal.parse(x.toString()), d).toDouble();
        if (isKnownIssue) {
          // Corrected Decimal behavior rather than Python float artefact
          if (x == 1.005 && d == 2) {
            expect(actual, equals(1.01));
          } else if (x == 0.285 && d == 2) {
            expect(actual, equals(0.29));
          }
        } else {
          expect(actual, closeTo((c['out'] as num).toDouble(), 1e-12));
        }
      });
    }

    final parseCases = (misc['parse'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < parseCases.length; i++) {
      final c = parseCases[i];
      final s = c['s'] as String;
      test('parse[$i]: "$s"', () {
        if (c['ok'] == true) {
          final out = c['out'];
          if (out == null) {
            expect(parseNum(s), isNull);
          } else {
            expect(parseNum(s), closeTo((out as num).toDouble(), 1e-12));
          }
        } else {
          expect(() => parseNum(s), throwsCalcError(CalcError.invalid));
        }
      });
    }

    final numgCases = (misc['numg'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < numgCases.length; i++) {
      final c = numgCases[i];
      test('numg[$i]: ${c['x']}', () {
        expect(numg((c['x'] as num).toDouble()), equals(c['out']));
      });
    }

    final dateCases = (misc['parse_date'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < dateCases.length; i++) {
      final c = dateCases[i];
      final s = c['s'] as String;
      test('parse_date[$i]: "$s"', () {
        if (c['ok'] == true) {
          expect(parseDate(s), equals(c['out']));
        } else {
          expect(() => parseDate(s), throwsCalcError(CalcError.invalid));
        }
      });
    }

    final fdateCases = (misc['fdate'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < fdateCases.length; i++) {
      final c = fdateCases[i];
      test('fdate[$i]: ${c['s']}', () {
        expect(fdate(c['s'] as String), equals(c['out']));
      });
    }

    final gdCases = (misc['group_digits'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < gdCases.length; i++) {
      final c = gdCases[i];
      final outObj = c['out'] as Map<String, dynamic>;
      test('group_digits[$i]: ${c['s']}', () {
        expect(groupDigits(c['s'] as String), equals(outObj['out']));
      });
    }
  });
}
