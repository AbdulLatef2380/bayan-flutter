import 'dart:isolate';

import 'package:bayan_core/bayan_core.dart';

import 'ai_repository.dart';

/// Account classification contexts (spec section 6.2) and the account type
/// each one may target.
class AiTaskType {
  AiTaskType._();
  static const expense = 'expense_account';
  static const revenue = 'revenue_account';
  static const asset = 'asset_account';
  static const liability = 'liability_account';

  static const Map<String, String> accountTypeFor = {
    expense: 'X',
    revenue: 'R',
    asset: 'A',
    liability: 'L',
  };
}

enum AiDecisionResult {
  recorded,
  disabled, // AI off, or consent not given
  trainingOff, // learning not separately approved
  invalidAccount, // account missing or wrong type for the task
  emptyInput, // nothing usable after normalization
}

typedef AiAuditSink = Future<void> Function(String action, String details);

/// Everything a training job needs; plain data so it can cross an isolate.
class AiTrainArgs {
  final String taskType;
  final int featureSchemaVersion;
  final int normalizerVersion;
  final List<AiTrainingExample> examples;
  const AiTrainArgs(this.taskType, this.featureSchemaVersion, this.normalizerVersion, this.examples);
}

AiTrainingReport _runTraining(AiTrainArgs a) => AccountClassifier.train(
      taskType: a.taskType,
      featureSchemaVersion: a.featureSchemaVersion,
      normalizerVersion: a.normalizerVersion,
      examples: a.examples,
    );

/// Default runner: trains off the UI isolate so the interface never freezes.
Future<AiTrainingReport> runTrainingInIsolate(AiTrainArgs args) => Isolate.run(() => _runTraining(args));

/// A suggestion produced by the active local model.
class AiModelSuggestion {
  final String code;
  final String name;

  /// high | medium | low — uncalibrated, see spec 6.5.
  final String confidenceLabel;
  const AiModelSuggestion(this.code, this.name, this.confidenceLabel);
}

/// Coordinates suggestion decisions with the stored training data.
///
/// Recording a decision never touches the journal: posting still goes only
/// through `BooksNotifier.postEntry`.
class BayanAiService {
  final AiRepository _repo;
  final AiUserProfile Function() _profile;
  final bool Function() _trainingEnabled;
  final List<Account> Function() _accounts;
  final AiAuditSink _audit;
  final Future<AiTrainingReport> Function(AiTrainArgs) _trainRunner;
  ({int id, AiLinearModel model})? _cached;

  BayanAiService({
    required AiRepository repository,
    required AiUserProfile Function() profile,
    required bool Function() trainingEnabled,
    required List<Account> Function() accounts,
    required AiAuditSink audit,
    Future<AiTrainingReport> Function(AiTrainArgs)? trainRunner,
  })  : _trainRunner = trainRunner ?? runTrainingInIsolate,
        _repo = repository,
        _profile = profile,
        _trainingEnabled = trainingEnabled,
        _accounts = accounts,
        _audit = audit;

  bool get canLearn {
    final p = _profile();
    return p.enabled && p.consentAccepted && _trainingEnabled();
  }

  Future<AiDecisionResult> recordDecision({
    required String taskType,
    required String description,
    required String feedbackKind,
    String? suggestedAccountCode,
    String? targetAccountCode,
    int? sourceEntryId,
  }) async {
    final p = _profile();
    if (!p.enabled || !p.consentAccepted) return AiDecisionResult.disabled;
    if (!_trainingEnabled()) return AiDecisionResult.trainingOff;

    final wantedType = AiTaskType.accountTypeFor[taskType];
    if (wantedType == null) return AiDecisionResult.invalidAccount;
    final accounts = _accounts();
    bool valid(String? code) =>
        code != null && accounts.any((a) => a.code == code && a.type == wantedType);

    if (feedbackKind != AiFeedbackKind.rejected && !valid(targetAccountCode)) {
      return AiDecisionResult.invalidAccount;
    }
    // A suggestion that no longer exists in the chart is dropped, not stored.
    final safeSuggested = valid(suggestedAccountCode) ? suggestedAccountCode : null;

    final vec = AiFeatureVectorizer.vectorize(description, taskType: taskType);
    if (vec.isEmpty) return AiDecisionResult.emptyInput;

    final id = await _repo.upsertFeedback(
      taskType: taskType,
      featureSchemaVersion: vec.schemaVersion,
      normalizerVersion: vec.normalizerVersion,
      featuresBlob: vec.toBytes(),
      fingerprint: vec.fingerprint,
      feedbackKind: feedbackKind,
      suggestedAccountCode: safeSuggested,
      targetAccountCode: feedbackKind == AiFeedbackKind.rejected ? null : targetAccountCode,
      sourceEntryId: sourceEntryId,
    );

    final action = switch (feedbackKind) {
      AiFeedbackKind.accepted => 'AI_SUGGESTION_ACCEPTED',
      AiFeedbackKind.corrected => 'AI_SUGGESTION_CORRECTED',
      AiFeedbackKind.rejected => 'AI_SUGGESTION_REJECTED',
      _ => 'AI_SUGGESTION_CORRECTED',
    };
    // Ids and codes only: never the description text (spec section 9).
    await _audit(
      action,
      'example=$id task=$taskType suggested=${safeSuggested ?? '-'} target=${targetAccountCode ?? '-'}',
    );
    return AiDecisionResult.recorded;
  }

  // ---- phase 3: local model ----------------------------------------------

  /// Trains a candidate from this company's stored feedback and activates it
  /// only when every gate passes (spec 6.4). Needs learning consent.
  Future<AiTrainingReport?> trainModel(String taskType) async {
    if (!canLearn) return null;
    final wantedType = AiTaskType.accountTypeFor[taskType];
    if (wantedType == null) return null;
    final accounts = _accounts();

    final stored = await _repo.loadTrainingExamples(
      taskType,
      featureSchemaVersion: AiFeatureVectorizer.schemaVersion,
      normalizerVersion: SmartTextTools.normalizationVersion,
    );
    // Only learn labels that still exist in the live chart with the right type.
    final valid = stored
        .where((e) => accounts.any((a) => a.code == e.target && a.type == wantedType))
        .toList();

    final report = await _trainRunner(AiTrainArgs(
      taskType,
      AiFeatureVectorizer.schemaVersion,
      SmartTextTools.normalizationVersion,
      valid,
    ));

    final metrics = 'train=${report.trainCount} val=${report.validationCount} '
        'f1=${report.macroF1.toStringAsFixed(3)} base=${report.baselineMacroF1.toStringAsFixed(3)}';
    if (report.activatable) {
      final id = await _repo.saveAndActivate(taskType: taskType, report: report);
      _cached = null;
      await _audit('AI_MODEL_TRAINED', 'model=$id task=$taskType status=active $metrics');
      await _audit('AI_MODEL_ACTIVATED', 'model=$id task=$taskType');
    } else {
      await _audit('AI_MODEL_TRAINED',
          'task=$taskType status=rejected $metrics reasons=${report.reasons.join(';')}');
    }
    return report;
  }

  Future<bool> rollbackModel(String taskType) async {
    final ok = await _repo.rollback(taskType);
    if (ok) {
      _cached = null;
      await _audit('AI_MODEL_ROLLED_BACK', 'task=$taskType');
    }
    return ok;
  }

  /// Model suggestion for a description, or null when AI is off, there is no
  /// usable model, the model is incompatible with the current chart, or it
  /// abstains. Inference only needs AI enabled + consent (not training).
  Future<AiModelSuggestion?> suggest(String taskType, String description) async {
    final p = _profile();
    if (!p.enabled || !p.consentAccepted) return null;
    final wantedType = AiTaskType.accountTypeFor[taskType];
    if (wantedType == null) return null;

    var entry = _cached;
    if (entry == null) {
      entry = await _repo.loadActiveModel(taskType);
      _cached = entry;
    }
    if (entry == null) return null;
    final accounts = _accounts();
    if (!entry.model.compatibleWith(
      featureSchema: AiFeatureVectorizer.schemaVersion,
      normalizer: SmartTextTools.normalizationVersion,
      accounts: accounts,
      accountType: wantedType,
    )) {
      return null;
    }
    final vec = AiFeatureVectorizer.vectorize(description, taskType: taskType);
    if (vec.isEmpty) return null;
    final c = AccountClassifier.classify(entry.model, vec.counts);
    final code = c.bestCode;
    if (code == null) return null;
    final acc = accounts.firstWhere((a) => a.code == code);
    return AiModelSuggestion(code, acc.name, smartConfidenceLabel(c.top.first.score));
  }

  Future<Map<String, Object?>?> activeModelInfo(String taskType) => _repo.activeModelInfo(taskType);

  Future<AiTrainingStats> stats() => _repo.stats();

  /// "Delete learning data and model" button.
  Future<int> clearLearningData() async {
    final n = await _repo.clearAll();
    _cached = null;
    await _audit('AI_TRAINING_DATA_CLEARED', 'examples=$n');
    return n;
  }
}
