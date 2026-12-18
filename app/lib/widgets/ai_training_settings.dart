import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/ai_providers.dart';
import '../providers/app_providers.dart';
import '../services/bayan_ai_service.dart';

/// Settings block for the separate "keep corrections & train a local model"
/// consent (spec section 9). Off by default.
class AiTrainingSettings extends ConsumerWidget {
  final bool isAr;
  const AiTrainingSettings({super.key, required this.isAr});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final stats = ref.watch(aiTrainingStatsProvider);
    final role = ref.watch(activeUserProvider).role;

    final statsText = stats.maybeWhen(
      data: (s) => isAr
          ? 'أمثلة محفوظة: ${s.total} (مقبولة ${s.accepted} · مصححة ${s.corrected} · يدوية ${s.manual} · مرفوضة ${s.rejected})'
          : 'Stored examples: ${s.total} (accepted ${s.accepted} · corrected ${s.corrected} · manual ${s.manual} · rejected ${s.rejected})',
      orElse: () => '',
    );

    return Column(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.model_training_outlined),
          title: Text(isAr
              ? 'حفظ تصحيحاتي لتحسين الاقتراحات محلياً'
              : 'Keep my corrections to improve suggestions locally'),
          subtitle: Text(isAr
              ? 'تُحفظ خصائص رقمية مجزّأة فقط (لا نص الوصف) داخل قاعدة هذه الشركة، ولا تُرسل لأي جهة. مغلق افتراضياً.'
              : 'Only hashed numeric features are stored (never the description text), inside this company database only, and nothing is sent anywhere. Off by default.'),
          value: settings.aiTrainingEnabled,
          onChanged: (v) {
            if (!RolePermissions.canPost(role)) return;
            notifier.setAiTrainingEnabled(v).then((_) => ref.invalidate(aiTrainingStatsProvider));
          },
        ),
        if (statsText.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 72, vertical: 2),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(statsText, style: Theme.of(context).textTheme.bodySmall),
            ),
          ),
        FutureBuilder<Map<String, Object?>?>(
          future: ref.read(bayanAiServiceProvider).activeModelInfo(AiTaskType.expense),
          builder: (context, snap) {
            final m = snap.data;
            final text = m == null
                ? (isAr ? 'لا يوجد نموذج محلي مفعّل بعد' : 'No local model is active yet')
                : (isAr
                    ? 'النموذج النشط: ${m['model_version']} · تدريب ${m['training_count']} · تحقق ${m['validation_count']} · F1 ${(m['macro_f1'] as double).toStringAsFixed(2)} (الأساس ${(m['baseline_macro_f1'] as double).toStringAsFixed(2)})'
                    : 'Active model: ${m['model_version']} · train ${m['training_count']} · val ${m['validation_count']} · F1 ${(m['macro_f1'] as double).toStringAsFixed(2)} (baseline ${(m['baseline_macro_f1'] as double).toStringAsFixed(2)})');
            return ListTile(
              leading: const Icon(Icons.auto_graph_outlined),
              title: Text(isAr ? 'تدريب النموذج المحلي الآن' : 'Train local model now'),
              subtitle: Text(text),
              enabled: settings.aiTrainingEnabled,
              trailing: m == null
                  ? null
                  : TextButton(
                      onPressed: () async {
                        final ok = await ref.read(bayanAiServiceProvider).rollbackModel(AiTaskType.expense);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(ok
                              ? (isAr ? 'تم الرجوع للنموذج السابق' : 'Rolled back to the previous model')
                              : (isAr ? 'لا يوجد نموذج سابق' : 'No previous model')),
                        ));
                        ref.invalidate(aiTrainingStatsProvider);
                      },
                      child: Text(isAr ? 'رجوع' : 'Rollback'),
                    ),
              onTap: !settings.aiTrainingEnabled || !RolePermissions.canPost(role)
                  ? null
                  : () async {
                      final r = await ref.read(bayanAiServiceProvider).trainModel(AiTaskType.expense);
                      if (!context.mounted) return;
                      final msg = r == null
                          ? (isAr ? 'التدريب غير متاح' : 'Training unavailable')
                          : r.activatable
                              ? (isAr
                                  ? 'تم التفعيل: F1 ${r.macroF1.toStringAsFixed(2)} مقابل ${r.baselineMacroF1.toStringAsFixed(2)}'
                                  : 'Activated: F1 ${r.macroF1.toStringAsFixed(2)} vs ${r.baselineMacroF1.toStringAsFixed(2)}')
                              : (isAr ? 'لم يُفعَّل: ' : 'Not activated: ') + r.reasons.join(' · ');
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                      ref.invalidate(aiTrainingStatsProvider);
                    },
            );
          },
        ),
        ListTile(
          leading: const Icon(Icons.delete_outline),
          title: Text(isAr ? 'حذف بيانات التعلم والنموذج' : 'Delete learning data and model'),
          subtitle: Text(isAr ? 'لهذه الشركة فقط' : 'This company only'),
          onTap: () async {
            if (!RolePermissions.canPost(role)) return;
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(isAr ? 'حذف بيانات التعلم؟' : 'Delete learning data?'),
                content: Text(isAr
                    ? 'ستُحذف كل الأمثلة المحفوظة والنموذج المحلي لهذه الشركة. لا يتأثر دفتر اليومية.'
                    : 'All stored examples and the local model of this company will be deleted. Journal entries are not affected.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(isAr ? 'إلغاء' : 'Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(isAr ? 'حذف' : 'Delete')),
                ],
              ),
            );
            if (ok != true) return;
            await ref.read(bayanAiServiceProvider).clearLearningData();
            ref.invalidate(aiTrainingStatsProvider);
          },
        ),
      ],
    );
  }
}
