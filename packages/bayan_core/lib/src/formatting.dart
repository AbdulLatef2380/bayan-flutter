import 'package:decimal/decimal.dart';
import 'package:decimal/intl.dart';
import 'errors.dart';

/// Convert Arabic-Indic digits and Arabic decimal/thousands separators to ASCII.
String a2e(String input) {
  const arDigits = '٠١٢٣٤٥٦٧٨٩';
  final sb = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    final idx = arDigits.indexOf(ch);
    if (idx >= 0) {
      sb.write(idx);
    } else if (ch == '٫') {
      sb.write('.');
    } else if (ch == '٬') {
      sb.write(',');
    } else {
      sb.write(ch);
    }
  }
  return sb.toString();
}

/// Group integer digits with commas (e.g. "1234567.89" -> "1,234,567.89").
String groupDigits(String s) {
  if (s.isEmpty) return s;
  final neg = s.startsWith('-');
  final body = neg ? s.substring(1) : s;
  final dotIdx = body.indexOf('.');
  final intPart = dotIdx >= 0 ? body.substring(0, dotIdx) : body;
  final fracPart = dotIdx >= 0 ? body.substring(dotIdx) : '';
  if (intPart.length <= 3) return s;
  final sb = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) {
      sb.write(',');
    }
    sb.write(intPart[i]);
  }
  return '${neg ? '-' : ''}${sb.toString()}$fracPart';
}

/// Exact Decimal half-up rounding (fixes Python binary float artefacts like 1.005 -> 1.00).
Decimal roundHalfUpDecimal(Decimal value, int decimals) {
  if (decimals == 0) {
    return value >= Decimal.zero
        ? (value + Decimal.parse('0.5')).floor()
        : (value - Decimal.parse('0.5')).ceil();
  }
  var factor = Decimal.one;
  for (var i = 0; i < decimals; i++) {
    factor *= Decimal.fromInt(10);
  }
  final scaled = value * factor;
  final rounded = scaled >= Decimal.zero
      ? (scaled + Decimal.parse('0.5')).floor()
      : (scaled - Decimal.parse('0.5')).ceil();
  return (rounded / factor).toDecimal(scaleOnInfinitePrecision: decimals + 4);
}

double roundHalfUp(double x, [int decimals = 0]) {
  final d = Decimal.parse(x.toString());
  return roundHalfUpDecimal(d, decimals).toDouble();
}

/// Format a Decimal or num with fixed [decimals] and comma grouping.
String numf(num x, [int decimals = 2]) {
  if (x.isNaN || x.isInfinite) {
    throw const CalcException(CalcError.overflow, 'Invalid result');
  }
  final d = Decimal.parse(x.toString());
  final r = roundHalfUpDecimal(d, decimals);
  final fixed = r.toStringAsFixed(decimals);
  return groupDigits(fixed);
}

String numfDecimal(Decimal d, [int decimals = 2]) {
  final r = roundHalfUpDecimal(d, decimals);
  return groupDigits(r.toStringAsFixed(decimals));
}

String numg(num x) {
  final d = Decimal.parse(x.toString());
  final r = roundHalfUpDecimal(d, 4);
  var s = r.toStringAsFixed(4);
  if (s.contains('.')) {
    s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return groupDigits(s);
}

String money(num x, {String currency = 'SAR', String? cur}) {
  final selectedCurrency = cur ?? currency;
  final formatted = numf(x, 2);
  return selectedCurrency.trim().isEmpty
      ? formatted
      : '$formatted $selectedCurrency';
}

String moneyDecimal(Decimal d, {String currency = 'SAR', String? cur}) {
  final selectedCurrency = cur ?? currency;
  final formatted = numfDecimal(d, 2);
  return selectedCurrency.trim().isEmpty
      ? formatted
      : '$formatted $selectedCurrency';
}

String pct(num x) => '${numf(x, 2)}%';

/// Parse user-entered numeric text (handles Arabic-Indic digits and commas).
double? parseNum(String? s, {double? defaultValue}) {
  final cleaned = a2e(s ?? '').trim().replaceAll(',', '');
  if (cleaned.isEmpty) return defaultValue;
  final v = double.tryParse(cleaned);
  if (v == null || v.isNaN || v.isInfinite) {
    throw const CalcException(CalcError.invalid, 'Invalid number');
  }
  return v;
}

Decimal? parseDecimal(String? s, {Decimal? defaultValue}) {
  final cleaned = a2e(s ?? '').trim().replaceAll(',', '');
  if (cleaned.isEmpty) return defaultValue;
  try {
    return Decimal.parse(cleaned);
  } catch (_) {
    throw const CalcException(CalcError.invalid, 'Invalid number');
  }
}

/// Parse strict ISO date YYYY-MM-DD.
String parseDate(String s) {
  final norm = a2e(s).trim();
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(norm);
  if (m == null) {
    throw const CalcException(CalcError.invalid, 'Invalid date');
  }
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final da = int.parse(m.group(3)!);
  final dt = DateTime.tryParse(norm);
  if (dt == null || dt.year != y || dt.month != mo || dt.day != da) {
    throw const CalcException(CalcError.invalid, 'Invalid date');
  }
  return norm;
}

String fdate(String isoDate) => isoDate;
