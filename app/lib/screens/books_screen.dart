import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../providers/app_providers.dart';
import '../services/export_service.dart';
import '../widgets/rows_result_view.dart';
import 'command_palette_and_help.dart';

class BooksHubScreen extends ConsumerWidget {
  const BooksHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final booksAsync = ref.watch(booksProvider);
    final debts = ref.watch(debtsProvider);
    final theme = Theme.of(context);

    final items = [
      ('/books/journal-entry', Icons.post_add, isAr ? 'قيد يومية' : 'Journal entry'),
      ('/books/journal', Icons.menu_book, isAr ? 'دفتر اليومية' : 'Journal book'),
      ('/books/ledger', Icons.account_balance, isAr ? 'الأستاذ وميزان المراجعة' : 'Ledger & trial balance'),
      ('/books/coa', Icons.folder_open, isAr ? 'دليل الحسابات' : 'Chart of accounts'),
      ('/books/statements', Icons.assessment, isAr ? 'القوائم المالية' : 'Financial statements'),
      ('/books/inventory', Icons.inventory_2_outlined, isAr ? 'تقييم المخزون' : 'Inventory valuation'),
    ];

    final books = booksAsync.valueOrNull;
    final entryCount = books?.entries.length ?? 0;
    final acctCount = books?.accounts.length ?? 0;
    final debtsSum = calcDebtsSummary(debts);
    final netDebts = debtsSum.net;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: [
            Flexible(
              child: Text(
                isAr ? 'الدفاتر' : 'Books',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => context.go('/calc'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondary.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: theme.colorScheme.secondary.withOpacity(0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.calculate_outlined, size: 14, color: theme.colorScheme.secondary),
                    const SizedBox(width: 4),
                    Text(
                      isAr ? 'الحاسبة' : 'Calculator',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isAr ? 'الأوامر والبحث' : 'Command Palette',
            icon: const Icon(Icons.search),
            onPressed: () => showCommandPalette(context, ref),
          ),
          IconButton(
            tooltip: isAr ? 'مركز التصدير' : 'Exports Hub',
            icon: const Icon(Icons.import_export),
            onPressed: () => context.push('/exports-hub'),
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: _KpiTile(
                      label: isAr ? 'القيود' : 'Entries',
                      value: settings.fmtNum('$entryCount'),
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  Expanded(
                    child: _KpiTile(
                      label: isAr ? 'الحسابات' : 'Accounts',
                      value: settings.fmtNum('$acctCount'),
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                  Expanded(
                    child: _KpiTile(
                      label: isAr ? 'صافي الذمم' : 'Net Debts',
                      value: settings.fmtNum(money(netDebts, cur: settings.cur)),
                      color: netDebts >= 0 ? Colors.green : Colors.orange,
                    ),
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
              childAspectRatio: 1.35,
            ),
            itemCount: items.length,
            itemBuilder: (ctx, i) {
              final (route, icon, title) = items[i];
              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => context.go(route),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 32, color: theme.colorScheme.primary),
                        const SizedBox(height: 10),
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

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _KpiTile({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall,
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class JournalEntryScreen extends ConsumerStatefulWidget {
  const JournalEntryScreen({super.key});

  @override
  ConsumerState<JournalEntryScreen> createState() => _JournalEntryScreenState();
}

class _JournalEntryScreenState extends ConsumerState<JournalEntryScreen> {
  final _dateCtrl = TextEditingController(
    text: DateTime.now().toIso8601String().substring(0, 10),
  );
  final _descCtrl = TextEditingController();
  final List<(String?, TextEditingController, TextEditingController)> _lines = [
    ('1010', TextEditingController(), TextEditingController()),
    ('3010', TextEditingController(), TextEditingController()),
  ];
  String _error = '';

  @override
  void dispose() {
    _dateCtrl.dispose();
    _descCtrl.dispose();
    for (final l in _lines) {
      l.$2.dispose();
      l.$3.dispose();
    }
    super.dispose();
  }

  void _applyTemplate(List<String> tpl) {
    setState(() {
      _descCtrl.text = tpl[0];
      _lines[0] = (tpl[1], _lines[0].$2, _lines[0].$3);
      if (_lines.length > 1) {
        _lines[1] = (tpl[2], _lines[1].$2, _lines[1].$3);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final booksAsync = ref.watch(booksProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;

    return Scaffold(
      appBar: AppBar(title: Text(isAr ? 'قيد يومية جديد' : 'New Journal Entry')),
      body: booksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (books) {
          final sorted = books.sortedAccounts();
          if (sorted.isEmpty) {
            return Center(child: Text(isAr ? 'دليل الحسابات فارغ' : 'No accounts available'));
          }
          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              DropdownButtonFormField<List<String>>(
                decoration: InputDecoration(labelText: isAr ? 'قالب جاهز (اختياري)' : 'Template (optional)'),
                items: journalTemplates
                    .map((t) => DropdownMenuItem(value: t, child: Text(t[0])))
                    .toList(),
                onChanged: (tpl) {
                  if (tpl != null) _applyTemplate(tpl);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _dateCtrl,
                decoration: InputDecoration(labelText: isAr ? 'التاريخ (YYYY-MM-DD)' : 'Date'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _descCtrl,
                decoration: InputDecoration(labelText: isAr ? 'البيان' : 'Description'),
              ),
              const SizedBox(height: 14),
              ...List.generate(_lines.length, (i) {
                final line = _lines[i];
                final safeVal = sorted.any((a) => a.code == line.$1)
                    ? line.$1
                    : sorted.first.code;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: safeVal,
                                items: sorted
                                    .map(
                                      (a) => DropdownMenuItem(
                                        value: a.code,
                                        child: Text('${a.code}  ${a.name}'),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  setState(() => _lines[i] = (v, line.$2, line.$3));
                                },
                              ),
                            ),
                            if (_lines.length > 2)
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () {
                                  setState(() {
                                    final removed = _lines.removeAt(i);
                                    removed.$2.dispose();
                                    removed.$3.dispose();
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: line.$2,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(labelText: isAr ? 'مدين' : 'Debit'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: line.$3,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(labelText: isAr ? 'دائن' : 'Credit'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
              OutlinedButton.icon(
                onPressed: () => setState(
                  () => _lines.add((sorted.first.code, TextEditingController(), TextEditingController())),
                ),
                icon: const Icon(Icons.add),
                label: Text(isAr ? 'إضافة سطر' : 'Add line'),
              ),
              if (_error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  try {
                    final raw = _lines.map((l) {
                      final code = sorted.any((a) => a.code == l.$1) ? l.$1 : sorted.first.code;
                      final dr = (parseDecimal(l.$2.text, defaultValue: Decimal.zero) ?? Decimal.zero).toDouble();
                      final cr = (parseDecimal(l.$3.text, defaultValue: Decimal.zero) ?? Decimal.zero).toDouble();
                      return [code, dr, cr];
                    }).toList();
                    final entry = books.validateEntry(_dateCtrl.text, _descCtrl.text, raw);
                    await ref.read(booksProvider.notifier).postEntry(entry);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(isAr ? 'تم ترحيل القيد #${entry.id}' : 'Entry #${entry.id} posted')),
                      );
                      context.pop();
                    }
                  } on CalcException catch (e) {
                    setState(() => _error = e.message);
                  }
                },
                child: Text(isAr ? 'ترحيل القيد' : 'Post Entry'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class JournalBookScreen extends ConsumerStatefulWidget {
  const JournalBookScreen({super.key});

  @override
  ConsumerState<JournalBookScreen> createState() => _JournalBookScreenState();
}

class _JournalBookScreenState extends ConsumerState<JournalBookScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final booksAsync = ref.watch(booksProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'دفتر اليومية' : 'Journal Book'),
        actions: [
          IconButton(
            tooltip: 'Excel (.xlsx)',
            icon: const Icon(Icons.table_view_outlined),
            onPressed: () {
              final books = booksAsync.valueOrNull;
              if (books == null || books.entries.isEmpty) return;
              final rows = <List<dynamic>>[
                ['TABLE_HEADER', ['ID', 'Date', 'Description', 'Account', 'Debit', 'Credit']],
                for (final e in books.entries)
                  for (final l in e.lines)
                    [
                      'TABLE_ROW',
                      [
                        e.id,
                        e.date,
                        e.desc,
                        '${l.code} ${books.accountByCode(l.code)?.name ?? ''}',
                        l.debit.toString(),
                        l.credit.toString(),
                      ],
                    ],
              ];
              BayanExportService.shareReportXlsx(
                title: isAr ? 'دفتر اليومية' : 'Journal Book',
                companyName: settings.companyName,
                companyTaxId: settings.companyTaxId,
                rows: rows,
                filename: 'bayan_journal.xlsx',
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {
              final books = booksAsync.valueOrNull;
              if (books == null || books.entries.isEmpty) return;
              Share.share(books.journalText(), subject: 'Bayan Pro Journal');
            },
          ),
        ],
      ),
      body: booksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (books) {
          if (books.entries.isEmpty) {
            return Center(child: Text(isAr ? 'لا توجد قيود بعد' : 'No journal entries yet'));
          }
          final q = _query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? books.entries
              : books.entries.where((e) {
                  return e.desc.toLowerCase().contains(q) ||
                      e.date.contains(q) ||
                      e.lines.any((l) =>
                          l.code.contains(q) ||
                          (books.accountByCode(l.code)?.name.toLowerCase().contains(q) ?? false));
                }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: isAr ? 'بحث في القيود أو الحسابات...' : 'Search entries or accounts...',
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final e = filtered[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        title: Text('#${settings.fmtNum(e.id.toString())} · ${settings.fmtDate(e.date)} · ${e.desc}'),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: e.lines.map((l) {
                            final acc = books.accountByCode(l.code);
                            final side = l.debit > Decimal.zero
                                ? 'Dr ${numfDecimal(l.debit, 2)}'
                                : 'Cr ${numfDecimal(l.credit, 2)}';
                            return Text(settings.fmtNum('${l.code} ${acc?.name ?? '?'} — $side'));
                          }).toList(),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => ref.read(booksProvider.notifier).deleteEntry(e.id),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class LedgerScreen extends ConsumerStatefulWidget {
  const LedgerScreen({super.key});

  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  String _selectedCode = '*';

  @override
  Widget build(BuildContext context) {
    final booksAsync = ref.watch(booksProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'الأستاذ وميزان المراجعة' : 'Ledger & Trial Balance'),
        actions: [
          IconButton(
            tooltip: 'PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () async {
              final books = booksAsync.valueOrNull;
              if (books == null) return;
              try {
                final rows = books.ledger(_selectedCode, cur: settings.cur);
                await BayanExportService.shareReportPdf(
                  title: 'Ledger / Trial Balance ($_selectedCode)',
                  rows: rows,
                  filename: 'bayan_ledger.pdf',
                );
              } on CalcException {
                // ignore when empty
              }
            },
          ),
          IconButton(
            tooltip: 'CSV',
            icon: const Icon(Icons.table_chart_outlined),
            onPressed: () {
              final books = booksAsync.valueOrNull;
              if (books == null) return;
              try {
                final rows = books.ledger(_selectedCode, cur: settings.cur);
                Share.share(BayanExportService.rowsToCsv(rows), subject: 'bayan_ledger.csv');
              } on CalcException {
                // ignore when empty
              }
            },
          ),
        ],
      ),
      body: booksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (books) {
          final sorted = books.sortedAccounts();
          final safeCode = (_selectedCode == '*' || sorted.any((a) => a.code == _selectedCode))
              ? _selectedCode
              : '*';
          List<List<dynamic>>? rows;
          String? err;
          try {
            rows = books.ledger(safeCode, cur: settings.cur);
          } on CalcException catch (e) {
            err = e.message;
          }

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              DropdownButtonFormField<String>(
                value: safeCode,
                items: [
                  DropdownMenuItem(
                    value: '*',
                    child: Text(isAr ? 'جميع الحسابات (ميزان المراجعة)' : 'All accounts (trial balance)'),
                  ),
                  ...sorted.map(
                    (a) => DropdownMenuItem(value: a.code, child: Text('${a.code}  ${a.name}')),
                  ),
                ],
                onChanged: (v) => setState(() => _selectedCode = v ?? '*'),
              ),
              const SizedBox(height: 14),
              if (err != null)
                Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(err)))
              else if (rows != null)
                RowsResultView(rows: rows),
            ],
          );
        },
      ),
    );
  }
}

class ChartOfAccountsScreen extends ConsumerStatefulWidget {
  const ChartOfAccountsScreen({super.key});

  @override
  ConsumerState<ChartOfAccountsScreen> createState() => _ChartOfAccountsScreenState();
}

class _ChartOfAccountsScreenState extends ConsumerState<ChartOfAccountsScreen> {
  String _query = '';
  String _typeFilter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final booksAsync = ref.watch(booksProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;

    final typeLabels = [
      ('ALL', isAr ? 'الكل' : 'All'),
      ('A', isAr ? 'أصول (A)' : 'Assets (A)'),
      ('L', isAr ? 'التزامات (L)' : 'Liabilities (L)'),
      ('E', isAr ? 'ملكية (E)' : 'Equity (E)'),
      ('R', isAr ? 'إيرادات (R)' : 'Revenue (R)'),
      ('X', isAr ? 'مصروفات (X)' : 'Expenses (X)'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'دليل الحسابات' : 'Chart of Accounts'),
        actions: [
          IconButton(
            tooltip: 'Excel (.xlsx)',
            icon: const Icon(Icons.table_view_outlined),
            onPressed: () {
              final books = booksAsync.valueOrNull;
              if (books == null) return;
              final rows = <List<dynamic>>[
                ['TABLE_HEADER', ['Code', 'Name', 'Type']],
                ...books.sortedAccounts().map((a) => ['TABLE_ROW', [a.code, a.name, a.type]]),
              ];
              BayanExportService.shareReportXlsx(
                title: isAr ? 'دليل الحسابات' : 'Chart of Accounts',
                companyName: settings.companyName,
                companyTaxId: settings.companyTaxId,
                rows: rows,
                filename: 'bayan_coa.xlsx',
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddAccountDialog(context, ref, isAr),
        child: const Icon(Icons.add),
      ),
      body: booksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (books) {
          final q = _query.trim().toLowerCase();
          final sorted = books.sortedAccounts().where((a) {
            if (_typeFilter != 'ALL' && a.type != _typeFilter) return false;
            if (q.isEmpty) return true;
            return a.code.toLowerCase().contains(q) || a.name.toLowerCase().contains(q);
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: isAr ? 'بحث بالرمز أو اسم الحساب...' : 'Search by code or name...',
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  scrollDirection: Axis.horizontal,
                  itemCount: typeLabels.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final (code, lbl) = typeLabels[i];
                    return FilterChip(
                      label: Text(lbl),
                      selected: _typeFilter == code,
                      onSelected: (_) => setState(() => _typeFilter = code),
                    );
                  },
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: sorted.length,
                  itemBuilder: (ctx, i) {
                    final a = sorted[i];
                    return ListTile(
                      leading: CircleAvatar(child: Text(a.type)),
                      title: Text(settings.fmtNum('${a.code} · ${a.name}')),
                      subtitle: Text(accountTypes[a.type] ?? a.type),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          try {
                            await ref.read(booksProvider.notifier).deleteAccount(a.code);
                          } on CalcException catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.message)),
                              );
                            }
                          }
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddAccountDialog(
    BuildContext context,
    WidgetRef ref,
    bool isAr,
  ) async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    var typ = 'A';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (c, setSt) => AlertDialog(
          title: Text(isAr ? 'إضافة حساب جديد' : 'Add Account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(labelText: isAr ? 'اسم الحساب' : 'Account name'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: codeCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: isAr ? 'الرمز (اختياري)' : 'Code (optional)'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: typ,
                items: accountTypes.entries
                    .map((e) => DropdownMenuItem(value: e.key, child: Text('${e.key} - ${e.value}')))
                    .toList(),
                onChanged: (v) => setSt(() => typ = v ?? 'A'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isAr ? 'إلغاء' : 'Cancel')),
            FilledButton(
              onPressed: () async {
                try {
                  await ref.read(booksProvider.notifier).addAccount(
                        nameCtrl.text,
                        typ,
                        code: codeCtrl.text,
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                } on CalcException catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                  }
                }
              },
              child: Text(isAr ? 'إضافة' : 'Add'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    codeCtrl.dispose();
  }
}

class FinancialStatementsScreen extends ConsumerStatefulWidget {
  const FinancialStatementsScreen({super.key});

  @override
  ConsumerState<FinancialStatementsScreen> createState() => _FinancialStatementsScreenState();
}

class _FinancialStatementsScreenState extends ConsumerState<FinancialStatementsScreen> {
  String _which = 'Both';
  String _period = 'All time';

  @override
  Widget build(BuildContext context) {
    final booksAsync = ref.watch(booksProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'القوائم المالية' : 'Financial Statements'),
        actions: [
          IconButton(
            tooltip: 'PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () async {
              final books = booksAsync.valueOrNull;
              if (books == null) return;
              try {
                final rows = books.financialStatements(
                  which: _which,
                  period: _period,
                  cur: settings.cur,
                );
                await BayanExportService.shareReportPdf(
                  title: 'Financial Statements ($_which)',
                  subtitle: _period,
                  rows: rows,
                  filename: 'bayan_statements.pdf',
                );
              } on CalcException {
                // ignore when empty
              }
            },
          ),
          IconButton(
            tooltip: 'CSV',
            icon: const Icon(Icons.table_chart_outlined),
            onPressed: () {
              final books = booksAsync.valueOrNull;
              if (books == null) return;
              try {
                final rows = books.financialStatements(
                  which: _which,
                  period: _period,
                  cur: settings.cur,
                );
                Share.share(BayanExportService.rowsToCsv(rows), subject: 'bayan_statements.csv');
              } on CalcException {
                // ignore when empty
              }
            },
          ),
        ],
      ),
      body: booksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (books) {
          List<List<dynamic>>? rows;
          String? err;
          try {
            rows = books.financialStatements(
              which: _which,
              period: _period,
              cur: settings.cur,
            );
          } on CalcException catch (e) {
            err = e.message;
          }

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _which,
                      items: ['Both', 'Income statement', 'Balance sheet']
                          .map((w) => DropdownMenuItem(value: w, child: Text(w)))
                          .toList(),
                      onChanged: (v) => setState(() => _which = v ?? 'Both'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _period,
                      items: ['All time', 'Current fiscal year']
                          .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                          .toList(),
                      onChanged: (v) => setState(() => _period = v ?? 'All time'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (err != null)
                Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(err)))
              else if (rows != null)
                RowsResultView(rows: rows),
            ],
          );
        },
      ),
    );
  }
}

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  final _ctrl = TextEditingController(text: 'B 100 5\nP 50 6\nS 70 10\nP 40 7\nS 60 10');
  String _sys = 'Perpetual';
  String _method = 'FIFO';
  List<List<dynamic>>? _rows;
  String _err = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _calc() {
    final cur = ref.read(settingsProvider).cur;
    try {
      final res = evalInventory(_ctrl.text, sys: _sys, method: _method, cur: cur);
      setState(() {
        _rows = res;
        _err = '';
      });
    } on CalcException catch (e) {
      setState(() {
        _rows = null;
        _err = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(settingsProvider).isAr;
    return Scaffold(
      appBar: AppBar(title: Text(isAr ? 'تقييم المخزون' : 'Inventory Valuation')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(
            controller: _ctrl,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: isAr ? 'الحركات (B=أول المدة، P=شراء، S=بيع)' : 'Transactions',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _sys,
                  items: ['Perpetual', 'Periodic']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) => setState(() => _sys = v ?? 'Perpetual'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _method,
                  items: invMethods
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) => setState(() => _method = v ?? 'FIFO'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _calc, child: Text(isAr ? 'احسب' : 'Calculate')),
          if (_err.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_err, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (_rows != null) ...[
            const SizedBox(height: 14),
            RowsResultView(rows: _rows!),
          ],
        ],
      ),
    );
  }
}
