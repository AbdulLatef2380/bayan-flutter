import 'dart:math' as math;
import 'errors.dart';

enum _TokType { num, ident, op, lparen, rparen, eof }

class _Tok {
  final _TokType type;
  final String text;
  const _Tok(this.type, this.text);
}

class CalculatorEngine {
  static int prec = 12;

  static const double maxVal = 1e100;

  static const Map<String, double> consts = {
    'pi': math.pi,
    'e': math.e,
  };

  static String prepare(String expr, {String ans = '0'}) {
    var s = expr
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll('π', 'pi')
        .replaceAll('√', 'sqrt')
        .replaceAll('^', '**');
    s = s.replaceAll('Ans', '($ans)').replaceAll(' mod ', '§');
    s = s.replaceAllMapped(
      RegExp(r'^(\d+\.?\d*)([+\-])(\d+\.?\d*)%$'),
      (m) => '${m[1]}${m[2]}(${m[1]}*${m[3]}/100)',
    );
    s = s.replaceAll('%', '/100').replaceAll('§', '%');
    s = s.replaceAllMapped(
      RegExp(r'(\d+(?:\.\d+)?)!'),
      (m) => 'fact(${m[1]})',
    );
    s = s.replaceAllMapped(
      RegExp(r'(\d+\.?\d*)[eE]([+-]?\d+)'),
      (m) => '(${m[1]}*10**(${m[2]}))',
    );
    s = s.replaceAll(RegExp(r'(?<![\d.])0+(?=\d)'), '');
    s = s.replaceAllMapped(
      RegExp(r'(?<![a-z])(pi|e)(?!xp\()(?=[\d(a-z])'),
      (m) => '${m[1]}*',
    );
    s = s.replaceAllMapped(
      RegExp(r'(?<=[\d)])(?=[a-z(])'),
      (_) => '*',
    );
    s = s.replaceAllMapped(
      RegExp(r'\)(?=\d)'),
      (_) => ')*',
    );
    final open = '('.allMatches(s).length;
    final close = ')'.allMatches(s).length;
    if (open > close) {
      s += ')' * (open - close);
    }
    return s;
  }

  static List<_Tok> _tokenize(String s) {
    final tokens = <_Tok>[];
    var i = 0;
    final n = s.length;
    while (i < n) {
      final ch = s[i];
      if (ch == ' ' || ch == '\t' || ch == '\n') {
        i++;
        continue;
      }
      if (RegExp(r'[0-9.]').hasMatch(ch)) {
        final start = i;
        var dots = 0;
        while (i < n && RegExp(r'[0-9.]').hasMatch(s[i])) {
          if (s[i] == '.') dots++;
          i++;
        }
        final numStr = s.substring(start, i);
        if (dots > 1 || numStr == '.') {
          throw const CalcException(CalcError.syntax, 'Invalid number syntax');
        }
        tokens.add(_Tok(_TokType.num, numStr));
        continue;
      }
      if (RegExp(r'[a-zA-Z_]').hasMatch(ch)) {
        final start = i;
        while (i < n && RegExp(r'[a-zA-Z0-9_]').hasMatch(s[i])) {
          i++;
        }
        tokens.add(_Tok(_TokType.ident, s.substring(start, i)));
        continue;
      }
      if (ch == '(') {
        tokens.add(const _Tok(_TokType.lparen, '('));
        i++;
        continue;
      }
      if (ch == ')') {
        tokens.add(const _Tok(_TokType.rparen, ')'));
        i++;
        continue;
      }
      if (i + 1 < n) {
        final two = s.substring(i, i + 2);
        if (two == '**' || two == '//' || two == '<<' || two == '>>') {
          tokens.add(_Tok(_TokType.op, two));
          i += 2;
          continue;
        }
      }
      if ('+-*/%&|^~'.contains(ch)) {
        tokens.add(_Tok(_TokType.op, ch));
        i++;
        continue;
      }
      throw CalcException(CalcError.syntax, 'Invalid character: $ch');
    }
    tokens.add(const _Tok(_TokType.eof, ''));
    return tokens;
  }

  static double _chk(double x) {
    if (x.isNaN || x.isInfinite || x.abs() > maxVal) {
      throw const CalcException(CalcError.overflow, 'Number too large');
    }
    return x;
  }

  static double _applyFunc(String name, double x, bool deg) {
    switch (name) {
      case 'sin':
        final rad = deg ? x * math.pi / 180.0 : x;
        final r = math.sin(rad);
        return r.abs() < 1e-12 ? 0.0 : r;
      case 'cos':
        final rad = deg ? x * math.pi / 180.0 : x;
        final r = math.cos(rad);
        return r.abs() < 1e-12 ? 0.0 : r;
      case 'tan':
        if (deg && (x % 180.0).abs() == 90.0) {
          throw const CalcException(CalcError.invalid, 'Undefined');
        }
        final rad = deg ? x * math.pi / 180.0 : x;
        final r = math.tan(rad);
        return r.abs() < 1e-12 ? 0.0 : r;
      case 'asin':
        if (x < -1.0 || x > 1.0) {
          throw const CalcException(CalcError.invalid, 'Math domain error');
        }
        final r = math.asin(x);
        return deg ? r * 180.0 / math.pi : r;
      case 'acos':
        if (x < -1.0 || x > 1.0) {
          throw const CalcException(CalcError.invalid, 'Math domain error');
        }
        final r = math.acos(x);
        return deg ? r * 180.0 / math.pi : r;
      case 'atan':
        final r = math.atan(x);
        return deg ? r * 180.0 / math.pi : r;
      case 'sinh':
        return _chk((math.exp(x) - math.exp(-x)) / 2.0);
      case 'cosh':
        return _chk((math.exp(x) + math.exp(-x)) / 2.0);
      case 'tanh':
        final e2 = math.exp(2.0 * x);
        if (e2.isInfinite) return x > 0 ? 1.0 : -1.0;
        return (e2 - 1.0) / (e2 + 1.0);
      case 'exp':
        return _chk(math.exp(x));
      case 'ln':
        if (x <= 0)
          throw const CalcException(CalcError.invalid, 'Invalid logarithm');
        return math.log(x);
      case 'log':
        if (x <= 0)
          throw const CalcException(CalcError.invalid, 'Invalid logarithm');
        return math.log(x) / math.ln10;
      case 'sqrt':
        if (x < 0)
          throw const CalcException(
              CalcError.invalid, 'Square root of negative');
        return math.sqrt(x);
      case 'cbrt':
        final mag = math.pow(x.abs(), 1.0 / 3.0).toDouble();
        return x < 0 ? -mag : mag;
      case 'abs':
        return x.abs();
      case 'fact':
        if (x != x.truncateToDouble() || x < 0 || x > 170) {
          throw const CalcException(CalcError.invalid, 'Invalid factorial');
        }
        var res = 1.0;
        for (var k = 2; k <= x.toInt(); k++) {
          res *= k;
        }
        return _chk(res);
      default:
        throw CalcException(CalcError.invalid, 'Unknown function: $name');
    }
  }

  static String calculate(
    String expr, {
    String angle = 'DEG',
    String ans = '0',
    int? prec,
  }) {
    final prepared = prepare(expr, ans: ans);
    final toks = _tokenize(prepared);
    final deg = angle == 'DEG';
    final parser = _FloatParser(toks, deg);
    final res = parser.parse();
    return format(res, prec: prec ?? CalculatorEngine.prec);
  }

  static BigInt calculateProg(String expr, {required int base}) {
    var s =
        expr.replaceAll('÷', '//').replaceAll('×', '*').replaceAll('−', '-');
    s = s.replaceAllMapped(RegExp(r'[0-9A-F]+'), (m) {
      final token = m.group(0)!;
      late final BigInt parsed;
      try {
        parsed = BigInt.parse(token, radix: base);
      } catch (_) {
        throw const CalcException(CalcError.invalid, 'Invalid digit for base');
      }
      return parsed.toString();
    });
    final toks = _tokenize(s);
    final parser = _IntParser(toks);
    final r = parser.parse();
    final limit = BigInt.one << 64;
    if (r.abs() >= limit) {
      throw const CalcException(CalcError.overflow, 'Out of 64-bit range');
    }
    return r;
  }

  static String toBase(BigInt n, int base) {
    final neg = n < BigInt.zero;
    final mag = n.abs();
    final s = switch (base) {
      10 => mag.toString(),
      16 => mag.toRadixString(16).toUpperCase(),
      8 => mag.toRadixString(8),
      2 => mag.toRadixString(2),
      _ => throw const CalcException(CalcError.invalid, 'Invalid base'),
    };
    return neg ? '-$s' : s;
  }

  static String format(double x, {int prec = 12}) {
    if (x == 0.0) return '0';
    if (x.isFinite && x == x.truncateToDouble() && x.abs() < 1e15) {
      return x.toInt().toString();
    }
    // Match Python's f"{x:.{prec}g}"
    var s = x.toStringAsPrecision(prec);
    if (s.contains('e') ||
        s.contains('E') ||
        x.abs() < 1e-4 ||
        x.abs() >= 1e15) {
      if (!s.contains('e') && !s.contains('E')) {
        s = x.toStringAsExponential(prec - 1);
      }
      final parts = s.toLowerCase().split('e');
      var mant = parts[0];
      if (mant.contains('.')) {
        mant =
            mant.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
      }
      final expVal = int.parse(parts[1]);
      final expStr = expVal >= 0
          ? '+${expVal.toString().padLeft(2, '0')}'
          : '-${expVal.abs().toString().padLeft(2, '0')}';
      return '${mant}e$expStr';
    }
    if (s.contains('.')) {
      s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    return s;
  }
}

class _FloatParser {
  final List<_Tok> toks;
  final bool deg;
  int pos = 0;

  _FloatParser(this.toks, this.deg);

  _Tok get cur => toks[pos];

  double parse() {
    final v = _expr();
    if (cur.type != _TokType.eof) {
      throw const CalcException(CalcError.syntax, 'Unexpected token');
    }
    return CalculatorEngine._chk(v);
  }

  double _expr() {
    var left = _term();
    while (cur.type == _TokType.op && (cur.text == '+' || cur.text == '-')) {
      final op = cur.text;
      pos++;
      final right = _term();
      left = CalculatorEngine._chk(op == '+' ? left + right : left - right);
    }
    return left;
  }

  double _term() {
    var left = _unary();
    while (cur.type == _TokType.op &&
        (cur.text == '*' || cur.text == '/' || cur.text == '%')) {
      final op = cur.text;
      pos++;
      final right = _unary();
      if ((op == '/' || op == '%') && right == 0.0) {
        throw const CalcException(CalcError.divZero, 'Cannot divide by zero');
      }
      left = CalculatorEngine._chk(
        op == '*'
            ? left * right
            : op == '/'
                ? left / right
                : left % right,
      );
    }
    return left;
  }

  double _unary() {
    if (cur.type == _TokType.op && (cur.text == '+' || cur.text == '-')) {
      final op = cur.text;
      pos++;
      final v = _unary();
      return CalculatorEngine._chk(op == '-' ? -v : v);
    }
    return _power();
  }

  double _power() {
    final base = _primary();
    if (cur.type == _TokType.op && cur.text == '**') {
      pos++;
      final exp = _unary();
      if (exp.abs() > 1000) {
        throw const CalcException(CalcError.invalid, 'Exponent too large');
      }
      final res = math.pow(base, exp).toDouble();
      return CalculatorEngine._chk(res);
    }
    return base;
  }

  double _primary() {
    if (cur.type == _TokType.num) {
      final v = double.tryParse(cur.text);
      if (v == null)
        throw const CalcException(CalcError.syntax, 'Invalid number');
      pos++;
      return CalculatorEngine._chk(v);
    }
    if (cur.type == _TokType.ident) {
      final name = cur.text;
      pos++;
      if (cur.type == _TokType.lparen) {
        pos++;
        final arg = _expr();
        if (cur.type != _TokType.rparen) {
          throw const CalcException(
              CalcError.syntax, 'Missing closing parenthesis');
        }
        pos++;
        return CalculatorEngine._chk(
            CalculatorEngine._applyFunc(name, arg, deg));
      }
      if (CalculatorEngine.consts.containsKey(name)) {
        return CalculatorEngine.consts[name]!;
      }
      throw CalcException(CalcError.invalid, 'Unknown name: $name');
    }
    if (cur.type == _TokType.lparen) {
      pos++;
      final v = _expr();
      if (cur.type != _TokType.rparen) {
        throw const CalcException(
            CalcError.syntax, 'Missing closing parenthesis');
      }
      pos++;
      return v;
    }
    throw const CalcException(CalcError.syntax, 'Invalid expression');
  }
}

class _IntParser {
  final List<_Tok> toks;
  int pos = 0;

  _IntParser(this.toks);

  _Tok get cur => toks[pos];

  BigInt parse() {
    final v = _bitor();
    if (cur.type != _TokType.eof) {
      throw const CalcException(CalcError.syntax, 'Unexpected token');
    }
    return v;
  }

  BigInt _bitor() {
    var left = _bitxor();
    while (cur.type == _TokType.op && cur.text == '|') {
      pos++;
      left |= _bitxor();
    }
    return left;
  }

  BigInt _bitxor() {
    var left = _bitand();
    while (cur.type == _TokType.op && cur.text == '^') {
      pos++;
      left ^= _bitand();
    }
    return left;
  }

  BigInt _bitand() {
    var left = _shift();
    while (cur.type == _TokType.op && cur.text == '&') {
      pos++;
      left &= _shift();
    }
    return left;
  }

  BigInt _shift() {
    var left = _add();
    while (cur.type == _TokType.op && (cur.text == '<<' || cur.text == '>>')) {
      final op = cur.text;
      pos++;
      final right = _add();
      if (right < BigInt.zero || right > BigInt.fromInt(64)) {
        throw const CalcException(CalcError.invalid, 'Invalid shift');
      }
      left = op == '<<' ? (left << right.toInt()) : (left >> right.toInt());
    }
    return left;
  }

  BigInt _add() {
    var left = _mul();
    while (cur.type == _TokType.op && (cur.text == '+' || cur.text == '-')) {
      final op = cur.text;
      pos++;
      final right = _mul();
      left = op == '+' ? left + right : left - right;
    }
    return left;
  }

  BigInt _mul() {
    var left = _unary();
    while (cur.type == _TokType.op &&
        (cur.text == '*' || cur.text == '//' || cur.text == '%')) {
      final op = cur.text;
      pos++;
      final right = _unary();
      if ((op == '//' || op == '%') && right == BigInt.zero) {
        throw const CalcException(CalcError.divZero, 'Cannot divide by zero');
      }
      left = op == '*'
          ? left * right
          : op == '//'
              ? left ~/ right
              : left % right;
    }
    return left;
  }

  BigInt _unary() {
    if (cur.type == _TokType.op &&
        (cur.text == '+' || cur.text == '-' || cur.text == '~')) {
      final op = cur.text;
      pos++;
      final v = _unary();
      return op == '-'
          ? -v
          : op == '~'
              ? ~v
              : v;
    }
    return _primary();
  }

  BigInt _primary() {
    if (cur.type == _TokType.num) {
      if (cur.text.contains('.')) {
        throw const CalcException(CalcError.invalid, 'Integers only');
      }
      late final BigInt v;
      try {
        v = BigInt.parse(cur.text);
      } catch (_) {
        throw const CalcException(CalcError.syntax, 'Invalid integer');
      }
      pos++;
      return v;
    }
    if (cur.type == _TokType.ident) {
      throw CalcException(CalcError.invalid, 'Unknown name: ${cur.text}');
    }
    if (cur.type == _TokType.lparen) {
      pos++;
      final v = _bitor();
      if (cur.type != _TokType.rparen) {
        throw const CalcException(
            CalcError.syntax, 'Missing closing parenthesis');
      }
      pos++;
      return v;
    }
    throw const CalcException(CalcError.syntax, 'Invalid expression');
  }
}
