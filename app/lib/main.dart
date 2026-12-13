import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/app_providers.dart';
import 'router/app_router.dart';
import 'screens/security_and_terms_screen.dart';
import 'theme/bayan_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Global stability & crash-resilience hooks
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    return true;
  };
  ErrorWidget.builder = (details) {
    return Material(
      color: const Color(0xFFF6F7FB),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            margin: const EdgeInsets.all(24),
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.shield_outlined, size: 44, color: Color(0xFFD97706)),
                  const SizedBox(height: 12),
                  const Text(
                    'تعذّر عرض هذه الشاشة مؤقتاً',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    kDebugMode
                        ? details.exceptionAsString()
                        : 'بياناتك المحاسبية محفوظة بأمان. ارجع للخلف أو أعد فتح الشاشة للمتابعة.\nYour accounting data is safe. Navigate back or reopen this screen.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  };

  runApp(const ProviderScope(child: BayanProApp()));
}

class BayanProApp extends ConsumerStatefulWidget {
  const BayanProApp({super.key});

  @override
  ConsumerState<BayanProApp> createState() => _BayanProAppState();
}

class _BayanProAppState extends ConsumerState<BayanProApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      final st = ref.read(settingsProvider);
      if (st.pinEnabled && st.unlocked) {
        ref.read(settingsProvider.notifier).lockApp();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final router = ref.watch(appRouterProvider);
    final preset = BayanTheme.presetById(settings.themeId);

    return MaterialApp.router(
      title: 'Bayan Pro | بيان برو',
      debugShowCheckedModeBanner: false,
      theme: preset.brightness == Brightness.light ? BayanTheme.fromPreset(preset) : BayanTheme.light(),
      darkTheme: preset.brightness == Brightness.dark
          ? BayanTheme.fromPreset(preset)
          : BayanTheme.dark(),
      themeAnimationDuration: const Duration(milliseconds: 300),
      scrollBehavior: const _BayanScrollBehavior(),
      themeMode: settings.themeAuto
          ? ThemeMode.system
          : (preset.brightness == Brightness.light ? ThemeMode.light : ThemeMode.dark),
      locale: Locale(settings.lang),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (ctx, child) {
        final mq = MediaQuery.of(ctx);
        final scaled = MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(settings.textScaleFactor),
          ),
          child: child ?? const SizedBox.shrink(),
        );

        final directed = settings.dirMode == 'auto'
            ? scaled
            : Directionality(
                textDirection: settings.dirMode == 'rtl'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: scaled,
              );

        if (settings.pinEnabled && !settings.unlocked) {
          return const PinLockScreen();
        }
        return directed;
      },
    );
  }
}

/// Lets mouse / trackpad / stylus drag scrollables (desktop & web) like touch.
class _BayanScrollBehavior extends MaterialScrollBehavior {
  const _BayanScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
      };
}
