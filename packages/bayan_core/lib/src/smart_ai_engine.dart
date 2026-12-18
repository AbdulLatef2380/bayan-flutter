import 'dart:math' as math;

import 'accounting_books.dart';
import 'business.dart';
import 'erp_suite.dart';
import 'erp_engine.dart';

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

  const SmartForecastPoint({
    required this.labelAr,
    required this.labelEn,
    required this.projectedRevenue,
    required this.projectedExpenses,
    this.confidenceLow = 0,
    this.confidenceHigh = 0,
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
}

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
  });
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
      '1. طبيعة التقنية: هذه الميزة هي محرك معالجة ذكية محلي يعتمد على قواعد محاسبية وخوارزميات إحصائية (مثل Z-Score وتطابق الأنماط) داخل جهازك فقط، وليست نموذج ذكاء اصطناعي خارجي (LLM) ولا تتصل بأي خادم.\n'
      '2. خصوصية البيانات: تتم جميع التحليلات في الذاكرة المحلية لجهازك دون إرسال أو مشاركة أي قيود أو فواتير أو بيانات عملاء.\n'
      '3. المسؤولية المحاسبية: جميع الاقتراحات والتوقعات وتقديرات الزكاة ومؤشر الصحة المالية هي أدوات مساعدة استرشادية فقط، ويجب مراجعتها واعتمادها من المحاسب المسؤول.\n'
      '4. الصلاحيات والتحكم: يمكنك تفعيل الميزة أو إيقافها أو ضبط صلاحية الترحيل المباشر في أي وقت من الإعدادات، وتخضع جميع العمليات لصلاحيات دور المستخدم (RBAC).\n'
      '5. بيانات المقارنة القطاعية: متوسطات هامش الربح لكل قطاع مأخوذة من قاعدة بيانات علنية (NYU Stern / Damodaran Online) ومُضمّنة داخل التطبيق وقت البناء؛ تُستخدم للمقارنة الاسترشادية فقط دون أي اتصال بالإنترنت أثناء الاستخدام.';

  static const String fullTermsEn =
      'Smart Processing Terms of Use & Security Disclosure:\n\n'
      '1. Technology Scope: This feature is a 100% local smart processing engine using deterministic accounting rules and statistical algorithms (e.g., Z-Score & pattern matching) on your device. It is NOT a cloud AI/LLM model and makes zero external network calls.\n'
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

class BayanSmartAiEngine {
  static const Map<String, List<String>> _keywordRules = {
    '5100': ['ايجار', 'إيجار', 'اجار', 'rent', 'lease'],
    '5110': [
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
    '5130': ['اهلاك', 'إهلاك', 'استهلاك', 'depreciation'],
    '5150': [
      'كهرباء',
      'ماء',
      'مياه',
      'انترنت',
      'إنترنت',
      'اتصالات',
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
      'مصروف',
      'electricity',
      'water',
      'internet',
      'fuel',
      'maintenance',
      'utility',
      'expense',
      'shipping',
    ],
    '5010': [
      'تكلفه',
      'تكلفة',
      'بضاعه',
      'بضاعة',
      'مشتريات',
      'شراء بضاعة',
      'cogs',
      'purchase'
    ],
    '4010': [
      'مبيعات',
      'بيع',
      'فاتوره مبيعات',
      'فاتورة مبيعات',
      'ايراد',
      'إيراد',
      'تحصيل مبيعات',
      'sale',
      'sales',
      'revenue'
    ],
    '4100': [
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
    '1020': [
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
    '1010': ['نقد', 'نقديه', 'نقدية', 'صندوق', 'كاش', 'خزينه', 'خزينة', 'cash'],
    '1100': [
      'عميل',
      'ذمم مدينه',
      'ذمم مدينة',
      'آجل',
      'اجل',
      'customer',
      'receivable'
    ],
    '2010': ['مورد', 'ذمم دائنه', 'ذمم دائنة', 'supplier', 'payable'],
    '1200': ['مخزون', 'صنف', 'جرد', 'بضائع', 'inventory', 'stock'],
    '1500': [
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
    '2300': [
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
  };

  static const List<String> _bankKeywords = [
    'بنك',
    'بنكك',
    'كاشي',
    'فوري',
    'تحويل',
    'ايداع',
    'شيك',
    'bank',
    'transfer',
    'wire',
  ];
  static const List<String> _cashKeywords = [
    'نقد',
    'نقدا',
    'نقديه',
    'صندوق',
    'كاش',
    'خزينه',
    'cash',
  ];
  static const List<String> _creditSaleKeywords = [
    'اجل',
    'آجل',
    'على الحساب',
    'credit'
  ];

  /// Strips control characters and bounds input length to prevent DoS or injection.
  static String sanitizeInput(String raw, {int maxLen = 300}) {
    var cleaned = raw.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ').trim();
    if (cleaned.length > maxLen) cleaned = cleaned.substring(0, maxLen);
    return cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Normalizes Arabic & English text for resilient matching and tokenization.
  static String normalizeText(String input) {
    final safe = sanitizeInput(input, maxLen: 500);
    input = safe;
    final buf = StringBuffer();
    const arDigits = '٠١٢٣٤٥٦٧٨٩';
    for (final rune in input.toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      final digitIdx = arDigits.indexOf(ch);
      if (digitIdx >= 0) {
        buf.write(digitIdx);
        continue;
      }
      // Strip Arabic diacritics
      if (rune >= 0x064B && rune <= 0x065F) continue;
      if (ch == 'أ' || ch == 'إ' || ch == 'آ') {
        buf.write('ا');
      } else if (ch == 'ى') {
        buf.write('ي');
      } else if (ch == 'ة') {
        buf.write('ه');
      } else {
        buf.write(ch);
      }
    }
    return buf.toString().trim();
  }

  static List<String> _tokenize(String text) {
    final norm = normalizeText(text);
    return norm
        .split(RegExp(r'[^a-z0-9\u0621-\u064a]+'))
        .where((t) => t.length >= 2)
        .toList();
  }

  /// Extracts the primary numeric amount from natural-language text.
  static double? extractAmount(String text) {
    final norm = normalizeText(text).replaceAll(',', '');
    final match = RegExp(r'(?<!\d)(\d+(?:\.\d{1,2})?)(?!\d)').firstMatch(norm);
    if (match == null) return null;
    final val = double.tryParse(match.group(1)!);
    if (val == null || val.isNaN || val.isInfinite || val <= 0 || val > 1e12) {
      return null;
    }
    return val;
  }

  /// Self-learning classifier: learns token -> account weights from posted GL entries
  /// and combines them with domain rules.
  static AccountSuggestion? suggestAccountForDescription(
    String desc,
    List<Account> accounts, {
    AccountingBooks? books,
    AiUserProfile profile = const AiUserProfile(),
  }) {
    if (!profile.isActive) return null;
    final q = normalizeText(desc);
    if (q.length < 2 || accounts.isEmpty) return null;
    final tokens = _tokenize(desc);

    // 0. User-defined custom keyword -> account mappings (highest priority)
    for (final m in profile.parsedMappings().entries) {
      final nkw = normalizeText(m.key);
      if (nkw.isNotEmpty && q.contains(nkw)) {
        final acct = accounts.where((a) => a.code == m.value).firstOrNull;
        if (acct != null) {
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

    // 1. Historical Naive-Bayes style learning from user's own posted entries
    if (profile.learnFromHistory &&
        books != null &&
        books.entries.isNotEmpty &&
        tokens.isNotEmpty) {
      final scores = <String, double>{};
      final hits = <String, int>{};
      for (final e in books.entries) {
        if (e.isReversal) continue;
        final eTokens = _tokenize(e.desc).toSet();
        if (eTokens.isEmpty) continue;
        var overlap = 0;
        for (final t in tokens) {
          if (eTokens.contains(t)) overlap++;
        }
        if (overlap == 0) continue;
        final jaccard = overlap / (tokens.length + eTokens.length - overlap);
        for (final l in e.lines) {
          // Prefer non-cash/bank primary classification accounts first
          final weight = (l.code == '1010' || l.code == '1020') ? 0.35 : 1.0;
          scores[l.code] = (scores[l.code] ?? 0) + jaccard * weight;
          hits[l.code] = (hits[l.code] ?? 0) + 1;
        }
      }
      if (scores.isNotEmpty) {
        final best =
            scores.entries.reduce((a, b) => a.value >= b.value ? a : b);
        if (best.value >= 0.28) {
          final acct = accounts.where((a) => a.code == best.key).firstOrNull;
          if (acct != null) {
            final conf =
                (0.78 + math.min(0.20, best.value * 0.12)).clamp(0.0, 0.98);
            if (conf >= profile.minConfidence) {
              final count = hits[best.key] ?? 1;
              return AccountSuggestion(
                code: acct.code,
                name: acct.name,
                confidence: conf,
                learnedFromHistory: true,
                reasonAr: 'تعلّم ذاتي من $count قيد سابق مشابه',
                reasonEn: 'Learned from $count similar past entries',
              );
            }
          }
        }
      }
    }

    // 2. Domain keyword rules (normalized)
    for (final entry in _keywordRules.entries) {
      for (final kw in entry.value) {
        final nkw = normalizeText(kw);
        if (q.contains(nkw)) {
          final acct = accounts.where((a) => a.code == entry.key).firstOrNull;
          if (acct != null) {
            return AccountSuggestion(
              code: acct.code,
              name: acct.name,
              confidence: 0.92,
              reasonAr: 'تطابق ذكي مع "$kw"',
              reasonEn: 'Smart match on "$kw"',
            );
          }
        }
      }
    }

    // 3. Fallback fuzzy match against account names themselves
    for (final a in accounts) {
      final nm = normalizeText(a.name);
      if (nm.isNotEmpty && (q.contains(nm) || nm.contains(q))) {
        return AccountSuggestion(
          code: a.code,
          name: a.name,
          confidence: 0.78,
          reasonAr: 'تطابق مع اسم الحساب',
          reasonEn: 'Matched account name',
        );
      }
    }
    return null;
  }

  /// Parses a natural-language sentence into a complete, balanced double-entry journal draft!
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

    final amount = extractAmount(text) ?? 0.0;
    final date = todayDate ?? DateTime.now().toIso8601String().substring(0, 10);

    Account? findAcct(String code) =>
        accounts.where((a) => a.code == code).firstOrNull;

    // 1. Check if historical entries directly give us a matching (Debit, Credit) pair
    if (profile.learnFromHistory && books != null && books.entries.isNotEmpty) {
      final tokens = _tokenize(text);
      double bestScore = 0;
      JournalEntry? bestEntry;
      for (final e in books.entries) {
        if (e.isReversal || e.lines.length < 2) continue;
        final eTokens = _tokenize(e.desc).toSet();
        if (eTokens.isEmpty) continue;
        var overlap = 0;
        for (final t in tokens) {
          if (eTokens.contains(t)) overlap++;
        }
        if (overlap == 0) continue;
        final sim = overlap / (tokens.length + eTokens.length - overlap);
        if (sim > bestScore) {
          bestScore = sim;
          bestEntry = e;
        }
      }
      if (bestEntry != null && bestScore >= 0.45) {
        final drLine =
            bestEntry.lines.where((l) => l.debit.toDouble() > 0).firstOrNull;
        final crLine =
            bestEntry.lines.where((l) => l.credit.toDouble() > 0).firstOrNull;
        if (drLine != null && crLine != null) {
          final drAcct = findAcct(drLine.code);
          final crAcct = findAcct(crLine.code);
          if (drAcct != null && crAcct != null) {
            final histAmt = amount > 0 ? amount : drLine.debit.toDouble();
            return ParsedJournalDraft(
              date: date,
              desc: sanitizeInput(text, maxLen: 200),
              debitCode: drAcct.code,
              debitName: drAcct.name,
              creditCode: crAcct.code,
              creditName: crAcct.name,
              amount: histAmt,
              confidence:
                  (0.82 + math.min(0.16, bestScore * 0.16)).clamp(0.0, 0.98),
              learnedFromHistory: true,
              reasonAr: 'مبني على نمط قيد سابق (${bestEntry.desc})',
              reasonEn: 'Learned from past entry (${bestEntry.desc})',
            );
          }
        }
      }
    }

    // 2. Semantic NLP classification for Debit + Credit sides
    final primary = suggestAccountForDescription(text, accounts,
        books: books, profile: profile);
    final isBank = _bankKeywords.any((k) => norm.contains(normalizeText(k)));
    final isCash = _cashKeywords.any((k) => norm.contains(normalizeText(k)));
    final isCredit =
        _creditSaleKeywords.any((k) => norm.contains(normalizeText(k)));
    final customNorm = normalizeText(profile.customInstructions);
    final preferBankByDefault =
        _bankKeywords.any((k) => customNorm.contains(normalizeText(k)));

    final settlementCode = isBank
        ? '1020'
        : (isCash ? '1010' : (preferBankByDefault ? '1020' : '1010'));
    final settlementAcct =
        findAcct(settlementCode) ?? findAcct('1010') ?? accounts.first;

    Account drAcct;
    Account crAcct;

    if (primary != null) {
      final pAcct = findAcct(primary.code) ?? accounts.first;
      if (pAcct.type == 'R') {
        // Revenue: Debit Cash/Bank/Receivable, Credit Revenue
        drAcct =
            isCredit ? (findAcct('1100') ?? settlementAcct) : settlementAcct;
        crAcct = pAcct;
      } else if (pAcct.type == 'X' ||
          pAcct.code == '1200' ||
          pAcct.code == '1500') {
        // Expense / Inventory / Fixed Asset purchase: Debit Expense/Asset, Credit Cash/Bank/Payable
        drAcct = pAcct;
        crAcct =
            isCredit ? (findAcct('2010') ?? settlementAcct) : settlementAcct;
      } else if (pAcct.code == '1020' && !isCash) {
        // Bank deposit / transfer
        drAcct = pAcct;
        crAcct = findAcct('1010') ?? accounts.last;
      } else {
        drAcct = pAcct;
        crAcct = settlementAcct.code == pAcct.code
            ? (findAcct('4010') ?? accounts.last)
            : settlementAcct;
      }

      return ParsedJournalDraft(
        date: date,
        desc: text.trim(),
        debitCode: drAcct.code,
        debitName: drAcct.name,
        creditCode: crAcct.code,
        creditName: crAcct.name,
        amount: amount,
        confidence: primary.confidence,
        learnedFromHistory: primary.learnedFromHistory,
        reasonAr: primary.reasonAr,
        reasonEn: primary.reasonEn,
      );
    }

    return null;
  }

  /// Evaluates financial health (0..100), runs Z-score anomaly detection,
  /// concentration analysis, and generates a 3-month forecast with confidence bands.
  static SmartHealthReport analyzeFinancialHealth({
    required AccountingBooks books,
    List<InventoryItem> items = const [],
    List<Map<String, dynamic>> debts = const [],
    AiUserProfile profile = const AiUserProfile(),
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

    // 4. Duplicate Detection + Statistical Z-Score Outlier Detection
    final seenSignatures = <String, int>{};
    var dupCount = 0;
    final entryValues = <(JournalEntry, double)>[];
    for (final e in books.entries) {
      final totalDr =
          e.lines.fold<double>(0.0, (s, l) => s + l.debit.toDouble());
      entryValues.add((e, totalDr));
      final sig = '${e.date}|${totalDr.toStringAsFixed(2)}';
      seenSignatures[sig] = (seenSignatures[sig] ?? 0) + 1;
      if (seenSignatures[sig] == 2 && !e.isReversal) {
        dupCount++;
      }
    }
    if (dupCount > 0) {
      score -= 6;
      insights.add(
        SmartInsight(
          titleAr: 'اشتباه في قيود مكررة ($dupCount)',
          titleEn: 'Potential Duplicate Entries ($dupCount)',
          detailAr:
              'وُجدت قيود بنفس التاريخ والمبلغ تماماً؛ يُنصح بمراجعتها في دفتر اليومية.',
          detailEn:
              'Found entries sharing exact date & amount; review in Journal Book.',
          severity: 'warn',
          actionRoute: '/books/journal',
          actionLabelAr: 'مراجعة اليومية',
          actionLabelEn: 'Journal Book',
        ),
      );
    }

    if (entryValues.length >= 4) {
      final vals = entryValues.map((e) => e.$2).toList();
      final mean = vals.reduce((a, b) => a + b) / vals.length;
      final variance =
          vals.map((v) => math.pow(v - mean, 2)).reduce((a, b) => a + b) /
              vals.length;
      final stdDev = math.sqrt(variance);
      final outliers = entryValues.where((pair) {
        if (stdDev > 0) {
          final z = (pair.$2 - mean) / stdDev;
          return z >= profile.zScoreThreshold;
        }
        return mean > 0 && pair.$2 > mean * 3.0;
      }).toList();
      if (outliers.isNotEmpty) {
        final sample = outliers.first;
        insights.add(
          SmartInsight(
            titleAr: 'رصد شذوذ إحصائي (${outliers.length} قيد)',
            titleEn: 'Statistical Outlier(s) Detected (${outliers.length})',
            detailAr:
                'القيد #${sample.$1.id} (${sample.$1.desc}) بمبلغ ${sample.$2.toStringAsFixed(0)} يتجاوز النطاق الطبيعي (Z-Score >= 2).',
            detailEn:
                'Entry #${sample.$1.id} (${sample.$1.desc}) of ${sample.$2.toStringAsFixed(0)} exceeds normal Z-Score range.',
            severity: 'warn',
            actionRoute: '/books/journal',
            actionLabelAr: 'فحص القيد',
            actionLabelEn: 'Inspect',
          ),
        );
      }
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

    // 6. Real OLS Linear Regression 3-Month Forecast (requires >= 2 historical months; zero fake data)
    final series = kpis.monthlySeries;
    final forecast = <SmartForecastPoint>[];
    if (series.length >= 2) {
      final n = series.length;
      final meanX = (n - 1) / 2.0;
      final meanRev = series.map((s) => s.revenue).reduce((a, b) => a + b) / n;
      final meanExp = series.map((s) => s.expenses).reduce((a, b) => a + b) / n;

      var sxx = 0.0;
      var sxyRev = 0.0;
      var sxyExp = 0.0;
      for (var i = 0; i < n; i++) {
        final dx = i - meanX;
        sxx += dx * dx;
        sxyRev += dx * (series[i].revenue - meanRev);
        sxyExp += dx * (series[i].expenses - meanExp);
      }

      final bRev = sxx > 0 ? (sxyRev / sxx) : 0.0;
      final aRev = meanRev - bRev * meanX;
      final bExp = sxx > 0 ? (sxyExp / sxx) : 0.0;
      final aExp = meanExp - bExp * meanX;

      var sseRev = 0.0;
      for (var i = 0; i < n; i++) {
        final pred = aRev + bRev * i;
        sseRev += math.pow(series[i].revenue - pred, 2);
      }
      final seRev = n > 2 ? math.sqrt(sseRev / (n - 2)) : math.sqrt(sseRev / n);

      for (var m = 1; m <= 3; m++) {
        final xFuture = (n - 1) + m;
        final pRev = (aRev + bRev * xFuture).clamp(0.0, double.infinity);
        final pExp = (aExp + bExp * xFuture).clamp(0.0, double.infinity);
        final distTerm = sxx > 0 ? (math.pow(xFuture - meanX, 2) / sxx) : 0.0;
        final margin = 1.28 * seRev * math.sqrt(1.0 + (1.0 / n) + distTerm);
        forecast.add(
          SmartForecastPoint(
            labelAr: 'الشهر +$m',
            labelEn: 'Month +$m',
            projectedRevenue: pRev,
            projectedExpenses: pExp,
            confidenceLow: (pRev - margin).clamp(0.0, double.infinity),
            confidenceHigh: pRev + margin,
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
      if (report.forecast.isEmpty) {
        return isAr
            ? 'لا تتوفر بيانات شهرية كافية بعد لحساب الانحدار الخطي (يلزم شهران على الأقل من القيود).'
            : 'At least 2 distinct months of journal entries are required to compute a real linear regression forecast.';
      }
      final m1 = report.forecast.first;
      return isAr
          ? 'توقع الشهر القادم: إيرادات تقديرية ${fmt(m1.projectedRevenue)} (النطاق: ${fmt(m1.confidenceLow)} – ${fmt(m1.confidenceHigh)}) ومصروفات ${fmt(m1.projectedExpenses)} (صافي متوقع ${fmt(m1.projectedNet)}).'
          : 'Next month projection: Revenue ${fmt(m1.projectedRevenue)} (Range: ${fmt(m1.confidenceLow)} – ${fmt(m1.confidenceHigh)}), Expenses ${fmt(m1.projectedExpenses)} (Est. Net ${fmt(m1.projectedNet)}).';
    }
    if (q.contains('مكرر') ||
        q.contains('شذوذ') ||
        q.contains('تدقيق') ||
        q.contains('duplicate') ||
        q.contains('anomal')) {
      final warns = report.insights.where((i) => i.severity != 'good').toList();
      if (warns.isEmpty) {
        return isAr
            ? 'لم يكتشف التحليل الإحصائي (Z-Score) أي قيود مكررة أو شذوذ مالي في الدفاتر حالياً.'
            : 'Statistical (Z-Score) audit found no duplicate entries or anomalies in your books.';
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
