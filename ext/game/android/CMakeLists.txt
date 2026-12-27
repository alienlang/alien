# ext/game/android/CMakeLists.txt -- Android arm64-v8a/x86_64 API 29 JNI + GLES3 host with 16 KiB PT_LOAD page alignment
# and two freestanding Typed Alien-S leaves from ext/game/native: ag_agdl_s.aln and ag_gles3_draw_s.aln.
cmake_minimum_required(VERSION 3.22.1)
project(alien_game_android C)

set(ALIEN_AGDL_OBJ "" CACHE FILEPATH "Optional prebuilt Typed Alien-S ag_agdl_s.o object path")
set(ALIEN_GLES3_DRAW_OBJ "" CACHE FILEPATH "Optional prebuilt ag_gles3_draw_s.o with its header beside it")
set(ALIEN_GAME_OBJ "" CACHE FILEPATH "Optional compiled Alien game .o object path")
set(ALIEN_COMPILER "${CMAKE_CURRENT_SOURCE_DIR}/../../../build/alien" CACHE FILEPATH "Path to Alien compiler binary")

if(NOT ALIEN_AGDL_OBJ OR NOT ALIEN_GLES3_DRAW_OBJ)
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
        message(FATAL_ERROR "Unsupported ABI '${_AG_ABI}' (expected arm64-v8a/aarch64 or x86_64)")
    endif()
endif()

# Compile ../native/<name>.aln to an object and header here, or use a prebuilt object.
function(ag_alien_leaf name prebuilt out_obj)
    set(_obj "${prebuilt}")
    if(NOT _obj)
        set(_src "${CMAKE_CURRENT_SOURCE_DIR}/../native/${name}.aln")
        set(_obj "${CMAKE_CURRENT_BINARY_DIR}/${name}.o")
        set(_hdr "${CMAKE_CURRENT_BINARY_DIR}/${name}.h")
        add_custom_command(
            OUTPUT "${_obj}" "${_hdr}"
            COMMAND "${ALIEN_COMPILER}" --target "${_AG_ALIEN_TGT}" -O2 --verify-ir --hidden --file "${_src}" --out-obj "${_obj}" --emit-header "${_hdr}" --emit-struct-defs
            DEPENDS "${_src}" "${ALIEN_COMPILER}"
            VERBATIM
        )
    endif()
    set_source_files_properties("${_obj}" PROPERTIES EXTERNAL_OBJECT TRUE)
    set(${out_obj} "${_obj}" PARENT_SCOPE)
endfunction()

ag_alien_leaf(ag_agdl_s "${ALIEN_AGDL_OBJ}" AG_AGDL_OBJ)
ag_alien_leaf(ag_gles3_draw_s "${ALIEN_GLES3_DRAW_OBJ}" AG_GLES3_DRAW_OBJ)
get_filename_component(_AG_DRAW_INC "${AG_GLES3_DRAW_OBJ}" DIRECTORY)
set_source_files_properties(jni/alien_game_gles3.c PROPERTIES OBJECT_DEPENDS "${_AG_DRAW_INC}/ag_gles3_draw_s.h")

add_library(alien_game_jni SHARED jni/alien_game_jni.c jni/alien_game_gles3.c "${AG_AGDL_OBJ}")
target_sources(alien_game_jni PRIVATE "${AG_GLES3_DRAW_OBJ}")
if(ALIEN_GAME_OBJ)
    set_source_files_properties("${ALIEN_GAME_OBJ}" PROPERTIES EXTERNAL_OBJECT TRUE)
    target_sources(alien_game_jni PRIVATE "${ALIEN_GAME_OBJ}")
endif()
target_include_directories(alien_game_jni PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/../native "${_AG_DRAW_INC}")
target_compile_options(alien_game_jni PRIVATE -fvisibility=hidden)

# Export ONLY JNI entrypoints (Java_*), hiding all internal ag_* symbols.
set(_AG_JNI_MAP "${CMAKE_CURRENT_BINARY_DIR}/jni_exports.map")
file(WRITE "${_AG_JNI_MAP}" "{\n  global:\n    Java_*;\n  local:\n    *;\n};\n")

# Required by Android 15+ 16 KiB page-size devices (verified via readelf -l)
target_link_options(alien_game_jni PRIVATE
    "-Wl,-z,max-page-size=16384"
    "-Wl,--version-script=${_AG_JNI_MAP}")
target_link_libraries(alien_game_jni GLESv3 log m)
