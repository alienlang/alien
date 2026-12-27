# R8 rules that every app with the AlienGames Android host needs. An app that compiles AlienGamesActivity.java itself lists
# this file in proguardFiles. tests/touch/android/rules_test.aln checks it.

# libalien_game_jni.so binds each native method by the names of its class and method, and reads its parameters in
# source order. An unused native method may go. The library looks up nothing of the app by name.
-keepclasseswithmembers,allowshrinking,includedescriptorclasses class org.alienlang.games.** { native <methods>; }
