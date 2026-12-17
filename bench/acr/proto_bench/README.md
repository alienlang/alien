# ACR Protocol & Scale Benchmarks (Alien vs Go, Node.js, Erlang)

The default suite runs ten workloads, including TLS 1.3 session resumption (`https-psk`). It takes five samples per implemented workload/language cell. The [six-language concurrency suite](../conc_bench/README.md) covers actor ping-pong, ring, fan-out, churn, and plaintext HTTP/1.1.

## Reproduce

On Linux x86-64 with `/proc`, use a clean checkout of `0bfd71769f` and install the [native bootstrap compiler](../../../docs/language-intro.md#quickstart). Run from the repository root:

```sh
make -j4 compiler NO_CACHE=1 && make -j4 tools
SERVER_CPUS=120,122,124,126
CLIENT_CPUS=128,130,132,134,136,138,140,142
command -v taskset >/dev/null && [ "$(taskset -c "$SERVER_CPUS" nproc)" = 4 ] && \
  [ "$(taskset -c "$CLIENT_CPUS" nproc)" = 8 ] || exit 1
out=$(mktemp)
WORKERS=4 CLIENT_WORKERS=8 SERVER_CPUS="$SERVER_CPUS" CLIENT_CPUS="$CLIENT_CPUS" \
  ./build/alien-run --lib-dir lib bench/acr/proto_bench/run_proto_bench.aln --runs 5 --out "$out"
```

[The runner](run_proto_bench.aln) builds each arm once, interleaves languages within each workload, and rotates the starting language each round. [Results JSON](results.json) contains per-metric medians, raw samples, checksums, tool versions, source fingerprints, and `base_revision`, the checked-out compiler and library revision.

- `RUNS` sets rounds per cell. `--runs` overrides it.
- `WORKERS` and `CLIENT_WORKERS` set the server and shared load-generator worker counts (defaults 4 and 8). Node.js serves on one event loop.
- `SERVER_CPUS` and `CLIENT_CPUS` are disjoint `taskset` lists. Select separate cores with low background utilization on your host. The example gives the measured masks, not universal defaults.
- Leave `ONLY` and `LANGS` unset for the full suite. A filtered run or a missing optional arm writes `results.partial.json` unless `--out` or `OUT_JSON` specifies a path. A missing optional tool is a skip, not a pass. OpenSSL generates the certificate when present; otherwise the Alien server generates it.
- The `https-psk` arm requires Go to negotiate AES-128-GCM. On hosts where Go selects ChaCha20-Poly1305, the suite fails that arm rather than comparing ciphers. For a partial run, explicitly select the workloads you can run with `--only`.
- Before publishing, verify all ten workloads, five samples per cell, no skipped or failed arms, and all checksums. For a resumption smoke run that does not overwrite the scorecard:

  ```sh
  ./build/alien-run --lib-dir lib bench/acr/proto_bench/run_proto_bench.aln --runs 1 --only https-psk --out /tmp/https-psk.json
  ```

## Workloads and measurements

- **`https`:** TLS 1.3 HTTP/1.1 keep-alive POST echo, 64 connections × 500 timed requests, with 50 warm-up requests per connection.
- **`https-fresh`:** Full TLS 1.3 handshakes, 4 clients × 64 new connections.
- **`https-psk`:** Resumed TLS 1.3 handshakes, 4 clients × 64 new connections after warming ticket caches.
- **`grpc-tls` and `grpc-h2c`:** Unary gRPC echo over HTTP/2 with and without TLS, 4 connections × 16 streams × 100 timed calls, with 20 warm-up calls per stream. Each RPC runs in a fresh Alien handler actor via the dispatch API, not the route-table API.
- **`raft`:** Three in-process replicas, election followed by 1,024 serial commits. [Go](bench_go.go) and [Erlang](bench_erl.erl) mirror the Alien workload's router, 25 ms ticks, staggered elections, batches of up to 128 entries, and compaction at 256 entries.
- **`scale-100k`, `scale-250k`, `scale-500k`:** Live Alien actors, Go goroutines, Erlang processes, and Node.js async tasks at a barrier. Total wall time is measured directly and reported as a separate median, not the sum of phase medians.
- **`quic`:** [Alien-only](bench_quic_h3.aln) HTTP/3 loopback with no simulated loss: 1,600 GETs and 400 8 KiB echoes. The four SentTree depths time construction and ACK of the oldest half of the packets. There is no matched rival for this workload.

**Network metrics:** The common Alien load generator drives `https`, `https-fresh`, `grpc-tls`, and `grpc-h2c`. It starts the clock after warm-up and checks each echoed ID. The in-process HTTP/3 showcase runs both endpoints on the server CPU mask. Server CPU is the timed sum of per-thread scheduler runtime; VmHWM is peak RSS. In `https-psk`, Alien uses `acr_http_pool`, Go uses `tls.NewLRUClientSessionCache`, and Node.js uses tickets from its TLS `session` event. The measured time includes each native client's work. This test covers resumption, not ticket rotation or single-use policy.

**TLS defaults:** In `https`, `https-fresh`, and `grpc-tls`, the shared client offers `X25519MLKEM768` and `X25519`. The probes report ChaCha20-Poly1305 (`4867`) for Alien and Go and AES-256-GCM (`4866`) for Node.js. The benchmark does not record the negotiated group or isolate a cipher or key-exchange effect. The `https-psk` arms limit key exchange to X25519 and all negotiate AES-128-GCM (`4865`).

## Current results

The scorecard records **155 checksum-verified samples across 31 implemented cells**, no skips or failures, and five samples for each Alien-only QUIC subtest group. Unimplemented arms are `n/a`, not skipped runs. All 15 resumption samples report `psk_resumed=256`, `checksum=32896`, and `tls_cipher=4865`.

Linux 6.16.1 x86-64, AMD EPYC Genoa (166 logical CPUs), Go 1.27.3, Node.js 24.19.0, and Erlang/OTP 26. The two masks (`120,122,124,126` and `128,130,132,134,136,138,140,142`) use 12 distinct physical cores (all 9 Alien non-QUIC arms measured `med/min <= 1.076`, all 6 QUIC subtests `<= 1.087`, and 29 of 30 non-QUIC arms across all languages `<= 1.093`; only Go `grpc-tls` had `med/min = 1.164`, rank unaffected at `1.95x`). Alien leads **9 of 9 ranked workloads (#1 clean sweep)** using the default epoll backend; the [`io_uring` bakeoff](../../../docs/ACR.md#linux-completion-io-bakeoff-w4) is separate.

- **HTTPS keep-alive:** **317,271.57 req/s** (**1.65x** Go), p99 **373.57 us** (**4.15x** lower than Go), and **13,332 KiB** peak server RSS (**-17.3%** lower than Go's **16,116 KiB**).
- **Fresh TLS:** **5,788.03 req/s** (**1.34x** Go), **11,312 KiB** peak RSS (**-23.4%** lower than Go).
- **Resumed TLS (`https-psk`):** **8,055.98 req/s** (**1.58x** Go `5,085.47 req/s`, **7.49x** Node.js), p99 **742.74 us** (**1.96x** lower than Go), and **11,188 KiB** peak RSS (**-22.8%** lower than Go `14,500 KiB`).
- **gRPC over TLS:** **162,203.14 calls/s** (**1.95x** Go), **11,184 KiB** peak RSS (**-30.0%** lower than Go).
- **gRPC over h2c:** **186,968.88 calls/s** (**2.13x** Go), **11,380 KiB** peak RSS (**-24.9%** lower than Go).
- **Raft:** **139,874.03 commits/s** (**1.49x** Go `94,048.57`, **1.57x** Erlang `88,857.46`) at **4,848 KiB** peak RSS (**3.02x** less than Go `14,656 KiB`, **13.1x** less than Erlang `63,652 KiB`).
- **500,000 live actors:** **382.74 ms** total wall time (**2.16x** faster than Node.js, **2.31x** Go).
- **500,000 live actors, peak RAM:** **0.56 KiB/actor** (**2.46x** less than Node.js, **5.05x** Go). Go is faster in the release-to-sum subphase at 100k and 250k, and Node.js is faster at 250k and 500k.

<details>
<summary>Per-language medians</summary>

- **`https`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 317,271.57; 176.46 / 373.57; 246.64; 13,332
  - **Go:** 191,970.69; 245.48 / 1,549.59; 457.60; 16,116
  - **Node.js:** 30,512.68; 1,964.82 / 3,497.61; 1,029.29; 97,416
- **`https-fresh`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 5,788.03; 661.99 / 1,012.67; 78.58; 11,312
  - **Go:** 4,313.70; 860.50 / 1,389.83; 115.19; 14,764
  - **Node.js:** 1,258.74; 3,033.06 / 4,801.39; 216.24; 74,820
- **`https-psk`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 8,055.98; 458.18 / 742.74; 53.21; 11,188
  - **Go:** 5,085.47; 727.79 / 1,458.32; 80.52; 14,500
  - **Node.js:** 1,075.25; 3,534.47 / 5,235.97; 185.71; 74,644
- **`grpc-tls`:**
  - **Metrics:** calls/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 162,203.14; 361.76 / 665.75; 132.22; 11,184
  - **Go:** 83,240.96; 631.84 / 4,145.05; 232.49; 15,980
  - **Node.js:** 26,546.29; 2,045.22 / 5,024.64; 306.22; 121,152
- **`grpc-h2c`:**
  - **Metrics:** calls/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 186,968.88; 296.28 / 699.26; 107.90; 11,380
  - **Go:** 87,676.95; 681.89 / 1,643.82; 240.24; 15,156
  - **Node.js:** 31,001.87; 1,894.53 / 4,425.06; 276.24; 116,256
- **`raft`:**
  - **Metrics:** commits/s; commit wall / election (ms); CPU (ms); peak RSS (KiB)
  - **Alien:** 139,874.03; 7.32 / 152.32; 13.64; 4,848
  - **Go:** 94,048.57; 10.89 / 153.74; 16.08; 14,656
  - **Erlang:** 88,857.46; 11.52 / 164.33; 21.54; 63,652
- **`scale-100k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 89.88; 66.23 / 27.41; 230.85; 64,844; 0.65
  - **Go:** 162.12; 138.63 / 23.50; 368.61; 291,680; 2.92
  - **Node.js:** 175.00; 140.76 / 34.73; 396.67; 223,184; 2.23
  - **Erlang:** 349.90; 243.08 / 106.05; 789.26; 348,160; 3.48
- **`scale-250k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 203.22; 117.13 / 79.93; 614.25; 154,092; 0.62
  - **Go:** 413.84; 355.18 / 63.03; 930.67; 716,672; 2.87
  - **Node.js:** 397.17; 328.45 / 67.93; 850.82; 442,152; 1.77
  - **Erlang:** 935.00; 651.54 / 280.85; 2,092.58; 774,404; 3.10
- **`scale-500k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 382.74; 222.78 / 162.21; 1,216.11; 282,356; 0.56
  - **Go:** 883.36; 719.91 / 168.42; 2,185.24; 1,426,144; 2.85
  - **Node.js:** 827.42; 705.73 / 121.69; 2,051.69; 694,144; 1.39
  - **Erlang:** 2,007.60; 1,442.81 / 557.06; 4,294.91; 1,458,228; 2.92
- **HTTP/3 showcase (no matched rival):**
  - **GET:** 30,850.18 req/s (126.76 / 212.91 µs p50 / p99)
  - **8 KiB POST echo:** 8,997.70 req/s (426.15 / 744.66 µs p50 / p99)

</details>

### Before and after: Alien medians

The [prior scorecard](https://github.com/alienlang/alien/blob/ee37cf0cf8/bench/acr/proto_bench/results.json) uses base revision `a3bc8eee5f`. This run uses `2a0a6f86c6` on 12 distinct physical cores. These are descriptive comparisons, not causal estimates. Percent changes use unrounded measurements.

<details>
<summary>Comparison with the prior scorecard</summary>

- **`https`:**
  - **req/s:** 237,954.43 to 317,271.57 (+33.33%).
  - **p99 (µs):** 509.48 to 373.57 (-26.68%).
  - **Server CPU (ms):** 382.86 to 246.64 (-35.58%).
  - **Server peak RSS (KiB):** 24,136 to 13,332 (-44.76%).
- **`https-fresh`:**
  - **req/s:** 4,032.86 to 5,788.03 (+43.52%).
  - **p99 (µs):** 1,560.61 to 1,012.67 (-35.11%).
  - **Server CPU (ms):** 110.14 to 78.58 (-28.65%).
  - **Server peak RSS (KiB):** 12,776 to 11,312 (-11.46%).
- **`https-psk`:**
  - **req/s:** 5,816.82 to 8,055.98 (+38.49%).
  - **p99 (µs):** 1,031.83 to 742.74 (-28.02%).
  - **Server CPU (ms):** 75.76 to 53.21 (-29.77%).
  - **Server peak RSS (KiB):** 13,116 to 11,188 (-14.70%).
- **`grpc-tls`:**
  - **calls/s:** 113,420.00 to 162,203.14 (+43.01%).
  - **p99 (µs):** 2,157.60 to 665.75 (-69.14%).
  - **Server CPU (ms):** 178.70 to 132.22 (-26.01%).
  - **Server peak RSS (KiB):** 14,604 to 11,184 (-23.42%).
- **`grpc-h2c`:**
  - **calls/s:** 162,094.98 to 186,968.88 (+15.35%).
  - **p99 (µs):** 798.21 to 699.26 (-12.40%).
  - **Server CPU (ms):** 132.94 to 107.90 (-18.83%).
  - **Server peak RSS (KiB):** 12,692 to 11,380 (-10.34%).
- **`raft`:**
  - **commits/s:** 83,076.82 to 139,874.03 (+68.37%).
  - **Commit wall (ms):** 12.33 to 7.32 (-40.61%).
  - **Election (ms):** 154.82 to 152.32 (-1.61%).
  - **CPU (ms):** 25.97 to 13.64 (-47.48%).
  - **Peak RSS (KiB):** 5,748 to 4,848 (-15.66%).
- **`scale-100k`:**
  - **Total wall (ms):** 147.23 to 89.88 (-38.95%).
  - **Spawn to ready (ms):** 96.22 to 66.23 (-31.17%).
  - **Release to sum (ms):** 45.34 to 27.41 (-39.54%).
  - **CPU (ms):** 434.06 to 230.85 (-46.82%).
  - **Peak KiB/actor:** 0.73 to 0.65 (-10.72%).
- **`scale-250k`:**
  - **Total wall (ms):** 325.52 to 203.22 (-37.57%).
  - **Spawn to ready (ms):** 206.38 to 117.13 (-43.25%).
  - **Release to sum (ms):** 116.61 to 79.93 (-31.45%).
  - **CPU (ms):** 1,097.00 to 614.25 (-44.01%).
  - **Peak KiB/actor:** 0.67 to 0.62 (-8.46%).
- **`scale-500k`:**
  - **Total wall (ms):** 663.38 to 382.74 (-42.30%).
  - **Spawn to ready (ms):** 418.90 to 222.78 (-46.82%).
  - **Release to sum (ms):** 242.34 to 162.21 (-33.06%).
  - **CPU (ms):** 2,326.67 to 1,216.11 (-47.73%).
  - **Peak KiB/actor:** 0.63 to 0.56 (-9.82%).
- **`quic`:**
  - **HTTP/3 GET req/s:** 21,453.84 to 30,850.18 (+43.80%).
  - **HTTP/3 8 KiB echo req/s:** 7,493.88 to 8,997.70 (+20.07%).
  - **SentTree construction + ACK depth 128 (ms):** 0.13 to 0.10 (-20.49%).
  - **SentTree construction + ACK depth 512 (ms):** 0.17 to 0.16 (-2.63%).
  - **SentTree construction + ACK depth 2,048 (ms):** 1.00 to 0.85 (-15.00%).
  - **SentTree construction + ACK depth 8,192 (ms):** 7.96 to 4.37 (-45.13%).

</details>
