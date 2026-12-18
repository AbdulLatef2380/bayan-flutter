/// Trains, evaluates and runs the local account classifier (spec section 6).
/// Pure Dart. Training is CPU-bound: the app runs it in an isolate.
import 'dart:math' as math;
import 'dart:typed_data';

import '../backup_crypto.dart';
import 'linear_model.dart';

/// One stored feedback example (features only; no description text).
class AiTrainingExample {
  final Map<int, int> counts;
  final String fingerprint;
  final String? target;

  /// What the previous engine suggested at decision time (baseline output).
  final String? suggested;

  /// accepted | corrected | manual | rejected
  final String kind;

  const AiTrainingExample({
    required this.counts,
    required this.fingerprint,
    required this.kind,
    this.target,
    this.suggested,
  });
}

/// Initial acceptance thresholds (spec 6.4). Adjust only from documented
/// real-data evaluation, not to make a model pass.
class AiTrainingConfig {
  final int minTotal;
  final int minPerClass;
  final int minValidation;
  final double minMacroF1;
  final double minImprovement;
  final int maxClasses;
  final int epochs;
  final double learningRate;
  final double l2;
  final double validationFraction;

  const AiTrainingConfig({
    this.minTotal = 100,
    this.minPerClass = 10,
    this.minValidation = 20,
    this.minMacroF1 = 0.80,
    this.minImprovement = 0.03,
    this.maxClasses = AiLinearModel.maxClasses,
    this.epochs = 30,
    this.learningRate = 0.8,
    this.l2 = 1e-4,
    this.validationFraction = 0.2,
  });
}

class AiTrainingReport {
  /// True only when every gate passed; only then may the model be activated.
  final bool activatable;

  /// Why activation was refused (empty when [activatable]).
  final List<String> reasons;

  /// Non-blocking observations (e.g. classes with low precision).
  final List<String> warnings;

  final int labelledCount;
  final int trainCount;
  final int validationCount;
  final double macroF1;
  final double baselineMacroF1;
  final double top3Accuracy;
  final Map<String, double> precisionByClass;
  final List<String> classes;
  final AiLinearModel? model;
  final Uint8List? modelBytes;
  final String? sha256Hex;

  const AiTrainingReport({
    required this.activatable,
    required this.reasons,
    this.warnings = const [],
    this.labelledCount = 0,
    this.trainCount = 0,
    this.validationCount = 0,
    this.macroF1 = 0,
    this.baselineMacroF1 = 0,
    this.top3Accuracy = 0,
    this.precisionByClass = const {},
    this.classes = const [],
    this.model,
    this.modelBytes,
    this.sha256Hex,
  });
}

class AiClassification {
  final List<AiClassScore> top;
  final String? abstainReason;
  const AiClassification(this.top, this.abstainReason);

  bool get abstained => abstainReason != null;
  String? get bestCode => abstained || top.isEmpty ? null : top.first.code;
}

class AccountClassifier {
  AccountClassifier._();

  static const String modelVersion = 'tfidf-softmax-1';

  // ---- inference ----------------------------------------------------------

  /// Abstains (returns no code) when no known feature is present, when the
  /// leader is weak, or when the top two candidates are nearly tied.
  static AiClassification classify(
    AiLinearModel model,
    Map<int, int> counts, {
    double minTopScore = 0.5,
    double minMargin = 0.15,
  }) {
    final ranked = model.predict(counts);
    if (ranked.isEmpty) return const AiClassification([], 'no_known_features');
    final top = ranked.take(3).toList();
    if (top.first.score < minTopScore) return AiClassification(top, 'low_score');
    if (top.length > 1 && top.first.score - top[1].score < minMargin) {
      return AiClassification(top, 'tie');
    }
    return AiClassification(top, null);
  }

  // ---- training -----------------------------------------------------------

  static AiTrainingReport train({
    required String taskType,
    required int featureSchemaVersion,
    required int normalizerVersion,
    required List<AiTrainingExample> examples,
    AiTrainingConfig config = const AiTrainingConfig(),
  }) {
    final seen = <String>{};
    final labelled = <AiTrainingExample>[];
    for (final e in examples) {
      if (e.kind == 'rejected' || e.target == null || e.counts.isEmpty) continue;
      if (!seen.add(e.fingerprint)) continue;
      labelled.add(e);
    }
    if (labelled.length < config.minTotal) {
      return AiTrainingReport(
        activatable: false,
        reasons: ['insufficient_data: ${labelled.length} < ${config.minTotal}'],
        labelledCount: labelled.length,
      );
    }

    final byClass = <String, List<AiTrainingExample>>{};
    for (final e in labelled) {
      byClass.putIfAbsent(e.target!, () => []).add(e);
    }
    final eligible = byClass.entries.where((e) => e.value.length >= config.minPerClass).toList()
      ..sort((a, b) {
        final d = b.value.length.compareTo(a.value.length);
        return d != 0 ? d : a.key.compareTo(b.key);
      });
    final chosen = eligible.take(config.maxClasses).toList();
    if (chosen.length < 2) {
      return AiTrainingReport(
        activatable: false,
        reasons: ['fewer_than_two_classes_with_${config.minPerClass}_examples'],
        labelledCount: labelled.length,
      );
    }
    final classes = [for (final e in chosen) e.key]..sort();
    final classIdx = {for (var i = 0; i < classes.length; i++) classes[i]: i};

    // Stratified, deterministic split. Fingerprints are unique, so the same
    // normalised description can never sit on both sides.
    final train = <AiTrainingExample>[];
    final val = <AiTrainingExample>[];
    for (final c in classes) {
      final list = [...byClass[c]!]..sort((a, b) {
          final d = _h(a.fingerprint).compareTo(_h(b.fingerprint));
          return d != 0 ? d : a.fingerprint.compareTo(b.fingerprint);
        });
      final k = math.max(1, (list.length * config.validationFraction).round());
      val.addAll(list.take(k));
      train.addAll(list.skip(k));
    }

    final reasons = <String>[];
    final warnings = <String>[];
    if (val.length < config.minValidation) {
      reasons.add('validation_too_small: ${val.length} < ${config.minValidation}');
    }

    // ---- features, idf, size cap
    final df = <int, int>{};
    for (final e in train) {
      for (final h in e.counts.keys) {
        df[h] = (df[h] ?? 0) + 1;
      }
    }
    var feats = df.keys.toList()..sort();
    final fixed = AiLinearModel.sizeFor(taskType, classes, 0);
    final cap = (AiLinearModel.maxBytes - fixed) ~/ (8 + 4 * classes.length);
    if (feats.length > cap) {
      feats.sort((a, b) {
        final d = df[b]!.compareTo(df[a]!);
        return d != 0 ? d : a.compareTo(b);
      });
      feats = feats.take(cap).toList()..sort();
      warnings.add('features_pruned_to_$cap');
    }
    final n = feats.length;
    final pos = {for (var i = 0; i < n; i++) feats[i]: i};
    final nTrain = train.length;
    final idf = [for (final h in feats) math.log((nTrain + 1) / (df[h]! + 1)) + 1];

    final xs = <AiSparseVec>[];
    final ys = <int>[];
    for (final e in train) {
      final v = AiLinearModel.vectorize(e.counts, pos, idf);
      if (v == null) continue;
      xs.add(v);
      ys.add(classIdx[e.target]!);
    }

    // ---- softmax regression, class-balanced SGD, deterministic
    final cCount = classes.length;
    final perClass = List<int>.filled(cCount, 0);
    for (final y in ys) {
      perClass[y]++;
    }
    final cw = [
      for (var c = 0; c < cCount; c++) perClass[c] == 0 ? 0.0 : xs.length / (cCount * perClass[c]),
    ];
    final w = Float64List(cCount * n);
    final b = Float64List(cCount);
    final order = List<int>.generate(xs.length, (i) => i);
    var seed = 0x2545F491;
    int nextInt(int bound) {
      seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
      return seed % bound;
    }

    final logits = List<double>.filled(cCount, 0);
    for (var epoch = 0; epoch < config.epochs; epoch++) {
      for (var i = order.length - 1; i > 0; i--) {
        final j = nextInt(i + 1);
        final t = order[i];
        order[i] = order[j];
        order[j] = t;
      }
      final lr = config.learningRate / (1 + 0.05 * epoch);
      for (final s in order) {
        final x = xs[s];
        final y = ys[s];
        var maxL = double.negativeInfinity;
        for (var c = 0; c < cCount; c++) {
          var z = b[c];
          final base = c * n;
          for (var k = 0; k < x.idx.length; k++) {
            z += w[base + x.idx[k]] * x.val[k];
          }
          logits[c] = z;
          if (z > maxL) maxL = z;
        }
        var sum = 0.0;
        for (var c = 0; c < cCount; c++) {
          logits[c] = math.exp(logits[c] - maxL);
          sum += logits[c];
        }
        for (var c = 0; c < cCount; c++) {
          final g = (logits[c] / sum - (c == y ? 1.0 : 0.0)) * cw[y];
          final base = c * n;
          for (var k = 0; k < x.idx.length; k++) {
            final wi = base + x.idx[k];
            w[wi] -= lr * (g * x.val[k] + config.l2 * w[wi]);
          }
          b[c] -= lr * g;
        }
      }
    }

    final model = AiLinearModel(
      taskType: taskType,
      featureSchemaVersion: featureSchemaVersion,
      normalizerVersion: normalizerVersion,
      classes: classes,
      featureIndex: Uint32List.fromList(feats),
      idf: Float32List.fromList(idf),
      bias: Float32List.fromList(b),
      weights: Float32List.fromList(w),
    );

    // ---- evaluation on the held-out set, model vs previous engine
    final actual = <String>[];
    final predModel = <String?>[];
    final predBase = <String?>[];
    var top3Hits = 0;
    for (final e in val) {
      actual.add(e.target!);
      final ranked = model.predict(e.counts);
      predModel.add(ranked.isEmpty ? null : ranked.first.code);
      if (ranked.take(3).any((r) => r.code == e.target)) top3Hits++;
      predBase.add(e.suggested != null && classIdx.containsKey(e.suggested) ? e.suggested : null);
    }
    final mm = _metrics(actual, predModel, classes);
    final bm = _metrics(actual, predBase, classes);
    final top3 = val.isEmpty ? 0.0 : top3Hits / val.length;

    if (mm.macroF1 < config.minMacroF1) {
      reasons.add('macro_f1_below_threshold: ${mm.macroF1.toStringAsFixed(3)} < ${config.minMacroF1}');
    }
    if (mm.macroF1 - bm.macroF1 < config.minImprovement) {
      reasons.add(
          'no_improvement_over_baseline: ${mm.macroF1.toStringAsFixed(3)} vs ${bm.macroF1.toStringAsFixed(3)}');
    }
    mm.precision.forEach((c, p) {
      if (p < 0.5) warnings.add('low_precision_$c: ${p.toStringAsFixed(2)}');
    });

    final bytes = model.toBytes();
    if (bytes.length > AiLinearModel.maxBytes) reasons.add('model_too_large: ${bytes.length}');

    return AiTrainingReport(
      activatable: reasons.isEmpty,
      reasons: reasons,
      warnings: warnings,
      labelledCount: labelled.length,
      trainCount: xs.length,
      validationCount: val.length,
      macroF1: mm.macroF1,
      baselineMacroF1: bm.macroF1,
      top3Accuracy: top3,
      precisionByClass: mm.precision,
      classes: classes,
      model: model,
      modelBytes: bytes,
      sha256Hex: hex(bytes),
    );
  }

  /// Lower-case hex SHA-256, used to detect a damaged stored model.
  static String hex(List<int> data) =>
      BackupCrypto.sha256(data).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static int _h(String s) {
    var h = 0x811C9DC5;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h;
  }

  static ({double macroF1, Map<String, double> precision}) _metrics(
    List<String> actual,
    List<String?> pred,
    List<String> classes,
  ) {
    var f1Sum = 0.0;
    final precision = <String, double>{};
    for (final c in classes) {
      var tp = 0, fp = 0, fn = 0;
      for (var i = 0; i < actual.length; i++) {
        final a = actual[i] == c;
        final p = pred[i] == c;
        if (a && p) tp++;
        if (!a && p) fp++;
        if (a && !p) fn++;
      }
      final d = 2 * tp + fp + fn;
      f1Sum += d == 0 ? 0 : 2 * tp / d;
      precision[c] = tp + fp == 0 ? 0 : tp / (tp + fp);
    }
    return (macroF1: f1Sum / classes.length, precision: precision);
  }
}
