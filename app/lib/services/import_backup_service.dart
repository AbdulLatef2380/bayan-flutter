import 'dart:convert';
import 'dart:io';

import 'package:bayan_core/bayan_core.dart';
import 'package:csv/csv.dart';
import 'package:decimal/decimal.dart';
import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/app_database.dart';
import '../data/bayan_pro_importer.dart';
import 'sync_backup_service.dart';

class BayanImportBackupService {
  static Future<Directory> getAutoBackupDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'bayan_backups'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<File> saveAutoBackup(AppDatabase db, {String companyId = 'default'}) async {
    final pass = await SyncBackupService.getOrCreateDeviceBackupKey(db);
    final jsonStr = await BayanProImporter.exportJson(db);
    final file = await SyncBackupService.writeEncryptedBackup(
      companyId: companyId,
      plainJson: jsonStr,
      password: pass,
      isAuto: true,
    );
    await db.setSetting('last_auto_backup', DateTime.now().toIso8601String());
    return file;
  }

  static Future<String?> lastAutoBackupText(AppDatabase db) async {
    final dir = await getAutoBackupDir();
    final file = File(p.join(dir.path, 'auto_backup.json'));
    if (!await file.exists()) return null;
    final st = await file.stat();
    return st.modified.toLocal().toString().substring(0, 16);
  }

  static List<List<String>> readTabularBytes(String filename, List<int> bytes) {
    final ext = p.extension(filename).toLowerCase();
    if (ext == '.xlsx' || ext == '.xls') {
      final excel = Excel.decodeBytes(bytes);
      final sheetName = excel.getDefaultSheet() ?? excel.tables.keys.first;
      final table = excel.tables[sheetName];
      if (table == null) return const [];
      return table.rows
          .map((row) => row.map((c) => c?.value?.toString().trim() ?? '').toList())
          .where((r) => r.any((c) => c.isNotEmpty))
          .toList();
    }
    final text = utf8.decode(bytes, allowMalformed: true);
    final parsed = const CsvToListConverter(eol: '\n').convert(text);
    return parsed
        .map((r) => r.map((c) => c.toString().trim()).toList())
        .where((r) => r.any((c) => c.isNotEmpty))
        .toList();
  }

  static Future<int> importCoaRows(AppDatabase db, List<List<String>> rows) async {
    int count = 0;
    for (int i = 0; i < rows.length; i++) {
      final r = rows[i];
      if (r.length < 3) continue;
      if (i == 0 && r[0].toLowerCase().contains('code')) continue;
      final code = r[0].trim();
      final name = r[1].trim();
      final type = r[2].trim().toLowerCase();
      if (code.isEmpty || name.isEmpty) continue;
      const typeMap = {
        'a': 'A', 'asset': 'A', 'assets': 'A',
        'l': 'L', 'liability': 'L', 'liabilities': 'L',
        'e': 'E', 'equity': 'E',
        'r': 'R', 'revenue': 'R',
        'x': 'X', 'expense': 'X', 'expenses': 'X',
      };
      final validType = typeMap[type] ?? 'X';
      await db.saveAccount(Account(code: code, name: name, type: validType));
      count++;
    }
    return count;
  }

  static Future<int> importJournalRows(AppDatabase db, List<List<String>> rows) async {
    final books = await db.loadAccountingBooks();
    int nextSeq = books.seq;
    final grouped = <String, List<List<String>>>{};
    for (int i = 0; i < rows.length; i++) {
      final r = rows[i];
      if (r.length < 5) continue;
      if (i == 0 && r[0].toLowerCase().contains('date')) continue;
      final key = '${r[0].trim()}|${r[1].trim()}';
      grouped.putIfAbsent(key, () => []).add(r);
    }

    int inserted = 0;
    for (final entry in grouped.entries) {
      final list = entry.value;
      final date = list.first[0].trim();
      final desc = list.first[1].trim();
      final lines = <JournalLine>[];
      Decimal drSum = Decimal.zero;
      Decimal crSum = Decimal.zero;
      for (final r in list) {
        final code = r[2].trim();
        final dr = Decimal.tryParse(r[3].replaceAll(',', '').trim()) ?? Decimal.zero;
        final cr = Decimal.tryParse(r[4].replaceAll(',', '').trim()) ?? Decimal.zero;
        if (code.isEmpty) continue;
        drSum += dr;
        crSum += cr;
        lines.add(JournalLine(code: code, debit: dr, credit: cr));
      }
      if (lines.length >= 2 && (drSum - crSum).abs() <= Decimal.parse('0.005')) {
        await db.insertJournalEntry(
          JournalEntry(
            id: nextSeq,
            date: date.isEmpty ? DateTime.now().toIso8601String().substring(0, 10) : date,
            desc: desc.isEmpty ? 'Imported' : desc,
            lines: lines,
          ),
          nextSeq + 1,
        );
        nextSeq++;
        inserted++;
      }
    }
    return inserted;
  }

  static Future<int> importDebtsRows(AppDatabase db, List<List<String>> rows) async {
    int count = 0;
    for (int i = 0; i < rows.length; i++) {
      final r = rows[i];
      if (r.length < 3) continue;
      if (i == 0 && r[0].toLowerCase().contains('party')) continue;
      final party = r[0].trim();
      final dir = r[1].trim().toLowerCase().contains('owe') || r[1].contains('عليه')
          ? 'owed'
          : 'owe';
      final amt = double.tryParse(r[2].replaceAll(',', '').trim()) ?? 0;
      if (party.isEmpty || amt <= 0) continue;
      await db.addDebt(
        party: party,
        kind: dir,
        amount: amt,
        note: r.length > 4 ? r[4].trim() : '',
      );
      count++;
    }
    return count;
  }

  static String templateCsv(String kind) {
    switch (kind) {
      case 'coa':
        return 'code,name,type\n1050,Petty Cash,A\n5120,Internet Expense,X\n';
      case 'journal':
        return 'date,description,account_code,debit,credit\n2026-01-15,Cash Sale,1000,1500,0\n2026-01-15,Cash Sale,4000,0,1500\n';
      case 'debts':
        return 'party,direction,amount,due_date,note\nCustomer A,owed,2500,2026-02-01,Invoice #101\nSupplier B,owe,1200,2026-02-15,Stock\n';
      default:
        return '';
    }
  }
}
