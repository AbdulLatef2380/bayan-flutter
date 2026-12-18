import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../theme/bayan_theme.dart';

// ============================================================================
// Fixed Assets Register & Monthly Depreciation
// ============================================================================

class FixedAssetsScreen extends ConsumerStatefulWidget {
  const FixedAssetsScreen({super.key});

  @override
  ConsumerState<FixedAssetsScreen> createState() => _FixedAssetsScreenState();
}

class _FixedAssetsScreenState extends ConsumerState<FixedAssetsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final assets = ref.watch(fixedAssetsProvider);
    final settings = ref.watch(settingsProvider);
    final activeUser = ref.watch(activeUserProvider);
    final canPost = RolePermissions.canPost(activeUser.role);
    final isAr = settings.isAr;

    Future<void> showAddAssetDialog() async {
      final codeCtrl = TextEditingController();
      final nameCtrl = TextEditingController();
      final costCtrl = TextEditingController();
      final salvageCtrl = TextEditingController(text: '0');
      final lifeCtrl = TextEditingController(text: '60');
      var method = 'straight_line';

      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (c, setSt) => AlertDialog(
            title: Text(isAr ? 'إضافة أصل ثابت' : 'Add Fixed Asset'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: codeCtrl,
                    decoration: InputDecoration(labelText: isAr ? 'كود الأصل' : 'Asset Code'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(labelText: isAr ? 'اسم الأصل *' : 'Asset Name *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: costCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: isAr ? 'تكلفة الشراء *' : 'Purchase Cost *'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: salvageCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: isAr ? 'قيمة الخردة' : 'Salvage Value'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: lifeCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(labelText: isAr ? 'العمر (أشهر)' : 'Life (Months)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: method,
                    decoration: InputDecoration(labelText: isAr ? 'طريقة الإهلاك' : 'Depreciation Method'),
                    items: [
                      DropdownMenuItem(value: 'straight_line', child: Text(isAr ? 'القسط الثابت' : 'Straight-Line')),
                      DropdownMenuItem(value: 'declining', child: Text(isAr ? 'القسط المتناقص' : 'Declining Balance')),
                    ],
                    onChanged: (v) {
                      if (v != null) setSt(() => method = v);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isAr ? 'إلغاء' : 'Cancel')),
              FilledButton(
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  final cost = double.tryParse(a2e(costCtrl.text).trim()) ?? 0.0;
                  if (name.isEmpty || cost <= 0) return;
                  await ref.read(fixedAssetsProvider.notifier).addAsset(
                        assetCode: codeCtrl.text.trim(),
                        name: name,
                        purchaseDate: DateTime.now().toIso8601String().substring(0, 10),
                        cost: cost,
                        salvageValue: double.tryParse(a2e(salvageCtrl.text).trim()) ?? 0.0,
                        usefulLifeMonths: int.tryParse(a2e(lifeCtrl.text).trim()) ?? 60,
                        method: method,
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(isAr ? 'حفظ' : 'Save'),
              ),
            ],
          ),
        ),
      );
      codeCtrl.dispose();
      nameCtrl.dispose();
      costCtrl.dispose();
      salvageCtrl.dispose();
      lifeCtrl.dispose();
    }

    final totalNbv = assets.fold<double>(0.0, (s, a) => s + a.netBookValue);
    final totalCost = assets.fold<double>(0.0, (s, a) => s + a.cost);
    final totalAccum = assets.fold<double>(0.0, (s, a) => s + a.accumulatedDepreciation);
    final q = _query.trim().toLowerCase();
    final filteredAssets = q.isEmpty
        ? assets
        : assets.where((a) => a.name.toLowerCase().contains(q) || a.code.toLowerCase().contains(q)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'الأصول الثابتة والإهلاك' : 'Fixed Assets & Depreciation'),
      ),
      floatingActionButton: canPost
          ? FloatingActionButton.extended(
              onPressed: showAddAssetDialog,
              icon: const Icon(Icons.add_business_outlined),
              label: Text(isAr ? 'أصل جديد' : 'New Asset'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 88),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(isAr ? 'إجمالي صافي القيمة الدفترية:' : 'Total Net Book Value:'),
                      Text(
                        settings.fmtNum(money(totalNbv, cur: settings.cur)),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isAr
                        ? 'التكلفة: ${settings.fmtNum(money(totalCost, cur: settings.cur))} · مجمع الإهلاك: ${settings.fmtNum(money(totalAccum, cur: settings.cur))}'
                        : 'Cost: ${settings.fmtNum(money(totalCost, cur: settings.cur))} · Accum. Depr: ${settings.fmtNum(money(totalAccum, cur: settings.cur))}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  if (canPost)
                    FilledButton.icon(
                      onPressed: () async {
                      final err = await ref.read(fixedAssetsProvider.notifier).runMonthlyDepreciation();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            err ??
                                (isAr
                                    ? 'تم احتساب وترحيل قيد الإهلاك الشهري (5130 / 1590)'
                                    : 'Monthly depreciation posted to GL (5130 / 1590)'),
                          ),
                        ),
                      );
                    },
                      icon: const Icon(Icons.play_circle_outline),
                      label: Text(isAr ? 'ترحيل الإهلاك الشهري التلقائي' : 'Run & Post Monthly Depreciation'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (assets.isNotEmpty) ...[
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_outlined),
                hintText: isAr ? 'ابحث باسم الأصل أو الكود...' : 'Search asset by name or code...',
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (filteredAssets.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  assets.isEmpty
                      ? (isAr ? 'لا توجد أصول ثابتة مسجلة.' : 'No fixed assets registered.')
                      : (isAr ? 'لا توجد أصول مطابقة للبحث.' : 'No matching assets.'),
                ),
              ),
            )
          else
            ...filteredAssets.map((a) {
              final monthly = computeMonthlyDepreciation(a);
              return Card(
                child: ListTile(
                  title: Text('${a.assetCode.isNotEmpty ? '[${a.assetCode}] ' : ''}${a.name}'),
                  subtitle: Text(
                    settings.fmtNum(
                      '${isAr ? 'التكلفة' : 'Cost'}: ${money(a.cost, cur: settings.cur)} · '
                      '${isAr ? 'المجمع' : 'Accum'}: ${money(a.accumulatedDep, cur: settings.cur)} · '
                      '${isAr ? 'الشهري' : 'Monthly'}: ${money(monthly, cur: settings.cur)}',
                    ),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        settings.fmtNum(money(a.netBookValue, cur: settings.cur)),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(isAr ? 'صافي دفتري' : 'NBV', style: Theme.of(context).textTheme.labelSmall),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ============================================================================
// Budgets vs Actuals & Overrun Alerts
// ============================================================================

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgets = ref.watch(budgetsProvider);
    final books = ref.watch(booksProvider).valueOrNull;
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final sem = BayanSemanticColors.of(context);

    final variances = books == null
        ? const <BudgetVariance>[]
        : buildBudgetVsActual(budgets: budgets, books: books);
    final overruns = variances.where((v) => v.isOverBudget).length;

    Future<void> showAddBudgetDialog() async {
      final acctCtrl = TextEditingController(text: '5100');
      final periodCtrl = TextEditingController(text: 'Q4 ${DateTime.now().year}');
      final fromCtrl = TextEditingController(text: '${DateTime.now().year}-01-01');
      final toCtrl = TextEditingController(text: '${DateTime.now().year}-12-31');
      final amtCtrl = TextEditingController();

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(isAr ? 'إضافة بند موازنة' : 'New Budget Line'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: acctCtrl,
                  decoration: InputDecoration(labelText: isAr ? 'رمز الحساب (مثل 5100)' : 'Account Code (e.g. 5100)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: periodCtrl,
                  decoration: InputDecoration(labelText: isAr ? 'اسم الفترة' : 'Period Name'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: fromCtrl,
                        decoration: InputDecoration(labelText: isAr ? 'من' : 'From'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: toCtrl,
                        decoration: InputDecoration(labelText: isAr ? 'إلى' : 'To'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: amtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: isAr ? 'المبلغ المخطط' : 'Planned Amount'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isAr ? 'إلغاء' : 'Cancel')),
            FilledButton(
              onPressed: () async {
                final amt = double.tryParse(a2e(amtCtrl.text).trim()) ?? 0.0;
                if (amt <= 0) return;
                await ref.read(budgetsProvider.notifier).add(
                      accountCode: acctCtrl.text.trim(),
                      periodName: periodCtrl.text.trim(),
                      fromDate: fromCtrl.text.trim(),
                      toDate: toCtrl.text.trim(),
                      plannedAmount: amt,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(isAr ? 'حفظ' : 'Save'),
            ),
          ],
        ),
      );
      acctCtrl.dispose();
      periodCtrl.dispose();
      fromCtrl.dispose();
      toCtrl.dispose();
      amtCtrl.dispose();
    }

    return Scaffold(
      appBar: AppBar(title: Text(isAr ? 'الموازنات التقديرية والرقابة' : 'Budgets vs Actuals')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: showAddBudgetDialog,
        icon: const Icon(Icons.add_chart_outlined),
        label: Text(isAr ? 'موازنة جديدة' : 'New Budget'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 88),
        children: [
          if (overruns > 0)
            Card(
              color: sem.danger.withOpacity(0.12),
              child: ListTile(
                leading: Icon(Icons.warning_amber_outlined, color: sem.danger),
                title: Text(
                  isAr ? 'تنبيه تجاوز الموازنة ($overruns بنود)' : 'Budget Overrun Alert ($overruns items)',
                  style: TextStyle(fontWeight: FontWeight.bold, color: sem.danger),
                ),
              ),
            ),
          if (variances.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(child: Text(isAr ? 'لا توجد موازنات مسجلة.' : 'No budgets defined yet.')),
            )
          else
            ...variances.map((v) {
              final pct = (v.utilizationPct / 100.0).clamp(0.0, 1.0);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${v.budget.accountCode} · ${v.accountName} (${v.budget.periodName})',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (v.isOverBudget)
                            Icon(Icons.warning_amber_outlined, color: sem.danger, size: 20),
                        ],
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: pct,
                        color: v.isOverBudget ? sem.danger : null,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        settings.fmtNum(
                          '${isAr ? 'المخطط' : 'Planned'}: ${money(v.budget.plannedAmount, cur: settings.cur)} · '
                          '${isAr ? 'الفعلي' : 'Actual'}: ${money(v.actualAmount, cur: settings.cur)} (${v.utilizationPct.toStringAsFixed(0)}%)',
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ============================================================================
// Recurring Entries, Accruals & Prepayments
// ============================================================================

class RecurringEntriesScreen extends ConsumerWidget {
  const RecurringEntriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = ref.watch(recurringEntriesProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final sem = BayanSemanticColors.of(context);
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final dueCount = templates.where((t) => t.isDueOn(today)).length;

    Future<void> showAddDialog() async {
      final titleCtrl = TextEditingController();
      final drCtrl = TextEditingController(text: '5100');
      final crCtrl = TextEditingController(text: '1300');
      final amtCtrl = TextEditingController();
      final dateCtrl = TextEditingController(text: today);
      var kind = 'prepaid';
      var freq = 'monthly';

      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (c, setSt) => AlertDialog(
            title: Text(isAr ? 'قيد دوري / تسوية مستحق أو مقدم' : 'New Recurring / Accrual Template'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(labelText: isAr ? 'البيان *' : 'Title *'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: kind,
                    decoration: InputDecoration(labelText: isAr ? 'النوع' : 'Kind'),
                    items: [
                      DropdownMenuItem(value: 'recurring', child: Text(isAr ? 'قيد دوري متكرر' : 'Recurring Entry')),
                      DropdownMenuItem(value: 'prepaid', child: Text(isAr ? 'إطفاء مصروف مقدم' : 'Prepaid Amortization')),
                      DropdownMenuItem(value: 'accrual', child: Text(isAr ? 'إثبات مصروف مستحق' : 'Accrued Expense')),
                    ],
                    onChanged: (v) => setSt(() => kind = v ?? 'recurring'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: freq,
                    decoration: InputDecoration(labelText: isAr ? 'التكرار' : 'Frequency'),
                    items: [
                      DropdownMenuItem(value: 'monthly', child: Text(isAr ? 'شهري' : 'Monthly')),
                      DropdownMenuItem(value: 'quarterly', child: Text(isAr ? 'ربع سنوي' : 'Quarterly')),
                      DropdownMenuItem(value: 'yearly', child: Text(isAr ? 'سنوي' : 'Yearly')),
                    ],
                    onChanged: (v) => setSt(() => freq = v ?? 'monthly'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: drCtrl,
                          decoration: InputDecoration(labelText: isAr ? 'مدين (كود)' : 'Debit Code'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: crCtrl,
                          decoration: InputDecoration(labelText: isAr ? 'دائن (كود)' : 'Credit Code'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: amtCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: isAr ? 'المبلغ' : 'Amount'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: dateCtrl,
                          decoration: InputDecoration(labelText: isAr ? 'تاريخ البدء' : 'Next Run'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isAr ? 'إلغاء' : 'Cancel')),
              FilledButton(
                onPressed: () async {
                  final amt = double.tryParse(a2e(amtCtrl.text).trim()) ?? 0.0;
                  if (titleCtrl.text.trim().isEmpty || amt <= 0) return;
                  await ref.read(recurringEntriesProvider.notifier).addTemplate(
                        title: titleCtrl.text.trim(),
                        kind: kind,
                        frequency: freq,
                        nextRunDate: dateCtrl.text.trim(),
                        lines: [
                          [drCtrl.text.trim(), amt, 0.0],
                          [crCtrl.text.trim(), 0.0, amt],
                        ],
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(isAr ? 'حفظ' : 'Save'),
              ),
            ],
          ),
        ),
      );
      titleCtrl.dispose();
      drCtrl.dispose();
      crCtrl.dispose();
      amtCtrl.dispose();
      dateCtrl.dispose();
    }

    return Scaffold(
      appBar: AppBar(title: Text(isAr ? 'القيود الدورية والمستحقات' : 'Recurring & Accruals')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: showAddDialog,
        icon: const Icon(Icons.repeat_outlined),
        label: Text(isAr ? 'قالب دوري' : 'New Template'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 88),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.icon(
                onPressed: () async {
                  final ran = await ref.read(recurringEntriesProvider.notifier).runDueEntries();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isAr ? 'تم ترحيل $ran قيود دورية مستحقة' : 'Posted $ran due recurring entries',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.play_arrow_outlined),
                label: Text(
                  isAr
                      ? 'ترحيل القيود المستحقة الآن ($dueCount)'
                      : 'Run Due Entries Now ($dueCount)',
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (templates.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(child: Text(isAr ? 'لا توجد قيود دورية مسجلة.' : 'No recurring templates yet.')),
            )
          else
            ...templates.map((t) => Card(
                  child: ListTile(
                    leading: Icon(
                      t.isDueOn(today) ? Icons.schedule_send_outlined : Icons.repeat_outlined,
                      color: t.isDueOn(today) ? sem.warning : null,
                    ),
                    title: Text('${t.title} (${t.kind} · ${t.frequency})'),
                    subtitle: Text('${isAr ? 'التشغيل القادم' : 'Next'}: ${t.nextRunDate}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => ref.read(recurringEntriesProvider.notifier).remove(t.id),
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}
