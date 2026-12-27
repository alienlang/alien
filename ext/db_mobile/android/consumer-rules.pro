# R8 rules that every app with AlienDB Mobile needs. A library module passes this file to consumerProguardFiles, and an
# app that compiles AlienDB.kt itself lists it in proguardFiles. tests/touch/android/rules_test.aln checks it.

# libaliendb_mobile.so binds each native method by the names of its class and method, and reads its parameters in
# source order. An unused native method may go. The library looks up nothing else by name.
-keepclasseswithmembers,allowshrinking,includedescriptorclasses class com.alien.dbmobile.** { native <methods>; }
