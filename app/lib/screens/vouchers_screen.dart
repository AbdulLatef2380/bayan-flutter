import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/export_service.dart';
import '../theme/bayan_theme.dart';
import 'parties_screen.dart';

class VouchersScreen extends ConsumerStatefulWidget {
  const VouchersScreen({super.key});

  @override
  ConsumerState<VouchersScreen> createState() => _VouchersScreenState();
}

class _VouchersScreenState extends ConsumerState<VouchersScreen> {
  String _kind = 'receipt'; // 'receipt' | 'payment'
  String _payAccount = '1010'; // '1010' Cash | '1020' Bank
  int? _partyId;
  final _partyCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _filterKind = 'all';

  @override
  void dispose() {
    _partyCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final settings = ref.read(settingsProvider);
    final isAr = settings.isAr;
    final amount =
        double.tryParse(a2e(_amountCtrl.text).replaceAll(',', '').trim()) ?? 0.0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'أدخل مبلغاً أكبر من صفر' : 'Enter an amount greater than 0',
          ),
        ),
      );
      return;
    }

    final parties = ref.read(partiesProvider);
    final linkedParty = _partyId == null
        ? null
        : parties.where((p) => p.id == _partyId).firstOrNull;
    final partyName = linkedParty?.name ??
        (_partyCtrl.text.trim().isEmpty
            ? (isAr ? 'طرف نقدي' : 'Cash Party')
            : _partyCtrl.text.trim());
    final partyGlCode = linkedParty?.accountCode ??
        (_kind == 'payment' ? '2010' : '1100');

    final err = await ref.read(vouchersProvider.notifier).issueVoucher(
          kind: _kind,
          partyId: _partyId,
          partyName: partyName,
          amount: amount,
          cashOrBankCode: _payAccount,
          partyGlCode: partyGlCode,
          note: _noteCtrl.text.trim(),
        );

    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    _amountCtrl.clear();
    _noteCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr
              ? 'تم إصدار السند وترحيله للأستاذ وكشف الطرف'
              : 'Voucher issued & posted to GL and party statement',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vouchers = ref.watch(vouchersProvider);
    final parties = ref.watch(partiesProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final theme = Theme.of(context);
    final sem = BayanSemanticColors.of(context);

    final filtered = vouchers.where((v) {
      if (_filterKind == 'all') return true;
      return (v['kind'] ?? 'receipt') == _filterKind;
    }).toList();

    final totalReceipts = vouchers
        .where((v) => (v['kind'] ?? 'receipt') == 'receipt')
        .fold<double>(0.0, (s, v) => s + ((v['amount'] as num?) ?? 0).toDouble());
    final totalPayments = vouchers
        .where((v) => (v['kind'] ?? 'receipt') == 'payment')
        .fold<double>(0.0, (s, v) => s + ((v['amount'] as num?) ?? 0).toDouble());

    List<List<dynamic>> buildExportRows() => [
          [isAr ? 'إجمالي القبض' : 'Total Receipts', money(totalReceipts, cur: settings.cur)],
          [isAr ? 'إجمالي الصرف' : 'Total Payments', money(totalPayments, cur: settings.cur)],
          ['TABLE_HEADER', ['Date', 'Type', 'Party', 'Account', 'Amount', 'Note']],
          ...filtered.map(
            (v) => [
              'TABLE_ROW',
              [
                (v['created_at'] ?? '').toString(),
                (v['kind'] ?? 'receipt').toString(),
                (v['party_name'] ?? '').toString(),
                (v['pay_account'] ?? '1010').toString(),
                ((v['amount'] as num?) ?? 0).toDouble().toStringAsFixed(2),
                (v['note'] ?? '').toString(),
              ],
            ],
          ),
        ];

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'سندات القبض والصرف' : 'Receipt & Payment Vouchers'),
        actions: [
          IconButton(
            tooltip: 'Excel (.xlsx)',
            icon: const Icon(Icons.table_view_outlined),
            onPressed: () => BayanExportService.shareReportXlsx(
              title: isAr ? 'سجل السندات' : 'Vouchers Register',
              companyName: settings.companyName,
              companyTaxId: settings.companyTaxId,
              rows: buildExportRows(),
              filename: 'bayan_vouchers.xlsx',
            ),
          ),
          IconButton(
            tooltip: 'PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => BayanExportService.shareReportPdf(
              title: isAr ? 'سجل السندات' : 'Vouchers Register',
              companyName: settings.companyName,
              companyTaxId: settings.companyTaxId,
              rows: buildExportRows(),
              filename: 'bayan_vouchers.pdf',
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'receipt',
                        icon: const Icon(Icons.south_west_outlined),
                        label: Text(isAr ? 'سند قبض (من عميل)' : 'Receipt Voucher'),
                      ),
                      ButtonSegment(
                        value: 'payment',
                        icon: const Icon(Icons.north_east_outlined),
                        label: Text(isAr ? 'سند صرف (لمورد)' : 'Payment Voucher'),
                      ),
                    ],
                    selected: {_kind},
                    onSelectionChanged: (s) => setState(() => _kind = s.first),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          value: parties.any((p) => p.id == _partyId) ? _partyId : null,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: isAr ? 'الطرف (عميل / مورد)' : 'Party (Customer / Supplier)',
                          ),
                          items: [
                            DropdownMenuItem<int?>(
                              value: null,
                              child: Text(isAr ? 'طرف مخصص / غير مسجل' : 'Custom / Unlinked'),
                            ),
                            ...parties.map(
                              (p) => DropdownMenuItem<int?>(
                                value: p.id,
                                child: Text('${p.name} (${p.accountCode})', overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ],
                          onChanged: (pid) {
                            setState(() {
                              _partyId = pid;
                              if (pid != null) {
                                final hit = parties.where((p) => p.id == pid).firstOrNull;
                                if (hit != null) _partyCtrl.text = hit.name;
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filledTonal(
                        tooltip: isAr ? 'طرف جديد' : 'New Party',
                        icon: const Icon(Icons.person_add_alt_1_outlined),
                        onPressed: () async {
                          final created = await showPartyFormDialog(
                            context,
                            ref,
                            isAr,
                            defaultKind: _kind == 'payment' ? 'supplier' : 'customer',
                          );
                          if (created != null && mounted) {
                            setState(() {
                              _partyId = created.id;
                              _partyCtrl.text = created.name;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                  if (_partyId == null) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: _partyCtrl,
                      decoration: InputDecoration(
                        labelText: isAr ? 'اسم الطرف' : 'Party Name',
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _payAccount,
                          decoration: InputDecoration(
                            labelText: isAr ? 'حساب الدفع' : 'Cash / Bank',
                          ),
                          items: [
                            DropdownMenuItem(
                              value: '1010',
                              child: Text(isAr ? '1010 · الصندوق (نقد)' : '1010 · Cash'),
                            ),
                            DropdownMenuItem(
                              value: '1020',
                              child: Text(isAr ? '1020 · البنك (تحويل)' : '1020 · Bank'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _payAccount = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: isAr ? 'المبلغ *' : 'Amount *',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'البيان / المرجع' : 'Note / Reference',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text(
                      _kind == 'payment'
                          ? (isAr ? 'إصدار سند صرف وترحيل القيد' : 'Issue Payment Voucher & Post GL')
                          : (isAr ? 'إصدار سند قبض وترحيل القيد' : 'Issue Receipt Voucher & Post GL'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final f in [
                ('all', isAr ? 'الكل' : 'All'),
                ('receipt', isAr ? 'سندات قبض' : 'Receipts'),
                ('payment', isAr ? 'سندات صرف' : 'Payments'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(f.$2),
                    selected: _filterKind == f.$1,
                    onSelected: (_) => setState(() => _filterKind = f.$1),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(isAr ? 'لا توجد سندات مسجلة بعد.' : 'No vouchers issued yet.'),
              ),
            )
          else
            ...filtered.map((v) {
              final isPay = (v['kind'] ?? 'receipt') == 'payment';
              final amt = ((v['amount'] as num?) ?? 0).toDouble();
              final acct = (v['pay_account'] ?? '1010').toString();
              final jeId = v['journal_entry_id'];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: (isPay ? sem.warning : sem.success).withOpacity(0.16),
                    child: Icon(
                      isPay ? Icons.north_east_outlined : Icons.south_west_outlined,
                      color: isPay ? sem.warning : sem.success,
                    ),
                  ),
                  title: Text(
                    '${isPay ? (isAr ? 'سند صرف' : 'Payment') : (isAr ? 'سند قبض' : 'Receipt')} · ${v['party_name']}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${v['created_at']} · $acct${jeId != null ? ' · GL#$jeId' : ''}${(v['note'] ?? '').toString().isNotEmpty ? ' · ${v['note']}' : ''}',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        settings.fmtNum(money(amt, cur: settings.cur)),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isPay ? sem.warning : sem.success,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        onPressed: () =>
                            ref.read(vouchersProvider.notifier).remove((v['id'] as num).toInt()),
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
