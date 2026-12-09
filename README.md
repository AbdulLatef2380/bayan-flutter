# بيان برو | Bayan Pro (Flutter + Dart)

تطبيق متكامل يجمع بين الآلة الحاسبة العلمية والمبرمج ومحول الوحدات، مع جناح محاسبة كامل القيد المزدوج، أدوات مالية وتجارية، وإدارة الأعمال.

## هيكل المشروع
- `packages/bayan_core`: النواة المحاسبية والرياضية الصرفة (Dart صرف، بدون اعتماديات Flutter) مع 9 مجموعات اختبارات ذهبية (`test/golden/*.json`).
- `app`: تطبيق Flutter الكامل (Riverpod + Drift SQLite + go_router + Material 3).
- `.github/workflows/ci.yml`: مسار التحقق التلقائي (`dart test` و`flutter test`).

## التشغيل والاختبار محلياً
```bash
# 1. اختبار النواة الصرفة (bayan_core)
cd packages/bayan_core
dart pub get
dart test

# 2. اختبار تطبيق Flutter
cd ../../app
flutter pub get
flutter test

# 3. بناء نسخة أندرويد (APK / App Bundle)
flutter build apk --release
flutter build appbundle --release
```

> **ملاحظة:** لإنشاء `android/local.properties` تلقائياً على جهازك قبل البناء لأول مرة، شغّل `flutter pub get` أو `flutter build apk --release` من داخل مجلد `app`.
