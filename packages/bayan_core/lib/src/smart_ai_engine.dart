import 'dart:math' as math;

import 'accounting_books.dart';
import 'business.dart';
import 'erp_suite.dart';
import 'erp_engine.dart';
import 'smart_ai_text.dart';
import 'ai/anomaly_detector.dart';
import 'ai/duplicate_detector.dart';
import 'ai/forecast_evaluator.dart';

class SmartInsight {
  final String titleAr;
  final String titleEn;
  final String detailAr;
  final String detailEn;
  final String severity; // 'good' | 'warn' | 'alert'
  final String? actionRoute;
  final String? actionLabelAr;
  final String? actionLabelEn;

  const SmartInsight({
    required this.titleAr,
    required this.titleEn,
    required this.detailAr,
    required this.detailEn,
    this.severity = 'good',
    this.actionRoute,
    this.actionLabelAr,
    this.actionLabelEn,
  });
}

class SmartForecastPoint {
  final String labelAr;
  final String labelEn;
  final double projectedRevenue;
  final double projectedExpenses;
  final double confidenceLow;
  final double confidenceHigh;

  /// Month being forecast ('YYYY-MM'); empty for legacy callers.
  final String monthIso;

  /// True only when the revenue range was sized from backtest errors and its
  /// coverage was measured (see [ForecastEvaluator]). Otherwise
  /// [confidenceLow]/[confidenceHigh] are meaningless and must not be drawn.
  final bool hasBand;

  /// Nominal level of the range (e.g. 0.8), 0 when [hasBand] is false.
  final double bandLevel;

  const SmartForecastPoint({
    required this.labelAr,
    required this.labelEn,
    required this.projectedRevenue,
    required this.projectedExpenses,
    this.confidenceLow = 0,
    this.confidenceHigh = 0,
    this.monthIso = '',
    this.hasBand = false,
    this.bandLevel = 0,
  });

  double get projectedNet => projectedRevenue - projectedExpenses;
}

class ExpenseDriver {
  final String code;
  final String name;
  final double amount;
  final double sharePct;

  const ExpenseDriver({
    required this.code,
    required this.name,
    required this.amount,
    required this.sharePct,
  });
}

class SmartHealthReport {
  final int score; // 0..100
  final List<SmartInsight> insights;
  final List<MonthlyRevExp> historicalSeries;
  final List<SmartForecastPoint> forecast;
  final List<ExpenseDriver> topExpenses;
  final double cashTotal;
  final double revenueTotal;
  final double expenseTotal;
  final double netProfit;
  final double monthlyBurn;
  final double runwayMonths;
  final SectorBenchmark benchmark;
  final double marginPct;

  /// Validation of the revenue/expense projection (null for legacy callers).
  final ForecastAssessment? forecastAssessment;

  const SmartHealthReport({
    required this.score,
    required this.insights,
    this.historicalSeries = const [],
    required this.forecast,
    this.topExpenses = const [],
    required this.cashTotal,
    required this.revenueTotal,
    required this.expenseTotal,
    required this.netProfit,
    this.monthlyBurn = 0,
    this.runwayMonths = 0,
    this.benchmark = const SectorBenchmark(
      sector: 'general',
      nameAr: 'عام (متوسط السوق)',
      nameEn: 'General (Market Average)',
      netMarginPct: 9.7,
      grossMarginPct: 37.8,
    ),
    this.marginPct = 0,
    this.forecastAssessment,
  });
}

class AccountSuggestion {
  final String code;
  final String name;
  final double confidence;
  final String reasonAr;
  final String reasonEn;
  final bool learnedFromHistory;

  const AccountSuggestion({
    required this.code,
    required this.name,
    required this.confidence,
    required this.reasonAr,
    required this.reasonEn,
    this.learnedFromHistory = false,
  });

  /// Always false for now: [confidence] is a heuristic score used for ranking
  /// and thresholds, not a statistically calibrated probability.
  bool get isCalibrated => false;

  /// Coarse, honest label to show users instead of a percentage.
  String get confidenceLabel => smartConfidenceLabel(confidence);
}

/// Maps an uncalibrated score to 'high' | 'medium' | 'low'.
String smartConfidenceLabel(double score) =>
    score >= 0.90 ? 'high' : (score >= 0.75 ? 'medium' : 'low');

class ParsedJournalDraft {
  final String date;
  final String desc;
  final String debitCode;
  final String debitName;
  final String creditCode;
  final String creditName;
  final double amount;
  final double confidence;
  final bool learnedFromHistory;
  final String reasonAr;
  final String reasonEn;

  /// Fields the engine could not determine reliably and the user must review,
  /// e.g. 'amount', 'date', 'direction'.
  final List<String> uncertainFields;

  /// Explicit ISO-like currency and labelled reference found in the text.
  final String? currency;
  final String? reference;

  const ParsedJournalDraft({
    required this.date,
    required this.desc,
    required this.debitCode,
    required this.debitName,
    required this.creditCode,
    required this.creditName,
    required this.amount,
    required this.confidence,
    this.learnedFromHistory = false,
    required this.reasonAr,
    required this.reasonEn,
    this.uncertainFields = const [],
    this.currency,
    this.reference,
  });

  /// See [AccountSuggestion.confidenceLabel].
  String get confidenceLabel => smartConfidenceLabel(confidence);

  bool get needsReview => uncertainFields.isNotEmpty;
}

class SimulationResult {
  final double projectedRevenue;
  final double projectedExpenses;
  final double projectedNet;
  final double projectedCash;
  final double projectedRunwayMonths;
  final int projectedScore;

  const SimulationResult({
    required this.projectedRevenue,
    required this.projectedExpenses,
    required this.projectedNet,
    required this.projectedCash,
    required this.projectedRunwayMonths,
    required this.projectedScore,
  });
}

class SmartProcessingTerms {
  static const String shortDisclosureAr =
      'ميزة معالجة محلية 100% (خوارزميات إحصائية وقواعد محاسبية داخل جهازك) — وليست نموذج ذكاء اصطناعي سحابي ولا تصل لبياناتك خارجياً.';
  static const String shortDisclosureEn =
      '100% on-device local processing (statistical algorithms & accounting rules) — not a cloud AI model and never accesses or transmits your data externally.';

  static const String fullTermsAr =
      'شروط الاستخدام والإفصاح الأمني لميزة المعالجة الذكية:\n\n'
      '1. طبيعة التقنية: هذه الميزة هي محرك معالجة ذكية محلي يعتمد على قواعد محاسبية وخوارزميات إحصائية (مثل الإحصاء المتين MAD/IQR وتطابق الأنماط) داخل جهازك فقط، وليست نموذج ذكاء اصطناعي خارجي (LLM) ولا تتصل بأي خادم.\n'
      '2. خصوصية البيانات: تتم جميع التحليلات في الذاكرة المحلية لجهازك دون إرسال أو مشاركة أي قيود أو فواتير أو بيانات عملاء.\n'
      '3. المسؤولية المحاسبية: جميع الاقتراحات والتوقعات وتقديرات الزكاة ومؤشر الصحة المالية هي أدوات مساعدة استرشادية فقط، ويجب مراجعتها واعتمادها من المحاسب المسؤول.\n'
      '4. الصلاحيات والتحكم: يمكنك تفعيل الميزة أو إيقافها أو ضبط صلاحية الترحيل المباشر في أي وقت من الإعدادات، وتخضع جميع العمليات لصلاحيات دور المستخدم (RBAC).\n'
      '5. بيانات المقارنة القطاعية: متوسطات هامش الربح لكل قطاع مأخوذة من قاعدة بيانات علنية (NYU Stern / Damodaran Online) ومُضمّنة داخل التطبيق وقت البناء؛ تُستخدم للمقارنة الاسترشادية فقط دون أي اتصال بالإنترنت أثناء الاستخدام.';

  static const String fullTermsEn =
      'Smart Processing Terms of Use & Security Disclosure:\n\n'
      '1. Technology Scope: This feature is a 100% local smart processing engine using deterministic accounting rules and statistical algorithms (e.g., robust MAD/IQR statistics & pattern matching) on your device. It is NOT a cloud AI/LLM model and makes zero external network calls.\n'
      '2. Data Privacy: All computations run locally in device memory; no journal entries, invoices, or customer records ever leave your device.\n'
      '3. Accounting Responsibility: Suggestions, forecasts, Zakat estimates, and health scores are advisory aids only and do not replace professional accounting review.\n'
      '4. Access Control & Governance: You can enable, disable, or restrict direct posting at any time in Settings. All actions remain strictly governed by user role permissions (RBAC).\n'
      '5. Sector Benchmark Data: Per-sector profit-margin averages come from a public dataset (NYU Stern / Damodaran Online), bundled into the app at build time; used only for advisory comparison, with no network access at runtime.';
}

/// Reference-only sector profitability benchmark used to calibrate the local
/// health-score model against real-world norms, without any network access.
class SectorBenchmark {
  final String sector;
  final String nameAr;
  final String nameEn;
  final double netMarginPct;
  final double grossMarginPct;

  const SectorBenchmark({
    required this.sector,
    required this.nameAr,
    required this.nameEn,
    required this.netMarginPct,
    required this.grossMarginPct,
  });
}

/// Approximate net/gross profit-margin medians per business sector, compiled
/// from the public, periodically-updated industry-margin dataset maintained
/// by NYU Stern School of Business (Damodaran Online —
/// pages.stern.nyu.edu/~adamodar/New_Home_Page/datafile/margin.html).
///
/// The table is bundled inside the app at build time ("trained" once from an
/// internet-hosted reference database) so the comparison always runs fully
/// offline afterwards. It is a coarse, advisory benchmark only — not a
/// substitute for a sector-specific professional valuation.
const Map<String, SectorBenchmark> kSectorBenchmarks = {
  'general': SectorBenchmark(
    sector: 'general',
    nameAr: 'عام (متوسط السوق)',
    nameEn: 'General (Market Average)',
    netMarginPct: 9.7,
    grossMarginPct: 37.8,
  ),
  'retail': SectorBenchmark(
    sector: 'retail',
    nameAr: 'تجارة وتجزئة',
    nameEn: 'Retail',
    netMarginPct: 5.6,
    grossMarginPct: 33.2,
  ),
  'services': SectorBenchmark(
    sector: 'services',
    nameAr: 'خدمات',
    nameEn: 'Business & Consumer Services',
    netMarginPct: 7.0,
    grossMarginPct: 33.4,
  ),
  'contracting': SectorBenchmark(
    sector: 'contracting',
    nameAr: 'مقاولات وإنشاءات',
    nameEn: 'Engineering & Construction',
    netMarginPct: 5.9,
    grossMarginPct: 15.5,
  ),
};

SectorBenchmark _benchmarkFor(String sector) =>
    kSectorBenchmarks[sector] ?? kSectorBenchmarks['general']!;

class AiUserProfile {
  static const int maxInstructionsLen = 500;
  static const int maxMappingsLen = 1000;
  static const int maxCustomRules = 30;
  static final RegExp _safeCodeRe = RegExp(r'^[A-Za-z0-9_-]{2,16}$');

  final bool enabled;
  final bool consentAccepted;
  final bool learnFromHistory;
  final bool allowAutoPosting;
  final String sensitivityLevel; // 'conservative' | 'balanced' | 'aggressive'
  final String sector; // 'general' | 'retail' | 'services' | 'contracting'
  final String customInstructions;
  final String customMappingsText;

  const AiUserProfile({
    this.enabled = true,
    this.consentAccepted = true,
    this.learnFromHistory = true,
    this.allowAutoPosting = false,
    this.sensitivityLevel = 'balanced',
    this.sector = 'general',
    this.customInstructions = '',
    this.customMappingsText = '',
  });

  bool get isActive => enabled && consentAccepted;

  double get minConfidence => switch (sensitivityLevel) {
        'conservative' => 0.85,
        'aggressive' => 0.60,
        _ => 0.72,
      };

  double get zScoreThreshold => switch (sensitivityLevel) {
        'conservative' => 2.5,
        'aggressive' => 1.6,
        _ => 2.0,
      };

  /// Parses validated "keyword=code" or "keyword:code" pairs (bounded to prevent DoS/injection).
  Map<String, String> parsedMappings() {
    final out = <String, String>{};
    final safeText = BayanSmartAiEngine.sanitizeInput(
      customMappingsText,
      maxLen: maxMappingsLen,
    );
    if (safeText.isEmpty) return out;
    final parts = safeText.split(RegExp(r'[,\n;،]+'));
    for (final raw in parts) {
      if (out.length >= maxCustomRules) break;
      final sep = raw.contains('=') ? '=' : (raw.contains(':') ? ':' : '');
      if (sep.isEmpty) continue;
      final idx = raw.indexOf(sep);
      final kw = raw.substring(0, idx).trim();
      final code = raw.substring(idx + 1).trim();
      if (kw.length >= 2 && kw.length <= 40 && _safeCodeRe.hasMatch(code)) {
        out[kw] = code;
      }
    }
    return out;
  }
}

/// Semantic keyword rule. A rule never names an account by a hard-coded code
/// alone: it is resolved against the *actual* chart of accounts, by default
/// code only when that account really is the expected kind, otherwise by name
/// hints, and always restricted to the expected account type. When no account
/// qualifies the rule does not fire (the engine abstains).
class _KeywordRule {
  final String id;
  final String defaultCode;
  final String defaultName;
  final String type; // A, L, E, R, X
  final int priority; // 4 depreciation, 3 subject, 2 generic expense, 1 counterpart, 0 settlement
  final List<String> nameHints;
  final List<String> excludeHints;
  final List<String> keywords;

  const _KeywordRule({
    required this.id,
    required this.defaultCode,
    required this.defaultName,
    required this.type,
    required this.priority,
    required this.nameHints,
    this.excludeHints = const [],
    required this.keywords,
  });

  bool get isSettlement => priority == 0;
}

class _RuleHit {
  final _KeywordRule rule;
  final Account account;
  final String keyword;
  const _RuleHit(this.rule, this.account, this.keyword);
}

class _HistoryHit {
  final String code;
  final double score;
  final int hits;
  const _HistoryHit(this.code, this.score, this.hits);
}

class BayanSmartAiEngine {
  static const _KeywordRule _ruleRent = _KeywordRule(
    id: 'rent',
    defaultCode: '5100',
    defaultName: 'Rent expense',
    type: 'X',
    priority: 3,
    nameHints: ['rent', 'ايجار', 'اجار'],
    keywords: ['ايجار', 'إيجار', 'اجار', 'rent', 'lease'],
  );
  static const _KeywordRule _ruleSalary = _KeywordRule(
    id: 'salary',
    defaultCode: '5110',
    defaultName: 'Salaries expense',
    type: 'X',
    priority: 3,
    nameHints: ['salar', 'payroll', 'wage', 'رواتب', 'راتب', 'اجور'],
    keywords: [
      'راتب',
      'رواتب',
      'مرتب',
      'مرتبات',
      'اجور',
      'أجور',
      'حافز',
      'salary',
      'payroll',
      'wage'
    ],
  );
  static const _KeywordRule _ruleDepreciation = _KeywordRule(
    id: 'depreciation',
    defaultCode: '5130',
    defaultName: 'Depreciation expense',
    type: 'X',
    priority: 4, // "depreciation of the car" is depreciation, not the asset
    nameHints: ['depreciation', 'اهلاك', 'استهلاك'],
    keywords: ['اهلاك', 'إهلاك', 'استهلاك', 'depreciation'],
  );
  static const _KeywordRule _ruleUtilities = _KeywordRule(
    id: 'utilities',
    defaultCode: '5120',
    defaultName: 'Utilities expense',
    type: 'X',
    priority: 3,
    nameHints: ['utilit', 'مرافق', 'كهرباء', 'خدمات عامه'],
    keywords: [
      'كهرباء',
      'ماء',
      'مياه',
      'انترنت',
      'إنترنت',
      'اتصالات',
      'electricity',
      'water',
      'internet',
      'utility',
      'utilities',
    ],
  );
  static const _KeywordRule _ruleOtherSpecific = _KeywordRule(
    id: 'other_specific',
    defaultCode: '5150',
    defaultName: 'Other expenses',
    type: 'X',
    priority: 3,
    nameHints: ['other expense', 'اخرى', 'متنوع', 'عموميه', 'general'],
    keywords: [
      'وقود',
      'بنزين',
      'صيانه',
      'صيانة',
      'قرطاسيه',
      'قرطاسية',
      'مواصلات',
      'نقل',
      'شحن',
      'ضيافه',
      'ضيافة',
      'نظافه',
      'نظافة',
      'fuel',
      'maintenance',
      'shipping',
      'stationery',
    ],
  );
  static const _KeywordRule _ruleOtherGeneric = _KeywordRule(
    id: 'other_generic',
    defaultCode: '5150',
    defaultName: 'Other expenses',
    type: 'X',
    priority: 2,
    nameHints: ['other expense', 'اخرى', 'متنوع', 'عموميه', 'general'],
    keywords: ['مصروف', 'مصاريف', 'مصروفات', 'expense'],
  );
  static const _KeywordRule _ruleCogs = _KeywordRule(
    id: 'cogs',
    defaultCode: '5010',
    defaultName: 'Cost of goods sold',
    type: 'X',
    priority: 3,
    nameHints: ['cost of goods', 'cogs', 'تكلفه البضاعه', 'تكلفه المبيعات'],
    keywords: [
      'تكلفه',
      'تكلفة',
      'بضاعه',
      'بضاعة',
      'مشتريات',
      'شراء بضاعة',
      'cogs',
      'purchase'
    ],
  );
  static const _KeywordRule _ruleSales = _KeywordRule(
    id: 'sales',
    defaultCode: '4010',
    defaultName: 'Sales revenue',
    type: 'R',
    priority: 3,
    nameHints: ['sales', 'مبيعات'],
    excludeHints: ['return', 'مردود', 'مرتجع'],
    keywords: [
      'مبيعات',
      'بيع',
      'فاتوره مبيعات',
      'فاتورة مبيعات',
      'ايراد',
      'إيراد',
      'تحصيل مبيعات',
      'sale',
      'revenue'
    ],
  );
  static const _KeywordRule _ruleOtherRevenue = _KeywordRule(
    id: 'other_revenue',
    defaultCode: '4100',
    defaultName: 'Other revenue',
    type: 'R',
    priority: 3,
    nameHints: ['other revenue', 'service', 'ايرادات اخرى', 'خدمات', 'عمولات'],
    keywords: [
      'عموله',
      'عمولة',
      'دخل',
      'خدمات',
      'استشاره',
      'استشارة',
      'commission',
      'service',
      'consulting'
    ],
  );
  static const _KeywordRule _ruleReceivable = _KeywordRule(
    id: 'receivable',
    defaultCode: '1100',
    defaultName: 'Accounts receivable',
    type: 'A',
    priority: 1,
    nameHints: ['receivable', 'ذمم مدينه', 'عملاء', 'العملاء'],
    keywords: [
      'عميل',
      'ذمم مدينه',
      'ذمم مدينة',
      'آجل',
      'اجل',
      'customer',
      'receivable'
    ],
  );
  static const _KeywordRule _rulePayable = _KeywordRule(
    id: 'payable',
    defaultCode: '2010',
    defaultName: 'Accounts payable',
    type: 'L',
    priority: 1,
    nameHints: ['payable', 'ذمم دائنه', 'موردين', 'الموردين'],
    excludeHints: ['vat', 'ضريب', 'notes', 'اوراق'],
    keywords: ['مورد', 'ذمم دائنه', 'ذمم دائنة', 'supplier', 'payable'],
  );
  static const _KeywordRule _ruleInventory = _KeywordRule(
    id: 'inventory',
    defaultCode: '1200',
    defaultName: 'Inventory',
    type: 'A',
    priority: 3,
    nameHints: ['inventory', 'مخزون'],
    keywords: ['مخزون', 'صنف', 'جرد', 'بضائع', 'inventory', 'stock'],
  );
  static const _KeywordRule _ruleEquipment = _KeywordRule(
    id: 'equipment',
    defaultCode: '1500',
    defaultName: 'Equipment',
    type: 'A',
    priority: 3,
    nameHints: ['equipment', 'fixed asset', 'معدات', 'اصول ثابته'],
    excludeHints: ['accumulated', 'مجمع'],
    keywords: [
      'اصل',
      'أصل',
      'معدات',
      'سياره',
      'سيارة',
      'جهاز',
      'لابتوب',
      'اثاث',
      'أثاث',
      'asset',
      'equipment',
      'vehicle'
    ],
  );
  static const _KeywordRule _ruleVat = _KeywordRule(
    id: 'vat',
    defaultCode: '2300',
    defaultName: 'VAT payable',
    type: 'L',
    priority: 3,
    nameHints: ['vat', 'tax', 'ضريب', 'زكاه'],
    keywords: [
      'ضريبه',
      'ضريبة',
      'قيمه مضافه',
      'قيمة مضافة',
      'زكاه',
      'زكاة',
      'vat',
      'tax',
      'zakat'
    ],
  );
  static const _KeywordRule _ruleBank = _KeywordRule(
    id: 'bank',
    defaultCode: '1020',
    defaultName: 'Bank',
    type: 'A',
    priority: 0,
    nameHints: ['bank', 'بنك'],
    keywords: [
      'بنك',
      'بنكك',
      'كاشي',
      'فوري',
      'تحويل',
      'ايداع',
      'إيداع',
      'شيك',
      'bank',
      'transfer',
      'wire'
    ],
  );
  static const _KeywordRule _ruleCash = _KeywordRule(
    id: 'cash',
    defaultCode: '1010',
    defaultName: 'Cash',
    type: 'A',
    priority: 0,
    nameHints: ['cash', 'نقد', 'صندوق', 'خزينه'],
    keywords: [
      'نقد',
      'نقدا',
      'نقديه',
      'نقدية',
      'صندوق',
      'كاش',
      'خزينه',
      'خزينة',
      'cash'
    ],
  );

  static const List<_KeywordRule> _rules = [
    _ruleRent,
    _ruleSalary,
    _ruleDepreciation,
    _ruleUtilities,
    _ruleOtherSpecific,
    _ruleOtherGeneric,
    _ruleCogs,
    _ruleSales,
    _ruleOtherRevenue,
    _ruleReceivable,
    _rulePayable,
    _ruleInventory,
    _ruleEquipment,
    _ruleVat,
    _ruleBank,
    _ruleCash,
  ];

  static const List<String> _creditSaleKeywords = [
    'اجل',
    'آجل',
    'على الحساب',
    'credit'
  ];
  static const List<String> _collectionVerbs = [
    'تحصيل',
    'استلام',
    'قبض',
    'استلمنا',
    'collect',
    'collected',
    'received',
    'receipt',
  ];
  static const List<String> _paymentVerbs = [
    'دفع',
    'سداد',
    'سدد',
    'سددنا',
    'دفعنا',
    'pay',
    'paid',
    'payment',
  ];
  static const List<String> _withdrawVerbs = ['سحب', 'withdraw', 'withdrawal'];

  /// Version of the normalization used by this engine (see [SmartTextTools]).
  static const int normalizationVersion = SmartTextTools.normalizationVersion;

  /// Strips control characters and bounds input length to prevent DoS or injection.
  static String sanitizeInput(String raw, {int maxLen = 300}) =>
      SmartTextTools.sanitizeInput(raw, maxLen: maxLen);

  /// Normalizes Arabic & English text for resilient matching and tokenization.
  static String normalizeText(String input) => SmartTextTools.normalize(input);

  static List<String> _tokenize(String text) => SmartTextTools.tokenize(text);

  /// Extracts the primary numeric amount from natural-language text.
  /// Dates, labelled reference numbers and percentages are not read as money.
  static double? extractAmount(String text) =>
      SmartTextTools.extract(text).amount;

  /// Extracts amount, currency, date and reference separately.
  static ExtractedTransactionFields extractFields(String text) =>
      SmartTextTools.extract(text);

  // ------------------------------------------------------------ resolution

  static bool _containsAnyHint(String normName, List<String> hints) {
    for (final h in hints) {
      final nh = normalizeText(h);
      if (nh.isNotEmpty && normName.contains(nh)) return true;
    }
    return false;
  }

  /// Resolves a rule to a real account in [accounts], or null.
  static Account? _resolveRule(_KeywordRule r, List<Account> accounts) {
    bool excluded(String nm) =>
        r.excludeHints.isNotEmpty && _containsAnyHint(nm, r.excludeHints);
    for (final a in accounts) {
      if (a.code == r.defaultCode && a.type == r.type) {
        final nm = normalizeText(a.name);
        if (!excluded(nm) &&
            (nm == normalizeText(r.defaultName) ||
                _containsAnyHint(nm, r.nameHints))) {
          return a;
        }
      }
    }
    for (final a in accounts) {
      if (a.type != r.type) continue;
      final nm = normalizeText(a.name);
      if (excluded(nm)) continue;
      if (_containsAnyHint(nm, r.nameHints)) return a;
    }
    return null;
  }

  static bool _hasAnyKeyword(
      String q, List<String> tokens, Iterable<String> keywords) {
    for (final k in keywords) {
      if (SmartTextTools.hasKeyword(q, tokens, normalizeText(k))) return true;
    }
    return false;
  }

  static String? _firstKeyword(
      String q, List<String> tokens, Iterable<String> keywords) {
    for (final k in keywords) {
      if (SmartTextTools.hasKeyword(q, tokens, normalizeText(k))) return k;
    }
    return null;
  }

  static Set<String> _settlementCodes(List<Account> accounts) {
    final out = <String>{};
    final bank = _resolveRule(_ruleBank, accounts);
    final cash = _resolveRule(_ruleCash, accounts);
    if (bank != null) out.add(bank.code);
    if (cash != null) out.add(cash.code);
    return out;
  }

  /// Picks the winning rule hit. Returns null (abstain) when nothing matched or
  /// when the best-priority hits point at different accounts (a conflict).
  static _RuleHit? _pickRuleHit(List<_RuleHit> hits) {
    if (hits.isEmpty) return null;
    final maxP = hits.map((h) => h.rule.priority).reduce(math.max);
    final top = hits.where((h) => h.rule.priority == maxP).toList();
    final codes = top.map((h) => h.account.code).toSet();
    if (codes.length > 1) return null;
    return top.first;
  }

  // -------------------------------------------------------- classification

  /// Suggests an account for [desc].
  ///
  /// Sources, in order: user custom mappings, learning from the company's own
  /// posted entries (subject accounts only, never cash/bank counterparts), then
  /// accounting keyword rules resolved against the real chart, then account
  /// names. The engine abstains (returns null) when the evidence conflicts or
  /// when the best candidate is below the profile's confidence cut-off.
  ///
  /// [allowedTypes] restricts the answer to account types (A, L, E, R, X) —
  /// for example `{'X'}` when choosing an expense account.
  ///
  /// `confidence` is an *uncalibrated* score used only for thresholds and
  /// ranking; show [AccountSuggestion.confidenceLabel] to users, not a percentage.
  static AccountSuggestion? suggestAccountForDescription(
    String desc,
    List<Account> accounts, {
    AccountingBooks? books,
    AiUserProfile profile = const AiUserProfile(),
    Set<String>? allowedTypes,
  }) {
    if (!profile.isActive) return null;
    final q = normalizeText(desc);
    if (q.length < 2 || accounts.isEmpty) return null;
    final tokens = _tokenize(desc);
    bool typeOk(Account a) =>
        allowedTypes == null || allowedTypes.contains(a.type);

    // 0. User-defined custom keyword -> account mappings (highest priority)
    for (final m in profile.parsedMappings().entries) {
      final nkw = normalizeText(m.key);
      if (nkw.isNotEmpty && q.contains(nkw)) {
        final acct = accounts.where((a) => a.code == m.value).firstOrNull;
        if (acct != null && typeOk(acct)) {
          return AccountSuggestion(
            code: acct.code,
            name: acct.name,
            confidence: 0.97,
            learnedFromHistory: true,
            reasonAr: 'تخصيص المستخدم: "${m.key}"',
            reasonEn: 'Custom rule: "${m.key}"',
          );
        }
      }
    }

    // 1. Learning from the user's own posted entries
    if (profile.learnFromHistory &&
        books != null &&
        books.entries.isNotEmpty &&
        tokens.isNotEmpty) {
      final best = _historicalBest(tokens, accounts, books, typeOk);
      if (best != null) {
        final acct = accounts.where((a) => a.code == best.code).firstOrNull;
        if (acct != null) {
          final conf =
              (0.78 + math.min(0.20, best.score * 0.12)).clamp(0.0, 0.98);
          if (conf >= profile.minConfidence) {
            return AccountSuggestion(
              code: acct.code,
              name: acct.name,
              confidence: conf,
              learnedFromHistory: true,
              reasonAr: 'تعلّم ذاتي من ${best.hits} قيد سابق مشابه',
              reasonEn: 'Learned from ${best.hits} similar past entries',
            );
          }
        }
      }
    }

    // 2. Accounting keyword rules, resolved against the real chart
    final contentHits = <_RuleHit>[];
    final settlementHits = <_RuleHit>[];
    for (final r in _rules) {
      final kw = _firstKeyword(q, tokens, r.keywords);
      if (kw == null) continue;
      final acct = _resolveRule(r, accounts);
      if (acct == null || !typeOk(acct)) continue;
      (r.isSettlement ? settlementHits : contentHits)
          .add(_RuleHit(r, acct, kw));
    }
    final hit = contentHits.isNotEmpty
        ? _pickRuleHit(contentHits)
        : _pickRuleHit(settlementHits);
    if (hit != null) {
      const conf = 0.92;
      if (conf >= profile.minConfidence) {
        return AccountSuggestion(
          code: hit.account.code,
          name: hit.account.name,
          confidence: conf,
          reasonAr: 'تطابق مع كلمة "${hit.keyword}"',
          reasonEn: 'Keyword match on "${hit.keyword}"',
        );
      }
    } else if (contentHits.isNotEmpty || settlementHits.length > 1) {
      return null; // conflicting evidence: abstain
    }

    // 3. Fallback: match against account names (whole words, unique match only)
    final nameMatches = <Account>[];
    for (final a in accounts) {
      if (!typeOk(a)) continue;
      final nm = normalizeText(a.name);
      if (nm.length < 3) continue;
      if (' $q '.contains(' $nm ') || (q.length >= 4 && nm.contains(q))) {
        nameMatches.add(a);
      }
    }
    if (nameMatches.length == 1 && 0.78 >= profile.minConfidence) {
      final a = nameMatches.first;
      return AccountSuggestion(
        code: a.code,
        name: a.name,
        confidence: 0.78,
        reasonAr: 'تطابق مع اسم الحساب',
        reasonEn: 'Matched account name',
      );
    }
    return null;
  }

  static bool _isSettlement(Account a, Set<String> settlementCodes) =>
      settlementCodes.contains(a.code);

  /// Learns which *subject* account (expense / revenue) the company used for
  /// similar descriptions. Cash/bank counterpart lines are ignored, each entry
  /// votes once per account, and the result is dropped when two accounts are
  /// nearly tied.
  static _HistoryHit? _historicalBest(
    List<String> tokens,
    List<Account> accounts,
    AccountingBooks books,
    bool Function(Account) typeOk,
  ) {
    final byCode = {for (final a in accounts) a.code: a};
    final settlement = _settlementCodes(accounts);
    final qSet = tokens.toSet();
    final scores = <String, double>{};
    final hits = <String, int>{};
    for (final e in books.entries) {
      if (e.isReversal) continue;
      final eTokens = _tokenize(e.desc).toSet();
      if (eTokens.isEmpty) continue;
      final overlap = qSet.where(eTokens.contains).length;
      if (overlap == 0) continue;
      final jaccard = overlap / (qSet.length + eTokens.length - overlap);

      final subject = <String>{};
      for (final l in e.lines) {
        final a = byCode[l.code];
        if (a != null && (a.type == 'X' || a.type == 'R')) subject.add(a.code);
      }
      if (subject.isEmpty) {
        for (final l in e.lines) {
          final a = byCode[l.code];
          if (a != null && !_isSettlement(a, settlement)) subject.add(a.code);
        }
      }
      for (final code in subject) {
        scores[code] = (scores[code] ?? 0) + jaccard;
        hits[code] = (hits[code] ?? 0) + 1;
      }
    }
    scores.removeWhere((code, _) {
      final a = byCode[code];
      return a == null || !typeOk(a);
    });
    if (scores.isEmpty) return null;
    final ranked = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final best = ranked.first;
    if (best.value < 0.28) return null;
    if (ranked.length > 1 && ranked[1].value > best.value * 0.85) {
      return null; // near tie: abstain
    }
    return _HistoryHit(best.key, best.value, hits[best.key] ?? 1);
  }

  // ------------------------------------------------------ natural language

  /// Parses a natural-language sentence into a *draft* journal entry.
  ///
  /// The result is only a [ParsedJournalDraft]: it must be reviewed by the user
  /// and posted through the normal validated path. Fields the engine could not
  /// determine reliably are listed in [ParsedJournalDraft.uncertainFields].
  /// Returns null (abstains) instead of inventing accounts that do not exist or
  /// whose type does not fit the transaction.
  static ParsedJournalDraft? parseNaturalLanguageEntry(
    String text,
    List<Account> accounts, {
    AccountingBooks? books,
    String? todayDate,
    AiUserProfile profile = const AiUserProfile(),
  }) {
    if (!profile.isActive) return null;
    final norm = normalizeText(text);
    if (norm.length < 3 || accounts.isEmpty) return null;
    final tokens = _tokenize(text);

    final fields = extractFields(text);
    final uncertain = <String>[];
    final amount = fields.amount ?? 0.0;
    if (fields.amount == null || fields.amountAmbiguous) {
      uncertain.add('amount');
    }
    String date;
    if (fields.date != null) {
      date = fields.date!;
      if (fields.dateAmbiguous) uncertain.add('date');
    } else {
      date = todayDate ?? DateTime.now().toIso8601String().substring(0, 10);
    }
    final desc = sanitizeInput(text, maxLen: 200);
    final byCode = {for (final a in accounts) a.code: a};

    // 1. A past entry with the same shape gives a (debit, credit) pair
    if (profile.learnFromHistory && books != null && books.entries.isNotEmpty) {
      final qSet = tokens.toSet();
      double bestScore = 0;
      JournalEntry? bestEntry;
      final scored = <(JournalEntry, double)>[];
      for (final e in books.entries) {
        if (e.isReversal || e.lines.length != 2) continue;
        final eTokens = _tokenize(e.desc).toSet();
        if (eTokens.isEmpty) continue;
        final overlap = qSet.where(eTokens.contains).length;
        if (overlap == 0) continue;
        final sim = overlap / (qSet.length + eTokens.length - overlap);
        scored.add((e, sim));
        if (sim > bestScore) {
          bestScore = sim;
          bestEntry = e;
        }
      }
      if (bestEntry != null && bestScore >= 0.45) {
        String pairOf(JournalEntry e) {
          final dr = e.lines.where((l) => l.debit.toDouble() > 0).firstOrNull;
          final cr = e.lines.where((l) => l.credit.toDouble() > 0).firstOrNull;
          return '${dr?.code}>${cr?.code}';
        }

        final bestPair = pairOf(bestEntry);
        final conflict = scored.any(
            (s) => s.$2 >= bestScore - 0.05 && pairOf(s.$1) != bestPair);
        final drLine =
            bestEntry.lines.where((l) => l.debit.toDouble() > 0).firstOrNull;
        final crLine =
            bestEntry.lines.where((l) => l.credit.toDouble() > 0).firstOrNull;
        if (!conflict && drLine != null && crLine != null) {
          final drAcct = byCode[drLine.code];
          final crAcct = byCode[crLine.code];
          if (drAcct != null && crAcct != null && drAcct.code != crAcct.code) {
            return ParsedJournalDraft(
              date: date,
              desc: desc,
              debitCode: drAcct.code,
              debitName: drAcct.name,
              creditCode: crAcct.code,
              creditName: crAcct.name,
              amount: amount,
              confidence:
                  (0.82 + math.min(0.16, bestScore * 0.16)).clamp(0.0, 0.98),
              learnedFromHistory: true,
              reasonAr: 'مبني على نمط قيد سابق (${bestEntry.desc})',
              reasonEn: 'Learned from past entry (${bestEntry.desc})',
              uncertainFields: List.unmodifiable(uncertain),
              currency: fields.currency,
              reference: fields.reference,
            );
          }
        }
      }
    }

    // 2. Rule-based classification of the subject account
    final primary = suggestAccountForDescription(text, accounts,
        books: books, profile: profile);
    if (primary == null) return null;
    final pAcct = byCode[primary.code];
    if (pAcct == null) return null;

    final bank = _resolveRule(_ruleBank, accounts);
    final cash = _resolveRule(_ruleCash, accounts);
    final receivable = _resolveRule(_ruleReceivable, accounts);
    final payable = _resolveRule(_rulePayable, accounts);
    final inventory = _resolveRule(_ruleInventory, accounts);
    final equipment = _resolveRule(_ruleEquipment, accounts);

    final isBank = _hasAnyKeyword(norm, tokens, _ruleBank.keywords);
    final isCash = _hasAnyKeyword(norm, tokens, _ruleCash.keywords);
    final isCredit = _hasAnyKeyword(norm, tokens, _creditSaleKeywords);
    final customNorm = normalizeText(profile.customInstructions);
    final preferBank =
        _ruleBank.keywords.any((k) => customNorm.contains(normalizeText(k)));

    Account? settlement;
    if (isBank && !isCash) {
      settlement = bank;
    } else if (isCash && !isBank) {
      settlement = cash;
    } else if (isBank && isCash) {
      return null; // both named: ambiguous
    } else {
      settlement = preferBank ? (bank ?? cash) : (cash ?? bank);
    }

    final hasCollection = _hasAnyKeyword(norm, tokens, _collectionVerbs);
    final hasPayment = _hasAnyKeyword(norm, tokens, _paymentVerbs);
    final hasWithdraw = _hasAnyKeyword(norm, tokens, _withdrawVerbs);

    Account? dr;
    Account? cr;

    if (pAcct.type == 'R') {
      dr = isCredit ? receivable : settlement;
      cr = pAcct;
    } else if (pAcct.type == 'X' ||
        pAcct.code == inventory?.code ||
        pAcct.code == equipment?.code) {
      dr = pAcct;
      cr = isCredit ? payable : settlement;
    } else if (pAcct.code == receivable?.code) {
      // Only a clear collection verb gives a direction.
      if (!hasCollection) return null;
      dr = settlement;
      cr = pAcct;
    } else if (pAcct.type == 'L') {
      // Paying down a liability (supplier, VAT, ...).
      if (!hasPayment) return null;
      dr = pAcct;
      cr = settlement;
    } else if (bank != null && pAcct.code == bank.code && cash != null) {
      // Cash <-> bank movement: direction is a guess, so flag it.
      if (hasWithdraw) {
        dr = cash;
        cr = bank;
      } else {
        dr = bank;
        cr = cash;
      }
      uncertain.add('direction');
    } else {
      return null;
    }

    if (dr == null || cr == null || dr.code == cr.code) return null;

    return ParsedJournalDraft(
      date: date,
      desc: desc,
      debitCode: dr.code,
      debitName: dr.name,
      creditCode: cr.code,
      creditName: cr.name,
      amount: amount,
      confidence: primary.confidence,
      learnedFromHistory: primary.learnedFromHistory,
      reasonAr: primary.reasonAr,
      reasonEn: primary.reasonEn,
      uncertainFields: List.unmodifiable(uncertain),
      currency: fields.currency,
      reference: fields.reference,
    );
  }

  /// Maps the user's sensitivity level to the robust-z threshold. The minimum
  /// sample size is not relaxed by sensitivity (spec 8.2).
  static AnomalyConfig _anomalyConfigFor(AiUserProfile profile) =>
      AnomalyConfig(
        robustZ: switch (profile.sensitivityLevel) {
          'conservative' => 4.5,
          'aggressive' => 2.5,
          _ => 3.5,
        },
      );

  /// Evaluates financial health (0..100), runs robust (MAD/IQR) anomaly detection,
  /// concentration analysis, and a backtested 3-month revenue/expense projection (not cash flow).
  static SmartHealthReport analyzeFinancialHealth({
    required AccountingBooks books,
    List<InventoryItem> items = const [],
    List<Map<String, dynamic>> debts = const [],
    AiUserProfile profile = const AiUserProfile(),
    DateTime? asOf,
  }) {
    final kpis = buildDashboardMetrics(books: books, invoices: const []);
    final cash = kpis.cashBalance;
    final rev = kpis.totalRevenue;
    final exp = kpis.totalExpenses;
    final net = kpis.netProfit;

    var score = 72;
    final insights = <SmartInsight>[];
    final benchmark = _benchmarkFor(profile.sector);
    final marginPct = rev > 0 ? (net / rev) * 100.0 : 0.0;

    // 1. Profitability check
    if (rev > 0) {
      final margin = marginPct;
      if (margin >= 20) {
        score += 14;
        insights.add(
          SmartInsight(
            titleAr: 'هامش ربح قوي (${margin.toStringAsFixed(1)}%)',
            titleEn: 'Strong Profit Margin (${margin.toStringAsFixed(1)}%)',
            detailAr:
                'الأداء التشغيلي ممتاز مع ضبط جيد للتكاليف مقارنة بالإيرادات.',
            detailEn:
                'Operating performance is healthy with well-controlled expenses.',
            severity: 'good',
            actionRoute: '/books/statements',
            actionLabelAr: 'القوائم المالية',
            actionLabelEn: 'Statements',
          ),
        );
      } else if (margin < 0) {
        score -= 22;
        insights.add(
          SmartInsight(
            titleAr: 'صافي خسارة (${net.toStringAsFixed(0)})',
            titleEn: 'Net Loss Detected (${net.toStringAsFixed(0)})',
            detailAr:
                'المصروفات تتجاوز الإيرادات حالياً؛ راجع أكبر بنود المصروفات أو هوامش التسعير.',
            detailEn:
                'Expenses currently exceed revenue; review top cost drivers or pricing.',
            severity: 'alert',
            actionRoute: '/books/statements',
            actionLabelAr: 'مراجعة الدخل',
            actionLabelEn: 'Review Income',
          ),
        );
      } else if (margin < 10) {
        score -= 8;
        insights.add(
          SmartInsight(
            titleAr: 'هامش ربح ضيق (${margin.toStringAsFixed(1)}%)',
            titleEn: 'Tight Margin (${margin.toStringAsFixed(1)}%)',
            detailAr:
                'نسبة المصروفات مرتفعة نسبياً؛ يُنصح بمراجعة الموازنات التقديرية.',
            detailEn:
                'Expense ratio is relatively high; consider reviewing budgets.',
            severity: 'warn',
            actionRoute: '/books/budgets',
            actionLabelAr: 'الموازنات',
            actionLabelEn: 'Budgets',
          ),
        );
      }

      // 1b. Sector benchmark comparison — calibrated against the bundled
      // industry-margin reference table (see kSectorBenchmarks above).
      final benchmarkDiff = margin - benchmark.netMarginPct;
      if (benchmarkDiff >= 3) {
        score += 4;
        insights.add(
          SmartInsight(
            titleAr: 'أداء أعلى من متوسط قطاع ${benchmark.nameAr}',
            titleEn: 'Outperforming the ${benchmark.nameEn} Sector Average',
            detailAr:
                'هامش ربحك ${margin.toStringAsFixed(1)}% مقابل متوسط القطاع '
                '${benchmark.netMarginPct.toStringAsFixed(1)}% (بيانات مرجعية مُضمّنة).',
            detailEn:
                'Your margin of ${margin.toStringAsFixed(1)}% is above the '
                '${benchmark.netMarginPct.toStringAsFixed(1)}% sector average (bundled reference data).',
            severity: 'good',
          ),
        );
      } else if (benchmarkDiff <= -3) {
        score -= 4;
        insights.add(
          SmartInsight(
            titleAr: 'أداء أقل من متوسط قطاع ${benchmark.nameAr}',
            titleEn: 'Below the ${benchmark.nameEn} Sector Average',
            detailAr:
                'هامش ربحك ${margin.toStringAsFixed(1)}% أقل من متوسط القطاع '
                '${benchmark.netMarginPct.toStringAsFixed(1)}%؛ راجع التسعير أو هيكل التكاليف.',
            detailEn:
                'Your margin of ${margin.toStringAsFixed(1)}% trails the '
                '${benchmark.netMarginPct.toStringAsFixed(1)}% sector average; review pricing or costs.',
            severity: 'warn',
            actionRoute: '/books/budgets',
            actionLabelAr: 'الموازنات',
            actionLabelEn: 'Budgets',
          ),
        );
      }
    } else if (books.entries.isEmpty) {
      score = 65;
      insights.add(
        const SmartInsight(
          titleAr: 'ابدأ بتسجيل القيود لتفعيل التعلّم الذاتي',
          titleEn: 'Post entries to train the local AI model',
          detailAr:
              'كلما زادت حركة اليومية والفواتير تعلّم المحرك أنماط حساباتك بدقة أعلى.',
          detailEn:
              'More journal & invoice history trains the local pattern classifier.',
          severity: 'good',
          actionRoute: '/books/journal-entry',
          actionLabelAr: 'قيد جديد',
          actionLabelEn: 'New Entry',
        ),
      );
    }

    // 2. Liquidity & Cash Burn Runway
    final monthsCount =
        kpis.monthlySeries.isEmpty ? 1 : kpis.monthlySeries.length;
    final monthlyBurn = exp > 0 ? (exp / monthsCount) : 0.0;
    final runwayMonths =
        (cash > 0 && monthlyBurn > 0) ? (cash / monthlyBurn) : 0.0;

    if (cash <= 0 && books.entries.isNotEmpty) {
      score -= 15;
      insights.add(
        const SmartInsight(
          titleAr: 'سيولة نقدية حرجة',
          titleEn: 'Critical Cash Liquidity',
          detailAr:
              'رصيد الصندوق والبنك منخفض أو مكشوف؛ سرّع تحصيل الذمم المدينة.',
          detailEn:
              'Cash & Bank balance is low or overdrawn; accelerate receivables collection.',
          severity: 'alert',
          actionRoute: '/business/debts',
          actionLabelAr: 'تحصيل الذمم',
          actionLabelEn: 'Collect Debts',
        ),
      );
    } else if (cash > 0 && monthlyBurn > 0) {
      if (runwayMonths < 1.5) {
        score -= 8;
        insights.add(
          SmartInsight(
            titleAr:
                'تغطية السيولة قصيرة (${runwayMonths.toStringAsFixed(1)} شهر)',
            titleEn:
                'Short Cash Runway (${runwayMonths.toStringAsFixed(1)} mo)',
            detailAr:
                'السيولة المتاحة تغطي أقل من شهر ونصف من متوسط المصروفات.',
            detailEn:
                'Available cash covers less than 1.5 months of average expenses.',
            severity: 'warn',
            actionRoute: '/business/debts',
            actionLabelAr: 'متابعة التحصيل',
            actionLabelEn: 'Receivables',
          ),
        );
      } else {
        score += 6;
        insights.add(
          SmartInsight(
            titleAr:
                'ملاءة نقدية مريحة (${runwayMonths.toStringAsFixed(1)} شهر)',
            titleEn:
                'Healthy Cash Runway (${runwayMonths.toStringAsFixed(1)} mo)',
            detailAr: 'الرصيد النقدي والبنكي يغطي التشغيل لفترة آمنة.',
            detailEn:
                'Cash & Bank reserves comfortably cover ongoing operations.',
            severity: 'good',
          ),
        );
      }
    }

    // 3. Top Expense Concentration Analysis
    final expenseTotals = <String, double>{};
    for (final e in books.entries) {
      for (final l in e.lines) {
        final acct = books.accounts.where((a) => a.code == l.code).firstOrNull;
        if (acct != null && acct.type == 'X') {
          final amt = l.debit.toDouble() - l.credit.toDouble();
          if (amt != 0) {
            expenseTotals[acct.code] = (expenseTotals[acct.code] ?? 0) + amt;
          }
        }
      }
    }
    final topExpenses = <ExpenseDriver>[];
    if (exp > 0 && expenseTotals.isNotEmpty) {
      final sortedExp = expenseTotals.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      for (final entry in sortedExp.take(3)) {
        final acct =
            books.accounts.where((a) => a.code == entry.key).firstOrNull;
        topExpenses.add(
          ExpenseDriver(
            code: entry.key,
            name: acct?.name ?? entry.key,
            amount: entry.value,
            sharePct: (entry.value / exp) * 100.0,
          ),
        );
      }
      if (topExpenses.isNotEmpty &&
          topExpenses.first.sharePct >= 50.0 &&
          sortedExp.length >= 2) {
        final top = topExpenses.first;
        insights.add(
          SmartInsight(
            titleAr:
                'تركّز مصروفات عالٍ في ${top.name} (${top.sharePct.toStringAsFixed(0)}%)',
            titleEn:
                'High Expense Concentration: ${top.name} (${top.sharePct.toStringAsFixed(0)}%)',
            detailAr:
                'أكثر من نصف مصروفاتك يتركز في بند واحد؛ راجع فرص خفض التكلفة.',
            detailEn:
                'Over half of total expenses come from one account; review cost optimization.',
            severity: 'warn',
            actionRoute: '/books/ledger',
            actionLabelAr: 'دفتر الأستاذ',
            actionLabelEn: 'Ledger',
          ),
        );
      }
    }

    // 4. Duplicate Detection v2 + Robust Anomaly Detection v2 (both
    // explainable; neither blocks, edits or deletes anything).
    final dupReport = DuplicateDetector.detect(books.entries);
    final dupCount = dupReport.groups.length;
    if (dupCount > 0) {
      score -= 6;
      final top = dupReport.matches.first;
      insights.add(
        SmartInsight(
          titleAr: 'اشتباه في قيود مكررة ($dupCount)',
          titleEn: 'Potential Duplicate Entries ($dupCount)',
          detailAr:
              '${top.explainAr()} راجعها في دفتر اليومية؛ لا يُحذف شيء تلقائياً.',
          detailEn:
              '${top.explainEn()} Review in the Journal Book; nothing is removed automatically.',
          severity: 'warn',
          actionRoute: '/books/journal',
          actionLabelAr: 'مراجعة اليومية',
          actionLabelEn: 'Journal Book',
        ),
      );
    }

    final anomalyReport = AnomalyDetector.detect(
      books.entries,
      config: _anomalyConfigFor(profile),
    );
    if (anomalyReport.flags.isNotEmpty) {
      final top = anomalyReport.flags.first;
      final desc = books.entries
          .firstWhere((e) => e.id == top.entryId,
              orElse: () => JournalEntry(
                  id: top.entryId, date: '', desc: '', lines: const []))
          .desc;
      insights.add(
        SmartInsight(
          titleAr: 'رصد شذوذ إحصائي (${anomalyReport.flags.length} قيد)',
          titleEn:
              'Statistical Outlier(s) Detected (${anomalyReport.flags.length})',
          detailAr: 'القيد #${top.entryId} ($desc): ${top.explainAr()}',
          detailEn: 'Entry #${top.entryId} ($desc): ${top.explainEn()}',
          severity: 'warn',
          actionRoute: '/books/journal',
          actionLabelAr: 'فحص القيد',
          actionLabelEn: 'Inspect',
        ),
      );
    }

    // 5. Receivables & Low-Stock Risks
    final debtsSum = calcDebtsSummary(debts);
    if (rev > 0 && debtsSum.totalReceivable > rev * 0.5) {
      score -= 4;
      insights.add(
        const SmartInsight(
          titleAr: 'ذمم مدينة مرتفعة مقارنة بالمبيعات',
          titleEn: 'High Receivables vs Revenue',
          detailAr:
              'إجمالي ما لك لدى العملاء يتجاوز 50% من الإيرادات؛ فعّل متابعة التحصيل.',
          detailEn:
              'Customer receivables exceed 50% of revenue; tighten collection follow-ups.',
          severity: 'warn',
          actionRoute: '/business/debts',
          actionLabelAr: 'الذمم والديون',
          actionLabelEn: 'Debts',
        ),
      );
    }

    final lowStock = items.where((i) => i.isLowStock).length;
    if (lowStock > 0) {
      score -= 4;
      insights.add(
        SmartInsight(
          titleAr: 'أصناف وصلت للحد الأدنى ($lowStock)',
          titleEn: 'Low-Stock Items ($lowStock)',
          detailAr: 'يوصى بإعادة طلب الأصناف الناقصة لتجنب توقف المبيعات.',
          detailEn: 'Reorder low-stock items to prevent stockouts.',
          severity: 'warn',
          actionRoute: '/books/stock',
          actionLabelAr: 'المخزون',
          actionLabelEn: 'Inventory',
        ),
      );
    }

    // 6. Revenue/expense projection, validated by walk-forward backtesting
    // (spec §8.4). Completed months only; needs >= 6 of them; the range is
    // drawn only when it was sized and coverage-tested on past errors. This is
    // NOT a cash-flow forecast.
    final series = kpis.monthlySeries;
    final assessment = ForecastEvaluator.assessBooks(books, asOf: asOf);
    final forecast = <SmartForecastPoint>[];
    if (assessment.canDisplay) {
      final r = assessment.revenue!;
      final x = assessment.expenses!;
      for (var m = 1; m <= assessment.config.horizon; m++) {
        final pRev = r.forecast[m - 1];
        final band = assessment.hasBand ? r.horizons[m - 1].band : null;
        forecast.add(
          SmartForecastPoint(
            labelAr: 'الشهر +$m',
            labelEn: 'Month +$m',
            monthIso: assessment.forecastMonths[m - 1],
            projectedRevenue: pRev,
            projectedExpenses: x.forecast[m - 1],
            hasBand: band != null,
            bandLevel: band != null ? band.level : 0,
            confidenceLow:
                band != null ? math.max(0.0, pRev - band.halfWidth) : 0,
            confidenceHigh: band != null ? pRev + band.halfWidth : 0,
          ),
        );
      }
    }

    if (profile.customInstructions.trim().isNotEmpty) {
      insights.add(
        SmartInsight(
          titleAr: 'التحليل مضبوط وفق تخصيصك (${profile.sector})',
          titleEn: 'Analysis tailored to your profile (${profile.sector})',
          detailAr: profile.customInstructions.trim(),
          detailEn: profile.customInstructions.trim(),
          severity: 'good',
          actionRoute: '/settings',
          actionLabelAr: 'تعديل التخصيص',
          actionLabelEn: 'Customize',
        ),
      );
    }

    return SmartHealthReport(
      score: score.clamp(10, 100),
      insights: insights,
      historicalSeries: series,
      forecast: forecast,
      topExpenses: topExpenses,
      cashTotal: cash,
      revenueTotal: rev,
      expenseTotal: exp,
      netProfit: net,
      monthlyBurn: monthlyBurn,
      runwayMonths: runwayMonths,
      benchmark: benchmark,
      marginPct: marginPct,
      forecastAssessment: assessment,
    );
  }

  /// What-If Financial Simulator for interactive scenario planning.
  static SimulationResult simulateScenario({
    required SmartHealthReport baseline,
    double revenueDeltaPct = 0,
    double expenseDeltaPct = 0,
    double collectReceivablesAmount = 0,
  }) {
    final newRev = (baseline.revenueTotal * (1 + revenueDeltaPct / 100.0))
        .clamp(0.0, double.infinity);
    final newExp = (baseline.expenseTotal * (1 + expenseDeltaPct / 100.0))
        .clamp(0.0, double.infinity);
    final newNet = newRev - newExp;
    final newCash = baseline.cashTotal +
        (newNet - baseline.netProfit) +
        collectReceivablesAmount;
    final newBurn = baseline.monthlyBurn > 0
        ? baseline.monthlyBurn * (1 + expenseDeltaPct / 100.0)
        : 0.0;
    final newRunway = (newCash > 0 && newBurn > 0) ? (newCash / newBurn) : 0.0;

    var simScore = 72;
    if (newRev > 0) {
      final margin = (newNet / newRev) * 100.0;
      if (margin >= 20) {
        simScore += 14;
      } else if (margin < 0) {
        simScore -= 22;
      } else if (margin < 10) {
        simScore -= 8;
      }
    }
    if (newCash <= 0) {
      simScore -= 15;
    } else if (newRunway >= 1.5) {
      simScore += 6;
    } else if (newBurn > 0) {
      simScore -= 8;
    }

    return SimulationResult(
      projectedRevenue: newRev,
      projectedExpenses: newExp,
      projectedNet: newNet,
      projectedCash: newCash,
      projectedRunwayMonths: newRunway,
      projectedScore: simScore.clamp(10, 100),
    );
  }

  /// Answers natural-language Arabic/English questions about the company's live data.
  static String answerQuery({
    required String query,
    required bool isAr,
    required AccountingBooks books,
    required String currency,
    List<InventoryItem> items = const [],
    List<Map<String, dynamic>> debts = const [],
    AiUserProfile profile = const AiUserProfile(),
  }) {
    if (!profile.isActive) {
      return isAr
          ? 'المعالجة الذكية متوقفة حالياً أو بانتظار الموافقة على شروط الاستخدام من الإعدادات.'
          : 'Smart Processing is disabled or awaiting Terms acceptance in Settings.';
    }
    final q = normalizeText(sanitizeInput(query, maxLen: 300));
    final report = analyzeFinancialHealth(
      books: books,
      items: items,
      debts: debts,
      profile: profile,
    );
    final debtsSum = calcDebtsSummary(debts);

    String fmt(double v) => '${v.toStringAsFixed(2)} $currency';

    // Check if user typed a transaction with an amount -> offer instant AI journal preview!
    final amt = extractAmount(query);
    if (amt != null && amt > 0) {
      final draft = parseNaturalLanguageEntry(query, books.accounts,
          books: books, profile: profile);
      if (draft != null) {
        return isAr
            ? 'فهمت المعاملة! القيد المقترح:\n'
                '• مدين: ${draft.debitCode} ${draft.debitName} (${fmt(draft.amount)})\n'
                '• دائن: ${draft.creditCode} ${draft.creditName} (${fmt(draft.amount)})\n'
                '• السبب: ${draft.reasonAr}'
            : 'Transaction understood! Suggested entry:\n'
                '• Debit: ${draft.debitCode} ${draft.debitName} (${fmt(draft.amount)})\n'
                '• Credit: ${draft.creditCode} ${draft.creditName} (${fmt(draft.amount)})\n'
                '• Reason: ${draft.reasonEn}';
      }
    }

    if (q.contains('اكبر') ||
        q.contains('اعلي') ||
        q.contains('مصروفات') ||
        q.contains('driver') ||
        q.contains('top expense')) {
      if (report.topExpenses.isEmpty) {
        return isAr
            ? 'لا توجد مصروفات مسجلة حتى الآن.'
            : 'No recorded expenses yet.';
      }
      final lines = report.topExpenses
          .map((e) =>
              '• ${e.code} ${e.name}: ${fmt(e.amount)} (${e.sharePct.toStringAsFixed(1)}%)')
          .join('\n');
      return isAr
          ? 'أكبر بنود المصروفات:\n$lines'
          : 'Top Expense Drivers:\n$lines';
    }
    if (q.contains('تحسين') ||
        q.contains('نصيح') ||
        q.contains('صح') ||
        q.contains('improve') ||
        q.contains('score')) {
      final actions =
          report.insights.where((i) => i.severity != 'good').toList();
      if (actions.isEmpty) {
        return isAr
            ? 'درجة صحتك المالية ممتازة (${report.score}/100)! استمر في ضبط المصروفات وتحصيل الذمم.'
            : 'Your Financial Health Score is strong (${report.score}/100)! Keep monitoring costs and collections.';
      }
      final tips = actions
          .map((a) => isAr
              ? '• ${a.titleAr}: ${a.detailAr}'
              : '• ${a.titleEn}: ${a.detailEn}')
          .join('\n');
      return isAr
          ? 'درجة الصحة المالية الحالية ${report.score}/100. لرفعها فوراً:\n$tips'
          : 'Current Health Score is ${report.score}/100. Priority actions:\n$tips';
    }
    if (q.contains('مقارن') ||
        q.contains('قطاع') ||
        q.contains('benchmark') ||
        q.contains('industry') ||
        q.contains('sector')) {
      final b = report.benchmark;
      return isAr
          ? 'مقارنة بقطاع ${b.nameAr}: هامش ربحك ${report.marginPct.toStringAsFixed(1)}% '
              'مقابل متوسط القطاع ${b.netMarginPct.toStringAsFixed(1)}% '
              '(بيانات مرجعية مُضمّنة محلياً من قاعدة بيانات علنية).'
          : 'Benchmarking vs ${b.nameEn}: your margin is ${report.marginPct.toStringAsFixed(1)}% '
              'against a sector average of ${b.netMarginPct.toStringAsFixed(1)}% '
              '(reference data bundled on-device from a public dataset).';
    }
    if (q.contains('سيول') ||
        q.contains('نقد') ||
        q.contains('بنك') ||
        q.contains('cash') ||
        q.contains('bank')) {
      return isAr
          ? 'السيولة النقدية والبنكية الحالية هي ${fmt(report.cashTotal)} (تغطية تشغيلية: ${report.runwayMonths.toStringAsFixed(1)} شهر).'
          : 'Current Cash & Bank liquidity is ${fmt(report.cashTotal)} (Runway: ${report.runwayMonths.toStringAsFixed(1)} mo).';
    }
    if (q.contains('ربح') ||
        q.contains('خسار') ||
        q.contains('دخل') ||
        q.contains('profit') ||
        q.contains('net')) {
      return isAr
          ? 'صافي الربح الحالي هو ${fmt(report.netProfit)} (إيرادات ${fmt(report.revenueTotal)} مقابل مصروفات ${fmt(report.expenseTotal)}).'
          : 'Current Net Profit is ${fmt(report.netProfit)} (Revenue ${fmt(report.revenueTotal)} vs Expenses ${fmt(report.expenseTotal)}).';
    }
    if (q.contains('مبيع') ||
        q.contains('ايراد') ||
        q.contains('revenue') ||
        q.contains('sales')) {
      return isAr
          ? 'إجمالي الإيرادات والمبيعات المسجلة حتى الآن: ${fmt(report.revenueTotal)}.'
          : 'Total recorded revenue/sales: ${fmt(report.revenueTotal)}.';
    }
    if (q.contains('مصروف') ||
        q.contains('تكلف') ||
        q.contains('expense') ||
        q.contains('cost')) {
      return isAr
          ? 'إجمالي المصروفات والتكاليف المسجلة: ${fmt(report.expenseTotal)}.'
          : 'Total recorded expenses & costs: ${fmt(report.expenseTotal)}.';
    }
    if (q.contains('ذمم') ||
        q.contains('دين') ||
        q.contains('ديون') ||
        q.contains('عملا') ||
        q.contains('debt') ||
        q.contains('receivable')) {
      return isAr
          ? 'لك لدى العملاء: ${fmt(debtsSum.totalReceivable)}، وعليك للموردين: ${fmt(debtsSum.totalPayable)} (الصافي: ${fmt(debtsSum.net)}).'
          : 'Receivables: ${fmt(debtsSum.totalReceivable)}, Payables: ${fmt(debtsSum.totalPayable)} (Net: ${fmt(debtsSum.net)}).';
    }
    if (q.contains('مخزون') ||
        q.contains('نواقص') ||
        q.contains('صنف') ||
        q.contains('stock') ||
        q.contains('inventory')) {
      final totalVal =
          items.fold<double>(0.0, (s, i) => s + (i.qtyOnHand * i.costPrice));
      final low = items.where((i) => i.isLowStock).length;
      return isAr
          ? 'لديك ${items.length} صنف بقيمة تكلفة إجمالية ${fmt(totalVal)}، ويوجد $low صنف عند أو تحت الحد الأدنى.'
          : 'You have ${items.length} inventory items valued at ${fmt(totalVal)}, with $low low-stock alert(s).';
    }
    if (q.contains('زكا') ||
        q.contains('ضريب') ||
        q.contains('zakat') ||
        q.contains('vat')) {
      final zakatBase =
          (report.cashTotal + debtsSum.totalReceivable - debtsSum.totalPayable)
              .clamp(0.0, double.infinity);
      final zakatDue = zakatBase * 0.025;
      return isAr
          ? 'تقدير الوعاء الزكوي (نقدية + ذمم مدينة - التزامات) هو ${fmt(zakatBase)}، والزكاة المقدرة (2.5%) هي ${fmt(zakatDue)}.'
          : 'Estimated Zakat base is ${fmt(zakatBase)}, and estimated 2.5% Zakat due is ${fmt(zakatDue)}.';
    }
    if (q.contains('توقع') || q.contains('مستقبل') || q.contains('forecast')) {
      final fa = report.forecastAssessment;
      if (report.forecast.isEmpty) {
        final have = fa?.monthsUsed ?? 0;
        final need = fa?.config.minMonthsTrial ?? 6;
        return isAr
            ? 'لا يمكن إصدار توقع للإيرادات والمصروفات بعد: يلزم $need أشهر مكتملة على الأقل من القيود المرحّلة (المتوفر: $have؛ الشهر الجاري غير مكتمل فلا يُحتسب).'
            : 'No revenue/expense projection yet: at least $need completed months of posted entries are required (available: $have; the current month is incomplete and is not counted).';
      }
      final m1 = report.forecast.first;
      final range = m1.hasBand
          ? (isAr
              ? ' (نطاق ${(m1.bandLevel * 100).toStringAsFixed(0)}% تاريخي: ${fmt(m1.confidenceLow)} – ${fmt(m1.confidenceHigh)})'
              : ' (historical ${(m1.bandLevel * 100).toStringAsFixed(0)}% range: ${fmt(m1.confidenceLow)} – ${fmt(m1.confidenceHigh)})')
          : (isAr ? ' (بلا نطاق: التاريخ غير كافٍ لقياس موثوقيته)' : ' (no range: not enough history to measure its reliability)');
      final note = fa == null ? '' : '\n${isAr ? fa.explainAr() : fa.explainEn()}';
      return isAr
          ? 'توقع الإيرادات والمصروفات للشهر ${m1.monthIso}: إيرادات ${fmt(m1.projectedRevenue)}$range ومصروفات ${fmt(m1.projectedExpenses)} (صافي ${fmt(m1.projectedNet)}). هذا توقع محاسبي للقيود المرحّلة وليس توقعاً للتدفق النقدي.$note'
          : 'Revenue/expense projection for ${m1.monthIso}: Revenue ${fmt(m1.projectedRevenue)}$range, Expenses ${fmt(m1.projectedExpenses)} (Net ${fmt(m1.projectedNet)}). This is a projection of posted entries, not a cash-flow forecast.$note';
    }
    if (q.contains('مكرر') ||
        q.contains('شذوذ') ||
        q.contains('تدقيق') ||
        q.contains('duplicate') ||
        q.contains('anomal')) {
      final warns = report.insights.where((i) => i.severity != 'good').toList();
      if (warns.isEmpty) {
        return isAr
            ? 'لم يكتشف التحليل الإحصائي المتين أي قيود مكررة أو شذوذ مالي في الدفاتر حالياً (يتطلب الشذوذ 8 قيود مماثلة على الأقل للمقارنة).'
            : 'The robust statistical audit found no duplicate entries or anomalies in your books (anomalies need at least 8 comparable entries).';
      }
      return warns
          .map((w) => isAr
              ? '• ${w.titleAr}: ${w.detailAr}'
              : '• ${w.titleEn}: ${w.detailEn}')
          .join('\n');
    }

    return isAr
        ? 'درجة الصحة المالية: ${report.score}/100\n'
            '• السيولة: ${fmt(report.cashTotal)}\n'
            '• الإيرادات: ${fmt(report.revenueTotal)}\n'
            '• المصروفات: ${fmt(report.expenseTotal)}\n'
            '• صافي الربح: ${fmt(report.netProfit)}\n'
            '• التنبيهات الذكية: ${report.insights.length}\n'
            'تلميح: يمكنك كتابة معاملة مثل "دفع إيجار 5000 عبر بنكك" لتوليد القيد فوراً!'
        : 'Financial Health Score: ${report.score}/100\n'
            '• Cash & Bank: ${fmt(report.cashTotal)}\n'
            '• Revenue: ${fmt(report.revenueTotal)}\n'
            '• Expenses: ${fmt(report.expenseTotal)}\n'
            '• Net Profit: ${fmt(report.netProfit)}\n'
            '• Active Insights: ${report.insights.length}\n'
            'Tip: Type a transaction like "Paid rent 5000 via bank" to generate a journal entry!';
  }
}
