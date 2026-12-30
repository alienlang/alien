# Touch memory compatibility

## At a Glance

- The memory header contains only the C adapter and emitted C11 dependency closure. Tests use Typed Alien-S adapters and shipped leaves instead of retaining unused C implementations.
- `am_memmove` remains an outlined Wasm import. Native source references alone do not establish whether a helper can be removed.
- Shared object records remain in `ext/touch/core/am_layouts.als`, checked against the live C headers by `tests/touch/unit/test_layout_offsets.aln`.

## Emitted C11

Generated apps include only `am_aot_rt.h`, which obtains the memory helpers through `am_protocol.h`. Fuel, depth and scalar equality are metered inline using the public execution context; arena allocation and deep equality remain runtime calls.

The emitted arithmetic dependency closure is:

- `am_u64_to_i64` for unsigned-to-signed conversion without implementation-defined casts.
- `am_i_mob_in_range` and `AM_I_MOB_MIN/MAX` for admitted scalar ranges.
- `am_mob_mul` and its private dependency `am_abs_u64` for checked multiplication.
- `am_mob_div_trunc` and `am_mob_mod_trunc` for division and remainder.
- `am_mob_shl`, `am_mob_shr_arith` and `am_mob_shr_log` for the three checked shift operations.
- `am_clamp_i64` for clamping runtime operands.

These declarations cannot be replaced with native-only wrappers: emitted Wasm C11 must continue compiling and linking too.

## C adapters and included APIs

- `am_memcpy` and `am_memset` support allocation, staging, publication and JNI copies. Included arena functions also need `am_memset` while parsing generated apps.
- `am_memmove` is imported by `am_wasm_bridge_s.als`, even though native C consumers do not call it.
- `am_rd_u16`, `am_rd_u32`, `am_rd_u64` and `am_rd_i32` support bytecode and measurement decoding. `am_u32_to_i32` belongs to the portable `am_rd_i32` closure.
- `am_ct_memeq`, `am_sha256`, `am_codec_s_sha256`, `am_utf8_valid` and `am_codec_s_utf8` support the bytecode verifier. The digest and UTF-8 implementations are already Typed Alien-S.
- `am_wr_u32`, `am_wr_u64` and `am_wr_i32` remain inputs to the independent Wasm toolchain parity fixture in `tests/web/slice_w_wasm_mods/sw_toolchain_parity.aln`.
- `AM_OUT_LINK`, `AM_SHARED` and `AM_MEM_BULK` govern the supported outlined, size-build and bulk-memory linkage paths. Included protocol and arena helpers also consume them.
- The include guard, standard integer/size/boolean types and C++ linkage guard remain necessary for repeated inclusion and supported language modes.

## Retired implementations and staying coverage

The header no longer defines `am_memcmp`, `am_wr_u16`, `am_utf8_codepoints`, `am_mob_add`, `am_mob_sub`, `am_rd_i64`, `am_wr_i64` or `am_hmac_sha256`. The HMAC-only `am_reload_s_hmac_pad` and `am_reload_s_hmac_wipe` prototypes are also gone. No general HMAC implementation was added to the reload leaf.

- `tests/touch/abi_s/phase0.als` adapts checked add/subtract and signed wire reads/writes to the shipped VM and codec leaves. The tests of the core contracts retain their boundary and output-preservation assertions.
- `tests/touch/abi_s/core_codec.als` checks the original bytewise UTF-8 count semantics, distinct from execution-context string operations that charge work.
- `tests/touch/abi_s/phase0_dev.als` supplies the development test HMAC using the shipped SHA-256 entry. Reload authentication stays in `ext/touch/core/am_reload_auth_s.als`.
- The historical VM and reconciler oracles in `test_runtime_leaf_s.aln` retain their pinned compatibility inputs rather than restoring unused helpers to the shipped header.
- Live C property-default parity remains in the iOS receipt runner, and host header object builds exercise all remaining inline bodies with trapping UBSan on Clang and with GCC.

An included inline function still needs its dependencies even when optimization removes its body. Header-only dependencies are therefore part of the compiler-tested closure, not evidence of direct runtime calls.
