import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import 'package:decimal/decimal.dart';
import '../services/export_service.dart';
import 'command_palette_and_help.dart';

class BusinessHubScreen extends ConsumerWidget {
  const BusinessHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final invoices = ref.watch(invoicesProvider);
    final debts = ref.watch(debtsProvider);
    final notices = ref.watch(bankNoticesProvider);
    final theme = Theme.of(context);

    final items = [
      ('/business/invoice', Icons.receipt_long, isAr ? 'الفواتير' : 'Invoices'),
      ('/business/debts', Icons.people_outline, isAr ? 'الذمم والديون' : 'Debts & Parties'),
      ('/business/bank-notices', Icons.sms_outlined, isAr ? 'بنكك / كاشي' : 'Bank Notices'),
      ('/business/receipts', Icons.camera_alt_outlined, isAr ? 'ماسح الفواتير' : 'Receipt Scanner'),
      ('/business/fx', Icons.currency_exchange, isAr ? 'أسعار الصرف' : 'FX Rates'),
      ('/exports-hub', Icons.import_export, isAr ? 'التصدير والاستيراد' : 'Exports & Import'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'إدارة الأعمال' : 'Business Suite'),
        actions: [
          IconButton(
            tooltip: isAr ? 'الأوامر والبحث' : 'Command Palette',
            icon: const Icon(Icons.search),
            onPressed: () => showCommandPalette(context, ref),
          ),
          IconButton(
            tooltip: isAr ? 'الإعدادات' : 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Text(isAr ? 'الفواتير' : 'Invoices', style: theme.textTheme.labelSmall),
                      const SizedBox(height: 4),
                      Text(
                        settings.fmtNum('${invoices.length}'),
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: theme.colorScheme.primary),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Text(isAr ? 'حركات الذمم' : 'Debts', style: theme.textTheme.labelSmall),
                      const SizedBox(height: 4),
                      Text(
                        settings.fmtNum('${debts.length}'),
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: theme.colorScheme.secondary),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Text(isAr ? 'الإشعارات' : 'Notices', style: theme.textTheme.labelSmall),
                      const SizedBox(height: 4),
                      Text(
                        settings.fmtNum('${notices.length}'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.4,
            ),
            itemCount: items.length,
            itemBuilder: (ctx, i) {
              final (route, icon, title) = items[i];
              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => route == '/exports-hub' ? context.push(route) : context.go(route),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 30, color: theme.colorScheme.primary),
                        const SizedBox(height: 8),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _InvoiceLineCtrls {
  final TextEditingController name;
  final TextEditingController qty;
  final TextEditingController price;

  _InvoiceLineCtrls({String n = 'Item', String q = '1', String p = '100'})
      : name = TextEditingController(text: n),
        qty = TextEditingController(text: q),
        price = TextEditingController(text: p);

  void dispose() {
    name.dispose();
    qty.dispose();
    price.dispose();
  }
}

class InvoiceScreen extends ConsumerStatefulWidget {
  const InvoiceScreen({super.key});

  @override
  ConsumerState<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends ConsumerState<InvoiceScreen> {
  final _custCtrl = TextEditingController();
  final _discCtrl = TextEditingController(text: '0');
  String _discMode = '%';
  final List<_InvoiceLineCtrls> _lines = [_InvoiceLineCtrls(n: 'Item 1')];

  @override
  void dispose() {
    _custCtrl.dispose();
    _discCtrl.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  List<List<dynamic>> _buildItems() {
    return _lines.map((l) {
      final q = double.tryParse(a2e(l.qty.text).trim()) ?? 0.0;
      final p = double.tryParse(a2e(l.price.text).trim()) ?? 0.0;
      return [l.name.text, q, p];
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final invoices = ref.watch(invoicesProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;

    final items = _buildItems();
    final d = double.tryParse(a2e(_discCtrl.text).trim()) ?? 0.0;
    final preview = calcInvoice(
      items,
      discVal: d,
      discMode: _discMode,
      taxRate: settings.taxRate,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'الفواتير' : 'Invoices'),
        actions: [
          IconButton(
            tooltip: 'PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () {
              final cust = _custCtrl.text.trim().isEmpty ? 'Cash Customer' : _custCtrl.text.trim();
              BayanExportService.shareReportPdf(
                title: 'Invoice - $cust',
                rows: [
                  ['Subtotal', money(preview['subtotal'] ?? 0, cur: settings.cur)],
                  ['Discount', money(preview['discount'] ?? 0, cur: settings.cur)],
                  ['Net', money(preview['net'] ?? 0, cur: settings.cur)],
                  ['Tax (${settings.taxRate}%)', money(preview['tax'] ?? 0, cur: settings.cur)],
                  ['Total', money(preview['total'] ?? 0, cur: settings.cur), true],
                ],
                filename: 'bayan_invoice.pdf',
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(
            controller: _custCtrl,
            decoration: InputDecoration(labelText: isAr ? 'العميل' : 'Customer'),
          ),
          const SizedBox(height: 10),
          ...List.generate(_lines.length, (i) {
            final l = _lines[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: l.name,
                      decoration: InputDecoration(labelText: isAr ? 'الصنف' : 'Item'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: l.qty,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: isAr ? 'الكمية' : 'Qty'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: l.price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: isAr ? 'السعر' : 'Price'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  if (_lines.length > 1)
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        setState(() {
                          final removed = _lines.removeAt(i);
                          removed.dispose();
                        });
                      },
                    ),
                ],
              ),
            );
          }),
          OutlinedButton.icon(
            onPressed: () => setState(
              () => _lines.add(_InvoiceLineCtrls(n: 'Item ${_lines.length + 1}')),
            ),
            icon: const Icon(Icons.add),
            label: Text(isAr ? 'إضافة صنف' : 'Add Item'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _discCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: isAr ? 'الخصم' : 'Discount'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _discMode,
                items: const [
                  DropdownMenuItem(value: '%', child: Text('%')),
                  DropdownMenuItem(value: 'amt', child: Text('Amount')),
                ],
                onChanged: (v) => setState(() => _discMode = v ?? '%'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${isAr ? 'المجموع الفرعي' : 'Subtotal'}: ${money(preview['subtotal'] ?? 0, cur: settings.cur)}'),
                  Text('${isAr ? 'الضريبة' : 'Tax'}: ${money(preview['tax'] ?? 0, cur: settings.cur)}'),
                  const SizedBox(height: 4),
                  Text(
                    '${isAr ? 'الإجمالي' : 'Total'}: ${money(preview['total'] ?? 0, cur: settings.cur)}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () async {
                    await ref.read(invoicesProvider.notifier).add(
                          customer: _custCtrl.text.trim().isEmpty ? 'Cash Customer' : _custCtrl.text.trim(),
                          items: items,
                          discVal: d,
                          discMode: _discMode,
                          taxRate: settings.taxRate,
                        );
                  },
                  child: Text(isAr ? 'حفظ الفاتورة' : 'Save Invoice'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final cust = _custCtrl.text.trim().isEmpty ? 'Cash Customer' : _custCtrl.text.trim();
                    await ref.read(invoicesProvider.notifier).add(
                          customer: cust,
                          items: items,
                          discVal: d,
                          discMode: _discMode,
                          taxRate: settings.taxRate,
                        );
                    final sub = (preview['subtotal'] ?? 0).toDouble();
                    final tax = (preview['tax'] ?? 0).toDouble();
                    final tot = (preview['total'] ?? 0).toDouble();
                    if (tot > 0) {
                      final lines = <JournalLine>[
                        JournalLine(code: '1010', debit: Decimal.parse(tot.toStringAsFixed(2)), credit: Decimal.zero),
                        JournalLine(code: '4010', debit: Decimal.zero, credit: Decimal.parse((tot - tax).toStringAsFixed(2))),
                        if (tax > 0)
                          JournalLine(code: '2300', debit: Decimal.zero, credit: Decimal.parse(tax.toStringAsFixed(2))),
                      ];
                      final books = ref.read(booksProvider).valueOrNull;
                      if (books == null) return;
                      final entry = books.validateEntry(
                            DateTime.now().toIso8601String().substring(0, 10),
                            'Invoice: $cust (Sub ${sub.toStringAsFixed(2)})',
                            lines.map((l) => [l.code, l.debit.toDouble(), l.credit.toDouble()]).toList(),
                          );
                      await ref.read(booksProvider.notifier).postEntry(entry);
                      final err = null;
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              err ?? (isAr ? 'تم حفظ الفاتورة وترحيلها لليومية' : 'Invoice saved & posted to journal'),
                            ),
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.post_add, size: 18),
                  label: Text(isAr ? 'حفظ وترحيل' : 'Save & Post'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...invoices.map(
            (inv) => ListTile(
              title: Text('${inv['customer']} · ${money((inv['total'] as num).toDouble(), cur: settings.cur)}'),
              subtitle: Text('${inv['created_at']}'),
            ),
          ),
        ],
      ),
    );
  }
}

class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  final _partyCtrl = TextEditingController();
  final _amtCtrl = TextEditingController();
  String _kind = 'receivable';

  @override
  void dispose() {
    _partyCtrl.dispose();
    _amtCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final debts = ref.watch(debtsProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final summary = calcDebtsSummary(debts);

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'الذمم والديون' : 'Debts & Parties'),
        actions: [
          IconButton(
            tooltip: 'Excel (.xlsx)',
            icon: const Icon(Icons.table_view_outlined),
            onPressed: () {
              final rows = <List<dynamic>>[
                ['TABLE_HEADER', ['Party', 'Kind', 'Amount', 'Date']],
                ...debts.map((d) => ['TABLE_ROW', [d['party'], d['kind'], d['amount'], d['created_at']]]),
              ];
              BayanExportService.shareReportXlsx(
                title: isAr ? 'الذمم والديون' : 'Debts & Parties',
                companyName: settings.companyName,
                companyTaxId: settings.companyTaxId,
                rows: rows,
                filename: 'bayan_debts.xlsx',
              );
            },
          ),
          IconButton(
            tooltip: 'PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () {
              final rows = <List<dynamic>>[
                [isAr ? 'لنا' : 'Receivable', money(summary.totalReceivable, cur: settings.cur)],
                [isAr ? 'علينا' : 'Payable', money(summary.totalPayable, cur: settings.cur)],
                [isAr ? 'الصافي' : 'Net', money(summary.net, cur: settings.cur), true],
                ['TABLE_HEADER', ['Party', 'Kind', 'Amount', 'Date']],
                ...debts.map((d) => ['TABLE_ROW', [d['party'], d['kind'], d['amount'], d['created_at']]]),
              ];
              BayanExportService.shareReportPdf(
                title: isAr ? 'تقرير الذمم والديون' : 'Debts & Parties Report',
                companyName: settings.companyName,
                companyTaxId: settings.companyTaxId,
                rows: rows,
                filename: 'bayan_debts.pdf',
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Text(isAr ? 'لنا' : 'Receivable'),
                      Text(money(summary.totalReceivable, cur: settings.cur), style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  Column(
                    children: [
                      Text(isAr ? 'علينا' : 'Payable'),
                      Text(money(summary.totalPayable, cur: settings.cur), style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  Column(
                    children: [
                      Text(isAr ? 'الصافي' : 'Net'),
                      Text(money(summary.net, cur: settings.cur), style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _partyCtrl,
            decoration: InputDecoration(labelText: isAr ? 'العميل / المورد' : 'Party'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _kind,
                  items: [
                    DropdownMenuItem(value: 'receivable', child: Text(isAr ? 'لنا (مدين)' : 'Receivable')),
                    DropdownMenuItem(value: 'collect', child: Text(isAr ? 'تحصيل' : 'Collect')),
                    DropdownMenuItem(value: 'payable', child: Text(isAr ? 'علينا (دائن)' : 'Payable')),
                    DropdownMenuItem(value: 'pay', child: Text(isAr ? 'سداد' : 'Pay')),
                  ],
                  onChanged: (v) => setState(() => _kind = v ?? 'receivable'),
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
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(a2e(_amtCtrl.text).replaceAll(',', '').trim());
              if (amt == null || amt <= 0) return;
              await ref.read(debtsProvider.notifier).add(
                    party: _partyCtrl.text.trim().isEmpty ? '?' : _partyCtrl.text.trim(),
                    kind: _kind,
                    amount: amt,
                  );
              _amtCtrl.clear();
            },
            child: Text(isAr ? 'إضافة حركة' : 'Add Entry'),
          ),
          const SizedBox(height: 12),
          ...debts.map(
            (d) => ListTile(
              title: Text('${d['party']} · ${d['kind']}'),
              subtitle: Text('${d['created_at']} · ${money((d['amount'] as num).toDouble(), cur: settings.cur)}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  final id = d['id'] as int?;
                  if (id != null) ref.read(debtsProvider.notifier).remove(id);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BankNoticesScreen extends ConsumerStatefulWidget {
  const BankNoticesScreen({super.key});

  @override
  ConsumerState<BankNoticesScreen> createState() => _BankNoticesScreenState();
}

class _BankNoticesScreenState extends ConsumerState<BankNoticesScreen> {
  final _ctrl = TextEditingController();
  String _err = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _postToJournal(Map<String, dynamic> n, bool isAr) async {
    final books = ref.read(booksProvider).valueOrNull;
    if (books == null) return;
    final amt = (n['amount'] as num).toDouble();
    final isIn = n['direction'] == 'in';
    final acctCode = (n['acct_code'] as String?) ?? (isIn ? '4010' : '5150');
    final lines = isIn
        ? [
            ['1020', amt, 0.0],
            [acctCode, 0.0, amt],
          ]
        : [
            [acctCode, amt, 0.0],
            ['1020', 0.0, amt],
          ];
    final entry = books.validateEntry(
      (n['date'] as String?) ?? DateTime.now().toIso8601String().substring(0, 10),
      '${n['platform']} ${n['ref'] ?? ''}'.trim(),
      lines,
    );
    await ref.read(booksProvider.notifier).postEntry(entry);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isAr ? 'تم ترحيل القيد #${entry.id}' : 'Posted Entry #${entry.id}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final notices = ref.watch(bankNoticesProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final summary = summarizeBankNotices(notices);

    return Scaffold(
      appBar: AppBar(title: Text(isAr ? 'محلل إشعارات البنوك' : 'Bank Notice Analyzer')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(
            controller: _ctrl,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: isAr ? 'الصق نص إشعار بنكك / كاشي / فوري' : 'Paste bank SMS / notification',
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () async {
              try {
                await ref.read(bankNoticesProvider.notifier).analyzeAndSave(_ctrl.text);
                _ctrl.clear();
                setState(() => _err = '');
              } on CalcException catch (e) {
                setState(() => _err = e.message);
              }
            },
            child: Text(isAr ? 'تحليل وحفظ' : 'Analyze & Save'),
          ),
          if (_err.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_err, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '${isAr ? 'الوارد' : 'In'}: ${numf((summary['total_in'] as num).toDouble())} | '
                '${isAr ? 'الصادر' : 'Out'}: ${numf((summary['total_out'] as num).toDouble())} | '
                '${isAr ? 'الصافي' : 'Net'}: ${numf((summary['net'] as num).toDouble())}',
              ),
            ),
          ),
          const SizedBox(height: 10),
          ...notices.map(
            (n) => Card(
              child: ListTile(
                leading: Icon(
                  n['direction'] == 'in' ? Icons.arrow_downward : Icons.arrow_upward,
                  color: n['direction'] == 'in' ? Colors.green : Colors.redAccent,
                ),
                title: Text('${n['platform']} · ${numf((n['amount'] as num).toDouble())}'),
                subtitle: Text('${n['acct_code']} ${n['acct_name']} · ${n['date']}'),
                trailing: IconButton(
                  tooltip: isAr ? 'ترحيل لقيد يومية' : 'Post to Journal',
                  icon: const Icon(Icons.post_add),
                  onPressed: () => _postToJournal(n, isAr),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
