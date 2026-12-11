# ext/game/android/CMakeLists.txt -- Android arm64-v8a API 29 JNI + GLES3 host with 16 KiB PT_LOAD page alignment.
cmake_minimum_required(VERSION 3.22.1)
project(alien_game_android C)

add_library(alien_game_jni SHARED jni/alien_game_jni.c jni/alien_game_gles3.c)
target_include_directories(alien_game_jni PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/../native)

# Required by Android 15+ 16 KiB page-size devices (verified via readelf -l)
target_link_options(alien_game_jni PRIVATE "-Wl,-z,max-page-size=16384")
target_link_libraries(alien_game_jni GLESv3 log m)
