import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import '../widgets/bayan_ui.dart';
import 'tools_screen.dart';

/// Normalizes text for forgiving, language-aware search matching:
/// lowercases Latin text, strips Arabic diacritics (tashkeel) and the
/// tatweel elongation character, and folds the common Arabic letter
/// variants (different hamza carriers, taa marbuta, alef maksura) onto a
/// single canonical form so e.g. "فاتوره" matches "فاتورة" and "اصناف"
/// matches "أصناف" regardless of how the user typed it.
String _normalizeSearchText(String input) {
  final buffer = StringBuffer();
  for (final rune in input.toLowerCase().runes) {
    // Arabic combining diacritics (tashkeel) + tatweel: drop entirely.
    if ((rune >= 0x064B && rune <= 0x0652) ||
        rune == 0x0670 ||
        rune == 0x0640) {
      continue;
    }
    int folded = rune;
    switch (rune) {
      case 0x0623: // أ
      case 0x0625: // إ
      case 0x0622: // آ
      case 0x0671: // ٱ
        folded = 0x0627; // ا
        break;
      case 0x0629: // ة
        folded = 0x0647; // ه
        break;
      case 0x0649: // ى
        folded = 0x064A; // ي
        break;
    }
    buffer.writeCharCode(folded);
  }
  return buffer.toString().trim();
}

/// Splits [text] into spans so every occurrence of a normalized query
/// [tokens] is rendered with [match] style and the rest with [base] —
/// a lightweight "why did this show up" highlight for search results.
///
/// Match offsets are found in [_normalizeSearchText]'s output and applied
/// directly to [text]'s own indices. That is safe here because the only
/// length-changing step of normalization (stripping tashkeel/tatweel) never
/// fires on the static, already-plain titles/subtitles this is called with;
/// everything else it does (case folding, hamza/taa-marbuta/alef-maksura
/// folding) maps one code point to exactly one code point.
List<InlineSpan> _highlightSpans(
  String text,
  List<String> tokens, {
  required TextStyle base,
  required TextStyle match,
}) {
  if (tokens.isEmpty) return [TextSpan(text: text, style: base)];
  final normalized = _normalizeSearchText(text);

  final ranges = <(int, int)>[];
  for (final tok in tokens) {
    if (tok.isEmpty) continue;
    var start = 0;
    while (true) {
      final idx = normalized.indexOf(tok, start);
      if (idx < 0) break;
      ranges.add((idx, idx + tok.length));
      start = idx + tok.length;
    }
  }
  if (ranges.isEmpty) return [TextSpan(text: text, style: base)];

  ranges.sort((a, b) => a.$1.compareTo(b.$1));
  final merged = <(int, int)>[];
  for (final r in ranges) {
    if (merged.isNotEmpty && r.$1 <= merged.last.$2) {
      final last = merged.removeLast();
      merged.add((last.$1, r.$2 > last.$2 ? r.$2 : last.$2));
    } else {
      merged.add(r);
    }
  }

  final spans = <InlineSpan>[];
  var cursor = 0;
  for (final r in merged) {
    final s = r.$1.clamp(0, text.length);
    final e = r.$2.clamp(0, text.length);
    if (s > cursor) spans.add(TextSpan(text: text.substring(cursor, s), style: base));
    if (e > s) spans.add(TextSpan(text: text.substring(s, e), style: match));
    cursor = e > cursor ? e : cursor;
  }
  if (cursor < text.length) spans.add(TextSpan(text: text.substring(cursor), style: base));
  return spans;
}

/// Group ids used by the command palette filter chips.
const String _gCalc = 'calc';
const String _gBooks = 'books';
const String _gBiz = 'biz';
const String _gTools = 'tools';
const String _gSys = 'sys';

class _PaletteAction {
  final String titleEn;
  final String titleAr;
  final String subtitleEn;
  final String subtitleAr;
  final IconData icon;
  final String route;
  final String group;
  final VoidCallback? run;

  const _PaletteAction(
    this.titleEn,
    this.titleAr,
    this.subtitleEn,
    this.subtitleAr,
    this.icon,
    this.route,
    this.group, {
    this.run,
  });
}

const List<_PaletteAction> _coreActions = [
  _PaletteAction('Scientific Calculator', 'الحاسبة العلمية', 'Expressions, trig, programmer, units', 'التعابير والدوال والمبرمج والوحدات', Icons.calculate_outlined, '/calc', _gCalc),
  _PaletteAction('Review Tape', 'شريط المراجعة', 'Accounting tape with running total', 'شريط جمع محاسبي وملاحظات', Icons.receipt_long_outlined, '/calc/tape', _gCalc),
  _PaletteAction('Journal Entry', 'قيد يومية جديد', 'Balanced double-entry posting', 'تسجيل قيد مزدوج متوازن', Icons.post_add_outlined, '/books/journal-entry', _gBooks),
  _PaletteAction('Journal Book', 'دفتر اليومية', 'Review & manage posted entries', 'استعراض وإدارة القيود المرحلة', Icons.menu_book_outlined, '/books/journal', _gBooks),
  _PaletteAction('General Ledger', 'دفتر الأستاذ وميزان المراجعة', 'Account balances & movements', 'أرصدة وحركة الحسابات', Icons.account_balance_outlined, '/books/ledger', _gBooks),
  _PaletteAction('Chart of Accounts', 'دليل الحسابات', 'Manage accounts & codes', 'إدارة الحسابات والأكواد', Icons.account_tree_outlined, '/books/coa', _gBooks),
  _PaletteAction('Financial Statements', 'القوائم المالية', 'Income Statement & Balance Sheet', 'قائمة الدخل والمركز المالي', Icons.assessment_outlined, '/books/statements', _gBooks),
  _PaletteAction('Perpetual Inventory', 'إدارة المخزون الفعلي', 'Items, stocktake, COGS & low-stock alerts', 'الأصناف والجرد وتنبيهات الحد الأدنى', Icons.warehouse_outlined, '/books/stock', _gBooks),
  _PaletteAction('Inventory Valuation', 'تقييم المخزون', 'FIFO, LIFO, Weighted Avg', 'الوارد أولاً والأخير والمتوسط', Icons.inventory_2_outlined, '/books/inventory', _gBooks),
  _PaletteAction('Fiscal Periods & Closing', 'الفترات المالية والإقفال', 'Close periods & rollover opening balances', 'إقفال الفترات وترحيل الأرصدة', Icons.lock_clock_outlined, '/books/periods', _gBooks),
  _PaletteAction('Audit Log & User Roles', 'سجل التدقيق والصلاحيات', 'RBAC roles & immutable audit trail', 'الأدوار وسجل التعديلات', Icons.verified_user_outlined, '/books/audit', _gBooks),
  _PaletteAction('Fixed Assets & Depreciation', 'الأصول الثابتة والإهلاك', 'Asset register & monthly depreciation', 'سجل الأصول وإهلاك شهري تلقائي', Icons.precision_manufacturing_outlined, '/books/assets', _gBooks),
  _PaletteAction('Budgets vs Actuals', 'الموازنات والرقابة', 'Planned vs actual with alerts', 'مقارنة المخطط بالفعلي', Icons.track_changes_outlined, '/books/budgets', _gBooks),
  _PaletteAction('Recurring & Accruals', 'القيود الدورية والمستحقات', 'Auto-repeating & period accruals', 'قيود متكررة ومقدمات ومستحقات', Icons.repeat_outlined, '/books/recurring', _gBooks),
  _PaletteAction('Quick POS & Barcode', 'نقطة البيع السريعة (POS)', 'Barcode sales & 80mm thermal receipt', 'بيع سريع بالباركود وطباعة حرارية', Icons.point_of_sale_outlined, '/business/pos', _gBiz),
  _PaletteAction('Invoices & Documents', 'الفواتير والمستندات', 'Sales, purchases, returns & auto GL posting', 'مبيعات ومشتريات ومرتجعات وترحيل تلقائي', Icons.receipt_outlined, '/business/invoice', _gBiz),
  _PaletteAction('Receipt & Payment Vouchers', 'سندات القبض والصرف', 'GL-linked vouchers & party settlement', 'سندات قبض وصرف مربوطة بالأستاذ', Icons.payments_outlined, '/business/vouchers', _gBiz),
  _PaletteAction('Customers & Suppliers', 'العملاء والموردون', 'Statements, aging & GL reconciliation', 'بطاقات الأطراف وكشوف الحساب والأعمار', Icons.groups_outlined, '/business/parties', _gBiz),
  _PaletteAction('Debts & Balances', 'الذمم والديون', 'Receivables & payables tracker', 'متابعة الديون لك وعليك', Icons.handshake_outlined, '/business/debts', _gBiz),
  _PaletteAction('Bankak / Cashi Analyzer', 'محلل إشعارات بنكك وكاشي', 'Parse SMS & post to journal', 'تحليل الإشعارات وترحيلها للدفتر', Icons.sms_outlined, '/business/bank-notices', _gBiz),
  _PaletteAction('Bank Reconciliation', 'المطابقة البنكية', 'Match bank statement vs GL 1020', 'مطابقة كشف البنك مع الأستاذ', Icons.account_balance_wallet_outlined, '/business/bank-reconcile', _gBiz),
  _PaletteAction('VAT Returns & Zakat', 'الإقرارات الضريبية والزكاة', 'Periodic VAT return & 2.5% Zakat', 'تجميع الضرائب والزكاة', Icons.receipt_long_outlined, '/business/tax-returns', _gBiz),
  _PaletteAction('Payroll & Advances', 'الرواتب والسلف', 'Salaries, advances & GL posting', 'مسير المرتبات والاستقطاعات', Icons.badge_outlined, '/business/payroll', _gBiz),
  _PaletteAction('Bayan Smart AI', 'بيان الذكي (AI)', 'Health score, forecasts & AI assistant', 'الصحة المالية والتوقعات وكشف الشذوذ', Icons.auto_awesome_outlined, '/business/ai', _gBiz),
  _PaletteAction('Executive Dashboard', 'لوحة المؤشرات المالية', 'Cash, revenue & top customers charts', 'مخططات السيولة والإيرادات والعملاء', Icons.insights_outlined, '/business/dashboard', _gBiz),
  _PaletteAction('Receipt Scanner', 'ماسح الفواتير بالكاميرا', 'Capture & archive receipt photos', 'تصوير وحفظ الإيصالات والفواتير', Icons.camera_alt_outlined, '/business/receipts', _gBiz),
  _PaletteAction('Currency Converter', 'أسعار الصرف والعملات', 'Edit FX rates & convert', 'تعديل أسعار الصرف والتحويل', Icons.currency_exchange_outlined, '/business/fx', _gBiz),
  _PaletteAction('Exports & Import Hub', 'مركز التصدير والاستيراد', 'CSV, Excel, ZIP, Templates', 'تصدير شامل واستيراد ملفات', Icons.import_export_outlined, '/exports-hub', _gSys),
  _PaletteAction('Settings', 'الإعدادات', 'Themes, security, backup, language', 'المظهر والأمان والنسخ الاحتياطي', Icons.settings_outlined, '/settings', _gSys),
];

/// Routes that live outside the tab shell and should be pushed on top.
const Set<String> _pushRoutes = {'/settings', '/exports-hub'};

bool _paletteOpen = false;

void showCommandPalette(BuildContext context, WidgetRef ref) {
  if (_paletteOpen) return;
  _paletteOpen = true;

  final isAr = ref.read(settingsProvider).isAr;
  final settingsNotifier = ref.read(settingsProvider.notifier);

  final allItems = <_PaletteAction>[
    ..._coreActions,
    ...allToolSpecs.map(
      (t) => _PaletteAction(
        t.titleEn,
        t.titleAr,
        'Financial Tool',
        'أداة مالية ومحاسبية',
        t.icon,
        '/tools/${t.key}',
        _gTools,
      ),
    ),
    _PaletteAction(
      'Switch language',
      'تبديل اللغة (عربي / English)',
      'Toggle between Arabic and English',
      'التبديل بين العربية والإنجليزية فوراً',
      Icons.translate_outlined,
      '',
      _gSys,
      run: () {
        settingsNotifier.toggleLang();
      },
    ),
    _PaletteAction(
      'Keyboard shortcuts',
      'اختصارات لوحة المفاتيح',
      'All the fast keys in one place',
      'كل الاختصارات السريعة في مكان واحد',
      Icons.keyboard_alt_outlined,
      '',
      _gSys,
      run: () => showShortcutsDialog(context, isAr),
    ),
    _PaletteAction(
      'Quick guide',
      'دليل الاستخدام السريع',
      'Live examples to try right now',
      'أمثلة حية للتجربة فوراً',
      Icons.lightbulb_outlined,
      '',
      _gSys,
      run: () => showHelpSheet(context, ref),
    ),
  ];

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _PaletteSheet(
      items: allItems,
      isAr: isAr,
      parent: context,
    ),
  ).whenComplete(() => _paletteOpen = false);
}

class _PaletteSheet extends StatefulWidget {
  final List<_PaletteAction> items;
  final bool isAr;
  final BuildContext parent;

  const _PaletteSheet({
    required this.items,
    required this.isAr,
    required this.parent,
  });

  @override
  State<_PaletteSheet> createState() => _PaletteSheetState();
}

class _PaletteSheetState extends State<_PaletteSheet> {
  static const double _rowExtent = 66;

  String _query = '';
  String _group = 'all';
  int _sel = 0;
  bool _closing = false;
  ScrollController? _scroll;

  /// Tokens of the current query, normalized for Arabic/English matching.
  /// Every token must appear somewhere in an item's combined searchable text
  /// for that item to match — order- and spelling-variant tolerant (e.g.
  /// "قيد يومية" and "يومية قيد" both find Journal Entry, and "فاتوره"
  /// still finds "فاتورة").
  List<String> get _queryTokens => _normalizeSearchText(_query)
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();

  List<_PaletteAction> _filtered() {
    final tokens = _queryTokens;
    final groupFiltered = widget.items.where((it) => _group == 'all' || it.group == _group).toList();
    if (tokens.isEmpty) return groupFiltered;

    final activeTitle = <_PaletteAction, String>{};
    final haystack = <_PaletteAction, String>{};
    for (final it in groupFiltered) {
      activeTitle[it] = _normalizeSearchText(widget.isAr ? it.titleAr : it.titleEn);
      haystack[it] = _normalizeSearchText(
        '${it.titleEn} ${it.titleAr} ${it.subtitleEn} ${it.subtitleAr}',
      );
    }

    final matched = groupFiltered.where((it) {
      final hay = haystack[it]!;
      return tokens.every(hay.contains);
    }).toList();

    int score(_PaletteAction a) {
      final title = activeTitle[a]!;
      final fullQuery = tokens.join(' ');
      if (title.startsWith(fullQuery)) return 0;
      if (tokens.every(title.contains)) return 1;
      return 2;
    }

    // List.sort is not stable, so tie-break on the original position.
    final order = {for (int i = 0; i < matched.length; i++) matched[i]: i};
    matched.sort((a, b) {
      final c = score(a).compareTo(score(b));
      return c != 0 ? c : order[a]!.compareTo(order[b]!);
    });
    return matched;
  }

  void _open(_PaletteAction it) {
    if (_closing) return;
    _closing = true;
    Navigator.pop(context);
    final parent = widget.parent;
    if (!parent.mounted) return;
    if (it.run != null) {
      it.run!();
    } else if (_pushRoutes.contains(it.route)) {
      parent.push(it.route);
    } else {
      parent.go(it.route);
    }
  }

  void _reveal() {
    final c = _scroll;
    if (c == null || !c.hasClients) return;
    final target = _sel * _rowExtent - _rowExtent * 2;
    c.animateTo(
      target.clamp(0.0, c.position.maxScrollExtent).toDouble(),
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event, List<_PaletteAction> list) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (list.isEmpty) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      setState(() => _sel = (_sel + 1) % list.length);
      _reveal();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      setState(() => _sel = (_sel - 1 + list.length) % list.length);
      _reveal();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final int idx = _sel >= list.length ? list.length - 1 : _sel;
      _open(list[idx]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final showKbd = MediaQuery.sizeOf(context).width >= 600;
    final list = _filtered();
    final int sel = list.isEmpty
        ? 0
        : (_sel >= list.length ? list.length - 1 : _sel);

    final groups = <(String, String)>[
      ('all', isAr ? 'الكل' : 'All'),
      (_gCalc, isAr ? 'الحاسبة' : 'Calculator'),
      (_gBooks, isAr ? 'الدفاتر' : 'Books'),
      (_gBiz, isAr ? 'الأعمال' : 'Business'),
      (_gTools, isAr ? 'الأدوات' : 'Tools'),
      (_gSys, isAr ? 'النظام' : 'System'),
    ];
    String groupLabel(String id) =>
        groups.firstWhere((g) => g.$1 == id, orElse: () => groups.first).$2;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (_, scrollCtrl) {
        _scroll = scrollCtrl;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Focus(
                onKeyEvent: (node, event) => _onKey(node, event, list),
                child: TextField(
                  autofocus: true,
                  textInputAction: TextInputAction.go,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_outlined),
                    hintText: isAr
                        ? 'ابحث عن أداة أو شاشة أو أمر...'
                        : 'Search tools, screens & commands...',
                    suffixIcon: !showKbd
                        ? null
                        : Padding(
                      padding: const EdgeInsetsDirectional.only(end: 10),
                      child: Center(
                        widthFactor: 1,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: theme.dividerColor),
                          ),
                          child: Text(
                            'Ctrl K',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: theme.hintColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  onChanged: (v) => setState(() {
                    _query = v;
                    _sel = 0;
                  }),
                  onSubmitted: (_) {
                    if (list.isNotEmpty) _open(list[sel]);
                  },
                ),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                scrollDirection: Axis.horizontal,
                itemCount: groups.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final g = groups[i];
                  return ChoiceChip(
                    label: Text(g.$2),
                    selected: _group == g.$1,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _group = g.$1;
                      _sel = 0;
                    }),
                  );
                },
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: list.isEmpty
                  ? EmptyState(
                      icon: Icons.search_off_outlined,
                      title: isAr ? 'لا نتائج مطابقة' : 'No matches',
                      message: isAr
                          ? 'جرّب كلمة أخرى أو غيّر التصنيف'
                          : 'Try another word or change the filter',
                    )
                  : ListView.builder(
                      controller: scrollCtrl,
                      itemExtent: _rowExtent,
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final it = list[i];
                        final active = i == sel;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Pressable(
                            onTap: () => _open(it),
                            haptic: false,
                            borderRadius: BorderRadius.circular(16),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: active
                                  ? cs.primary.withValues(alpha: 0.13)
                                  : Colors.transparent,
                              border: Border.all(
                                color: active
                                    ? cs.primary.withValues(alpha: 0.45)
                                    : Colors.transparent,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    gradient: BayanGradients.badge(cs.primary, cs),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    it.icon,
                                    size: 21,
                                    color: BayanGradients.onColor(cs.primary),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text.rich(
                                        TextSpan(
                                          children: _highlightSpans(
                                            isAr ? it.titleAr : it.titleEn,
                                            _queryTokens,
                                            base: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14.5,
                                            ),
                                            match: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14.5,
                                              color: cs.primary,
                                            ),
                                          ),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text.rich(
                                        TextSpan(
                                          children: _highlightSpans(
                                            isAr ? it.subtitleAr : it.subtitleEn,
                                            _queryTokens,
                                            base: TextStyle(
                                              fontSize: 12,
                                              color: theme.hintColor,
                                            ),
                                            match: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: cs.primary,
                                            ),
                                          ),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                active
                                    ? Icon(
                                        Icons.keyboard_return_outlined,
                                        size: 18,
                                        color: cs.primary,
                                      )
                                    : Text(
                                        groupLabel(it.group),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: theme.hintColor,
                                        ),
                                      ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

void showShortcutsDialog(BuildContext context, bool isAr) {
  final rows = isAr
      ? const [
          ('Ctrl + K', 'فتح لوحة الأوامر والبحث السريع'),
          ('Ctrl + 1…4', 'التنقل: الحاسبة، الدفاتر، الأدوات، الأعمال'),
          ('Ctrl + ,', 'فتح الإعدادات'),
          ('F1  /  Ctrl + /', 'دليل الاستخدام السريع'),
          ('0-9  + − × ÷', 'إدخال مباشر من لوحة المفاتيح (الحاسبة)'),
          ('Enter  /  =', 'تنفيذ العملية الحسابية'),
          ('Backspace', 'حذف آخر خانة'),
          ('Esc  /  Delete', 'مسح التعبير الحالي'),
          ('2nd', 'تبديل الدوال العكسية'),
        ]
      : const [
          ('Ctrl + K', 'Open command palette & quick search'),
          ('Ctrl + 1…4', 'Jump: Calculator, Books, Tools, Business'),
          ('Ctrl + ,', 'Open Settings'),
          ('F1  /  Ctrl + /', 'Quick guide'),
          ('0-9  + − × ÷', 'Type directly on the keyboard (Calculator)'),
          ('Enter  /  =', 'Evaluate calculation'),
          ('Backspace', 'Delete last character'),
          ('Esc  /  Delete', 'Clear current expression'),
          ('2nd', 'Toggle inverse functions'),
        ];

  showDialog<void>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return AlertDialog(
        title: Row(
          children: [
            Icon(Icons.keyboard_alt_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(isAr ? 'اختصارات لوحة المفاتيح' : 'Keyboard Shortcuts'),
            ),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Container(
                          constraints: const BoxConstraints(minWidth: 104),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: theme.colorScheme.primary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            r.$1,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(r.$2, style: const TextStyle(fontSize: 13)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isAr ? 'حسناً' : 'OK'),
          ),
        ],
      );
    },
  );
}

void showHelpSheet(BuildContext context, WidgetRef ref) {
  final isAr = ref.read(settingsProvider).isAr;

  Widget guideCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String action,
    required VoidCallback onTap,
  }) {
    return Builder(
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: BayanGradients.badge(cs.primary, cs),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: BayanGradients.onColor(cs.primary)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(ctx).hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
                  onPressed: onTap,
                  child: Text(action),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      builder: (_, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Text(
            isAr ? 'دليل الاستخدام السريع وأمثلة حية' : 'Quick Guide & Live Examples',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            isAr
                ? 'اضغط تجربة وسيجهّز بيان كل شيء لك.'
                : 'Tap a card and Bayan sets everything up for you.',
            style: TextStyle(color: Theme.of(ctx).hintColor),
          ),
          const SizedBox(height: 12),
          guideCard(
            icon: Icons.calculate_outlined,
            title: isAr ? 'تجربة الحاسبة العلمية' : 'Try Scientific Example',
            subtitle: 'sin(30) + 15% * 200',
            action: isAr ? 'جرّب' : 'Run',
            onTap: () {
              final calc = ref.read(calculatorProvider.notifier);
              calc.setMode('scientific');
              calc.clear();
              calc.append('sin(30)+200*15%');
              calc.evaluate();
              Navigator.pop(ctx);
              context.go('/calc');
            },
          ),
          guideCard(
            icon: Icons.volunteer_activism_outlined,
            title: isAr ? 'مثال حاسبة الزكاة' : 'Try Zakat Calculator',
            subtitle: isAr ? 'فتح حاسبة الزكاة جاهزة للتجربة' : 'Open Zakat tool',
            action: isAr ? 'فتح' : 'Open',
            onTap: () {
              Navigator.pop(ctx);
              context.go('/tools/ZAKAT');
            },
          ),
          guideCard(
            icon: Icons.sms_outlined,
            title: isAr ? 'مثال محلل إشعارات بنكك' : 'Try Bankak SMS Parser',
            subtitle: isAr ? 'تحليل إشعار بنكي وترحيله للدفاتر' : 'Parse notice & post entry',
            action: isAr ? 'فتح' : 'Open',
            onTap: () {
              Navigator.pop(ctx);
              context.go('/business/bank-notices');
            },
          ),
          guideCard(
            icon: Icons.keyboard_alt_outlined,
            title: isAr ? 'اختصارات لوحة المفاتيح' : 'Keyboard Shortcuts',
            subtitle: isAr ? 'اعمل أسرع بدون لمس الشاشة' : 'Work faster without touching the screen',
            action: isAr ? 'عرض' : 'View',
            onTap: () {
              Navigator.pop(ctx);
              showShortcutsDialog(context, isAr);
            },
          ),
        ],
      ),
    ),
  );
}
