import 'dart:typed_data';

import 'package:bayan_core/bayan_core.dart';
import 'package:drift/drift.dart';

import '../data/app_database.dart';

/// Allowed values for `ai_feedback_examples.feedback_kind`.
class AiFeedbackKind {
  AiFeedbackKind._();
  static const accepted = 'accepted';
  static const corrected = 'corrected';
  static const manual = 'manual';
  static const rejected = 'rejected';
  static const all = {accepted, corrected, manual, rejected};
}

/// Summary of the stored training data for one company database.
class AiTrainingStats {
  final int total;
  final int accepted;
  final int corrected;
  final int manual;
  final int rejected;
  const AiTrainingStats({
    required this.total,
    required this.accepted,
    required this.corrected,
    required this.manual,
    required this.rejected,
  });

  /// Examples usable as positive labels (rejections are not).
  int get labelled => accepted + corrected + manual;
}

/// Reads and writes AI feedback examples and model metadata.
///
/// Bound to one [AppDatabase] (= one company), so examples and models can
/// never be shared between companies. Never stores raw description text.
class AiRepository {
  final AppDatabase _db;
  AiRepository(this._db);

  /// Inserts a feedback example, or replaces the decision when the same
  /// fingerprint was already recorded. Returns the row id.
  Future<int> upsertFeedback({
    required String taskType,
    required int featureSchemaVersion,
    required int normalizerVersion,
    required Uint8List featuresBlob,
    required String fingerprint,
    required String feedbackKind,
    String? suggestedAccountCode,
    String? targetAccountCode,
    int? sourceEntryId,
  }) async {
    if (!AiFeedbackKind.all.contains(feedbackKind)) {
      throw ArgumentError.value(feedbackKind, 'feedbackKind');
    }
    final needsTarget = feedbackKind != AiFeedbackKind.rejected;
    if (needsTarget && (targetAccountCode == null || targetAccountCode.isEmpty)) {
      throw ArgumentError('targetAccountCode is required for $feedbackKind');
    }
    if (!needsTarget && targetAccountCode != null) {
      throw ArgumentError('targetAccountCode must be null for rejected');
    }
    final now = DateTime.now().toIso8601String();
    await _db.customInsert(
      'INSERT INTO ai_feedback_examples (task_type, feature_schema_version, '
      'normalizer_version, features_blob, input_fingerprint, '
      'suggested_account_code, target_account_code, feedback_kind, '
      'source_entry_id, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?) '
      'ON CONFLICT(task_type, feature_schema_version, input_fingerprint) '
      'DO UPDATE SET suggested_account_code = excluded.suggested_account_code, '
      'target_account_code = excluded.target_account_code, '
      'feedback_kind = excluded.feedback_kind, '
      'normalizer_version = excluded.normalizer_version, '
      'features_blob = excluded.features_blob, '
      'source_entry_id = excluded.source_entry_id, '
      'created_at = excluded.created_at',
      variables: [
        Variable.withString(taskType),
        Variable.withInt(featureSchemaVersion),
        Variable.withInt(normalizerVersion),
        Variable.withBlob(featuresBlob),
        Variable.withString(fingerprint),
        suggestedAccountCode == null
            ? const Variable<String>(null)
            : Variable.withString(suggestedAccountCode),
        targetAccountCode == null
            ? const Variable<String>(null)
            : Variable.withString(targetAccountCode),
        Variable.withString(feedbackKind),
        sourceEntryId == null ? const Variable<int>(null) : Variable.withInt(sourceEntryId),
        Variable.withString(now),
      ],
    );
    final row = await _db.customSelect(
      'SELECT id FROM ai_feedback_examples WHERE task_type = ? '
      'AND feature_schema_version = ? AND input_fingerprint = ?',
      variables: [
        Variable.withString(taskType),
        Variable.withInt(featureSchemaVersion),
        Variable.withString(fingerprint),
      ],
    ).getSingle();
    return row.read<int>('id');
  }

  Future<AiTrainingStats> stats({String? taskType}) async {
    final where = taskType == null ? '' : 'WHERE task_type = ?';
    final rows = await _db.customSelect(
      'SELECT feedback_kind AS k, COUNT(*) AS c FROM ai_feedback_examples '
      '$where GROUP BY feedback_kind',
      variables: [if (taskType != null) Variable.withString(taskType)],
    ).get();
    final m = {for (final r in rows) r.read<String>('k'): r.read<int>('c')};
    final accepted = m[AiFeedbackKind.accepted] ?? 0;
    final corrected = m[AiFeedbackKind.corrected] ?? 0;
    final manual = m[AiFeedbackKind.manual] ?? 0;
    final rejected = m[AiFeedbackKind.rejected] ?? 0;
    return AiTrainingStats(
      total: accepted + corrected + manual + rejected,
      accepted: accepted,
      corrected: corrected,
      manual: manual,
      rejected: rejected,
    );
  }

  /// Metadata of the active model for a task (no weights are loaded here).
  Future<Map<String, Object?>?> activeModelInfo(String taskType) async {
    final row = await _db.customSelect(
      "SELECT id, model_version, training_count, validation_count, macro_f1, "
      "baseline_macro_f1, created_at, activated_at FROM ai_models "
      "WHERE task_type = ? AND status = 'active' ORDER BY id DESC LIMIT 1",
      variables: [Variable.withString(taskType)],
    ).getSingleOrNull();
    if (row == null) return null;
    return {
      'id': row.read<int>('id'),
      'model_version': row.read<String>('model_version'),
      'training_count': row.read<int>('training_count'),
      'validation_count': row.read<int>('validation_count'),
      'macro_f1': row.read<double>('macro_f1'),
      'baseline_macro_f1': row.read<double>('baseline_macro_f1'),
      'created_at': row.read<String>('created_at'),
      'activated_at': row.readNullable<String>('activated_at'),
    };
  }

  /// Labelled examples for training: current feature/normalizer versions only,
  /// rejected rows excluded, damaged blobs skipped.
  Future<List<AiTrainingExample>> loadTrainingExamples(
    String taskType, {
    required int featureSchemaVersion,
    required int normalizerVersion,
  }) async {
    final rows = await _db.customSelect(
      "SELECT features_blob, input_fingerprint, suggested_account_code, "
      "target_account_code, feedback_kind FROM ai_feedback_examples "
      "WHERE task_type = ? AND feature_schema_version = ? AND normalizer_version = ? "
      "AND feedback_kind != 'rejected' AND target_account_code IS NOT NULL",
      variables: [
        Variable.withString(taskType),
        Variable.withInt(featureSchemaVersion),
        Variable.withInt(normalizerVersion),
      ],
    ).get();
    final out = <AiTrainingExample>[];
    for (final r in rows) {
      final counts = AiFeatureVector.countsFromBytes(
        r.read<Uint8List>('features_blob'),
        expectedSchema: featureSchemaVersion,
      );
      if (counts == null || counts.isEmpty) continue;
      out.add(AiTrainingExample(
        counts: counts,
        fingerprint: r.read<String>('input_fingerprint'),
        kind: r.read<String>('feedback_kind'),
        target: r.readNullable<String>('target_account_code'),
        suggested: r.readNullable<String>('suggested_account_code'),
      ));
    }
    return out;
  }

  /// Stores a model that passed every gate and makes it the active one.
  /// Keeps exactly one previous model (status `archived`) for rollback.
  Future<int> saveAndActivate({
    required String taskType,
    required AiTrainingReport report,
  }) async {
    final model = report.model;
    final bytes = report.modelBytes;
    if (!report.activatable || model == null || bytes == null || report.sha256Hex == null) {
      throw StateError('report is not activatable');
    }
    if (bytes.length > AiLinearModel.maxBytes) throw StateError('model too large');
    final now = DateTime.now().toIso8601String();
    late int id;
    await _db.transaction(() async {
      await _db.customUpdate(
        "DELETE FROM ai_models WHERE task_type = ? AND status IN ('archived', 'candidate', 'rejected')",
        variables: [Variable.withString(taskType)],
      );
      await _db.customUpdate(
        "UPDATE ai_models SET status = 'archived' WHERE task_type = ? AND status = 'active'",
        variables: [Variable.withString(taskType)],
      );
      await _db.customInsert(
        'INSERT INTO ai_models (task_type, model_version, feature_schema_version, '
        'artifact_blob, sha256, training_count, validation_count, macro_f1, '
        'baseline_macro_f1, status, created_at, activated_at) '
        "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'active', ?, ?)",
        variables: [
          Variable.withString(taskType),
          Variable.withString(AccountClassifier.modelVersion),
          Variable.withInt(model.featureSchemaVersion),
          Variable.withBlob(bytes),
          Variable.withString(report.sha256Hex!),
          Variable.withInt(report.trainCount),
          Variable.withInt(report.validationCount),
          Variable.withReal(report.macroF1),
          Variable.withReal(report.baselineMacroF1),
          Variable.withString(now),
          Variable.withString(now),
        ],
      );
      final row = await _db.customSelect(
        "SELECT id FROM ai_models WHERE task_type = ? AND status = 'active'",
        variables: [Variable.withString(taskType)],
      ).getSingle();
      id = row.read<int>('id');
    });
    return id;
  }

  /// Swaps the archived model back in. Returns false when none is available.
  Future<bool> rollback(String taskType) async {
    var done = false;
    await _db.transaction(() async {
      final prev = await _db.customSelect(
        "SELECT id FROM ai_models WHERE task_type = ? AND status = 'archived' ORDER BY id DESC LIMIT 1",
        variables: [Variable.withString(taskType)],
      ).getSingleOrNull();
      if (prev == null) return;
      await _db.customUpdate(
        "UPDATE ai_models SET status = 'rejected' WHERE task_type = ? AND status = 'active'",
        variables: [Variable.withString(taskType)],
      );
      await _db.customUpdate(
        "UPDATE ai_models SET status = 'active', activated_at = ? WHERE id = ?",
        variables: [Variable.withString(DateTime.now().toIso8601String()), Variable.withInt(prev.read<int>('id'))],
      );
      done = true;
    });
    return done;
  }

  /// Loads the active model, verifying its checksum and format. Returns null
  /// (never throws) for a missing, damaged or incompatible artifact.
  Future<({int id, AiLinearModel model})?> loadActiveModel(String taskType) async {
    final row = await _db.customSelect(
      "SELECT id, artifact_blob, sha256 FROM ai_models "
      "WHERE task_type = ? AND status = 'active' ORDER BY id DESC LIMIT 1",
      variables: [Variable.withString(taskType)],
    ).getSingleOrNull();
    if (row == null) return null;
    final bytes = row.read<Uint8List>('artifact_blob');
    if (AccountClassifier.hex(bytes) != row.read<String>('sha256')) return null;
    final model = AiLinearModel.fromBytes(bytes);
    if (model == null || model.taskType != taskType) return null;
    return (id: row.read<int>('id'), model: model);
  }

  /// Deletes every example and model of this company. Returns examples removed.
  Future<int> clearAll() async {
    final n = await _db.customUpdate('DELETE FROM ai_feedback_examples');
    await _db.customUpdate('DELETE FROM ai_models');
    return n;
  }
}
