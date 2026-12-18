import 'dart:async';

import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';

class PinLockScreen extends ConsumerStatefulWidget {
  const PinLockScreen({super.key});

  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends ConsumerState<PinLockScreen> with WidgetsBindingObserver {
  final _pinCtrl = TextEditingController();
  final _auth = LocalAuthentication();
  String _err = '';
  bool _authInProgress = false;
  bool _automaticAttempted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(settingsProvider).biometricEnabled) {
        unawaited(_tryBiometric(automatic: true));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      // Allow a fresh automatic attempt after returning from another app.
      if (!_authInProgress) _automaticAttempted = false;
    } else if (state == AppLifecycleState.resumed &&
        !_authInProgress &&
        !_automaticAttempted &&
        mounted &&
        ref.read(settingsProvider).biometricEnabled) {
      unawaited(_tryBiometric(automatic: true));
    }
  }

  Future<void> _tryBiometric({bool automatic = false}) async {
    if (!mounted || _authInProgress) return;
    if (automatic) {
      if (_automaticAttempted) return;
      _automaticAttempted = true;
    }
    _authInProgress = true;
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) {
        if (mounted && !automatic) {
          setState(() => _err = ref.read(settingsProvider).isAr
              ? 'المقاييس الحيوية غير متاحة على هذا الجهاز'
              : 'Biometrics are not available on this device');
        }
        return;
      }
      final isAr = ref.read(settingsProvider).isAr;
      final ok = await _auth.authenticate(
        localizedReason: isAr ? 'فتح قفل بيان برو بالبصمة' : 'Unlock Bayan Pro with biometrics',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
          useErrorDialogs: true,
          sensitiveTransaction: true,
        ),
      );
      if (ok && mounted) {
        await ref.read(settingsProvider.notifier).resetPinFailures();
        ref.read(settingsProvider.notifier).unlock();
        return;
      }
      if (mounted && !automatic) {
        setState(() => _err = isAr
            ? 'لم تنجح المصادقة. يمكنك استخدام رمز PIN.'
            : 'Authentication failed. You can use your PIN.');
      }
    } catch (_) {
      // Keep PIN available when the platform cancels or interrupts the prompt.
      if (mounted && !automatic) {
        final isAr = ref.read(settingsProvider).isAr;
        setState(() => _err = isAr
            ? 'تعذّر تشغيل المقاييس الحيوية. استخدم رمز PIN.'
            : 'Biometric prompt unavailable. Use your PIN.');
      }
    } finally {
      _authInProgress = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final settings = ref.read(settingsProvider);
    final now = DateTime.now();
    final lockUntil = settings.pinLockoutUntil;
    if (lockUntil != null && now.isBefore(lockUntil)) {
      final secs = lockUntil.difference(now).inSeconds + 1;
      setState(() => _err = settings.isAr
          ? 'محاولات كثيرة — انتظر $secs ثانية'
          : 'Too many attempts — wait ${secs}s');
      return;
    }
    final entered = _pinCtrl.text.trim();
    if (BackupCrypto.verifyPin(entered, settings.pinCode)) {
      await ref.read(settingsProvider.notifier).resetPinFailures();
      if (!settings.pinCode.startsWith('PIN_V1:')) {
        await ref.read(settingsProvider.notifier).setPin(entered);
      }
      if (mounted) ref.read(settingsProvider.notifier).unlock();
    } else {
      await ref.read(settingsProvider.notifier).recordPinFailure();
      if (!mounted) return;
      final updated = ref.read(settingsProvider);
      if (updated.pinLockoutUntil != null && DateTime.now().isBefore(updated.pinLockoutUntil!)) {
        setState(() => _err = settings.isAr
            ? 'تم قفل الإدخال 30 ثانية لكثرة المحاولات'
            : 'Locked for 30s after 5 failed attempts');
      } else {
        final left = 5 - updated.pinFailedAttempts;
        setState(() => _err = settings.isAr
            ? 'رمز المرور غير صحيح ($left محاولات متبقية)'
            : 'Incorrect PIN ($left attempts left)');
      }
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
                  if (ref.watch(settingsProvider).biometricEnabled) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _authInProgress ? null : () => _tryBiometric(),
                        icon: const Icon(Icons.fingerprint_outlined),
                        label: Text(isAr ? 'الفتح بالبصمة / Face ID' : 'Unlock with Biometrics'),
                      ),
                    ),
                  ],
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
