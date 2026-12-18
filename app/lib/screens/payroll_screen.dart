import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/export_service.dart';

class PayrollScreen extends ConsumerStatefulWidget {
  const PayrollScreen({super.key});

  @override
  ConsumerState<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends ConsumerState<PayrollScreen> {
  String _payAccount = '1020';

  Future<void> _showEmployeeDialog({Employee? existing}) async {
    final isAr = ref.read(settingsProvider).isAr;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final roleCtrl = TextEditingController(text: existing?.role ?? '');
    final baseCtrl = TextEditingController(text: existing?.baseSalary.toString() ?? '');
    final allowCtrl = TextEditingController(text: existing?.allowances.toString() ?? '0');
    final advCtrl = TextEditingController(text: existing?.advanceBalance.toString() ?? '0');
    final dedCtrl = TextEditingController(text: existing?.defaultDeduction.toString() ?? '0');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? (isAr ? 'إضافة موظف' : 'Add Employee') : (isAr ? 'تعديل موظف' : 'Edit Employee')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: InputDecoration(labelText: isAr ? 'الاسم *' : 'Name *')),
              const SizedBox(height: 8),
              TextField(controller: roleCtrl, decoration: InputDecoration(labelText: isAr ? 'المسمى الوظيفي' : 'Job Title')),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: baseCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: isAr ? 'الراتب الأساسي *' : 'Base Salary *'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: allowCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: isAr ? 'البدلات' : 'Allowances'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: advCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: isAr ? 'رصيد السلف' : 'Advance Balance'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: dedCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: isAr ? 'استقطاعات أخرى' : 'Deductions'),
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
              final name = nameCtrl.text.trim();
              final base = double.tryParse(a2e(baseCtrl.text).trim()) ?? 0.0;
              if (name.isEmpty || base <= 0) return;
              await ref.read(employeesProvider.notifier).save(
                    id: existing?.id,
                    name: name,
                    role: roleCtrl.text.trim(),
                    baseSalary: base,
                    allowances: double.tryParse(a2e(allowCtrl.text).trim()) ?? 0.0,
                    advanceBalance: double.tryParse(a2e(advCtrl.text).trim()) ?? 0.0,
                    defaultDeduction: double.tryParse(a2e(dedCtrl.text).trim()) ?? 0.0,
                  );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(isAr ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    roleCtrl.dispose();
    baseCtrl.dispose();
    allowCtrl.dispose();
    advCtrl.dispose();
    dedCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final emps = ref.watch(employeesProvider);
    final runs = ref.watch(payrollRunsProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final preview = computePayrollRun(emps);

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'الرواتب والسلف والاستقطاعات' : 'Payroll, Advances & Deductions'),
        actions: [
          IconButton(
            tooltip: 'Excel (.xlsx)',
            icon: const Icon(Icons.table_view_outlined),
            onPressed: () => BayanExportService.shareReportXlsx(
              title: isAr ? 'كشف المرتبات' : 'Payroll Register',
              companyName: settings.companyName,
              companyTaxId: settings.companyTaxId,
              rows: [
                ['TABLE_HEADER', ['Employee', 'Role', 'Base', 'Allowances', 'Advances', 'Deductions']],
                ...emps.map((e) => [
                      'TABLE_ROW',
                      [e.name, e.role, e.baseSalary, e.allowances, e.advanceBalance, e.defaultDeduction],
                    ]),
              ],
              filename: 'bayan_payroll.xlsx',
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showEmployeeDialog(),
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: Text(isAr ? 'موظف جديد' : 'New Employee'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 88),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(isAr ? 'معاينة مسير الرواتب الحالي' : 'Current Payroll Preview',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(settings.fmtNum('${isAr ? 'الإجمالي' : 'Gross'}: ${money(preview.grossPay, cur: settings.cur)}')),
                  Text(settings.fmtNum('${isAr ? 'خصم السلف' : 'Advances Deducted'}: ${money(preview.advancesDeducted, cur: settings.cur)}')),
                  Text(settings.fmtNum('${isAr ? 'استقطاعات أخرى' : 'Other Deductions'}: ${money(preview.otherDeductions, cur: settings.cur)}')),
                  Text(
                    settings.fmtNum('${isAr ? 'الصافي المستحق للدفع' : 'Net Pay'}: ${money(preview.netPay, cur: settings.cur)}'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _payAccount,
                    decoration: InputDecoration(labelText: isAr ? 'حساب الصرف' : 'Payment Account', isDense: true),
                    items: [
                      DropdownMenuItem(value: '1020', child: Text(isAr ? '1020 · البنك' : '1020 · Bank')),
                      DropdownMenuItem(value: '1010', child: Text(isAr ? '1010 · الصندوق' : '1010 · Cash')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _payAccount = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () async {
                      final now = DateTime.now();
                      final period = '${now.year}-${now.month.toString().padLeft(2, '0')}';
                      final err = await ref.read(payrollRunsProvider.notifier).runPayroll(
                            periodName: period,
                            payAccount: _payAccount,
                          );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            err ??
                                (isAr
                                    ? 'تم اعتماد مسير الرواتب وترحيل القيد (5110) وتحديث السلف'
                                    : 'Payroll posted to GL (5110) & advances updated'),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.payments_outlined),
                    label: Text(isAr ? 'اعتماد مسير الرواتب وترحيل القيد' : 'Run Payroll & Post GL'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(isAr ? 'الموظفون (${emps.length})' : 'Employees (${emps.length})',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          ...emps.map((e) => Card(
                child: ListTile(
                  title: Text('${e.name}${e.role.isNotEmpty ? ' · ${e.role}' : ''}'),
                  subtitle: Text(
                    settings.fmtNum(
                      '${isAr ? 'الأساسي' : 'Base'}: ${money(e.baseSalary, cur: settings.cur)} · '
                      '${isAr ? 'بدلات' : 'Allow'}: ${money(e.allowances, cur: settings.cur)} · '
                      '${isAr ? 'سلف' : 'Adv'}: ${money(e.advanceBalance, cur: settings.cur)}',
                    ),
                  ),
                  onTap: () => _showEmployeeDialog(existing: e),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => ref.read(employeesProvider.notifier).remove(e.id),
                  ),
                ),
              )),
          if (runs.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(isAr ? 'مسيرات الرواتب السابقة' : 'Payroll History',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            ...runs.map((r) => Card(
                  child: ListTile(
                    title: Text('${r['period_name']} · ${money((r['net_pay'] as num).toDouble(), cur: settings.cur)}'),
                    subtitle: Text('${r['run_date']} · Gross: ${r['gross_pay']} · GL#${r['journal_entry_id'] ?? '-'}'),
                  ),
                )),
          ],
        ],
      ),
    );
  }
}
