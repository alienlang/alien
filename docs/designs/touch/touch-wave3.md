# AlienTouch Wave 3: Widgets, Platform Services, and Direct ARM64 AOT

**Status:** Reviewed contract (Opus + Neon `APPROVE` ). **Landed on `main` :** Milestone 1 Direct Native ARM64 AOT codegen & Mach-O/ELF64 writers ([`lib/touch/aot_arm64.aln`](../../../lib/touch/aot_arm64.aln), [`examples/touch/emit_arm64.aln`](../../../examples/touch/emit_arm64.aln) , [`bench/touch/bench_aot_arm64.aln`](../../../bench/touch/bench_aot_arm64.aln) ), Milestone 2 C/Pure/iOS profile & `AM_SLAB_WIDGET` runtime (`11b9f62c8`),
and Milestone 3 Android Wave 3 host/reconciler (`43c8273a7`).
**Boundary:** Opt-in `touch` only (`lib/touch/`, `ext/touch/`, `tests/touch/`, `examples/touch/`, `bench/touch/`). Zero changes to `src/`, embedded stdlib, or default binaries; extends the [base design](../../internals/touch-internals.md#8-phased-implementation-plan-4-implementation-phases--review-gate).

---

## A. Wave 3 product widget and platform surface

### A.1 Compatibility and registry

Authority: [`proto_ids.aln`](../../../lib/touch/proto_ids.aln), [`am_protocol.h`](../../../ext/touch/core/am_protocol.h), [`am_vm_leaf_s.als`](../../../ext/touch/core/am_vm_leaf_s.als), [`codec.aln`](../../../lib/touch/runtime_mods/codec.aln), [`am_codec_leaf_s.als`](../../../ext/touch/core/am_codec_leaf_s.als), [`AmProtocol.java`](../../../ext/touch/android/src/main/java/com/alien/touch/AmProtocol.java).

- **Frozen framing (unchanged):** `AMBP` (`0x50424D41` v1, 20 B hdr, opcodes `0x01..0x0F`, 4 MiB / 65,536 ops, `FULL_RESET`); `AMEV` (`0x56454D41` v1, 20 B hdr, 44 B prefix, 1 MiB / 1,024 recs, `REQUEST_RESET`/`QUARANTINE_ASYNC`); `AMBC` (`0x43424D41` v1, 48 B hdr, 36 opcodes `0..35`, 4 MiB + SHA-256).

### A.2 Immutable profiles and artifact admission

- **Profiles:** `AM_PROFILE_LEGACY_V1=0` (default), `AM_PROFILE_WAVE3_V1=1` (all-or-nothing opt-in), `AM_PROFILE_UI_V1=2`; compact slab tiers `AM_SLAB_{WIDGET,COMPACT,FEED,MAX}`.
- **Profile-aware entrypoints:** Frontend `fe-compile-profile` (extends [`fe-compile`](../../../lib/touch/fe.aln) ); pure [`app-init-profile`](../../../lib/touch/runtime_mods/app.aln) (exact parity with `am_bc_verify_sized_profile` & `am_app_register_aot` in [`am_runtime_impl_s.als`](../../../ext/touch/core/am_runtime_impl_s.als) ); core `am_app_create_with_config_profile`
  ([`am_runtime.h`](../../../ext/touch/core/am_runtime.h), extending [`am_aot_rt.h`](../../../ext/touch/core/am_aot_rt.h) ); UIKit `am_ios_host_create_with_config_profile` ([`am_ios_reconciler.h`](../../../ext/touch/ios/am_ios_reconciler.h), [`AMUIKitHost.h`](../../../ext/touch/ios/AMUIKitHost.h) ); Android `nativeCreateWithTierProfile`
  ([`AlienJniBridge.java`](../../../ext/touch/android/src/main/java/com/alien/touch/AlienJniBridge.java), [`AlienTouchHost.java`](../../../ext/touch/android/src/main/java/com/alien/touch/AlienTouchHost.java) ).
- **Artifact binding & reload boundary:** Checked build driver emits `key=value` descriptor (`surface`, `kind`, `target`, `prefix`, `sha256`); packagers/linkers verify exact digest and `<prefix>_surface_profile` before admission (`AM_ERR_INVALID` fail-closed). Network `am_app_hot_reload` stays legacy-only; Wave 3 uses `am_app_hot_reload_local_wave3`.

### A.3 AMBP properties and bindings

Profile-gated predicates (`am_prop_is_{i32,str}_for_profile`) preserve `legacy-v1` (`1..17`, `100..105`) and add 7 Wave 3 props (zero new AMBP opcodes; the mock UIKit, [`touch.ios_mock`](../../../lib/touch/ios_mock.aln), takes the same range):

- `AM_PROP_IMAGE_FIT` (`18`, i32, IMAGE: `0=contain`, `1=cover`, `2=stretch`); `AM_PROP_IMAGE_ASPECT_Q4` (`19`, i32, IMAGE: `0` or `1..256`).
- `AM_PROP_REFRESHING` (`20`, i32, SCROLL_VIEW/LAZY_LIST: `0/1`, requires REFRESH binding); `AM_PROP_NAV_TRANSITION` (`21`, i32, NAV root: `0=none`, `1=fade`, `2=slide` default on `PRES_NAV`); `AM_PROP_A11Y_TRAITS` (`22`, i32, mask `0x01=heading`, `0x02=selected`, `0x04=hidden`).
- `AM_PROP_IMAGE_URI` (`106`, UTF-8 `<= 2,048 B`, IMAGE); `AM_PROP_IMAGE_PLACEHOLDER` (`107`, UTF-8 `<= 64 B`, IMAGE).

### A.4 AMEV events

Adds 4 Wave 3 kinds (`AM_EV_KIND_MAX_WAVE3=14`), permanently leaving **hole `10`** (`AmProtocol.EV_TEXT_SUBMIT=10`, Android host-only legacy token) forbidden across all layers:

- `AM_EV_SWIPE` (`11`): bound target/handler, `dx_q4`/`dy_q4` in `[-536870912, 536870911]`, `direction in 1..4`, `elapsed_ms in 1..500`, `max(|dx|,|dy|) >= 768` & `>= 2*min`.
- `AM_EV_REFRESH` (`12`): SCROLL_VIEW/LAZY_LIST target/handler, `pull_q4 in [1024, 536870911]`.
- `AM_EV_INSETS` (`13`): global (`target=handler=0`), `safe_left/right`/`keyboard_bottom_q4 >= 0`, `aux_seq = measure_env_gen != 0`.
- `AM_EV_DEEP_LINK` (`14`): global, `arg3 = origin_code_epoch`, canonical route path `1..2048 B`.
- Wave 3 tightens global `NAV_POP(7)`, `TIMER(8)`, `EFFECT_RESULT(9)` to `target == 0 && handler == 0`.

### A.5 Product widget and platform semantics

- **Async IMAGE:** At most one of `asset_id` / `image_uri` (`bundle://<id>` or `https://<host><path>` gated on `AM_CAP_NET=0x8` -> `AM_ERR_CAP_DENIED`); intrinsic aspect ratio layout; bounded host resources (`<= 2` workers, `<= 64` queued, `4 MiB` encoded / `16 MiB` decoded / `4096 px` max); Pass 1/Pass 2 start zero I/O, jobs launch only after commit.
- **Gestures & pull-to-refresh:** `LONG_PRESS` (`>= 500 ms`, `<= 128 q4`), `SWIPE` (`1..500 ms`, `>= 768 q4`, `2:1` axis dominance), `REFRESH` (vertical scroll ancestor, `refreshing=0`, `dy >= 1024 q4`); cancel on extra pointer/capture loss/epoch change.
- **Safe area & keyboard:** `VIEWPORT(1) + INSETS(13)` 2-record batch stages env and dispatches `EvInsets` once during turn staging (not during `am_app_hot_reload_local_wave3` in [`am_reload_s.als`](../../../ext/touch/core/am_reload_s.als) ), committing atomically with non-spinning trap policy; IME + bottom safe area combine by `max(safe_bottom, keyboard_bottom)` ([`am_layout_leaf_s.als`](../../../ext/touch/core/am_layout_leaf_s.als)); `measure_env_gen` acts as
  geometry freshness fence (`AM_ERR_MEASURE_ENV=-15`).
- **Navigation & deep links:** Synchronous `PRESENT_STACK` (`NAV=1`, `SHEET=2`, `ALERT=3`) containment with optional `fade`/`slide` decoration; UIKit Universal Links & Android verified App Links only, bounded 16-route host FIFO (drop newest), singleton `EvDeepLink` batch.
- **Accessibility:** Maps labels, roles, and `AM_PROP_A11Y_TRAITS` (`heading`/`selected`/`hidden`) cleanly to VoiceOver and TalkBack; hides covered layers; routes activation through bound TAP/TOGGLE.

### A.6 Frozen frontend ADT ctors for new events

Preserves the host-only Event invariant (`R15 M-2`): [`fe_builtins.aln`](../../../lib/touch/fe_builtins.aln) / [`fe.aln`](../../../lib/touch/fe.aln) seed pattern-only ctors `EvSwipe(11)`, `EvRefresh(12)`, `EvInsets(13)`, `EvDeepLink(14)` (type-idx `32000`, arity `8`, reusing `ev-target-node-id..ev-text` ) under `wave3-v1` only; [`bc_emit.aln`](../../../lib/touch/bc_emit.aln) , [`aot_c11.aln`](../../../lib/touch/aot_c11.aln) , and
`aot_arm64.aln` reject `MEMkStruct(32000, *)` and hole `10`. Five distinct per-profile acceptance layers (A: AMBP `OP_BIND_EVENT`, B: VNode `am_rt_mk_vnode`, C: node-routed `process_event`, D: global events, E: AMEV decode) are swept exhaustively across `0..255` across all 4 engines ([`test_wave2a_fe_bc.aln`](../../../tests/touch/unit/test_wave2a_fe_bc.aln)).

---

## B. Direct native ARM64 codegen (`lib/touch/aot_arm64.aln`)

Compiles checked `MirMod` directly to AAPCS64 machine code and relocatable `.o` objects.

### B.1 Public ABI (unchanged)

- `AmAotVTable` (`72 B`, align `8`, [`am_aot_rt.h`](../../../ext/touch/core/am_aot_rt.h)): `abi_version=1 @0`, `cap_mask @4`, `schema_hash @8`, `schema_desc @16`, `schema_desc_len @24`, `fn_{init,update,view,render_row,migrate}`.
- `AmExecCtx` (`112 B`, align `8`, [`am_aot_rt.h`](../../../ext/touch/core/am_aot_rt.h)): `app @0`, `arena @8`, `spaces[8] @16`, `nspaces @80`, `depth @84`, `fuel @88`, `work @96`, `cap_mask @104`, `trap @108`.
- All entries take `x0 = ctx`, return `int` in `w0`, and never write `*out` on error.

### B.2 Native object symbol scope

Mandatory two-tier scope profile enforced identically on both `aot_arm64.aln` and `aot_c11.aln` (never `visibility("protected")`):

- **Tier 1 (Cross-TU hidden / private external -- strictly 3 symbols):** `<prefix>_vtable` (`.data.rel.ro` / `__DATA_CONST,__const`), `<prefix>_get_vtable` (`.text` / `__TEXT,__text`), and unconditional `<prefix>_surface_profile` (`.rodata` / `__TEXT,__const`, emitted by all profiles `0/1/2`). ELF: `STB_GLOBAL + STV_HIDDEN`; Mach-O: `N_EXT | N_PEXT` (`.private_extern`).
- **Tier 2 (Module-local):** `<prefix>_fn_<N>`, entry wrappers, `<prefix>_schema_desc`, literals, and ELF local vtable alias. ELF: `STB_LOCAL`; Mach-O: non-external `N_SECT`. Undefined runtime calls: `am_rt_*` only.
- **Android visibility & compile-time release hygiene:** [`CMakeLists.txt`](../../../ext/touch/android/sdk/CMakeLists.txt) adds `-fvisibility=hidden` so `.dynsym` exports ONLY `Java_com_alien_touch_*_native*` and `JNI_OnLoad`. Under `-DALIEN_TOUCH_WAVE3_SHELL` / `-DALIEN_TOUCH_RELEASE` / `-DALIEN_TOUCH_AOT_ONLY`, the Typed Alien-S bridge ([`am_jni_bridge_s.als`](../../../ext/touch/android/am_jni_bridge_s.als) and its `am_jni_*_s.als` siblings) and `AlienJniBridge.java` leave out
  `am_jni_register_aot_vtable`, `nativeRegisterAot`, and (in AOT-only release) all `am_bc_verify*` /`am_vm_*`/`nativeLoadBytecode` symbols -- audited on unstripped `.symtab`, `javap` /`dexdump`, and `LD_PRELOAD` /`DYLD_INSERT_LIBRARIES` interposition tests. The build links only the modules a mode needs instead of compiling code out.

### B.3 Calling convention and allocation

AAPCS64 integer ABI (no SIMD, red-zone, `x18`, or arm64e PAC). Private convention: `x0=ctx`, boxed args `0..6` in `x1..x7`, overflow at SP up to arity `16`, return `w0=status`, `x1=result`. Proven `I_MOB` and bool lanes stay unboxed in registers/spill slots; single fixed frame `<= 1,024 B` per activation.

### B.4 Metering and traps

Matches C11 AOT oracle (`AM_MAX_FUEL_INSTR=500000`, `AM_MAX_WORK_UNITS=1000000`, depth `256`, R79 `case` /`match`/`lower-struct-pred` helper-error & `am_rt_const_str_reserve` fixes): `am_rt_enter_fn` once per activation, `am_rt_charge_fuel(ctx, 1)` on self-tail loop re-entry, `am_rt_leave_fn` on every exit preserving first sticky `ctx->trap`. Exact checked `I_MOB = [-2^58, 2^58-1]` arithmetic (`+`, `-`, `abs`, `mul` +`smulh`,
`sdiv` /rem, checked `0..58` shifts, bitwise, `mob-{clamp,min,max}` per [`am_mem.h`](../../../ext/touch/core/am_mem.h) ).

### B.5 Assembly, object writers, and release link

- **Targets & exact direct binary formats (`aot_arm64.aln`, `.text < 64 MiB`, atomic write-after-validate):**
  - `arm64-apple-ios17.0` / `arm64-apple-ios17.0-simulator`: LE `MH_OBJECT` (`0xFEEDFACF`, 4 load commands: `LC_SEGMENT_64` with 3 sections `__TEXT,__text`, `__TEXT,__const`, `__DATA_CONST,__const`; `LC_BUILD_VERSION` platform `2`/`7` `minos=0x00110000`; `LC_SYMTAB`; `LC_DYSYMTAB`); `_<prefix>_get_vtable` relocates directly against `N_EXT | N_PEXT` `_<prefix>_vtable`.
  - `aarch64-linux-android29`: LE ELF64 (`e_ehsize=64`, `e_shentsize=64`, `e_shnum=10`: null, `.text`, `.rodata`, `.data.rel.ro`, `.note.GNU-stack`, `.rela.text`, `.rela.data.rel.ro`, `.symtab`, `.strtab`, `.shstrtab`).
- **Golden verification & release link:** Canonical empty-module golden header fixtures (`tests/touch/goldens/aot_arm64_{ios17,android29}_empty.o.hex`) + two-write determinism; release builds link prebuilt `.o` with `-DALIEN_TOUCH_RELEASE` and zero `am_reload_s.als` / VM bytecode loader ([`sdk/app_aot.als`](../../../ext/touch/ios/sdk/app_aot.als)).

---

## C. Gates, rollout, and SDK/device certification criteria

Tiered evidence tags: `[LINUX]` (headless/cross-compile/`qemu-aarch64`), `[MAC-CI]` (Xcode/Simulator/iPhone), `[AND-CI]` (Android NDK/emulator/Pixel); missing optional tools print `[SKIP]` and never pass silently.

- **C.1 Registry & profile freeze:** Mirror C/Alien/Java registries ([`AndroidPulseFeedSmoke.java`](../../../tests/touch/android/AndroidPulseFeedSmoke.java)), verify profile swaps & all 5 four-engine Layer A-E sweeps (`0..255`).
- **C.2 Pure+C transaction/layout path:** Extend [`tests/touch/run_touch_tests.aln`](../../../tests/touch/run_touch_tests.aln) + Lean `Wave3Env` proofs (`0 sorry`) + `AM_CAP_NET` & `EvInsets` transactional staging.
- **C.3 Host faults, platform & accessibility:** Headless `[LINUX]` + live `[MAC-CI]` / `[AND-CI]` certification for async image transport (no-redirect, no-cookie, allowlist-before-cache, budget/teardown, no Pass-2 jobs), gestures/refresh boundaries, safe-area/IME (`API 29` & `34+` ), nav/deep links (Universal Links / App Links), and real VoiceOver/TalkBack ([`am_ios_host.als`](../../../ext/touch/ios/am_ios_host.als),
  [`AlienViewReconciler.java`](../../../ext/touch/android/src/main/java/com/alien/touch/AlienViewReconciler.java) , [`AndroidViewBackend.java`](../../../ext/touch/android/sdk/java/com/alien/touch/sdk/AndroidViewBackend.java) ).
- **C.4 AOT differential & ABI:** 4-way parity ([`test_wave2_aot_reload.aln`](../../../tests/touch/test_wave2_aot_reload.aln)), `qemu-aarch64`, Section B.2 symbol-scope & interposition audits on both emitters, unstripped `.symtab` exclusion audits, golden `.o.hex` headers, and 1,024/1,040 B frame boundaries.
- **C.5 Cold compile speed target:** `< 20 ms` p50 source -> app `.o` per target on [`pulse_feed.aln`](../../../examples/touch/pulse_feed.aln) via [`run_touch_bench.aln`](../../../bench/touch/run_touch_bench.aln).
