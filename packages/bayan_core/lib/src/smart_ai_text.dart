/// Text normalization and transaction-field extraction for the local smart
/// engine. Pure Dart, no I/O, no network.
///
/// Phase 1 of the Bayan AI Engine v1 spec: amount extraction is separated
/// from dates, reference numbers and currency, and normalization is versioned.

/// Fields extracted from a free-text transaction description.
class ExtractedTransactionFields {
  /// The chosen amount, or null when none could be found.
  final double? amount;

  /// True when several different candidate amounts competed and the choice
  /// was not backed by a currency or an "amount" cue.
  final bool amountAmbiguous;

  /// ISO-like currency code when explicitly stated (e.g. SDG, USD), else null.
  final String? currency;

  /// Date as yyyy-MM-dd when a valid explicit date was found, else null.
  final String? date;

  /// True when the date could be read as both day-first and month-first.
  final bool dateAmbiguous;

  /// Reference / invoice number when explicitly labelled, else null.
  final String? reference;

  const ExtractedTransactionFields({
    this.amount,
    this.amountAmbiguous = false,
    this.currency,
    this.date,
    this.dateAmbiguous = false,
    this.reference,
  });
}

class _AmountCandidate {
  final double value;
  final int tier; // 3 currency-adjacent, 2 cue before, 1 plain, 0 penalized
  const _AmountCandidate(this.value, this.tier);
}

class SmartTextTools {
  SmartTextTools._();

  /// Bump whenever [normalize] output changes, so stored features/models built
  /// on older normalization can be rejected (see spec section 6.4).
  static const int normalizationVersion = 2;

  static const double maxAmount = 1e12;

  /// Strips control characters and bounds input length.
  static String sanitizeInput(String raw, {int maxLen = 300}) {
    var cleaned = raw.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ').trim();
    if (cleaned.length > maxLen) cleaned = cleaned.substring(0, maxLen);
    return cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Normalizes Arabic & English text for resilient matching.
  ///
  /// - lower-cases Latin letters
  /// - maps Arabic-Indic (٠-٩) and Extended Arabic-Indic (۰-۹) digits to ASCII
  /// - maps Arabic decimal (٫) and thousands (٬) separators to '.' and ','
  /// - removes diacritics, tatweel, Quranic marks, zero-width and bidi marks
  /// - unifies alef forms, ى/ی -> ي, ک -> ك, ة -> ه, ؤ -> و, ئ -> ي
  static String normalize(String input, {int maxLen = 500}) {
    final safe = sanitizeInput(input, maxLen: maxLen);
    final buf = StringBuffer();
    for (final rune in safe.toLowerCase().runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        buf.writeCharCode(0x30 + rune - 0x0660);
        continue;
      }
      if (rune >= 0x06F0 && rune <= 0x06F9) {
        buf.writeCharCode(0x30 + rune - 0x06F0);
        continue;
      }
      if (rune == 0x066B) {
        buf.write('.');
        continue;
      }
      if (rune == 0x066C) {
        buf.write(',');
        continue;
      }
      // Diacritics, superscript alef, tatweel, Quranic annotation marks.
      if ((rune >= 0x064B && rune <= 0x065F) ||
          rune == 0x0670 ||
          rune == 0x0640 ||
          (rune >= 0x06D6 && rune <= 0x06ED)) {
        continue;
      }
      // Zero-width and bidirectional control characters.
      if ((rune >= 0x200B && rune <= 0x200F) ||
          (rune >= 0x202A && rune <= 0x202E) ||
          (rune >= 0x2066 && rune <= 0x2069) ||
          rune == 0xFEFF) {
        continue;
      }
      switch (rune) {
        case 0x0623: // أ
        case 0x0625: // إ
        case 0x0622: // آ
        case 0x0671: // ٱ
          buf.writeCharCode(0x0627);
          break;
        case 0x0649: // ى
        case 0x06CC: // ی
        case 0x0626: // ئ
          buf.writeCharCode(0x064A);
          break;
        case 0x06A9: // ک
          buf.writeCharCode(0x0643);
          break;
        case 0x0629: // ة
          buf.writeCharCode(0x0647);
          break;
        case 0x0624: // ؤ
          buf.writeCharCode(0x0648);
          break;
        default:
          buf.writeCharCode(rune);
      }
    }
    return buf.toString().trim();
  }

  /// Splits normalized text into tokens of length >= 2.
  static List<String> tokenize(String text) {
    final norm = normalize(text);
    return norm
        .split(RegExp(r'[^a-z0-9\u0621-\u064a]+'))
        .where((t) => t.length >= 2)
        .toList();
  }

  /// Arabic clitic prefixes stripped when matching a keyword against a token.
  static const List<String> _arPrefixes = [
    'وال',
    'بال',
    'فال',
    'كال',
    'ال',
    'لل',
    'و',
    'ب',
    'ل',
    'ف',
    'ك',
  ];

  /// Returns true when [keyword] (already normalized) occurs in [normText] as a
  /// whole word, tolerating Arabic clitic prefixes and simple English plurals.
  /// Multi-word keywords match as a whole phrase.
  static bool hasKeyword(
      String normText, List<String> tokens, String normKeyword) {
    if (normKeyword.isEmpty) return false;
    if (normKeyword.contains(' ')) {
      return ' $normText '.contains(' $normKeyword ');
    }
    final isAscii = RegExp(r'^[a-z0-9]+$').hasMatch(normKeyword);
    for (final t in tokens) {
      if (t == normKeyword) return true;
      if (isAscii) {
        if (t == '${normKeyword}s' || t == '${normKeyword}es') return true;
        continue;
      }
      for (final p in _arPrefixes) {
        if (t.length - p.length >= 2 &&
            t.startsWith(p) &&
            t.substring(p.length) == normKeyword) {
          return true;
        }
      }
    }
    return false;
  }

  // ---------------------------------------------------------------- dates

  static final RegExp _ymdRe =
      RegExp(r'(?<!\d)(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?!\d)');
  static final RegExp _dmyRe =
      RegExp(r'(?<!\d)(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})(?!\d)');

  static String? _validDate(int y, int m, int d) {
    if (y < 1990 || y > 2100) return null;
    final dt = DateTime(y, m, d);
    if (dt.year != y || dt.month != m || dt.day != d) return null;
    String two(int v) => v.toString().padLeft(2, '0');
    return '$y-${two(m)}-${two(d)}';
  }

  // ----------------------------------------------------------- references

  static final RegExp _refRe = RegExp(
    r'(?:(?<![\u0621-\u064a])رقم|(?<![a-z])(?:no|ref|reference)(?![a-z])\.?|#|(?<![\u0621-\u064a])مرجع)'
    r'\s*[:.#\-]?\s*(?:رقم\s*)?([a-z0-9\-/]*\d[a-z0-9\-/]*)',
  );

  // ----------------------------------------------------------- currencies

  static const String _curWords =
      r'(?:sdg|usd|eur|gbp|egp|sar|aed|qar|kwd|\$|ج\.?س|جنيه[\u0621-\u064a]*|دولار[\u0621-\u064a]*|ريال[\u0621-\u064a]*|درهم[\u0621-\u064a]*|دينار[\u0621-\u064a]*|يورو)';
  static final RegExp _curAfterRe =
      RegExp('^\\s*$_curWords(?![a-z])');
  static final RegExp _curBeforeRe = RegExp('$_curWords\\s*\$');

  static final RegExp _cueBeforeRe = RegExp(
      r'(?:مبلغ|بمبلغ|بقيمه|قيمه|amount|total|value|worth|paid|بسعر|سعر|price)\s*[:=]?\s*$');
  static final RegExp _penalBeforeRe = RegExp(
      r'(?:شهر|month|يوم|day|سنه|عام|year|اسبوع|week|ربع|quarter)\s*$');
  static final RegExp _penalAfterRe = RegExp(
      r'^\s*(?:%|بالمائه|بالمئه|percent|يوم|ايام|days?|شهر|اشهر|months?|سنه|سنوات|years?|قطعه|قطع|pcs|units?|كيلو|kg|لتر|liters?|مره|مرات)');

  static final RegExp _numRe =
      RegExp(r'(?<![a-z0-9.\-/])(\d{1,3}(?:,\d{3})+|\d+)(\.\d{1,2})?(?!\d)');

  static String? _currencyCode(String word) {
    final w = word.trim();
    if (w.startsWith('sdg') || w.startsWith('ج.س') || w.startsWith('جس')) {
      return 'SDG';
    }
    if (w.startsWith('usd') || w == r'$' || w.startsWith('دولار')) {
      return 'USD';
    }
    if (w.startsWith('eur') || w == 'يورو') return 'EUR';
    if (w.startsWith('gbp')) return 'GBP';
    if (w.startsWith('egp')) return 'EGP';
    if (w.startsWith('sar')) return 'SAR';
    if (w.startsWith('aed')) return 'AED';
    if (w.startsWith('qar')) return 'QAR';
    if (w.startsWith('kwd')) return 'KWD';
    return null; // generic words such as جنيه / ريال / درهم are ambiguous
  }

  /// Extracts amount, currency, date and reference from [text].
  ///
  /// The date and the labelled reference are removed *before* looking for the
  /// amount, so a date such as 2026-12-18 or "فاتورة رقم 1042" is never read as
  /// money.
  static ExtractedTransactionFields extract(String text) {
    var work = normalize(text);

    // 1. date
    String? date;
    var dateAmbiguous = false;
    final ymd = _ymdRe.firstMatch(work);
    if (ymd != null) {
      date = _validDate(int.parse(ymd.group(1)!), int.parse(ymd.group(2)!),
          int.parse(ymd.group(3)!));
      if (date != null) work = work.replaceRange(ymd.start, ymd.end, ' ');
    }
    if (date == null) {
      final dmy = _dmyRe.firstMatch(work);
      if (dmy != null) {
        final a = int.parse(dmy.group(1)!);
        final b = int.parse(dmy.group(2)!);
        final y = int.parse(dmy.group(3)!);
        // Day-first is assumed (regional convention).
        date = _validDate(y, b, a);
        if (date != null) {
          dateAmbiguous = a <= 12 && b <= 12 && a != b;
          work = work.replaceRange(dmy.start, dmy.end, ' ');
        }
      }
    }

    // 2. reference number
    String? reference;
    final ref = _refRe.firstMatch(work);
    if (ref != null) {
      reference = ref.group(1);
      work = work.replaceRange(ref.start, ref.end, ' ');
    }

    // 3. amount candidates
    final candidates = <_AmountCandidate>[];
    String? adjacentCurrency;
    for (final m in _numRe.allMatches(work)) {
      final intPart = m.group(1)!.replaceAll(',', '');
      final frac = m.group(2) ?? '';
      final value = double.tryParse('$intPart$frac');
      if (value == null || value.isNaN || value.isInfinite) continue;
      if (value <= 0 || value > maxAmount) continue;
      if (m.end + 1 < work.length &&
          (work[m.end] == '-' || work[m.end] == '/') &&
          RegExp(r'\d').hasMatch(work[m.end + 1])) {
        continue; // part of an identifier such as 12-34
      }
      final before = work.substring(0, m.start);
      final after = work.substring(m.end);
      final curAfter = _curAfterRe.firstMatch(after);
      final curBefore = _curBeforeRe.firstMatch(before);
      var tier = 1;
      if (curAfter != null || curBefore != null) {
        tier = 3;
        adjacentCurrency ??= _currencyCode(
            (curAfter != null ? curAfter.group(0)! : curBefore!.group(0)!));
      } else if (_cueBeforeRe.hasMatch(before)) {
        tier = 2;
      } else if (_penalBeforeRe.hasMatch(before) ||
          _penalAfterRe.hasMatch(after)) {
        tier = 0;
      }
      candidates.add(_AmountCandidate(value, tier));
    }

    double? amount;
    var ambiguous = false;
    if (candidates.isNotEmpty) {
      final bestTier =
          candidates.map((c) => c.tier).reduce((a, b) => a > b ? a : b);
      final top = candidates.where((c) => c.tier == bestTier).toList();
      final distinct = top.map((c) => c.value).toSet();
      amount = distinct.reduce((a, b) => a > b ? a : b);
      ambiguous = distinct.length > 1 || bestTier == 0;
    }

    // 4. currency (explicit only)
    var currency = adjacentCurrency;
    currency ??= RegExp(r'(?<![a-z])(sdg|usd|eur|gbp|egp|sar|aed|qar|kwd)(?![a-z])')
        .firstMatch(work)
        ?.group(1)
        ?.toUpperCase();
    currency ??= work.contains(r'$') || work.contains('دولار') ? 'USD' : null;
    currency ??= work.contains('يورو') ? 'EUR' : null;

    return ExtractedTransactionFields(
      amount: amount,
      amountAmbiguous: ambiguous,
      currency: currency,
      date: date,
      dateAmbiguous: dateAmbiguous,
      reference: reference,
    );
  }
}
