import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import '../screens/books_screen.dart';
import '../screens/business_screen.dart';
import '../screens/calculator_screen.dart';
import '../screens/fx_rates_screen.dart';
import '../screens/exports_hub_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/receipt_scanner_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/tools_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/calc',
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _MainShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calc',
                builder: (context, state) => const CalculatorScreen(),
                routes: [
                  GoRoute(
                    path: 'tape',
                    builder: (context, state) => const TapeScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/books',
                builder: (context, state) => const BooksHubScreen(),
                routes: [
                  GoRoute(
                    path: 'journal-entry',
                    builder: (context, state) => const JournalEntryScreen(),
                  ),
                  GoRoute(
                    path: 'journal',
                    builder: (context, state) => const JournalBookScreen(),
                  ),
                  GoRoute(
                    path: 'ledger',
                    builder: (context, state) => const LedgerScreen(),
                  ),
                  GoRoute(
                    path: 'coa',
                    builder: (context, state) => const ChartOfAccountsScreen(),
                  ),
                  GoRoute(
                    path: 'statements',
                    builder: (context, state) => const FinancialStatementsScreen(),
                  ),
                  GoRoute(
                    path: 'inventory',
                    builder: (context, state) => const InventoryScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/tools',
                builder: (context, state) => const ToolsHubScreen(),
                routes: [
                  GoRoute(
                    path: ':toolKey',
                    builder: (context, state) => ToolRunnerScreen(
                      toolKey: state.pathParameters['toolKey']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/business',
                builder: (context, state) => const BusinessHubScreen(),
                routes: [
                  GoRoute(
                    path: 'invoice',
                    builder: (context, state) => const InvoiceScreen(),
                  ),
                  GoRoute(
                    path: 'debts',
                    builder: (context, state) => const DebtsScreen(),
                  ),
                  GoRoute(
                    path: 'bank-notices',
                    builder: (context, state) => const BankNoticesScreen(),
                  ),
                  GoRoute(
                    path: 'fx',
                    builder: (context, state) => const FxRatesScreen(),
                  ),
                  GoRoute(
                    path: 'receipts',
                    builder: (context, state) => const ReceiptScannerScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/exports-hub',
        builder: (context, state) => const ExportsHubScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});

class _MainShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const _MainShell({required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(settingsProvider).isAr;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (idx) {
          navigationShell.goBranch(
            idx,
            initialLocation: idx == navigationShell.currentIndex,
          );
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.calculate_outlined),
            selectedIcon: const Icon(Icons.calculate),
            label: isAr ? 'الحاسبة' : 'Calculator',
          ),
          NavigationDestination(
            icon: const Icon(Icons.menu_book_outlined),
            selectedIcon: const Icon(Icons.menu_book),
            label: isAr ? 'الدفاتر' : 'Books',
          ),
          NavigationDestination(
            icon: const Icon(Icons.grid_view_outlined),
            selectedIcon: const Icon(Icons.grid_view_rounded),
            label: isAr ? 'الأدوات' : 'Tools',
          ),
          NavigationDestination(
            icon: const Icon(Icons.business_center_outlined),
            selectedIcon: const Icon(Icons.business_center),
            label: isAr ? 'الأعمال' : 'Business',
          ),
        ],
      ),
    );
  }
}
