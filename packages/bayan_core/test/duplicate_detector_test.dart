import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:test/test.dart';

JournalEntry _e(
  int id,
  String date,
  String desc,
  num amount, {
  String dr = '5120',
  String cr = '1010',
  String currency = '',
  bool reversal = false,
}) {
  final a = Decimal.parse(amount.toString());
  return JournalEntry(
    id: id,
    date: date,
    desc: desc,
    currency: currency,
    isReversal: reversal,
    lines: [
      JournalLine(code: dr, debit: a, credit: Decimal.zero),
      JournalLine(code: cr, debit: Decimal.zero, credit: a),
    ],
  );
}

void main() {
  group('Phase 4 - Duplicate Detector v2: positives', () {
    test('same date, amount, accounts and description -> probable', () {
      final r = DuplicateDetector.detect([
        _e(1, '2026-12-05', 'فاتورة كهرباء ديسمبر', 400),
        _e(2, '2026-12-05', 'فاتورة كهرباء ديسمبر', 400),
      ]);
      expect(r.matches.length, 1);
      final m = r.matches.single;
      expect(m.level, anyOf('probable', 'high'));
      expect(m.firstEntryId, 1);
      expect(m.secondEntryId, 2);
      expect(m.matchedSignals,
          containsAll(['amount', 'date', 'accounts', 'description']));
      expect(m.explainAr(), contains('محتملا التكرار'));
      expect(m.explainEn(), contains('possible duplicates'));
    });

    test('same invoice reference is a high-confidence match', () {
      final r = DuplicateDetector.detect([
        _e(1, '2026-12-01', 'فاتورة رقم 1042 مورد أ', 2500),
        _e(2, '2026-12-02', 'فاتورة رقم 1042 مورد أ', 2500),
      ]);
      expect(r.matches.single.level, 'high');
      expect(r.matches.single.matchedSignals, contains('reference'));
    });

    test('same reference far apart in time is still reported', () {
      final r = DuplicateDetector.detect([
        _e(1, '2026-10-01', 'فاتورة رقم 77', 900),
        _e(2, '2026-12-01', 'فاتورة رقم 77', 900),
      ]);
      expect(r.matches.length, 1);
    });

    test('party signal raises the score; conflicting party lowers it', () {
      final entries = [
        _e(1, '2026-12-05', 'دفعة', 700, dr: '2010', cr: '1010'),
        _e(2, '2026-12-06', 'دفعة', 700, dr: '2010', cr: '1010'),
      ];
      final same = DuplicateDetector.detect(entries,
          partyOf: {1: 'شركة النور', 2: 'شركة النور'});
      final diff = DuplicateDetector.detect(entries,
          partyOf: {1: 'شركة النور', 2: 'شركة الأمل'});
      final none = DuplicateDetector.detect(entries);
      expect(same.matches.single.score, greaterThan(none.matches.single.score));
      expect(diff.matches, isEmpty);
    });

    test('Arabic-Indic digits and letter variants do not hide a duplicate', () {
      final r = DuplicateDetector.detect([
        _e(1, '2026-12-05', 'إيجار المكتب', 1500),
        _e(2, '2026-12-05', 'ايجار المكتب', 1500),
      ]);
      expect(r.matches.length, 1);
      expect(r.matches.single.signals.any((s) => s.detailEn == 'identical description'),
          isTrue);
    });

    test('amounts differing only by FX rounding match on foreign currency', () {
      final r = DuplicateDetector.detect([
        _e(1, '2026-12-05', 'Supplier payment', 1000.00, currency: 'USD'),
        _e(2, '2026-12-05', 'Supplier payment', 1000.40, currency: 'USD'),
      ]);
      expect(r.matches.length, 1);
    });

    test('three identical postings form one group of three', () {
      final r = DuplicateDetector.detect([
        _e(1, '2026-12-05', 'Bank fee', 25),
        _e(2, '2026-12-05', 'Bank fee', 25),
        _e(3, '2026-12-05', 'Bank fee', 25),
      ]);
      expect(r.matches.length, 3);
      expect(r.groups, [
        [1, 2, 3]
      ]);
    });
  });

  group('Phase 4 - Duplicate Detector v2: negatives', () {
    test('monthly recurring rent is not a duplicate', () {
      final r = DuplicateDetector.detect([
        _e(1, '2026-10-01', 'إيجار المكتب', 1500),
        _e(2, '2026-11-01', 'إيجار المكتب', 1500),
        _e(3, '2026-12-01', 'إيجار المكتب', 1500),
      ]);
      expect(r.matches, isEmpty);
    });

    test('different invoice numbers with equal amounts are not duplicates', () {
      final r = DuplicateDetector.detect([
        _e(1, '2026-12-05', 'فاتورة رقم 1042 مورد أ', 2500),
        _e(2, '2026-12-05', 'فاتورة رقم 1043 مورد أ', 2500),
      ]);
      expect(r.matches, isEmpty);
    });

    test('different amount, currency or no common signals -> no match', () {
      expect(
          DuplicateDetector.detect([
            _e(1, '2026-12-05', 'Fuel', 400),
            _e(2, '2026-12-05', 'Fuel', 401),
          ]).matches,
          isEmpty);
      expect(
          DuplicateDetector.detect([
            _e(1, '2026-12-05', 'Fuel', 400),
            _e(2, '2026-12-05', 'Fuel', 400, currency: 'USD'),
          ]).matches,
          isEmpty);
      expect(
          DuplicateDetector.detect([
            _e(1, '2026-12-05', 'Fuel', 400, dr: '5120', cr: '1010'),
            _e(2, '2026-12-05', 'Salary advance', 400, dr: '5300', cr: '1020'),
          ]).matches,
          isEmpty);
    });

    test('reversal entries and mirrored pairs are excluded', () {
      final r = DuplicateDetector.detect([
        _e(1, '2026-12-05', 'Fuel', 400),
        _e(2, '2026-12-05', 'Fuel', 400, reversal: true),
      ]);
      expect(r.matches, isEmpty);
      final mirrored = DuplicateDetector.detect([
        _e(1, '2026-12-05', 'Refund', 400, dr: '5120', cr: '1010'),
        _e(2, '2026-12-05', 'Refund', 400, dr: '1010', cr: '5120'),
      ]);
      expect(mirrored.matches, isEmpty);
    });

    test('zero totals and entries below the materiality floor are ignored', () {
      final r = DuplicateDetector.detect([
        _e(1, '2026-12-05', 'Tiny', 3),
        _e(2, '2026-12-05', 'Tiny', 3),
      ], config: const DuplicateConfig(minAmount: 10));
      expect(r.matches, isEmpty);
      expect(r.entriesConsidered, 0);
    });

    test('empty and single-entry books are safe', () {
      expect(DuplicateDetector.detect(const []).matches, isEmpty);
      expect(
          DuplicateDetector.detect([_e(1, '2026-12-05', 'x', 5)]).matches,
          isEmpty);
    });

    test('never mutates entries and result list is unmodifiable', () {
      final entries = [
        _e(1, '2026-12-05', 'Bank fee', 25),
        _e(2, '2026-12-05', 'Bank fee', 25),
      ];
      final r = DuplicateDetector.detect(entries);
      expect(entries.length, 2);
      expect(() => r.matches.add(r.matches.first), throwsUnsupportedError);
    });
  });

  group('Phase 4 - precision / recall on a labelled review set', () {
    // SYNTHETIC review set: it exercises the measurement mechanics only.
    // Real precision/recall must be measured on a de-identified review set
    // from real books (spec section 12).
    test('precision and recall are computed and meet the acceptance floor', () {
      final entries = <JournalEntry>[
        // true duplicates
        _e(1, '2026-12-05', 'فاتورة كهرباء', 400),
        _e(2, '2026-12-05', 'فاتورة كهرباء', 400),
        _e(3, '2026-12-07', 'فاتورة رقم 900 مورد', 1200, dr: '5100'),
        _e(4, '2026-12-08', 'فاتورة رقم 900 مورد', 1200, dr: '5100'),
        _e(5, '2026-12-09', 'Courier fee', 55),
        _e(6, '2026-12-09', 'Courier fee', 55),
        // look-alikes that are NOT duplicates
        _e(10, '2026-10-01', 'إيجار', 1500),
        _e(11, '2026-11-01', 'إيجار', 1500),
        _e(12, '2026-12-01', 'إيجار', 1500),
        _e(13, '2026-12-10', 'فاتورة رقم 31', 800),
        _e(14, '2026-12-10', 'فاتورة رقم 32', 800),
        _e(15, '2026-12-11', 'Fuel', 90, dr: '5120', cr: '1010'),
        _e(16, '2026-12-11', 'Meals', 90, dr: '5300', cr: '1020'),
      ];
      final report = DuplicateDetector.detect(entries);
      final ev = DuplicateEvaluation.evaluate(report, const [
        (1, 2),
        (3, 4),
        (5, 6),
      ]);
      expect(ev.truePositives, 3);
      expect(ev.falsePositives, 0);
      expect(ev.falseNegatives, 0);
      expect(ev.precision, 1.0);
      expect(ev.recall, 1.0);
      expect(ev.f1, 1.0);
    });

    test('evaluation arithmetic handles misses and false alarms', () {
      final report = DuplicateDetector.detect([
        _e(1, '2026-12-05', 'Bank fee', 25),
        _e(2, '2026-12-05', 'Bank fee', 25),
      ]);
      final ev = DuplicateEvaluation.evaluate(report, const [(1, 2), (7, 8)]);
      expect(ev.truePositives, 1);
      expect(ev.falseNegatives, 1);
      expect(ev.recall, 0.5);
      final none = DuplicateEvaluation.evaluate(report, const []);
      expect(none.falsePositives, 1);
      expect(none.precision, 0.0);
    });
  });

  group('Phase 4 - safety', () {
    test('large book is bounded and reports truncation', () {
      final entries = [
        for (var i = 0; i < 300; i++) _e(i + 1, '2026-12-05', 'Same', 100),
      ];
      final r = DuplicateDetector.detect(entries,
          config: const DuplicateConfig(maxBucketSize: 50));
      expect(r.truncated, isTrue);
      expect(r.pairsScored, lessThanOrEqualTo(50 * 49 ~/ 2));
    });

    test('analysis performs no automatic blocking: health report only warns', () {
      final books = AccountingBooks.withDefaults();
      for (final d in ['2026-12-05', '2026-12-05']) {
        books.postEntry(date: d, desc: 'Utility bill', lines: [
          JournalLine(
              code: '5120',
              debit: Decimal.fromInt(400),
              credit: Decimal.zero),
          JournalLine(
              code: '1010',
              debit: Decimal.zero,
              credit: Decimal.fromInt(400)),
        ]);
      }
      expect(books.entries.length, 2); // both posts succeeded
      final rep = BayanSmartAiEngine.analyzeFinancialHealth(books: books);
      final ins =
          rep.insights.where((i) => i.titleEn.contains('Duplicate')).toList();
      expect(ins.length, 1);
      expect(ins.single.severity, 'warn');
      expect(books.entries.length, 2); // still untouched
    });
  });
}
