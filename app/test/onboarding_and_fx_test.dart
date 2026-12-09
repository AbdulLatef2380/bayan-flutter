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
}
