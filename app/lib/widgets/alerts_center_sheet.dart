import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/app_providers.dart';
import '../theme/bayan_theme.dart';

class BayanAlertItem {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String route;

  const BayanAlertItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.route,
  });
}

/// Collects every currently-active alert across the app (low stock, due
/// recurring entries, outstanding receivables, budget overruns).
///
/// [context] is optional because some callers only need `.length` for a
/// badge count and don't render the items (so the exact color is moot); pass
/// it whenever the result is actually displayed, so colors stay theme-aware
/// instead of hardcoded.
List<BayanAlertItem> collectActiveAlerts(WidgetRef ref, {required bool isAr, BuildContext? context}) {
  final sem = context != null ? BayanSemanticColors.of(context) : BayanSemanticColors.fallback;
  final alerts = <BayanAlertItem>[];
  final today = DateTime.now().toIso8601String().substring(0, 10);

  // 1. Low stock items
  final inv = ref.watch(inventoryItemsProvider);
  final lowStock = inv.where((i) => i.isLowStock).toList();
  if (lowStock.isNotEmpty) {
    alerts.add(
      BayanAlertItem(
        icon: Icons.warning_amber_outlined,
        color: sem.warning,
        title: isAr
            ? 'نواقص المخزون (${lowStock.length})'
            : 'Low Stock Items (${lowStock.length})',
        subtitle: lowStock.take(3).map((e) => '${e.name} (${e.qtyOnHand})').join(' · '),
        route: '/books/stock',
      ),
    );
  }

  // 2. Due recurring entries
  final recurring = ref.watch(recurringEntriesProvider);
  final dueRec = recurring
      .where((r) => (r['active'] ?? 1) == 1 && (r['next_run'] ?? '').toString().compareTo(today) <= 0)
      .toList();
  if (dueRec.isNotEmpty) {
    alerts.add(
      BayanAlertItem(
        icon: Icons.repeat_outlined,
        color: sem.info,
        title: isAr
            ? 'قيود دورية مستحقة التشغيل (${dueRec.length})'
            : 'Due Recurring Entries (${dueRec.length})',
        subtitle: dueRec.take(2).map((r) => (r['title'] ?? '').toString()).join(' · '),
        route: '/books/recurring',
      ),
    );
  }

  // 3. Open receivables / customer debts
  final debts = ref.watch(debtsProvider);
  final sum = calcDebtsSummary(debts);
  if (sum.receivable > 0) {
    alerts.add(
      BayanAlertItem(
        icon: Icons.groups_outlined,
        color: sem.success,
        title: isAr ? 'ذمم مدينة مستحقة للتحصيل' : 'Outstanding Receivables',
        subtitle: isAr
            ? 'إجمالي المستحق لك: ${sum.receivable.toStringAsFixed(2)}'
            : 'Total receivable: ${sum.receivable.toStringAsFixed(2)}',
        route: '/business/parties',
      ),
    );
  }

  // 4. Budget overruns
  final budgets = ref.watch(budgetsProvider);
  final books = ref.watch(booksProvider).valueOrNull;
  if (budgets.isNotEmpty && books != null) {
    var overCount = 0;
    for (final b in budgets) {
      final acct = (b['account_code'] ?? '').toString();
      final planned = ((b['planned_amount'] as num?) ?? 0).toDouble();
      final from = (b['from_date'] ?? '').toString();
      final to = (b['to_date'] ?? '').toString();
      double actual = 0;
      for (final e in books.entries) {
        if (e.date.compareTo(from) >= 0 && e.date.compareTo(to) <= 0) {
          for (final l in e.lines) {
            if (l.code == acct) {
              actual += (l.debit.toDouble() - l.credit.toDouble()).abs();
            }
          }
        }
      }
      if (planned > 0 && actual > planned) overCount++;
    }
    if (overCount > 0) {
      alerts.add(
        BayanAlertItem(
          icon: Icons.track_changes_outlined,
          color: sem.danger,
          title: isAr
              ? 'تجاوز في الموازنات ($overCount)'
              : 'Budget Overruns ($overCount)',
          subtitle: isAr ? 'توجد بنود تجاوزت المخطط المالي' : 'Actuals exceeded planned budget',
          route: '/books/budgets',
        ),
      );
    }
  }

  return alerts;
}

void showAlertsCenterSheet(BuildContext context, WidgetRef ref, {required bool isAr}) {
  final alerts = collectActiveAlerts(ref, isAr: isAr, context: context);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isAr ? 'مركز التنبيهات والمهام (${alerts.length})' : 'Alerts & Due Reminders (${alerts.length})',
            style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          if (alerts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  isAr ? 'كل شيء منتظم — لا توجد تنبيهات حالياً' : 'All clear — no pending alerts',
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: alerts.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final a = alerts[i];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: a.color.withValues(alpha: 0.16),
                      child: Icon(a.icon, color: a.color, size: 20),
                    ),
                    title: Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(a.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.chevron_right_outlined),
                    onTap: () {
                      Navigator.pop(ctx);
                      context.go(a.route);
                    },
                  );
                },
              ),
            ),
        ],
      ),
    ),
  );
}
