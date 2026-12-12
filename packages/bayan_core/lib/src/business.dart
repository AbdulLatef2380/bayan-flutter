import 'dart:math' as math;
import 'errors.dart';
import 'formatting.dart';

class TapeLineResult {
  final Map<String, dynamic> item;
  final double running;

  const TapeLineResult(this.item, this.running);
}

(List<TapeLineResult>, double) recalcTapeItems(
  List<Map<String, dynamic>> items, {
  double defaultTaxRate = 15.0,
}) {
  var running = 0.0;
  final out = <TapeLineResult>[];
  for (final it in items) {
    final op = (it['op'] as String?) ?? '+';
    final rawVal =
        a2e((it['val'] ?? '0').toString()).replaceAll(',', '').trim();
    final v = rawVal.isEmpty ? 0.0 : (double.tryParse(rawVal) ?? 0.0);
    final rateNum = (it['rate'] as num?)?.toDouble() ?? defaultTaxRate;
    final rate = rateNum / 100.0;

    if (op == '=') {
      running = v;
    } else if (op == '+') {
      running += v;
    } else if (op == '-' || op == '−') {
      running -= v;
    } else if (op == '×' || op == '*') {
      running *= v;
    } else if (op == '÷' || op == '/') {
      running = v != 0 ? running / v : 0.0;
    } else if (op == 'TAX+') {
      final base = v != 0 ? v : running;
      running = base * (1.0 + rate);
    } else if (op == 'TAX-') {
      final base = v != 0 ? v : running;
      running = (1.0 + rate) != 0 ? base / (1.0 + rate) : 0.0;
    }
    out.add(TapeLineResult(it, running));
  }
  return (out, running);
}

Map<String, double> calcInvoice(
  List<List<dynamic>> items, {
  double discVal = 0.0,
  String discMode = '%',
  double taxRate = 15.0,
}) {
  var sub = 0.0;
  for (final row in items) {
    final q = math.max(0.0, (row[1] as num).toDouble());
    final p = math.max(0.0, (row[2] as num).toDouble());
    sub += q * p;
  }
  final disc = discMode == '%'
      ? sub * (discVal / 100.0)
      : math.min(sub, math.max(0.0, discVal));
  final net = math.max(0.0, sub - disc);
  final tax = net * math.max(0.0, taxRate) / 100.0;
  final total = net + tax;
  return {
    'subtotal': sub,
    'discount': disc,
    'net': net,
    'tax': tax,
    'total': total,
  };
}

class DebtsSummary {
  final double totalReceivable;
  final double totalPayable;
  final double net;
  final Map<String, double> parties;

  const DebtsSummary({
    required this.totalReceivable,
    required this.totalPayable,
    required this.net,
    required this.parties,
  });

  double get receivable => totalReceivable;
  double get payable => totalPayable;
}

DebtsSummary calcDebtsSummary(List<Map<String, dynamic>> debts) {
  var totRec = 0.0;
  var totPay = 0.0;
  final parties = <String, double>{};

  for (final d in debts) {
    final pRaw = (d['party'] as String? ?? '').trim();
    final p = pRaw.isEmpty ? '?' : pRaw;
    final k = (d['kind'] as String?) ?? 'receivable';
    final amt = (d['amount'] as num? ?? 0.0).toDouble();
    final double delta;
    if (k == 'receivable') {
      delta = amt;
    } else if (k == 'collect') {
      delta = -amt;
    } else if (k == 'payable') {
      delta = -amt;
    } else {
      delta = amt;
    }
    parties[p] = (parties[p] ?? 0.0) + delta;
  }

  for (final bal in parties.values) {
    if (bal > 0) {
      totRec += bal;
    } else if (bal < 0) {
      totPay += -bal;
    }
  }

  return DebtsSummary(
    totalReceivable: totRec,
    totalPayable: totPay,
    net: totRec - totPay,
    parties: parties,
  );
}

class _CatRule {
  final List<String> keywords;
  final String code;
  final String name;
  final String? directionHint; // 'in', 'out', or null (either)

  const _CatRule(this.keywords, this.code, this.name, {this.directionHint});
}

const List<_CatRule> _catRules = [
  _CatRule(
    ['مورد', 'شراء', 'توريد', 'supplier', 'vendor', 'inventory', 'purchase'],
    '1200',
    'Inventory',
    directionHint: 'out',
  ),
  _CatRule(
    ['إيجار', 'ايجار', 'rent'],
    '5100',
    'Rent expense',
  ),
  _CatRule(
    ['راتب', 'رواتب', 'مرتب', 'salary', 'payroll', 'wage'],
    '5110',
    'Salaries expense',
  ),
  _CatRule(
    [
      'كهرباء',
      'ماء',
      'مياه',
      'انترنت',
      'إنترنت',
      'اتصالات',
      'شحن',
      'رصيد',
      'زين',
      'سوداني',
      'mtn',
      'electricity',
      'water',
      'internet',
      'utility',
    ],
    '5120',
    'Utilities expense',
  ),
  _CatRule(
    ['إعلان', 'دعاية', 'تسويق', 'ad', 'marketing'],
    '5140',
    'Advertising expense',
  ),
  _CatRule(
    ['معدات', 'أجهزة', 'لابتوب', 'equipment'],
    '1500',
    'Equipment',
  ),
  _CatRule(
    ['رأس مال', 'تمويل', 'capital'],
    '3010',
    "Owner's capital",
  ),
  _CatRule(
    ['مبيعات', 'بيع', 'فاتورة بيع', 'بضاعة', 'sale', 'sales', 'invoice'],
    '4010',
    'Sales revenue',
    directionHint: 'in',
  ),
  _CatRule(
    ['عميل', 'تحصيل', 'سداد عميل', 'customer', 'client', 'receivable'],
    '1100',
    'Accounts receivable',
  ),
];

/// Rewritten Bankak / Cashi / wallet notification parser with fixes for:
/// 1. Outgoing supplier/payment notices with "invoice" are not misclassified as 4010 Sales revenue.
/// 2. Date fragments (e.g. 2026-03-07) are stripped before fallback amount extraction.
/// 3. Arabic thousands separator (\u066c) and incoming cues ("إلى حسابك") are handled accurately.
Map<String, dynamic> analyzeBankNotice(
  String text, {
  DateTime Function()? clock,
}) {
  final rawTxt = text.trim();
  if (rawTxt.isEmpty) {
    throw const CalcException(
      CalcError.invalid,
      'Paste a bank notification first',
    );
  }
  final norm = a2e(rawTxt);
  final low = norm.toLowerCase();

  // 1. Platform
  final String platformName;
  if (low.contains('بنكك') ||
      low.contains('bankak') ||
      low.contains('الخرطوم') ||
      low.contains('bok')) {
    platformName = 'Bankak';
  } else if (low.contains('كاشي') ||
      low.contains('cashi') ||
      low.contains('mycashi')) {
    platformName = 'Cashi';
  } else if (low.contains('فوري') ||
      low.contains('fawry') ||
      low.contains('أوكاش') ||
      low.contains('okash')) {
    platformName = 'Fawry/Okash';
  } else {
    platformName = 'Bank Transfer';
  }

  // 2. Direction (in vs out)
  const inKw = [
    'استلام',
    'وارد',
    'إيداع',
    'ايداع',
    'أضيف',
    'اضيف',
    'لحسابك',
    'في حسابك',
    'إلى حسابك',
    'الى حسابك',
    'received',
    'credited',
    'deposit',
    'incoming',
    'refund',
  ];
  const outKw = [
    'خصم',
    'سحب',
    'تحويل إلى',
    'تحويل الى',
    'دفع',
    'سداد',
    'شراء',
    'من حسابك',
    'صادر',
    'debited',
    'sent',
    'transferred to',
    'paid',
    'withdrawn',
    'outgoing',
  ];
  var inScore = inKw.where((k) => low.contains(k)).length;
  final outScore = outKw.where((k) => low.contains(k)).length;
  if (low.contains('من:') && low.contains('إلى حسابك')) {
    inScore += 2;
  }
  // If "تم تحويل مبلغ ... إلى حسابك" without "من حسابك", it's an incoming transfer
  if (low.contains('تم تحويل') &&
      (low.contains('إلى حسابك') || low.contains('الى حسابك')) &&
      !low.contains('من حسابك')) {
    inScore += 2;
  }
  final direction = inScore > outScore ? 'in' : 'out';

  // 3. Date (extract before stripping dates for amount detection)
  final mDt = RegExp(r'(\d{4}[-/]\d{1,2}[-/]\d{1,2})').firstMatch(norm);
  final dt = mDt != null
      ? mDt.group(1)!.replaceAll('/', '-')
      : (clock ?? DateTime.now)().toIso8601String().substring(0, 10);

  // Strip dates before searching for amounts so date parts (e.g. 07) are never picked up
  final normNoDates = norm
      .replaceAll(RegExp(r'\b\d{4}[-/]\d{1,2}[-/]\d{1,2}\b'), ' ')
      .replaceAll(RegExp(r'\b\d{1,2}[-/]\d{1,2}[-/]\d{4}\b'), ' ');

  // 4. Amount
  double? amt;
  final mPref = RegExp(
    r'(?:مبلغ|المبلغ|amount|amt)\s*[:=]?\s*(\d[\d,]*(?:\.\d+)?)|(\d[\d,]*(?:\.\d+)?)\s*(?:ج\.?س|جنيه|sdg|sar|usd|ريال|دولار)',
    caseSensitive: false,
  ).firstMatch(normNoDates);

  if (mPref != null) {
    final numS = (mPref.group(1) ?? mPref.group(2))!.replaceAll(',', '');
    amt = double.tryParse(numS);
  } else {
    final cands = <double>[];
    for (final m in RegExp(r'\b\d[\d,]*(?:\.\d+)?\b').allMatches(normNoDates)) {
      final token = m.group(0)!;
      if (RegExp(r'^20\d{2}$').hasMatch(token)) continue;
      final val = double.tryParse(token.replaceAll(',', ''));
      if (val != null && val > 0 && val < 1e9) {
        cands.add(val);
      }
    }
    if (cands.isNotEmpty) {
      amt = cands.reduce(math.max);
    }
  }
  if (amt == null || amt <= 0) {
    throw const CalcException(CalcError.invalid, 'Could not detect amount');
  }

  // 5. Reference / transaction ID
  var ref = '';
  final mRef = RegExp(
    r'(?:رقم العملية|المرجع|مرجع|العملية|ref|txn|trx|id)\s*[:#=-]?\s*([A-Za-z0-9-]{4,24})',
    caseSensitive: false,
  ).firstMatch(norm);
  if (mRef != null) {
    ref = mRef.group(1)!;
  }

  // 6. Counterparty
  var party = '';
  final mParty = RegExp(
    r'(?:المستفيد|المرسل|من|إلى|الى|طرف|from|to|beneficiary)\s*[:=]\s*([^\n,|،]+)',
    caseSensitive: false,
  ).firstMatch(norm);
  if (mParty != null) {
    final rawParty = mParty.group(1)!.trim();
    party = rawParty.length > 40 ? rawParty.substring(0, 40) : rawParty;
  }

  // 7. Direction-aware account categorization
  var suggCode = direction == 'in' ? '4010' : '5150';
  var suggName = direction == 'in' ? 'Sales revenue' : 'Other expenses';
  var conf = 72;

  for (final rule in _catRules) {
    if (rule.directionHint != null && rule.directionHint != direction) {
      continue;
    }
    if (rule.keywords.any((k) => low.contains(k))) {
      suggCode = rule.code;
      suggName = rule.name;
      conf = 94;
      break;
    }
  }
  if (ref.isNotEmpty) {
    conf = math.min(99, conf + 4);
  }

  return {
    'platform': platformName,
    'direction': direction,
    'amount': amt,
    'ref': ref,
    'party': party,
    'date': dt,
    'acct_code': suggCode,
    'acct_name': suggName,
    'confidence': conf,
    'raw': rawTxt,
  };
}

Map<String, dynamic> summarizeBankNotices(List<Map<String, dynamic>> notices) {
  var totIn = 0.0;
  var totOut = 0.0;
  final byPlat = <String, double>{};

  for (final n in notices) {
    final dir = n['direction'] as String?;
    final amt = (n['amount'] as num).toDouble();
    if (dir == 'in') {
      totIn += amt;
    } else if (dir == 'out') {
      totOut += amt;
    }
    final p = (n['platform'] as String?) ?? 'Bank Transfer';
    byPlat[p] = (byPlat[p] ?? 0.0) + (dir == 'in' ? amt : -amt);
  }

  return {
    'count': notices.length,
    'total_in': totIn,
    'total_out': totOut,
    'net': totIn - totOut,
    'by_platform': byPlat,
  };
}

bool isDuplicateNotice(
  Map<String, dynamic> parsed,
  List<Map<String, dynamic>> notices,
) {
  final ref = (parsed['ref'] as String? ?? '').trim();
  final rawTxt = (parsed['raw'] as String? ?? '').trim();
  for (final n in notices) {
    if (ref.isNotEmpty && n['ref'] == ref) return true;
    if (rawTxt.isNotEmpty && (n['raw'] as String? ?? '').trim() == rawTxt) {
      return true;
    }
  }
  return false;
}
