cmake_minimum_required(VERSION 3.22.1)
project(alien_touch C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

# Gradle sets ANDROID_ABI; CMake's built-in Android support sets CMAKE_ANDROID_ARCH_ABI instead.
if(DEFINED CMAKE_ANDROID_ARCH_ABI AND NOT "${CMAKE_ANDROID_ARCH_ABI}" STREQUAL "")
    set(AM_ANDROID_ABI "${CMAKE_ANDROID_ARCH_ABI}")
else()
    set(AM_ANDROID_ABI "${ANDROID_ABI}")
endif()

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
set(ALIEN_TOUCH_SDK_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_sdk_leaf_s.o")
set(ALIEN_TOUCH_SDK_LEAF_HDR "" CACHE FILEPATH "Optional prebuilt am_sdk_leaf_s.h (auto-resolved beside SDK .o)")
set(ALIEN_TOUCH_SDK_JNI_C "" CACHE FILEPATH "Optional pre-generated am_sdk_jni.c")
set(ALIEN_TOUCH_CORE_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_core_leaf_s.o")
set(ALIEN_TOUCH_CORE_AOT_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_core_aot_leaf_s.o")
if(DEFINED ALIEN_TOUCH_ANIM_LEAF_OBJ AND NOT "${ALIEN_TOUCH_ANIM_LEAF_OBJ}" STREQUAL "")
    message(FATAL_ERROR "ALIEN_TOUCH_ANIM_LEAF_OBJ is retired; rebuild am_anim_abi.o and set ALIEN_TOUCH_ANIM_ABI_OBJ.")
endif()
set(ALIEN_TOUCH_ANIM_ABI_OBJ "" CACHE FILEPATH "Optional prebuilt am_anim_abi.o (animation engine)")
set(ALIEN_TOUCH_LAYOUT_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_layout_leaf_s.o")
set(ALIEN_TOUCH_CODEC_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_codec_leaf_s.o (AMEV admission)")
set(ALIEN_TOUCH_RECONCILE_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_reconcile_leaf_s.o")
set(ALIEN_TOUCH_VM_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_vm_leaf_s.o (AMBC verifier; non-AOT_ONLY)")
set(ALIEN_TOUCH_CORE_RELOAD_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_core_reload_leaf_s.o (dev only)")
set(ALIEN_TOUCH_RELOAD_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_reload_leaf_s.o (dev only)")
set(ALIEN_TOUCH_HOST_LEAF_OBJ "" CACHE FILEPATH "Optional prebuilt am_android_leaf_s.o (Java host leaves)")
set(ALIEN_TOUCH_HOST_LEAF_JNI_C "" CACHE FILEPATH "Optional pre-generated am_android_leaf_jni.c")

set(AM_ROOT "${CMAKE_CURRENT_LIST_DIR}/../..")
set(ALIEN_REPO_ROOT "${AM_ROOT}/../..")
set(ALIEN_COMPILER "${ALIEN_REPO_ROOT}/build/alien" CACHE FILEPATH "Path to Alien compiler binary")
set(ALIEN_RUNNER "${ALIEN_REPO_ROOT}/build/alien-run" CACHE FILEPATH "Path to Alien script runner binary")

set(AM_NEED_RELOAD OFF)
if(NOT ALIEN_TOUCH_RELEASE AND NOT ALIEN_TOUCH_AOT_ONLY)
    set(AM_NEED_RELOAD ON)
endif()

set(AM_LEAF_OBJS "")
set(AM_LEAF_TGTS "")
set(AM_NEED_BUILD OFF)
if("${ALIEN_TOUCH_JNI_LEAF_OBJ}" STREQUAL "" OR "${ALIEN_TOUCH_SDK_LEAF_OBJ}" STREQUAL "" OR
   "${ALIEN_TOUCH_CORE_LEAF_OBJ}" STREQUAL "" OR "${ALIEN_TOUCH_HOST_LEAF_OBJ}" STREQUAL "" OR
   "${ALIEN_TOUCH_ANIM_ABI_OBJ}" STREQUAL "" OR "${ALIEN_TOUCH_LAYOUT_LEAF_OBJ}" STREQUAL "" OR
   "${ALIEN_TOUCH_CODEC_LEAF_OBJ}" STREQUAL "" OR
   "${ALIEN_TOUCH_RECONCILE_LEAF_OBJ}" STREQUAL "" OR
   "${ALIEN_TOUCH_CORE_AOT_LEAF_OBJ}" STREQUAL "" OR
   (NOT ALIEN_TOUCH_AOT_ONLY AND "${ALIEN_TOUCH_VM_LEAF_OBJ}" STREQUAL "") OR (AM_NEED_RELOAD AND
   ("${ALIEN_TOUCH_CORE_RELOAD_LEAF_OBJ}" STREQUAL "" OR "${ALIEN_TOUCH_RELOAD_LEAF_OBJ}" STREQUAL "")))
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
        if("${AM_ANDROID_ABI}" STREQUAL "arm64-v8a")
            set(AM_JNI_LEAF_TARGET "aarch64-linux-android")
        elseif("${AM_ANDROID_ABI}" STREQUAL "x86_64")
            set(AM_JNI_LEAF_TARGET "x86-64-linux-android")
        else()
            message(FATAL_ERROR "Unsupported 64-bit ANDROID_ABI for am_jni_leaf_s: ${AM_ANDROID_ABI}")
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
        if("${stem}" STREQUAL "am_sdk_leaf_s")
            set(_src "${CMAKE_CURRENT_LIST_DIR}/${stem}.aln")
            set(_obj "${CMAKE_CURRENT_BINARY_DIR}/${stem}.o")
            set(_hdr "${CMAKE_CURRENT_BINARY_DIR}/${stem}.h")
            add_custom_command(
                OUTPUT "${_obj}" "${_hdr}"
                COMMAND "${ALIEN_COMPILER}" --alien-s --hidden --allow-fp-simd
                        --target "${AM_JNI_LEAF_TARGET}" -O2 --verify-ir
                        ${AM_JNI_LEAF_EXTRA_FLAGS} --emit-header "${_hdr}" --file "${_src}" --out-obj "${_obj}"
                DEPENDS "${_src}" "${ALIEN_COMPILER}"
                COMMENT "Compiling Typed Alien-S ${stem} (${AM_JNI_LEAF_TARGET})"
                VERBATIM
            )
            add_custom_target(${stem}_obj DEPENDS "${_obj}" "${_hdr}")
        else()
            set(_src "${ALIEN_REPO_ROOT}/lib/touch/${stem}.aln")
            if(ARGC GREATER 2)
                set(_src "${ARGV2}/${stem}.aln")
            endif()
            set(_fp "")
            if("${stem}" STREQUAL "am_reload_leaf_s" OR "${stem}" STREQUAL "am_codec_leaf_s" OR
               "${stem}" STREQUAL "am_anim_abi")
                set(_src "${ARGV2}/${stem}.als")
            endif()
            if("${stem}" STREQUAL "am_anim_abi")
                set(_fp --allow-fp-simd)
            endif()
            set(_obj "${CMAKE_CURRENT_BINARY_DIR}/${stem}.o")
            add_custom_command(
                OUTPUT "${_obj}"
                COMMAND "${ALIEN_COMPILER}" --alien-s --hidden ${_fp} --target "${AM_JNI_LEAF_TARGET}" -O2 --verify-ir
                        ${AM_JNI_LEAF_EXTRA_FLAGS} --file "${_src}" --out-obj "${_obj}"
                DEPENDS "${_src}" "${ALIEN_COMPILER}"
                COMMENT "Compiling Typed Alien-S ${stem} (${AM_JNI_LEAF_TARGET})"
                VERBATIM
            )
            add_custom_target(${stem}_obj DEPENDS "${_obj}")
        endif()
        set(AM_LEAF_OBJS ${AM_LEAF_OBJS} "${_obj}" PARENT_SCOPE)
        set(AM_LEAF_TGTS ${AM_LEAF_TGTS} ${stem}_obj PARENT_SCOPE)
    endif()
endfunction()
if(NOT "${ALIEN_TOUCH_SDK_LEAF_OBJ}" STREQUAL "")
    set(_sdk_hdr "${ALIEN_TOUCH_SDK_LEAF_HDR}")
    if("${_sdk_hdr}" STREQUAL "")
        get_filename_component(_sdk_obj_dir "${ALIEN_TOUCH_SDK_LEAF_OBJ}" DIRECTORY)
        set(_sdk_hdr "${_sdk_obj_dir}/am_sdk_leaf_s.h")
    endif()
    if(NOT EXISTS "${_sdk_hdr}")
        message(FATAL_ERROR
            "Prebuilt ALIEN_TOUCH_SDK_LEAF_OBJ requires matching am_sdk_leaf_s.h; "
            "place it beside '${ALIEN_TOUCH_SDK_LEAF_OBJ}' or pass -DALIEN_TOUCH_SDK_LEAF_HDR=<path>.")
    endif()
    set(_sdk_staged_hdr "${CMAKE_CURRENT_BINARY_DIR}/am_sdk_leaf_s.h")
    get_filename_component(_sdk_hdr_real "${_sdk_hdr}" REALPATH)
    get_filename_component(_sdk_dst_real "${_sdk_staged_hdr}" REALPATH)
    if(NOT "${_sdk_hdr_real}" STREQUAL "${_sdk_dst_real}")
        add_custom_command(
            OUTPUT "${_sdk_staged_hdr}"
            COMMAND "${CMAKE_COMMAND}" -E copy_if_different "${_sdk_hdr}" "${_sdk_staged_hdr}"
            DEPENDS "${_sdk_hdr}"
            COMMENT "Staging prebuilt am_sdk_leaf_s.h"
            VERBATIM
        )
        add_custom_target(am_sdk_leaf_s_hdr DEPENDS "${_sdk_staged_hdr}")
        list(APPEND AM_LEAF_TGTS am_sdk_leaf_s_hdr)
    endif()
endif()
if(NOT "${ALIEN_TOUCH_SDK_JNI_C}" STREQUAL "")
    if(NOT EXISTS "${ALIEN_TOUCH_SDK_JNI_C}")
        message(FATAL_ERROR "ALIEN_TOUCH_SDK_JNI_C not found at '${ALIEN_TOUCH_SDK_JNI_C}'.")
    endif()
    set(AM_SDK_JNI_C "${ALIEN_TOUCH_SDK_JNI_C}")
else()
    if(NOT EXISTS "${ALIEN_RUNNER}")
        message(FATAL_ERROR
            "ALIEN_RUNNER not found at '${ALIEN_RUNNER}'; build Alien ('make') or pass -DALIEN_TOUCH_SDK_JNI_C=<path>.")
    endif()
    set(AM_SDK_JNI_C "${CMAKE_CURRENT_BINARY_DIR}/am_sdk_jni.c")
    add_custom_command(
        OUTPUT "${AM_SDK_JNI_C}"
        COMMAND "${ALIEN_RUNNER}" --lib-dir "${ALIEN_REPO_ROOT}/lib"
                "${CMAKE_CURRENT_LIST_DIR}/gen_sdk_jni.aln" "${AM_SDK_JNI_C}"
        DEPENDS "${CMAKE_CURRENT_LIST_DIR}/gen_sdk_jni.aln" "${ALIEN_RUNNER}"
        COMMENT "Generating C11 JNI shim am_sdk_jni.c"
        VERBATIM
    )
endif()
if(NOT "${ALIEN_TOUCH_HOST_LEAF_JNI_C}" STREQUAL "")
    if(NOT EXISTS "${ALIEN_TOUCH_HOST_LEAF_JNI_C}")
        message(FATAL_ERROR "ALIEN_TOUCH_HOST_LEAF_JNI_C not found at '${ALIEN_TOUCH_HOST_LEAF_JNI_C}'.")
    endif()
    set(AM_HOST_LEAF_JNI_C "${ALIEN_TOUCH_HOST_LEAF_JNI_C}")
else()
    if(NOT EXISTS "${ALIEN_RUNNER}")
        message(FATAL_ERROR "ALIEN_RUNNER not found at '${ALIEN_RUNNER}'; build Alien ('make') or pass "
                "-DALIEN_TOUCH_HOST_LEAF_JNI_C=<path>.")
    endif()
    set(AM_HOST_LEAF_JNI_C "${CMAKE_CURRENT_BINARY_DIR}/am_android_leaf_jni.c")
    add_custom_command(
        OUTPUT "${AM_HOST_LEAF_JNI_C}"
        COMMAND "${ALIEN_RUNNER}" --lib-dir "${ALIEN_REPO_ROOT}/lib"
                "${AM_ROOT}/android/gen_android_leaf_jni.aln" "${AM_HOST_LEAF_JNI_C}"
        DEPENDS "${AM_ROOT}/android/gen_android_leaf_jni.aln" "${ALIEN_RUNNER}"
        COMMENT "Generating C11 JNI wrappers am_android_leaf_jni.c"
        VERBATIM
    )
endif()
am_configure_leaf("${ALIEN_TOUCH_JNI_LEAF_OBJ}" am_jni_leaf_s)
am_configure_leaf("${ALIEN_TOUCH_SDK_LEAF_OBJ}" am_sdk_leaf_s)
am_configure_leaf("${ALIEN_TOUCH_CORE_LEAF_OBJ}" am_core_leaf_s)
am_configure_leaf("${ALIEN_TOUCH_CORE_AOT_LEAF_OBJ}" am_core_aot_leaf_s)
am_configure_leaf("${ALIEN_TOUCH_ANIM_ABI_OBJ}" am_anim_abi "${AM_ROOT}/core")
am_configure_leaf("${ALIEN_TOUCH_LAYOUT_LEAF_OBJ}" am_layout_leaf_s "${AM_ROOT}/core")
am_configure_leaf("${ALIEN_TOUCH_CODEC_LEAF_OBJ}" am_codec_leaf_s "${AM_ROOT}/core")
am_configure_leaf("${ALIEN_TOUCH_RECONCILE_LEAF_OBJ}" am_reconcile_leaf_s "${AM_ROOT}/core")
am_configure_leaf("${ALIEN_TOUCH_HOST_LEAF_OBJ}" am_android_leaf_s "${AM_ROOT}/android")
if(NOT ALIEN_TOUCH_AOT_ONLY)
    am_configure_leaf("${ALIEN_TOUCH_VM_LEAF_OBJ}" am_vm_leaf_s "${AM_ROOT}/core")
endif()
if(AM_NEED_RELOAD)
    am_configure_leaf("${ALIEN_TOUCH_CORE_RELOAD_LEAF_OBJ}" am_core_reload_leaf_s)
    am_configure_leaf("${ALIEN_TOUCH_RELOAD_LEAF_OBJ}" am_reload_leaf_s "${AM_ROOT}/core")
endif()

set(AM_SOURCES
    "${AM_ROOT}/android/am_jni_bridge.c"
    "${AM_HOST_LEAF_JNI_C}"
    "${AM_SDK_JNI_C}"
    "${AM_ROOT}/core/am_ambp_stream.c"
    "${AM_ROOT}/core/am_codec.c"
    "${AM_ROOT}/core/am_layout.c"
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
    "${CMAKE_CURRENT_BINARY_DIR}"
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
    -ffunction-sections
    -fdata-sections
)
# Size builds need this to drop the spare weak helper copies.
target_link_options(alien_touch_jni PRIVATE "-Wl,--gc-sections")
if(ANDROID OR CMAKE_SYSTEM_NAME STREQUAL "Linux")
    target_link_options(alien_touch_jni PRIVATE "-Wl,--no-undefined")
endif()

if(ANDROID AND AM_ANDROID_ABI STREQUAL "arm64-v8a")
    # The JNI class cache and the runtime busy flag must not import __aarch64_cas* helpers.
    target_compile_options(alien_touch_jni PRIVATE -mno-outline-atomics)
endif()

if(ANDROID AND CMAKE_SIZEOF_VOID_P EQUAL 8)
    # Android 15 (SDK 35) 16 KB ELF page-size alignment requirement for 64-bit ABIs.
    target_link_options(alien_touch_jni PRIVATE "-Wl,-z,max-page-size=16384")
endif()
