# ACR Protocol & Scale Benchmarks (Alien vs Go, Node.js, Erlang)

These benchmarks compare ACR's protocol libraries and actor runtime with standard-library baselines. One Alien load generator drives the existing server comparisons; `https-psk` uses each language's native client. Raft, actor scale, and the QUIC showcase run in-process. The [six-language concurrency suite](../conc_bench/README.md) covers actor ping-pong, ring, fan-out, churn, and plaintext HTTP/1.1.

## Reproduce

On Linux x86-64 with `/proc`, from the repository root:

```sh
make -j4 compiler tools
RUNS=5 WORKERS=4 CLIENT_WORKERS=8 \
  ./build/alien-run --lib-dir lib bench/acr/proto_bench/run_proto_bench.aln
```

[The runner](run_proto_bench.aln) builds each arm once, interleaves languages within each workload, and rotates the starting language each round. It writes [results.json](results.json) with per-metric medians, raw samples, checksums, tool versions, and source fingerprints. Missing optional tools are reported as skips, not passes; without OpenSSL, the Alien server generates the test certificate. Node.js runs through the native interpreter.

- `RUNS`: rounds per cell (default 5).
- `WORKERS` and `CLIENT_WORKERS`: server and load-generator workers (default 4 and 8).
- `SERVER_CPUS` and `CLIENT_CPUS`: disjoint `taskset` lists. Select separate physical cores rather than sibling threads. Wave 12F set `SERVER_CPUS=20,24,88,96` and `CLIENT_CPUS=36,38,42,72,108,116,130,136`; the command above uses the runner defaults unless you set these variables. Check your CPU topology before reusing these lists.
- `ONLY` and `LANGS`: comma-separated filters. Omit both for the default suite. Select `https-psk` explicitly to include the optional cell.
- `OUT_JSON`: output path. A partial run writes `results.partial.json` unless this is set.
- `--only` and `--out` override `ONLY` and `OUT_JSON`. To run just the resumed TLS cell without updating the published results:

  ```sh
  ./build/alien-run --lib-dir lib bench/acr/proto_bench/run_proto_bench.aln --only https-psk --out /tmp/https-psk.json
  ```

## Workloads and measurements

| Workload | Alien | Go | Node.js | Erlang/OTP | Load per sample |
| --- | --- | --- | --- | --- | --- |
| `https`: TLS 1.3 HTTP/1.1 keep-alive POST echo | [srv_alien](srv_alien.aln), `acr_http` + `acr_tls` | `crypto/tls` + `net/http` | `node:https` | n/a | 64 connections × 500 requests; 50 warm-up requests per connection |
| `https-fresh`: one full handshake per request | same | same | same | n/a | 4 concurrent clients × 64 sequential fresh connections |
| `grpc-tls`: unary gRPC echo, HTTP/2 over TLS 1.3 | `acr_grpc` dispatch API | `net/http` HTTP/2 | `node:http2` | n/a | 4 connections × 16 streams × 100 calls; 20 warm-up calls per stream |
| `grpc-h2c`: the same over cleartext HTTP/2 | `acr_grpc` dispatch API | `net/http` h2c | `node:http2` | n/a | same |
| `raft`: 3 replicas | `acr_raft` | channels | n/a | processes | election, then 1,024 serial commits |
| `scale-*`: live actors at a barrier | actors | goroutines | async tasks | processes | 100,000 / 250,000 / 500,000 |
| `quic-h3` (JSON key `quic`) | [HTTP/3 and SentTree](bench_quic_h3.aln) | n/a | n/a | n/a | 1,600 GETs, 400 8 KiB echoes, four SentTree depths |

`n/a` denotes an unimplemented arm, not a failed or skipped run. The installed Erlang/OTP lacks `ssl` and its standard HTTP server is HTTP/1.1 only. There is no Node.js Raft arm and the comparison standard libraries have no QUIC arm. The [Go](bench_go.go) and [Erlang](bench_erl.erl) Raft baselines mirror the Alien workload's message router, 25 ms ticks, staggered elections, batches of up to 128 entries, and log compaction at 256 entries.

- **Network measurements:** The clients warm their connection(s), time from barrier release through the last validated reply, and check the exact body of every response. Server CPU sums per-thread `/proc/<pid>/task/*/schedstat` run time over the timed interval; VmHWM is server peak RSS. The TLS workloads use a pinned Ed25519 identity and report the negotiated cipher. `https-fresh` opens a new connection for every request.
- **`https-psk`:** Four issuers per language warm their ticket caches before timing 64 new HTTP/1.1 connections each. Alien uses `acr_http_pool`, Go uses `tls.NewLRUClientSessionCache`, and Node.js passes the ticket from its TLS `session` event. Each timed request must negotiate TLS 1.3 resumption on a new socket and return the exact echoed ID. Every sample must report `psk_resumed=256`, `checksum=32896`, and `tls_cipher=4865` (`TLS_AES_128_GCM_SHA256`). Alien and Node pin that suite to match Go's TLS 1.3 selection. The rates include native client overhead; they are not a server-only or cipher-matched comparison against `https-fresh`. The test verifies resumption, not ticket rotation or single-use policy.
- **gRPC isolation:** Each RPC runs in a fresh handler actor. The measured dispatch API passes a top-level function and plain arguments, rather than copying a captured route table into each child. These results do not apply to the route-table API.
- **Process measurements:** Raft reports commit wall time separately from election. Actor scale times spawn through readiness, then barrier release through summation. CPU and VmHWM describe the workload process. QUIC is a no-loss loopback showcase; SentTree timings include construction and ACK of the oldest half of the packets.

## Wave 12F results (`d8a53c549`)

All **140 samples across 28 implemented cells** matched their expected checksums, with **zero failures or skips**. Each QUIC sample includes six separately checksum-verified subtests. See [results.json](results.json) for the raw samples and per-metric medians.

Five rounds on Linux 6.16.1 x86-64, AMD EPYC Genoa (166 logical CPUs), with Go 1.27.3, Node.js 24.19.0, and Erlang/OTP 26. The four server CPUs and eight load-generator CPUs occupied disjoint physical cores, with one logical CPU per core. Alien used the default epoll backend; the [`io_uring` bakeoff](../../../docs/ACR.md#linux-completion-io-bakeoff-w4) is a separate measurement.

- **HTTPS:** Alien led in both HTTP/1.1 TLS workloads. Keep-alive reached **219,547.48 req/s**; peak server RSS fell **31.4%** from Wave 11, to **20,960 KiB**. Go still used less RSS on keep-alive. Fresh handshakes reached **2,546.88 req/s** vs Go's **2,328.68 req/s**, though Go used less server CPU per request.
- **gRPC:** Alien led in throughput and p99 on h2c and TLS. On TLS, p99 was **763.05 µs** for Alien and **2,170.51 µs** for Go, reversing their Wave 11 p99 ordering.
- **Raft:** Alien led at **85,031.03 commits/s** vs Go's **70,694.65** and Erlang's **63,764.53**. Go still used the least CPU per commit. These are in-process commit rates, not a disk or distributed-network benchmark.
- **Actor scale:** Alien reached readiness first, finished the full workload fastest, and used the least peak memory per actor at all three sizes: **0.83**, **0.78**, and **0.71 KiB/actor** at 100k, 250k, and 500k. Node.js remained fastest in release-to-sum at every size.
- **HTTP/3:** In the Alien-only showcase, GET throughput rose **34.43%** and 8 KiB echo throughput fell **1.52%** vs Wave 11. SentTree ACK microbench medians were slower at depths 128/512 (sub-millisecond, noisy samples) and flat at depths 2,048/8,192.

In every sample, the `https` and `https-fresh` probes and the first `grpc-tls` connection recorded ChaCha20-Poly1305 (`4867`) for Alien and Go and AES-256-GCM (`4866`) for Node.js. These are stack defaults, not cipher-matched measurements. The common Alien client offers `X25519MLKEM768` and `X25519` key shares for the default TLS workloads. The benchmark does not record the selected key-exchange group or isolate the cost of hybrid key exchange or any particular crypto optimization. A separate one-round `https-psk` smoke check passed all three implemented arms with 256 resumed connections per arm and suite `4865`. It was a correctness check only, not a performance comparison, and is not included in the default results.

<details>
<summary>Per-language medians</summary>

| Workload | Language | req/s | p50 (µs) | p99 (µs) | Server CPU ms (µs/req) | Server VmHWM (KiB) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `https` | Alien | 219,547.48 | 244.92 | 465.89 | 424.78 (13.27) | 20,960 |
| `https` | Go | 156,588.11 | 299.99 | 1,742.94 | 623.49 (19.48) | 16,068 |
| `https` | Node.js | 29,487.67 | 2,047.61 | 3,476.88 | 1,094.00 (34.19) | 96,148 |
| `https-fresh` | Alien | 2,546.88 | 1,541.97 | 1,875.82 | 159.82 (624.28) | 12,160 |
| `https-fresh` | Go | 2,328.68 | 1,693.28 | 2,192.48 | 132.71 (518.40) | 14,880 |
| `https-fresh` | Node.js | 1,327.26 | 2,900.59 | 3,972.50 | 211.22 (825.07) | 73,880 |
| `grpc-tls` | Alien | 121,305.57 | 484.92 | 763.05 | 183.34 (28.65) | 9,432 |
| `grpc-tls` | Go | 65,725.35 | 823.57 | 2,170.51 | 323.89 (50.61) | 15,908 |
| `grpc-tls` | Node.js | 26,061.91 | 2,057.23 | 5,483.18 | 325.34 (50.83) | 119,748 |
| `grpc-h2c` | Alien | 139,365.95 | 433.34 | 630.20 | 163.52 (25.55) | 6,452 |
| `grpc-h2c` | Go | 64,979.00 | 910.50 | 2,043.11 | 340.19 (53.15) | 15,304 |
| `grpc-h2c` | Node.js | 32,360.51 | 1,834.64 | 4,380.37 | 279.78 (43.72) | 115,908 |

| Raft | commits/s | Commit wall (ms) | Election (ms) | CPU ms (µs/commit) | VmHWM (KiB) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alien | 85,031.03 | 12.04 | 154.89 | 23.55 (23.00) | 4,252 |
| Go | 70,694.65 | 14.48 | 154.37 | 21.53 (21.02) | 14,588 |
| Erlang | 63,764.53 | 16.06 | 164.88 | 29.58 (28.88) | 63,860 |

| Live actors | Language | Spawn to ready (ms) | Release to sum (ms) | CPU (ms) | VmHWM (KiB) | KiB/actor |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100,000 | Alien | 109.84 | 48.45 | 515.18 | 83,396 | 0.83 |
| 100,000 | Go | 151.43 | 48.46 | 538.67 | 291,548 | 2.92 |
| 100,000 | Erlang | 298.13 | 224.00 | 1,348.95 | 356,044 | 3.56 |
| 100,000 | Node.js | 172.95 | 43.59 | 534.83 | 223,352 | 2.23 |
| 250,000 | Alien | 215.99 | 115.42 | 1,148.94 | 194,848 | 0.78 |
| 250,000 | Go | 390.44 | 119.65 | 1,395.39 | 715,328 | 2.86 |
| 250,000 | Erlang | 777.75 | 536.47 | 3,360.50 | 786,184 | 3.14 |
| 250,000 | Node.js | 388.24 | 69.45 | 1,099.51 | 442,696 | 1.77 |
| 500,000 | Alien | 407.34 | 230.67 | 2,256.83 | 355,044 | 0.71 |
| 500,000 | Go | 771.91 | 235.77 | 2,816.68 | 1,424,804 | 2.85 |
| 500,000 | Erlang | 1,587.94 | 1,054.64 | 6,690.10 | 1,481,040 | 2.96 |
| 500,000 | Node.js | 819.21 | 121.00 | 2,594.22 | 693,676 | 1.39 |

| HTTP/3 (Alien only) | req/s | p50 (µs) | p99 (µs) |
| --- | ---: | ---: | ---: |
| GET | 12,560.84 | 304.90 | 490.73 |
| 8 KiB echo | 3,328.13 | 1,053.37 | 1,831.01 |

HTTP/3 rates use the median `elapsed_ns` for each workload.

</details>

### Before and after: Alien medians

The baseline is the [published Wave 11 `b429e9642` scorecard](https://github.com/yariv/alien/blob/1c997c01c/bench/acr/proto_bench/results.json). The runs used different server and client CPU sets, but the same worker counts. These are cross-run differences, not isolated effects of one change. Percentages use the underlying precision before display rounding.

<details>
<summary>Wave 11 and Wave 12F comparison</summary>

| Metric | Wave 11 (`b429e9642`) | Wave 12F (`d8a53c549`) | Change vs Wave 11 |
| --- | ---: | ---: | ---: |
| `https` req/s | 183,055.27 | 219,547.48 | +19.94% |
| `https` p99 (µs) | 782.17 | 465.89 | -40.44% |
| `https` server VmHWM (KiB) | 30,568 | 20,960 | -31.43% |
| `https-fresh` req/s | 1,682.19 | 2,546.88 | +51.40% |
| `https-fresh` p99 (µs) | 3,489.64 | 1,875.82 | -46.25% |
| `https-fresh` server VmHWM (KiB) | 11,292 | 12,160 | +7.69% |
| `grpc-tls` req/s | 99,443.60 | 121,305.57 | +21.98% |
| `grpc-tls` p99 (µs) | 3,487.97 | 763.05 | -78.12% |
| `grpc-tls` server VmHWM (KiB) | 11,064 | 9,432 | -14.75% |
| `grpc-h2c` req/s | 116,284.00 | 139,365.95 | +19.85% |
| `grpc-h2c` p99 (µs) | 1,558.10 | 630.20 | -59.55% |
| `grpc-h2c` server VmHWM (KiB) | 8,816 | 6,452 | -26.81% |
| `raft` commits/s | 45,977.94 | 85,031.03 | +84.94% |
| `scale-100k` spawn to ready (ms) | 177.71 | 109.84 | -38.19% |
| `scale-100k` release to sum (ms) | 83.36 | 48.45 | -41.87% |
| `scale-100k` KiB/actor | 1.80 | 0.83 | -53.70% |
| `scale-250k` spawn to ready (ms) | 360.18 | 215.99 | -40.03% |
| `scale-250k` release to sum (ms) | 235.59 | 115.42 | -51.01% |
| `scale-250k` KiB/actor | 1.67 | 0.78 | -53.23% |
| `scale-500k` spawn to ready (ms) | 575.80 | 407.34 | -29.26% |
| `scale-500k` release to sum (ms) | 369.37 | 230.67 | -37.55% |
| `scale-500k` KiB/actor | 1.59 | 0.71 | -55.33% |
| HTTP/3 GET req/s | 9,343.59 | 12,560.84 | +34.43% |
| HTTP/3 8 KiB echo req/s | 3,379.40 | 3,328.13 | -1.52% |
| SentTree ACK depth 128 (ms) | 0.21 | 0.31 | +47.66% |
| SentTree ACK depth 512 (ms) | 0.48 | 0.69 | +43.37% |
| SentTree ACK depth 2,048 (ms) | 2.24 | 2.30 | +2.57% |
| SentTree ACK depth 8,192 (ms) | 13.14 | 12.92 | -1.64% |

</details>
