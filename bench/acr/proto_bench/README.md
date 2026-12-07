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
- `SERVER_CPUS` and `CLIENT_CPUS`: disjoint `taskset` lists. Select separate physical cores rather than sibling threads. The published runs set `SERVER_CPUS=4,66,82,100` and `CLIENT_CPUS=24,28,60,64,68,80,126,156`; the command above uses the runner defaults unless you set these variables. Check your CPU topology before reusing these lists.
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
- **`https-psk`:** Four issuers per language warm their ticket caches before timing 64 new HTTP/1.1 connections each. Alien uses `acr_http_pool`, Go uses `tls.NewLRUClientSessionCache`, and Node.js passes the ticket from its TLS `session` event. Each timed request must negotiate TLS 1.3 resumption on a new socket and return the exact echoed ID. Every sample must report `psk_resumed=256`, `checksum=32896`, and `tls_cipher=4865` (`TLS_AES_128_GCM_SHA256`). Alien and Node pin that suite to match Go's TLS 1.3 selection. The rates include native client overhead; they are not a server-only or cipher-matched comparison against `https-fresh`. The test verifies resumption, not ticket rotation or single-use policy. This optional cell is not part of the historical Wave 11 scorecard below.
- **gRPC isolation:** Each RPC runs in a fresh handler actor. The measured dispatch API passes a top-level function and plain arguments, rather than copying a captured route table into each child. These results do not apply to the route-table API.
- **Process measurements:** Raft reports commit wall time separately from election. Actor scale times spawn through readiness, then barrier release through summation. CPU and VmHWM describe the workload process. QUIC is a no-loss loopback showcase; SentTree timings include construction and ACK of the oldest half of the packets.

## Wave 11 results (`b429e9642`)

All **140 samples across 28 implemented cells** completed and matched their expected checksums, with **zero failures or skips**. Each QUIC sample includes six separately checksum-verified subtests. See [results.json](results.json) for the raw samples and per-metric medians.

Five rounds on Linux 6.16.1 x86-64, AMD EPYC Genoa (166 logical CPUs), with Go 1.27.3, Node.js 24.19.0, and Erlang/OTP 26. The four server CPUs and eight load-generator CPUs occupied disjoint physical cores, with one logical CPU per core. Alien used the default epoll backend; the [`io_uring` bakeoff](../../../docs/ACR.md#linux-completion-io-bakeoff-w4) is a separate measurement.

The HTTPS probes and first gRPC connection recorded ChaCha20-Poly1305 (`4867`) for Alien and Go and AES-256-GCM (`4866`) for Node.js. These are stack-default comparisons, not cipher-matched TLS measurements. The load generator uses the library's default key-exchange group list, which offers both `X25519MLKEM768` and `X25519` despite the runner's older X25519-only metadata note. The benchmark does not record the negotiated group or isolate hybrid key exchange.

| Workload | Language | req/s | p50 (µs) | p99 (µs) | Server CPU ms (µs/req) | Server VmHWM (KiB) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `https` | Alien | 183,055.27 | 207.05 | 782.17 | 441.49 (13.80) | 30,568 |
| `https` | Go | 139,242.54 | 316.50 | 2,111.18 | 667.05 (20.85) | 15,776 |
| `https` | Node.js | 27,170.80 | 2,189.09 | 4,752.98 | 1,232.14 (38.50) | 97,060 |
| `https-fresh` | Alien | 1,682.19 | 2,313.48 | 3,489.64 | 257.74 (1,006.80) | 11,292 |
| `https-fresh` | Go | 1,819.69 | 2,114.14 | 3,049.33 | 170.09 (664.43) | 14,620 |
| `https-fresh` | Node.js | 957.19 | 3,737.97 | 7,130.66 | 263.23 (1,028.23) | 74,604 |
| `grpc-tls` | Alien | 99,443.60 | 521.59 | 3,487.97 | 210.42 (32.88) | 11,064 |
| `grpc-tls` | Go | 62,727.82 | 894.74 | 3,133.78 | 349.45 (54.60) | 15,488 |
| `grpc-tls` | Node.js | 24,825.37 | 2,126.68 | 6,033.92 | 345.99 (54.06) | 120,312 |
| `grpc-h2c` | Alien | 116,284.00 | 439.38 | 1,558.10 | 179.85 (28.10) | 8,816 |
| `grpc-h2c` | Go | 56,888.51 | 961.12 | 2,462.12 | 369.64 (57.76) | 14,656 |
| `grpc-h2c` | Node.js | 28,993.78 | 2,025.79 | 5,252.65 | 315.18 (49.25) | 116,744 |

| Raft | commits/s | Commit wall (ms) | Election (ms) | CPU ms (µs/commit) | VmHWM (KiB) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alien | 45,977.94 | 22.27 | 155.13 | 44.15 (43.12) | 6,012 |
| Go | 55,245.69 | 18.54 | 154.91 | 28.05 (27.39) | 15,368 |
| Erlang | 58,707.49 | 17.44 | 164.41 | 31.12 (30.39) | 64,004 |

| Live actors | Language | Spawn to ready (ms) | Release to sum (ms) | CPU (ms) | VmHWM (KiB) | KiB/actor |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100,000 | Alien | 177.71 | 83.36 | 834.33 | 180,136 | 1.80 |
| 100,000 | Go | 180.82 | 52.38 | 612.14 | 290,244 | 2.90 |
| 100,000 | Erlang | 329.18 | 221.48 | 1,327.58 | 356,016 | 3.56 |
| 100,000 | Node.js | 204.11 | 42.23 | 616.97 | 223,656 | 2.24 |
| 250,000 | Alien | 360.18 | 235.59 | 1,807.67 | 416,592 | 1.67 |
| 250,000 | Go | 449.66 | 125.52 | 1,594.22 | 714,132 | 2.86 |
| 250,000 | Erlang | 882.12 | 566.78 | 3,620.77 | 785,216 | 3.14 |
| 250,000 | Node.js | 428.02 | 66.14 | 1,184.16 | 443,068 | 1.77 |
| 500,000 | Alien | 575.80 | 369.37 | 3,372.47 | 794,804 | 1.59 |
| 500,000 | Go | 845.74 | 252.64 | 3,017.69 | 1,424,108 | 2.85 |
| 500,000 | Erlang | 1,741.14 | 1,126.81 | 7,151.77 | 1,481,736 | 2.96 |
| 500,000 | Node.js | 857.69 | 121.20 | 2,696.72 | 693,444 | 1.39 |

| HTTP/3 (Alien only) | req/s | p50 (µs) | p99 (µs) |
| --- | ---: | ---: | ---: |
| GET | 9,343.59 | 412.33 | 769.52 |
| 8 KiB echo | 3,379.40 | 1,110.43 | 2,127.49 |

HTTP/3 rates use the median `elapsed_ns` for each workload. Alien had the highest request rate on keep-alive HTTPS and both gRPC variants. Go led fresh HTTPS and used the least CPU per Raft commit; Erlang had the highest median Raft commit rate. Alien reached the live-actor barrier first at all three sizes. Node.js had the fastest release phase and the lowest peak RSS at 500,000.

### Before and after: Alien medians

Wave 10 values come from the [published `9a9203902` scorecard](https://github.com/yariv/alien/blob/e64a4e0f3/bench/acr/proto_bench/results.json). Both runs used the same server/client CPU sets. Between the two commits, `b3dbaf3d0` changed the shared Alien TLS 1.3 client default ClientHello from X25519-only (`TLS_CHACHA20_POLY1305_SHA256` / `TLS_AES_128_GCM_SHA256`) to offering hybrid `X25519MLKEM768` + `X25519` key shares and `TLS_AES_256_GCM_SHA384` (the negotiated group is not recorded in `results.json`). Consequently, the `https-fresh` rows below are **not like-for-like** across Wave 10 and Wave 11 (Go's `https-fresh` also dropped `-44.93%` and Node.js dropped `-30.35%`, and Node.js switched from ChaCha20-Poly1305 to AES-256-GCM while Alien and Go recorded ChaCha20-Poly1305 in both). These are cross-run differences, not isolated effects of any one compiler, runtime, or protocol change. Percentages use the underlying JSON precision before rounding converted units for display.

| Metric | Wave 10 (`9a9203902`) | Wave 11 (`b429e9642`) | Change vs Wave 10 |
| --- | ---: | ---: | ---: |
| `https` req/s | 206,427.88 | 183,055.27 | -11.32% |
| `https` server CPU (µs/req) | 14.26 | 13.80 | -3.25% |
| `https-fresh` req/s *(not like-for-like: default client ClientHello changed in `b3dbaf3d0`)* | 2,563.85 | 1,682.19 | -34.39% |
| `https-fresh` server CPU (µs/req) *(not like-for-like)* | 562.09 | 1,006.80 | +79.12% |
| `https-fresh` server CPU (ms/sample) *(not like-for-like)* | 143.89 | 257.74 | +79.12% |
| `grpc-tls` req/s | 49,934.96 | 99,443.60 | +99.15% |
| `grpc-tls` server CPU (µs/req) | 51.14 | 32.88 | -35.72% |
| `grpc-h2c` req/s | 61,001.20 | 116,284.00 | +90.63% |
| `grpc-h2c` server CPU (µs/req) | 42.98 | 28.10 | -34.62% |
| `raft` commits/s | 71,268.23 | 45,977.94 | -35.49% |
| `raft` CPU (µs/commit) | 27.61 | 43.12 | +56.15% |
| `scale-100k` spawn to ready (ms) | 163.37 | 177.71 | +8.78% |
| `scale-100k` release to sum (ms) | 79.12 | 83.36 | +5.35% |
| `scale-100k` KiB/actor | 1.86 | 1.80 | -3.21% |
| `scale-250k` spawn to ready (ms) | 305.24 | 360.18 | +18.00% |
| `scale-250k` release to sum (ms) | 203.26 | 235.59 | +15.91% |
| `scale-250k` KiB/actor | 1.73 | 1.67 | -3.57% |
| `scale-500k` spawn to ready (ms) | 548.40 | 575.80 | +5.00% |
| `scale-500k` release to sum (ms) | 408.37 | 369.37 | -9.55% |
| `scale-500k` KiB/actor | 1.65 | 1.59 | -3.55% |
| HTTP/3 GET req/s | 8,070.12 | 9,343.59 | +15.78% |
| HTTP/3 8 KiB echo req/s | 1,985.64 | 3,379.40 | +70.19% |
| SentTree ACK depth 128 (ms) | 0.27 | 0.21 | -20.38% |
| SentTree ACK depth 512 (ms) | 0.55 | 0.48 | -12.30% |
| SentTree ACK depth 2,048 (ms) | 2.56 | 2.24 | -12.55% |
| SentTree ACK depth 8,192 (ms) | 14.41 | 13.14 | -8.85% |
