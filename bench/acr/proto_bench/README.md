# ACR Protocol & Scale Benchmarks (Alien vs Go, Node.js, Erlang)

The default suite runs ten workloads, including TLS 1.3 session resumption (`https-psk`): five rounds across 31 implemented workload/language cells for 155 samples. One Alien load generator drives the other network workloads; `https-psk` uses each language's native client. Raft, actor scale, and the QUIC showcase run in-process. The [six-language concurrency suite](../conc_bench/README.md) covers actor ping-pong, ring, fan-out, churn, and plaintext HTTP/1.1.

## Reproduce

On Linux x86-64 with `/proc`, from the repository root:

```sh
make -j4 compiler tools
WORKERS=4 CLIENT_WORKERS=8 SERVER_CPUS=20,24,88,96 CLIENT_CPUS=36,38,42,72,108,116,130,136 \
  ./build/alien-run --lib-dir lib bench/acr/proto_bench/run_proto_bench.aln --runs 5 --out bench/acr/proto_bench/results.json
```

[The runner](run_proto_bench.aln) builds each arm once, interleaves languages within each workload, and rotates the starting language each round. It writes [results.json](results.json) with per-metric medians, raw samples, checksums, tool versions, and source fingerprints. For the published run, `base_revision` identifies the checked-out compiler and libraries; the source fingerprints also cover the benchmark runner. Missing optional tools are reported as skips, not passes; without OpenSSL, the Alien server generates the test certificate. Node.js runs through the native interpreter.

- `RUNS`: rounds per cell (default 5). `--runs` overrides it.
- `WORKERS` and `CLIENT_WORKERS`: server and load-generator workers (default 4 and 8).
- `SERVER_CPUS` and `CLIENT_CPUS`: disjoint `taskset` lists. This command matches the published run. Check your CPU topology before reusing these lists; select separate physical cores rather than sibling threads.
- `ONLY` and `LANGS`: comma-separated filters. Leave both unset for the full default suite. `--only` overrides `ONLY`.
- The default suite requires Go's TLS 1.3 defaults to select AES-128-GCM in its `https-psk` arm. Go can prefer ChaCha20-Poly1305 without hardware AES-GCM acceleration. The suite fails on that mismatch rather than comparing different ciphers. On such hosts, use an explicit `--only` list without `https-psk` for a partial scorecard.
- `OUT_JSON`: output path. A filtered run or a missing language arm writes `results.partial.json` unless a path is specified explicitly. `--out` overrides `OUT_JSON`. Before publishing, check that the report contains all ten workloads, all 31 implemented cells, and five samples per cell, with no skips or failures. To run just the resumed TLS workload without updating the published results:

  ```sh
  ./build/alien-run --lib-dir lib bench/acr/proto_bench/run_proto_bench.aln --runs 1 --only https-psk --out /tmp/https-psk.json
  ```

## Workloads and measurements

- **`https`: TLS 1.3 HTTP/1.1 keep-alive POST echo:**
  - **Implemented arms:** Alien `acr_http` + `acr_tls`, Go `crypto/tls` + `net/http`, Node.js `node:https`
  - **Load per sample:** 64 connections × 500 requests; 50 warm-up requests per connection
- **`https-fresh`: full TLS 1.3 handshakes:**
  - **Implemented arms:** Same servers as `https`
  - **Load per sample:** 4 concurrent clients × 64 new connections
- **`https-psk`: resumed TLS 1.3 handshakes:**
  - **Implemented arms:** Alien, Go, Node.js, each with its own client and server
  - **Load per sample:** 4 concurrent clients × 64 new connections after ticket warm-up
- **`grpc-tls`: unary gRPC echo, HTTP/2 over TLS 1.3:**
  - **Implemented arms:** Alien `acr_grpc` dispatch API, Go `net/http` HTTP/2, Node.js `node:http2`
  - **Load per sample:** 4 connections × 16 streams × 100 calls; 20 warm-up calls per stream
- **`grpc-h2c`: the same over cleartext HTTP/2:**
  - **Implemented arms:** Same stacks without TLS
  - **Load per sample:** Same as `grpc-tls`
- **`raft`: 3 replicas:**
  - **Implemented arms:** Alien `acr_raft`, Go channels, Erlang processes
  - **Load per sample:** Election, then 1,024 serial commits
- **`scale-100k`, `scale-250k`, `scale-500k`: live actors at a barrier:**
  - **Implemented arms:** Alien actors, Go goroutines, Erlang processes, Node.js async tasks
  - **Load per sample:** 100,000 / 250,000 / 500,000 live actors or tasks
- **`quic`: HTTP/3 and SentTree:**
  - **Implemented arms:** [Alien only](bench_quic_h3.aln)
  - **Load per sample:** 1,600 GETs, 400 8 KiB echoes, four SentTree depths

Arms not listed in a workload table are not implemented; `n/a` in the before/after table means no previous baseline. The benchmark host's Erlang/OTP lacks `ssl`, and its standard HTTP server is HTTP/1.1 only. There is no Node.js Raft arm, and the comparison standard libraries have no enabled QUIC arm. The [Go](bench_go.go) and [Erlang](bench_erl.erl) Raft baselines mirror the Alien workload's message router, 25 ms ticks, staggered elections, batches of up to 128 entries, and log compaction at 256 entries.

- **Network measurements:** The clients warm their connections or their ticket caches, then time from barrier release through the last validated reply. Each client checks every echoed ID. Server CPU sums per-thread `/proc/<pid>/task/*/schedstat` run time over the timed interval; VmHWM is server peak RSS.
- **`https-psk`:** Four issuers per language warm their ticket caches before timing 64 new HTTP/1.1 connections each. Alien uses `acr_http_pool`, Go uses `tls.NewLRUClientSessionCache`, and Node.js passes the ticket from its TLS `session` event. The clients limit key exchange to X25519. Each timed request must negotiate TLS 1.3 resumption on a new socket and return the exact echoed ID. Every sample must report `psk_resumed=256`, `checksum=32896`, and `tls_cipher=4865` (`TLS_AES_128_GCM_SHA256`). Alien and Node pin that suite to match Go's TLS 1.3 selection. These rates include native client overhead and are not a server-only or cipher-matched comparison against `https-fresh`. The test verifies resumption, not ticket rotation or single-use policy.
- **gRPC isolation:** Each RPC runs in a fresh handler actor. The measured dispatch API passes a top-level function and plain arguments rather than copying a captured route table into each child. These results do not apply to the route-table API.
- **Process measurements:** Raft reports commit wall time separately from election. Actor scale times spawn through readiness, then barrier release through summation. CPU and VmHWM describe the workload process. QUIC is a no-loss loopback showcase; SentTree timings include construction and ACK of the oldest half of the packets.

## Published results

All **155 samples across 31 implemented cells** matched their expected checksums, with **zero failures or skips**. Each QUIC sample includes six separately checksum-verified subtests. All five resumption samples in each of the three native-client arms reported 256 resumed connections, checksum 32896, and cipher 4865.

Five rounds on Linux 6.16.1 x86-64, AMD EPYC Genoa (166 logical CPUs), with Go 1.27.3, Node.js 24.19.0, and Erlang/OTP 26. The four server CPUs and eight load-generator CPUs occupied disjoint physical cores, with one logical CPU per core. The one-minute load average at launch was 15.23, and whole-host CPU utilization averaged 8.5% during the run. Alien used the default epoll backend; the [`io_uring` bakeoff](../../../docs/ACR.md#linux-completion-io-bakeoff-w4) is a separate measurement.

- **HTTPS:** Alien measured **240,470.71 req/s** on keep-alive (+2.26%, 1.48x Go) with peak server RSS of **14,628 KiB** (-41.71%), below Go's **15,924 KiB**. Fresh handshakes measured **3,741.52 req/s** (-0.40%). Resumption measured **5,353.94 req/s** for Alien (+6.53%), **4,293.03** for Go, and **1,056.03** for Node.js.
- **gRPC:** Alien measured **138,348.28 calls/s** over TLS (+1.38%) and **162,741.44 calls/s** over h2c (+13.64%). TLS p99 was **737.11 µs** for Alien vs **2,244.21 µs** for Go. Alien's peak server RSS changed **-21.39%** on TLS and **-12.58%** on h2c.
- **Raft:** Alien reached **95,010.15 commits/s** vs Go's **81,217.00** and Erlang's **69,605.12**. These are in-process commit rates, not disk or distributed-network measurements.
- **Actor scale:** Alien used **0.83**, **0.73**, and **0.65 KiB/actor** in peak memory at 100k, 250k, and 500k (4.35x less than Go at 500k). The table separates spawn-to-ready and release-to-sum medians.
- **QUIC:** SentTree construction plus ACK of the oldest half took **50.54%-76.23%** less time at all four depths (2.0x-4.2x faster). In the Alien-only HTTP/3 showcase, GET throughput was **13,153.26 req/s** and 8 KiB echo throughput was **5,133.91 req/s**. HTTP/3 loopback throughput is sensitive to host conditions: a control run of the previous revision's toolchain (`c0dde2213`) on the same host immediately before this scorecard measured **12,581.06** GETs/s and **4,002.07** echoes/s, so the HTTP/3 change below reflects the measurement window rather than a code regression.

In every sample, the `https` and `https-fresh` probes and the first `grpc-tls` connection recorded ChaCha20-Poly1305 (`4867`) for Alien and Go and AES-256-GCM (`4866`) for Node.js. These are stack defaults, not cipher-matched measurements. The common Alien client offers `X25519MLKEM768` and `X25519` key shares for those workloads. The benchmark does not record the negotiated key-exchange group or isolate the cost of hybrid key exchange or any one crypto optimization.

<details>
<summary>Per-language medians</summary>

- **`https`:**
  - **Language:** Alien
  - **req/s:** 240,470.71
  - **p50 (µs):** 248.31
  - **p99 (µs):** 409.32
  - **Server CPU ms (µs/req):** 384.91 (12.03)
  - **Server VmHWM (KiB):** 14,628
- **`https`:**
  - **Language:** Go
  - **req/s:** 162,103.43
  - **p50 (µs):** 284.68
  - **p99 (µs):** 1,648.91
  - **Server CPU ms (µs/req):** 594.47 (18.58)
  - **Server VmHWM (KiB):** 15,924
- **`https`:**
  - **Language:** Node.js
  - **req/s:** 30,492.72
  - **p50 (µs):** 1,892.08
  - **p99 (µs):** 3,270.09
  - **Server CPU ms (µs/req):** 1,052.16 (32.88)
  - **Server VmHWM (KiB):** 96,648
- **`https-fresh`:**
  - **Language:** Alien
  - **req/s:** 3,741.52
  - **p50 (µs):** 1,032.02
  - **p99 (µs):** 1,341.77
  - **Server CPU ms (µs/req):** 129.31 (505.13)
  - **Server VmHWM (KiB):** 9,748
- **`https-fresh`:**
  - **Language:** Go
  - **req/s:** 3,073.59
  - **p50 (µs):** 1,223.93
  - **p99 (µs):** 1,897.92
  - **Server CPU ms (µs/req):** 130.80 (510.92)
  - **Server VmHWM (KiB):** 14,848
- **`https-fresh`:**
  - **Language:** Node.js
  - **req/s:** 1,308.11
  - **p50 (µs):** 2,950.73
  - **p99 (µs):** 4,312.89
  - **Server CPU ms (µs/req):** 215.88 (843.29)
  - **Server VmHWM (KiB):** 74,084
- **`https-psk`:**
  - **Language:** Alien
  - **req/s:** 5,353.94
  - **p50 (µs):** 664.86
  - **p99 (µs):** 1,095.21
  - **Server CPU ms (µs/req):** 83.03 (324.32)
  - **Server VmHWM (KiB):** 11,600
- **`https-psk`:**
  - **Language:** Go
  - **req/s:** 4,293.03
  - **p50 (µs):** 807.54
  - **p99 (µs):** 1,863.21
  - **Server CPU ms (µs/req):** 91.84 (358.74)
  - **Server VmHWM (KiB):** 14,884
- **`https-psk`:**
  - **Language:** Node.js
  - **req/s:** 1,056.03
  - **p50 (µs):** 3,510.00
  - **p99 (µs):** 5,901.64
  - **Server CPU ms (µs/req):** 187.25 (731.43)
  - **Server VmHWM (KiB):** 74,332
- **`grpc-tls`:**
  - **Language:** Alien
  - **req/s:** 138,348.28
  - **p50 (µs):** 426.31
  - **p99 (µs):** 737.11
  - **Server CPU ms (µs/req):** 160.91 (25.14)
  - **Server VmHWM (KiB):** 10,788
- **`grpc-tls`:**
  - **Language:** Go
  - **req/s:** 68,121.83
  - **p50 (µs):** 801.85
  - **p99 (µs):** 2,244.21
  - **Server CPU ms (µs/req):** 318.99 (49.84)
  - **Server VmHWM (KiB):** 15,788
- **`grpc-tls`:**
  - **Language:** Node.js
  - **req/s:** 25,598.69
  - **p50 (µs):** 2,065.22
  - **p99 (µs):** 5,608.77
  - **Server CPU ms (µs/req):** 332.61 (51.97)
  - **Server VmHWM (KiB):** 118,100
- **`grpc-h2c`:**
  - **Language:** Alien
  - **req/s:** 162,741.44
  - **p50 (µs):** 370.06
  - **p99 (µs):** 660.31
  - **Server CPU ms (µs/req):** 138.06 (21.57)
  - **Server VmHWM (KiB):** 8,840
- **`grpc-h2c`:**
  - **Language:** Go
  - **req/s:** 66,871.98
  - **p50 (µs):** 846.69
  - **p99 (µs):** 2,309.69
  - **Server CPU ms (µs/req):** 321.84 (50.29)
  - **Server VmHWM (KiB):** 15,144
- **`grpc-h2c`:**
  - **Language:** Node.js
  - **req/s:** 31,236.36
  - **p50 (µs):** 1,876.28
  - **p99 (µs):** 4,644.91
  - **Server CPU ms (µs/req):** 288.98 (45.15)
  - **Server VmHWM (KiB):** 116,052

- **Alien:**
  - **commits/s:** 95,010.15
  - **Commit wall (ms):** 10.78
  - **Election (ms):** 154.63
  - **CPU ms (µs/commit):** 20.85 (20.36)
  - **VmHWM (KiB):** 3,144
- **Go:**
  - **commits/s:** 81,217.00
  - **Commit wall (ms):** 12.61
  - **Election (ms):** 154.25
  - **CPU ms (µs/commit):** 17.62 (17.21)
  - **VmHWM (KiB):** 14,052
- **Erlang:**
  - **commits/s:** 69,605.12
  - **Commit wall (ms):** 14.71
  - **Election (ms):** 164.53
  - **CPU ms (µs/commit):** 28.33 (27.66)
  - **VmHWM (KiB):** 63,136

- **100,000:**
  - **Language:** Alien
  - **Spawn to ready (ms):** 106.79
  - **Release to sum (ms):** 50.77
  - **CPU (ms):** 510.87
  - **VmHWM (KiB):** 82,944
  - **KiB/actor:** 0.83
- **100,000:**
  - **Language:** Go
  - **Spawn to ready (ms):** 159.03
  - **Release to sum (ms):** 47.80
  - **CPU (ms):** 558.75
  - **VmHWM (KiB):** 290,884
  - **KiB/actor:** 2.91
- **100,000:**
  - **Language:** Erlang
  - **Spawn to ready (ms):** 312.58
  - **Release to sum (ms):** 214.33
  - **CPU (ms):** 1,335.50
  - **VmHWM (KiB):** 356,012
  - **KiB/actor:** 3.56
- **100,000:**
  - **Language:** Node.js
  - **Spawn to ready (ms):** 177.90
  - **Release to sum (ms):** 39.23
  - **CPU (ms):** 542.41
  - **VmHWM (KiB):** 223,068
  - **KiB/actor:** 2.23
- **250,000:**
  - **Language:** Alien
  - **Spawn to ready (ms):** 204.99
  - **Release to sum (ms):** 114.62
  - **CPU (ms):** 1,084.36
  - **VmHWM (KiB):** 182,064
  - **KiB/actor:** 0.73
- **250,000:**
  - **Language:** Go
  - **Spawn to ready (ms):** 380.64
  - **Release to sum (ms):** 120.10
  - **CPU (ms):** 1,401.62
  - **VmHWM (KiB):** 715,336
  - **KiB/actor:** 2.86
- **250,000:**
  - **Language:** Erlang
  - **Spawn to ready (ms):** 788.80
  - **Release to sum (ms):** 528.43
  - **CPU (ms):** 3,324.83
  - **VmHWM (KiB):** 788,892
  - **KiB/actor:** 3.16
- **250,000:**
  - **Language:** Node.js
  - **Spawn to ready (ms):** 387.11
  - **Release to sum (ms):** 68.33
  - **CPU (ms):** 1,102.45
  - **VmHWM (KiB):** 442,656
  - **KiB/actor:** 1.77
- **500,000:**
  - **Language:** Alien
  - **Spawn to ready (ms):** 379.90
  - **Release to sum (ms):** 219.78
  - **CPU (ms):** 2,127.86
  - **VmHWM (KiB):** 327,032
  - **KiB/actor:** 0.65
- **500,000:**
  - **Language:** Go
  - **Spawn to ready (ms):** 795.74
  - **Release to sum (ms):** 237.74
  - **CPU (ms):** 2,807.75
  - **VmHWM (KiB):** 1,422,104
  - **KiB/actor:** 2.84
- **500,000:**
  - **Language:** Erlang
  - **Spawn to ready (ms):** 1,632.30
  - **Release to sum (ms):** 1,032.69
  - **CPU (ms):** 6,711.11
  - **VmHWM (KiB):** 1,480,948
  - **KiB/actor:** 2.96
- **500,000:**
  - **Language:** Node.js
  - **Spawn to ready (ms):** 846.23
  - **Release to sum (ms):** 125.11
  - **CPU (ms):** 2,611.98
  - **VmHWM (KiB):** 694,528
  - **KiB/actor:** 1.39

- **GET:**
  - **req/s:** 13,153.26
  - **p50 (µs):** 296.90
  - **p99 (µs):** 484.99
- **8 KiB echo:**
  - **req/s:** 5,133.91
  - **p50 (µs):** 755.43
  - **p99 (µs):** 1,446.70

HTTP/3 rates use the median `elapsed_ns` for each workload. SentTree subtest medians are in the comparison below.

</details>

### Before and after: Alien medians

The [previous scorecard](https://github.com/alienlang/alien/blob/c0dde2213/bench/acr/proto_bench/results.json) used base revision `f0d7e4954`. The current scorecard uses `21cbfab35`. Both ran on the same host with the same CPU pinning, worker counts, and baseline tool versions. The differences do not isolate the effect of any individual change. Percent changes use unrounded measurements.

<details>
<summary>Comparison with the previous scorecard</summary>

- **`https` req/s:**
  - **Before (`f0d7e4954`):** 235,152.49
  - **Current (`21cbfab35`):** 240,470.71
  - **Change:** +2.26%
- **`https` p99 (µs):**
  - **Before (`f0d7e4954`):** 443.75
  - **Current (`21cbfab35`):** 409.32
  - **Change:** -7.76%
- **`https` server VmHWM (KiB):**
  - **Before (`f0d7e4954`):** 25,096
  - **Current (`21cbfab35`):** 14,628
  - **Change:** -41.71%
- **`https-fresh` req/s:**
  - **Before (`f0d7e4954`):** 3,756.73
  - **Current (`21cbfab35`):** 3,741.52
  - **Change:** -0.40%
- **`https-fresh` p99 (µs):**
  - **Before (`f0d7e4954`):** 1,399.52
  - **Current (`21cbfab35`):** 1,341.77
  - **Change:** -4.13%
- **`https-fresh` server VmHWM (KiB):**
  - **Before (`f0d7e4954`):** 10,056
  - **Current (`21cbfab35`):** 9,748
  - **Change:** -3.06%
- **`https-psk` req/s:**
  - **Before (`f0d7e4954`):** 5,025.64
  - **Current (`21cbfab35`):** 5,353.94
  - **Change:** +6.53%
- **`https-psk` p99 (µs):**
  - **Before (`f0d7e4954`):** 1,127.73
  - **Current (`21cbfab35`):** 1,095.21
  - **Change:** -2.88%
- **`https-psk` server VmHWM (KiB):**
  - **Before (`f0d7e4954`):** 11,824
  - **Current (`21cbfab35`):** 11,600
  - **Change:** -1.89%
- **`grpc-tls` req/s:**
  - **Before (`f0d7e4954`):** 136,462.53
  - **Current (`21cbfab35`):** 138,348.28
  - **Change:** +1.38%
- **`grpc-tls` p99 (µs):**
  - **Before (`f0d7e4954`):** 731.19
  - **Current (`21cbfab35`):** 737.11
  - **Change:** +0.81%
- **`grpc-tls` server VmHWM (KiB):**
  - **Before (`f0d7e4954`):** 13,724
  - **Current (`21cbfab35`):** 10,788
  - **Change:** -21.39%
- **`grpc-h2c` req/s:**
  - **Before (`f0d7e4954`):** 143,213.70
  - **Current (`21cbfab35`):** 162,741.44
  - **Change:** +13.64%
- **`grpc-h2c` p99 (µs):**
  - **Before (`f0d7e4954`):** 608.68
  - **Current (`21cbfab35`):** 660.31
  - **Change:** +8.48%
- **`grpc-h2c` server VmHWM (KiB):**
  - **Before (`f0d7e4954`):** 10,112
  - **Current (`21cbfab35`):** 8,840
  - **Change:** -12.58%
- **`raft` commits/s:**
  - **Before (`f0d7e4954`):** 94,171.29
  - **Current (`21cbfab35`):** 95,010.15
  - **Change:** +0.89%
- **`scale-100k` spawn to ready (ms):**
  - **Before (`f0d7e4954`):** 113.48
  - **Current (`21cbfab35`):** 106.79
  - **Change:** -5.89%
- **`scale-100k` release to sum (ms):**
  - **Before (`f0d7e4954`):** 46.38
  - **Current (`21cbfab35`):** 50.77
  - **Change:** +9.46%
- **`scale-100k` peak KiB/actor:**
  - **Before (`f0d7e4954`):** 0.78
  - **Current (`21cbfab35`):** 0.83
  - **Change:** +6.75%
- **`scale-250k` spawn to ready (ms):**
  - **Before (`f0d7e4954`):** 214.50
  - **Current (`21cbfab35`):** 204.99
  - **Change:** -4.43%
- **`scale-250k` release to sum (ms):**
  - **Before (`f0d7e4954`):** 118.45
  - **Current (`21cbfab35`):** 114.62
  - **Change:** -3.24%
- **`scale-250k` peak KiB/actor:**
  - **Before (`f0d7e4954`):** 0.75
  - **Current (`21cbfab35`):** 0.73
  - **Change:** -2.77%
- **`scale-500k` spawn to ready (ms):**
  - **Before (`f0d7e4954`):** 404.12
  - **Current (`21cbfab35`):** 379.90
  - **Change:** -5.99%
- **`scale-500k` release to sum (ms):**
  - **Before (`f0d7e4954`):** 222.30
  - **Current (`21cbfab35`):** 219.78
  - **Change:** -1.13%
- **`scale-500k` peak KiB/actor:**
  - **Before (`f0d7e4954`):** 0.66
  - **Current (`21cbfab35`):** 0.65
  - **Change:** -1.13%
- **HTTP/3 GET req/s:**
  - **Before (`f0d7e4954`):** 24,686.71
  - **Current (`21cbfab35`):** 13,153.26
  - **Change:** -46.72%
- **HTTP/3 8 KiB echo req/s:**
  - **Before (`f0d7e4954`):** 6,700.86
  - **Current (`21cbfab35`):** 5,133.91
  - **Change:** -23.38%
- **SentTree construction + ACK depth 128 (ms):**
  - **Before (`f0d7e4954`):** 0.32
  - **Current (`21cbfab35`):** 0.12
  - **Change:** -63.02%
- **SentTree construction + ACK depth 512 (ms):**
  - **Before (`f0d7e4954`):** 0.84
  - **Current (`21cbfab35`):** 0.20
  - **Change:** -76.23%
- **SentTree construction + ACK depth 2,048 (ms):**
  - **Before (`f0d7e4954`):** 2.86
  - **Current (`21cbfab35`):** 0.99
  - **Change:** -65.56%
- **SentTree construction + ACK depth 8,192 (ms):**
  - **Before (`f0d7e4954`):** 14.43
  - **Current (`21cbfab35`):** 7.14
  - **Change:** -50.54%

</details>
