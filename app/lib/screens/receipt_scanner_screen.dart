import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:bayan_core/bayan_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../providers/app_providers.dart';

class ReceiptScannerScreen extends ConsumerStatefulWidget {
  const ReceiptScannerScreen({super.key});

  @override
  ConsumerState<ReceiptScannerScreen> createState() => _ReceiptScannerScreenState();
}

class _ReceiptScannerScreenState extends ConsumerState<ReceiptScannerScreen> {
  final _noteCtrl = TextEditingController();
  final _picker = ImagePicker();
  List<Map<String, dynamic>> _items = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = ref.read(databaseProvider);
    final rows = await db.loadReceipts();
    if (mounted) setState(() => _items = rows);
  }

  Future<Directory> _receiptsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'bayan_receipts'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<void> _capture(ImageSource source, bool isAr) async {
    if (!RolePermissions.canPost(ref.read(activeUserProvider).role)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isAr ? 'دورك للقراءة فقط لا يسمح بإضافة إيصالات' : 'Read-only role cannot add receipts')),
        );
      }
      return;
    }
    setState(() => _busy = true);
    try {
      String? srcPath;
      if (Platform.isAndroid || Platform.isIOS) {
        final picked = await _picker.pickImage(source: source, imageQuality: 85);
        srcPath = picked?.path;
      } else {
        final res = await FilePicker.pickFiles(type: FileType.image);
        srcPath = res.isEmpty ? null : res.single.path;
      }
      if (srcPath == null) return;
      final dir = await _receiptsDir();
      final ext = p.extension(srcPath).isEmpty ? '.jpg' : p.extension(srcPath);
      final dest = p.join(dir.path, 'rcpt_${DateTime.now().millisecondsSinceEpoch}$ext');
      await File(srcPath).copy(dest);
      final db = ref.read(databaseProvider);
      await db.addReceipt(dest, _noteCtrl.text.trim());
      _noteCtrl.clear();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isAr ? 'تم حفظ الفاتورة المصوّرة' : 'Receipt saved')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isAr ? 'تعذر التقاط الصورة: $e' : 'Capture failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _preview(BuildContext context, Map<String, dynamic> item, bool isAr) {
    final path = (item['file_path'] ?? '').toString();
    final note = (item['note'] ?? '').toString();
    final file = File(path);
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (file.existsSync())
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: Image.file(file, fit: BoxFit.contain, cacheWidth: 1080, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, size: 48)),
              )
            else
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(isAr ? 'ملف الصورة غير موجود' : 'Image file missing'),
              ),
            if (note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(note, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (file.existsSync())
                  TextButton.icon(
                    onPressed: () => Share.shareXFiles([XFile(path)], text: note),
                    icon: const Icon(Icons.share_outlined),
                    label: Text(isAr ? 'مشاركة' : 'Share'),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(isAr ? 'إغلاق' : 'Close'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(settingsProvider).isAr;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAr ? 'ماسح الفواتير والإيصالات' : 'Receipt Scanner'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    TextField(
                      controller: _noteCtrl,
                      decoration: InputDecoration(
                        labelText: isAr ? 'ملاحظة (اختياري)' : 'Note (optional)',
                        prefixIcon: const Icon(Icons.note_alt_outlined),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy ? null : () => _capture(ImageSource.camera, isAr),
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: Text(isAr ? 'التقاط بالكاميرا' : 'Capture'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : () => _capture(ImageSource.gallery, isAr),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: Text(isAr ? 'من المعرض' : 'Gallery'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: _items.isEmpty
                ? Center(
                    child: Text(
                      isAr ? 'لا توجد فواتير مصوّرة بعد' : 'No receipts captured yet',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: _items.length,
                    itemBuilder: (_, i) {
                      final item = _items[i];
                      final file = File((item['file_path'] ?? '').toString());
                      final note = (item['note'] ?? '').toString();
                      final created = (item['created_at'] ?? '').toString();
                      final dateShort = created.length >= 16
                          ? created.substring(0, 16).replaceAll('T', ' ')
                          : created;

                      return Card(
                        child: ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: file.existsSync()
                                ? Image.file(file, width: 48, height: 48, fit: BoxFit.cover, cacheWidth: 144, errorBuilder: (_, __, ___) => const Icon(Icons.receipt_outlined))
                                : const Icon(Icons.receipt_outlined, size: 36),
                          ),
                          title: Text(
                            note.isNotEmpty
                                ? note
                                : (isAr ? 'إيصال #${item['id']}' : 'Receipt #${item['id']}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(dateShort),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (file.existsSync())
                                IconButton(
                                  icon: const Icon(Icons.share_outlined),
                                  onPressed: () => Share.shareXFiles([XFile(file.path)], text: note),
                                ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  if (!RolePermissions.canPost(ref.read(activeUserProvider).role)) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(isAr ? 'دورك للقراءة فقط لا يسمح بالحذف' : 'Read-only role cannot delete receipts')),
                                    );
                                    return;
                                  }
                                  await ref.read(databaseProvider).deleteReceipt(item['id'] as int);
                                  if (file.existsSync()) {
                                    try {
                                      await file.delete();
                                    } catch (_) {}
                                  }
                                  await _load();
                                },
                              ),
                            ],
                          ),
                          onTap: () => _preview(context, item, isAr),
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
