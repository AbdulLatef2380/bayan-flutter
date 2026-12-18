import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../data/bayan_pro_importer.dart';
import '../providers/app_providers.dart';
import '../services/export_service.dart';
import '../services/import_backup_service.dart';

class ExportsHubScreen extends ConsumerStatefulWidget {
  const ExportsHubScreen({super.key});

  @override
  ConsumerState<ExportsHubScreen> createState() => _ExportsHubScreenState();
}

class _ExportsHubScreenState extends ConsumerState<ExportsHubScreen> {
  List<File> _files = [];
  bool _busy = false;
  String _importKind = 'journal';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final files = await BayanExportService.listExportedFiles();
    if (mounted) setState(() => _files = files);
  }

  Future<void> _exportAll(bool isAr) async {
    setState(() => _busy = true);
    try {
      final books = ref.read(booksProvider).valueOrNull ??
          await ref.read(databaseProvider).loadAccountingBooks();
      final s = ref.read(settingsProvider);
      final files = await BayanExportService.exportAllAccounting(
        books: books,
        currency: s.cur,
        isAr: isAr,
        companyName: s.companyName,
        companyTaxId: s.companyTaxId,
      );
      final user = ref.read(activeUserProvider);
      await ref.read(databaseProvider).addAuditLog(
            actorName: user.name,
            actorRole: user.role,
            action: 'EXPORT_ALL_TABULAR',
            entityType: 'export',
            entityId: '0',
            summary: '${files.length} CSV/XLSX files',
          );
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAr
                ? 'تم تصدير ${files.length} ملفات (CSV + Excel)'
                : 'Exported ${files.length} files (CSV + Excel)'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportZip(bool isAr) async {
    if (!RolePermissions.canManageUsers(ref.read(activeUserProvider).role)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(isAr
                  ? 'صلاحية المالك مطلوبة لتصدير الأرشيف الكامل'
                  : 'Owner permission required for full backup ZIP')),
        );
      }
      return;
    }
    setState(() => _busy = true);
    try {
      final db = ref.read(databaseProvider);
      final books = ref.read(booksProvider).valueOrNull ??
          await ref.read(databaseProvider).loadAccountingBooks();
      final s = ref.read(settingsProvider);
      final jsonBackup = await BayanProImporter.exportJson(db);
      final zipFile = await BayanExportService.writeExportZip(
        books: books,
        currency: s.cur,
        isAr: isAr,
        jsonBackup: jsonBackup,
        companyName: s.companyName,
        companyTaxId: s.companyTaxId,
      );
      await _refresh();
      await Share.shareXFiles([XFile(zipFile.path)],
          subject: 'Bayan Pro Archive');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportQrPdf(bool isAr) async {
    setState(() => _busy = true);
    try {
      final books = ref.read(booksProvider).valueOrNull ??
          await ref.read(databaseProvider).loadAccountingBooks();
      final s = ref.read(settingsProvider);
      final file = await BayanExportService.exportQrCodeSummaryPdf(
        books: books,
        currency: s.cur,
        companyName: s.companyName,
        companyTaxId: s.companyTaxId,
      );
      final user = ref.read(activeUserProvider);
      await ref.read(databaseProvider).addAuditLog(
            actorName: user.name,
            actorRole: user.role,
            action: 'EXPORT_QR_PDF',
            entityType: 'export',
            entityId: '0',
            summary: 'bayan_summary_qr.pdf',
          );
      await _refresh();
      await Share.shareXFiles([XFile(file.path)],
          subject: 'Bayan Pro QR Summary');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportBarcodePdf(bool isAr) async {
    setState(() => _busy = true);
    try {
      final books = ref.read(booksProvider).valueOrNull ??
          await ref.read(databaseProvider).loadAccountingBooks();
      final items = ref.read(inventoryItemsProvider);
      final s = ref.read(settingsProvider);
      final file = await BayanExportService.exportBarcodeSheetPdf(
        books: books,
        items: items,
        currency: s.cur,
        companyName: s.companyName,
      );
      final user = ref.read(activeUserProvider);
      await ref.read(databaseProvider).addAuditLog(
            actorName: user.name,
            actorRole: user.role,
            action: 'EXPORT_BARCODE_PDF',
            entityType: 'export',
            entityId: '0',
            summary: 'bayan_barcodes.pdf',
          );
      await _refresh();
      await Share.shareXFiles([XFile(file.path)],
          subject: 'Bayan Pro Barcode Labels');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importTabular(bool isAr) async {
    if (!RolePermissions.canPost(ref.read(activeUserProvider).role)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(isAr
                  ? 'دورك للقراءة فقط لا يسمح بالاستيراد'
                  : 'Read-only role cannot import rows')),
        );
      }
      return;
    }
    setState(() => _busy = true);
    try {
      final res = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'xlsx', 'xls'],
      );
      if (res.isEmpty) return;
      final picked = res.first;
      if (picked.path == null) return;
      final bytes = await File(picked.path!).readAsBytes();
      final rows =
          BayanImportBackupService.readTabularBytes(picked.name, bytes);
      final db = ref.read(databaseProvider);

      int count = 0;
      if (_importKind == 'coa') {
        count = await BayanImportBackupService.importCoaRows(db, rows);
        await ref.read(booksProvider.notifier).reload();
      } else if (_importKind == 'journal') {
        count = await BayanImportBackupService.importJournalRows(db, rows);
        await ref.read(booksProvider.notifier).reload();
      } else if (_importKind == 'debts') {
        count = await BayanImportBackupService.importDebtsRows(db, rows);
        await ref.read(debtsProvider.notifier).reload();
      }
      await BayanImportBackupService.saveAutoBackup(db);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAr
                ? 'تم استيراد $count سجل بنجاح'
                : 'Imported $count records'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(isAr ? 'فشل الاستيراد: $e' : 'Import failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareTemplate(bool isAr) async {
    final csv = BayanImportBackupService.templateCsv(_importKind);
    final file = await BayanExportService.saveExportBytes(
      'template_$_importKind.csv',
      csv.codeUnits,
    );
    await _refresh();
    await Share.shareXFiles([XFile(file.path)],
        text: 'Bayan Pro Template ($_importKind)');
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(settingsProvider).isAr;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'مركز التصدير والاستيراد' : 'Exports & Import Hub'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr ? 'تصدير الدفاتر الشامل' : 'Export All Accounting',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : () => _exportAll(isAr),
                          icon: const Icon(Icons.table_chart_outlined),
                          label: Text(
                              isAr ? 'تصدير CSV + Excel' : 'Export CSV + XLSX'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : () => _exportZip(isAr),
                          icon: const Icon(Icons.folder_zip_outlined),
                          label:
                              Text(isAr ? 'حزمة ZIP كاملة' : 'Full ZIP Bundle'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr
                        ? 'تصدير المستندات الرقمية'
                        : 'QR Code & Barcode Export',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : () => _exportQrPdf(isAr),
                          icon: const Icon(Icons.qr_code_2_outlined),
                          label: Text(isAr ? 'تصدير QR Code' : 'Export QR PDF'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _busy ? null : () => _exportBarcodePdf(isAr),
                          icon: const Icon(Icons.view_week_outlined),
                          label: Text(isAr
                              ? 'تصدير باركود (Code 128)'
                              : 'Export Barcode PDF'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isAr ? 'استيراد CSV / Excel' : 'Import CSV / Excel',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _importKind,
                    decoration: InputDecoration(
                        labelText: isAr ? 'نوع البيانات' : 'Import type'),
                    items: [
                      DropdownMenuItem(
                        value: 'journal',
                        child: Text(isAr
                            ? 'قيود اليومية (CSV/XLSX)'
                            : 'Journal Entries (CSV/XLSX)'),
                      ),
                      DropdownMenuItem(
                        value: 'coa',
                        child: Text(isAr
                            ? 'دليل الحسابات (CSV/XLSX)'
                            : 'Chart of Accounts (CSV/XLSX)'),
                      ),
                      DropdownMenuItem(
                        value: 'debts',
                        child: Text(isAr
                            ? 'الذمم والديون (CSV/XLSX)'
                            : 'Debts & Balances (CSV/XLSX)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _importKind = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : () => _importTabular(isAr),
                          icon: const Icon(Icons.upload_file_outlined),
                          label: Text(isAr
                              ? 'اختيار ملف واستيراد'
                              : 'Pick File & Import'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : () => _shareTemplate(isAr),
                        icon: const Icon(Icons.download_outlined),
                        label: Text(isAr ? 'نموذج' : 'Template'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isAr
                ? 'الملفات المصدرة (${_files.length})'
                : 'Exported Files (${_files.length})',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 6),
          if (_files.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text(isAr
                      ? 'لا توجد ملفات مصدرة بعد'
                      : 'No exported files yet'),
                ),
              ),
            )
          else
            ..._files.map((f) {
              final name = p.basename(f.path);
              final sizeKb = (f.lengthSync() / 1024).toStringAsFixed(1);
              return Card(
                child: ListTile(
                  leading: Icon(
                    name.endsWith('.zip')
                        ? Icons.folder_zip_outlined
                        : name.endsWith('.xlsx')
                            ? Icons.table_view_outlined
                            : name.endsWith('.pdf')
                                ? Icons.picture_as_pdf_outlined
                                : Icons.description_outlined,
                  ),
                  title:
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('$sizeKb KB'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.share_outlined),
                        onPressed: () => Share.shareXFiles([XFile(f.path)]),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await f.delete();
                          await _refresh();
                        },
                      ),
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
