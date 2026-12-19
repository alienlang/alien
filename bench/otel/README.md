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

- **W1 (Compile-time disabled, 50M ops):** Alien `#1` at `1.79 ns/op` (`0 B` stripped binary delta, `258.6M` insns), `1.14x` faster than C++ (`2.04 ns/op`, `363.2M` insns) and `1.15x` faster than Go (`2.05 ns/op`, `361.7M` insns).
- **W2a (SDK disabled, 10M spans):** Alien tied `#1` with C++ at `1.42 ns/span`, `2.32x` faster than Go (`3.29 ns/span`).
- **W2b (AlwaysOff + full W3C propagation, 10M spans):** Alien `#1` at `7.27 ns/span` (`0.00 B/span` heap) vs C++ `7.40 ns/span` (`0.00 B/span`) and Go `7.79 ns/span` (`0.00 B/span`).
- **W3a-1T (1M spans, 5/5 lossless):** Alien `382.25 ns/sp` (`2.62 M/s`, `1.63x` faster than Go `623.32 ns/sp`) vs C++ `353.47 ns/sp` (`2.83 M/s`) (WIP).
- **W3a-8T (8 concurrent non-blocking producers + 1 consumer, `<= 16 MiB` ring):** `INVALID` across all three languages under unthrottled drop-on-full saturation: Alien `1/5` valid (median `977,763` drained, `22,237` dropped), Go `0/5` valid (median `976,116` drained, `23,884` dropped), C++ `0/5` valid (median `350,299` drained, `649,701` dropped) (WIP).
- **W3b-sat (Saturation drop-on-full, 1M spans):** Alien `#1` at `76.83 ns/sp`, `1.17x` faster than C++ (`89.92 ns/sp`) and `2.24x` faster than Go (`171.78 ns/sp`).
- **W4 (4-fixture W3C round-trip, 1M iters):** Alien `323.13 ns/op` (`3.09 M/s`) vs Go `296.23 ns/op` (`3.38 M/s`) and C++ `187.51 ns/op` (`5.33 M/s`) (WIP; PMU/disassembly breakdown below).
- **W5 (OTLP/Protobuf v1.3.2, `115,923 B`, byte-identical SHA-256):** Alien `64.50 us/b` (`7.94 M spans/s`, trailing Go `64.03 us/b` / `8.00 M/s` by `0.7%`) vs single-buffer C++ `25.66 us/b` (`19.95 M/s`) (WIP; separate `perf stat` profile breakdown below).
- **W6 (HTTP/1.1 + W3C + nonempty `tracestate`, 40k reqs/trial; loopback runs carry multi-percent run-to-run variance):**
  - **Compile-off (`--no-otel`):** Alien `#1` throughput (`443,039 req/s`, `1.16x` faster than C++ `382,757 req/s`, `2.10x` faster than Go `211,317 req/s`) and `#1` `p99` (`68.01 us` vs C++ `71.86 us` and Go `279.08 us`); C++ leads `p50` (`29.43 us` vs Alien `31.77 us` and Go `62.26 us`) (latency WIP).
  - **1% `TraceIdRatioBased`:** Alien `389,028 req/s` (`+12.19%` delta vs `--no-otel`, `1.83x` faster than Go `212,730 req/s`, `p50 = 35.87 us`, `p99 = 74.51 us`) vs C++ `417,135 req/s` (`-8.98%` noise-shifted delta vs `--no-otel`, `p50 = 31.39 us`, `p99 = 68.84 us`) (WIP).
  - **100% `AlwaysOn`:** Alien `#1` throughput (`407,175 req/s`, `1.20x` faster than C++ `339,145 req/s`, `1.97x` faster than Go `206,211 req/s`) and `#1` `p99` (`74.93 us` vs C++ `80.78 us` and Go `209.35 us`); C++ leads `p50` (`32.54 us` vs Alien `36.26 us` and Go `67.46 us`) (latency WIP).
- **W7a (100k detached actors, 5/5 valid, `0` OOM drops):** Alien `472.67 MiB` (`4.83 KiB/actor`, `10,496.09 ns/wake`) vs Go `279.80 MiB` (`2.79 KiB/actor`, `346.30 ns/wake`) and single-threaded C++20 stackless coroutines `16.40 MiB` (`0.13 KiB/coro`, `3.94 ns/wake`) (WIP).
- **W7b (10k open recording spans, 5/5 valid, `10,000/10,000` recorded, `0` drops):** Alien `694.53 ns/resume` (`1.50x` faster than Go `1,040.89 ns/resume`) at `219.54 MiB` RSS vs Go `34.58 MiB` RSS and single-threaded C++20 stackless coroutines `12.22 MiB` RSS / `48.60 ns/resume` (WIP).

## Measured Disassembly & PMU Gap Breakdown (Separate `perf stat` Profile Runs, W4 & W5 Active WIP)

The instruction counts and per-component estimates below come from a separate pinned `perf stat` profiling capture (not stored in `results.json`), where W4 measured `267.7 ns/op` Alien vs `152.0 ns/op` C++ (vs `323.13` / `187.51 ns/op` in the latest `results.json` due to host frequency and scheduler variance) and W5 measured `62-65 us/b` Alien vs `24-27 us/b` C++ (matching `results.json`'s `64.50` / `25.66 us/b`).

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
