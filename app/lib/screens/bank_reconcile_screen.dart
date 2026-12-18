import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/export_service.dart';
import '../theme/bayan_theme.dart';

class BankReconciliationScreen extends ConsumerStatefulWidget {
  const BankReconciliationScreen({super.key});

  @override
  ConsumerState<BankReconciliationScreen> createState() => _BankReconciliationScreenState();
}

class _BankReconciliationScreenState extends ConsumerState<BankReconciliationScreen> {
  final _dateCtrl = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
  final _descCtrl = TextEditingController();
  final _amtCtrl = TextEditingController();
  String _dir = 'in';

  @override
  void dispose() {
    _dateCtrl.dispose();
    _descCtrl.dispose();
    _amtCtrl.dispose();
    super.dispose();
  }

  Future<void> _showBulkPasteDialog() async {
    final isAr = ref.read(settingsProvider).isAr;
    final bulkCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'استيراد سطور كشف البنك (CSV)' : 'Import Bank Statement (CSV)'),
        content: TextField(
          controller: bulkCtrl,
          maxLines: 6,
          decoration: InputDecoration(
            hintText: '2026-12-01,Customer Transfer,1500,in\n2026-12-02,Bank Fee,25,out',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isAr ? 'إلغاء' : 'Cancel')),
          FilledButton(
            onPressed: () async {
              final lines = bulkCtrl.text.split('\n');
              for (final raw in lines) {
                final parts = raw.split(',').map((s) => s.trim()).toList();
                if (parts.length < 3) continue;
                final dt = parts[0];
                final desc = parts[1];
                final amt = double.tryParse(a2e(parts[2])) ?? 0.0;
                final dir = parts.length >= 4 && parts[3].toLowerCase() == 'out' ? 'out' : 'in';
                if (amt > 0) {
                  await ref.read(bankStatementProvider.notifier).addLine(
                        stmtDate: dt,
                        description: desc,
                        amount: amt,
                        direction: dir,
                      );
                }
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(isAr ? 'استيراد' : 'Import'),
          ),
        ],
      ),
    );
    bulkCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stmtLines = ref.watch(bankStatementProvider);
    final books = ref.watch(booksProvider).valueOrNull;
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final sem = BayanSemanticColors.of(context);

    final recon = books == null
        ? null
        : reconcileBankStatement(statementLines: stmtLines, books: books);

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'المطابقة البنكية (1020)' : 'Bank Reconciliation (1020)'),
        actions: [
          IconButton(
            tooltip: isAr ? 'استيراد CSV' : 'Import CSV',
            icon: const Icon(Icons.upload_file_outlined),
            onPressed: _showBulkPasteDialog,
          ),
          if (recon != null)
            IconButton(
              tooltip: 'PDF',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => BayanExportService.shareReportPdf(
                title: isAr ? 'تقرير المطابقة البنكية' : 'Bank Reconciliation Report',
                companyName: settings.companyName,
                companyTaxId: settings.companyTaxId,
                rows: [
                  [isAr ? 'صافي كشف البنك' : 'Statement Net', money(recon.statementNet, cur: settings.cur)],
                  [isAr ? 'رصيد البنك بالأستاذ (1020)' : 'GL Bank (1020)', money(recon.glBalance, cur: settings.cur)],
                  [isAr ? 'الفرق' : 'Difference', money(recon.difference, cur: settings.cur), true],
                  [isAr ? 'مطابق' : 'Matched', '${recon.matched.length}'],
                  [isAr ? 'غير مطابق بالكشف' : 'Unmatched Bank Lines', '${recon.unmatchedBankLines.length}'],
                  [isAr ? 'غير مطابق بالأستاذ' : 'Unmatched GL Entries', '${recon.unmatchedGlMovements.length}'],
                ],
                filename: 'bayan_bank_recon.pdf',
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (recon != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(isAr ? 'صافي كشف البنك:' : 'Statement Net:'),
                        Text(settings.fmtNum(money(recon.statementNet, cur: settings.cur)),
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(isAr ? 'رصيد البنك بالأستاذ (1020):' : 'GL Bank Balance (1020):'),
                        Text(settings.fmtNum(money(recon.glBalance, cur: settings.cur)),
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(isAr ? 'فرق المطابقة:' : 'Difference:'),
                        Text(
                          settings.fmtNum(money(recon.difference, cur: settings.cur)),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: recon.difference.abs() < 0.01 ? sem.success : sem.danger,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAr
                          ? 'مطابق: ${recon.matched.length} · غير مطابق بالكشف: ${recon.unmatchedBankLines.length} · معلق بالأستاذ: ${recon.unmatchedGlMovements.length}'
                          : 'Matched: ${recon.matched.length} · Unmatched Bank: ${recon.unmatchedBankLines.length} · Unmatched GL: ${recon.unmatchedGlMovements.length}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(isAr ? 'إضافة سطر من كشف البنك' : 'Add Bank Statement Line',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _dateCtrl,
                          decoration: InputDecoration(labelText: isAr ? 'التاريخ' : 'Date'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _dir,
                          decoration: InputDecoration(labelText: isAr ? 'الاتجاه' : 'Type'),
                          items: [
                            DropdownMenuItem(value: 'in', child: Text(isAr ? 'إيداع (+)' : 'Deposit (+)')),
                            DropdownMenuItem(value: 'out', child: Text(isAr ? 'سحب/رسوم (-)' : 'Withdrawal (-)')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _dir = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _descCtrl,
                          decoration: InputDecoration(labelText: isAr ? 'البيان' : 'Description'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _amtCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: isAr ? 'المبلغ' : 'Amount'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () async {
                      final amt = double.tryParse(a2e(_amtCtrl.text).trim()) ?? 0.0;
                      if (amt <= 0) return;
                      await ref.read(bankStatementProvider.notifier).addLine(
                            stmtDate: _dateCtrl.text.trim(),
                            description: _descCtrl.text.trim().isEmpty ? 'Bank Tx' : _descCtrl.text.trim(),
                            amount: amt,
                            direction: _dir,
                          );
                      _descCtrl.clear();
                      _amtCtrl.clear();
                    },
                    child: Text(isAr ? 'إضافة سطر للمطابقة' : 'Add Statement Line'),
                  ),
                ],
              ),
            ),
          ),
          if (recon != null) ...[
            if (recon.unmatchedBankLines.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                isAr ? 'حركات بكشف البنك غير مسجلة بالأستاذ' : 'Unmatched Bank Statement Lines',
                style: TextStyle(fontWeight: FontWeight.bold, color: sem.warning),
              ),
              ...recon.unmatchedBankLines.map((l) => Card(
                    child: ListTile(
                      title: Text('${l.description} (${l.direction == 'in' ? '+' : '-'}${l.amount})'),
                      subtitle: Text(l.stmtDate),
                      trailing: TextButton(
                        onPressed: () async {
                          final counter = l.direction == 'in' ? '4100' : '5150';
                          final err = await ref.read(bankStatementProvider.notifier).postUnmatchedToGl(l, counter);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(err ?? (isAr ? 'تم ترحيل الحركة ومطابقتها' : 'Posted to GL & matched')),
                            ),
                          );
                        },
                        child: Text(isAr ? 'ترحيل للأستاذ' : 'Post to GL'),
                      ),
                    ),
                  )),
            ],
            if (recon.unmatchedGlMovements.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                isAr ? 'قيود بالأستاذ غير ظاهرة بكشف البنك' : 'Unmatched GL Bank Entries',
                style: TextStyle(fontWeight: FontWeight.bold, color: sem.info),
              ),
              ...recon.unmatchedGlMovements.map((g) => Card(
                    child: ListTile(
                      title: Text('#${g.entryId} · ${g.description}'),
                      subtitle: Text('${g.date} · ${g.direction == 'in' ? '+' : '-'}${g.amount}'),
                    ),
                  )),
            ],
            if (recon.matched.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                isAr ? 'الحركات المطابقة (${recon.matched.length})' : 'Matched Items (${recon.matched.length})',
                style: TextStyle(fontWeight: FontWeight.bold, color: sem.success),
              ),
              ...recon.matched.map((pair) => Card(
                    child: ListTile(
                      leading: Icon(Icons.check_circle_outlined, color: sem.success),
                      title: Text('${pair.bankLine.description} ↔ GL#${pair.glMove.entryId}'),
                      subtitle: Text('${pair.bankLine.stmtDate} · ${pair.bankLine.amount}'),
                    ),
                  )),
            ],
          ],
        ],
      ),
    );
  }
}
