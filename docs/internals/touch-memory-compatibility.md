# Touch memory compatibility

## At a Glance

- The memory and AOT runtime headers retain only the C adapters, the emitted C11 dependencies, the records and declarations live hosts use, and the helpers exercised by the hosted and freestanding C contracts. `am_mem.h` is 167 lines, down 100 from 267, because the checked operations that can leave the range, the freestanding move, the wire readers outside the unaligned-load branch and the digest are Typed Alien-S leaves now. The bump arenas have no header at all, because the value runtime leaf owns them.
- `am_memmove` remains an outlined Wasm import. Native source references alone do not establish whether a helper can be removed.
- Shared object records remain in `ext/touch/core/am_layouts.als`, checked against the live C headers by `tests/touch/unit/test_layout_offsets.aln`.

## Emitted C11

Generated apps include only `am_aot_rt.h`, which obtains the memory helpers through `am_protocol.h`. Fuel, depth and scalar equality are metered inline using the public execution context; arena allocation and deep equality remain runtime calls.

The emitted arithmetic dependency closure is:

- `am_u64_to_i64` for unsigned-to-signed conversion without implementation-defined casts.
- `am_i_mob_in_range` and `AM_I_MOB_MIN/MAX` for admitted scalar ranges.
- `am_mob_mul`, `am_mob_div_trunc` and `am_mob_mod_trunc` for checked multiplication, division and remainder.
- `am_mob_shl`, `am_mob_shr_arith` and `am_mob_shr_log` for the three checked shift operations.
- `am_clamp_i64` for clamping runtime operands.

The six checked operations are leaves of `am_rt_leaf_s.als`. Every build links that object for the `am_rt_*` calls generated apps already make, so generated apps need no new link input, and the AOT-only Wasm core stays byte-identical because the linker drops the unused leaves. Range, conversion and clamping stay inline, because the compiler folds scalar comparisons into the checks around them. These declarations cannot be replaced with native-only wrappers: emitted Wasm C11 must continue compiling and linking too.

## C adapters and included APIs

- `am_memcpy` and `am_memset` support allocation, staging, publication and JNI copies. Their freestanding byte loops stay in C, because an opaque leaf copy costs the Wasm bytecode loader the aliasing it had, and a leaf fill costs the VM module bytes.
- `am_memmove` is a leaf of `am_codec_leaf_s.als`, imported by `am_wasm_bridge_s.als`, even though native C consumers do not call it. Hosted native C and bulk-memory Wasm keep their inline builtin. The leaf compares addresses with the top byte dropped on 64-bit targets, so differently tagged AArch64 addresses naming one span still overlap, and a self-move or an empty move touches no memory.
- `am_rd_u16`, `am_rd_u32`, `am_rd_u64` and `am_rd_i32` support bytecode and measurement decoding as unaligned loads on Wasm32 and on little-endian Clang or GCC at every optimization level. A compiler or byte order outside that branch assembles the bytes in standard C11 in the header itself, so Mach-O, ELF, Wasm32, non-GNU compilers and big-endian targets need no link symbol for a wire load.
- The arenas live in `ext/touch/core/am_rt_leaf_s.als`, beside the object check the constructors already shared. The runtime was their only C caller, and every build that links its Typed Alien-S object also links that leaf for the `am_rt_*` constructors, so `am_runtime.h` keeps six hidden prototypes and no bodies. An app that owns a like-named helper still can't replace one, which is what `am_priv_am_val_obj` used to buy for size builds.
- `am_ct_memeq`, `am_sha256`, `am_utf8_valid` and `am_codec_s_utf8` support the bytecode verifier. `am_sha256` is a codec leaf through the entry that owns its work buffer, so the release VM no longer carries `am_codec_s_sha256` for the verifier alone; the reload still calls that entry where a build has one. The constant-time compare stays inline, because outlining it grows the VM module.
- `AM_OUT_LINK`, `AM_SHARED` and `AM_MEM_BULK` govern the supported outlined, size-build and bulk-memory linkage paths. The included protocol helpers also consume them.
- The include guard, standard integer/size/boolean types and C++ linkage guard remain necessary for repeated inclusion and supported language modes.

## Retired implementations and staying coverage

The headers no longer define `am_memcmp`, `am_utf8_codepoints`, `am_mob_add`, `am_mob_sub`, `am_rd_i64`, `am_wr_i64`, or `am_hmac_sha256`. The HMAC-only `am_reload_s_hmac_pad` and `am_reload_s_hmac_wipe` prototypes are also gone. No general HMAC implementation was added to the reload leaf.

A later pass retired the helpers that no C, Objective-C, C++ or emitted C11 caller used:

- `am_wr_u32`, `am_wr_u64` and `am_wr_i32`. Write wire words with your own little-endian byte stores, low byte first, or let the codec leaf write the record.
- `am_arena_init`, `am_arena_alloc_obj_header`, `am_arena_alloc_obj` and `am_arena_alloc_obj_uninit`. Assign the four `AmArena` fields directly when you own a raw arena, and build objects through the `am_rt_mk_*` constructors instead of forging headers.
- `am_ptr_valid`. Resolve the tagged value with the hidden `am_rt_s_val_obj`, which masks the tag bits off and searches every arena the context lends, then checks the header tag and the payload shape. That makes it wider than the old helper, so a caller holding a raw pointer rather than a tagged value still has to preserve the alignment test and the single-arena restriction itself.
- `am_ctx_charge_work`. Emitted C11 already charges `ctx->work` inline, and other C should do the same, clamping a negative charge to zero and recording `AM_ERR_FUEL` through the hidden `am_rt_s_ctx_fail` after setting the remaining work to zero.
- `am_val_is_fixnum`, `am_val_to_i59` and `am_val_get_i64`. Test `am_val_tag(v) == AM_TAG_FIXNUM`, then decode a checked fixnum as `am_u64_to_i64(v) / 8` and admit it with `am_i_mob_in_range` when the value may sit past the admitted range.
- `am_align8`, `am_u32_to_i32`, `am_val_raw_ptr`, `am_vec_elems`, `am_vec_count` and `am_i64_to_u64`. Each had at most one caller inside the headers, which now spells the expression itself, so use `(n + 7U) & ~(size_t)7U`, `am_rd_i32`, `v & ~AM_TAG_MASK`, `am_rt_s_payload` with the vector tag, or a plain `(uint64_t)` cast as appropriate.

The arena header itself is gone, and its C names went with it. Nothing moved into another header: the raw block and the headered objects share one bump in the leaf, and value resolution is the check the constructors already used, now comparing its bounds unsigned at the pointer's width so an arena used past the top of a signed word still holds its object. `am_arena_contains` and `am_ctx_space_of` were only steps of that check, so neither kept a C name. C code outside the runtime that called these helpers directly should build objects through `am_rt_mk_*` and read them through `am_rt_*`, because the replacements are hidden internals rather than a host API.

- `tests/touch/abi_s/phase0.als` adapts checked add/subtract, signed wire reads/writes, `am_wr_u32` and the arena object allocators to the shipped VM, value runtime and codec leaves. Its `am_val_is_fixnum`, `am_val_to_i59` and `am_val_get_i64` are standalone adapter witnesses for the core contracts instead, since no shipped leaf exports fixnum decoding to call; they spell the tag word the VM evaluator consumes, and the hosted lookup in `core_lookup.als` keeps its own private copy because the two links stay separate. The core contract tests retain their boundary and output-preservation assertions on that side, and the ABI check reads all sixteen retired rows back from the compiler-emitted adapter header rather than dropping them.
- Direct cases keep the freestanding byte loops covered now that no C arena object allocator reaches them. `am_memset` runs every offset from 0 through 7 at every length in 0 through 8, 16 and 24, once with zero and once with `0x5a`, and each case checks the poison on both sides of the fill. That matrix contains every fill the retired C arena padding cases reached, while `am_memcpy` keeps its odd lengths and both the header move and the codec leaf keep both overlap directions. The leaf also takes a long move in each direction, past the words its forward copy and its backward bytes share, plus a null empty move. The core contracts link the value runtime and the codec, so their checked arithmetic, wire load and digest cases run against the shipped leaves rather than a header copy. The provenance cases run through the shipped leaf bodies, and the Typed Alien-S test helper keeps the unaligned-header case.
- Don't read the padding cases as two spellings of one allocator. The uninitialized `phase0.als` adapter calls the shipped allocator, which clears the whole last word whenever the payload ends inside one, so that word's payload bytes don't survive; a word-aligned payload stays untouched. The native AArch64 test helper instead keeps the retired C helper's behavior and clears only the padding, so every payload byte keeps its poison. Both satisfy the contract, because an uninitialized caller has to write every payload byte, and each test pins the allocator it actually links.
- `tests/touch/abi_s/core_codec.als` checks the original bytewise UTF-8 count semantics, distinct from execution-context string operations that charge work.
- `tests/touch/abi_s/phase0_dev.als` supplies the development test HMAC using the shipped SHA-256 entry. Reload authentication stays in `ext/touch/core/am_reload_auth_s.als`.
- The historical VM and reconciler oracles in `test_runtime_leaf_s.aln` compile each C source against headers from its own pinned revision.
- `am_prop_i32_default` is gone from `am_protocol.h` too. No C, Objective-C, C++ or emitted C11 caller used it, because the layout leaf decides which properties differ from their defaults and the UIKit leaf seeds its own property state. Use `touch.proto_ids`' `am-prop-i32-default` in Alien, and spell the six non-zero defaults yourself in C: foreground and opacity 255, font 224 at weight 400, enabled 1 and scale 256, with 0 for every other ID. An app that exported the name itself no longer clashes with a hidden size-build copy, because there isn't one. The core contract tests check the test fixture adapter and the registry against those frozen values for the whole `uint16_t` domain, so the two can't drift together now that the independent C table is gone, and the ABI check requires every retired core helper to stay absent from the C headers while it reads their prototypes back from the compiler-emitted adapter header. Host header object builds still exercise all remaining inline bodies with trapping UBSan on Clang and with GCC.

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
  `am_amst_header`, `am_amst_decode_direct`, `am_amst_decode_amstval`, `am_ambp_parse_header`. That last one
  spells its packet `const uint32_t *buf`, so a wire buffer cast from `const uint8_t *` needs 4-byte alignment.
  Its `len` still counts bytes, not words.
- `ext/touch/core/am_layouts.als` (joined to the codec for emission): `AmMKey`, `AmFlexItem`, `AmLazyIn`, `AmLazyOut`.
- `ext/touch/core/am_reload_leaf_s.als`: `am_reload_s_base`, `am_reload_s_finish`, `am_reload_s_schema_hex`.
- `lib/touch/am_core_reload_leaf_s.aln` (Typed Alien-S): `am_reload_s_next`, `am_reload_s_emit`, `am_reload_s_hash`,
  `am_reload_s_skip_name`, `am_reload_s_skip_texpr`, `am_reload_s_name_eq`, `am_reload_s_ctor`, `am_reload_s_heights`.
- `lib/touch/am_core_leaf_s.aln` (Typed Alien-S): `am_core_s_rd_le`, `am_core_s_wr_le`, `am_core_s_utf8_at`,
  `am_core_s_prop_i32_valid`, `am_core_s_ambp_present`, `am_core_s_ambp_list_win`, `am_core_s_ambp_next_op`,
  `am_core_s_wire_op`, `AmBpOp` (emitted as `ambpop`, with `--emit-struct-defs`), `am_ambp_next_op`,
  `am_ambp_next_op_profile`. The two readers take `uint32_t *pos` and `uint32_t *op`, so give them `uint32_t`
  storage of the right size rather than casting a `size_t *` or a `struct ambpop *`, neither of which matches
  the emitted prototype:

  ```c
  uint32_t pos[sizeof(size_t) / sizeof(uint32_t)] = { (uint32_t)offset };
  union { struct ambpop typed; uint32_t raw[sizeof(struct ambpop) / sizeof(uint32_t)]; } op;
  int32_t rc = am_ambp_next_op(buf, len, pos, op.raw);
  ```

  The cursor array has two words on a 64-bit target, where the initializer leaves the high word zero, and one
  word on Wasm32, where the leaf touches only that word. A bare `uint32_t` cursor would therefore be fine on
  Wasm32 and wrong everywhere else, because a 64-bit call reads `pos[1]` and a successful one writes it too.
  Read the next byte offset back from `pos[0]`. The union keeps the whole 136- or 120-byte record, 34 or 30
  words, at its 8-byte alignment, and `op.typed` holds the decoded fields once the call returns 0.
- `am_tree_find_prop` was a header-only search, not a linked leaf. Use `am_tree_props` and scan the node's
  `prop_count` entries for the property ID.

The old `AM_AMST_CTOR_{NIL,BOOL,I59,UTF8,LIST,VEC,STRUCT,ADT}` constants are specified in the
[AMSD and AMST grammar](touch-internals.md#amsd-and-amst-v1-wire-grammar). The private
`AM_RELOAD_PLAN_WORDS` and `AM_RELOAD_PLAN_POS` constants now live as checked invariants at the 72-byte plan
and word-14 cursor use sites. The AMDP header constants stay, because the Lean pins in
`lib/touch/verify_touch_theorems.pins` read them from this header.

`AmMEntry` stays in the header because `AmApp` points at the cache and C clears it, but C now sees only the
slot's 40 bytes and its alignment. The header had already said that the layout leaf lays the slot out in its
own way rather than by the old fields. `ext/touch/core/am_layouts.als` still declares those fields, and
`tests/touch/unit/test_layout_offsets.aln` pins every one of them, along with every `AmBpOp` field, against
fixed numbers on all nine targets.

Public reload flags and report modes are unchanged. The protocol header does retire
15 enum typedefs, though, leaving only `AmViewKind` and `AmAbortReason` as named C enum types, because native code
never named the rest. The reload handshake declarations stay too, because the iOS leaf XCFramework leaves that object out of its emitted header and points its
consumers at this one.
