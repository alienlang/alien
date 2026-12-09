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

| Workload | Implemented arms | Load per sample |
| --- | --- | --- |
| `https`: TLS 1.3 HTTP/1.1 keep-alive POST echo | Alien `acr_http` + `acr_tls`, Go `crypto/tls` + `net/http`, Node.js `node:https` | 64 connections × 500 requests; 50 warm-up requests per connection |
| `https-fresh`: full TLS 1.3 handshakes | Same servers as `https` | 4 concurrent clients × 64 new connections |
| `https-psk`: resumed TLS 1.3 handshakes | Alien, Go, Node.js, each with its own client and server | 4 concurrent clients × 64 new connections after ticket warm-up |
| `grpc-tls`: unary gRPC echo, HTTP/2 over TLS 1.3 | Alien `acr_grpc` dispatch API, Go `net/http` HTTP/2, Node.js `node:http2` | 4 connections × 16 streams × 100 calls; 20 warm-up calls per stream |
| `grpc-h2c`: the same over cleartext HTTP/2 | Same stacks without TLS | Same as `grpc-tls` |
| `raft`: 3 replicas | Alien `acr_raft`, Go channels, Erlang processes | Election, then 1,024 serial commits |
| `scale-100k`, `scale-250k`, `scale-500k`: live actors at a barrier | Alien actors, Go goroutines, Erlang processes, Node.js async tasks | 100,000 / 250,000 / 500,000 live actors or tasks |
| `quic`: HTTP/3 and SentTree | [Alien only](bench_quic_h3.aln) | 1,600 GETs, 400 8 KiB echoes, four SentTree depths |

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

| Workload | Language | req/s | p50 (µs) | p99 (µs) | Server CPU ms (µs/req) | Server VmHWM (KiB) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `https` | Alien | 240,470.71 | 248.31 | 409.32 | 384.91 (12.03) | 14,628 |
| `https` | Go | 162,103.43 | 284.68 | 1,648.91 | 594.47 (18.58) | 15,924 |
| `https` | Node.js | 30,492.72 | 1,892.08 | 3,270.09 | 1,052.16 (32.88) | 96,648 |
| `https-fresh` | Alien | 3,741.52 | 1,032.02 | 1,341.77 | 129.31 (505.13) | 9,748 |
| `https-fresh` | Go | 3,073.59 | 1,223.93 | 1,897.92 | 130.80 (510.92) | 14,848 |
| `https-fresh` | Node.js | 1,308.11 | 2,950.73 | 4,312.89 | 215.88 (843.29) | 74,084 |
| `https-psk` | Alien | 5,353.94 | 664.86 | 1,095.21 | 83.03 (324.32) | 11,600 |
| `https-psk` | Go | 4,293.03 | 807.54 | 1,863.21 | 91.84 (358.74) | 14,884 |
| `https-psk` | Node.js | 1,056.03 | 3,510.00 | 5,901.64 | 187.25 (731.43) | 74,332 |
| `grpc-tls` | Alien | 138,348.28 | 426.31 | 737.11 | 160.91 (25.14) | 10,788 |
| `grpc-tls` | Go | 68,121.83 | 801.85 | 2,244.21 | 318.99 (49.84) | 15,788 |
| `grpc-tls` | Node.js | 25,598.69 | 2,065.22 | 5,608.77 | 332.61 (51.97) | 118,100 |
| `grpc-h2c` | Alien | 162,741.44 | 370.06 | 660.31 | 138.06 (21.57) | 8,840 |
| `grpc-h2c` | Go | 66,871.98 | 846.69 | 2,309.69 | 321.84 (50.29) | 15,144 |
| `grpc-h2c` | Node.js | 31,236.36 | 1,876.28 | 4,644.91 | 288.98 (45.15) | 116,052 |

| Raft | commits/s | Commit wall (ms) | Election (ms) | CPU ms (µs/commit) | VmHWM (KiB) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alien | 95,010.15 | 10.78 | 154.63 | 20.85 (20.36) | 3,144 |
| Go | 81,217.00 | 12.61 | 154.25 | 17.62 (17.21) | 14,052 |
| Erlang | 69,605.12 | 14.71 | 164.53 | 28.33 (27.66) | 63,136 |

| Live actors | Language | Spawn to ready (ms) | Release to sum (ms) | CPU (ms) | VmHWM (KiB) | KiB/actor |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100,000 | Alien | 106.79 | 50.77 | 510.87 | 82,944 | 0.83 |
| 100,000 | Go | 159.03 | 47.80 | 558.75 | 290,884 | 2.91 |
| 100,000 | Erlang | 312.58 | 214.33 | 1,335.50 | 356,012 | 3.56 |
| 100,000 | Node.js | 177.90 | 39.23 | 542.41 | 223,068 | 2.23 |
| 250,000 | Alien | 204.99 | 114.62 | 1,084.36 | 182,064 | 0.73 |
| 250,000 | Go | 380.64 | 120.10 | 1,401.62 | 715,336 | 2.86 |
| 250,000 | Erlang | 788.80 | 528.43 | 3,324.83 | 788,892 | 3.16 |
| 250,000 | Node.js | 387.11 | 68.33 | 1,102.45 | 442,656 | 1.77 |
| 500,000 | Alien | 379.90 | 219.78 | 2,127.86 | 327,032 | 0.65 |
| 500,000 | Go | 795.74 | 237.74 | 2,807.75 | 1,422,104 | 2.84 |
| 500,000 | Erlang | 1,632.30 | 1,032.69 | 6,711.11 | 1,480,948 | 2.96 |
| 500,000 | Node.js | 846.23 | 125.11 | 2,611.98 | 694,528 | 1.39 |

| HTTP/3 (Alien only) | req/s | p50 (µs) | p99 (µs) |
| --- | ---: | ---: | ---: |
| GET | 13,153.26 | 296.90 | 484.99 |
| 8 KiB echo | 5,133.91 | 755.43 | 1,446.70 |

HTTP/3 rates use the median `elapsed_ns` for each workload. SentTree subtest medians are in the comparison below.

</details>

### Before and after: Alien medians

The [previous scorecard](https://github.com/alienlang/alien/blob/c0dde2213/bench/acr/proto_bench/results.json) used base revision `f0d7e4954`. The current scorecard uses `21cbfab35`. Both ran on the same host with the same CPU pinning, worker counts, and baseline tool versions. The differences do not isolate the effect of any individual change. Percent changes use unrounded measurements.

<details>
<summary>Comparison with the previous scorecard</summary>

| Metric | Before (`f0d7e4954`) | Current (`21cbfab35`) | Change |
| --- | ---: | ---: | ---: |
| `https` req/s | 235,152.49 | 240,470.71 | +2.26% |
| `https` p99 (µs) | 443.75 | 409.32 | -7.76% |
| `https` server VmHWM (KiB) | 25,096 | 14,628 | -41.71% |
| `https-fresh` req/s | 3,756.73 | 3,741.52 | -0.40% |
| `https-fresh` p99 (µs) | 1,399.52 | 1,341.77 | -4.13% |
| `https-fresh` server VmHWM (KiB) | 10,056 | 9,748 | -3.06% |
| `https-psk` req/s | 5,025.64 | 5,353.94 | +6.53% |
| `https-psk` p99 (µs) | 1,127.73 | 1,095.21 | -2.88% |
| `https-psk` server VmHWM (KiB) | 11,824 | 11,600 | -1.89% |
| `grpc-tls` req/s | 136,462.53 | 138,348.28 | +1.38% |
| `grpc-tls` p99 (µs) | 731.19 | 737.11 | +0.81% |
| `grpc-tls` server VmHWM (KiB) | 13,724 | 10,788 | -21.39% |
| `grpc-h2c` req/s | 143,213.70 | 162,741.44 | +13.64% |
| `grpc-h2c` p99 (µs) | 608.68 | 660.31 | +8.48% |
| `grpc-h2c` server VmHWM (KiB) | 10,112 | 8,840 | -12.58% |
| `raft` commits/s | 94,171.29 | 95,010.15 | +0.89% |
| `scale-100k` spawn to ready (ms) | 113.48 | 106.79 | -5.89% |
| `scale-100k` release to sum (ms) | 46.38 | 50.77 | +9.46% |
| `scale-100k` peak KiB/actor | 0.78 | 0.83 | +6.75% |
| `scale-250k` spawn to ready (ms) | 214.50 | 204.99 | -4.43% |
| `scale-250k` release to sum (ms) | 118.45 | 114.62 | -3.24% |
| `scale-250k` peak KiB/actor | 0.75 | 0.73 | -2.77% |
| `scale-500k` spawn to ready (ms) | 404.12 | 379.90 | -5.99% |
| `scale-500k` release to sum (ms) | 222.30 | 219.78 | -1.13% |
| `scale-500k` peak KiB/actor | 0.66 | 0.65 | -1.13% |
| HTTP/3 GET req/s | 24,686.71 | 13,153.26 | -46.72% |
| HTTP/3 8 KiB echo req/s | 6,700.86 | 5,133.91 | -23.38% |
| SentTree construction + ACK depth 128 (ms) | 0.32 | 0.12 | -63.02% |
| SentTree construction + ACK depth 512 (ms) | 0.84 | 0.20 | -76.23% |
| SentTree construction + ACK depth 2,048 (ms) | 2.86 | 0.99 | -65.56% |
| SentTree construction + ACK depth 8,192 (ms) | 14.43 | 7.14 | -50.54% |

</details>
