# Alien OpenTelemetry 7-Workload Benchmark Suite (`bench/otel/`)

Measures Alien's Layer A (`--otel` / `--no-otel` + `--acr --otel`) and Layer B (`lib/otel/`) OpenTelemetry stack against matched idiomatic C++20 (`g++ -O3 -march=native -pthread -std=c++20`), Go (`go build`), and optional Rust (`rustc -O`, reported as `[SKIP] rust: rustc not found` when absent) baselines on pinned physical cores.

## Workloads & Fairness Guarantees

- **W1 (Compile-Time Disabled):** 50M loop iterations comparing Alien `--no-otel` vs uninstrumented Alien, C++ `#ifdef OTEL_DISABLED` vs uninstrumented C++, and Go `-tags otel_disabled` (dead-code-eliminated const guard) vs uninstrumented Go. Records median ns/op, PMU hardware instructions via `perf stat` (reported as `"skipped"` if unavailable), fail-closed stripped binary-size byte delta (asserting `0 B` delta for Alien), and cross-language LCG checksum equality.
- **W2 (SDK-Disabled & Sampled-Out With Full W3C Propagation):**
  - **2a (SDK disabled, no active provider):** 10M spans, median ns/span.
  - **2b (Active provider, AlwaysOff sampler, full W3C context propagation):** 10M spans starting from the same parsed W3C `traceparent`, `tracestate`, and `baggage` across all three languages, measuring median ns/span and cumulative heap bytes allocated per span (pinned `ALIEN_GC_STATS=1` delta for Alien, global `operator new` / `operator new[]` atomic counter for C++, `runtime.MemStats.TotalAlloc` for Go).
- **W3 (Lossless 1M Sampled-In Spans, 1T & 8T + Saturation Drop-on-Full):**
  - **3a-1T & 3a-8T:** 1 or 8 free-running non-blocking producers + 1 free-running continuous consumer draining 1M spans into owned `OTEL_RAW_V1` batches under an equal `<= 16 MiB` total ring byte budget (`65,536` slots at 192 B/slot for C++ and Go; 16 MiB cap for Alien), with matching non-blocking drop-on-full semantics (no producer ring-full spin-wait). Every trial in `runs` is checked (`valid_trials` / `total_trials`); `valid: true` requires all trials to satisfy `drained == target` and `dropped == 0`.
  - **3b-sat:** Producer hot-path saturation drop-on-full throughput under a pre-filled ring (1M spans).
- **W4 (W3C `traceparent` + `tracestate` + `baggage` Round-Trip):** 1M iterations cycling across 4 fixtures (2 canonical + 2 non-canonical with OWS, duplicate baggage keys, `%20` percent-escapes, and `;properties`) using `lib/otel/context.aln` vs matched stack-allocated C++20 and Go. Verifies cross-language equality on both a pre-loop full-byte FNV-1a digest across all 4 formatted fixtures (`fixtures_fnv1a`) and a per-iteration length + boundary-byte mix checksum (`checksum`). Note: Alien validates headers on both `otel-bundle-parse` and `otel-bundle-format` to prevent untyped tagged-vector header-injection bypasses.
- **W5 (OTLP/Protobuf v1.3.2 Batch Encode):** `1,000 x 512` spans pure wire encode using `lib/otel/proto_wire.aln` (`otel-pb-encode-trace-request`) vs single-buffer flat C++20 and Go. Verifies exact wire parity via full byte-for-byte `cmp -s` and SHA-256 on the dumped 512-span batch output plus `batch_bytes` and `fnv1a_32` (`wire_byte_identical: true` only when at least one rival ran and matched). Note: Alien additionally performs full RFC 3629 UTF-8 validation and last-wins duplicate-key detection on every span and attribute.
- **W6 (End-to-End HTTP/1.1 + W3C Propagation):** Loopback HTTP/1.1 keep-alive server with explicit `GET /bench` (including `/bench?...`) routing (404 otherwise), `traceparent` + nonempty `tracestate` extraction, and the exact same 3 HTTP span attributes (`http.request.method`, `url.path`, `http.response.status_code`) encoded with matching `OTEL_RAW_V1` type tags (`0x04` string, `0x01` i64) across Alien, C++, and Go (40,000 requests per trial across 16 clients via shared `w6_loadgen`, pinned to disjoint server and loadgen core ranges) at compile-off, 1% `TraceIdRatioBased`, and 100% `AlwaysOn`.
- **W7 (Parked-Actor Memory & Park/Wake Latency):**
  - **7a:** 100,000 parked contexts (`ALIEN_ACR_TC_CACHE=64`, ID-only `OtelCtx`); requires all trials to pass (`ok_ctx == actors` and `scope_oom_drops == 0`).
  - **7b:** 10,000 simultaneous open recording spans; requires all trials to record all 10,000 spans (`valid_trials == total_trials`), otherwise marked `valid: false` (`INVALID`).
  - **Concurrency Primitive Differences:** Alien runs full preemptive ACR green actors with mailboxes and GC heaps, Go runs growable-stack goroutines communicating over a channel, and C++20 runs single-threaded stackless coroutines resumed directly via `coroutine_handle::resume()` (a lower bound on coroutine frame footprint, not a full actor scheduler).

## Current Status (`bench/otel/results.json`, Median of 5 Runs)

- **W1 (50M ops):** Alien `#1` at `1.78 ns/op` (`0 B` delta, `258.7M` insns) vs C++ `2.04 ns/op` (`363.2M` insns) and Go `2.05 ns/op` (`361.8M` insns).
- **W6 (HTTP/1.1 + W3C + nonempty `tracestate`, 40k reqs/trial):** Alien `#1` across all three modes: `off = 477,911 req/s` (`p99 = 66.45 us`), `1% = 405,983 req/s`, `100% = 387,825 req/s` vs C++ (`343,052` / `321,493` / `380,963 req/s`) and Go (`215,242` / `218,814` / `205,618 req/s`).
- **W3a-1T (1M spans, 5/5 lossless):** Alien `500.52 ns/sp` (beats Go `623.96 ns/sp`) vs C++ `358.26 ns/sp` (Active WIP).
- **W4 (4-fixture W3C round-trip):** Alien `267.65 ns/op` (`3.74 M/s`, beats Go `277.17 ns/op`) vs C++ `151.95 ns/op` (Active WIP; PMU/disassembly breakdown below).
- **W5 (OTLP/Protobuf v1.3.2, `115,923 B`, byte-identical SHA-256):** Alien `64.80 us/b` (`7.90 M spans/s`) vs Go `64.11 us/b` and single-buffer C++ `26.86 us/b` (Active WIP; PMU/disassembly breakdown below).
- **W2a / W2b / W3a-8T (`INVALID` across all 3 under non-blocking drop-on-full) / W3b-sat / W7a / W7b (`INVALID`):** Active WIP pending runtime (`src/xa_air_rt_w1_otel.aln`) optimizations and shard/extent-cap fixes.

## Measured Disassembly & PMU Gap Breakdown (W4 & W5 Active WIP)

- **W5 (`1,266.5M` Alien insns / `62-65 us/b` at `6.6 IPC` vs `400.7M` C++ insns / `24-27 us/b`):**
  - **Spec contract delta (`+185.8M` insns / `+6.0 us/b` measured in C++):** C++ and Go omit RFC 3629 UTF-8 validation and last-wins duplicate-key dedup; adding 64-bit SWAR ASCII + 64-bit length-mask dedup to C++ raises C++ from `400.7M` to `586.5M` insns (`26.6 -> 32.6 us/b`).
  - **Remaining compiler/AIR optimization gaps (`~500M` insns, actionable in follow-up `src/` passes):**
    - Repeated runtime struct/ADT tag checks on typed `(vec OtelRawSpan)`, `(vec OtelAttr)`, `OtelSpanRec`, `OtelAttr`, `OtelVal`, and `OtelU64` (`~250` insns/span).
    - `xa-air-opt-pwf` nursery-writable proof invalidation across `rt_fbip_strbuf_push_str`, forcing an 11-instruction TLS nursery check before the next inline `strbuf-push-u32!` (`~44` insns/span).
    - Out-of-line `def-` leaf helpers (`pb-write-str-attr`, `pb-write-i64-attr`, `pb-fast-attrs-size`, `pb-write-fast-attrs-sb`) required because ADT `match` arms drop static `str`/`OtelU64` types (`~180` insns/span).
    - Per-load bounds checks in `ascii-u56-ok-p` (`bytes-u56-at`, `~160` insns/span) and lack of an inline `strbuf` length-backpatch primitive (requiring a 2-pass `pb-fast-attrs-size` + strictly `<= 48 KiB` chunk join; `!u8-vec` backpatching measured slower at `78-86 us/b` due to 7-instruction per-store bounds checks and `u8-vec-make` zero-fill).
  - **Measured representation & GC allocation cost:** 2-limb `OtelU64` structs for unsigned 64-bit nanosecond timestamps under 61-bit signed fixnums, plus immutable GC string allocation (`234 MB` / `112` minor GCs over 1,000 batches).
- **W4 (`5,285.5M` Alien insns / `267.7 ns/op` at `6.6 IPC` vs `2,889.9M` C++ insns / `152.0 ns/op`):**
  - **Security contract delta (`~1,350` insns/iter, `~65 ns/op`):** Alien's `otel-bundle-format` always re-validates `tracestate` and `baggage` so untyped tagged-vector forgery cannot bypass header-injection checks (no `verified` bypass), whereas C++ `cmd_w4` validates `tracestate`/`baggage` once during parse and formats `traceparent` directly.
  - **Remaining compiler/AIR optimization gaps (`~650` insns/iter, `~30 ns/op`):** AIR emits a 28-instruction BCE pre-header on each call to single-tail-call scanners (`ts-fast-scan-{key,val}`, `bag-fast-scan-{key,val-plain}`), invoked 24-30 times per round-trip across parse + format.
  - **Measured immutable GC allocation cost (`~400` insns/iter, `~17 ns/op`):** `304.6 B/iter` (`290` minor GCs per 1M iters for 26 B `OtelCtx`, 55 B `traceparent`, `OtelPropBundle`, `Result::Ok`, pairs, and normalized strings) vs C++ reusing mutable `std::array`/`std::string` buffers (`0` heap allocs).

## Running

- Full 7-workload suite (median of 5 runs, writes `bench/otel/results.json`):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --out-json bench/otel/results.json`
- Fast targeted reruns during optimization (does not overwrite `bench/otel/results.json` unless `--out-json` is passed):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --only W4,W5 --runs 5`
- Override CPU pinning explicitly (`--cores LO-HI` auto-splits into disjoint server and client halves for W6, or pass `--srv-cores` and `--cli-cores`):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --cores 176-191 --out-json bench/otel/results.json`
