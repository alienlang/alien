# ACR Protocol & Scale Benchmarks (Alien vs Go, Node.js, Erlang)

The default suite runs ten workloads, including TLS 1.3 session resumption (`https-psk`). It takes five samples per implemented workload/language cell. The [six-language concurrency suite](../conc_bench/README.md) covers actor ping-pong, ring, fan-out, churn, and plaintext HTTP/1.1.

## Reproduce

On Linux x86-64 with `/proc`, use a clean checkout of `a4e24d6433` and install the [native bootstrap compiler](../../../docs/language-intro.md#quickstart). Run from the repository root:

```sh
make -j4 compiler NO_CACHE=1 && make -j4 tools
SERVER_CPUS=144,146,148,150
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

Linux 6.16.1 x86-64, AMD EPYC Genoa (166 logical CPUs), Go 1.27.3, Node.js 24.19.0, and Erlang/OTP 26. The two masks (`144,146,148,150` and `128,130,132,134,136,138,140,142`) use 12 distinct physical cores (all 9 Alien non-QUIC arms measured `med/min <= 1.105`; three arms in `results.json` exceeded `1.15` without affecting rank: `scale-500k` Node.js `med/min = 1.164` [`784.46 / 674.20 ms`], and Alien-only unranked `quic.quic_ack_senttree-{128,512}` at `1.457` and `1.734`). Alien leads **9 of 9 ranked workloads (#1 clean sweep)** using the default epoll backend; the [`io_uring` bakeoff](../../../docs/ACR.md#linux-completion-io-bakeoff-w4) is separate.

- **HTTPS keep-alive:** **335,306.84 req/s** (**1.73x** Go), p99 **358.46 us** (**4.35x** lower than Go), and **13,340 KiB** peak server RSS (**-17.9%** lower than Go's **16,248 KiB**).
- **Fresh TLS:** **5,764.56 req/s** (**1.36x** Go), **11,848 KiB** peak RSS (**-20.3%** lower than Go).
- **Resumed TLS (`https-psk`):** **8,142.26 req/s** (**1.58x** Go `5,155.71 req/s`, **7.55x** Node.js), p99 **714.46 us** (**2.02x** lower than Go), and **11,952 KiB** peak RSS (**-20.6%** lower than Go `15,044 KiB`).
- **gRPC over TLS:** **169,749.06 calls/s** (**1.72x** Go), **11,496 KiB** peak RSS (**-27.1%** lower than Go).
- **gRPC over h2c:** **197,301.15 calls/s** (**2.27x** Go), **11,584 KiB** peak RSS (**-23.3%** lower than Go).
- **Raft:** **139,206.96 commits/s** (**1.49x** Go `93,409.31`, **1.55x** Erlang `89,721.17`) at **5,224 KiB** peak RSS (**2.84x** less than Go `14,820 KiB`, **12.2x** less than Erlang `63,752 KiB`).
- **500,000 live actors:** **381.78 ms** total wall time (**2.05x** faster than Node.js, **2.11x** Go).
- **500,000 live actors, peak RAM:** **0.57 KiB/actor** (**2.45x** less than Node.js, **5.04x** Go). Go is faster in the release-to-sum subphase at 100k, 250k, and 500k, and Node.js is faster at 250k and 500k.

<details>
<summary>Per-language medians</summary>

- **`https`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 335,306.84; 165.15 / 358.46; 236.52; 13,340
  - **Go:** 193,393.14; 230.72 / 1,557.55; 444.44; 16,248
  - **Node.js:** 31,185.50; 1,916.20 / 3,089.53; 1,016.28; 96,184
- **`https-fresh`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 5,764.56; 667.74 / 1,187.64; 79.17; 11,848
  - **Go:** 4,234.84; 870.34 / 1,438.46; 116.09; 14,872
  - **Node.js:** 1,257.66; 3,074.09 / 4,122.36; 218.01; 74,432
- **`https-psk`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 8,142.26; 451.65 / 714.46; 52.70; 11,952
  - **Go:** 5,155.71; 709.77 / 1,441.51; 80.53; 15,044
  - **Node.js:** 1,079.01; 3,564.55 / 5,002.70; 187.46; 74,036
- **`grpc-tls`:**
  - **Metrics:** calls/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 169,749.06; 355.64 / 648.86; 127.58; 11,496
  - **Go:** 98,426.95; 578.41 / 1,432.12; 217.59; 15,776
  - **Node.js:** 26,260.08; 2,091.15 / 4,836.23; 307.25; 120,784
- **`grpc-h2c`:**
  - **Metrics:** calls/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 197,301.15; 286.70 / 585.95; 103.48; 11,584
  - **Go:** 86,851.93; 669.65 / 1,656.14; 241.01; 15,108
  - **Node.js:** 31,527.68; 1,873.02 / 4,303.31; 271.09; 116,148
- **`raft`:**
  - **Metrics:** commits/s; commit wall / election (ms); CPU (ms); peak RSS (KiB)
  - **Alien:** 139,206.96; 7.36 / 152.54; 14.09; 5,224
  - **Go:** 93,409.31; 10.96 / 154.06; 15.88; 14,820
  - **Erlang:** 89,721.17; 11.41 / 164.78; 21.10; 63,752
- **`scale-100k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 98.78; 66.27 / 29.81; 232.47; 65,244; 0.65
  - **Go:** 159.73; 133.96 / 23.08; 373.86; 291,912; 2.92
  - **Node.js:** 170.08; 135.80 / 34.17; 388.08; 223,136; 2.23
  - **Erlang:** 340.47; 235.00 / 106.10; 782.75; 348,204; 3.48
- **`scale-250k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 205.14; 121.14 / 80.78; 608.55; 154,388; 0.62
  - **Go:** 420.75; 342.68 / 64.37; 953.18; 716,856; 2.87
  - **Node.js:** 388.62; 318.99 / 68.03; 848.06; 442,916; 1.77
  - **Erlang:** 909.77; 639.75 / 273.55; 2,054.87; 774,112; 3.10
- **`scale-500k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 381.78; 231.00 / 161.97; 1,220.52; 282,592; 0.57
  - **Go:** 805.06; 689.44 / 112.93; 1,832.53; 1,424,956; 2.85
  - **Node.js:** 784.46; 665.67 / 120.96; 1,992.59; 693,228; 1.39
  - **Erlang:** 1,965.56; 1,415.46 / 549.02; 4,246.46; 1,458,124; 2.92
- **HTTP/3 showcase (no matched rival):**
  - **GET:** 30,193.54 req/s (129.87 / 214.31 µs p50 / p99)
  - **8 KiB POST echo:** 9,204.57 req/s (407.82 / 716.55 µs p50 / p99)

</details>

### Before and after: Alien medians

The [prior scorecard](https://github.com/alienlang/alien/blob/ee37cf0cf8/bench/acr/proto_bench/results.json) uses base revision `a3bc8eee5f`. This run uses `a4e24d6433` on 12 distinct physical cores. These are descriptive comparisons, not causal estimates. Percent changes use unrounded measurements.

<details>
<summary>Comparison with the prior scorecard</summary>

- **`https`:**
  - **req/s:** 237,954.43 to 335,306.84 (+40.91%).
  - **p99 (µs):** 509.48 to 358.46 (-29.64%).
  - **Server CPU (ms):** 382.86 to 236.52 (-38.22%).
  - **Server peak RSS (KiB):** 24,136 to 13,340 (-44.73%).
- **`https-fresh`:**
  - **req/s:** 4,032.86 to 5,764.56 (+42.94%).
  - **p99 (µs):** 1,560.61 to 1,187.64 (-23.90%).
  - **Server CPU (ms):** 110.14 to 79.17 (-28.12%).
  - **Server peak RSS (KiB):** 12,776 to 11,848 (-7.26%).
- **`https-psk`:**
  - **req/s:** 5,816.82 to 8,142.26 (+39.98%).
  - **p99 (µs):** 1,031.83 to 714.46 (-30.76%).
  - **Server CPU (ms):** 75.76 to 52.70 (-30.44%).
  - **Server peak RSS (KiB):** 13,116 to 11,952 (-8.87%).
- **`grpc-tls`:**
  - **calls/s:** 113,420.00 to 169,749.06 (+49.66%).
  - **p99 (µs):** 2,157.60 to 648.86 (-69.93%).
  - **Server CPU (ms):** 178.70 to 127.58 (-28.61%).
  - **Server peak RSS (KiB):** 14,604 to 11,496 (-21.28%).
- **`grpc-h2c`:**
  - **calls/s:** 162,094.98 to 197,301.15 (+21.72%).
  - **p99 (µs):** 798.21 to 585.95 (-26.59%).
  - **Server CPU (ms):** 132.94 to 103.48 (-22.16%).
  - **Server peak RSS (KiB):** 12,692 to 11,584 (-8.73%).
- **`raft`:**
  - **commits/s:** 83,076.82 to 139,206.96 (+67.56%).
  - **Commit wall (ms):** 12.33 to 7.36 (-40.32%).
  - **Election (ms):** 154.82 to 152.54 (-1.48%).
  - **CPU (ms):** 25.97 to 14.09 (-45.73%).
  - **Peak RSS (KiB):** 5,748 to 5,224 (-9.12%).
- **`scale-100k`:**
  - **Total wall (ms):** 147.23 to 98.78 (-32.91%).
  - **Spawn to ready (ms):** 96.22 to 66.27 (-31.12%).
  - **Release to sum (ms):** 45.34 to 29.81 (-34.26%).
  - **CPU (ms):** 434.06 to 232.47 (-46.44%).
  - **Peak KiB/actor:** 0.73 to 0.65 (-10.17%).
- **`scale-250k`:**
  - **Total wall (ms):** 325.52 to 205.14 (-36.98%).
  - **Spawn to ready (ms):** 206.38 to 121.14 (-41.30%).
  - **Release to sum (ms):** 116.61 to 80.78 (-30.73%).
  - **CPU (ms):** 1,097.00 to 608.55 (-44.53%).
  - **Peak KiB/actor:** 0.67 to 0.62 (-8.28%).
- **`scale-500k`:**
  - **Total wall (ms):** 663.38 to 381.78 (-42.45%).
  - **Spawn to ready (ms):** 418.90 to 231.00 (-44.86%).
  - **Release to sum (ms):** 242.34 to 161.97 (-33.17%).
  - **CPU (ms):** 2,326.67 to 1,220.52 (-47.54%).
  - **Peak KiB/actor:** 0.63 to 0.57 (-9.75%).
- **`quic`:**
  - **HTTP/3 GET req/s:** 21,453.84 to 30,193.54 (+40.74%).
  - **HTTP/3 8 KiB echo req/s:** 7,493.88 to 9,204.57 (+22.83%).
  - **SentTree construction + ACK depth 128 (ms):** 0.13 to 0.16 (+23.01%).
  - **SentTree construction + ACK depth 512 (ms):** 0.17 to 0.26 (+54.92%).
  - **SentTree construction + ACK depth 2,048 (ms):** 1.00 to 0.83 (-17.14%).
  - **SentTree construction + ACK depth 8,192 (ms):** 7.96 to 4.20 (-47.23%).

</details>
