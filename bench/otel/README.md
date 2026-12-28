# Alien OpenTelemetry 7-Workload Benchmark Suite (`bench/otel/`)

Measures Alien's Layer A (`--otel` / `--no-otel` + `--acr --otel`) and Layer B (`lib/otel/`) OpenTelemetry stack against matched idiomatic C++20 (`g++ -O3 -march=native -pthread -std=c++20`), Go (`go build`), and optional Rust (`rustc -O`, W1 only; reported as `[SKIP] rust: rustc not found` when absent) baselines on pinned CPUs.

## Workloads & Fairness Guarantees

- **W1 (Compile-Time Disabled):** 50M loop iterations comparing Alien `--no-otel` vs uninstrumented Alien, C++ `#ifdef OTEL_DISABLED` vs uninstrumented C++, and Go `-tags otel_disabled` (dead-code-eliminated const guard) vs uninstrumented Go. Records median ns/op, PMU hardware instructions via `perf stat` (reported as `"skipped"` if unavailable), fail-closed stripped binary-size byte delta (asserting `0 B` delta for Alien), and cross-language LCG checksum equality.
- **W2 (SDK-Disabled & Sampled-Out With Full W3C Propagation):**
  - **2a (SDK disabled, no active provider):** 10M spans, median ns/span.
  - **2b (Active provider, AlwaysOff sampler, full W3C context propagation):** 10M spans starting from the same parsed W3C `traceparent`, `tracestate`, and `baggage` across all three languages, measuring median ns/span and cumulative heap bytes allocated per span (pinned `ALIEN_GC_STATS=1` delta for Alien, global `operator new` / `operator new[]` atomic counter for C++, `runtime.MemStats.TotalAlloc` for Go).
- **W3 (Lossless 1M Sampled-In Spans, 1T & 8T + Saturation Drop-on-Full):**
  - **3a-1T:** 1 free-running non-blocking producer + 1 free-running continuous consumer draining 1M spans into owned `OTEL_RAW_V1` batches under an equal `<= 16 MiB` total ring byte budget (`65,536` slots at 192 B/slot for C++ and Go; 16 MiB cap for Alien), with symmetric free-running polling and non-blocking drop-on-full semantics. Every trial in `runs` is checked (`valid_trials` / `total_trials`); `valid: true` requires all trials to satisfy `drained == target` and `dropped == 0`.
  - **3a-8T (Symmetric 3a-sweep + matched & unpaced transparency tiers):** 8 concurrent non-blocking producers + 1 continuous consumer under the same `<= 16 MiB` ring cap. Because 8 unthrottled producers outrun 1 consumer in all three languages, `run_bench.aln` runs a symmetric per-producer open-loop `pace_ns` sweep (`240..640` ns/producer, checked every 64 spans identically in Alien, C++, and Go) to find each arm's fastest 5/5 lossless tier (`w3a_8t`), and also publishes a common matched offered load (`w3a_8t_matched`, `pace_ns=480` across all three arms) and the unthrottled drop-on-full run (`w3a_8t_unpaced`, `pace_ns=0`) for full transparency.
  - **3b-sat:** Producer hot-path saturation drop-on-full throughput under a pre-filled ring (1M spans).
- **W4 (W3C `traceparent` + `tracestate` + `baggage` Round-Trip):** 1M iterations cycling across 4 fixtures (2 canonical + 2 non-canonical with OWS, duplicate baggage keys, `%20` percent-escapes, and `;properties`) using `lib/otel/context.aln` vs matched stack-allocated C++20 and Go. Verifies cross-language equality on both a pre-loop full-byte FNV-1a digest across all 4 formatted fixtures (`fixtures_fnv1a`) and a per-iteration length + boundary-byte mix checksum (`checksum`). Note: Alien validates headers on both `otel-bundle-parse` and `otel-bundle-format` to prevent untyped tagged-vector header-injection bypasses.
- **W5 (OTLP/Protobuf v1.3.2 Batch Encode):** `1,000 x 512` spans pure wire encode using `lib/otel/proto_wire.aln` (`otel-pb-encode-trace-request`, single-buffer nursery `!u8-vec` with O(1) zero-copy freeze via `bytes-from-tvec` and full-span `u8-vec` templates) vs single-buffer flat C++20 and Go. Verifies exact wire parity via full byte-for-byte `cmp -s` and SHA-256 on the dumped 512-span batch output plus `batch_bytes` and `fnv1a_32` (`wire_byte_identical: true` only when at least one rival ran and matched). Note: Alien additionally performs RFC 3629 UTF-8 validation and last-wins duplicate-key detection, using `PbBatchCache` for both shared immutable strings and freshly allocated unshared string copies. `results.json` covers shared strings only; an earlier separate test measured `~42.2 us/b` for unshared copies.
- **W6 (End-to-End HTTP/1.1 + W3C Propagation):** Loopback HTTP/1.1 keep-alive server with explicit `GET /bench` (including `/bench?...`) routing (404 otherwise), `traceparent` + nonempty `tracestate` extraction, and the exact same 3 HTTP span attributes (`http.request.method`, `url.path`, `http.response.status_code`) encoded with matching `OTEL_RAW_V1` type tags (`0x04` string, `0x01` i64) across Alien, C++, and Go (40,000 requests per trial across 16 clients via the shared Pure Alien [`w6_loadgen.aln`](w6_loadgen.aln), which runs one ACR actor per keep-alive client, pinned to disjoint server and loadgen core ranges where `taskset` is present and works) at off (`--no-otel` compile-off binary for Alien; runtime-off flag for C++ and Go), 1% `TraceIdRatioBased`, and 100% `AlwaysOn`. Note: Alien also serializes the nonempty `tracestate` TLV on recorded spans (more work than C++ and Go, which extract but do not serialize it), and reported `p50`/`p99` latencies come from the median-throughput trial. The runner gives the client 4 ACR workers and the largest initial nursery the runtime allows, whatever the caller's environment holds, and the JSON records both `client` and `client_workers`. Its clock boundary matches the C++ client it replaces: each latency covers the send, the whole response, and the status and body-length checks, the `traceparent` check runs after that request's clock stops but before the next request, and the trial clock runs from just before the barrier release until the last client actor has exited, as the C++ client timed its thread joins. Sorting the samples happens after the trial clock stops. The scheduler still differs, since mailbox wakes replace threads spinning on an atomic, so client comparisons need interleaved trials on one host and small margins should be read as host noise. The checked-in results below predate the load generator port from C++ and were not regenerated with it.
- **W7 (Parked-Actor Memory & Park/Wake Latency):**
  - **7a:** 100,000 parked contexts (`ALIEN_ACR_TC_CACHE=64`, ID-only `OtelCtx`, zero-capture `otel-spawn-child` lowering); requires all trials to pass (`ok_ctx == actors` and `scope_oom_drops == 0`).
  - **7b:** 10,000 simultaneous open recording spans (`ALIEN_ACR_TC_CACHE=64`, detached TC+slab with `scope_depth` preserved in the off-heap sidecar); requires all trials to record and resume all 10,000 spans with zero drops, clean shutdown, and detached RSS (`< 10 KiB/actor` ceiling).
  - **Concurrency Primitive Differences:** Alien runs full preemptive ACR green actors with mailboxes and GC heaps, Go runs growable-stack goroutines communicating over a channel, and C++20 runs single-threaded stackless coroutines resumed directly via `coroutine_handle::resume()` (a lower bound on coroutine frame footprint, not a full actor scheduler).

## Current Status (`bench/otel/results.json`, Median of 5 Runs)

### At a Glance

- **OTLP batch encode:** `1.66x` faster than C++ and `4.00x` faster than Go.
- **Actor memory:** `3.81x` less than Go with 100,000 parked actors.
- **Fully traced HTTP throughput:** `1.66x` Go. The `1.046x` lead over C++ is too small to call.
- **W3C round trip (Active WIP):** `1.3%` slower than C++, `1.76x` faster than Go.
- **HTTP median latency (Active WIP):** higher than C++ in all three modes.

### How to Read This Run

- **Validity:** all seven workloads completed, every checksum matched, and all W7 trials passed. The only recorded failed trials are in two W3a-8T load tiers, listed below.
- **Host:** an AMD EPYC Genoa virtual machine with 166 logical CPUs. The selected CPUs were at least 98% idle just before the run.
- **CPU budget:** the W6 server and load generator each had 8 logical CPUs, which are 4 physical cores with SMT.
- **Slower rivals:** many C++ and Go results are 16-66% slower than in the [previous capture](#previous-capture), and some Alien results are slower too. Prior rival figures are shown wherever this changes how a lead should be read.
- **No cause established:** the previous capture used CPU numbers that do not exist on this host, and Go moved from 1.27.3 to 1.27.4. Differences between the captures do not show the effect of any Alien change.
- **Small margins:** the suite records medians, not trial spread. Leads below `1.05x` are treated as too close to call.

### W1: Compile-Time Disabled (50M ops)

- **Alien:** `1.82 ns/op`
- **C++:** `2.08 ns/op` (Alien is `1.14x` faster)
- **Go:** `2.09 ns/op` (Alien is `1.15x` faster)
- **Rust:** `1.82 ns/op` (tied; Rust runs W1 only)
- **Alien binary-size delta:** `0 B`

### W2a: SDK Disabled (10M spans)

- **Alien:** `1.73 ns/span`
- **C++:** `2.08 ns/span` (Alien is `1.20x` faster; C++ previously measured `1.73`, level with Alien now)
- **Go:** `3.89 ns/span` (Alien is `2.25x` faster; Go previously measured `3.24`)
- **Active WIP:** Alien previously measured `0.70 ns/span`. That result and its `2.47x` lead over C++ did not reproduce.

### W2b: AlwaysOff With W3C Propagation (10M spans)

- **Alien:** `8.59 ns/span`
- **C++:** `9.86 ns/span` (Alien is `1.15x` faster; C++ previously measured `7.26`, faster than Alien now)
- **Go:** `8.85 ns/span` (`1.03x`, too close to call; Go previously measured `7.45`, faster than Alien now)
- **Heap per span:** `0.00 B` in all three languages

### W3a-1T: One Producer, Lossless (1M spans)

- **Alien:** `353.62 ns/span`
- **C++:** `361.21 ns/span` (`1.02x`, too close to call)
- **Go:** `486.15 ns/span` (Alien is `1.37x` faster; Go previously measured `621.40`)
- **Lossless trials:** 5 of 5 in all three languages

### W3a-8T: Eight Producers, One Consumer

Fastest tested pace at which all five trials were lossless. The paces differ, so this is not a matched-load comparison:

- **Alien:** `49.82 ns/span` at a `360 ns` pace
- **C++:** `50.67 ns/span` at a `400 ns` pace (`1.02x`, too close to call; C++ previously measured `40.42`, faster than Alien now)
- **Go:** `70.72 ns/span` at a `560 ns` pace (Alien is `1.42x` faster)

Matched load (`480 ns` pace for every language). The pace sets the speed here, so times near `60 ns/span` show that a language kept up, not that it is faster:

- **Alien:** `60.16 ns/span`, 5 of 5 lossless
- **C++:** `60.63 ns/span`, 5 of 5 lossless
- **Go:** no valid timing. Only 1 of 5 trials was lossless, with a median of `52,272` dropped spans. Go passed 5 of 5 in the previous capture.

Unpaced saturation. No language passed, so there is no timing or ranking:

- **Alien:** 3 of 5 lossless (median `0` dropped)
- **C++:** 0 of 5 lossless (median `699,012` dropped)
- **Go:** 0 of 5 lossless (median `213,620` dropped)

### W3b: Full Ring, Drop on Full (1M spans)

This times the producer against a ring that is already full. It is not lossless throughput.

- **Alien:** `77.44 ns/span`
- **C++:** `90.13 ns/span` (Alien is `1.16x` faster)
- **Go:** `154.87 ns/span` (Alien is `2.00x` faster)

### W4: W3C Round Trip (1M iterations)

- **Alien (Active WIP):** `204.80 ns/op`
- **C++:** `202.17 ns/op` (Alien is `1.3%` slower)
- **Go:** `360.80 ns/op` (Alien is `1.76x` faster; Go previously measured `278.70`)
- **Why the gap looks smaller:** C++ previously measured `150.91 ns/op` and Alien `184.48`. Both slowed, C++ by more, so this is not evidence that Alien improved.

### W5: OTLP/Protobuf Batch Encode (512 spans)

- **Alien:** `22.29 us/batch`
- **C++:** `37.03 us/batch` (Alien is `1.66x` faster; `1.25x` against C++'s previous `27.92`)
- **Go:** `89.27 us/batch` (Alien is `4.00x` faster; `2.88x` against Go's previous `64.26`)
- **Output:** all three batches are byte-identical (`115,923 B`)

### W6: HTTP/1.1 With W3C Propagation

Each trial sends 40,000 requests from 16 clients. Latencies come from the trial with the median throughput.

Tracing off:

- **Alien throughput:** `325,415 req/s`
- **C++ throughput:** `243,219 req/s` (Alien is `1.34x` higher; C++ previously reached `368,371`, above Alien now)
- **Go throughput:** `160,392 req/s` (Alien is `2.03x` higher; Go previously reached `208,642`)
- **Alien p50 (Active WIP):** `43.82 us` vs C++ `42.94 us` and Go `83.00 us`
- **Alien p99:** `95.44 us` vs C++ `116.81 us` and Go `386.20 us` (C++ previously measured `72.47 us`)

1% sampling:

- **Alien throughput:** `292,055 req/s`
- **C++ throughput:** `262,245 req/s` (Alien is `1.11x` higher; C++ previously reached `338,984`, above Alien now)
- **Go throughput:** `168,182 req/s` (Alien is `1.74x` higher; Go previously reached `205,651`)
- **Alien p50 (Active WIP):** `48.29 us` vs C++ `45.59 us` and Go `84.14 us`
- **Alien p99:** `102.09 us` vs C++ `105.38 us` (too close to call) and Go `246.93 us`
- **Alien throughput cost vs off (Active WIP):** `10.25%`, up from `5.62%`
- **Rival throughput cost vs off:** not meaningful. C++ and Go were `7.82%` and `4.86%` faster with sampling than without, which points to run-to-run variation.

100% sampling:

- **Alien throughput:** `267,167 req/s`
- **C++ throughput:** `255,370 req/s` (`1.046x`, just below the `1.05x` clear-win threshold; C++ previously reached `360,359`, above Alien now)
- **Go throughput:** `160,683 req/s` (Alien is `1.66x` higher; Go previously reached `191,896`)
- **Alien p50 (Active WIP):** `53.05 us` vs C++ `44.56 us` and Go `87.38 us`
- **Alien p99 (Active WIP):** `111.80 us` vs C++ `104.87 us` and Go `254.62 us`

### W7a: 100,000 Parked Actors

- **Alien memory:** `73.38 MiB`
- **Go memory:** `279.67 MiB` (Alien uses `3.81x` less)
- **C++ coroutine memory:** `16.38 MiB` (Alien uses `4.48x` more)
- **Alien wake time (Active WIP):** `408.90 ns`
- **Go wake time:** `444.35 ns` (Alien is `1.09x` faster here, but Go previously measured `301.71`, faster than Alien now)
- **C++ coroutine resume time:** `6.23 ns`

### W7b: 10,000 Open Recording Spans

- **Alien total memory:** `30.15 MiB`
- **Go total memory:** `34.46 MiB` (Alien uses `1.14x` less)
- **C++ coroutine total memory:** `12.20 MiB` (Alien uses `2.47x` more)
- **Alien added memory per span (Active WIP):** `3.02 KiB` vs Go `2.79 KiB` and C++ `0.59 KiB`
- **Alien resume time:** `808.64 ns`
- **Go resume time:** `1,002.87 ns` (Alien is `1.24x` faster; Go previously measured `798.92`, slightly faster than Alien now)
- **C++ coroutine resume time:** `52.54 ns`

The C++ W7 programs resume stackless coroutines directly on one thread. They have no scheduler, mailboxes or per-actor heaps, so they are a lower bound rather than an equivalent actor system.

## Previous Capture

These are historical results from the run that the current JSON replaces. They used a different CPU set and Go 1.27.3. Rankings and Active WIP labels in this section describe that run only.

<details>
<summary>Previous five-run results</summary>

- **W1 (Compile-time disabled, 50M ops):** Alien `#1` at `1.79 ns/op` (`0 B` stripped binary delta, `258.6M` insns), `1.14x` faster than C++ (`2.04 ns/op`, `363.2M` insns) and `1.15x` faster than Go (`2.05 ns/op`, `361.7M` insns).
- **W2a (SDK disabled, 10M spans):** Alien `#1` at `0.70 ns/span` vs C++ `1.73 ns/span` (`2.47x` faster) and Go `3.24 ns/span` (`4.63x` faster).
- **W2b (AlwaysOff + full W3C propagation, 10M spans):** Alien `#1` at `7.00 ns/span` (`0.00 B/span` heap) vs C++ `7.26 ns/span` (`0.00 B/span`) and Go `7.45 ns/span` (`0.00 B/span`).
- **W3a-1T (1M spans, 5/5 lossless, symmetric free-running polling):** Alien `#1` at `331.06 ns/sp` (`3.02 M/s`), `1.10x` faster than C++ (`364.22 ns/sp`, `2.75 M/s`) and `1.88x` faster than Go (`621.40 ns/sp`, `1.61 M/s`).
- **W3a-8T (8 concurrent non-blocking producers + 1 consumer, `<= 16 MiB` ring):**
  - **Fastest 5/5 lossless 3a-sweep tier (`w3a_8t`):** Alien `#1` at `40.11 ns/sp` (`24.93 M/s`, `p=320`), matching C++ (`40.42 ns/sp`, `24.74 M/s`, `p=320`, within measurement noise) and `1.75x` faster than Go (`70.36 ns/sp`, `14.21 M/s`, `p=560`).
  - **Common matched offered load (`w3a_8t_matched`, `p=480`):** All three arms pass 5/5 lossless at the offered-rate floor (`60.16` Alien, `60.38` C++, `60.50 ns/sp` Go).
  - **Unpaced saturation (`w3a_8t_unpaced`, `p=0`):** Drops in all three arms (median dropped: Alien `49,225` with `1/5` lossless, Go `53,519` `0/5`, C++ `612,524` `0/5`).
- **W3b-sat (Saturation drop-on-full, 1M spans):** Alien `#1` at `75.24 ns/sp`, `1.18x` faster than C++ (`88.89 ns/sp`) and `2.19x` faster than Go (`164.44 ns/sp`).
- **W4 (4-fixture W3C round-trip, 1M iters):** Alien `184.48 ns/op` (`5.42 M/s`, `1.51x` faster than Go `278.70 ns/op` / `3.59 M/s`) vs C++ `150.91 ns/op` (`6.63 M/s`) (proven language-design & security-contract ceiling; PMU/disassembly breakdown below).
- **W5 (OTLP/Protobuf v1.3.2, `115,923 B`, byte-identical SHA-256):** Alien `#1` at `23.11 us/b` (`22.15 M spans/s` with single-buffer `!u8-vec` + O(1) zero-copy freeze), `1.21x` faster than single-buffer C++ (`27.92 us/b`, `18.34 M/s`) and `2.78x` faster than Go (`64.26 us/b`, `7.97 M/s`). On freshly allocated unshared string copies, Alien encodes at `42.17 us/b` (`1.52x` faster than Go).
- **W6 (HTTP/1.1 + W3C + nonempty `tracestate`, 40k reqs/trial; `p50`/`p99` from median-throughput trial; loopback runs carry multi-percent variance):**
  - **Off (`--no-otel` for Alien; runtime-off for C++ and Go):** Alien `#1` throughput (`433,330 req/s`, `1.18x` faster than C++ `368,371 req/s`, `2.08x` faster than Go `208,643 req/s`), `#1` `p50` (`29.35 us` vs C++ `29.63 us` and Go `64.09 us`), and `#1` `p99` (`66.31 us` vs C++ `72.47 us` and Go `311.26 us`).
  - **1% `TraceIdRatioBased`:** Alien `#1` throughput (`408,993 req/s`, `1.21x` faster than C++ `338,984 req/s`, `1.99x` faster than Go `205,651 req/s`), `#1` `p50` (`34.95 us` vs C++ `36.05 us` and Go `66.14 us`), `#1` `p99` (`68.62 us` vs C++ `85.75 us` and Go `212.80 us`), `+5.62%` delta vs `--no-otel` (lower than C++ `+7.98%`).
  - **100% `AlwaysOn`:** Alien `#1` throughput (`387,180 req/s`, `1.07x` faster than C++ `360,359 req/s`, `2.02x` faster than Go `191,896 req/s`); C++ leads `p50` (`31.95 us` vs Alien `36.70 us` and Go `70.33 us`) and edges `p99` (`76.31 us` vs Alien `76.76 us` and Go `233.20 us`) (latency Active WIP).
- **W7a (100k detached actors, `ALIEN_ACR_TC_CACHE=64`, 5/5 valid, `0` OOM drops):** Alien `89.11 MiB` (`0.90 KiB/actor`, `3.13x` lower RSS than Go `279.07 MiB` / `2.78 KiB/actor`) and `526.76 ns/wake` (vs Go `301.71 ns/wake` and single-threaded C++20 stackless coroutines `16.40 MiB` / `3.76 ns/wake`; full preemptive actor scheduler vs single-threaded stackless coroutine architectural ceiling; wake latency vs Go Active WIP).
- **W7b (10k open recording spans, `ALIEN_ACR_TC_CACHE=64`, 5/5 valid, `10,000/10,000` recorded & resumed, `0` drops):** Alien `30.25 MiB` RSS (`2.99 KiB/span`, `1.14x` lower RSS than Go `34.56 MiB`) and `639.89 ns/resume` (`1.25x` faster than Go `798.92 ns/resume`), trailing only single-threaded C++20 stackless coroutines (`12.22 MiB` / `48.46 ns/resume`, preemptive actor scheduler vs stackless coroutine ceiling).

</details>

A separate follow-up run on Genoa, never published as JSON, also disagreed with parts of that capture:

- **W2a:** Alien `1.38` vs C++ `1.41 ns/span` (the earlier `2.47x` lead shrank to `1.02x`)
- **W3a-8T:** Alien `40.21` vs C++ `36.55 ns/span` (C++ ahead)
- **W4:** Alien `152.16` vs C++ `153.87 ns/op` (level)
- **W5:** Alien `31.46` vs C++ `28.04 us/batch` (C++ ahead)
- **W6:** Alien led on throughput in all three modes

A subsequent single follow-up capture at [`77070644d4`](https://github.com/alienlang/alien/commit/77070644d4037fb4e75c27fe593f8b0a37f7eafc) (published `results.json` held) showed both gains and regressions (Active WIP):

- **W4:** Alien improved to `142.12 ns/op` (`1.057x` vs C++ `150.24 ns/op`).
- **W5:** Alien improved to `16.68 us/batch` (`1.716x` vs C++ `28.63 us/batch`).
- **W7a:** Alien improved to `73.24 MiB` and `277.27 ns/wake`.
- **W2a (Active WIP):** C++ led (`1.78` vs `1.41 ns/span`, `0.792x`); same-host A/B attribution showed a pure 64 B loop-alignment shift with identical 21 instructions.
- **W3a-1T (Active WIP):** C++ led (`405.17` vs `352.04 ns/span`, `0.869x`); same-host A/B attribution traced this to x86-64 `mfence` emission in [`ed2fdb4f4c`](https://github.com/alienlang/alien/commit/ed2fdb4f4c8bd9901b76e88c69c60ae8e334e5f1) (fix in flight).
- **W2b (Active WIP):** tied with C++ (`7.19` vs `7.17 ns/span`, `0.997x`).

## Measured Disassembly & PMU Gap Breakdown (Separate `perf stat` Profile Runs)

The instruction counts below come from separate pinned `perf stat` profiling captures (not stored in `results.json`). They are historical: they match the [previous capture](#previous-capture) and were not repeated for the current run.

- **W5 (`483.3M` Alien insns / `23.11-23.92 us/b` at `6.38 IPC` vs `400.7M` C++ insns / `25.38-27.92 us/b`):**
  - Single-buffer nursery `!u8-vec` encoding + O(1) zero-copy `bytes-from-tvec` freeze + full-span `u8-vec` template patching eliminates chunking and re-copy, beating single-buffer C++20 `-O3 -march=native` while keeping full RFC 3629 UTF-8 validation and last-wins duplicate-key detection.
- **W4 (`3,871.6M` Alien insns / `184.5-190.2 ns/op` at `6.90 IPC` vs `2,889.9M` C++ insns / `150.9-152.7 ns/op`, Proven Security-Contract & Immutability Ceiling):**
  - **Security contract delta (`~1,040` insns/iter, `~52.6 ns/op`):** Alien's `otel-bundle-format` always re-validates `tracestate` and `baggage` so untyped tagged-vector forgery cannot bypass header-injection checks (no `verified` bypass), whereas C++ `cmd_w4` validates `tracestate`/`baggage` once during parse and formats `traceparent` directly. Subtracting this security re-validation puts Alien ahead of C++ (`~132 ns/op`).
  - **Measured immutable GC allocation cost (`~11.5+ ns/op`):** `26 B` `OtelCtx`, `55 B` `traceparent`, `OtelPropBundle`, `Result::Ok`, pairs, and normalized strings allocate in the nursery vs C++ reusing mutable `std::array`/`std::string` buffers (`0` heap allocs).

## Running

- Full 7-workload suite (median of 5 runs, writes `bench/otel/results.json`):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --out-json bench/otel/results.json`
- Fast targeted reruns during optimization (does not overwrite `bench/otel/results.json` unless `--out-json` is passed):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --only W4,W5 --runs 5`
- Override CPU pinning explicitly (`--cores LO-HI` auto-splits into disjoint server and client halves for W6, or pass `--srv-cores` and `--cli-cores`):
  - `build/alien-run --lib-dir lib bench/otel/run_bench.aln -- --cores 176-191 --out-json bench/otel/results.json`
