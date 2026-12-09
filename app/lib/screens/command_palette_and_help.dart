import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import 'tools_screen.dart';

class _PaletteAction {
  final String titleEn;
  final String titleAr;
  final String subtitleEn;
  final String subtitleAr;
  final IconData icon;
  final String route;

  const _PaletteAction(
    this.titleEn,
    this.titleAr,
    this.subtitleEn,
    this.subtitleAr,
    this.icon,
    this.route,
  );
}

final List<_PaletteAction> _coreActions = [
  const _PaletteAction('Scientific Calculator', 'الحاسبة العلمية', 'Expressions, trig, programmer, units', 'التعابير والدوال والمبرمج والوحدات', Icons.calculate, '/calc'),
  const _PaletteAction('Review Tape', 'شريط المراجعة', 'Accounting tape with running total', 'شريط جمع محاسبي وملاحظات', Icons.receipt_long, '/calc/tape'),
  const _PaletteAction('Journal Entry', 'قيد يومية جديد', 'Balanced double-entry posting', 'تسجيل قيد مزدوج متوازن', Icons.post_add, '/books/journal-entry'),
  const _PaletteAction('Journal Book', 'دفتر اليومية', 'Review & manage posted entries', 'استعراض وإدارة القيود المرحلة', Icons.menu_book, '/books/journal'),
  const _PaletteAction('General Ledger', 'دفتر الأستاذ وميزان المراجعة', 'Account balances & movements', 'أرصدة وحركة الحسابات', Icons.account_balance, '/books/ledger'),
  const _PaletteAction('Chart of Accounts', 'دليل الحسابات', 'Manage accounts & codes', 'إدارة الحسابات والأكواد', Icons.account_tree, '/books/coa'),
  const _PaletteAction('Financial Statements', 'القوائم المالية', 'Income Statement & Balance Sheet', 'قائمة الدخل والمركز المالي', Icons.assessment, '/books/statements'),
  const _PaletteAction('Inventory Valuation', 'تقييم المخزون', 'FIFO, LIFO, Weighted Avg', 'الوارد أولاً والأخير والمتوسط', Icons.inventory_2, '/books/inventory'),
  const _PaletteAction('Invoice Calculator', 'حاسبة الفواتير', 'Multi-line invoice with VAT & PDF', 'فاتورة متعددة البنود مع ضريبة وPDF', Icons.receipt, '/business/invoice'),
  const _PaletteAction('Debts & Balances', 'الذمم والديون', 'Receivables & payables tracker', 'متابعة الديون لك وعليك', Icons.handshake, '/business/debts'),
  const _PaletteAction('Bankak / Cashi Analyzer', 'محلل إشعارات بنكك وكاشي', 'Parse SMS & post to journal', 'تحليل الإشعارات وترحيلها للدفتر', Icons.sms, '/business/bank-notices'),
  const _PaletteAction('Receipt Scanner', 'ماسح الفواتير بالكاميرا', 'Capture & archive receipt photos', 'تصوير وحفظ الإيصالات والفواتير', Icons.camera_alt, '/business/receipts'),
  const _PaletteAction('Currency Converter', 'أسعار الصرف والعملات', 'Edit FX rates & convert', 'تعديل أسعار الصرف والتحويل', Icons.currency_exchange, '/business/fx'),
  const _PaletteAction('Exports & Import Hub', 'مركز التصدير والاستيراد', 'CSV, Excel, ZIP, Templates', 'تصدير شامل واستيراد ملفات', Icons.import_export, '/exports-hub'),
  const _PaletteAction('Settings', 'الإعدادات', 'Themes, security, backup, language', 'المظهر والأمان والنسخ الاحتياطي', Icons.settings, '/settings'),
];

void showCommandPalette(BuildContext context, WidgetRef ref) {
  final isAr = ref.read(settingsProvider).isAr;
  final allItems = [
    ..._coreActions,
    ...allToolSpecs.map(
      (t) => _PaletteAction(
        t.titleEn,
        t.titleAr,
        'Financial Tool',
        'أداة مالية ومحاسبية',
        t.icon,
        '/tools/${t.key}',
      ),
    ),
  ];

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      String query = '';
      return StatefulBuilder(
        builder: (c, setModalState) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? allItems
              : allItems.where((it) {
                  return it.titleEn.toLowerCase().contains(q) ||
                      it.titleAr.toLowerCase().contains(q) ||
                      it.subtitleEn.toLowerCase().contains(q) ||
                      it.subtitleAr.toLowerCase().contains(q);
                }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: TextField(
                    autofocus: true,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: isAr ? 'ابحث عن أداة أو شاشة...' : 'Search tools & screens...',
                    ),
                    onChanged: (v) => setModalState(() => query = v),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final it = filtered[i];
                      return ListTile(
                        leading: Icon(it.icon),
                        title: Text(isAr ? it.titleAr : it.titleEn),
                        subtitle: Text(isAr ? it.subtitleAr : it.subtitleEn),
                        onTap: () {
                          Navigator.pop(ctx);
                          context.go(it.route);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

void showShortcutsDialog(BuildContext context, bool isAr) {
  final rows = isAr
      ? const [
          ('Ctrl + K', 'فتح لوحة الأوامر السريعة'),
          ('Enter / =', 'تنفيذ العملية الحسابية'),
          ('Esc / C', 'مسح التعبير الحالي'),
          ('Backspace', 'حذف آخر خانة'),
          ('2nd', 'تبديل الدوال العكسية والزائدية'),
        ]
      : const [
          ('Ctrl + K', 'Open Command Palette'),
          ('Enter / =', 'Evaluate calculation'),
          ('Esc / C', 'Clear current expression'),
          ('Backspace', 'Delete last character'),
          ('2nd', 'Toggle inverse / hyperbolic functions'),
        ];

  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(isAr ? 'اختصارات لوحة المفاتيح' : 'Keyboard Shortcuts'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: rows
            .map(
              (r) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Chip(label: Text(r.$1)),
                    const SizedBox(width: 12),
                    Expanded(child: Text(r.$2)),
                  ],
                ),
              ),
            )
            .toList(),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(isAr ? 'حسناً' : 'OK'),
        ),
      ],
    ),
  );
}

void showHelpSheet(BuildContext context, WidgetRef ref) {
  final isAr = ref.read(settingsProvider).isAr;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      builder: (_, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            isAr ? 'دليل الاستخدام السريع وأمثلة حية' : 'Quick Guide & Live Examples',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.calculate_outlined),
              title: Text(isAr ? 'تجربة الحاسبة العلمية' : 'Try Scientific Example'),
              subtitle: const Text('sin(30) + 15% * 200'),
              trailing: FilledButton(
                onPressed: () {
                  final calc = ref.read(calculatorProvider.notifier);
                  calc.setMode('scientific');
                  calc.clear();
                  calc.append('sin(30)+200*15%');
                  calc.evaluate();
                  Navigator.pop(ctx);
                  context.go('/calc');
                },
                child: Text(isAr ? 'جرّب' : 'Run'),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.volunteer_activism_outlined),
              title: Text(isAr ? 'مثال حاسبة الزكاة' : 'Try Zakat Calculator'),
              subtitle: Text(isAr ? 'فتح حاسبة الزكاة جاهزة للتجربة' : 'Open Zakat tool'),
              trailing: FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.go('/tools/ZAKAT');
                },
                child: Text(isAr ? 'فتح' : 'Open'),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.sms_outlined),
              title: Text(isAr ? 'مثال محلل إشعارات بنكك' : 'Try Bankak SMS Parser'),
              subtitle: Text(isAr ? 'تحليل إشعار بنكي وترحيله للدفاتر' : 'Parse notice & post entry'),
              trailing: FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.go('/business/bank-notices');
                },
                child: Text(isAr ? 'فتح' : 'Open'),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.keyboard_outlined),
              title: Text(isAr ? 'اختصارات لوحة المفاتيح' : 'Keyboard Shortcuts'),
              onTap: () {
                Navigator.pop(ctx);
                showShortcutsDialog(context, isAr);
              },
            ),
          ),
        ],
      ),
    ),
  );
}
