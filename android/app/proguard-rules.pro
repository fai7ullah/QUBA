# flutter_local_notifications stores scheduled alerts with Gson; keep the
# generic type info R8 would otherwise strip (fixes "Missing type parameter").
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
