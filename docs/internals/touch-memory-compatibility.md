# Touch memory compatibility audit

## At a Glance

- `am_wr_u16` has no caller. `am_memcmp` and `AM_SIZE_NOINLINE` serve only the historical C test oracles, which now use the last VM's pinned memory header. All three shipped definitions and the redundant explicit `am_mem.h` include in emitted C11 are removed.
- The header cannot yet be deleted. Emitted C11 still needs nine direct arithmetic/conversion helpers, and the primitive ABI test takes addresses of other helpers. The Typed Alien-S Wasm bridge also imports `am_memmove`.
- This is a partial retirement, not a claim that all test-only compatibility has been eliminated. No test, platform assertion, size gate, or review gate is weakened.

## Measurement

The inventory uses Clang's preprocessed JSON AST, including `DeclRefExpr` references that take function addresses in `_Generic` ABI assertions and the test dispatch table. References inside the header are kept separate from references in a translation unit or another header. Those internal edges determine the required helper closure. Macro expansion locations are checked with Clang's token dump, including size builds for the shared-link macros.

The native matrix is Clang and GCC, `-std=c11 -Wall -Wextra -Werror`, `-O2` and `-Os`, development, release, and AOT-only for the three C adapters and `touch_test_abi.c`: 48 builds before and 48 after. Android uses its existing off-SDK shim. Native AOT-only uses `ALIEN_TOUCH_AOT_ONLY`; `AM_WASM_AOT_ONLY` is a Wasm import ABI and is not a native flag.

C11 output is generated with the supported `examples/touch/emit_aot.aln` tool for counter, pulse_feed, alienpic, and a checked arithmetic fixture with runtime operands. The fixture makes multiply, divide, remainder, all three shifts, and clamp visible in the actual C AST. It is not a replacement implementation or a generated C header.

The full touch suite exposed dynamic callers outside the current-source AST: `test_runtime_leaf_s.aln` reads the historical VM and reconciler from Git. They use `am_memcmp`, and the VM also uses `AM_SIZE_NOINLINE`. The VM uses its historical headers, while the older reconciler uses the last VM's pinned memory header with current layouts. This keeps the C oracles independent without restoring either shipped definition. The older reconciler header lacks the unsigned conversion needed by the current protocol.

An included inline function still needs its dependencies for parsing even when its object code is dead. Accordingly, direct emitted app calls are distinguished below from dependencies in the included arena API. The inventory does not mistake the latter for an actual app call.

## Every function and prototype in the original header

### Directly needed by emitted C11

- `am_u64_to_i64`: generated counter, pulse_feed, alienpic, and arithmetic function bodies; also `am_rd_i64` in the header.
- `am_i_mob_in_range`: generated arithmetic and counter/alienpic bodies; all eight checked arithmetic helpers; `am_val_get_i64` in `am_arena.h`; the primitive ABI address table.
- `am_mob_mul`: generated arithmetic multiply; the primitive ABI address table.
- `am_abs_u64`: the internal dependency of `am_mob_mul`, with no outside reference of its own.
- `am_mob_div_trunc`: generated runtime-divisor division; the primitive ABI address table.
- `am_mob_mod_trunc`: generated runtime-divisor remainder; the primitive ABI address table.
- `am_mob_shl`: generated checked left shift; the primitive ABI address table.
- `am_mob_shr_arith`: generated arithmetic right shift; the primitive ABI address table.
- `am_mob_shr_log`: generated logical right shift; the primitive ABI address table.
- `am_clamp_i64`: generated alienpic and arithmetic clamp bodies.

There are nine direct helpers here, plus `am_abs_u64` in their dependency closure. None has an independent definition in `am_aot_rt.h`; that header obtains them through `am_protocol.h` and `am_mem.h`.

### Needed by the remaining C adapters or their included APIs

- `am_memcpy`: runtime `am_app_commit`, `am_turn_begin`, `recovery_inner`, `am_bc_verify_sized_profile`, and `am_vm_load_slot`; iOS `send_viewport_common`. The inline HMAC also uses it.
- `am_memmove`: no native C AST caller, but `am_wasm_bridge_s.als` declares the external C symbol and invokes it. The Wasm runtime translation unit must continue emitting it under the outline flag.
- `am_memset`: runtime `am_alloc_ht32`, `am_app_emit_recovery_reset`, `am_app_provide_measures`, `am_app_register_aot`, `am_app_step`, `am_gc_stage_state`, `am_turn_begin`, `app_init_in`, and `recovery_inner`; arena `am_arena_alloc_obj` and `am_arena_alloc_obj_uninit`; iOS `run_dev_reload`; JNI `nativeTapeStart`. The arena definitions are also parsed by emitted C11 and ABI tests.
- `am_ct_memeq`: runtime `am_bc_verify_sized_profile`; ABI wrapper `am_t_ct_memeq`.
- `am_u32_to_i32`: internal dependency of `am_rd_i32` in the portable load path.
- `am_rd_u16`: runtime `am_vm_invoke` in development and release, not AOT-only.
- `am_rd_u32`: runtime `am_app_provide_measures`, `am_bc_verify_sized_profile`, and `am_vm_invoke`; internal `am_rd_u64` and `am_rd_i32`; the primitive ABI address table.
- `am_rd_u64`: runtime `am_app_provide_measures`; internal `am_rd_i64`.
- `am_rd_i32`: runtime `am_app_provide_measures`.
- `am_codec_s_utf8`: leaf declaration used by `am_utf8_valid`; implementation is already Typed Alien-S.
- `am_utf8_valid`: runtime `am_bc_verify_sized_profile`; ABI wrapper `am_t_utf8_valid`.
- `am_codec_s_sha256`: leaf declaration used by `am_sha256` and the inline HMAC.
- `am_sha256`: runtime `am_bc_verify_sized_profile`; ABI wrapper `am_t_sha256`.

The loader's digest and UTF-8 calls disappear in AOT-only mode, but remain live in development and release VM builds. Memory allocation and turn helpers remain live in AOT-only mode too.

### Needed only by tests

- `am_memcmp`: the historical VM and reconciler oracles in `test_runtime_leaf_s.aln`, not any current C source, generated app, or Typed Alien-S import. Both shipped implementations and its outline declaration are removed; the unmodified oracles now use the last VM's pinned memory header.
- `am_utf8_codepoints`: ABI wrapper `am_t_utf8_cps` in every ABI variant. Its semantics count non-continuation bytes without validating the span first. `am_rt_str_codepoints` is not a drop-in replacement: it takes an execution context and charges work.
- `am_mob_add`: the primitive ABI address table only.
- `am_mob_sub`: the primitive ABI address table only.
- `am_rd_i64`: the primitive ABI address table only.
- `am_wr_i64`: the primitive ABI address table; calls `am_wr_u64` internally.
- `am_wr_u64`: dependency of `am_wr_i64`, plus the [Wasm toolchain parity fixture](../../tests/web/slice_w_wasm_mods/sw_toolchain_parity.aln).
- `am_wr_u32`: the primitive ABI address table; dependency of `am_wr_u64` and `am_wr_i32`; also used by the Wasm toolchain parity fixture.
- `am_wr_i32`: the Wasm toolchain parity fixture, outside the three adapter translation units.
- `am_hmac_sha256`: inline HMAC used by the primitive ABI wrapper `am_t_hmac_sha256`.
- `am_reload_s_hmac_pad` and `am_reload_s_hmac_wipe`: C compatibility declarations for the inline HMAC. The shipped wipe leaf is also tested directly by [`test_errpaths_wire.aln`](../../tests/touch/c11/errpaths/test_errpaths_wire.aln).

Removing the remaining address-table helpers without changing `touch_test_abi.c` would fail its `_Generic` assertions and function-address expressions. That caller belongs to another migration lane and is intentionally unchanged here. The existing shipped arithmetic replacement is `am_core_s_i59_op` in `lib/touch/am_core_aot_leaf_s.aln` (operation IDs 0 and 1 for add/sub). It accepts and returns tagged values, unlike the raw scalar/out-pointer test helpers, so the test lane must adapt its caller rather than substitute the symbol blindly. The existing digest replacement is `am_codec_s_digest`; the wire leaf uses checked little-endian Typed Alien-S loads and stores.

### Needed by nothing

- `am_wr_u16`: no external AST reference, no internal dependency, and no generated caller in the repository. Both load/store strategy branches are removed.

The inventory above accounts for all 36 distinct original function/prototype names, including the four leaf declarations that are not C implementations.

## Every macro and type

- `ALIEN_TOUCH_MEM_H`: include guard for the repeated transitive includes and the compiler-injected baseline header.
- `AM_OUT_LINK`: consumed by the memory helpers and by `am_profile_event_admitted`, `am_prop_i32_default`, arena containment/allocation/work helpers, `am_val_obj`, and value accessors in the included protocol and arena headers. Wasm outline builds require its external-linkage branch.
- `AM_SHARED`: consumed by protocol admission/default helpers and arena `am_val_obj`. Native size builds use its hidden weak private link names; changing it would change the supported size ABI.
- `AM_MEM_BULK`: chooses the builtin memory.copy/fill behavior and zero-length handling in the hosted and Wasm bulk-memory paths.
- `AM_I_MOB_MIN` and `AM_I_MOB_MAX`: checked arithmetic, runtime static pins, the ABI constants, and emitted C11 range/scale checks.
- `AM_SIZE_NOINLINE`: only the historical VM test oracle, not a current translation unit or generated app. Both shipped definitions are removed; the oracle now reads its pinned historical memory header.
- There is no typedef, struct, union, or enum defined by this header. `size_t`, fixed-width integer types, and C `bool` come from its three standard includes. Those includes and the C++ linkage guard remain part of the transitive compatibility surface.
- Conditional directives, linkage pragmas, and closing guards remain only around the live definitions above. Obsolete introductory prose is shortened; no C logic is moved elsewhere.

## C11 leaf routing and the remaining blocker

`am_rt_i59_op` and `am_rt_i59_clamp` already have public prototypes in `am_aot_rt.h` and delegate to the shipped `am_core_s_i59_op`. Thus native C11 can be adapted without new arithmetic in C. However, `am_runtime.c` defines those two wrappers only under `#ifndef __wasm__`; substituting them universally would break supported Wasm C11 links. The direct leaf's prototype currently lives in `am_runtime.h`, not `am_aot_rt.h`, and its tagged result requires an emitter adaptation. This audit does not silently narrow C11 support or edit the other header lanes to hide that gap.

Even after the three C adapters disappear, the emitted arithmetic calls and the test address table still prevent deleting `am_mem.h`. Package lists continue naming the header because it is still shipped. The include removed from C11 output was redundant, not proof of independence from the header.
