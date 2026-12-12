import 'package:bayan_core/bayan_core.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

class ExtractedNoticeResult {
  final String imagePath;
  final String rawText;
  final Map<String, dynamic>? parsed;

  const ExtractedNoticeResult({
    required this.imagePath,
    required this.rawText,
    this.parsed,
  });
}

class NoticeOcrService {
  static final ImagePicker _picker = ImagePicker();

  static Future<ExtractedNoticeResult?> pickAndExtract(ImageSource source) async {
    final xfile = await _picker.pickImage(
      source: source,
      imageQuality: 92,
      maxWidth: 2000,
    );
    if (xfile == null) return null;

    var rawText = '';
    try {
      final inputImage = InputImage.fromFilePath(xfile.path);
      final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      try {
        final recognized = await recognizer.processImage(inputImage);
        rawText = recognized.text.trim();
      } finally {
        await recognizer.close();
      }
    } catch (_) {
      // On desktop/unsupported platforms or if OCR fails, allow manual review
      rawText = '';
    }

    Map<String, dynamic>? parsed;
    if (rawText.isNotEmpty) {
      try {
        parsed = analyzeBankNotice(rawText);
      } catch (_) {
        parsed = null;
      }
    }

    return ExtractedNoticeResult(
      imagePath: xfile.path,
      rawText: rawText,
      parsed: parsed,
    );
  }
}
