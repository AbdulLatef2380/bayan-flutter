import '../accounting_books.dart';
import '../smart_ai_text.dart';

/// Duplicate Detector v2 (spec §8.1) — pure Dart, no model, fully explainable.
///
/// The detector never deletes, blocks or rejects anything. It only reports
/// *probable* duplicates with the signals that matched, so a human decides.
///
/// How a pair becomes a match:
///  1. **Gate** — same currency and amounts equal within tolerance. Pairs that
///     fail the gate are never scored (a duplicate with a different amount is
///     a different kind of problem).
///  2. **Candidate** — the entries are within [DuplicateConfig.dateWindowDays]
///     days of each other, or carry the same reference number.
///  3. **Score** — weighted signals (reference, party, date, accounts,
///     description). Conflicting evidence (different reference or party)
///     subtracts from the score.
///  4. **Exclusions** — reversal entries, non-positive totals, and mirrored
///     pairs (one entry that simply undoes the other) are skipped.
class DuplicateConfig {
  /// Maximum distance in days for two entries to be compared by date.
  final int dateWindowDays;

  /// Absolute amount tolerance (base currency units).
  final double amountTolerance;

  /// Relative tolerance used for foreign-currency entries (FX rounding).
  final double foreignRelativeTolerance;

  /// Entries below this total are ignored (materiality).
  final double minAmount;

  /// Score at or above which a pair is reported as `probable`.
  final double probableScore;

  /// Score at or above which a pair is reported as `high`.
  final double highScore;

  /// Safety caps so a very large book cannot freeze the UI.
  final int maxEntries;
  final int maxBucketSize;

  const DuplicateConfig({
    this.dateWindowDays = 2,
    this.amountTolerance = 0.01,
    this.foreignRelativeTolerance = 0.001,
    this.minAmount = 0.0,
    this.probableScore = 0.60,
    this.highScore = 0.85,
    this.maxEntries = 20000,
    this.maxBucketSize = 100,
  });
}

/// One matched (or conflicting) piece of evidence, with a displayable reason.
class DuplicateSignal {
  /// `amount`, `reference`, `reference_conflict`, `party`, `party_conflict`,
  /// `date`, `accounts`, `description`.
  final String code;

  /// Contribution to the score (negative for conflicts).
  final double weight;
  final String detailAr;
  final String detailEn;

  const DuplicateSignal({
    required this.code,
    required this.weight,
    required this.detailAr,
    required this.detailEn,
  });

  bool get isConflict => weight < 0;
}

class DuplicateMatch {
  /// The earlier entry (by date, then id) and the later one.
  final int firstEntryId;
  final int secondEntryId;
  final double score;

  /// `probable` or `high`. Never "confirmed".
  final String level;
  final List<DuplicateSignal> signals;

  const DuplicateMatch({
    required this.firstEntryId,
    required this.secondEntryId,
    required this.score,
    required this.level,
    required this.signals,
  });

  /// Codes of the signals that supported the match.
  List<String> get matchedSignals =>
      signals.where((s) => !s.isConflict).map((s) => s.code).toList();

  String get pairKey => '$firstEntryId-$secondEntryId';

  String explainAr() =>
      'القيدان #$firstEntryId و#$secondEntryId محتملا التكرار: '
      '${signals.map((s) => s.detailAr).join('، ')}.';

  String explainEn() =>
      'Entries #$firstEntryId and #$secondEntryId look like possible '
      'duplicates: ${signals.map((s) => s.detailEn).join('; ')}.';
}

class DuplicateReport {
  final List<DuplicateMatch> matches;
  final int entriesConsidered;
  final int pairsScored;

  /// True when a safety cap truncated the analysis.
  final bool truncated;

  const DuplicateReport({
    required this.matches,
    required this.entriesConsidered,
    required this.pairsScored,
    this.truncated = false,
  });

  bool get isEmpty => matches.isEmpty;

  /// Entry ids grouped into clusters of mutually linked probable duplicates
  /// (three identical postings are one group, not three pairs).
  List<List<int>> get groups {
    final parent = <int, int>{};
    int find(int x) {
      var r = x;
      while (parent[r] != r) {
        r = parent[r]!;
      }
      parent[x] = r;
      return r;
    }

    for (final m in matches) {
      parent.putIfAbsent(m.firstEntryId, () => m.firstEntryId);
      parent.putIfAbsent(m.secondEntryId, () => m.secondEntryId);
      final a = find(m.firstEntryId);
      final b = find(m.secondEntryId);
      if (a != b) parent[b] = a;
    }
    final byRoot = <int, List<int>>{};
    for (final id in parent.keys) {
      (byRoot[find(id)] ??= []).add(id);
    }
    final out = byRoot.values.map((g) => (g..sort())).toList()
      ..sort((a, b) => a.first.compareTo(b.first));
    return out;
  }
}

class _Candidate {
  final JournalEntry entry;
  final double amount;
  final DateTime? date;
  final String? reference;
  final String? party;
  final Set<String> debitCodes;
  final Set<String> creditCodes;
  final Set<String> descTokens;
  final String descNorm;

  _Candidate({
    required this.entry,
    required this.amount,
    required this.date,
    required this.reference,
    required this.party,
    required this.debitCodes,
    required this.creditCodes,
    required this.descTokens,
    required this.descNorm,
  });
}

class DuplicateDetector {
  DuplicateDetector._();

  /// Analyses [entries]. [partyOf] optionally maps an entry id to a customer /
  /// supplier key; when absent the party signal is simply not used.
  static DuplicateReport detect(
    List<JournalEntry> entries, {
    DuplicateConfig config = const DuplicateConfig(),
    Map<int, String>? partyOf,
  }) {
    var truncated = false;
    var source = entries;
    if (source.length > config.maxEntries) {
      // Keep the most recent entries; older history is out of scope.
      source = [...source]..sort((a, b) => b.date.compareTo(a.date));
      source = source.take(config.maxEntries).toList();
      truncated = true;
    }

    final cands = <_Candidate>[];
    for (final e in source) {
      final c = _prepare(e, config, partyOf);
      if (c != null) cands.add(c);
    }

    // Blocking: same currency + integer part of the amount. Amounts that are
    // equal within tolerance can straddle one integer boundary, so each
    // bucket is also compared with the next one.
    final buckets = <String, List<_Candidate>>{};
    for (final c in cands) {
      final key = '${c.entry.currency}|${c.amount.floor()}';
      (buckets[key] ??= []).add(c);
    }

    final matches = <DuplicateMatch>[];
    final seen = <String>{};
    var pairs = 0;

    void compareLists(List<_Candidate> a, List<_Candidate>? b) {
      final left = a.length > config.maxBucketSize
          ? a.sublist(0, config.maxBucketSize)
          : a;
      if (a.length > config.maxBucketSize) truncated = true;
      if (b == null) {
        for (var i = 0; i < left.length; i++) {
          for (var j = i + 1; j < left.length; j++) {
            pairs += _tryPair(left[i], left[j], config, matches, seen);
          }
        }
      } else {
        final right = b.length > config.maxBucketSize
            ? b.sublist(0, config.maxBucketSize)
            : b;
        if (b.length > config.maxBucketSize) truncated = true;
        for (final x in left) {
          for (final y in right) {
            pairs += _tryPair(x, y, config, matches, seen);
          }
        }
      }
    }

    for (final key in buckets.keys) {
      final parts = key.split('|');
      final cur = parts[0];
      final n = int.parse(parts[1]);
      compareLists(buckets[key]!, null);
      final next = buckets['$cur|${n + 1}'];
      if (next != null) compareLists(buckets[key]!, next);
    }

    matches.sort((a, b) {
      final s = b.score.compareTo(a.score);
      return s != 0 ? s : a.pairKey.compareTo(b.pairKey);
    });

    return DuplicateReport(
      matches: List.unmodifiable(matches),
      entriesConsidered: cands.length,
      pairsScored: pairs,
      truncated: truncated,
    );
  }

  // -------------------------------------------------------------------------

  static _Candidate? _prepare(
    JournalEntry e,
    DuplicateConfig config,
    Map<int, String>? partyOf,
  ) {
    if (e.isReversal) return null;
    var total = 0.0;
    final debit = <String>{};
    final credit = <String>{};
    for (final l in e.lines) {
      final d = l.debit.toDouble();
      final c = l.credit.toDouble();
      total += d;
      if (d > 0) debit.add(l.code);
      if (c > 0) credit.add(l.code);
    }
    if (total <= 0 || total < config.minAmount) return null;

    final norm = SmartTextTools.normalize(e.desc);
    final tokens = SmartTextTools.tokenize(e.desc)
        .where((t) => !RegExp(r'^[0-9]+$').hasMatch(t))
        .toSet();
    final ref = SmartTextTools.extract(e.desc).reference;
    final party = partyOf?[e.id];

    return _Candidate(
      entry: e,
      amount: total,
      date: _parseDate(e.date),
      reference: _normRef(ref),
      party: (party == null || party.trim().isEmpty)
          ? null
          : SmartTextTools.normalize(party),
      debitCodes: debit,
      creditCodes: credit,
      descTokens: tokens,
      descNorm: norm,
    );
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

  static String? _normRef(String? r) {
    if (r == null) return null;
    final s = r.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return s.isEmpty ? null : s;
  }

  static bool _amountsMatch(_Candidate a, _Candidate b, DuplicateConfig c) {
    if (a.entry.currency != b.entry.currency) return false;
    final diff = (a.amount - b.amount).abs();
    if (diff <= c.amountTolerance) return true;
    if (a.entry.currency.isNotEmpty) {
      final big = a.amount > b.amount ? a.amount : b.amount;
      return diff <= big * c.foreignRelativeTolerance;
    }
    return false;
  }

  static bool _setEq(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  static double _jaccard(Set<String> a, Set<String> b) {
    if (a.isEmpty || b.isEmpty) return 0.0;
    final inter = a.intersection(b).length;
    final union = a.length + b.length - inter;
    return union == 0 ? 0.0 : inter / union;
  }

  /// Returns 1 when the pair was scored (for the pair counter).
  static int _tryPair(
    _Candidate x,
    _Candidate y,
    DuplicateConfig config,
    List<DuplicateMatch> out,
    Set<String> seen,
  ) {
    if (x.entry.id == y.entry.id) return 0;
    // Order: earlier date first, then lower id.
    var a = x;
    var b = y;
    final byDate = _cmpDate(a, b);
    if (byDate > 0 || (byDate == 0 && a.entry.id > b.entry.id)) {
      a = y;
      b = x;
    }
    final key = '${a.entry.id}-${b.entry.id}';
    if (seen.contains(key)) return 0;

    if (!_amountsMatch(a, b, config)) return 0;

    // Mirrored pair: one entry simply undoes the other.
    if (!_setEq(a.debitCodes, a.creditCodes) &&
        _setEq(a.debitCodes, b.creditCodes) &&
        _setEq(a.creditCodes, b.debitCodes)) {
      return 0;
    }

    final sameRef =
        a.reference != null && b.reference != null && a.reference == b.reference;
    final diffRef =
        a.reference != null && b.reference != null && a.reference != b.reference;

    int? dayGap;
    if (a.date != null && b.date != null) {
      dayGap = b.date!.difference(a.date!).inDays.abs();
    }
    final inWindow = dayGap != null && dayGap <= config.dateWindowDays;
    if (!inWindow && !sameRef) return 0;

    seen.add(key);

    final signals = <DuplicateSignal>[];
    var score = 0.0;

    // 1. amount (gate already passed)
    signals.add(const DuplicateSignal(
      code: 'amount',
      weight: 0.30,
      detailAr: 'نفس المبلغ والعملة',
      detailEn: 'same amount and currency',
    ));
    score += 0.30;

    // 2. reference
    if (sameRef) {
      signals.add(DuplicateSignal(
        code: 'reference',
        weight: 0.30,
        detailAr: 'نفس رقم المرجع/الفاتورة (${a.reference})',
        detailEn: 'same reference/invoice number (${a.reference})',
      ));
      score += 0.30;
    } else if (diffRef) {
      signals.add(const DuplicateSignal(
        code: 'reference_conflict',
        weight: -0.40,
        detailAr: 'أرقام المرجع مختلفة',
        detailEn: 'different reference numbers',
      ));
      score -= 0.40;
    }

    // 3. party (only when the caller supplies it)
    if (a.party != null && b.party != null) {
      if (a.party == b.party) {
        signals.add(const DuplicateSignal(
          code: 'party',
          weight: 0.20,
          detailAr: 'نفس الطرف (عميل/مورد)',
          detailEn: 'same customer/supplier',
        ));
        score += 0.20;
      } else {
        signals.add(const DuplicateSignal(
          code: 'party_conflict',
          weight: -0.25,
          detailAr: 'طرفان مختلفان',
          detailEn: 'different customer/supplier',
        ));
        score -= 0.25;
      }
    }

    // 4. date proximity
    if (dayGap != null && inWindow) {
      final w = 0.15 * (1.0 - dayGap / (config.dateWindowDays + 1));
      signals.add(DuplicateSignal(
        code: 'date',
        weight: double.parse(w.toStringAsFixed(4)),
        detailAr: dayGap == 0 ? 'نفس التاريخ' : 'تاريخان متقاربان ($dayGap يوم)',
        detailEn: dayGap == 0 ? 'same date' : 'dates $dayGap day(s) apart',
      ));
      score += w;
    }

    // 5. debit / credit accounts
    final dj = _jaccard(a.debitCodes, b.debitCodes);
    final cj = _jaccard(a.creditCodes, b.creditCodes);
    final accW = 0.15 * (dj + cj) / 2.0;
    if (accW > 0) {
      final full = dj == 1.0 && cj == 1.0;
      signals.add(DuplicateSignal(
        code: 'accounts',
        weight: double.parse(accW.toStringAsFixed(4)),
        detailAr: full ? 'نفس الحسابات المدينة والدائنة' : 'حسابات متشابهة جزئياً',
        detailEn: full ? 'same debit and credit accounts' : 'partly shared accounts',
      ));
      score += accW;
    }

    // 6. description similarity
    final double sim = (a.descNorm.isNotEmpty && a.descNorm == b.descNorm)
        ? 1.0
        : _jaccard(a.descTokens, b.descTokens);
    if (sim >= 0.5) {
      final w = 0.15 * sim;
      signals.add(DuplicateSignal(
        code: 'description',
        weight: double.parse(w.toStringAsFixed(4)),
        detailAr: sim == 1.0
            ? 'وصف متطابق'
            : 'وصف متشابه (${(sim * 100).round()}%)',
        detailEn: sim == 1.0
            ? 'identical description'
            : 'similar description (${(sim * 100).round()}%)',
      ));
      score += w;
    }

    if (score > 1.0) score = 1.0;
    score = double.parse(score.toStringAsFixed(4));
    if (score < config.probableScore) {
      seen.remove(key);
      return 1;
    }

    out.add(DuplicateMatch(
      firstEntryId: a.entry.id,
      secondEntryId: b.entry.id,
      score: score,
      level: score >= config.highScore ? 'high' : 'probable',
      signals: List.unmodifiable(signals),
    ));
    return 1;
  }

  static int _cmpDate(_Candidate a, _Candidate b) {
    final da = a.date;
    final db = b.date;
    if (da == null && db == null) return 0;
    if (da == null) return 1;
    if (db == null) return -1;
    return da.compareTo(db);
  }
}

/// Precision / recall of the detector against a human-reviewed pair list
/// (spec §11 phase 4 acceptance). Pairs are order-independent.
class DuplicateEvaluation {
  final int truePositives;
  final int falsePositives;
  final int falseNegatives;

  const DuplicateEvaluation({
    required this.truePositives,
    required this.falsePositives,
    required this.falseNegatives,
  });

  double get precision => (truePositives + falsePositives) == 0
      ? 1.0
      : truePositives / (truePositives + falsePositives);

  double get recall => (truePositives + falseNegatives) == 0
      ? 1.0
      : truePositives / (truePositives + falseNegatives);

  double get f1 {
    final p = precision;
    final r = recall;
    return (p + r) == 0 ? 0.0 : 2 * p * r / (p + r);
  }

  static String _key(int a, int b) => a < b ? '$a-$b' : '$b-$a';

  /// [labelledDuplicatePairs] are the pairs a reviewer marked as duplicates.
  static DuplicateEvaluation evaluate(
    DuplicateReport report,
    Iterable<(int, int)> labelledDuplicatePairs,
  ) {
    final truth = {for (final p in labelledDuplicatePairs) _key(p.$1, p.$2)};
    final predicted = {
      for (final m in report.matches) _key(m.firstEntryId, m.secondEntryId)
    };
    final tp = predicted.intersection(truth).length;
    return DuplicateEvaluation(
      truePositives: tp,
      falsePositives: predicted.length - tp,
      falseNegatives: truth.length - tp,
    );
  }
}
