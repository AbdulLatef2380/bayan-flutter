import 'package:decimal/decimal.dart';

const List<String> _arOnes = [
  '',
  'واحد',
  'اثنان',
  'ثلاثة',
  'أربعة',
  'خمسة',
  'ستة',
  'سبعة',
  'ثمانية',
  'تسعة',
];

const List<String> _arTens = [
  '',
  'عشرة',
  'عشرون',
  'ثلاثون',
  'أربعون',
  'خمسون',
  'ستون',
  'سبعون',
  'ثمانون',
  'تسعون',
];

const List<String> _arTeens = [
  'عشرة',
  'أحد عشر',
  'اثنا عشر',
  'ثلاثة عشر',
  'أربعة عشر',
  'خمسة عشر',
  'ستة عشر',
  'سبعة عشر',
  'ثمانية عشر',
  'تسعة عشر',
];

const List<String> _arHuns = [
  '',
  'مائة',
  'مائتان',
  'ثلاثمائة',
  'أربعمائة',
  'خمسمائة',
  'ستمائة',
  'سبعمائة',
  'ثمانمائة',
  'تسعمائة',
];

const List<List<String>> _arScales = [
  ['', '', '', ''],
  ['ألف', 'ألفان', 'آلاف', 'ألفاً'],
  ['مليون', 'مليونان', 'ملايين', 'مليوناً'],
  ['مليار', 'ملياران', 'مليارات', 'ملياراً'],
  ['تريليون', 'تريليونان', 'تريليونات', 'تريليوناً'],
];

const Map<String, List<String>> curWordsAr = {
  'NONE': ['', '', '', ''],
  'SAR': ['ريال سعودي', 'ريالان', 'ريالات', 'هللة'],
  'SDG': ['جنيه سوداني', 'جنيهان', 'جنيهات', 'قرش'],
  'EGP': ['جنيه مصري', 'جنيهان', 'جنيهات', 'قرش'],
  'USD': ['دولار أمريكي', 'دولاران', 'دولارات', 'سنت'],
  'EUR': ['يورو', 'يوروان', 'يورو', 'سنت'],
  'AED': ['درهم إماراتي', 'درهمان', 'دراهم', 'فلس'],
  'KWD': ['دينار كويتي', 'ديناران', 'دنانير', 'فلس'],
  'QAR': ['ريال قطري', 'ريالان', 'ريالات', 'درهم'],
  'GBP': ['جنيه إسترليني', 'جنيهان', 'جنيهات', 'بنس'],
};

const Map<String, List<String>> curWordsEn = {
  'NONE': ['', '', '', ''],
  'SAR': ['Saudi Riyal', 'Saudi Riyals', 'Halala', 'Halalas'],
  'SDG': ['Sudanese Pound', 'Sudanese Pounds', 'Piastre', 'Piastres'],
  'EGP': ['Egyptian Pound', 'Egyptian Pounds', 'Piastre', 'Piastres'],
  'USD': ['US Dollar', 'US Dollars', 'Cent', 'Cents'],
  'EUR': ['Euro', 'Euros', 'Cent', 'Cents'],
  'AED': ['UAE Dirham', 'UAE Dirhams', 'Fils', 'Fils'],
  'KWD': ['Kuwaiti Dinar', 'Kuwaiti Dinars', 'Fils', 'Fils'],
  'QAR': ['Qatari Riyal', 'Qatari Riyals', 'Dirham', 'Dirhams'],
  'GBP': ['British Pound', 'British Pounds', 'Pence', 'Pence'],
};

String _arUnder1000(int n) {
  final parts = <String>[];
  final h = n ~/ 100;
  final rem = n % 100;
  if (h > 0) parts.add(_arHuns[h]);
  if (rem > 0) {
    if (rem < 10) {
      parts.add(_arOnes[rem]);
    } else if (rem < 20) {
      parts.add(_arTeens[rem - 10]);
    } else {
      final o = rem % 10;
      final t = rem ~/ 10;
      if (o > 0) {
        parts.add('${_arOnes[o]} و${_arTens[t]}');
      } else {
        parts.add(_arTens[t]);
      }
    }
  }
  return parts.join(' و');
}

String _arInt(int n) {
  if (n == 0) return 'صفر';
  final groups = <String>[];
  var idx = 0;
  var cur = n;
  while (cur > 0) {
    final chunk = cur % 1000;
    cur ~/= 1000;
    if (chunk > 0) {
      if (idx == 0) {
        groups.add(_arUnder1000(chunk));
      } else {
        final sc = _arScales[idx];
        if (chunk == 1) {
          groups.add(sc[0]);
        } else if (chunk == 2) {
          groups.add(sc[1]);
        } else if (chunk >= 3 && chunk <= 10) {
          groups.add('${_arUnder1000(chunk)} ${sc[2]}');
        } else {
          groups.add('${_arUnder1000(chunk)} ${sc[3]}');
        }
      }
    }
    idx++;
  }
  return groups.reversed.join(' و');
}

const List<String> _enOnes = [
  '',
  'One',
  'Two',
  'Three',
  'Four',
  'Five',
  'Six',
  'Seven',
  'Eight',
  'Nine',
  'Ten',
  'Eleven',
  'Twelve',
  'Thirteen',
  'Fourteen',
  'Fifteen',
  'Sixteen',
  'Seventeen',
  'Eighteen',
  'Nineteen',
];

const List<String> _enTens = [
  '',
  '',
  'Twenty',
  'Thirty',
  'Forty',
  'Fifty',
  'Sixty',
  'Seventy',
  'Eighty',
  'Ninety',
];

const List<String> _enScales = [
  '',
  'Thousand',
  'Million',
  'Billion',
  'Trillion',
];

String _enUnder1000(int n) {
  final parts = <String>[];
  final h = n ~/ 100;
  final rem = n % 100;
  if (h > 0) parts.add('${_enOnes[h]} Hundred');
  if (rem > 0) {
    if (rem < 20) {
      parts.add(_enOnes[rem]);
    } else {
      final t = rem ~/ 10;
      final o = rem % 10;
      parts.add(o > 0 ? '${_enTens[t]}-${_enOnes[o]}' : _enTens[t]);
    }
  }
  return parts.join(' ');
}

String _enInt(int n) {
  if (n == 0) return 'Zero';
  final parts = <String>[];
  var idx = 0;
  var cur = n;
  while (cur > 0) {
    final chunk = cur % 1000;
    cur ~/= 1000;
    if (chunk > 0) {
      final w = _enUnder1000(chunk);
      final sc = _enScales[idx];
      parts.add(sc.isEmpty ? w : '$w $sc');
    }
    idx++;
  }
  return parts.reversed.join(' ');
}

(bool, int, int) _splitAmount(Decimal amount) {
  final neg = amount < Decimal.zero;
  final absVal = amount.abs().round(scale: 2);
  var whole = absVal.truncate().toBigInt().toInt();
  var frac = ((absVal - Decimal.fromInt(whole)) * Decimal.fromInt(100))
      .round()
      .toBigInt()
      .toInt();
  if (frac == 100) {
    whole += 1;
    frac = 0;
  }
  return (neg, whole, frac);
}

String numToWordsAr(num amount, {String curCode = 'NONE'}) {
  return numToWordsArDecimal(
    Decimal.parse(amount.toString()),
    curCode: curCode,
  );
}

String numToWordsArDecimal(Decimal amount, {String curCode = 'NONE'}) {
  final (neg, whole, frac) = _splitAmount(amount);
  var txt = _arInt(whole);
  final cw = curWordsAr[curCode] ?? const ['', '', '', ''];
  if (cw[0].isNotEmpty) {
    if (whole == 1) {
      txt = cw[0];
    } else if (whole == 2) {
      txt = cw[1];
    } else if ((whole % 100) >= 3 && (whole % 100) <= 10) {
      txt = '$txt ${cw[2]}';
    } else {
      txt = '$txt ${cw[0]}';
    }
  }
  if (frac > 0) {
    final ftxt = _arInt(frac);
    if (cw[3].isNotEmpty) {
      txt = '$txt و$ftxt ${cw[3]}';
    } else {
      txt = '$txt فاصلة $ftxt';
    }
  }
  if (neg) txt = 'سالب $txt';
  return '$txt فقط لا غير';
}

String numToWordsEn(num amount, {String curCode = 'NONE'}) {
  return numToWordsEnDecimal(
    Decimal.parse(amount.toString()),
    curCode: curCode,
  );
}

String numToWordsEnDecimal(Decimal amount, {String curCode = 'NONE'}) {
  final (neg, whole, frac) = _splitAmount(amount);
  var txt = _enInt(whole);
  final cw = curWordsEn[curCode] ?? const ['', '', '', ''];
  if (cw[0].isNotEmpty) {
    txt = '$txt ${whole == 1 ? cw[0] : cw[1]}';
  }
  if (frac > 0) {
    final ftxt = _enInt(frac);
    if (cw[2].isNotEmpty) {
      txt = '$txt and $ftxt ${frac == 1 ? cw[2] : cw[3]}';
    } else {
      txt = '$txt point $ftxt';
    }
  }
  if (neg) txt = 'Minus $txt';
  return '$txt Only';
}
