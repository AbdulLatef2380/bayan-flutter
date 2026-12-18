import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/ai_repository.dart';
import '../services/bayan_ai_service.dart';
import 'app_providers.dart';

/// Bound to the ACTIVE company's database: switching company rebuilds it, so
/// training data and models are never shared between companies.
final aiRepositoryProvider = Provider<AiRepository>((ref) {
  return AiRepository(ref.watch(databaseProvider));
});

final bayanAiServiceProvider = Provider<BayanAiService>((ref) {
  final db = ref.watch(databaseProvider);
  final repo = ref.watch(aiRepositoryProvider);
  return BayanAiService(
    repository: repo,
    // Read lazily so setting changes apply without rebuilding the service.
    profile: () => ref.read(settingsProvider).aiProfile,
    trainingEnabled: () => ref.read(settingsProvider).aiTrainingEnabled,
    accounts: () => ref.read(booksProvider).valueOrNull?.accounts ?? const [],
    audit: (action, details) async {
      final user = ref.read(activeUserProvider);
      await db.addAuditLog(
        actorName: user.name,
        actorRole: user.role,
        action: action,
        entityType: 'ai',
        details: details,
      );
    },
  );
});

final aiTrainingStatsProvider = FutureProvider.autoDispose<AiTrainingStats>((ref) {
  return ref.watch(bayanAiServiceProvider).stats();
});
