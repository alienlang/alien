# ACR Protocol & Scale Benchmarks (Alien vs Go, Node.js, Erlang)

The default suite runs ten workloads, including TLS 1.3 session resumption (`https-psk`). It takes five samples per implemented workload/language cell. The [six-language concurrency suite](../conc_bench/README.md) covers actor ping-pong, ring, fan-out, churn, and plaintext HTTP/1.1.

## Reproduce

On Linux x86-64 with `/proc`, use a clean checkout of `a3bc8eee5f` and install the [native bootstrap compiler](../../../docs/language-intro.md#quickstart). Run from the repository root:

```sh
make -j4 compiler NO_CACHE=1 && make -j4 tools
SERVER_CPUS=7,17,29,41
CLIENT_CPUS=51,55,109,113,137,139,141,151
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

Linux 6.16.1 x86-64, AMD EPYC Genoa (166 logical CPUs), Go 1.27.3, Node.js 24.19.0, and Erlang/OTP 26. Each selected logical CPU was below 5% busy in three consecutive 3-second `/proc/stat` windows before launch. The two masks use separate cores as reported by Linux, but active SMT siblings outside the masks mean this is not an exclusive-host measurement. Alien uses the default epoll backend; the [`io_uring` bakeoff](../../../docs/ACR.md#linux-completion-io-bakeoff-w4) is separate.

- **HTTPS keep-alive:** **237,954.43 req/s** (**1.58x** Go). Go uses less peak server RAM (**16,044 KiB** vs Alien's **24,136 KiB**).
- **Fresh TLS:** **4,032.86 req/s** (**1.30x** Go).
- **Resumed TLS:** **5,816.82 req/s** (**1.50x** Go).
- **gRPC over TLS:** **113,420.00 calls/s** (**1.91x** Go).
- **gRPC over h2c:** **162,094.98 calls/s** (**2.55x** Go).
- **Raft:** **83,076.82 commits/s** (**1.33x** Go, **1.49x** Erlang). Go uses less CPU time per commit.
- **500,000 live actors:** **663.38 ms** total wall time (**1.57x** faster than Node.js).
- **500,000 live actors, peak RAM:** **0.63 KiB/actor** (**2.21x** less than Node.js). Node.js is faster in the release-to-sum subphase at all three sizes.

<details>
<summary>Per-language medians</summary>

- **`https`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 237,954.43; 248.32 / 509.48; 382.86; 24,136
  - **Go:** 150,861.14; 295.46 / 1,824.92; 637.80; 16,044
  - **Node.js:** 26,109.95; 2,227.03 / 4,114.93; 1,223.62; 95,176
- **`https-fresh`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 4,032.86; 944.30 / 1,560.61; 110.14; 12,776
  - **Go:** 3,094.79; 1,207.90 / 2,020.44; 158.69; 14,880
  - **Node.js:** 1,095.48; 3,515.64 / 6,398.87; 258.39; 74,444
- **`https-psk`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 5,816.82; 666.36 / 1,031.83; 75.76; 13,116
  - **Go:** 3,887.30; 902.14 / 2,034.59; 101.25; 15,056
  - **Node.js:** 1,014.50; 3,694.83 / 7,416.24; 218.75; 74,256
- **`grpc-tls`:**
  - **Metrics:** calls/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 113,420.00; 448.38 / 2,157.60; 178.70; 14,604
  - **Go:** 59,491.39; 947.64 / 3,257.67; 336.07; 15,644
  - **Node.js:** 22,586.85; 2,405.90 / 6,755.14; 364.92; 119,492
- **`grpc-h2c`:**
  - **Metrics:** calls/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 162,094.98; 355.82 / 798.21; 132.94; 12,692
  - **Go:** 63,534.19; 880.41 / 2,372.78; 341.53; 15,168
  - **Node.js:** 27,333.57; 2,058.34 / 5,608.67; 318.58; 116,040
- **`raft`:**
  - **Metrics:** commits/s; commit wall / election (ms); CPU (ms); peak RSS (KiB)
  - **Alien:** 83,076.82; 12.33 / 154.82; 25.97; 5,748
  - **Go:** 62,668.58; 16.34 / 154.57; 24.86; 14,080
  - **Erlang:** 55,829.77; 18.34 / 164.40; 33.88; 63,740
- **`scale-100k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 147.23; 96.22 / 45.34; 434.06; 72,628; 0.73
  - **Go:** 235.91; 186.23 / 49.45; 640.60; 291,232; 2.91
  - **Node.js:** 229.93; 192.83 / 40.17; 582.57; 223,220; 2.23
  - **Erlang:** 608.06; 365.20 / 233.30; 1,437.55; 356,136; 3.56
- **`scale-250k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 325.52; 206.38 / 116.61; 1,097.00; 168,332; 0.67
  - **Go:** 563.76; 442.22 / 119.48; 1,497.25; 716,744; 2.87
  - **Node.js:** 502.82; 428.37 / 77.01; 1,180.60; 442,940; 1.77
  - **Erlang:** 1,475.23; 893.63 / 574.19; 3,618.85; 785,744; 3.14
- **`scale-500k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 663.38; 418.90 / 242.34; 2,326.67; 313,108; 0.63
  - **Go:** 1,177.51; 899.59 / 260.13; 2,874.92; 1,425,556; 2.85
  - **Node.js:** 1,039.73; 903.74 / 132.52; 2,717.50; 693,060; 1.39
  - **Erlang:** 2,920.59; 1,843.03 / 1,077.56; 7,071.98; 1,481,312; 2.96
- **HTTP/3 showcase (no matched rival):**
  - **GET:** 21,453.84 req/s (177.07 / 350.19 µs p50 / p99)
  - **8 KiB POST echo:** 7,493.88 req/s (504.05 / 1,027.79 µs p50 / p99)

</details>

### Before and after: Alien medians

The [prior scorecard](https://github.com/alienlang/alien/blob/11233e9916/bench/acr/proto_bench/results.json) uses base revision `21cbfab35`. This run uses `a3bc8eee5f` with different CPU masks. These are descriptive comparisons, not causal estimates. Percent changes use unrounded measurements.

<details>
<summary>Comparison with the prior scorecard</summary>

- **`https`:**
  - **req/s:** 240,470.71 to 237,954.43 (-1.05%).
  - **p99 (µs):** 409.32 to 509.48 (+24.47%).
  - **Server CPU (ms):** 384.91 to 382.86 (-0.53%).
  - **Server peak RSS (KiB):** 14,628 to 24,136 (+65.00%).
- **`https-fresh`:**
  - **req/s:** 3,741.52 to 4,032.86 (+7.79%).
  - **p99 (µs):** 1,341.77 to 1,560.61 (+16.31%).
  - **Server CPU (ms):** 129.31 to 110.14 (-14.83%).
  - **Server peak RSS (KiB):** 9,748 to 12,776 (+31.06%).
- **`https-psk`:**
  - **req/s:** 5,353.94 to 5,816.82 (+8.65%).
  - **p99 (µs):** 1,095.21 to 1,031.83 (-5.79%).
  - **Server CPU (ms):** 83.03 to 75.76 (-8.75%).
  - **Server peak RSS (KiB):** 11,600 to 13,116 (+13.07%).
- **`grpc-tls`:**
  - **calls/s:** 138,348.28 to 113,420.00 (-18.02%).
  - **p99 (µs):** 737.11 to 2,157.60 (+192.71%).
  - **Server CPU (ms):** 160.91 to 178.70 (+11.06%).
  - **Server peak RSS (KiB):** 10,788 to 14,604 (+35.37%).
- **`grpc-h2c`:**
  - **calls/s:** 162,741.44 to 162,094.98 (-0.40%).
  - **p99 (µs):** 660.31 to 798.21 (+20.88%).
  - **Server CPU (ms):** 138.06 to 132.94 (-3.71%).
  - **Server peak RSS (KiB):** 8,840 to 12,692 (+43.57%).
- **`raft`:**
  - **commits/s:** 95,010.15 to 83,076.82 (-12.56%).
  - **Commit wall (ms):** 10.78 to 12.33 (+14.36%).
  - **Election (ms):** 154.63 to 154.82 (+0.12%).
  - **CPU (ms):** 20.85 to 25.97 (+24.57%).
  - **Peak RSS (KiB):** 3,144 to 5,748 (+82.82%).
- **`scale-100k`:**
  - **Total wall (ms):** 159.30 to 147.23 (-7.58%).
  - **Spawn to ready (ms):** 106.79 to 96.22 (-9.90%).
  - **Release to sum (ms):** 50.77 to 45.34 (-10.69%).
  - **CPU (ms):** 510.87 to 434.06 (-15.03%).
  - **Peak KiB/actor:** 0.83 to 0.73 (-12.44%).
- **`scale-250k`:**
  - **Total wall (ms):** 317.86 to 325.52 (+2.41%).
  - **Spawn to ready (ms):** 204.99 to 206.38 (+0.68%).
  - **Release to sum (ms):** 114.62 to 116.61 (+1.74%).
  - **CPU (ms):** 1,084.36 to 1,097.00 (+1.17%).
  - **Peak KiB/actor:** 0.73 to 0.67 (-7.54%).
- **`scale-500k`:**
  - **Total wall (ms):** 611.08 to 663.38 (+8.56%).
  - **Spawn to ready (ms):** 379.90 to 418.90 (+10.27%).
  - **Release to sum (ms):** 219.78 to 242.34 (+10.26%).
  - **CPU (ms):** 2,127.86 to 2,326.67 (+9.34%).
  - **Peak KiB/actor:** 0.65 to 0.63 (-4.26%).
- **`quic`:**
  - **HTTP/3 GET req/s:** 13,153.26 to 21,453.84 (+63.11%).
  - **HTTP/3 8 KiB echo req/s:** 5,133.91 to 7,493.88 (+45.97%).
  - **SentTree construction + ACK depth 128 (ms):** 0.12 to 0.13 (+8.88%).
  - **SentTree construction + ACK depth 512 (ms):** 0.20 to 0.17 (-16.46%).
  - **SentTree construction + ACK depth 2,048 (ms):** 0.99 to 1.00 (+1.68%).
  - **SentTree construction + ACK depth 8,192 (ms):** 7.14 to 7.96 (+11.44%).

</details>
