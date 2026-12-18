import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../providers/app_providers.dart';
import '../services/export_service.dart';
import '../widgets/bayan_ui.dart';
import '../widgets/rows_result_view.dart';
import 'command_palette_and_help.dart';

class ToolFieldSpec {
  final String key;
  final String labelEn;
  final String labelAr;
  final String type; // 'n', 'txt', 'ch'
  final List<String>? options;
  final String defaultVal;

  const ToolFieldSpec(
    this.key,
    this.labelEn,
    this.labelAr, {
    this.type = 'n',
    this.options,
    this.defaultVal = '',
  });
}

class ToolSpec {
  final String key;
  final String titleEn;
  final String titleAr;
  final IconData icon;
  final List<ToolFieldSpec> fields;

  const ToolSpec(
    this.key,
    this.titleEn,
    this.titleAr,
    this.icon,
    this.fields,
  );
}

const List<ToolSpec> allToolSpecs = [
  ToolSpec('VAT', 'VAT Calculator', 'ضريبة القيمة المضافة', Icons.percent_outlined, [
    ToolFieldSpec('amount', 'Amount', 'المبلغ'),
    ToolFieldSpec('rate', 'VAT %', 'نسبة الضريبة %', defaultVal: '15'),
    ToolFieldSpec('mode', 'Mode', 'الوضع', type: 'ch', options: ['Add VAT', 'Remove VAT']),
  ]),
  ToolSpec('EQ', 'Accounting Equation', 'المعادلة المحاسبية', Icons.balance_outlined, [
    ToolFieldSpec('a', 'Assets', 'الأصول'),
    ToolFieldSpec('l', 'Liabilities', 'الالتزامات'),
    ToolFieldSpec('e', 'Equity', 'حقوق الملكية'),
  ]),
  ToolSpec('TB', 'Trial Balance', 'ميزان المراجعة السريع', Icons.fact_check_outlined, [
    ToolFieldSpec('lines', 'Lines (Name, Dr, Cr)', 'الأسطر (الحساب، مدين، دائن)', type: 'txt', defaultVal: 'Cash, 5000, 0\nCapital, 0, 5000'),
  ]),
  ToolSpec('RATIO', 'Financial Ratios', 'النسب المالية', Icons.pie_chart_outline, [
    ToolFieldSpec('ca', 'Current assets', 'الأصول المتداولة'),
    ToolFieldSpec('cl', 'Current liabilities', 'الالتزامات المتداولة'),
    ToolFieldSpec('inv', 'Inventory', 'المخزون'),
    ToolFieldSpec('tl', 'Total liabilities', 'إجمالي الالتزامات'),
    ToolFieldSpec('eq', 'Equity', 'حقوق الملكية'),
    ToolFieldSpec('rev', 'Revenue', 'الإيرادات'),
    ToolFieldSpec('cogs', 'COGS', 'تكلفة المبيعات'),
    ToolFieldSpec('ni', 'Net income', 'صافي الربح'),
    ToolFieldSpec('ta', 'Total assets', 'إجمالي الأصول'),
  ]),
  ToolSpec('DEP', 'Depreciation', 'الإهلاك', Icons.trending_down_outlined, [
    ToolFieldSpec('cost', 'Asset cost', 'تكلفة الأصل'),
    ToolFieldSpec('salv', 'Salvage value', 'القيمة التخريدية', defaultVal: '0'),
    ToolFieldSpec('life', 'Useful life (years)', 'العمر الإنتاجي (سنوات)', defaultVal: '5'),
    ToolFieldSpec('m', 'Method', 'الطريقة', type: 'ch', options: ['Straight-line', 'Declining balance (2x)', 'Sum-of-years-digits', 'Units of production']),
    ToolFieldSpec('units', 'Units per year (optional)', 'وحدات كل سنة', type: 'txt'),
    ToolFieldSpec('total', 'Total capacity (optional)', 'إجمالي الطاقة'),
  ]),
  ToolSpec('BEP', 'Break-Even Point', 'نقطة التعادل', Icons.show_chart_outlined, [
    ToolFieldSpec('fixed', 'Fixed costs', 'التكاليف الثابتة'),
    ToolFieldSpec('price', 'Selling price / unit', 'سعر بيع الوحدة'),
    ToolFieldSpec('var', 'Variable cost / unit', 'التكلفة المتغيرة / وحدة'),
    ToolFieldSpec('target', 'Target profit (optional)', 'الربح المستهدف'),
    ToolFieldSpec('exp', 'Expected units (optional)', 'الوحدات المتوقعة'),
  ]),
  ToolSpec('MARGIN', 'Margin & Markup', 'الهامش والربحية', Icons.attach_money_outlined, [
    ToolFieldSpec('cost', 'Cost', 'التكلفة'),
    ToolFieldSpec('price', 'Selling price', 'سعر البيع'),
    ToolFieldSpec('target', 'Target margin % (optional)', 'الهامش المستهدف %'),
  ]),
  ToolSpec('DISC', 'Discounts', 'الخصومات', Icons.local_offer_outlined, [
    ToolFieldSpec('price', 'Original price', 'السعر الأصلي'),
    ToolFieldSpec('d1', 'First discount %', 'الخصم الأول %'),
    ToolFieldSpec('d2', 'Second discount % (optional)', 'الخصم الثاني %'),
  ]),
  ToolSpec('PCT', 'Percent Change', 'نسبة التغير', Icons.compare_arrows_outlined, [
    ToolFieldSpec('old', 'Old value', 'القيمة القديمة'),
    ToolFieldSpec('new', 'New value', 'القيمة الجديدة'),
  ]),
  ToolSpec('SI', 'Simple Interest', 'الفائدة البسيطة', Icons.savings_outlined, [
    ToolFieldSpec('p', 'Principal', 'المبلغ الأساسي'),
    ToolFieldSpec('rate', 'Annual rate %', 'المعدل السنوي %'),
    ToolFieldSpec('y', 'Years', 'السنوات'),
  ]),
  ToolSpec('CI', 'Compound Interest', 'الفائدة المركبة', Icons.stacked_line_chart_outlined, [
    ToolFieldSpec('p', 'Principal', 'المبلغ الأساسي'),
    ToolFieldSpec('rate', 'Annual rate %', 'المعدل السنوي %'),
    ToolFieldSpec('y', 'Years', 'السنوات'),
    ToolFieldSpec('n', 'Compounds / year', 'مرات التركيب / سنة', defaultVal: '12'),
  ]),
  ToolSpec('LOAN', 'Loan Amortization', 'جدولة القروض', Icons.account_balance_wallet_outlined, [
    ToolFieldSpec('a', 'Loan amount', 'مبلغ القرض'),
    ToolFieldSpec('rate', 'Annual rate %', 'الفائدة السنوية %'),
    ToolFieldSpec('y', 'Years', 'السنوات'),
    ToolFieldSpec('sched', 'Schedule', 'الجدول', type: 'ch', options: ['Yearly', 'Monthly']),
  ]),
  ToolSpec('TVM', 'Time Value of Money', 'القيمة الزمنية للنقود', Icons.schedule_outlined, [
    ToolFieldSpec('a', 'Lump sum', 'المبلغ'),
    ToolFieldSpec('rate', 'Rate %', 'المعدل %'),
    ToolFieldSpec('n', 'Periods', 'الفترات'),
    ToolFieldSpec('pmt', 'Periodic payment (optional)', 'الدفعة الدورية'),
  ]),
  ToolSpec('NPV', 'NPV & IRR', 'صافي القيمة الحالية', Icons.analytics_outlined, [
    ToolFieldSpec('rate', 'Discount rate %', 'معدل الخصم %'),
    ToolFieldSpec('flows', 'Cash flows (comma-separated)', 'التدفقات النقدية', type: 'txt', defaultVal: '-10000, 3000, 4000, 5000'),
  ]),
  ToolSpec('ZAKAT', 'Zakat Calculator', 'حاسبة الزكاة', Icons.volunteer_activism_outlined, [
    ToolFieldSpec('cash', 'Cash & bank', 'النقد والبنك'),
    ToolFieldSpec('goods', 'Trade goods', 'عروض التجارة'),
    ToolFieldSpec('rec', 'Collectible receivables', 'الديون المرجوة'),
    ToolFieldSpec('debt', 'Short-term debts', 'الديون المستحقة'),
    ToolFieldSpec('gold', 'Gold gram price (optional)', 'سعر جرام الذهب'),
    ToolFieldSpec('rate', 'Rate % (default 2.5)', 'النسبة % (افتراضي 2.5)'),
  ]),
  ToolSpec('INC', 'Quick Income Statement', 'قائمة الدخل السريعة', Icons.receipt_outlined, [
    ToolFieldSpec('rev', 'Revenue', 'الإيرادات'),
    ToolFieldSpec('cogs', 'COGS', 'تكلفة المبيعات', defaultVal: '0'),
    ToolFieldSpec('opex', 'Operating expenses', 'المصروفات التشغيلية', defaultVal: '0'),
    ToolFieldSpec('oinc', 'Other revenue', 'إيرادات أخرى', defaultVal: '0'),
    ToolFieldSpec('oexp', 'Other / tax expenses', 'مصروفات / ضرائب أخرى', defaultVal: '0'),
  ]),
  ToolSpec('PAY', 'Payroll & Gratuity', 'الرواتب ومكافأة نهاية الخدمة', Icons.badge_outlined, [
    ToolFieldSpec('basic', 'Basic salary', 'الراتب الأساسي'),
    ToolFieldSpec('allow', 'Allowances', 'البدلات', defaultVal: '0'),
    ToolFieldSpec('ot', 'Overtime / bonus', 'الإضافي', defaultVal: '0'),
    ToolFieldSpec('ded', 'Insurance / tax %', 'نسبة التأمينات %', defaultVal: '0'),
    ToolFieldSpec('oded', 'Other deductions', 'خصومات أخرى', defaultVal: '0'),
    ToolFieldSpec('yrs', 'Service years (optional)', 'سنوات الخدمة'),
  ]),
  ToolSpec('AGING', 'Receivables Aging', 'أعمار الذمم', Icons.date_range_outlined, [
    ToolFieldSpec('b1', '0-30 days', '0-30 يوم', defaultVal: '0'),
    ToolFieldSpec('b2', '31-60 days', '31-60 يوم', defaultVal: '0'),
    ToolFieldSpec('b3', '61-90 days', '61-90 يوم', defaultVal: '0'),
    ToolFieldSpec('b4', '90+ days', '+90 يوم', defaultVal: '0'),
    ToolFieldSpec('p1', '0-30 provision % (default 1)', 'نسبة مخصص 0-30 %'),
    ToolFieldSpec('p2', '31-60 provision % (default 5)', 'نسبة مخصص 31-60 %'),
    ToolFieldSpec('p3', '61-90 provision % (default 15)', 'نسبة مخصص 61-90 %'),
    ToolFieldSpec('p4', '90+ provision % (default 50)', 'نسبة مخصص +90 %'),
  ]),
  ToolSpec('BANK', 'Bank Reconciliation', 'تسوية البنك', Icons.account_balance_outlined, [
    ToolFieldSpec('bank', 'Bank statement balance', 'رصيد كشف البنك'),
    ToolFieldSpec('dep_tr', 'Deposits in transit', 'إيداعات بالطريق', defaultVal: '0'),
    ToolFieldSpec('out_chk', 'Outstanding checks', 'شيكات لم تصرف', defaultVal: '0'),
    ToolFieldSpec('book', 'Book balance', 'رصيد الدفاتر'),
    ToolFieldSpec('bank_col', 'Bank collections', 'تحصيلات البنك', defaultVal: '0'),
    ToolFieldSpec('bank_fee', 'Bank fees', 'عمولات البنك', defaultVal: '0'),
  ]),
  ToolSpec('CF', 'Cash Flow & Runway', 'التدفق النقدي والسيولة', Icons.water_drop_outlined, [
    ToolFieldSpec('ocf', 'Operating cash flow', 'التدفق التشغيلي'),
    ToolFieldSpec('capex', 'Capital expenditures', 'النفقات الرأسمالية', defaultVal: '0'),
    ToolFieldSpec('ca', 'Current assets', 'الأصول المتداولة', defaultVal: '0'),
    ToolFieldSpec('cl', 'Current liabilities', 'الالتزامات المتداولة', defaultVal: '0'),
    ToolFieldSpec('burn', 'Monthly burn (optional)', 'الحرق الشهري'),
  ]),
  ToolSpec('WORDS', 'Tafqeet (Words)', 'التفقيط (أرقام لكلمات)', Icons.translate_outlined, [
    ToolFieldSpec('num', 'Number', 'الرقم'),
    ToolFieldSpec('cur_w', 'Currency', 'العملة', type: 'ch', options: ['NONE', 'SAR', 'SDG', 'EGP', 'USD', 'EUR', 'AED', 'KWD', 'QAR', 'GBP']),
  ]),
  ToolSpec('ROUND', 'Rounding Helper', 'مساعد التقريب', Icons.exposure_outlined, [
    ToolFieldSpec('num', 'Number', 'الرقم'),
  ]),
];

const Map<String, Set<String>> _toolCategories = {
  'SALES': {'VAT', 'MARGIN', 'DISC', 'AGING'},
  'FIN': {'INC', 'BEP', 'RATIO', 'CF', 'PAY', 'BANK', 'ZAKAT', 'EQ', 'TB'},
  'CAP': {'DEP', 'LOAN', 'SI', 'CI', 'TVM', 'NPV'},
  'UTIL': {'WORDS', 'ROUND', 'PCT'},
};

class ToolsHubScreen extends ConsumerStatefulWidget {
  const ToolsHubScreen({super.key});

  @override
  ConsumerState<ToolsHubScreen> createState() => _ToolsHubScreenState();
}

class _ToolsHubScreenState extends ConsumerState<ToolsHubScreen> {
  String _cat = 'ALL';
  String _query = '';

  String _catKeyFor(String toolKey) {
    for (final e in _toolCategories.entries) {
      if (e.value.contains(toolKey)) return e.key;
    }
    return 'UTIL';
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(settingsProvider).isAr;
    final cs = Theme.of(context).colorScheme;
    final q = _query.trim().toLowerCase();
    final filtered = allToolSpecs.where((t) {
      if (_cat != 'ALL' && !(_toolCategories[_cat]?.contains(t.key) ?? false)) {
        return false;
      }
      if (q.isEmpty) return true;
      return t.titleAr.toLowerCase().contains(q) ||
          t.titleEn.toLowerCase().contains(q) ||
          t.key.toLowerCase().contains(q);
    }).toList();

    final cats = [
      ('ALL', isAr ? 'الكل' : 'All'),
      ('SALES', isAr ? 'المبيعات' : 'Sales'),
      ('FIN', isAr ? 'التقارير' : 'Reports'),
      ('CAP', isAr ? 'الأصول والتمويل' : 'Assets'),
      ('UTIL', isAr ? 'أدوات مساعدة' : 'Utilities'),
    ];

    String catLabel(String key) =>
        cats.firstWhere((c) => c.$1 == key, orElse: () => cats.first).$2;

    final accents = <String, Color>{
      'SALES': cs.primary,
      'FIN': cs.secondary,
      'CAP': Color.lerp(cs.primary, cs.secondary, 0.5) ?? cs.primary,
      'UTIL': Color.lerp(cs.secondary, cs.primary, 0.25) ?? cs.secondary,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isAr
              ? 'الأدوات المالية (${allToolSpecs.length})'
              : 'Financial Tools (${allToolSpecs.length})',
        ),
        actions: [
          IconButton(
            tooltip: isAr ? 'الأوامر والبحث (Ctrl+K)' : 'Command Palette (Ctrl+K)',
            icon: const Icon(Icons.manage_search_outlined),
            onPressed: () => showCommandPalette(context, ref),
          ),
          IconButton(
            tooltip: isAr ? 'الإعدادات' : 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                child: TextField(
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_outlined),
                    hintText: isAr ? 'ابحث عن أداة...' : 'Search tools...',
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              SizedBox(
                height: 46,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  scrollDirection: Axis.horizontal,
                  itemCount: cats.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final (id, label) = cats[i];
                    return ChoiceChip(
                      label: Text(label),
                      selected: _cat == id,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _cat = id),
                    );
                  },
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyState(
                        icon: Icons.search_off_outlined,
                        title: isAr ? 'لا توجد أداة بهذا الاسم' : 'No tool found',
                        message: isAr
                            ? 'جرّب كلمة أخرى أو اختر تصنيفاً مختلفاً.'
                            : 'Try another word or pick a different category.',
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
                        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 300,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          mainAxisExtent: FeatureTile.extentFor(context),
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (ctx, i) {
                          final t = filtered[i];
                          final ck = _catKeyFor(t.key);
                          return FeatureTile(
                            index: i,
                            icon: t.icon,
                            title: isAr ? t.titleAr : t.titleEn,
                            subtitle: catLabel(ck),
                            accent: accents[ck],
                            onTap: () => context.go('/tools/${t.key}'),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ToolRunnerScreen extends ConsumerStatefulWidget {
  final String toolKey;

  const ToolRunnerScreen({super.key, required this.toolKey});

  @override
  ConsumerState<ToolRunnerScreen> createState() => _ToolRunnerScreenState();
}

class _ToolRunnerScreenState extends ConsumerState<ToolRunnerScreen> {
  late final ToolSpec _spec;
  final Map<String, TextEditingController> _ctrls = {};
  final Map<String, String> _choices = {};
  List<List<dynamic>>? _rows;
  String _err = '';

  @override
  void initState() {
    super.initState();
    _spec = allToolSpecs.firstWhere(
      (t) => t.key == widget.toolKey,
      orElse: () => allToolSpecs.first,
    );
    for (final f in _spec.fields) {
      if (f.type == 'ch') {
        _choices[f.key] = f.options!.first;
      } else {
        _ctrls[f.key] = TextEditingController(text: f.defaultVal);
      }
    }
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _run() {
    final cur = ref.read(settingsProvider).cur;
    final inputs = <String, dynamic>{};
    for (final f in _spec.fields) {
      if (f.type == 'ch') {
        inputs[f.key] = _choices[f.key];
      } else if (f.type == 'txt') {
        inputs[f.key] = _ctrls[f.key]!.text;
      } else {
        final raw = a2e(_ctrls[f.key]!.text).replaceAll(',', '').trim();
        inputs[f.key] = raw.isEmpty ? null : double.tryParse(raw);
      }
    }
    try {
      final res = runTool(_spec.key, inputs, cur: cur);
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
      appBar: AppBar(
        title: Text(isAr ? _spec.titleAr : _spec.titleEn),
        actions: [
          if (_rows != null) ...[
            IconButton(
              tooltip: 'Excel (.xlsx)',
              icon: const Icon(Icons.table_view_outlined),
              onPressed: () {
                final s = ref.read(settingsProvider);
                BayanExportService.shareReportXlsx(
                  title: isAr ? _spec.titleAr : _spec.titleEn,
                  companyName: s.companyName,
                  companyTaxId: s.companyTaxId,
                  rows: _rows!,
                  filename: 'bayan_${_spec.key.toLowerCase()}.xlsx',
                );
              },
            ),
            IconButton(
              tooltip: 'PDF',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () {
                final s = ref.read(settingsProvider);
                BayanExportService.shareReportPdf(
                  title: isAr ? _spec.titleAr : _spec.titleEn,
                  companyName: s.companyName,
                  companyTaxId: s.companyTaxId,
                  rows: _rows!,
                  filename: 'bayan_${_spec.key.toLowerCase()}.pdf',
                );
              },
            ),
            IconButton(
              tooltip: 'CSV',
              icon: const Icon(Icons.share_outlined),
              onPressed: () {
                Share.share(
                  BayanExportService.rowsToCsv(_rows!),
                  subject: _spec.titleEn,
                );
              },
            ),
          ],
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          ..._spec.fields.map((f) {
            final label = isAr ? f.labelAr : f.labelEn;
            if (f.type == 'ch') {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DropdownButtonFormField<String>(
                  value: _choices[f.key],
                  decoration: InputDecoration(labelText: label),
                  items: f.options!
                      .map((o) => DropdownMenuItem(value: o, child: Text(o)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _choices[f.key] = v);
                  },
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TextField(
                controller: _ctrls[f.key],
                maxLines: f.type == 'txt' ? 3 : 1,
                keyboardType: f.type == 'n'
                    ? const TextInputType.numberWithOptions(decimal: true, signed: true)
                    : TextInputType.multiline,
                decoration: InputDecoration(labelText: label),
              ),
            );
          }),
          const SizedBox(height: 6),
          FilledButton(onPressed: _run, child: Text(isAr ? 'احسب' : 'Calculate')),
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
