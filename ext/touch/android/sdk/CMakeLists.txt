cmake_minimum_required(VERSION 3.22.1)
project(alien_touch C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

option(ALIEN_TOUCH_RELEASE "Exclude dev hot-reload protocol and nativeHotReload symbols" OFF)
option(ALIEN_TOUCH_EMBED_AOT "Link a compile-time generated AOT C11 module" OFF)
option(ALIEN_TOUCH_WAVE3_SHELL "Exclude mutable AOT vtable registry in Wave 3 shell builds" OFF)
option(ALIEN_TOUCH_AOT_ONLY "Exclude bytecode loading and mutable AOT registry" OFF)
set(ALIEN_TOUCH_AOT_SRC "" CACHE FILEPATH "Optional generated AOT C11 source file")

set(AM_ROOT "${CMAKE_CURRENT_LIST_DIR}/../..")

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

if(NOT ALIEN_TOUCH_RELEASE AND NOT ALIEN_TOUCH_AOT_ONLY)
    list(APPEND AM_SOURCES "${AM_ROOT}/core/am_reload.c")
endif()

if(ALIEN_TOUCH_EMBED_AOT AND NOT "${ALIEN_TOUCH_AOT_SRC}" STREQUAL "")
    list(APPEND AM_SOURCES "${ALIEN_TOUCH_AOT_SRC}")
endif()

add_library(alien_touch_jni SHARED ${AM_SOURCES})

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
