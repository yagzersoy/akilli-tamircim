# ═══════════════════════════════════════════════════════════════
# Akıllı Tamircim — ProGuard / R8 Kuralları
# R8 isMinifyEnabled = true olduğunda bu kurallar KRİTİKTİR
# ═══════════════════════════════════════════════════════════════

# Flutter engine koruması
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# ExoPlayer / Media3 — video_player eklentisi için KRİTİK
-keep class com.google.android.exoplayer2.** { *; }
-keep class androidx.media3.** { *; }
-dontwarn com.google.android.exoplayer2.**
-dontwarn androidx.media3.**

# Firebase
-keep class com.google.firebase.** { *; }
-dontwarn com.google.firebase.**
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**

# Google Sign-In
-keep class com.google.android.gms.auth.** { *; }
-keep class com.google.android.gms.common.** { *; }

# Google ML Kit
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**

# Camera plugin
-keep class io.flutter.plugins.camera.** { *; }

# Bluetooth Serial
-keep class io.github.nickshuang.** { *; }

# Flutter Blue Plus (BLE)
-keep class com.lib.flutter_blue_plus.** { *; }
-keep class com.boskokg.flutter_blue_plus.** { *; }
-dontwarn com.lib.flutter_blue_plus.**

# OkHttp / HTTP
-keep class okhttp3.** { *; }
-keep class okio.** { *; }
-dontwarn okhttp3.**
-dontwarn okio.**

# Gson (Firebase/Google serileştirme)
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*

# Genel Android kuralları
-keepattributes *Annotation*
-keepattributes SourceFile,LineNumberTable
-keep public class * extends java.lang.Exception

# R8 full mode uyumluluğu
-keep,allowobfuscation,allowshrinking class kotlin.coroutines.Continuation

# Kotlin serialization
-keepclassmembers class kotlinx.serialization.** { *; }
-keepclasseswithmembers class * {
    kotlinx.serialization.KSerializer serializer(...);
}

# Enum'ları koru (OBD ConnectionType vb.)
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

