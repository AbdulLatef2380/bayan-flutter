import 'package:bayan_core/bayan_core.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../providers/app_providers.dart';
import '../services/export_service.dart';
import '../widgets/ai_feedback_bar.dart';
import '../widgets/bayan_charts.dart';
import '../widgets/bayan_ui.dart';
import '../theme/bayan_theme.dart';

class _AiChatMessage {
  final bool isUser;
  final String text;
  const _AiChatMessage({required this.isUser, required this.text});
}

class SmartAiScreen extends ConsumerStatefulWidget {
  const SmartAiScreen({super.key});

  @override
  ConsumerState<SmartAiScreen> createState() => _SmartAiScreenState();
}

class _SmartAiScreenState extends ConsumerState<SmartAiScreen> {
  final _nlEntryCtrl = TextEditingController();
  final _queryCtrl = TextEditingController();
  final List<_AiChatMessage> _messages = [];
  double _simRevPct = 0;
  double _simExpPct = 0;
  double _simCollectAmt = 0;

  @override
  void dispose() {
    _nlEntryCtrl.dispose();
    _queryCtrl.dispose();
    super.dispose();
  }

  void _showHelpDialog(String title, String body, bool isAr) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.info_outline, color: Theme.of(ctx).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 16))),
          ],
        ),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isAr ? 'فهمت' : 'Got it'),
          ),
        ],
      ),
    );
  }

  void _ask(
    String text, {
    required bool isAr,
    required AccountingBooks books,
    required String currency,
    required List<InventoryItem> items,
    required List<Map<String, dynamic>> debts,
  }) {
    final q = text.trim();
    if (q.isEmpty) return;
    final reply = BayanSmartAiEngine.answerQuery(
      query: q,
      isAr: isAr,
      books: books,
      currency: currency,
      items: items,
      debts: debts,
      profile: ref.read(settingsProvider).aiProfile,
    );
    HapticFeedback.selectionClick();
    setState(() {
      _messages.add(_AiChatMessage(isUser: true, text: q));
      _messages.add(_AiChatMessage(isUser: false, text: reply));
      _queryCtrl.clear();
    });
  }

  Future<void> _postParsedDraft(
      ParsedJournalDraft draft, bool isAr, String currency) async {
    final user = ref.read(activeUserProvider);
    final settings = ref.read(settingsProvider);
    if (!RolePermissions.canPost(user.role) || !settings.aiAllowAutoPosting) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'الترحيل المباشر غير مفعّل أو دورك لا يسمح بالترحيل (للمعاينة فقط)'
                : 'Direct posting is disabled or restricted for your role (preview only)',
          ),
        ),
      );
      return;
    }
    if (draft.amount <= 0 || draft.amount > 1e12) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'أدخل مبلغاً صالحاً في الجملة ليتم ترحيل القيد'
                : 'Include a valid amount to post the entry',
          ),
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr
            ? 'تأكيد ترحيل القيد المقترح'
            : 'Confirm Posting Suggested Entry'),
        content: Text(
          isAr
              ? 'مدين: ${draft.debitCode} ${draft.debitName}\n'
                  'دائن: ${draft.creditCode} ${draft.creditName}\n'
                  'المبلغ: ${draft.amount.toStringAsFixed(2)} $currency\n'
                  'البيان: ${draft.desc}'
              : 'Debit: ${draft.debitCode} ${draft.debitName}\n'
                  'Credit: ${draft.creditCode} ${draft.creditName}\n'
                  'Amount: ${draft.amount.toStringAsFixed(2)} $currency\n'
                  'Desc: ${draft.desc}',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isAr ? 'إلغاء' : 'Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(isAr ? 'تأكيد وترحيل' : 'Confirm & Post')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final amt = Decimal.parse(draft.amount.toStringAsFixed(2));
      await ref.read(booksProvider.notifier).postEntry(
            JournalEntry(
              id: 0,
              date: draft.date,
              desc: draft.desc,
              lines: [
                JournalLine(
                    code: draft.debitCode, debit: amt, credit: Decimal.zero),
                JournalLine(
                    code: draft.creditCode, debit: Decimal.zero, credit: amt),
              ],
            ),
          );
      if (!mounted) return;
      _nlEntryCtrl.clear();
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'تم ترحيل القيد الذكي بنجاح!'
                : 'Smart journal entry posted!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final booksAsync = ref.watch(booksProvider);
    final items = ref.watch(inventoryItemsProvider);
    final debts = ref.watch(debtsProvider);
    final cs = Theme.of(context).colorScheme;
    final sem = BayanSemanticColors.of(context);

    if (!settings.aiProfile.isActive) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isAr ? 'مركز المعالجة الذكية' : 'Smart Processing Hub'),
          actions: [
            IconButton(
              tooltip: isAr ? 'الإعدادات والتخصيص' : 'Settings',
              icon: const Icon(Icons.tune_outlined),
              onPressed: () => context.push('/settings'),
            ),
          ],
        ),
        body: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(Icons.verified_user_outlined,
                            size: 52, color: cs.primary),
                        const SizedBox(height: 12),
                        Text(
                          isAr
                              ? 'شروط استخدام المعالجة الذكية المحلية'
                              : 'Local Smart Processing Terms of Use',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          isAr
                              ? SmartProcessingTerms.fullTermsAr
                              : SmartProcessingTerms.fullTermsEn,
                          style: const TextStyle(fontSize: 13, height: 1.5),
                        ),
                        const SizedBox(height: 18),
                        if (RolePermissions.canPost(
                            ref.watch(activeUserProvider).role))
                          FilledButton.icon(
                            onPressed: () async {
                              await ref
                                  .read(settingsProvider.notifier)
                                  .setAiConsentAccepted(true);
                              await ref
                                  .read(settingsProvider.notifier)
                                  .setAiEnabled(true);
                            },
                            icon: const Icon(Icons.check_circle_outline),
                            label: Text(isAr
                                ? 'موافقة وتفعيل المعالجة المحلية'
                                : 'Accept & Enable Local Processing'),
                          )
                        else
                          Text(
                            isAr
                                ? 'يتطلب التفعيل صلاحية المالك أو المحاسب'
                                : 'Owner or Accountant role required to enable',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: cs.error, fontWeight: FontWeight.w600),
                          ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => context.push('/settings'),
                          icon: const Icon(Icons.tune_outlined),
                          label: Text(isAr
                              ? 'فتح إعدادات التخصيص'
                              : 'Open Customization Settings'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Icon(Icons.auto_awesome_outlined, color: cs.primary, size: 22),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  isAr ? 'مركز المعالجة الذكية' : 'Smart Processing Hub',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: isAr ? 'نسخ الملخص التنفيذي' : 'Copy Executive Snapshot',
              icon: const Icon(Icons.copy_all_outlined),
              onPressed: () {
                final books = ref.read(booksProvider).valueOrNull;
                if (books == null) return;
                final rep = BayanSmartAiEngine.analyzeFinancialHealth(
                  books: books,
                  items: items,
                  debts: debts,
                  profile: settings.aiProfile,
                );
                final margin = rep.revenueTotal > 0
                    ? (rep.netProfit / rep.revenueTotal) * 100.0
                    : 0.0;
                final snap = isAr
                    ? 'ملخص ${settings.companyName.isEmpty ? 'بيان برو' : settings.companyName}\n'
                        '• مؤشر الصحة: ${rep.score}/100\n'
                        '• السيولة: ${rep.cashTotal.toStringAsFixed(2)} ${settings.cur}\n'
                        '• الإيرادات: ${rep.revenueTotal.toStringAsFixed(2)} ${settings.cur}\n'
                        '• المصروفات: ${rep.expenseTotal.toStringAsFixed(2)} ${settings.cur}\n'
                        '• صافي الربح: ${rep.netProfit.toStringAsFixed(2)} ${settings.cur} (${margin.toStringAsFixed(1)}%)'
                    : '${settings.companyName.isEmpty ? 'Bayan Pro' : settings.companyName} Summary\n'
                        '• Health Score: ${rep.score}/100\n'
                        '• Cash: ${rep.cashTotal.toStringAsFixed(2)} ${settings.cur}\n'
                        '• Revenue: ${rep.revenueTotal.toStringAsFixed(2)} ${settings.cur}\n'
                        '• Expenses: ${rep.expenseTotal.toStringAsFixed(2)} ${settings.cur}\n'
                        '• Net Profit: ${rep.netProfit.toStringAsFixed(2)} ${settings.cur} (${margin.toStringAsFixed(1)}%)';
                Clipboard.setData(ClipboardData(text: snap));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(isAr
                          ? 'تم نسخ الملخص التنفيذي'
                          : 'Executive summary copied')),
                );
              },
            ),
            IconButton(
              tooltip:
                  isAr ? 'تصدير التقرير التنفيذي PDF' : 'Export Executive PDF',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () async {
                final books = ref.read(booksProvider).valueOrNull;
                if (books == null) return;
                final rep = BayanSmartAiEngine.analyzeFinancialHealth(
                  books: books,
                  items: items,
                  debts: debts,
                  profile: settings.aiProfile,
                );
                final file =
                    await BayanExportService.exportSmartHealthReportPdf(
                  report: rep,
                  currency: settings.cur,
                  companyName: settings.companyName,
                );
                final user = ref.read(activeUserProvider);
                await ref.read(databaseProvider).addAuditLog(
                      actorName: user.name,
                      actorRole: user.role,
                      action: 'EXPORT_SMART_PDF',
                      entityType: 'export',
                      entityId: '0',
                      summary: 'bayan_smart_report.pdf',
                    );
                await Share.shareXFiles([XFile(file.path)],
                    subject: 'Bayan Smart Executive Report');
              },
            ),
            IconButton(
              tooltip: isAr ? 'تخصيص المعالجة الذكية' : 'Customize Processing',
              icon: const Icon(Icons.tune_outlined),
              onPressed: () => context.push('/settings'),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(
                icon: const Icon(Icons.analytics_outlined, size: 19),
                text: isAr ? 'التحليل والتوقعات' : 'Analytics',
              ),
              Tab(
                icon: const Icon(Icons.chat_bubble_outline, size: 19),
                text: isAr ? 'المساعد والمحاكي' : 'Copilot & Sim',
              ),
              Tab(
                icon: const Icon(Icons.post_add_outlined, size: 19),
                text: isAr ? 'توليد القيود' : 'Smart Entry',
              ),
            ],
          ),
        ),
        body: booksAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e')),
          data: (books) {
            final report = BayanSmartAiEngine.analyzeFinancialHealth(
              books: books,
              items: items,
              debts: debts,
              profile: settings.aiProfile,
            );
            final parsedDraft = BayanSmartAiEngine.parseNaturalLanguageEntry(
              _nlEntryCtrl.text,
              books.accounts,
              books: books,
              profile: settings.aiProfile,
            );
            final sim = BayanSmartAiEngine.simulateScenario(
              baseline: report,
              revenueDeltaPct: _simRevPct,
              expenseDeltaPct: _simExpPct,
              collectReceivablesAmount: _simCollectAmt,
            );
            final scoreColor = report.score >= 75
                ? sem.success
                : (report.score >= 50 ? sem.warning : cs.error);
            final scoreLabel = report.score >= 75
                ? (isAr ? 'أداء ممتاز' : 'Strong')
                : (report.score >= 50
                    ? (isAr ? 'مستقر' : 'Moderate')
                    : (isAr ? 'يحتاج انتباه' : 'Needs Attention'));

            final quickPrompts = isAr
                ? [
                    'ما وضع السيولة؟',
                    'كم صافي الربح؟',
                    'أكبر المصروفات',
                    'كيف أحسن الصحة المالية؟',
                    'الذمم والديون',
                    'تقدير الزكاة',
                    'توقع الشهر القادم',
                    'كشف الشذوذ والتكرار',
                    'وضع المخزون',
                  ]
                : [
                    'Cash liquidity?',
                    'Net profit?',
                    'Top expenses',
                    'How to improve score?',
                    'Receivables & debts',
                    'Zakat estimate',
                    'Next month forecast',
                    'Detect anomalies',
                    'Inventory status',
                  ];

            final nlExamples = isAr
                ? [
                    'دفع إيجار المحل ١٥٠٠٠ عبر بنكك',
                    'مبيعات نقدية 4500',
                    'سداد فاتورة كهرباء 350 نقداً',
                  ]
                : [
                    'Paid shop rent 1500 via bank',
                    'Cash sales 4500',
                    'Electricity bill 350 cash',
                  ];

            return Column(
              children: [
                // Compact Top Trust & Disclosure Strip
                Container(
                  width: double.infinity,
                  color: cs.surfaceContainerHighest.withOpacity(0.5),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Row(
                    children: [
                      Icon(Icons.shield_outlined, size: 16, color: cs.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isAr
                              ? 'محرك معالجة محلي 100% داخل جهازك • لا وصول سحابي للبيانات'
                              : '100% on-device local processing • Zero external data access',
                          style: const TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _showHelpDialog(
                          isAr
                              ? 'شروط الاستخدام والإفصاح الأمني'
                              : 'Terms & Security Disclosure',
                          isAr
                              ? SmartProcessingTerms.fullTermsAr
                              : SmartProcessingTerms.fullTermsEn,
                          isAr,
                        ),
                        child: Text(isAr ? 'الشروط' : 'Terms',
                            style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: TabBarView(
                    children: [
                      // ==================== TAB 1: ANALYTICS & FORECAST ====================
                      RefreshIndicator(
                        onRefresh: () async => ref.invalidate(booksProvider),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 920),
                            child: ListView(
                              padding:
                                  const EdgeInsets.fromLTRB(14, 12, 14, 28),
                              children: [
                                // Executive Health Card
                                Card(
                                  elevation: 0,
                                  color: cs.primaryContainer.withOpacity(0.28),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(
                                        color: cs.primary.withOpacity(0.18)),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 78,
                                          height: 78,
                                          child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              CircularProgressIndicator(
                                                value: report.score / 100.0,
                                                strokeWidth: 7.5,
                                                color: scoreColor,
                                                backgroundColor:
                                                    cs.surfaceContainerHighest,
                                              ),
                                              Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    '${report.score}',
                                                    style: TextStyle(
                                                      fontSize: 21,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      color: scoreColor,
                                                    ),
                                                  ),
                                                  Text('/100',
                                                      style: TextStyle(
                                                          fontSize: 10,
                                                          color: cs
                                                              .onSurfaceVariant)),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      isAr
                                                          ? 'مؤشر الصحة المالية'
                                                          : 'Financial Health Score',
                                                      style: const TextStyle(
                                                          fontSize: 16,
                                                          fontWeight:
                                                              FontWeight.w800),
                                                    ),
                                                  ),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 8,
                                                        vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: scoreColor
                                                          .withOpacity(0.15),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              12),
                                                    ),
                                                    child: Text(
                                                      scoreLabel,
                                                      style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: scoreColor),
                                                    ),
                                                  ),
                                                  IconButton(
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                    icon: const Icon(
                                                        Icons.info_outline,
                                                        size: 18),
                                                    onPressed: () =>
                                                        _showHelpDialog(
                                                      isAr
                                                          ? 'كيف يُحسب مؤشر الصحة المالية؟'
                                                          : 'How is the Health Score calculated?',
                                                      isAr
                                                          ? 'يُحسب المؤشر محلياً من 100 نقطة بناءً على:\n'
                                                              '• هامش صافي الربح (الربحية التشغيلية)\n'
                                                              '• تغطية السيولة النقدية والبنكية لمتوسط المصروفات (Runway)\n'
                                                              '• سلامة الدفاتر من القيود المكررة والشذوذ الإحصائي\n'
                                                              '• نسبة الذمم المدينة ونواقص المخزون.'
                                                          : 'Computed locally (0–100) from:\n'
                                                              '• Net profit margin\n'
                                                              '• Cash runway coverage vs monthly burn\n'
                                                              '• Cleanliness from duplicate entries & statistical outliers\n'
                                                              '• Receivables ratio & low-stock alerts.',
                                                      isAr,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              Wrap(
                                                spacing: 8,
                                                runSpacing: 6,
                                                children: [
                                                  _MetricPill(
                                                    label: isAr
                                                        ? 'السيولة'
                                                        : 'Cash',
                                                    value:
                                                        '${report.cashTotal.toStringAsFixed(0)} ${settings.cur}',
                                                  ),
                                                  _MetricPill(
                                                    label: isAr
                                                        ? 'صافي الربح'
                                                        : 'Net',
                                                    value:
                                                        '${report.netProfit.toStringAsFixed(0)} ${settings.cur}',
                                                  ),
                                                  if (report.runwayMonths > 0)
                                                    _MetricPill(
                                                      label: isAr
                                                          ? 'التغطية'
                                                          : 'Runway',
                                                      value:
                                                          '${report.runwayMonths.toStringAsFixed(1)} ${isAr ? 'شهر' : 'mo'}',
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                                if (report.revenueTotal > 0 ||
                                    report.expenseTotal > 0) ...[
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      if (report.revenueTotal > 0)
                                        _MetricPill(
                                          label: isAr
                                              ? 'هامش الربح'
                                              : 'Profit Margin',
                                          value:
                                              '${((report.netProfit / report.revenueTotal) * 100).toStringAsFixed(1)}%',
                                        ),
                                      if (report.monthlyBurn > 0)
                                        _MetricPill(
                                          label: isAr
                                              ? 'الحرق الشهري'
                                              : 'Monthly Burn',
                                          value:
                                              '${report.monthlyBurn.toStringAsFixed(0)} ${settings.cur}',
                                        ),
                                      if (report.expenseTotal > 0)
                                        _MetricPill(
                                          label: isAr
                                              ? 'نقطة التعادل'
                                              : 'Break-Even Rev',
                                          value:
                                              '${report.expenseTotal.toStringAsFixed(0)} ${settings.cur}',
                                        ),
                                      if (report.revenueTotal > 0)
                                        Tooltip(
                                          message: isAr
                                              ? 'متوسط هامش الربح لقطاع ${report.benchmark.nameAr} (بيانات مرجعية مُضمّنة محلياً)'
                                              : 'Average margin for the ${report.benchmark.nameEn} sector (bundled offline reference data)',
                                          child: _MetricPill(
                                            label: isAr
                                                ? 'متوسط القطاع'
                                                : 'Sector Avg.',
                                            value:
                                                '${report.benchmark.netMarginPct.toStringAsFixed(1)}%',
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 12),
                                _SectionHeaderWithHelp(
                                  title: isAr
                                      ? 'توقع الإيرادات والمصروفات (3 أشهر)'
                                      : 'Revenue & Expense Projection (3 months)',
                                  subtitle: isAr
                                      ? 'اتجاه خطي مُختبَر رجعياً على القيود المرحّلة؛ ليس توقعاً للتدفق النقدي'
                                      : 'Linear trend, backtested on posted entries; not a cash-flow forecast',
                                  onHelp: () => _showHelpDialog(
                                    isAr
                                        ? 'منهجية التوقع'
                                        : 'Forecast Methodology',
                                    isAr
                                        ? 'يُبنى التوقع من الأشهر المكتملة فقط (الشهر الجاري غير محسوب) بانحدار خطي على الإيرادات والمصروفات المرحّلة، ويلزم 6 أشهر على الأقل (12 لاختبار الموسمية). تُقاس دقته باختبار رجعي متدرّج (walk-forward) مقابل تقديرات بسيطة، ويُعرض MAE وWAPE. لا يُرسم نطاق توقع إلا إذا أمكن تحجيمه من أخطاء سابقة وقياس تغطيته فعلياً. الإيراد المرحّل ليس تحصيلاً نقدياً، لذا لا يُعد هذا توقعاً للتدفق النقدي.'
                                        : 'Built from completed months only (the current month is excluded) with a linear regression on posted revenue and expenses; at least 6 months are required (12 to test seasonality). Accuracy is measured by walk-forward backtesting against simple benchmarks, reporting MAE and WAPE. A range is drawn only when it can be sized from past errors and its coverage has been measured. Posted revenue is not cash collected, so this is not a cash-flow forecast.',
                                    isAr,
                                  ),
                                ),
                                if (report.forecast.isEmpty)
                                  Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Row(
                                        children: [
                                          Icon(Icons.timeline_outlined,
                                              color: cs.outline),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              isAr
                                                  ? 'يلزم 6 أشهر مكتملة على الأقل من القيود المرحّلة لإصدار توقع (المتوفر حالياً: ${report.forecastAssessment?.monthsUsed ?? 0} شهر؛ الشهر الجاري لا يُحتسب).'
                                                  : 'At least 6 completed months of posted entries are needed for a projection (currently: ${report.forecastAssessment?.monthsUsed ?? 0}; the current month is not counted).',
                                              style: TextStyle(
                                                  color: cs.onSurfaceVariant,
                                                  fontSize: 13),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                else ...[
                                  Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: ForecastLineChart(
                                          points: report.forecast, isAr: isAr),
                                    ),
                                  ),
                                  if (report.forecastAssessment != null) ...[
                                    const SizedBox(height: 8),
                                    _ForecastValidationCard(
                                        assessment: report.forecastAssessment!,
                                        isAr: isAr,
                                        cur: settings.cur),
                                  ],
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    height: 112,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: report.forecast.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(width: 10),
                                      itemBuilder: (context, idx) {
                                        final pt = report.forecast[idx];
                                        return SizedBox(
                                          width: 215,
                                          child: Card(
                                            child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Text(
                                                    '${isAr ? pt.labelAr : pt.labelEn}${pt.monthIso.isEmpty ? '' : ' · ${pt.monthIso}'}',
                                                    style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: cs.primary),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    '${isAr ? 'إيرادات' : 'Rev'}: ${pt.projectedRevenue.toStringAsFixed(0)} ${settings.cur}',
                                                    style: const TextStyle(
                                                        fontSize: 12.5),
                                                  ),
                                                  Text(
                                                    '${isAr ? 'صافي متوقع' : 'Est. Net'}: ${pt.projectedNet.toStringAsFixed(0)} ${settings.cur}',
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          pt.projectedNet >= 0
                                                              ? sem.success
                                                              : cs.error,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],

                                if (report.topExpenses.isNotEmpty) ...[
                                  const SizedBox(height: 14),
                                  _SectionHeaderWithHelp(
                                    title: isAr
                                        ? 'أكبر محركات المصروفات'
                                        : 'Top Expense Drivers',
                                    subtitle: isAr
                                        ? 'توزيع نسب المصروفات لاكتشاف بنود التركز العالي'
                                        : 'Expense concentration breakdown across top accounts',
                                    onHelp: () => _showHelpDialog(
                                      isAr
                                          ? 'تحليل تركز المصروفات'
                                          : 'Expense Concentration Analysis',
                                      isAr
                                          ? 'يجمع المحرك أرصدة حسابات المصروفات (فئة X) ويرتب أعلى 3 بنود تأثيراً؛ إذا استحوذ بند واحد على أكثر من 50% يصدر تنبيه مراجعة.'
                                          : 'Aggregates expense accounts (type X) to highlight top 3 cost drivers and flags concentration above 50%.',
                                      isAr,
                                    ),
                                  ),
                                  Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        children: [
                                          DonutBreakdownChart(
                                            centerTitle:
                                                isAr ? 'المصروفات' : 'Expenses',
                                            centerSubtitle:
                                                '${report.expenseTotal.toStringAsFixed(0)} ${settings.cur}',
                                            slices: () {
                                              final list = <DonutSlice>[
                                                for (var i = 0;
                                                    i <
                                                        report
                                                            .topExpenses.length;
                                                    i++)
                                                  DonutSlice(
                                                    label: report
                                                        .topExpenses[i].name,
                                                    value: report
                                                        .topExpenses[i].amount,
                                                    color: [
                                                      Colors.orange,
                                                      Colors.deepPurple,
                                                      Colors.teal
                                                    ][i % 3],
                                                  ),
                                              ];
                                              final topSum = report.topExpenses
                                                  .fold<double>(0,
                                                      (s, e) => s + e.amount);
                                              final otherAmt =
                                                  report.expenseTotal - topSum;
                                              if (otherAmt > 0.01) {
                                                list.add(
                                                  DonutSlice(
                                                    label: isAr
                                                        ? 'مصروفات أخرى'
                                                        : 'Other Expenses',
                                                    value: otherAmt,
                                                    color: Colors.blueGrey,
                                                  ),
                                                );
                                              }
                                              return list;
                                            }(),
                                          ),
                                          const SizedBox(height: 14),
                                          ...report.topExpenses.map((e) {
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                  bottom: 8),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Text(
                                                          '${e.code} ${e.name}',
                                                          style: const TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600)),
                                                      Text(
                                                          '${e.amount.toStringAsFixed(0)} ${settings.cur} (${e.sharePct.toStringAsFixed(1)}%)'),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  LinearProgressIndicator(
                                                      value:
                                                          (e.sharePct / 100.0)
                                                              .clamp(0.0, 1.0)),
                                                ],
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 14),
                                _SectionHeaderWithHelp(
                                  title: isAr
                                      ? 'التدقيق الذكي وكشف الشذوذ'
                                      : 'Smart Audit & Anomaly Detection',
                                  subtitle: isAr
                                      ? 'رصد تلقائي للتكرار والعمليات الاستثنائية ومخاطر السيولة والمخزون'
                                      : 'Automated detection of duplicates, outliers, liquidity & stock risks',
                                  onHelp: () => _showHelpDialog(
                                    isAr
                                        ? 'آلية كشف الشذوذ الإحصائي'
                                        : 'Statistical Anomaly Detection',
                                    isAr
                                        ? 'يقارن المحرك كل قيد بقيود مماثلة (نفس الحساب والعملة والاتجاه) باستخدام الوسيط وMAD/IQR، ولا يصدر تنبيهاً بأقل من 8 قيود للمقارنة. ويبحث عن القيود المحتملة التكرار بمطابقة المبلغ والتاريخ والمرجع والحسابات والوصف، ويشرح سبب كل تنبيه. لا يُحذف ولا يُمنع أي قيد تلقائياً.'
                                        : 'Compares each entry with similar ones (same account, currency and direction) using the median and MAD/IQR, and raises no alert with fewer than 8 comparable entries. Probable duplicates are found by matching amount, date, reference, accounts and description, and every alert explains why. Nothing is deleted or blocked automatically.',
                                    isAr,
                                  ),
                                ),
                                ...report.insights.map((ins) {
                                  final icon = ins.severity == 'alert'
                                      ? Icons.error_outline
                                      : (ins.severity == 'warn'
                                          ? Icons.warning_amber_outlined
                                          : Icons.auto_awesome_outlined);
                                  final color = ins.severity == 'alert'
                                      ? cs.error
                                      : (ins.severity == 'warn'
                                          ? sem.warning
                                          : sem.success);
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    child: ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor:
                                            color.withOpacity(0.14),
                                        child: Icon(icon, color: color),
                                      ),
                                      title: Text(
                                        isAr ? ins.titleAr : ins.titleEn,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700),
                                      ),
                                      subtitle: Text(
                                          isAr ? ins.detailAr : ins.detailEn),
                                      trailing: ins.actionRoute == null
                                          ? null
                                          : TextButton(
                                              onPressed: () =>
                                                  context.go(ins.actionRoute!),
                                              child: Text(isAr
                                                  ? (ins.actionLabelAr ?? 'فتح')
                                                  : (ins.actionLabelEn ??
                                                      'Open')),
                                            ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // ==================== TAB 2: COPILOT & WHAT-IF SIMULATOR ====================
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 920),
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                            children: [
                              _SectionHeaderWithHelp(
                                title: isAr
                                    ? 'المساعد التحليلي التفاعلي'
                                    : 'Interactive Financial Copilot',
                                subtitle: isAr
                                    ? 'اسأل عن أرصدتك والزكاة والتوقعات أو اكتب معاملة لمعاينتها فوراً'
                                    : 'Query live balances, zakat, forecasts, or preview transactions instantly',
                                onHelp: () => _showHelpDialog(
                                  isAr
                                      ? 'كيف يعمل المساعد التحليلي؟'
                                      : 'How the Financial Copilot works',
                                  isAr
                                      ? 'يحوّل المساعد سؤالك محلياً إلى استعلام مباشر على دفترك ومخزونك وذممك، ويعيد أرقاماً دقيقة مع مراعاة تفضيلاتك المخصصة في الإعدادات.'
                                      : 'Translates your question locally into direct queries over your GL, inventory, and debts while respecting your Settings preferences.',
                                  isAr,
                                ),
                              ),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: quickPrompts
                                    .map(
                                      (p) => ActionChip(
                                        avatar: const Icon(Icons.auto_awesome_outlined,
                                            size: 16),
                                        label: Text(p),
                                        onPressed: () => _ask(
                                          p,
                                          isAr: isAr,
                                          books: books,
                                          currency: settings.cur,
                                          items: items,
                                          debts: debts,
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                              const SizedBox(height: 10),
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: _messages.isEmpty
                                      ? Column(
                                          children: [
                                            Icon(Icons.forum_outlined,
                                                size: 36, color: cs.outline),
                                            const SizedBox(height: 8),
                                            Text(
                                              isAr
                                                  ? 'اختر سؤالاً سريعاً أعلاه أو اكتب استفسارك بالأسفل'
                                                  : 'Pick a quick prompt above or type your question below',
                                              style: TextStyle(
                                                  color: cs.onSurfaceVariant,
                                                  fontSize: 13),
                                            ),
                                          ],
                                        )
                                      : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Align(
                                              alignment: AlignmentDirectional
                                                  .centerEnd,
                                              child: TextButton.icon(
                                                onPressed: () {
                                                  HapticFeedback.lightImpact();
                                                  setState(
                                                      () => _messages.clear());
                                                },
                                                icon: const Icon(
                                                    Icons.delete_sweep_outlined,
                                                    size: 17),
                                                label: Text(isAr
                                                    ? 'مسح المحادثة'
                                                    : 'Clear Chat'),
                                              ),
                                            ),
                                            ..._messages.map((m) {
                                              return Align(
                                                alignment: m.isUser
                                                    ? AlignmentDirectional
                                                        .centerEnd
                                                    : AlignmentDirectional
                                                        .centerStart,
                                                child: Container(
                                                  margin: const EdgeInsets.only(
                                                      bottom: 8),
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 12,
                                                      vertical: 9),
                                                  decoration: BoxDecoration(
                                                    color: m.isUser
                                                        ? cs.primaryContainer
                                                        : cs.surfaceContainerHighest,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(m.text),
                                                      if (!m.isUser)
                                                        Align(
                                                          alignment:
                                                              AlignmentDirectional
                                                                  .centerEnd,
                                                          child: IconButton(
                                                            visualDensity:
                                                                VisualDensity
                                                                    .compact,
                                                            padding:
                                                                EdgeInsets.zero,
                                                            constraints:
                                                                const BoxConstraints(),
                                                            tooltip: isAr
                                                                ? 'نسخ الرد'
                                                                : 'Copy',
                                                            icon: const Icon(
                                                                Icons.copy_outlined,
                                                                size: 14),
                                                            onPressed: () {
                                                              Clipboard.setData(
                                                                  ClipboardData(
                                                                      text: m
                                                                          .text));
                                                              ScaffoldMessenger
                                                                      .of(context)
                                                                  .showSnackBar(
                                                                SnackBar(
                                                                  content: Text(isAr
                                                                      ? 'تم نسخ الرد'
                                                                      : 'Reply copied'),
                                                                  duration:
                                                                      const Duration(
                                                                          seconds:
                                                                              1),
                                                                ),
                                                              );
                                                            },
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            }),
                                          ],
                                        ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _queryCtrl,
                                      maxLength: 300,
                                      decoration: InputDecoration(
                                        hintText: isAr
                                            ? 'اسأل عن السيولة، الربح، الزكاة، التوقعات، أو اكتب معاملة...'
                                            : 'Ask about cash, profit, zakat, forecast, or type a transaction...',
                                        border: const OutlineInputBorder(),
                                      ),
                                      onSubmitted: (v) => _ask(
                                        v,
                                        isAr: isAr,
                                        books: books,
                                        currency: settings.cur,
                                        items: items,
                                        debts: debts,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton.icon(
                                    onPressed: () => _ask(
                                      _queryCtrl.text,
                                      isAr: isAr,
                                      books: books,
                                      currency: settings.cur,
                                      items: items,
                                      debts: debts,
                                    ),
                                    icon: const Icon(Icons.send_outlined),
                                    label: Text(isAr ? 'اسأل' : 'Ask'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              _SectionHeaderWithHelp(
                                title: isAr
                                    ? 'محاكي السيناريوهات (ماذا لو؟)'
                                    : 'What-If Scenario Simulator',
                                subtitle: isAr
                                    ? 'اختبر أثر تغيّر المبيعات والمصروفات وتحصيل الديون على صحتك المالية'
                                    : 'Simulate revenue, expense, and collection shifts in real time',
                                onHelp: () => _showHelpDialog(
                                  isAr
                                      ? 'كيف تستخدم محاكي السيناريوهات؟'
                                      : 'How to use the What-If Simulator',
                                  isAr
                                      ? 'حرّك المنزلقات لمعرفة كيف سيتغير صافي الربح والسيولة ومؤشر الصحة المالية إذا زدت مبيعاتك أو خفّضت مصروفاتك أو حصّلت جزءاً من الذمم—دون أي تعديل على دفترك الفعلي.'
                                      : 'Adjust sliders to preview the impact on Net Profit, Cash, and Health Score without modifying your actual ledger.',
                                  isAr,
                                ),
                              ),
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${isAr ? 'تغير الإيرادات' : 'Revenue Change'}: ${_simRevPct >= 0 ? '+' : ''}${_simRevPct.round()}%',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                      Slider(
                                        value: _simRevPct,
                                        min: -50,
                                        max: 100,
                                        divisions: 30,
                                        onChanged: (v) =>
                                            setState(() => _simRevPct = v),
                                      ),
                                      Text(
                                        '${isAr ? 'تغير المصروفات' : 'Expense Change'}: ${_simExpPct >= 0 ? '+' : ''}${_simExpPct.round()}%',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                      Slider(
                                        value: _simExpPct,
                                        min: -50,
                                        max: 100,
                                        divisions: 30,
                                        onChanged: (v) =>
                                            setState(() => _simExpPct = v),
                                      ),
                                      Text(
                                        '${isAr ? 'تحصيل ذمم إضافية' : 'Collect Receivables'}: ${_simCollectAmt.round()} ${settings.cur}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                      Slider(
                                        value: _simCollectAmt,
                                        min: 0,
                                        max: 50000,
                                        divisions: 25,
                                        onChanged: (v) =>
                                            setState(() => _simCollectAmt = v),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Wrap(
                                              spacing: 8,
                                              runSpacing: 6,
                                              children: [
                                                _MetricPill(
                                                  label: isAr
                                                      ? 'النتيجة المتوقعة'
                                                      : 'Sim Score',
                                                  value:
                                                      '${sim.projectedScore}/100',
                                                ),
                                                _MetricPill(
                                                  label: isAr
                                                      ? 'صافي الربح'
                                                      : 'Sim Net',
                                                  value:
                                                      '${sim.projectedNet.toStringAsFixed(0)} ${settings.cur}',
                                                ),
                                                _MetricPill(
                                                  label: isAr
                                                      ? 'السيولة'
                                                      : 'Sim Cash',
                                                  value:
                                                      '${sim.projectedCash.toStringAsFixed(0)} ${settings.cur}',
                                                ),
                                              ],
                                            ),
                                          ),
                                          TextButton.icon(
                                            onPressed: () => setState(() {
                                              _simRevPct = 0;
                                              _simExpPct = 0;
                                              _simCollectAmt = 0;
                                            }),
                                            icon: const Icon(Icons.restart_alt_outlined,
                                                size: 18),
                                            label: Text(
                                                isAr ? 'إعادة ضبط' : 'Reset'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // ==================== TAB 3: SMART ENTRY BUILDER ====================
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 920),
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                            children: [
                              _SectionHeaderWithHelp(
                                title: isAr
                                    ? 'مولّد القيود من اللغة الطبيعية'
                                    : 'Natural-Language Journal Builder',
                                subtitle: isAr
                                    ? 'اكتب وصف المعاملة والمبلغ ليتم بناء القيد المزدوج المتوازن تلقائياً'
                                    : 'Describe any transaction and amount to auto-build a balanced double entry',
                                onHelp: () => _showHelpDialog(
                                  isAr
                                      ? 'كيف يتم بناء القيد تلقائياً؟'
                                      : 'How Smart Entry Builder works',
                                  isAr
                                      ? '1. يستخرج المبلغ تلقائياً (يدعم الأرقام العربية والإنجليزية).\n'
                                          '2. يطابق كلماتك مع قواعدك المخصصة في الإعدادات، ثم مع أنماط قيودك السابقة، ثم القواعد المحاسبية.\n'
                                          '3. يحدد وسيلة السداد (بنكك 1020، نقد 1010، أو آجل) ويبني طرفي المدين والدائن.'
                                      : '1. Extracts amount (Arabic-Indic & Western numerals).\n'
                                          '2. Matches custom Settings rules, historical patterns, and accounting rules.\n'
                                          '3. Assigns settlement rail (Bank 1020, Cash 1010, or Credit) to build balanced Debit/Credit lines.',
                                  isAr,
                                ),
                              ),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: nlExamples
                                    .map(
                                      (ex) => ActionChip(
                                        avatar: const Icon(
                                            Icons.lightbulb_outline,
                                            size: 16),
                                        label: Text(ex),
                                        onPressed: () => setState(
                                            () => _nlEntryCtrl.text = ex),
                                      ),
                                    )
                                    .toList(),
                              ),
                              const SizedBox(height: 10),
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      TextField(
                                        controller: _nlEntryCtrl,
                                        maxLength: 200,
                                        onChanged: (_) => setState(() {}),
                                        decoration: InputDecoration(
                                          prefixIcon:
                                              const Icon(Icons.auto_awesome_outlined),
                                          hintText: isAr
                                              ? 'مثال: دفع إيجار المحل ١٥٠٠٠ عبر بنكك'
                                              : 'e.g., Paid shop rent 1500 via bank',
                                          border: const OutlineInputBorder(),
                                        ),
                                      ),
                                      if (parsedDraft != null) ...[
                                        const SizedBox(height: 12),
                                        Container(
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: cs.primaryContainer
                                                .withOpacity(0.38),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                                color: cs.primary
                                                    .withOpacity(0.25)),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Icon(
                                                    parsedDraft
                                                            .learnedFromHistory
                                                        ? Icons.psychology_outlined
                                                        : Icons.auto_awesome_outlined,
                                                    size: 18,
                                                    color: cs.primary,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                    child: Text(
                                                      '${isAr ? parsedDraft.reasonAr : parsedDraft.reasonEn} (${isAr ? {'high': 'ثقة عالية', 'medium': 'ثقة متوسطة'}[parsedDraft.confidenceLabel] ?? 'ثقة منخفضة' : {'high': 'High confidence', 'medium': 'Medium confidence'}[parsedDraft.confidenceLabel] ?? 'Low confidence'})',
                                                      style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: cs.primary),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const Divider(height: 16),
                                              Table(
                                                columnWidths: const {
                                                  0: FlexColumnWidth(1.2),
                                                  1: FlexColumnWidth(2.6),
                                                  2: FlexColumnWidth(1.4),
                                                },
                                                children: [
                                                  TableRow(
                                                    children: [
                                                      Text(
                                                          isAr
                                                              ? 'مدين'
                                                              : 'Debit',
                                                          style: const TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700)),
                                                      Text(
                                                          '${parsedDraft.debitCode} ${parsedDraft.debitName}'),
                                                      Text(
                                                          '${parsedDraft.amount.toStringAsFixed(2)} ${settings.cur}',
                                                          style: const TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700)),
                                                    ],
                                                  ),
                                                  TableRow(
                                                    children: [
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(top: 6),
                                                        child: Text(
                                                            isAr
                                                                ? 'دائن'
                                                                : 'Credit',
                                                            style: const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700)),
                                                      ),
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(top: 6),
                                                        child: Text(
                                                            '${parsedDraft.creditCode} ${parsedDraft.creditName}'),
                                                      ),
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(top: 6),
                                                        child: Text(
                                                            '${parsedDraft.amount.toStringAsFixed(2)} ${settings.cur}',
                                                            style: const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700)),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              AiFeedbackBar(
                                                key: ValueKey(
                                                    '${parsedDraft.desc}|${parsedDraft.debitCode}|${parsedDraft.creditCode}'),
                                                description: parsedDraft.desc,
                                                debitCode: parsedDraft.debitCode,
                                                creditCode: parsedDraft.creditCode,
                                                isAr: isAr,
                                              ),
                                              const SizedBox(height: 12),
                                              Align(
                                                alignment: AlignmentDirectional
                                                    .centerEnd,
                                                child: (RolePermissions.canPost(ref
                                                            .watch(
                                                                activeUserProvider)
                                                            .role) &&
                                                        settings
                                                            .aiAllowAutoPosting)
                                                    ? FilledButton.icon(
                                                        onPressed: () =>
                                                            _postParsedDraft(
                                                                parsedDraft,
                                                                isAr,
                                                                settings.cur),
                                                        icon: const Icon(Icons
                                                            .check_circle_outline),
                                                        label: Text(isAr
                                                            ? 'معاينة وترحيل القيد'
                                                            : 'Review & Post Entry'),
                                                      )
                                                    : TextButton.icon(
                                                        onPressed: () => context
                                                            .push('/settings'),
                                                        icon: const Icon(
                                                            Icons.lock_outline,
                                                            size: 16),
                                                        label: Text(
                                                          isAr
                                                              ? 'وضع المعاينة الآمن (فعّل الترحيل من الإعدادات)'
                                                              : 'Safe preview mode (enable direct posting in Settings)',
                                                        ),
                                                      ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionHeaderWithHelp extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onHelp;

  const _SectionHeaderWithHelp({
    required this.title,
    required this.subtitle,
    required this.onHelp,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: isAr ? 'شرح' : 'Explain',
            icon: Icon(Icons.info_outlined, size: 19, color: cs.primary),
            onPressed: onHelp,
          ),
        ],
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  final String label;
  final String value;
  const _MetricPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}


/// Backtest summary under the projection chart: what was used, how accurate it
/// was, and every caveat that applies (spec §8.4, phase 6).
class _ForecastValidationCard extends StatelessWidget {
  final ForecastAssessment assessment;
  final bool isAr;
  final String cur;
  const _ForecastValidationCard(
      {required this.assessment, required this.isAr, required this.cur});

  String _grade(ForecastGrade g) => switch (g) {
        ForecastGrade.good => isAr ? 'جيدة' : 'Good',
        ForecastGrade.fair => isAr ? 'مقبولة' : 'Fair',
        ForecastGrade.poor => isAr ? 'ضعيفة' : 'Poor',
        ForecastGrade.unrated => isAr ? 'غير مقاسة بعد' : 'Not measured yet',
      };

  String _pct(double? v) => v == null ? '—' : '${(v * 100).toStringAsFixed(0)}%';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final a = assessment;
    if (!a.canDisplay) return const SizedBox.shrink();
    final r = a.revenue!.h1.ols;
    final x = a.expenses!.h1.ols;
    final band = a.revenue!.h1.band;
    final warnings = isAr ? a.warningsAr() : a.warningsEn();
    final small = TextStyle(fontSize: 12, color: cs.onSurfaceVariant);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAr
                  ? 'جودة التوقع: ${_grade(a.overallGrade)}'
                  : 'Forecast quality: ${_grade(a.overallGrade)}',
              style: TextStyle(fontWeight: FontWeight.w800, color: cs.primary),
            ),
            const SizedBox(height: 4),
            Text(
              isAr
                  ? 'البيانات: ${a.monthsUsed} شهراً مكتملاً (${a.firstMonth} → ${a.lastMonth})'
                  : 'Data: ${a.monthsUsed} completed months (${a.firstMonth} → ${a.lastMonth})',
              style: small,
            ),
            if (r != null && x != null) ...[
              Text(
                isAr
                    ? 'اختبار رجعي لشهر واحد (${r.count} فترات) — الإيرادات: MAE ${r.mae.toStringAsFixed(0)} $cur، WAPE ${_pct(r.wape)} | المصروفات: MAE ${x.mae.toStringAsFixed(0)} $cur، WAPE ${_pct(x.wape)}'
                    : '1-month backtest (${r.count} folds) — Revenue: MAE ${r.mae.toStringAsFixed(0)} $cur, WAPE ${_pct(r.wape)} | Expenses: MAE ${x.mae.toStringAsFixed(0)} $cur, WAPE ${_pct(x.wape)}',
                style: small,
              ),
            ],
            if (band != null)
              Text(
                isAr
                    ? 'النطاق: ${(band.level * 100).toStringAsFixed(0)}% اسمياً؛ التغطية المقاسة ${_pct(band.coverage)} على ${band.coverageTests} فترات لاحقة'
                    : 'Range: ${(band.level * 100).toStringAsFixed(0)}% nominal; measured coverage ${_pct(band.coverage)} over ${band.coverageTests} later folds',
                style: small,
              ),
            for (final w in warnings) ...[
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 14, color: cs.outline),
                  const SizedBox(width: 6),
                  Expanded(child: Text(w, style: small)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
