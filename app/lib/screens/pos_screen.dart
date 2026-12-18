import 'dart:async';
import 'dart:convert';
import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../data/app_database.dart';
import '../providers/app_providers.dart';
import '../services/export_service.dart';
import '../widgets/bayan_ui.dart';

String buildZatcaQrBase64({
  required String sellerName,
  required String vatNumber,
  required String isoTimestamp,
  required double totalWithVat,
  required double vatAmount,
}) {
  final fields = <String, String>{'1': sellerName, '2': vatNumber, '3': isoTimestamp, '4': totalWithVat.toStringAsFixed(2), '5': vatAmount.toStringAsFixed(2)};
  final bytes = <int>[];
  for (final e in fields.entries) { final value = utf8.encode(e.value); bytes..add(int.parse(e.key))..add(value.length)..addAll(value); }
  return base64Encode(bytes);
}


class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final _searchCtrl = TextEditingController();
  final _discCtrl = TextEditingController(text: '0');
  final Map<int, double> _cartQty = {};
  int? _partyId;
  String _payMode = 'cash';
  bool _busy = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _discCtrl.dispose();
    super.dispose();
  }

  void _addByBarcodeOrQuery(String raw, List<InventoryItem> items, bool isAr) {
    final q = raw.trim().toLowerCase();
    if (q.isEmpty) return;
    final exactSku = items.where((i) => i.sku.trim().toLowerCase() == q).firstOrNull;
    final match = exactSku ??
        items.where((i) => i.name.toLowerCase().contains(q) || i.sku.toLowerCase().contains(q)).firstOrNull;
    if (match != null) {
      setState(() {
        _cartQty[match.id] = (_cartQty[match.id] ?? 0) + 1;
        if (exactSku != null) _searchCtrl.clear();
      });
    } else {
      showBayanSnack(context, isAr ? 'لم يتم العثور على صنف مطابق' : 'No matching item found');
    }
  }

  Future<void> _openCameraScanner(List<InventoryItem> items, bool isAr) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.black,
      builder: (ctx) => _PosBarcodeScannerSheet(
        isAr: isAr,
        database: ref.read(databaseProvider),
        companyId: ref.read(companiesProvider).active.id,
        onCodeDetected: (code) {
          final q = code.trim().toLowerCase();
          if (q.isEmpty) return false;
          final exactSku = items.where((i) => i.sku.trim().toLowerCase() == q).firstOrNull;
          final match = exactSku ??
              items.where((i) => i.name.toLowerCase().contains(q) || i.sku.toLowerCase().contains(q)).firstOrNull;
          if (match == null) {
            showBayanSnack(
              context,
              isAr ? 'لا يوجد صنف بالباركود: $code' : 'No item matches barcode: $code',
            );
            return false;
          }
          setState(() {
            _cartQty[match.id] = (_cartQty[match.id] ?? 0) + 1;
          });
          showBayanSnack(
            context,
            isAr ? 'تمت إضافة: ${match.name}' : 'Added: ${match.name}',
            icon: Icons.check_circle_outline,
          );
          return true;
        },
      ),
    );
  }

  Future<void> _printThermalReceipt({
    required String companyName,
    required String taxId,
    required String currency,
    required String customerName,
    required List<(String name, double qty, double price)> lines,
    required double total,
    required double vat,
    required String invoiceNo,
  }) async {
    final pdfTheme = await BayanExportService.loadPdfTheme();
    final doc = pw.Document(theme: pdfTheme);
    final qrData = buildZatcaQrBase64(
      sellerName: companyName.isEmpty ? 'Bayan Pro POS' : companyName,
      vatNumber: taxId.isEmpty ? '000000000000000' : taxId,
      isoTimestamp: DateTime.now().toIso8601String(),
      totalWithVat: total,
      vatAmount: vat,
    );
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(8),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Center(
              child: pw.Text(
                companyName.isEmpty ? 'Bayan Pro POS' : companyName,
                style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
              ),
            ),
            if (taxId.isNotEmpty)
              pw.Center(child: pw.Text('VAT: $taxId', style: const pw.TextStyle(fontSize: 8))),
            pw.Center(child: pw.Text('Receipt $invoiceNo', style: const pw.TextStyle(fontSize: 9))),
            pw.Text('Customer: $customerName', style: const pw.TextStyle(fontSize: 8)),
            pw.Divider(),
            for (final l in lines)
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text('${l.$1} x${l.$2.toStringAsFixed(l.$2 == l.$2.roundToDouble() ? 0 : 2)}',
                        style: const pw.TextStyle(fontSize: 8)),
                  ),
                  pw.Text((l.$2 * l.$3).toStringAsFixed(2), style: const pw.TextStyle(fontSize: 8)),
                ],
              ),
            pw.Divider(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('VAT:', style: const pw.TextStyle(fontSize: 9)),
                pw.Text('${vat.toStringAsFixed(2)} $currency', style: const pw.TextStyle(fontSize: 9)),
              ],
            ),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('TOTAL:', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                pw.Text(
                  '${total.toStringAsFixed(2)} $currency',
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Center(
              child: pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                data: qrData,
                width: 72,
                height: 72,
              ),
            ),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  Future<void> _checkout(
    List<InventoryItem> items,
    List<Party> customers,
    SettingsState settings, {
    required bool printReceipt,
  }) async {
    final isAr = settings.isAr;
    if (!RolePermissions.canPost(ref.read(activeUserProvider).role)) {
      showBayanSnack(
        context,
        isAr ? 'دورك الحالي للقراءة فقط لا يسمح بالبيع والترحيل' : 'Read-only role cannot complete POS sales',
      );
      return;
    }
    if (_cartQty.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final selectedLines = <List<dynamic>>[];
      final selectedIds = <int?>[];
      final receiptLines = <(String, double, double)>[];
      for (final entry in _cartQty.entries) {
        final item = items.where((i) => i.id == entry.key).firstOrNull;
        if (item == null || entry.value <= 0) continue;
        selectedLines.add([item.name, entry.value, item.salePrice]);
        selectedIds.add(item.id);
        receiptLines.add((item.name, entry.value, item.salePrice));
      }
      if (selectedLines.isEmpty) return;

      final discVal = (double.tryParse(_discCtrl.text.trim()) ?? 0.0).clamp(0.0, 100.0);
      final party = customers.where((c) => c.id == _partyId).firstOrNull;
      final customerName = party?.name ?? (isAr ? 'عميل نقدي (POS)' : 'Walk-in Customer');

      final calc = calcInvoice(
        selectedLines,
        discVal: discVal,
        discMode: '%',
        taxRate: settings.taxRate,
      );

      final err = await ref.read(invoicesProvider.notifier).add(
            partyId: party?.id,
            customer: customerName,
            docType: 'sale',
            payMode: _payMode,
            items: selectedLines,
            itemIds: selectedIds,
            discVal: discVal,
            discMode: '%',
            taxRate: settings.taxRate,
            autoPost: true,
          );
      if (!mounted) return;
      if (err != null) {
        showBayanSnack(context, err);
        return;
      }

      final invNo = 'POS-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
      setState(() {
        _cartQty.clear();
        _discCtrl.text = '0';
      });
      showBayanSnack(
        context,
        isAr ? 'تم إتمام البيع وترحيل القيد والمخزون' : 'Sale completed & posted to GL/Inventory',
        icon: Icons.check_circle_outline,
      );

      if (printReceipt) {
        await _printThermalReceipt(
          companyName: settings.companyName,
          taxId: settings.companyTaxId,
          currency: settings.cur,
          customerName: customerName,
          lines: receiptLines,
          total: calc['total'] ?? 0.0,
          vat: calc['tax'] ?? 0.0,
          invoiceNo: invNo,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final items = ref.watch(inventoryItemsProvider);
    final customers = ref.watch(partiesProvider).where((p) => p.kind == 'customer').toList();
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? items
        : items
            .where((i) => i.name.toLowerCase().contains(q) || i.sku.toLowerCase().contains(q))
            .toList();

    final cartLines = <List<dynamic>>[];
    for (final e in _cartQty.entries) {
      final item = items.where((i) => i.id == e.key).firstOrNull;
      if (item != null && e.value > 0) {
        cartLines.add([item.name, e.value, item.salePrice]);
      }
    }
    final discVal = (double.tryParse(_discCtrl.text.trim()) ?? 0.0).clamp(0.0, 100.0);
    final calc = calcInvoice(
      cartLines,
      discVal: discVal,
      discMode: '%',
      taxRate: settings.taxRate,
    );
    final total = calc['total'] ?? 0.0;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'نقطة البيع السريعة (POS)' : 'Quick POS & Barcode'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.qr_code_scanner_outlined),
                      hintText: isAr ? 'امسح الباركود (SKU) أو ابحث عن صنف...' : 'Scan barcode (SKU) or search item...',
                      isDense: true,
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_searchCtrl.text.isNotEmpty)
                            IconButton(
                              tooltip: isAr ? 'مسح' : 'Clear',
                              icon: const Icon(Icons.clear_outlined, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            ),
                          IconButton(
                            tooltip: isAr ? 'مسح بالكاميرا' : 'Scan with Camera',
                            icon: const Icon(Icons.camera_alt_outlined),
                            onPressed: () => _openCameraScanner(items, isAr),
                          ),
                        ],
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (v) => _addByBarcodeOrQuery(v, items, isAr),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: _payMode,
                  items: [
                    DropdownMenuItem(value: 'cash', child: Text(isAr ? 'نقدي' : 'Cash')),
                    DropdownMenuItem(value: 'bank', child: Text(isAr ? 'بنك' : 'Bank')),
                    DropdownMenuItem(value: 'credit', child: Text(isAr ? 'آجل' : 'Credit')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _payMode = v);
                  },
                ),
              ],
            ),
          ),
          if (customers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      value: customers.any((c) => c.id == _partyId) ? _partyId : null,
                      isDense: true,
                      decoration: InputDecoration(
                        labelText: isAr ? 'العميل (اختياري)' : 'Customer (optional)',
                      ),
                      items: [
                        DropdownMenuItem<int?>(
                          value: null,
                          child: Text(isAr ? 'عميل نقدي (مباشر)' : 'Walk-in Customer'),
                        ),
                        for (final c in customers)
                          DropdownMenuItem<int?>(value: c.id, child: Text(c.name)),
                      ],
                      onChanged: (v) => setState(() => _partyId = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 90,
                    child: TextField(
                      controller: _discCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: isAr ? 'خصم %' : 'Disc %', isDense: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: filtered.isEmpty
                ? EmptyState(
                    icon: Icons.point_of_sale_outlined,
                    title: isAr ? 'لا توجد أصناف في المخزون' : 'No inventory items yet',
                    message: isAr
                        ? 'أضف أصنافاً من إدارة المخزون الفعلي لتظهر هنا للبيع السريع.'
                        : 'Add items in Perpetual Inventory to sell them here.',
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 200,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.15,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final item = filtered[i];
                      final qtyInCart = _cartQty[item.id] ?? 0;
                      return Card(
                        elevation: qtyInCart > 0 ? 3 : 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: qtyInCart > 0 ? cs.primary : cs.onSurface.withValues(alpha: 0.1),
                            width: qtyInCart > 0 ? 1.8 : 1,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => setState(() => _cartQty[item.id] = qtyInCart + 1),
                          onLongPress: qtyInCart > 0
                              ? () => setState(() {
                                    if (qtyInCart <= 1) {
                                      _cartQty.remove(item.id);
                                    } else {
                                      _cartQty[item.id] = qtyInCart - 1;
                                    }
                                  })
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    if (item.sku.isNotEmpty)
                                      Flexible(
                                        child: Text(
                                          item.sku,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 10, color: Theme.of(context).hintColor),
                                        ),
                                      ),
                                    if (qtyInCart > 0)
                                      CircleAvatar(
                                        radius: 12,
                                        backgroundColor: cs.primary,
                                        child: Text(
                                          '${qtyInCart.toInt()}',
                                          style: TextStyle(fontSize: 11, color: cs.onPrimary, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                  ],
                                ),
                                Text(
                                  item.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      money(item.salePrice, cur: settings.cur),
                                      style: TextStyle(fontWeight: FontWeight.w800, color: cs.primary),
                                    ),
                                    Text(
                                      '${item.qtyOnHand}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: item.isLowStock ? cs.error : Theme.of(context).hintColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            decoration: BoxDecoration(
              color: cs.surface,
              border: Border(top: BorderSide(color: cs.onSurface.withValues(alpha: 0.1))),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isAr ? 'الإجمالي شامل الضريبة' : 'Total incl. VAT',
                          style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
                        ),
                        Text(
                          money(total, cur: settings.cur),
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: cs.primary),
                        ),
                      ],
                    ),
                  ),
                  if (_cartQty.isNotEmpty)
                    IconButton(
                      tooltip: isAr ? 'إفراغ السلة' : 'Clear Cart',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => setState(() => _cartQty.clear()),
                    ),
                  OutlinedButton.icon(
                    onPressed: _cartQty.isEmpty || _busy
                        ? null
                        : () => _checkout(items, customers, settings, printReceipt: false),
                    icon: const Icon(Icons.check_outlined, size: 18),
                    label: Text(isAr ? 'بيع' : 'Sell'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _cartQty.isEmpty || _busy
                        ? null
                        : () => _checkout(items, customers, settings, printReceipt: true),
                    icon: const Icon(Icons.print_outlined, size: 18),
                    label: Text(isAr ? 'بيع وطباعة' : 'Sell & Print'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PosBarcodeScannerSheet extends StatefulWidget {
  const _PosBarcodeScannerSheet({
    required this.isAr,
    required this.database,
    required this.companyId,
    required this.onCodeDetected,
  });

  final bool isAr;
  final AppDatabase database;
  final String companyId;
  final bool Function(String code) onCodeDetected;

  @override
  State<_PosBarcodeScannerSheet> createState() => _PosBarcodeScannerSheetState();
}

class _PosBarcodeScannerSheetState extends State<_PosBarcodeScannerSheet>
    with WidgetsBindingObserver {
  late final MobileScannerController _controller;
  bool _continuous = false;
  bool _torchOn = false;
  bool _starting = false;
  String? _cameraError;
  bool _historyLoading = true;
  List<Map<String, dynamic>> _history = const [];
  String? _lastCode;
  DateTime _lastScanAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = MobileScannerController(
      autoStart: false,
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );
    _loadHistory();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startCamera());
  }

  Future<void> _loadHistory() async {
    try {
      final history = await widget.database.loadBarcodeScanHistory(
        companyId: widget.companyId,
        limit: 8,
      );
      if (mounted) {
        setState(() {
          _history = history;
          _historyLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _historyLoading = false);
    }
  }

  Future<void> _saveScan(String code) async {
    await widget.database.addBarcodeScanHistory(
      barcode: code,
      companyId: widget.companyId,
      source: 'camera',
    );
    await _loadHistory();
  }

  Future<void> _clearHistory() async {
    await widget.database.clearBarcodeScanHistory(companyId: widget.companyId);
    if (mounted) setState(() => _history = const []);
  }

  Future<void> _startCamera() async {
    if (!mounted || _starting) return;
    _starting = true;
    try {
      await _controller.start();
      if (mounted) setState(() => _cameraError = null);
    } catch (error) {
      if (mounted) {
        setState(() => _cameraError = error.toString());
      }
    } finally {
      _starting = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted || _starting) return;
    switch (state) {
      case AppLifecycleState.resumed:
        if (_controller.value.hasCameraPermission) {
          unawaited(_startCamera());
        }
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        unawaited(_controller.stop());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller.dispose());
    super.dispose();
  }

  void _handleCapture(BarcodeCapture capture) {
    final now = DateTime.now();
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim() ?? '';
      if (raw.isEmpty) continue;
      if (_lastCode == raw && now.difference(_lastScanAt).inMilliseconds < 1400) {
        continue;
      }
      _lastCode = raw;
      _lastScanAt = now;
      unawaited(_saveScan(raw));
      final matched = widget.onCodeDetected(raw);
      if (mounted) {
        setState(() {});
      }
      if (!_continuous && matched && mounted) {
        Navigator.of(context).pop();
      }
      break;
    }
  }

  String _scanTime(Object? value) {
    final raw = value?.toString() ?? '';
    if (raw.length >= 16) return raw.substring(11, 16);
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: Container(
        height: MediaQuery.of(context).size.height * 0.84,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.primary.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.qr_code_scanner_outlined, color: colors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr ? 'مسح باركود الصنف' : 'Scan Item Barcode',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        Text(
                          isAr ? 'وجّه الكاميرا نحو الرمز' : 'Point the camera at a code',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: isAr ? 'إغلاق' : 'Close',
                    icon: const Icon(Icons.close_outlined),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: MobileScanner(
                      controller: _controller,
                      onDetect: _handleCapture,
                      errorBuilder: (ctx, error, child) => Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 42),
                              const SizedBox(height: 12),
                              Text(
                                isAr
                                    ? 'تعذّر تشغيل الكاميرا. تأكد من منح الصلاحية.'
                                    : 'Unable to start the camera. Check permission.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white70),
                              ),
                              if (_cameraError != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _cameraError!,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                                ),
                              ],
                              const SizedBox(height: 14),
                              OutlinedButton.icon(
                                onPressed: _starting ? null : _startCamera,
                                icon: const Icon(Icons.refresh_outlined),
                                label: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        width: 248,
                        height: 156,
                        decoration: BoxDecoration(
                          border: Border.all(color: colors.primary, width: 2.5),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(color: colors.primary.withOpacity(0.24), blurRadius: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    left: 14,
                    right: 14,
                    child: _historyCard(context, colors, isAr),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.72),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _lastCode == null
                                  ? (isAr ? 'وجّه الكاميرا نحو باركود الصنف' : 'Point the camera at an item barcode')
                                  : (isAr ? 'آخر مسح: $_lastCode' : 'Last scan: $_lastCode'),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(isAr ? 'متواصل' : 'Continuous', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          Switch(
                            value: _continuous,
                            onChanged: (v) => setState(() => _continuous = v),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await _controller.toggleTorch();
                        if (mounted) setState(() => _torchOn = !_torchOn);
                      },
                      icon: Icon(_torchOn ? Icons.flash_on_outlined : Icons.flash_off_outlined),
                      label: Text(isAr ? 'الفلاش' : 'Torch'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _controller.switchCamera(),
                      icon: const Icon(Icons.cameraswitch_outlined),
                      label: Text(isAr ? 'تبديل الكاميرا' : 'Switch'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _historyCard(BuildContext context, ColorScheme colors, bool isAr) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_outlined, color: Colors.white70, size: 18),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  isAr ? 'آخر عمليات المسح' : 'Recent scans',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
              if (_history.isNotEmpty)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: isAr ? 'مسح السجل' : 'Clear history',
                  icon: const Icon(Icons.delete_outline, color: Colors.white70, size: 18),
                  onPressed: _clearHistory,
                ),
            ],
          ),
          if (_historyLoading)
            const LinearProgressIndicator(minHeight: 2)
          else if (_history.isEmpty)
            Text(
              isAr ? 'سيظهر هنا آخر باركود تم مسحه' : 'Your recent scans will appear here',
              style: const TextStyle(color: Colors.white60, fontSize: 11),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 108),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _history.length,
                itemBuilder: (context, index) {
                  final entry = _history[index];
                  final itemName = entry['item_name']?.toString() ?? '';
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        const Icon(Icons.qr_code_2_outlined, color: Colors.white60, size: 16),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            itemName.isEmpty ? entry['barcode'].toString() : itemName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        ),
                        Text(
                          _scanTime(entry['scanned_at']),
                          style: const TextStyle(color: Colors.white54, fontSize: 10),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

}
