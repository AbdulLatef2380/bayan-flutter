import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';

class PinLockScreen extends ConsumerStatefulWidget {
  const PinLockScreen({super.key});

  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends ConsumerState<PinLockScreen> {
  final _pinCtrl = TextEditingController();
  String _err = '';

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  void _verify() {
    final settings = ref.read(settingsProvider);
    if (_pinCtrl.text.trim() == settings.pinCode) {
      ref.read(settingsProvider.notifier).unlock();
    } else {
      setState(() => _err = settings.isAr ? 'رمز المرور غير صحيح' : 'Incorrect PIN');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(settingsProvider).isAr;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 56,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isAr ? 'بيان برو مقفل' : 'Bayan Pro Locked',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isAr ? 'أدخل رمز الحماية (PIN) للمتابعة' : 'Enter your PIN to continue',
                    style: const TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _pinCtrl,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      labelText: isAr ? 'رمز الحماية' : 'PIN Code',
                      errorText: _err.isEmpty ? null : _err,
                    ),
                    onSubmitted: (_) => _verify(),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _verify,
                      child: Text(isAr ? 'فتح القفل' : 'Unlock'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showTermsDialog(BuildContext context, bool isAr) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(isAr ? 'شروط الاستخدام والخصوصية' : 'Terms of Use & Privacy'),
      content: SingleChildScrollView(
        child: Text(
          isAr
              ? '1. الخصوصية التامة: جميع بياناتك المحاسبية والفواتير وإشعارات البنوك تُحفظ محلياً على جهازك داخل قاعدة بيانات SQLite ولا يتم إرسالها إلى أي خادم خارجي.\n\n'
                  '2. المسؤولية المهنية: يُقدّم التطبيق حسابات وتقارير مساعدة؛ يتحمل المستخدم مسؤولية مراجعة الإقرارات الضريبية والزكوية والقيود الرسمية.\n\n'
                  '3. النسخ الاحتياطي: يُنصح بتصدير نسخة احتياطية JSON دورياً من الإعدادات للحفاظ على بياناتك.'
              : '1. Local Privacy: All accounting books, invoices, and bank notices are stored 100% locally in SQLite on your device with zero cloud tracking.\n\n'
                  '2. Professional Responsibility: Calculations and suggestions are provided as decision aids; users remain responsible for official tax and accounting filings.\n\n'
                  '3. Backups: Export a JSON backup periodically from Settings to safeguard your records.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(isAr ? 'إغلاق' : 'Close'),
        ),
      ],
    ),
  );
}
