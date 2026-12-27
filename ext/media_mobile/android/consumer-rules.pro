# R8 rules that every app with AlienMedia needs. An AAR carries them as proguard.txt, and an app that compiles
# AlienMedia.kt itself lists this file in proguardFiles. tests/touch/android/rules_test.aln checks it.

# libalien_media_jni.so binds each native method by the names of its class and method, and reads its parameters in
# source order. An unused native method may go. The library looks up nothing of the app by name.
-keepclasseswithmembers,allowshrinking,includedescriptorclasses class dev.alien.media.** { native <methods>; }
