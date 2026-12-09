import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:bayan_core/bayan_core.dart';
import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../widgets/rows_result_view.dart';

class BayanExportService {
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
    final file = File(p.join(dir.path, filename));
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

  static String _csvCell(String s) {
    final escaped = s.replaceAll('"', '""');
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
          TextCellValue(companyName.trim());
    }
    if (companyTaxId != null && companyTaxId.trim().isNotEmpty) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rIdx++)).value =
          TextCellValue('Tax ID: ${companyTaxId.trim()}');
    }
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rIdx++)).value =
        TextCellValue(title);
    rIdx++;

    for (final row in rows) {
      if (row.isEmpty) continue;
      if (row[0] == 'TABLE_HEADER' || row[0] == 'TABLE_ROW') {
        final cells = (row[1] as List).map((e) => e.toString()).toList();
        for (int c = 0; c < cells.length; c++) {
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rIdx)).value =
              TextCellValue(cells[c]);
        }
      } else {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rIdx)).value =
            TextCellValue(formatToolCell(row[0]));
        if (row.length > 1) {
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rIdx)).value =
              TextCellValue(formatToolCell(row[1]));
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
    final doc = pw.Document();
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
}
