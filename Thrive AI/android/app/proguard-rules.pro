# Flutter engine + embedding
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Google Sign-In (google_sign_in plugin)
-keep class com.google.android.gms.auth.** { *; }
-keep class com.google.android.gms.common.** { *; }

# flutter_secure_storage (Tink keyset handling via reflection)
-keep class com.google.crypto.tink.** { *; }

# Keep annotations used by the above
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
