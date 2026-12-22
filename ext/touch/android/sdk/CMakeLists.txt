cmake_minimum_required(VERSION 3.22.1)
project(alien_touch C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

if(NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR
        "alien_touch_jni requires a 64-bit ABI (arm64-v8a, x86_64, or 64-bit host Linux); "
        "32-bit ABIs such as armeabi-v7a are unsupported by Typed Alien-S am_jni_leaf_s.o")
endif()

option(ALIEN_TOUCH_RELEASE "Exclude dev hot-reload protocol and nativeHotReload symbols" OFF)
option(ALIEN_TOUCH_EMBED_AOT "Link a compile-time generated AOT C11 module" OFF)
option(ALIEN_TOUCH_WAVE3_SHELL "Exclude mutable AOT vtable registry in Wave 3 shell builds" OFF)
option(ALIEN_TOUCH_AOT_ONLY "Exclude bytecode loading and mutable AOT registry" OFF)
set(ALIEN_TOUCH_AOT_SRC "" CACHE FILEPATH "Optional generated AOT C11 source file")
set(ALIEN_TOUCH_JNI_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_jni_leaf_s.o")
set(ALIEN_TOUCH_CORE_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_core_leaf_s.o")
set(ALIEN_TOUCH_CORE_AOT_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_core_aot_leaf_s.o")
set(ALIEN_TOUCH_CORE_RELOAD_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_core_reload_leaf_s.o (dev only)")

set(AM_ROOT "${CMAKE_CURRENT_LIST_DIR}/../..")
set(ALIEN_REPO_ROOT "${AM_ROOT}/../..")
set(ALIEN_COMPILER "${ALIEN_REPO_ROOT}/build/alien" CACHE FILEPATH "Path to Alien compiler binary")

set(AM_NEED_RELOAD OFF)
if(NOT ALIEN_TOUCH_RELEASE AND NOT ALIEN_TOUCH_AOT_ONLY)
    set(AM_NEED_RELOAD ON)
endif()

set(AM_LEAF_OBJS "")
set(AM_LEAF_TGTS "")
set(AM_NEED_BUILD OFF)
if("${ALIEN_TOUCH_JNI_LEAF_OBJ}" STREQUAL "" OR "${ALIEN_TOUCH_CORE_LEAF_OBJ}" STREQUAL "" OR
   "${ALIEN_TOUCH_CORE_AOT_LEAF_OBJ}" STREQUAL "" OR (AM_NEED_RELOAD AND "${ALIEN_TOUCH_CORE_RELOAD_LEAF_OBJ}" STREQUAL ""))
    set(AM_NEED_BUILD ON)
endif()

if(AM_NEED_BUILD)
    if(NOT EXISTS "${ALIEN_COMPILER}")
        message(FATAL_ERROR "ALIEN_COMPILER not found at '${ALIEN_COMPILER}'; build Alien ('make') or pass prebuilt -DALIEN_TOUCH_*_LEAF_OBJ paths.")
    endif()
    set(AM_JNI_LEAF_EXTRA_FLAGS "")
    if(ANDROID)
        set(AM_ANDROID_API "28")
        if(DEFINED ANDROID_PLATFORM_LEVEL AND NOT "${ANDROID_PLATFORM_LEVEL}" STREQUAL "")
            set(AM_ANDROID_API "${ANDROID_PLATFORM_LEVEL}")
        endif()
        if("${ANDROID_ABI}" STREQUAL "arm64-v8a")
            set(AM_JNI_LEAF_TARGET "aarch64-linux-android")
        elseif("${ANDROID_ABI}" STREQUAL "x86_64")
            set(AM_JNI_LEAF_TARGET "x86-64-linux-android")
        else()
            message(FATAL_ERROR "Unsupported 64-bit ANDROID_ABI for am_jni_leaf_s: ${ANDROID_ABI}")
        endif()
        list(APPEND AM_JNI_LEAF_EXTRA_FLAGS "--android-api" "${AM_ANDROID_API}")
    else()
        if(CMAKE_SYSTEM_PROCESSOR MATCHES "^(x86_64|AMD64)$")
            set(AM_JNI_LEAF_TARGET "x86-64-linux")
        elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(aarch64|arm64)$")
            set(AM_JNI_LEAF_TARGET "aarch64-linux")
        else()
            message(FATAL_ERROR "Unsupported 64-bit host processor for am_jni_leaf_s: ${CMAKE_SYSTEM_PROCESSOR}")
        endif()
    endif()
endif()
function(am_configure_leaf prebuilt stem)
    if(NOT "${prebuilt}" STREQUAL "")
        set(AM_LEAF_OBJS ${AM_LEAF_OBJS} "${prebuilt}" PARENT_SCOPE)
    else()
        set(_src "${ALIEN_REPO_ROOT}/lib/touch/${stem}.aln")
        set(_obj "${CMAKE_CURRENT_BINARY_DIR}/${stem}.o")
        add_custom_command(
            OUTPUT "${_obj}"
            COMMAND "${ALIEN_COMPILER}" --alien-s --hidden --target "${AM_JNI_LEAF_TARGET}" -O2 --verify-ir
                    ${AM_JNI_LEAF_EXTRA_FLAGS} --file "${_src}" --out-obj "${_obj}"
            DEPENDS "${_src}" "${ALIEN_COMPILER}"
            COMMENT "Compiling Typed Alien-S ${stem} (${AM_JNI_LEAF_TARGET})"
            VERBATIM
        )
        add_custom_target(${stem}_obj DEPENDS "${_obj}")
        set(AM_LEAF_OBJS ${AM_LEAF_OBJS} "${_obj}" PARENT_SCOPE)
        set(AM_LEAF_TGTS ${AM_LEAF_TGTS} ${stem}_obj PARENT_SCOPE)
    endif()
endfunction()
am_configure_leaf("${ALIEN_TOUCH_JNI_LEAF_OBJ}" am_jni_leaf_s)
am_configure_leaf("${ALIEN_TOUCH_CORE_LEAF_OBJ}" am_core_leaf_s)
am_configure_leaf("${ALIEN_TOUCH_CORE_AOT_LEAF_OBJ}" am_core_aot_leaf_s)
if(AM_NEED_RELOAD)
    am_configure_leaf("${ALIEN_TOUCH_CORE_RELOAD_LEAF_OBJ}" am_core_reload_leaf_s)
endif()

set(AM_SOURCES
    "${AM_ROOT}/android/am_jni_bridge.c"
    "${AM_ROOT}/core/am_ambp_stream.c"
    "${AM_ROOT}/core/am_layout_v2.c"
    "${AM_ROOT}/core/am_anim.c"
    "${AM_ROOT}/core/am_codec.c"
    "${AM_ROOT}/core/am_layout.c"
    "${AM_ROOT}/core/am_primitives.c"
    "${AM_ROOT}/core/am_reconcile.c"
    "${AM_ROOT}/core/am_runtime.c"
    "${AM_ROOT}/core/am_vm.c"
)

if(AM_NEED_RELOAD)
    list(APPEND AM_SOURCES "${AM_ROOT}/core/am_reload.c")
endif()

if(ALIEN_TOUCH_EMBED_AOT AND NOT "${ALIEN_TOUCH_AOT_SRC}" STREQUAL "")
    list(APPEND AM_SOURCES "${ALIEN_TOUCH_AOT_SRC}")
endif()

add_library(alien_touch_jni SHARED ${AM_SOURCES} ${AM_LEAF_OBJS})
foreach(_leaf_t IN LISTS AM_LEAF_TGTS)
    add_dependencies(alien_touch_jni ${_leaf_t})
endforeach()

target_include_directories(alien_touch_jni PRIVATE
    "${AM_ROOT}/core"
)

if(ALIEN_TOUCH_RELEASE)
    target_compile_definitions(alien_touch_jni PRIVATE ALIEN_TOUCH_RELEASE)
endif()

if(ALIEN_TOUCH_EMBED_AOT)
    target_compile_definitions(alien_touch_jni PRIVATE ALIEN_TOUCH_ANDROID_EMBED_AOT)
endif()

if(ALIEN_TOUCH_WAVE3_SHELL)
    target_compile_definitions(alien_touch_jni PRIVATE ALIEN_TOUCH_WAVE3_SHELL)
endif()

if(ALIEN_TOUCH_AOT_ONLY)
    target_compile_definitions(alien_touch_jni PRIVATE ALIEN_TOUCH_AOT_ONLY)
endif()

target_compile_options(alien_touch_jni PRIVATE
    -Wall
    -Wextra
    -Werror
    -fvisibility=hidden
)

if(ANDROID AND CMAKE_SIZEOF_VOID_P EQUAL 8)
    # Android 15 (SDK 35) 16 KB ELF page-size alignment requirement for 64-bit ABIs.
    target_link_options(alien_touch_jni PRIVATE "-Wl,-z,max-page-size=16384")
endif()
