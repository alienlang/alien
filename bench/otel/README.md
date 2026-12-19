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
- **W5 (OTLP/Protobuf v1.3.2 Batch Encode):** `1,000 x 512` spans pure wire encode using `lib/otel/proto_wire.aln` (`otel-pb-encode-trace-request`) vs single-buffer flat C++20 and Go. Verifies exact wire parity via full byte-for-byte `cmp -s` and SHA-256 on the dumped 512-span batch output plus `batch_bytes` and `fnv1a_32` (`wire_byte_identical: true` only when at least one rival ran and matched). Note: Alien additionally performs RFC 3629 UTF-8 validation and last-wins duplicate-key detection, caching validated wire prefixes across pointer-identical immutable strings within a batch (`PbBatchCache`, yielding `~35 us/b` on batches with shared immutable keys/names and falling back to per-span validation at `~70-72 us/b` on freshly allocated unshared string copies).
- **W6 (End-to-End HTTP/1.1 + W3C Propagation):** Loopback HTTP/1.1 keep-alive server with explicit `GET /bench` (including `/bench?...`) routing (404 otherwise), `traceparent` + nonempty `tracestate` extraction, and the exact same 3 HTTP span attributes (`http.request.method`, `url.path`, `http.response.status_code`) encoded with matching `OTEL_RAW_V1` type tags (`0x04` string, `0x01` i64) across Alien, C++, and Go (40,000 requests per trial across 16 clients via shared `w6_loadgen`, pinned to disjoint server and loadgen core ranges) at off (`--no-otel` compile-off binary for Alien; runtime-off flag for C++ and Go), 1% `TraceIdRatioBased`, and 100% `AlwaysOn`. Note: Alien also serializes the nonempty `tracestate` TLV on recorded spans (more work than C++ and Go, which extract but do not serialize it), and reported `p50`/`p99` latencies come from the median-throughput trial.
- **W7 (Parked-Actor Memory & Park/Wake Latency):**
  - **7a:** 100,000 parked contexts (`ALIEN_ACR_TC_CACHE=64`, ID-only `OtelCtx`); requires all trials to pass (`ok_ctx == actors` and `scope_oom_drops == 0`).
  - **7b:** 10,000 simultaneous open recording spans; requires all trials to record all 10,000 spans (`valid_trials == total_trials`), otherwise marked `valid: false` (`INVALID`).
  - **Concurrency Primitive Differences:** Alien runs full preemptive ACR green actors with mailboxes and GC heaps, Go runs growable-stack goroutines communicating over a channel, and C++20 runs single-threaded stackless coroutines resumed directly via `coroutine_handle::resume()` (a lower bound on coroutine frame footprint, not a full actor scheduler).

## Current Status (`bench/otel/results.json`, Median of 5 Runs)

- **W1 (Compile-time disabled, 50M ops):** Alien `#1` at `1.78 ns/op` (`0 B` stripped binary delta, `258.8M` insns), `1.15x` faster than C++ (`2.04 ns/op`, `363.5M` insns) and `1.15x` faster than Go (`2.05 ns/op`, `361.8M` insns).
- **W2a (SDK disabled, 10M spans):** Alien `#1` at `1.03 ns/span` vs C++ `1.70 ns/span` and Go `3.12 ns/span` (note: on quiet single-core runs Alien and C++ typically cluster near `1.0-1.4 ns/span`, within sub-nanosecond boost variance).
- **W2b (AlwaysOff + full W3C propagation, 10M spans):** Alien `#1` at `6.84 ns/span` (`0.00 B/span` heap) vs C++ `7.21 ns/span` (`0.00 B/span`) and Go `7.44 ns/span` (`0.00 B/span`).
- **W3a-1T (1M spans, 5/5 lossless, symmetric free-running polling):** Alien `408.16 ns/sp` (`2.45 M/s`, `1.54x` faster than Go `629.44 ns/sp`) vs C++ `365.55 ns/sp` (`2.74 M/s`) (Active WIP).
- **W3a-8T (8 concurrent non-blocking producers + 1 consumer, `<= 16 MiB` ring):** `INVALID` across all three languages under unthrottled drop-on-full saturation: Alien `0/5` valid (median `981,089` drained, `18,911` dropped), Go `0/5` valid (median `965,114` drained, `34,886` dropped), C++ `0/5` valid (median `327,206` drained, `672,794` dropped) (Active WIP).
- **W3b-sat (Saturation drop-on-full, 1M spans):** Alien `#1` at `74.55 ns/sp`, `1.17x` faster than C++ (`87.11 ns/sp`) and `2.18x` faster than Go (`162.44 ns/sp`).
- **W4 (4-fixture W3C round-trip, 1M iters):** Alien `194.27 ns/op` (`5.15 M/s`, `1.40x` faster than Go `272.81 ns/op` / `3.67 M/s`) vs C++ `151.55 ns/op` (`6.60 M/s`) (Active WIP; PMU/disassembly breakdown below).
- **W5 (OTLP/Protobuf v1.3.2, `115,923 B`, byte-identical SHA-256):** Alien `35.06 us/b` (`14.60 M spans/s` with batch-level immutable string template cache, `1.84x` faster than Go `64.40 us/b` / `7.95 M/s`; freshly copied unshared strings fall back to `~70-72 us/b`) vs single-buffer C++ `25.38 us/b` (`20.17 M/s`) (Active WIP; separate `perf stat` profile breakdown below).
- **W6 (HTTP/1.1 + W3C + nonempty `tracestate`, 40k reqs/trial; `p50`/`p99` from median-throughput trial; loopback runs carry multi-percent variance):**
  - **Off (`--no-otel` for Alien; runtime-off for C++ and Go):** Alien `#1` throughput (`449,416 req/s`, `1.27x` faster than C++ `355,196 req/s`, `2.06x` faster than Go `218,508 req/s`), `#1` `p50` (`29.39 us` vs C++ `30.58 us` and Go `60.53 us`), and `#1` `p99` (`63.06 us` vs C++ `76.48 us` and Go `283.98 us`).
  - **1% `TraceIdRatioBased`:** Alien `#1` throughput (`429,543 req/s`, `1.17x` faster than C++ `367,683 req/s`, `1.92x` faster than Go `223,155 req/s`), `#1` `p50` (`29.62 us` vs C++ `29.92 us` and Go `62.56 us`), `#1` `p99` (`68.40 us` vs C++ `72.40 us` and Go `195.35 us`), `+4.42%` delta vs `--no-otel`.
  - **100% `AlwaysOn`:** Alien `#1` throughput (`383,826 req/s`, `1.12x` faster than C++ `341,523 req/s`, `1.82x` faster than Go `210,604 req/s`); C++ leads `p50` (`29.62 us` vs Alien `33.67 us` and Go `65.25 us`) and `p99` (`67.90 us` vs Alien `74.80 us` and Go `205.45 us`) (latency Active WIP).
- **W7a (100k detached actors, 5/5 valid, `0` OOM drops):** Alien `472.54 MiB` (`4.83 KiB/actor`, `10,237.61 ns/wake`) vs Go `279.69 MiB` (`2.79 KiB/actor`, `348.68 ns/wake`) and single-threaded C++20 stackless coroutines `16.39 MiB` (`0.13 KiB/coro`, `3.89 ns/wake`) (Active WIP).
- **W7b (10k open recording spans, 5/5 valid, `10,000/10,000` recorded, `0` drops):** Alien `675.76 ns/resume` (`1.43x` faster than Go `968.10 ns/resume`) at `219.58 MiB` RSS vs Go `34.53 MiB` RSS and single-threaded C++20 stackless coroutines `12.19 MiB` RSS / `48.77 ns/resume` (Active WIP).

## Measured Disassembly & PMU Gap Breakdown (Separate `perf stat` Profile Runs, W4 & W5 Active WIP)

The instruction counts below come from separate pinned `perf stat` profiling captures (not stored in `results.json`), where W4 measured `192.4 ns/op` (`4,037.8M` insns at `6.96 IPC`) Alien vs `152.0 ns/op` (`2,889.9M` insns) C++ (closely matching `results.json`'s `194.27` / `151.55 ns/op`) and W5 measured `34.81-35.02 us/b` (`627.9M` insns) Alien vs `25.4-27.0 us/b` (`400.7M` insns) C++ (matching `results.json`'s `35.06` / `25.38 us/b`).

- **W5 (`627.9M` Alien insns / `35.1 us/b` vs `400.7M` C++ insns / `25.4-27.0 us/b`):**
  - **Spec & caching notes:** C++ and Go omit RFC 3629 UTF-8 validation and last-wins duplicate-key dedup (an earlier C++ measurement adding per-span 64-bit SWAR ASCII + length-mask dedup raised C++ from `400.7M` to `586.5M` insns / `32.6 us/b`). Alien's `PbBatchCache` validates and pre-encodes repeated pointer-identical immutable strings once per batch (`35.06 us/b` on shared literal/interned strings; `~70-72 us/b` on freshly copied unshared strings).
  - **Remaining compiler optimization gaps (actionable in follow-up compiler passes):**
    - Repeated runtime struct/ADT tag checks on typed `(vec OtelRawSpan)`, `(vec OtelAttr)`, `OtelRawSpan`, `OtelAttr`, `OtelVal`, and `OtelU64`.
    - Nursery-writable proof invalidation across string-buffer appends, forcing a TLS nursery check before the next inline integer append.
    - Lack of an inline `strbuf` length-backpatch primitive (requiring chunked `<= 48 KiB` nursery buffers + final join).
  - **Measured representation & GC allocation cost:** 2-limb `OtelU64` structs for unsigned 64-bit nanosecond timestamps under 61-bit signed fixnums, plus immutable GC string allocation (`234 MB` / `112` minor GCs over 1,000 batches).
- **W4 (`4,037.8M` Alien insns / `192.4-194.3 ns/op` at `6.96 IPC` vs `2,889.9M` C++ insns / `151.6-152.0 ns/op`):**
  - **Security contract delta (`~900-1,100` insns/iter):** Alien's `otel-bundle-format` always re-validates `tracestate` and `baggage` so untyped tagged-vector forgery cannot bypass header-injection checks (no `verified` bypass), whereas C++ `cmd_w4` validates `tracestate`/`baggage` once during parse and formats `traceparent` directly.
  - **Measured immutable GC allocation cost (`~400` insns/iter, `~17 ns/op`):** `304.6 B/iter` (`290` minor GCs per 1M iters for 26 B `OtelCtx`, 55 B `traceparent`, `OtelPropBundle`, `Result::Ok`, pairs, and normalized strings) vs C++ reusing mutable `std::array`/`std::string` buffers (`0` heap allocs).

## Running

- Full 7-workload suite (median of 5 runs, writes `bench/otel/results.json`):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --out-json bench/otel/results.json`
- Fast targeted reruns during optimization (does not overwrite `bench/otel/results.json` unless `--out-json` is passed):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --only W4,W5 --runs 5`
- Override CPU pinning explicitly (`--cores LO-HI` auto-splits into disjoint server and client halves for W6, or pass `--srv-cores` and `--cli-cores`):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --cores 176-191 --out-json bench/otel/results.json`
