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

/// The single page transition used across every route: a soft cross-fade
/// paired with a gentle upward slide, timed quickly enough to feel instant
/// on tap. Routing through one shared builder keeps navigation feeling like
/// one deliberately designed product rather than each screen picking up
/// whatever default the platform happens to supply.
CustomTransitionPage<void> _bayanPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.035),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/calc',
    routes: [
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => _bayanPage(state, const OnboardingScreen()),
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
                pageBuilder: (context, state) => _bayanPage(state, const CalculatorScreen()),
                routes: [
                  GoRoute(
                    path: 'tape',
                    pageBuilder: (context, state) => _bayanPage(state, const TapeScreen()),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/books',
                pageBuilder: (context, state) => _bayanPage(state, const BooksHubScreen()),
                routes: [
                  GoRoute(
                    path: 'journal-entry',
                    pageBuilder: (context, state) => _bayanPage(state, const JournalEntryScreen()),
                  ),
                  GoRoute(
                    path: 'journal',
                    pageBuilder: (context, state) => _bayanPage(state, const JournalBookScreen()),
                  ),
                  GoRoute(
                    path: 'ledger',
                    pageBuilder: (context, state) => _bayanPage(state, const LedgerScreen()),
                  ),
                  GoRoute(
                    path: 'coa',
                    pageBuilder: (context, state) => _bayanPage(state, const ChartOfAccountsScreen()),
                  ),
                  GoRoute(
                    path: 'statements',
                    pageBuilder: (context, state) => _bayanPage(state, const FinancialStatementsScreen()),
                  ),
                  GoRoute(
                    path: 'stock',
                    pageBuilder: (context, state) => _bayanPage(state, const InventoryManagerScreen()),
                  ),
                  GoRoute(
                    path: 'periods',
                    pageBuilder: (context, state) => _bayanPage(state, const FiscalPeriodsScreen()),
                  ),
                  GoRoute(
                    path: 'audit',
                    pageBuilder: (context, state) => _bayanPage(state, const AuditAndUsersScreen()),
                  ),
                  GoRoute(
                    path: 'assets',
                    pageBuilder: (context, state) => _bayanPage(state, const FixedAssetsScreen()),
                  ),
                  GoRoute(
                    path: 'budgets',
                    pageBuilder: (context, state) => _bayanPage(state, const BudgetsScreen()),
                  ),
                  GoRoute(
                    path: 'recurring',
                    pageBuilder: (context, state) => _bayanPage(state, const RecurringEntriesScreen()),
                  ),
                  GoRoute(
                    path: 'inventory',
                    pageBuilder: (context, state) => _bayanPage(state, const InventoryScreen()),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/tools',
                pageBuilder: (context, state) => _bayanPage(state, const ToolsHubScreen()),
                routes: [
                  GoRoute(
                    path: ':toolKey',
                    pageBuilder: (context, state) => _bayanPage(
                      state,
                      ToolRunnerScreen(
                        toolKey: state.pathParameters['toolKey']!,
                      ),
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
                pageBuilder: (context, state) => _bayanPage(state, const BusinessHubScreen()),
                routes: [
                  GoRoute(
                    path: 'invoice',
                    pageBuilder: (context, state) => _bayanPage(state, const InvoiceScreen()),
                  ),
                  GoRoute(
                    path: 'pos',
                    pageBuilder: (context, state) => _bayanPage(state, const PosScreen()),
                  ),
                  GoRoute(
                    path: 'vouchers',
                    pageBuilder: (context, state) => _bayanPage(state, const VouchersScreen()),
                  ),
                  GoRoute(
                    path: 'bank-reconcile',
                    pageBuilder: (context, state) => _bayanPage(state, const BankReconciliationScreen()),
                  ),
                  GoRoute(
                    path: 'tax-returns',
                    pageBuilder: (context, state) => _bayanPage(state, const TaxReturnsScreen()),
                  ),
                  GoRoute(
                    path: 'payroll',
                    pageBuilder: (context, state) => _bayanPage(state, const PayrollScreen()),
                  ),
                  GoRoute(
                    path: 'dashboard',
                    pageBuilder: (context, state) => _bayanPage(state, const DashboardScreen()),
                  ),
                  GoRoute(
                    path: 'ai',
                    pageBuilder: (context, state) => _bayanPage(state, const SmartAiScreen()),
                  ),
                  GoRoute(
                    path: 'debts',
                    pageBuilder: (context, state) => _bayanPage(state, const DebtsScreen()),
                  ),
                  GoRoute(
                    path: 'bank-notices',
                    pageBuilder: (context, state) => _bayanPage(state, const BankNoticesScreen()),
                  ),
                  GoRoute(
                    path: 'fx',
                    pageBuilder: (context, state) => _bayanPage(state, const FxRatesScreen()),
                  ),
                  GoRoute(
                    path: 'receipts',
                    pageBuilder: (context, state) => _bayanPage(state, const ReceiptScannerScreen()),
                  ),
                  GoRoute(
                    path: 'parties',
                    pageBuilder: (context, state) => _bayanPage(state, const PartiesScreen()),
                    routes: [
                      GoRoute(
                        path: ':partyId',
                        pageBuilder: (context, state) => _bayanPage(
                          state,
                          PartyDetailScreen(
                            partyId: int.tryParse(state.pathParameters['partyId'] ?? '') ?? 0,
                          ),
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
        pageBuilder: (context, state) => _bayanPage(state, const ExportsHubScreen()),
      ),
      GoRoute(
        path: '/settings',
        pageBuilder: (context, state) => _bayanPage(state, const SettingsScreen()),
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
        selectedIcon: Icons.calculate_outlined,
        label: isAr ? 'الحاسبة' : 'Calculator',
      ),
      BayanNavItem(
        icon: Icons.menu_book_outlined,
        selectedIcon: Icons.menu_book_outlined,
        label: isAr ? 'الدفاتر' : 'Books',
      ),
      BayanNavItem(
        icon: Icons.grid_view_outlined,
        selectedIcon: Icons.grid_view_outlined,
        label: isAr ? 'الأدوات' : 'Tools',
      ),
      BayanNavItem(
        icon: Icons.business_center_outlined,
        selectedIcon: Icons.business_center_outlined,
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
