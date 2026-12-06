# ACR Protocol & Scale Benchmarks (Alien vs Go, Node.js, Erlang)

These benchmarks compare ACR's protocol libraries and actor runtime with the standard libraries of Go, Node.js and Erlang/OTP on the same host. Every arm is a separate server process, and one pinned Alien load generator drives every network server. They are measurements, not regression thresholds. The [concurrency suite](../conc_bench/README.md) covers actor ping-pong, ring, fan-out, churn and plaintext HTTP/1.1 keep-alive.

## Reproduce

On Linux x86-64 with `/proc`, from the repository root:

```sh
make compiler tools
./bench/acr/proto_bench/run_proto_bench.aln
```

[run_proto_bench.aln](run_proto_bench.aln) builds every arm once and then runs `RUNS` rounds (default 5). Each round runs every workload and language in turn, so load drift affects all arms alike. It reports per-metric medians and writes [results.json](results.json) with raw samples, checksums, tool versions and source fingerprints. Go, Node.js, Erlang (`erl`/`erlc`), `openssl`, `taskset` and `timeout` are optional. The runner checks for each one first, and a missing tool prints `[SKIP] <check>: <tool> not found`. Its arms are then recorded as skipped, never as passing. Without `openssl`, `srv_alien -- gen-cert` writes the Ed25519 test certificate. Node is resolved through `process.execPath`, preferring `/usr/bin/node`, so a telemetry wrapper never runs inside a measurement.

Environment variables:
- `RUNS`: number of rounds (default 5).
- `WORKERS`: server workers (default 4).
- `CLIENT_WORKERS`: load-generator workers (default 8).
- `SERVER_CPUS` and `CLIENT_CPUS`: taskset lists (defaults: the top 4 CPUs for servers, the 8 below them for the client).
- `ONLY` and `LANGS`: comma lists that limit the workloads and languages run.
- `OUT_JSON`: output path. A partial run writes `results.partial.json` unless this is set.

## Method

- **Same load, same checks.** [load_alien.aln](load_alien.aln) is one ACR binary, pinned to `CLIENT_CPUS`, that drives every server.
  - Untimed warm-up requests on every connection precede a barrier. The timed interval runs from release to the last verified reply.
  - Every response body is checked, and every sample must reproduce the checksum `N*(N+1)/2`.
  - The TLS client pins the server's Ed25519 public key.
- **Server resources.** The load generator measures each server process from the outside, around the timed interval:
  - CPU is the sum of `/proc/<pid>/task/*/schedstat` run time (user plus system) for all server threads.
  - VmHWM is the server's peak RSS.
- **Parallelism.** Servers run pinned to `SERVER_CPUS` with four workers: `ALIEN_ACR_WORKERS=4`, `GOMAXPROCS=4` and `erl +S 4:4`. Node.js runs one single-threaded event loop on the same CPUs, so its throughput is one core's worth by design.
- **In-process workloads.** Raft, the actor scale test and QUIC run in a single process. That process reports elapsed time, `cpu_ns` (schedstat over its own threads) and VmHWM itself.

| Workload | Alien | Go (stdlib) | Node.js (stdlib) | Erlang/OTP | Load per sample |
| --- | --- | --- | --- | --- | --- |
| `https`: TLS 1.3 HTTP/1.1 keep-alive POST echo | [srv_alien](srv_alien.aln) on lib/acr_http + lib/acr_tls | `crypto/tls` + `net/http` | `node:https` | n/a (no `ssl` application in this host's OTP) | 64 connections x 500 requests, 50 warm-up each |
| `https-fresh`: one TLS 1.3 handshake per request | same | same | same | n/a | 4 connections x 64 sequential fresh connections |
| `grpc-tls`: unary gRPC echo, HTTP/2 over TLS 1.3 (ALPN h2) | lib/acr_grpc, dispatch API (see below) | `net/http` h2 | `node:http2` | n/a (no `ssl` application in this host's OTP) | 4 connections x 16 streams x 100 calls, 20 warm-up |
| `grpc-h2c`: the same over cleartext HTTP/2 | lib/acr_grpc, dispatch API | `net/http` h2c (`SetUnencryptedHTTP2`) | `node:http2` | n/a (OTP's `inets` httpd is HTTP/1.1 only) | same |
| `raft`: 3 in-process replicas, 1,024 serial commits | lib/acr_raft | channels, same protocol | n/a | processes, same protocol | election, then 1,024 puts through the leader |
| `scale-*`: N live actors, spawn to ready, then release to sum | ACR actors | goroutines | async tasks | processes | N = 100k, 250k, 500k |
| `quic`: HTTP/3 GET and 8 KiB echo, SentTree ACK | lib/acr_quic ([bench_quic_h3](bench_quic_h3.aln)) | n/a | n/a (`node:quic` not in standard builds) | n/a | 1,600 GETs, 400 echoes |

The Go and Erlang Raft arms ([bench_go.go](bench_go.go), [bench_erl.erl](bench_erl.erl)) mirror lib/acr_raft.aln:
- a router actor that relays every RPC, with a reference round trip per client call;
- 25 ms ticks and staggered elections;
- batches of up to 128 entries;
- log compaction at 256 entries, with InstallSnapshot for lagging followers.

C and Rust are marked n/a: their standard libraries have no TLS, HTTP/2 or green threads. For OS-thread fan-out, see conc_bench. Node's `https` and OTP's `ssl` both wrap OpenSSL; Node's ships with every Node build and is included, while this host's OTP build has no `ssl` application, so Erlang has no TLS arm here.

Every gRPC call runs in a fresh handler actor, as it must: a reused actor would carry one caller's mailbox messages, links and monitors into the next caller's call on a shared connection. [srv_alien](srv_alien.aln) serves through `grpc-server-start-dispatch-opts`: each handler actor runs a top-level dispatch function as its entry, spawned with plain arguments, so nothing is copied per call. The route-table API (`grpc-server-start`, the `-routes` server modes) instead spawns a closure over the table, and the runtime copies a closure's captures into every child (1 mmap + 2 munmap per spawn); its numbers are given separately below.

Each sample also records the negotiated TLS 1.3 suite (`tls_cipher`). Every arm negotiates TLS_CHACHA20_POLY1305_SHA256 with X25519 and the pinned Ed25519 certificate (ALPN `h2` for gRPC).

## Results

Median of 9 interleaved rounds on Linux 6.16.1 x86-64, AMD EPYC Genoa (192 logical CPUs), measured at `11bace21` (its benchmark and library sources are byte-identical to this branch after its final rebase; see `sources_sha256` in results.json) with Go 1.27.3, Node.js 24.19.0 and Erlang/OTP 26. Server CPU and VmHWM belong to the server process only. Rounds rotate the language order.

The host was shared with other jobs (load average 40-83 during this run, and their processes also ran on the pinned CPUs), so absolute rates varied by up to 2x between runs and p99 tails are inflated in this one; every arm in a round saw the same load. Across the four runs of these exact sources (5-9 rounds each), Alien's gRPC h2c throughput was 1.08-1.19x Go's and its gRPC TLS throughput 0.97-1.22x Go's, with a lower p50 than Go in every run.

| Workload | Language | req/s | p50 (us) | p99 (us) | server CPU ms (us/req) | server VmHWM (KiB) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| https | Alien | 172,153 | 338 | **645** | 601 (18.8) | **13,904** |
| https | Go | **174,906** | **250** | 1,459 | **576 (18.0)** | 15,692 |
| https | Node.js | 38,074 | 1,529 | 2,901 | 896 (28.0) | 96,140 |
| https-fresh | Alien | 356 | 11,272 | 16,479 | 1,165 (4,549) | 15,288 |
| https-fresh | Go | **439** | **8,957** | **11,781** | **109 (426)** | **14,068** |
| https-fresh | Node.js | 413 | 9,649 | 12,980 | 236 (923) | 75,088 |
| grpc-tls | Alien | 25,653 | **1,569** | 12,452 | 456 (71.2) | **11,184** |
| grpc-tls | Go | **26,570** | 1,853 | **10,563** | 422 (65.9) | 15,212 |
| grpc-tls | Node.js | 16,586 | 2,747 | 15,518 | **392 (61.2)** | 120,700 |
| grpc-h2c | Alien | **46,975** | **769** | **7,230** | **300 (46.9)** | **5,268** |
| grpc-h2c | Go | 39,485 | 992 | 10,535 | 364 (56.9) | 14,576 |
| grpc-h2c | Node.js | 19,074 | 2,166 | 13,584 | 355 (55.5) | 115,968 |

| Raft | commits/s | commit wall (ms) | CPU ms (us/commit) | VmHWM (KiB) |
| --- | ---: | ---: | ---: | ---: |
| Alien | 10,188 | 100.5 | 178 (173) | **3,804** |
| Go | **39,546** | **25.9** | **32.2 (31.5)** | 15,876 |
| Erlang | 37,669 | 27.2 | 36.9 (36.0) | 64,804 |

| Live actors | Language | spawn to ready (ms) | release to sum (ms) | CPU (ms) | VmHWM (KiB) | KiB/actor |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 100,000 | Alien | **178** | 82 | 699 | **186,316** | **1.86** |
| 100,000 | Go | 197 | 61 | 665 | 290,528 | 2.91 |
| 100,000 | Erlang | 399 | 268 | 1,463 | 357,520 | 3.58 |
| 100,000 | Node.js | 194 | **35** | **540** | 223,480 | 2.23 |
| 500,000 | Alien | **462** | 385 | 2,841 | 824,832 | 1.65 |
| 500,000 | Go | 724 | 287 | 2,835 | 1,424,084 | 2.85 |
| 500,000 | Erlang | 1,444 | 1,168 | 6,500 | 1,481,696 | 2.96 |
| 500,000 | Node.js | 729 | **97** | **2,329** | **691,828** | **1.38** |

These are Alien-only results, since no other standard library ships QUIC:
- HTTP/3: 8,029 GETs/s (p50 429 us, p99 1,005 us) and 1,377 8 KiB echoes/s (p50 2.80 ms).
- SentTree construction plus ACK: 1.38, 1.33, 2.88 and 14.20 ms at depths 128, 512, 2,048 and 8,192.

### What changed in the libraries

Same [srv_alien](srv_alien.aln) source and the same pinned client, built against origin/main's lib/ and against this branch's, alternated within one quieter window (median of 5 each):

| Alien server | origin/main: calls/s, p50, server CPU | this branch: calls/s, p50, server CPU |
| --- | --- | --- |
| grpc-h2c, dispatch API | 15,434/s, 4.08 ms, 1,185 ms | **88,187/s, 0.61 ms, 232 ms** |
| grpc-h2c, route table | 15,357/s, 4.14 ms, 1,215 ms | 32,702/s, 1.83 ms, 593 ms |
| grpc-tls, dispatch API | 15,453/s, 4.04 ms, 1,263 ms | **51,251/s, 1.12 ms, 382 ms** |
| grpc-tls, route table | 14,858/s, 4.20 ms, 1,314 ms | 30,476/s, 1.88 ms, 644 ms |
| https-fresh | 242/s, 15.9 ms, 10.1 ms per handshake | **349/s, 11.4 ms, 4.6 ms per handshake** |
| https keep-alive | 186,423/s, 311 us, 559 ms | 185,889/s, 317 us, 572 ms (unchanged) |

The changes behind these numbers:
- **gRPC handler actors:** each RPC still gets a fresh handler actor, but its watcher is pooled per connection and runs no user code, so a route-table server spawns one actor per RPC instead of two. A dispatch thunk is now spawned directly as the handler actor's entry: a top-level dispatch function is passed with plain arguments, so no closure is copied per RPC (route tables still spawn a closure over the table). A watcher reports idle only after its handler is gone. A crash, a watcher that dies, or a handler that exits without a status fails the call at once with UNKNOWN; cancellation and deadlines kill the handler as before. A dispatch thunk should tail-call `grpc-dispatch-unary` / `grpc-dispatch-stream`: work after the final status holds an in-flight slot with no stream deadline left to cancel it. [t_r16_acr_grpc_handler_isolation](../../../tests/acr/t_r16_acr_grpc_handler_isolation.aln) checks that late replies, links, queued messages and dying linked helpers never cross calls, for route tables over h2c and dispatch thunks over h2c and TLS.
- **gRPC client:** the client's per-call proxy actor is spawned with plain arguments instead of a closure.
- **gRPC TLS reads:** the gRPC TLS reader keeps a 4 KiB read-ahead buffer, so a record costs one socket read instead of two.
- **X25519 and Ed25519 field arithmetic:** lib/acr_tls uses ten radix-2^25.5 limbs instead of fifteen 17-bit limbs. X25519 went from 0.99 to 0.39 ms, Ed25519 sign from 2.7 to 1.3 ms and verify from 2.8 to 1.4 ms. Outputs are byte-identical.
- **TLS server key:** the server profile caches the Ed25519 public key, so CertificateVerify needs one scalar multiplication instead of two.

### Remaining gaps and their causes

- **HTTPS keep-alive vs Go (req/s -2%, CPU +4%, p50).** Alien leads on p99 (2.3x lower) and on VmHWM. Per request, the Alien server does:
  - 2 `recvfrom` calls, because lib/acr_tls reads each record with two exact reads (no read-ahead buffer in `TLSConnection`);
  - a TLS-gate round trip of two messages in lib/acr_http;
  - about 10 raw `clock_gettime` syscalls, because the runtime does not use the vDSO.

  With equal throughput and 64 connections, mean latency is fixed by Little's law. Go's lower p50 comes with a 2.3x higher p99.
- **gRPC with the route-table API (about 0.37x the dispatch API's calls/s).** Spawning a closure copies its captures into the child through a fresh mapping (1 mmap + 2 munmap, with TLB-shootdown IPIs to every worker). Route-table servers pay that once per RPC; the dispatch API avoids it today, and a pooled capture allocator in the runtime would remove it for every closure spawn.
- **HTTPS fresh connections (server CPU 4.5 vs 0.43 ms per handshake).** At W=1 a handshake costs:
  - about 1.4 ms of elliptic-curve arithmetic;
  - about 0.5 ms of other user time;
  - about 0.9 ms of system time: the runtime maps a fresh GC space per minor collection, giving 75 mmap and 148 munmap per handshake.

  ALIEN_ACR_NURSERY_KB=256 removes 40% of the W=4 server CPU. Next steps:
  - fixed-base comb tables for key generation and signing, estimated -0.65 ms;
  - a 64x64->128-bit multiply primitive, without which pure-fixnum field arithmetic stays well behind OpenSSL and Go assembly.
- **Raft (4-5x wall, 6-9x CPU vs Go across runs).** 60% of samples sit in the ACR worker's idle spin, plus 10% in `rt_spin_lock`, while one serial message chain hops between four pinned workers. Unpinned, Alien commits in about 28 ms. This is a runtime scheduling issue, not a library one.
- **Actor scale vs Node.js (release to sum, CPU, memory per actor).** Node resolves promises inside one loop. Alien's barrier delivers and wakes 500k mailboxes across workers, and its per-actor footprint is 1.65 KiB against Node's 1.38 KiB. Both are runtime properties.

The runtime findings went to the owner of src/xa_acr_runtime*.aln with measurements:
- closure-capture mmap churn;
- the idle spin;
- GC space reuse;
- vDSO clocks;
- the reactor's mapped buffer for reads over 4 KiB.
