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

Five rounds on Linux 6.16.1 x86-64, AMD EPYC Genoa (166 logical CPUs), with Go 1.27.3, Node.js 24.19.0, and Erlang/OTP 26. The four server CPUs and eight load-generator CPUs occupied disjoint physical cores, with one logical CPU per core. The one-minute load average before launching the suite was 13.09. Alien used the default epoll backend; the [`io_uring` bakeoff](../../../docs/ACR.md#linux-completion-io-bakeoff-w4) is a separate measurement.

- **HTTPS:** Alien measured **235,152.49 req/s** on keep-alive (+7.11%) and **3,756.73 req/s** on fresh handshakes (+47.50%). The new resumption workload measured **5,025.64 req/s** for Alien, **4,396.74** for Go, and **1,111.34** for Node.js.
- **gRPC:** Alien measured **136,462.53 calls/s** over TLS (+12.49%) and **143,213.70 calls/s** over h2c (+2.76%). TLS p99 was **731.19 µs** for Alien vs **2,105.90 µs** for Go. Alien's peak server RSS changed **+45.50%** on TLS and **+56.73%** on h2c.
- **Raft:** Alien reached **94,171.29 commits/s** vs Go's **73,465.94** and Erlang's **63,369.90**. These are in-process commit rates, not disk or distributed-network measurements.
- **Actor scale:** Alien used **0.78**, **0.75**, and **0.66 KiB/actor** in peak memory at 100k, 250k, and 500k. The table separates spawn-to-ready and release-to-sum medians.
- **HTTP/3:** In the Alien-only showcase, GET throughput was **24,686.71 req/s** (+96.54%) and 8 KiB echo throughput was **6,700.86 req/s** (+101.34%). The SentTree construction/ACK timings measure a separate microbenchmark.

In every sample, the `https` and `https-fresh` probes and the first `grpc-tls` connection recorded ChaCha20-Poly1305 (`4867`) for Alien and Go and AES-256-GCM (`4866`) for Node.js. These are stack defaults, not cipher-matched measurements. The common Alien client offers `X25519MLKEM768` and `X25519` key shares for those workloads. The benchmark does not record the negotiated key-exchange group or isolate the cost of hybrid key exchange or any one crypto optimization.

<details>
<summary>Per-language medians</summary>

| Workload | Language | req/s | p50 (µs) | p99 (µs) | Server CPU ms (µs/req) | Server VmHWM (KiB) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `https` | Alien | 235,152.49 | 249.81 | 443.75 | 398.38 (12.45) | 25,096 |
| `https` | Go | 163,910.40 | 285.96 | 1,571.73 | 588.55 (18.39) | 16,096 |
| `https` | Node.js | 30,667.41 | 1,915.81 | 3,261.67 | 1,043.62 (32.61) | 97,728 |
| `https-fresh` | Alien | 3,756.73 | 1,016.64 | 1,399.52 | 130.16 (508.42) | 10,056 |
| `https-fresh` | Go | 3,124.19 | 1,149.57 | 1,884.89 | 129.81 (507.05) | 14,812 |
| `https-fresh` | Node.js | 1,321.79 | 2,932.91 | 3,939.24 | 214.18 (836.63) | 74,344 |
| `https-psk` | Alien | 5,025.64 | 762.96 | 1,127.73 | 82.82 (323.51) | 11,824 |
| `https-psk` | Go | 4,396.74 | 815.01 | 1,788.05 | 91.02 (355.54) | 15,268 |
| `https-psk` | Node.js | 1,111.34 | 3,360.56 | 5,181.33 | 187.89 (733.93) | 74,136 |
| `grpc-tls` | Alien | 136,462.53 | 438.73 | 731.19 | 165.68 (25.89) | 13,724 |
| `grpc-tls` | Go | 66,943.68 | 844.02 | 2,105.90 | 331.92 (51.86) | 15,888 |
| `grpc-tls` | Node.js | 26,482.26 | 2,006.16 | 5,349.91 | 318.90 (49.83) | 119,712 |
| `grpc-h2c` | Alien | 143,213.70 | 390.38 | 608.68 | 148.53 (23.21) | 10,112 |
| `grpc-h2c` | Go | 66,833.79 | 875.21 | 2,053.37 | 332.33 (51.93) | 15,092 |
| `grpc-h2c` | Node.js | 30,974.93 | 1,884.81 | 4,542.20 | 287.55 (44.93) | 115,964 |

| Raft | commits/s | Commit wall (ms) | Election (ms) | CPU ms (µs/commit) | VmHWM (KiB) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alien | 94,171.29 | 10.87 | 155.12 | 21.19 (20.69) | 3,744 |
| Go | 73,465.94 | 13.94 | 154.61 | 20.92 (20.43) | 14,352 |
| Erlang | 63,369.90 | 16.16 | 164.86 | 30.35 (29.64) | 63,808 |

| Live actors | Language | Spawn to ready (ms) | Release to sum (ms) | CPU (ms) | VmHWM (KiB) | KiB/actor |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100,000 | Alien | 113.48 | 46.38 | 509.56 | 77,700 | 0.78 |
| 100,000 | Go | 159.58 | 48.37 | 572.08 | 291,008 | 2.91 |
| 100,000 | Erlang | 308.51 | 221.15 | 1,348.06 | 357,416 | 3.57 |
| 100,000 | Node.js | 182.03 | 47.80 | 555.74 | 223,356 | 2.23 |
| 250,000 | Alien | 214.50 | 118.45 | 1,159.10 | 187,248 | 0.75 |
| 250,000 | Go | 389.65 | 119.85 | 1,391.94 | 716,280 | 2.87 |
| 250,000 | Erlang | 800.93 | 543.01 | 3,403.48 | 787,516 | 3.15 |
| 250,000 | Node.js | 399.80 | 68.99 | 1,114.93 | 442,552 | 1.77 |
| 500,000 | Alien | 404.12 | 222.30 | 2,142.27 | 330,780 | 0.66 |
| 500,000 | Go | 787.42 | 237.03 | 2,805.89 | 1,424,848 | 2.85 |
| 500,000 | Erlang | 1,654.53 | 1,049.05 | 6,768.03 | 1,483,032 | 2.97 |
| 500,000 | Node.js | 847.76 | 121.72 | 2,654.01 | 693,092 | 1.39 |

| HTTP/3 (Alien only) | req/s | p50 (µs) | p99 (µs) |
| --- | ---: | ---: | ---: |
| GET | 24,686.71 | 157.70 | 256.25 |
| 8 KiB echo | 6,700.86 | 566.36 | 984.90 |

HTTP/3 rates use the median `elapsed_ns` for each workload. SentTree subtest medians are below.

</details>

### Before and after: Alien medians

The [previous scorecard](https://github.com/yariv/alien/blob/b222af399/bench/acr/proto_bench/results.json) used base revision `d8a53c549`. The current scorecard uses `f0d7e4954`. Both ran on the same host with the same CPU pinning, worker counts, and baseline tool versions. The differences do not isolate the effect of any individual change. Percent changes use unrounded measurements; `https-psk` has no published baseline.

<details>
<summary>Comparison with the previous scorecard</summary>

| Metric | Before (`d8a53c549`) | Current (`f0d7e4954`) | Change |
| --- | ---: | ---: | ---: |
| `https` req/s | 219,547.48 | 235,152.49 | +7.11% |
| `https` p99 (µs) | 465.89 | 443.75 | -4.75% |
| `https` server VmHWM (KiB) | 20,960 | 25,096 | +19.73% |
| `https-fresh` req/s | 2,546.88 | 3,756.73 | +47.50% |
| `https-fresh` p99 (µs) | 1,875.82 | 1,399.52 | -25.39% |
| `https-fresh` server VmHWM (KiB) | 12,160 | 10,056 | -17.30% |
| `https-psk` req/s | n/a | 5,025.64 | n/a |
| `grpc-tls` req/s | 121,305.57 | 136,462.53 | +12.49% |
| `grpc-tls` p99 (µs) | 763.05 | 731.19 | -4.18% |
| `grpc-tls` server VmHWM (KiB) | 9,432 | 13,724 | +45.50% |
| `grpc-h2c` req/s | 139,365.95 | 143,213.70 | +2.76% |
| `grpc-h2c` p99 (µs) | 630.20 | 608.68 | -3.42% |
| `grpc-h2c` server VmHWM (KiB) | 6,452 | 10,112 | +56.73% |
| `raft` commits/s | 85,031.03 | 94,171.29 | +10.75% |
| `scale-100k` spawn to ready (ms) | 109.84 | 113.48 | +3.32% |
| `scale-100k` release to sum (ms) | 48.45 | 46.38 | -4.27% |
| `scale-100k` peak KiB/actor | 0.83 | 0.78 | -6.83% |
| `scale-250k` spawn to ready (ms) | 215.99 | 214.50 | -0.69% |
| `scale-250k` release to sum (ms) | 115.42 | 118.45 | +2.63% |
| `scale-250k` peak KiB/actor | 0.78 | 0.75 | -3.90% |
| `scale-500k` spawn to ready (ms) | 407.34 | 404.12 | -0.79% |
| `scale-500k` release to sum (ms) | 230.67 | 222.30 | -3.63% |
| `scale-500k` peak KiB/actor | 0.71 | 0.66 | -6.83% |
| HTTP/3 GET req/s | 12,560.84 | 24,686.71 | +96.54% |
| HTTP/3 8 KiB echo req/s | 3,328.13 | 6,700.86 | +101.34% |
| SentTree construction + ACK depth 128 (ms) | 0.31 | 0.32 | +3.26% |
| SentTree construction + ACK depth 512 (ms) | 0.69 | 0.84 | +22.70% |
| SentTree construction + ACK depth 2,048 (ms) | 2.30 | 2.86 | +24.58% |
| SentTree construction + ACK depth 8,192 (ms) | 12.92 | 14.43 | +11.71% |

</details>
