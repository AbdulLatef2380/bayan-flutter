import 'dart:convert';

import 'package:bayan_core/bayan_core.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'package:share_plus/share_plus.dart';

import '../data/bayan_pro_importer.dart';
import '../providers/app_providers.dart';
import '../widgets/ai_training_settings.dart';
import '../screens/security_and_terms_screen.dart';
import '../screens/report_problem_screen.dart';
import '../screens/command_palette_and_help.dart';
import '../services/import_backup_service.dart';
import '../services/app_icon_service.dart';
import '../services/sync_backup_service.dart';
import '../theme/bayan_theme.dart';

Future<void> _changeBiometricSetting(
  BuildContext context,
  WidgetRef ref,
  bool enabled,
) async {
  final notifier = ref.read(settingsProvider.notifier);
  if (!enabled) {
    await notifier.setBiometric(false);
    return;
  }

  try {
    final auth = LocalAuthentication();
    if (!await auth.isDeviceSupported()) {
      throw StateError('unsupported');
    }
    // Do not call getAvailableBiometrics here: on Android versions before Q
    // it only reports fingerprint hardware and can hide a supported face unlock.
    // authenticate() will show the platform enrollment flow when needed.
    await notifier.setBiometric(true);
  } catch (_) {
    if (!context.mounted) return;
    final isAr = ref.read(settingsProvider).isAr;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isAr
            ? 'سجّل بصمة أو Face ID على الجهاز أولاً ثم أعد المحاولة.'
            : 'Set up a fingerprint or Face ID on the device first.'),
      ),
    );
  }
}


class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _categories = <_SettingsCategory>[
    _SettingsCategory('appearance', Icons.palette_outlined, 'المظهر والأيقونة', 'Appearance & App Icon'),
    _SettingsCategory('security', Icons.security_outlined, 'الأمان', 'Security'),
    _SettingsCategory('companies', Icons.apartment_outlined, 'الشركات', 'Companies'),
    _SettingsCategory('language', Icons.language_outlined, 'اللغة والتنسيق', 'Language & Formatting'),
    _SettingsCategory('calculator', Icons.calculate_outlined, 'الحاسبة والمحاسبة', 'Calculator & Accounting'),
    _SettingsCategory('companyProfile', Icons.business_outlined, 'بيانات المنشأة', 'Company Profile'),
    _SettingsCategory('mainCompanies', Icons.domain_outlined, 'الشركات الرئيسية', 'Main Companies'),
    _SettingsCategory('securityTerms', Icons.gavel_outlined, 'الأمان وشروط الاستخدام', 'Security & Terms'),
    _SettingsCategory('smart', Icons.auto_awesome_outlined, 'المعالجة الذكية المحلية', 'Local Smart Processing'),
    _SettingsCategory('backup', Icons.backup_outlined, 'النسخ الاحتياطي والترحيل', 'Backup & Migration'),
    _SettingsCategory('reset', Icons.restart_alt_outlined, 'إعادة التعيين', 'Reset Data'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final companies = ref.watch(companiesProvider);
    final activeSubtitle = isAr
        ? '${companies.active.name} · ${companies.companies.length} شركات'
        : '${companies.active.name} · ${companies.companies.length} companies';

    return Scaffold(
      appBar: AppBar(title: Text(isAr ? 'الإعدادات' : 'Settings')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 900 ? 3 : constraints.maxWidth >= 560 ? 2 : 1;
          final gap = 12.0;
          final cardWidth = columns == 1
              ? constraints.maxWidth - 32
              : (constraints.maxWidth - 32 - gap * (columns - 1)) / columns;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Card(
                child: ListTile(
                  leading: CircleAvatar(child: Icon(Icons.tune_outlined, color: Theme.of(context).colorScheme.primary)),
                  title: Text(isAr ? 'خصص تجربتك' : 'Customize your experience', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(isAr ? 'اختر قسمًا للوصول إلى إعداداته فقط' : 'Choose a category to access only its settings'),
                ),
              ),
              const SizedBox(height: 12),
              if (companies.companies.isNotEmpty)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.apartment_outlined),
                    title: Text(isAr ? 'الشركة النشطة' : 'Active company'),
                    subtitle: Text(activeSubtitle),
                    trailing: const Icon(Icons.chevron_right_outlined),
                    onTap: () => _openCategory(context, 'companies'),
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final category in _categories)
                    SizedBox(
                      width: cardWidth,
                      child: _CategoryCard(
                        category: category,
                        isAr: isAr,
                        onTap: () => _openCategory(context, category.id),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  void _openCategory(BuildContext context, String id) {
    final category = _categories.firstWhere((item) => item.id == id);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _SettingsSectionPage(category: category),
      ),
    );
  }

  List<Widget> _buildAppearance(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr) {
    final notifier = ref.read(settingsProvider.notifier);
    return [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: bayansThemes.map((t) {
                final selected = settings.themeId == t.id;
                return ChoiceChip(
                  avatar: CircleAvatar(backgroundColor: t.primary, radius: 8),
                  label: Text(isAr ? t.nameAr : t.nameEn),
                  selected: selected,
                  onSelected: (_) async {
                    final saved = await notifier.setTheme(t.id);
                    if (!saved && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(isAr
                                ? 'تعذّر حفظ المظهر'
                                : 'Could not save theme')),
                      );
                    }
                  },
                );
              }).toList(),
            ),
          ),
          SwitchListTile(
            title: Text(
                isAr ? 'تتبع مظهر النظام تلقائياً' : 'Auto Light/Dark Theme'),
            value: settings.themeAuto,
            onChanged: (value) async {
              final saved = await notifier.setThemeAuto(value);
              if (!saved && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(isAr
                          ? 'تعذّر حفظ إعداد المظهر التلقائي'
                          : 'Could not save auto-theme setting')),
                );
              }
            },
          ),
          ListTile(
            title: Text(isAr ? 'حجم الخط' : 'Font Size'),
            trailing: DropdownButton<String>(
              value: settings.fontScale,
              items: [
                DropdownMenuItem(
                    value: 'compact', child: Text(isAr ? 'مضغوط' : 'Compact')),
                DropdownMenuItem(
                    value: 'normal', child: Text(isAr ? 'عادي' : 'Normal')),
                DropdownMenuItem(
                    value: 'large', child: Text(isAr ? 'كبير' : 'Large')),
              ],
              onChanged: (v) {
                if (v != null) notifier.setFontScale(v);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isAr
                    ? 'أيقونة التطبيق (Android)'
                    : 'App Launcher Icon (Android)'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: appIconOptions.map((opt) {
                    final selected = settings.appIcon == opt.id;
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        final applied = await notifier.setAppIcon(opt.id);
                        if (!applied && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isAr
                                    ? 'تعذّر تغيير الأيقونة. تأكد من دعم الجهاز ثم أعد المحاولة.'
                                    : 'Could not change app icon. Check device support and try again.',
                              ),
                            ),
                          );
                        }
                      },
                      child: Container(
                        width: 76,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            width: selected ? 2 : 1,
                            color: selected
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).dividerColor,
                          ),
                          color: selected
                              ? Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withOpacity(0.12)
                              : null,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                opt.assetPath,
                                width: 48,
                                height: 48,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isAr ? opt.labelAr : opt.labelEn,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
    ];
  }

  List<Widget> _buildLanguage(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr) {
    final notifier = ref.read(settingsProvider.notifier);
    return [
          SwitchListTile(
            title: Text(isAr ? 'اللغة العربية' : 'Arabic Language'),
            subtitle: Text(isAr ? 'العربية' : 'English'),
            value: settings.isAr,
            onChanged: (_) => notifier.toggleLang(),
          ),
          ListTile(
            title: Text(isAr ? 'اتجاه الواجهة' : 'Layout Direction'),
            trailing: DropdownButton<String>(
              value: const ['auto', 'rtl', 'ltr'].contains(settings.dirMode)
                  ? settings.dirMode
                  : 'auto',
              items: [
                DropdownMenuItem(
                    value: 'auto', child: Text(isAr ? 'تلقائي' : 'Auto')),
                const DropdownMenuItem(value: 'rtl', child: Text('RTL')),
                const DropdownMenuItem(value: 'ltr', child: Text('LTR')),
              ],
              onChanged: (v) {
                if (v != null) notifier.setDirMode(v);
              },
            ),
          ),
          SwitchListTile(
            title: Text(isAr ? 'أرقام عربية (٠١٢٣)' : 'Arabic-Indic Digits'),
            value: settings.adigits,
            onChanged: notifier.setAdigits,
          ),
          ListTile(
            title: Text(isAr ? 'تنسيق التاريخ' : 'Date Format'),
            trailing: DropdownButton<String>(
              value: const ['iso', 'dmy', 'mdy'].contains(settings.datefmt)
                  ? settings.datefmt
                  : 'iso',
              items: const [
                DropdownMenuItem(value: 'iso', child: Text('YYYY-MM-DD')),
                DropdownMenuItem(value: 'dmy', child: Text('DD/MM/YYYY')),
                DropdownMenuItem(value: 'mdy', child: Text('MM/DD/YYYY')),
              ],
              onChanged: (v) {
                if (v != null) notifier.setDateFmt(v);
              },
            ),
          ),
    ];
  }

  List<Widget> _buildCalculator(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr) {
    final notifier = ref.read(settingsProvider.notifier);
    return [
          ListTile(
            title: Text(isAr ? 'العملة الافتراضية' : 'Default Currency'),
            trailing: DropdownButton<String>(
              value: const [
                'SAR',
                'SDG',
                'EGP',
                'USD',
                'EUR',
                'AED',
                'KWD',
                'QAR',
                'GBP'
              ].contains(settings.cur)
                  ? settings.cur
                  : 'SAR',
              items: [
                'SAR',
                'SDG',
                'EGP',
                'USD',
                'EUR',
                'AED',
                'KWD',
                'QAR',
                'GBP'
              ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (v) {
                if (v != null &&
                    RolePermissions.canManageUsers(
                        ref.read(activeUserProvider).role))
                  notifier.setCurrency(v);
              },
            ),
          ),
          ListTile(
            title: Text(isAr ? 'دقة الحاسبة (الخانات)' : 'Precision (digits)'),
            trailing: DropdownButton<int>(
              value: const [6, 8, 10, 12, 15].contains(settings.prec)
                  ? settings.prec
                  : 12,
              items: [6, 8, 10, 12, 15]
                  .map((p) => DropdownMenuItem(value: p, child: Text('$p')))
                  .toList(),
              onChanged: (v) {
                if (v != null) notifier.setPrecision(v);
              },
            ),
          ),
          ListTile(
            title: Text(isAr ? 'وحدة الزوايا' : 'Angle Unit'),
            trailing: DropdownButton<String>(
              value: const ['DEG', 'RAD'].contains(settings.angle)
                  ? settings.angle
                  : 'DEG',
              items: ['DEG', 'RAD']
                  .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                  .toList(),
              onChanged: (v) {
                if (v != null && v != settings.angle) notifier.toggleAngle();
              },
            ),
          ),
          ListTile(
            title: Text(
                isAr ? 'نسبة الضريبة الافتراضية %' : 'Default VAT / Tax %'),
            trailing: DropdownButton<double>(
              value:
                  [0.0, 5.0, 10.0, 15.0, 17.5, 20.0].contains(settings.taxRate)
                      ? settings.taxRate
                      : 15.0,
              items: [0.0, 5.0, 10.0, 15.0, 17.5, 20.0]
                  .map((r) => DropdownMenuItem(value: r, child: Text('$r%')))
                  .toList(),
              onChanged: (v) {
                if (v != null &&
                    RolePermissions.canManageUsers(
                        ref.read(activeUserProvider).role))
                  notifier.setTaxRate(v);
              },
            ),
          ),
          ListTile(
            title: Text(isAr
                ? 'بداية السنة المالية (الشهر)'
                : 'Fiscal Year Start Month'),
            trailing: DropdownButton<int>(
              value: (settings.fiscalMonth >= 1 && settings.fiscalMonth <= 12)
                  ? settings.fiscalMonth
                  : 1,
              items: List.generate(
                12,
                (i) => DropdownMenuItem(value: i + 1, child: Text('${i + 1}')),
              ),
              onChanged: (v) {
                if (v != null &&
                    RolePermissions.canManageUsers(
                        ref.read(activeUserProvider).role))
                  notifier.setFiscalMonth(v);
              },
            ),
          ),
    ];
  }

  List<Widget> _buildCompanies(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr) {
    final notifier = ref.read(settingsProvider.notifier);
    final companiesState = ref.watch(companiesProvider);
    return [
    ListTile(
            leading: const Icon(Icons.apartment_outlined),
            title: Text(isAr
                ? 'الشركة النشطة (تعدد الشركات)'
                : 'Active Company (Multi-Company)'),
            subtitle: Text(
                '${companiesState.active.name} (${companiesState.companies.length})'),
            trailing: DropdownButton<String>(
              value: companiesState.companies
                      .any((c) => c.id == companiesState.active.id)
                  ? companiesState.active.id
                  : companiesState.companies.first.id,
              items: companiesState.companies
                  .map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                  .toList(),
              onChanged: (id) async {
                if (id == null || id == companiesState.active.id) return;
                await ref.read(companiesProvider.notifier).switchCompany(id);
                await _reloadAll(ref);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(isAr
                            ? 'تم التبديل إلى الشركة المحددة'
                            : 'Switched company')),
                  );
                }
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.add_business_outlined),
            title: Text(
                isAr ? 'إضافة شركة جديدة مستقلة' : 'Add New Isolated Company'),
            onTap: () => _showAddCompanyDialog(context, ref, isAr),
          ),
    ];
  }

  List<Widget> _buildSecurity(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr) {
    final notifier = ref.read(settingsProvider.notifier);
    return [
          ListTile(
            leading: Icon(settings.pinEnabled ? Icons.lock_outlined : Icons.lock_open_outlined),
            title: Text(isAr ? 'قفل التطبيق برمز PIN' : 'App PIN Lock'),
            subtitle: Text(
              settings.pinEnabled
                  ? (isAr ? 'مفعّل' : 'Enabled')
                  : (isAr ? 'معطّل' : 'Disabled'),
            ),
            onTap: () =>
                _showPinDialog(context, ref, settings.pinEnabled, isAr),
          ),
          if (settings.pinEnabled)
            ListTile(
              leading: const Icon(Icons.phone_locked_outlined),
              title: Text(isAr ? 'قفل التطبيق الآن' : 'Lock App Now'),
              onTap: () => notifier.lockApp(),
            ),
          if (settings.pinEnabled)
            SwitchListTile(
              secondary: const Icon(Icons.fingerprint_outlined),
              title: Text(
                  isAr ? 'فتح القفل بالبصمة / Face ID' : 'Biometric Unlock'),
              subtitle: Text(isAr
                  ? 'استخدام بصمة الجهاز بجانب PIN'
                  : 'Use device biometrics with PIN fallback'),
              value: settings.biometricEnabled,
              onChanged: (v) {
                if (RolePermissions.canManageUsers(
                    ref.read(activeUserProvider).role))
                  _changeBiometricSetting(context, ref, v);
              },
            ),
          const Divider(height: 24),
          ListTile(
            leading: const Icon(Icons.report_problem_outlined),
            title: Text(isAr ? 'الإبلاغ عن مشكلة' : 'Report a problem'),
            subtitle: Text(isAr
                ? 'أرسل وصفًا للمشكلة أو اقتراحًا للتحسين'
                : 'Send an issue description or improvement suggestion'),
            trailing: const Icon(Icons.chevron_right_outlined),
            onTap: () async {
              final submitted = await showReportProblemSheet(context, isAr: isAr);
              if (submitted == true && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(isAr
                        ? 'تم تجهيز البلاغ في تطبيق البريد.'
                        : 'The report was prepared in your email app.'),
                  ),
                );
              }
            },
          ),
    ];
  }

  List<Widget> _buildSmart(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr) {
    final notifier = ref.read(settingsProvider.notifier);
    return [
          ListTile(
            leading: const Icon(Icons.verified_user_outlined),
            title: Text(isAr
                ? 'شروط الاستخدام والإفصاح الأمني (محلي 100%)'
                : 'Smart Processing Terms & Privacy Disclosure'),
            subtitle: Text(
              isAr
                  ? SmartProcessingTerms.shortDisclosureAr
                  : SmartProcessingTerms.shortDisclosureEn,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(isAr
                    ? 'شروط استخدام المعالجة الذكية'
                    : 'Smart Processing Terms of Use'),
                content: SingleChildScrollView(
                  child: Text(isAr
                      ? SmartProcessingTerms.fullTermsAr
                      : SmartProcessingTerms.fullTermsEn),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(isAr ? 'إغلاق' : 'Close'),
                  ),
                  if (!settings.aiConsentAccepted &&
                      RolePermissions.canPost(
                          ref.read(activeUserProvider).role))
                    FilledButton(
                      onPressed: () {
                        notifier.setAiConsentAccepted(true);
                        Navigator.pop(ctx);
                      },
                      child: Text(isAr ? 'موافقة وتفعيل' : 'Accept & Enable'),
                    ),
                ],
              ),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.auto_awesome_outlined),
            title: Text(isAr
                ? 'تفعيل المعالجة الذكية المحلية'
                : 'Enable Local Smart Processing'),
            subtitle: Text(isAr
                ? (settings.aiConsentAccepted
                    ? 'خوارزميات إحصائية وقواعد محاسبية داخل الجهاز فقط'
                    : 'يتطلب الموافقة على شروط الاستخدام المحلية أعلاه')
                : (settings.aiConsentAccepted
                    ? 'On-device statistical & rule-based engine only'
                    : 'Requires accepting local processing terms above')),
            value: settings.aiEnabled && settings.aiConsentAccepted,
            onChanged: (v) {
              if (!RolePermissions.canPost(ref.read(activeUserProvider).role)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(isAr
                          ? 'صلاحية المحاسب أو المالك مطلوبة'
                          : 'Accountant or Owner role required')),
                );
                return;
              }
              if (v && !settings.aiConsentAccepted) {
                notifier.setAiConsentAccepted(true);
              } else {
                notifier.setAiEnabled(v);
              }
            },
          ),
          if (settings.aiEnabled && settings.aiConsentAccepted) ...[
            SwitchListTile(
              secondary: const Icon(Icons.psychology_outlined),
              title: Text(isAr
                  ? 'التعلّم النمطي المحلي من قيودك'
                  : 'Local Pattern Matching from History'),
              subtitle: Text(isAr
                  ? 'يحلل أنماط دفتر اليومية داخل الذاكرة دون حفظ ملفات خارجية'
                  : 'Matches past journal patterns in local memory only'),
              value: settings.aiLearnFromHistory,
              onChanged: (v) {
                if (RolePermissions.canPost(
                    ref.read(activeUserProvider).role)) {
                  notifier.setAiLearnFromHistory(v);
                }
              },
            ),
            SwitchListTile(
              secondary: const Icon(Icons.lock_outline),
              title: Text(isAr
                  ? 'السماح بالترحيل المباشر من المقترحات'
                  : 'Allow Direct Posting from Suggestions'),
              subtitle: Text(isAr
                  ? 'عند الإيقاف تقتصر الميزة على الاقتراح والمعاينة فقط (أكثر أماناً)'
                  : 'When off, suggestions are read-only previews (safer)'),
              value: settings.aiAllowAutoPosting,
              onChanged: (v) {
                if (!RolePermissions.canManageUsers(
                    ref.read(activeUserProvider).role)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(isAr
                            ? 'صلاحية المالك مطلوبة لتغيير سياسة الترحيل'
                            : 'Owner permission required')),
                  );
                  return;
                }
                notifier.setAiAllowAutoPosting(v);
              },
            ),
            AiTrainingSettings(isAr: isAr),
            ListTile(
              leading: const Icon(Icons.speed_outlined),
              title: Text(isAr
                  ? 'حساسية التحليل وكشف الشذوذ'
                  : 'Analysis & Anomaly Sensitivity'),
              subtitle: Text(switch (settings.aiSensitivityLevel) {
                'conservative' => isAr
                    ? 'متحفظ (ثقة عالية 85%+، تنبيهات أقل)'
                    : 'Conservative (85%+ confidence)',
                'aggressive' => isAr
                    ? 'دقيق جداً (60%+، رصد مبكر للشذوذ)'
                    : 'Sensitive (60%+ early anomaly detection)',
                _ => isAr
                    ? 'متوازن (72%+، الموصى به)'
                    : 'Balanced (72%+ recommended)',
              }),
              onTap: () {
                if (!RolePermissions.canPost(ref.read(activeUserProvider).role))
                  return;
                showDialog<void>(
                  context: context,
                  builder: (ctx) => SimpleDialog(
                    title: Text(isAr
                        ? 'حساسية المعالجة الذكية'
                        : 'Smart Processing Sensitivity'),
                    children: [
                      for (final opt in [
                        (
                          'conservative',
                          isAr
                              ? 'متحفظ (ثقة عالية 85%+)'
                              : 'Conservative (85%+)'
                        ),
                        (
                          'balanced',
                          isAr
                              ? 'متوازن (72%+ الموصى به)'
                              : 'Balanced (72%+ recommended)'
                        ),
                        (
                          'aggressive',
                          isAr
                              ? 'دقيق جداً (60%+ رصد مبكر)'
                              : 'Sensitive (60%+ early)'
                        ),
                      ])
                        SimpleDialogOption(
                          onPressed: () {
                            notifier.setAiCustomization(
                                sensitivityLevel: opt.$1);
                            Navigator.pop(ctx);
                          },
                          child: Text(opt.$2),
                        ),
                    ],
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.category_outlined),
              title: Text(isAr ? 'قطاع النشاط التجاري' : 'Business Sector'),
              subtitle: Text(switch (settings.aiSector) {
                'retail' => isAr ? 'تجارة وتجزئة' : 'Retail & Trading',
                'services' =>
                  isAr ? 'خدمات واستشارات' : 'Services & Consulting',
                'contracting' =>
                  isAr ? 'مقاولات ومشاريع' : 'Contracting & Projects',
                _ => isAr ? 'نشاط عام' : 'General Business',
              }),
              onTap: () {
                if (!RolePermissions.canPost(ref.read(activeUserProvider).role))
                  return;
                showDialog<void>(
                  context: context,
                  builder: (ctx) => SimpleDialog(
                    title: Text(
                        isAr ? 'اختر قطاع النشاط' : 'Select Business Sector'),
                    children: [
                      for (final opt in [
                        ('general', isAr ? 'نشاط عام' : 'General Business'),
                        ('retail', isAr ? 'تجارة وتجزئة' : 'Retail & Trading'),
                        (
                          'services',
                          isAr ? 'خدمات واستشارات' : 'Services & Consulting'
                        ),
                        (
                          'contracting',
                          isAr ? 'مقاولات ومشاريع' : 'Contracting & Projects'
                        ),
                      ])
                        SimpleDialogOption(
                          onPressed: () {
                            notifier.setAiCustomization(sector: opt.$1);
                            Navigator.pop(ctx);
                          },
                          child: Text(opt.$2),
                        ),
                    ],
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.tune_outlined),
              title: Text(isAr
                  ? 'تفضيلات وتعليمات العمل للمعالجة الذكية'
                  : 'Custom Processing Preferences'),
              subtitle: Text(
                settings.aiCustomInstructions.isEmpty
                    ? (isAr
                        ? 'مثال: نعتمد بنكك كحساب افتراضي للرواتب والمصروفات'
                        : 'e.g., Use Bankak 1020 as default settlement rail')
                    : settings.aiCustomInstructions,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () async {
                if (!RolePermissions.canPost(ref.read(activeUserProvider).role))
                  return;
                final ctrl =
                    TextEditingController(text: settings.aiCustomInstructions);
                await showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(isAr
                        ? 'تخصيص تفضيلات المعالجة'
                        : 'Custom Processing Preferences'),
                    content: TextField(
                      controller: ctrl,
                      maxLength: AiUserProfile.maxInstructionsLen,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: isAr
                            ? 'اكتب قواعد عملك (مثل: ادفع الرواتب عبر بنكك، ركز على تحصيل الذمم...)'
                            : 'Enter business preferences (e.g., default to bank 1020...)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(isAr ? 'إلغاء' : 'Cancel')),
                      FilledButton(
                        onPressed: () {
                          notifier.setAiCustomization(
                              customInstructions: ctrl.text.trim());
                          Navigator.pop(ctx);
                        },
                        child: Text(isAr ? 'حفظ' : 'Save'),
                      ),
                    ],
                  ),
                );
                ctrl.dispose();
              },
            ),
            ListTile(
              leading: const Icon(Icons.rule_outlined),
              title: Text(isAr
                  ? 'ربط كلمات مفتاحية بحسابات محددة'
                  : 'Custom Keyword-to-Account Rules'),
              subtitle: Text(
                settings.aiCustomMappings.isEmpty
                    ? (isAr
                        ? 'مثال: شحن=5150, عمولة=4100'
                        : 'e.g., shipping=5150, commission=4100')
                    : settings.aiCustomMappings,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () async {
                if (!RolePermissions.canPost(ref.read(activeUserProvider).role))
                  return;
                final ctrl =
                    TextEditingController(text: settings.aiCustomMappings);
                await showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(
                        isAr ? 'قواعد الربط المخصصة' : 'Custom Keyword Rules'),
                    content: TextField(
                      controller: ctrl,
                      maxLength: AiUserProfile.maxMappingsLen,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: isAr
                            ? 'كلمة=رقم_الحساب، مثل: شحن=5150, دعاية=5150'
                            : 'keyword=account_code, e.g., shipping=5150',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(isAr ? 'إلغاء' : 'Cancel')),
                      FilledButton(
                        onPressed: () {
                          notifier.setAiCustomization(
                              customMappings: ctrl.text.trim());
                          Navigator.pop(ctx);
                        },
                        child: Text(isAr ? 'حفظ' : 'Save'),
                      ),
                    ],
                  ),
                );
                ctrl.dispose();
              },
            ),
            ListTile(
              leading: const Icon(Icons.restart_alt_outlined),
              title: Text(isAr
                  ? 'إعادة ضبط تخصيصات المعالجة الذكية'
                  : 'Reset Smart Processing Customizations'),
              onTap: () {
                if (!RolePermissions.canPost(ref.read(activeUserProvider).role))
                  return;
                notifier.resetAiCustomization();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(isAr
                          ? 'تمت إعادة الضبط بنجاح'
                          : 'Customizations reset')),
                );
              },
            ),
          ],
    ];
  }

  List<Widget> _buildBackup(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr) {
    final notifier = ref.read(settingsProvider.notifier);
    final companiesState = ref.watch(companiesProvider);
    return [
          ListTile(
            leading: const Icon(Icons.folder_open_outlined),
            title: Text(isAr
                ? 'استيراد ملف bayan_pro.json من الجهاز'
                : 'Pick bayan_pro.json file'),
            onTap: () => _pickAndImport(context, ref, isAr),
          ),
          ListTile(
            leading: const Icon(Icons.paste_outlined),
            title:
                Text(isAr ? 'لصق نص bayan_pro.json' : 'Paste bayan_pro.json'),
            onTap: () => _showImportDialog(context, ref, isAr),
          ),
          ListTile(
            leading: const Icon(Icons.share_outlined),
            title: Text(isAr
                ? 'مشاركة / تصدير نسخة احتياطية JSON'
                : 'Share / Export JSON Backup'),
            onTap: () async {
              if (!RolePermissions.canManageUsers(
                  ref.read(activeUserProvider).role)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(isAr
                          ? 'صلاحية المالك مطلوبة لتصدير النسخة الكاملة'
                          : 'Owner permission required')),
                );
                return;
              }
              final db = ref.read(databaseProvider);
              final map = await BayanProImporter.exportJsonMap(db);
              final jsonText = const JsonEncoder.withIndent('  ').convert(map);
              await Share.share(jsonText, subject: 'bayan_pro_backup.json');
            },
          ),
          ListTile(
            leading: const Icon(Icons.import_export_outlined),
            title: Text(isAr
                ? 'مركز التصدير والاستيراد (Excel / ZIP)'
                : 'Exports & Import Hub (Excel / ZIP)'),
            onTap: () => context.push('/exports-hub'),
          ),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: Text(isAr
                ? 'حفظ نسخة احتياطية مشفّرة الآن'
                : 'Save Encrypted Backup Now'),
            onTap: () async {
              final db = ref.read(databaseProvider);
              await SyncBackupService.triggerAutoBackupIfEnabled(
                db,
                companyId: companiesState.active.id,
                enabled: true,
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(isAr
                          ? 'تم حفظ النسخة المشفّرة'
                          : 'Encrypted backup saved')),
                );
              }
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.sync_lock_outlined),
            title: Text(
                isAr ? 'نسخ احتياطي تلقائي مشفّر' : 'Encrypted Auto-Backup'),
            subtitle: Text(isAr
                ? 'حفظ دوري تلقائي عند التغييرات'
                : 'Periodic automatic local backup'),
            value: settings.autoBackupEnabled,
            onChanged: (v) async {
              if (!RolePermissions.canManageUsers(
                  ref.read(activeUserProvider).role)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(isAr
                          ? 'صلاحية المالك مطلوبة لتعديل النسخ الاحتياطي'
                          : 'Owner permission required')),
                );
                return;
              }
              await notifier.setAutoBackup(v);
              if (v) {
                final db = ref.read(databaseProvider);
                await SyncBackupService.triggerAutoBackupIfEnabled(
                  db,
                  companyId: companiesState.active.id,
                  enabled: true,
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.enhanced_encryption_outlined),
            title: Text(isAr
                ? 'تصدير ومشاركة مزامنة مشفّرة (.bayanbak)'
                : 'Export & Share Encrypted Sync (.bayanbak)'),
            subtitle: Text(isAr
                ? 'مشفّر بـ PBKDF2 + HMAC لمزامنة الأجهزة والسحابة'
                : 'PBKDF2 + HMAC encrypted cross-device bundle'),
            onTap: () => _exportEncryptedSync(context, ref, isAr),
          ),
          ListTile(
            leading: const Icon(Icons.cloud_download_outlined),
            title: Text(isAr
                ? 'استعادة نسخة مزامنة مشفّرة (.bayanbak)'
                : 'Restore Encrypted Sync (.bayanbak)'),
            onTap: () => _importEncryptedSync(context, ref, isAr),
          ),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: Text(isAr
                ? 'دليل الاستخدام والاختصارات'
                : 'Help & Keyboard Shortcuts'),
            onTap: () => showHelpSheet(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.slideshow_outlined),
            title: Text(isAr ? 'عرض جولة الترحيب' : 'Show Welcome Tour'),
            onTap: () => context.push('/onboarding'),
          ),
    ];
  }

  List<Widget> _buildReset(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr) {
    final sem = BayanSemanticColors.of(context);
    return [
      ListTile(
        leading: Icon(Icons.restart_alt_outlined, color: sem.warning),
        title: Text(isAr ? 'بدء دفاتر جديدة (تصفير القيود)' : 'Start Fresh Books (Clear Entries)'),
        onTap: () => _confirmReset(context, ref, isAr, fullErase: false),
      ),
      ListTile(
        leading: Icon(Icons.delete_forever_outlined, color: sem.danger),
        title: Text(isAr ? 'مسح كافة البيانات (ضبط المصنع)' : 'Erase All Data (Factory Reset)'),
        onTap: () => _confirmReset(context, ref, isAr, fullErase: true),
      ),
    ];
  }

  List<Widget> _buildCompanyProfile(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr) {
    return [
    ListTile(
      leading: const Icon(Icons.business_outlined),
      title: Text(isAr ? 'بيانات المنشأة' : 'Company Profile'),
      subtitle: Text(settings.companyName.isEmpty ? (isAr ? 'غير محدد' : 'Not set') : '${settings.companyName} (${settings.companyTaxId})'),
      onTap: () => _showCompanyDialog(context, ref, settings, isAr),
    ),
    ];
  }

  List<Widget> _buildMainCompanies(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr) {
    final companiesState = ref.watch(companiesProvider);
    return [
      ListTile(
        leading: const Icon(Icons.domain_outlined),
        title: Text(isAr ? 'الشركة الرئيسية الحالية' : 'Current Main Company'),
        subtitle: Text(
          '${companiesState.active.name} (${companiesState.companies.length})',
        ),
        trailing: DropdownButton<String>(
          value: companiesState.companies
                  .any((company) => company.id == companiesState.active.id)
              ? companiesState.active.id
              : companiesState.companies.first.id,
          items: companiesState.companies
              .map((company) => DropdownMenuItem(
                    value: company.id,
                    child: Text(company.name),
                  ))
              .toList(),
          onChanged: (id) async {
            if (id == null || id == companiesState.active.id) return;
            await ref.read(companiesProvider.notifier).switchCompany(id);
            await _reloadAll(ref);
          },
        ),
      ),
      ListTile(
        leading: const Icon(Icons.add_business_outlined),
        title: Text(isAr ? 'إضافة شركة جديدة مستقلة' : 'Add New Isolated Company'),
        onTap: () => _showAddCompanyDialog(context, ref, isAr),
      ),
    ];
  }

  List<Widget> _buildSecurityTerms(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr) {
    return [
    ListTile(
      leading: Icon(settings.pinEnabled ? Icons.lock_outlined : Icons.lock_open_outlined),
      title: Text(isAr ? 'قفل التطبيق برمز PIN' : 'App PIN Lock'),
      subtitle: Text(settings.pinEnabled ? (isAr ? 'مفعّل' : 'Enabled') : (isAr ? 'معطّل' : 'Disabled')),
      onTap: () => _showPinDialog(context, ref, settings.pinEnabled, isAr),
    ),
    if (settings.pinEnabled) ListTile(leading: const Icon(Icons.phone_locked_outlined), title: Text(isAr ? 'قفل التطبيق الآن' : 'Lock App Now'), onTap: () => ref.read(settingsProvider.notifier).lockApp()),
    if (settings.pinEnabled) SwitchListTile(secondary: const Icon(Icons.fingerprint_outlined), title: Text(isAr ? 'فتح القفل بالبصمة / Face ID' : 'Biometric Unlock'), value: settings.biometricEnabled, onChanged: (v) => _changeBiometricSetting(context, ref, v)),
    ListTile(leading: const Icon(Icons.gavel_outlined), title: Text(isAr ? 'شروط الاستخدام والخصوصية' : 'Terms of Use & Privacy'), onTap: () => showTermsDialog(context, isAr)),
    ];
  }

  List<Widget> _widgetsFor(BuildContext context, WidgetRef ref, SettingsState settings, bool isAr, String id) {
    switch (id) {
      case 'appearance': return _buildAppearance(context, ref, settings, isAr);
      case 'security': return _buildSecurity(context, ref, settings, isAr);
      case 'companies': return _buildCompanies(context, ref, settings, isAr);
      case 'language': return _buildLanguage(context, ref, settings, isAr);
      case 'calculator': return _buildCalculator(context, ref, settings, isAr);
      case 'companyProfile': return _buildCompanyProfile(context, ref, settings, isAr);
      case 'mainCompanies': return _buildMainCompanies(context, ref, settings, isAr);
      case 'securityTerms': return _buildSecurityTerms(context, ref, settings, isAr);
      case 'smart': return _buildSmart(context, ref, settings, isAr);
      case 'backup': return _buildBackup(context, ref, settings, isAr);
      case 'reset': return _buildReset(context, ref, settings, isAr);
      default: return const [];
    }
  }

  Future<void> _showCompanyDialog(
    BuildContext context,
    WidgetRef ref,
    SettingsState s,
    bool isAr,
  ) async {
    if (!RolePermissions.canManageUsers(ref.read(activeUserProvider).role)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(isAr
                ? 'صلاحية المالك مطلوبة لتعديل هذا الإعداد'
                : 'Owner permission required')),
      );
      return;
    }
    final nameCtrl = TextEditingController(text: s.companyName);
    final taxCtrl = TextEditingController(text: s.companyTaxId);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'بيانات المنشأة' : 'Company Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                  labelText: isAr ? 'اسم المنشأة' : 'Company Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: taxCtrl,
              decoration:
                  InputDecoration(labelText: isAr ? 'الرقم الضريبي' : 'Tax ID'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final res =
                          await FilePicker.pickFiles(type: FileType.image);
                      final path = res.isEmpty ? null : res.first.path;
                      if (path != null && path.isNotEmpty) {
                        await ref
                            .read(settingsProvider.notifier)
                            .setCompanyLogo(path);
                      }
                    },
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: Text(isAr ? 'شعار الشركة للفواتير' : 'Company Logo'),
                  ),
                ),
                if (ref.read(settingsProvider).companyLogoPath.isNotEmpty)
                  IconButton(
                    tooltip: isAr ? 'إزالة الشعار' : 'Clear Logo',
                    icon: const Icon(Icons.clear_outlined),
                    onPressed: () =>
                        ref.read(settingsProvider.notifier).setCompanyLogo(''),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(isAr ? 'إلغاء' : 'Cancel')),
          FilledButton(
            onPressed: () async {
              await ref.read(settingsProvider.notifier).setCompany(
                    nameCtrl.text.trim(),
                    taxCtrl.text.trim(),
                  );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(isAr ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    taxCtrl.dispose();
  }

  Future<void> _showPinDialog(
    BuildContext context,
    WidgetRef ref,
    bool currentlyEnabled,
    bool isAr,
  ) async {
    if (!RolePermissions.canManageUsers(ref.read(activeUserProvider).role)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(isAr
                ? 'صلاحية المالك مطلوبة لتعديل هذا الإعداد'
                : 'Owner permission required')),
      );
      return;
    }
    final oldPinCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    String err = '';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text(isAr ? 'إعداد رمز PIN' : 'Configure PIN Lock'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (currentlyEnabled) ...[
                TextField(
                  controller: oldPinCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: isAr ? 'الرمز الحالي *' : 'Current PIN *',
                  ),
                ),
                const SizedBox(height: 8),
              ],
              TextField(
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText:
                      isAr ? 'رمز جديد (4-6 أرقام)' : 'New PIN (4-6 digits)',
                  errorText: err.isEmpty ? null : err,
                ),
              ),
            ],
          ),
          actions: [
            if (currentlyEnabled)
              TextButton(
                onPressed: () async {
                  final stored = ref.read(settingsProvider).pinCode;
                  if (!BackupCrypto.verifyPin(oldPinCtrl.text.trim(), stored)) {
                    setSt(() => err = isAr
                        ? 'الرمز الحالي غير صحيح'
                        : 'Incorrect current PIN');
                    return;
                  }
                  await ref.read(settingsProvider.notifier).setPin(null);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(isAr ? 'إلغاء القفل' : 'Disable PIN'),
              ),
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isAr ? 'إلغاء' : 'Cancel')),
            FilledButton(
              onPressed: () async {
                if (currentlyEnabled) {
                  final stored = ref.read(settingsProvider).pinCode;
                  if (!BackupCrypto.verifyPin(oldPinCtrl.text.trim(), stored)) {
                    setSt(() => err = isAr
                        ? 'الرمز الحالي غير صحيح'
                        : 'Incorrect current PIN');
                    return;
                  }
                }
                final p = pinCtrl.text.trim();
                if (p.length < 4) {
                  setSt(() => err = isAr
                      ? 'يجب أن يكون 4 أرقام على الأقل'
                      : 'At least 4 digits');
                  return;
                }
                await ref.read(settingsProvider.notifier).setPin(p);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(isAr ? 'حفظ' : 'Save'),
            ),
          ],
        ),
      ),
    );
    oldPinCtrl.clear();
    pinCtrl.clear();
    oldPinCtrl.dispose();
    pinCtrl.dispose();
  }

  Future<void> _pickAndImport(
    BuildContext context,
    WidgetRef ref,
    bool isAr,
  ) async {
    if (!RolePermissions.canManageUsers(ref.read(activeUserProvider).role)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(isAr
                ? 'صلاحية المالك مطلوبة للاستيراد'
                : 'Owner permission required to import')),
      );
      return;
    }
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result.isEmpty || result.single.path == null) return;
      final content = await File(result.single.path!).readAsString();
      final db = ref.read(databaseProvider);
      final summary = await BayanProImporter.importJsonString(db, content);
      await _reloadAll(ref);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تم الاستيراد: ${summary.entries} قيد، ${summary.debts} ذمة'
                  : 'Imported ${summary.entries} entries, ${summary.debts} debts',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    }
  }

  Future<void> _reloadAll(WidgetRef ref) async {
    await ref.read(settingsProvider.notifier).reload();
    await ref.read(booksProvider.notifier).reload();
    await ref.read(tapeProvider.notifier).reload();
    await ref.read(partiesProvider.notifier).reload();
    await ref.read(debtsProvider.notifier).reload();
    await ref.read(inventoryItemsProvider.notifier).reload();
    await ref.read(vouchersProvider.notifier).reload();
    await ref.read(invoicesProvider.notifier).reload();
    await ref.read(bankNoticesProvider.notifier).reload();
    await ref.read(usersProvider.notifier).reload();
    await ref.read(auditLogsProvider.notifier).reload();
    await ref.read(fiscalPeriodsProvider.notifier).reload();
    await ref.read(bankStatementProvider.notifier).reload();
    await ref.read(taxReturnsProvider.notifier).reload();
    await ref.read(receiptsProvider.notifier).reload();
    await ref.read(fixedAssetsProvider.notifier).reload();
    await ref.read(budgetsProvider.notifier).reload();
    await ref.read(recurringEntriesProvider.notifier).reload();
    await ref.read(employeesProvider.notifier).reload();
    await ref.read(payrollRunsProvider.notifier).reload();
    ref.invalidate(calculatorProvider);
    ref.invalidate(fxRatesProvider);
  }

  Future<void> _showImportDialog(
    BuildContext context,
    WidgetRef ref,
    bool isAr,
  ) async {
    if (!RolePermissions.canManageUsers(ref.read(activeUserProvider).role)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(isAr
                ? 'صلاحية المالك مطلوبة للاستيراد'
                : 'Owner permission required to import')),
      );
      return;
    }
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'استيراد bayan_pro.json' : 'Import bayan_pro.json'),
        content: TextField(
          controller: ctrl,
          maxLines: 6,
          decoration: InputDecoration(
            hintText: isAr
                ? 'الصق محتوى ملف bayan_pro.json هنا'
                : 'Paste bayan_pro.json content',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                final db = ref.read(databaseProvider);
                final summary =
                    await BayanProImporter.importJsonString(db, ctrl.text);
                await _reloadAll(ref);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isAr
                            ? 'تم الاستيراد: ${summary.entries} قيد، ${summary.debts} ذمة'
                            : 'Imported ${summary.entries} entries, ${summary.debts} debts',
                      ),
                    ),
                  );
                }
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
                }
              }
            },
            child: Text(isAr ? 'استيراد' : 'Import'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Future<void> _confirmReset(
    BuildContext context,
    WidgetRef ref,
    bool isAr, {
    required bool fullErase,
  }) async {
    final actor = ref.read(activeUserProvider);
    if (!RolePermissions.canManageUsers(actor.role)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isAr
              ? 'صلاحية المالك مطلوبة لإعادة تعيين البيانات'
              : 'Owner permission required to reset data'),
        ),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          fullErase
              ? (isAr ? 'مسح كافة البيانات؟' : 'Erase All Data?')
              : (isAr ? 'بدء دفاتر جديدة؟' : 'Start Fresh Books?'),
        ),
        content: Text(
          fullErase
              ? (isAr
                  ? 'سيتم حذف جميع القيود والذمم والفواتير والإيصالات والإعدادات نهائياً.'
                  : 'This permanently deletes all entries, debts, invoices, receipts, and settings.')
              : (isAr
                  ? 'سيتم حذف جميع قيود اليومية وإعادة دليل الحسابات الافتراضي.'
                  : 'This deletes all journal entries and restores the default chart of accounts.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isAr ? 'تأكيد' : 'Confirm'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final db = ref.read(databaseProvider);
    if (fullErase) {
      await db.eraseAllData();
    } else {
      await db.freshBooks();
    }
    await _reloadAll(ref);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isAr ? 'تمت إعادة التعيين بنجاح' : 'Reset completed'),
        ),
      );
    }
  }

  Future<void> _showAddCompanyDialog(
    BuildContext context,
    WidgetRef ref,
    bool isAr,
  ) async {
    if (!RolePermissions.canManageUsers(ref.read(activeUserProvider).role)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(isAr
                ? 'صلاحية المالك مطلوبة لإضافة شركة'
                : 'Owner permission required')),
      );
      return;
    }
    final nameCtrl = TextEditingController();
    final taxCtrl = TextEditingController();
    var currency = 'SAR';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text(isAr ? 'إضافة شركة جديدة' : 'Add New Company'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                    labelText: isAr ? 'اسم الشركة' : 'Company Name'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: taxCtrl,
                decoration: InputDecoration(
                    labelText:
                        isAr ? 'الرقم الضريبي (اختياري)' : 'Tax ID (optional)'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: currency,
                decoration: InputDecoration(
                    labelText: isAr ? 'العملة الأساسية' : 'Base Currency'),
                items: const ['SAR', 'SDG', 'USD', 'AED', 'EGP']
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setSt(() => currency = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(isAr ? 'إلغاء' : 'Cancel')),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                await ref.read(companiesProvider.notifier).addCompany(
                      name: name,
                      taxId: taxCtrl.text.trim(),
                      currency: currency,
                    );
                await ref
                    .read(settingsProvider.notifier)
                    .setCompany(name, taxCtrl.text.trim());
                await ref.read(settingsProvider.notifier).setCurrency(currency);
                await _reloadAll(ref);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(isAr ? 'إنشاء وتبديل' : 'Create & Switch'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    taxCtrl.dispose();
  }

  Future<String?> _askPassphrase(BuildContext context, bool isAr,
      {required String title}) async {
    final ctrl = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: InputDecoration(
            labelText: isAr ? 'كلمة مرور التشفير' : 'Encryption Passphrase',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(isAr ? 'إلغاء' : 'Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(isAr ? 'متابعة' : 'Continue'),
          ),
        ],
      ),
    );
    ctrl.clear();
    ctrl.dispose();
    if (res == null || res.isEmpty) return null;
    return res;
  }

  Future<void> _exportEncryptedSync(
      BuildContext context, WidgetRef ref, bool isAr) async {
    final pass = await _askPassphrase(
      context,
      isAr,
      title: isAr ? 'تشفير نسخة المزامنة' : 'Encrypt Sync Bundle',
    );
    if (pass == null) return;
    if (pass.length < 6) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(isAr
                  ? 'كلمة مرور التشفير يجب أن تكون 6 أحرف على الأقل'
                  : 'Passphrase must be at least 6 characters')),
        );
      }
      return;
    }
    try {
      final db = ref.read(databaseProvider);
      final map = await BayanProImporter.exportJsonMap(db);
      final companyId = ref.read(companiesProvider).active.id;
      await SyncBackupService.shareEncryptedSync(
        companyId: companyId,
        plainJson: jsonEncode(map),
        password: pass,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Sync export failed: $e')));
      }
    }
  }

  Future<void> _importEncryptedSync(
      BuildContext context, WidgetRef ref, bool isAr) async {
    if (!RolePermissions.canManageUsers(ref.read(activeUserProvider).role)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(isAr
                ? 'صلاحية المالك مطلوبة للاستيراد'
                : 'Owner permission required to import')),
      );
      return;
    }
    try {
      final res = await FilePicker.pickFiles(type: FileType.any);
      if (res.isEmpty || res.first.path == null) return;
      final content = await File(res.first.path!).readAsString();
      if (!context.mounted) return;
      final pass = await _askPassphrase(
        context,
        isAr,
        title: isAr ? 'فك تشفير نسخة المزامنة' : 'Decrypt Sync Bundle',
      );
      if (pass == null) return;
      final plainJson = SyncBackupService.decryptSyncPayload(content, pass);
      final db = ref.read(databaseProvider);
      final summary = await BayanProImporter.importJsonString(db, plainJson);
      await _reloadAll(ref);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr
                  ? 'تمت استعادة المزامنة: ${summary.entries} قيد، ${summary.debts} ذمة'
                  : 'Sync restored: ${summary.entries} entries, ${summary.debts} debts',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(isAr
                  ? 'فشل فك التشفير أو الاستيراد: $e'
                  : 'Decrypt/import failed: $e')),
        );
      }
    }
  }
}

class _SettingsSectionPage extends ConsumerWidget {
  const _SettingsSectionPage({required this.category});
  final _SettingsCategory category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final content = SettingsScreen()._widgetsFor(context, ref, settings, isAr, category.id);
    return Scaffold(
      appBar: AppBar(title: Text(isAr ? category.titleAr : category.titleEn)),
      body: ListView(padding: const EdgeInsets.only(bottom: 28), children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Row(children: [Icon(category.icon, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 10), Expanded(child: Text(isAr ? 'إعدادات ${category.titleAr}' : '${category.titleEn} settings', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)))])),
        const Divider(height: 20),
        ...content,
      ]),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.isAr, required this.onTap});
  final _SettingsCategory category;
  final bool isAr;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
      CircleAvatar(child: Icon(category.icon)),
      const SizedBox(width: 14),
      Expanded(child: Text(isAr ? category.titleAr : category.titleEn, style: const TextStyle(fontWeight: FontWeight.w600))),
      const Icon(Icons.chevron_right_outlined),
    ]))),
  );
}

class _SettingsCategory {
  const _SettingsCategory(this.id, this.icon, this.titleAr, this.titleEn);
  final String id;
  final IconData icon;
  final String titleAr;
  final String titleEn;
}
