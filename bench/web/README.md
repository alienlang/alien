# AlienWeb Benchmark Suite (`bench/web/`)

Reproducible head-to-head server benchmarks comparing **AlienWeb (`exp.web`, pure `.aln` on ACR `--acr -O2`)** against **Go 1.27 (`net/http`, `html/template`)**, **Node.js v22 (`node:cluster` x 4)**, and **C (`gcc -O3`, 4-thread `SO_REUSEPORT` `epoll`)** on matched workloads (`W=4` workers, shared raw-TCP `TCP_NODELAY` keep-alive load generator `loadgen.go`, response checksums verified on every run).

## Workloads

- **W1 (Dynamic Routed JSON REST API, HTTP/1.1)**: `GET /users/:id/posts/:slug?fmt=short` (`64` clients x `500` varying requests = `32,000` reqs) with security headers (`x-content-type-options: nosniff`, `x-frame-options: DENY`) and dynamic JSON output. Bit-exact checksum verified across all 4 arms. No static wire caching.
- **W3 (Typed Binary RPC, `ALNR` v1)**: `32` persistent TCP clients x `1,000` unary RPCs = `32,000` RPCs encoding 61-bit `i64` inputs and returning `x * 3 + 7` over the exact 16-byte LE `ALNR` v1 frame format. Bit-exact checksum verified across all 4 arms.
- **W4 (Auto-Escaped SSR HTML, 100-Row Table)**: `GET /table/:page` (`32` clients x `100` pages = `3,200` pages / `320,000` escaped rows) rendering adversarial text (`User <id> & "quote" 'x'`) and URL validation (blocking `java\tscript:alert(1)` -> `#blocked-url`) over HTTP/1.1. Bit-exact checksum verified across AlienWeb, C `-O3`, and Node.js; Go `html/template` uses `&#34;`/`&#39;` entity spelling rather than `&quot;`/`&#x27;` and is checked for run-to-run determinism.
- **W8a (Full-Stack HTTP + 10k In-Memory KV)**: `GET /kv/:id` (`64` clients x `500` requests = `32,000` reqs) serving live key lookups from a 10,000-entry store. Bit-exact checksum verified across all 4 arms.

## Measured Results (Linux x86-64, EPYC 192-vCPU quiet host, `W=4`, median of 5 runs)

| Workload | Metric | AlienWeb (`--acr -O2`) | C (`gcc -O3` `epoll`) | Go `1.27` (`net/http`) | Node.js `v22` (`cluster` x 4) |
| --- | --- | ---: | ---: | ---: | ---: |
| **W1: Dynamic JSON API** (`32k` reqs) | req/s (`p50` / `p99` us, peak VmHWM) | **494,597** (`115` / `359` us, `5.0 MB`) | 617,372 (`75` / `260` us, `2.7 MB`) | 239,260 (`205` / `980` us, `23.2 MB`) | 126,678 (`331` / `1,630` us, `381.9 MB`) |
| **W3: Binary RPC `ALNR` v1** (`32k` RPCs) | RPC/s (`p50` / `p99` us, peak VmHWM) | **563,265** (`48` / `120` us, `3.8 MB`) | 659,032 (`38` / `106` us, `2.6 MB`) | 533,650 (`54` / `135` us, `14.2 MB`) | 303,991 (`82` / `318` us, `363.2 MB`) |
| **W4: Auto-Escaped SSR HTML** (`3.2k` pages / `320k` rows) | pages/s (`p50` / `p99` us, peak VmHWM) | **68,455** (`N64`: `354` / `653` us, `5.2 MB`; default `16 KiB`: `61,825`, `3.6 MB`) | 125,512 (`150` / `412` us, `2.7 MB`) | 6,903 (`3,987` / `13,997` us, `23.1 MB`) | 15,420 (`1,513` / `5,742` us, `380.9 MB`) |
| **W8a: Full-Stack HTTP + 10k KV** (`32k` reqs) | req/s (`p50` / `p99` us, peak VmHWM) | **492,970** (`112` / `552` us, `29.2 MB`) | 644,876 (`68` / `200` us, `2.7 MB`) | 247,391 (`200` / `912` us, `22.9 MB`) | 118,090 (`321` / `2,209` us, `379.5 MB`) |

**Key Highlights**:
- Beats **Go 1.27** on every workload: **2.07x** on W1 JSON API, **1.06x** on W3 Binary RPC, **9.92x** on W4 SSR HTML (`html/template`), and **1.99x** on W8a KV, with **3.7x to 4.6x lower peak VmHWM** on W1/W3/W4.
- Beats **Node.js v22 (`cluster` x 4)** on every workload: **3.90x** on W1, **1.85x** on W3, **4.44x** on W4, and **4.17x** on W8a, with **13x to 95x lower summed-process peak VmHWM**.
- Reaches **80%** of hand-written minimal C `-O3` `epoll` on W1 JSON API, **85%** on W3 Binary RPC, and **76%** on W8a KV while enforcing RFC 9112 anti-smuggling validation, per-request monotonic wall-clock timestamps, compiled radix routing, unforgeable `SafeHtml` active-MIME sink checks, and isolated green actors (whereas `bench_web_c.c` is a minimal hardcoded-route benchmark harness).

## Reproduce

```sh
./bench/web/run_web_bench.sh
```
