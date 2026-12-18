import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:test/test.dart';

/// Posts one revenue entry and one expense entry for a month ('YYYY-MM').
void _month(AccountingBooks b, String ym, num rev, num exp) {
  if (rev != 0) {
    final a = Decimal.parse(rev.toString());
    b.postEntry(date: '$ym-10', desc: 'sale $ym', lines: [
      JournalLine(code: '1010', debit: a, credit: Decimal.zero),
      JournalLine(code: '4010', debit: Decimal.zero, credit: a),
    ]);
  }
  if (exp != 0) {
    final a = Decimal.parse(exp.toString());
    b.postEntry(date: '$ym-20', desc: 'cost $ym', lines: [
      JournalLine(code: '5150', debit: a, credit: Decimal.zero),
      JournalLine(code: '1010', debit: Decimal.zero, credit: a),
    ]);
  }
}

List<String> _months(int n) =>
    [for (var i = 0; i < n; i++) ForecastEvaluator.monthLabel(2026 * 12 + i)];

ForecastAssessment _assess(List<double> rev, [List<double>? exp]) {
  final e = exp ?? List<double>.filled(rev.length, 600);
  return ForecastEvaluator.assess(
      months: _months(rev.length), revenue: rev, expenses: e);
}

void main() {
  group('month helpers', () {
    test('monthIndex / monthLabel', () {
      expect(ForecastEvaluator.monthIndex('2026-12-18'), 2026 * 12 + 11);
      expect(ForecastEvaluator.monthIndex('2026-12'), 2026 * 12 + 11);
      expect(ForecastEvaluator.monthIndex('2026-13-01'), isNull);
      expect(ForecastEvaluator.monthIndex('bad'), isNull);
      expect(ForecastEvaluator.monthLabel(ForecastEvaluator.monthIndex('2027-01')!),
          '2027-01');
    });
  });

  group('monthlySeries', () {
    test('drops the current month, zero-fills gaps, nets reversals, ignores non-P&L',
        () {
      final b = AccountingBooks.withDefaults();
      _month(b, '2026-01', 100, 40);
      _month(b, '2026-03', 300, 0); // February has nothing
      _month(b, '2026-04', 9999, 9999); // current (partial) month
      _month(b, '2026-09', 777, 0); // future
      b.postEntry(
        entry: JournalEntry(
          id: 900,
          date: '2026-01-25',
          desc: 'reversal',
          isReversal: true,
          lines: [
            JournalLine(code: '4010', debit: Decimal.fromInt(30), credit: Decimal.zero),
            JournalLine(code: '1010', debit: Decimal.zero, credit: Decimal.fromInt(30)),
          ],
        ),
      );
      final s = ForecastEvaluator.monthlySeries(b, asOf: DateTime(2026, 4, 10));
      expect(s.months, ['2026-01', '2026-02', '2026-03']);
      expect(s.revenue, [70.0, 0.0, 300.0]);
      expect(s.expenses, [40.0, 0.0, 0.0]);
      final a = ForecastEvaluator.assess(
          months: s.months, revenue: s.revenue, expenses: s.expenses);
      expect(a.emptyMonths, 1);
      expect(a.status, ForecastStatus.insufficientData);
    });

    test('empty books and maxMonths', () {
      expect(ForecastEvaluator.monthlySeries(AccountingBooks.withDefaults()).months,
          isEmpty);
      final b = AccountingBooks.withDefaults();
      for (var i = 0; i < 14; i++) {
        _month(b, ForecastEvaluator.monthLabel(2025 * 12 + i), 100, 50);
      }
      final s = ForecastEvaluator.monthlySeries(b,
          asOf: DateTime(2026, 6, 1), maxMonths: 12);
      expect(s.months.length, 12);
      expect(s.months.last, '2026-05');
      expect(s.months.first, '2025-06');
    });
  });

  group('minimum history (spec 8.4)', () {
    test('5 months → no forecast', () {
      final a = _assess([1, 2, 3, 4, 5].map((e) => e * 100.0).toList());
      expect(a.status, ForecastStatus.insufficientData);
      expect(a.canDisplay, isFalse);
      expect(a.revenue, isNull);
      expect(a.forecastMonths, isEmpty);
    });

    test('6 months → trial; 12 → standard', () {
      final six = _assess([for (var i = 0; i < 6; i++) 1000.0 + 100 * i]);
      expect(six.status, ForecastStatus.trial);
      expect(six.canDisplay, isTrue);
      expect(six.forecastMonths, ['2026-07', '2026-08', '2026-09']);
      expect(six.warningsEn().any((w) => w.contains('Experimental')), isTrue);
      final twelve = _assess([for (var i = 0; i < 12; i++) 1000.0 + 100 * i]);
      expect(twelve.status, ForecastStatus.standard);
    });

    test('never a cash-flow forecast', () {
      expect(_assess([for (var i = 0; i < 8; i++) 1000.0 + i]).isCashFlowForecast,
          isFalse);
    });
  });

  group('walk-forward backtest', () {
    test('OLS is exact on a perfect line and beats the simple benchmarks', () {
      final a = _assess([for (var i = 0; i < 8; i++) 1000.0 + 100 * i]);
      final r = a.revenue!;
      expect(r.forecast[0], closeTo(1800, 1e-6));
      expect(r.forecast[1], closeTo(1900, 1e-6));
      expect(r.forecast[2], closeTo(2000, 1e-6));
      // origins 3..7 at horizon 1
      expect(r.h1.ols!.count, 5);
      expect(r.h1.ols!.mae, closeTo(0, 1e-9));
      expect(r.h1.ols!.wape, closeTo(0, 1e-12));
      expect(r.h1.naiveLast!.mae, closeTo(100, 1e-9));
      expect(r.h1.mean3!.mae, closeTo(200, 1e-9));
      expect(r.grade, ForecastGrade.good);
      expect(r.beatsBenchmarks, isTrue);
      expect(r.horizons[2].ols!.count, 3);
    });

    test('too few folds → unrated, no band', () {
      // 6 months: folds at h=1 are origins 3,4,5 → 3 (graded); h=3 has 1.
      final a = _assess([for (var i = 0; i < 6; i++) 1000.0 + 100 * i]);
      expect(a.revenue!.h1.ols!.count, 3);
      expect(a.revenue!.horizons[2].ols!.count, 1);
      expect(a.hasBand, isFalse);
      expect(a.revenue!.horizons.every((h) => h.band == null), isTrue);
    });

    test('zero actuals → WAPE undefined → unrated', () {
      final a = _assess(List<double>.filled(7, 0.0));
      expect(a.revenue!.h1.ols!.wape, isNull);
      expect(a.revenue!.grade, ForecastGrade.unrated);
      expect(a.overallGrade, ForecastGrade.unrated);
      expect(a.revenue!.forecast, [0.0, 0.0, 0.0]);
    });

    test('projections are clamped at zero', () {
      final a = _assess([for (var i = 0; i < 7; i++) 600.0 - 100 * i]);
      expect(a.revenue!.forecast[0], 0.0);
      expect(a.revenue!.forecast.every((v) => v >= 0), isTrue);
    });

    test('a level shift: OLS lags, so it is flagged as not beating the last value',
        () {
      final a = _assess([...List.filled(6, 100.0), ...List.filled(6, 200.0)]);
      final r = a.revenue!;
      expect(a.status, ForecastStatus.standard);
      expect(r.h1.ols!.count, 9);
      expect(r.h1.ols!.mae, closeTo(23.2419, 1e-3));
      expect(r.h1.naiveLast!.mae, closeTo(11.1111, 1e-3));
      expect(r.h1.ols!.wape, closeTo(0.13945, 1e-4));
      expect(r.h1.ols!.bias, lessThan(0)); // under-forecasts after the jump
      expect(r.beatsBenchmarks, isFalse);
      expect(r.grade, ForecastGrade.good); // WAPE alone is 14%
      expect(a.warningsEn().any((w) => w.contains('does not beat')), isTrue);
      // horizon 1 has enough folds for a range, horizon 3 does not,
      // so no range is drawn at all.
      expect(r.horizons[0].band, isNotNull);
      expect(r.horizons[2].band, isNull);
      expect(a.hasBand, isFalse);
    });

    test('seasonal data over 24 months: seasonal-naive beats OLS and is reported',
        () {
      const seasonal = [
        1000, 1150, 1260, 1300, 1260, 1150, 1000, 850, 740, 700, 740, 850, //
        1000, 1150, 1260, 1300, 1260, 1150, 1000, 850, 740, 700, 740, 850,
      ];
      final a = _assess(seasonal.map((e) => e.toDouble()).toList());
      final r = a.revenue!;
      expect(r.h1.seasonalNaive, isNotNull);
      expect(r.h1.seasonalNaive!.mae, closeTo(0, 1e-9));
      expect(r.h1.ols!.mae, closeTo(220.114, 1e-2));
      expect(r.seasonalBeatsOls, isTrue);
      expect(r.grade, ForecastGrade.fair); // WAPE ≈ 22 %
      expect(a.warningsEn().any((w) => w.contains('seasonality')), isTrue);
    });

    test('seasonal benchmark is not assessed on short history', () {
      final a = _assess([for (var i = 0; i < 12; i++) 1000.0 + 10.0 * (i % 3)]);
      expect(a.revenue!.h1.seasonalNaive, isNull);
      expect(a.revenue!.seasonalBeatsOls, isNull);
    });
  });

  group('forecast range', () {
    // Trend 1000 + 50·i with a ±(20..29) wobble, 16 months.
    const noisy = [
      1020, 1027, 1126, 1121, 1220, 1227, 1326, 1321, //
      1420, 1427, 1526, 1521, 1620, 1627, 1726, 1721,
    ];

    test('is sized from past errors and its coverage is measured', () {
      final a = _assess(noisy.map((e) => e.toDouble()).toList());
      expect(a.hasBand, isTrue);
      final b = a.revenue!.h1.band!;
      expect(b.level, 0.8);
      expect(b.calibrationErrors, 13);
      expect(b.coverageTests, 9);
      expect(b.halfWidth, closeTo(41.6, 1e-6));
      expect(b.coverage, closeTo(1.0, 1e-12));
      expect(a.revenue!.horizons[1].band!.coverage, closeTo(0.75, 1e-12));
      expect(a.revenue!.horizons[2].band!.coverageTests, 7);
      expect(a.revenue!.forecast[0], closeTo(1793.6, 1e-6));
    });

    test('never shown when calibration or coverage tests are missing', () {
      // 10 months: horizon-1 folds = 7 → 7-4 = 3 coverage tests < 4.
      final a = _assess([for (var i = 0; i < 10; i++) 1000.0 + 50 * i + (i.isEven ? 20 : -20)]);
      expect(a.revenue!.h1.ols!.count, 7);
      expect(a.revenue!.h1.band, isNull);
      expect(a.hasBand, isFalse);
      // 11 months: 8 folds → exactly 4 coverage tests → horizon 1 only.
      final b = _assess([for (var i = 0; i < 11; i++) 1000.0 + 50 * i + (i.isEven ? 20 : -20)]);
      expect(b.revenue!.h1.band, isNotNull);
      expect(b.revenue!.h1.band!.coverageTests, 4);
      expect(b.revenue!.horizons[2].band, isNull);
      expect(b.hasBand, isFalse);
    });
  });

  group('BayanSmartAiEngine integration', () {
    AccountingBooks build(int months, {num Function(int)? rev, DateTime? now}) {
      final b = AccountingBooks(clock: () => now ?? DateTime(2026, 12, 15));
      // months ending 2026-11 (the last completed month for asOf = Dec 2026)
      final end = 2026 * 12 + 10;
      for (var i = 0; i < months; i++) {
        final ym = ForecastEvaluator.monthLabel(end - (months - 1) + i);
        _month(b, ym, rev == null ? 1000 + 100 * i : rev(i), 600);
      }
      return b;
    }

    test('8 months: forecast shown as trial, without a range', () {
      final b = build(8);
      final r = BayanSmartAiEngine.analyzeFinancialHealth(
          books: b, asOf: DateTime(2026, 12, 15));
      expect(r.forecast.length, 3);
      expect(r.forecast.first.monthIso, '2026-12');
      expect(r.forecast.first.projectedRevenue, closeTo(1800, 1e-6));
      expect(r.forecast.first.projectedExpenses, closeTo(600, 1e-6));
      expect(r.forecast.every((p) => !p.hasBand), isTrue);
      expect(r.forecastAssessment!.status, ForecastStatus.trial);
      expect(r.forecastAssessment!.monthsUsed, 8);
    });

    test('the partial current month does not move the forecast', () {
      final b = build(8);
      final base = BayanSmartAiEngine.analyzeFinancialHealth(
          books: b, asOf: DateTime(2026, 12, 15));
      _month(b, '2026-12', 999999, 999999);
      final after = BayanSmartAiEngine.analyzeFinancialHealth(
          books: b, asOf: DateTime(2026, 12, 15));
      expect(after.forecast.first.projectedRevenue,
          base.forecast.first.projectedRevenue);
    });

    test('16 months: the range is present, measured and non-negative', () {
      const noisy = [
        1020, 1027, 1126, 1121, 1220, 1227, 1326, 1321, //
        1420, 1427, 1526, 1521, 1620, 1627, 1726, 1721,
      ];
      final b = build(16, rev: (i) => noisy[i]);
      final r = BayanSmartAiEngine.analyzeFinancialHealth(
          books: b, asOf: DateTime(2026, 12, 15));
      final p = r.forecast.first;
      expect(p.hasBand, isTrue);
      expect(p.bandLevel, 0.8);
      expect(p.confidenceHigh - p.projectedRevenue, closeTo(41.6, 1e-6));
      expect(p.projectedRevenue - p.confidenceLow, closeTo(41.6, 1e-6));
      expect(r.forecast.every((q) => q.hasBand && q.confidenceLow >= 0), isTrue);
    });

    test('fewer than 6 months → empty forecast; chat explains why, never says cash flow',
        () {
      final b = build(3);
      final r = BayanSmartAiEngine.analyzeFinancialHealth(
          books: b, asOf: DateTime(2026, 12, 15));
      expect(r.forecast, isEmpty);
      final ans = BayanSmartAiEngine.answerQuery(
          query: 'forecast',
          isAr: false,
          books: b,
          currency: 'SAR');
      expect(ans, contains('at least 6 completed months'));
    });
  });
}
