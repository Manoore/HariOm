# Release (R8) keep rules for native SDKs used through Flutter plugins.

# Razorpay (https://razorpay.com/docs/payments/payment-gateway/android-integration/standard/)
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** { *; }
-optimizations !method/inlining/*
-keepclasseswithmembers class * {
  public void onPayment*(...);
}

# 100ms video (hmssdk_flutter) and WebRTC
-keep class live.hms.** { *; }
-dontwarn live.hms.**
-keep class org.webrtc.** { *; }
-dontwarn org.webrtc.**

# Firebase / Google Play services are covered by their own consumer rules.
