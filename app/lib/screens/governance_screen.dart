import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/export_service.dart';
import '../theme/bayan_theme.dart';

class FiscalPeriodsScreen extends ConsumerWidget {
  const FiscalPeriodsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final periods = ref.watch(fiscalPeriodsProvider);
    final books = ref.watch(booksProvider).valueOrNull;
    final activeUser = ref.watch(activeUserProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final canClose = RolePermissions.canClosePeriod(activeUser.role);
    final sem = BayanSemanticColors.of(context);

    Future<void> showCreateDialog() async {
      final year = DateTime.now().year;
      final nameCtrl = TextEditingController(text: 'FY $year');
      final startCtrl = TextEditingController(text: '$year-01-01');
      final endCtrl = TextEditingController(text: '$year-12-31');
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(isAr ? 'فترة مالية جديدة' : 'New Fiscal Period'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(labelText: isAr ? 'اسم الفترة' : 'Period Name'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: startCtrl,
                decoration: InputDecoration(labelText: isAr ? 'من تاريخ (YYYY-MM-DD)' : 'Start Date'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: endCtrl,
                decoration: InputDecoration(labelText: isAr ? 'إلى تاريخ (YYYY-MM-DD)' : 'End Date'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isAr ? 'إلغاء' : 'Cancel')),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                await ref.read(fiscalPeriodsProvider.notifier).createPeriod(
                      name: nameCtrl.text.trim(),
                      startDate: startCtrl.text.trim(),
                      endDate: endCtrl.text.trim(),
                    );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(isAr ? 'إنشاء' : 'Create'),
            ),
          ],
        ),
      );
      nameCtrl.dispose();
      startCtrl.dispose();
      endCtrl.dispose();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'الفترات المالية والإقفال' : 'Fiscal Periods & Closing'),
      ),
      floatingActionButton: canClose
          ? FloatingActionButton.extended(
              onPressed: showCreateDialog,
              icon: const Icon(Icons.date_range_outlined),
              label: Text(isAr ? 'فترة جديدة' : 'New Period'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
        children: [
          if (!canClose)
            Card(
              color: sem.warning.withOpacity(0.12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  isAr
                      ? 'صلاحية الإقفال وإنشاء الفترات متاحة لدور المالك (Owner) فقط.'
                      : 'Only Owner role can create or close fiscal periods.',
                ),
              ),
            ),
          if (periods.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  isAr
                      ? 'لا توجد فترات مالية مسجلة. أنشئ فترة لإدارة الإقفال وقفل التعديل.'
                      : 'No fiscal periods yet. Create one to lock dates & post closing entries.',
                ),
              ),
            )
          else
            ...periods.map((p) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            p.isClosed ? Icons.lock_outline : Icons.lock_open_outlined,
                            color: p.isClosed ? sem.danger : sem.success,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              p.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ),
                          Chip(
                            label: Text(
                              p.isClosed
                                  ? (isAr ? 'مقفلة' : 'Closed')
                                  : (isAr ? 'مفتوحة' : 'Open'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('${p.startDate}  →  ${p.endDate}'),
                      if (p.isClosed && p.closingEntryId != null)
                        Text(
                          '${isAr ? 'قيد الإقفال' : 'Closing Entry'}: #${p.closingEntryId} · ${p.closedAt.substring(0, p.closedAt.length >= 10 ? 10 : p.closedAt.length)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (!p.isClosed && canClose) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            FilledButton.icon(
                              onPressed: () async {
                                final err = await ref.read(fiscalPeriodsProvider.notifier).closePeriod(p);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      err ??
                                          (isAr
                                              ? 'تم إقفال الفترة وترحيل الأرباح المحتجزة وقفل التعديل'
                                              : 'Period closed, profit transferred to 3100, and dates locked'),
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.lock_clock_outlined, size: 18),
                              label: Text(isAr ? 'إقفال الفترة وترحيل الأرباح' : 'Close Period & Post Closing'),
                            ),
                          ],
                        ),
                      ],
                      if (p.isClosed && canClose && books != null) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final rollLines = buildOpeningRolloverLines(books, asOfDate: p.endDate);
                            if (rollLines.isEmpty) return;
                            final nextDay = DateTime.tryParse(p.endDate)?.add(const Duration(days: 1));
                            final openDate = nextDay?.toIso8601String().substring(0, 10) ?? p.endDate;
                            final err = await ref.read(booksProvider.notifier).postEntryLines(
                                  date: openDate,
                                  desc: 'Opening Balances Rollover from ${p.name}',
                                  lines: rollLines,
                                );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  err ??
                                      (isAr
                                          ? 'تم ترحيل الأرصدة الافتتاحية للسنة التالية ($openDate)'
                                          : 'Opening balances rolled over to $openDate'),
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.forward_to_inbox_outlined, size: 18),
                          label: Text(isAr ? 'ترحيل الأرصدة الافتتاحية للسنة التالية' : 'Rollover Opening Balances'),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class AuditAndUsersScreen extends ConsumerStatefulWidget {
  const AuditAndUsersScreen({super.key});

  @override
  ConsumerState<AuditAndUsersScreen> createState() => _AuditAndUsersScreenState();
}

class _AuditAndUsersScreenState extends ConsumerState<AuditAndUsersScreen> {
  String _auditQuery = '';
  String _auditCategory = 'all';

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(usersProvider);
    final activeUser = ref.watch(activeUserProvider);
    final logs = ref.watch(auditLogsProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final canManage = RolePermissions.canManageUsers(activeUser.role);

    String roleLabel(String r) => switch (r) {
          'owner' => isAr ? 'مالك (صلاحية كاملة)' : 'Owner (Full)',
          'accountant' => isAr ? 'محاسب (قيود وفواتير)' : 'Accountant',
          'auditor' => isAr ? 'مدقق (قراءة فقط)' : 'Auditor (Read-Only)',
          _ => r,
        };

    Future<void> showAddUserDialog() async {
      final nameCtrl = TextEditingController();
      var role = 'accountant';
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (c, setSt) => AlertDialog(
            title: Text(isAr ? 'إضافة مستخدم' : 'Add User'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: isAr ? 'الاسم' : 'Name'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: role,
                  decoration: InputDecoration(labelText: isAr ? 'الدور' : 'Role'),
                  items: userRoles
                      .map((r) => DropdownMenuItem(value: r, child: Text(roleLabel(r))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setSt(() => role = v);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isAr ? 'إلغاء' : 'Cancel')),
              FilledButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  await ref.read(usersProvider.notifier).addUser(nameCtrl.text.trim(), role);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(isAr ? 'حفظ' : 'Save'),
              ),
            ],
          ),
        ),
      );
      nameCtrl.dispose();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'سجل التدقيق والصلاحيات' : 'Audit Log & User Roles'),
        actions: [
          IconButton(
            tooltip: 'Excel (.xlsx)',
            icon: const Icon(Icons.table_view_outlined),
            onPressed: () => BayanExportService.shareReportXlsx(
              title: isAr ? 'سجل التدقيق' : 'Audit Trail',
              companyName: settings.companyName,
              companyTaxId: settings.companyTaxId,
              rows: [
                ['TABLE_HEADER', ['Time', 'User', 'Role', 'Action', 'Entity', 'Details']],
                ...logs.map(
                  (l) => [
                    'TABLE_ROW',
                    [
                      l['created_at'],
                      l['actor_name'],
                      l['actor_role'],
                      l['action'],
                      '${l['entity_type']}#${l['entity_id']}',
                      l['details'],
                    ],
                  ],
                ),
              ],
              filename: 'bayan_audit_log.xlsx',
            ),
          ),
        ],
      ),
      body: Builder(builder: (context) {
        final q = _auditQuery.trim().toLowerCase();
        final filteredLogs = logs.where((l) {
          final et = (l['entity_type'] ?? '').toString().toLowerCase();
          if (_auditCategory == 'entries' && !et.contains('journal') && !et.contains('entry')) {
            return false;
          }
          if (_auditCategory == 'settings' && !et.contains('setting')) {
            return false;
          }
          if (_auditCategory == 'export' && !et.contains('export')) {
            return false;
          }
          if (q.isEmpty) return true;
          final hay = '${l['action']} ${l['entity_type']} ${l['actor_name']} ${l['details']}'.toLowerCase();
          return hay.contains(q);
        }).toList();

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr ? 'المستخدم النشط حالياً' : 'Current Active User',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<int>(
                              value: users.any((u) => u.id == activeUser.id) ? activeUser.id : null,
                              isExpanded: true,
                              items: users
                                  .map(
                                    (u) => DropdownMenuItem(
                                      value: u.id,
                                      child: Text('${u.name} · ${roleLabel(u.role)}'),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (uid) async {
                                if (uid == null) return;
                                final hit = users.where((u) => u.id == uid).firstOrNull;
                                if (hit == null || hit.id == activeUser.id) return;
                                final st = ref.read(settingsProvider);
                                if (st.pinEnabled && (hit.role == 'owner' || hit.role == 'accountant')) {
                                  final ctrl = TextEditingController();
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: Text(isAr ? 'تأكيد رمز الحماية (PIN)' : 'Verify PIN'),
                                      content: TextField(
                                        controller: ctrl,
                                        obscureText: true,
                                        keyboardType: TextInputType.number,
                                        maxLength: 6,
                                        decoration: InputDecoration(labelText: isAr ? 'رمز PIN' : 'PIN'),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(ctx, false),
                                          child: Text(isAr ? 'إلغاء' : 'Cancel'),
                                        ),
                                        FilledButton(
                                          onPressed: () => Navigator.pop(
                                            ctx,
                                            BackupCrypto.verifyPin(ctrl.text.trim(), st.pinCode),
                                          ),
                                          child: Text(isAr ? 'تأكيد' : 'Verify'),
                                        ),
                                      ],
                                    ),
                                  );
                                  ctrl.clear();
                                  ctrl.dispose();
                                  if (ok != true) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(isAr ? 'رمز PIN غير صحيح' : 'Incorrect PIN')),
                                      );
                                    }
                                    return;
                                  }
                                }
                                ref.read(activeUserProvider.notifier).state = hit;
                              },
                            ),
                            if (canManage) ...[
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: showAddUserDialog,
                                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                                label: Text(isAr ? 'إضافة محاسب أو مدقق' : 'Add Accountant / Auditor'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isAr ? 'سجل التدقيق (${filteredLogs.length})' : 'Audit Trail (${filteredLogs.length})',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      onChanged: (v) => setState(() => _auditQuery = v),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search_outlined),
                        hintText: isAr ? 'ابحث في سجل التدقيق (مستخدم، إجراء، تفاصيل)...' : 'Search audit log...',
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final cat in [
                            ('all', isAr ? 'الكل' : 'All'),
                            ('entries', isAr ? 'القيود' : 'Entries'),
                            ('settings', isAr ? 'الإعدادات والأمان' : 'Settings'),
                            ('export', isAr ? 'التصدير' : 'Exports'),
                          ])
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8),
                              child: ChoiceChip(
                                label: Text(cat.$2),
                                selected: _auditCategory == cat.$1,
                                onSelected: (_) => setState(() => _auditCategory = cat.$1),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (filteredLogs.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Text(isAr ? 'لا توجد حركات مطابقة.' : 'No matching audit events.'),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                sliver: SliverList.builder(
                  itemCount: filteredLogs.length,
                  itemBuilder: (context, index) {
                    final l = filteredLogs[index];
                    return Card(
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.verified_user_outlined),
                        title: Text('${l['action']} · ${l['entity_type']}#${l['entity_id']}'),
                        subtitle: Text('${l['actor_name']} (${l['actor_role']}) · ${l['details']}\n${l['created_at']}'),
                        isThreeLine: true,
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      }),
    );
  }
}
