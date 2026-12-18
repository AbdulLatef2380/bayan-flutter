import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:test/test.dart';

JournalEntry _e(
  int id,
  String date,
  num amount, {
  String dr = '5150',
  String cr = '1010',
  String currency = '',
  bool reversal = false,
  String desc = 'مصروف',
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

String _day(int n) => '2026-12-${n.toString().padLeft(2, '0')}';

/// Nine ordinary expenses around 100 with a little natural variation.
List<JournalEntry> _normals({int firstId = 1}) {
  const v = [90, 95, 100, 105, 110, 98, 102, 101, 99];
  return [
    for (var i = 0; i < v.length; i++) _e(firstId + i, _day(i + 1), v[i]),
  ];
}

void main() {
  group('Phase 5 - sample-size guard', () {
    test('no statistical alert with fewer than 8 comparable peers', () {
      // 7 ordinary + 1 huge = 8 items in the group -> only 7 peers.
      final entries = [
        for (var i = 0; i < 7; i++) _e(i + 1, _day(i + 1), 100),
        _e(99, _day(10), 25000),
      ];
      final r = AnomalyDetector.detect(entries);
      expect(r.flags, isEmpty);
      expect(r.groupsEvaluated, 0);
      expect(r.groupsSkippedSmallSample, greaterThan(0));
    });

    test('exactly 8 peers is enough', () {
      final entries = [
        for (var i = 0; i < 8; i++) _e(i + 1, _day(i + 1), 100),
        _e(99, _day(10), 25000),
      ];
      final r = AnomalyDetector.detect(entries);
      expect(r.flags.map((f) => f.entryId), [99]);
      expect(r.flags.single.peerCount, 8);
    });

    test('the sample floor is not relaxed by any sensitivity setting', () {
      final entries = [
        for (var i = 0; i < 5; i++) _e(i + 1, _day(i + 1), 100),
        _e(99, _day(10), 25000),
      ];
      final r = AnomalyDetector.detect(entries,
          config: const AnomalyConfig(robustZ: 0.1, materialRelative: 0));
      expect(r.flags, isEmpty);
    });
  });

  group('Phase 5 - robust statistics', () {
    test('MAD path flags a clear outlier and explains the comparison', () {
      final r = AnomalyDetector.detect([..._normals(), _e(99, _day(12), 400)]);
      expect(r.flags.length, 1);
      final f = r.flags.single;
      expect(f.entryId, 99);
      expect(f.method, 'mad');
      expect(f.median, 100);
      expect(f.peerCount, 9);
      expect(f.peerMin, 90);
      expect(f.peerMax, 110);
      expect(f.score, greaterThan(f.threshold));
      expect(f.referenceEntryIds.length, 3);
      expect(f.explainEn(), contains('median 100'));
      expect(f.explainEn(), contains('9 comparable entries'));
      expect(f.explainAr(), contains('الوسيط'));
    });

    test('materiality floor: a small excess never alerts', () {
      // 130 has a huge robust z (MAD is tiny) but is only 30% above median.
      final r = AnomalyDetector.detect([..._normals(), _e(99, _day(12), 130)]);
      expect(r.flags, isEmpty);
    });

    test('absolute materiality floor can be raised', () {
      final r = AnomalyDetector.detect(
        [..._normals(), _e(99, _day(12), 400)],
        config: const AnomalyConfig(materialAbsolute: 1000),
      );
      expect(r.flags, isEmpty);
    });

    test('IQR fallback is used when MAD is zero', () {
      // More than half of the peers equal the median (MAD = 0) while the
      // quartiles still differ (IQR > 0).
      const peers = [10, 20, 30, 40, 100, 100, 100, 100, 100, 100];
      final entries = [
        for (var i = 0; i < peers.length; i++) _e(i + 1, _day(i + 1), peers[i]),
        _e(99, _day(12), 1000),
      ];
      final r = AnomalyDetector.detect(entries);
      final f = r.flags.firstWhere((x) => x.entryId == 99);
      expect(f.method, 'iqr');
      expect(f.explainEn(), contains('interquartile'));
    });

    test('identical peers use the ratio rule (5x by default)', () {
      List<JournalEntry> build(num big) => [
            for (var i = 0; i < 9; i++) _e(i + 1, _day(i + 1), 100),
            _e(99, _day(12), big),
          ];
      expect(AnomalyDetector.detect(build(400)).flags, isEmpty);
      final r = AnomalyDetector.detect(build(600));
      expect(r.flags.single.method, 'ratio');
      expect(r.flags.single.score, closeTo(6.0, 1e-9));
    });

    test('threshold follows the configured robust z', () {
      final entries = [..._normals(), _e(99, _day(12), 112)];
      const loose = AnomalyConfig(robustZ: 3.5, materialRelative: 0);
      const strict = AnomalyConfig(robustZ: 4.5, materialRelative: 0);
      expect(AnomalyDetector.detect(entries, config: loose).flags, isNotEmpty);
      expect(AnomalyDetector.detect(entries, config: strict).flags, isEmpty);
    });

    test('only unusually large amounts are flagged, not small ones', () {
      final r = AnomalyDetector.detect([..._normals(), _e(99, _day(12), 1)]);
      expect(r.flags, isEmpty);
    });

    test('mad helper', () {
      expect(AnomalyDetector.mad([1, 2, 3, 4, 100]), 1.0);
      expect(AnomalyDetector.mad(const []), 0.0);
    });
  });

  group('Phase 5 - grouping and exclusions', () {
    test('groups are separated by account, currency and direction', () {
      // Nine ordinary base-currency entries; the big one is USD, so it has no
      // peers of its own and must not be compared with the base group.
      final usd = [..._normals(), _e(99, _day(12), 5000, currency: 'USD')];
      expect(AnomalyDetector.detect(usd).flags, isEmpty);

      // Same amount on a different expense account: its own (empty) group.
      final other = [
        ..._normals(),
        _e(99, _day(12), 5000, dr: '5300', cr: '1020'),
      ];
      expect(AnomalyDetector.detect(other).flags, isEmpty);

      // Credit side of the same account is a different group from its debits.
      final credit = [
        ..._normals(),
        _e(99, _day(12), 5000, dr: '1010', cr: '5150'),
      ];
      expect(
          AnomalyDetector.detect(credit).flags.where((f) => f.entryId == 99),
          isEmpty);
    });

    test('reversal entries are neither flagged nor used as peers', () {
      final withReversal = [
        ..._normals(),
        _e(99, _day(12), 5000, reversal: true),
      ];
      expect(AnomalyDetector.detect(withReversal).flags, isEmpty);

      // Eight real peers would exist, but four of them are reversals.
      final fewReal = [
        for (var i = 0; i < 4; i++) _e(i + 1, _day(i + 1), 100),
        for (var i = 0; i < 5; i++)
          _e(20 + i, _day(i + 1), 100, reversal: true),
        _e(99, _day(12), 5000),
      ];
      expect(AnomalyDetector.detect(fewReal).flags, isEmpty);
    });

    test('peers outside the lookback window do not count', () {
      final old = [
        for (var i = 0; i < 9; i++)
          _e(i + 1, '2024-06-${(i + 1).toString().padLeft(2, '0')}', 100),
        _e(99, '2026-12-01', 25000),
      ];
      expect(AnomalyDetector.detect(old).flags, isEmpty);
      final wide = AnomalyDetector.detect(old,
          config: const AnomalyConfig(lookbackDays: 1000));
      expect(wide.flags.map((f) => f.entryId), [99]);
    });

    test('user-dismissed entries are never flagged but remain peers', () {
      final entries = [..._normals(), _e(99, _day(12), 400)];
      expect(AnomalyDetector.detect(entries).flags.length, 1);
      final r = AnomalyDetector.detect(entries, dismissedEntryIds: {99});
      expect(r.flags, isEmpty);
    });

    test('entries with unreadable dates are skipped safely', () {
      final entries = [
        for (var i = 0; i < 9; i++) _e(i + 1, 'not-a-date', 100),
        _e(99, 'not-a-date', 25000),
      ];
      final r = AnomalyDetector.detect(entries);
      expect(r.flags, isEmpty);
      expect(r.entriesConsidered, 0);
    });

    test('one flag per entry even when several lines are unusual', () {
      // The huge entry is an outlier on both 5150 (debit) and 1010 (credit).
      final entries = [
        for (var i = 0; i < 9; i++) _e(i + 1, _day(i + 1), 100),
        _e(99, _day(12), 25000),
      ];
      final r = AnomalyDetector.detect(entries);
      expect(r.flags.where((f) => f.entryId == 99).length, 1);
    });

    test('empty book and result immutability', () {
      expect(AnomalyDetector.detect(const []).flags, isEmpty);
      final r = AnomalyDetector.detect([..._normals(), _e(99, _day(12), 400)]);
      expect(() => r.flags.add(r.flags.first), throwsUnsupportedError);
    });

    test('large groups are capped and reported as truncated', () {
      final entries = [
        for (var i = 0; i < 60; i++) _e(i + 1, _day(1 + i % 28), 100),
      ];
      final r = AnomalyDetector.detect(entries,
          config: const AnomalyConfig(maxGroupSize: 30));
      expect(r.truncated, isTrue);
    });
  });

  group('Phase 5 - integration with the health report', () {
    AccountingBooks build(int normals) {
      final books = AccountingBooks.withDefaults();
      for (var i = 0; i < normals; i++) {
        books.postEntry(date: _day(i + 1), desc: 'Normal expense $i', lines: [
          JournalLine(
              code: '5150', debit: Decimal.fromInt(100), credit: Decimal.zero),
          JournalLine(
              code: '1010', debit: Decimal.zero, credit: Decimal.fromInt(100)),
        ]);
      }
      books.postEntry(date: _day(20), desc: 'Big purchase', lines: [
        JournalLine(
            code: '5150', debit: Decimal.fromInt(25000), credit: Decimal.zero),
        JournalLine(
            code: '1010', debit: Decimal.zero, credit: Decimal.fromInt(25000)),
      ]);
      return books;
    }

    test('small history produces no outlier insight', () {
      final rep = BayanSmartAiEngine.analyzeFinancialHealth(books: build(5));
      expect(rep.insights.any((i) => i.titleEn.contains('Outlier')), isFalse);
    });

    test('enough history produces an explained outlier insight', () {
      final rep = BayanSmartAiEngine.analyzeFinancialHealth(books: build(9));
      final ins =
          rep.insights.firstWhere((i) => i.titleEn.contains('Outlier'));
      expect(ins.detailEn, contains('Big purchase'));
      expect(ins.detailEn, contains('comparable entries'));
      expect(ins.severity, 'warn');
    });

    test('analysis does not modify the books', () {
      final books = build(9);
      final before = books.entries.length;
      BayanSmartAiEngine.analyzeFinancialHealth(books: books);
      expect(books.entries.length, before);
    });
  });
}
