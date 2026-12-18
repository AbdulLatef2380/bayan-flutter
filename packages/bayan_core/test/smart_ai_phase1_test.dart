import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:test/test.dart';

import 'fixtures/ai_classification_fixtures.dart';

List<Account> _defaultAccounts() => defaultChart
    .map((r) => Account(code: r[0], name: r[1], type: r[2]))
    .toList();

void main() {
  group('Phase 1 - text normalization', () {
    test('digits, separators, diacritics, tatweel and letter variants', () {
      expect(BayanSmartAiEngine.normalizeText('١٢٣٫٥٠'), '123.50');
      expect(BayanSmartAiEngine.normalizeText('۱۲۳'), '123');
      expect(BayanSmartAiEngine.normalizeText('١٬٥٠٠'), '1,500');
      expect(BayanSmartAiEngine.normalizeText('إِيجَار'), 'ايجار');
      expect(BayanSmartAiEngine.normalizeText('الإيجــار'), 'الايجار');
      expect(BayanSmartAiEngine.normalizeText('مدرسة'), 'مدرسه');
      expect(BayanSmartAiEngine.normalizeText('کتاب'), 'كتاب');
      expect(BayanSmartAiEngine.normalizeText('RENT'), 'rent');
      expect(BayanSmartAiEngine.normalizationVersion, 2);
    });
  });

  group('Phase 1 - field extraction', () {
    test('a date is never read as the amount', () {
      expect(BayanSmartAiEngine.extractAmount('دفع 2026-12-18'), isNull);
      final f = BayanSmartAiEngine.extractFields(
          'دفع إيجار بتاريخ 2026-12-18 مبلغ 15000');
      expect(f.date, '2026-12-18');
      expect(f.amount, 15000.0);
      expect(f.amountAmbiguous, isFalse);
    });

    test('day-first dates are parsed and flagged when ambiguous', () {
      final a = BayanSmartAiEngine.extractFields('18/12/2026 دفع 500');
      expect(a.date, '2026-12-18');
      expect(a.dateAmbiguous, isFalse);
      expect(a.amount, 500.0);
      final b = BayanSmartAiEngine.extractFields('05/06/2026 دفع 500');
      expect(b.date, '2026-06-05');
      expect(b.dateAmbiguous, isTrue);
      expect(BayanSmartAiEngine.extractFields('31/02/2026 دفع 500').date,
          isNull);
    });

    test('labelled reference numbers are not money', () {
      final f = BayanSmartAiEngine.extractFields('فاتورة رقم 1042 بمبلغ 2500');
      expect(f.reference, '1042');
      expect(f.amount, 2500.0);
      final g = BayanSmartAiEngine.extractFields('Invoice #A-77 paid 300 USD');
      expect(g.reference, 'a-77');
      expect(g.amount, 300.0);
      expect(g.currency, 'USD');
    });

    test('currency adjacency, percentages and month numbers lose to the amount',
        () {
      expect(
          BayanSmartAiEngine.extractAmount('نمو 15% واستلام 5000 جنيه'), 5000.0);
      expect(BayanSmartAiEngine.extractAmount('شهر 12 مبلغ 15000'), 15000.0);
      expect(BayanSmartAiEngine.extractAmount('دفع 1,500.50 ريال'), 1500.5);
      expect(BayanSmartAiEngine.extractAmount('دفع ١٥٠٠٠'), 15000.0);
      expect(BayanSmartAiEngine.extractFields(r'paid $500').currency, 'USD');
    });

    test('competing plain numbers are flagged ambiguous', () {
      final f = BayanSmartAiEngine.extractFields('دفع 100 و 200');
      expect(f.amount, isNotNull);
      expect(f.amountAmbiguous, isTrue);
    });

    test('invalid amounts are rejected', () {
      expect(BayanSmartAiEngine.extractAmount('999999999999999999'), isNull);
      expect(BayanSmartAiEngine.extractAmount('0'), isNull);
    });
  });

  group('Phase 1 - classification against the real chart', () {
    test('reference fixtures on the default chart', () {
      final accounts = _defaultAccounts();
      for (final (desc, expected) in kAiClassificationFixtures) {
        final s =
            BayanSmartAiEngine.suggestAccountForDescription(desc, accounts);
        expect(s?.code, expected, reason: 'fixture: "$desc"');
      }
    });

    test('utilities map to the default Utilities account (5120), not 5150', () {
      final s = BayanSmartAiEngine.suggestAccountForDescription(
          'Electricity bill', _defaultAccounts());
      expect(s?.code, '5120');
    });

    test('custom chart: rule resolves by name to the real account code', () {
      final accounts = const [
        Account(code: '6001', name: 'Rent', type: 'X'),
        Account(code: '1', name: 'Cash', type: 'A'),
      ];
      final s = BayanSmartAiEngine.suggestAccountForDescription(
          'دفع إيجار', accounts);
      expect(s?.code, '6001');
    });

    test('custom chart: a reused code with another meaning is never suggested',
        () {
      final accounts = const [
        Account(code: '5100', name: 'Marketing', type: 'X'),
        Account(code: '1010', name: 'Cash', type: 'A'),
      ];
      expect(
        BayanSmartAiEngine.suggestAccountForDescription('pay rent', accounts),
        isNull,
      );
    });

    test('allowedTypes restricts the answer to the requested account type', () {
      final accounts = _defaultAccounts();
      expect(
        BayanSmartAiEngine.suggestAccountForDescription('مبيعات', accounts,
            allowedTypes: {'X'}),
        isNull,
      );
      expect(
        BayanSmartAiEngine.suggestAccountForDescription('مبيعات', accounts,
                allowedTypes: {'R'})
            ?.code,
        '4010',
      );
    });

    test('history learns the expense account, never the cash counterpart', () {
      final books = AccountingBooks.withDefaults();
      for (final d in ['2026-12-01', '2026-12-02']) {
        books.postEntry(
          date: d,
          desc: 'مصاريف تغليف الطلبات',
          lines: [
            JournalLine(
                code: '5150', debit: Decimal.fromInt(300), credit: Decimal.zero),
            JournalLine(
                code: '1010', debit: Decimal.zero, credit: Decimal.fromInt(300)),
          ],
        );
      }
      final s = BayanSmartAiEngine.suggestAccountForDescription(
        'تغليف طلبات جديدة',
        books.accounts,
        books: books,
      );
      expect(s, isNotNull);
      expect(s!.code, '5150');
      expect(s.code, isNot('1010'));
      expect(s.learnedFromHistory, isTrue);
    });

    test('confidence is exposed as an uncalibrated label', () {
      final s = BayanSmartAiEngine.suggestAccountForDescription(
          'دفع إيجار', _defaultAccounts());
      expect(s!.isCalibrated, isFalse);
      expect(s.confidenceLabel, 'high');
      expect(smartConfidenceLabel(0.8), 'medium');
      expect(smartConfidenceLabel(0.5), 'low');
    });
  });

  group('Phase 1 - draft entries abstain instead of inventing', () {
    test('date and amount are separated; draft is balanced and reviewable', () {
      final d = BayanSmartAiEngine.parseNaturalLanguageEntry(
        'دفع إيجار 2026-12-18 مبلغ 15000 بنكك',
        _defaultAccounts(),
        todayDate: '2026-01-01',
      );
      expect(d, isNotNull);
      expect(d!.date, '2026-12-18');
      expect(d.amount, 15000.0);
      expect(d.debitCode, '5100');
      expect(d.creditCode, '1020');
      expect(d.needsReview, isFalse);
    });

    test('missing settlement account -> no draft', () {
      final accounts =
          _defaultAccounts().where((a) => a.code != '1020').toList();
      expect(
        BayanSmartAiEngine.parseNaturalLanguageEntry(
            'دفع إيجار 500 عبر بنكك', accounts),
        isNull,
      );
    });

    test('ambiguous amount is flagged for review', () {
      final d = BayanSmartAiEngine.parseNaturalLanguageEntry(
          'دفع إيجار 100 و 200', _defaultAccounts());
      expect(d, isNotNull);
      expect(d!.uncertainFields, contains('amount'));
    });

    test('missing amount is flagged, not guessed', () {
      final d = BayanSmartAiEngine.parseNaturalLanguageEntry(
          'دفع إيجار المحل', _defaultAccounts());
      expect(d, isNotNull);
      expect(d!.amount, 0.0);
      expect(d.uncertainFields, contains('amount'));
    });

    test('receivable needs a collection verb to get a direction', () {
      final accounts = _defaultAccounts();
      expect(
        BayanSmartAiEngine.parseNaturalLanguageEntry('عميل أحمد 500', accounts),
        isNull,
      );
      final d = BayanSmartAiEngine.parseNaturalLanguageEntry(
          'تحصيل من عميل 500 نقدا', accounts);
      expect(d, isNotNull);
      expect(d!.debitCode, '1010');
      expect(d.creditCode, '1100');
    });

    test('paying a supplier debits payable and credits cash', () {
      final d = BayanSmartAiEngine.parseNaturalLanguageEntry(
          'سداد مورد 1200 نقدا', _defaultAccounts());
      expect(d, isNotNull);
      expect(d!.debitCode, '2010');
      expect(d.creditCode, '1010');
      expect(d.amount, 1200.0);
    });

    test('credit purchase of equipment uses payable', () {
      final d = BayanSmartAiEngine.parseNaturalLanguageEntry(
          'شراء معدات 5000 اجل', _defaultAccounts());
      expect(d, isNotNull);
      expect(d!.debitCode, '1500');
      expect(d.creditCode, '2010');
    });

    test('credit sale uses receivable', () {
      final d = BayanSmartAiEngine.parseNaturalLanguageEntry(
          'مبيعات اجل 3000', _defaultAccounts());
      expect(d, isNotNull);
      expect(d!.debitCode, '1100');
      expect(d.creditCode, '4010');
    });

    test('every draft uses accounts that exist and differ', () {
      final accounts = _defaultAccounts();
      final codes = accounts.map((a) => a.code).toSet();
      for (final (desc, _) in kAiClassificationFixtures) {
        final d =
            BayanSmartAiEngine.parseNaturalLanguageEntry('$desc 100', accounts);
        if (d == null) continue;
        expect(codes, contains(d.debitCode), reason: desc);
        expect(codes, contains(d.creditCode), reason: desc);
        expect(d.debitCode, isNot(d.creditCode), reason: desc);
      }
    });
  });
}
