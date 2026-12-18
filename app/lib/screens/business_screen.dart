import 'dart:io';
import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../providers/app_providers.dart';
import 'package:decimal/decimal.dart';
import '../services/export_service.dart';
import '../services/notice_ocr_service.dart';
import '../widgets/alerts_center_sheet.dart';
import '../widgets/bayan_ui.dart';
import '../theme/bayan_theme.dart';
import 'command_palette_and_help.dart';
import 'parties_screen.dart';

class BusinessHubScreen extends ConsumerWidget {
  const BusinessHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final invoices = ref.watch(invoicesProvider);
    final debts = ref.watch(debtsProvider);
    final notices = ref.watch(bankNoticesProvider);
    final vouchers = ref.watch(vouchersProvider);
    final companiesState = ref.watch(companiesProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final items = [
      (
        '/business/ai',
        Icons.auto_awesome_outlined,
        isAr ? 'بيان الذكي (AI)' : 'Bayan Smart AI',
        isAr ? 'صحة مالية، توقعات، كشف شذوذ ومساعد ذكي' : 'Health score, forecasts, anomalies & AI chat',
        cs.tertiary,
      ),
      (
        '/business/dashboard',
        Icons.insights_outlined,
        isAr ? 'لوحة المؤشرات' : 'Executive Dashboard',
        isAr ? 'مخططات السيولة والإيرادات والعملاء' : 'Cash, revenue & top customers charts',
        cs.primary,
      ),
      (
        '/business/payroll',
        Icons.badge_outlined,
        isAr ? 'الرواتب والسلف' : 'Payroll & Advances',
        isAr ? 'مسير المرتبات والاستقطاعات والقيد' : 'Salaries, advances & GL posting',
        cs.secondary,
      ),
      (
        '/business/pos',
        Icons.point_of_sale_outlined,
        isAr ? 'نقطة البيع (POS)' : 'Quick POS & Barcode',
        isAr ? 'بيع سريع بالباركود وطباعة حرارية 80mm' : 'Barcode cart & 80mm thermal receipt',
        cs.tertiary,
      ),
      (
        '/business/invoice',
        Icons.receipt_long_outlined,
        isAr ? 'الفواتير' : 'Invoices',
        isAr ? 'فواتير متعددة البنود مع ضريبة وPDF' : 'Multi-line invoices with VAT & PDF',
        cs.primary,
      ),
      (
        '/business/vouchers',
        Icons.payments_outlined,
        isAr ? 'سندات القبض والصرف' : 'Receipt & Payment Vouchers',
        isAr ? 'سندات مربوطة بالأستاذ والأطراف (${vouchers.length})' : 'GL-linked vouchers (${vouchers.length})',
        cs.secondary,
      ),
      (
        '/business/parties',
        Icons.groups_outlined,
        isAr ? 'العملاء والموردون' : 'Customers & Suppliers',
        isAr ? 'كشوف الحساب وأعمار الديون' : 'Statements & aging analysis',
        cs.primary,
      ),
      (
        '/business/debts',
        Icons.people_outline,
        isAr ? 'الذمم والديون' : 'Debts & Balances',
        isAr ? 'تابع ما لك وما عليك' : 'Track receivables & payables',
        cs.secondary,
      ),
      (
        '/business/bank-notices',
        Icons.sms_outlined,
        isAr ? 'بنكك / كاشي' : 'Bank Notices',
        isAr ? 'حلّل الإشعارات ورحّلها للدفتر' : 'Parse SMS & post to journal',
        cs.primary,
      ),
      (
        '/business/receipts',
        Icons.camera_alt_outlined,
        isAr ? 'ماسح الفواتير' : 'Receipt Scanner',
        isAr ? 'صوّر الإيصالات واحفظها' : 'Capture & archive receipts',
        cs.secondary,
      ),
      (
        '/business/bank-reconcile',
        Icons.account_balance_wallet_outlined,
        isAr ? 'المطابقة البنكية' : 'Bank Reconciliation',
        isAr ? 'مطابقة كشف البنك مع حساب 1020' : 'Match bank statement vs GL 1020',
        cs.primary,
      ),
      (
        '/business/tax-returns',
        Icons.receipt_long_outlined,
        isAr ? 'الضرائب والزكاة' : 'VAT Returns & Zakat',
        isAr ? 'تجميع الإقرار الضريبي والزكاة 2.5%' : 'Periodic VAT filing & 2.5% Zakat',
        cs.secondary,
      ),
      (
        '/business/fx',
        Icons.currency_exchange_outlined,
        isAr ? 'أسعار الصرف' : 'FX Rates',
        isAr ? 'عدّل الأسعار وحوّل العملات' : 'Edit rates & convert',
        cs.primary,
      ),
      (
        '/exports-hub',
        Icons.import_export_outlined,
        isAr ? 'التصدير والاستيراد' : 'Exports & Import',
        isAr ? 'CSV وExcel وZIP ونسخ احتياطي' : 'CSV, Excel, ZIP & backups',
        cs.secondary,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 14,
        title: Row(
          children: [
            Flexible(
              child: Text(
                isAr ? 'إدارة الأعمال' : 'Business Suite',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 8),
            PillButton(
              label: isAr ? 'الحاسبة' : 'Calculator',
              icon: Icons.calculate_outlined,
              color: cs.secondary,
              onTap: () => context.go('/calc'),
            ),
          ],
        ),
        actions: [
          Builder(builder: (ctx) {
            final alertCount = collectActiveAlerts(ref, isAr: isAr).length;
            return IconButton(
              tooltip: isAr ? 'التنبيهات والمهام' : 'Alerts Center',
              icon: Badge(
                isLabelVisible: alertCount > 0,
                label: Text('$alertCount'),
                child: const Icon(Icons.notifications_outlined),
              ),
              onPressed: () => showAlertsCenterSheet(context, ref, isAr: isAr),
            );
          }),
          IconButton(
            tooltip: isAr ? 'مركز المعالجة الذكية (محلي 100%)' : 'Smart Processing Hub',
            icon: const Icon(Icons.auto_awesome_outlined),
            onPressed: () => context.go('/business/ai'),
          ),
          IconButton(
            tooltip: isAr ? 'الأوامر والبحث (Ctrl+K)' : 'Command Palette (Ctrl+K)',
            icon: const Icon(Icons.search_outlined),
            onPressed: () => showCommandPalette(context, ref),
          ),
          IconButton(
            tooltip: isAr ? 'الإعدادات' : 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => context.go('/business/invoice'),
        icon: const Icon(Icons.add_outlined),
        label: Text(isAr ? 'فاتورة جديدة' : 'New invoice'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 96),
            children: [
              FadeSlideIn(
                child: HeroCard(
                  icon: Icons.storefront_outlined,
                  title: isAr ? 'مركز أعمالك' : 'Your business hub',
                  subtitle: isAr
                      ? 'فواتير وذمم وإشعارات بنكية في مكان واحد'
                      : 'Invoices, debts and bank notices in one place',
                  stats: [
                    HeroStat(isAr ? 'الفواتير' : 'Invoices', settings.fmtNum('${invoices.length}')),
                    HeroStat(isAr ? 'حركات الذمم' : 'Debts', settings.fmtNum('${debts.length}')),
                    HeroStat(isAr ? 'الإشعارات' : 'Notices', settings.fmtNum('${notices.length}')),
                  ],
                ),
              ),
              if (companiesState.companies.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ActionChip(
                      avatar: const Icon(Icons.apartment_outlined, size: 16),
                      label: Text('${companiesState.active.name} · ${settings.cur}'),
                      onPressed: () => context.push('/settings'),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.point_of_sale_outlined, size: 16),
                      label: Text(isAr ? 'نقطة البيع POS' : 'POS'),
                      onPressed: () => context.go('/business/pos'),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.auto_awesome_outlined, size: 16),
                      label: Text(isAr ? 'بيان الذكي AI' : 'Smart AI'),
                      onPressed: () => context.go('/business/ai'),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.insights_outlined, size: 16),
                      label: Text(isAr ? 'لوحة المؤشرات' : 'Dashboard'),
                      onPressed: () => context.go('/business/dashboard'),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.camera_alt_outlined, size: 16),
                      label: Text(isAr ? 'بنكك بالكاميرا' : 'Bankak OCR'),
                      onPressed: () => context.go('/business/bank-notices'),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.payments_outlined, size: 16),
                      label: Text(isAr ? 'سند قبض/صرف' : 'Voucher'),
                      onPressed: () => context.go('/business/vouchers'),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.groups_outlined, size: 16),
                      label: Text(isAr ? 'العملاء والموردون' : 'Parties'),
                      onPressed: () => context.go('/business/parties'),
                    ),
                  ],
                ),
              ),
              SectionLabel(isAr ? 'أدوات الأعمال' : 'Business tools'),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 300,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: FeatureTile.extentFor(context),
                ),
                itemCount: items.length,
                itemBuilder: (ctx, i) {
                  final (route, icon, title, sub, color) = items[i];
                  return FeatureTile(
                    index: i,
                    icon: icon,
                    title: title,
                    subtitle: sub,
                    accent: color,
                    onTap: () => route == '/exports-hub' ? context.push(route) : context.go(route),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InvoiceLineCtrls {
  int? itemId;
  final TextEditingController name;
  final TextEditingController qty;
  final TextEditingController price;

  _InvoiceLineCtrls({this.itemId, String n = 'Item', String q = '1', String p = '100'})
      : name = TextEditingController(text: n),
        qty = TextEditingController(text: q),
        price = TextEditingController(text: p);

  void dispose() {
    name.dispose();
    qty.dispose();
    price.dispose();
  }
}

class InvoiceScreen extends ConsumerStatefulWidget {
  const InvoiceScreen({super.key});

  @override
  ConsumerState<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends ConsumerState<InvoiceScreen> {
  final _custCtrl = TextEditingController();
  int? _selectedPartyId;
  String _docType = 'sale';
  String _payMode = 'credit';
  String _taxCategory = 'standard';
  final _discCtrl = TextEditingController(text: '0');
  String _discMode = '%';
  final List<_InvoiceLineCtrls> _lines = [_InvoiceLineCtrls(n: 'Item 1')];

  @override
  void dispose() {
    _custCtrl.dispose();
    _discCtrl.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  List<List<dynamic>> _buildItems() {
    return _lines.map((l) {
      final q = double.tryParse(a2e(l.qty.text).trim()) ?? 0.0;
      final p = double.tryParse(a2e(l.price.text).trim()) ?? 0.0;
      return [l.name.text, q, p];
    }).toList();
  }

  String _docLabel(String dt, bool isAr) => switch (dt) {
        'purchase' => isAr ? 'فاتورة مشتريات' : 'Purchase Invoice',
        'sale_return' => isAr ? 'مرتجع مبيعات' : 'Sale Return',
        'purchase_return' => isAr ? 'مرتجع مشتريات' : 'Purchase Return',
        'credit_note' => isAr ? 'إشعار دائن' : 'Credit Note',
        'debit_note' => isAr ? 'إشعار مدين' : 'Debit Note',
        _ => isAr ? 'فاتورة مبيعات' : 'Sales Invoice',
      };

  @override
  Widget build(BuildContext context) {
    final invoices = ref.watch(invoicesProvider);
    final parties = ref.watch(partiesProvider);
    final invCatalog = ref.watch(inventoryItemsProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;

    final items = _buildItems();
    final rawD = double.tryParse(a2e(_discCtrl.text).trim()) ?? 0.0;
    final d = _discMode == '%' ? rawD.clamp(0.0, 100.0) : (rawD < 0 ? 0.0 : rawD);
    final preview = calcInvoice(
      items,
      discVal: d,
      discMode: _discMode,
      taxRate: _taxCategory == 'standard' ? settings.taxRate : 0.0,
    );

    Future<void> saveDoc({required bool autoPost}) async {
      final linkedParty = _selectedPartyId == null
          ? null
          : parties.where((p) => p.id == _selectedPartyId).firstOrNull;
      final cust = linkedParty?.name ??
          (_custCtrl.text.trim().isEmpty
              ? (isAr ? 'عميل نقدي' : 'Cash Customer')
              : _custCtrl.text.trim());
      final err = await ref.read(invoicesProvider.notifier).add(
            partyId: _selectedPartyId,
            customer: cust,
            docType: _docType,
            payMode: _payMode,
            items: items,
            itemIds: _lines.map((l) => l.itemId).toList(),
            discVal: d,
            discMode: _discMode,
            taxRate: _taxCategory == 'standard' ? settings.taxRate : 0.0,
            taxCategory: _taxCategory,
            autoPost: autoPost,
            partyGlCode: linkedParty?.accountCode,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            err ??
                (autoPost
                    ? (isAr
                        ? 'تم حفظ المستند وترحيله للأستاذ والمخزون'
                        : 'Document saved & posted to GL & Inventory')
                    : (isAr ? 'تم حفظ المستند' : 'Document saved')),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'الفواتير والمستندات' : 'Invoices & Documents'),
        actions: [
          IconButton(
            tooltip: 'PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () {
              final cust = _custCtrl.text.trim().isEmpty ? 'Cash Customer' : _custCtrl.text.trim();
              final seqNo = 'INV-${DateTime.now().year}-${(invoices.length + 1).toString().padLeft(4, '0')}';
              final rate = _taxCategory == 'standard' ? settings.taxRate : 0.0;
              BayanExportService.shareBrandedInvoicePdf(
                invoiceNumber: seqNo,
                docTitle: _docLabel(_docType, isAr),
                partyName: cust,
                dateIso: DateTime.now().toIso8601String().substring(0, 10),
                items: items,
                subtotal: preview['subtotal'] ?? 0,
                discount: preview['discount'] ?? 0,
                net: preview['net'] ?? 0,
                tax: preview['tax'] ?? 0,
                total: preview['total'] ?? 0,
                taxRate: rate,
                currency: settings.cur,
                companyName: settings.companyName,
                companyTaxId: settings.companyTaxId,
                companyLogoPath: settings.companyLogoPath,
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _docType,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: isAr ? 'نوع المستند' : 'Document Type'),
                  items: documentTypes
                      .map((dt) => DropdownMenuItem(value: dt, child: Text(_docLabel(dt, isAr))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _docType = v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _payMode,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: isAr ? 'طريقة الدفع' : 'Payment Mode'),
                  items: [
                    DropdownMenuItem(value: 'credit', child: Text(isAr ? 'آجل (على الحساب)' : 'Credit (AR/AP)')),
                    DropdownMenuItem(value: 'cash', child: Text(isAr ? 'نقدي (1010)' : 'Cash (1010)')),
                    DropdownMenuItem(value: 'bank', child: Text(isAr ? 'بنكي (1020)' : 'Bank (1020)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _payMode = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _taxCategory,
            isExpanded: true,
            decoration: InputDecoration(labelText: isAr ? 'التصنيف الضريبي' : 'VAT Classification'),
            items: [
              DropdownMenuItem(value: 'standard', child: Text(isAr ? 'خاضعة للضريبة (${settings.taxRate}%)' : 'Standard VAT (${settings.taxRate}%)')),
              DropdownMenuItem(value: 'zero_rated', child: Text(isAr ? 'نسبة صفرية (0%)' : 'Zero-Rated (0%)')),
              DropdownMenuItem(value: 'exempt', child: Text(isAr ? 'معفاة من الضريبة' : 'VAT Exempt')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _taxCategory = v);
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  value: parties.any((p) => p.id == _selectedPartyId) ? _selectedPartyId : null,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: isAr ? 'اختر طرفاً مسجلاً (عميل/مورد)' : 'Select Registered Party'),
                  items: [
                    DropdownMenuItem<int?>(value: null, child: Text(isAr ? 'طرف نقدي / مخصص' : 'Cash / Custom')),
                    ...parties.map(
                      (p) => DropdownMenuItem<int?>(
                        value: p.id,
                        child: Text('${p.name} (${p.accountCode})', overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (pid) {
                    setState(() {
                      _selectedPartyId = pid;
                      if (pid != null) {
                        final hit = parties.where((p) => p.id == pid).firstOrNull;
                        if (hit != null) _custCtrl.text = hit.name;
                      }
                    });
                  },
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                tooltip: isAr ? 'إضافة طرف جديد' : 'New Party',
                icon: const Icon(Icons.person_add_alt_1_outlined),
                onPressed: () async {
                  final created = await showPartyFormDialog(
                    context,
                    ref,
                    isAr,
                    defaultKind: (_docType == 'purchase' || _docType == 'purchase_return') ? 'supplier' : 'customer',
                  );
                  if (created != null && mounted) {
                    setState(() {
                      _selectedPartyId = created.id;
                      _custCtrl.text = created.name;
                    });
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _custCtrl,
            decoration: InputDecoration(labelText: isAr ? 'اسم الطرف بالمستند' : 'Party Name'),
          ),
          const SizedBox(height: 10),
          ...List.generate(_lines.length, (i) {
            final l = _lines[i];
            final isPurchaseSide = _docType == 'purchase' || _docType == 'purchase_return';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    if (invCatalog.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: DropdownButtonFormField<int?>(
                          value: invCatalog.any((it) => it.id == l.itemId) ? l.itemId : null,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: isAr ? 'ربط بصنف مخزني (اختياري)' : 'Link Inventory Item (Optional)',
                            isDense: true,
                          ),
                          items: [
                            DropdownMenuItem<int?>(
                              value: null,
                              child: Text(isAr ? 'بند حر (بدون مخزون)' : 'Free-text line'),
                            ),
                            ...invCatalog.map(
                              (it) => DropdownMenuItem<int?>(
                                value: it.id,
                                child: Text('${it.name} (${isAr ? 'متاح' : 'Qty'}: ${it.qtyOnHand})', overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ],
                          onChanged: (id) {
                            setState(() {
                              l.itemId = id;
                              if (id != null) {
                                final hit = invCatalog.where((it) => it.id == id).firstOrNull;
                                if (hit != null) {
                                  l.name.text = hit.name;
                                  final autoPrice = isPurchaseSide ? hit.costPrice : hit.salePrice;
                                  if (autoPrice > 0) l.price.text = autoPrice.toString();
                                }
                              }
                            });
                          },
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: l.name,
                            decoration: InputDecoration(labelText: isAr ? 'الصنف' : 'Item'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: l.qty,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(labelText: isAr ? 'الكمية' : 'Qty'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: l.price,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(labelText: isAr ? 'السعر' : 'Price'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        if (_lines.length > 1)
                          IconButton(
                            icon: const Icon(Icons.close_outlined),
                            onPressed: () {
                              setState(() {
                                final removed = _lines.removeAt(i);
                                removed.dispose();
                              });
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          OutlinedButton.icon(
            onPressed: () => setState(
              () => _lines.add(_InvoiceLineCtrls(n: 'Item ${_lines.length + 1}')),
            ),
            icon: const Icon(Icons.add_outlined),
            label: Text(isAr ? 'إضافة بند' : 'Add Line'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _discCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: isAr ? 'الخصم' : 'Discount'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _discMode,
                items: const [
                  DropdownMenuItem(value: '%', child: Text('%')),
                  DropdownMenuItem(value: 'amt', child: Text('Amount')),
                ],
                onChanged: (v) => setState(() => _discMode = v ?? '%'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${isAr ? 'المجموع الفرعي' : 'Subtotal'}: ${money(preview['subtotal'] ?? 0, cur: settings.cur)}'),
                  Text('${isAr ? 'الضريبة' : 'Tax'}: ${money(preview['tax'] ?? 0, cur: settings.cur)}'),
                  const SizedBox(height: 4),
                  Text(
                    '${isAr ? 'الإجمالي' : 'Total'}: ${money(preview['total'] ?? 0, cur: settings.cur)}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => saveDoc(autoPost: false),
                  child: Text(isAr ? 'حفظ فقط' : 'Save Draft'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => saveDoc(autoPost: true),
                  icon: const Icon(Icons.post_add_outlined, size: 18),
                  label: Text(isAr ? 'اعتماد وترحيل تلقائي' : 'Issue & Auto-Post GL'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...invoices.map((inv) {
            final dt = (inv['doc_type'] ?? 'sale').toString();
            final pm = (inv['pay_mode'] ?? 'credit').toString();
            final je = inv['journal_entry_id'];
            final invNo = (inv['invoice_number'] ?? '').toString();
            return ListTile(
              title: Text(
                '${invNo.isNotEmpty ? '[$invNo] ' : ''}${_docLabel(dt, isAr)} · ${inv['customer']} · ${money((inv['total'] as num).toDouble(), cur: settings.cur)}',
              ),
              subtitle: Text(
                '${inv['created_at']} · $pm${je != null ? ' · GL#$je' : ''}',
              ),
            );
          }),
        ],
      ),
    );
  }
}

class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  final _partyCtrl = TextEditingController();
  int? _selectedPartyId;
  final _amtCtrl = TextEditingController();
  String _kind = 'receivable';

  @override
  void dispose() {
    _partyCtrl.dispose();
    _amtCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final debts = ref.watch(debtsProvider);
    final parties = ref.watch(partiesProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final summary = calcDebtsSummary(debts);

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'الذمم والديون' : 'Debts & Parties'),
        actions: [
          IconButton(
            tooltip: 'Excel (.xlsx)',
            icon: const Icon(Icons.table_view_outlined),
            onPressed: () {
              final rows = <List<dynamic>>[
                ['TABLE_HEADER', ['Party', 'Kind', 'Amount', 'Date']],
                ...debts.map((d) => ['TABLE_ROW', [d['party'], d['kind'], d['amount'], d['created_at']]]),
              ];
              BayanExportService.shareReportXlsx(
                title: isAr ? 'الذمم والديون' : 'Debts & Parties',
                companyName: settings.companyName,
                companyTaxId: settings.companyTaxId,
                rows: rows,
                filename: 'bayan_debts.xlsx',
              );
            },
          ),
          IconButton(
            tooltip: 'PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () {
              final rows = <List<dynamic>>[
                [isAr ? 'لنا' : 'Receivable', money(summary.totalReceivable, cur: settings.cur)],
                [isAr ? 'علينا' : 'Payable', money(summary.totalPayable, cur: settings.cur)],
                [isAr ? 'الصافي' : 'Net', money(summary.net, cur: settings.cur), true],
                ['TABLE_HEADER', ['Party', 'Kind', 'Amount', 'Date']],
                ...debts.map((d) => ['TABLE_ROW', [d['party'], d['kind'], d['amount'], d['created_at']]]),
              ];
              BayanExportService.shareReportPdf(
                title: isAr ? 'تقرير الذمم والديون' : 'Debts & Parties Report',
                companyName: settings.companyName,
                companyTaxId: settings.companyTaxId,
                rows: rows,
                filename: 'bayan_debts.pdf',
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Text(isAr ? 'لنا' : 'Receivable'),
                      Text(money(summary.totalReceivable, cur: settings.cur), style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  Column(
                    children: [
                      Text(isAr ? 'علينا' : 'Payable'),
                      Text(money(summary.totalPayable, cur: settings.cur), style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                  Column(
                    children: [
                      Text(isAr ? 'الصافي' : 'Net'),
                      Text(money(summary.net, cur: settings.cur), style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int?>(
                  value: parties.any((p) => p.id == _selectedPartyId) ? _selectedPartyId : null,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: isAr ? 'اختر طرفاً مسجلاً (اختياري)' : 'Select Registered Party'),
                  items: [
                    DropdownMenuItem<int?>(value: null, child: Text(isAr ? 'طرف مخصص' : 'Custom Party')),
                    ...parties.map(
                      (p) => DropdownMenuItem<int?>(
                        value: p.id,
                        child: Text('${p.name} (${p.accountCode})', overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (pid) {
                    setState(() {
                      _selectedPartyId = pid;
                      if (pid != null) {
                        final hit = parties.where((p) => p.id == pid).firstOrNull;
                        if (hit != null) _partyCtrl.text = hit.name;
                      }
                    });
                  },
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                tooltip: isAr ? 'إضافة طرف جديد' : 'New Party',
                icon: const Icon(Icons.person_add_alt_1_outlined),
                onPressed: () async {
                  final created = await showPartyFormDialog(context, ref, isAr);
                  if (created != null && mounted) {
                    setState(() {
                      _selectedPartyId = created.id;
                      _partyCtrl.text = created.name;
                    });
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _partyCtrl,
            decoration: InputDecoration(labelText: isAr ? 'اسم العميل / المورد' : 'Party'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _kind,
                  items: [
                    DropdownMenuItem(value: 'receivable', child: Text(isAr ? 'لنا (مدين)' : 'Receivable')),
                    DropdownMenuItem(value: 'collect', child: Text(isAr ? 'تحصيل' : 'Collect')),
                    DropdownMenuItem(value: 'payable', child: Text(isAr ? 'علينا (دائن)' : 'Payable')),
                    DropdownMenuItem(value: 'pay', child: Text(isAr ? 'سداد' : 'Pay')),
                  ],
                  onChanged: (v) => setState(() => _kind = v ?? 'receivable'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _amtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: isAr ? 'المبلغ' : 'Amount'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () async {
                    final amt = double.tryParse(a2e(_amtCtrl.text).replaceAll(',', '').trim());
                    if (amt == null || amt <= 0) return;
                    await ref.read(debtsProvider.notifier).add(
                          partyId: _selectedPartyId,
                          party: _partyCtrl.text.trim().isEmpty ? '?' : _partyCtrl.text.trim(),
                          kind: _kind,
                          amount: amt,
                        );
                    _amtCtrl.clear();
                  },
                  child: Text(isAr ? 'إضافة حركة' : 'Add Entry'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final amt = double.tryParse(a2e(_amtCtrl.text).replaceAll(',', '').trim());
                    if (amt == null || amt <= 0) return;
                    final pName = _partyCtrl.text.trim().isEmpty ? '?' : _partyCtrl.text.trim();
                    await ref.read(debtsProvider.notifier).add(
                          partyId: _selectedPartyId,
                          party: pName,
                          kind: _kind,
                          amount: amt,
                        );
                    final linkedParty = _selectedPartyId == null
                        ? null
                        : parties.where((p) => p.id == _selectedPartyId).firstOrNull;
                    final dAmt = Decimal.parse(amt.toStringAsFixed(2));
                    final glAcct = linkedParty?.accountCode ??
                        ((_kind == 'payable' || _kind == 'pay') ? '2010' : '1100');
                    final lines = switch (_kind) {
                      'collect' => [
                          JournalLine(code: '1010', debit: dAmt, credit: Decimal.zero),
                          JournalLine(code: glAcct, debit: Decimal.zero, credit: dAmt),
                        ],
                      'pay' => [
                          JournalLine(code: glAcct, debit: dAmt, credit: Decimal.zero),
                          JournalLine(code: '1010', debit: Decimal.zero, credit: dAmt),
                        ],
                      'payable' => [
                          JournalLine(code: '5150', debit: dAmt, credit: Decimal.zero),
                          JournalLine(code: glAcct, debit: Decimal.zero, credit: dAmt),
                        ],
                      _ => [
                          JournalLine(code: glAcct, debit: dAmt, credit: Decimal.zero),
                          JournalLine(code: '4010', debit: Decimal.zero, credit: dAmt),
                        ],
                    };
                    final err = await ref.read(booksProvider.notifier).postEntryLines(
                          date: DateTime.now().toIso8601String().substring(0, 10),
                          desc: '$_kind: $pName',
                          lines: lines,
                        );
                    _amtCtrl.clear();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            err ?? (isAr ? 'تمت إضافة الحركة وترحيلها للأستاذ' : 'Saved & posted to GL'),
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.post_add_outlined, size: 18),
                  label: Text(isAr ? 'إضافة وترحيل' : 'Add & Post'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...debts.map(
            (d) => ListTile(
              title: Text('${d['party']} · ${d['kind']}'),
              subtitle: Text('${d['created_at']} · ${money((d['amount'] as num).toDouble(), cur: settings.cur)}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  final id = d['id'] as int?;
                  if (id != null) ref.read(debtsProvider.notifier).remove(id);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BankNoticesScreen extends ConsumerStatefulWidget {
  const BankNoticesScreen({super.key});

  @override
  ConsumerState<BankNoticesScreen> createState() => _BankNoticesScreenState();
}

class _BankNoticesScreenState extends ConsumerState<BankNoticesScreen> {
  final _ctrl = TextEditingController();
  String _err = '';
  bool _scanning = false;

  Future<void> _scanFromImage(ImageSource source) async {
    final isAr = ref.read(settingsProvider).isAr;
    setState(() {
      _scanning = true;
      _err = '';
    });
    try {
      final res = await NoticeOcrService.pickAndExtract(source);
      if (!mounted || res == null) return;
      await _showExtractedSummaryDialog(res, isAr);
    } catch (e) {
      if (mounted) {
        setState(() => _err = e.toString());
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _showExtractedSummaryDialog(ExtractedNoticeResult res, bool isAr) async {
    final p = res.parsed;
    var platform = (p?['platform'] ?? 'Bankak').toString();
    var direction = (p?['direction'] ?? 'in').toString();
    final amtCtrl = TextEditingController(
      text: p != null && ((p['amount'] as num?) ?? 0) > 0 ? p['amount'].toString() : '',
    );
    final refCtrl = TextEditingController(text: (p?['ref'] ?? '').toString());
    final partyCtrl = TextEditingController(text: (p?['party'] ?? '').toString());
    final dateCtrl = TextEditingController(
      text: (p?['date'] ?? DateTime.now().toIso8601String().substring(0, 10)).toString(),
    );
    final rawCtrl = TextEditingController(text: res.rawText);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (c, setSt) => AlertDialog(
          title: Text(isAr ? 'ملخص الإشعار المستخرج' : 'Extracted Notice Summary'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    File(res.imagePath),
                    height: 130,
                    cacheWidth: 720,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, size: 40),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: ['Bankak', 'Cashi', 'Fawry/Okash', 'Bank Transfer'].contains(platform)
                            ? platform
                            : 'Bankak',
                        decoration: InputDecoration(labelText: isAr ? 'المنصة' : 'Platform', isDense: true),
                        items: const [
                          DropdownMenuItem(value: 'Bankak', child: Text('Bankak / بنكك')),
                          DropdownMenuItem(value: 'Cashi', child: Text('Cashi / كاشي')),
                          DropdownMenuItem(value: 'Fawry/Okash', child: Text('Fawry / Okash')),
                          DropdownMenuItem(value: 'Bank Transfer', child: Text('Bank Transfer')),
                        ],
                        onChanged: (v) {
                          if (v != null) setSt(() => platform = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: direction,
                        decoration: InputDecoration(labelText: isAr ? 'الاتجاه' : 'Direction', isDense: true),
                        items: [
                          DropdownMenuItem(value: 'in', child: Text(isAr ? 'وارد (+)' : 'Incoming (+)')),
                          DropdownMenuItem(value: 'out', child: Text(isAr ? 'صادر (-)' : 'Outgoing (-)')),
                        ],
                        onChanged: (v) {
                          if (v != null) setSt(() => direction = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: amtCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: isAr ? 'المبلغ *' : 'Amount *', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: refCtrl,
                        decoration: InputDecoration(labelText: isAr ? 'رقم العملية / المرجع' : 'Reference', isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: partyCtrl,
                        decoration: InputDecoration(labelText: isAr ? 'الطرف / المستفيد' : 'Party', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: dateCtrl,
                        decoration: InputDecoration(labelText: isAr ? 'التاريخ' : 'Date', isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: rawCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: isAr ? 'النص المستخرج من الصورة' : 'Extracted OCR Text',
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(isAr ? 'إلغاء' : 'Cancel'),
            ),
            OutlinedButton(
              onPressed: () async {
                final amt = double.tryParse(a2e(amtCtrl.text).replaceAll(',', '').trim()) ?? 0.0;
                if (amt <= 0) return;
                final syntheticText =
                    '$platform ${direction == 'in' ? 'استلام وارد لحسابك' : 'تحويل صادر خصم'} '
                    '${amt.toStringAsFixed(2)} SDG '
                    '${refCtrl.text.trim().isNotEmpty ? 'Ref ${refCtrl.text.trim()}' : ''} '
                    '${partyCtrl.text.trim()} ${dateCtrl.text.trim()}';
                try {
                  await ref.read(bankNoticesProvider.notifier).analyzeAndSave(syntheticText);
                  await ref.read(receiptsProvider.notifier).add(
                        res.imagePath,
                        '$platform ${refCtrl.text.trim()} (${amt.toStringAsFixed(2)})',
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                } on CalcException catch (e) {
                  setState(() => _err = e.message);
                  if (ctx.mounted) Navigator.pop(ctx);
                }
              },
              child: Text(isAr ? 'حفظ فقط' : 'Save Only'),
            ),
            FilledButton(
              onPressed: () async {
                final amt = double.tryParse(a2e(amtCtrl.text).replaceAll(',', '').trim()) ?? 0.0;
                if (amt <= 0) return;
                final syntheticText =
                    '$platform ${direction == 'in' ? 'استلام وارد لحسابك' : 'تحويل صادر خصم'} '
                    '${amt.toStringAsFixed(2)} SDG '
                    '${refCtrl.text.trim().isNotEmpty ? 'Ref ${refCtrl.text.trim()}' : ''} '
                    '${partyCtrl.text.trim()} ${dateCtrl.text.trim()}';
                try {
                  final saved = await ref.read(bankNoticesProvider.notifier).analyzeAndSave(syntheticText);
                  await ref.read(receiptsProvider.notifier).add(
                        res.imagePath,
                        '$platform ${refCtrl.text.trim()} (${amt.toStringAsFixed(2)})',
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _postToJournal(saved, isAr);
                } on CalcException catch (e) {
                  setState(() => _err = e.message);
                  if (ctx.mounted) Navigator.pop(ctx);
                }
              },
              child: Text(isAr ? 'حفظ وترحيل للأستاذ' : 'Save & Post GL'),
            ),
          ],
        ),
      ),
    );

    amtCtrl.dispose();
    refCtrl.dispose();
    partyCtrl.dispose();
    dateCtrl.dispose();
    rawCtrl.dispose();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _postToJournal(Map<String, dynamic> n, bool isAr) async {
    final books = ref.read(booksProvider).valueOrNull;
    if (books == null) return;
    final amt = (n['amount'] as num).toDouble();
    final isIn = n['direction'] == 'in';
    final acctCode = (n['acct_code'] as String?) ?? (isIn ? '4010' : '5150');
    final lines = isIn
        ? [
            ['1020', amt, 0.0],
            [acctCode, 0.0, amt],
          ]
        : [
            [acctCode, amt, 0.0],
            ['1020', 0.0, amt],
          ];
    final entry = books.validateEntry(
      (n['date'] as String?) ?? DateTime.now().toIso8601String().substring(0, 10),
      '${n['platform']} ${n['ref'] ?? ''}'.trim(),
      lines,
    );
    await ref.read(booksProvider.notifier).postEntry(entry);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isAr ? 'تم ترحيل القيد #${entry.id}' : 'Posted Entry #${entry.id}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final notices = ref.watch(bankNoticesProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final summary = summarizeBankNotices(notices);

    return Scaffold(
      appBar: AppBar(title: Text(isAr ? 'محلل إشعارات البنوك' : 'Bank Notice Analyzer')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _scanning ? null : () => _scanFromImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(isAr ? 'تصوير الإشعار (كاميرا)' : 'Scan via Camera'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _scanning ? null : () => _scanFromImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(isAr ? 'صورة من المعرض' : 'Pick from Gallery'),
                ),
              ),
            ],
          ),
          if (_scanning) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _ctrl,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: isAr ? 'الصق نص إشعار بنكك / كاشي / فوري' : 'Paste bank SMS / notification',
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () async {
              try {
                await ref.read(bankNoticesProvider.notifier).analyzeAndSave(_ctrl.text);
                _ctrl.clear();
                setState(() => _err = '');
              } on CalcException catch (e) {
                setState(() => _err = e.message);
              }
            },
            child: Text(isAr ? 'تحليل وحفظ' : 'Analyze & Save'),
          ),
          if (_err.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_err, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '${isAr ? 'الوارد' : 'In'}: ${numf((summary['total_in'] as num).toDouble())} | '
                '${isAr ? 'الصادر' : 'Out'}: ${numf((summary['total_out'] as num).toDouble())} | '
                '${isAr ? 'الصافي' : 'Net'}: ${numf((summary['net'] as num).toDouble())}',
              ),
            ),
          ),
          const SizedBox(height: 10),
          ...notices.map(
            (n) => Card(
              child: ListTile(
                leading: Icon(
                  n['direction'] == 'in' ? Icons.arrow_downward_outlined : Icons.arrow_upward_outlined,
                  color: n['direction'] == 'in'
                      ? BayanSemanticColors.of(context).success
                      : BayanSemanticColors.of(context).danger,
                ),
                title: Text('${n['platform']} · ${numf((n['amount'] as num).toDouble())}'),
                subtitle: Text('${n['acct_code']} ${n['acct_name']} · ${n['date']}'),
                trailing: IconButton(
                  tooltip: isAr ? 'ترحيل لقيد يومية' : 'Post to Journal',
                  icon: const Icon(Icons.post_add_outlined),
                  onPressed: () => _postToJournal(n, isAr),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
