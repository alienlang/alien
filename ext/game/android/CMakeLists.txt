# ext/game/android/CMakeLists.txt -- Android arm64-v8a/x86_64 API 29 JNI + GLES3 host with 16 KiB PT_LOAD page alignment
# and freestanding Typed Alien-S AGDL v1 validator/sizer (ext/game/native/ag_agdl_s.aln).
cmake_minimum_required(VERSION 3.22.1)
project(alien_game_android C)

set(ALIEN_AGDL_OBJ "" CACHE FILEPATH "Optional prebuilt Typed Alien-S ag_agdl_s.o object path")
set(ALIEN_GAME_OBJ "" CACHE FILEPATH "Optional compiled Alien game .o object path")
set(ALIEN_COMPILER "${CMAKE_CURRENT_SOURCE_DIR}/../../../build/alien" CACHE FILEPATH "Path to Alien compiler binary")

if(ALIEN_AGDL_OBJ)
    set(AG_AGDL_OBJ "${ALIEN_AGDL_OBJ}")
    set_source_files_properties("${AG_AGDL_OBJ}" PROPERTIES EXTERNAL_OBJECT TRUE)
else()
    set(_AG_ABI "${ANDROID_ABI}")
    if(NOT _AG_ABI)
        set(_AG_ABI "${CMAKE_ANDROID_ARCH_ABI}")
    endif()
    if(NOT _AG_ABI)
        set(_AG_ABI "${CMAKE_SYSTEM_PROCESSOR}")
    endif()
    if(_AG_ABI STREQUAL "arm64-v8a" OR _AG_ABI STREQUAL "aarch64" OR _AG_ABI STREQUAL "arm64")
        set(_AG_ALIEN_TGT "aarch64-none")
    elseif(_AG_ABI STREQUAL "x86_64" OR _AG_ABI STREQUAL "AMD64")
        set(_AG_ALIEN_TGT "x86-64-none")
    else()
        message(FATAL_ERROR "Unsupported ABI '${_AG_ABI}' for Typed Alien-S ag_agdl_s.aln (expected arm64-v8a/aarch64 or x86_64)")
    endif()
    set(AG_AGDL_SRC "${CMAKE_CURRENT_SOURCE_DIR}/../native/ag_agdl_s.aln")
    set(AG_AGDL_OBJ "${CMAKE_CURRENT_BINARY_DIR}/ag_agdl_s.o")
    add_custom_command(
        OUTPUT "${AG_AGDL_OBJ}"
        COMMAND "${ALIEN_COMPILER}" --target "${_AG_ALIEN_TGT}" -O2 --verify-ir --hidden --file "${AG_AGDL_SRC}" --out-obj "${AG_AGDL_OBJ}"
        DEPENDS "${AG_AGDL_SRC}" "${ALIEN_COMPILER}"
        COMMENT "Compiling freestanding Typed Alien-S ${AG_AGDL_SRC} (${_AG_ALIEN_TGT})"
        VERBATIM
    )
    set_source_files_properties("${AG_AGDL_OBJ}" PROPERTIES EXTERNAL_OBJECT TRUE GENERATED TRUE)
endif()

add_library(alien_game_jni SHARED jni/alien_game_jni.c jni/alien_game_gles3.c "${AG_AGDL_OBJ}")
if(ALIEN_GAME_OBJ)
    set_source_files_properties("${ALIEN_GAME_OBJ}" PROPERTIES EXTERNAL_OBJECT TRUE)
    target_sources(alien_game_jni PRIVATE "${ALIEN_GAME_OBJ}")
endif()
target_include_directories(alien_game_jni PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/../native)
target_compile_options(alien_game_jni PRIVATE -fvisibility=hidden)

# Export ONLY JNI entrypoints (Java_* / JNI_OnLoad / JNI_OnUnload), hiding all internal ag_* symbols.
set(_AG_JNI_MAP "${CMAKE_CURRENT_BINARY_DIR}/jni_exports.map")
file(WRITE "${_AG_JNI_MAP}" "{\n  global:\n    Java_*;\n    JNI_OnLoad;\n    JNI_OnUnload;\n  local:\n    *;\n};\n")

# Required by Android 15+ 16 KiB page-size devices (verified via readelf -l)
target_link_options(alien_game_jni PRIVATE
    "-Wl,-z,max-page-size=16384"
    "-Wl,--version-script=${_AG_JNI_MAP}")
target_link_libraries(alien_game_jni GLESv3 log m)
