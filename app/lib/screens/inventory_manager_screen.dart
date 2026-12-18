import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/export_service.dart';
import '../theme/bayan_theme.dart';

class InventoryManagerScreen extends ConsumerStatefulWidget {
  const InventoryManagerScreen({super.key});

  @override
  ConsumerState<InventoryManagerScreen> createState() => _InventoryManagerScreenState();
}

class _InventoryManagerScreenState extends ConsumerState<InventoryManagerScreen> {
  String _query = '';
  bool _lowOnly = false;

  Future<void> _showItemDialog({InventoryItem? existing}) async {
    final settings = ref.read(settingsProvider);
    final isAr = settings.isAr;
    final skuCtrl = TextEditingController(text: existing?.sku ?? '');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final unitCtrl = TextEditingController(text: existing?.unit ?? 'pcs');
    final costCtrl = TextEditingController(
      text: existing != null ? existing.costPrice.toString() : '0',
    );
    final saleCtrl = TextEditingController(
      text: existing != null ? existing.salePrice.toString() : '0',
    );
    final qtyCtrl = TextEditingController(
      text: existing != null ? existing.qtyOnHand.toString() : '0',
    );
    final minCtrl = TextEditingController(
      text: existing != null ? existing.minStock.toString() : '5',
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null
              ? (isAr ? 'إضافة صنف للمخزون' : 'New Inventory Item')
              : (isAr ? 'تعديل الصنف' : 'Edit Item'),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: skuCtrl,
                decoration: InputDecoration(labelText: isAr ? 'الكود (SKU)' : 'SKU / Code'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(labelText: isAr ? 'اسم الصنف *' : 'Item Name *'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: unitCtrl,
                decoration: InputDecoration(labelText: isAr ? 'الوحدة' : 'Unit (pcs, kg, box)'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: costCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: isAr ? 'التكلفة' : 'Cost Price'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: saleCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: isAr ? 'سعر البيع' : 'Sale Price'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      enabled: existing == null,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: isAr ? 'الكمية الافتتاحية' : 'Opening Qty',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: minCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: isAr ? 'حد التنبيه' : 'Min Stock'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final cost = double.tryParse(a2e(costCtrl.text).trim()) ?? 0.0;
              final sale = double.tryParse(a2e(saleCtrl.text).trim()) ?? 0.0;
              final qty = double.tryParse(a2e(qtyCtrl.text).trim()) ?? 0.0;
              final min = double.tryParse(a2e(minCtrl.text).trim()) ?? 0.0;
              await ref.read(inventoryItemsProvider.notifier).save(
                    id: existing?.id,
                    sku: skuCtrl.text.trim(),
                    name: name,
                    unit: unitCtrl.text.trim().isEmpty ? 'pcs' : unitCtrl.text.trim(),
                    costPrice: cost,
                    salePrice: sale,
                    qtyOnHand: existing?.qtyOnHand ?? qty,
                    minStock: min,
                  );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(isAr ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    );

    skuCtrl.dispose();
    nameCtrl.dispose();
    unitCtrl.dispose();
    costCtrl.dispose();
    saleCtrl.dispose();
    qtyCtrl.dispose();
    minCtrl.dispose();
  }

  Future<void> _showStocktakeDialog(InventoryItem item) async {
    final isAr = ref.read(settingsProvider).isAr;
    final countedCtrl = TextEditingController(text: item.qtyOnHand.toString());
    final noteCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAr ? 'جرد وتعديل الكمية: ${item.name}' : 'Stocktake: ${item.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${isAr ? 'الرصيد الدفتري الحالي' : 'Book Qty'}: ${item.qtyOnHand} ${item.unit}',
            ),
            const SizedBox(height: 10),
            TextField(
              controller: countedCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: isAr ? 'الكمية الفعلية المعدودة' : 'Physical Counted Qty',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteCtrl,
              decoration: InputDecoration(
                labelText: isAr ? 'سبب التسوية' : 'Adjustment Reason',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final counted = double.tryParse(a2e(countedCtrl.text).trim());
              if (counted == null) return;
              final err = await ref.read(inventoryItemsProvider.notifier).adjustStocktake(
                    item: item,
                    countedQty: counted,
                    note: noteCtrl.text.trim().isEmpty ? 'Stocktake' : noteCtrl.text.trim(),
                  );
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      err ??
                          (isAr
                              ? 'تمت تسوية المخزون وترحيل قيد الفروقات'
                              : 'Stocktake saved & variance posted to GL'),
                    ),
                  ),
                );
              }
            },
            child: Text(isAr ? 'اعتماد الجرد' : 'Post Stocktake'),
          ),
        ],
      ),
    );

    countedCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showMovementsSheet(InventoryItem item) async {
    final settings = ref.read(settingsProvider);
    final isAr = settings.isAr;
    final db = ref.read(databaseProvider);
    final moves = await db.loadStockMovements(itemId: item.id);
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (_, sc) {
          final sem = BayanSemanticColors.of(ctx);
          return Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${isAr ? 'حركة الصنف' : 'Stock Card'}: ${item.name}',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: moves.isEmpty
                      ? Center(child: Text(isAr ? 'لا توجد حركات مسجلة.' : 'No movements recorded.'))
                      : ListView.builder(
                          controller: sc,
                          itemCount: moves.length,
                          itemBuilder: (_, i) {
                            final m = moves[i];
                            final isPlus = ((m['qty_delta'] as num?) ?? 0).toDouble() >= 0;
                            return ListTile(
                              dense: true,
                              leading: Icon(
                                isPlus ? Icons.add_circle_outline : Icons.remove_circle_outline,
                                color: isPlus ? sem.success : sem.warning,
                              ),
                              title: Text('${(m['doc_type'] ?? '').toString()} · ${isPlus ? '+' : ''}${((m['qty_delta'] as num?) ?? 0).toDouble()} ${item.unit}'),
                              subtitle: Text('${(m['created_at'] ?? '').toString()} · ${(m['note'] ?? '').toString()}'),
                              trailing: Text(
                                settings.fmtNum(money(((m['total_cost'] as num?) ?? 0).toDouble(), cur: settings.cur)),
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(inventoryItemsProvider);
    final settings = ref.watch(settingsProvider);
    final isAr = settings.isAr;
    final theme = Theme.of(context);
    final sem = BayanSemanticColors.of(context);

    final lowCount = items.where((it) => it.isLowStock).length;
    final totalValue = items.fold<double>(0.0, (s, it) => s + (it.qtyOnHand * it.costPrice));

    final q = _query.trim().toLowerCase();
    final filtered = items.where((it) {
      if (_lowOnly && !it.isLowStock) return false;
      if (q.isEmpty) return true;
      return it.name.toLowerCase().contains(q) || it.sku.toLowerCase().contains(q);
    }).toList();

    List<List<dynamic>> buildExportRows() => [
          [isAr ? 'عدد الأصناف' : 'Total Items', '${items.length}'],
          [isAr ? 'قيمة المخزون بالتكلفة' : 'Inventory Value', money(totalValue, cur: settings.cur), true],
          [isAr ? 'تنبيهات الحد الأدنى' : 'Low Stock Alerts', '$lowCount'],
          ['TABLE_HEADER', ['SKU', 'Name', 'Unit', 'Qty', 'Cost', 'Sale', 'Value']],
          ...filtered.map(
            (it) => [
              'TABLE_ROW',
              [
                it.sku,
                it.name,
                it.unit,
                it.qtyOnHand.toStringAsFixed(2),
                it.costPrice.toStringAsFixed(2),
                it.salePrice.toStringAsFixed(2),
                (it.qtyOnHand * it.costPrice).toStringAsFixed(2),
              ],
            ],
          ),
        ];

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'إدارة المخزون الفعلي' : 'Perpetual Inventory'),
        actions: [
          IconButton(
            tooltip: 'Excel (.xlsx)',
            icon: const Icon(Icons.table_view_outlined),
            onPressed: () => BayanExportService.shareReportXlsx(
              title: isAr ? 'تقرير المخزون الفعلي' : 'Inventory Stock Report',
              companyName: settings.companyName,
              companyTaxId: settings.companyTaxId,
              rows: buildExportRows(),
              filename: 'bayan_stock.xlsx',
            ),
          ),
          IconButton(
            tooltip: 'PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => BayanExportService.shareReportPdf(
              title: isAr ? 'تقرير المخزون الفعلي' : 'Inventory Stock Report',
              companyName: settings.companyName,
              companyTaxId: settings.companyTaxId,
              rows: buildExportRows(),
              filename: 'bayan_stock.pdf',
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showItemDialog(),
        icon: const Icon(Icons.add_box_outlined),
        label: Text(isAr ? 'صنف جديد' : 'New Item'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        Text(isAr ? 'الأصناف' : 'Items', style: theme.textTheme.labelSmall),
                        Text(
                          settings.fmtNum('${items.length}'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        Text(isAr ? 'قيمة المخزون' : 'Stock Value', style: theme.textTheme.labelSmall),
                        Text(
                          settings.fmtNum(money(totalValue, cur: settings.cur)),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        Text(isAr ? 'حد أدنى' : 'Low Stock', style: theme.textTheme.labelSmall),
                        Text(
                          settings.fmtNum('$lowCount'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: lowCount > 0 ? sem.danger : sem.success,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search_outlined),
                      hintText: isAr ? 'بحث بالاسم أو الكود...' : 'Search item or SKU...',
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(isAr ? 'نواقص ($lowCount)' : 'Low ($lowCount)'),
                  selected: _lowOnly,
                  onSelected: (v) => setState(() => _lowOnly = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      isAr
                          ? 'لا توجد أصناف مطابقة. أضف أول صنف!'
                          : 'No matching items. Add your first item!',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 80),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final it = filtered[i];
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: (it.isLowStock ? sem.danger : theme.colorScheme.primary)
                                .withOpacity(0.15),
                            child: Icon(
                              it.isLowStock ? Icons.warning_amber_outlined : Icons.inventory_2_outlined,
                              color: it.isLowStock ? sem.danger : theme.colorScheme.primary,
                            ),
                          ),
                          title: Text(
                            '${it.sku.isNotEmpty ? '[${it.sku}] ' : ''}${it.name}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            settings.fmtNum(
                              '${isAr ? 'الكمية' : 'Qty'}: ${it.qtyOnHand} ${it.unit} · '
                              '${isAr ? 'التكلفة' : 'Cost'}: ${money(it.costPrice, cur: settings.cur)} · '
                              '${isAr ? 'البيع' : 'Sale'}: ${money(it.salePrice, cur: settings.cur)}',
                            ),
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (act) {
                              if (act == 'stocktake') _showStocktakeDialog(it);
                              if (act == 'moves') _showMovementsSheet(it);
                              if (act == 'edit') _showItemDialog(existing: it);
                              if (act == 'delete') {
                                ref.read(inventoryItemsProvider.notifier).remove(it.id);
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'stocktake',
                                child: Text(isAr ? 'جرد وتعديل الكمية' : 'Physical Stocktake'),
                              ),
                              PopupMenuItem(
                                value: 'moves',
                                child: Text(isAr ? 'سجل الحركات' : 'Stock Movements'),
                              ),
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(isAr ? 'تعديل البيانات' : 'Edit Item'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(isAr ? 'حذف' : 'Delete'),
                              ),
                            ],
                          ),
                          onTap: () => _showMovementsSheet(it),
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
