import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../providers/app_providers.dart';
import '../services/export_service.dart';
import '../widgets/alerts_center_sheet.dart';
import '../widgets/bayan_ui.dart';
import '../widgets/rows_result_view.dart';
import '../theme/bayan_theme.dart';
import 'command_palette_and_help.dart';

class BooksHubScreen extends ConsumerWidget {
  const BooksHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final booksAsync = ref.watch(booksProvider);
    final debts = ref.watch(debtsProvider);
    final invItems = ref.watch(inventoryItemsProvider);
    final lowStockCount = invItems.where((it) => it.isLowStock).length;
    final companiesState = ref.watch(companiesProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final sem = BayanSemanticColors.of(context);

    final items = [
      (
        '/books/journal-entry',
        Icons.post_add_outlined,
        isAr ? 'قيد يومية' : 'Journal entry',
        isAr ? 'سجّل قيداً مزدوجاً متوازناً' : 'Post a balanced double entry',
        cs.primary,
      ),
      (
        '/books/journal',
        Icons.menu_book_outlined,
        isAr ? 'دفتر اليومية' : 'Journal book',
        isAr ? 'استعرض وعدّل القيود المرحّلة' : 'Review and manage entries',
        cs.secondary,
      ),
      (
        '/books/ledger',
        Icons.account_balance_outlined,
        isAr ? 'الأستاذ وميزان المراجعة' : 'Ledger & trial balance',
        isAr ? 'أرصدة وحركة كل حساب' : 'Balances and movements',
        cs.primary,
      ),
      (
        '/books/coa',
        Icons.folder_open_outlined,
        isAr ? 'دليل الحسابات' : 'Chart of accounts',
        isAr ? 'أضف الحسابات وأكوادها' : 'Manage accounts and codes',
        cs.secondary,
      ),
      (
        '/books/statements',
        Icons.assessment_outlined,
        isAr ? 'القوائم المالية' : 'Financial statements',
        isAr ? 'قائمة الدخل والمركز المالي' : 'Income statement & balance sheet',
        cs.primary,
      ),
      (
        '/books/stock',
        Icons.warehouse_outlined,
        isAr ? 'إدارة المخزون الفعلي' : 'Perpetual Inventory',
        isAr
            ? '${invItems.length} صنف${lowStockCount > 0 ? ' · $lowStockCount نواقص' : ''}'
            : '${invItems.length} items${lowStockCount > 0 ? ' · $lowStockCount low' : ''}',
        cs.primary,
      ),
      (
        '/books/inventory',
        Icons.inventory_2_outlined,
        isAr ? 'تقييم المخزون' : 'Inventory valuation',
        isAr ? 'FIFO و LIFO والمتوسط المرجح' : 'FIFO, LIFO, weighted average',
        cs.secondary,
      ),
      (
        '/books/periods',
        Icons.lock_clock_outlined,
        isAr ? 'الفترات المالية والإقفال' : 'Fiscal Periods & Closing',
        isAr ? 'إقفال الفترات وترحيل الأرصدة' : 'Lock periods, closing & rollover',
        cs.primary,
      ),
      (
        '/books/audit',
        Icons.verified_user_outlined,
        isAr ? 'سجل التدقيق والصلاحيات' : 'Audit Log & Roles',
        isAr ? 'من عدّل ماذا ومتى والأدوار' : 'Audit trail & user permissions',
        cs.secondary,
      ),
      (
        '/books/assets',
        Icons.precision_manufacturing_outlined,
        isAr ? 'الأصول الثابتة والإهلاك' : 'Fixed Assets & Depreciation',
        isAr ? 'سجل الأصول وإهلاك شهري تلقائي' : 'Asset register & monthly depreciation',
        cs.primary,
      ),
      (
        '/books/budgets',
        Icons.track_changes_outlined,
        isAr ? 'الموازنات والرقابة' : 'Budgets vs Actuals',
        isAr ? 'مقارنة المخطط بالفعلي وتنبيه التجاوز' : 'Planned vs actual with alerts',
        cs.secondary,
      ),
      (
        '/books/recurring',
        Icons.repeat_outlined,
        isAr ? 'القيود الدورية والمستحقات' : 'Recurring & Accruals',
        isAr ? 'قيود متكررة وتسويات المقدم والمستحق' : 'Auto-repeating & period accruals',
        cs.primary,
      ),
    ];

    final books = booksAsync.valueOrNull;
    final entryCount = books?.entries.length ?? 0;
    final acctCount = books?.accounts.length ?? 0;
    final debtsSum = calcDebtsSummary(debts);
    final netDebts = debtsSum.net;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: Row(
          children: [
            Flexible(
              child: Text(
                isAr ? 'الدفاتر' : 'Books',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 8),
            PillButton(
              label: isAr ? 'الحاسبة' : 'Calculator',
              icon: Icons.calculate_outlined,
              color: cs.secondary,
              onTap: () => context.go('/calc'),
            ),
          ],
        ),
        actions: [
          Builder(builder: (ctx) {
            final alertCount = collectActiveAlerts(ref, isAr: isAr).length;
            return IconButton(
              tooltip: isAr ? 'التنبيهات والمهام' : 'Alerts Center',
              icon: Badge(
                isLabelVisible: alertCount > 0,
                label: Text('$alertCount'),
                child: const Icon(Icons.notifications_outlined),
              ),
              onPressed: () => showAlertsCenterSheet(context, ref, isAr: isAr),
            );
          }),
          IconButton(
            tooltip: isAr ? 'مركز المعالجة الذكية (محلي 100%)' : 'Smart Processing Hub',
            icon: const Icon(Icons.auto_awesome_outlined),
            onPressed: () => context.go('/business/ai'),
          ),
          IconButton(
            tooltip: isAr ? 'الأوامر والبحث (Ctrl+K)' : 'Command Palette (Ctrl+K)',
            icon: const Icon(Icons.search_outlined),
            onPressed: () => showCommandPalette(context, ref),
          ),
          IconButton(
            tooltip: isAr ? 'مركز التصدير' : 'Exports Hub',
            icon: const Icon(Icons.import_export_outlined),
            onPressed: () => context.push('/exports-hub'),
          ),
          IconButton(
            tooltip: isAr ? 'الإعدادات' : 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => context.go('/books/journal-entry'),
        icon: const Icon(Icons.add_outlined),
        label: Text(isAr ? 'قيد جديد' : 'New entry'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 96),
            children: [
              FadeSlideIn(
                child: HeroCard(
                  icon: Icons.auto_stories_outlined,
                  title: isAr ? 'دفاترك المحاسبية' : 'Your accounting books',
                  subtitle: isAr
                      ? 'قيد مزدوج دقيق وتقارير جاهزة في ثوانٍ'
                      : 'Precise double-entry and instant reports',
                  stats: [
                    HeroStat(isAr ? 'القيود' : 'Entries', settings.fmtNum('$entryCount')),
                    HeroStat(isAr ? 'الحسابات' : 'Accounts', settings.fmtNum('$acctCount')),
                    HeroStat(
                      isAr ? 'صافي الذمم' : 'Net Debts',
                      settings.fmtNum(money(netDebts, cur: settings.cur)),
                    ),
                  ],
                ),
              ),
              if (companiesState.companies.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ActionChip(
                      avatar: const Icon(Icons.apartment_outlined, size: 16),
                      label: Text('${companiesState.active.name} · ${settings.cur}'),
                      onPressed: () => context.push('/settings'),
                    ),
                  ),
                ),
              if (lowStockCount > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Card(
                    color: sem.warning.withValues(alpha: 0.14),
                    child: ListTile(
                      leading: Icon(Icons.warning_amber_outlined, color: sem.warning),
                      title: Text(
                        isAr
                            ? 'تنبيه مخزون: $lowStockCount صنف عند أو تحت الحد الأدنى'
                            : 'Stock Alert: $lowStockCount item(s) at or below minimum',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      trailing: const Icon(Icons.chevron_right_outlined),
                      onTap: () => context.go('/books/stock'),
                    ),
                  ),
                ),
              SectionLabel(isAr ? 'أقسام الدفاتر' : 'Books sections'),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 300,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: FeatureTile.extentFor(context),
                ),
                itemCount: items.length,
                itemBuilder: (ctx, i) {
                  final (route, icon, title, sub, color) = items[i];
                  return FeatureTile(
                    index: i,
                    icon: icon,
                    title: title,
                    subtitle: sub,
                    accent: color,
                    onTap: () => context.go(route),
                  );
                },
              ),
            ],
          ),
        ),
      ),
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
  final _ccCtrl = TextEditingController();
  final _fxRateCtrl = TextEditingController(text: '1.0');
  String _entryCurrency = '';
  int? _attachedReceiptId;
  final List<(String?, TextEditingController, TextEditingController)> _lines = [
    ('1010', TextEditingController(), TextEditingController()),
    ('3010', TextEditingController(), TextEditingController()),
  ];
  String _error = '';

  @override
  void dispose() {
    _dateCtrl.dispose();
    _descCtrl.dispose();
    _ccCtrl.dispose();
    _fxRateCtrl.dispose();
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
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: (isAr
                        ? ['إيجار', 'رواتب', 'كهرباء', 'مبيعات نقدية', 'تحويل بنكك']
                        : ['Rent', 'Salaries', 'Electricity', 'Cash sales', 'Bank transfer'])
                    .map(
                      (kw) => ActionChip(
                        label: Text(kw, style: const TextStyle(fontSize: 12)),
                        onPressed: () {
                          _descCtrl.text = kw;
                          setState(() {});
                        },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _descCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: isAr ? 'البيان' : 'Description'),
              ),
              Builder(builder: (context) {
                final draft = BayanSmartAiEngine.parseNaturalLanguageEntry(
                  _descCtrl.text,
                  sorted,
                  books: books,
                  profile: settings.aiProfile,
                );
                if (draft != null) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: ActionChip(
                        avatar: Icon(
                          draft.learnedFromHistory ? Icons.psychology_outlined : Icons.auto_awesome_outlined,
                          size: 16,
                        ),
                        label: Text(
                          isAr
                              ? 'تعبئة ذكية: ${draft.debitCode} ← ${draft.creditCode}${draft.amount > 0 ? ' (${draft.amount.toStringAsFixed(0)})' : ''} · ${_aiConfidenceLabel(draft.confidenceLabel, true)}${draft.needsReview ? ' · راجع: ${draft.uncertainFields.join('، ')}' : ''}'
                              : 'AI Fill: Dr ${draft.debitCode} / Cr ${draft.creditCode}${draft.amount > 0 ? ' (${draft.amount.toStringAsFixed(0)})' : ''} · ${_aiConfidenceLabel(draft.confidenceLabel, false)}${draft.needsReview ? ' · review: ${draft.uncertainFields.join(', ')}' : ''}',
                        ),
                        onPressed: () {
                          setState(() {
                            _lines[0] = (draft.debitCode, _lines[0].$2, _lines[0].$3);
                            if (_lines.length > 1) {
                              _lines[1] = (draft.creditCode, _lines[1].$2, _lines[1].$3);
                            }
                            if (draft.amount > 0) {
                              final amtStr = draft.amount.toStringAsFixed(2);
                              _lines[0].$2.text = amtStr;
                              _lines[0].$3.clear();
                              if (_lines.length > 1) {
                                _lines[1].$2.clear();
                                _lines[1].$3.text = amtStr;
                              }
                            }
                          });
                        },
                      ),
                    ),
                  );
                }
                final suggestion = BayanSmartAiEngine.suggestAccountForDescription(
                  _descCtrl.text,
                  sorted,
                  books: books,
                  profile: settings.aiProfile,
                );
                if (suggestion == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ActionChip(
                      avatar: const Icon(Icons.auto_awesome_outlined, size: 16),
                      label: Text(
                        isAr
                            ? 'اقتراح ذكي: ${suggestion.code} ${suggestion.name} (${_aiConfidenceLabel(suggestion.confidenceLabel, true)})'
                            : 'AI Suggest: ${suggestion.code} ${suggestion.name} (${_aiConfidenceLabel(suggestion.confidenceLabel, false)})',
                      ),
                      onPressed: () {
                        setState(() {
                          _lines[0] = (suggestion.code, _lines[0].$2, _lines[0].$3);
                        });
                      },
                    ),
                  ),
                );
              }),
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
                                onChanged: (_) => setState(() {}),
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(labelText: isAr ? 'مدين' : 'Debit'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: line.$3,
                                onChanged: (_) => setState(() {}),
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
              Builder(builder: (context) {
                var totalDr = 0.0;
                var totalCr = 0.0;
                for (final l in _lines) {
                  totalDr += double.tryParse(l.$2.text.trim()) ?? 0.0;
                  totalCr += double.tryParse(l.$3.text.trim()) ?? 0.0;
                }
                final diff = (totalDr - totalCr).abs();
                final balanced = diff < 0.005 && totalDr > 0;
                final cs = Theme.of(context).colorScheme;
                final sem = BayanSemanticColors.of(context);
                return Card(
                  color: balanced
                      ? sem.success.withOpacity(0.10)
                      : (diff > 0.005 ? cs.errorContainer.withOpacity(0.35) : cs.surfaceContainerHighest),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Icon(
                          balanced ? Icons.check_circle_outline : Icons.balance_outlined,
                          size: 18,
                          color: balanced ? sem.success : cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isAr
                                ? 'المدين: ${totalDr.toStringAsFixed(2)} | الدائن: ${totalCr.toStringAsFixed(2)} ${balanced ? '· متوازن ✓' : (diff > 0 ? '· الفرق: ${diff.toStringAsFixed(2)}' : '')}'
                                : 'Dr: ${totalDr.toStringAsFixed(2)} | Cr: ${totalCr.toStringAsFixed(2)} ${balanced ? '· Balanced ✓' : (diff > 0 ? '· Diff: ${diff.toStringAsFixed(2)}' : '')}',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (!balanced && diff > 0.005 && _lines.length >= 2)
                          TextButton(
                            onPressed: () {
                              setState(() {
                                if (totalDr > totalCr) {
                                  final cur = double.tryParse(_lines.last.$3.text.trim()) ?? 0.0;
                                  _lines.last.$3.text = (cur + diff).toStringAsFixed(2);
                                } else {
                                  final cur = double.tryParse(_lines.last.$2.text.trim()) ?? 0.0;
                                  _lines.last.$2.text = (cur + diff).toStringAsFixed(2);
                                }
                              });
                            },
                            child: Text(isAr ? 'موازنة تلقائية' : 'Auto-balance'),
                          ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: sorted.isEmpty
                    ? null
                    : () => setState(
                          () => _lines.add((sorted.first.code, TextEditingController(), TextEditingController())),
                        ),
                icon: const Icon(Icons.add_outlined),
                label: Text(isAr ? 'إضافة سطر' : 'Add line'),
              ),
              if (_error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ccCtrl,
                      decoration: InputDecoration(
                        labelText: isAr ? 'مركز التكلفة / المشروع (اختياري)' : 'Cost Center / Project',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _entryCurrency,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: isAr ? 'عملة القيد' : 'Currency',
                        isDense: true,
                      ),
                      items: [
                        DropdownMenuItem(value: '', child: Text(isAr ? 'العملة الأساسية (${settings.cur})' : 'Base (${settings.cur})')),
                        ...defaultFxRates.keys.map((c) => DropdownMenuItem(value: c, child: Text(c))),
                      ],
                      onChanged: (v) {
                        setState(() {
                          _entryCurrency = v ?? '';
                          if (_entryCurrency.isEmpty) {
                            _fxRateCtrl.text = '1.0';
                          } else {
                            final r = ref.read(fxRatesProvider)[_entryCurrency] ?? 1.0;
                            _fxRateCtrl.text = r.toString();
                          }
                        });
                      },
                    ),
                  ),
                  if (_entryCurrency.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: _fxRateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: isAr ? 'سعر الصرف' : 'FX Rate', isDense: true),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Builder(builder: (context) {
                final receipts = ref.watch(receiptsProvider);
                if (receipts.isEmpty) return const SizedBox.shrink();
                return DropdownButtonFormField<int?>(
                  value: receipts.any((r) => r['id'] == _attachedReceiptId) ? _attachedReceiptId : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: isAr ? 'ربط مرفق / صورة إيصال بالقيد (اختياري)' : 'Attach Receipt / Document (Optional)',
                    isDense: true,
                    prefixIcon: const Icon(Icons.attach_file_outlined, size: 18),
                  ),
                  items: [
                    DropdownMenuItem<int?>(value: null, child: Text(isAr ? 'بدون مرفق' : 'No attachment')),
                    ...receipts.map((r) => DropdownMenuItem<int?>(
                          value: (r['id'] as num).toInt(),
                          child: Text('#${r['id']} · ${(r['note'] ?? '').toString().isEmpty ? r['file_path'] : r['note']}',
                              overflow: TextOverflow.ellipsis),
                        )),
                  ],
                  onChanged: (v) => setState(() => _attachedReceiptId = v),
                );
              }),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  try {
                    final rate = _entryCurrency.isEmpty
                        ? 1.0
                        : (double.tryParse(a2e(_fxRateCtrl.text).trim()) ?? 1.0);
                    final cc = _ccCtrl.text.trim();
                    final raw = _lines.map((l) {
                      final code = sorted.any((a) => a.code == l.$1) ? l.$1 : sorted.first.code;
                      final drF = (parseDecimal(l.$2.text, defaultValue: Decimal.zero) ?? Decimal.zero).toDouble();
                      final crF = (parseDecimal(l.$3.text, defaultValue: Decimal.zero) ?? Decimal.zero).toDouble();
                      return [code, drF * rate, crF * rate];
                    }).toList();
                    final validated = books.validateEntry(_dateCtrl.text, _descCtrl.text, raw);
                    final richLines = <JournalLine>[];
                    for (var i = 0; i < validated.lines.length; i++) {
                      final vl = validated.lines[i];
                      final drF = (parseDecimal(_lines[i].$2.text, defaultValue: Decimal.zero) ?? Decimal.zero).toDouble();
                      final crF = (parseDecimal(_lines[i].$3.text, defaultValue: Decimal.zero) ?? Decimal.zero).toDouble();
                      richLines.add(JournalLine(
                        code: vl.code,
                        debit: vl.debit,
                        credit: vl.credit,
                        costCenter: cc,
                        currency: _entryCurrency,
                        fxRate: rate,
                        foreignAmount: drF > 0 ? drF : crF,
                      ));
                    }
                    final entry = JournalEntry(
                      id: validated.id,
                      date: validated.date,
                      desc: validated.desc,
                      lines: richLines,
                      currency: _entryCurrency,
                      fxRate: rate,
                    );
                    await ref.read(booksProvider.notifier).postEntry(entry);
                    if (_attachedReceiptId != null) {
                      await ref.read(receiptsProvider.notifier).linkToEntry(_attachedReceiptId!, entry.id);
                    }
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
            icon: const Icon(Icons.share_outlined),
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
          final filtered = LocalSearch.searchEntries(books, _query);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_outlined),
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
                          children: [
                            ...e.lines.map((l) {
                              final acc = books.accountByCode(l.code);
                              final side = l.debit > Decimal.zero
                                  ? 'Dr ${numfDecimal(l.debit, 2)}'
                                  : 'Cr ${numfDecimal(l.credit, 2)}';
                              return Text(settings.fmtNum('${l.code} ${acc?.name ?? '?'} — $side'));
                            }),
                            Builder(builder: (_) {
                              final attCount = ref
                                  .watch(receiptsProvider)
                                  .where((r) => r['entry_id'] == e.id)
                                  .length;
                              if (attCount == 0) return const SizedBox.shrink();
                              return Text(
                                isAr ? '📎 مرفقات مرتبطة: $attCount' : '📎 Attachments: $attCount',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                              );
                            }),
                          ],
                        ),
                        trailing: IconButton(
                          tooltip: isAr ? 'عكس القيد (بدلاً من الحذف)' : 'Reverse Entry',
                          icon: const Icon(Icons.undo_outlined),
                          onPressed: () async {
                            final err = await ref.read(booksProvider.notifier).reverseEntry(e.id);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(err ?? (isAr ? 'تم عكس القيد #${e.id} بقيد مقابل' : 'Entry #${e.id} reversed')),
                                ),
                              );
                            }
                          },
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
        child: const Icon(Icons.add_outlined),
      ),
      body: booksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (books) {
          final sorted = LocalSearch.searchAccounts(books.sortedAccounts(), _query)
              .where((a) => _typeFilter == 'ALL' || a.type == _typeFilter)
              .toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_outlined),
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
          final todayIso = DateTime.now().toIso8601String().substring(0, 10);
          final fyStart = _period == 'Current fiscal year' ? fiscalStartIso(fiscalMonth: settings.fiscalMonth) : '1900-01-01';
          if (_which == 'Cash Flow') {
            final cf = buildCashFlowStatement(books, fromDate: fyStart, toDate: todayIso);
            rows = [
              [isAr ? 'صافي الربح' : 'Net Profit', money(cf.netProfit.toDouble(), cur: settings.cur)],
              [isAr ? 'التغير في رأس المال العامل' : 'Working Capital Change', money(cf.workingCapitalChange.toDouble(), cur: settings.cur)],
              [isAr ? 'التدفق النقدي التشغيلي' : 'Operating Cash Flow', money(cf.operatingCashFlow.toDouble(), cur: settings.cur), true],
              [isAr ? 'التدفق النقدي الاستثماري' : 'Investing Cash Flow', money(cf.investingCashFlow.toDouble(), cur: settings.cur)],
              [isAr ? 'التدفق النقدي التمويلي' : 'Financing Cash Flow', money(cf.financingCashFlow.toDouble(), cur: settings.cur)],
              [isAr ? 'صافي التغير في النقد' : 'Net Cash Change', money(cf.netCashChange.toDouble(), cur: settings.cur)],
              [isAr ? 'النقد الافتتاحي' : 'Opening Cash', money(cf.openingCash.toDouble(), cur: settings.cur)],
              [isAr ? 'النقد الختامي' : 'Closing Cash', money(cf.closingCash.toDouble(), cur: settings.cur), true],
            ];
          } else if (_which == 'Equity Statement') {
            final eq = buildEquityStatement(books, fromDate: fyStart, toDate: todayIso);
            rows = [
              [isAr ? 'حقوق الملكية الافتتاحية' : 'Opening Equity', money(eq.openingEquity.toDouble(), cur: settings.cur)],
              [isAr ? 'إضافات رأس المال' : 'Capital Contributions', money(eq.capitalContributions.toDouble(), cur: settings.cur)],
              [isAr ? 'صافي الدخل' : 'Net Income', money(eq.netIncome.toDouble(), cur: settings.cur)],
              [isAr ? 'المسحوبات' : 'Drawings', money(eq.drawings.toDouble(), cur: settings.cur)],
              [isAr ? 'حقوق الملكية الختامية' : 'Closing Equity', money(eq.closingEquity.toDouble(), cur: settings.cur), true],
            ];
          } else if (_which == 'Comparative Periods') {
            final yr = DateTime.now().year;
            final cmp = buildComparativeIncomeStatement(
              books,
              p1From: '${yr - 1}-01-01',
              p1To: '${yr - 1}-12-31',
              p2From: '$yr-01-01',
              p2To: '$yr-12-31',
            );
            rows = [
              ['TABLE_HEADER', ['Metric', '${yr - 1}', '$yr', 'Variance', '%']],
              ...cmp.map((r) => [
                    'TABLE_ROW',
                    [
                      r.label,
                      r.period1.toString(),
                      r.period2.toString(),
                      r.variance.toString(),
                      '${r.variancePct.toStringAsFixed(1)}%',
                    ],
                  ]),
            ];
          } else if (_which == 'Cost Centers') {
            final ccs = buildCostCenterReport(books, fromDate: fyStart, toDate: todayIso);
            rows = [
              ['TABLE_HEADER', ['Cost Center', 'Revenue', 'Expenses', 'Net Profit']],
              ...ccs.map((c) => [
                    'TABLE_ROW',
                    [c.costCenter, c.revenue.toString(), c.expenses.toString(), c.netProfit.toString()],
                  ]),
            ];
          } else {
            try {
              rows = books.financialStatements(
                which: _which,
                period: _period,
                cur: settings.cur,
              );
            } on CalcException catch (e) {
              err = e.message;
            }
          }

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _which,
                      items: [
                        'Both',
                        'Income statement',
                        'Balance sheet',
                        'Cash Flow',
                        'Equity Statement',
                        'Comparative Periods',
                        'Cost Centers',
                      ].map((w) => DropdownMenuItem(value: w, child: Text(w))).toList(),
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

/// Human-readable, uncalibrated confidence label (never shown as a percentage).
String _aiConfidenceLabel(String label, bool isAr) {
  switch (label) {
    case 'high':
      return isAr ? 'ثقة عالية' : 'High confidence';
    case 'medium':
      return isAr ? 'ثقة متوسطة' : 'Medium confidence';
    default:
      return isAr ? 'ثقة منخفضة' : 'Low confidence';
  }
}
