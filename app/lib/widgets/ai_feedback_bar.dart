import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/ai_providers.dart';
import '../providers/app_providers.dart';
import '../services/ai_repository.dart';
import '../services/bayan_ai_service.dart';

/// Accept / change / reject controls for an account suggestion.
///
/// Recording feedback never posts or edits a journal entry (spec 9): posting
/// stays a separate, confirmed step through `BooksNotifier.postEntry`.
class AiFeedbackBar extends ConsumerStatefulWidget {
  final String description;
  final String debitCode;
  final String creditCode;
  final bool isAr;

  const AiFeedbackBar({
    super.key,
    required this.description,
    required this.debitCode,
    required this.creditCode,
    required this.isAr,
  });

  @override
  ConsumerState<AiFeedbackBar> createState() => _AiFeedbackBarState();
}

class _AiFeedbackBarState extends ConsumerState<AiFeedbackBar> {
  String? _doneLabel;
  bool _busy = false;
  AiModelSuggestion? _hint;

  @override
  void initState() {
    super.initState();
    _loadHint();
  }

  /// Shows the local model's opinion only when it differs from the draft.
  Future<void> _loadHint() async {
    final accounts = ref.read(booksProvider).valueOrNull?.accounts ?? const <Account>[];
    final t = _target(accounts);
    if (t == null) return;
    final s = await ref.read(bayanAiServiceProvider).suggest(t.task, widget.description);
    if (!mounted || s == null || s.code == t.account.code) return;
    setState(() => _hint = s);
  }

  bool get isAr => widget.isAr;

  /// The P&L account of the draft is the one the classifier chose.
  ({Account account, String task})? _target(List<Account> accounts) {
    for (final code in [widget.debitCode, widget.creditCode]) {
      for (final a in accounts) {
        if (a.code != code) continue;
        if (a.type == 'X') return (account: a, task: AiTaskType.expense);
        if (a.type == 'R') return (account: a, task: AiTaskType.revenue);
      }
    }
    return null;
  }

  Future<void> _record(String kind, {required Account suggested, required String task, String? target}) async {
    setState(() => _busy = true);
    final res = await ref.read(bayanAiServiceProvider).recordDecision(
          taskType: task,
          description: widget.description,
          feedbackKind: kind,
          suggestedAccountCode: suggested.code,
          targetAccountCode: kind == AiFeedbackKind.rejected ? null : (target ?? suggested.code),
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res == AiDecisionResult.recorded) {
        _doneLabel = switch (kind) {
          AiFeedbackKind.accepted => isAr ? 'تم تسجيل القبول' : 'Acceptance recorded',
          AiFeedbackKind.corrected => isAr ? 'تم تسجيل التصحيح' : 'Correction recorded',
          _ => isAr ? 'تم تسجيل الرفض' : 'Rejection recorded',
        };
      }
    });
    ref.invalidate(aiTrainingStatsProvider);
    if (res != AiDecisionResult.recorded) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isAr ? 'لم يُحفظ المثال (التعلم معطّل أو الحساب غير صالح)' : 'Example not saved (learning off or invalid account)'),
      ));
    }
  }

  Future<void> _change(Account suggested, String task, List<Account> accounts) async {
    final type = AiTaskType.accountTypeFor[task]!;
    final options = accounts.where((a) => a.type == type && a.code != suggested.code).toList()
      ..sort((a, b) => a.code.compareTo(b.code));
    final chosen = await showDialog<Account>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(isAr ? 'الحساب الصحيح' : 'Correct account'),
        children: [
          SizedBox(
            width: 320,
            height: 320,
            child: ListView(
              children: [
                for (final a in options)
                  ListTile(
                    dense: true,
                    title: Text('${a.code}  ${a.name}'),
                    onTap: () => Navigator.pop(ctx, a),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (chosen == null) return;
    await _record(AiFeedbackKind.corrected, suggested: suggested, task: task, target: chosen.code);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final accounts = ref.watch(booksProvider).valueOrNull?.accounts ?? const <Account>[];
    final target = _target(accounts);
    if (target == null) return const SizedBox.shrink();
    final style = Theme.of(context).textTheme.bodySmall;

    final canLearn = settings.aiEnabled && settings.aiConsentAccepted && settings.aiTrainingEnabled;
    if (!canLearn) {
      return Text(
        isAr
            ? 'حفظ التصحيحات للتعلم معطّل (يمكن تفعيله من الإعدادات).'
            : 'Saving corrections for learning is off (enable it in Settings).',
        style: style,
      );
    }
    if (_doneLabel != null) {
      return Text(_doneLabel!, style: style?.copyWith(fontWeight: FontWeight.w700));
    }
    final hint = _hint;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (hint != null)
          ActionChip(
            avatar: const Icon(Icons.auto_graph_outlined, size: 16),
            label: Text(isAr
                ? 'النموذج المحلي يقترح: ${hint.code} ${hint.name}'
                : 'Local model suggests: ${hint.code} ${hint.name}'),
            onPressed: _busy
                ? null
                : () => _record(AiFeedbackKind.corrected,
                    suggested: target.account, task: target.task, target: hint.code),
          ),
        Text(
          isAr ? 'هل التصنيف (${target.account.name}) صحيح؟' : 'Is the classification (${target.account.name}) right?',
          style: style,
        ),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () => _record(AiFeedbackKind.accepted, suggested: target.account, task: target.task),
          child: Text(isAr ? 'قبول' : 'Accept'),
        ),
        OutlinedButton(
          onPressed: _busy ? null : () => _change(target.account, target.task, accounts),
          child: Text(isAr ? 'تغيير الحساب' : 'Change account'),
        ),
        TextButton(
          onPressed: _busy
              ? null
              : () => _record(AiFeedbackKind.rejected, suggested: target.account, task: target.task),
          child: Text(isAr ? 'رفض' : 'Reject'),
        ),
      ],
    );
  }
}
