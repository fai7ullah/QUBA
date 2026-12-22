# flutter_local_notifications stores scheduled alerts with Gson; keep the
# generic type info R8 would otherwise strip (fixes "Missing type parameter").
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# --- QUBA security hardening 2026-12-22 (R8 on) ---
# Flutter embedding + plugin entry points are reached by reflection /
# JNI / manifest names; keep them, obfuscate everything else.
-keep class io.flutter.** { *; }
-keep class com.quba.app.MainActivity { *; }
-keep class com.quba.app.AdhanActivity { *; }
-keep class com.quba.app.*Receiver { *; }
-keep class com.quba.app.*Service { *; }
-keep class com.quba.app.*Provider { *; }
-keep class com.ryanheise.** { *; }
-keep class com.baseflow.** { *; }
-keep class dev.fluttercommunity.** { *; }
-keep class es.antonborri.** { *; }
-keep class io.github.** { *; }
-dontwarn io.flutter.**
