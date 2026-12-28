# Android arm64-v8a/x86_64 API 29 JNI + GLES3 host with 16 KiB PT_LOAD alignment.
cmake_minimum_required(VERSION 3.22.1)
project(alien_game_android C)

get_filename_component(ALIEN_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../../.." ABSOLUTE)
set(ALIEN_COMPILER "${ALIEN_ROOT}/build/alien" CACHE FILEPATH "Path to Alien compiler binary")
set(ALIEN_AGDL_OBJ "" CACHE FILEPATH "Optional prebuilt Typed Alien-S ag_agdl_s.o")
set(ALIEN_GAME_OBJ "" CACHE FILEPATH "Optional prebuilt game object compiled with --lib --lib-shared-rt")
set(ALIEN_GAME_SOURCE "${ALIEN_ROOT}/examples/games/saucer_breaker/saucer_breaker_native.aln"
    CACHE FILEPATH "Native ag_* game entry source when ALIEN_GAME_OBJ is unset")

set(_AG_ABI "${ANDROID_ABI}")
if(NOT _AG_ABI)
    set(_AG_ABI "${CMAKE_ANDROID_ARCH_ABI}")
endif()
if(NOT _AG_ABI)
    set(_AG_ABI "${CMAKE_SYSTEM_PROCESSOR}")
endif()
if(_AG_ABI MATCHES "^(arm64-v8a|aarch64|arm64)$")
    set(_AG_ARCH "aarch64")
elseif(_AG_ABI MATCHES "^(x86_64|AMD64)$")
    set(_AG_ARCH "x86-64")
else()
    message(FATAL_ERROR "Unsupported AlienGames Android ABI '${_AG_ABI}'")
endif()
set(_AG_TARGET "${_AG_ARCH}-linux-android")

if(ALIEN_AGDL_OBJ)
    set(AG_AGDL_OBJ "${ALIEN_AGDL_OBJ}")
else()
    set(AG_AGDL_SRC "${CMAKE_CURRENT_SOURCE_DIR}/../native/ag_agdl_s.aln")
    set(AG_AGDL_OBJ "${CMAKE_CURRENT_BINARY_DIR}/ag_agdl_s.o")
    add_custom_command(
        OUTPUT "${AG_AGDL_OBJ}"
        COMMAND "${ALIEN_COMPILER}" --target "${_AG_ARCH}-none" -O2 --verify-ir --hidden
                --file "${AG_AGDL_SRC}" --out-obj "${AG_AGDL_OBJ}"
        DEPENDS "${AG_AGDL_SRC}" "${ALIEN_COMPILER}"
        VERBATIM
    )
    set_source_files_properties("${AG_AGDL_OBJ}" PROPERTIES GENERATED TRUE)
endif()

# Native game entries keep their state pointer in this leaf.
set(AG_STATE_SRC "${CMAKE_CURRENT_SOURCE_DIR}/../native/ag_state_s.aln")
set(AG_STATE_OBJ "${CMAKE_CURRENT_BINARY_DIR}/ag_state_s.o")
add_custom_command(
    OUTPUT "${AG_STATE_OBJ}"
    COMMAND "${ALIEN_COMPILER}" --target "${_AG_ARCH}-none" -O2 --verify-ir --hidden --allow-static-mut
            --file "${AG_STATE_SRC}" --out-obj "${AG_STATE_OBJ}"
    DEPENDS "${AG_STATE_SRC}" "${ALIEN_COMPILER}"
    VERBATIM
)

set(AG_JNI_SRC "${CMAKE_CURRENT_SOURCE_DIR}/jni/alien_game_jni.aln")
set(AG_JNI_OBJ "${CMAKE_CURRENT_BINARY_DIR}/alien_game_jni.o")
add_custom_command(
    OUTPUT "${AG_JNI_OBJ}"
    COMMAND "${ALIEN_COMPILER}" --target "${_AG_TARGET}" --lib --lib-shared-rt
            --lib-prefix ag_jni_ --lib-dir "${ALIEN_ROOT}/lib" -O2 --strict-types --verify-ir --caps ffi
            --file "${AG_JNI_SRC}" --out-obj "${AG_JNI_OBJ}"
    DEPENDS "${AG_JNI_SRC}" "${CMAKE_CURRENT_SOURCE_DIR}/jni/alien_game_gles3.aln"
            "${ALIEN_ROOT}/lib/macros.aln" "${ALIEN_ROOT}/lib/game/android_jni_guard.aln" "${ALIEN_COMPILER}"
    VERBATIM
)

if(ALIEN_GAME_OBJ)
    get_filename_component(AG_GAME_OBJ "${ALIEN_GAME_OBJ}" ABSOLUTE)
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${AG_GAME_OBJ}")
    execute_process(COMMAND "${CMAKE_NM}" -u "${AG_GAME_OBJ}"
        RESULT_VARIABLE _AG_NM_STATUS OUTPUT_VARIABLE _AG_UNDEFINED ERROR_VARIABLE _AG_NM_ERROR)
    if(NOT _AG_NM_STATUS EQUAL 0 OR NOT _AG_UNDEFINED MATCHES "[ 	]U[ 	]+rt_lib_shared_init_mod\n")
        message(FATAL_ERROR "ALIEN_GAME_OBJ must be compiled with --lib --lib-shared-rt for ${_AG_TARGET}. ${_AG_NM_ERROR}")
    endif()
else()
    if(NOT ALIEN_GAME_SOURCE)
        message(FATAL_ERROR "Set ALIEN_GAME_SOURCE to a native game entry or pass a shared-runtime ALIEN_GAME_OBJ")
    endif()
    get_filename_component(AG_GAME_SRC "${ALIEN_GAME_SOURCE}" ABSOLUTE)
    # The entry may import any standard-library module and any module under its own directory.
    set(AG_GAME_OBJ "${CMAKE_CURRENT_BINARY_DIR}/alien_game.o")
    get_filename_component(_AG_GAME_DIR "${AG_GAME_SRC}" DIRECTORY)
    file(GLOB_RECURSE ALIEN_LIB_SOURCES CONFIGURE_DEPENDS "${ALIEN_ROOT}/lib/*.aln")
    file(GLOB_RECURSE _AG_GAME_SOURCES CONFIGURE_DEPENDS "${_AG_GAME_DIR}/*.aln")
    add_custom_command(
        OUTPUT "${AG_GAME_OBJ}"
        COMMAND "${ALIEN_COMPILER}" --target "${_AG_TARGET}" --lib --lib-shared-rt
                --lib-dir "${ALIEN_ROOT}/lib" -O2 --strict-types
                --file "${AG_GAME_SRC}" --out-obj "${AG_GAME_OBJ}"
        DEPENDS "${AG_GAME_SRC}" ${_AG_GAME_SOURCES} ${ALIEN_LIB_SOURCES} "${ALIEN_COMPILER}"
        VERBATIM
    )
    set_source_files_properties("${AG_GAME_OBJ}" PROPERTIES GENERATED TRUE)
endif()

set(AG_RT_OBJ "${CMAKE_CURRENT_BINARY_DIR}/alien_game_rt.o")
add_custom_command(
    OUTPUT "${AG_RT_OBJ}"
    COMMAND "${ALIEN_COMPILER}" --target "${_AG_TARGET}" --lib --emit-lib-rt
            --rt-from "${AG_GAME_OBJ}" --rt-from "${AG_JNI_OBJ}" --out-obj "${AG_RT_OBJ}"
    DEPENDS "${AG_GAME_OBJ}" "${AG_JNI_OBJ}" "${ALIEN_COMPILER}"
    VERBATIM
)

set_source_files_properties("${AG_JNI_OBJ}" "${AG_RT_OBJ}" "${AG_STATE_OBJ}" PROPERTIES GENERATED TRUE)
set_source_files_properties("${AG_JNI_OBJ}" "${AG_RT_OBJ}" "${AG_AGDL_OBJ}" "${AG_STATE_OBJ}" "${AG_GAME_OBJ}"
    PROPERTIES EXTERNAL_OBJECT TRUE)
add_library(alien_game_jni SHARED
    "${AG_JNI_OBJ}" "${AG_RT_OBJ}" "${AG_AGDL_OBJ}" "${AG_STATE_OBJ}" "${AG_GAME_OBJ}")
set_target_properties(alien_game_jni PROPERTIES LINKER_LANGUAGE C)

set(_AG_JNI_MAP "${CMAKE_CURRENT_BINARY_DIR}/jni_exports.map")
file(WRITE "${_AG_JNI_MAP}" "{\n  global:\n    Java_*;\n  local:\n    *;\n};\n")
set_target_properties(alien_game_jni PROPERTIES LINK_DEPENDS "${_AG_JNI_MAP}")
target_link_options(alien_game_jni PRIVATE
    "-Wl,-z,max-page-size=16384"
    "-Wl,--no-undefined"
    "-Wl,--version-script=${_AG_JNI_MAP}")
target_link_libraries(alien_game_jni GLESv3 log m)
