import 'package:bayan_core/bayan_core.dart';
import 'package:bayan_pro/data/app_database.dart';
import 'package:bayan_pro/services/ai_repository.dart';
import 'package:bayan_pro/services/bayan_ai_service.dart';
import 'package:flutter_test/flutter_test.dart';

const _accounts = [
  Account(code: '5100', name: 'Rent expense', type: 'X'),
  Account(code: '5120', name: 'Utilities expense', type: 'X'),
  Account(code: '1010', name: 'Cash', type: 'A'),
  Account(code: '4100', name: 'Sales', type: 'R'),
];

void main() {
  late AppDatabase db;
  late AiRepository repo;
  late List<String> audit;
  var training = true;
  var profile = const AiUserProfile(enabled: true, consentAccepted: true);

  BayanAiService service() => BayanAiService(
        repository: repo,
        profile: () => profile,
        trainingEnabled: () => training,
        accounts: () => _accounts,
        audit: (action, details) async => audit.add('$action|$details'),
      );

  setUp(() {
    db = AppDatabase.inMemory();
    repo = AiRepository(db);
    audit = [];
    training = true;
    profile = const AiUserProfile(enabled: true, consentAccepted: true);
  });
  tearDown(() => db.close());

  test('accepted decision is stored without raw text and audited with ids only', () async {
    final res = await service().recordDecision(
      taskType: AiTaskType.expense,
      description: 'دفع فاتورة الكهرباء لشهر ديسمبر',
      feedbackKind: AiFeedbackKind.accepted,
      suggestedAccountCode: '5120',
      targetAccountCode: '5120',
    );
    expect(res, AiDecisionResult.recorded);
    expect((await repo.stats()).accepted, 1);

    final rows = await db.customSelect('SELECT * FROM ai_feedback_examples').get();
    expect(rows.single.data.values.whereType<String>().any((v) => v.contains('الكهرباء')), isFalse);

    expect(audit.single, startsWith('AI_SUGGESTION_ACCEPTED|'));
    expect(audit.single.contains('الكهرباء'), isFalse);
  });

  test('training disabled: nothing is stored', () async {
    training = false;
    final res = await service().recordDecision(
      taskType: AiTaskType.expense,
      description: 'office rent',
      feedbackKind: AiFeedbackKind.accepted,
      suggestedAccountCode: '5100',
      targetAccountCode: '5100',
    );
    expect(res, AiDecisionResult.trainingOff);
    expect((await repo.stats()).total, 0);
    expect(audit, isEmpty);
  });

  test('AI off or consent withdrawn: no recording', () async {
    profile = const AiUserProfile(enabled: true, consentAccepted: false);
    expect(
      await service().recordDecision(
        taskType: AiTaskType.expense,
        description: 'office rent',
        feedbackKind: AiFeedbackKind.accepted,
        targetAccountCode: '5100',
      ),
      AiDecisionResult.disabled,
    );
    profile = const AiUserProfile(enabled: false, consentAccepted: true);
    expect(
      await service().recordDecision(
        taskType: AiTaskType.expense,
        description: 'office rent',
        feedbackKind: AiFeedbackKind.accepted,
        targetAccountCode: '5100',
      ),
      AiDecisionResult.disabled,
    );
    expect((await repo.stats()).total, 0);
  });

  test('wrong-type or unknown target accounts are rejected', () async {
    final s = service();
    for (final code in ['1010', '9999', null]) {
      expect(
        await s.recordDecision(
          taskType: AiTaskType.expense,
          description: 'office rent',
          feedbackKind: AiFeedbackKind.corrected,
          suggestedAccountCode: '5100',
          targetAccountCode: code,
        ),
        AiDecisionResult.invalidAccount,
      );
    }
    expect((await repo.stats()).total, 0);
  });

  test('corrected, rejected and repeated input', () async {
    final s = service();
    await s.recordDecision(
      taskType: AiTaskType.expense,
      description: 'office rent december',
      feedbackKind: AiFeedbackKind.accepted,
      suggestedAccountCode: '5100',
      targetAccountCode: '5100',
    );
    // Same text again, now corrected: replaces the decision, no duplicate row.
    await s.recordDecision(
      taskType: AiTaskType.expense,
      description: 'Office  Rent December',
      feedbackKind: AiFeedbackKind.corrected,
      suggestedAccountCode: '5100',
      targetAccountCode: '5120',
    );
    var st = await repo.stats();
    expect(st.total, 1);
    expect(st.corrected, 1);

    await s.recordDecision(
      taskType: AiTaskType.expense,
      description: 'internet subscription',
      feedbackKind: AiFeedbackKind.rejected,
      suggestedAccountCode: '5100',
    );
    st = await repo.stats();
    expect(st.rejected, 1);
    expect(st.labelled, 1);
    final rej = await db
        .customSelect("SELECT target_account_code AS t FROM ai_feedback_examples WHERE feedback_kind = 'rejected'")
        .getSingle();
    expect(rej.readNullable<String>('t'), isNull);
  });

  test('numbers-only input is refused', () async {
    expect(
      await service().recordDecision(
        taskType: AiTaskType.expense,
        description: '2026-12-18 1042',
        feedbackKind: AiFeedbackKind.accepted,
        targetAccountCode: '5100',
      ),
      AiDecisionResult.emptyInput,
    );
  });

  test('clearLearningData removes examples and models and is audited', () async {
    final s = service();
    await s.recordDecision(
      taskType: AiTaskType.expense,
      description: 'office rent',
      feedbackKind: AiFeedbackKind.accepted,
      suggestedAccountCode: '5100',
      targetAccountCode: '5100',
    );
    await db.customInsert(
      "INSERT INTO ai_models (task_type, model_version, feature_schema_version, artifact_blob, sha256, "
      "training_count, validation_count, macro_f1, baseline_macro_f1, status, created_at) "
      "VALUES ('expense_account', 't', 1, x'00', 'x', 1, 1, 0.5, 0.4, 'candidate', 'now')",
    );
    expect(await s.clearLearningData(), 1);
    expect((await repo.stats()).total, 0);
    final m = await db.customSelect('SELECT COUNT(*) AS c FROM ai_models').getSingle();
    expect(m.read<int>('c'), 0);
    expect(audit.last, startsWith('AI_TRAINING_DATA_CLEARED|'));
  });

  group('task types match the real chart of accounts', () {
    test('every task maps to a type that exists in accountTypes', () {
      for (final e in AiTaskType.accountTypeFor.entries) {
        expect(accountTypes.containsKey(e.value), isTrue, reason: e.key);
      }
      expect(accountTypes[AiTaskType.accountTypeFor[AiTaskType.expense]], 'Expense');
      expect(accountTypes[AiTaskType.accountTypeFor[AiTaskType.revenue]], 'Revenue');
    });

    test('feedback on every default-chart expense account is accepted; equity is rejected', () async {
      final chart = [for (final r in defaultChart) Account(code: r[0], name: r[1], type: r[2])];
      final s = BayanAiService(
        repository: repo,
        profile: () => profile,
        trainingEnabled: () => training,
        accounts: () => chart,
        audit: (a, d) async {},
      );
      final expenses = chart.where((a) => a.type == 'X').toList();
      expect(expenses, isNotEmpty);
      var i = 0;
      for (final a in expenses) {
        expect(
          await s.recordDecision(
            taskType: AiTaskType.expense,
            description: 'payment number ${i++} to vendor ${a.name}',
            feedbackKind: AiFeedbackKind.manual,
            targetAccountCode: a.code,
          ),
          AiDecisionResult.recorded,
          reason: '${a.code} ${a.name}',
        );
      }
      final equity = chart.firstWhere((a) => a.type == 'E');
      expect(
        await s.recordDecision(
          taskType: AiTaskType.expense,
          description: 'owner capital injection',
          feedbackKind: AiFeedbackKind.manual,
          targetAccountCode: equity.code,
        ),
        AiDecisionResult.invalidAccount,
      );
    });
  });
}
