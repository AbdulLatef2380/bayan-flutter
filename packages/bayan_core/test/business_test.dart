import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';
import 'test_helper.dart';

void main() {
  final biz = loadGolden('business.json') as Map<String, dynamic>;

  group('Business utilities (golden)', () {
    final invCases = (biz['invoice'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < invCases.length; i++) {
      final c = invCases[i];
      test('invoice[$i]', () {
        final items = (c['items'] as List).cast<List<dynamic>>();
        final actual = calcInvoice(
          items,
          discVal: (c['disc'] as num).toDouble(),
          discMode: c['mode'] as String,
          taxRate: (c['tax'] as num).toDouble(),
        );
        final exp = c['out'] as Map<String, dynamic>;
        for (final k in exp.keys) {
          expect(actual[k], closeTo((exp[k] as num).toDouble(), 1e-9));
        }
      });
    }

    final debtCases = (biz['debts'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < debtCases.length; i++) {
      final c = debtCases[i];
      test('debts[$i]', () {
        final debts = (c['debts'] as List).cast<Map<String, dynamic>>();
        final actual = calcDebtsSummary(debts);
        final exp = c['out'] as List<dynamic>;
        expect(
            actual.totalReceivable, closeTo((exp[0] as num).toDouble(), 1e-9));
        expect(actual.totalPayable, closeTo((exp[1] as num).toDouble(), 1e-9));
        expect(actual.net, closeTo((exp[2] as num).toDouble(), 1e-9));
        final expParties = exp[3] as Map<String, dynamic>;
        expect(actual.parties.keys.toSet(), equals(expParties.keys.toSet()));
        for (final k in expParties.keys) {
          expect(actual.parties[k],
              closeTo((expParties[k] as num).toDouble(), 1e-9));
        }
      });
    }

    final tapeCases = (biz['tape'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < tapeCases.length; i++) {
      final c = tapeCases[i];
      test('tape[$i]', () {
        final items = (c['items'] as List).cast<Map<String, dynamic>>();
        final (rows, running) = recalcTapeItems(
          items,
          defaultTaxRate: (c['tax'] as num).toDouble(),
        );
        final exp = c['out'] as List<dynamic>;
        final expRows = exp[0] as List<dynamic>;
        final expRunning = (exp[1] as num).toDouble();
        expect(running, closeTo(expRunning, 1e-9));
        expect(rows.length, equals(expRows.length));
        for (var j = 0; j < rows.length; j++) {
          final expRow = expRows[j] as List<dynamic>;
          expect(rows[j].item, equals(expRow[0]));
          expect(rows[j].running, closeTo((expRow[1] as num).toDouble(), 1e-9));
        }
      });
    }

    final notices = (biz['bank_notices'] as List).cast<Map<String, dynamic>>();
    for (var i = 0; i < notices.length; i++) {
      final c = notices[i];
      final txt = c['text'] as String;
      final isKnownIssue = c.containsKey('known_issue');

      test('bank_notices[$i]', () {
        if (isKnownIssue) {
          if (i == 3) {
            // Fixed: outgoing supplier payment with "invoice" is NOT Sales revenue (4010)
            final out = analyzeBankNotice(txt);
            expect(out['direction'], equals('out'));
            expect(out['amount'], equals(300.0));
            expect(out['acct_code'], equals('1200'));
          } else if (i == 7) {
            // Fixed: "no numbers here 2026-03-07" has no amount; date part 07 is ignored
            expect(
              () => analyzeBankNotice(txt),
              throwsCalcError(CalcError.invalid),
            );
          } else if (i == 9) {
            // Fixed: Arabic thousands separator ١٢٬٠٠٠ -> 12000.0 and direction is 'in'
            final out = analyzeBankNotice(txt);
            expect(out['platform'], equals('Bankak'));
            expect(out['direction'], equals('in'));
            expect(out['amount'], equals(12000.0));
            expect(out['date'], equals('2026-03-09'));
          }
        } else if (c['ok'] == true) {
          expect(analyzeBankNotice(txt), equals(c['out']));
        } else {
          expect(
            () => analyzeBankNotice(txt),
            throwsCalcError(CalcError.invalid),
          );
        }
      });
    }

    test('summarizeBankNotices and isDuplicateNotice', () {
      final parsed = <Map<String, dynamic>>[];
      for (final c in notices) {
        try {
          parsed.add(analyzeBankNotice(c['text'] as String));
        } on CalcException {
          // skip invalid notices
        }
      }
      final summary = summarizeBankNotices(parsed);
      expect(summary['count'], equals(8));
      expect(summary['total_in'], closeTo(33200.5, 1e-9));
      expect(summary['total_out'], closeTo(127800.0, 1e-9));
      expect(summary['net'], closeTo(-94599.5, 1e-9));

      expect(isDuplicateNotice(parsed[0], parsed), isTrue);
      expect(
        isDuplicateNotice({'ref': 'UNSEEN999', 'raw': 'brand new'}, parsed),
        isFalse,
      );
    });
  });
}
