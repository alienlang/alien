# ACR Protocol & Scale Showcase

These are single-host Alien ACR workloads, not cross-language rankings or regression thresholds. The existing [concurrency comparison](../conc_bench/README.md) measures separate actor and plaintext HTTP/1.1 workloads.

## Reproduce

On Linux x86-64 with `/proc`, from the repository root:

```sh
make compiler build/alien
./bench/acr/proto_bench/run_proto_bench.sh
```

The runner uses Bash, Git, coreutils and `/usr/bin/python3` (standard library only, for result validation and JSON output). It builds each Alien executable once with `--acr -O2`, then runs each binary three times in fresh processes, with a separate trio for each scale size. Runs are serial, with four ACR workers and a 550,000 live-actor limit. Compilation is excluded from workload timings. No external servers, certificates, or protocol clients are required. Run on a quiet machine with at least 2 GiB of free RAM. The runner caps virtual memory at 8 GiB; the recorded run also used `systemd-run --user --scope -p MemoryMax=4G`. Every run checks actual replies or replica state against deterministic expectations. A timeout, nonzero exit, missing result or checksum mismatch leaves [results.json](results.json) untouched.

Raw timings use a monotonic clock and are recorded in nanoseconds. Each summary column is the median of three corresponding samples, not necessarily from the same process. Request and commit rates use operations divided by the median elapsed time. For RPC/HTTP latency, each sample uses nearest-rank percentiles over completed round trips. The clients connect to `127.0.0.1` on OS-assigned ports. HTTP/3 also binds specifically to loopback; the HTTPS and h2c server helpers use their default IPv4 bind address. Run on an isolated development machine, not a production endpoint.

## Workloads

- **Actor scale:** At 100k, 250k, and 500k, every actor signals readiness and remains live until released. Spawn time includes waiting for all readiness messages. Barrier-sum time covers broadcast and collecting the sum of IDs `1..N`. `VmHWM` is Linux's peak RSS in KiB for the whole process, read from `/proc/self/status` after the sum. KiB/actor is that peak divided by N, not an incremental allocation estimate.
- **TLS 1.3 HTTPS:** Four concurrent clients POST unique decimal IDs to an ACR HTTPS echo handler. Each pins the generated test certificate's public key. For keep-alive, each client establishes its TLS session before the barrier and sends 800 requests on it. The timed wall interval includes release, verified replies, and session close; the request latency excludes handshake and close. The separate fresh case makes 128 requests per client with a new TCP/TLS session per request.
- **HTTP/2 and gRPC:** Send 2,048 unary Protobuf echo RPCs over one cleartext HTTP/2 connection. Compare one issuing actor with four actors sharing one connection and issuing independently on multiplexed streams. The wall timer starts after connect, and no warm-up calls are dropped. Each response must carry gRPC status OK and the exact request payload.
- **QUIC and HTTP/3:** Four clients share one pinned QUIC connection. Each HTTP/3 request opens its own stream. Measure 1,600 small GETs returning the ID from the path and 400 POSTs echoing 8 KiB each. The wall timer excludes connect and shutdown. Client-side QUIC counters sampled just outside the timed interval include transport traffic such as ACKs, not just data packets. TX counts packets the client attempts to send, not packets confirmed delivered. Packet rates are the medians of the per-sample counter deltas divided by the corresponding elapsed time; they are not UDP datagram rates.
- **SentTree construction + ACK:** At each depth `N`, the in-memory `quic-debug-acks` hook populates packets `0..N-1` and processes one ACK range for the oldest `N/2`. Require no losses, the expected largest ACK number, the expected remaining count, and the exact sum of packet numbers `N/2..N-1`. The time includes hook setup, tree population, ACK processing, and result traversal; it is not standalone ACK or network throughput.
- **Raft:** Three autonomous in-process replicas. Startup time includes the initial leader election and discovery; the write timer covers 1,024 serial puts through the leader, waiting for a commit acknowledgement before submitting the next. Outside the timed interval, verify the commit and applied indices, term, roles, and all key/value pairs on all three replicas. The checksum sums the numeric values on all replicas, so it is `3 * 1024 * 1025 / 2`. This does not measure disk durability or transport across machines.

Each network case checks the status and exact body of every response and sums the verified response IDs `1..N`, giving a checksum of `N*(N+1)/2`. The scale case uses the same formula for the sum of worker replies.

## Results

Median of three on a quiet 192-vCPU Linux x86-64 host, Linux x86-64, AMD EPYC Genoa (192 logical CPUs), at base revision `199b4b14`. Build plus all samples took 34.2 seconds. See [results.json](results.json) for raw measurements, counters, checksums, and exact benchmark source fingerprints.

| Live green actors | Spawn to ready (ms) | Release to sum (ms) | VmHWM (KiB) | KiB/actor | Checksum |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 100,000 | 85.29 | 97.01 | 186,636 | 1.8664 | 5,000,050,000 |
| 250,000 | 212.97 | 209.16 | 441,332 | 1.7653 | 31,250,125,000 |
| 500,000 | 414.51 | 364.57 | 827,720 | 1.6554 | 125,000,250,000 |

| Network workload | Operations | Ops/s | p50 (us) | p99 (us) | Client QUIC TX / RX packets/s |
| --- | ---: | ---: | ---: | ---: | ---: |
| TLS 1.3 HTTPS keep-alive | 3,200 | 82,000.37 | 38.17 | 80.15 | n/a |
| TLS 1.3 HTTPS fresh connection | 512 | 144.10 | 27,671.60 | 32,970.60 | n/a |
| gRPC over h2c, serial | 2,048 | 5,149.27 | 188.56 | 288.98 | n/a |
| gRPC over h2c, four issuers | 2,048 | 8,759.06 | 446.37 | 579.78 | n/a |
| QUIC/HTTP/3 small GET | 1,600 | 9,940.54 | 383.26 | 558.02 | 19,067.19 / 18,694.42 |
| QUIC/HTTP/3 8 KiB echo | 400 | 1,727.72 | 2,260.27 | 3,527.61 | 16,046.21 / 15,853.84 |

| SentTree depth | Packets acknowledged | Construct + ACK hook (ms) | Remaining packet-number checksum |
| ---: | ---: | ---: | ---: |
| 128 | 64 | 1.180 | 6,112 |
| 512 | 256 | 1.532 | 98,176 |
| 2,048 | 1,024 | 3.472 | 1,572,352 |
| 8,192 | 4,096 | 11.961 | 25,163,776 |

| Raft replicas | Startup + leader discovery (ms) | Commits | Commit wall time (ms) | Commits/s | Replica checksum |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 3 | 151.83 | 1,024 | 27.71 | 36,947.77 | 1,574,400 |
