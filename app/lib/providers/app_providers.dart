import 'dart:convert';
import 'package:decimal/decimal.dart';
import 'package:bayan_core/bayan_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/app_database.dart';
import '../services/app_icon_service.dart';
import '../services/sync_backup_service.dart';
import '../theme/bayan_theme.dart';

class CompaniesState {
  final String activeId;
  final List<CompanyProfile> companies;

  const CompaniesState({
    this.activeId = 'default',
    this.companies = const [
      CompanyProfile(
        id: 'default',
        name: 'الشركة الرئيسية / Main Company',
        dbFileName: 'bayan_pro.sqlite',
      ),
    ],
  });

  CompanyProfile get active =>
      companies.where((c) => c.id == activeId).firstOrNull ?? companies.first;
}

class CompaniesNotifier extends StateNotifier<CompaniesState> {
  CompaniesNotifier() : super(const CompaniesState()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await SyncBackupService.loadCompaniesRegistry();
      if (mounted) {
        state = CompaniesState(activeId: res.activeId, companies: res.companies);
      }
    } catch (_) {}
  }

  Future<void> switchCompany(String id) async {
    if (!state.companies.any((c) => c.id == id)) return;
    state = CompaniesState(activeId: id, companies: state.companies);
    await SyncBackupService.saveCompaniesRegistry(id, state.companies);
  }

  Future<void> addCompany({
    required String name,
    String taxId = '',
    String currency = 'SAR',
  }) async {
    final id = 'co_${DateTime.now().millisecondsSinceEpoch}';
    final next = CompanyProfile(
      id: id,
      name: name,
      taxId: taxId,
      currency: currency,
      dbFileName: 'bayan_$id.sqlite',
    );
    final updated = [...state.companies, next];
    state = CompaniesState(activeId: id, companies: updated);
    await SyncBackupService.saveCompaniesRegistry(id, updated);
  }
}

final companiesProvider = StateNotifierProvider<CompaniesNotifier, CompaniesState>((ref) {
  return CompaniesNotifier();
});

final databaseProvider = Provider<AppDatabase>((ref) {
  final activeDbFile = ref.watch(companiesProvider.select((s) => s.active.dbFileName));
  final db = AppDatabase.openFile(activeDbFile);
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
  final String companyLogoPath;
  final bool pinEnabled;
  final String pinCode;
  final bool unlocked;
  final bool termsAccepted;
  final bool onboarded;
  final bool autoBackupEnabled;
  final bool biometricEnabled;
  final int pinFailedAttempts;
  final DateTime? pinLockoutUntil;
  final bool aiEnabled;
  final bool aiConsentAccepted;
  final bool aiLearnFromHistory;
  final bool aiAllowAutoPosting;
  final bool aiTrainingEnabled;
  final String aiSensitivityLevel;
  final String aiSector;
  final String aiCustomInstructions;
  final String aiCustomMappings;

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
    this.companyLogoPath = '',
    this.pinEnabled = false,
    this.pinCode = '',
    this.unlocked = true,
    this.termsAccepted = true,
    this.onboarded = true,
    this.autoBackupEnabled = false,
    this.biometricEnabled = false,
    this.pinFailedAttempts = 0,
    this.pinLockoutUntil,
    this.aiEnabled = true,
    this.aiConsentAccepted = false,
    this.aiLearnFromHistory = true,
    this.aiAllowAutoPosting = false,
    this.aiTrainingEnabled = false,
    this.aiSensitivityLevel = 'balanced',
    this.aiSector = 'general',
    this.aiCustomInstructions = '',
    this.aiCustomMappings = '',
  });

  AiUserProfile get aiProfile => AiUserProfile(
        enabled: aiEnabled,
        consentAccepted: aiConsentAccepted,
        learnFromHistory: aiLearnFromHistory,
        allowAutoPosting: aiAllowAutoPosting,
        sensitivityLevel: aiSensitivityLevel,
        sector: aiSector,
        customInstructions: aiCustomInstructions,
        customMappingsText: aiCustomMappings,
      );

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
    String? companyLogoPath,
    bool? pinEnabled,
    String? pinCode,
    bool? unlocked,
    bool? termsAccepted,
    bool? onboarded,
    bool? autoBackupEnabled,
    bool? biometricEnabled,
    int? pinFailedAttempts,
    DateTime? pinLockoutUntil,
    bool clearLockout = false,
    bool? aiEnabled,
    bool? aiConsentAccepted,
    bool? aiLearnFromHistory,
    bool? aiAllowAutoPosting,
    bool? aiTrainingEnabled,
    String? aiSensitivityLevel,
    String? aiSector,
    String? aiCustomInstructions,
    String? aiCustomMappings,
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
      companyLogoPath: companyLogoPath ?? this.companyLogoPath,
      pinEnabled: pinEnabled ?? this.pinEnabled,
      pinCode: pinCode ?? this.pinCode,
      unlocked: unlocked ?? this.unlocked,
      termsAccepted: termsAccepted ?? this.termsAccepted,
      onboarded: onboarded ?? this.onboarded,
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      pinFailedAttempts: pinFailedAttempts ?? this.pinFailedAttempts,
      pinLockoutUntil: clearLockout ? null : (pinLockoutUntil ?? this.pinLockoutUntil),
      aiEnabled: aiEnabled ?? this.aiEnabled,
      aiConsentAccepted: aiConsentAccepted ?? this.aiConsentAccepted,
      aiLearnFromHistory: aiLearnFromHistory ?? this.aiLearnFromHistory,
      aiAllowAutoPosting: aiAllowAutoPosting ?? this.aiAllowAutoPosting,
      aiTrainingEnabled: aiTrainingEnabled ?? this.aiTrainingEnabled,
      aiSensitivityLevel: aiSensitivityLevel ?? this.aiSensitivityLevel,
      aiSector: aiSector ?? this.aiSector,
      aiCustomInstructions: aiCustomInstructions ?? this.aiCustomInstructions,
      aiCustomMappings: aiCustomMappings ?? this.aiCustomMappings,
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  final AppDatabase _db;
  final Ref _ref;
  int _themeIdRevision = 0;
  int _themeAutoRevision = 0;
  int _iconRevision = 0;
  Future<bool> _iconQueue = Future<bool>.value(true);

  SettingsNotifier(this._db, this._ref) : super(const SettingsState()) {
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
      autoBackupEnabled: map['auto_backup'] == 'true',
      biometricEnabled: map['biometric_enabled'] == 'true',
      pinFailedAttempts: int.tryParse(map['pin_failed_attempts'] ?? '0') ?? 0,
      pinLockoutUntil: DateTime.tryParse(map['pin_lockout_until'] ?? ''),
      aiEnabled: map['ai_enabled'] != 'false',
      aiConsentAccepted: map['ai_consent_accepted'] == 'true',
      aiLearnFromHistory: map['ai_learn_history'] != 'false',
      aiAllowAutoPosting: map['ai_allow_auto_posting'] == 'true',
      aiTrainingEnabled: map['ai_training_enabled'] == 'true',
      aiSensitivityLevel: map['ai_sensitivity'] ?? 'balanced',
      aiSector: map['ai_sector'] ?? 'general',
      aiCustomInstructions: map['ai_custom_instructions'] ?? '',
      aiCustomMappings: map['ai_custom_mappings'] ?? '',
    );
  }

  Future<void> completeOnboarding() async {
    await _db.setSetting('onboarded', 'true');
    if (!mounted) return;
    state = state.copyWith(onboarded: true);
  }

  Future<void> toggleLang() async {
    final next = state.isAr ? 'en' : 'ar';
    await _db.setSetting('ui_lang', next);
    if (!mounted) return;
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
    if (!mounted) return;
    state = state.copyWith(fontScale: fs);
  }

  Future<void> setDirMode(String dir) async {
    await _db.setSetting('dir', dir);
    if (!mounted) return;
    state = state.copyWith(dirMode: dir);
  }

  Future<void> setAdigits(bool v) async {
    await _db.setSetting('adigits', v.toString());
    if (!mounted) return;
    state = state.copyWith(adigits: v);
  }

  Future<void> setDateFmt(String fmt) async {
    await _db.setSetting('datefmt', fmt);
    if (!mounted) return;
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
    if (!mounted) return;
    state = state.copyWith(companyName: name, companyTaxId: taxId);
  }

  Future<void> setCompanyLogo(String path) async {
    await _db.setSetting('company_logo', path);
    if (!mounted) return;
    state = state.copyWith(companyLogoPath: path);
  }

  Future<void> setPin(String? pin) async {
    if (pin == null || pin.isEmpty) {
      await _db.setSetting('pin_enabled', 'false');
      await _db.setSetting('pin_code', '');
      if (!mounted) return;
      state = state.copyWith(pinEnabled: false, pinCode: '', unlocked: true);
    } else {
      await _db.setSetting('pin_enabled', 'true');
      final hashed = pin.startsWith('PIN_V1:') ? pin : BackupCrypto.hashPin(pin);
      await _db.setSetting('pin_code', hashed);
      if (!mounted) return;
      state = state.copyWith(pinEnabled: true, pinCode: hashed, unlocked: true);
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
    if (!mounted) return;
    state = state.copyWith(cur: cur);
  }

  Future<void> setPrecision(int prec) async {
    CalculatorEngine.prec = prec;
    await _db.setSetting('prec', prec.toString());
    if (!mounted) return;
    state = state.copyWith(prec: prec);
  }

  Future<void> setTaxRate(double rate) async {
    await _db.setSetting('tax_rate', rate.toString());
    if (!mounted) return;
    state = state.copyWith(taxRate: rate);
  }

  Future<void> toggleAngle() async {
    final next = state.angle == 'DEG' ? 'RAD' : 'DEG';
    await _db.setSetting('angle', next);
    if (!mounted) return;
    state = state.copyWith(angle: next);
  }

  Future<void> setFiscalMonth(int m) async {
    await _db.setSetting('fy', m.toString());
    if (!mounted) return;
    state = state.copyWith(fiscalMonth: m);
  }

  Future<void> setAutoBackup(bool v) async {
    await _db.setSetting('auto_backup', v.toString());
    if (!mounted) return;
    state = state.copyWith(autoBackupEnabled: v);
  }

  Future<void> setBiometric(bool v) async {
    await _db.setSetting('biometric_enabled', v.toString());
    await _auditSetting('BIOMETRIC_TOGGLE', 'biometric_enabled=$v');
    if (!mounted) return;
    state = state.copyWith(biometricEnabled: v);
  }

  Future<void> recordPinFailure() async {
    final nextAttempts = state.pinFailedAttempts + 1;
    DateTime? lockout;
    int storedAttempts = nextAttempts;
    if (nextAttempts >= 5) {
      lockout = DateTime.now().add(const Duration(seconds: 30));
      storedAttempts = 0;
    }
    await _db.setSetting('pin_failed_attempts', storedAttempts.toString());
    await _db.setSetting('pin_lockout_until', lockout?.toIso8601String() ?? '');
    if (!mounted) return;
    state = state.copyWith(
      pinFailedAttempts: storedAttempts,
      pinLockoutUntil: lockout,
      clearLockout: lockout == null,
    );
  }

  Future<void> resetPinFailures() async {
    await _db.setSetting('pin_failed_attempts', '0');
    await _db.setSetting('pin_lockout_until', '');
    if (!mounted) return;
    state = state.copyWith(pinFailedAttempts: 0, clearLockout: true);
  }

  Future<void> _auditSetting(String action, String summary) async {
    try {
      final user = _ref.read(activeUserProvider);
      await _db.addAuditLog(
        actorName: user.name,
        actorRole: user.role,
        action: action,
        entityType: 'settings',
        entityId: '0',
        summary: summary,
      );
    } catch (_) {}
  }

  Future<void> setAiEnabled(bool v) async {
    await _db.setSetting('ai_enabled', v.toString());
    await _auditSetting('AI_TOGGLE', 'ai_enabled=$v');
    if (!mounted) return;
    state = state.copyWith(aiEnabled: v);
  }

  Future<void> setAiConsentAccepted(bool v) async {
    await _db.setSetting('ai_consent_accepted', v.toString());
    await _auditSetting('AI_CONSENT', 'ai_consent_accepted=$v');
    if (!mounted) return;
    state = state.copyWith(aiConsentAccepted: v, aiEnabled: v ? true : state.aiEnabled);
  }

  Future<void> setAiLearnFromHistory(bool v) async {
    await _db.setSetting('ai_learn_history', v.toString());
    if (!mounted) return;
    state = state.copyWith(aiLearnFromHistory: v);
  }

  /// Separate, explicit approval to keep correction features and train a local
  /// model. Defaults to false; independent from [setAiLearnFromHistory].
  Future<void> setAiTrainingEnabled(bool v) async {
    await _db.setSetting('ai_training_enabled', v.toString());
    await _auditSetting('AI_TRAINING_POLICY', 'ai_training_enabled=$v');
    if (!mounted) return;
    state = state.copyWith(aiTrainingEnabled: v);
  }

  Future<void> setAiAllowAutoPosting(bool v) async {
    await _db.setSetting('ai_allow_auto_posting', v.toString());
    await _auditSetting('AI_AUTO_POST_POLICY', 'ai_allow_auto_posting=$v');
    if (!mounted) return;
    state = state.copyWith(aiAllowAutoPosting: v);
  }

  Future<void> setAiCustomization({
    String? sector,
    String? sensitivityLevel,
    String? customInstructions,
    String? customMappings,
  }) async {
    final safeInstr = customInstructions == null
        ? null
        : BayanSmartAiEngine.sanitizeInput(
            customInstructions,
            maxLen: AiUserProfile.maxInstructionsLen,
          );
    final safeMap = customMappings == null
        ? null
        : BayanSmartAiEngine.sanitizeInput(
            customMappings,
            maxLen: AiUserProfile.maxMappingsLen,
          );
    if (sector != null) await _db.setSetting('ai_sector', sector);
    if (sensitivityLevel != null) await _db.setSetting('ai_sensitivity', sensitivityLevel);
    if (safeInstr != null) await _db.setSetting('ai_custom_instructions', safeInstr);
    if (safeMap != null) await _db.setSetting('ai_custom_mappings', safeMap);
    if (!mounted) return;
    state = state.copyWith(
      aiSector: sector,
      aiSensitivityLevel: sensitivityLevel,
      aiCustomInstructions: safeInstr,
      aiCustomMappings: safeMap,
    );
  }

  Future<void> resetAiCustomization() async {
    await _db.setSetting('ai_sector', 'general');
    await _db.setSetting('ai_sensitivity', 'balanced');
    await _db.setSetting('ai_custom_instructions', '');
    await _db.setSetting('ai_custom_mappings', '');
    await _db.setSetting('ai_allow_auto_posting', 'false');
    if (!mounted) return;
    state = state.copyWith(
      aiSector: 'general',
      aiSensitivityLevel: 'balanced',
      aiCustomInstructions: '',
      aiCustomMappings: '',
      aiAllowAutoPosting: false,
    );
  }

  Future<void> reload() => _load();
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  return SettingsNotifier(ref.watch(databaseProvider), ref);
});

// ---- Calculator ----
class CalculatorState {
  final String expr;
  final String result;
  final String livePreview;
  final String ans;
  final double memory;
  final String error;
  final String mode;
  final int progBase;
  final BigInt? progValue;
  final List<(String, String)> history;

  const CalculatorState({
    this.expr = '',
    this.result = '0',
    this.livePreview = '',
    this.ans = '0',
    this.memory = 0.0,
    this.error = '',
    this.mode = 'scientific',
    this.progBase = 10,
    this.progValue,
    this.history = const [],
  });

  CalculatorState copyWith({
    String? expr,
    String? result,
    String? livePreview,
    String? ans,
    double? memory,
    String? error,
    String? mode,
    int? progBase,
    BigInt? progValue,
    List<(String, String)>? history,
  }) {
    return CalculatorState(
      expr: expr ?? this.expr,
      result: result ?? this.result,
      livePreview: livePreview ?? this.livePreview,
      ans: ans ?? this.ans,
      memory: memory ?? this.memory,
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
    final memStr = await _db.getSetting('memory');
    final mem = double.tryParse(memStr ?? '') ?? 0.0;
    if (!mounted) return;
    state = state.copyWith(history: h, memory: mem);
  }

  String _computePreview(String expr, String mode, int progBase) {
    if (expr.trim().isEmpty) return '';
    try {
      final settings = _ref.read(settingsProvider);
      CalculatorEngine.prec = settings.prec;
      if (mode == 'programmer') {
        final v = CalculatorEngine.calculateProg(expr, base: progBase);
        return CalculatorEngine.toBase(v, progBase);
      }
      return CalculatorEngine.calculate(expr, angle: settings.angle, ans: state.ans);
    } catch (_) {
      return '';
    }
  }

  void setMode(String mode) => state = state.copyWith(mode: mode, error: '');

  void setProgBase(int base) => state = state.copyWith(progBase: base, error: '');

  void append(String token) {
    const binOps = {'+', '−', '×', '÷'};
    var nextExpr = state.expr;
    if (binOps.contains(token) && nextExpr.isNotEmpty) {
      final last = nextExpr[nextExpr.length - 1];
      if (binOps.contains(last)) {
        nextExpr = nextExpr.substring(0, nextExpr.length - 1);
      }
    }
    nextExpr = '$nextExpr$token';
    final preview = _computePreview(nextExpr, state.mode, state.progBase);
    state = state.copyWith(expr: nextExpr, livePreview: preview, error: '');
  }

  void backspace() {
    if (state.expr.isEmpty) return;
    final nextExpr = state.expr.substring(0, state.expr.length - 1);
    final preview = _computePreview(nextExpr, state.mode, state.progBase);
    state = state.copyWith(
      expr: nextExpr,
      livePreview: preview,
      error: '',
    );
  }

  void clear() {
    state = state.copyWith(expr: '', result: '0', livePreview: '', error: '', progValue: BigInt.zero);
  }

  Future<void> memoryClear() async {
    await _db.setSetting('memory', '0');
    if (!mounted) return;
    state = state.copyWith(memory: 0.0);
  }

  void memoryRecall() {
    final m = state.memory;
    final s = m == m.roundToDouble() ? m.toInt().toString() : m.toString();
    append(s);
  }

  Future<void> memoryAdd(double delta) async {
    final next = state.memory + delta;
    await _db.setSetting('memory', next.toString());
    if (!mounted) return;
    state = state.copyWith(memory: next);
  }

  Future<void> applyTax({required bool add}) async {
    final baseVal = double.tryParse(state.result.replaceAll(',', '')) ?? 0.0;
    final rate = _ref.read(settingsProvider).taxRate;
    final factor = 1.0 + (rate / 100.0);
    final out = add ? baseVal * factor : (factor == 0 ? baseVal : baseVal / factor);
    final resStr = out.toStringAsFixed(out == out.roundToDouble() ? 0 : 2);
    final exprLabel = add ? '${state.result} + VAT $rate%' : '${state.result} - VAT $rate%';
    await _db.addHistory(exprLabel, resStr);
    final h = await _db.loadHistory();
    if (!mounted) return;
    state = state.copyWith(
      expr: exprLabel,
      result: resStr,
      livePreview: '',
      ans: resStr,
      history: h,
      error: '',
    );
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
        if (!mounted) return;
        state = state.copyWith(
          result: resStr,
          livePreview: '',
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
        if (!mounted) return;
        state = state.copyWith(
          result: resStr,
          livePreview: '',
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
    if (!mounted) return;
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
    if (!mounted) return;
    state = AsyncValue.data(books);
  }

  Future<void> postEntry(JournalEntry entry) async {
    final user = _ref.read(activeUserProvider);
    if (!RolePermissions.canPost(user.role)) {
      throw const CalcException(CalcError.invalid, 'Read-only role (Auditor) cannot post entries');
    }
    final periods = _ref.read(fiscalPeriodsProvider);
    final closed = findClosedPeriodForDate(entry.date, periods);
    if (closed != null) {
      throw CalcException(CalcError.invalid, 'Fiscal period "${closed.name}" is closed');
    }
    final books = state.valueOrNull ?? await _db.loadAccountingBooks();
    books.postEntry(entry: entry);
    await _db.insertJournalEntry(entry, books.seq);
    await _db.addAuditLog(
      actorName: user.name,
      actorRole: user.role,
      action: entry.isReversal ? 'REVERSE_ENTRY' : 'POST_ENTRY',
      entityType: 'journal_entry',
      entityId: '${entry.id}',
      details: '${entry.date} · ${entry.desc}',
    );
    await _ref.read(auditLogsProvider.notifier).reload();
    await reload();
    await SyncBackupService.triggerAutoBackupIfEnabled(
      _db,
      companyId: _ref.read(companiesProvider).active.id,
      enabled: _ref.read(settingsProvider).autoBackupEnabled,
    );
  }

  Future<String?> postEntryLines({
    required String date,
    required String desc,
    required List<JournalLine> lines,
    String currency = '',
    double fxRate = 1.0,
    bool isReversal = false,
  }) async {
    try {
      final books = state.valueOrNull ?? await _db.loadAccountingBooks();
      final rawLines = lines.map((l) => [l.code, l.debit.toDouble(), l.credit.toDouble()]).toList();
      final validated = books.validateEntry(date, desc, rawLines);
      final entry = JournalEntry(
        id: validated.id,
        date: validated.date,
        desc: validated.desc,
        lines: lines,
        currency: currency,
        fxRate: fxRate,
        isReversal: isReversal,
      );
      await postEntry(entry);
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> reverseEntry(int id) async {
    final user = _ref.read(activeUserProvider);
    if (!RolePermissions.canReverse(user.role)) {
      return 'Permission denied: ${user.role} cannot reverse entries';
    }
    final books = state.valueOrNull ?? await _db.loadAccountingBooks();
    final orig = books.entries.where((e) => e.id == id).firstOrNull;
    if (orig == null) return 'Entry #$id not found';
    final revLines = buildReversalLines(orig);
    final today = DateTime.now().toIso8601String().substring(0, 10);
    return postEntryLines(
      date: today,
      desc: 'Reversal of #$id: ${orig.desc}',
      lines: revLines,
      currency: orig.currency,
      fxRate: orig.fxRate,
      isReversal: true,
    );
  }

  Future<void> deleteEntry(int id) async {
    throw const CalcException(
      CalcError.invalid,
      'Posted entries cannot be deleted. Use Reverse Entry instead.',
    );
  }

  Future<String> addAccount(String name, String typ, {String code = ''}) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return 'Read-only role cannot modify chart of accounts';
    final user = _ref.read(activeUserProvider);
    if (!RolePermissions.canPost(user.role)) {
      throw const CalcException(CalcError.invalid, 'Permission denied');
    }
    final books = state.valueOrNull ?? await _db.loadAccountingBooks();
    final createdCode = books.addAccount(name, typ, code: code);
    final acc = books.accountByCode(createdCode)!;
    await _db.saveAccount(acc);
    await _db.addAuditLog(
      actorName: user.name,
      actorRole: user.role,
      action: 'ADD_ACCOUNT',
      entityType: 'account',
      entityId: createdCode,
      details: '$name ($typ)',
    );
    await _ref.read(auditLogsProvider.notifier).reload();
    await reload();
    return createdCode;
  }

  Future<void> deleteAccount(String code) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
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
    if (!mounted) return;
    state = next;
  }

  Future<void> clear() async {
    await _db.replaceTapeItems(const []);
    if (!mounted) return;
    state = const [];
  }
}

final tapeProvider =
    StateNotifierProvider<TapeNotifier, List<Map<String, dynamic>>>((ref) {
  return TapeNotifier(ref.watch(databaseProvider));
});

// ---- Parties (Customers & Suppliers) ----
class PartiesNotifier extends StateNotifier<List<Party>> {
  final AppDatabase _db;
  final Ref _ref;

  PartiesNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    final rows = await _db.loadParties();
    if (!mounted) return;
    state = rows.map(Party.fromMap).toList();
  }

  Future<int> save({
    int? id,
    required String name,
    required String kind,
    String phone = '',
    String email = '',
    String taxId = '',
    String address = '',
    String? accountCode,
    double openingBalance = 0,
    String notes = '',
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return 0;
    final pid = await _db.upsertParty(
      id: id,
      name: name,
      kind: kind,
      phone: phone,
      email: email,
      taxId: taxId,
      address: address,
      accountCode: accountCode,
      openingBalance: openingBalance,
      notes: notes,
    );
    await reload();
    return pid;
  }

  Future<void> remove(int id) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
    await _db.deleteParty(id);
    await reload();
  }
}

final partiesProvider =
    StateNotifierProvider<PartiesNotifier, List<Party>>((ref) {
  return PartiesNotifier(ref.watch(databaseProvider), ref);
});

// ---- Debts ----
class DebtsNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;
  final Ref _ref;

  DebtsNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadDebts();
  }

  Future<void> add({
    int? partyId,
    required String party,
    required String kind,
    required double amount,
    String note = '',
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
    await _db.addDebt(
      partyId: partyId,
      party: party,
      kind: kind,
      amount: amount,
      note: note,
    );
    await reload();
  }

  Future<void> remove(int id) async {
    await _db.deleteDebt(id);
    await reload();
  }
}

final debtsProvider =
    StateNotifierProvider<DebtsNotifier, List<Map<String, dynamic>>>((ref) {
  return DebtsNotifier(ref.watch(databaseProvider), ref);
});

// ---- Inventory Items ----
class InventoryItemsNotifier extends StateNotifier<List<InventoryItem>> {
  final AppDatabase _db;
  final Ref _ref;

  InventoryItemsNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    final rows = await _db.loadItems();
    if (!mounted) return;
    state = rows.map(InventoryItem.fromMap).toList();
  }

  Future<int> save({
    int? id,
    String sku = '',
    required String name,
    String unit = 'pcs',
    double costPrice = 0,
    double salePrice = 0,
    double qtyOnHand = 0,
    double minStock = 0,
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return 0;
    final resId = await _db.upsertItem(
      id: id,
      sku: sku,
      name: name,
      unit: unit,
      costPrice: costPrice,
      salePrice: salePrice,
      qtyOnHand: qtyOnHand,
      minStock: minStock,
    );
    await reload();
    return resId;
  }

  Future<void> remove(int id) async {
    await _db.deleteItem(id);
    await reload();
  }

  Future<String?> adjustStocktake({
    required InventoryItem item,
    required double countedQty,
    String note = 'Stocktake adjustment',
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return 'Read-only role cannot modify books';
    final delta = countedQty - item.qtyOnHand;
    if (delta == 0) return null;
    await _db.recordStockMovement(
      itemId: item.id,
      docType: 'adjustment',
      qtyDelta: delta,
      unitCost: item.costPrice,
      note: note,
    );
    final lines = buildStockAdjustmentLines(qtyDelta: delta, unitCost: item.costPrice);
    String? err;
    if (lines.isNotEmpty) {
      err = await _ref.read(booksProvider.notifier).postEntryLines(
            date: DateTime.now().toIso8601String().substring(0, 10),
            desc: 'Stocktake: ${item.name} (${delta > 0 ? '+' : ''}$delta)',
            lines: lines,
          );
    }
    await reload();
    return err;
  }
}

final inventoryItemsProvider =
    StateNotifierProvider<InventoryItemsNotifier, List<InventoryItem>>((ref) {
  return InventoryItemsNotifier(ref.watch(databaseProvider), ref);
});

// ---- Vouchers ----
class VouchersNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;
  final Ref _ref;

  VouchersNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadVouchers();
  }

  Future<String?> issueVoucher({
    required String kind, // 'receipt' | 'payment'
    int? partyId,
    required String partyName,
    required double amount,
    String cashOrBankCode = '1010',
    String partyGlCode = '1100',
    String note = '',
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return 'Read-only role cannot modify books';
    if (amount <= 0) return 'Voucher amount must be greater than zero';
    final lines = buildVoucherJournalLines(
      kind: kind,
      amount: amount,
      cashOrBankCode: cashOrBankCode,
      partyGlCode: partyGlCode,
    );
    int? entryId;
    if (lines.isNotEmpty) {
      final booksBefore = _ref.read(booksProvider).valueOrNull;
      final nextSeq = booksBefore?.seq;
      final err = await _ref.read(booksProvider.notifier).postEntryLines(
            date: DateTime.now().toIso8601String().substring(0, 10),
            desc: '${kind == 'payment' ? 'Payment' : 'Receipt'} Voucher: $partyName${note.isEmpty ? '' : ' · $note'}',
            lines: lines,
          );
      if (err != null) return err;
      entryId = nextSeq;
    }
    await _db.addVoucher(
      kind: kind,
      partyId: partyId,
      partyName: partyName,
      amount: amount,
      payAccount: cashOrBankCode,
      note: note,
      journalEntryId: entryId,
    );
    await reload();
    return null;
  }

  Future<void> remove(int id) async {
    await _db.deleteVoucher(id);
    await reload();
  }
}

final vouchersProvider =
    StateNotifierProvider<VouchersNotifier, List<Map<String, dynamic>>>((ref) {
  return VouchersNotifier(ref.watch(databaseProvider), ref);
});

// ---- Invoices & Commercial Documents ----
class InvoicesNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;
  final Ref _ref;

  InvoicesNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadInvoices();
  }

  Future<String?> add({
    int? partyId,
    required String customer,
    String docType = 'sale',
    String payMode = 'credit', // 'credit' | 'cash' | 'bank'
    required List<List<dynamic>> items,
    List<int?>? itemIds,
    required double discVal,
    required String discMode,
    required double taxRate,
    String taxCategory = 'standard',
    bool autoPost = false,
    String? partyGlCode,
  }) async {
    final actor = _ref.read(activeUserProvider);
    if (!RolePermissions.canPost(actor.role)) {
      return 'Read-only role (${actor.role}) cannot create or post invoices';
    }
    final calc = calcInvoice(
      items,
      discVal: discVal,
      discMode: discMode,
      taxRate: taxRate,
    );
    final total = calc['total'] ?? 0.0;
    final tax = calc['tax'] ?? 0.0;
    final netExclTax = total - tax;

    final invCatalog = _ref.read(inventoryItemsProvider);
    double cogsTotal = 0;
    bool usesInventory = false;
    final pendingStockMoves = <({int itemId, double delta, double unitCost})>[];

    if (itemIds != null) {
      for (int i = 0; i < items.length && i < itemIds.length; i++) {
        final itemId = itemIds[i];
        if (itemId == null) continue;
        final catalogItem = invCatalog.where((it) => it.id == itemId).firstOrNull;
        if (catalogItem == null) continue;
        usesInventory = true;
        final qty = ((items[i][1] as num?) ?? 0).toDouble();
        final unitPrice = ((items[i][2] as num?) ?? 0).toDouble();
        if (qty <= 0) continue;

        if (docType == 'purchase') {
          pendingStockMoves.add((itemId: itemId, delta: qty, unitCost: unitPrice));
        } else if (docType == 'purchase_return') {
          pendingStockMoves.add((itemId: itemId, delta: -qty, unitCost: unitPrice));
        } else if (docType == 'sale') {
          pendingStockMoves.add((itemId: itemId, delta: -qty, unitCost: catalogItem.costPrice));
          cogsTotal += qty * catalogItem.costPrice;
        } else if (docType == 'sale_return') {
          pendingStockMoves.add((itemId: itemId, delta: qty, unitCost: catalogItem.costPrice));
          cogsTotal += qty * catalogItem.costPrice;
        }
      }
    }

    int? entryId;
    if (autoPost && (total > 0 || cogsTotal > 0)) {
      final glCode = switch (payMode) {
        'cash' => '1010',
        'bank' => '1020',
        _ => partyGlCode ??
            ((docType == 'purchase' || docType == 'purchase_return') ? '2010' : '1100'),
      };
      final lines = buildDocumentJournalLines(
        docType: docType,
        netExclTax: netExclTax,
        taxAmount: tax,
        partyGlCode: glCode,
        cogsCost: cogsTotal,
        usesInventory: usesInventory,
      );
      if (lines.isNotEmpty) {
        final booksBefore = _ref.read(booksProvider).valueOrNull;
        final nextSeq = booksBefore?.seq;
        final err = await _ref.read(booksProvider.notifier).postEntryLines(
              date: DateTime.now().toIso8601String().substring(0, 10),
              desc: '${docType.toUpperCase()}: $customer',
              lines: lines,
            );
        if (err != null) return err;
        entryId = nextSeq;
      }
    }

    final invNo = await _db.nextInvoiceNumber();
    final docId = await _db.addInvoice(
      invoiceNumber: invNo,
      partyId: partyId,
      customer: customer,
      docType: docType,
      payMode: payMode,
      items: items,
      discVal: discVal,
      discMode: discMode,
      taxRate: taxRate,
      taxCategory: taxCategory,
      total: total,
      journalEntryId: entryId,
    );

    for (final mv in pendingStockMoves) {
      await _db.recordStockMovement(
        itemId: mv.itemId,
        docType: docType,
        docId: docId,
        qtyDelta: mv.delta,
        unitCost: mv.unitCost,
        note: '$docType #$docId · $customer',
      );
    }
    if (pendingStockMoves.isNotEmpty) {
      await _ref.read(inventoryItemsProvider.notifier).reload();
    }
    await reload();
    return null;
  }
}

final invoicesProvider =
    StateNotifierProvider<InvoicesNotifier, List<Map<String, dynamic>>>((ref) {
  return InvoicesNotifier(ref.watch(databaseProvider), ref);
});

// ---- Bank Notices ----
class BankNoticesNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;
  final Ref _ref;

  BankNoticesNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadBankNotices();
  }

  Future<Map<String, dynamic>> analyzeAndSave(String rawText) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) {
      throw const CalcException(CalcError.invalid, 'Read-only role cannot save bank notices');
    }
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
  return BankNoticesNotifier(ref.watch(databaseProvider), ref);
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
  final Ref _ref;

  FxRatesNotifier(this._db, this._ref) : super(defaultFxRates) {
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
    if (!mounted) return;
    state = next;
  }
}

final fxRatesProvider =
    StateNotifierProvider<FxRatesNotifier, Map<String, double>>((ref) {
  return FxRatesNotifier(ref.watch(databaseProvider), ref);
});

// ---- Users & Active Role ----
final activeUserProvider = StateProvider<AppUser>((ref) {
  return const AppUser(id: 1, name: 'المالك / Owner', role: 'owner');
});

class UsersNotifier extends StateNotifier<List<AppUser>> {
  final AppDatabase _db;
  final Ref _ref;

  UsersNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    final rows = await _db.loadUsers();
    final list = rows.map(AppUser.fromMap).toList();
    state = list;
    if (list.isNotEmpty) {
      final cur = _ref.read(activeUserProvider);
      if (!list.any((u) => u.id == cur.id)) {
        _ref.read(activeUserProvider.notifier).state = list.first;
      }
    }
  }

  Future<void> addUser(String name, String role) async {
    final actor = _ref.read(activeUserProvider);
    if (!RolePermissions.canManageUsers(actor.role)) return;
    final uid = await _db.addUser(name: name, role: role);
    await _db.addAuditLog(
      actorName: actor.name,
      actorRole: actor.role,
      action: 'ADD_USER',
      entityType: 'user',
      entityId: '$uid',
      details: '$name ($role)',
    );
    await _ref.read(auditLogsProvider.notifier).reload();
    await reload();
  }

  Future<void> changeRole(int id, String role) async {
    final actor = _ref.read(activeUserProvider);
    if (!RolePermissions.canManageUsers(actor.role)) return;
    await _db.updateUserRole(id, role);
    await _db.addAuditLog(
      actorName: actor.name,
      actorRole: actor.role,
      action: 'CHANGE_ROLE',
      entityType: 'user',
      entityId: '$id',
      details: 'role -> $role',
    );
    await _ref.read(auditLogsProvider.notifier).reload();
    await reload();
  }
}

final usersProvider = StateNotifierProvider<UsersNotifier, List<AppUser>>((ref) {
  return UsersNotifier(ref.watch(databaseProvider), ref);
});

// ---- Audit Logs ----
class AuditLogsNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;

  AuditLogsNotifier(this._db) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadAuditLogs();
  }
}

final auditLogsProvider =
    StateNotifierProvider<AuditLogsNotifier, List<Map<String, dynamic>>>((ref) {
  return AuditLogsNotifier(ref.watch(databaseProvider));
});

// ---- Fiscal Periods & Closing ----
class FiscalPeriodsNotifier extends StateNotifier<List<FiscalPeriod>> {
  final AppDatabase _db;
  final Ref _ref;

  FiscalPeriodsNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    final rows = await _db.loadFiscalPeriods();
    if (!mounted) return;
    state = rows.map(FiscalPeriod.fromMap).toList();
  }

  Future<void> createPeriod({
    required String name,
    required String startDate,
    required String endDate,
  }) async {
    final user = _ref.read(activeUserProvider);
    if (!RolePermissions.canClosePeriod(user.role)) return;
    final pid = await _db.createFiscalPeriod(
      name: name,
      startDate: startDate,
      endDate: endDate,
    );
    await _db.addAuditLog(
      actorName: user.name,
      actorRole: user.role,
      action: 'CREATE_PERIOD',
      entityType: 'fiscal_period',
      entityId: '$pid',
      details: '$name ($startDate .. $endDate)',
    );
    await _ref.read(auditLogsProvider.notifier).reload();
    await reload();
  }

  Future<String?> closePeriod(FiscalPeriod period) async {
    final user = _ref.read(activeUserProvider);
    if (!RolePermissions.canClosePeriod(user.role)) {
      return 'Only Owner can close fiscal periods';
    }
    if (period.isClosed) return 'Period is already closed';
    final books = _ref.read(booksProvider).valueOrNull;
    if (books == null) return 'Books not loaded';

    final closing = buildClosingEntryLines(
      books,
      fromDate: period.startDate,
      toDate: period.endDate,
    );
    int? closingId;
    if (closing.lines.isNotEmpty) {
      closingId = books.seq;
      final err = await _ref.read(booksProvider.notifier).postEntryLines(
            date: period.endDate,
            desc: 'Period Closing: ${period.name}',
            lines: closing.lines,
          );
      if (err != null) return err;
    }

    await _db.markFiscalPeriodClosed(period.id, closingId);
    await _db.addAuditLog(
      actorName: user.name,
      actorRole: user.role,
      action: 'CLOSE_PERIOD',
      entityType: 'fiscal_period',
      entityId: '${period.id}',
      details: '${period.name} · Net Profit ${closing.netProfit}',
    );
    await _ref.read(auditLogsProvider.notifier).reload();
    await reload();
    return null;
  }
}

final fiscalPeriodsProvider =
    StateNotifierProvider<FiscalPeriodsNotifier, List<FiscalPeriod>>((ref) {
  return FiscalPeriodsNotifier(ref.watch(databaseProvider), ref);
});

// ---- Bank Statement Reconciliation ----
class BankStatementNotifier extends StateNotifier<List<BankStatementLine>> {
  final AppDatabase _db;
  final Ref _ref;

  BankStatementNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    final rows = await _db.loadBankStatementLines();
    if (!mounted) return;
    state = rows.map(BankStatementLine.fromMap).toList();
  }

  Future<void> addLine({
    required String stmtDate,
    required String description,
    String reference = '',
    required double amount,
    required String direction,
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
    await _db.addBankStatementLine(
      stmtDate: stmtDate,
      description: description,
      reference: reference,
      amount: amount,
      direction: direction,
    );
    await reload();
  }

  Future<void> matchLine(int lineId, int? entryId, String status) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
    await _db.matchBankStatementLine(lineId, entryId, status);
    await reload();
  }

  Future<String?> postUnmatchedToGl(BankStatementLine line, String counterAcct) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return 'Read-only role cannot post entries';
    final dAmt = Decimal.parse(line.amount.toStringAsFixed(2));
    final lines = line.direction == 'in'
        ? [
            JournalLine(code: '1020', debit: dAmt, credit: Decimal.zero),
            JournalLine(code: counterAcct, debit: Decimal.zero, credit: dAmt),
          ]
        : [
            JournalLine(code: counterAcct, debit: dAmt, credit: Decimal.zero),
            JournalLine(code: '1020', debit: Decimal.zero, credit: dAmt),
          ];
    final seq = _ref.read(booksProvider).valueOrNull?.seq;
    final err = await _ref.read(booksProvider.notifier).postEntryLines(
          date: line.stmtDate,
          desc: 'Bank Recon: ${line.description}',
          lines: lines,
        );
    if (err != null) return err;
    await _db.matchBankStatementLine(line.id, seq, 'matched');
    await reload();
    return null;
  }

  Future<void> remove(int id) async {
    await _db.deleteBankStatementLine(id);
    await reload();
  }
}

final bankStatementProvider =
    StateNotifierProvider<BankStatementNotifier, List<BankStatementLine>>((ref) {
  return BankStatementNotifier(ref.watch(databaseProvider), ref);
});

// ---- Tax & Zakat Returns ----
class TaxReturnsNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;
  final Ref _ref;

  TaxReturnsNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadTaxReturns();
  }

  Future<String?> fileReturn({
    required String periodName,
    required TaxZakatReturn calc,
    bool postGlSettlement = true,
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return 'Read-only role cannot file tax returns';
    int? jeId;
    if (postGlSettlement && calc.netVatDue.abs() > 0.01) {
      final amt = Decimal.parse(calc.netVatDue.abs().toStringAsFixed(2));
      final lines = calc.netVatDue > 0
          ? [
              JournalLine(code: '2300', debit: amt, credit: Decimal.zero),
              JournalLine(code: '1020', debit: Decimal.zero, credit: amt),
            ]
          : [
              JournalLine(code: '1020', debit: amt, credit: Decimal.zero),
              JournalLine(code: '2300', debit: Decimal.zero, credit: amt),
            ];
      jeId = _ref.read(booksProvider).valueOrNull?.seq;
      final err = await _ref.read(booksProvider.notifier).postEntryLines(
            date: calc.toDate,
            desc: 'VAT Return Filing: $periodName',
            lines: lines,
          );
      if (err != null) return err;
    }
    await _db.saveTaxReturn(
      periodName: periodName,
      fromDate: calc.fromDate,
      toDate: calc.toDate,
      outputVat: calc.outputVat,
      inputVat: calc.inputVat,
      zeroRatedSales: calc.zeroRatedSales,
      exemptSales: calc.exemptSales,
      netVatDue: calc.netVatDue,
      zakatBase: calc.zakatBase,
      zakatDue: calc.zakatDue,
      journalEntryId: jeId,
    );
    await reload();
    return null;
  }
}

final taxReturnsProvider =
    StateNotifierProvider<TaxReturnsNotifier, List<Map<String, dynamic>>>((ref) {
  return TaxReturnsNotifier(ref.watch(databaseProvider), ref);
});

// ---- Receipts & Journal Attachments ----
class ReceiptsNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;
  final Ref _ref;

  ReceiptsNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadReceipts();
  }

  Future<int> add(String filePath, String note, {int? entryId}) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return 0;
    final id = await _db.addReceipt(filePath, note, entryId: entryId);
    await reload();
    return id;
  }

  Future<void> linkToEntry(int receiptId, int? entryId) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
    await _db.linkReceiptToEntry(receiptId, entryId);
    await reload();
  }

  Future<void> remove(int id) async {
    await _db.deleteReceipt(id);
    await reload();
  }
}

final receiptsProvider =
    StateNotifierProvider<ReceiptsNotifier, List<Map<String, dynamic>>>((ref) {
  return ReceiptsNotifier(ref.watch(databaseProvider), ref);
});

// ---- Fixed Assets & Monthly Depreciation ----
class FixedAssetsNotifier extends StateNotifier<List<FixedAsset>> {
  final AppDatabase _db;
  final Ref _ref;

  FixedAssetsNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    final rows = await _db.loadFixedAssets();
    if (!mounted) return;
    state = rows.map(FixedAsset.fromMap).toList();
  }

  Future<void> addAsset({
    String assetCode = '',
    required String name,
    required String purchaseDate,
    required double cost,
    double salvageValue = 0,
    int usefulLifeMonths = 60,
    String method = 'straight_line',
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
    if (cost <= 0 || usefulLifeMonths <= 0) return;
    await _db.addFixedAsset(
      assetCode: assetCode,
      name: name,
      purchaseDate: purchaseDate,
      cost: cost,
      salvageValue: salvageValue,
      usefulLifeMonths: usefulLifeMonths,
      method: method,
    );
    await reload();
  }

  Future<String?> runMonthlyDepreciation({String? depDate}) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return 'Read-only role cannot post depreciation';
    final dt = depDate ?? DateTime.now().toIso8601String().substring(0, 10);
    var total = 0.0;
    final updates = <({int id, double nextAccum})>[];
    for (final a in state) {
      final dep = computeMonthlyDepreciation(a);
      if (dep > 0) {
        total += dep;
        updates.add((id: a.id, nextAccum: a.accumulatedDep + dep));
      }
    }
    if (total <= 0) return 'No depreciable assets remaining';
    final lines = buildDepreciationEntryLines(total);
    final err = await _ref.read(booksProvider.notifier).postEntryLines(
          date: dt,
          desc: 'Monthly Fixed Assets Depreciation (${updates.length} assets)',
          lines: lines,
        );
    if (err != null) return err;
    for (final u in updates) {
      await _db.updateAssetDepreciation(u.id, u.nextAccum, dt);
    }
    await reload();
    return null;
  }

  Future<void> remove(int id) async {
    await _db.deleteFixedAsset(id);
    await reload();
  }
}

final fixedAssetsProvider =
    StateNotifierProvider<FixedAssetsNotifier, List<FixedAsset>>((ref) {
  return FixedAssetsNotifier(ref.watch(databaseProvider), ref);
});

// ---- Budgets ----
class BudgetsNotifier extends StateNotifier<List<BudgetItem>> {
  final AppDatabase _db;
  final Ref _ref;

  BudgetsNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    final rows = await _db.loadBudgets();
    if (!mounted) return;
    state = rows.map(BudgetItem.fromMap).toList();
  }

  Future<void> add({
    required String accountCode,
    required String periodName,
    required String fromDate,
    required String toDate,
    required double plannedAmount,
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
    await _db.addBudget(
      accountCode: accountCode,
      periodName: periodName,
      fromDate: fromDate,
      toDate: toDate,
      plannedAmount: plannedAmount,
    );
    await reload();
  }

  Future<void> remove(int id) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
    await _db.deleteBudget(id);
    await reload();
  }
}

final budgetsProvider =
    StateNotifierProvider<BudgetsNotifier, List<BudgetItem>>((ref) {
  return BudgetsNotifier(ref.watch(databaseProvider), ref);
});

// ---- Recurring Entries, Accruals & Prepayments ----
class RecurringEntriesNotifier extends StateNotifier<List<RecurringEntryTemplate>> {
  final AppDatabase _db;
  final Ref _ref;

  RecurringEntriesNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    final rows = await _db.loadRecurringEntries();
    if (!mounted) return;
    state = rows.map(RecurringEntryTemplate.fromMap).toList();
  }

  Future<void> addTemplate({
    required String title,
    String kind = 'recurring',
    String frequency = 'monthly',
    required String nextRunDate,
    required List<List<dynamic>> lines,
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
    await _db.addRecurringEntry(
      title: title,
      kind: kind,
      frequency: frequency,
      nextRunDate: nextRunDate,
      lines: lines,
    );
    await reload();
  }

  Future<int> runDueEntries({String? asOfDate}) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return 0;
    final today = asOfDate ?? DateTime.now().toIso8601String().substring(0, 10);
    var ran = 0;
    for (final t in state) {
      if (!t.isDueOn(today)) continue;
      final jLines = t.lines.map((l) {
        final code = l[0].toString();
        final dr = Decimal.parse(((l[1] as num?) ?? 0).toDouble().toStringAsFixed(2));
        final cr = Decimal.parse(((l[2] as num?) ?? 0).toDouble().toStringAsFixed(2));
        return JournalLine(code: code, debit: dr, credit: cr);
      }).toList();
      final err = await _ref.read(booksProvider.notifier).postEntryLines(
            date: t.nextRunDate,
            desc: '[${t.kind.toUpperCase()}] ${t.title}',
            lines: jLines,
          );
      if (err == null) {
        final next = computeNextRunDate(t.nextRunDate, t.frequency);
        await _db.markRecurringRan(t.id, t.nextRunDate, next);
        ran++;
      }
    }
    if (ran > 0) await reload();
    return ran;
  }

  Future<void> remove(int id) async {
    await _db.deleteRecurringEntry(id);
    await reload();
  }
}

final recurringEntriesProvider =
    StateNotifierProvider<RecurringEntriesNotifier, List<RecurringEntryTemplate>>((ref) {
  return RecurringEntriesNotifier(ref.watch(databaseProvider), ref);
});

// ---- Employees & Payroll ----
class EmployeesNotifier extends StateNotifier<List<Employee>> {
  final AppDatabase _db;
  final Ref _ref;

  EmployeesNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    final rows = await _db.loadEmployees();
    if (!mounted) return;
    state = rows.map(Employee.fromMap).toList();
  }

  Future<void> save({
    int? id,
    required String name,
    String role = '',
    required double baseSalary,
    double allowances = 0,
    double advanceBalance = 0,
    double defaultDeduction = 0,
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
    await _db.upsertEmployee(
      id: id,
      name: name,
      role: role,
      baseSalary: baseSalary,
      allowances: allowances,
      advanceBalance: advanceBalance,
      defaultDeduction: defaultDeduction,
    );
    await reload();
  }

  Future<void> remove(int id) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return;
    await _db.deleteEmployee(id);
    await reload();
  }
}

final employeesProvider =
    StateNotifierProvider<EmployeesNotifier, List<Employee>>((ref) {
  return EmployeesNotifier(ref.watch(databaseProvider), ref);
});

class PayrollRunsNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final AppDatabase _db;
  final Ref _ref;

  PayrollRunsNotifier(this._db, this._ref) : super(const []) {
    reload();
  }

  Future<void> reload() async {
    state = await _db.loadPayrollRuns();
  }

  Future<String?> runPayroll({
    required String periodName,
    String payAccount = '1020',
  }) async {
    if (!RolePermissions.canPost(_ref.read(activeUserProvider).role)) return 'Read-only role cannot modify books';
    final emps = _ref.read(employeesProvider);
    final summary = computePayrollRun(emps);
    if (summary.grossPay <= 0) return 'No active employees with salary > 0';

    final lines = buildPayrollJournalLines(
      summary: summary,
      cashOrBankCode: payAccount,
    );
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final seq = _ref.read(booksProvider).valueOrNull?.seq;
    final err = await _ref.read(booksProvider.notifier).postEntryLines(
          date: today,
          desc: 'Payroll Run: $periodName',
          lines: lines,
        );
    if (err != null) return err;

    for (final entry in summary.advanceDeductedByEmp.entries) {
      final emp = emps.where((e) => e.id == entry.key).firstOrNull;
      if (emp != null) {
        final nextAdv = (emp.advanceBalance - entry.value).clamp(0.0, double.infinity);
        await _db.updateEmployeeAdvance(emp.id, nextAdv);
      }
    }
    await _db.savePayrollRun(
      periodName: periodName,
      runDate: today,
      grossPay: summary.grossPay,
      advancesDeducted: summary.advancesDeducted,
      otherDeductions: summary.otherDeductions,
      netPay: summary.netPay,
      payAccount: payAccount,
      journalEntryId: seq,
    );
    await _ref.read(employeesProvider.notifier).reload();
    await reload();
    return null;
  }
}

final payrollRunsProvider =
    StateNotifierProvider<PayrollRunsNotifier, List<Map<String, dynamic>>>((ref) {
  return PayrollRunsNotifier(ref.watch(databaseProvider), ref);
});
