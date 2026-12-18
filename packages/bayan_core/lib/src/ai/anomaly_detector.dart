import '../accounting_books.dart';

/// Robust Anomaly Detector v2 (spec §8.2) — pure Dart, explainable.
///
/// Replaces the global Z-score. A journal line is compared only with *peers*:
/// other lines of the same account, the same currency, the same direction
/// (debit or credit) and within a lookback window. Peers are summarised with
/// robust statistics (median + MAD, falling back to IQR, then to a plain
/// ratio when the peers are all identical).
///
/// Guards (spec §11 phase 5 acceptance):
///  * no statistical alert with fewer than [AnomalyConfig.minSample] peers;
///  * a materiality floor so small differences never alert;
///  * reversal entries are neither flagged nor used as peers;
///  * every flag carries the reason and the comparison it was based on.
///
/// The detector never changes, blocks or deletes anything.
class AnomalyConfig {
  /// Modified z-score threshold (Iglewicz–Hoaglin recommend 3.5).
  final double robustZ;

  /// Minimum number of comparable peers before any statistical alert.
  final int minSample;

  /// Peers must be within this many days of the entry (either side).
  final int lookbackDays;

  /// IQR fence multiplier (Q3 + k·IQR) used when MAD is zero.
  final double iqrFence;

  /// When peers are all identical, flag at or above this multiple of them.
  final double ratioFactor;

  /// The excess over the median must be at least this share of the median.
  final double materialRelative;

  /// ...and at least this absolute amount (base currency).
  final double materialAbsolute;

  /// Safety cap per group (most recent kept).
  final int maxGroupSize;

  const AnomalyConfig({
    this.robustZ = 3.5,
    this.minSample = 8,
    this.lookbackDays = 365,
    this.iqrFence = 3.0,
    this.ratioFactor = 5.0,
    this.materialRelative = 0.5,
    this.materialAbsolute = 0.0,
    this.maxGroupSize = 1500,
  });
}

class AnomalyFlag {
  final int entryId;
  final String accountCode;
  final String currency;

  /// `debit` or `credit`.
  final String side;
  final double amount;

  /// `mad`, `iqr` or `ratio`.
  final String method;

  /// Robust z (mad), fence distance in IQRs (iqr) or multiple of median (ratio).
  final double score;
  final double threshold;

  /// Reference sample.
  final int peerCount;
  final double median;
  final double spread; // MAD for `mad`, IQR otherwise
  final double peerMin;
  final double peerMax;
  final List<int> referenceEntryIds;
  final int lookbackDays;

  const AnomalyFlag({
    required this.entryId,
    required this.accountCode,
    required this.currency,
    required this.side,
    required this.amount,
    required this.method,
    required this.score,
    required this.threshold,
    required this.peerCount,
    required this.median,
    required this.spread,
    required this.peerMin,
    required this.peerMax,
    required this.referenceEntryIds,
    required this.lookbackDays,
  });

  double get timesMedian => median > 0 ? amount / median : 0.0;

  String _num(double v) => v.toStringAsFixed(v.abs() >= 100 ? 0 : 2);

  String get _cur => currency.isEmpty ? '' : ' $currency';

  String explainAr() =>
      'مبلغ ${_num(amount)}$_cur على الحساب $accountCode '
      '(${side == 'debit' ? 'مدين' : 'دائن'}) يساوي '
      '${timesMedian.toStringAsFixed(1)} ضعف المعتاد '
      '(الوسيط ${_num(median)}، من $peerCount قيداً مماثلاً خلال '
      '$lookbackDays يوماً، النطاق ${_num(peerMin)}–${_num(peerMax)}). '
      'الطريقة: ${_methodAr()}.';

  String explainEn() =>
      'Amount ${_num(amount)}$_cur on account $accountCode ($side) is '
      '${timesMedian.toStringAsFixed(1)}x the typical value '
      '(median ${_num(median)}, from $peerCount comparable entries within '
      '$lookbackDays days, range ${_num(peerMin)}–${_num(peerMax)}). '
      'Method: ${_methodEn()}.';

  String _methodAr() => switch (method) {
        'mad' => 'الانحراف المطلق الوسيط (z=${score.toStringAsFixed(1)})',
        'iqr' => 'المدى الربعي (${score.toStringAsFixed(1)} فوق الربيع الأعلى)',
        _ => 'نسبة إلى قيم متطابقة',
      };

  String _methodEn() => switch (method) {
        'mad' => 'median absolute deviation (z=${score.toStringAsFixed(1)})',
        'iqr' => 'interquartile range (${score.toStringAsFixed(1)} IQR above Q3)',
        _ => 'ratio to identical peers',
      };
}

class AnomalyReport {
  final List<AnomalyFlag> flags;
  final int entriesConsidered;
  final int groupsEvaluated;

  /// Groups that had too few peers to say anything statistically.
  final int groupsSkippedSmallSample;
  final bool truncated;

  const AnomalyReport({
    required this.flags,
    required this.entriesConsidered,
    required this.groupsEvaluated,
    required this.groupsSkippedSmallSample,
    this.truncated = false,
  });
}

class _Item {
  final int entryId;
  final DateTime date;
  final double amount;
  _Item(this.entryId, this.date, this.amount);
}

class AnomalyDetector {
  AnomalyDetector._();

  /// [dismissedEntryIds] are entries the user marked "not an anomaly": they
  /// are never flagged (but remain valid peers).
  static AnomalyReport detect(
    List<JournalEntry> entries, {
    AnomalyConfig config = const AnomalyConfig(),
    Set<int> dismissedEntryIds = const {},
  }) {
    final groups = <String, List<_Item>>{};
    final considered = <int>{};

    for (final e in entries) {
      if (e.isReversal) continue;
      final date = _parseDate(e.date);
      if (date == null) continue;
      for (final l in e.lines) {
        final d = l.debit.toDouble();
        final c = l.credit.toDouble();
        if (d > 0) {
          (groups['${l.code}|${e.currency}|debit'] ??= [])
              .add(_Item(e.id, date, d));
          considered.add(e.id);
        }
        if (c > 0) {
          (groups['${l.code}|${e.currency}|credit'] ??= [])
              .add(_Item(e.id, date, c));
          considered.add(e.id);
        }
      }
    }

    var truncated = false;
    var evaluated = 0;
    var skipped = 0;
    final best = <int, AnomalyFlag>{};

    for (final kv in groups.entries) {
      var items = kv.value;
      if (items.length > config.maxGroupSize) {
        items = [...items]..sort((a, b) => b.date.compareTo(a.date));
        items = items.take(config.maxGroupSize).toList();
        truncated = true;
      }
      if (items.length < config.minSample + 1) {
        skipped++;
        continue;
      }
      evaluated++;
      final parts = kv.key.split('|');
      final code = parts[0];
      final currency = parts[1];
      final side = parts[2];

      for (final target in items) {
        if (dismissedEntryIds.contains(target.entryId)) continue;
        final peers = <_Item>[];
        for (final p in items) {
          if (identical(p, target) || p.entryId == target.entryId) continue;
          if (p.date.difference(target.date).inDays.abs() <=
              config.lookbackDays) {
            peers.add(p);
          }
        }
        if (peers.length < config.minSample) continue;

        final flag = _evaluate(target, peers, code, currency, side, config);
        if (flag == null) continue;
        final prev = best[flag.entryId];
        if (prev == null || flag.timesMedian > prev.timesMedian) {
          best[flag.entryId] = flag;
        }
      }
    }

    final flags = best.values.toList()
      ..sort((a, b) {
        final s = b.timesMedian.compareTo(a.timesMedian);
        return s != 0 ? s : a.entryId.compareTo(b.entryId);
      });

    return AnomalyReport(
      flags: List.unmodifiable(flags),
      entriesConsidered: considered.length,
      groupsEvaluated: evaluated,
      groupsSkippedSmallSample: skipped,
      truncated: truncated,
    );
  }

  static AnomalyFlag? _evaluate(
    _Item target,
    List<_Item> peers,
    String code,
    String currency,
    String side,
    AnomalyConfig cfg,
  ) {
    final vals = peers.map((p) => p.amount).toList()..sort();
    final med = _quantile(vals, 0.5);
    if (med <= 0) return null;
    final x = target.amount;
    final excess = x - med;
    if (excess <= 0) return null; // upper outliers only

    // Materiality: tiny differences never alert.
    if (excess < cfg.materialAbsolute || excess < cfg.materialRelative * med) {
      return null;
    }

    final devs = vals.map((v) => (v - med).abs()).toList()..sort();
    final mad = _quantile(devs, 0.5);
    final q1 = _quantile(vals, 0.25);
    final q3 = _quantile(vals, 0.75);
    final iqr = q3 - q1;

    final String method;
    final double score;
    final double threshold;
    final double spread;
    if (mad > 0) {
      method = 'mad';
      score = 0.6745 * excess / mad;
      threshold = cfg.robustZ;
      spread = mad;
      if (score < threshold) return null;
    } else if (iqr > 0) {
      method = 'iqr';
      score = (x - q3) / iqr;
      threshold = cfg.iqrFence;
      spread = iqr;
      if (score <= threshold) return null;
    } else {
      method = 'ratio';
      score = x / med;
      threshold = cfg.ratioFactor;
      spread = 0.0;
      if (score < threshold) return null;
    }

    // Reference entries: the largest comparable peers.
    final byAmount = [...peers]..sort((a, b) => b.amount.compareTo(a.amount));
    final refIds = <int>[];
    for (final p in byAmount) {
      if (!refIds.contains(p.entryId)) refIds.add(p.entryId);
      if (refIds.length == 3) break;
    }

    return AnomalyFlag(
      entryId: target.entryId,
      accountCode: code,
      currency: currency,
      side: side,
      amount: x,
      method: method,
      score: score,
      threshold: threshold,
      peerCount: peers.length,
      median: med,
      spread: spread,
      peerMin: vals.first,
      peerMax: vals.last,
      referenceEntryIds: List.unmodifiable(refIds),
      lookbackDays: cfg.lookbackDays,
    );
  }

  /// Linear-interpolated quantile of an ascending list.
  static double _quantile(List<double> sorted, double q) {
    if (sorted.isEmpty) return 0.0;
    if (sorted.length == 1) return sorted.first;
    final pos = (sorted.length - 1) * q;
    final lo = pos.floor();
    final hi = pos.ceil();
    if (lo == hi) return sorted[lo];
    return sorted[lo] + (sorted[hi] - sorted[lo]) * (pos - lo);
  }

  static DateTime? _parseDate(String iso) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(iso);
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
    return DateTime.utc(y, mo, d);
  }

  /// Exposed for tests: median absolute deviation of [values].
  static double mad(List<double> values) {
    final v = [...values]..sort();
    final med = _quantile(v, 0.5);
    final devs = v.map((x) => (x - med).abs()).toList()..sort();
    return _quantile(devs, 0.5);
  }

  /// Exposed for tests: the scale constant that makes MAD comparable to a
  /// standard deviation for normal data.
  static double get madScale => 0.6745;
}
