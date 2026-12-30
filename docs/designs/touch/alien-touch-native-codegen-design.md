# AlienTouch Native Source Codegen Design (Swift 6 + SwiftUI & Kotlin + Jetpack Compose)

- **Status:** approved (Wave 0 design gate passed across 12 rounds of three-model independent adversarial review; final Round 12 MEDIUM dispositions folded in).
- **Scope:** Pure-Alien `MIR-Mob` native source backends `#5` (Swift 6 + SwiftUI) and `#6` (Kotlin + Jetpack Compose Material 3), CLI and eject/codegen project generators, 5-engine semantic parity harness, and matched-scope benchmarks.
- **Dependencies:** `lib/touch/{fe,fe_builtins,proto_ids,gen_proto_ids,bc_emit,aot_c11,aot_arm64,aot_wasm}.aln`, `lib/touch/runtime_mods/{codec,app}.aln`.

## Round 12 Finding Disposition Summary

Folded the final two Round 12 MEDIUM dispositions (`TNC-R12-L1` persistent committed node & lazy-row wire-ID routing table in Layer A; `NCG-44` same-revision and cross-commit lazy-row `rowInstanceId` + `mountEpoch` authority) into Sections 2.2, 2.3, 3.5, and 4.1, achieving unanimous approval.

## 1. Architecture & Goals

### 1.1 Product Goals

Alongside AlienTouch's four compiled `MIR-Mob` backends (`AMBC v1`, C11 AOT, ARM64 AOT, Wasm32 AOT), this adds two pure-Alien **native source-code emitters** producing standalone, zero-Alien-runtime mobile code:

- **Backend #5 (`lib/touch/aot_swift.aln`):** Standalone Swift 6 + SwiftUI (`--target swiftui` / `examples/touch/emit_swift.aln`), zero `libalien_touch.a` / `libalien_runtime` dependency.
- **Backend #6 (`lib/touch/aot_kotlin.aln`):** Standalone Kotlin + Jetpack Compose Material 3 (`--target compose` / `examples/touch/emit_kotlin.aln`), zero Alien runtime dependency.
- **Codegen & Eject Driver (`lib/touch/host_mods/native_project.aln` + `examples/touch/touch_cli.aln` + `Makefile`):** `--mode codegen` (single deterministic `.swift`/`.kt` file), `--mode eject` (standalone Xcode/SwiftPM or Android Gradle scaffold with atomic non-clobbering writes and asset packaging), orthogonal `--headless` (pure logic + `AMST v1` + validators for `swiftc`/`kotlinc`), and `--release` (Swift `-O` / Gradle R8).

### 1.2 Architectural Invariants & Zero-Bloat Boundary

- **Pure compiler modules (`--strict-types --caps none`, `0 !dyn`):** All modules live under `lib/touch/` (`<= 2,000` LOC/file, `<= 150` LOC/fn): `aot_native_common.aln` (direct-MIR validator, identifier allocator, Tarjan SCC, `AMSD v1` check), `aot_swift_{rt,wire,ui,views}.aln` + `aot_swift.aln`, `aot_kotlin_{rt,wire,ui,compose}.aln` + `aot_kotlin.aln`, and `native_project.aln`.
- **Byte determinism:** Emission never iterates over randomized-order Alien `map`s to decide declaration order, names, or literals.
- **Zero-bloat boundary:** Zero edits to `ext/touch/core/` or existing backends (`bc_emit`, `aot_c11`, `aot_arm64`, `aot_wasm`); Wave 4 verifies `0 B` diff on `libalien_touch.a`, `.wasm`, and `.o`.

## 2. Public Compiler APIs & Emitted Surface

### 2.1 Shared Pure Helpers, Constant Authority & Complete Direct-MIR Admission (`lib/touch/aot_native_common.aln`)

- **Options & results:** `SwiftEmitOpts` (`app-name`, `include-ui`, `include-parity-main`, `profile`, `host-policy-mask`, `cap-mask`) -> `SwiftRes`; `KotlinEmitOpts` (adds `package-name`) -> `KotlinRes`.
- **Constant authority & drift gate:** Protocol enums (`AmStatus`, `AmProfile`, `AmViewKind`, `AmPropId`, `AmEvKind`, `AmEffKind`, `AmCap` ) come from `lib/touch/proto_ids.aln`; remaining runtime/wire limits come from `ext/touch/core/{am_protocol.h,am_runtime.h}` (`AM_PATCH_BUF_BYTES 4194304`, `AM_EFFECT_BUF_BYTES 262144`, `AM_TREE_SNAPSHOT_BYTES 6291456`, `AM_STR_MAX_BYTES 65535`, `AM_EVENT_TYPE_ID 32000`
  , `AM_EFFECT_TYPE_ID 32256`, `AM_AMST_TYPE_ID 32512`, `AM_PENDING_ASYNC_MAX 256`, `sizeof(AmTNode) == 144`, `AM_BC_MAX_FNS 4096`, `AM_BC_MAX_ARITY 16`, `AM_BC_ENTRY_ABSENT 65535` ). `tests/touch/c11/test_native_codegen_oracle.aln --print-constants` checks 100% parity against `aot_native_common.aln`.
- **Strict identifier validators (`AM_ERR_INVALID = -1`):** `validate-app-name` (`^[A-Za-z][A-Za-z0-9]{0,63}$`, rejecting Swift/Kotlin/Java keywords and UI framework types); `validate-package-name` (`>= 2` dot-separated segments, `<= 255 B`, rejecting Kotlin/Java keywords and `java.*`/`kotlin.*`).
- **Complete Direct-MIR Admission Validator (`validate-mir-mod` -> `AM_ERR_VERIFY = -22`):**
  - Bounded AST depth `<= 1,024`; valid `profile` (`0..2`) and `cap-mask`; contiguous `fn-idx 0..n-1` (`<= 4096`), valid `entry-init` (0), `entry-update` (2), `entry-view` (1), optional `entry-render-row` (2), `entry-migrate` (2).
  - Canonical positional declaration identity and ASCII case-folded unique wire names across `MirTypeDef` and constructors; `len(params) <= 16`, `peak_slots <= 256` (vectors `> 63` elements lower via incremental builder).
  - Regenerates `AMSD v1` bytes and checks exact equality + SHA-256 prefix against `mirmod`.
  - Full `MirExpr` walk: lexical `MEVar` binding, exact `fe.aln` syntactic tail-context rules (`is-self-tail == (is-tail && fn-idx == enclosing_fn_idx)`), closed builtin table/arity, `I_MOB` range, valid RFC 3629 UTF-8 `MEStr <= 65535 B`, `METrap` in `-32768..-1`, reserved runtime tag domains (`0..type_count-1`, `32000`, `32512`), and profile-admitted `MEMkVNode`.
  - Tarjan SCC over value-embedding edges detects cyclic structs for Swift class boxing; runtime helpers stay isolated inside `<AppName>Runtime` for multi-unit coexistence.

### 2.2 Backend #5: Swift 6 + SwiftUI (`lib/touch/aot_swift*.aln`)

- **Swift 6 concurrency & `MirType` bridge:** `-swift-version 6` clean, zero mutable globals. `<AppName>Models` maps non-cyclic structs to `public struct: Sendable, Equatable, Hashable`, cyclic SCC structs to `public final class`, ADTs to `indirect enum`, and `MTStr` to byte-exact `AlienUtf8String` everywhere (`fromAlienVal -> Result<T, AmStatus>`).
- **Atomic Store & Turn Worker (`<AppName>Store`):** `@MainActor @Observable` holds one immutable `<AppName>RevisionSnapshot` (`storeInstanceId`, `codeEpoch`, `viewEpoch`, `revision`, state, tree) and runs pure turns on a persistent dedicated 8 MiB worker thread (`Thread.stackSize = 8 * 1024 * 1024`). Verifies `(module.capMask & ~hostPolicyMask) == 0` before `init()`.
- **Occurrence, mount & lazy-row instance authority (`NCG-04`, `NCG-44` ):** Discrete base-tree events check `(expectedRevision, occurrenceId, evKind, handlerId)`; continuous interactions (`TEXT_FIELD`, gestures) check `(codeEpoch, mountId, evKind, handlerId, bindingIncarnation)`. Lazy rows track `rowInstanceId` (`registerRowMount`/`syncRowBindings`/`retireRowMount`) and `AlienRowViewId(mountEpoch, listId, rowIndex)` so recycled rows
  cannot deliver stale callbacks.
- **Issuer-bound async receipts & epoch limits:** Every tracked effect yields `AlienEffectReceipt(storeInstanceId, codeEpoch, effectId, completionKind)`. `dispatchUI` rejects `TIMER (8)` /`EFFECT_RESULT (9)`; `fireTimer` /`completeEffect` enforce matching `completionKind` and FIFO `pendingAsync` membership. Checks `nextViewEpoch >= AM_ROLLOVER_LIMIT (0xFFFFFF00)` and `codeEpoch >= AM_ROLLOVER_LIMIT` (`AM_ERR_EPOCH_EXHAUSTED = -18`).
  Transactional commit rolls back completely on trap; `renderRow` uses a fresh `(fuel = 500_000, work = 1_000_000)` budget against pinned snapshot.
- **SwiftUI renderer (`<AppName>RootView`):** Renders all 13 `AmViewKind` values (`0 BOX..12 NATIVE`), explicit `0xRRGGBBAA` color extraction, controlled `TextField`/IME sync, `.sheet`/`.alert`, `EvNavPop`, and `[VIEWPORT, INSETS]`.

### 2.3 Backend #6: Kotlin + Jetpack Compose (`lib/touch/aot_kotlin*.aln`)

- **JVM safety & class sharding:** `object <AppName>Models`, `internal object <AppName>Runtime`, sharded `internal object <AppName>Kernel_N` (sharding at `<= 200` methods/class and splitting large methods/literal pools to keep `.class` `constant_pool_count < 65535` and `code_length < 65535`, verified mechanically by inspecting compiled `.class` files). Explicit non-wildcard Compose imports. Domain models with JVM slot sum `> 200` use
  immutable array-backed classes with typed getters + `Builder`.
- **StateHolder, `ViewModel` & Compose M3 Renderer:** Mirrors Section 2.2's dedicated 8 MiB turn worker thread, cap check, transactional commit, `mountId`/`rowInstanceId`/`AlienEffectReceipt`, `AM_ROLLOVER_LIMIT` checks, `0xRRGGBBAA -> Color(r,g,b,a)`, and all 13 `AmViewKind` values (`OutlinedTextField`, `LazyColumn`, `SPACER`, `NATIVE`).

### 2.4 Pure Project Manifest & Atomic Filesystem Writer (`lib/touch/host_mods/native_project.aln`)

- **Pure manifest (`--caps none`):** `swift-project-manifest` and `kotlin-project-manifest` return `(list ProjectFile)` + `(list AssetCopy)`, rejecting empty, absolute, `..`, or invalid path segments.
- **Safe confinement & atomic publication (`NCG-36`):** Component-wise `openat(..., O_RDONLY|O_DIRECTORY|O_NOFOLLOW)` traversal + `O_NOFOLLOW|O_NONBLOCK` + `fstat` (`S_ISREG`) for `--assets-dir` reads. Cooperating writers lock `<target>.eject.lock` (`O_CREAT|O_EXCL`). Default `--mode eject` stages into `<target>.eject-stage.<pid>.<nonce>` and publishes via non-clobbering `renameat2(..., RENAME_NOREPLACE)` /
  `renamex_np(..., RENAME_EXCL)`; `--mode eject --force` performs single-syscall atomic swap (`RENAME_EXCHANGE` / `RENAME_SWAP` ).
- **Certified build lanes:** iOS Swift 6.0/6.1, Xcode 16.2 / iOS 17+ (`Resources/assets/*`); Android Kotlin 2.1.21, Compose BOM `2025.02.00`, `compileSdk = 35`, `minSdk = 26`, R8 minify/shrink (`app/src/main/assets/*`).

## 3. Normative Semantics & Exact MIR-Mob Lowering

### 3.1 Normative Resource Model, Tested-Binary Stack Scope & GC-Exclusion Rule

- **Evaluation & metering (`aot_c11.aln`):** Left-to-right MIR field order. Function entry decrements fuel first (`--ctx.fuel <= 0 -> AM_ERR_FUEL -5`), then depth (`++ctx.depth > 256 -> AM_ERR_STACK -6`). Self-tail calls lower to `while (true)` + `charge_fuel(1)` without incrementing depth. `charge_work(units)` traps `-5` iff `ctx.work < units`.
- **Host-stack safety (`NCG-34`):** All runtime graph walkers (`valEq` depth 256, `ViewTree` depth 256, `AMST v1` depth 64) are 100% iterative with explicit heap stacks. Pure turns run on the persistent 8 MiB worker thread (`fn_arity <= 16, peak_slots <= 256`, empirically verified under `swiftc -Onone/-O` and JVM `-Xint/-Xcomp`).
- **Parity tiers:** 5-engine parity (`AMBC == C11 == ARM64 == Swift == Kotlin`) holds on the common admitted non-OOM subset; 4-AOT parity (`C11 == ARM64 == Swift == Kotlin`) holds additionally on self-tail fuel fences and entry fuel-vs-depth ties. Work-exact fixtures exclude `freeze` and cross-turn `===`.

### 3.2 Value Representation, Thread-Safe Swift Release, UTF-8 & Exact `I_MOB` Arithmetic

- **Canonical heap boxes:** `AlienBytes`, `AlienPair`, `AlienVec`, `AlienStruct`, `AlienVNode` supporting `===` and iterative `valEq`.
- **Detach-before-drain Swift ARC release:** Swift container `deinit` detaches child strong references into locals, clears stored properties, and drains iteratively via per-thread `AlienHeapDrainer` (`pthread_key_t`), eliminating stack overflow on deep graph drops across concurrent threads.
- **UTF-8 & 59-bit `I_MOB` arithmetic:** Strict RFC 3629 `am_utf8_valid` (`AM_ERR_UTF8 = -24`, rejecting unpaired Kotlin surrogates); exact `AmStatus` codes; `+`/`-`/`*` 59-bit overflow (`-2`), truncating `/` (`b == 0 -> -3`, `MIN / -1 -> -2`), bitwise ops, and `mob-shl` (`s < 0 || s > 58 -> AM_ERR_SHIFT -4`).

### 3.3 Complete Op-by-Op Semantics, VNode Rules & Exact C `lay_fill` / `collect_effects` Contracts

- **Strings, collections, `valEq` & branching:** Exact C work charges (`mk_str` `1 + len/16`, `cons` `1`, `vec` `1 + count`, `valEq` depth `<= 256` with iterative worklist, `freeze` 0-work no-op, `MECase` latch, `MEMatch` `struct_tag_of` traps `-1` on non-struct).
- **VNode & effects (`am_rt_leaf_s.als`, `am_runtime_impl_s.als`):** `make-effect` validates profile admission, cap mask (`-23`), UTF-8 payload (`<= 65535 B`). `MEMkVNode` enforces profile kind, children container allowlist, caps (`pn <= 64`, `bn <= 16`, `cn <= 4096`), work `1 + pn + bn + cn`, prop defaults/coercions/raw-u32, sorted unique binds, 17/18-elem style, and `LAZY_LIST`/`SCROLL_VIEW` extras.
- **Turn event materialization & `collect_effects`:** Pre-`update` materializes `f[7]` string (`1 + byteLen/16`) + 8-field `Event` (`9` work). Post-`update` `collect_effects` checks `PAIR`, validates every effect (`AM_EFF_TIMER -> 8`, `HTTP/STORAGE/NATIVE -> 9`, `pending_async < 256`), then checks `am_state_conforms(car, desc)` (`w.nodes` work).
- **Iterative C-matched `lay_fill` & `rec_check_dups` :** Reserves `64 B` header, inset block, and upfront presentation table against `AM_TREE_SNAPSHOT_BYTES`; per-node iterative check enforces depth `<= 256`, `charge_work(1)`, in-row bans, prop filtering/injection (`TEXT_REV`, `TEXT`, `SCROLL_CONTENT_H` ), back-block + string + `144 * cn` child reservations (`AM_ERR_FRAME_LIMIT = -8`), then `rec_check_dups` sibling + global
  uniqueness (`TEXT_FIELD` vs `LAZY_LIST` ).

### 3.4 Iterative `AMST v1` Codec, Exact Metering Schedules & Atomic `migrateFromSnapshot`

- **Wire layout (`"AMST"`, v1, `schema_hash:u64`, `desc_len:u32`, `AMSD v1`, payload):** Max depth `64`, max nodes `100,000`, max `4 MiB`.
- **Three exact metering schedules (`NCG-37`):** (1) `am_amst_encode` / `am_state_conforms` charge `w.nodes`; (2) `am_amst_decode_direct` charges only value allocations (`mk_str`/`cons`/`vec`/`mk_struct`); (3) `am_amst_decode_amstval` charges only `AmstVal` wrapper allocations.
- **Atomic `migrateFromSnapshot(bytes)` (`NCG-18`):** Checks `codeEpoch` /`nextViewEpoch < AM_ROLLOVER_LIMIT` and `revision < UInt64.max`, runs inside one `(500_000, 1_000_000)` budget: validate header/SHA-256 -> direct decode or `amstval` + `migrate` (else `AM_ERR_SCHEMA_MISMATCH = -10` ) -> `view` + `lay_fill` + `rec_check_dups`. Any trap rolls back completely; commit advances `viewEpoch`, `codeEpoch` and `revision`, and it
  closes every open pending async effect. The commit keeps `nextEffectId` running, though, exactly as the
  Reload in `ext/touch/core/am_reload_s.als` keeps `staged_next_effect_id`. State survives a migration and
  can name an earlier timer or request, so reusing an id could let the app match an answer to the wrong
  call. Answers from before the migration stay dropped, because the pending set is empty and `codeEpoch`
  moved on. The in-place `resetStore` follows the same rule, just as `AM_RELOAD_FLAG_FORCE_RESET` does on
  the same `AmApp`: it drops the state and the open effects, but not the counter. Checked exhaustion
  therefore survives both paths too. Once `nextEffectId` reaches `0xFFFFFF00`, a further effect fails with
  `AM_ERR_EFFECT_CAP`, and only a brand-new store or session starts again at `1`. The noop-update Kotlin
  and Swift stores keep no counter at all, because their update can't issue an effect.

### 3.5 Normative Batch Envelope, Per-Kind Event Routing & Bounded Security Contracts

- **Batch envelope:** Quarantine batches (`0x0002`) require `event_count == 1` (`TIMER`/`EFFECT_RESULT`, `arg3 == committed_code_epoch`, bypass `update()`). Profile rules: `LEGACY_V1` admits standalone `VIEWPORT` only (rejects `INSETS`); `WAVE3_V1` requires 2-record `[VIEWPORT, INSETS]` pair; `UI_V1` admits standalone `VIEWPORT` (no `update`) or `[VIEWPORT, INSETS]` pair (runs `update(EvInsets)`).
- **Per-kind routing:** `DEEP_LINK (14)` /`LIFECYCLE (19)` require `committed_code_epoch`; `TIMER (8)` /`EFFECT_RESULT (9)` require pending receipt; `NAV_POP (7)` runs unconditionally when `committed_view_epoch` matches; `TEXT_CHANGE (4)` validates monotonic `rev`; `SCROLL (6)` validates `scroll_gen` /`aux_seq` on `LAZY_LIST`; `REFRESH (12)`, `NATIVE_EVENT (18)`, and remaining UI events validate committed target & binding. Layer A
  maintains a persistent committed node + lazy-row `wire_id` routing table (`NCG-04`, `TNC-R12-L1` ).
- **Image & deep-link security:** `asset_id` `^[a-z0-9_]{1,64}$`; `image_uri` (`<= 2048 B`, `bundle://<asset_id>` or `https://<lc_dns_host>/<safe_path>`); default-deny remote HTTPS fetch unless host injects `AlienImagePolicy` (`maxRedirects = 5`, `10 MiB` download, `<= 16M` pixels, `maxInFlight = 4`, `32 MiB` cache).

## 4. Verification & Parity Plan

<a id="41-5-engine-semantic-parity--conformance-harness-teststouchtest_native_codegen_parityaln"></a>
### 4.1 5-Engine Semantic Parity & Conformance Harness (`tests/touch/aot/test_native_codegen_parity.aln`)

Wired into `tests/touch/run_touch_tests.aln`, reporting all 5 engines separately (`AMBC v1`, `C11 AOT`, `ARM64 AOT`, `Swift 6`, `Kotlin JVM`).

- **Layer A oracle (`tests/touch/c11/test_native_codegen_oracle.aln`):** Pure Alien on the shared Touch ABI table, linked with the shipped `ext/touch/core/` objects and the Typed Alien-S test ABI from `tests/touch/abi_objs.aln`; it exports `--print-constants`, and runs differential self-check against production `am_app_step` across both the common-status domain (`AM_MAX_PATCH_OPS = 65536`, `AM_PATCH_BUF_BYTES = 4 MiB`) and explicitly tagged production-only boundary cases.
- **`ATOB v2` wire comparator:** 19-byte header (`"ATOB"`, `version == 2`, `engine_id`, `canonical_payload_len`) + canonical comparable payload (per-turn status, epochs, `AMST`, effects, recursive 126B-header `VNode` with committed scroll metadata, presentations, and up to 16 sampled lists / 64 rows), verified byte-for-byte across engines.
- **Suites:** `bench/touch/workloads/w1_flex500..w5_chat60`, `examples/alienpic/alienpic.aln`, compiled-C constant-drift + Kotlin `.class` ceiling verifier, ported `test_r79_vnode_admission.c` & `test_r79_aot_branch_work` vectors, 4-AOT metering suite, Layer B security/URI/deep-link/AMEV tests, and Layer C eject/symlink/`openat`/`RENAME_NOREPLACE`/`RENAME_EXCHANGE` tests.

## 5. Non-Core Platform Integration Invariants & Real Device Verification (Wave 3)

Local CI without mobile SDKs emits explicit `[SKIP]` notices:

- **iOS 17+ / SwiftUI (`wave3_ios_sim_alienpic_interactions`):** Fresh ejected AlienPic builds under Swift 6 / Xcode 16.2 (`CODE_SIGNING_ALLOWED=NO`), installs/boots in iOS Simulator, and programmatically verifies assets, colors, `EvNavPop`, `[VIEWPORT, INSETS]`, `list_id = 43`, and `alienpic.world_card`/`db_bridge`.
- **Android SDK 35 / Compose M3 (`wave3_android_emu_alienpic_interactions`):** Fresh ejected AlienPic builds debug + R8 release APKs under Kotlin 2.1.21, installs on Android 15 Emulator, and verifies interactions via `adb logcat`.
- **Renderer controls matrix (`wave3_renderer_controls_matrix`):** Verifies all 13 `AmViewKind`s, live `AmPropId`s, flex layout, `TextField`/IME, `rowInstanceId` (`NCG-44`), `EvNavPop`, and 256-deep stack/ARC stress on both iOS Simulator and Android 15 Emulator.

## 6. Matched-Scope Benchmark Methodology

Automated in `bench/touch/bench_native_codegen.aln` -> `bench/touch/results_native_codegen.json`:

- **Metric 1 (Compile & Build Time):** Separated `fe-compile`, pure emitter (`bc_emit`, `aot_c11`, `aot_arm64`, `aot_swift`, `aot_kotlin`), and native toolchain (`clang`/`swiftc`/`kotlinc`) ms.
- **Metric 2 (Pure Reducer + View + 20-Row Visible Window Latency):** Identical `AMEV` decode -> `update` -> `collect_effects` -> `am_state_conforms` -> `view` -> `lay_fill` -> `rec_check_dups` bracket on pinned traces (`W3`, `W4`) in same-host tables (Linux x86-64, macOS arm64, Android ART).
- **Metric 3 (Standalone Binary Size, Code Only, Demo Assets Excluded):** Whole-app stripped release code + runtime + UI chrome on scope-matched `PulseFeed` (`W3`) and feature/persistence-matched `AlienPic` (`UserDefaults`/`SharedPreferences`, `AlienPicComposeActivity.kt`). Any trailing rows are marked `Active WIP` and optimized before claiming wins.

## 7. Implementation Wave Plan & Gates

- **Wave 0:** Unanimous 3-model design gate (`0C/0H/0M`).
- **Wave 1:** Implement `aot_native_common`, `aot_swift*`, `aot_kotlin*`, `native_project`, CLI/Makefile (`<= 2,000` LOC/file, `<= 150` LOC/fn, `--strict-types --caps none`).
- **Wave 2:** Implement the native-codegen oracle (now `tests/touch/c11/test_native_codegen_oracle.aln`), `test_native_codegen_parity.aln`, Kotlin `.class` checker, and Layer A/B/C conformance suites.
- **Wave 3:** Execute `wave3_ios_sim_alienpic_interactions`, `wave3_android_emu_alienpic_interactions`, and `wave3_renderer_controls_matrix`.
- **Wave 4:** Run `bench_native_codegen.aln`, prove `0 B` diff on `libalien_touch.a`/Wasm32/ARM64 AOT, update user docs, pass Phase 0 + OSS hygiene + unanimous 3-LLM audit (`0C/0H/0M`).
