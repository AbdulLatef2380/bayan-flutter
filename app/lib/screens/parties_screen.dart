import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import '../services/export_service.dart';
import '../theme/bayan_theme.dart';

Future<Party?> showPartyFormDialog(
  BuildContext context,
  WidgetRef ref,
  bool isAr, {
  Party? existing,
  String defaultKind = 'customer',
}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
  final emailCtrl = TextEditingController(text: existing?.email ?? '');
  final taxCtrl = TextEditingController(text: existing?.taxId ?? '');
  final addrCtrl = TextEditingController(text: existing?.address ?? '');
  final openCtrl = TextEditingController(
    text: existing != null && existing.openingBalance != Decimal.zero
        ? existing.openingBalance.toString()
        : '',
  );
  final notesCtrl = TextEditingController(text: existing?.notes ?? '');
  var kind = existing?.kind ?? defaultKind;
  var acctCode = existing?.accountCode ?? (kind == 'supplier' ? '2010' : '1100');

  Party? saved;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (c, setSt) => AlertDialog(
        title: Text(
          existing == null
              ? (isAr ? 'إضافة عميل / مورد' : 'New Customer / Supplier')
              : (isAr ? 'تعديل بطاقة الطرف' : 'Edit Party Card'),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(labelText: isAr ? 'الاسم *' : 'Name *'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: kind,
                decoration: InputDecoration(labelText: isAr ? 'النوع' : 'Type'),
                items: [
                  DropdownMenuItem(value: 'customer', child: Text(isAr ? 'عميل' : 'Customer')),
                  DropdownMenuItem(value: 'supplier', child: Text(isAr ? 'مورد' : 'Supplier')),
                  DropdownMenuItem(value: 'both', child: Text(isAr ? 'عميل ومورد' : 'Both')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setSt(() {
                    kind = v;
                    if (existing == null) {
                      acctCode = v == 'supplier' ? '2010' : '1100';
                    }
                  });
                },
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: acctCode,
                decoration: InputDecoration(labelText: isAr ? 'حساب الأستاذ المرتبط' : 'Linked GL Account'),
                items: const [
                  DropdownMenuItem(value: '1100', child: Text('1100 · Accounts Receivable (العملاء)')),
                  DropdownMenuItem(value: '2010', child: Text('2010 · Accounts Payable (الموردون)')),
                ],
                onChanged: (v) {
                  if (v != null) setSt(() => acctCode = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: isAr ? 'الهاتف' : 'Phone'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: isAr ? 'البريد الإلكتروني' : 'Email'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: taxCtrl,
                decoration: InputDecoration(labelText: isAr ? 'الرقم الضريبي' : 'Tax ID'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: addrCtrl,
                decoration: InputDecoration(labelText: isAr ? 'العنوان' : 'Address'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: openCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                decoration: InputDecoration(labelText: isAr ? 'الرصيد الافتتاحي' : 'Opening Balance'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: notesCtrl,
                decoration: InputDecoration(labelText: isAr ? 'ملاحظات' : 'Notes'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final open = double.tryParse(a2e(openCtrl.text).replaceAll(',', '').trim()) ?? 0.0;
              final id = await ref.read(partiesProvider.notifier).save(
                    id: existing?.id,
                    name: name,
                    kind: kind,
                    phone: phoneCtrl.text.trim(),
                    email: emailCtrl.text.trim(),
                    taxId: taxCtrl.text.trim(),
                    address: addrCtrl.text.trim(),
                    accountCode: acctCode,
                    openingBalance: open,
                    notes: notesCtrl.text.trim(),
                  );
              await ref.read(debtsProvider.notifier).reload();
              await ref.read(invoicesProvider.notifier).reload();
              final list = ref.read(partiesProvider);
              saved = list.where((p) => p.id == id).firstOrNull;
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(isAr ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    ),
  );

  nameCtrl.dispose();
  phoneCtrl.dispose();
  emailCtrl.dispose();
  taxCtrl.dispose();
  addrCtrl.dispose();
  openCtrl.dispose();
  notesCtrl.dispose();
  return saved;
}

class PartiesScreen extends ConsumerStatefulWidget {
  const PartiesScreen({super.key});

  @override
  ConsumerState<PartiesScreen> createState() => _PartiesScreenState();
}

class _PartiesScreenState extends ConsumerState<PartiesScreen> {
  String _query = '';
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final parties = ref.watch(partiesProvider);
    final invoices = ref.watch(invoicesProvider);
    final debts = ref.watch(debtsProvider);
    final vouchers = ref.watch(vouchersProvider);
    final books = ref.watch(booksProvider).valueOrNull;
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final theme = Theme.of(context);
    final sem = BayanSemanticColors.of(context);

    final recon = books == null
        ? null
        : reconcilePartiesWithGl(
            parties: parties,
            invoices: invoices,
            debts: debts,
            vouchers: vouchers,
            books: books,
          );

    final q = _query.trim().toLowerCase();
    final filtered = parties.where((p) {
      if (_filter != 'all' && p.kind != _filter) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) || p.phone.contains(q) || p.taxId.contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'العملاء والموردون' : 'Customers & Suppliers'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showPartyFormDialog(context, ref, isAr),
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: Text(isAr ? 'طرف جديد' : 'New Party'),
      ),
      body: Column(
        children: [
          if (recon != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAr ? 'مطابقة الأستاذ العام (1100 / 2010)' : 'GL Reconciliation (1100 / 2010)',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              settings.fmtNum(
                                '${isAr ? 'العملاء 1100' : 'AR 1100'}: ${money(recon.subledgerReceivables.toDouble(), cur: settings.cur)} '
                                '(${isAr ? 'الأستاذ' : 'GL'}: ${money(recon.glReceivables.toDouble(), cur: settings.cur)})',
                              ),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: recon.arDiff == Decimal.zero ? sem.success : sem.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              settings.fmtNum(
                                '${isAr ? 'الموردون 2010' : 'AP 2010'}: ${money(recon.subledgerPayables.toDouble(), cur: settings.cur)} '
                                '(${isAr ? 'الأستاذ' : 'GL'}: ${money(recon.glPayables.toDouble(), cur: settings.cur)})',
                              ),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: recon.apDiff == Decimal.zero ? sem.success : sem.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_outlined),
                hintText: isAr ? 'بحث بالاسم أو الهاتف...' : 'Search by name or phone...',
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              children: [
                for (final item in [
                  ('all', isAr ? 'الكل' : 'All'),
                  ('customer', isAr ? 'العملاء' : 'Customers'),
                  ('supplier', isAr ? 'الموردون' : 'Suppliers'),
                  ('both', isAr ? 'مشترك' : 'Both'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(item.$2),
                      selected: _filter == item.$1,
                      onSelected: (_) => setState(() => _filter = item.$1),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      isAr
                          ? 'لا يوجد عملاء أو موردون بعد. أضف أول طرف!'
                          : 'No customers or suppliers yet. Add one!',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 80),
                    itemCount: filtered.length,
                    itemBuilder: (ctx, i) {
                      final p = filtered[i];
                      final st = buildPartyStatement(p, invoices: invoices, debts: debts, vouchers: vouchers);
                      final bal = st.closingBalance.toDouble();
                      final kindText = switch (p.kind) {
                        'supplier' => isAr ? 'مورد' : 'Supplier',
                        'both' => isAr ? 'عميل ومورد' : 'Both',
                        _ => isAr ? 'عميل' : 'Customer',
                      };
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: p.kind == 'supplier'
                                ? theme.colorScheme.secondary.withOpacity(0.18)
                                : theme.colorScheme.primary.withOpacity(0.18),
                            child: Icon(
                              p.kind == 'supplier' ? Icons.local_shipping_outlined : Icons.person_outline,
                              color: p.kind == 'supplier' ? theme.colorScheme.secondary : theme.colorScheme.primary,
                            ),
                          ),
                          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            '$kindText · ${p.accountCode}${p.phone.isNotEmpty ? ' · ${p.phone}' : ''}',
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                settings.fmtNum(money(bal, cur: settings.cur)),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: bal == 0
                                      ? null
                                      : (p.kind == 'supplier' ? Colors.orange : theme.colorScheme.primary),
                                ),
                              ),
                              Text(
                                '${st.movements.length} ${isAr ? 'حركة' : 'tx'}',
                                style: theme.textTheme.labelSmall,
                              ),
                            ],
                          ),
                          onTap: () => context.go('/business/parties/${p.id}'),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class PartyDetailScreen extends ConsumerWidget {
  final int partyId;

  const PartyDetailScreen({super.key, required this.partyId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parties = ref.watch(partiesProvider);
    final party = parties.where((p) => p.id == partyId).firstOrNull;
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;

    if (party == null) {
      return Scaffold(
        appBar: AppBar(title: Text(isAr ? 'بطاقة الطرف' : 'Party Card')),
        body: Center(child: Text(isAr ? 'الطرف غير موجود' : 'Party not found')),
      );
    }

    final invoices = ref.watch(invoicesProvider);
    final debts = ref.watch(debtsProvider);
    final vouchers = ref.watch(vouchersProvider);
    final st = buildPartyStatement(party, invoices: invoices, debts: debts, vouchers: vouchers);

    List<List<dynamic>> buildExportRows() => [
          [isAr ? 'الطرف' : 'Party', party.name],
          [isAr ? 'الحساب المرتبط' : 'GL Account', party.accountCode],
          [isAr ? 'الرصيد الختامي' : 'Closing Balance', money(st.closingBalance.toDouble(), cur: settings.cur), true],
          ['TABLE_HEADER', ['Date', 'Ref', 'Description', 'Debit', 'Credit', 'Balance']],
          ...st.movements.map(
            (m) => [
              'TABLE_ROW',
              [
                m.date,
                '${m.refType}#${m.refId}',
                m.description,
                m.debit.toString(),
                m.credit.toString(),
                m.runningBalance.toString(),
              ],
            ],
          ),
        ];

    return Scaffold(
      appBar: AppBar(
        title: Text(party.name),
        actions: [
          IconButton(
            tooltip: 'Excel (.xlsx)',
            icon: const Icon(Icons.table_view_outlined),
            onPressed: () => BayanExportService.shareReportXlsx(
              title: '${isAr ? 'كشف حساب' : 'Statement'}: ${party.name}',
              companyName: settings.companyName,
              companyTaxId: settings.companyTaxId,
              rows: buildExportRows(),
              filename: 'party_${party.id}_statement.xlsx',
            ),
          ),
          IconButton(
            tooltip: 'PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => BayanExportService.shareReportPdf(
              title: '${isAr ? 'كشف حساب' : 'Statement'}: ${party.name}',
              companyName: settings.companyName,
              companyTaxId: settings.companyTaxId,
              rows: buildExportRows(),
              filename: 'party_${party.id}_statement.pdf',
            ),
          ),
          IconButton(
            tooltip: isAr ? 'تعديل' : 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showPartyFormDialog(context, ref, isAr, existing: party),
          ),
          IconButton(
            tooltip: isAr ? 'حذف' : 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              await ref.read(partiesProvider.notifier).remove(party.id);
              await ref.read(debtsProvider.notifier).reload();
              await ref.read(invoicesProvider.notifier).reload();
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Identity & GL link card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${isAr ? 'حساب الأستاذ' : 'GL Account'}: ${party.accountCode}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        settings.fmtNum(money(st.closingBalance.toDouble(), cur: settings.cur)),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  if (party.phone.isNotEmpty) Text('${isAr ? 'الهاتف' : 'Phone'}: ${party.phone}'),
                  if (party.email.isNotEmpty) Text('${isAr ? 'البريد' : 'Email'}: ${party.email}'),
                  if (party.taxId.isNotEmpty) Text('${isAr ? 'الرقم الضريبي' : 'Tax ID'}: ${party.taxId}'),
                  if (party.address.isNotEmpty) Text('${isAr ? 'العنوان' : 'Address'}: ${party.address}'),
                  if (party.notes.isNotEmpty) Text('${isAr ? 'ملاحظات' : 'Notes'}: ${party.notes}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Aging Breakdown Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAr ? 'أعمار الديون' : 'Aging Breakdown',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _AgingCell('0-30', st.aging.current0to30, settings),
                      _AgingCell('31-60', st.aging.days31to60, settings),
                      _AgingCell('61-90', st.aging.days61to90, settings),
                      _AgingCell('90+', st.aging.days90Plus, settings),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Statement movements
          Text(
            isAr ? 'كشف الحساب (${st.movements.length})' : 'Statement of Account (${st.movements.length})',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 6),
          if (st.movements.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text(isAr ? 'لا توجد حركات مسجلة لهذا الطرف' : 'No movements yet'),
                ),
              ),
            )
          else
            ...st.movements.map(
              (m) => Card(
                child: ListTile(
                  title: Text(m.description),
                  subtitle: Text(
                    settings.fmtNum(
                      '${settings.fmtDate(m.date)} · Dr ${m.debit} / Cr ${m.credit}',
                    ),
                  ),
                  trailing: Text(
                    settings.fmtNum(money(m.runningBalance.toDouble(), cur: settings.cur)),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AgingCell extends StatelessWidget {
  final String label;
  final Decimal amount;
  final SettingsState settings;

  const _AgingCell(this.label, this.amount, this.settings);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 4),
        Text(
          settings.fmtNum(money(amount.toDouble(), cur: settings.cur)),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        ),
      ],
    );
  }
}
