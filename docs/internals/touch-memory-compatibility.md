# Touch memory compatibility

## At a Glance

- The memory header retains the C adapters, emitted C11 dependencies and helpers exercised by the hosted and freestanding C contracts.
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

- `am_memcpy` and `am_memset` support allocation, staging, publication and JNI copies.
- `am_memmove` is imported by `am_wasm_bridge_s.als`, even though native C consumers do not call it.
- `am_rd_u16`, `am_rd_u32`, `am_rd_u64` and `am_rd_i32` support bytecode and measurement decoding. `am_u32_to_i32` belongs to the portable `am_rd_i32` closure.
- The C contract tests compare `am_wr_u32`, `am_wr_u64`, `am_wr_i32`, `am_arena_init`, `am_arena_alloc_obj`, `am_arena_alloc_obj_uninit` and `am_ptr_valid` against the Typed Alien-S adapters.
- `am_ct_memeq`, `am_sha256`, `am_codec_s_sha256`, `am_utf8_valid` and `am_codec_s_utf8` support the bytecode verifier. The digest and UTF-8 implementations are already Typed Alien-S.
- `AM_OUT_LINK`, `AM_SHARED` and `AM_MEM_BULK` govern the supported outlined, size-build and bulk-memory linkage paths. Included protocol and arena helpers also consume them.
- The include guard, standard integer/size/boolean types and C++ linkage guard remain necessary for repeated inclusion and supported language modes.

## Retired implementations and staying coverage

The header no longer defines `am_memcmp`, `am_utf8_codepoints`, `am_mob_add`, `am_mob_sub`, `am_rd_i64`, `am_wr_i64`, or `am_hmac_sha256`. The HMAC-only `am_reload_s_hmac_pad` and `am_reload_s_hmac_wipe` prototypes are also gone. No general HMAC implementation was added to the reload leaf.

- `tests/touch/abi_s/phase0.als` adapts checked add/subtract and signed wire reads/writes to the shipped VM and codec leaves. The tests of the core contracts retain their boundary and output-preservation assertions.
- `tests/touch/abi_s/core_codec.als` checks the original bytewise UTF-8 count semantics, distinct from execution-context string operations that charge work.
- `tests/touch/abi_s/phase0_dev.als` supplies the development test HMAC using the shipped SHA-256 entry. Reload authentication stays in `ext/touch/core/am_reload_auth_s.als`.
- The historical VM and reconciler oracles in `test_runtime_leaf_s.aln` compile each C source against headers from its own pinned revision.
- Live C property-default parity remains in the iOS receipt runner, and host header object builds exercise all remaining inline bodies with trapping UBSan on Clang and with GCC.

An included inline function still needs its dependencies even when optimization removes its body. Header-only dependencies are therefore part of the compiler-tested closure, not evidence of direct runtime calls.

## Removed `am_runtime.h` declarations

Use `alien --alien-s --emit-header OUT.h --file SOURCE --out-obj OUT.o` for the target you link. For the codec and
shared records, invoke that command through `ext/touch/core/compile_layout.aln` with `ext/touch/core/am_layouts.als`
as its first argument. Add `--emit-struct-defs` when you need record definitions. Use the emitted types and
signatures rather than re-declaring them: record names are lowercased, and a leaf can spell pointers, narrow
integers or slice arguments differently from the old declarations. This changes the header surface, not the
linked symbols or wire formats.

- `ext/touch/core/am_codec_leaf_s.als`: `AmPw` (emitted as `ampw`); `am_amev_decode`, `am_ascii_id_valid`,
  `am_bytes_have_nul`, `am_eff_native_validate_payload`, `am_deep_link_route_valid`, `am_amef_parse_header`,
  `am_ammq_write_header`, `am_pw_begin`, `am_pw_finish`, `am_pw_create`, `am_pw_set_root`,
  `am_pw_present_begin`, `am_pw_present_entry`, `am_pw_remove_child`, `am_pw_destroy`, `am_pw_move_child`,
  `am_pw_insert_child`, `am_pw_set_i32`, `am_pw_set_str`, `am_pw_unset`, `am_pw_bind`, `am_pw_frame`,
  `am_pw_list_window`, `am_pw_scroll_to`, `am_pw_scroll_restore`, `am_sd_index`, `am_amst_encode`,
  `am_amst_header`, `am_amst_decode_direct`, `am_amst_decode_amstval`.
- `ext/touch/core/am_layouts.als` (joined to the codec for emission): `AmMKey`, `AmFlexItem`, `AmLazyIn`, `AmLazyOut`.
- `ext/touch/core/am_reload_leaf_s.als`: `am_reload_s_base`, `am_reload_s_finish`, `am_reload_s_schema_hex`.
- `lib/touch/am_core_reload_leaf_s.aln` (Typed Alien-S): `am_reload_s_next`, `am_reload_s_emit`, `am_reload_s_hash`,
  `am_reload_s_skip_name`, `am_reload_s_skip_texpr`, `am_reload_s_name_eq`, `am_reload_s_ctor`, `am_reload_s_heights`.
- `lib/touch/am_core_leaf_s.aln` (Typed Alien-S): `am_core_s_rd_le`, `am_core_s_wr_le`, `am_core_s_utf8_at`,
  `am_core_s_prop_i32_valid`, `am_core_s_ambp_present`, `am_core_s_ambp_list_win`, `am_core_s_ambp_next_op`,
  `am_core_s_wire_op`.
- `am_tree_find_prop` was a header-only search, not a linked leaf. Use `am_tree_props` and scan the node's
  `prop_count` entries for the property ID.

The old `AM_AMST_CTOR_{NIL,BOOL,I59,UTF8,LIST,VEC,STRUCT,ADT}` constants are specified in the
[AMSD and AMST grammar](touch-internals.md#amsd-and-amst-v1-wire-grammar). The private
`AM_RELOAD_PLAN_WORDS` and `AM_RELOAD_PLAN_POS` constants now live as checked invariants at the 72-byte plan
and word-14 cursor use sites. Public reload flags, report modes and protocol enum typedefs are unchanged.
