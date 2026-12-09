import 'package:bayan_pro/data/app_database.dart';
import 'package:bayan_pro/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FxRatesNotifier persists updated rates and SettingsNotifier persists onboarding', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(container.dispose);

    await container.read(settingsProvider.notifier).completeOnboarding();
    final settingsMap = await db.loadAllSettings();
    expect(settingsMap['onboarded'], 'true');

    await container.read(fxRatesProvider.notifier).setRate('SDG', 650.0);
    expect(container.read(fxRatesProvider)['SDG'], 650.0);
  });

  test('theme selection and automatic theme setting update and persist', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final notifier = container.read(settingsProvider.notifier);
    expect(await notifier.setTheme('midnight'), isTrue);
    expect(container.read(settingsProvider).themeId, 'midnight');

    expect(await notifier.setThemeAuto(true), isTrue);
    expect(container.read(settingsProvider).themeAuto, isTrue);

    final stored = await db.loadAllSettings();
    expect(stored['theme'], 'midnight');
    expect(stored['theme_auto'], 'true');

    await notifier.reload();
    expect(container.read(settingsProvider).themeId, 'midnight');
    expect(container.read(settingsProvider).themeAuto, isTrue);
  });

  test('unknown theme and app-icon IDs are rejected without changing state', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    final notifier = container.read(settingsProvider.notifier);
    expect(await notifier.setTheme('missing-theme'), isFalse);
    expect(await notifier.setAppIcon('missing-icon'), isFalse);
    expect(container.read(settingsProvider).themeId, 'carbon');
    expect(container.read(settingsProvider).appIcon, 'black');
  });
}
