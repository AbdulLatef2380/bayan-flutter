import 'dart:convert';
import 'dart:io';

import 'package:bayan_core/bayan_core.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/app_database.dart';
import '../data/bayan_pro_importer.dart';

class SyncBackupService {
  static const String _registryFile = 'bayan_companies_registry.json';

  static Future<({String activeId, List<CompanyProfile> companies})> loadCompaniesRegistry() async {
    final docs = await getApplicationDocumentsDirectory();
    final file = File(p.join(docs.path, _registryFile));
    const defaultCompany = CompanyProfile(
      id: 'default',
      name: 'الشركة الرئيسية / Main Company',
      dbFileName: 'bayan_pro.sqlite',
    );
    if (!await file.exists()) {
      return (activeId: 'default', companies: [defaultCompany]);
    }
    try {
      final decoded = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final activeId = (decoded['active_id'] ?? 'default').toString();
      final list = (decoded['companies'] as List? ?? const [])
          .whereType<Map>()
          .map((m) => CompanyProfile.fromMap(Map<String, dynamic>.from(m)))
          .toList();
      if (list.isEmpty) {
        return (activeId: 'default', companies: [defaultCompany]);
      }
      return (activeId: activeId, companies: list);
    } catch (_) {
      return (activeId: 'default', companies: [defaultCompany]);
    }
  }

  static Future<void> saveCompaniesRegistry(
    String activeId,
    List<CompanyProfile> companies,
  ) async {
    final docs = await getApplicationDocumentsDirectory();
    final file = File(p.join(docs.path, _registryFile));
    await file.writeAsString(
      jsonEncode({
        'active_id': activeId,
        'companies': companies.map((c) => c.toMap()).toList(),
      }),
      flush: true,
    );
  }

  static Future<Directory> getBackupsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'bayan_backups'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<File> writeEncryptedBackup({
    required String companyId,
    required String plainJson,
    required String password,
    bool isAuto = false,
  }) async {
    final dir = await getBackupsDir();
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final prefix = isAuto ? 'auto_' : 'sync_';
    final safeCo = companyId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File(p.join(dir.path, '$prefix${safeCo}_$stamp.bayanbak'));
    final wrapped = jsonEncode({
      'format': 'bayan_sync_v1',
      'company_id': companyId,
      'exported_at': DateTime.now().toIso8601String(),
      'payload': jsonDecode(plainJson),
    });
    final encrypted = BackupCrypto.encryptBackup(wrapped, password);
    await file.writeAsString(encrypted, flush: true);
    return file;
  }

  static Future<void> shareEncryptedSync({
    required String companyId,
    required String plainJson,
    required String password,
  }) async {
    final file = await writeEncryptedBackup(
      companyId: companyId,
      plainJson: plainJson,
      password: password,
      isAuto: false,
    );
    await Share.shareXFiles([XFile(file.path)], subject: 'Bayan Pro Encrypted Sync');
  }

  static String decryptSyncPayload(String encryptedContent, String password) {
    final decoded = jsonDecode(BackupCrypto.decryptBackup(encryptedContent.trim(), password));
    if (decoded is Map && decoded.containsKey('payload')) {
      return jsonEncode(decoded['payload']);
    }
    return jsonEncode(decoded);
  }

  static Future<String> getOrCreateDeviceBackupKey(AppDatabase db) async {
    final existing = await db.getSetting('device_backup_key');
    if (existing != null && existing.length >= 32) return existing;
    final generated = BackupCrypto.generateRandomKeyHex(32);
    await db.setSetting('device_backup_key', generated);
    return generated;
  }

  static Future<void> triggerAutoBackupIfEnabled(
    AppDatabase db, {
    required String companyId,
    required bool enabled,
  }) async {
    if (!enabled) return;
    try {
      final pass = await getOrCreateDeviceBackupKey(db);
      final jsonStr = await BayanProImporter.exportJson(db);
      await writeEncryptedBackup(
        companyId: companyId,
        plainJson: jsonStr,
        password: pass,
        isAuto: true,
      );
    } catch (_) {
      // Safe no-op in headless/in-memory environments without path_provider
    }
  }
}
