import 'dart:math' as math;
import 'package:decimal/decimal.dart';
import 'errors.dart';
import 'formatting.dart';
import 'words.dart';

double _reqNum(Map<String, dynamic> v, String k) {
  final val = v[k];
  if (val == null) {
    throw const CalcException(CalcError.invalid, 'Fill all required fields');
  }
  return (val as num).toDouble();
}

double? _optNum(Map<String, dynamic> v, String k) {
  final val = v[k];
  return val == null ? null : (val as num).toDouble();
}

double? _safeDiv(double? a, double? b, [double mul = 1.0]) {
  if (a == null || b == null || b == 0) return null;
  return a / b * mul;
}

List<List<dynamic>> toolEq(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final aRaw = v['a'];
  final lRaw = v['l'];
  final eRaw = v['e'];
  final a = aRaw == null ? null : Decimal.parse((aRaw as num).toString());
  final l = lRaw == null ? null : Decimal.parse((lRaw as num).toString());
  final e = eRaw == null ? null : Decimal.parse((eRaw as num).toString());
  final blanks = [a == null, l == null, e == null].where((b) => b).length;

  if (blanks == 1) {
    late final String k;
    late final Decimal val;
    if (a == null) {
      k = 'Assets';
      val = l! + e!;
    } else if (l == null) {
      k = 'Liabilities';
      val = a - e!;
    } else {
      k = 'Equity';
      val = a - l;
    }
    return [
      [k, moneyDecimal(val, cur: cur), true],
      [
        'Status',
        ['Balanced'],
      ],
    ];
  }
  if (blanks == 0) {
    final d = a! - (l! + e!);
    final tol = Decimal.parse('0.005');
    return [
      ['Difference', moneyDecimal(d, cur: cur), true],
      [
        'Status',
        d.abs() < tol ? ['Balanced'] : ['Not balanced'],
      ],
    ];
  }
  throw const CalcException(CalcError.invalid, 'Leave exactly one field blank');
}

List<List<dynamic>> toolTb(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final raw =
      (v['lines'] as String? ?? '').replaceAll('،', ',').replaceAll('؛', ';');
  final lines =
      raw.split(RegExp(r'\r?\n')).where((x) => x.trim().isNotEmpty).toList();
  if (lines.isEmpty) {
    throw const CalcException(CalcError.invalid, 'Fill all required fields');
  }
  var dr = Decimal.zero;
  var cr = Decimal.zero;
  for (var i = 0; i < lines.length; i++) {
    final p = lines[i].split(RegExp(r'[,;\t]')).map((x) => x.trim()).toList();
    if (p.length < 3) {
      throw CalcException(CalcError.invalid, 'Invalid line ${i + 1}');
    }
    dr += parseDecimal(p[p.length - 2], defaultValue: Decimal.zero) ??
        Decimal.zero;
    cr += parseDecimal(p[p.length - 1], defaultValue: Decimal.zero) ??
        Decimal.zero;
  }
  final d = dr - cr;
  final tol = Decimal.parse('0.005');
  return [
    ['Accounts', lines.length.toString()],
    ['Total debits', moneyDecimal(dr, cur: cur)],
    ['Total credits', moneyDecimal(cr, cur: cur)],
    ['Difference', moneyDecimal(d, cur: cur), true],
    [
      'Status',
      d.abs() < tol ? ['Balanced'] : ['Not balanced'],
    ],
  ];
}

List<List<dynamic>> toolRatio(Map<String, dynamic> v) {
  final ca = _optNum(v, 'ca');
  final cl = _optNum(v, 'cl');
  final inv = _optNum(v, 'inv');
  final tl = _optNum(v, 'tl');
  final eq = _optNum(v, 'eq');
  final rev = _optNum(v, 'rev');
  final cogs = _optNum(v, 'cogs');
  final ni = _optNum(v, 'ni');
  final ta = _optNum(v, 'ta');
  final gp = (rev == null || cogs == null) ? null : rev - cogs;

  final items = <(String, double?, String)>[
    ('Current ratio', _safeDiv(ca, cl), 'x'),
    ('Quick ratio', _safeDiv(ca == null ? null : ca - (inv ?? 0), cl), 'x'),
    ('Debt-to-equity', _safeDiv(tl, eq), 'x'),
    ('Debt ratio', _safeDiv(tl, ta, 100), '%'),
    ('Gross profit margin', _safeDiv(gp, rev, 100), '%'),
    ('Net profit margin', _safeDiv(ni, rev, 100), '%'),
    ('Return on assets', _safeDiv(ni, ta, 100), '%'),
    ('Return on equity', _safeDiv(ni, eq, 100), '%'),
    ('Asset turnover', _safeDiv(rev, ta), 'x'),
    ('Inventory turnover', _safeDiv(cogs, inv), 'x'),
    (
      'Days in inventory',
      inv != null ? _safeDiv(365 * inv, cogs) : null,
      'd',
    ),
  ];

  final rows = <List<dynamic>>[];
  for (final (name, val, kind) in items) {
    if (val != null) {
      final txt = kind == '%' ? pct(val) : numf(val);
      rows.add([name, txt, rows.isEmpty]);
    }
  }
  if (rows.isEmpty) {
    throw const CalcException(CalcError.invalid, 'Fill all required fields');
  }
  return rows;
}

List<List<dynamic>> toolDep(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final cost = _reqNum(v, 'cost');
  final salv = _reqNum(v, 'salv');
  final life = _reqNum(v, 'life');
  final m = v['m'] as String;
  if (salv > cost || salv < 0) {
    throw const CalcException(CalcError.invalid, 'Invalid number');
  }
  final base = cost - salv;
  final units = <double>[];
  double total = 0;
  int years;

  if (m == 'Units of production') {
    final rawUnits = (v['units'] as String? ?? '')
        .trim()
        .split(RegExp(r'[,;\s،]+'))
        .where((x) => x.isNotEmpty)
        .toList();
    for (final u in rawUnits) {
      final parsed = double.tryParse(u);
      if (parsed == null) {
        throw const CalcException(CalcError.invalid, 'Invalid number');
      }
      units.add(parsed);
    }
    total = _reqNum(v, 'total');
    if (units.isEmpty || total <= 0) {
      throw const CalcException(CalcError.invalid, 'Fill all required fields');
    }
    years = units.length;
  } else {
    years = life.toInt();
    if (years < 1 || years > 60) {
      throw const CalcException(CalcError.invalid, 'Invalid number');
    }
  }

  var bv = cost;
  var acc = 0.0;
  var first = 0.0;
  final sched = <List<dynamic>>[];

  for (var t = 1; t <= years; t++) {
    double e;
    if (m == 'Straight-line') {
      e = base / years;
    } else if (m == 'Declining balance (2x)') {
      e = math.min(bv * 2 / years, bv - salv);
    } else if (m == 'Sum-of-years-digits') {
      e = base * (years - t + 1) / (years * (years + 1) / 2);
    } else {
      e = base * units[t - 1] / total;
    }
    e = math.max(math.min(e, bv - salv), 0.0);
    acc += e;
    bv -= e;
    if (first == 0.0) first = e;
    sched.add([
      'TABLE_ROW',
      [t.toString(), numf(e), numf(acc), numf(bv)],
    ]);
  }

  return [
    ['Depreciable base', money(base, cur: cur)],
    ['Year 1 expense', money(first, cur: cur), true],
    ['Monthly expense (Year 1)', money(first / 12.0, cur: cur)],
    ['Total depreciation', money(acc, cur: cur)],
    [
      'TABLE_HEADER',
      ['Year', 'Expense', 'Accum.', 'Book value'],
    ],
    ...sched,
  ];
}

List<List<dynamic>> toolBep(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final fixed = _reqNum(v, 'fixed');
  final price = _reqNum(v, 'price');
  final variable = _reqNum(v, 'var');
  final cm = price - variable;
  if (cm <= 0) {
    throw const CalcException(
      CalcError.invalid,
      'Contribution margin must be positive',
    );
  }
  final units = fixed / cm;
  final rows = <List<dynamic>>[
    ['Contribution margin / unit', money(cm, cur: cur)],
    ['Contribution margin ratio', pct(cm / price * 100)],
    ['Break-even units', numf((units - 1e-9).ceilToDouble(), 0), true],
    ['Break-even sales', money(units * price, cur: cur)],
  ];
  final target = _optNum(v, 'target');
  if (target != null && target != 0) {
    final tu = (fixed + target) / cm;
    rows.add([
      'Units for target profit',
      numf((tu - 1e-9).ceilToDouble(), 0),
    ]);
    rows.add(['Sales for target profit', money(tu * price, cur: cur)]);
  }
  final exp = _optNum(v, 'exp');
  if (exp != null && exp != 0) {
    rows.add(['Margin of safety', pct((exp - units) / exp * 100)]);
  }
  return rows;
}

List<List<dynamic>> toolVat(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final a = _reqNum(v, 'amount');
  final rate = _reqNum(v, 'rate') / 100.0;
  final mode = v['mode'] as String;
  late final double net;
  late final double vat;
  late final double gross;
  if (mode == 'Add VAT') {
    net = a;
    vat = a * rate;
    gross = a + vat;
  } else {
    net = a / (1 + rate);
    vat = a - net;
    gross = a;
  }
  return [
    ['Net amount', money(net, cur: cur)],
    ['VAT amount', money(vat, cur: cur)],
    ['Gross amount', money(gross, cur: cur), true],
  ];
}

List<List<dynamic>> toolMargin(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final c = _reqNum(v, 'cost');
  final p = _reqNum(v, 'price');
  final prof = p - c;
  final rows = <List<dynamic>>[
    ['Profit', money(prof, cur: cur), true],
    ['Markup on cost', c != 0 ? pct(prof / c * 100) : '—'],
    ['Gross margin', p != 0 ? pct(prof / p * 100) : '—'],
  ];
  final target = _optNum(v, 'target');
  if (target != null) {
    if (target >= 100) {
      throw const CalcException(CalcError.invalid, 'Invalid number');
    }
    rows.add([
      'Price for target margin',
      money(c / (1 - target / 100), cur: cur),
    ]);
  }
  return rows;
}

List<List<dynamic>> toolDisc(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final p = _reqNum(v, 'price');
  final d1 = _reqNum(v, 'd1');
  final d2 = _optNum(v, 'd2') ?? 0.0;
  final f = p * (1 - d1 / 100) * (1 - d2 / 100);
  final eff = p != 0 ? (p - f) / p * 100 : 0.0;
  return [
    ['Final price', money(f, cur: cur), true],
    ['You save', money(p - f, cur: cur)],
    ['Effective discount', pct(eff)],
  ];
}

List<List<dynamic>> toolPct(Map<String, dynamic> v) {
  final o = _reqNum(v, 'old');
  final n = _reqNum(v, 'new');
  if (o == 0) {
    throw const CalcException(CalcError.divZero, 'Division by zero');
  }
  return [
    ['Change', numf(n - o)],
    ['Percent change', pct((n - o) / o.abs() * 100), true],
  ];
}

List<List<dynamic>> toolSi(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final p = _reqNum(v, 'p');
  final rate = _reqNum(v, 'rate');
  final y = _reqNum(v, 'y');
  final intr = p * rate / 100 * y;
  return [
    ['Interest', money(intr, cur: cur), true],
    ['Total amount', money(p + intr, cur: cur)],
  ];
}

List<List<dynamic>> toolCi(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final p = _reqNum(v, 'p');
  final rate = _reqNum(v, 'rate') / 100;
  final y = _reqNum(v, 'y');
  final n = _reqNum(v, 'n');
  if (n <= 0) {
    throw const CalcException(CalcError.invalid, 'Invalid number');
  }
  final fv = p * math.pow(1 + rate / n, n * y);
  final ear = (math.pow(1 + rate / n, n) - 1) * 100;
  return [
    ['Future value', money(fv, cur: cur), true],
    ['Interest earned', money(fv - p, cur: cur)],
    ['Effective annual rate', pct(ear)],
  ];
}

List<List<dynamic>> toolLoan(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final a = _reqNum(v, 'a');
  final rate = _reqNum(v, 'rate') / 1200;
  final y = _reqNum(v, 'y');
  final n = (y * 12).round();
  if (n < 1 || n > 600) {
    throw const CalcException(CalcError.invalid, 'Invalid number');
  }
  final pm =
      rate == 0 ? a / n : a * rate / (1 - math.pow(1 + rate, -n).toDouble());
  final rows = <List<dynamic>>[
    ['Monthly payment', money(pm, cur: cur), true],
    ['Total payments', money(pm * n, cur: cur)],
    ['Total interest', money(pm * n - a, cur: cur)],
    ['First month interest', money(a * rate, cur: cur)],
    ['First month principal', money(pm - a * rate, cur: cur)],
  ];
  final schedMode = v['sched'] as String? ?? 'Yearly';
  var bal = a;
  if (schedMode == 'Monthly') {
    rows.add([
      'TABLE_HEADER',
      ['Month', 'Principal', 'Interest', 'Balance'],
    ]);
    final limit = math.min(n, 360);
    for (var m = 1; m <= limit; m++) {
      final intr = bal * rate;
      final prin = math.min(pm - intr, bal);
      bal = math.max(0.0, bal - prin);
      rows.add([
        'TABLE_ROW',
        [m.toString(), numf(prin), numf(intr), numf(bal)],
      ]);
    }
  } else {
    rows.add([
      'TABLE_HEADER',
      ['Year', 'Principal', 'Interest', 'Balance'],
    ]);
    var yrP = 0.0;
    var yrI = 0.0;
    for (var m = 1; m <= n; m++) {
      final intr = bal * rate;
      final prin = math.min(pm - intr, bal);
      bal = math.max(0.0, bal - prin);
      yrP += prin;
      yrI += intr;
      if (m % 12 == 0 || m == n) {
        final yrNum = (m + 11) ~/ 12;
        rows.add([
          'TABLE_ROW',
          [yrNum.toString(), numf(yrP), numf(yrI), numf(bal)],
        ]);
        yrP = 0.0;
        yrI = 0.0;
      }
    }
  }
  return rows;
}

List<List<dynamic>> toolTvm(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final a = _reqNum(v, 'a');
  final i = _reqNum(v, 'rate') / 100;
  final n = _reqNum(v, 'n');
  final pmt = _optNum(v, 'pmt') ?? 0.0;
  final rows = <List<dynamic>>[
    [
      'Future value of lump sum',
      money(a * math.pow(1 + i, n), cur: cur),
      true,
    ],
    ['Present value of lump sum', money(a / math.pow(1 + i, n), cur: cur)],
  ];
  if (pmt != 0) {
    final fva = i == 0 ? pmt * n : pmt * (math.pow(1 + i, n) - 1) / i;
    final pva = i == 0 ? pmt * n : pmt * (1 - math.pow(1 + i, -n)) / i;
    rows.add(['FV of ordinary annuity', money(fva, cur: cur)]);
    rows.add(['PV of ordinary annuity', money(pva, cur: cur)]);
    rows.add(['FV of annuity due', money(fva * (1 + i), cur: cur)]);
    rows.add(['PV of annuity due', money(pva * (1 + i), cur: cur)]);
  }
  return rows;
}

double _calcNpv(double i, List<double> f) {
  var sum = 0.0;
  for (var t = 0; t < f.length; t++) {
    sum += f[t] / math.pow(1 + i, t);
  }
  return sum;
}

double? _calcIrr(List<double> f) {
  var lo = -0.99;
  var hi = 10.0;
  var a = _calcNpv(lo, f);
  final b = _calcNpv(hi, f);
  if (a * b > 0) return null;
  for (var iter = 0; iter < 200; iter++) {
    final mid = (lo + hi) / 2;
    final m = _calcNpv(mid, f);
    if (a * m <= 0) {
      hi = mid;
    } else {
      lo = mid;
      a = m;
    }
  }
  return (lo + hi) / 2;
}

List<List<dynamic>> toolNpv(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final i = _reqNum(v, 'rate') / 100;
  if (i <= -1) {
    throw const CalcException(CalcError.invalid, 'Invalid number');
  }
  final rawFlows = (v['flows'] as String? ?? '')
      .trim()
      .split(RegExp(r'[,;\s،]+'))
      .where((x) => x.isNotEmpty)
      .toList();
  final f = <double>[];
  for (final s in rawFlows) {
    final parsed = double.tryParse(s);
    if (parsed == null) {
      throw const CalcException(CalcError.invalid, 'Invalid number');
    }
    f.add(parsed);
  }
  if (f.length < 2) {
    throw const CalcException(CalcError.invalid, 'Enter at least 2 cash flows');
  }
  final npv = _calcNpv(i, f);
  final irr = _calcIrr(f);
  double? pb;
  var cum = 0.0;
  for (var t = 0; t < f.length; t++) {
    final cf = f[t];
    final prev = cum;
    cum += cf;
    if (t > 0 && prev < 0 && cum >= 0 && cf > 0) {
      pb = t - 1 + (-prev) / cf;
      break;
    }
  }
  final rows = <List<dynamic>>[
    ['NPV', money(npv, cur: cur), true],
    ['IRR', irr != null ? pct(irr * 100) : '—'],
    [
      'Payback period',
      pb != null
          ? [
              ['{} years', numf(pb)],
            ]
          : '—',
    ],
  ];
  if (f[0] < 0) {
    rows.add(['Profitability index', numf((npv - f[0]) / -f[0], 3)]);
  }
  return rows;
}

List<List<dynamic>> toolZakat(Map<String, dynamic> v, {String cur = 'SAR'}) {
  if (v['cash'] == null &&
      v['goods'] == null &&
      v['rec'] == null &&
      v['debt'] == null) {
    throw const CalcException(CalcError.invalid, 'Fill all required fields');
  }
  final cash = _optNum(v, 'cash') ?? 0.0;
  final goods = _optNum(v, 'goods') ?? 0.0;
  final rec = _optNum(v, 'rec') ?? 0.0;
  final debt = _optNum(v, 'debt') ?? 0.0;
  final rate = _optNum(v, 'rate') ?? 2.5;
  final gold = _optNum(v, 'gold');

  final base = cash + goods + rec - debt;
  final nisab = (gold != null && gold != 0) ? 85 * gold : null;
  final ok = base > 0 && (nisab == null || base >= nisab);

  final rows = <List<dynamic>>[
    ['Zakat base', money(base, cur: cur)],
    ['Zakat due', money(ok ? base * rate / 100 : 0.0, cur: cur), true],
  ];
  if (nisab != null) {
    rows.add(['Nisab (85 g gold)', money(nisab, cur: cur)]);
    rows.add([
      'Status',
      ok ? ['Nisab reached'] : ['Below nisab'],
    ]);
  }
  return rows;
}

List<List<dynamic>> toolInc(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final rev = _reqNum(v, 'rev');
  final cogs = _optNum(v, 'cogs') ?? 0.0;
  final opex = _optNum(v, 'opex') ?? 0.0;
  final oinc = _optNum(v, 'oinc') ?? 0.0;
  final oexp = _optNum(v, 'oexp') ?? 0.0;
  final gp = rev - cogs;
  final ebit = gp - opex;
  final ni = ebit + oinc - oexp;
  final rows = <List<dynamic>>[
    ['Revenue', money(rev, cur: cur)],
    ['Cost of goods sold', money(cogs, cur: cur)],
    ['Gross profit', money(gp, cur: cur), true],
    ['Gross profit margin', rev != 0 ? pct(gp / rev * 100) : '—'],
    ['Operating expenses', money(opex, cur: cur)],
    ['Operating profit', money(ebit, cur: cur)],
  ];
  if (oinc != 0) rows.add(['Other revenue', money(oinc, cur: cur)]);
  if (oexp != 0) rows.add(['Other / tax expenses', money(oexp, cur: cur)]);
  rows.addAll([
    ['Net profit', money(ni, cur: cur), true],
    ['Net profit margin', rev != 0 ? pct(ni / rev * 100) : '—'],
    [
      'Status',
      ni >= 0 ? ['Profit'] : ['Loss'],
    ],
  ]);
  return rows;
}

List<List<dynamic>> toolPay(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final basic = _reqNum(v, 'basic');
  final allow = _optNum(v, 'allow') ?? 0.0;
  final ot = _optNum(v, 'ot') ?? 0.0;
  final dedPct = _optNum(v, 'ded') ?? 0.0;
  final otherDed = _optNum(v, 'oded') ?? 0.0;
  final gross = basic + allow + ot;
  final gosi = basic * dedPct / 100.0;
  final net = gross - gosi - otherDed;
  final rows = <List<dynamic>>[
    ['Gross salary', money(gross, cur: cur)],
    ['Social insurance / % ded', money(gosi, cur: cur)],
    ['Other deductions', money(otherDed, cur: cur)],
    ['Net monthly salary', money(net, cur: cur), true],
    ['Annual net salary', money(net * 12, cur: cur)],
  ];
  final yrs = _optNum(v, 'yrs') ?? 0.0;
  if (yrs > 0) {
    final eos = yrs <= 5
        ? (gross / 2.0) * yrs
        : (gross / 2.0) * 5.0 + gross * (yrs - 5.0);
    rows.add(['End of service gratuity', money(eos, cur: cur)]);
  }
  return rows;
}

List<List<dynamic>> toolAging(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final b1 = _optNum(v, 'b1') ?? 0.0;
  final b2 = _optNum(v, 'b2') ?? 0.0;
  final b3 = _optNum(v, 'b3') ?? 0.0;
  final b4 = _optNum(v, 'b4') ?? 0.0;
  final tot = b1 + b2 + b3 + b4;
  if (tot <= 0) {
    throw const CalcException(CalcError.invalid, 'Fill all required fields');
  }
  final p1 = (_optNum(v, 'p1') ?? 1.0) / 100.0;
  final p2 = (_optNum(v, 'p2') ?? 5.0) / 100.0;
  final p3 = (_optNum(v, 'p3') ?? 15.0) / 100.0;
  final p4 = (_optNum(v, 'p4') ?? 50.0) / 100.0;
  final prov = b1 * p1 + b2 * p2 + b3 * p3 + b4 * p4;
  return [
    ['Total receivables', money(tot, cur: cur)],
    ['Doubtful accounts allowance', money(prov, cur: cur), true],
    ['Net realizable receivables', money(tot - prov, cur: cur)],
    [
      'TABLE_HEADER',
      ['Bucket', 'Amount', 'Share', 'Provision'],
    ],
    [
      'TABLE_ROW',
      [
        '0-30',
        numf(b1),
        '${(b1 / tot * 100).toStringAsFixed(1)}%',
        numf(b1 * p1)
      ],
    ],
    [
      'TABLE_ROW',
      [
        '31-60',
        numf(b2),
        '${(b2 / tot * 100).toStringAsFixed(1)}%',
        numf(b2 * p2)
      ],
    ],
    [
      'TABLE_ROW',
      [
        '61-90',
        numf(b3),
        '${(b3 / tot * 100).toStringAsFixed(1)}%',
        numf(b3 * p3)
      ],
    ],
    [
      'TABLE_ROW',
      [
        '90+',
        numf(b4),
        '${(b4 / tot * 100).toStringAsFixed(1)}%',
        numf(b4 * p4)
      ],
    ],
  ];
}

List<List<dynamic>> toolBank(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final bankBal = _reqNum(v, 'bank');
  final depTr = _optNum(v, 'dep_tr') ?? 0.0;
  final outChk = _optNum(v, 'out_chk') ?? 0.0;
  final bookBal = _reqNum(v, 'book');
  final bankCol = _optNum(v, 'bank_col') ?? 0.0;
  final bankFee = _optNum(v, 'bank_fee') ?? 0.0;
  final adjBank = bankBal + depTr - outChk;
  final adjBook = bookBal + bankCol - bankFee;
  final diff = adjBank - adjBook;
  return [
    ['Adjusted bank balance', money(adjBank, cur: cur), true],
    ['Adjusted book balance', money(adjBook, cur: cur)],
    ['Difference', money(diff, cur: cur)],
    [
      'Status',
      diff.abs() < 0.005 ? ['Reconciled'] : ['Not reconciled'],
    ],
  ];
}

List<List<dynamic>> toolCf(Map<String, dynamic> v, {String cur = 'SAR'}) {
  final ocf = _reqNum(v, 'ocf');
  final capex = _optNum(v, 'capex') ?? 0.0;
  final ca = _optNum(v, 'ca') ?? 0.0;
  final cl = _optNum(v, 'cl') ?? 0.0;
  final fcf = ocf - capex;
  final wc = ca - cl;
  final rows = <List<dynamic>>[
    ['Free cash flow', money(fcf, cur: cur), true],
    ['Working capital', money(wc, cur: cur)],
  ];
  if (cl > 0) {
    rows.add(['Current ratio', numf(ca / cl)]);
  }
  final burn = _optNum(v, 'burn');
  if (burn != null && burn > 0 && ca > 0) {
    rows.add(['Cash runway (months)', numf(ca / burn, 1)]);
  }
  return rows;
}

List<List<dynamic>> toolWords(Map<String, dynamic> v) {
  final n = _reqNum(v, 'num');
  final c = (v['cur_w'] as String?) ?? 'NONE';
  final d = Decimal.parse(n.toString());
  return [
    ['Number', numg(n)],
    ['Arabic (Tafqeet)', numToWordsArDecimal(d, curCode: c), true],
    ['English', numToWordsEnDecimal(d, curCode: c)],
  ];
}

List<List<dynamic>> toolRound(Map<String, dynamic> v) {
  final n = _reqNum(v, 'num');
  final x = Decimal.parse(n.toString());
  final two = Decimal.fromInt(2);
  final five = Decimal.fromInt(5);
  final ten = Decimal.fromInt(10);

  final r0 = roundHalfUpDecimal(x, 0).toBigInt().toInt();
  final r2 = roundHalfUpDecimal(x, 2);
  final r3 = roundHalfUpDecimal(x, 3);
  final rHalf = roundHalfUpDecimal(x * two, 0).toDouble() / 2.0;
  final r5 = (roundHalfUpDecimal(
              (x / five).toDecimal(scaleOnInfinitePrecision: 16), 0) *
          five)
      .toDouble();
  final r10 = (roundHalfUpDecimal(
              (x / ten).toDecimal(scaleOnInfinitePrecision: 16), 0) *
          ten)
      .toDouble();

  return [
    ['Nearest integer', r0.toString(), true],
    ['2 decimal places', r2.toStringAsFixed(2)],
    ['3 decimal places', r3.toStringAsFixed(3)],
    ['Round up (ceil)', n.ceil().toString()],
    ['Round down (floor)', n.floor().toString()],
    ['Nearest 0.5', numg(rHalf)],
    ['Nearest 5', numg(r5)],
    ['Nearest 10', numg(r10)],
  ];
}

List<List<dynamic>> runTool(
  String key,
  Map<String, dynamic> v, {
  String cur = 'SAR',
}) {
  switch (key) {
    case 'EQ':
      return toolEq(v, cur: cur);
    case 'TB':
      return toolTb(v, cur: cur);
    case 'RATIO':
      return toolRatio(v);
    case 'DEP':
      return toolDep(v, cur: cur);
    case 'BEP':
      return toolBep(v, cur: cur);
    case 'VAT':
      return toolVat(v, cur: cur);
    case 'MARGIN':
      return toolMargin(v, cur: cur);
    case 'DISC':
      return toolDisc(v, cur: cur);
    case 'PCT':
      return toolPct(v);
    case 'SI':
      return toolSi(v, cur: cur);
    case 'CI':
      return toolCi(v, cur: cur);
    case 'LOAN':
      return toolLoan(v, cur: cur);
    case 'TVM':
      return toolTvm(v, cur: cur);
    case 'NPV':
      return toolNpv(v, cur: cur);
    case 'ZAKAT':
      return toolZakat(v, cur: cur);
    case 'INC':
      return toolInc(v, cur: cur);
    case 'PAY':
      return toolPay(v, cur: cur);
    case 'AGING':
      return toolAging(v, cur: cur);
    case 'BANK':
      return toolBank(v, cur: cur);
    case 'CF':
      return toolCf(v, cur: cur);
    case 'WORDS':
      return toolWords(v);
    case 'ROUND':
      return toolRound(v);
    default:
      throw CalcException(CalcError.invalid, 'Unknown tool: $key');
  }
}
