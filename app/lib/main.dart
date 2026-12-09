import 'dart:ui';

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
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'حدث خطأ غير متوقع في هذه الواجهة.\n${details.exceptionAsString()}',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  };

  runApp(const ProviderScope(child: BayanProApp()));
}

class BayanProApp extends ConsumerWidget {
  const BayanProApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final router = ref.watch(appRouterProvider);
    final preset = BayanTheme.presetById(settings.themeId);

    return MaterialApp.router(
      title: 'Bayan Pro | بيان برو',
      debugShowCheckedModeBanner: false,
      theme: preset.brightness == Brightness.light ? BayanTheme.fromPreset(preset) : BayanTheme.light(),
      darkTheme: BayanTheme.fromPreset(preset),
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
