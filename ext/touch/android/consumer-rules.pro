# R8 rules that every app with the AlienTouch Android SDK needs. The packed AAR carries them. An app that compiles the
# SDK sources itself lists this file in proguardFiles. tests/touch/android/rules_test.aln checks them.

# libalien_touch_jni.so binds each native method by the names of its class and method, and reads its parameters in
# source order. An unused native method may go.
-keepclasseswithmembers,allowshrinking,includedescriptorclasses class com.alien.touch.** { native <methods>; }

# TouchKit wraps the backend and its input listeners in java.lang.reflect.Proxy objects. It compares the names of backend
# methods and reads listener arguments by position. R8 must also not replace a listener by its only class in the app,
# because the proxy is not of that class. These rules do nothing in an app without TouchKit.
-if class com.alien.touch.kit.TouchKitAndroidAdapter
-keep,allowshrinking interface com.alien.touch.AlienViewBackend { <methods>; }
-if class com.alien.touch.kit.TouchKitAndroidAdapter
-keep,allowobfuscation interface com.alien.touch.AlienViewBackend$*Listener { <methods>; }

# TouchKit reads these two fields by name to give a sheet its Back handler.
-if class com.alien.touch.kit.TouchKitAndroidAdapter
-keepclassmembers,allowshrinking class com.alien.touch.sdk.AndroidViewBackend { com.alien.touch.sdk.AndroidViewModalPresenter modalPresenter; }
-if class com.alien.touch.kit.TouchKitAndroidAdapter
-keepclassmembers,allowshrinking class com.alien.touch.sdk.AndroidViewModalPresenter { java.util.List activeSheetDialogs; }
