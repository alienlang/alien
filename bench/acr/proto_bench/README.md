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

Linux 6.16.1 x86-64, AMD EPYC Genoa (166 logical CPUs), Go 1.27.3, Node.js 24.19.0, and Erlang/OTP 26. The two masks (`120,122,124,126` and `128,130,132,134,136,138,140,142`) use 12 distinct physical cores (all 30 non-QUIC timed arms and all 6 QUIC subtests measured `med/min <= 1.122`). Alien uses the default epoll backend; the [`io_uring` bakeoff](../../../docs/ACR.md#linux-completion-io-bakeoff-w4) is separate.

- **HTTPS keep-alive:** **299,816.92 req/s** (**1.71x** Go), p99 **409.18 us** (**3.99x** lower than Go), and **13,292 KiB** peak server RSS (**-17.5%** lower than Go's **16,116 KiB**).
- **Fresh TLS:** **3,542.10 req/s** (**1.09x** Go), **10,916 KiB** peak RSS (**-26.1%** lower than Go).
- **Resumed TLS (Active WIP):** **4,079.44 req/s** (**4.17x** Node.js, trailing Go `4,994.86 req/s` by `-18.3%`, while using less peak RSS `13,040` vs `14,428 KiB`).
- **gRPC over TLS:** **172,262.14 calls/s** (**1.88x** Go), **11,028 KiB** peak RSS (**-29.7%** lower than Go).
- **gRPC over h2c:** **200,303.87 calls/s** (**2.14x** Go), **11,264 KiB** peak RSS (**-25.8%** lower than Go).
- **Raft (Active WIP):** **79,113.35 commits/s** at **4,780 KiB** peak RSS (**3.04x** less than Go `14,528 KiB`, **13.4x** less than Erlang `64,168 KiB`; trailing Go `97,515.95` and Erlang `86,875.20 commits/s`).
- **500,000 live actors:** **383.64 ms** total wall time (**2.13x** faster than Node.js, **2.18x** Go).
- **500,000 live actors, peak RAM:** **0.63 KiB/actor** (**2.21x** less than Node.js, **4.54x** Go). Go is faster in the release-to-sum subphase at all three sizes, and Node.js is faster at 250k and 500k.

<details>
<summary>Per-language medians</summary>

- **`https`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 299,816.92; 187.84 / 409.18; 264.41; 13,292
  - **Go:** 175,530.98; 261.81 / 1,632.98; 470.25; 16,116
  - **Node.js:** 29,710.76; 2,035.82 / 3,173.60; 1,098.18; 97,628
- **`https-fresh`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 3,542.10; 1,055.03 / 1,605.79; 121.66; 10,916
  - **Go:** 3,253.93; 1,146.67 / 1,794.16; 120.69; 14,780
  - **Node.js:** 1,246.84; 3,120.43 / 4,287.20; 220.15; 75,224
- **`https-psk`:**
  - **Metrics:** req/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 4,079.44; 899.96 / 1,541.15; 99.30; 13,040
  - **Go:** 4,994.86; 743.07 / 1,415.84; 80.69; 14,428
  - **Node.js:** 977.78; 3,672.78 / 5,550.14; 193.07; 74,780
- **`grpc-tls`:**
  - **Metrics:** calls/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 172,262.14; 354.97 / 680.64; 128.06; 11,028
  - **Go:** 91,518.17; 618.30 / 1,607.69; 232.60; 15,692
  - **Node.js:** 26,233.94; 2,084.96 / 4,832.03; 307.44; 120,516
- **`grpc-h2c`:**
  - **Metrics:** calls/s; p50 / p99 (µs); server CPU (ms); server peak RSS (KiB)
  - **Alien:** 200,303.87; 296.20 / 573.39; 107.57; 11,264
  - **Go:** 93,738.63; 641.58 / 1,407.67; 229.87; 15,188
  - **Node.js:** 32,307.11; 1,848.45 / 4,343.55; 269.16; 116,148
- **`raft`:**
  - **Metrics:** commits/s; commit wall / election (ms); CPU (ms); peak RSS (KiB)
  - **Alien:** 79,113.35; 12.94 / 152.39; 20.60; 4,780
  - **Go:** 97,515.95; 10.50 / 153.68; 15.15; 14,528
  - **Erlang:** 86,875.20; 11.79 / 164.60; 21.76; 64,168
- **`scale-100k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 88.70; 58.49 / 30.44; 235.41; 71,292; 0.71
  - **Go:** 159.00; 135.51 / 23.72; 357.90; 291,516; 2.92
  - **Node.js:** 167.47; 133.91 / 33.89; 389.26; 223,168; 2.23
  - **Erlang:** 350.29; 240.47 / 109.82; 795.99; 348,164; 3.48
- **`scale-250k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 205.97; 124.05 / 77.87; 611.70; 169,864; 0.68
  - **Go:** 429.98; 342.18 / 67.86; 987.37; 716,880; 2.87
  - **Node.js:** 394.76; 327.21 / 68.06; 873.54; 442,152; 1.77
  - **Erlang:** 962.55; 662.72 / 289.87; 2,135.05; 771,788; 3.09
- **`scale-500k`:**
  - **Metrics:** total wall (ms); spawn / sum (ms); CPU (ms); peak RSS (KiB); KiB/actor
  - **Alien:** 383.64; 223.12 / 160.52; 1,210.84; 313,672; 0.63
  - **Go:** 836.88; 690.94 / 125.08; 1,948.72; 1,425,040; 2.85
  - **Node.js:** 816.19; 678.14 / 129.73; 2,046.93; 694,120; 1.39
  - **Erlang:** 2,017.80; 1,448.78 / 557.16; 4,302.64; 1,463,452; 2.93
- **HTTP/3 showcase (no matched rival):**
  - **GET:** 30,881.56 req/s (126.19 / 222.72 µs p50 / p99)
  - **8 KiB POST echo:** 9,211.39 req/s (415.93 / 721.54 µs p50 / p99)

</details>

### Before and after: Alien medians

The [prior scorecard](https://github.com/alienlang/alien/blob/ee37cf0cf8/bench/acr/proto_bench/results.json) uses base revision `a3bc8eee5f`. This run uses `0bfd71769f` on 12 distinct physical cores. These are descriptive comparisons, not causal estimates. Percent changes use unrounded measurements.

<details>
<summary>Comparison with the prior scorecard</summary>

- **`https`:**
  - **req/s:** 237,954.43 to 299,816.92 (+26.00%).
  - **p99 (µs):** 509.48 to 409.18 (-19.69%).
  - **Server CPU (ms):** 382.86 to 264.41 (-30.94%).
  - **Server peak RSS (KiB):** 24,136 to 13,292 (-44.93%).
- **`https-fresh`:**
  - **req/s:** 4,032.86 to 3,542.10 (-12.17%).
  - **p99 (µs):** 1,560.61 to 1,605.79 (+2.89%).
  - **Server CPU (ms):** 110.14 to 121.66 (+10.46%).
  - **Server peak RSS (KiB):** 12,776 to 10,916 (-14.56%).
- **`https-psk`:**
  - **req/s:** 5,816.82 to 4,079.44 (-29.87%, Active WIP).
  - **p99 (µs):** 1,031.83 to 1,541.15 (+49.36%).
  - **Server CPU (ms):** 75.76 to 99.30 (+31.06%).
  - **Server peak RSS (KiB):** 13,116 to 13,040 (-0.58%).
- **`grpc-tls`:**
  - **calls/s:** 113,420.00 to 172,262.14 (+51.88%).
  - **p99 (µs):** 2,157.60 to 680.64 (-68.45%).
  - **Server CPU (ms):** 178.70 to 128.06 (-28.34%).
  - **Server peak RSS (KiB):** 14,604 to 11,028 (-24.49%).
- **`grpc-h2c`:**
  - **calls/s:** 162,094.98 to 200,303.87 (+23.57%).
  - **p99 (µs):** 798.21 to 573.39 (-28.17%).
  - **Server CPU (ms):** 132.94 to 107.57 (-19.08%).
  - **Server peak RSS (KiB):** 12,692 to 11,264 (-11.25%).
- **`raft`:**
  - **commits/s:** 83,076.82 to 79,113.35 (-4.77%, Active WIP).
  - **Commit wall (ms):** 12.33 to 12.94 (+5.01%).
  - **Election (ms):** 154.82 to 152.39 (-1.57%).
  - **CPU (ms):** 25.97 to 20.60 (-20.69%).
  - **Peak RSS (KiB):** 5,748 to 4,780 (-16.84%).
- **`scale-100k`:**
  - **Total wall (ms):** 147.23 to 88.70 (-39.75%).
  - **Spawn to ready (ms):** 96.22 to 58.49 (-39.21%).
  - **Release to sum (ms):** 45.34 to 30.44 (-32.86%).
  - **CPU (ms):** 434.06 to 235.41 (-45.77%).
  - **Peak KiB/actor:** 0.73 to 0.71 (-1.84%).
- **`scale-250k`:**
  - **Total wall (ms):** 325.52 to 205.97 (-36.73%).
  - **Spawn to ready (ms):** 206.38 to 124.05 (-39.89%).
  - **Release to sum (ms):** 116.61 to 77.87 (-33.23%).
  - **CPU (ms):** 1,097.00 to 611.70 (-44.24%).
  - **Peak KiB/actor:** 0.67 to 0.68 (+0.91%).
- **`scale-500k`:**
  - **Total wall (ms):** 663.38 to 383.64 (-42.17%).
  - **Spawn to ready (ms):** 418.90 to 223.12 (-46.74%).
  - **Release to sum (ms):** 242.34 to 160.52 (-33.76%).
  - **CPU (ms):** 2,326.67 to 1,210.84 (-47.96%).
  - **Peak KiB/actor:** 0.63 to 0.63 (+0.18%).
- **`quic`:**
  - **HTTP/3 GET req/s:** 21,453.84 to 30,881.56 (+43.94%).
  - **HTTP/3 8 KiB echo req/s:** 7,493.88 to 9,211.39 (+22.92%).
  - **SentTree construction + ACK depth 128 (ms):** 0.13 to 0.11 (-14.52%).
  - **SentTree construction + ACK depth 512 (ms):** 0.17 to 0.16 (-3.67%).
  - **SentTree construction + ACK depth 2,048 (ms):** 1.00 to 0.85 (-15.15%).
  - **SentTree construction + ACK depth 8,192 (ms):** 7.96 to 4.27 (-46.39%).

</details>
