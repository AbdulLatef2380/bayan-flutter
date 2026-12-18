import 'dart:typed_data';

import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';

// NOTE: this corpus is synthetic and only exercises the mechanics (training,
// gates, serialization). It says nothing about real-world accuracy (spec 12).
const _words = {
  '5100': ['rent', 'lease', 'landlord', 'office', 'premises', 'tenancy'],
  '5120': ['electricity', 'water', 'internet', 'utility', 'power', 'telecom'],
  '5200': ['salary', 'wages', 'payroll', 'staff', 'bonus', 'overtime'],
  '5300': ['fuel', 'diesel', 'petrol', 'transport', 'vehicle', 'fleet'],
};
const _noise = ['december', 'payment', 'monthly', 'invoice', 'paid', 'branch', 'note'];
const _task = 'expense_account';

AiTrainingExample _ex(String code, int i, {String? suggested, String kind = 'accepted'}) {
  final cw = _words[code]!;
  final text = '${cw[i % 6]} ${cw[(i ~/ 6) % 6]} ${_noise[i % 5]} ${_noise[(i ~/ 5) % 7]}';
  final v = AiFeatureVectorizer.vectorize(text, taskType: _task);
  return AiTrainingExample(
    counts: v.counts,
    fingerprint: v.fingerprint,
    kind: kind,
    target: code,
    suggested: suggested,
  );
}

List<AiTrainingExample> _corpus({int per = 50, bool perfectBaseline = false}) => [
      for (final code in _words.keys)
        for (var i = 0; i < per; i++) _ex(code, i, suggested: perfectBaseline ? code : null),
    ];

AiTrainingReport _train(List<AiTrainingExample> ex, {AiTrainingConfig? config}) => AccountClassifier.train(
      taskType: _task,
      featureSchemaVersion: AiFeatureVectorizer.schemaVersion,
      normalizerVersion: SmartTextTools.normalizationVersion,
      examples: ex,
      config: config ?? const AiTrainingConfig(),
    );

void main() {
  test('separable data trains an activatable model beating an empty baseline', () {
    final r = _train(_corpus());
    expect(r.reasons, isEmpty);
    expect(r.activatable, isTrue);
    expect(r.classes, ['5100', '5120', '5200', '5300']);
    expect(r.macroF1, greaterThanOrEqualTo(0.8));
    expect(r.macroF1, greaterThan(r.baselineMacroF1 + 0.03));
    expect(r.validationCount, greaterThanOrEqualTo(20));
    expect(r.modelBytes!.length, lessThanOrEqualTo(AiLinearModel.maxBytes));
  });

  test('insufficient data is refused', () {
    final r = _train(_corpus(per: 10));
    expect(r.activatable, isFalse);
    expect(r.reasons.single, startsWith('insufficient_data'));
    expect(r.model, isNull);
  });

  test('rejected and unlabelled examples are ignored; duplicates count once', () {
    final base = _corpus();
    final noisy = [
      ...base,
      ...base.take(30), // duplicate fingerprints
      for (var i = 0; i < 40; i++) _ex('5100', i, kind: 'rejected'),
    ];
    final r = _train(noisy);
    expect(r.labelledCount, base.length);
  });

  test('rare classes stay out of the model', () {
    final r = _train([..._corpus(), for (var i = 0; i < 5; i++) _ex('5300', i + 100).copyWithTarget('9999')]);
    expect(r.classes, isNot(contains('9999')));
  });

  test('a baseline that is already perfect blocks activation', () {
    final r = _train(_corpus(perfectBaseline: true));
    expect(r.activatable, isFalse);
    expect(r.reasons.any((x) => x.startsWith('no_improvement_over_baseline')), isTrue);
  });

  test('too small a validation set blocks activation', () {
    final ex = [
      for (final code in ['5100', '5120'])
        for (var i = 0; i < 10; i++) _ex(code, i),
    ];
    final r = _train(ex, config: const AiTrainingConfig(minTotal: 20));
    expect(r.activatable, isFalse);
    expect(r.reasons.any((x) => x.startsWith('validation_too_small')), isTrue);
  });

  test('training is deterministic', () {
    expect(_train(_corpus()).sha256Hex, _train(_corpus()).sha256Hex);
  });

  test('serialization round-trips and rejects damaged data', () {
    final r = _train(_corpus());
    final bytes = r.modelBytes!;
    final back = AiLinearModel.fromBytes(bytes)!;
    final probe = AiFeatureVectorizer.vectorize('office rent december', taskType: _task).counts;
    expect(back.predict(probe).first.code, r.model!.predict(probe).first.code);
    expect(back.classes, r.model!.classes);

    expect(AiLinearModel.fromBytes(Uint8List.sublistView(bytes, 0, bytes.length - 1)), isNull);
    expect(AiLinearModel.fromBytes(Uint8List.fromList([...bytes, 0])), isNull);
    final badMagic = Uint8List.fromList(bytes)..[0] ^= 0xFF;
    expect(AiLinearModel.fromBytes(badMagic), isNull);
    expect(AiLinearModel.fromBytes(Uint8List(4)), isNull);
  });

  test('classify ranks correctly and abstains without known features', () {
    final m = _train(_corpus()).model!;
    final rent = AiFeatureVectorizer.vectorize('lease office premises', taskType: _task).counts;
    expect(AccountClassifier.classify(m, rent).bestCode, '5100');
    final fuel = AiFeatureVectorizer.vectorize('diesel fleet', taskType: _task).counts;
    expect(AccountClassifier.classify(m, fuel).bestCode, '5300');

    final unknown = AiFeatureVectorizer.vectorize('zzzz qqqq', taskType: _task).counts;
    final c = AccountClassifier.classify(m, unknown);
    expect(c.abstained, isTrue);
    expect(c.bestCode, isNull);
  });

  test('model is unusable when schema differs or accounts changed', () {
    final m = _train(_corpus()).model!;
    final ok = [
      const Account(code: '5100', name: 'a', type: 'X'),
      const Account(code: '5120', name: 'b', type: 'X'),
      const Account(code: '5200', name: 'c', type: 'X'),
      const Account(code: '5300', name: 'd', type: 'X'),
    ];
    bool check(List<Account> a, {int? schema}) => m.compatibleWith(
          featureSchema: schema ?? AiFeatureVectorizer.schemaVersion,
          normalizer: SmartTextTools.normalizationVersion,
          accounts: a,
          accountType: 'X',
        );
    expect(check(ok), isTrue);
    expect(check(ok, schema: 99), isFalse);
    expect(check(ok.skip(1).toList()), isFalse);
    expect(check([ok[0], ok[1], ok[2], const Account(code: '5300', name: 'd', type: 'A')]), isFalse);
  });
}

extension on AiTrainingExample {
  AiTrainingExample copyWithTarget(String t) => AiTrainingExample(
        counts: counts,
        fingerprint: '${fingerprint}x',
        kind: kind,
        target: t,
        suggested: suggested,
      );
}
