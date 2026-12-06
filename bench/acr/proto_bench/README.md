# ACR Protocol & Scale Benchmarks (Alien vs Go, Node.js, Erlang)

These benchmarks compare ACR's protocol libraries and actor runtime with standard-library baselines. The same Alien load generator drives every network server. Raft, actor scale, and the QUIC showcase run in-process. The [six-language concurrency suite](../conc_bench/README.md) covers actor ping-pong, ring, fan-out, churn, and plaintext HTTP/1.1.

## Reproduce

On Linux x86-64 with `/proc`, from the repository root:

```sh
make -j4 compiler tools
./build/alien-run --lib-dir lib bench/acr/proto_bench/run_proto_bench.aln
```

[The runner](run_proto_bench.aln) builds each arm once, interleaves languages within each workload, and rotates the starting language each round. It writes [results.json](results.json) with per-metric medians, raw samples, checksums, tool versions, and source fingerprints. Missing optional tools are reported as skips, not passes; without OpenSSL, the Alien server generates the test certificate. Node.js runs through the native interpreter.

- `RUNS`: rounds per cell (default 5).
- `WORKERS` and `CLIENT_WORKERS`: server and load-generator workers (default 4 and 8).
- `SERVER_CPUS` and `CLIENT_CPUS`: disjoint `taskset` lists. Select separate physical cores rather than sibling threads. On large hosts the runner defaults to the top four logical CPUs for the server, and the eight below those for the client.
- `ONLY` and `LANGS`: comma-separated filters. Omit both for the full suite.
- `OUT_JSON`: output path. A partial run writes `results.partial.json` unless this is set.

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

- **Network measurements:** [The Alien client](load_alien.aln) warms the connection(s), times from barrier release through the last validated reply, and checks the exact body of every response. For `https-fresh`, the timed phase opens a new connection for every request. Server CPU is the sum of per-thread `/proc/<pid>/task/*/schedstat` run time over the timed interval; VmHWM is server peak RSS. TLS uses X25519 and a pinned Ed25519 certificate; every TLS sample negotiated ChaCha20-Poly1305 (`tls_cipher=4867`). This run does **not** measure AES-GCM TLS, hybrid key exchange, or PSK resumption.
- **gRPC isolation:** Each RPC runs in a fresh handler actor. The measured dispatch API passes a top-level function and plain arguments, rather than copying a captured route table into each child. These results do not apply to the route-table API.
- **Process measurements:** Raft reports commit wall time separately from election. Actor scale times spawn through readiness, then barrier release through summation. CPU and VmHWM describe the workload process. QUIC is a no-loss loopback showcase; SentTree timings include construction and ACK of the oldest half of the packets.

## Wave 10 results (`9a9203902`)

The TLS-close fix restored `https`, `https-fresh`, and `grpc-tls`, which were missing from the first Wave 10 run. All **140 samples across 28 implemented cells** completed and matched their expected checksums, with **zero failures or skips**. This includes five samples each for all three scale sizes and the six checksum-checked subtests in each QUIC sample.

Medians of five rounds on Linux 6.16.1 x86-64, AMD EPYC Genoa (166 logical CPUs), with Go 1.27.3, Node.js 24.19.0, and Erlang/OTP 26. Four server workers and eight load-generator workers ran on disjoint physical cores, using one logical CPU per core. The protocol servers used the default epoll backend; [Phase 2 `io_uring` measurements](../../../docs/ACR.md#linux-completion-io-bakeoff-w4) are separate. A scratch copy of the runner added a server timeout to its existing client and process timeouts without changing the timed workloads.

| Workload | Language | req/s | p50 (µs) | p99 (µs) | Server CPU ms (µs/req) | Server VmHWM (KiB) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `https` | Alien | 206,427.88 | 278.94 | 490.78 | 456.33 (14.26) | 25,236 |
| `https` | Go | 161,177.04 | 286.38 | 1,675.78 | 606.86 (18.96) | 16,028 |
| `https` | Node.js | 29,183.56 | 2,068.69 | 3,578.06 | 1,122.37 (35.07) | 96,484 |
| `https-fresh` | Alien | 2,563.85 | 1,528.13 | 2,079.46 | 143.89 (562.09) | 9,664 |
| `https-fresh` | Go | 3,304.21 | 1,173.18 | 1,612.03 | 97.65 (381.44) | 14,408 |
| `https-fresh` | Node.js | 1,374.36 | 2,820.81 | 3,904.59 | 208.19 (813.22) | 73,640 |
| `grpc-tls` | Alien | 49,934.96 | 1,196.20 | 2,368.78 | 327.33 (51.14) | 8,820 |
| `grpc-tls` | Go | 45,399.05 | 1,304.68 | 2,631.55 | 382.90 (59.83) | 15,260 |
| `grpc-tls` | Node.js | 26,702.55 | 2,054.42 | 5,494.17 | 323.01 (50.47) | 119,312 |
| `grpc-h2c` | Alien | 61,001.20 | 967.05 | 1,886.45 | 275.08 (42.98) | 7,576 |
| `grpc-h2c` | Go | 57,148.47 | 990.95 | 2,611.44 | 351.67 (54.95) | 14,704 |
| `grpc-h2c` | Node.js | 31,251.48 | 1,866.01 | 4,799.20 | 288.16 (45.03) | 116,380 |

| Raft | commits/s | Commit wall (ms) | Election (ms) | CPU ms (µs/commit) | VmHWM (KiB) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alien | 71,268.23 | 14.37 | 155.00 | 28.27 (27.61) | 5,164 |
| Go | 69,881.61 | 14.65 | 154.50 | 22.06 (21.55) | 13,904 |
| Erlang | 64,062.78 | 15.98 | 164.93 | 28.56 (27.89) | 64,504 |

| Live actors | Language | Spawn to ready (ms) | Release to sum (ms) | CPU (ms) | VmHWM (KiB) | KiB/actor |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100,000 | Alien | 163.37 | 79.12 | 806.37 | 186,108 | 1.86 |
| 100,000 | Go | 170.43 | 56.59 | 622.25 | 290,792 | 2.91 |
| 100,000 | Erlang | 310.28 | 231.00 | 1,424.84 | 357,396 | 3.57 |
| 100,000 | Node.js | 183.60 | 48.59 | 581.57 | 222,964 | 2.23 |
| 250,000 | Alien | 305.24 | 203.26 | 1,722.56 | 432,004 | 1.73 |
| 250,000 | Go | 403.37 | 128.67 | 1,484.60 | 714,984 | 2.86 |
| 250,000 | Erlang | 815.03 | 569.86 | 3,622.11 | 788,292 | 3.15 |
| 250,000 | Node.js | 402.72 | 68.33 | 1,144.93 | 443,076 | 1.77 |
| 500,000 | Alien | 548.40 | 408.37 | 3,371.36 | 824,060 | 1.65 |
| 500,000 | Go | 819.79 | 256.85 | 2,927.87 | 1,424,468 | 2.85 |
| 500,000 | Erlang | 1,691.20 | 1,128.14 | 7,271.11 | 1,481,040 | 2.96 |
| 500,000 | Node.js | 866.81 | 122.94 | 2,764.29 | 694,132 | 1.39 |

HTTP/3 reached **8,070.12 GETs/s** (p50 **488.35 µs**, p99 **673.75 µs**) and **1,985.64 8 KiB echoes/s** (p50 **1,975.56 µs**, p99 **2,838.22 µs**). These rates use each workload's median `elapsed_ns` from the JSON.

Alien had the highest measured request rate on keep-alive HTTPS and both gRPC variants. Go led fresh HTTPS and used the least CPU per Raft commit, while Alien had the highest median Raft commit rate. Alien reached the live-actor barrier first at all three sizes; Node.js had the fastest release phase and the lowest peak RSS at 500,000.

### Before and after: Alien medians

The pre-Wave 10 scorecard (`11bace21`, recorded in `03f4f342d:bench/acr/proto_bench/results.json`) used nine rounds on a shared host with 192 logical CPUs and different CPU placement. These are cross-run deltas, not isolated effects of hardware AEAD, old-gen pooling, scheduling, or other individual changes.

| Metric | Before `11bace21` | After `9a9203902` | Change |
| --- | ---: | ---: | ---: |
| `https` req/s | 172,153.17 | 206,427.88 | +19.91% |
| `https` server CPU (µs/req) | 18.79 | 14.26 | -24.11% |
| `https-fresh` req/s | 355.80 | 2,563.85 | +620.59% |
| `https-fresh` server CPU (µs/req) | 4,549.48 | 562.09 | -87.64% |
| `https-fresh` server CPU (ms/sample) | 1,164.67 | 143.89 | -87.64% |
| `grpc-tls` req/s | 25,652.92 | 49,934.96 | +94.66% |
| `grpc-tls` server CPU (µs/req) | 71.18 | 51.14 | -28.15% |
| `grpc-h2c` req/s | 46,974.72 | 61,001.20 | +29.86% |
| `grpc-h2c` server CPU (µs/req) | 46.85 | 42.98 | -8.26% |
| `raft` commits/s | 10,188.04 | 71,268.23 | +599.53% |
| `raft` CPU (µs/commit) | 173.49 | 27.61 | -84.09% |
| `scale-100k` spawn to ready (ms) | 178.04 | 163.37 | -8.24% |
| `scale-100k` release to sum (ms) | 81.87 | 79.12 | -3.36% |
| `scale-250k` spawn to ready (ms) | 326.28 | 305.24 | -6.45% |
| `scale-250k` release to sum (ms) | 228.99 | 203.26 | -11.24% |
| `scale-500k` spawn to ready (ms) | 462.12 | 548.40 | +18.67% |
| `scale-500k` release to sum (ms) | 384.91 | 408.37 | +6.10% |
| HTTP/3 GETs/s | 8,029.01 | 8,070.12 | +0.51% |
| HTTP/3 8 KiB echoes/s | 1,377.35 | 1,985.64 | +44.16% |
| SentTree ACK depth 128 (ms) | 1.38 | 0.27 | -80.65% |
| SentTree ACK depth 512 (ms) | 1.33 | 0.55 | -58.84% |
| SentTree ACK depth 2,048 (ms) | 2.88 | 2.56 | -10.99% |
| SentTree ACK depth 8,192 (ms) | 14.20 | 14.41 | +1.49% |

Percentages use the underlying JSON precision, before rounding converted units for display.
