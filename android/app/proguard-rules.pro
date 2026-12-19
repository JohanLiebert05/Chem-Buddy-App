# Optional ML Kit script packs are not bundled. Latin OCR still works.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Optional Play Core deferred-components classes referenced by Flutter engine
-dontwarn com.google.android.play.core.**

# Keep Flutter engine & plugin entrypoints
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep flutter_local_notifications scheduled alarm / boot receivers
-keep class com.dexterous.** { *; }

# Keep pdfx JNI/PDFium bridge classes
-keep class io.scer.pdfx.** { *; }
-keep class dev.fluttercommunity.** { *; }
