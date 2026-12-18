import 'package:bayan_core/bayan_core.dart';
import 'package:bayan_pro/data/app_database.dart';
import 'package:bayan_pro/services/ai_repository.dart';
import 'package:bayan_pro/services/bayan_ai_service.dart';
import 'package:flutter_test/flutter_test.dart';

// Synthetic corpus: exercises the mechanics only, not real-world accuracy.
const _words = {
  '5100': ['rent', 'lease', 'landlord', 'office', 'premises', 'tenancy'],
  '5120': ['electricity', 'water', 'internet', 'utility', 'power', 'telecom'],
  '5200': ['salary', 'wages', 'payroll', 'staff', 'bonus', 'overtime'],
  '5300': ['fuel', 'diesel', 'petrol', 'transport', 'vehicle', 'fleet'],
};
const _noise = ['december', 'payment', 'monthly', 'invoice', 'paid', 'branch', 'note'];

List<Account> _chart() => [
      for (final c in _words.keys) Account(code: c, name: 'Expense $c', type: 'X'),
    ];

void main() {
  late AppDatabase db;
  late AiRepository repo;
  late List<String> audit;
  late List<Account> chart;
  var profile = const AiUserProfile(enabled: true, consentAccepted: true);
  var training = true;

  BayanAiService service() => BayanAiService(
        repository: repo,
        profile: () => profile,
        trainingEnabled: () => training,
        accounts: () => chart,
        audit: (a, d) async => audit.add('$a|$d'),
        trainRunner: (args) async => AccountClassifier.train(
          taskType: args.taskType,
          featureSchemaVersion: args.featureSchemaVersion,
          normalizerVersion: args.normalizerVersion,
          examples: args.examples,
        ),
      );

  Future<void> seed(BayanAiService s, {int per = 30, int offset = 0}) async {
    for (final e in _words.entries) {
      for (var i = offset; i < offset + per; i++) {
        final cw = e.value;
        await s.recordDecision(
          taskType: AiTaskType.expense,
          description: '${cw[i % 6]} ${cw[(i ~/ 6) % 6]} ${_noise[i % 5]} ${_noise[(i ~/ 5) % 7]}',
          feedbackKind: AiFeedbackKind.manual,
          targetAccountCode: e.key,
        );
      }
    }
  }

  setUp(() {
    db = AppDatabase.inMemory();
    repo = AiRepository(db);
    audit = [];
    chart = _chart();
    profile = const AiUserProfile(enabled: true, consentAccepted: true);
    training = true;
  });
  tearDown(() => db.close());

  test('not enough data: rejected, nothing activated, audited', () async {
    final s = service();
    await seed(s, per: 5);
    final r = await s.trainModel(AiTaskType.expense);
    expect(r!.activatable, isFalse);
    expect(await repo.loadActiveModel(AiTaskType.expense), isNull);
    expect(audit.last, contains('status=rejected'));
  });

  test('enough data: model is trained, activated and used for suggestions', () async {
    final s = service();
    await seed(s);
    final r = await s.trainModel(AiTaskType.expense);
    expect(r!.reasons, isEmpty);
    expect(r.activatable, isTrue);
    expect(audit.any((a) => a.startsWith('AI_MODEL_ACTIVATED')), isTrue);

    final sug = await s.suggest(AiTaskType.expense, 'lease office premises');
    expect(sug!.code, '5100');
    expect(await s.suggest(AiTaskType.expense, 'zzzz qqqq'), isNull);

    final info = await s.activeModelInfo(AiTaskType.expense);
    expect(info!['training_count'], greaterThan(0));
  });

  test('training requires learning consent', () async {
    final s = service();
    await seed(s);
    training = false;
    expect(await s.trainModel(AiTaskType.expense), isNull);
  });

  test('inference stops when AI is off or the chart no longer matches', () async {
    final s = service();
    await seed(s);
    await s.trainModel(AiTaskType.expense);
    expect(await s.suggest(AiTaskType.expense, 'diesel fleet'), isNotNull);

    chart = chart.where((a) => a.code != '5300').toList();
    expect(await s.suggest(AiTaskType.expense, 'diesel fleet'), isNull);
    chart = _chart();

    profile = const AiUserProfile(enabled: false, consentAccepted: true);
    expect(await s.suggest(AiTaskType.expense, 'diesel fleet'), isNull);
  });

  test('a damaged stored model is never used', () async {
    final s = service();
    await seed(s);
    await s.trainModel(AiTaskType.expense);
    await db.customUpdate("UPDATE ai_models SET sha256 = 'bad' WHERE status = 'active'");
    expect(await repo.loadActiveModel(AiTaskType.expense), isNull);
    expect(await service().suggest(AiTaskType.expense, 'diesel fleet'), isNull);
  });

  test('keeps one previous model and can roll back', () async {
    final s = service();
    expect(await s.rollbackModel(AiTaskType.expense), isFalse);
    await seed(s);
    await s.trainModel(AiTaskType.expense);
    final first = (await repo.loadActiveModel(AiTaskType.expense))!.id;

    await seed(s, per: 10, offset: 40); // more data, retrain
    await s.trainModel(AiTaskType.expense);
    final second = (await repo.loadActiveModel(AiTaskType.expense))!.id;
    expect(second, isNot(first));
    final archived = await db.customSelect("SELECT COUNT(*) AS c FROM ai_models WHERE status = 'archived'").getSingle();
    expect(archived.read<int>('c'), 1);

    expect(await s.rollbackModel(AiTaskType.expense), isTrue);
    expect((await repo.loadActiveModel(AiTaskType.expense))!.id, first);
    expect(audit.any((a) => a.startsWith('AI_MODEL_ROLLED_BACK')), isTrue);
  });

  test('deleting learning data removes the model too', () async {
    final s = service();
    await seed(s);
    await s.trainModel(AiTaskType.expense);
    await s.clearLearningData();
    expect(await s.suggest(AiTaskType.expense, 'lease office premises'), isNull);
    expect(await repo.loadActiveModel(AiTaskType.expense), isNull);
  });
}
