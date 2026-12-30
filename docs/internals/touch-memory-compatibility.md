# Touch memory compatibility

## At a Glance

- The memory and protocol headers retain only what emitted C11 calls and what live hosts and pin checks read. `am_mem.h` is 46 lines, down 121 from 167, because the checked operations that can leave the range are Typed Alien-S leaves and nothing in C called the copy, fill, wire loads, UTF-8 check or digest once the engine itself left C. `am_protocol.h` carries constants only, at 186 lines from 232. The bump arenas have no header at all, because the value runtime leaf owns them.
- `am_memmove`, `am_memcpy` and `am_memset` remain Wasm symbols, owned by the codec and thread leaves for the bridge. They have no C declaration, and native source references alone do not establish whether a helper can be removed.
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

- `am_memmove` is a leaf of `am_codec_leaf_s.als`, imported by `am_wasm_bridge_s.als`, and `am_memcpy` and `am_memset` are leaves of `am_thread_wasm_s.als` for the same bridge. The move compares addresses with the top byte dropped on 64-bit targets, so differently tagged AArch64 addresses naming one span still overlap, and a self-move or an empty move touches no memory. No header declares any of them.
- The arenas live in `ext/touch/core/am_rt_leaf_s.als`, beside the object check the constructors already shared. The runtime was their only C caller, and once the runtime itself left C the six hidden prototypes went with it, so `am_runtime.h` declares no arena at all. An app that owns a like-named helper still can't replace one, which is what `am_priv_am_val_obj` used to buy for size builds.
- The include guard, standard integer/size/boolean types and C++ linkage guard remain necessary for repeated inclusion and supported language modes.

## Retired implementations and staying coverage

The headers no longer define `am_memcmp`, `am_utf8_codepoints`, `am_mob_add`, `am_mob_sub`, `am_rd_i64`, `am_wr_i64`, or `am_hmac_sha256`. The HMAC-only `am_reload_s_hmac_pad` and `am_reload_s_hmac_wipe` prototypes are also gone. No general HMAC implementation was added to the reload leaf.

A later pass retired the helpers that no C, Objective-C, C++ or emitted C11 caller used:

- `am_wr_u32`, `am_wr_u64` and `am_wr_i32`. Write wire words with your own little-endian byte stores, low byte first, or let the codec leaf write the record.
- `am_arena_init`, `am_arena_alloc_obj_header`, `am_arena_alloc_obj` and `am_arena_alloc_obj_uninit`. Assign the four `AmArena` fields directly when you own a raw arena, and build objects through the `am_rt_mk_*` constructors instead of forging headers.
- `am_ptr_valid`. Resolve the tagged value with `am_rt_s_val_obj` from the header the value runtime leaf emits, which masks the tag bits off and searches every arena the context lends, then checks the header tag and the payload shape. That makes it wider than the old helper, so a caller holding a raw pointer rather than a tagged value still has to preserve the alignment test and the single-arena restriction itself.
- `am_ctx_charge_work`. Emitted C11 already charges `ctx->work` inline, and other C should do the same, clamping a negative charge to zero and recording `AM_ERR_FUEL` through `am_rt_s_ctx_fail` from that same emitted header after setting the remaining work to zero.
- `am_val_is_fixnum`, `am_val_to_i59` and `am_val_get_i64`. Test `am_val_tag(v) == AM_TAG_FIXNUM`, then decode a checked fixnum as `am_u64_to_i64(v) / 8` and admit it with `am_i_mob_in_range` when the value may sit past the admitted range.
- `am_align8`, `am_u32_to_i32`, `am_val_raw_ptr`, `am_vec_elems`, `am_vec_count` and `am_i64_to_u64`. Each had at most one caller inside the headers, which now spells the expression itself, so use `(n + 7U) & ~(size_t)7U`, a little-endian byte assembly of your own, `v & ~AM_TAG_MASK`, `am_rt_s_payload` with the vector tag, or a plain `(uint64_t)` cast as appropriate.

The arena header itself is gone, and its C names went with it. Nothing moved into another header: the raw block and the headered objects share one bump in the leaf, and value resolution is the check the constructors already used, now comparing its bounds unsigned at the pointer's width so an arena used past the top of a signed word still holds its object. `am_arena_contains` and `am_ctx_space_of` were only steps of that check, so neither kept a C name. C code outside the runtime that called these helpers directly should build objects through `am_rt_mk_*` and read them through `am_rt_*`, because the replacements are hidden internals rather than a host API.

- `tests/touch/abi_s/phase0.als` adapts checked add/subtract, signed wire reads/writes, `am_wr_u32` and the arena object allocators to the shipped VM, value runtime and codec leaves. Its `am_val_is_fixnum`, `am_val_to_i59` and `am_val_get_i64` are standalone adapter witnesses for the core contracts instead, since no shipped leaf exports fixnum decoding to call; they spell the tag word the VM evaluator consumes, and the hosted lookup in `core_lookup.als` keeps its own private copy because the two links stay separate. The core contract tests retain their boundary and output-preservation assertions on that side, and the ABI check reads the retired rows back from the compiler-emitted adapter header rather than dropping them.
- The codec leaf keeps its direct cases, because it is the shipped code: both overlap directions, a long move in each direction past the words its forward copy and its backward bytes share, a null empty move, and self and empty moves on a protected page. The copy and fill matrices went with the C byte loops they exercised. The core contracts link the value runtime and the codec, so their checked arithmetic, wire load and digest cases run against the shipped leaves rather than a header copy. The provenance cases run through the shipped leaf bodies, and the Typed Alien-S test helper keeps the unaligned-header case.
- Don't read the padding cases as two spellings of one allocator. The uninitialized `phase0.als` adapter calls the shipped allocator, which clears the whole last word whenever the payload ends inside one, so that word's payload bytes don't survive; a word-aligned payload stays untouched. The native AArch64 test helper instead keeps the retired C helper's behavior and clears only the padding, so every payload byte keeps its poison. Both satisfy the contract, because an uninitialized caller has to write every payload byte, and each test pins the allocator it actually links.
- `tests/touch/abi_s/core_codec.als` checks the original bytewise UTF-8 count semantics, distinct from execution-context string operations that charge work.
- `tests/touch/abi_s/phase0_dev.als` supplies the development test HMAC using the shipped SHA-256 entry. Reload authentication stays in `ext/touch/core/am_reload_auth_s.als`.
- The historical VM and reconciler oracles in `test_runtime_leaf_s.aln` compile each C source against headers from its own pinned revision.
- `am_prop_i32_default` is gone from `am_protocol.h` too. No C, Objective-C, C++ or emitted C11 caller used it, because the layout leaf decides which properties differ from their defaults and the UIKit leaf seeds its own property state. Use `touch.proto_ids`' `am-prop-i32-default` in Alien, and spell the six non-zero defaults yourself in C: foreground and opacity 255, font 224 at weight 400, enabled 1 and scale 256, with 0 for every other ID. An app that exported the name itself no longer clashes with a hidden size-build copy, because there isn't one. The core contract tests check the test fixture adapter and the registry against those frozen values for the whole `uint16_t` domain, so the two can't drift together now that the independent C table is gone, and the ABI check requires every retired core helper to stay absent from the C headers while it reads their prototypes back from the compiler-emitted adapter header. Host header object builds still exercise all remaining inline bodies with trapping UBSan on Clang and with GCC.
- The profile predicates, wire loads and memory helpers went the same way once `am_runtime.c` was deleted. `am_profile_valid`, `am_profile_view_count`, `am_profile_view_admitted`, `am_profile_event_admitted`, `am_profile_event_bindable` and `am_profile_cap_mask` live in `touch.proto_ids`, and the protocol generator still projects them into the Java and JavaScript hosts that call them. The core contracts pin the registry and its adapter tables to the same independent bit masks that `check_vm_pins.aln` used to run over the C bodies, across profiles 0 to 3, view kinds 0 to 14 and events 0 to 20, so the pin script no longer needs its LLVM interpreter. Read wire words with your own little-endian byte assembly, check UTF-8 and hash through the codec leaf, and take slab sizes from `AmSlabConfig` rather than `AM_FRAME_ARENA_BYTES`, `AM_STATE_NURSERY_BYTES` or `AM_OLD_GEN_BYTES`, which nothing read. `AM_OUT_LINK`, `AM_SHARED`, `AM_MEM_BULK`, `AM_NATIVE_OUTLINE_HELPERS` and `AM_WASM_OUTLINE_IMPL` are gone with the helpers they governed.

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

`AmMEntry` stays in the header because `AmApp` points at the cache, but C now sees only the
slot's 40 bytes and its alignment. The header had already said that the layout leaf lays the slot out in its
own way rather than by the old fields. `ext/touch/core/am_layouts.als` still declares those fields, and
`tests/touch/unit/test_layout_offsets.aln` pins every one of them, along with every `AmBpOp` field, against
fixed numbers on all nine targets.

A later pass retired the runtime's own declarations from `am_runtime.h` and `am_aot_rt.h`, because the engine was the only C caller any of them had. Tests still call most of these symbols, but they spell their own foreign declarations, so no C or Objective-C code and no emitted C11 read the copies in the headers:

- `ext/touch/core/am_runtime_impl_s.als`, with its thread and VM variants: `am_ctx_setup`, the `am_engine_*` entries, `am_gc_stage_state`, the turn pipeline (`am_turn_begin`, `am_turn_view_and_pipeline`, `am_turn_rollback`), `am_app_guard_turn`, `am_app_enter`, `am_app_leave`, `am_current_tid`, `am_viewport_admit`, `am_insets_admit`, `am_ev_to_val`, `am_alloc_ht32`, `am_index_old_lists`, `am_old_list`, the `am_staged_ht_*` tables, `am_layout_run`, `am_reconcile_emit`, `am_reconcile_recovery`, `am_vm_load_slot`, `am_rt_struct_pred`, and the sized and unprofiled `am_bc_verify` variants. Callers outside the engine should use the host API instead, since a turn that only half runs isn't a state the host can commit.
- `ext/touch/core/am_codec_leaf_s.als`: `am_amev_decode_profile`, `am_amef_begin`, `am_amef_add`, `am_amef_finish`, `am_ammr_parse_header`, `am_schema_check`, `am_schema_hash` and `am_state_conforms`, through the emitted header described above. The event and measure encoders stay, because hosts write with them.
- `ext/touch/core/am_rt_leaf_s.als`, its native thread variant and `lib/touch/am_core_aot_leaf_s.aln`: the six hidden arena and object prototypes, `am_core_s_i59_op`, `am_rt_enter_fn`, `am_rt_i59_op` and `am_rt_i59_clamp`. Emitted C11 meters fuel and depth inline and doesn't call any of them, while the ARM64 and Wasm32 emitters name the symbols directly in what they generate. `am_bc_rebuild_delta` went the same way, and its emitted reload declaration is now the only spelling, which is why the reload suite pins that one in full.
- The dead slab sizes (`AM_LAYOUT_SCRATCH_BYTES`, `AM_MMQ_BUF_BYTES`, `AM_MCACHE_SLOTS`, `AM_MCACHE_MAX_ENTRIES`, `AM_MCACHE_POOL_BYTES`, `AM_CODE_STR_ARENA_BYTES`, `AM_RELOAD_AMST_BYTES` and `AM_SCHEMA_MAX_BYTES`), `AM_TN_EMIT_TEXT`, `AM_APP_MAGIC`, the header-only `am_struct_tag` and `am_tree_bytes`, and `AM_WASM_NOINLINE` with the `AM_WASM_OUTLINE_HELPERS` flag the Wasm build still passed. Take slab sizes from `AmSlabConfig`, build a type tag as `(type_id << 16) | ctor_id`, and size a tree from its header's node count and back bytes. The tree accessors a host reads a snapshot with stay, and so does the little-endian guard.

What stays is what somebody still reads. The records stay whole, because the layout and VM pin scripts compare every field against the leaves and the offsets suite compares them on nine targets, and the pinned constants stay for the same reason. `am_vm_invoke` stays as a published iOS entry, and `am_bc_verify_profile` stays because a caller that rebuilt a module from a delta is told to verify it before any other use. `am_rt_mk_str` stays as well, because the Node addon's ABI check requires every engine declaration in its sources to match a declaration in these headers, and the addon builds strings through it. The ABI check requires every retired name to stay absent under Clang and GCC, including both legacy Wasm outline spellings, and it compares the seven runtime rows and twelve codec rows its drivers still call, result and every parameter, against the code that owns them, with planted drift in real rows to show those comparisons can still fail.

Public reload flags and report modes are unchanged. The protocol header does retire
15 enum typedefs, though, leaving only `AmViewKind` and `AmAbortReason` as named C enum types, because native code
never named the rest. The reload handshake declarations stay too, because the iOS leaf XCFramework leaves that object out of its emitted header and points its
consumers at this one.
