import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/export_service.dart';

class TaxReturnsScreen extends ConsumerStatefulWidget {
  const TaxReturnsScreen({super.key});

  @override
  ConsumerState<TaxReturnsScreen> createState() => _TaxReturnsScreenState();
}

class _TaxReturnsScreenState extends ConsumerState<TaxReturnsScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _fromCtrl;
  late final TextEditingController _toCtrl;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final y = now.year;
    final m = now.month.toString().padLeft(2, '0');
    _nameCtrl = TextEditingController(text: 'VAT $y-$m');
    _fromCtrl = TextEditingController(text: '$y-$m-01');
    _toCtrl = TextEditingController(text: '$y-$m-31');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final invoices = ref.watch(invoicesProvider);
    final books = ref.watch(booksProvider).valueOrNull;
    final filed = ref.watch(taxReturnsProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;

    final calc = books == null
        ? null
        : buildTaxAndZakatReturn(
            invoices: invoices,
            books: books,
            fromDate: _fromCtrl.text.trim(),
            toDate: _toCtrl.text.trim(),
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'الإقرارات الضريبية والزكاة' : 'VAT Returns & Zakat'),
        actions: [
          if (calc != null)
            IconButton(
              tooltip: 'PDF',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => BayanExportService.shareReportPdf(
                title: '${isAr ? 'إقرار ضريبة القيمة المضافة والزكاة' : 'VAT & Zakat Return'} (${_nameCtrl.text})',
                companyName: settings.companyName,
                companyTaxId: settings.companyTaxId,
                rows: [
                  [isAr ? 'ضريبة المخرجات (مستحقة)' : 'Output VAT', money(calc.outputVat, cur: settings.cur)],
                  [isAr ? 'ضريبة المدخلات (مستردة)' : 'Input VAT (Recoverable)', money(calc.inputVat, cur: settings.cur)],
                  [isAr ? 'مبيعات صفرية' : 'Zero-Rated Sales', money(calc.zeroRatedSales, cur: settings.cur)],
                  [isAr ? 'مبيعات معفاة' : 'Exempt Sales', money(calc.exemptSales, cur: settings.cur)],
                  [isAr ? 'صافي الضريبة المستحقة' : 'Net VAT Due', money(calc.netVatDue, cur: settings.cur), true],
                  [isAr ? 'الوعاء الزكوي' : 'Zakat Base', money(calc.zakatBase, cur: settings.cur)],
                  [isAr ? 'الزكاة المستحقة (2.5%)' : 'Zakat Due (2.5%)', money(calc.zakatDue, cur: settings.cur), true],
                ],
                filename: 'bayan_vat_zakat.pdf',
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  TextField(
                    controller: _nameCtrl,
                    decoration: InputDecoration(labelText: isAr ? 'اسم الفترة الضريبية' : 'Return Period Name'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _fromCtrl,
                          decoration: InputDecoration(labelText: isAr ? 'من تاريخ' : 'From Date'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _toCtrl,
                          decoration: InputDecoration(labelText: isAr ? 'إلى تاريخ' : 'To Date'),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (calc != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(isAr ? 'ملخص الإقرار الدوري والزكاة' : 'VAT & Zakat Summary',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 8),
                    _row(isAr ? 'ضريبة المخرجات (مبيعات خاضعة):' : 'Output VAT (Standard):',
                        settings.fmtNum(money(calc.outputVat, cur: settings.cur))),
                    _row(isAr ? 'ضريبة المدخلات (مشتريات مستردة):' : 'Input VAT (Recoverable):',
                        settings.fmtNum(money(calc.inputVat, cur: settings.cur))),
                    _row(isAr ? 'مبيعات صفرية (0%):' : 'Zero-Rated Sales (0%):',
                        settings.fmtNum(money(calc.zeroRatedSales, cur: settings.cur))),
                    _row(isAr ? 'مبيعات معفاة:' : 'Exempt Sales:',
                        settings.fmtNum(money(calc.exemptSales, cur: settings.cur))),
                    const Divider(),
                    _row(
                      isAr ? 'صافي الضريبة المستحقة:' : 'Net VAT Due:',
                      settings.fmtNum(money(calc.netVatDue, cur: settings.cur)),
                      bold: true,
                    ),
                    const Divider(),
                    _row(isAr ? 'الأصول الزكوية (نقد+ذمم+مخزون):' : 'Zakatable Assets:',
                        settings.fmtNum(money(calc.zakatableAssets, cur: settings.cur))),
                    _row(isAr ? 'الخصوم الجارية المخصومة:' : 'Deductible Liabilities:',
                        settings.fmtNum(money(calc.deductibleLiabilities, cur: settings.cur))),
                    _row(isAr ? 'الوعاء الزكوي:' : 'Zakat Base:',
                        settings.fmtNum(money(calc.zakatBase, cur: settings.cur))),
                    _row(
                      isAr ? 'الزكاة المستحقة (2.5%):' : 'Zakat Due (2.5%):',
                      settings.fmtNum(money(calc.zakatDue, cur: settings.cur)),
                      bold: true,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () async {
                        final err = await ref.read(taxReturnsProvider.notifier).fileReturn(
                              periodName: _nameCtrl.text.trim().isEmpty ? 'VAT Return' : _nameCtrl.text.trim(),
                              calc: calc,
                            );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              err ??
                                  (isAr
                                      ? 'تم اعتماد الإقرار الضريبي وترحيل قيد التسوية'
                                      : 'VAT return filed & settlement posted to GL'),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.task_alt_outlined),
                      label: Text(isAr ? 'اعتماد الإقرار وترحيل التسوية' : 'File Return & Post Settlement'),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          Text(
            isAr ? 'الإقرارات المعتمدة (${filed.length})' : 'Filed Returns (${filed.length})',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          ...filed.map((r) => Card(
                child: ListTile(
                  title: Text('${r['period_name']} (${r['from_date']} → ${r['to_date']})'),
                  subtitle: Text(
                    settings.fmtNum(
                      'VAT: ${money((r['net_vat_due'] as num).toDouble(), cur: settings.cur)} · '
                      'Zakat: ${money((r['zakat_due'] as num).toDouble(), cur: settings.cur)}',
                    ),
                  ),
                  trailing: Text((r['created_at'] ?? '').toString()),
                ),
              )),
        ],
      ),
    );
  }

  Widget _row(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: bold ? const TextStyle(fontWeight: FontWeight.bold) : null),
            Text(v, style: bold ? const TextStyle(fontWeight: FontWeight.bold) : null),
          ],
        ),
      );
}
