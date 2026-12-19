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
- **W2a (SDK disabled, 10M spans):** Alien `#1` at `1.88 ns/span`, `1.23x` faster than C++ (`2.31 ns/span`) and `3.02x` faster than Go (`5.68 ns/span`).
- **W2b (AlwaysOff + full W3C propagation, 10M spans):** Alien `#1` at `6.84 ns/span` (`0.00 B/span` heap) vs C++ `7.43 ns/span` (`0.00 B/span`) and Go `7.81 ns/span` (`0.00 B/span`).
- **W3a-1T (1M spans, 5/5 lossless):** Alien `#1` at `250.00 ns/sp` (`4.00 M/s`), `1.39x` faster than C++ (`347.71 ns/sp`, `2.88 M/s`) and `2.44x` faster than Go (`609.99 ns/sp`, `1.64 M/s`).
- **W3a-8T (8 concurrent non-blocking producers + 1 consumer, `<= 16 MiB` ring):** `INVALID` across all three languages under unthrottled drop-on-full saturation: Alien `2/5` valid (median-elapsed trial `1,000,000` drained, `0` dropped), Go `0/5` valid (median `987,817` drained, `12,183` dropped), C++ `0/5` valid (median `337,760` drained, `662,240` dropped) (WIP).
- **W3b-sat (Saturation drop-on-full, 1M spans):** Alien `#1` at `76.45 ns/sp`, `1.15x` faster than C++ (`87.55 ns/sp`) and `2.13x` faster than Go (`162.94 ns/sp`).
- **W4 (4-fixture W3C round-trip, 1M iters):** Alien `215.96 ns/op` (`4.63 M/s`, `1.29x` faster than Go `279.18 ns/op` / `3.58 M/s`) vs C++ `153.66 ns/op` (`6.51 M/s`) (WIP; PMU/disassembly breakdown below).
- **W5 (OTLP/Protobuf v1.3.2, `115,923 B`, byte-identical SHA-256):** Alien `35.80 us/b` (`14.30 M spans/s`, `1.83x` faster than Go `65.36 us/b` / `7.83 M/s`) vs single-buffer C++ `27.03 us/b` (`18.94 M/s`) (WIP; separate `perf stat` profile breakdown below).
- **W6 (HTTP/1.1 + W3C + nonempty `tracestate`, 40k reqs/trial; loopback runs carry multi-percent run-to-run variance):**
  - **Compile-off (`--no-otel`):** Alien `#1` throughput (`438,464 req/s`, `1.04x` faster than C++ `422,980 req/s`, `2.06x` faster than Go `213,362 req/s`), `p50 = 29.89 us`, `p99 = 64.80 us` vs C++ `p50 = 27.27 us`, `p99 = 63.69 us` and Go `p50 = 61.80 us`, `p99 = 301.25 us` (latency WIP).
  - **1% `TraceIdRatioBased`:** Alien `#1` throughput (`389,806 req/s`, `1.05x` faster than C++ `372,991 req/s`, `1.79x` faster than Go `217,602 req/s`) and `#1` `p99` (`70.59 us` vs C++ `71.62 us` and Go `197.55 us`), `+11.10%` delta vs `--no-otel` (lower than C++ `+11.82%`); C++ leads `p50` (`28.01 us` vs Alien `33.87 us` and Go `64.37 us`) (latency WIP).
  - **100% `AlwaysOn`:** Alien `#1` throughput (`401,272 req/s`, `1.29x` faster than C++ `311,562 req/s`, `1.94x` faster than Go `206,492 req/s`) and `#1` `p99` (`73.75 us` vs C++ `86.01 us` and Go `211.61 us`); C++ leads `p50` (`32.29 us` vs Alien `36.09 us` and Go `66.92 us`) (latency WIP).
- **W7a (100k detached actors, 5/5 valid, `0` OOM drops):** Alien `473.17 MiB` (`4.83 KiB/actor`, `10,424.97 ns/wake`) vs Go `279.57 MiB` (`2.79 KiB/actor`, `334.79 ns/wake`) and single-threaded C++20 stackless coroutines `16.38 MiB` (`0.13 KiB/coro`, `4.09 ns/wake`) (WIP).
- **W7b (10k open recording spans, 5/5 valid, `10,000/10,000` recorded, `0` drops):** Alien `613.36 ns/resume` (`1.63x` faster than Go `997.33 ns/resume`) at `219.45 MiB` RSS vs Go `34.48 MiB` RSS and single-threaded C++20 stackless coroutines `12.17 MiB` RSS / `48.49 ns/resume` (WIP).

## Measured Disassembly & PMU Gap Breakdown (Separate `perf stat` Profile Runs, W4 & W5 Active WIP)

The instruction counts below come from separate pinned `perf stat` profiling captures (not stored in `results.json`), where W4 measured `192.4 ns/op` (`4,037.8M` insns at `6.96 IPC`) Alien vs `152.0 ns/op` (`2,889.9M` insns) C++ (vs `215.96` / `153.66 ns/op` in `results.json` due to host frequency and scheduler variance) and W5 measured `34.81-35.02 us/b` (`627.9M` insns) Alien vs `26.6-27.0 us/b` (`400.7M` insns) C++ (matching `results.json`'s `35.80` / `27.03 us/b`).

- **W5 (`627.9M` Alien insns / `35.0 us/b` vs `400.7M` C++ insns / `26.6-27.0 us/b`):**
  - **Spec contract delta (`+185.8M` insns / `+6.0 us/b` measured in C++):** C++ and Go omit RFC 3629 UTF-8 validation and last-wins duplicate-key dedup; adding 64-bit SWAR ASCII + 64-bit length-mask dedup to C++ raises C++ from `400.7M` to `586.5M` insns (`26.6 -> 32.6 us/b`), within `7%` of Alien's `627.9M` insns.
  - **Remaining compiler/AIR optimization gaps (actionable in follow-up `src/` passes):**
    - Repeated runtime struct/ADT tag checks on typed `(vec OtelRawSpan)`, `(vec OtelAttr)`, `OtelRawSpan`, `OtelAttr`, `OtelVal`, and `OtelU64`.
    - `xa-air-opt-pwf` nursery-writable proof invalidation across `rt_fbip_strbuf_push_str`, forcing an 11-instruction TLS nursery check before the next inline `strbuf-push-u32!`.
    - Lack of an inline `strbuf` length-backpatch primitive (requiring chunked `<= 48 KiB` nursery buffers + final join).
  - **Measured representation & GC allocation cost:** 2-limb `OtelU64` structs for unsigned 64-bit nanosecond timestamps under 61-bit signed fixnums, plus immutable GC string allocation (`234 MB` / `112` minor GCs over 1,000 batches).
- **W4 (`4,037.8M` Alien insns / `192.4 ns/op` at `6.96 IPC` vs `2,889.9M` C++ insns / `152.0 ns/op`):**
  - **Security contract delta (`~900-1,100` insns/iter):** Alien's `otel-bundle-format` always re-validates `tracestate` and `baggage` so untyped tagged-vector forgery cannot bypass header-injection checks (no `verified` bypass), whereas C++ `cmd_w4` validates `tracestate`/`baggage` once during parse and formats `traceparent` directly.
  - **Measured immutable GC allocation cost (`~400` insns/iter, `~17 ns/op`):** `304.6 B/iter` (`290` minor GCs per 1M iters for 26 B `OtelCtx`, 55 B `traceparent`, `OtelPropBundle`, `Result::Ok`, pairs, and normalized strings) vs C++ reusing mutable `std::array`/`std::string` buffers (`0` heap allocs).

## Running

- Full 7-workload suite (median of 5 runs, writes `bench/otel/results.json`):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --out-json bench/otel/results.json`
- Fast targeted reruns during optimization (does not overwrite `bench/otel/results.json` unless `--out-json` is passed):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --only W4,W5 --runs 5`
- Override CPU pinning explicitly (`--cores LO-HI` auto-splits into disjoint server and client halves for W6, or pass `--srv-cores` and `--cli-cores`):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --cores 176-191 --out-json bench/otel/results.json`
