import 'dart:math' as math;

import '../accounting_books.dart';

/// Forecast validation (spec §8.4, phase 6) — pure Dart, no model, no network.
///
/// What this forecasts: **monthly posted revenue and expenses** (accrual
/// basis, straight from the journal). It is *not* a cash-flow forecast: a
/// posted sale is not necessarily collected, a posted expense not necessarily
/// paid. A real cash-flow forecast needs due dates and payment behaviour,
/// which the books do not hold yet (spec §8.4).
///
/// Method: the existing OLS linear trend is kept as the baseline, and it is
/// *tested* instead of trusted:
///  * walk-forward backtest (expanding window, origin moves one month at a
///    time, horizons 1..[ForecastConfig.horizon]);
///  * MAE, WAPE and bias per horizon, for OLS and for simple benchmarks
///    (last value, mean of last 3 months, and seasonal-naive when the history
///    is long enough);
///  * a range is shown **only** when it can be sized from past out-of-sample
///    errors *and* its coverage has been measured on later folds.
///
/// Only completed months are used: the month containing `asOf` is partial and
/// would bias the trend downwards, so it is dropped.
enum ForecastStatus {
  /// Fewer than [ForecastConfig.minMonthsTrial] completed months: no forecast.
  insufficientData,

  /// 6–11 months: shown as experimental, seasonality not assessed.
  trial,

  /// 12+ months.
  standard,
}

enum ForecastGrade { good, fair, poor, unrated }

class ForecastConfig {
  /// Months ahead to forecast.
  final int horizon;

  /// Minimum completed months to show anything (spec: 6 for the trial view).
  final int minMonthsTrial;

  /// Months from which the status is `standard` (spec: 12 for seasonality).
  final int minMonthsStandard;

  /// Shortest training window used in the backtest.
  final int minTrainMonths;

  /// Backtest folds (at horizon 1) needed before accuracy is graded.
  final int minFoldsForGrade;

  /// Past errors needed before a range can be sized.
  final int minCalibrationErrors;

  /// Later folds on which coverage must be measured before a range is shown.
  final int minCoverageTests;

  /// Nominal coverage of the range (empirical quantile of |error|).
  final double bandLevel;

  /// WAPE (horizon 1) thresholds.
  final double goodWape;
  final double fairWape;

  /// Season length for the seasonal-naive benchmark.
  final int seasonLength;

  /// Months of history kept (most recent).
  final int maxMonths;

  const ForecastConfig({
    this.horizon = 3,
    this.minMonthsTrial = 6,
    this.minMonthsStandard = 12,
    this.minTrainMonths = 3,
    this.minFoldsForGrade = 3,
    this.minCalibrationErrors = 4,
    this.minCoverageTests = 4,
    this.bandLevel = 0.8,
    this.goodWape = 0.20,
    this.fairWape = 0.40,
    this.seasonLength = 12,
    this.maxMonths = 36,
  });
}

/// Error summary of one model at one horizon.
class ErrorStats {
  final int count;

  /// Mean absolute error (base currency).
  final double mae;

  /// Σ|error| / Σ|actual|; null when the actuals sum to zero.
  final double? wape;

  /// Mean (forecast − actual): positive = the model over-forecasts.
  final double bias;

  const ErrorStats(
      {required this.count,
      required this.mae,
      required this.wape,
      required this.bias});

  static ErrorStats? _fromFolds(List<_Fold> folds) {
    if (folds.isEmpty) return null;
    var abs = 0.0, act = 0.0, signed = 0.0;
    for (final f in folds) {
      abs += (f.actual - f.pred).abs();
      act += f.actual.abs();
      signed += f.pred - f.actual;
    }
    final n = folds.length;
    return ErrorStats(
      count: n,
      mae: abs / n,
      wape: act > 0 ? abs / act : null,
      bias: signed / n,
    );
  }
}

/// A range sized from past errors, with its measured coverage.
class BandInfo {
  /// Half-width: the [level] empirical quantile of past |error|.
  final double halfWidth;
  final double level;

  /// Past errors the half-width was sized from.
  final int calibrationErrors;

  /// Share of later folds whose actual fell inside a band sized only from the
  /// folds before them (truly out-of-sample).
  final double coverage;
  final int coverageTests;

  const BandInfo({
    required this.halfWidth,
    required this.level,
    required this.calibrationErrors,
    required this.coverage,
    required this.coverageTests,
  });
}

class HorizonResult {
  final int horizon;
  final ErrorStats? ols;
  final ErrorStats? naiveLast;
  final ErrorStats? mean3;
  final ErrorStats? seasonalNaive;

  /// Null whenever the range cannot be justified (see [ForecastConfig]).
  final BandInfo? band;

  const HorizonResult({
    required this.horizon,
    this.ols,
    this.naiveLast,
    this.mean3,
    this.seasonalNaive,
    this.band,
  });
}

class SeriesEvaluation {
  final String name; // 'revenue' | 'expenses'
  final List<double> values;

  /// OLS forecast for horizons 1..H (clamped at 0).
  final List<double> forecast;
  final List<HorizonResult> horizons; // index 0 = horizon 1
  final ForecastGrade grade;

  /// OLS no worse than the best simple benchmark at horizon 1; null if there
  /// are too few folds to say.
  final bool? beatsBenchmarks;

  /// Seasonal-naive beat OLS at horizon 1 (only assessed with a long history).
  final bool? seasonalBeatsOls;

  const SeriesEvaluation({
    required this.name,
    required this.values,
    required this.forecast,
    required this.horizons,
    required this.grade,
    required this.beatsBenchmarks,
    required this.seasonalBeatsOls,
  });

  HorizonResult get h1 => horizons.first;
  bool get hasBandForAllHorizons => horizons.every((h) => h.band != null);
}

class ForecastAssessment {
  final ForecastStatus status;
  final ForecastConfig config;

  /// Completed months used, oldest first, zero-filled ('YYYY-MM').
  final List<String> months;

  /// Months in that window with no posted revenue and no expenses.
  final int emptyMonths;

  /// Months being forecast ('YYYY-MM').
  final List<String> forecastMonths;
  final SeriesEvaluation? revenue;
  final SeriesEvaluation? expenses;

  const ForecastAssessment({
    required this.status,
    required this.config,
    required this.months,
    required this.emptyMonths,
    required this.forecastMonths,
    required this.revenue,
    required this.expenses,
  });

  /// This is a revenue/expense projection, never a cash-flow forecast.
  bool get isCashFlowForecast => false;

  bool get canDisplay =>
      status != ForecastStatus.insufficientData &&
      revenue != null &&
      expenses != null;

  int get monthsUsed => months.length;
  String get firstMonth => months.isEmpty ? '' : months.first;
  String get lastMonth => months.isEmpty ? '' : months.last;

  /// Worst of the two series; `unrated` if either could not be graded.
  ForecastGrade get overallGrade {
    if (!canDisplay) return ForecastGrade.unrated;
    final gs = [revenue!.grade, expenses!.grade];
    if (gs.contains(ForecastGrade.unrated)) return ForecastGrade.unrated;
    if (gs.contains(ForecastGrade.poor)) return ForecastGrade.poor;
    if (gs.contains(ForecastGrade.fair)) return ForecastGrade.fair;
    return ForecastGrade.good;
  }

  /// A range is drawn only when revenue has one for every shown horizon.
  bool get hasBand => canDisplay && revenue!.hasBandForAllHorizons;

  /// WAPE at horizon 1 (revenue, expenses), when measured.
  double? get revenueWape => revenue?.h1.ols?.wape;
  double? get expensesWape => expenses?.h1.ols?.wape;

  List<String> warningsAr() => _warnings(true);
  List<String> warningsEn() => _warnings(false);

  List<String> _warnings(bool ar) {
    final w = <String>[];
    if (!canDisplay) return w;
    if (status == ForecastStatus.trial) {
      w.add(ar
          ? 'عرض تجريبي: التاريخ أقل من ${config.minMonthsStandard} شهراً، ولم تُختبر الموسمية.'
          : 'Experimental view: under ${config.minMonthsStandard} months of history; seasonality not tested.');
    }
    if (overallGrade == ForecastGrade.unrated) {
      w.add(ar
          ? 'لا توجد اختبارات رجعية كافية لتقدير الدقة بعد (يلزم ${config.minFoldsForGrade} فترات اختبار على الأقل).'
          : 'Not enough backtest folds to measure accuracy yet (at least ${config.minFoldsForGrade} needed).');
    }
    for (final s in [revenue!, expenses!]) {
      final label = ar
          ? (s.name == 'revenue' ? 'الإيرادات' : 'المصروفات')
          : (s.name == 'revenue' ? 'Revenue' : 'Expenses');
      if (s.beatsBenchmarks == false) {
        w.add(ar
            ? '$label: الاتجاه الخطي لا يتفوق على التقدير البسيط (آخر قيمة أو متوسط 3 أشهر) في الاختبار الرجعي؛ تعامل مع التوقع بحذر.'
            : '$label: the linear trend does not beat a simple benchmark (last value / 3-month mean) in the backtest; treat with caution.');
      }
      if (s.seasonalBeatsOls == true) {
        w.add(ar
            ? '$label: المقارنة بنفس الشهر من العام السابق أدق من الاتجاه الخطي؛ قد توجد موسمية غير مُنمذجة.'
            : '$label: same-month-last-year beat the linear trend; there may be unmodelled seasonality.');
      }
    }
    if (emptyMonths > 0) {
      w.add(ar
          ? 'يوجد $emptyMonths شهر/أشهر بلا أي إيراد أو مصروف مرحّل ضمن الفترة؛ عُدّت أصفاراً.'
          : '$emptyMonths month(s) in the window have no posted revenue or expenses and were treated as zero.');
    }
    if (!hasBand) {
      w.add(ar
          ? 'لا يُعرض نطاق توقع: لا يتوفر تاريخ كافٍ لتحجيمه وقياس تغطيته.'
          : 'No forecast range shown: not enough history to size it and measure its coverage.');
    }
    return w;
  }

  String explainAr() {
    if (!canDisplay) {
      return 'يلزم ${config.minMonthsTrial} أشهر مكتملة على الأقل (المتوفر: $monthsUsed).';
    }
    final r = revenueWape, x = expensesWape;
    final acc = (r == null || x == null)
        ? 'الدقة غير مقاسة بعد'
        : 'خطأ WAPE لشهر واحد: إيرادات ${(r * 100).toStringAsFixed(0)}%، مصروفات ${(x * 100).toStringAsFixed(0)}%';
    return 'توقع الإيرادات والمصروفات (ليس تدفقاً نقدياً) من $monthsUsed شهراً مكتملاً ($firstMonth → $lastMonth). $acc.';
  }

  String explainEn() {
    if (!canDisplay) {
      return 'At least ${config.minMonthsTrial} completed months are needed (available: $monthsUsed).';
    }
    final r = revenueWape, x = expensesWape;
    final acc = (r == null || x == null)
        ? 'Accuracy not measured yet'
        : '1-month WAPE: revenue ${(r * 100).toStringAsFixed(0)}%, expenses ${(x * 100).toStringAsFixed(0)}%';
    return 'Revenue & expense projection (not a cash-flow forecast) from $monthsUsed completed months ($firstMonth → $lastMonth). $acc.';
  }
}

class _Fold {
  final double actual;
  final double pred;
  const _Fold(this.actual, this.pred);
  double get absErr => (actual - pred).abs();
}

typedef _Model = double? Function(List<double> train, int h);

class ForecastEvaluator {
  ForecastEvaluator._();

  // ---------------------------------------------------------------- series

  /// `YYYY-MM[-DD]` → month index (year·12 + month−1), or null if unreadable.
  static int? monthIndex(String date) {
    final m = RegExp(r'^(\d{4})-(\d{2})').firstMatch(date);
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    if (mo < 1 || mo > 12) return null;
    return y * 12 + mo - 1;
  }

  static String monthLabel(int idx) =>
      '${idx ~/ 12}-${(idx % 12 + 1).toString().padLeft(2, '0')}';

  /// Completed months only (the month of [asOf] and later are dropped),
  /// contiguous and zero-filled, oldest first, at most [maxMonths].
  /// Revenue = credits − debits on `R` accounts; expenses = debits − credits
  /// on `X` accounts (reversals net out, as in the dashboard).
  static ({List<String> months, List<double> revenue, List<double> expenses})
      monthlySeries(AccountingBooks books,
          {DateTime? asOf, int maxMonths = 36}) {
    final now = asOf ?? books.clock();
    final cur = now.year * 12 + now.month - 1;
    final rev = <int, double>{};
    final exp = <int, double>{};
    for (final e in books.entries) {
      final idx = monthIndex(e.date);
      if (idx == null || idx >= cur) continue;
      for (final l in e.lines) {
        final acc = books.accountByCode(l.code);
        if (acc == null) continue;
        final d = l.debit.toDouble();
        final c = l.credit.toDouble();
        if (acc.type == 'R') {
          rev[idx] = (rev[idx] ?? 0.0) + (c - d);
        } else if (acc.type == 'X') {
          exp[idx] = (exp[idx] ?? 0.0) + (d - c);
        }
      }
    }
    final all = {...rev.keys, ...exp.keys};
    if (all.isEmpty) return (months: <String>[], revenue: <double>[], expenses: <double>[]);
    final last = cur - 1;
    final first = math.max(all.reduce(math.min), last - maxMonths + 1);
    final months = <String>[], r = <double>[], x = <double>[];
    for (var i = first; i <= last; i++) {
      months.add(monthLabel(i));
      r.add(rev[i] ?? 0.0);
      x.add(exp[i] ?? 0.0);
    }
    return (months: months, revenue: r, expenses: x);
  }

  // ---------------------------------------------------------------- models

  /// OLS line over the training window, evaluated h steps after its end.
  /// Clamped at zero (negative revenue/expense projections are not useful).
  static double olsPredict(List<double> train, int h) {
    final n = train.length;
    if (n == 1) return math.max(0.0, train.first);
    final meanX = (n - 1) / 2.0;
    final meanY = train.reduce((a, b) => a + b) / n;
    var sxx = 0.0, sxy = 0.0;
    for (var i = 0; i < n; i++) {
      final dx = i - meanX;
      sxx += dx * dx;
      sxy += dx * (train[i] - meanY);
    }
    final b = sxx > 0 ? sxy / sxx : 0.0;
    final a = meanY - b * meanX;
    return math.max(0.0, a + b * (n - 1 + h));
  }

  static double _naiveLast(List<double> t, int h) => t.last;

  static double? _mean3(List<double> t, int h) {
    if (t.length < 3) return null;
    final s = t.sublist(t.length - 3);
    return s.reduce((a, b) => a + b) / 3;
  }

  static _Model _seasonal(int season) => (t, h) {
        // Value one season before the target month; needs a full season.
        final idx = t.length - 1 + h - season;
        if (t.length < season || idx < 0 || idx >= t.length) return null;
        return t[idx];
      };

  // -------------------------------------------------------------- backtest

  static List<_Fold> _walkForward(
      List<double> v, int h, _Model model, int minTrain) {
    final folds = <_Fold>[];
    for (var n = minTrain; n + h - 1 <= v.length - 1; n++) {
      final p = model(v.sublist(0, n), h);
      if (p == null) continue;
      folds.add(_Fold(v[n + h - 1], p));
    }
    return folds;
  }

  /// Empirical quantile (conservative, ceil-rank).
  static double _quantile(List<double> xs, double q) {
    final s = [...xs]..sort();
    final i = (q * s.length - 1e-9).ceil() - 1;
    return s[i.clamp(0, s.length - 1)];
  }

  /// Range sized from past |errors|; its coverage is measured by re-sizing it
  /// at each later fold from the folds *before* that fold only.
  static BandInfo? _band(List<_Fold> olsFolds, ForecastConfig c) {
    final errs = [for (final f in olsFolds) f.absErr];
    if (errs.length < c.minCalibrationErrors) return null;
    final tests = errs.length - c.minCalibrationErrors;
    if (tests < c.minCoverageTests) return null;
    var hits = 0;
    for (var k = c.minCalibrationErrors; k < errs.length; k++) {
      final hw = _quantile(errs.sublist(0, k), c.bandLevel);
      if (errs[k] <= hw) hits++;
    }
    return BandInfo(
      halfWidth: _quantile(errs, c.bandLevel),
      level: c.bandLevel,
      calibrationErrors: errs.length,
      coverage: hits / tests,
      coverageTests: tests,
    );
  }

  static SeriesEvaluation evaluateSeries(
      String name, List<double> values, ForecastConfig c) {
    final horizons = <HorizonResult>[];
    final forecast = <double>[];
    final seasonal = _seasonal(c.seasonLength);
    for (var h = 1; h <= c.horizon; h++) {
      forecast.add(olsPredict(values, h));
      final ols = _walkForward(values, h, (t, k) => olsPredict(t, k), c.minTrainMonths);
      final last = _walkForward(values, h, _naiveLast, c.minTrainMonths);
      final m3 = _walkForward(values, h, _mean3, c.minTrainMonths);
      final sn = _walkForward(values, h, seasonal, c.minTrainMonths);
      horizons.add(HorizonResult(
        horizon: h,
        ols: ErrorStats._fromFolds(ols),
        naiveLast: ErrorStats._fromFolds(last),
        mean3: ErrorStats._fromFolds(m3),
        // Seasonal-naive only counts with enough folds to be comparable.
        seasonalNaive:
            sn.length >= c.minFoldsForGrade ? ErrorStats._fromFolds(sn) : null,
        band: _band(ols, c),
      ));
    }

    final h1 = horizons.first;
    final enough = (h1.ols?.count ?? 0) >= c.minFoldsForGrade;

    var grade = ForecastGrade.unrated;
    if (enough && h1.ols!.wape != null) {
      final w = h1.ols!.wape!;
      grade = w <= c.goodWape
          ? ForecastGrade.good
          : (w <= c.fairWape ? ForecastGrade.fair : ForecastGrade.poor);
    }

    bool? beats;
    if (enough && h1.naiveLast != null && h1.mean3 != null) {
      final bestSimple = math.min(h1.naiveLast!.mae, h1.mean3!.mae);
      beats = h1.ols!.mae <= bestSimple;
    }
    bool? seasonalBetter;
    if (enough && h1.seasonalNaive != null) {
      seasonalBetter = h1.seasonalNaive!.mae < h1.ols!.mae;
    }

    return SeriesEvaluation(
      name: name,
      values: values,
      forecast: forecast,
      horizons: horizons,
      grade: grade,
      beatsBenchmarks: beats,
      seasonalBeatsOls: seasonalBetter,
    );
  }

  // ------------------------------------------------------------------ main

  static ForecastAssessment assess({
    required List<String> months,
    required List<double> revenue,
    required List<double> expenses,
    ForecastConfig config = const ForecastConfig(),
  }) {
    assert(months.length == revenue.length && months.length == expenses.length);
    final n = months.length;
    var empty = 0;
    for (var i = 0; i < n; i++) {
      if (revenue[i] == 0 && expenses[i] == 0) empty++;
    }
    if (n < config.minMonthsTrial) {
      return ForecastAssessment(
        status: ForecastStatus.insufficientData,
        config: config,
        months: months,
        emptyMonths: empty,
        forecastMonths: const [],
        revenue: null,
        expenses: null,
      );
    }
    final lastIdx = monthIndex(months.last)!;
    return ForecastAssessment(
      status: n >= config.minMonthsStandard
          ? ForecastStatus.standard
          : ForecastStatus.trial,
      config: config,
      months: months,
      emptyMonths: empty,
      forecastMonths: [
        for (var h = 1; h <= config.horizon; h++) monthLabel(lastIdx + h)
      ],
      revenue: evaluateSeries('revenue', revenue, config),
      expenses: evaluateSeries('expenses', expenses, config),
    );
  }

  static ForecastAssessment assessBooks(AccountingBooks books,
      {DateTime? asOf, ForecastConfig config = const ForecastConfig()}) {
    final s = monthlySeries(books, asOf: asOf, maxMonths: config.maxMonths);
    return assess(
        months: s.months,
        revenue: s.revenue,
        expenses: s.expenses,
        config: config);
  }
}
