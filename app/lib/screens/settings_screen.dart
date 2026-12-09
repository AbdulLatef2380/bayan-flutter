import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../data/bayan_pro_importer.dart';
import '../providers/app_providers.dart';
import '../screens/security_and_terms_screen.dart';
import '../screens/command_palette_and_help.dart';
import '../services/import_backup_service.dart';
import '../services/app_icon_service.dart';
import '../theme/bayan_theme.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final isAr = settings.isAr;

    Widget sectionHeader(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(isAr ? 'الإعدادات والتخصيص' : 'Settings & Customization')),
      body: ListView(
        children: [
          sectionHeader(isAr ? 'المظهر والأيقونة' : 'Appearance & App Icon'),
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
                        SnackBar(content: Text(isAr ? 'تعذّر حفظ المظهر' : 'Could not save theme')),
                      );
                    }
                  },
                );
              }).toList(),
            ),
          ),
          SwitchListTile(
            title: Text(isAr ? 'تتبع مظهر النظام تلقائياً' : 'Auto Light/Dark Theme'),
            value: settings.themeAuto,
            onChanged: (value) async {
              final saved = await notifier.setThemeAuto(value);
              if (!saved && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(isAr ? 'تعذّر حفظ إعداد المظهر التلقائي' : 'Could not save auto-theme setting')),
                );
              }
            },
          ),
          ListTile(
            title: Text(isAr ? 'حجم الخط' : 'Font Size'),
            trailing: DropdownButton<String>(
              value: settings.fontScale,
              items: [
                DropdownMenuItem(value: 'compact', child: Text(isAr ? 'مضغوط' : 'Compact')),
                DropdownMenuItem(value: 'normal', child: Text(isAr ? 'عادي' : 'Normal')),
                DropdownMenuItem(value: 'large', child: Text(isAr ? 'كبير' : 'Large')),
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
                Text(isAr ? 'أيقونة التطبيق (Android)' : 'App Launcher Icon (Android)'),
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
                              ? Theme.of(context).colorScheme.primary.withOpacity(0.12)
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
                                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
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
          const Divider(),
          sectionHeader(isAr ? 'اللغة والتنسيق' : 'Language & Formatting'),
          SwitchListTile(
            title: Text(isAr ? 'اللغة العربية' : 'Arabic Language'),
            subtitle: Text(isAr ? 'العربية' : 'English'),
            value: settings.isAr,
            onChanged: (_) => notifier.toggleLang(),
          ),
          ListTile(
            title: Text(isAr ? 'اتجاه الواجهة' : 'Layout Direction'),
            trailing: DropdownButton<String>(
              value: settings.dirMode,
              items: [
                DropdownMenuItem(value: 'auto', child: Text(isAr ? 'تلقائي' : 'Auto')),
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
              value: settings.datefmt,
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
          const Divider(),
          sectionHeader(isAr ? 'الحاسبة والمحاسبة' : 'Calculator & Accounting'),
          ListTile(
            title: Text(isAr ? 'العملة الافتراضية' : 'Default Currency'),
            trailing: DropdownButton<String>(
              value: settings.cur,
              items: ['SAR', 'SDG', 'EGP', 'USD', 'EUR', 'AED', 'KWD', 'QAR', 'GBP']
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) notifier.setCurrency(v);
              },
            ),
          ),
          ListTile(
            title: Text(isAr ? 'دقة الحاسبة (الخانات)' : 'Precision (digits)'),
            trailing: DropdownButton<int>(
              value: settings.prec,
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
              value: settings.angle,
              items: ['DEG', 'RAD']
                  .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                  .toList(),
              onChanged: (v) {
                if (v != null && v != settings.angle) notifier.toggleAngle();
              },
            ),
          ),
          ListTile(
            title: Text(isAr ? 'نسبة الضريبة الافتراضية %' : 'Default VAT / Tax %'),
            trailing: DropdownButton<double>(
              value: [0.0, 5.0, 10.0, 15.0, 17.5, 20.0].contains(settings.taxRate)
                  ? settings.taxRate
                  : 15.0,
              items: [0.0, 5.0, 10.0, 15.0, 17.5, 20.0]
                  .map((r) => DropdownMenuItem(value: r, child: Text('$r%')))
                  .toList(),
              onChanged: (v) {
                if (v != null) notifier.setTaxRate(v);
              },
            ),
          ),
          ListTile(
            title: Text(isAr ? 'بداية السنة المالية (الشهر)' : 'Fiscal Year Start Month'),
            trailing: DropdownButton<int>(
              value: settings.fiscalMonth,
              items: List.generate(
                12,
                (i) => DropdownMenuItem(value: i + 1, child: Text('${i + 1}')),
              ),
              onChanged: (v) {
                if (v != null) notifier.setFiscalMonth(v);
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.business_outlined),
            title: Text(isAr ? 'بيانات المنشأة' : 'Company Profile'),
            subtitle: Text(
              settings.companyName.isEmpty
                  ? (isAr ? 'غير محدد' : 'Not set')
                  : '${settings.companyName} (${settings.companyTaxId})',
            ),
            onTap: () => _showCompanyDialog(context, ref, settings, isAr),
          ),
          const Divider(),
          sectionHeader(isAr ? 'الأمان وشروط الاستخدام' : 'Security & Terms'),
          ListTile(
            leading: Icon(settings.pinEnabled ? Icons.lock : Icons.lock_open),
            title: Text(isAr ? 'قفل التطبيق برمز PIN' : 'App PIN Lock'),
            subtitle: Text(
              settings.pinEnabled
                  ? (isAr ? 'مفعّل' : 'Enabled')
                  : (isAr ? 'معطّل' : 'Disabled'),
            ),
            onTap: () => _showPinDialog(context, ref, settings.pinEnabled, isAr),
          ),
          if (settings.pinEnabled)
            ListTile(
              leading: const Icon(Icons.phone_locked),
              title: Text(isAr ? 'قفل التطبيق الآن' : 'Lock App Now'),
              onTap: () => notifier.lockApp(),
            ),
          ListTile(
            leading: const Icon(Icons.gavel_outlined),
            title: Text(isAr ? 'شروط الاستخدام والخصوصية' : 'Terms of Use & Privacy'),
            onTap: () => showTermsDialog(context, isAr),
          ),
          const Divider(),
          sectionHeader(isAr ? 'النسخ الاحتياطي والترحيل' : 'Backup & Migration'),
          ListTile(
            leading: const Icon(Icons.folder_open),
            title: Text(isAr ? 'استيراد ملف bayan_pro.json من الجهاز' : 'Pick bayan_pro.json file'),
            onTap: () => _pickAndImport(context, ref, isAr),
          ),
          ListTile(
            leading: const Icon(Icons.paste),
            title: Text(isAr ? 'لصق نص bayan_pro.json' : 'Paste bayan_pro.json'),
            onTap: () => _showImportDialog(context, ref, isAr),
          ),
          ListTile(
            leading: const Icon(Icons.share),
            title: Text(isAr ? 'مشاركة / تصدير نسخة احتياطية JSON' : 'Share / Export JSON Backup'),
            onTap: () async {
              final db = ref.read(databaseProvider);
              final map = await BayanProImporter.exportJsonMap(db);
              final jsonText = const JsonEncoder.withIndent('  ').convert(map);
              await Share.share(jsonText, subject: 'bayan_pro_backup.json');
            },
          ),
          ListTile(
            leading: const Icon(Icons.import_export),
            title: Text(isAr ? 'مركز التصدير والاستيراد (Excel / ZIP)' : 'Exports & Import Hub (Excel / ZIP)'),
            onTap: () => context.push('/exports-hub'),
          ),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: Text(isAr ? 'حفظ نسخة احتياطية تلقائية الآن' : 'Save Auto-Backup Now'),
            onTap: () async {
              final db = ref.read(databaseProvider);
              await BayanImportBackupService.saveAutoBackup(db);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(isAr ? 'تم حفظ النسخة التلقائية' : 'Auto-backup saved')),
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: Text(isAr ? 'دليل الاستخدام والاختصارات' : 'Help & Keyboard Shortcuts'),
            onTap: () => showHelpSheet(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.slideshow_outlined),
            title: Text(isAr ? 'عرض جولة الترحيب' : 'Show Welcome Tour'),
            onTap: () => context.push('/onboarding'),
          ),
          const Divider(),
          sectionHeader(isAr ? 'إعادة التعيين' : 'Reset Data'),
          ListTile(
            leading: const Icon(Icons.restart_alt, color: Colors.orange),
            title: Text(isAr ? 'بدء دفاتر جديدة (تصفير القيود)' : 'Start Fresh Books (Clear Entries)'),
            onTap: () => _confirmReset(context, ref, isAr, fullErase: false),
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever_outlined, color: Colors.red),
            title: Text(isAr ? 'مسح كافة البيانات (ضبط المصنع)' : 'Erase All Data (Factory Reset)'),
            onTap: () => _confirmReset(context, ref, isAr, fullErase: true),
          ),
        ],
      ),
    );
  }

  Future<void> _showCompanyDialog(
    BuildContext context,
    WidgetRef ref,
    SettingsState s,
    bool isAr,
  ) async {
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
              decoration: InputDecoration(labelText: isAr ? 'اسم المنشأة' : 'Company Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: taxCtrl,
              decoration: InputDecoration(labelText: isAr ? 'الرقم الضريبي' : 'Tax ID'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isAr ? 'إلغاء' : 'Cancel')),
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
    final pinCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'إعداد رمز PIN' : 'Configure PIN Lock'),
        content: TextField(
          controller: pinCtrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: InputDecoration(
            labelText: isAr ? 'رمز جديد (4-6 أرقام)' : 'New PIN (4-6 digits)',
          ),
        ),
        actions: [
          if (currentlyEnabled)
            TextButton(
              onPressed: () async {
                await ref.read(settingsProvider.notifier).setPin(null);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(isAr ? 'إلغاء القفل' : 'Disable PIN'),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isAr ? 'إلغاء' : 'Cancel')),
          FilledButton(
            onPressed: () async {
              final p = pinCtrl.text.trim();
              if (p.length < 4) return;
              await ref.read(settingsProvider.notifier).setPin(p);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(isAr ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    );
    pinCtrl.dispose();
  }

  Future<void> _pickAndImport(
    BuildContext context,
    WidgetRef ref,
    bool isAr,
  ) async {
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
    await ref.read(debtsProvider.notifier).reload();
    await ref.read(invoicesProvider.notifier).reload();
    await ref.read(bankNoticesProvider.notifier).reload();
  }

  Future<void> _showImportDialog(
    BuildContext context,
    WidgetRef ref,
    bool isAr,
  ) async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'استيراد bayan_pro.json' : 'Import bayan_pro.json'),
        content: TextField(
          controller: ctrl,
          maxLines: 6,
          decoration: InputDecoration(
            hintText: isAr ? 'الصق محتوى ملف bayan_pro.json هنا' : 'Paste bayan_pro.json content',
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
                final summary = await BayanProImporter.importJsonString(db, ctrl.text);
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
}
