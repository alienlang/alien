# ACR Protocol & Scale Benchmarks (Alien vs Go, Node.js, Erlang)

The default suite runs ten workloads, including TLS 1.3 session resumption (`https-psk`). It takes five samples per implemented workload/language cell. The [six-language concurrency suite](../conc_bench/README.md) covers actor ping-pong, ring, fan-out, churn, and plaintext HTTP/1.1.

## Reproduce

On Linux x86-64 with `/proc`, use a clean checkout of `91b2476e24` and install the [native bootstrap compiler](../../../docs/language-intro.md#quickstart). Run from the repository root:

```sh
make -j4 compiler NO_CACHE=1 && make -j4 tools
SERVER_CPUS=144,146,148,150
CLIENT_CPUS=128,132,134,138,140,142,54,66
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
- **`quic`:** [Alien-only](bench_quic_h3.aln) HTTP/3 loopback with no simulated loss: 1,600 GETs and 400 8 KiB echoes. The four SentTree depths time construction and ACK of the oldest half of the packets. Two more rows, newer than the results below, time 200,000 decodes of a payload that ends in six PADDING bytes, alone and after a PING. There is no matched rival for this workload.

**Network metrics:** The common Alien load generator drives `https`, `https-fresh`, `grpc-tls`, and `grpc-h2c`. It starts the clock after warm-up and checks each echoed ID. The in-process HTTP/3 showcase runs both endpoints on the server CPU mask. Server CPU is the timed sum of per-thread scheduler runtime; VmHWM is peak RSS. In `https-psk`, Alien uses `acr_http_pool`, Go uses `tls.NewLRUClientSessionCache`, and Node.js uses tickets from its TLS `session` event. The measured time includes each native client's work. This test covers resumption, not ticket rotation or single-use policy.

**TLS defaults:** In `https`, `https-fresh`, and `grpc-tls`, the shared client offers `X25519MLKEM768` and `X25519`. The probes report ChaCha20-Poly1305 (`4867`) for Alien and Go and AES-256-GCM (`4866`) for Node.js. The benchmark does not record the negotiated group or isolate a cipher or key-exchange effect. The `https-psk` arms limit key exchange to X25519 and all negotiate AES-128-GCM (`4865`).

## Current results

The scorecard records **155 checksum-verified samples across 31 implemented cells**, no skips or failures, and five samples for each Alien-only QUIC subtest group. Unimplemented arms are `n/a`, not skipped runs. All 15 resumption samples report `psk_resumed=256`, `checksum=32896`, and `tls_cipher=4865`.

Linux 6.16.1 x86-64, AMD EPYC Genoa (166 logical CPUs), Go 1.27.3, Node.js 24.19.0, and Erlang/OTP 26 (`91b2476e24`). The two masks (`144,146,148,150` and `128,132,134,138,140,142,54,66`) use 12 distinct sibling-clean physical cores (all **30 ranked cells** measured `med/min <= 1.096`, plus the unranked Alien-only QUIC cell `quic_ack_senttree-128` at `med/min = 1.118`, cleanly inside the `1.15` quiet-window bound). Alien leads **9 of 9 ranked workloads (#1 clean sweep)** using the default epoll backend; the [`io_uring` bakeoff](../../../docs/acr.md#linux-completion-io-bakeoff-w4) is separate.

- **HTTPS keep-alive:** **342,627.78 req/s** (**1.66x** Go), p99 **361.18 us** (**3.80x** lower than Go), and **13,328 KiB** peak server RSS (**-17.6%** lower than Go's **16,184 KiB**).
- **Fresh TLS:** **5,500.79 req/s** (**1.33x** Go), **12,624 KiB** peak RSS (**-15.2%** lower than Go).
- **Resumed TLS (`https-psk`):** **7,603.21 req/s** (**1.58x** Go `4,801.06 req/s`, **7.15x** Node.js), p99 **768.24 us** (**2.06x** lower than Go), and **12,328 KiB** peak RSS (**-16.5%** lower than Go `14,764 KiB`).
- **gRPC over TLS:** **166,707.14 calls/s** (**1.75x** Go), **11,612 KiB** peak RSS (**-27.6%** lower than Go).
- **gRPC over h2c:** **212,718.31 calls/s** (**2.40x** Go), **11,784 KiB** peak RSS (**-23.2%** lower than Go).
- **Raft:** **135,967.91 commits/s** (**1.43x** Go `94,872.99`, **1.61x** Erlang `84,541.94`) at **5,280 KiB** peak RSS (**2.78x** less than Go `14,664 KiB`, **12.1x** less than Erlang `63,760 KiB`).
- **500,000 live actors:** **399.69 ms** total wall time (**2.00x** faster than Node.js, **2.18x** Go).
- **500,000 live actors, peak RAM:** **0.57 KiB/actor** (**2.45x** less than Node.js, **5.04x** Go). Go is faster in the release-to-sum subphase at 100k and 500k, and Node.js is faster at 250k and 500k.

<details>
<summary>Per-language medians</summary>

- **`https`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 342,627.78; 168.02 / 361.18; 240.88; 13,328
  - **Go:** 206,798.99; 228.70 / 1,371.09; 436.38; 16,184
  - **Node.js:** 30,869.79; 1,923.07 / 2,925.62; 1,006.35; 96,484
- **`https-fresh`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 5,500.79; 689.15 / 1,022.17; 80.15; 12,624
  - **Go:** 4,124.58; 890.51 / 1,584.89; 115.97; 14,892
  - **Node.js:** 1,252.57; 3,098.08 / 4,613.92; 220.06; 74,244
- **`https-psk`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 7,603.21; 471.45 / 768.24; 54.08; 12,328
  - **Go:** 4,801.06; 766.75 / 1,584.33; 80.95; 14,764
  - **Node.js:** 1,063.44; 3,584.07 / 5,719.56; 189.75; 74,092
- **`grpc-tls`:**
  - **Metrics:** calls/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 166,707.14; 354.14 / 566.15; 131.15; 11,612
  - **Go:** 95,509.30; 598.70 / 1,465.72; 225.88; 16,032
  - **Node.js:** 25,698.82; 2,122.34 / 5,122.30; 314.77; 119,560
- **`grpc-h2c`:**
  - **Metrics:** calls/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 212,718.31; 284.71 / 474.78; 103.15; 11,784
  - **Go:** 88,757.48; 632.56 / 1,608.08; 232.14; 15,344
  - **Node.js:** 31,395.94; 1,874.90 / 4,145.25; 273.28; 116,468
- **`raft`:**
  - **Metrics:** commits/s; commit wall / election (ms); CPU (ms); peak RSS (KiB)
  - **Alien:** 135,967.91; 7.53 / 152.70; 14.42; 5,280
  - **Go:** 94,872.99; 10.79 / 153.99; 15.70; 14,664
  - **Erlang:** 84,541.94; 12.11 / 164.79; 21.88; 63,760
- **`scale-100k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 93.28; 62.02 / 31.06; 246.86; 65,620; 0.66
  - **Go:** 158.38; 135.36 / 23.87; 370.37; 291,764; 2.92
  - **Node.js:** 173.35; 138.22 / 34.06; 391.25; 223,120; 2.23
  - **Erlang:** 350.15; 240.40 / 107.95; 799.19; 349,444; 3.49
- **`scale-250k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 207.31; 124.50 / 80.18; 621.03; 154,232; 0.62
  - **Go:** 422.58; 340.62 / 81.04; 1,051.46; 717,448; 2.87
  - **Node.js:** 391.08; 322.00 / 69.09; 852.09; 442,264; 1.77
  - **Erlang:** 922.89; 645.14 / 279.06; 2,038.29; 771,884; 3.09
- **`scale-500k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 399.69; 226.80 / 167.49; 1,276.44; 282,792; 0.57
  - **Go:** 871.47; 705.05 / 165.02; 2,080.07; 1,425,776; 2.85
  - **Node.js:** 798.70; 677.62 / 120.95; 1,985.07; 693,816; 1.39
  - **Erlang:** 1,984.85; 1,428.88 / 545.58; 4,230.86; 1,459,776; 2.92
- **HTTP/3 showcase (no matched rival):**
  - **GET:** 30,589.48 req/s (128.84 / 207.52 µs p50 / p99)
  - **8 KiB POST echo:** 9,331.39 req/s (414.46 / 695.87 µs p50 / p99)

</details>

### Before and after: Alien medians

The [prior scorecard](https://github.com/alienlang/alien/blob/31d065bfed/bench/acr/proto_bench/results.json) uses base revision `373618eff8`. This run uses `91b2476e24` on 12 distinct sibling-clean physical cores. These are descriptive comparisons, not causal estimates. Percent changes use unrounded measurements.

<details>
<summary>Comparison with the prior scorecard</summary>

- **`https`:**
  - **req/s:** 237,954.43 to 342,627.78 (+43.99%).
  - **p99 (µs):** 509.48 to 361.18 (-29.11%).
  - **Server CPU (ms):** 382.86 to 240.88 (-37.08%).
  - **Server peak RSS (KiB):** 24,136 to 13,328 (-44.78%).
- **`https-fresh`:**
  - **req/s:** 4,032.86 to 5,500.79 (+36.40%).
  - **p99 (µs):** 1,560.61 to 1,022.17 (-34.50%).
  - **Server CPU (ms):** 110.14 to 80.15 (-27.23%).
  - **Server peak RSS (KiB):** 12,776 to 12,624 (-1.19%).
- **`https-psk`:**
  - **req/s:** 5,816.82 to 7,603.21 (+30.71%).
  - **p99 (µs):** 1,031.83 to 768.24 (-25.55%).
  - **Server CPU (ms):** 75.76 to 54.08 (-28.61%).
  - **Server peak RSS (KiB):** 13,116 to 12,328 (-6.01%).
- **`grpc-tls`:**
  - **calls/s:** 113,420.00 to 166,707.14 (+46.98%).
  - **p99 (µs):** 2,157.60 to 566.15 (-73.76%).
  - **Server CPU (ms):** 178.70 to 131.15 (-26.61%).
  - **Server peak RSS (KiB):** 14,604 to 11,612 (-20.49%).
- **`grpc-h2c`:**
  - **calls/s:** 162,094.98 to 212,718.31 (+31.23%).
  - **p99 (µs):** 798.21 to 474.78 (-40.52%).
  - **Server CPU (ms):** 132.94 to 103.15 (-22.41%).
  - **Server peak RSS (KiB):** 12,692 to 11,784 (-7.15%).
- **`raft`:**
  - **commits/s:** 83,076.82 to 135,967.91 (+63.67%).
  - **Commit wall (ms):** 12.33 to 7.53 (-38.92%).
  - **Election (ms):** 154.82 to 152.70 (-1.37%).
  - **CPU (ms):** 25.97 to 14.42 (-44.49%).
  - **Peak RSS (KiB):** 5,748 to 5,280 (-8.14%).
- **`scale-100k`:**
  - **Total wall (ms):** 147.23 to 93.28 (-36.64%).
  - **Spawn to ready (ms):** 96.22 to 62.02 (-35.54%).
  - **Release to sum (ms):** 45.34 to 31.06 (-31.49%).
  - **CPU (ms):** 434.06 to 246.86 (-43.13%).
  - **Peak KiB/actor:** 0.73 to 0.66 (-9.59%).
- **`scale-250k`:**
  - **Total wall (ms):** 325.52 to 207.31 (-36.31%).
  - **Spawn to ready (ms):** 206.38 to 124.50 (-39.67%).
  - **Release to sum (ms):** 116.61 to 80.18 (-31.24%).
  - **CPU (ms):** 1,097.00 to 621.03 (-43.39%).
  - **Peak KiB/actor:** 0.67 to 0.62 (-7.46%).
- **`scale-500k`:**
  - **Total wall (ms):** 663.38 to 399.69 (-39.75%).
  - **Spawn to ready (ms):** 418.90 to 226.80 (-45.86%).
  - **Release to sum (ms):** 242.34 to 167.49 (-30.89%).
  - **CPU (ms):** 2,326.67 to 1,276.44 (-45.14%).
  - **Peak KiB/actor:** 0.63 to 0.57 (-9.52%).
- **`quic`:**
  - **HTTP/3 GET req/s:** 21,453.84 to 30,589.48 (+42.58%).
  - **HTTP/3 8 KiB echo req/s:** 7,493.88 to 9,331.39 (+24.52%).
  - **SentTree construction + ACK depth 128 (ms):** 0.13 to 0.11 (-11.83%).
  - **SentTree construction + ACK depth 512 (ms):** 0.17 to 0.16 (-6.15%).
  - **SentTree construction + ACK depth 2,048 (ms):** 1.00 to 0.83 (-16.65%).
  - **SentTree construction + ACK depth 8,192 (ms):** 7.96 to 4.19 (-47.37%).

</details>
