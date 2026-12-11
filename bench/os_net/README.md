# AlienOS Networking v3 Comparative Benchmarks (`bench/os_net/`)

Reproducible, apples-to-apples benchmark suite for AlienOS Networking v3 (`lib/os_net_*.aln`), implementing Sections 8.1 and 8.2 of [`docs/ALIEN-OS-NETWORKING-V3-DESIGN.md`](../../docs/ALIEN-OS-NETWORKING-V3-DESIGN.md).

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os-net-1-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os-net-1-light.svg">
    <img alt="AlienNet v3 Suites 1-3 Throughput" src="../../docs/assets/bench/os-net-1-light.svg" width="390">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os-net-2-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os-net-2-light.svg">
    <img alt="AlienNet v3 Suite 4 Memory and Wasm Bundles" src="../../docs/assets/bench/os-net-2-light.svg" width="390">
  </picture>
</p>

## Reproducing

- Run the pure-Alien harness end-to-end (compiles Alien `-O2` binaries, Wasm32 + JS bridge bundles, and C/Go baselines, pins execution to core 0 via `taskset -c 0`, asserts `ok_iters == iters` on every Alien loop, probes every native binary uniformly via `smaps_probe`, writes [`results.json`](results.json), and renders the four responsive Light/Dark SVGs):
  - `build/alien-run --lib-dir lib bench/os_net/run_bench.aln`
  - Or via Make: `make bench-aliennet`
- Verify freshness of checked-in SVGs and README numbers against [`results.json`](results.json):
  - `build/alien-run --lib-dir lib bench/os_net/run_bench.aln --check`
- All Alien binaries compile with `build/alien -O2` keeping every `os_net_access`, `K17`, RFC 5961, HPACK, QPACK, and TLS 1.3 check active. Alien ELFs are already emitted stripped (`strip_noop: true`, so `unstripped_bytes == stripped_bytes`).
- C baselines compile with `gcc -O3 -march=native` and Go baselines compile with `go build -ldflags="-s -w"`.
- Optional unfetched external comparators (`lwIP`, `smoltcp`, `llhttp`, `httparse`, `nghttp2`, `h2`, `x/net/http2`, `ls-qpack`, `h3`, `mbedTLS`, `rustls`, `libcurl+OpenSSL`, `reqwest+rustls`) probe local install paths, print `[SKIP]`, and record `"status": "unavailable"` in [`results.json`](results.json) (never fabricated). See `tools/scripts/setup-deps.sh` for SHA-256 pinned optional versions.

## Pairing Matrix Discipline (Sections 8.1 and 8.2)

Every row in [`results.json`](results.json) declares `id`, `status`, `role`, `io_boundary`, `exercised_features`, `included_artifacts`, and `metrics`:

- **Matched 2-bar ranked pairs only:** Only workloads performing strictly identical operations are ranked head-to-head:
  - Suite 2 HTTP/1.1 12-header codec (`alien_os_net_http1_codec` vs `go_net_http`, both pre-parsing the URL once outside the loop, building/writing the wire request, and parsing the wire response + draining the 42-byte body).
  - Suite 3 TLS 1.3 16 KiB record seal-only (`alien_os_net_tls_native_record_16k_seal` vs `c_openssl3_bio_record_16k_seal_only`, both unidirectional encrypt-only; OpenSSL drains raw ciphertext from the peer BIO outside the timer).
- **Standalone unmatched scopes (`role = "standalone-*"`):**
  - Suite 3 TLS 1.3 handshakes are reported strictly as `"role": "standalone-tls-handshake"` because Alien runs a client-only PIN-verified handshake against a prebuilt server flight (`X25519MLKEM768`, qualified via `tls-sans-io-port-v2-live-p`) whereas OpenSSL 3.5 runs a full client+server BIO pair with Ed25519 X.509 `SSL_VERIFY_PEER`.
  - Suite 4 OS-kernel-socket processes (`T2-host-v2`, `go_net_http_proc`, `c_openssl3_bio_proc`, `c_loopback_v6_proc`) are uniformly probed via `smaps_probe` at `PTRACE_EVENT_EXIT` and labeled `"role": "standalone-process-only"` (never ranked head-to-head across mismatched features or workload states).
- **Userspace-ring profiles & stub diagnostic:** `T1-TLS-Live` is qualified via `tls-sans-io-port-v2-live-p` (`acr_tls_sansio` live `TlsSansIoPortV2` passing `tls-sans-io-port-self-test-p`, distinct from legacy v1 `tls-sans-io-port-live-p`). Stub-only `T1-TLS` is isolated as `"role": "stub_overhead_only"`. `T2-native-tls-http` (dedicated profile without DoH/WS) is recorded as `"status": "unavailable"`.
- **Wasm32 + JS bridge bundles (`io_boundary = "wasm-fetch-bridge"`):** `T3-Wasm-prod` and `T3-Wasm-browser-v2` report exact matched totals (`stripped .wasm + web_net_bridge.mjs`, raw and gzipped).

## Latest Measured Results (`bench/os_net/results.json`)

### Suite 1: L2/L3 + TCP/IPv6 Packet Throughput & Loopback

- **1a. Userspace Ring (`userspace-ring`, `os_net_native_dualstack` + `os_net_tcp_srv`, RFC 5961 + live authority cut, shared pre-warmup, `ok_iters = 2000/2000`):**
  - 64 B segment: **1.75M seg/s** (p50 `0.391 us`, p95 `0.691 us`, p99 `0.862 us`, `106.7 MiB/s`)
  - 1,220 B segment: **1.87M seg/s** (p50 `0.391 us`, p95 `0.661 us`, p99 `0.761 us`, **`2,180.9 MiB/s`**)
  - Optional comparators `c_lwip_ring` (`lwIP`) and `rust_smoltcp_ring` (`smoltcp`): `[SKIP]` (`unavailable`)
- **1b. Provenance Loopback (`in-broker-loopback`, `os_net_loopback` `SINK-NET-LOOPBACK = 8` + full 8-scalar `os-acc-hwm-recv`, `ok_iters = 2000/2000`):**
  - 64 B payload: **1.78M msg/s** (p50 `0.400 us`, p95 `0.671 us`, p99 `0.781 us`, `108.5 MiB/s`)
  - 1,220 B payload: **1.87M msg/s** (p50 `0.391 us`, p95 `0.661 us`, p99 `0.741 us`, **`2,175.2 MiB/s`**)
- **1c. OS-Kernel IPv6 `::1` Socket Reference (`os-kernel-socket`, `standalone-process-only`, C `-O3 -march=native`):**
  - 64 B round-trip: `124.3k ops/s` (p50 `6.780 us`, p99 `23.806 us`, `15.2 MiB/s`)
  - 1,220 B round-trip: `123.5k ops/s` (p50 `7.021 us`, p99 `20.802 us`, `287.4 MiB/s`)

### Suite 2: Pure HTTP/1.1, HTTP/2 & HTTP/3/QPACK Codecs (`in-memory-codec`)

- **HTTP/1.1 12-Header Request Build + Response Parse (matched 1-to-1 work, pre-parsed URL):**
  - **Alien `os_net_http1_codec`:** **168.0k ops/s** (p50 `4.707 us`, p95 `8.844 us`, p99 `17.277 us`, `ok_iters = 2000/2000`)
  - **Go `net/http` (`-ldflags="-s -w"`):** `72.7k ops/s` (p50 `11.287 us`, p95 `22.834 us`, p99 `53.862 us`)
  - **Ratio:** Alien is **2.31x faster** than Go `net/http` with exact operation parity and strict RFC 9110 validation active.
- **Pure HTTP/2 (`os_net_h2`, standalone, 12-header HPACK encode+decode + 16 KiB DATA frame):**
  - **230.7k ops/s** (p50 `3.746 us`, p95 `5.989 us`, p99 `13.191 us`, **`3,604.8 MiB/s`**)
- **Pure HTTP/3 (`os_net_h3`, standalone, static non-Huffman QPACK + 16 KiB DATA frame):**
  - **48.1k ops/s** (p50 `19.239 us`, p95 `28.573 us`, p99 `41.062 us`, `752.3 MiB/s`)
- Optional comparators `c_llhttp`, `rust_httparse`, `c_nghttp2`, `rust_h2`, `go_x_net_http2`, `c_ls_qpack`, and `rust_h3`: `[SKIP]` (`unavailable`)

### Suite 3: Live Native TLS 1.3 (`in-memory-bio`, Transparent Attribution)

- **Matched 16 KiB Record Seal-Only (`ranked-tls-record-seal`, unidirectional encrypt-only):**
  - **Alien `os_net_tls_native` + `acr_tls_sansio` (`tls-v2-seal-tx-checked`):** `1457.0 MiB/s` (`93.2k ops/s`, p50 `9.524 us`, p95 `16.485 us`, p99 `41.133 us`, `ok_iters = 2000/2000`)
  - **C OpenSSL 3.5 BIO `record_16k_seal_only` (`SSL_write` only; raw BIO drain outside timer):** `4870.5 MiB/s` (`311.7k ops/s`, p50 `2.845 us`, p95 `3.676 us`, p99 `3.926 us`)
  - **`tls-v2-seal-tx-checked` wrapper overhead (no-op AEAD provider, measuring sequence-guard + KU-order + state + span checks):** p50 `0.060 us` (`10.62M ops/s`, `165,979.7 MiB/s`)
- **OpenSSL 3.5 Bidirectional 16 KiB Record Write+Read (`standalone-tls-record-rw`, encrypt + decrypt):**
  - `2,446.0 MiB/s` (`156.5k ops/s`, p50 `5.590 us`, p95 `7.241 us`, p99 `16.736 us`)
- **Standalone TLS 1.3 Handshakes (`standalone-tls-handshake`, unmatched scopes, unranked):**
  - **Alien `os_net_tls_native` + `acr_tls_sansio` (client-only PIN-verified, `X25519MLKEM768`, qualified via `tls-sans-io-port-v2-live-p`):** `2,612 ops/s` (p50 `0.3647 ms` / `364.7 us`, p95 `0.5141 ms` / `514.1 us`, p99 `0.5569 ms` / `556.9 us`)
  - **C OpenSSL 3.5 BIO (full client+server pair, Ed25519 X.509 `SSL_VERIFY_PEER`):**
    - Classical `X25519`: `1,387 ops/s` (p50 `0.7233 ms` / `723.3 us`, p95 `0.8074 ms` / `807.4 us`, p99 `0.8871 ms` / `887.1 us`)
    - Hybrid PQ `X25519MLKEM768`: `1,029 ops/s` (p50 `0.9632 ms` / `963.2 us`, p95 `1.1036 ms` / `1,103.6 us`, p99 `1.2186 ms` / `1,218.6 us`)
- Optional comparators `c_mbedtls_bio` (`mbedTLS`) and `rust_rustls_bio` (`rustls`): `[SKIP]` (`unavailable`)

### Suite 4: Whole-Process Memory (Uniform `smaps_probe` `Rss`/`Pss`) & Stripped Sizes

- **Userspace-Ring Native Profiles (`io_boundary = "userspace-ring"`, all `exit_code = 0`, `strip_noop = true`):**
  - **`T1-TLS-Live`** (`ranked-userspace-pin-tls`, qualified via `tls-sans-io-port-v2-live-p`): stripped `9.22 MiB`, `Rss = 9,464 KiB`, `Pss = 9,464 KiB`, `GC AnonRw = 1,296 KiB`
  - **`T1-TLS`** (`stub_overhead_only`, non-ranked diagnostic): stripped `6.59 MiB`, `Rss = 4,916 KiB`, `Pss = 4,916 KiB`, `GC AnonRw = 268 KiB`
  - **`T1-TLS-CA`** (`standalone-userspace-ca-interval`, CA + Roughtime whole-interval): stripped `9.51 MiB`, `Rss = 9,544 KiB`, `Pss = 9,544 KiB`, `GC AnonRw = 1,256 KiB`
  - **`T2-native-dualstack`** (`ranked-userspace-plain`, IPv4/IPv6 + TCP server + loopback): stripped `6.01 MiB`, `Rss = 5,092 KiB`, `Pss = 5,088 KiB`, `GC AnonRw = 188 KiB`
  - **`T2-native-tls-http`** (`ranked-userspace-tls-http`, without DoH/WS): `unavailable` (dedicated split profile not yet emitted)
  - **`T2-native-tls`** (`standalone-userspace-full`, TLS 1.3 + H1/H2 + DoH/DoT + WS/ALNR): stripped `10.91 MiB`, `Rss = 9,992 KiB`, `Pss = 9,992 KiB`, `GC AnonRw = 736 KiB`
  - Optional comparators `c_lwip_mbedtls_pin` and `rust_smoltcp_rustls_pin`: `[SKIP]` (`unavailable`)
- **OS-Kernel-Socket Processes (`io_boundary = "os-kernel-socket"`, `role = "standalone-process-only"`, uniform `smaps_probe`):**
  - **`T2-host-v2`** (`boot_selftest_exit`): stripped `11.35 MiB`, `Rss = 8,872 KiB`, `Pss = 8,872 KiB`, `GC AnonRw = 264 KiB`
  - **Go `net/http` codec** (`post_benchmark_exit`, no TLS/sockets): stripped `3.82 MiB`, `Rss = 10,980 KiB`, `Pss = 9,366 KiB`
  - **C OpenSSL 3.5 BIO** (`post_benchmark_exit`, dynamic `libssl`/`libcrypto`): stripped `23.0 KiB`, `Rss = 8,628 KiB`, `Pss = 5,057 KiB`
  - **C Linux IPv6 loopback socket** (`post_benchmark_exit`): stripped `14.9 KiB`, `Rss = 1,940 KiB`, `Pss = 184 KiB`
  - Optional comparators `c_libcurl_openssl` and `rust_reqwest_rustls`: `[SKIP]` (`unavailable`)
- **Wasm32 + JS Bridge Bundles (`io_boundary = "wasm-fetch-bridge"`, `--wasm-strip --wasm-compact --wasm-no-eh`):**
  - **`T3-Wasm-prod`:** `564,448 B` (`202,894 B` gz) `.wasm` + `48,665 B` (`11,572 B` gz) `web_net_bridge.mjs` = **`613,113 B` raw / `214,466 B` (`209.4 KiB`) gzip**
  - **`T3-Wasm-browser-v2`:** `540,828 B` (`191,175 B` gz) `.wasm` + `48,665 B` (`11,572 B` gz) `web_net_bridge.mjs` = **`589,493 B` raw / `202,747 B` (`198.0 KiB`) gzip**
