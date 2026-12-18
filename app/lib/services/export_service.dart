import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:bayan_core/bayan_core.dart';
import 'package:excel/excel.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../widgets/rows_result_view.dart';

class BayanExportService {
  static pw.ThemeData? _cachedPdfTheme;

  /// Loads bundled Unicode/Arabic-capable DejaVuSans fonts for PDF generation.
  /// Returns null safely in headless tests where asset bundles are unavailable.
  static Future<pw.ThemeData?> loadPdfTheme() async {
    if (_cachedPdfTheme != null) return _cachedPdfTheme;
    try {
      final regularData = await rootBundle.load('assets/fonts/DejaVuSans.ttf');
      final boldData = await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf');
      final regular = pw.Font.ttf(regularData);
      final bold = pw.Font.ttf(boldData);
      _cachedPdfTheme = pw.ThemeData.withFont(
        base: regular,
        bold: bold,
        italic: regular,
        boldItalic: bold,
      );
      return _cachedPdfTheme;
    } catch (_) {
      return null;
    }
  }
  static Future<Directory> getExportsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'bayan_exports'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<List<File>> listExportedFiles() async {
    final dir = await getExportsDir();
    final entities = await dir.list().toList();
    final files = entities.whereType<File>().toList();
    files.sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
    return files;
  }

  static Future<File> saveExportBytes(String filename, List<int> bytes) async {
    final dir = await getExportsDir();
    final base = p.basename(filename).replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final safeName = (base.isEmpty || base == '.' || base == '..') ? 'export.bin' : base;
    final file = File(p.join(dir.path, safeName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static String rowsToCsv(List<List<dynamic>> rows) {
    final buf = StringBuffer();
    for (final row in rows) {
      if (row.isEmpty) continue;
      if (row[0] == 'TABLE_HEADER' || row[0] == 'TABLE_ROW') {
        final cells = (row[1] as List).map((e) => _csvCell(e.toString())).join(',');
        buf.writeln(cells);
      } else {
        final label = _csvCell(formatToolCell(row[0]));
        final val = row.length > 1 ? _csvCell(formatToolCell(row[1])) : '';
        buf.writeln('$label,$val');
      }
    }
    return buf.toString();
  }

  static String _safeCell(String s) {
    if (s.isEmpty) return s;
    final first = s[0];
    if (first == '=' || first == '+' || first == '@' || first == '\t' || first == '\r') {
      return "'$s";
    }
    if (first == '-' && double.tryParse(s.replaceAll(',', '').trim()) == null) {
      return "'$s";
    }
    return s;
  }

  static String _csvCell(String s) {
    final escaped = _safeCell(s).replaceAll('"', '""');
    return '"$escaped"';
  }

  static Uint8List buildReportXlsx({
    required String title,
    String? companyName,
    String? companyTaxId,
    required List<List<dynamic>> rows,
  }) {
    final excel = Excel.createExcel();
    final sheetName = excel.getDefaultSheet() ?? 'Sheet1';
    final sheet = excel[sheetName];

    int rIdx = 0;
    if (companyName != null && companyName.trim().isNotEmpty) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rIdx++)).value =
          TextCellValue(_safeCell(companyName.trim()));
    }
    if (companyTaxId != null && companyTaxId.trim().isNotEmpty) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rIdx++)).value =
          TextCellValue(_safeCell('Tax ID: ${companyTaxId.trim()}'));
    }
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rIdx++)).value =
        TextCellValue(_safeCell(title));
    rIdx++;

    for (final row in rows) {
      if (row.isEmpty) continue;
      if (row[0] == 'TABLE_HEADER' || row[0] == 'TABLE_ROW') {
        final cells = (row[1] as List).map((e) => e.toString()).toList();
        for (int c = 0; c < cells.length; c++) {
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rIdx)).value =
              TextCellValue(_safeCell(cells[c]));
        }
      } else {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rIdx)).value =
            TextCellValue(_safeCell(formatToolCell(row[0])));
        if (row.length > 1) {
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rIdx)).value =
              TextCellValue(_safeCell(formatToolCell(row[1])));
        }
      }
      rIdx++;
    }

    final encoded = excel.encode();
    return Uint8List.fromList(encoded ?? const <int>[]);
  }

  static Future<Uint8List> buildReportPdf({
    required String title,
    String? subtitle,
    String? companyName,
    String? companyTaxId,
    required List<List<dynamic>> rows,
  }) async {
    final pdfTheme = await loadPdfTheme();
    final doc = pw.Document(theme: pdfTheme);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (companyName != null && companyName.trim().isNotEmpty)
                  pw.Text(
                    companyName.trim(),
                    style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
                  ),
                if (companyTaxId != null && companyTaxId.trim().isNotEmpty)
                  pw.Text(
                    'Tax ID: ${companyTaxId.trim()}',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                pw.Text(
                  title,
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
                ),
                if (subtitle != null && subtitle.isNotEmpty)
                  pw.Text(subtitle, style: const pw.TextStyle(fontSize: 11)),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          ...rows.map((row) {
            if (row.isEmpty) return pw.SizedBox.shrink();
            if (row[0] == 'TABLE_HEADER' || row[0] == 'TABLE_ROW') {
              final cells = (row[1] as List).map((e) => e.toString()).toList();
              return pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 3),
                child: pw.Row(
                  children: cells
                      .map(
                        (c) => pw.Expanded(
                          child: pw.Text(
                            c,
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: row[0] == 'TABLE_HEADER'
                                  ? pw.FontWeight.bold
                                  : pw.FontWeight.normal,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              );
            }
            final label = formatToolCell(row[0]);
            final val = row.length > 1 ? formatToolCell(row[1]) : '';
            final isMain = row.length > 2 && row[2] == true;
            return pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
              decoration: isMain
                  ? const pw.BoxDecoration(color: PdfColors.grey200)
                  : null,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    label,
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: isMain ? pw.FontWeight.bold : pw.FontWeight.normal,
                    ),
                  ),
                  pw.Text(
                    val,
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: isMain ? pw.FontWeight.bold : pw.FontWeight.normal,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
    return doc.save();
  }

  static Future<void> shareReportPdf({
    required String title,
    String? subtitle,
    String? companyName,
    String? companyTaxId,
    required List<List<dynamic>> rows,
    String filename = 'bayan_report.pdf',
  }) async {
    final bytes = await buildReportPdf(
      title: title,
      subtitle: subtitle,
      companyName: companyName,
      companyTaxId: companyTaxId,
      rows: rows,
    );
    await saveExportBytes(filename, bytes);
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }

  static Future<void> shareReportXlsx({
    required String title,
    String? companyName,
    String? companyTaxId,
    required List<List<dynamic>> rows,
    String filename = 'bayan_report.xlsx',
  }) async {
    final bytes = buildReportXlsx(
      title: title,
      companyName: companyName,
      companyTaxId: companyTaxId,
      rows: rows,
    );
    final file = await saveExportBytes(filename, bytes);
    await Share.shareXFiles([XFile(file.path)], subject: title);
  }

  static Future<List<File>> exportAllAccounting({
    required AccountingBooks books,
    required String currency,
    required bool isAr,
    String? companyName,
    String? companyTaxId,
  }) async {
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final created = <File>[];

    final coaRows = <List<dynamic>>[
      ['TABLE_HEADER', ['Code', 'Name', 'Type']],
      ...books.accounts.map((a) => ['TABLE_ROW', [a.code, a.name, a.type]]),
    ];
    final jrnRows = <List<dynamic>>[
      ['TABLE_HEADER', ['ID', 'Date', 'Description', 'Account', 'Debit', 'Credit']],
      for (final e in books.entries)
        for (final l in e.lines)
          [
            'TABLE_ROW',
            [
              e.id,
              e.date,
              e.desc,
              '${l.code} ${books.accountByCode(l.code)?.name ?? ''}',
              l.debit.toString(),
              l.credit.toString(),
            ],
          ],
    ];
    final ldgRows = books.ledger('*', cur: currency);
    final reports = <String, List<List<dynamic>>>{
      'coa_$stamp': coaRows,
      'journal_$stamp': jrnRows,
      'ledger_tb_$stamp': ldgRows,
      if (books.entries.isNotEmpty)
        'statements_$stamp': books.financialStatements(
          which: 'Both',
          period: 'All time',
          cur: currency,
        ),
    };

    for (final entry in reports.entries) {
      final csvBytes = rowsToCsv(entry.value).codeUnits;
      created.add(await saveExportBytes('${entry.key}.csv', csvBytes));
      final xlsxBytes = buildReportXlsx(
        title: entry.key,
        companyName: companyName,
        companyTaxId: companyTaxId,
        rows: entry.value,
      );
      created.add(await saveExportBytes('${entry.key}.xlsx', xlsxBytes));
    }
    return created;
  }

  static Future<File> writeExportZip({
    required AccountingBooks books,
    required String currency,
    required bool isAr,
    required String jsonBackup,
    String? companyName,
    String? companyTaxId,
  }) async {
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final files = await exportAllAccounting(
      books: books,
      currency: currency,
      isAr: isAr,
      companyName: companyName,
      companyTaxId: companyTaxId,
    );
    final archive = Archive();
    final jsonBytes = jsonBackup.codeUnits;
    archive.addFile(ArchiveFile('bayan_pro_backup_$stamp.json', jsonBytes.length, jsonBytes));
    for (final f in files) {
      final bytes = await f.readAsBytes();
      archive.addFile(ArchiveFile(p.basename(f.path), bytes.length, bytes));
    }
    final zipData = ZipEncoder().encode(archive) ?? const <int>[];
    return saveExportBytes('bayan_pro_bundle_$stamp.zip', zipData);
  }

  static Future<void> shareBrandedInvoicePdf({
    required String invoiceNumber,
    required String docTitle,
    required String partyName,
    required String dateIso,
    required List<List<dynamic>> items,
    required double subtotal,
    required double discount,
    required double net,
    required double tax,
    required double total,
    required double taxRate,
    required String currency,
    String companyName = '',
    String companyTaxId = '',
    String companyLogoPath = '',
  }) async {
    pw.MemoryImage? logoImg;
    if (companyLogoPath.isNotEmpty) {
      final f = File(companyLogoPath);
      if (await f.exists()) {
        logoImg = pw.MemoryImage(await f.readAsBytes());
      }
    }

    final qrPayload = buildInvoiceQrPayload(
      sellerName: companyName,
      taxId: companyTaxId,
      timestampIso: '${dateIso}T08:00:00Z',
      total: total,
      vatTotal: tax,
    );

    final pdfTheme = await loadPdfTheme();
    final doc = pw.Document(theme: pdfTheme);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  children: [
                    if (logoImg != null)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(right: 12),
                        child: pw.Image(logoImg, width: 56, height: 56),
                      ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          companyName.isEmpty ? 'Bayan Pro' : companyName,
                          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
                        ),
                        if (companyTaxId.isNotEmpty) pw.Text('VAT / Tax ID: $companyTaxId'),
                        pw.Text('$docTitle · #$invoiceNumber'),
                        pw.Text('Date: $dateIso  |  Party: $partyName'),
                      ],
                    ),
                  ],
                ),
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: qrPayload,
                  width: 78,
                  height: 78,
                ),
              ],
            ),
            pw.SizedBox(height: 16),
            pw.TableHelper.fromTextArray(
              headers: ['Item', 'Qty', 'Price', 'Total'],
              data: items.map((it) {
                final q = ((it[1] as num?) ?? 0).toDouble();
                final pr = ((it[2] as num?) ?? 0).toDouble();
                return [
                  it[0].toString(),
                  q.toStringAsFixed(2),
                  pr.toStringAsFixed(2),
                  (q * pr).toStringAsFixed(2),
                ];
              }).toList(),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            ),
            pw.SizedBox(height: 14),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Subtotal: ${money(subtotal, cur: currency)}'),
                  pw.Text('Discount: ${money(discount, cur: currency)}'),
                  pw.Text('Net: ${money(net, cur: currency)}'),
                  pw.Text('VAT ($taxRate%): ${money(tax, cur: currency)}'),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Total: ${money(total, cur: currency)}',
                    style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final bytes = await doc.save();
    await Printing.sharePdf(bytes: bytes, filename: 'invoice_$invoiceNumber.pdf');
  }

  /// Exports an executive financial summary PDF with scannable QR Code + Code 128 Barcode.
  static Future<File> exportQrCodeSummaryPdf({
    required AccountingBooks books,
    required String currency,
    String companyName = '',
    String companyTaxId = '',
  }) async {
    final kpis = buildDashboardMetrics(books: books, invoices: const []);
    final safeCompany = BayanSmartAiEngine.sanitizeInput(companyName, maxLen: 80);
    final safeTax = BayanSmartAiEngine.sanitizeInput(companyTaxId, maxLen: 40);
    final payload = jsonEncode({
      'app': 'Bayan Pro',
      'company': safeCompany.isEmpty ? 'Bayan Company' : safeCompany,
      if (safeTax.isNotEmpty) 'tax_id': safeTax,
      'currency': currency,
      'date': DateTime.now().toIso8601String().substring(0, 10),
      'cash': double.parse(kpis.cashBalance.toStringAsFixed(2)),
      'revenue': double.parse(kpis.totalRevenue.toStringAsFixed(2)),
      'expenses': double.parse(kpis.totalExpenses.toStringAsFixed(2)),
      'net_profit': double.parse(kpis.netProfit.toStringAsFixed(2)),
      'entries': books.entries.length,
    });
    final refCode =
        'BAYAN-${DateTime.now().toIso8601String().substring(0, 10).replaceAll('-', '')}-${books.entries.length}';

    final pdfTheme = await loadPdfTheme();
    final doc = pw.Document(theme: pdfTheme);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              companyName.isEmpty ? 'Bayan Pro - Executive QR Summary' : '$companyName - Executive QR Summary',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            if (companyTaxId.isNotEmpty) pw.Text('VAT/Tax ID: $companyTaxId'),
            pw.Text('Date: ${DateTime.now().toIso8601String().substring(0, 10)} | Currency: $currency'),
            pw.SizedBox(height: 16),
            pw.Divider(),
            pw.SizedBox(height: 12),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: payload,
                  width: 170,
                  height: 170,
                ),
                pw.SizedBox(width: 24),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Cash & Bank: ${money(kpis.cashBalance, cur: currency)}'),
                      pw.SizedBox(height: 6),
                      pw.Text('Total Revenue: ${money(kpis.totalRevenue, cur: currency)}'),
                      pw.SizedBox(height: 6),
                      pw.Text('Total Expenses: ${money(kpis.totalExpenses, cur: currency)}'),
                      pw.SizedBox(height: 6),
                      pw.Text(
                        'Net Profit: ${money(kpis.netProfit, cur: currency)}',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text('Journal Entries: ${books.entries.length}'),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 24),
            pw.Text('Reference Barcode (Code 128):', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 8),
            pw.BarcodeWidget(
              barcode: pw.Barcode.code128(),
              data: refCode,
              width: 280,
              height: 64,
            ),
          ],
        ),
      ),
    );
    final bytes = await doc.save();
    return saveExportBytes('bayan_summary_qr.pdf', bytes);
  }

  /// Exports a printable Code 128 Barcode labels sheet PDF (Inventory SKUs or Chart of Accounts).
  static Future<File> exportBarcodeSheetPdf({
    required AccountingBooks books,
    required List<InventoryItem> items,
    required String currency,
    String companyName = '',
  }) async {
    final labels = <(String code, String title, String sub)>[
      if (items.isNotEmpty)
        for (final it in items.take(40))
          () {
            final rawSku = it.sku.trim().replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
            final safeSku = rawSku.replaceAll(RegExp(r'-+'), '-').replaceAll(RegExp(r'^-|-$'), '');
            final code = safeSku.isEmpty ? 'SKU-${it.id}' : (safeSku.length > 32 ? safeSku.substring(0, 32) : safeSku);
            return (code, BayanSmartAiEngine.sanitizeInput(it.name, maxLen: 40), money(it.sellPrice, cur: currency));
          }()
      else
        for (final acct in books.sortedAccounts().take(40))
          () {
            final safeCode = acct.code.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
            return (safeCode.isEmpty ? 'ACC' : safeCode, BayanSmartAiEngine.sanitizeInput(acct.name, maxLen: 40), acct.type);
          }(),
    ];

    final pdfTheme = await loadPdfTheme();
    final doc = pw.Document(theme: pdfTheme);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (ctx) => [
          pw.Text(
            companyName.isEmpty ? 'Bayan Pro - Barcode Labels (Code 128)' : '$companyName - Barcode Labels (Code 128)',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 12),
          pw.Wrap(
            spacing: 12,
            runSpacing: 12,
            children: labels.map((lbl) {
              return pw.Container(
                width: 245,
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      lbl.$2,
                      maxLines: 1,
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                    ),
                    pw.SizedBox(height: 4),
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.code128(),
                      data: lbl.$1,
                      width: 200,
                      height: 46,
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(lbl.$3, style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
    final bytes = await doc.save();
    return saveExportBytes('bayan_barcodes.pdf', bytes);
  }

  /// Exports a real-data Executive Smart Health & Audit PDF report.
  static Future<File> exportSmartHealthReportPdf({
    required SmartHealthReport report,
    required String currency,
    String companyName = '',
  }) async {
    final pdfTheme = await loadPdfTheme();
    final doc = pw.Document(theme: pdfTheme);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => [
          pw.Text(
            companyName.isEmpty
                ? 'Bayan Pro - Executive Health & Audit Report'
                : '$companyName - Executive Health & Audit Report',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text('Generated: ${DateTime.now().toIso8601String().substring(0, 10)} | Currency: $currency'),
          pw.SizedBox(height: 10),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Text(
            'Financial Health Score: ${report.score}/100',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text('Cash & Bank: ${money(report.cashTotal, cur: currency)}'),
          pw.Text('Total Revenue: ${money(report.revenueTotal, cur: currency)}'),
          pw.Text('Total Expenses: ${money(report.expenseTotal, cur: currency)}'),
          pw.Text('Net Profit: ${money(report.netProfit, cur: currency)}'),
          if (report.runwayMonths > 0)
            pw.Text('Cash Runway: ${report.runwayMonths.toStringAsFixed(1)} months'),
          if (report.topExpenses.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('Top Expense Drivers:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            ...report.topExpenses.map(
              (e) => pw.Text('• ${e.code} ${e.name}: ${money(e.amount, cur: currency)} (${e.sharePct.toStringAsFixed(1)}%)'),
            ),
          ],
          if (report.forecast.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('Revenue & Expense Projection (linear trend, not a cash-flow forecast):', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            if (report.forecastAssessment != null)
              pw.Text(report.forecastAssessment!.explainEn(), style: const pw.TextStyle(fontSize: 9)),
            ...?report.forecastAssessment?.warningsEn().map((w) => pw.Text('  - $w', style: const pw.TextStyle(fontSize: 9))),
            pw.SizedBox(height: 4),
            ...report.forecast.map(
              (f) => pw.Text(
                '• ${f.monthIso.isEmpty ? f.labelEn : f.monthIso}: Rev ${money(f.projectedRevenue, cur: currency)} | Exp ${money(f.projectedExpenses, cur: currency)} | Net ${money(f.projectedNet, cur: currency)}',
              ),
            ),
          ],
          if (report.insights.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('Audit & Risk Insights:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            ...report.insights.map(
              (i) => pw.Text('• [${i.severity.toUpperCase()}] ${i.titleEn}: ${i.detailEn}'),
            ),
          ],
        ],
      ),
    );
    final bytes = await doc.save();
    return saveExportBytes('bayan_smart_report.pdf', bytes);
  }
}
