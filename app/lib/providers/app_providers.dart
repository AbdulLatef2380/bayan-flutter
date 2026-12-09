import 'dart:convert';
import 'package:bayan_core/bayan_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/app_database.dart';
import '../services/app_icon_service.dart';
import '../theme/bayan_theme.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.openDefault();
  ref.onDispose(db.close);
  return db;
});

// ---- Settings ----
class SettingsState {
  final String lang;
  final String cur;
  final int prec;
  final String angle;
  final int fiscalMonth;
  final double taxRate;
  final String themeId;
  final bool themeAuto;
  final String fontScale; // compact | normal | large
  final String dirMode; // auto | rtl | ltr
  final bool adigits;
  final String datefmt; // iso | dmy | mdy
  final String appIcon; // black | wallet | alu | crown | base
  final String companyName;
  final String companyTaxId;
  final bool pinEnabled;
  final String pinCode;
  final bool unlocked;
  final bool termsAccepted;
  final bool onboarded;

  const SettingsState({
    this.lang = 'ar',
    this.cur = 'SAR',
    this.prec = 12,
    this.angle = 'DEG',
    this.fiscalMonth = 1,
    this.taxRate = 15.0,
    this.themeId = 'carbon',
    this.themeAuto = false,
    this.fontScale = 'normal',
    this.dirMode = 'auto',
    this.adigits = false,
    this.datefmt = 'iso',
    this.appIcon = 'black',
    this.companyName = '',
    this.companyTaxId = '',
    this.pinEnabled = false,
    this.pinCode = '',
    this.unlocked = true,
    this.termsAccepted = true,
    this.onboarded = true,
  });

  bool get isAr => lang == 'ar';
  bool get darkTheme => themeId != 'sand';

  double get textScaleFactor => switch (fontScale) {
        'compact' => 0.90,
        'large' => 1.15,
        _ => 1.0,
      };

  String fmtNum(String input) {
    if (!adigits || !isAr) return input;
    const digits = {
      '0': '٠', '1': '١', '2': '٢', '3': '٣', '4': '٤',
      '5': '٥', '6': '٦', '7': '٧', '8': '٨', '9': '٩',
    };
    final buf = StringBuffer();
    for (int i = 0; i < input.length; i++) {
      final ch = input[i];
      buf.write(digits[ch] ?? ch);
    }
    return buf.toString();
  }

  String fmtDate(String iso) {
    final parts = iso.split('-');
    if (parts.length != 3) return fmtNum(iso);
    final out = switch (datefmt) {
      'dmy' => '${parts[2]}/${parts[1]}/${parts[0]}',
      'mdy' => '${parts[1]}/${parts[2]}/${parts[0]}',
      _ => iso,
    };
    return fmtNum(out);
  }

  SettingsState copyWith({
    String? lang,
    String? cur,
    int? prec,
    String? angle,
    int? fiscalMonth,
    double? taxRate,
    String? themeId,
    bool? themeAuto,
    String? fontScale,
    String? dirMode,
    bool? adigits,
    String? datefmt,
    String? appIcon,
    String? companyName,
    String? companyTaxId,
    bool? pinEnabled,
    String? pinCode,
    bool? unlocked,
    bool? termsAccepted,
    bool? onboarded,
  }) {
    return SettingsState(
      lang: lang ?? this.lang,
      cur: cur ?? this.cur,
      prec: prec ?? this.prec,
      angle: angle ?? this.angle,
      fiscalMonth: fiscalMonth ?? this.fiscalMonth,
      taxRate: taxRate ?? this.taxRate,
      themeId: themeId ?? this.themeId,
      themeAuto: themeAuto ?? this.themeAuto,
      fontScale: fontScale ?? this.fontScale,
      dirMode: dirMode ?? this.dirMode,
      adigits: adigits ?? this.adigits,
      datefmt: datefmt ?? this.datefmt,
      appIcon: appIcon ?? this.appIcon,
      companyName: companyName ?? this.companyName,
      companyTaxId: companyTaxId ?? this.companyTaxId,
      pinEnabled: pinEnabled ?? this.pinEnabled,
      pinCode: pinCode ?? this.pinCode,
      unlocked: unlocked ?? this.unlocked,
      termsAccepted: termsAccepted ?? this.termsAccepted,
      onboarded: onboarded ?? this.onboarded,
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  final AppDatabase _db;
  int _themeIdRevision = 0;
  int _themeAutoRevision = 0;
  int _iconRevision = 0;
  Future<bool> _iconQueue = Future<bool>.value(true);

  SettingsNotifier(this._db) : super(const SettingsState()) {
    _load();
  }

  Future<void> _load() async {
    final themeIdRevision = _themeIdRevision;
    final themeAutoRevision = _themeAutoRevision;
    final iconRevision = _iconRevision;
    final map = await _db.loadAllSettings();
    if (!mounted) return;
    final current = state;
    final savedTheme = map['theme'] ?? 'carbon';
    final savedIcon = map['app_icon'] ?? 'black';
    final prec = int.tryParse(map['prec'] ?? '12') ?? 12;
    CalculatorEngine.prec = prec;
    var compName = '';
    var compTax = '';
    if (map['company'] != null && map['company']!.isNotEmpty) {
      try {
        final decoded = jsonDecode(map['company']!);
        if (decoded is Map) {
          compName = (decoded['name'] ?? '').toString();
          compTax = (decoded['tax_id'] ?? '').toString();
        }
      } catch (_) {}
    }
    final pinEnabled = map['pin_enabled'] == 'true';
    final pinCode = map['pin_code'] ?? '';

    state = SettingsState(
      lang: map['ui_lang'] == 'en' ? 'en' : 'ar',
      cur: map['cur'] ?? 'SAR',
      prec: prec,
      angle: map['angle'] == 'RAD' ? 'RAD' : 'DEG',
      fiscalMonth: int.tryParse(map['fy'] ?? '1') ?? 1,
      taxRate: double.tryParse(map['tax_rate'] ?? '15.0') ?? 15.0,
      themeId: themeIdRevision == _themeIdRevision
          ? (bayansThemes.any((preset) => preset.id == savedTheme)
              ? savedTheme
              : 'carbon')
          : current.themeId,
      themeAuto: themeAutoRevision == _themeAutoRevision
          ? map['theme_auto'] == 'true'
          : current.themeAuto,
      fontScale: map['fs'] ?? 'normal',
      dirMode: map['dir'] ?? 'auto',
      adigits: map['adigits'] == 'true',
      datefmt: map['datefmt'] ?? 'iso',
      appIcon: iconRevision == _iconRevision
          ? (AppIconService.supportsIcon(savedIcon)
              ? savedIcon
              : 'black')
          : current.appIcon,
      companyName: compName,
      companyTaxId: compTax,
      pinEnabled: pinEnabled && pinCode.isNotEmpty,
      pinCode: pinCode,
      unlocked: !(pinEnabled && pinCode.isNotEmpty),
      termsAccepted: map['terms_ok'] != 'false',
      onboarded: map['onboarded'] != 'false',
    );
  }

  Future<void> completeOnboarding() async {
    await _db.setSetting('onboarded', 'true');
    state = state.copyWith(onboarded: true);
  }

  Future<void> toggleLang() async {
    final next = state.isAr ? 'en' : 'ar';
    await _db.setSetting('ui_lang', next);
    state = state.copyWith(lang: next);
  }

  Future<bool> setTheme(String themeId) async {
    if (!bayansThemes.any((preset) => preset.id == themeId)) return false;
    final revision = ++_themeIdRevision;
    final previous = state.themeId;
    state = state.copyWith(themeId: themeId);
    try {
      await _db.setSetting('theme', themeId);
      return true;
    } catch (_) {
      if (mounted && revision == _themeIdRevision) {
        state = state.copyWith(themeId: previous);
      }
      return false;
    }
  }

  Future<bool> setThemeAuto(bool v) async {
    final revision = ++_themeAutoRevision;
    final previous = state.themeAuto;
    state = state.copyWith(themeAuto: v);
    try {
      await _db.setSetting('theme_auto', v.toString());
      return true;
    } catch (_) {
      if (mounted && revision == _themeAutoRevision) {
        state = state.copyWith(themeAuto: previous);
      }
      return false;
    }
  }

  Future<void> setFontScale(String fs) async {
    await _db.setSetting('fs', fs);
    state = state.copyWith(fontScale: fs);
  }

  Future<void> setDirMode(String dir) async {
    await _db.setSetting('dir', dir);
    state = state.copyWith(dirMode: dir);
  }

  Future<void> setAdigits(bool v) async {
    await _db.setSetting('adigits', v.toString());
    state = state.copyWith(adigits: v);
  }

  Future<void> setDateFmt(String fmt) async {
    await _db.setSetting('datefmt', fmt);
    state = state.copyWith(datefmt: fmt);
  }

  Future<bool> setAppIcon(String iconId) {
    if (!AppIconService.supportsIcon(iconId)) return Future<bool>.value(false);
    final operation = _iconQueue.then((_) => _applyAppIcon(iconId));
    _iconQueue = operation.catchError((Object _) => false);
    return operation;
  }

  Future<bool> _applyAppIcon(String iconId) async {
    final revision = ++_iconRevision;
    final previous = state.appIcon;
    state = state.copyWith(appIcon: iconId);
    try {
      final applied = await AppIconService.setAppIcon(iconId);
      if (!applied) {
        if (mounted && revision == _iconRevision) {
          state = state.copyWith(appIcon: previous);
        }
        return false;
      }
      await _db.setSetting('app_icon', iconId);
      return true;
    } catch (_) {
      if (mounted && revision == _iconRevision) {
        await AppIconService.setAppIcon(previous);
        if (mounted && revision == _iconRevision) {
          state = state.copyWith(appIcon: previous);
        }
      }
      return false;
    }
  }

  Future<void> setCompany(String name, String taxId) async {
    await _db.setSetting('company', jsonEncode({'name': name, 'tax_id': taxId}));
    state = state.copyWith(companyName: name, companyTaxId: taxId);
  }

  Future<void> setPin(String? pin) async {
    if (pin == null || pin.isEmpty) {
      await _db.setSetting('pin_enabled', 'false');
      await _db.setSetting('pin_code', '');
      state = state.copyWith(pinEnabled: false, pinCode: '', unlocked: true);
    } else {
      await _db.setSetting('pin_enabled', 'true');
      await _db.setSetting('pin_code', pin);
      state = state.copyWith(pinEnabled: true, pinCode: pin, unlocked: true);
    }
  }

  void lockApp() {
    if (state.pinEnabled) {
      state = state.copyWith(unlocked: false);
    }
  }

  void unlock() => state = state.copyWith(unlocked: true);

  Future<void> setCurrency(String cur) async {
    await _db.setSetting('cur', cur);
    state = state.copyWith(cur: cur);
  }

  Future<void> setPrecision(int prec) async {
    CalculatorEngine.prec = prec;
    await _db.setSetting('prec', prec.toString());
    state = state.copyWith(prec: prec);
  }

  Future<void> setTaxRate(double rate) async {
    await _db.setSetting('tax_rate', rate.toString());
    state = state.copyWith(taxRate: rate);
  }

  Future<void> toggleAngle() async {
    final next = state.angle == 'DEG' ? 'RAD' : 'DEG';
    await _db.setSetting('angle', next);
    state = state.copyWith(angle: next);
  }

  Future<void> setFiscalMonth(int m) async {
    await _db.setSetting('fy', m.toString());
    state = state.copyWith(fiscalMonth: m);
  }

  Future<void> reload() => _load();
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  return SettingsNotifier(ref.watch(databaseProvider));
});

// ---- Calculator ----
class CalculatorState {
  final String expr;
  final String result;
  final String ans;
  final String error;
  final String mode;
  final int progBase;
  final int? progValue;
  final List<(String, String)> history;

  const CalculatorState({
    this.expr = '',
    this.result = '0',
    this.ans = '0',
    this.error = '',
    this.mode = 'scientific',
    this.progBase = 10,
    this.progValue,
    this.history = const [],
  });

  CalculatorState copyWith({
    String? expr,
    String? result,
    String? ans,
    String? error,
    String? mode,
    int? progBase,
    int? progValue,
    List<(String, String)>? history,
  }) {
    return CalculatorState(
      expr: expr ?? this.expr,
      result: result ?? this.result,
      ans: ans ?? this.ans,
      error: error ?? this.error,
      mode: mode ?? this.mode,
      progBase: progBase ?? this.progBase,
      progValue: progValue ?? this.progValue,
      history: history ?? this.history,
    );
  }
}

class CalculatorNotifier extends StateNotifier<CalculatorState> {
  final AppDatabase _db;
  final Ref _ref;

  CalculatorNotifier(this._db, this._ref) : super(const CalculatorState()) {
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final h = await _db.loadHistory();
    state = state.copyWith(history: h);
  }

  void setMode(String mode) => state = state.copyWith(mode: mode, error: '');

  void setProgBase(int base) => state = state.copyWith(progBase: base, error: '');

  void append(String token) {
    state = state.copyWith(expr: '${state.expr}$token', error: '');
  }

  void backspace() {
    if (state.expr.isEmpty) return;
    state = state.copyWith(
      expr: state.expr.substring(0, state.expr.length - 1),
      error: '',
    );
  }

  void clear() {
    state = state.copyWith(expr: '', result: '0', error: '', progValue: 0);
  }

  Future<void> evaluate() async {
    if (state.expr.trim().isEmpty) return;
    final settings = _ref.read(settingsProvider);
    CalculatorEngine.prec = settings.prec;
    try {
      if (state.mode == 'programmer') {
        final v = CalculatorEngine.calculateProg(state.expr, base: state.progBase);
        final resStr = CalculatorEngine.toBase(v, state.progBase);
        await _db.addHistory(state.expr, resStr);
        final h = await _db.loadHistory();
        state = state.copyWith(
          result: resStr,
          ans: v.toString(),
          progValue: v,
          error: '',
          history: h,
        );
      } else {
        final resStr = CalculatorEngine.calculate(
          state.expr,
          angle: settings.angle,
          ans: state.ans,
        );
        await _db.addHistory(state.expr, resStr);
        final h = await _db.loadHistory();
        state = state.copyWith(
          result: resStr,
          ans: resStr,
          error: '',
          history: h,
        );
      }
    } on CalcException catch (e) {
      state = state.copyWith(error: e.message);
    }
  }

  Future<void> clearHistory() async {
    await _db.clearHistory();
    state = state.copyWith(history: const []);
  }
}

final calculatorProvider =
    StateNotifierProvider<CalculatorNotifier, CalculatorState>((ref) {
  return CalculatorNotifier(ref.watch(databaseProvider), ref);
});

// ---- Accounting Books ----
class BooksNotifier extends StateNotifier<AsyncValue<AccountingBooks>> {
  final AppDatabase _db;
  final Ref _ref;

  BooksNotifier(this._db, this._ref) : super(const AsyncValue.loading()) {
    reload();
  }

  Future<void> reload() async {
    state = const AsyncValue.loading();
    final fy = _ref.read(settingsProvider).fiscalMonth;
    final books = await _db.loadAccountingBooks(fiscalMonth: fy);
    state = AsyncValue.data(books);
  }

  Future<void> postEntry(JournalEntry entry) async {
    final books = state.valueOrNull ?? await _db.loadAccountingBooks();
    books.postEntry(entry);
    await _db.insertJournalEntry(entry, books.seq);
    await reload();
  }

  Future<void> deleteEntry(int id) async {
    await _db.deleteJournalEntry(id);
    await reload();
  }

  Future<String> addAccount(String name, String typ, {String code = ''}) async {
    final books = state.valueOrNull ?? await _db.loadAccountingBooks();
    final createdCode = books.addAccount(name, typ, code: code);
    final acc = books.accountByCode(createdCode)!;
    await _db.saveAccount(acc);
    await reload();
    return createdCode;
  }

  Future<void> deleteAccount(String code) async {
    final books = state.valueOrNull ?? await _db.loadAccountingBooks();
    if (books.accountUsed(code)) {
      throw const CalcException(CalcError.invalid, 'Account in use');
    }
    await _db.deleteAccount(code);
    await reload();
  }
}

final booksProvider =
    StateNotifierProvider<BooksNotifier, AsyncValue<AccountingBooks>>((ref) {
  return BooksNotifier(ref.watch(databaseProvider), ref);
});

// ---- Tape ----
class TapeNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;

  TapeNotifier(this._db) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadTapeItems();
  }

  Future<void> addItem(String op, String val, {double rate = 15.0}) async {
    final next = [...state, {'op': op, 'val': val, 'rate': rate}];
    await _db.replaceTapeItems(next);
    state = next;
  }

  Future<void> clear() async {
    await _db.replaceTapeItems(const []);
    state = const [];
  }
}

final tapeProvider =
    StateNotifierProvider<TapeNotifier, List<Map<String, dynamic>>>((ref) {
  return TapeNotifier(ref.watch(databaseProvider));
});

// ---- Debts ----
class DebtsNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;

  DebtsNotifier(this._db) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadDebts();
  }

  Future<void> add({
    required String party,
    required String kind,
    required double amount,
    String note = '',
  }) async {
    await _db.addDebt(party: party, kind: kind, amount: amount, note: note);
    await reload();
  }

  Future<void> remove(int id) async {
    await _db.deleteDebt(id);
    await reload();
  }
}

final debtsProvider =
    StateNotifierProvider<DebtsNotifier, List<Map<String, dynamic>>>((ref) {
  return DebtsNotifier(ref.watch(databaseProvider));
});

// ---- Invoices ----
class InvoicesNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;

  InvoicesNotifier(this._db) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadInvoices();
  }

  Future<void> add({
    required String customer,
    required List<List<dynamic>> items,
    required double discVal,
    required String discMode,
    required double taxRate,
  }) async {
    final calc = calcInvoice(
      items,
      discVal: discVal,
      discMode: discMode,
      taxRate: taxRate,
    );
    await _db.addInvoice(
      customer: customer,
      items: items,
      discVal: discVal,
      discMode: discMode,
      taxRate: taxRate,
      total: calc['total'] ?? 0.0,
    );
    await reload();
  }
}

final invoicesProvider =
    StateNotifierProvider<InvoicesNotifier, List<Map<String, dynamic>>>((ref) {
  return InvoicesNotifier(ref.watch(databaseProvider));
});

// ---- Bank Notices ----
class BankNoticesNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;

  BankNoticesNotifier(this._db) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadBankNotices();
  }

  Future<Map<String, dynamic>> analyzeAndSave(String rawText) async {
    final parsed = analyzeBankNotice(rawText);
    if (isDuplicateNotice(parsed, state)) {
      throw const CalcException(CalcError.invalid, 'Duplicate bank notice');
    }
    await _db.addBankNotice(parsed);
    await reload();
    return parsed;
  }
}

final bankNoticesProvider =
    StateNotifierProvider<BankNoticesNotifier, List<Map<String, dynamic>>>((ref) {
  return BankNoticesNotifier(ref.watch(databaseProvider));
});

// ---- FX Rates ----
const Map<String, double> defaultFxRates = {
  'USD': 1.0,
  'SAR': 3.75,
  'AED': 3.6725,
  'SDG': 601.5,
  'EGP': 48.5,
  'EUR': 0.92,
  'GBP': 0.79,
  'KWD': 0.307,
  'QAR': 3.64,
};

class FxRatesNotifier extends StateNotifier<Map<String, double>> {
  final AppDatabase _db;

  FxRatesNotifier(this._db) : super(defaultFxRates) {
    _load();
  }

  Future<void> _load() async {
    final map = await _db.loadAllSettings();
    final raw = map['fx_rates'];
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final next = Map<String, double>.from(defaultFxRates);
        decoded.forEach((k, v) {
          if (v is num) next[k.toString()] = v.toDouble();
        });
        state = next;
      }
    }
  }

  Future<void> setRate(String code, double rate) async {
    final next = Map<String, double>.from(state)..[code] = rate;
    await _db.setSetting('fx_rates', jsonEncode(next));
    state = next;
  }
}

final fxRatesProvider =
    StateNotifierProvider<FxRatesNotifier, Map<String, double>>((ref) {
  return FxRatesNotifier(ref.watch(databaseProvider));
});
