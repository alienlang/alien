# AlienWeb Benchmark Suite (`bench/web/`)

Reproducible head-to-head server benchmarks comparing **AlienWeb (`exp.web`, pure `.aln` on ACR, `--acr --strict-types -O2`)** against **Go 1.27 (`net/http`, `html/template`, `crypto/tls`)**, **Node.js v24 (`node:cluster` x 4)**, and **C (`gcc -O3`, 4-thread `SO_REUSEPORT` `epoll`)** on matched workloads. Every arm uses `W=4` workers (`ALIEN_ACR_WORKERS=4`, `GOMAXPROCS=4`, 4 cluster processes, 4 C threads). Response checksums are verified on every run, and a run whose checksum differs from the others fails the suite.

All numbers below come from one verified snapshot on a single commit: Linux x86-64, AMD EPYC Genoa 192-vCPU quiet host, Go 1.27.3, Node.js v24.19, GCC 11.5. The core suite reports the median of 5 runs; the extended suite reports the median of 3 runs.

## Workloads

### Core suite (`run_web_bench.sh`)

All four core workloads share the raw-TCP `TCP_NODELAY` keep-alive load generator [`loadgen.go`](loadgen.go).

- **W1 (Dynamic Routed JSON REST API, HTTP/1.1)**: `GET /users/:id/posts/:slug?fmt=short` (`64` clients x `500` varying requests = `32,000` requests) with security headers (`x-content-type-options: nosniff`, `x-frame-options: DENY`) and dynamic JSON output. No static wire caching.
- **W3 (Typed Binary RPC, `ALNR` v1)**: `32` persistent TCP clients x `1,000` unary RPCs = `32,000` RPCs encoding 61-bit `i64` inputs and returning `x * 3 + 7` over the exact 16-byte little-endian `ALNR` v1 frame format.
- **W4 (Auto-Escaped SSR HTML, 100-Row Table)**: `GET /table/:page` (`32` clients x `100` pages = `3,200` pages, `320,000` escaped rows) rendering adversarial text (`User <id> & "quote" 'x'`) and URL validation (blocking `java\tscript:alert(1)` as `#blocked-url`). AlienWeb is measured with the default 16 KiB ACR nursery and with `ALIEN_ACR_NURSERY_KB=64` (`N64`).
- **W8a (Full-Stack HTTP + 10k In-Memory KV)**: `GET /kv/:id` (`64` clients x `500` requests = `32,000` requests) serving live key lookups from a 10,000-entry in-memory store. This is not a durable database measurement (see W6).

### Extended suite (`run_extended_bench.sh`)

Each sample starts fresh loopback servers and a matched client; Alien and Go arms alternate order between runs.

- **W2 (TLS 1.3 + HTTP/2 Dynamic JSON)**: `2,048` requests to the typed route `GET /api/items/:id<i64>` over `16` concurrent streams on one certificate-pinned TLS 1.3 connection negotiated with ALPN `h2` ([`bench_w2_tls_h2.aln`](bench_w2_tls_h2.aln) on `exp.web.tls_split` vs. [`bench_w2_tls_h2.go`](bench_w2_tls_h2.go)).
- **W5 (Live CDC Patch Fan-Out)**: `64` commit-atomic transactions fanned out to `1,000` and `5,000` subscribers (`64,000` and `320,000` verified patch deliveries). Each delivery is a real `live-patch-encode-json` patch checked by the subscriber against an independently built expected string and monotonic transaction order. The `exp.web.live_acr` `CdcBroker` caps subscribers at 1,024 per broker, so both arms shard at 1,024 ([`bench_w5_live.aln`](bench_w5_live.aln) vs. per-shard mutex/channel brokers in [`bench_w5_live.go`](bench_w5_live.go)).
- **W6 (Full-Stack AlienWeb + AlienDB MVCC)**: `4,096` HTTP/1.1 requests (16 lanes x 64 rounds x 4 operations) mixing point reads, bounded 8-row range reads and writes against a 10,000-row transactional AlienDB table ([`lib/exp/db/store.aln`](../../lib/exp/db/store.aln)) with `exp.web.data` `LeaseAuthority` fenced snapshot reads ([`bench_w6_db.aln`](bench_w6_db.aln)). Go uses a sorted, immutable two-level table behind a single operation lane ([`bench_w6_db.go`](bench_w6_db.go)).
- **W7 (`wasm32-web` Browser RPC)**: live end-to-end triple RPCs (`3,200` requests per run, 16 concurrent calls, one server request worker per arm). The Alien arm encodes and decodes 61-bit BigInts with the pure-Alien `wasm32-web` client ([`lib/exp/web/wasm_rpc.aln`](../../lib/exp/web/wasm_rpc.aln) plus [`wasm_bridge.mjs`](../../lib/exp/web/wasm_bridge.mjs)) against the native ACR server [`tests/web/wasm_rpc_srv.aln`](../../tests/web/wasm_rpc_srv.aln); the baseline uses Node `fetch` with JSON decimal strings against a local Node HTTP server ([`bench_w7_wasm.mjs`](bench_w7_wasm.mjs)). Every answer is checked exactly against `input * 3`.

## Core Results (median of 5 runs, `W=4`)

Each cell shows throughput, then `p50` / `p99` latency in microseconds and peak resident memory (`VmHWM`, summed over processes for Node.js).

| Workload | AlienWeb (`--acr -O2`) | C (`gcc -O3` `epoll`) | Go `1.27` (`net/http`) | Node.js `v24` (`cluster` x 4) |
| --- | ---: | ---: | ---: | ---: |
| **W1: Dynamic JSON API** (req/s) | **501,739** (`106.2` / `305.3`, `4,980 KiB`) | 536,903 (`85.1` / `281.8`, `2,752 KiB`) | 219,928 (`221.6` / `1,123.8`, `22,592 KiB`) | 158,705 (`295.2` / `1,128.5`, `411,748 KiB`) |
| **W3: Binary RPC `ALNR` v1** (RPC/s) | **603,642** (`45.9` / `125.7`, `3,648 KiB`) | 596,785 (`41.2` / `117.6`, `2,572 KiB`) | 526,033 (`54.5` / `137.0`, `13,768 KiB`) | 321,170 (`72.3` / `287.4`, `362,456 KiB`) |
| **W4: SSR HTML, default 16 KiB nursery** (pages/s) | 53,778 (`464.3` / `965.6`, `3,596 KiB`) | 83,615 (`230.3` / `632.3`, `2,704 KiB`) | 6,664 (`3,974.5` / `13,607.1`, `21,888 KiB`) | 19,998 (`1,191.2` / `3,631.1`, `405,192 KiB`) |
| **W4: SSR HTML, `N64` (64 KiB nursery)** (pages/s) | **87,102** (`243.2` / `511.5`, `4,964 KiB`) | 83,615 (`230.3` / `632.3`, `2,704 KiB`) | 6,664 | 19,998 |
| **W8a: HTTP + 10k In-Memory KV** (req/s) | **561,562** (`99.4` / `295.7`, `6,356 KiB`) | 650,270 (`71.5` / `232.5`, `2,796 KiB`) | 260,201 (`189.6` / `918.5`, `23,264 KiB`) | 150,763 (`311.9` / `1,170.4`, `406,888 KiB`) |

### Speedup ratios (AlienWeb throughput / baseline throughput)

| Workload | vs. C `-O3` | vs. Go 1.27 | vs. Node.js v24 | Peak memory vs. Go / Node.js |
| --- | ---: | ---: | ---: | ---: |
| W1 | 0.93x | **2.28x** | **3.16x** | 4.5x / 83x lower |
| W3 | **1.01x** | **1.15x** | **1.88x** | 3.8x / 99x lower |
| W4 (default) | 0.64x | **8.07x** | **2.69x** | 6.1x / 113x lower |
| W4 (`N64`) | **1.04x** | **13.07x** | **4.36x** | 4.4x / 82x lower |
| W8a | 0.86x | **2.16x** | **3.72x** | 3.7x / 64x lower |

### Checksums (identical in every run)

| Workload | Checksum | Arms |
| --- | --- | --- |
| W1 | `9d384daea609491a` | AlienWeb, C, Go, Node.js |
| W3 | `5b902f80` | AlienWeb, C, Go, Node.js |
| W4 | `7eb03ff397c1fd40` | AlienWeb (default and `N64`), C, Node.js |
| W4 (Go) | `3f4ec3b52cc7f440` | Go `html/template` spells quotes as `&#34;` / `&#39;` instead of `&quot;` / `&#x27;`; checked for run-to-run determinism |
| W8a | `23199743cb0209d8` | AlienWeb, C, Go, Node.js |

**Highlights**:
- Beats **Go 1.27** on every core workload (**2.28x** W1, **1.15x** W3, **8.07x** / **13.07x** W4, **2.16x** W8a) with 3.7x to 6.1x lower peak memory.
- Beats **Node.js v24** on every core workload (**3.16x** W1, **1.88x** W3, **2.69x** / **4.36x** W4, **3.72x** W8a) with 64x to 113x lower summed peak memory.
- Edges out hand-written **C `-O3`** on **W3** (`+1.2%`, within run-to-run noise) and on **W4 with a 64 KiB nursery** (`+4.2%`, also with a lower `p99`), and reaches **93%** of C on W1 and **86%** on W8a. With the default 16 KiB nursery W4 reaches 64% of C. C keeps the lowest memory and `p50` latency everywhere.
- AlienWeb does more per request than [`bench_web_c.c`](bench_web_c.c), which is a minimal hard-coded-route harness: RFC 9112 anti-smuggling validation, per-request monotonic timestamps, compiled radix routing, unforgeable `SafeHtml` active-MIME sink checks, and isolated green actors.

## Extended Results (median of 3 runs)

| Workload | Arm | Rate/s | `p50` (us) | `p99` (us) | Peak RSS (KiB) | Speedup | Verified checksum |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| **W2: TLS 1.3 + H2 JSON** | AlienWeb | 13,058 | 1,198.7 | 1,670.0 | 8,312 | 0.41x | `b20edaed5236ae10` |
| | Go 1.27 | **32,071** | 399.4 | 1,070.4 | 15,236 | 1.00x | `b20edaed5236ae10` |
| **W5: Live CDC, 1,000 subs** | AlienWeb | **903,986** | 495 | 1,817 | 49,248 | **1.32x** | `aa6c4cf938acf7d9055661a8ca504781dcfb78cf00f730609e43c7825a4d6078` |
| | Go 1.27 | 686,268 | 653 | 2,582 | 20,948 | 1.00x | same |
| **W5: Live CDC, 5,000 subs** | AlienWeb | 302,615 | 4,346 | 18,610 | 576,740 | 0.36x | `176c4e2198879760b77e7eca1dd9fa3b19f0350f427a99d0bc45e8c596869e0d` |
| | Go 1.27 | **848,799** | 2,305 | 12,469 | 88,088 | 1.00x | same |
| **W6: AlienWeb + AlienDB MVCC** | AlienWeb | **107,636** | 114.3 | 722.4 | 9,772 | **1.06x** | `604b54657b80246a` |
| | Go 1.27 | 101,552 | 116.0 | 816.2 | 14,012 | 1.00x | `604b54657b80246a` |
| **W7: `wasm32-web` RPC** | Wasm `ALNR` + ACR server | **7,930** | 1,649 | 10,947 | 3,608 (server) | **1.01x** | 9,600 answers verified |
| | Node `fetch` JSON + Node server | 7,883 | 1,743 | 11,658 | 84,880 (server) | 1.00x | 9,600 answers verified |

W2, W5 and W6 rates are requests or deliveries per second and the speedup is relative to Go. W7 is relative to the Node JSON arm. W7 per-run SHA-256 checksums (input order) agree between arms on all 3 runs: `323895e3...fc6a47`, `c94ef29b...7a8633`, `878c89da...51d6`.

W7 artifact sizes: `wasm32-web` client `472,659` bytes (`161,070` gzipped), JS bridge `6,705` bytes, native ACR server ELF `1,494,648` bytes.

**Notes on the extended results**:
- **W5-1000** beats Go by **1.32x** with lower `p50` and `p99`, but uses 2.35x more memory: each attached ACR thread context keeps about 34 KB resident.
- **W6** beats Go by **1.06x** with lower `p99` and 1.43x lower peak memory while running real AlienDB transactions and lease-fenced snapshot reads.
- **W7** medians are at parity (`1.01x`, within noise; the Node arm was faster in 2 of the 3 paired runs). The Alien server peaks at 23.5x less memory than the Node server.
- **W2** and **W5-5000** do not beat Go. The causes are below.

## Remaining Runtime-Level Gaps

These are measured causes outside the web adapter, recorded so they are fixed in the module that owns the invariant rather than patched around in `lib/exp/web/`:

- **W2 (TLS 1.3 + H2), `acr_h2` frame coalescing**: [`lib/acr_h2.aln`](../../lib/acr_h2.aln) writes each response's HEADERS and DATA frames separately, and the TLS layer seals each into its own record. A traced run made about 4.2k `sendto` calls against Go's 733 `write` calls. Coalescing belongs in the H2 writer, where it can respect frame size limits, stream and connection flow control, and TLS KeyUpdate boundaries.
- **W5-5000, compact park-block and message-node cache (ACR runtime in `src/`)**: above `ALIEN_ACR_TC_CACHE` (1,024 attached thread contexts), parked actors move into compact blocks that are freed under a smaller size class after shrinking, so identical subscribers keep carving fresh 256 KiB chunks (about 7.5 MB of growth per commit at 5,000 subscribers). Separately, the 256-node (1 MiB) actor message-node cache is smaller than one commit's in-flight batches, which causes `munmap` and TLB-shootdown storms. Fixing both is estimated to bring W5-5000 to roughly 60 to 70 MB, under Go's 88 MB.
- **W6, amortized MVCC lease fence**: the benchmark amortizes the fence by hand (a zero-hop `lease-cap-valid-local-p` check per read, `lease-refresh` near the deadline, `lease-advance-async` every 64 commits). Packaging that pattern as a reusable fence in `exp.web.data`, and removing the remaining ~4 `clock_gettime` calls per request in the server and reactor, is open work.

## Reproduce

```sh
# Core suite: W1, W3, W4 (default and N64), W8a vs. C -O3, Go and Node.js (RUNS defaults to 5)
./bench/web/run_web_bench.sh

# Extended suite: W2, W5 (1,000 and 5,000 subscribers), W6 vs. Go, and W7 vs. Node.js (RUNS=3 or 5, default 3)
RUNS=3 ./bench/web/run_extended_bench.sh

# CPU, syscall, memory and hotspot profile of AlienWeb vs. C -O3 (perf and strace passes are optional)
./bench/web/profile_web.aln w1 w3 w4 w8a
```

`run_web_bench.sh` needs Go for the load generator; the C and Node.js arms need `gcc` and `node`. `run_extended_bench.sh` needs `/usr/bin/go` for W2, W5 and W6 and `/usr/bin/node` for W7. `profile_web.aln` accepts `TARGETS`, `PROFILE_SCALE`, `WORK_DIR`, `SKIP_STRACE=1` and `SKIP_PERF_REC=1`. Each script prints `[SKIP] <check>: <tool> not found` for a missing tool instead of reporting a pass.
