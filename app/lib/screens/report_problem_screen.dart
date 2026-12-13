import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const _reportEmail = 'xwenbrr@gmail.com';

Future<bool?> showReportProblemSheet(BuildContext context, {required bool isAr}) {
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: isAr ? 'إغلاق الإبلاغ' : 'Close report',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 360),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: _ReportProblemSheet(isAr: isAr),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _ReportProblemSheet extends StatefulWidget {
  const _ReportProblemSheet({required this.isAr});

  final bool isAr;

  @override
  State<_ReportProblemSheet> createState() => _ReportProblemSheetState();
}

class _ReportProblemSheetState extends State<_ReportProblemSheet> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();
  String _category = 'bug';
  String _priority = 'normal';
  XFile? _screenshot;
  bool _sending = false;

  bool get isAr => widget.isAr;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String _categoryLabel(String value) {
    final labels = <String, List<String>>{
      'bug': ['مشكلة تقنية', 'Technical bug'],
      'performance': ['بطء أو أداء', 'Performance'],
      'data': ['بيانات أو محاسبة', 'Data or accounting'],
      'suggestion': ['اقتراح تحسين', 'Suggestion'],
      'other': ['أخرى', 'Other'],
    };
    return labels[value]![isAr ? 0 : 1];
  }

  String _priorityLabel(String value) {
    final labels = <String, List<String>>{
      'low': ['منخفضة', 'Low'],
      'normal': ['متوسطة', 'Normal'],
      'high': ['عالية', 'High'],
    };
    return labels[value]![isAr ? 0 : 1];
  }

  String _platformName() {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'Android';
      case TargetPlatform.iOS:
        return 'iOS';
      case TargetPlatform.macOS:
        return 'macOS';
      case TargetPlatform.windows:
        return 'Windows';
      case TargetPlatform.linux:
        return 'Linux';
      case TargetPlatform.fuchsia:
        return 'Fuchsia';
    }
  }

  Future<void> _pickScreenshot() async {
    if (_sending) return;
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 1800,
      );
      if (image != null && mounted) setState(() => _screenshot = image);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isAr
              ? 'تعذّر اختيار لقطة الشاشة.'
              : 'Could not select the screenshot.'),
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _sending) return;
    setState(() => _sending = true);

    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final category = _categoryLabel(_category);
    final priority = _priorityLabel(_priority);
    final subject = '${isAr ? 'بلاغ مشكلة' : 'Bayan Pro issue'}: $title';
    final body = [
      '${isAr ? 'العنوان' : 'Title'}: $title',
      '${isAr ? 'التصنيف' : 'Category'}: $category',
      '${isAr ? 'الأولوية' : 'Priority'}: $priority',
      '${isAr ? 'المنصة' : 'Platform'}: ${_platformName()}',
      '${isAr ? 'إصدار التطبيق' : 'App version'}: 2.0.0+1',
      '${isAr ? 'اللغة' : 'Language'}: ${isAr ? 'العربية' : 'English'}',
      '',
      '${isAr ? 'وصف المشكلة' : 'Problem description'}:',
      description,
    ].join('\n');

    try {
      bool opened;
      if (_screenshot != null) {
        // mailto cannot reliably carry file attachments across platforms.
        // Share the image and report together so the user can choose an email app.
        await Share.shareXFiles(
          [XFile(_screenshot!.path)],
          text: 'To: $_reportEmail\n\n$body',
          subject: subject,
        );
        opened = true;
      } else {
        final mailUri = Uri(
          scheme: 'mailto',
          path: _reportEmail,
          queryParameters: <String, String>{
            'subject': subject,
            'body': body,
          },
        );
        opened = await launchUrl(mailUri, mode: LaunchMode.externalApplication);
        if (!opened) {
          await Share.share(body, subject: subject);
          opened = true;
        }
      }
      if (mounted && opened) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _sending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAr
                ? 'تعذّر فتح البريد. جرّب مشاركة البلاغ يدويًا.'
                : 'Could not open email. Please share the report manually.'),
          ),
        );
      }
    }
  }

  InputDecoration _decoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      filled: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Material(
      color: cs.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: MediaQuery.sizeOf(context).width > 720
              ? 720
              : MediaQuery.sizeOf(context).width,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.86,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 5,
                      decoration: BoxDecoration(
                        color: cs.outlineVariant,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: cs.primaryContainer,
                        child: Icon(Icons.report_problem_outlined, color: cs.onPrimaryContainer),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr ? 'الإبلاغ عن مشكلة' : 'Report a problem',
                              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isAr
                                  ? 'ساعدنا على تحسين بيان برو بوصف ما حدث.'
                                  : 'Help us improve Bayan Pro by describing what happened.',
                              style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: isAr ? 'إغلاق' : 'Close',
                        onPressed: _sending ? null : () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    value: _category,
                    decoration: _decoration(isAr ? 'نوع البلاغ' : 'Report type', Icons.category_outlined),
                    items: ['bug', 'performance', 'data', 'suggestion', 'other']
                        .map((value) => DropdownMenuItem(value: value, child: Text(_categoryLabel(value))))
                        .toList(),
                    onChanged: _sending ? null : (value) => setState(() => _category = value ?? 'bug'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _priority,
                    decoration: _decoration(isAr ? 'الأولوية' : 'Priority', Icons.flag_outlined),
                    items: ['low', 'normal', 'high']
                        .map((value) => DropdownMenuItem(value: value, child: Text(_priorityLabel(value))))
                        .toList(),
                    onChanged: _sending ? null : (value) => setState(() => _priority = value ?? 'normal'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _titleController,
                    enabled: !_sending,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration(isAr ? 'عنوان مختصر' : 'Short title', Icons.short_text),
                    validator: (value) => (value == null || value.trim().length < 3)
                        ? (isAr ? 'اكتب عنوانًا مختصرًا للمشكلة' : 'Enter a short issue title')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descriptionController,
                    enabled: !_sending,
                    minLines: 5,
                    maxLines: 8,
                    textInputAction: TextInputAction.newline,
                    decoration: _decoration(
                      isAr ? 'صف المشكلة بالتفصيل' : 'Describe the problem',
                      Icons.notes_outlined,
                    ),
                    validator: (value) => (value == null || value.trim().length < 10)
                        ? (isAr ? 'أضف تفاصيل أكثر عن المشكلة' : 'Please add more details')
                        : null,
                  ),
                  const SizedBox(height: 16),
                  _screenshot == null
                      ? OutlinedButton.icon(
                          onPressed: _sending ? null : _pickScreenshot,
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: Text(isAr
                              ? 'إرفاق لقطة شاشة اختيارية'
                              : 'Attach an optional screenshot'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                        )
                      : Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: cs.outlineVariant),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.file(
                                  File(_screenshot!.path),
                                  width: 64,
                                  height: 64,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  isAr ? 'تم إرفاق لقطة الشاشة' : 'Screenshot attached',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                              IconButton(
                                tooltip: isAr ? 'استبدال' : 'Replace',
                                onPressed: _sending ? null : _pickScreenshot,
                                icon: const Icon(Icons.refresh),
                              ),
                              IconButton(
                                tooltip: isAr ? 'حذف المرفق' : 'Remove attachment',
                                onPressed: _sending ? null : () => setState(() => _screenshot = null),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.secondaryContainer.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.email_outlined, size: 20, color: cs.onSecondaryContainer),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            _screenshot == null
                                ? (isAr
                                    ? 'سيتم تجهيز البلاغ للإرسال إلى $_reportEmail'
                                    : 'The report will be prepared for $_reportEmail')
                                : (isAr
                                    ? 'ستتم مشاركة البلاغ مع لقطة الشاشة لاختيار تطبيق البريد.'
                                    : 'The report and screenshot will be shared so you can choose an email app.'),
                            style: TextStyle(color: cs.onSecondaryContainer, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _sending ? null : _submit,
                    icon: _sending
                        ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send_outlined),
                    label: Text(isAr ? 'إرسال البلاغ' : 'Send report'),
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }
}
