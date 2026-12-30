# Alien OpenTelemetry & Zero-Cost Compile-Time Tracing Design

Status: Approved (v15 final; Round 15 closure: independent reviewer & independent reviewer `APPROVE` `0C/0H/0M/0L`; independent-reviewer Sol remaining items `S15-1..S15-3` folded under `docs/design-review.md`).

---

## 1. Motivation & Design Goals

Defines two composable OpenTelemetry layers integrated with Alien's capability system, AIR/MIR pipeline, and opt-in `lib/` pillars across x86-64, AArch64, Apple/Android, and Wasm32:

- **Layer A (Compiler-Integrated Zero-Cost Telemetry):** Adds `!trace` capability (bit 10 = `1024`, unified 11-bit `xa-cap-all-mask = 2047` ), `--otel` / `--no-otel` (default) flags, **30 self-contained compiler-known forms** returning native `(cons t val)` / `(cons nil "err-code")` pairs (zero `lib/otel/` or `lib/result.aln` dependency), transitive AST metadata purity (`xa-otel-meta-pure-p`, `O(V + E)` COMDAT-selected XAO
  `CAP_SOURCE_DEP` ), **0 new AIR opcodes**, callee-derived AIR capability + CFG LIFO scope-token stack verification, pointer-free 192 B `OtelFrame` / 128 B `RawSpanRecord` / `OTEL_RAW_V1` payloads, and wait-free per-thread SPSC shards.
- **Layer B (Opt-In Pure-`.aln` OTLP Pillar `lib/otel/`):** Pure `--caps none` Wasm32-safe cores (`context`, `sampler`, `proto_wire`, `proto_json`, `metrics`, `core`), effect-polymorphic SDK (`sdk.aln`), env config (`env.aln`), transports (`export_{http,unix,grpc}.aln`), and per-pillar adapters (`adapt_{web,db,dw}.aln`), consolidating `lib/web/otel.aln` onto `lib/otel/context.aln`.

---

## 2. Non-Goals & Scope Boundaries

- Does not replace the `--trace <fn>` stderr debugger.
- Preserves pure-by-default semantics: `--caps none` and pure `par-let`/`pmap` workers cannot invoke `!trace`.
- Zero wire-format mutation of raw actor `(send pid msg)` (preserving 54.25 ns/hop ACR ping-pong); explicit `(otel-spawn-child ...)` and `OtelEnvelope` propagate context.
- Zero external C/C++/Rust SDK dependencies (pure `.aln` + Alien-S v2 runtime leaves in `src/air/rt/xa_air_rt_w1_otel.aln`).

---

## 3. Layer A: Capability System, Syntax & Zero-Cost Elision Semantics

- **`!trace` capability (bit 10 = `1024`) & 11-bit namespace:** Single `xa-cap-all-mask = 2047` replaces hardcoded `1023`/`66559` across compiler, XAO linker (`67583`), and native tools (`xa_eval_caps.aln` keeps `1791 = 2047 & ~256` excluding `!dyn`). Under `--no-otel`, `!trace` is allowed on all 12 targets; under `--otel`, freestanding (`*-none`) and `compact-tc`/`mcu-nogc`/`--wasm-embedded` fail closed.
- **Soundness & least-privilege authority split:**
  - `--caps` checking is build-flag invariant (`--caps none`, `--pure`, `--verify`/`--lean` reject `!trace`).
  - `!trace` authorizes emit-only producer/context forms (2-11); all 18 provider/lifecycle/op-guard/maintenance forms (12-29) require `(!trace !io)` (Wasm32-compatible, no `!actors`); `otel-after-fork` (30) requires `(!trace !io !exec)` (plus `--otel --lib` C export `<pfx>alien_otel_after_fork()`).
  - Stable disjoint tagged owner identity `exec_id` (odd `cur_act | 1` for ACR actors, even `exec_tc` for OS threads); non-wrapping 64-bit `rt_otel_drain_state` (`owned | busy | gen`, `GEN_TERMINAL = 2^62 - 1`); synchronous crash/exit revocation in `rt_acr_actor_finish`/`reap_actor`/`rt_lib_tc_destroy`.
  - Scoped `(otel-with-sync-op (op-tok cap) body...)` binds unforgeable non-escaping nominal `OtelSyncOpTok` (independent `TC+77368` sync depth), blocking all public mutating provider primitives during active sync ops.
  - Callee-derived `xa-air-rt-required-cap` on `call.rt`/`tailcall.rt`; CFG LIFO scope-token stack verifier `(SPAN|CTX|SYNC_OP, tok_reg, committed_p)` with immutable `h.catch.enter` checkpoints (`feat-mask & 225`); guest sandbox predicate `sb != 1 && sb != 2` (trusted `no-tc` teardown leaves unreachable from unprivileged AIR).
- **30-form surface & transitive metadata purity:**
  - Builtin values: 26 B raw `str` `OtelCtx`, pure `otel-kv-*` `OtelAttr` tuples (depth `<= 8`, nodes `<= 256`, `<= 4096 B`), address-free `OTEL_RAW_V1` `RawSpanBin`, opaque `OtelDrainCap`.
  - `xa-otel-meta-pure-p` checks metadata operands of forms 2-11 unconditionally (even under `--no-otel` / `--caps all`), backed by sparse `O(V + E)` XAO `CAP_SOURCE_DEP` memoized link-time purity verification.
  - Frozen single-word zero-tear `rt_otel_sampler_word` (`otel-set-sampler-cfg`).
  - Forms: (1) `otel-enabled-p`; (2-11) `with-span`, `with-span-kind`, `trace-event`, `trace-attr`, `trace-link`, `otel-span-set-status`, `otel-ctx-{get,tracestate,baggage}`, `otel-with-ctx`; (12-24) `otel-{claim,release}-drain-cap`, `otel-set-sampler-cfg`, `otel-ring-drain`, `otel-provider-{activate,begin-shutdown,finish-shutdown}`, `otel-flush-fence-{begin,check}`, `otel-with-sync-op`,
    `otel-{ring-drain,ack-export,finish-shutdown}-op`; (25-29) `otel-stats-snapshot`, `otel-refresh-clock-offset`, `otel-seed-prng`, `otel-allow-degraded-prng`, `otel-incarnation-status`; (30) `otel-after-fork`.
- **4-pipeline zero-cost erasure & shared-RT handshake:** `cflags` slot 12 (`otel-p`) preserved across all writers and cache keys; `--emit-lib-rt` pins `rt_lib_abi_v1_otel_{on,off}` preventing mismatched links. Fast AST skip when `has-otel-forms-p = nil`; Step A un-erased validation + `CAP_SOURCE_DEP` -> Step B `--no-otel` erasure (preserving pure `otel-kv-*` and left-to-right operand eval on forms 12-29) -> Step C fresh codegen
  analysis yielding `0 B` / `0` insn / `0 rt_otel_*` delta.

---

## 4. Runtime Layout, Pointer-Free Frame/Record Payloads, Unwind Safety, ACR Concurrency & SPSC Shards (`--otel`)

- **Collision-free TC (`TC+77312..+77375`, 64 B, 0 GC roots) & off-GC slab extents:** `otel-tid-{hi,lo}`, `otel-span-id`, `otel-ctx-meta`, `otel-state-ptr`, `otel-depth`, `otel-thread-shard`, `otel-sync-depth`. `OtelScopeState` cells (`2 KiB`, `32` per 64 KiB extent, `xoshiro256**` PRNG, `real_depth 0..64`, `8->64` frames, lazy 16 KiB scratch & 4 KiB prop stack) recycle via free-list and unmap whole extents only at quiescent
  teardown. Exact 192 B pointer-free `OtelFrame` (4 inline scalar attrs, zero raw pointers).
- **Step-by-step LIFO unwind safety (`rt_otel_unwind_to_depth`):** Hole-free contiguous `real_depth` unwind discharging `active_spans` along exactly 1 of 3 mutually exclusive paths (A: published committed -> `store.rel(tail)` then dec; B: full/unsharded drop then dec; C: aborted `PROVISIONAL` then dec). Zero mutation to existing 32 B catch records; covered across `catch-return` /`return-val`, `hlbl`, `rt_b_xa_try`, discriminated
  Wasm32 (`rt_wasm_otel_act_serial` separating nested abandoned activations from top-level idle host exits), live/off-stack ACR reap, POSIX TLS destructor `rt_lib_tc_destroy`, and `--lib` /JIT unwinds; multi-value return staging preserved.
- **ACR work-stealing & parked sidecar:** Keeps `AcrActor` `256 B` and `rt_acr_tc_snapshot` `880 B`. Pins TC when `TC+77368 > 0 || TC+77360 != 0`; two-phase reserve/commit/cancel 64-stripe zero-tombstone sidecar hash table covering both compact and dense TC-detach paths.
- **Wait-free SPSC shards, `OTEL_RAW_V1` & lifecycle:**
  - `MAX_SHARDS = 1024` permanent BSS registry (`rt_otel_shard_{slots,gen,ready,stats}`), 4-step slot-first reverse-order admission with post-reservation `gen` check, wait-free Dekker handshake (`l.fence()` + `ready[i]`) with `p <= 1` stale guard and capped-batch re-arm, generation-advancing `rt_otel_reclaim_retired_shard` (`UNMAP_RETRY` on failed `munmap`), global `OTEL_BSP_MAX_QUEUE_SIZE` slot & 16-256 MiB memory caps.
  - Pointer-free 128 B `RawSpanRecord` -> frozen `OTEL_RAW_V1` (`80 B` `"OTR1"` header + span name + `inline_tlv` + `dyn_tlv`, TLV tags `0x02..0x06`, `val_tag` `0x01..0x07`, fail-closed non-zero `trace_id`/`span_id` checks, `2 MiB` drain cap).
  - ARM64-sound fenced consumer stats seqlock; status-returning OS clocks (Linux vDSO, Darwin/POSIX, Win64 QPC) with single-offset span+event conversion; alias-safe `otel-after-fork()` latching `rt_otel_fork_blocked = 1` first, checking quiescence, detaching all scope aliases before unmapping, and reseeding OS CSPRNG; single-epoch reclaim-first dual-cursor purge on `otel-provider-activate`; epoch-bound flush fences; idempotent shutdown
    with immutable BSS `rt_otel_proc_outcomes[64]`.

---

## 5. Layer B: Opt-In Pure-`.aln` OTLP Pillar (`lib/otel/`)

- **Modular layout (all `<= 2,000` LOC / `<= 150` LOC/fn):**
  - Pure `--caps none` Wasm32-safe cores: `context.aln` (W3C Trace Context/Baggage, 26 B codec), `sampler.aln` (50-bit `TraceIdRatioBased`, 5-arm `ParentBased`, `TailPolicy`), `proto_wire.aln` (zero `f64`/`sjson`, `OTEL_RAW_V1` -> OTLP v1.3.2 Protobuf over `lib/data/protobuf_wire.aln` + `otel-sanitize-utf8`), `proto_json.aln` (`lib/sjson.aln`), `metrics.aln` (Counter/UpDownCounter/Gauge/Histograms), `core.aln`.
  - Effect-polymorphic `sdk.aln` (`sink: (fn (str) (Result bool str) !e)`): `SyncTracerProvider(!e)` (Wasm32 pure host-pull staging or 64 KiB sub-batched 6-arg `extern-c` host import, native Unix/File), `ActorTracerProvider(!e)` (ACR `BatchSpanProcessor` with correlated proxy, incarnation-scoped `cfg_version`, and `rt_otel_proc_outcomes[64]` terminal status). Exact sync-op guard layering (`otel-set-sampler` outside, `otel-force-flush`
    inside, `begin-shutdown` before `otel-with-sync-op` ).
  - Env & transports: `env.aln` (`(!io !exec)`, percent-decoding ONLY on env vars, protocol-aware anti-smuggling header validation rejecting hop-by-hop & duplicate headers), `export_{http,unix,grpc}.aln`, `examples/otel/unix_relay.aln`, `adapt_{web,db,dw}.aln`.
  - Perf-Guard & manifest sync: tracks `size.lib.loc`, `size.src.loc`, `size.rt_templates.bytes`, `COMPILER_MODULES`, and `TMPL_SHARDS`.

---

## 6. Safety Argument & Formal Verification Plan (Lean 4.37.1)

- **Core safety invariants (`S1..S5`):** Pure-by-default & `O(V+E)` transitive purity (`S1`), zero-cost `-O1`/`-O2` elision fidelity (`S2`), hole-free `real_depth` LIFO unwind & Wasm32 recovery (`S3`), wait-free SPSC shards & fork recovery (`S4`), frozen `OTEL_RAW_V1` & header security (`S5`).
- **4 Init-only Lean 4.37.1 proof suites (`bench/verify/otel/`, `0 sorry`, `#print axioms`, `make verify-otel`):**
  - `OtelContextProofs.lean` (W1, extracted from `context.aln`): RFC rejection, `traceparent` round-trip, 8-bit `trace_flags`, baggage.
  - `OtelSamplerProofs.lean` (W1, extracted from `sampler.aln`): 50-bit threshold exactness, monotonicity, 5-arm `ParentBased`.
  - `OtelProtoProofs.lean` (W1, extracted from `proto_wire.aln`): `OTEL_RAW_V1` decoder bounds, `otel_flags_u32`, `otel-sanitize-utf8`.
  - `OtelRingModel.lean` (W2): abstract sequential model of SPSC shards, `UNMAP_RETRY`, `rt_otel_drain_state`, `otel-with-sync-op`, purge, flush fences, and `real_depth` unwind.

---

## 7. Benchmark Methodology & `#1` Perf Chase Plan

`bench/otel/` compares Alien against idiomatic release Rust (`opentelemetry_sdk` + `tracing` ), Go (`go.opentelemetry.io/otel`), and C++ (`opentelemetry-cpp`) across 7 workloads: (1) compile-time disabled (`0.0 ns`, `0 B` ), (2) SDK-disabled (`< 3 ns`) & sampled-out W3C (`< 12 ns`, `0` allocs), (3) lossless 1M sampled-in spans 1T/8T, (4) 1M W3C header round-trips, (5) 1,000 x 512 OTLP/Protobuf batch encode, (6) E2E HTTP/1.1 + 1%/100%
sampling (`< 2%` delta at 1%), and (7) 100k parked-actor memory & park/wake latency.

---

## 8. Sequenced Implementation Wave Plan

- **Wave 1:** 11-bit `!trace`, `--otel`/`--no-otel` `cflags` slot 12, shared-RT handshake, validation-only pre-erasure + `CAP_SOURCE_DEP` + `OtelSyncOpTok` + CFG scope verifier, pure `lib/otel/{context,sampler,proto_wire,proto_json,metrics,core}.aln`, 3 extracted Lean proofs, `0 B` `--no-otel` gate, `Stage-2 == Stage-3`.
- **Wave 2:** `src/air/rt/xa_air_rt_w1_otel.aln` (frames, slab extents, unwinds, Wasm32 recovery, ACR sidecar, wait-free SPSC shards, fork/purge/fence/shutdown) + `OtelRingModel.lean` + x86-64/AArch64/Wasm32 E2E tests.
- **Wave 3:** `lib/otel/{sdk,env,export_http,export_unix,adapt_*,otel}.aln`, Wasm 64 KiB sub-batched sink, `make test-otel` wiring.
- **Wave 4:** `lib/otel/export_grpc.aln`, 7-workload `#1` benchmark chase, `docs/otel.md`, unanimous 3-LLM code audit.

---

## 9. Deferrals & Integration Tests

Non-core integration tests settled in implementation waves: Darwin/Windows clock resolution calibration (`tests/otel/clock_pal_test.aln`) and optional live upstream `otelcol` smoke test (`[SKIP]` when absent).

---

## 10. Design Review Record & Round 15 Approval Decision

Converged across 15 independent 3-way adversarial review rounds (`independent-reviewer`, `independent-reviewer`, `independent-reviewer`) into approved v15 final, with Round 15 fixes (`S15-1` idempotent `begin-shutdown` resume, `S15-2` full post-reservation gen check & complete Step 3 active-shard sweep, `S15-3` `OtelRingModel.lean` coverage) folded into Sections 3-8.
