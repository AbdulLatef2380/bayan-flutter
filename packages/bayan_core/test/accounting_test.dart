import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';
import 'test_helper.dart';

void main() {
  final acc = loadGolden('accounting.json') as Map<String, dynamic>;

  group('AccountingBooks (golden)', () {
    test('defaultChart, templates, and nextCode match golden', () {
      expect(defaultChart, equals(acc['chart']));
      expect(journalTemplates, equals(acc['templates']));
      final books = AccountingBooks();
      final nc = acc['next_code'] as Map<String, dynamic>;
      for (final e in nc.entries) {
        expect(books.nextCode(e.key), equals(e.value));
      }
    });

    test('empty books throw CalcError.invalid on ledger and fs', () {
      final books = AccountingBooks();
      expect(() => books.ledger('*'), throwsCalcError(CalcError.invalid));
      expect(
        () => books.financialStatements(),
        throwsCalcError(CalcError.invalid),
      );
    });

    test('validate, post, tally, journalText, ledger, and fs match golden', () {
      final books = AccountingBooks();
      final valCases = (acc['validate'] as List).cast<Map<String, dynamic>>();

      for (var i = 0; i < valCases.length; i++) {
        final c = valCases[i];
        final inp = c['input'] as Map<String, dynamic>;
        final date = inp['date'] as String;
        final desc = inp['desc'] as String;
        final lines = (inp['lines'] as List).cast<List<dynamic>>();

        if (c['ok'] == true) {
          final entry = books.validateEntry(date, desc, lines);
          expect(entry.toJson(), equals(c['out']));
          // The first nine cases are the fixture's posted journal. The
          // remaining valid cases exercise validation only and must not
          // mutate the book used by the later golden reports.
          if (i < 9) books.postEntry(entry: entry);
        } else {
          expect(
            () => books.validateEntry(date, desc, lines),
            throwsCalcError(CalcError.invalid),
          );
        }
      }

      expect(
        books.entries.map((e) => e.toJson()).toList(),
        equals(acc['entries_after_post']),
      );
      expect(books.seq, equals(acc['seq']));

      final tallyAll = books.tally();
      final expTallyAll = acc['tally_all'] as Map<String, dynamic>;
      expect(tallyAll.keys.toSet(), equals(expTallyAll.keys.toSet()));
      for (final k in expTallyAll.keys) {
        final pair = tallyAll[k]!;
        final expPair = expTallyAll[k] as List;
        expect(
            pair[0].toDouble(), closeTo((expPair[0] as num).toDouble(), 1e-9));
        expect(
            pair[1].toDouble(), closeTo((expPair[1] as num).toDouble(), 1e-9));
      }

      final tallyFeb = books.tally(since: '2026-02-01');
      final expTallyFeb = acc['tally_since_2026_02_01'] as Map<String, dynamic>;
      expect(tallyFeb.keys.toSet(), equals(expTallyFeb.keys.toSet()));

      expect(books.journalText(), equals(acc['journal_text']));

      final ldgCases = acc['ledger'] as Map<String, dynamic>;
      for (final code in ldgCases.keys) {
        final c = ldgCases[code] as Map<String, dynamic>;
        if (c['ok'] == true) {
          expect(books.ledger(code), equals(c['out']));
        } else {
          expect(() => books.ledger(code), throwsCalcError(CalcError.invalid));
        }
      }

      final fsCases = acc['fs'] as Map<String, dynamic>;
      for (final which in fsCases.keys) {
        final c = fsCases[which] as Map<String, dynamic>;
        expect(
          books.financialStatements(which: which, period: 'All time'),
          equals(c['out']),
        );
      }
    });

    test('fiscalStartIso and Current fiscal year use injectable clock', () {
      expect(
        fiscalStartIso(today: DateTime(2026, 2, 15), fiscalMonth: 4),
        equals('2025-04-01'),
      );
      expect(
        fiscalStartIso(today: DateTime(2026, 4, 1), fiscalMonth: 4),
        equals('2026-04-01'),
      );

      final books = AccountingBooks(
        fiscalMonth: 2,
        clock: () => DateTime(2026, 2, 15),
      );
      books.postEntry(
          entry: books.validateEntry('2026-01-10', 'Jan sale', [
        ['1010', 1000.0, 0.0],
        ['4010', 0.0, 1000.0],
      ]));
      books.postEntry(
          entry: books.validateEntry('2026-02-05', 'Feb sale', [
        ['1010', 2500.0, 0.0],
        ['4010', 0.0, 2500.0],
      ]));
      final fs = books.financialStatements(
        which: 'Income statement',
        period: 'Current fiscal year',
      );
      expect(fs.any((r) => r[0] == 'Fiscal year from' && r[1] == '2026-02-01'),
          isTrue);
      expect(fs.any((r) => r[0] == 'Total revenue' && r[1] == '2,500.00 SAR'),
          isTrue);
    });
  });
}
