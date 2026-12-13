import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import '../screens/books_screen.dart';
import '../screens/business_screen.dart';
import '../screens/command_palette_and_help.dart';
import '../screens/calculator_screen.dart';
import '../screens/fx_rates_screen.dart';
import '../screens/exports_hub_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/inventory_manager_screen.dart';
import '../screens/parties_screen.dart';
import '../screens/pos_screen.dart';
import '../screens/assets_and_budgets_screen.dart';
import '../screens/bank_reconcile_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/payroll_screen.dart';
import '../screens/governance_screen.dart';
import '../screens/tax_returns_screen.dart';
import '../screens/vouchers_screen.dart';
import '../screens/receipt_scanner_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/smart_ai_screen.dart';
import '../screens/tools_screen.dart';
import '../widgets/bayan_nav.dart';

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
                    path: 'stock',
                    builder: (context, state) => const InventoryManagerScreen(),
                  ),
                  GoRoute(
                    path: 'periods',
                    builder: (context, state) => const FiscalPeriodsScreen(),
                  ),
                  GoRoute(
                    path: 'audit',
                    builder: (context, state) => const AuditAndUsersScreen(),
                  ),
                  GoRoute(
                    path: 'assets',
                    builder: (context, state) => const FixedAssetsScreen(),
                  ),
                  GoRoute(
                    path: 'budgets',
                    builder: (context, state) => const BudgetsScreen(),
                  ),
                  GoRoute(
                    path: 'recurring',
                    builder: (context, state) => const RecurringEntriesScreen(),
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
                    path: 'pos',
                    builder: (context, state) => const PosScreen(),
                  ),
                  GoRoute(
                    path: 'vouchers',
                    builder: (context, state) => const VouchersScreen(),
                  ),
                  GoRoute(
                    path: 'bank-reconcile',
                    builder: (context, state) => const BankReconciliationScreen(),
                  ),
                  GoRoute(
                    path: 'tax-returns',
                    builder: (context, state) => const TaxReturnsScreen(),
                  ),
                  GoRoute(
                    path: 'payroll',
                    builder: (context, state) => const PayrollScreen(),
                  ),
                  GoRoute(
                    path: 'dashboard',
                    builder: (context, state) => const DashboardScreen(),
                  ),
                  GoRoute(
                    path: 'ai',
                    builder: (context, state) => const SmartAiScreen(),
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
                  GoRoute(
                    path: 'parties',
                    builder: (context, state) => const PartiesScreen(),
                    routes: [
                      GoRoute(
                        path: ':partyId',
                        builder: (context, state) => PartyDetailScreen(
                          partyId: int.tryParse(state.pathParameters['partyId'] ?? '') ?? 0,
                        ),
                      ),
                    ],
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

class _MainShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const _MainShell({required this.navigationShell});

  @override
  ConsumerState<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<_MainShell> {
  DateTime? _lastBackPress;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  void _goBranch(int idx) {
    widget.navigationShell.goBranch(
      idx,
      initialLocation: idx == widget.navigationShell.currentIndex,
    );
  }

  /// Global desktop/web shortcuts. They only fire while the main shell is the
  /// current route (not while Settings or another full-screen page is open).
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final kb = HardwareKeyboard.instance;
    final ctrl = kb.isControlPressed || kb.isMetaPressed;
    final key = event.logicalKey;

    if (ctrl && key == LogicalKeyboardKey.keyK) {
      showCommandPalette(context, ref);
      return true;
    }
    if (ctrl) {
      final branch = <LogicalKeyboardKey, int>{
        LogicalKeyboardKey.digit1: 0,
        LogicalKeyboardKey.digit2: 1,
        LogicalKeyboardKey.digit3: 2,
        LogicalKeyboardKey.digit4: 3,
      }[key];
      if (branch != null) {
        _goBranch(branch);
        return true;
      }
      if (key == LogicalKeyboardKey.comma) {
        context.push('/settings');
        return true;
      }
      if (key == LogicalKeyboardKey.slash) {
        showHelpSheet(context, ref);
        return true;
      }
    }
    if (key == LogicalKeyboardKey.f1) {
      showHelpSheet(context, ref);
      return true;
    }
    return false;
  }

  void _exitApp() {
    _lastBackPress = null;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    SystemNavigator.pop();
  }

  void _handleBackAttempt() {
    final now = DateTime.now();
    final previous = _lastBackPress;
    if (previous != null && now.difference(previous) <= const Duration(milliseconds: 1400)) {
      _exitApp();
      return;
    }

    _lastBackPress = now;
    final isAr = ref.read(settingsProvider).isAr;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(isAr ? 'اضغط الرجوع مرة أخرى للخروج' : 'Press back again to exit'),
          duration: const Duration(milliseconds: 1400),
          action: SnackBarAction(
            label: isAr ? 'خروج' : 'Exit',
            onPressed: _exitApp,
          ),
        ),
      );
  }

  Widget _withExitGuard(Widget child) {
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBackAttempt();
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(settingsProvider).isAr;
    final shell = widget.navigationShell;

    final items = <BayanNavItem>[
      BayanNavItem(
        icon: Icons.calculate_outlined,
        selectedIcon: Icons.calculate,
        label: isAr ? 'الحاسبة' : 'Calculator',
      ),
      BayanNavItem(
        icon: Icons.menu_book_outlined,
        selectedIcon: Icons.menu_book,
        label: isAr ? 'الدفاتر' : 'Books',
      ),
      BayanNavItem(
        icon: Icons.grid_view_outlined,
        selectedIcon: Icons.grid_view_rounded,
        label: isAr ? 'الأدوات' : 'Tools',
      ),
      BayanNavItem(
        icon: Icons.business_center_outlined,
        selectedIcon: Icons.business_center,
        label: isAr ? 'الأعمال' : 'Business',
      ),
    ];

    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 840;

    if (wide) {
      return _withExitGuard(Scaffold(
        body: Row(
          children: [
            BayanSideRail(
              items: items,
              index: shell.currentIndex,
              onSelect: _goBranch,
              extended: width >= 1180,
              title: isAr ? 'بيان برو' : 'Bayan Pro',
              searchLabel: isAr ? 'بحث وأوامر' : 'Search & commands',
              settingsLabel: isAr ? 'الإعدادات' : 'Settings',
              onSearch: () => showCommandPalette(context, ref),
              onSettings: () => context.push('/settings'),
            ),
            const VerticalDivider(width: 1, thickness: 1),
            Expanded(child: shell),
          ],
        ),
      ));
    }

    return _withExitGuard(Scaffold(
      body: shell,
      bottomNavigationBar: BayanBottomBar(
        items: items,
        index: shell.currentIndex,
        onSelect: _goBranch,
      ),
    ));
  }
}
