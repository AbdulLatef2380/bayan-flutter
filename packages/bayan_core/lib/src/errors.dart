/// Unified error categories for Bayan Pro core engine.
enum CalcError {
  syntax,
  divZero,
  overflow,
  domain,
  invalid,
}

class CalcException implements Exception {
  final CalcError code;
  final String message;

  const CalcException(this.code, this.message);

  @override
  String toString() => 'CalcException(${code.name}: $message)';
}
