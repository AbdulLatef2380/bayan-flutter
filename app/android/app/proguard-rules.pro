# google_mlkit_text_recognition references optional language-specific recognizers,
# but the plugin dependency used by this app ships only the Latin model.
# These classes are selected conditionally at runtime and are safe to omit.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
