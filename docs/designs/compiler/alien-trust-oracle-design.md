# Alien Trust Hardening Design: Incremental-Cache Soundness Oracle, Verdict Sidecars, and Planted-Fault Mutation Gates

Status: approved (v16, 15-round 3-LLM adversarial design review settled per `docs/design-review.md`).

## 1. Motivation, Scope, Threat Model, and Clean-Room Attribution

Soundness bugs in compilers and verifiers often hide at cache boundaries, trust seams, and negative paths. This design adds three pure-Alien trust-hardening mechanisms without bloating user binaries or modifying `src/` by default:

- **Deliverable 1 (Incremental-Cache Differential Soundness Oracle):** Seeded deterministic single- and multi-file edit fuzzer verifying `alien-link` (`XAO7`/`XAO8`/`XAO9`, `XIF1`, `XSG8`, `XPL2`, `.xpu`/`.xmq`/`.xmp`/`.xme`, `_compiler_*`/`_compfp_*`) and `build/alien` (`$ALIEN_MACRO_CACHE`, `--mod-cache`, `--auto-xao`) warm builds against cold builds.
- **Deliverable 2 (Deterministic Trust-Summary Sidecars):** `<stem>.verdict.axioms` and `<stem>.verdict.tcb` emitted via `--verdict-out <stem>` on `--verify` and `--verify-native` (with/without `--opt`), using non-blocking `REGONLY` single-capture reads and shared `lib/trust_verdict.aln`.
- **Deliverable 3 (Expanded Planted-Fault Mutation Gates):** Deterministic must-kill + must-accept mutation suites across `tools/verify/` (`alien-verify`), `tools/lean/` (`alien-lean`, `run_verify.aln`), and `tools/ir_verify/` (`alien-ir-verify`, `--ct-check`, `--image`, `--verify-elf-mir`), wired into `Makefile` `check:` and `verify:`.

### Threat Model

Aligned with `docs/designs/compiler/alien-tv-design.md` Section 1 (components remaining in the TCB), this assumes a **same-UID benign host with stable parent directories and immutable inputs during a run**.

- Sidecar SHA-256 digests (`axioms_sidecar_sha256`, TCB hashes, single-capture source/import hashes) integrity-link files against torn writes, stale artifacts, and accidental drift.
- `tcb_closure_completeness == "canonical_layout"` is a layout + pinned-Lean-profile check: zero `tool_overrides`, static `PT_INTERP`-free `ET_EXEC` ELF64 sibling helpers beside `dirname(realpath(/proc/self/exe))`, and matching embedded `strace`-validated Lean profile digests.
- **Three audit tiers in `tools/scripts/verify_verdict_sidecars.aln`:**
  - **Mode 1 (Integrity & Closure Freshness):** Unique canonical JSON, resolver-matched grammars, cross-file equations, `axioms_sidecar_sha256`, and live `--source`/`--lib-dir` hash checks.
  - **Mode 2 (Reported-Manifest Comparison, `--expect-tcb` without `--reverify`):** Compares self-reported `tcb[]` digests against `<manifest.json>` (requiring `"canonical_layout"` unless `--allow-partial-tcb` / `--allow-tool-overrides`).
  - **Mode 3a (Reproduction, `--reverify` without `--expect-tcb`):** Re-runs caller-pinned mode/flags via `real_exe = realpath(--alien-bin)` and sibling helpers under `env -i PATH=<lean-prefix>/bin:/usr/bin:/bin LC_ALL=C` with `ALIEN_VERIFY_LEAN_JOBS=1` / `-j1`.
  - **Mode 3b (Independently Pinned Provenance, `--reverify --expect-tcb <manifest.json>`):** Rejects `--allow-partial-tcb`/`--allow-tool-overrides`, pre-checks live on-disk helpers (`alien-cli`, `alien-compiler`, `alien-opt`, `alien-lean`, `lean-bin`, `lean-shared-libs`, `lean-init-oleans`, `alien_opt_rules.lean`) before execution, and re-verifies against `<manifest.json>`.

### Clean-Room Attribution

Clean-room pure-Alien `.aln` architecture inspired by continuous single-edit cache differential fuzzing (`anthropics/rattle`), deterministic axiom/TCB verdict sidecars, and witnessed mutation testing.

### Hard Invariants and Non-Goals

- **Zero user-binary bloat (`0 B` diff)** across emitted ELF64, Mach-O, COFF, and Wasm32 binaries.
- **Zero Perf-Guard budget raises** and **zero `src/` edits by default** (all code in `lib/`, `tools/`, `tests/`, `bench/verify/`, `Makefile`, CI, `docs/`).
- **Zero external dependencies:** Pure `.aln` binaries + POSIX coreutils; optional `lean` prints `[SKIP]` unless `--require-lean` is set.
- **Size-ratchet & OSS hygiene:** `lib <= 2,000`, `tools <= 3,000`, functions `<= 150` LOC, `max-waivers 0`; zero local paths or private identifiers.

## 2. Deliverable 1: Incremental-Cache Differential Soundness Oracle

### 2.1 Explicit Scope and Covered Cache Surfaces

- **In-scope (Linux x86-64 and AArch64):**
  - `alien-link` XAO pipeline: `<stem>_<h>.xao2` (`XAO7`/`XAO8`, plus `XAO9` under `--otel` ), `XIF1` (`xif_<h>.xif` covering structs/ADTs/traits/impls/preds/`!T`/`abi-entry`/`&rest`), `XSG8` (`_sigs_v8*.bin`), `XPL2` (`_plan_v2*.bin` serial and parallel `>= 16` units / `>= 4 MiB` / `workers >= 2` ), macro caches (`.xpu`, `xmpq2` `.xmq`, `xmpq1` `.xmq`, `.xmp`, `xme_<h>.xme` ), and compiler fingerprint caches (`_compiler_*.bin`,
    `_compfp_*.fp` ).
  - `build/alien` CLI caches: `$ALIEN_MACRO_CACHE` Tier-1 (`mod_<sha>.aln`) and Tier-2 (`prog_<sha>.aln`/`skip_<sha>.aln`), `--mod-cache` L1 (`.mc1`), L2 (`.mc2` via `--out-obj`), L3 (`.mc3`), and `--auto-xao` / `--xao-cache <dir>` (explicit dir, default `.alien_xao_cache`, LF-CWD cached-bundle, and `brc == -2` whole-program fallback).
- **Out-of-scope (deferred):** macOS Mach-O, Windows COFF, `-g` debug caches, `--acr` runtime caches, `--fast` daemon, and `alien-run` script cache.

### 2.2 Per-Route Allowlisted Environment, Exact Argv, Generator, and Edit Alphabet

Implemented in `tools/scripts/alien_cache_oracle.aln` (`--seed`, `--cases`, `--case`, `--edits`, `--mode xao|macro|mod-cache|auto-xao`, `--replay`, `--exact`, `--best-effort`). Heavy sweeps run under `systemd-run --user --scope -p MemoryMax=4G`.

- **Clean allowlisted environment:** Every child runs under `env -i` with `PATH`, `HOME`, `XDG_CACHE_HOME`, `XDG_CONFIG_HOME`, `LC_ALL=C`, route cache env vars, optional `ALIEN_CACHE_TRACE`, and fanout caps (`ALIEN_MACRO_JOBS`, `ALIEN_POOL_MAX_WORKERS`).
- **Per-route argv & cold reference:** Cold builds run identical argv, CWD, flags, target, and exact project directory path (since XAO object IDs hash paths) against an empty cache dir (`rename` aside `.alien_xao_cache` for default `--auto-xao`). CLI modes also cross-check against `NO_CACHE=1` / `--no-macro-cache`.
- **Auto-XAO 4 witnessed branches:** (1) explicit `--xao-cache` (`auto_xao_direct`), (2) default `<entry_dir>/.alien_xao_cache`, (3) LF-containing CWD (`<case_tmp>/dir\nwrap`, `auto_xao_bundle`), (4) generic-in-separate-unit trigger (`brc == -2`, `auto_xao_fallback`).
- **Generated topologies & fixtures:** 3-6 module chains/diamonds/re-export facades/private `def-`/macros, plus a dedicated 18-module `>= 4.5 MiB` `--workers 2` parallel-`XPL2` threshold fixture.
- **Edit operators (`E0..E14`, curated steps annotated `expect_ok` or `expect_reject:<family>`):**
  - `E0` no-op rebuild (`xpl2_serial hit` / `xpl2_par hit`); `E1` body-only edit (changes `--call main` stdout while hitting `XIF1`/`XSG8`/`xao_obj`); `E2` type/refinement/uniqueness/borrow signature change; `E3` arity/`&rest`/visibility/export/manifest-order edit; `E4` struct/ADT/T15 layout change; `E5` trait/`impl`/constrained-template edit.
  - `E6` three macro-cache witnesses (removing active target `_plan_v2*.bin`): `E6a` (`.xpu` slice fast-path), `E6b` (`xmpq2` filtered memo calling cross-unit helper `h`), `E6c` (`xmpq1` full memo macro-generating `defmacro`).
  - `E7` effect/capability toggle (`!io`, `--caps none` ); `E8` module delete/rename/resurrect; `E9` cross-module definition move; `E10` deliberate error + exact revert (zero cache poisoning); `E11` flag/target toggle (`O1`/`-O2`/`--strict-types`/`--otel`/target); `E12` same-length edit with restored `mtime` (`touch -r`); `E13` `--lib-dir` edit or byte-different `--compiler` swap; `E14` cache corruption/truncation, eviction pressure,
    and 2-process concurrent warm build race.

### 2.3 Per-Route Outcome Classification, Soundness Oracles, and Versioned Replay

- **Status classification:** `rc < 0` (negative signal from `sys-exec`), `rc >= 128`, or timeout (`rc == 124`) -> `INFRA_ERROR` (immediate failure). Route adapters map normal outcomes to `OK`, `EXPECTED_REJECT:<family>`, or `CACHE_CORRUPT_REJECT`. Step 0 must be `OK`.
- **Oracle 1 (Accept/Reject Soundness):** `warm_class == cold_class` and `0` `INFRA_ERROR` on every step; curated steps also match expected class. On `E14` corruption, warm either self-heals to `OK` matching cold or returns `CACHE_CORRUPT_REJECT`; on `E14` eviction/concurrency, all participants return `OK` matching cold.
- **Oracle 2 (Artifact Byte-Identity):** `sha256(warm_out) == sha256(cold_out)` for every matched `OK` build.
- **Oracle 3 (Pinned-Argv Runtime Parity + Semantic-Change Control):** On host `x86-64-linux` ELF64 `OK` pairs, execute both via `<out_elf> --call main` under timeout, asserting identical exit code, non-empty identical stdout, and stderr. Semantic-change steps (`E1`, `E6a`, `E6b`) verify stdout strictly differs from step `i-1`.
- **Oracle 4 (Consumer Trace Proof + `.mc2` External Evidence):** Opt-in `ALIEN_CACHE_TRACE=<file>` hooks (`~38 LOC` in `tools/`, `0` I/O when unset) emit `<layer> hit|miss <key>` for `xpl2` /`xpl2_serial`/`xpl2_par`, `xif1`, `xsg8`, `xao_obj` (`XAO7`/`XAO8`/`XAO9`), `xpu` /`xmq_filt`/`xmq_full`/`xmp`/`xme`, `compfp`, `macro_t1` /`macro_t2`, `mc1` /`mc3`, and `auto_xao_*`. `.mc2` (read in `src/` ) is proven externally via cold vs
  warm `.mc2` file creation, `E14` tamper recovery, and identical `.o` output.
- **Cross-Mode Parity & Replay (`repro.json`):** Reports XAO vs whole-program parity separately. Every failure writes `repro_<seed>_c<case>_e<step>/repro.json` recording argv, env, stat tuples, `run_argv`, and trace log for `--replay --exact` (or `--best-effort --repeat <N>` for races).

## 3. Deliverable 2: Trust-Summary Sidecars (`<stem>.verdict.axioms` and `<stem>.verdict.tcb`)

### 3.1 CLI Contract, Raw-Flag Enforcement, Descriptor-Family Rejection + `REGONLY` Capture, and Consolidated Module

- **CLI flag `--verdict-out <stem>`:** Valid ONLY with `--verify` and `--verify-native` (including `--verify --native` / `--verify-native --verify`) over regular-file `--file <path>`. Rejected before staging on all other modes/early dispatch routes. Omitting `--verdict-out` keeps legacy behavior unchanged.
- **Descriptor-family rejection + non-blocking `REGONLY` capture:**
  1. Walk path components resolving intermediate/leaf symlinks (depth limit `40`) and reject `"-"`, `/dev/stdin`, `/dev/stdout`, `/dev/stderr`, `/dev/fd/*`, `/proc/<any>/fd/*`, `/proc/<any>/task/<any>/fd/*`, `/proc/self/fd/*`, `/proc/thread-self/fd/*`.
  2. Open atomically via `(fd-open path 384 0)` (`RDONLY|NONBLOCK|REGONLY`), proving `S_IFREG` without blocking on FIFOs/devices.
- **Raw CLI enforcement (`xac-verdict-check-raw-argv`):** Runs before alias normalization ONLY when `--verdict-out` is set. Accepts canonical raw spellings (`--file`, `--verify`, `--verify-native`, `--native`, `-O1`, `-O2`, `--strict-types`, `--opt`, `--opt-stats`, `--caps none`, `--lib-dir`, `--no-macro-cache`, `--json`, `--verdict-out`, `--target x86-64-linux|x86_64-linux`, `--compiler`, `--opt-bin`, `--lean-bin`,
  `--verify-bin` ); rejects legacy aliases (`--O1`, `--native-compiler`, etc.), output/non-verify flags, and duplicate/conflicting flags.
- **Single-capture read binding:** Disables macro/mod caches; opens `--file` and every transitive imported regular file once via `REGONLY`, reading from that FD via `fd-size`/`fd-pread` to compute `entry_source_sha256` and `imported_sources[].sha256`.
- **Layout classification (`tcb_closure_completeness`):**
  - `"canonical_layout"`: `tool_overrides == []`, Linux `x86-64-linux`, every Alien helper resolved strictly beside `dirname(realpath(/proc/self/exe))` and verified to be a static `PT_INTERP`-free `ET_EXEC` ELF64, and (on `"lean4"`) `(lean-bin, lean-shared-libs, lean-init-oleans)` digests match embedded `strace`-validated profiles in `lib/trust_verdict.aln` (synced with `bench/verify/tcb_profiles_v1.json`).
  - `"partial_override"` when `tool_overrides != []`; `"partial_unvalidated"` otherwise.
- **Consolidated module (`lib/trust_verdict.aln`):** Zero `(import ...)` dependencies; flat-concatenated into `CLI_MODULES` using `tv-` prefixes and imported by `tools/alien_cli/xa_cli_verdict.aln` via `(import trust_verdict :as tv)`.

### 3.2 Strictly Unique Canonical JSON (`alien-canonical-json/v1`), Resolver-Matched Grammars, and Schemas

- **Canonical wire format (`alien-canonical-json/v1`):** Unique byte representation + single trailing LF (`0x0A`). Keys match `^[a-z][a-z0-9_]*$` sorted strictly ascending (no duplicates). Strings are printable ASCII (`0x20..0x7E`) escaping only `"` and `\` (rejecting `\u`, `\/`, control chars). Integers match `^(0|-?[1-9][0-9]*)$` within IEEE-754 exact int range `[-9007199254740991, 9007199254740991]` (rejecting `-0`, `01`, `1.0`,
  `1e2` ). Zero insignificant whitespace; explicit `null` for nullable keys. `axioms_sidecar_sha256` hashes exact file bytes including trailing `0x0A`.
- **Resolver-matched grammars:** `*_sha256` is `^[0-9a-f]{64}$` (or `null` ); `lean_commit` is 40-hex or `null`; `lean_version` is semver or `null`; `theorems[].name` is `<Module>.<theorem>`; `imported_sources[].module` and `declared_modules[]` match the compiler's exact module-segment grammar (rejecting `ext.9`, `..`, `> 8` segments). Fixed `tcb[].id -> role` table: `alien-cli -> cli_driver`, `alien-compiler -> compiler`,
  `alien-lean -> lean_extractor`, `lean-bin -> lean_kernel_bin`, `lean-shared-libs -> lean_kernel_libs`, `lean-init-oleans -> lean_init_prelude`, `alien-opt -> optimizer`, `alien-opt-rules-lean -> opt_rules_source`, `alien-opt-rules-olean -> opt_rules_olean`, `alien-verify -> native_verifier`. Wave 1 rejects `"mode": "verify-compile"`.

#### `<stem>.verdict.axioms` (`alien-verdict-axioms/v1`)

- Core fields: `schema`, `verdict` (`"PASS"`), `mode` (`"verify" | "verify-native"`), `backend` (`"lean4" | "alien-verify"`), `opt_certified`, `entry_source_sha256`, `verified_snapshot_sha256`, `lean_version`, `lean_commit`, `allowed_axioms` (`["Classical.choice", "Quot.sound", "propext"]`), `axiom_summary`, `sorry_count` (`0`), `unexpected_axioms` (`[]`).
- `phases` (sorted by canonical rank `opt_rules < opt_cert < opt_equiv < opt < orig` ): `("verify", false)` -> `["orig"]`; `("verify", true)` -> `["opt_rules", "opt_cert", "opt", "orig"]`; `("verify-native", false)` -> `["orig"]`; `("verify-native", true)` -> `["opt_equiv", "opt", "orig"]`. Each phase records `snapshot_sha256`, `orig_snapshot_sha256`, `checker_input_sha256`, `purity_input_sha256`, `purity_compile_check_sha256`,
  `lean_generated_sha256`, `lean_checked_sha256`, `expected_theorems`, `reported_theorems`, `native_vcs`, `native_kernel_certs` (`0` on `opt_equiv` ), `native_equiv_certs` (`opt_equiv` only), `pruned_entry_defs`, and `pruned_imported_defs`.
- `theorems` (sorted by `(phase_rank, name, kind)`): `{ "phase", "name", "kind", "axioms" }` with `kind` in `"opt_rules" | "opt_cert" | "prelude" | "spec" | "law" | "user"`.

#### `<stem>.verdict.tcb` (`alien-verdict-tcb/v1`)

- Core fields: `schema`, `verdict` (`"PASS"`), `mode`, `opt_level`, `strict_types`, `target` (`"x86-64-linux"`), `scope` (`"no_declared_obligations" | "obligations_pruned" | "obligations_unpruned"`), `entry_source_sha256`, `verified_snapshot_sha256`, `verifier` (`backend`, `lean_commit`, `lean_version` ), `artifact` (`axioms_sidecar_sha256`, `binary_binding: "none"`, `kind: "source"`, `published: false`,
  `purity_compile_check_sha256`, `opt_purity_compile_check_sha256` ), `tcb_closure_completeness`, `tool_overrides`, `tv_scope: null`.
- `claims`: separates source declarations (`contracts`, `laws`, `user_theorems`) from instantiated proofs (`audited_theorems`, `spec_theorems`, `law_theorems`, `user_theorem_proofs`) plus `caps: "none"`, `pure: true`, `sorry_count: 0`, `unexpected_axioms: 0`, `opt_certified`, `opt_rewrites`, `native_vcs`, `native_kernel_certs`, `opt_equiv_certs`, `pruned_entry_defs`, `pruned_imported_defs`.
- `imported_sources`: sorted by `module` with `declared_modules`, `sha256`, and `pruned_defs`.
- `excluded_claims` : always includes `"compiler_backend_codegen"`, `"hardware_cpu_execution"`, `"host_os_kernel"`, `"posix_host_userland_env_sh_mktemp_chmod"`, `"system_libc_and_dynamic_loader"`, `"unpinned_alien_helper_identity"` (discharged live on disk only by Mode 3b); adds backend/mode-specific exclusions (`"extractor_proposition_semantic_translation"`, `"opt_cert_expr_ast_translation_binding"`,
  `"pruned_entry_unused_helpers"`, `"pruned_imported_library_helpers"`, `"non_runtime_generic_instantiation_completeness"`, `"override_tool_delegation_unhashed"`, `"unvalidated_toolchain_closure"` ).
- `tcb`: sorted `{ "id", "role", "sha256" }` (zero filesystem paths): `alien-cli`, `alien-compiler`, plus `alien-opt` (if `--opt`), `alien-lean`/`lean-bin`/`lean-shared-libs`/`lean-init-oleans` (`"verify"`), or `alien-verify` (`"verify-native"`). Shared libs and `Init` `.olean`/`.ir` closures are hashed as deterministic sorted manifest streams (`"F <relpath> <sha256>\n"` / `"L <relpath> <target>\n"`).

### 3.3 Verification Hardening, Safe Publication, Auditor, and Big-O Invariants

- **Hardened Lean execution & scanner:** Copy raw `alien_opt_rules.lean` once into private `0700` `<opt_dir>` (compiling unmodified `.olean` while auditing a separate normalized `opt_rules_audit.lean` ). Invoke vetted `realpath(<prefix>)/bin/lean` under `ulimit -f 32768` (`16 MiB` hard cap), `env -i ... LC_ALL=C`, `-j1`, and `-DwarningAsError=true`. Add `ofReduceBool`, `ofReduceNat`, `reduceBool`, `reduceNat`, and `trustCompiler`
  to `xac-lean-forbidden-tok-p`.
- **Inherited T15 soundness fix & exact obligation inventory:**
  - Fix `xal-t15-emit-methods` (`tools/lean/traits/xa_lean_record_traits.aln`, `+25 LOC`) so contracted trait `impl` methods inherit parent trait `requires`/`ensures`.
  - `xac-verify-prune-check` verifies `unpruned_obligation_ids == pruned_obligation_ids` across all four definition heads (`def`/`def-`/`defun`/`defun-local`), trait/impl methods, `law`/`bidi-law`, and `verify-theorem`.
  - `build/alien-lean --obligations-out <path>` emits structured rows `(kind, lean-thm-name, sorted-source-qual-ids, family, type-bindings)`. `lib/trust_verdict.aln` ports exact naming closures (`tv-lean-ident`, `tv-zenc`, `tv-t9c-ty-key`, `tv-t15-tkey`, `tv-t15-cs-vars`, `tv-air-ty-comp` ) to verify full rows by canonical structured identity (no `_` -splitting of mangled AIR names), cross-checking emitted AIR symbols for
    trait/impl and constrained generics and asserting exact 1-to-1 equality with Lean `#print axioms` reports.
  - Bounded `#print axioms` parser: strips prior `#print axioms`, appends one per expected theorem, parses in `O(B)` (`<= 16 MiB`, `<= 65,536` theorems, `<= 16` wrapped lines, `<= 4096 B` per line).
- **Linear `O(k)` lockstep optimizer cert check (`--verify --opt`):** Replace quadratic suffix search in `tools/opt/xa_opt_lean.aln` and `xa_cli_verify.aln` with an `O(1)` per-base `next-suffix` map. Walk `source.aln` and `opt_snap.aln` in lockstep (using `f64->bits` to catch `-0.0` vs `0.0`). In `--verify-native --opt`, capture `opt.aln` once via `REGONLY` into `opt_snap.aln`.
- **Two-file safe publication (`tools/alien_cli/xa_cli_verdict.aln`):** Preflight `(dev, ino)` disjointness against all consumed inputs; stage in `0700` `mktemp -d` under `dirname(<stem>)` with UID verification; write via `O_RDWR|O_CREAT|O_EXCL|O_NOFOLLOW` + looping `fd-pwrite` + `fd-fdatasync` + `chmod 0644`; rename `P_ax` first, then `P_tcb` second as commit marker. Zero files written on verification failure.
- **Auditor (`tools/scripts/verify_verdict_sidecars.aln`):** Implements Modes 1, 2, 3a, 3b plus `--schema-only`.
- **Big-O & memory bounds:** `O(B)` single-pass parser, `O(N log N)` bottom-up merge sort, `O(N)` `bytes-concat` serialization, streaming `fd-pread` + `bytes-sha256-compress`.

### 3.4 Deferred Translation Validation (`--verify-compile`) Integration (Wave 4)

`docs/designs/compiler/alien-tv-design.md` remains unmodified in Waves 1-3. Once TV Wave 2/3 lands, a follow-up amendment adds `"mode": "verify-compile"`, `tv_scope`, and `binary_binding` for `--verdict-out <stem>` with `--tv-emit-cert` (`tests/trust/verdict_tv_sidecar_test.aln`).

## 4. Deliverable 3: Expanded Planted-Fault Mutation Gates

### 4.1 Curated Witnessed Corpus + Exact Planned/Executed/Killed Accounting

Every mutation gate in Layers A, B, and C enforces `planned > 0 && executed == planned && killed == planned` (must-kill) and `accepted == planned` (positive twins), verifies exact first rejecting substage + semantic reason tag, and checks no-write-on-fail against both absent and preexisting `--verdict-out` paths.

### 4.2 Mutation Gate Matrix

- **Layer A (`tools/verify/`, `tests/trust/mutate_verify_gate.aln`):** Drives `build/alien-verify` + `build/alien --verify-native --verdict-out`. Must-kill buckets: `postcondition`, `precondition`, `div0_bounds`, `termination`, `purity`, `equiv_mismatch` (via `--opt-bin` wrapper). Must-accept twins: weakened `ensures`, strengthened `requires`, valid equivalence rewrite, and 0-contract `no_declared_obligations` fixture.
- **Layer B (`tools/lean/`, `tests/trust/mutate_lean_gate.aln`):** Drives real `lean` via `build/alien --verify --verdict-out`, `lib/trust_verdict.aln`, `verify_verdict_sidecars.aln`, and `bench/verify/run_verify.aln`.
  - Source-level Lean kernel mutants (`lean_kernel`) + naming-port parity checks (`tv-lean-ident`, `tv-zenc`, `tv-t9c-ty-key`, `tv-t15-tkey`, `tv-t15-cs-vars`, `tv-air-ty-comp`, `?`/`!`/`->` identifiers).
  - Pruner-boundary dropped-obligation check (`prune_check` / `prune_dropped_obligation`).
  - Proof-escape & scanner mutants via controlled `--lean-bin` wrapper: `sorry`, `admit`, custom axioms, `ofReduceBool`/`trustCompiler`, disallowed `set_option`/`macro`/`private theorem`, `-DwarningAsError=true`.
  - `#print axioms` parser (`tv-parse-axiom-transcript`) & `run_verify.aln` (`rv-lean-argv` `-j1` enforcement) mutants.
  - `--verify --opt` certificate mutants: missing `opt_<fn>_sound`, uncertified edit / `-0.0` vs `0.0` flip, `opt_cert_collision_mismatch`, `opt_cert_bad_namespace`, `opt_cert_sorry`.
  - Sidecar auditor tamper/grammar/descriptor/FIFO/symlink/raw-flag mutants: Mode 1 vs Mode 2 (tampered `tcb[]`) vs Mode 3a/3b (coordinated theorem deletion, mode mismatch, live post-emission helper or `alien_opt_rules.lean` drift).
  - Multi-size scaling tests (`N = 250, 1000, 4000`) verifying linear parser + `O(N log N)` serializer behavior. Honest `[SKIP]` when `lean` absent unless `--require-lean`.
- **Layer C (`tools/ir_verify/`, `tests/trust/mutate_ir_verify_gate.aln`):** Drives `build/alien-ir-verify` over live compiler-emitted dumps: AIR-L SSA/Rule P1 (`--air-file`), x86-64 MIR GC-frame/`nslots`/ABI policy, AArch64 MIR (`--arch aarch64`), constant-time taint (`--ct-check`, secret-dependent branch/`idiv`), linked ELF64 + MIR image binding (`--image`), and closed packed ELF binding (`--verify-elf-mir`).

### 4.3 Unified Runner, Complete Fanout Caps, Isolated Parallel-`XPL2` Phase, Hygiene Enforcement, and CI Wiring

- **Unified Runner (`tests/trust/run_trust_gates.aln`):** Runs `verdict-sidecars`, `cache-oracle` (with the 18-module `>= 4.5 MiB` `--workers 2` parallel-`XPL2` fixture in an isolated `--jobs 1` barrier phase), `mutate-verify`, `mutate-lean`, and `mutate-ir-verify`.
- **Fanout caps:** Enforces `ALIEN_MACRO_JOBS`, `ALIEN_POOL_MAX_WORKERS`, `ALIEN_VERIFY_TIMEOUT_SECS`, and `ALIEN_VERIFY_LEAN_JOBS=1` (`-j1` across CLI, Mode 3 replay, and `run_verify.aln` via `rv-lean-argv`), sampling `/proc/<pid>/status` threads (`sampled_peak_procs <= 4*max(N,2)+4`, `sampled_peak_threads <= 6*max(N,2)+8`).
- **Tiers:** `--fast` (`<= 90 s` on 4 cores: 12 cache-oracle cases + isolated `XPL2` fixture + full sidecar & mutation matrices) and `--full` (`>= 200` multi-seed cases under `MemoryMax=4G`), plus `--no-lean` / `--require-lean`.
- **Makefile, hygiene, docs & CI:** Add `test-trust-gates`, `test-trust-gates-fast` (wired into `check:` and `multi-target.yml`), and `test-trust-gates-lean` (wired into `verify:` and Lean CI). Register `tests/trust/` in `check-test-hygiene.aln`, `tools/xa_run_tests.aln`, `docs/cli-and-tooling.md`, and `docs/verification-and-security.md`.

## 5. Module Layout, LOC Headroom, and File-Sync Plan

- **Existing files (strictly within `tools/size_ratchet.sexp` `3,000 LOC` / `150 LOC/fn` / `0` waivers):**
  - `tools/alien_cli/xa_cli_core.aln` (`+8 LOC` -> `2,963`), `xa_cli_verify.aln` (`+185 LOC`), `xa_cli_compile_b.aln` (`+15 LOC`), `xa_cli_bundle.aln` (`+35 LOC`), `tools/xa_cli.aln` (`+10 LOC`).
  - `tools/xao_linker/xa_xao_build*.aln` & `xa_xao_interfaces.aln` (`+24 LOC` total for `ALIEN_CACHE_TRACE`).
  - `tools/lean/{typed/xa_lean_contracts,boxed/xa_lean_pipeline,traits/xa_lean_record_traits}.aln` & `tools/xa_lean.aln` (`+73 LOC` for `--obligations-out` and `xal-t15-emit-methods`).
  - `tools/opt/xa_opt_lean.aln` (`+15 LOC` for `O(1)` suffix map); `bench/verify/run_verify.aln` (`+20 LOC` for `rv-lean-argv`).
- **New modules:** `bench/verify/tcb_profiles_v1.json`, `lib/trust_verdict.aln` (`<= 1,760 LOC`, zero imports), `tools/alien_cli/xa_cli_verdict.aln` (`<= 920 LOC`), `tools/scripts/verify_verdict_sidecars.aln` (`<= 580 LOC`), `tools/scripts/alien_cache_oracle.aln` (`<= 1,800 LOC`), and `tests/trust/{run_trust_gates,cache_oracle_test,verdict_sidecar_test,mutate_verify_gate,mutate_lean_gate,mutate_ir_verify_gate}.aln`.
- **Sync lists:** Update `Makefile` `CLI_MODULES`, `tests/alien_s/run_alien_s_num_selftest.aln`, `tests/multi_target/lib_objects/elf_stream_and_acr_android_r16_test.aln`, `tools/scripts/check-test-hygiene.aln`, `tools/xa_run_tests.aln`, `tools/xa_run_tests_lib.aln`, and CI workflow files.

## 6. Implementation Waves and Verification Gates

- **Wave 1 (Sidecar Library, T15 Fix, `--obligations-out`, CLI `--verdict-out`, Auditor):** Implement `lib/trust_verdict.aln`, `tcb_profiles_v1.json`, `xal-t15-emit-methods`, `--obligations-out`, `O(1)` opt suffix map, `rv-lean-argv`, `xa_cli_verdict.aln`, and `verify_verdict_sidecars.aln`.
  - Gates: Byte-identical reruns across all 4 verify modes; golden canonical JSON positive/negative vectors; naming-port parity; **Lean Consumed-Read Closure Gate** (`strace -f` proving every readable regular-file open under `<prefix>` / `<orig_dir>` / `<opt_dir>` is covered by hashed TCB or phase inputs); **Whole-Pipeline `execve` & Native Staged-Read Gate**; Mode 2 vs Mode 3a/3b tamper/drift checks; scaling benchmarks (`N = 250, 1000,
    4000`).
- **Wave 2 (Cache Soundness Oracle):** Implement `ALIEN_CACHE_TRACE`, `ALIEN_MACRO_JOBS`, `alien_cache_oracle.aln`, and `cache_oracle_test.aln`.
  - Gates: `--full` (`>= 200` multi-edit cases under `MemoryMax=4G`) covering `xao` (consumer-traced `xpl2`/`xpl2_serial`/`xpl2_par`, `XIF1`, `XSG8`, `E6a..E6c`, `XAO7..XAO9`), `macro`, `mod-cache`, and `auto-xao`.
- **Wave 3 (Mutation Gates, Hygiene, CI, Audits):** Implement Layers A/B/C mutation gates, `run_trust_gates.aln`, `Makefile`/`check-test-hygiene`/CI/docs updates.
  - Gates: 100% must-kill and positive-twin pass rates; Phase 0 size lint (`max-waivers 0`); `check-test-hygiene`; `check-perf-guard` (`0` FAIL, `0 B` emitted user-binary diff, `0` budget raises); unanimous 3-LLM adversarial audit (`3/3 APPROVE 0C/0H/0M`).
- **Deferred Wave 4 (Post-TV Amendment):** Enable `--verdict-out` on `--verify-compile` with `tv_scope` once `alien-tv-design.md` Wave 2/3 lands.
