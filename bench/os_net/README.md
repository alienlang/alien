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
- C baselines (including `llhttp`, `nghttp2` HPACK C sources, and `ls-qpack` C sources) compile directly from source with `gcc -O3 -march=native -DNDEBUG` (never linking prebuilt archives with unknown flags) and Go baselines compile with `go build -ldflags="-s -w"`.
- Optional unfetched external comparators (`lwIP`, `smoltcp`, `httparse`, `h2`, `x/net/http2`, `h3`, `mbedTLS`, `rustls`, `libcurl+OpenSSL`, `reqwest+rustls`) probe local install paths, print `[SKIP]`, and record `"status": "unavailable"` in [`results.json`](results.json) (never fabricated). See `tools/scripts/setup-deps.sh` for SHA-256 pinned optional versions.

## Pairing Matrix Discipline (Sections 8.1 and 8.2)

Every row in [`results.json`](results.json) declares `id`, `status`, `role`, `io_boundary`, `exercised_features`, `included_artifacts`, and `metrics`:

- **Matched 2-bar ranked pairs only:** Only workloads performing strictly identical operations are ranked head-to-head:
  - Suite 2 HTTP/1.1 12-header codec (`alien_os_net_http1_codec` vs `go_net_http`, both building the 12-header wire request and materializing the 12-header response + 42-byte body).
  - Suite 3 TLS 1.3 16 KiB record seal-only (`alien_os_net_tls_native_record_16k_seal` vs `c_openssl3_bio_record_16k_seal_only`, both unidirectional encrypt-only; OpenSSL drains raw ciphertext from the peer BIO outside the timer).
  - Suite 3 TLS 1.3 16 KiB bidirectional seal+open (`alien_os_net_tls_native_record_16k_seal_open` vs `c_openssl3_bio_record_16k_write_read`, both full encrypt + decrypt with bit-exact plaintext verification outside per-iteration timing).
- **Standalone unmatched scopes (`role = "standalone-*"`, unranked reference comparisons):**
  - Suite 2 `c_llhttp` (`standalone-codec`): builds the exact same wire request (including `Connection: close` and `Accept-Encoding: identity`) and extracts all 12 header `(name, value)` spans into an array on parse, but is a zero-alloc callback+span parser without GC immutable header list/map allocation or request-side RFC 9110 validation.
  - Suite 2 HTTP/2 (`alien_os_net_h2` vs `c_nghttp2`, both `standalone-codec`): Alien emits raw non-Huffman HPACK literals (`h2_hpack_non_huffman`) while `nghttp2` Huffman-encodes and Huffman-decodes literals (`h2_hpack_huffman`).
  - Suite 2 HTTP/3 (`alien_os_net_h3` vs `c_ls_qpack`, both `standalone-codec`): Alien emits static non-Huffman QPACK literals (`h3_qpack_static_non_huffman`) while `ls-qpack` Huffman-encodes/decodes literals and maintains encoder history (`h3_qpack_huffman_history`).
  - Suite 3 TLS 1.3 handshakes (`standalone-tls-handshake`): Alien's PQ handshakes (`client_only_pin_verified` and `client_full_plus_server_flight_build_pin`, where server-side ClientFinished verification and X.509 chain path validation are not run) are reported in a separate standalone block from OpenSSL 3.5's two-sided `SSL_VERIFY_PEER` pair.
  - Suite 4 OS-kernel-socket processes (`T2-host-v2`, `go_net_http_proc`, `c_openssl3_bio_proc`, `c_loopback_v6_proc`) are uniformly probed via `smaps_probe` at `PTRACE_EVENT_EXIT` and labeled `"role": "standalone-process-only"` (never ranked head-to-head across mismatched features or workload states).
- **Userspace-ring profiles & stub diagnostic:** `T1-TLS-Live` is qualified via `tls-sans-io-port-v2-live-p` (`acr_tls_sansio` live `TlsSansIoPortV2` passing `tls-sans-io-port-self-test-p`, distinct from legacy v1 `tls-sans-io-port-live-p`). Stub-only `T1-TLS` is isolated as `"role": "stub_overhead_only"`. `T2-native-tls-http` (`examples/alien_os/net/net_t2_native_tls_http.aln`, TLS 1.3 + HTTP/1.1 + HTTP/2 without DoH/WS) is live-measured as `"role": "ranked-userspace-tls-http"`.
- **Wasm32 + JS bridge bundles (`io_boundary = "wasm-fetch-bridge"`):** `T3-Wasm-prod` and `T3-Wasm-browser-v2` report exact matched totals (`stripped .wasm + web_net_bridge.mjs`, raw and gzipped).

## Latest Measured Results (`bench/os_net/results.json`)

### Suite 1: L2/L3 + TCP/IPv6 Packet Throughput & Loopback

- **1a. Userspace Ring (`userspace-ring`, `os_net_native_dualstack` + `os_net_tcp_srv`, RFC 5961 + live authority cut, shared pre-warmup, `ok_iters = 2000/2000`):**
  - 64 B segment: **1.46M seg/s** (p50 `0.591 us`, p95 `0.751 us`, p99 `0.961 us`, `89.2 MiB/s`)
  - 1,220 B segment: **1.46M seg/s** (p50 `0.601 us`, p95 `0.731 us`, p99 `0.931 us`, **`1,699.4 MiB/s`**)
  - Optional comparators `c_lwip_ring` (`lwIP`) and `rust_smoltcp_ring` (`smoltcp`): `[SKIP]` (`unavailable`)
- **1b. Provenance Loopback (`in-broker-loopback`, `os_net_loopback` `SINK-NET-LOOPBACK = 8` + full 8-scalar `os-acc-hwm-recv`, `ok_iters = 2000/2000`):**
  - 64 B payload: **1.54M msg/s** (p50 `0.580 us`, p95 `0.721 us`, p99 `0.831 us`, `93.8 MiB/s`)
  - 1,220 B payload: **1.37M msg/s** (p50 `0.601 us`, p95 `0.721 us`, p99 `0.891 us`, **`1,590.8 MiB/s`**)
- **1c. OS-Kernel IPv6 `::1` Socket Reference (`os-kernel-socket`, `standalone-process-only`, C `-O3 -march=native`):**
  - 64 B round-trip: `125.0k ops/s` (p50 `6.920 us`, p99 `22.033 us`, `15.3 MiB/s`)
  - 1,220 B round-trip: `119.8k ops/s` (p50 `7.271 us`, p99 `24.296 us`, `278.8 MiB/s`)

### Suite 2: Pure HTTP/1.1, HTTP/2 & HTTP/3/QPACK Codecs (`in-memory-codec`)

- **HTTP/1.1 12-Header Request Build + Response Parse (`ranked-codec`, matched 1-to-1 allocating codec, pre-parsed URL):**
  - **Alien `os_net_http1_codec`:** **191.3k ops/s** (p50 `5.207 us`, p95 `5.999 us`, p99 `23.075 us`, `ok_iters = 2000/2000`)
  - **Go `net/http` (`-ldflags="-s -w"`):** `40.0k ops/s` (p50 `18.397 us`, p95 `40.121 us`, p99 `130.638 us`)
  - **Ratio:** Alien is **4.79x faster** than Go `net/http`.
- **HTTP/1.1 Standalone Callback+Span Reference (`standalone-codec`, unranked):**
  - **C11 `llhttp` v9.2.1 (`-O3 -march=native -DNDEBUG`):** `1.70M ops/s` (p50 `0.461 us`, p95 `0.781 us`, p99 `0.861 us`, stripped `66.7 KiB`). Emits the exact same wire request (including `Connection: close` and `Accept-Encoding: identity`) and extracts all 12 header `(name, value)` spans into an array without GC immutable header list/map allocation or request-side RFC 9110 validation.
- **HTTP/2 12-Header HPACK + 16 KiB DATA Frame (`standalone-codec`, unranked reference comparison: non-Huffman vs Huffman literals):**
  - **Alien `os_net_h2` (`-O2`, `h2_hpack_non_huffman`):** `186.3k ops/s` (p50 `4.887 us`, p95 `7.351 us`, p99 `23.916 us`, `2,911.2 MiB/s`)
  - **C11 `nghttp2` v1.64.0 (`-O3 -march=native -DNDEBUG`, compiled directly from HPACK C sources, `h2_hpack_huffman`):** `207.5k ops/s` (p50 `3.896 us`, p95 `4.096 us`, p99 `13.941 us`, `3,242.5 MiB/s`, stripped `75.4 KiB`)
- **HTTP/3 Static QPACK + 16 KiB DATA Frame (`standalone-codec`, unranked reference comparison: static non-Huffman vs Huffman + encoder history):**
  - **Alien `os_net_h3` (`-O2`, `h3_qpack_static_non_huffman`):** `344.6k ops/s` (p50 `2.313 us`, p95 `3.485 us`, p99 `15.934 us`, `5,384.4 MiB/s`)
  - **C11 `ls-qpack` v2.6.1 (`-O3 -march=native -DNDEBUG`, `h3_qpack_huffman_history`):** `256.2k ops/s` (p50 `3.495 us`, p95 `5.238 us`, p99 `9.545 us`, `4,003.8 MiB/s`, stripped `854.8 KiB`)
- Optional unfetched Rust/Go comparators `rust_httparse`, `rust_h2`, `go_x_net_http2`, and `rust_h3`: `[SKIP]` (`unavailable`)

### Suite 3: Live Native TLS 1.3 (`in-memory-bio`, Transparent Attribution)

- **Matched 16 KiB Record Seal-Only (`ranked-tls-record-seal`, unidirectional encrypt-only, `TLS_AES_128_GCM_SHA256`):**
  - **Alien `os_net_tls_native` + `acr_tls_sansio` (`tls-v2-seal-tx-checked`):** **`5395.3 MiB/s`** (`345.3k ops/s`, p50 `2.514 us`, p95 `3.365 us`, p99 `3.966 us`, `ok_iters = 2000/2000`)
  - **C OpenSSL 3.5 BIO `record_16k_seal_only` (`SSL_write` only; raw BIO drain outside timer):** `4527.7 MiB/s` (`289.8k ops/s`, p50 `3.315 us`, p95 `3.616 us`, p99 `13.390 us`)
  - **Ratio:** Alien is **1.19x faster (+19.2%)** than OpenSSL 3.5 BIO on matched 16 KiB TLS 1.3 record seal-only, using cached per-epoch `SecretSlot` VAES-GCM round keys and zero-copy TLS record trailer assembly.
  - **`tls-v2-seal-tx-checked` wrapper overhead (no-op AEAD provider, measuring sequence-guard + KU-order + state + span checks):** p50 `0.050 us` (`10.93M ops/s`, `170,842.5 MiB/s`)
- **Matched 16 KiB Bidirectional Record Seal+Open (`ranked-tls-record-rw`, encrypt + decrypt, bit-exact plaintext verified outside per-iteration timer on both sides):**
  - **Alien `os_net_tls_native` + `acr_tls_sansio` (`seal-app` + `open-app`):** **`1856.3 MiB/s`** (`118.8k ops/s`, p50 `7.571 us`, p95 `9.945 us`, p99 `39.941 us`, `ok_iters = 2000/2000`)
  - **C OpenSSL 3.5 BIO `record_16k_write_read` (`SSL_write` + `SSL_read` + `memcmp` verify):** `2385.9 MiB/s` (`152.7k ops/s`, p50 `5.748 us`, p95 `7.251 us`, p99 `20.592 us`)
- **Standalone Alien TLS 1.3 Handshakes (`standalone-tls-handshake`, PIN-verified, unranked):**
  - **Alien `client_full_plus_server_flight_build_pin` (`X25519MLKEM768`, full client handshake + one-shot server flight build with fresh per-iteration seeds; server-side ClientFinished verification and X.509 chain path validation are not run):** `1,715 ops/s` (p50 `0.5785 ms` / `578.5 us`, p95 `0.6747 ms`, p99 `0.7823 ms`, `ok_iters = 200/200`)
  - **Alien `client_only_pin_verified` (`X25519MLKEM768`, client-only PIN verification against pre-built server flight):** `2,600 ops/s` (p50 `0.3869 ms` / `386.9 us`, p95 `0.4766 ms`, p99 `0.5221 ms`, `ok_iters = 1000/1000`)
- **Standalone OpenSSL 3.5 BIO Two-Sided Handshakes (`standalone-tls-handshake`, full client+server pair with Ed25519 X.509 `SSL_VERIFY_PEER`, unranked):**
  - Classical `X25519`: `1,076 ops/s` (p50 `0.8870 ms`, p95 `1.4163 ms`, p99 `1.6836 ms`)
  - Hybrid PQ `X25519MLKEM768`: `901 ops/s` (p50 `1.0466 ms`, p95 `1.5374 ms`, p99 `1.6501 ms`)
- Optional comparators `c_mbedtls_bio` (`mbedTLS`) and `rust_rustls_bio` (`rustls`): `[SKIP]` (`unavailable`)

### Suite 4: Whole-Process Memory (Uniform `smaps_probe` `Rss`/`Pss`) & Stripped Sizes

- **Userspace-Ring Native Profiles (`io_boundary = "userspace-ring"`, all `exit_code = 0`, `strip_noop = true`):**
  - **`T1-TLS-Live`** (`ranked-userspace-pin-tls`, qualified via `tls-sans-io-port-v2-live-p`): stripped `9.40 MiB`, `Rss = 9,704 KiB`, `Pss = 9,704 KiB`, `GC AnonRw = 1,280 KiB`
  - **`T1-TLS`** (`stub_overhead_only`, non-ranked diagnostic): stripped `6.73 MiB`, `Rss = 5,104 KiB`, `Pss = 5,104 KiB`, `GC AnonRw = 268 KiB`
  - **`T1-TLS-CA`** (`standalone-userspace-ca-interval`, CA + Roughtime whole-interval): stripped `9.75 MiB`, `Rss = 9,532 KiB`, `Pss = 9,532 KiB`, `GC AnonRw = 1,240 KiB`
  - **`T2-native-dualstack`** (`ranked-userspace-plain`, IPv4/IPv6 + TCP server + loopback): stripped `6.10 MiB`, `Rss = 5,348 KiB`, `Pss = 5,344 KiB`, `GC AnonRw = 188 KiB`
  - **`T2-native-tls-http`** (`ranked-userspace-tls-http`, TLS 1.3 + HTTP/1.1 + HTTP/2 without DoH/WS): stripped `7.47 MiB`, `Rss = 8,076 KiB`, `Pss = 8,076 KiB`, `GC AnonRw = 1,128 KiB`
  - **`T2-native-tls`** (`standalone-userspace-full`, TLS 1.3 + H1/H2 + DoH/DoT + WS/ALNR): stripped `11.09 MiB`, `Rss = 9,792 KiB`, `Pss = 9,792 KiB`, `GC AnonRw = 728 KiB`
  - Optional comparators `c_lwip_mbedtls_pin` and `rust_smoltcp_rustls_pin`: `[SKIP]` (`unavailable`)
- **OS-Kernel-Socket Processes (`io_boundary = "os-kernel-socket"`, `role = "standalone-process-only"`, uniform `smaps_probe`):**
  - **`T2-host-v2`** (`boot_selftest_exit`): stripped `11.52 MiB`, `Rss = 9,060 KiB`, `Pss = 9,060 KiB`, `GC AnonRw = 260 KiB`
  - **Go `net/http` codec** (`post_benchmark_exit`, no TLS/sockets): stripped `3.82 MiB`, `Rss = 11,328 KiB`, `Pss = 9,729 KiB`
  - **C OpenSSL 3.5 BIO** (`post_benchmark_exit`, dynamic `libssl`/`libcrypto`): stripped `23.0 KiB`, `Rss = 8,652 KiB`, `Pss = 4,354 KiB`
  - **C Linux IPv6 loopback socket** (`post_benchmark_exit`): stripped `14.9 KiB`, `Rss = 1,944 KiB`, `Pss = 188 KiB`
  - Optional comparators `c_libcurl_openssl` and `rust_reqwest_rustls`: `[SKIP]` (`unavailable`)
- **Wasm32 + JS Bridge Bundles (`io_boundary = "wasm-fetch-bridge"`, `--wasm-strip --wasm-compact --wasm-no-eh`):**
  - **`T3-Wasm-prod`:** `548,929 B` (`199,413 B` gz) `.wasm` + `36,753 B` (`9,045 B` gz) `web_net_bridge.mjs` = **`585,682 B` raw / `208,458 B` (`203.6 KiB`) gzip**
  - **`T3-Wasm-browser-v2`:** `526,934 B` (`187,035 B` gz) `.wasm` + `36,753 B` (`9,045 B` gz) `web_net_bridge.mjs` = **`563,687 B` raw / `196,080 B` (`191.5 KiB`) gzip**
