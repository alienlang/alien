# Non-Bootstrap C-Floor & Typed Alien-S Blocker Audit

Point-in-time file-by-file inventory of all non-`.aln` source files outside `bench/`, `docs/`, `proofs/`, and `fuzz/` in `github.com/alienlang/alien` at commit `a6e83fc9edae8b57a9ce0904186ef87a07eb0a5f` (2026-12-23 UTC). Tracks progress toward the bootstrap-only C North Star (`tools/bootstrap/stage0_vm.c`, 13,556 LOC) and ranks Typed Alien-S Phase 3 compiler feature unlockers by exact LOC unlocked.

```text
NON-.ALN FLOOR SNAPSHOT, 2026-12-23 UTC (excl. bench/, docs/, proofs/, fuzz/)
--------------------------------------------------------------------------------
  1. Typed Alien-S C-logic inventory (.c/.h/.s, excl. ext_ml_root_h):  296 files /    82,442 LOC
  2. Irreducible Exempt C (stage0_vm.c, C-ABI headers, tiny shims)  :   44 files /    19,648 LOC
  3. ML GPU root headers (ext_ml_root_h: ext/ml/*.h)                :  166 files /   154,450 LOC
  4. Non-C Host/SDK/Test/Example files (.m/.mm/.swift/.java/.mjs/..):  205 files /    65,398 LOC
  TOTAL NON-.ALN CODE INVENTORY (excl. bench/docs/proofs/fuzz)      :  711 files /   321,938 LOC

SECTION 1: PHASE 3 COMPILER FEATURE UNLOCK MATRIX (82,442-LOC C-LOGIC INVENTORY)
--------------------------------------------------------------------------------
  READY_NOW_NO_BLOCKER                :  124 files |  27,455 LOC ( 33.3%)
      -> No compiler blocker today (convertible now with --allow-fp-simd / call-c-fn / c-ptr atomics)
  BLOCKER_BSS_DATA_STATIC_STATE       :   24 files |  16,726 LOC ( 20.3%)
      -> Module-level mutable .bss/.data static state, registries, global caches/arenas
  BLOCKER_SYSCALL_OS_THREADING        :   24 files |   7,815 LOC (  9.5%)
      -> --allow-syscall / POSIX/Linux/Mach/Win32/pthread/mmap/driver FFI calls
  BLOCKER_V256_V512_BF16_F16_SIMD     :    5 files |   6,898 LOC (  8.4%)
      -> v256/v512 AVX2/AVX-512 or bf16/f16/fp8 hardware SIMD/tensor intrinsics
  BLOCKER_EXTERN_FN_CALL_INDIRECT     :   18 files |   6,110 LOC (  7.4%)
      -> Missing extern-fn / call-indirect C callbacks, variadic FFI, dlsym trampolines
  BLOCKER_CROSS_MODULE_TYPED_S_LINK   :   18 files |   5,043 LOC (  6.1%)
      -> Cross-module Typed Alien-S imports / multi-file .o linking & *_leaf_s.h bridge elimination
  IRREDUCIBLE_HOST_SDK_SHIM           :   83 files |  12,395 LOC ( 15.0%)
      -> Genuinely irreducible arch boot/IRQ/HAL assembly & Apple ObjC/UIKit/CoreAudio/Android JNI host shims

BY DOMAIN x PRIMARY BLOCKER CATEGORY (C-LOGIC INVENTORY):
  [ML & GPU] Total: 122 files / 34,940 LOC
    - READY_NOW_NO_BLOCKER                :  78 files |  12,672 LOC
    - BLOCKER_BSS_DATA_STATIC_STATE       :  16 files |   8,566 LOC
    - BLOCKER_SYSCALL_OS_THREADING        :  12 files |   3,862 LOC
    - BLOCKER_V256_V512_BF16_F16_SIMD     :   4 files |   6,825 LOC
    - BLOCKER_EXTERN_FN_CALL_INDIRECT     :  10 files |   2,559 LOC
    - IRREDUCIBLE_HOST_SDK_SHIM           :   2 files |     456 LOC
  [Mobile] Total: 66 files / 30,592 LOC
    - READY_NOW_NO_BLOCKER                :  31 files |  12,826 LOC
    - BLOCKER_BSS_DATA_STATIC_STATE       :   8 files |   8,160 LOC
    - BLOCKER_SYSCALL_OS_THREADING        :   2 files |   1,689 LOC
    - BLOCKER_EXTERN_FN_CALL_INDIRECT     :   5 files |   2,938 LOC
    - BLOCKER_CROSS_MODULE_TYPED_S_LINK   :   7 files |   2,659 LOC
    - IRREDUCIBLE_HOST_SDK_SHIM           :  13 files |   2,320 LOC
  [Core] Total: 47 files / 8,700 LOC
    - READY_NOW_NO_BLOCKER                :  15 files |   1,957 LOC
    - BLOCKER_SYSCALL_OS_THREADING        :  10 files |   2,264 LOC
    - BLOCKER_V256_V512_BF16_F16_SIMD     :   1 files |      73 LOC
    - BLOCKER_EXTERN_FN_CALL_INDIRECT     :   3 files |     613 LOC
    - BLOCKER_CROSS_MODULE_TYPED_S_LINK   :  11 files |   2,384 LOC
    - IRREDUCIBLE_HOST_SDK_SHIM           :   7 files |   1,409 LOC
  [OS & XR] Total: 61 files / 8,210 LOC
    - IRREDUCIBLE_HOST_SDK_SHIM           :  61 files |   8,210 LOC

SECTION 2: EXACT FILE-BY-FILE BREAKDOWN OF ALL 296 C-LOGIC FILES (82,442 LOC)
================================================================================

--- READY_NOW_NO_BLOCKER (124 files, 27,455 LOC) ---
Description: No compiler blocker today (convertible now with --allow-fp-simd / call-c-fn / c-ptr atomics)
    1637 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_layout.c | signals=[none]
    1482 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_runtime.c | signals=[none]
    1274 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_codec.c | signals=[none]
    1262 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_reload.c | signals=[none]
    1104 LOC | Mobile   | tests_mobile_c         | tests/touch/touch_test_abi.c | signals=[extern_fn/call_indirect,bss/data_static(5),syscall/os/threading,host_sdk_objc_jni]
     814 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_ops_text.c | signals=[none]
     671 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_mem.h | signals=[none]
     658 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_plan_ops.c | signals=[none]
     607 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_protocol.h | signals=[none]
     598 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_anim.c | signals=[none]
     469 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_wasm_impl.h | signals=[none]
     469 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fixtures/m13_bug_swarm_opus_rev2_r67_harness.c | signals=[extern_fn/call_indirect,bss/data_static(6),syscall/os/threading]
     394 LOC | ML & GPU | ext_ml_diffusion       | ext/ml/diffusion/alien_diffusion_cuda.h | signals=[none]
     393 LOC | Mobile   | tests_mobile_c         | tests/db_mobile/c_core/c_core_integration_shim.c | signals=[extern_fn/call_indirect,bss/data_static(4),syscall/os/threading,cross_mod_typed_s_link]
     388 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_run.c | signals=[none]
     376 LOC | Core     | tests_audio_rt_c       | tests/audio_rt/a64_mac_smoke.c | signals=[extern_fn/call_indirect,bss/data_static(7),syscall/os/threading,host_sdk_objc_jni,arch_boot_asm_mmio]
     373 LOC | ML & GPU | ext_ml_train           | ext/ml/train/alien_train_cuda.h | signals=[none]
     366 LOC | Mobile   | tests_mobile_c         | tests/touch/test_native_codegen_oracle.c | signals=[none]
     357 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_tier_i8mm.c | signals=[none]
     351 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_tok.c | signals=[none]
     348 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_anim.h | signals=[none]
     347 LOC | ML & GPU | ext_ml_dw_gpu          | ext/ml/dw_gpu/dw_arena_manifest.h | signals=[none]
     316 LOC | ML & GPU | ext_ml_embed           | ext/ml/embed/alien_embed_cuda.h | signals=[none]
     316 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/harness/mlm_a64_bridge.c | signals=[arch_boot_asm_mmio]
     298 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/msl/msl_tg_rt.h | signals=[none]
     296 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fixtures/m13_cr8_r89_defer_cuda.c | signals=[bss/data_static(4),syscall/os/threading,cuda_driver_ffi]
     291 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_ops_speech.c | signals=[none]
     283 LOC | Mobile   | ext_db_mobile_ch_sh    | ext/db_mobile/core/adm_types.h | signals=[none]
     280 LOC | ML & GPU | ext_ml_dw_gpu          | ext/ml/dw_gpu/dw_guards.h | signals=[none]
     275 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_text_gemm.h | signals=[none]
     268 LOC | Core     | tests_audio_rt_c       | tests/audio_rt/native_shim_test.c | signals=[extern_fn/call_indirect,bss/data_static(2),syscall/os/threading,cross_mod_typed_s_link,host_sdk_objc_jni,arch_boot_asm_mmio]
     265 LOC | Core     | tests_audio_rt_c       | tests/audio_rt/a64_android_smoke.c | signals=[extern_fn/call_indirect,syscall/os/threading,arch_boot_asm_mmio]
     264 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_bc_spec.h | signals=[none]
     259 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_rt_slab.h | signals=[none]
     246 LOC | ML & GPU | ext_ml_dw_gpu          | ext/ml/dw_gpu/dw_abi_types.h | signals=[none]
     241 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_ops_full_attn.c | signals=[none]
     234 LOC | ML & GPU | ext_ml_vlm             | ext/ml/vlm/alien_vlm_cuda.h | signals=[none]
     234 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_ops_vision.c | signals=[none]
     234 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_whisper.c | signals=[none]
     233 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_rt_gc.h | signals=[none]
     227 LOC | Mobile   | tests_mobile_c         | tests/db_mobile/c_core/adm_test_posix_shim.c | signals=[bss/data_static(2),syscall/os/threading,cross_mod_typed_s_link]
     223 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/harness/nolibc_start.c | signals=[syscall/os/threading,arch_boot_asm_mmio]
     221 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_val.h | signals=[none]
     195 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_native_service_val.h | signals=[none]
     188 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_swap_rack.h | signals=[none]
     188 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_metal_msl.h | signals=[none]
     188 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_validate.c | signals=[none]
     183 LOC | Mobile   | ext_touch_ch           | AMBS stream (historical C entry, now Typed Alien-S) | signals=[none]
     180 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_arena.h | signals=[none]
     171 LOC | Core     | ext_game_ch            | ext/game/android/jni/alien_game_gles3.c | signals=[none]
     171 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_tier_scalar.c | signals=[none]
     165 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/guard_test.c | signals=[none]
     161 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fuzz/w3_ipc_line_fuzz.c | signals=[extern_fn/call_indirect,bss/data_static(7),syscall/os/threading]
     155 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/runtime/mlm_mini_env.h | signals=[none]
     154 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_layout_v2.c | signals=[none]
     149 LOC | Mobile   | ext_touch_ch           | iOS reconciler event shim (historical) | signals=[none]
     149 LOC | Mobile   | tests_mobile_c         | tests/touch/test_arm64_struct_vec_parity.c | signals=[arch_boot_asm_mmio]
     146 LOC | ML & GPU | ext_ml_train           | ext/ml/train/at_arena_manifest.h | signals=[none]
     144 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/runtime/alloc_interpose.c | signals=[extern_fn/call_indirect,bss/data_static(11),syscall/os/threading]
     138 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_plan.c | signals=[none]
     132 LOC | ML & GPU | ext_ml_hopper          | ext/ml/hopper/alien_h100_batch2.h | signals=[none]
     130 LOC | ML & GPU | ext_ml_vlm             | ext/ml/vlm/vlm_arena_manifest.h | signals=[none]
     127 LOC | Core     | tests_audio_rt_c       | tests/audio_rt/plugin_shim_test.c | signals=[bss/data_static(2),syscall/os/threading,arch_boot_asm_mmio]
     125 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_format.h | signals=[none]
     125 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/harness/harness_hosted.c | signals=[syscall/os/threading]
     121 LOC | Mobile   | tests_mobile_c         | tests/db_mobile/c_core/c_store_conformance_shim.c | signals=[bss/data_static(7),syscall/os/threading]
     121 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fixtures/m13_vulkan_driver.c | signals=[bss/data_static(2),syscall/os/threading]
     120 LOC | ML & GPU | ext_ml_hopper          | ext/ml/hopper/alien_h100_batch1.h | signals=[none]
     116 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_ambp_stream.h | signals=[none]
     109 LOC | ML & GPU | ext_ml_dw_gpu          | ext/ml/dw_gpu/alien_dw_gpu_cuda.h | signals=[none]
     108 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fixtures/m10_shm_ring_stress.c | signals=[bss/data_static(5),syscall/os/threading]
     108 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fixtures/m13_neon_parity_driver.c | signals=[syscall/os/threading]
     107 LOC | Core     | tests_audio_rt_c       | tests/audio_rt/duplex_shim_test.c | signals=[bss/data_static(2),syscall/os/threading,cross_mod_typed_s_link]
     104 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/adsp_abi.h | historical snapshot; now generated by adsp_abi_gen.aln
     102 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fuzz/w3_prof_json_fuzz.c | signals=[bss/data_static(7),cuda_driver_ffi]
      96 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_layout_v2.h | signals=[none]
      95 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_primitives.c | signals=[none]
      95 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fixtures/p8_vulkan_ffi_driver.c | signals=[extern_fn/call_indirect,syscall/os/threading]
      95 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fuzz/w3_num_parse_fuzz.c | signals=[none]
      93 LOC | Core     | tests_audio_rt_c       | tests/audio_rt/interpose_neg.c | signals=[extern_fn/call_indirect,bss/data_static(2),syscall/os/threading]
      90 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_plan.h | signals=[none]
      90 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_wasm_f16.h | signals=[none]
      90 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/runtime/speech_harness.c | signals=[none]
      84 LOC | ML & GPU | ext_ml_embed           | ext/ml/embed/tests/cuda_stubs/ae_cuda_host_stub.c | signals=[none]
      80 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_sample.c | signals=[none]
      80 LOC | Mobile   | ext_touch_ch           | ext/touch/web/am_wasm_aot_exports.c | signals=[none]
      80 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fuzz/w5h_stream_tag_fuzz.c | signals=[bss/data_static(4),cuda_driver_ffi]
      80 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/metal_host_test.c | signals=[none]
      79 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_numerics.h | signals=[none]
      72 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fixtures/m10_ml_pool_stress.c | signals=[none]
      70 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/runtime/vision_harness.c | signals=[none]
      69 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_meta_tail.h | signals=[none]
      67 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/runtime_harness.c | signals=[none]
      66 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/adsp_fp_a64.h | signals=[arch_boot_asm_mmio]
      64 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_wasi.c | signals=[none]
      61 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fuzz/w3_mock_cuda_ext.c | signals=[syscall/os/threading,cuda_driver_ffi]
      59 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/cpu_fuzz_harness.c | signals=[syscall/os/threading,cross_mod_typed_s_link]
      59 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/framework_parity/m14_vit_bf16_splitk_guard_test.c | signals=[bss/data_static(3),cuda_driver_ffi]
      55 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/harness/harness_io.h | signals=[syscall/os/threading]
      51 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_fifo.h | signals=[none]
      51 LOC | ML & GPU | ext_ml_root_c          | ext/ml/rt_vulkan_dispatch.c | signals=[none]
      46 LOC | Core     | tests_audio_rt_c       | tests/audio_rt/linux_rt_driver.c | signals=[none]
      46 LOC | ML & GPU | tests_ml_c_cpp         | tests/multi_target/fixtures/mobile_ml_sampler_harness.c | signals=[syscall/os/threading]
      44 LOC | Core     | ext_game_ch            | ext/game/native/alien_game_abi.h | signals=[none]
      42 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_speech_abi.h | signals=[none]
      41 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_metal_abi.h | signals=[none]
      39 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_vision_abi.h | signals=[none]
      36 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_cpu.c | signals=[none]
      36 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/harness/fenv_hostile.h | signals=[arch_boot_asm_mmio]
      34 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_neon_f16.h | signals=[none]
      32 LOC | Mobile   | ext_db_mobile_ch_sh    | ext/db_mobile/core/adm_apple_hooks.h | signals=[none]
      31 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_primitives.h | signals=[none]
      28 LOC | Core     | tests_audio_rt_c       | tests/audio_rt/periodic_probe.c | signals=[none]
      28 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fixtures/m13_opus2_r45_neon_quant_driver.c | signals=[none]
      26 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_tiers.c | signals=[none]
      23 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/linux/adsp_rt_interpose.h | signals=[none]
      22 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_internal.h | signals=[none]
      19 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_tier_dotprod.c | signals=[none]
      17 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_tier_wasm_relaxed.c | signals=[none]
      16 LOC | Mobile   | ext_touch_ch           | ext/touch/ios/am_ios_index.h (deleted since) | signals=[none]
      15 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_tier_wasm.c | signals=[none]
      14 LOC | ML & GPU | ext_ml_embed           | ext/ml/embed/ae_lease_abi.c | signals=[none]
      14 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_tier_neon.c | signals=[none]
      13 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_validate.h | signals=[none]

--- BLOCKER_BSS_DATA_STATIC_STATE (24 files, 16,726 LOC) ---
Description: Module-level mutable .bss/.data static state, registries, global caches/arenas
    4875 LOC | ML & GPU | ext_ml_root_c          | ext/ml/alien_ml_rt_lib.c | signals=[extern_fn/call_indirect,bss/data_static(34),syscall/os/threading,cuda_driver_ffi]
    4331 LOC | Mobile   | ext_db_mobile_ch_sh    | ext/db_mobile/core/adm_core.c | signals=[extern_fn/call_indirect,bss/data_static(6),syscall/os/threading,cross_mod_typed_s_link,arch_boot_asm_mmio]
    2309 LOC | Mobile   | ext_db_mobile_ch_sh    | ext/db_mobile/core/adm_store_posix.c | signals=[extern_fn/call_indirect,bss/data_static(4),syscall/os/threading,cross_mod_typed_s_link,arch_boot_asm_mmio]
    1294 LOC | ML & GPU | ext_ml_root_c          | ext/ml/mock_libcuda.c | signals=[extern_fn/call_indirect,bss/data_static(17),syscall/os/threading,cuda_driver_ffi]
     590 LOC | Mobile   | ext_media_mobile_ch    | ext/media_mobile/core/amm_core.c | signals=[extern_fn/call_indirect,bss/data_static(9),syscall/os/threading,cross_mod_typed_s_link]
     385 LOC | Mobile   | ext_touch_ch           | ext/touch/web/am_wasm_exports.c | signals=[bss/data_static(11)]
     278 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_metal_meta.c | signals=[bss/data_static(3)]
     269 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_wasm.c | signals=[bss/data_static(5)]
     259 LOC | ML & GPU | ext_ml_hopper          | ext/ml/hopper/h100_cu_driver.c | signals=[extern_fn/call_indirect,bss/data_static(4),syscall/os/threading,cuda_driver_ffi]
     236 LOC | Mobile   | tests_mobile_c         | tests/db_mobile/c_core/c_core_seal_whitebox_shim.c | signals=[extern_fn/call_indirect,bss/data_static(16)]
     224 LOC | ML & GPU | ext_ml_mobile_ch_js    | AMPK hosted FFI (since retired) | signals=[bss/data_static(4)]
     201 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/w7_bridge.c | signals=[extern_fn/call_indirect,bss/data_static(3),cross_mod_typed_s_link,arch_boot_asm_mmio]
     200 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fixtures/m12_bh6_cuda_flash_xform_test.c | signals=[extern_fn/call_indirect,bss/data_static(5),syscall/os/threading,cuda_driver_ffi]
     175 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/harness/kernels_bridge.c | signals=[bss/data_static(16)]
     151 LOC | Mobile   | tests_mobile_c         | tests/db_mobile/c_core/posix_fault_test.c | signals=[extern_fn/call_indirect,bss/data_static(2)]
     145 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/harness/harness_wasm.c | signals=[bss/data_static(8)]
     130 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/fenv_test.c | signals=[bss/data_static(9),arch_boot_asm_mmio]
     125 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/harness/tok_bridge.c | signals=[bss/data_static(13)]
     114 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fixtures/m12_planrun_r16_unit.c | signals=[extern_fn/call_indirect,bss/data_static(2),syscall/os/threading,cuda_driver_ffi]
     108 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/harness/format_bridge.c | signals=[bss/data_static(9)]
      94 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/ampk_jni_test.c | signals=[bss/data_static(3)]
      86 LOC | Mobile   | tests_mobile_c         | tests/db_mobile/c_core/c_store_wrap_shim.c | signals=[bss/data_static(8)]
      75 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/fuzz/w3_path_guard_fuzz.c | signals=[bss/data_static(2)]
      72 LOC | Mobile   | tests_mobile_c         | tests/db_mobile/c_core/r2_mmap_whitebox_shim.c | signals=[extern_fn/call_indirect,bss/data_static(5)]

--- BLOCKER_SYSCALL_OS_THREADING (24 files, 7,815 LOC) ---
Description: --allow-syscall / POSIX/Linux/Mach/Win32/pthread/mmap/driver FFI calls
    1443 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_vm.c | signals=[syscall/os/threading]
     599 LOC | ML & GPU | ext_ml_root_c          | ext/ml/rt_vulkan_ops.c | signals=[extern_fn/call_indirect,syscall/os/threading]
     480 LOC | ML & GPU | ext_ml_root_c          | ext/ml/rt_dw_stream.c | signals=[syscall/os/threading,cuda_driver_ffi]
     385 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_open.c | signals=[bss/data_static(3),syscall/os/threading]
     384 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/linux/adsp_rt_interpose.c | signals=[extern_fn/call_indirect,syscall/os/threading,cross_mod_typed_s_link,arch_boot_asm_mmio]
     361 LOC | ML & GPU | ext_ml_serve           | ext/ml/serve/alien_serve_cuda.h | signals=[syscall/os/threading]
     345 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/android/adsp_aaudio_core.c | signals=[syscall/os/threading,cross_mod_typed_s_link]
     292 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_pool.c (deleted after this inventory; see ext/ml_mobile/runtime/ampk_pool_host_s.als) | signals=[syscall/os/threading]
     288 LOC | ML & GPU | ext_ml_moe             | ext/ml/moe/alien_moe_cuda.h | signals=[cuda_driver_ffi]
     286 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/android/adsp_aaudio_duplex.c | signals=[syscall/os/threading,cross_mod_typed_s_link]
     283 LOC | ML & GPU | ext_ml_root_c          | ext/ml/test_rt_ptx_codec.c | signals=[extern_fn/call_indirect,bss/data_static(4),syscall/os/threading]
     262 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/linux/adsp_linux_periodic.c | signals=[extern_fn/call_indirect,syscall/os/threading,cross_mod_typed_s_link]
     260 LOC | ML & GPU | ext_ml_dw_gpu          | ext/ml/dw_gpu/test_dw_host_whitebox.c | signals=[syscall/os/threading]
     249 LOC | ML & GPU | ext_ml_root_c          | the RecSys E2E C entry (deleted after this inventory; see ext/ml/rt_aln/engines/engine_recsys_e2e_main.aln) | signals=[syscall/os/threading]
     246 LOC | Mobile   | ext_db_mobile_ch_sh    | ext/db_mobile/core/adm_core.h | signals=[extern_fn/call_indirect,syscall/os/threading]
     232 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_gate.h | signals=[extern_fn/call_indirect,syscall/os/threading,host_sdk_objc_jni]
     230 LOC | ML & GPU | ext_ml_diffusion       | ext/ml/diffusion/ad_malloc_interpose.c (deleted after this inventory; see ext/ml/diffusion/ad_malloc_interpose.als)
     225 LOC | ML & GPU | ext_ml_root_c          | ext/ml/rt_cuda_hopper_soc.c | signals=[syscall/os/threading,cuda_driver_ffi]
     210 LOC | ML & GPU | ext_ml_dw_gpu          | ext/ml/dw_gpu/dw_gate_z_preload.c (deleted after this inventory; see ext/ml/dw_gpu/dw_gate_z_preload.als)
     202 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/android/adsp_aaudio.h (deleted after this inventory; see ext/audio_rt/android/emit_adsp_aaudio_h.aln)
     166 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/android/adsp_aaudio_duplex.h (deleted after this inventory; see ext/audio_rt/android/emit_adsp_aaudio_duplex_h.aln)
     165 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/android/adsp_aaudio_host.c | signals=[syscall/os/threading]
     138 LOC | Core     | ext_game_ch            | ext/game/ios/DemoApp/ag_native_bridge.c | signals=[bss/data_static(3),syscall/os/threading,cross_mod_typed_s_link]
      84 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/linux/adsp_linux_periodic.h | signals=[extern_fn/call_indirect,syscall/os/threading]

--- BLOCKER_V256_V512_BF16_F16_SIMD (5 files, 6,898 LOC) ---
Description: v256/v512 AVX2/AVX-512 or bf16/f16/fp8 hardware SIMD/tensor intrinsics
    5007 LOC | ML & GPU | ext_ml_root_c          | ext/ml/alien_ml_rt.c | signals=[extern_fn/call_indirect,bss/data_static(4),v256/v512/bf16/f16_simd,syscall/os/threading,cuda_driver_ffi]
    1044 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml/m14_qdecode_hardening_test.c | signals=[v256/v512/bf16/f16_simd,syscall/os/threading]
     405 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_neon_impl.h | signals=[v256/v512/bf16/f16_simd]
     369 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_math.h (deleted after this inventory; see ext/ml_mobile/ampk_math_e10_s.als and ext/ml_mobile/text/ampk_half_wasm_s.als)
      73 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/adsp_oracle_x64.h | signals=[v256/v512/bf16/f16_simd,arch_boot_asm_mmio]

--- BLOCKER_EXTERN_FN_CALL_INDIRECT (18 files, 6,110 LOC) ---
Description: Missing extern-fn / call-indirect C callbacks, variadic FFI, dlsym trampolines
    1413 LOC | ML & GPU | ext_ml_root_c          | ext/ml/alien_ml_dlpack.c | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
    1102 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_reconcile.c | signals=[extern_fn/call_indirect]
     937 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_runtime.h | signals=[extern_fn/call_indirect]
     381 LOC | Mobile   | ext_touch_ch           | ext/touch/core/am_aot_rt.h | signals=[extern_fn/call_indirect]
     325 LOC | Mobile   | ext_db_mobile_ch_sh    | ext/db_mobile/core/adm_store.h | signals=[extern_fn/call_indirect]
     296 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/clap/adsp_clap_adapter.h | signals=[extern_fn/call_indirect]
     282 LOC | ML & GPU | ext_ml_root_c          | ext/ml/mock_libcublas.c | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
     223 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_rt_internal.h | signals=[extern_fn/call_indirect]
     193 LOC | Mobile   | ext_media_mobile_ch    | ext/media_mobile/core/amm_core.h | signals=[extern_fn/call_indirect]
     178 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/harness/dispatch_bridge.c | signals=[extern_fn/call_indirect]
     165 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_os_media_gate.h | signals=[extern_fn/call_indirect]
     152 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/windows/adsp_wasapi.h | signals=[extern_fn/call_indirect]
     120 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_metal.h | signals=[extern_fn/call_indirect]
     118 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_kernels.h | signals=[extern_fn/call_indirect]
     108 LOC | ML & GPU | ext_ml_root_c          | ext/ml/mock_libnccl.c | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      79 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile public header (historical) | signals=[extern_fn/call_indirect]
      28 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_fenv.c | signals=[extern_fn/call_indirect,arch_boot_asm_mmio]
      10 LOC | ML & GPU | ext_ml_mobile_ch_js    | ext/ml_mobile/ampk_fenv.h | signals=[extern_fn/call_indirect]

--- BLOCKER_CROSS_MODULE_TYPED_S_LINK (18 files, 5,043 LOC) ---
Description: Cross-module Typed Alien-S imports / multi-file .o linking & *_leaf_s.h bridge elimination
     873 LOC | Mobile   | ext_db_mobile_ch_sh    | ext/db_mobile/android/adm_jni.c | signals=[bss/data_static(5),cross_mod_typed_s_link,host_sdk_objc_jni]
     866 LOC | Mobile   | ext_touch_ch           | iOS reconciler C host (historical) | signals=[cross_mod_typed_s_link,host_sdk_objc_jni,arch_boot_asm_mmio]
     627 LOC | Mobile   | ext_touch_ch           | ext/touch/android/am_jni_bridge.c | signals=[extern_fn/call_indirect,bss/data_static(4),cross_mod_typed_s_link,host_sdk_objc_jni,arch_boot_asm_mmio]
     592 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/clap/adsp_clap_adapter.c | signals=[cross_mod_typed_s_link]
     390 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_native_leaf_s.h | signals=[none]
     314 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/apple/adsp_auv3_render_c.c | signals=[cross_mod_typed_s_link]
     280 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/windows/adsp_wasapi.c | signals=[cross_mod_typed_s_link]
     223 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_swap_rack.c | signals=[cross_mod_typed_s_link,arch_boot_asm_mmio]
     162 LOC | Mobile   | ext_db_mobile_ch_sh    | ext/db_mobile/core/adm_leaf_s.h | signals=[none]
     150 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_os_media_gate.c | signals=[cross_mod_typed_s_link]
     129 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_gate.c | signals=[cross_mod_typed_s_link]
     112 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_plugin_leaf_s.h | signals=[none]
     109 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_shim_leaf_s.h | signals=[none]
      58 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_fifo.c | signals=[cross_mod_typed_s_link]
      55 LOC | Mobile   | ext_media_mobile_ch    | ext/media_mobile/core/amm_leaf_s.h | signals=[none]
      44 LOC | Mobile   | ext_db_mobile_ch_sh    | ext/db_mobile/android/adm_jni_leaf_s.h | signals=[syscall/os/threading]
      32 LOC | Mobile   | ext_touch_ch           | ext/touch/android/am_jni_leaf_s.h | signals=[none]
      27 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/native/adsp_os_media_gate_s.h | signals=[none]

--- IRREDUCIBLE_HOST_SDK_SHIM (83 files, 12,395 LOC) ---
Description: Genuinely irreducible arch boot/IRQ/HAL assembly & Apple ObjC/UIKit/CoreAudio/Android JNI host shims
     773 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/smp_net_x64/net_c.c | signals=[cross_mod_typed_s_link,arch_boot_asm_mmio]
     622 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_a64/entry_a64.S | signals=[syscall/os/threading,arch_boot_asm_mmio]
     424 LOC | ML & GPU | ext_ml_mobile_ch_js    | examples/ml_mobile/android/ampk_jni.c | signals=[bss/data_static(2),host_sdk_objc_jni]
     422 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/entry.S | signals=[arch_boot_asm_mmio]
     405 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/smp_net_x64/smp_entry.S | signals=[arch_boot_asm_mmio]
     405 LOC | Mobile   | ext_touch_ch           | ext/touch/ios/AMUIKitHostPresent.h (deleted since) | signals=[host_sdk_objc_jni]
     398 LOC | Mobile   | ext_touch_ch           | ext/touch/ios/AMUIKitHostChrome.h (deleted since) | signals=[bss/data_static(6),host_sdk_objc_jni]
     362 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/desktop_hw/desktop_hw_entry.S | signals=[syscall/os/threading,arch_boot_asm_mmio]
     317 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/boot_entry.S | signals=[arch_boot_asm_mmio]
     315 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/apple/adsp_auv3.h | signals=[host_sdk_objc_jni]
     307 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/kcapstone.h | signals=[none]
     298 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/smp_net_x64/kvm_smp_net.c | signals=[syscall/os/threading,arch_boot_asm_mmio]
     292 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/capstone_ipc.h | signals=[syscall/os/threading]
     277 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/kcapstone.c | signals=[arch_boot_asm_mmio]
     261 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/apple/adsp_coreaudio_core.c | signals=[cross_mod_typed_s_link,host_sdk_objc_jni]
     247 LOC | Mobile   | ext_media_mobile_ch    | ext/media_mobile/android/jni/amm_jni.c | signals=[cross_mod_typed_s_link,host_sdk_objc_jni]
     245 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/smp_net_x64/vmm_vnet.h | signals=[none]
     237 LOC | Mobile   | ext_touch_ch           | ext/touch/ios/AMUIKitMockRuntime.c (deleted since) | signals=[cross_mod_typed_s_link,host_sdk_objc_jni]
     228 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_a64/unified_a64.h | signals=[none]
     218 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/apple/adsp_coreaudio_host.c (deleted since) | signals=[syscall/os/threading,host_sdk_objc_jni]
     209 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/ring3/user_domain.c | signals=[syscall/os/threading,arch_boot_asm_mmio]
     207 LOC | Mobile   | ext_touch_ch           | ext/touch/ios/am_ios_reconciler.h | signals=[extern_fn/call_indirect,host_sdk_objc_jni]
     196 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/kvm_boot.c | signals=[syscall/os/threading,arch_boot_asm_mmio]
     192 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/apple/adsp_coreaudio_duplex.c | signals=[cross_mod_typed_s_link,host_sdk_objc_jni]
     188 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/smp_net_x64/net_linux.c | signals=[extern_fn/call_indirect,syscall/os/threading]
     181 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/unified.h | signals=[none]
     173 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/apple/adsp_coreaudio.h | signals=[extern_fn/call_indirect,syscall/os/threading,host_sdk_objc_jni]
     172 LOC | Mobile   | ext_touch_ch           | ext/touch/android/am_jni_v2_prim.h | signals=[host_sdk_objc_jni]
     172 LOC | Mobile   | ext_touch_ch           | ext/touch/ios/AMUIKitHostAnim.h (deleted since) | signals=[host_sdk_objc_jni]
     168 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/kernel.h | signals=[arch_boot_asm_mmio]
     166 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/smp_net_x64/smp_net.h | signals=[none]
     158 LOC | OS & XR  | examples_browser_c_mjs | examples/alien_browser/mobile/smoke_v17.c | signals=[bss/data_static(3),cross_mod_typed_s_link,host_sdk_objc_jni]
     151 LOC | Core     | ext_game_ch            | ext/game/android/jni/alien_game_jni.c | signals=[host_sdk_objc_jni]
     148 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/capstone_fs/user_cap_files.c | signals=[syscall/os/threading]
     141 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/kvm_boot_elf.h | signals=[arch_boot_asm_mmio]
     132 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/unified_abi.h | signals=[syscall/os/threading]
     128 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/kvm_boot_virtio.h | signals=[extern_fn/call_indirect,syscall/os/threading,arch_boot_asm_mmio]
     120 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_a64/kernel_a64.c | signals=[none]
     119 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/desktop_hw/desktop_hw_vmm.c | signals=[syscall/os/threading,arch_boot_asm_mmio]
     114 LOC | Mobile   | ext_touch_ch           | ext/touch/ios/AMUIKitHost.h | signals=[host_sdk_objc_jni]
     110 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/ring3/user_entry.S | signals=[syscall/os/threading,arch_boot_asm_mmio]
     106 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/user_fpu.S | signals=[arch_boot_asm_mmio]
     105 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/desktop_hw/desktop_hw_guest.c | signals=[none]
     105 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/kvm_unified.c | signals=[syscall/os/threading,arch_boot_asm_mmio]
     101 LOC | Mobile   | ext_touch_ch           | ext/touch/ios/am_ios_leaf_s.h | signals=[host_sdk_objc_jni]
      99 LOC | Core     | ext_audio_rt_ch        | ext/audio_rt/apple/adsp_coreaudio_duplex.h | signals=[extern_fn/call_indirect,host_sdk_objc_jni]
      97 LOC | Mobile   | ext_touch_ch           | ext/touch/ios/am_uikit_node_map.h (deleted since) | signals=[host_sdk_objc_jni]
      95 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/smp_net_x64/smp_kernel.c | signals=[arch_boot_asm_mmio]
      86 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_stage1/stage1_kvm_vmm.c | signals=[syscall/os/threading,arch_boot_asm_mmio]
      79 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_stage1/stage1_kvm_entry.S | signals=[arch_boot_asm_mmio]
      74 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/kvm_boot_policy.h | signals=[arch_boot_asm_mmio]
      72 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/kvm_boot_warm_cpu.h | signals=[arch_boot_asm_mmio]
      66 LOC | OS & XR  | examples_browser_c_mjs | examples/alien_browser/mobile/smoke_v18.c | signals=[none]
      66 LOC | Mobile   | tests_mobile_c         | tests/game/test_android_jni_lifecycle.c (deleted after this inventory; see tests/game/android_jni_callbacks_s.aln and tests/game/test_android_gles3_draw_driver.aln)
      62 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/desktop_hw/desktop_hw_abi.h | signals=[none]
      57 LOC | Mobile   | ext_touch_ch           | ext/touch/ios/AMUIKitMockRuntime.h (deleted since) | signals=[host_sdk_objc_jni]
      56 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/user_start.S | signals=[syscall/os/threading,arch_boot_asm_mmio]
      54 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/smp_net_x64/wire_frames.h | signals=[syscall/os/threading]
      49 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/capstone_fs_policy.h | signals=[none]
      47 LOC | Mobile   | tests_mobile_c         | tests/game/mock_jni/jni.h | signals=[extern_fn/call_indirect,host_sdk_objc_jni]
      41 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_stage1/stage1_kvm_guest.c | signals=[arch_boot_asm_mmio]
      37 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/ring3/user_abi.h | signals=[arch_boot_asm_mmio]
      37 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_a64/virtio_mmio_a64.c | signals=[none]
      37 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/vmm/linux_baseline.c | signals=[syscall/os/threading,arch_boot_asm_mmio]
      36 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/desktop_hw/desktop_hw_guest_r3.c | signals=[none]
      33 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/knetbroker.c | signals=[none]
      32 LOC | ML & GPU | tests_ml_c_cpp         | tests/ml_mobile/mock_jni/jni.h | signals=[extern_fn/call_indirect,host_sdk_objc_jni]
      28 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_a64/gicv3_a64.c | signals=[none]
      27 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/ktpm.h | signals=[none]
      26 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/smp_net_x64/leaf_bench.c | signals=[none]
      24 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/smp_net_x64/leaf_security_shim.c | signals=[syscall/os/threading]
      21 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_a64/mmu_a64.c | signals=[none]
      21 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/kkeystore.h | signals=[none]
      19 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/embedded/freestanding/start_a64.S | signals=[arch_boot_asm_mmio]
      18 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/embedded/freestanding/start_x64.S | signals=[arch_boot_asm_mmio]
      17 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/boot_probe.S | signals=[syscall/os/threading,arch_boot_asm_mmio]
      16 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/boot_bench_protocol.h | signals=[arch_boot_asm_mmio]
      14 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_a64/user_a64_start.S | signals=[arch_boot_asm_mmio]
      13 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/user_images.S | signals=[arch_boot_asm_mmio]
       7 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/boot_x64/ring3/user_start.S | signals=[arch_boot_asm_mmio]
       7 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_x64/user_images.S | signals=[arch_boot_asm_mmio]
       6 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_a64/user_a64_files.c | signals=[none]
       4 LOC | OS & XR  | examples_alien_os_c    | examples/alien_os/unified_a64/host_test_a64_shim.c | signals=[none]

SECTION 3: IRREDUCIBLE EXEMPT C FILES (44 FILES, 19,648 LOC)
================================================================================
   13556 LOC | exempt:tools_bootstrap_setup   | tools/bootstrap/stage0_vm.c
     694 LOC | exempt:tests_interop_oracle    | tests/alien_s_s1_fuzz_ref.c
     575 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/host_w4b_a64.c
     460 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/w64_probe.S
     457 LOC | exempt:cabi_header             | lib/crypto_cabi.h
     376 LOC | shim:ext_touch_kit_platform    | ext/touch_kit/ios/AMTouchKitAdapter.h (deleted: touch_kit_attach.als makes the class)
     360 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/host_w4b_x64.c
     239 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/w4b_w64_cb.c
     216 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/w4a3_cs_a64.S
     195 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/cs_a64.S
     168 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/win64_msabi_bridge.c
     162 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/cabi_a64_stub.c
     161 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/mobile_ml_neon_shim.c
     156 LOC | exempt:tests_interop_oracle    | tests/multi_target/acr_lib_mobile/m4_host.c
     152 LOC | exempt:tests_interop_oracle    | tests/audio_rt/oracle_a64_neon.c
     150 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/cs_x64.S
     136 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/host_w4b_mixed.c
     123 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/host_w4b_r15_only.c
     120 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/w4a3_cs_x64.S
     100 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/cabi_x64_stub.c
      90 LOC | exempt:tests_interop_oracle    | tests/audio_rt/oracle_a64_start.c (deleted after this inventory; the entry is now encoded in tests/audio_rt/oracle_a64_start_s.aln and tests/audio_rt/compiler/c11_oracle_test.aln)
      87 LOC | exempt:tests_interop_oracle    | tests/audio_rt/oracle_x64_main.c (deleted after this inventory; see tests/audio_rt/oracle_x64_driver.aln and tests/audio_rt/bridges/oracle_elf_table.aln)
      85 LOC | exempt:tests_interop_oracle    | tests/multi_target/acr_lib_mobile/fail_host.c
      71 LOC | exempt:tests_interop_oracle    | tests/multi_target/android/lib_host.c
      66 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/p10_vulkan_shim.c
      65 LOC | exempt:tests_interop_oracle    | tests/multi_target/android/worker_detach_host.c
      56 LOC | exempt:tests_interop_oracle    | tests/multi_target/android/dl_host.c
      51 LOC | exempt:tests_interop_oracle    | tests/multi_target/android/acr_lib_host.c
      50 LOC | exempt:tests_interop_oracle    | tests/multi_target/acr_lib_mobile/rbuf_host.c
      49 LOC | exempt:tests_interop_oracle    | tests/crypto/fixtures/chacha_leaf_probe.c (deleted after this inventory; see tests/crypto/fixtures/chacha_leaf_probe_main.als)
      49 LOC | exempt:tests_interop_oracle    | tests/media/sdk_c_test.c
      49 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/host_odd.c
      48 LOC | exempt:tests_interop_oracle    | tests/db/fixtures/embed_c_abi_bridge.c
      39 LOC | exempt:tests_interop_oracle    | tests/multi_target/android/actors_lib_host.c
      35 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/host_f64.c
      34 LOC | exempt:tests_interop_oracle    | tests/multi_target/android/jni_bridge.c
      34 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/host_t9.c
      30 LOC | exempt:tests_interop_oracle    | tests/multi_target/android/jni_host.c
      27 LOC | exempt:tests_interop_oracle    | tests/multi_target/acr_lib_mobile/busy_host.c
      24 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/host_fixw.c
      24 LOC | exempt:tests_interop_oracle    | tests/multi_target/fixtures/leaf_cabi/host_ns.c
      15 LOC | exempt:tests_interop_oracle    | tests/multi_target/android/log_stub.c
      10 LOC | exempt:tests_interop_oracle    | tests/multi_target/android/smoke_ffi.c
       4 LOC | shim:examples_mobile_native    | examples/alienpic/ios/AlienPicApp/AlienPic-Bridging-Header.h

SECTION 4: NON-C HOST / SDK / SCRIPT / JS FLOOR (205 FILES, 65,398 LOC)
================================================================================

  Bucket: shim:ext_touch_platform (42 files, 15,936 LOC)
      2240 LOC | .java  | Shim/Exempt | ext/touch/android/sdk/java/com/alien/touch/sdk/AndroidViewBackend.java
      1794 LOC | .m     | Shim/Exempt | ext/touch/ios/AMUIKitHost.m (now a shell of 64 LOC)
      1193 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienTouchHost.java
      1066 LOC | .java  | Shim/Exempt | ext/touch/android/sdk/java/com/alien/touch/sdk/AndroidViewTypes.java
       961 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienViewReconciler.java
       847 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AmProtocol.java
       779 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/HeadlessAndroidBackend.java
       683 LOC | .java  | Shim/Exempt | ext/touch/android/sdk/java/com/alien/touch/sdk/AndroidViewChromeStyle.java
       675 LOC | .java  | Shim/Exempt | ext/touch/android/sdk/java/com/alien/touch/sdk/AlienDevPushClient.java
       553 LOC | .java  | Shim/Exempt | ext/touch/android/sdk/tests/java/com/alien/touch/sdk/BackendReuseTest.java
       502 LOC | .java  | Shim/Exempt | ext/touch/android/sdk/java/com/alien/touch/sdk/AndroidWave3ImageLoader.java
       394 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienReconcilerSupport.java
       389 LOC | .java  | Shim/Exempt | ext/touch/android/sdk/java/com/alien/touch/sdk/AndroidViewModalPresenter.java
       323 LOC | .java  | Shim/Exempt | ext/touch/android/sdk/java/com/alien/touch/sdk/AlienPulseFeedActivity.java
       274 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienJniBridge.java
       262 LOC | .java  | Shim/Exempt | ext/touch/android/sdk/java/com/alien/touch/sdk/TextMeasureCache.java
       222 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienImageLruCache.java
       202 LOC | .mjs   | Shim/Exempt | ext/touch/web/am_web_reconciler.mjs
       188 LOC | .m     | Shim/Exempt | ext/touch/ios/sdk/SimProjectionChecks.m (deleted since)
       187 LOC | .mjs   | Shim/Exempt | ext/touch/web/am_web_dev_client.mjs
       183 LOC | .mjs   | Shim/Exempt | ext/touch/web/am_web_host.mjs
       179 LOC | .swift | Shim/Exempt | ext/touch/ios/swiftui/AMSwiftUIBridge.swift
       178 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienInsetsTracker.java
       168 LOC | .m     | Shim/Exempt | ext/touch/ios/sdk/main.m (deleted since)
       151 LOC | .java  | Shim/Exempt | ext/touch/android/sdk/java/com/alien/touch/sdk/AlienLayoutViewGroup.java
       139 LOC | .js    | Shim/Exempt | ext/touch/web/sw.js
       124 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienDeepLinkQueue.java
       114 LOC | .mjs   | Shim/Exempt | ext/touch/web/am_web_gestures.mjs
       106 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienGestureClassifier.java
       104 LOC | .kt    | Shim/Exempt | ext/touch/android/compose/AlienComposeBridge.kt
       102 LOC | .mjs   | Shim/Exempt | ext/touch/web/am_web_anim.mjs
        98 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienNativeRegistries.java
        87 LOC | .mjs   | Shim/Exempt | ext/touch/web/am_web_codec.mjs
        85 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienViewBackend.java
        70 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienAccessibility.java
        66 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienImageUriValidator.java
        60 LOC | .java  | Shim/Exempt | ext/touch/android/src/main/java/com/alien/touch/AlienNavTransition.java
        46 LOC | .java  | Shim/Exempt | ext/touch/android/sdk/java/com/alien/touch/sdk/AlienCounterActivity.java
        44 LOC | .mjs   | Shim/Exempt | ext/touch/web/am_web_measure.mjs
        44 LOC | .mjs   | Shim/Exempt | ext/touch/web/am_web_native.mjs
        42 LOC | .swift | Shim/Exempt | ext/touch/Package.swift
        12 LOC | .mjs   | Shim/Exempt | ext/touch/web/am_web_protocol.mjs

  Bucket: shim:ext_db_mobile_platform (14 files, 8,865 LOC)
      2325 LOC | .kt    | Shim/Exempt | ext/db_mobile/android/src/main/kotlin/com/alien/dbmobile/AlienDB.kt
      1769 LOC | .swift | Shim/Exempt | ext/db_mobile/ios/Sources/AlienDBMobile/AlienDB.swift
      1008 LOC | .mjs   | Shim/Exempt | ext/db_mobile/web/worker.mjs
       844 LOC | .swift | Shim/Exempt | ext/db_mobile/ios/Sources/AlienDBMobile/AlienDBCodec.swift
       661 LOC | .mjs   | Shim/Exempt | ext/db_mobile/web/admp_codec.mjs
       489 LOC | .mjs   | Shim/Exempt | ext/db_mobile/web/opfs_adapter.mjs
       439 LOC | .ts    | Shim/Exempt | ext/db_mobile/web/index.d.ts
       306 LOC | .mjs   | Shim/Exempt | ext/db_mobile/web/wasm_bridge.mjs
       270 LOC | .mjs   | Shim/Exempt | ext/db_mobile/web/index.mjs
       222 LOC | .swift | Shim/Exempt | ext/db_mobile/ios/Sources/AlienDBMobile/AlienDBError.swift
       216 LOC | .swift | Shim/Exempt | ext/db_mobile/ios/Sources/AlienDBMobile/AlienDBExecutor.swift
       179 LOC | .swift | Shim/Exempt | ext/db_mobile/ios/Sources/AlienDBMobile/AlienDBBridge.swift
       106 LOC | .m     | Shim/Exempt | ext/db_mobile/core/adm_apple_hooks.m (retired)
        31 LOC | .swift | Shim/Exempt | ext/db_mobile/Package.swift

  Bucket: examples_mobile_mjs (19 files, 5,064 LOC)
      1028 LOC | .mjs   | Mobile      | examples/db_mobile/playground/playground_app.mjs
       756 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_app.mjs
       472 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_os_host.mjs
       439 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_engine.mjs
       430 LOC | .mjs   | Mobile      | examples/media/studio/studio.mjs
       282 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_wh_client.mjs
       242 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_live_host.mjs
       217 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_wasm_rt.mjs
       163 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_editor.mjs
       160 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_core_bridge.mjs
       155 LOC | .mjs   | Mobile      | examples/alienpic/web/db.mjs
       135 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_packs.mjs
       123 LOC | .mjs   | Mobile      | examples/media/studio/e2e_test.mjs
       115 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_os_ui.mjs
       114 LOC | .mjs   | Mobile      | examples/alienpic/web/alienpic_web.mjs
        75 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_share.mjs
        61 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_wh_worker.mjs
        60 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_ml_worker.mjs
        37 LOC | .mjs   | Mobile      | examples/alienpic/playground/web/playground_llm_worker.mjs

  Bucket: examples_alien_os_mjs (28 files, 4,311 LOC)
       479 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_host.mjs
       400 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_media_bridge.mjs
       348 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_vault_bridge.mjs
       307 LOC | .mjs   | OS & XR     | examples/alien_os/web_fs_persist.mjs
       227 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_core.mjs
       227 LOC | .mjs   | OS & XR     | examples/alien_os/web_net_bridge.mjs
       195 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_v2_shell.mjs
       173 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_wm_input.mjs
       173 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_worklet.mjs
       159 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_fs_bridge.mjs
       156 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_fs_lab_ui.mjs
       155 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_vault_ui.mjs
       149 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_worker.mjs
       148 LOC | .mjs   | OS & XR     | examples/alien_os/web/os_demo.mjs
       117 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_store_bridge.mjs
       114 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_v2_term.mjs
       108 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_vault_runtime.mjs
       106 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_v2_store_ui.mjs
        82 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_browser_v16_bridge.mjs
        77 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_adsp_processor.mjs
        60 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_fs_sync_bridge.mjs
        59 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_vault_worker.mjs
        59 LOC | .mjs   | OS & XR     | examples/alien_os/web_hal_bridge.mjs
        56 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_attack_lab.mjs
        55 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_audio_monitor_ui.mjs
        52 LOC | .mjs   | OS & XR     | examples/alien_os/bpk_lab/web/bpk_lab.mjs
        44 LOC | .mjs   | OS & XR     | examples/alien_os/desktop/web/desktop_wireless_bridge.mjs
        26 LOC | .mjs   | OS & XR     | examples/alien_os/wireless_lab/web/wireless_lab.mjs

  Bucket: tools_py (2 files, 4,235 LOC)
      3714 LOC | .py    | ML & GPU    | tools/py/alien_torch_backend/ptx_sm90a_wgmma.py
       521 LOC | .py    | ML & GPU    | tools/py/alien_torch_backend/test_ptx_sm90a_wgmma.py

  Bucket: tests_non_interop_mjs (13 files, 3,160 LOC)
      1118 LOC | .mjs   | Quality     | tests/web/desktop_e2e_shim.mjs
       298 LOC | .mjs   | Quality     | tests/browser/browser_demo_race_shim.mjs
       262 LOC | .mjs   | Quality     | tests/audio_rt/web_worklet_shim.mjs
       251 LOC | .mjs   | Quality     | tests/ml_mobile/harness/wasm_protocol_shim.mjs
       219 LOC | .mjs   | Quality     | tests/db_mobile/web_sdk_shim.mjs
       219 LOC | .mjs   | Quality     | tests/touch_kit/web_adapter_shim.mjs
       198 LOC | .mjs   | Quality     | tests/touch/test_touch_dev_push_web.mjs
       187 LOC | .mjs   | Quality     | tests/audio_rt/web_worklet_browser_shim.mjs
       166 LOC | .mjs   | Quality     | tests/ml_mobile/harness/w7_wasm_shim.mjs
       106 LOC | .js    | Quality     | tests/ml_mobile/harness/wasm_harness.js
        65 LOC | .mjs   | Quality     | tests/audio_rt/wasm_oracle_shim.mjs
        38 LOC | .mjs   | Quality     | tests/multi_target/exact_markdown_poc/wasm_parity_shim.mjs
        33 LOC | .mjs   | Quality     | tests/web/slice_w_host_shim.mjs

  Bucket: shim:ext_game_platform (13 files, 3,004 LOC)
       626 LOC | .swift | Shim/Exempt | ext/game/ios/DemoApp/AlienGamesMetalApp.swift
       541 LOC | .mjs   | Shim/Exempt | ext/game/web/game_render_gl.mjs
       459 LOC | .mjs   | Shim/Exempt | ext/game/web/alien_game_host.mjs
       286 LOC | .mjs   | Shim/Exempt | ext/game/web/game_share.mjs
       223 LOC | .mjs   | Shim/Exempt | ext/game/web/game_audio.mjs
       221 LOC | .mjs   | Shim/Exempt | ext/game/web/game_rollback_net.mjs
       206 LOC | .java  | Shim/Exempt | ext/game/android/java/org/alienlang/games/AlienGamesActivity.java
       110 LOC | .mjs   | Shim/Exempt | ext/game/web/game_audio_worklet.mjs
        99 LOC | .mjs   | Shim/Exempt | ext/game/web/game_mutator_worker.mjs
        89 LOC | .mjs   | Shim/Exempt | ext/game/web/game_store.mjs
        62 LOC | .swift | Shim/Exempt | ext/game/ios/Sources/AlienGameHost/AlienGameMetalHost.swift
        56 LOC | .mjs   | Shim/Exempt | ext/game/web/game_remote_stream.mjs
        26 LOC | .swift | Shim/Exempt | ext/game/ios/Package.swift

  Bucket: tests_ml_py_sh (7 files, 2,601 LOC)
       639 LOC | .py    | ML & GPU    | tests/ml/m11_llama4_ref.py
       430 LOC | .py    | ML & GPU    | tests/ml/m11_llama3_ref_pt.py
       394 LOC | .py    | ML & GPU    | tests/ml/m11_llama3_rl_ref.py
       373 LOC | .py    | ML & GPU    | tests/ml/fixtures/lora_reference.py
       277 LOC | .py    | ML & GPU    | tests/ml/models/m11_moe_reference.py
       276 LOC | .py    | ML & GPU    | tests/ml/m11_llama3_qlora_ref.py
       212 LOC | .py    | ML & GPU    | tests/ml/m11_dcn_prod_ref.py

  Bucket: shim:tests_android_java (14 files, 2,513 LOC)
       901 LOC | .java  | Shim/Exempt | tests/touch/AndroidPulseFeedSmoke.java
       377 LOC | .java  | Shim/Exempt | tests/touch/AndroidWave3Test.java
       351 LOC | .java  | Shim/Exempt | tests/touch/AndroidUiV1Test.java
       212 LOC | .java  | Shim/Exempt | tests/touch/AndroidBridgeHardening.java
       210 LOC | .java  | Shim/Exempt | tests/touch/wave3_loader_test/com/alien/touch/sdk/AndroidWave3ImageLoaderTest.java
       195 LOC | .java  | Shim/Exempt | tests/touch/AlienDevPushClientLoopCheck.java
       114 LOC | .java  | Shim/Exempt | tests/touch/AndroidCounterSmoke.java
        46 LOC | .java  | Shim/Exempt | tests/multi_target/android/AlienBridge.java
        45 LOC | .java  | Shim/Exempt | tests/touch/wave3_loader_test/android/content/res/Resources.java
        18 LOC | .java  | Shim/Exempt | tests/touch/wave3_loader_test/android/graphics/BitmapFactory.java
        16 LOC | .java  | Shim/Exempt | tests/touch/wave3_loader_test/android/graphics/Bitmap.java
        11 LOC | .java  | Shim/Exempt | tests/touch/wave3_loader_test/android/content/Context.java
        10 LOC | .java  | Shim/Exempt | tests/touch/wave3_loader_test/android/os/Handler.java
         7 LOC | .java  | Shim/Exempt | tests/touch/wave3_loader_test/android/os/Looper.java

  Bucket: examples_browser_c_mjs (5 files, 2,232 LOC)
      1724 LOC | .mjs   | OS & XR     | examples/alien_browser/web/browser_demo.mjs
       211 LOC | .mjs   | OS & XR     | examples/alien_browser/web/browser_persist_alienfs.mjs
       156 LOC | .mjs   | OS & XR     | examples/alien_browser/web/browser_wasm_host.mjs
        97 LOC | .mjs   | OS & XR     | examples/alien_browser/web/browser_v18_guards.mjs
        44 LOC | .mjs   | OS & XR     | examples/alien_browser/web/browser_reader_ai.mjs

  Bucket: shim:ext_audio_rt_platform (4 files, 1,802 LOC)
       861 LOC | .mjs   | Shim/Exempt | ext/audio_rt/web/adsp_processor.mjs
       388 LOC | .mjs   | Shim/Exempt | ext/audio_rt/web/adsp_main.mjs
       332 LOC | .mjs   | Shim/Exempt | ext/audio_rt/web/adsp_ring.mjs
       221 LOC | .m     | Shim/Exempt | ext/audio_rt/apple/adsp_auv3.m

  Bucket: shim:examples_mobile_native (6 files, 1,681 LOC)
       679 LOC | .java  | Shim/Exempt | examples/alienpic/android/src/com/alien/touch/alienpic/AlienPicActivity.java
       379 LOC | .swift | Shim/Exempt | examples/alienpic/ios/AlienPicApp/AlienPicNativeViews.swift
       234 LOC | .m     | Shim/Exempt | examples/ml_mobile/ios/AmpkTimingHost.m
       169 LOC | .java  | Shim/Exempt | examples/ml_mobile/android/Ampk.java
       160 LOC | .swift | Shim/Exempt | examples/ml_mobile/swift/AmpkExample.swift
        60 LOC | .m     | Shim/Exempt | examples/alienpic/ios/AlienPicApp/main.m

  Bucket: exempt:metal_shim (1 files, 1,429 LOC)
      1429 LOC | .m     | Shim/Exempt | ext/ml/rt_metal_ops.m

  Bucket: shim:ext_touch_kit_platform (3 files, 1,271 LOC)
       582 LOC | .mjs   | Shim/Exempt | ext/touch_kit/web/touch_kit_web.mjs
       397 LOC | .java  | Shim/Exempt | ext/touch_kit/android/TouchKitAndroidAdapter.java
       292 LOC | .mjs   | Shim/Exempt | ext/touch_kit/web/touch_kit_scroll.mjs

  Bucket: shim:ext_media_mobile_platform (6 files, 1,237 LOC)
       440 LOC | .mjs   | Shim/Exempt | ext/media_mobile/web/index.mjs
       320 LOC | .swift | Shim/Exempt | ext/media_mobile/ios/Tests/AlienMediaTests/AlienMediaTests.swift
       207 LOC | .swift | Shim/Exempt | ext/media_mobile/ios/Sources/AlienMedia/AlienMedia.swift
       127 LOC | .ts    | Shim/Exempt | ext/media_mobile/web/index.d.ts
       112 LOC | .kt    | Shim/Exempt | ext/media_mobile/android/kotlin/AlienMedia.kt
        31 LOC | .swift | Shim/Exempt | ext/media_mobile/Package.swift

  Bucket: exempt:tests_interop_oracle (5 files, 1,023 LOC)
       517 LOC | .rs    | Shim/Exempt | tests/multi_target/exact_markdown_poc/diff_fuzz.rs
       362 LOC | .rs    | Shim/Exempt | tests/multi_target/exact_markdown_poc/rust_diff_harness.rs
        97 LOC | .sh    | Shim/Exempt | tests/node_auth_check.sh
        30 LOC | .rs    | Shim/Exempt | tests/multi_target/exact_markdown_poc/gen_unicode_tables.rs
        17 LOC | .rs    | Shim/Exempt | tests/multi_target/exact_markdown_poc/build.rs

  Bucket: exempt:tools_bootstrap_setup (2 files, 972 LOC)
       813 LOC | .sh    | Shim/Exempt | tools/scripts/setup-deps.sh
       159 LOC | .sh    | Shim/Exempt | tools/scripts/git-merge-derived.sh

  Bucket: tests_ml_c_cpp (5 files, 861 LOC)
       302 LOC | .cpp   | ML & GPU    | tests/ml/fixtures/m13_msl_cpu_emu.cpp
       198 LOC | .cpp   | ML & GPU    | tests/ml_mobile/msl_ftz_bridge.cpp
       150 LOC | .m     | ML & GPU    | tests/ml/fixtures/m13_metal_full_driver.m
       115 LOC | .cpp   | ML & GPU    | tests/ml_mobile/msl_emu_bridge.cpp
        96 LOC | .cpp   | ML & GPU    | tests/ml_mobile/msl_mxcsr_bridge.cpp

  Bucket: examples_audio_rt_mjs (2 files, 792 LOC)
       716 LOC | .mjs   | Core        | examples/audio_rt/studio/web/studio_app.mjs
        76 LOC | .mjs   | Core        | examples/audio_rt/studio/web/studio_worker.mjs

  Bucket: shim:ext_ml_mobile_platform (3 files, 781 LOC)
       387 LOC | .metal | Shim/Exempt | ext/ml_mobile/ampk_metal_kernels.metal
       341 LOC | .m     | Shim/Exempt | ext/ml_mobile/ampk_metal.m
        53 LOC | .m     | Shim/Exempt | ext/ml_mobile/ampk_apple.m

  Bucket: shim:lib_web_js (4 files, 435 LOC)
       423 LOC | .mjs   | Shim/Exempt | lib/web/wasm_bridge.mjs
        10 LOC | .js    | Shim/Exempt | lib/web/alien_passkey.js
         1 LOC | .js    | Shim/Exempt | lib/web/alien_live.js
         1 LOC | .js    | Shim/Exempt | lib/web/alien_live_ev.js

  Bucket: exempt:examples_tiny_interop_shim (2 files, 391 LOC)
       319 LOC | .ts    | Shim/Exempt | examples/mvc/alienmvc_saas_client.ts
        72 LOC | .mjs   | Shim/Exempt | examples/db/offline_wasm_demo.mjs

  Bucket: ext_audio_rt_ch (1 files, 185 LOC)
       185 LOC | .hpp   | Core        | ext/audio_rt/android/adsp_oboe_host.hpp

  Bucket: exempt:tests_external_num_oracle (1 files, 182 LOC)
       182 LOC | .py    | Shim/Exempt | tests/data/stats_reference.py

  Bucket: ext_ml_mobile_ch_js (1 files, 163 LOC)
       163 LOC | .js    | ML & GPU    | ext/ml_mobile/ampk_wasm_loader.js

  Bucket: ext_ml_diffusion (1 files, 143 LOC)
       143 LOC | .cpp   | ML & GPU    | ext/ml/diffusion/ad_cupti_gate.cpp

  Bucket: tests_audio_rt_c (1 files, 129 LOC)
       129 LOC | .cc    | Core        | tests/audio_rt/native_oboe_test.cc

SECTION 5: EXT_ML_ROOT_H SUMMARY (166 FILES, 154,450 LOC) -- TOP 40 HEADERS + BLOCKER ROLLUP
================================================================================
  BLOCKER_V256_V512_BF16_F16_SIMD     :   22 files |  64,726 LOC
  BLOCKER_EXTERN_FN_CALL_INDIRECT     :   66 files |  47,728 LOC
  BLOCKER_SYSCALL_OS_THREADING        :   43 files |  21,529 LOC
  BLOCKER_BSS_DATA_STATIC_STATE       :   14 files |  19,260 LOC
  READY_NOW_NO_BLOCKER                :   21 files |   1,207 LOC

  Top 40 largest ext/ml/*.h headers:
     15645 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_ops.h | signals=[extern_fn/call_indirect,v256/v512/bf16/f16_simd,arch_boot_asm_mmio]
      4925 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_cpu_fused_ops.h | signals=[extern_fn/call_indirect,bss/data_static(4),v256/v512/bf16/f16_simd]
      4690 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_plan.h | signals=[extern_fn/call_indirect,v256/v512/bf16/f16_simd,syscall/os/threading,cuda_driver_ffi]
      4234 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_cpu_fused_verbs.h | signals=[extern_fn/call_indirect,v256/v512/bf16/f16_simd,syscall/os/threading,arch_boot_asm_mmio]
      4017 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_hstu_ops.h | signals=[extern_fn/call_indirect,v256/v512/bf16/f16_simd,syscall/os/threading]
      3985 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_ann_ops.h | signals=[bss/data_static(5),v256/v512/bf16/f16_simd,syscall/os/threading]
      3192 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_tbe_ops.h | signals=[extern_fn/call_indirect,v256/v512/bf16/f16_simd,syscall/os/threading]
      3065 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_cuda_kernels.h | signals=[extern_fn/call_indirect,v256/v512/bf16/f16_simd,syscall/os/threading,cuda_driver_ffi,arch_boot_asm_mmio]
      3054 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_cpu_pr1_ops.h | signals=[v256/v512/bf16/f16_simd,arch_boot_asm_mmio]
      2961 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_cublaslt.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      2914 LOC | BLOCKER_BSS_DATA_STATIC_STATE     | ext/ml/rt_common.h | signals=[extern_fn/call_indirect,bss/data_static(13),syscall/os/threading,cuda_driver_ffi,arch_boot_asm_mmio]
      2789 LOC | BLOCKER_BSS_DATA_STATIC_STATE     | ext/ml/rt_nccl_p2p.h | signals=[extern_fn/call_indirect,bss/data_static(2),syscall/os/threading,cuda_driver_ffi]
      2658 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_cpu_bf16.h | signals=[extern_fn/call_indirect,bss/data_static(5),v256/v512/bf16/f16_simd,arch_boot_asm_mmio]
      2574 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_dist.h | signals=[extern_fn/call_indirect,bss/data_static(5),v256/v512/bf16/f16_simd,syscall/os/threading,cuda_driver_ffi]
      2545 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_dist_shm_dma.h | signals=[extern_fn/call_indirect,bss/data_static(3),v256/v512/bf16/f16_simd,syscall/os/threading,cuda_driver_ffi]
      2335 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_safetensors.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      2333 LOC | BLOCKER_BSS_DATA_STATIC_STATE     | ext/ml/rt_bulk_io.h | signals=[extern_fn/call_indirect,bss/data_static(7),syscall/os/threading,cuda_driver_ffi]
      1899 LOC | BLOCKER_SYSCALL_OS_THREADING      | ext/ml/rt_cuda_llama3_tp4.h | signals=[syscall/os/threading,cuda_driver_ffi]
      1828 LOC | BLOCKER_BSS_DATA_STATIC_STATE     | ext/ml/rt_cuda_streams.h | signals=[extern_fn/call_indirect,bss/data_static(3),syscall/os/threading,cuda_driver_ffi]
      1768 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_cuda_plan_ops.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      1671 LOC | BLOCKER_SYSCALL_OS_THREADING      | ext/ml/rt_cuda_optim.h | signals=[syscall/os/threading,cuda_driver_ffi]
      1585 LOC | BLOCKER_BSS_DATA_STATIC_STATE     | ext/ml/rt_dist_graph.h | signals=[extern_fn/call_indirect,bss/data_static(6),cuda_driver_ffi]
      1579 LOC | BLOCKER_BSS_DATA_STATIC_STATE     | ext/ml/rt_dist_oneshot.h | signals=[extern_fn/call_indirect,bss/data_static(13),syscall/os/threading,cuda_driver_ffi]
      1534 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_cuda_ep8_train.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      1450 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_featprep_ops.h | signals=[extern_fn/call_indirect,v256/v512/bf16/f16_simd]
      1436 LOC | BLOCKER_BSS_DATA_STATIC_STATE     | ext/ml/rt_parquet_ops.h | signals=[bss/data_static(2)]
      1431 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_cuda_skinny_gemm.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      1414 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_hybrid_tbe.h | signals=[extern_fn/call_indirect,v256/v512/bf16/f16_simd,syscall/os/threading,cuda_driver_ffi]
      1376 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_cuda_elastic_tbe.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      1372 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_cuda_xform_ops.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      1356 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_cublaslt_fp8.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      1288 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_cuda_moe.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      1286 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_cuda_awq_gptq.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      1285 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_interact_ops.h | signals=[v256/v512/bf16/f16_simd]
      1275 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_cuda_pretrain.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      1226 LOC | BLOCKER_SYSCALL_OS_THREADING      | ext/ml/rt_metal_dispatch.h | signals=[extern_fn/call_indirect,syscall/os/threading]
      1171 LOC | BLOCKER_EXTERN_FN_CALL_INDIRECT   | ext/ml/rt_cuda_async_ckpt.h | signals=[extern_fn/call_indirect,syscall/os/threading,cuda_driver_ffi]
      1147 LOC | BLOCKER_V256_V512_BF16_F16_SIMD   | ext/ml/rt_neon_ops.h | signals=[v256/v512/bf16/f16_simd]
      1135 LOC | BLOCKER_SYSCALL_OS_THREADING      | ext/ml/rt_cuda_8gpu_scale.h | signals=[syscall/os/threading,cuda_driver_ffi]
      1096 LOC | BLOCKER_BSS_DATA_STATIC_STATE     | ext/ml/rt_cuda_optim_guard.h | signals=[extern_fn/call_indirect,bss/data_static(2),syscall/os/threading,cuda_driver_ffi]
```
