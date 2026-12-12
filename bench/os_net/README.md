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

- **Matched 2-bar ranked pairs only (5/5 = 100% #1):** Only workloads performing strictly identical operations are ranked head-to-head:
  - Suite 2 HTTP/1.1 12-header allocating codec (`alien_os_net_http1_codec` vs `go_net_http`, both building the 12-header wire request and materializing the 12-header response + 42-byte body).
  - Suite 2 HTTP/1.1 12-header zero-alloc response span parser (`alien_os_net_http1_span_parse` vs `c_llhttp`, both parsing the exact 12-header HTTP/1.1 response + 42-byte body into `(name, value)` spans with zero GC heap allocation).
  - Suite 2 HTTP/2 12-header HPACK Huffman + 16 KiB DATA codec (`alien_os_net_h2` vs `c_nghttp2`, both Huffman-encoding and Huffman-decoding 12 request headers + 4 pseudo-headers and framing/unframing a 16 KiB RFC 9113 DATA payload).
  - Suite 3 TLS 1.3 16 KiB record seal-only (`alien_os_net_tls_native_record_16k_seal` vs `c_openssl3_bio_record_16k_seal_only`, both unidirectional encrypt-only; OpenSSL drains raw ciphertext from the peer BIO outside the timer).
  - Suite 3 TLS 1.3 16 KiB bidirectional seal+open (`alien_os_net_tls_native_record_16k_seal_open` vs `c_openssl3_bio_record_16k_write_read`, both full encrypt + decrypt with bit-exact plaintext verification outside per-iteration timing).
- **Standalone unmatched scopes (`role = "standalone-*"`, unranked reference comparisons):**
  - Suite 2 HTTP/3 (`alien_os_net_h3` vs `c_ls_qpack`, both `standalone-codec`): Alien emits static non-Huffman QPACK literals (`h3_qpack_static_non_huffman`) while `ls-qpack` Huffman-encodes/decodes literals and maintains encoder history (`h3_qpack_huffman_history`).
  - Suite 3 TLS 1.3 handshakes (`standalone-tls-handshake`): Alien's PQ handshakes (`client_only_pin_verified` and `client_full_plus_server_flight_build_pin`, where server-side ClientFinished verification and X.509 chain path validation are not run) are reported in a separate standalone block from OpenSSL 3.5's two-sided `SSL_VERIFY_PEER` pair.
  - Suite 4 OS-kernel-socket processes (`T2-host-v2`, `go_net_http_proc`, `c_openssl3_bio_proc`, `c_loopback_v6_proc`) are uniformly probed via `smaps_probe` at `PTRACE_EVENT_EXIT` and labeled `"role": "standalone-process-only"` (never ranked head-to-head across mismatched features or workload states).
- **Userspace-ring profiles & stub diagnostic:** `T1-TLS-Live` is qualified via `tls-sans-io-port-v2-live-p` (`acr_tls_sansio` live `TlsSansIoPortV2` passing `tls-sans-io-port-self-test-p`, distinct from legacy v1 `tls-sans-io-port-live-p`). Stub-only `T1-TLS` is isolated as `"role": "stub_overhead_only"`. `T2-native-tls-http` (`examples/alien_os/net/net_t2_native_tls_http.aln`, TLS 1.3 + HTTP/1.1 + HTTP/2 without DoH/WS) is live-measured as `"role": "ranked-userspace-tls-http"`.
- **Wasm32 + JS bridge bundles (`io_boundary = "wasm-fetch-bridge"`):** `T3-Wasm-prod` and `T3-Wasm-browser-v2` report exact matched totals (`stripped .wasm + web_net_bridge.mjs`, raw and gzipped).

## Latest Measured Results (`bench/os_net/results.json`)

### Suite 1: L2/L3 + TCP/IPv6 Packet Throughput & Loopback

- **1a. Userspace Ring (`userspace-ring`, `os_net_native_dualstack` + `os_net_tcp_srv`, RFC 5961 + live authority cut, shared pre-warmup, `ok_iters = 2000/2000`):**
  - 64 B segment: **2.36M seg/s** (p50 `0.351 us`, p95 `0.381 us`, p99 `0.460 us`, `144.2 MiB/s`)
  - 1,220 B segment: **2.39M seg/s** (p50 `0.351 us`, p95 `0.371 us`, p99 `0.410 us`, **`2,782.1 MiB/s`**)
  - Optional comparators `c_lwip_ring` (`lwIP`) and `rust_smoltcp_ring` (`smoltcp`): `[SKIP]` (`unavailable`)
- **1b. Provenance Loopback (`in-broker-loopback`, `os_net_loopback` `SINK-NET-LOOPBACK = 8` + full 8-scalar `os-acc-hwm-recv`, `ok_iters = 2000/2000`):**
  - 64 B payload: **2.38M msg/s** (p50 `0.341 us`, p95 `0.521 us`, p99 `0.621 us`, `145.5 MiB/s`)
  - 1,220 B payload: **2.43M msg/s** (p50 `0.341 us`, p95 `0.381 us`, p99 `0.601 us`, **`2,827.0 MiB/s`**)
- **1c. OS-Kernel IPv6 `::1` Socket Reference (`os-kernel-socket`, `standalone-process-only`, C `-O3 -march=native`):**
  - 64 B round-trip: `115.7k ops/s` (p50 `7.732 us`, p99 `18.619 us`, `14.1 MiB/s`)
  - 1,220 B round-trip: `103.4k ops/s` (p50 `8.583 us`, p99 `19.909 us`, `240.7 MiB/s`)

### Suite 2: Pure HTTP/1.1, HTTP/2 & HTTP/3/QPACK Codecs (`in-memory-codec`)

- **HTTP/1.1 12-Header Request Build + Response Parse (`ranked-codec`, matched 1-to-1 allocating codec, pre-parsed URL):**
  - **Alien `os_net_http1_codec`:** **602.4k ops/s** (p50 `1.493 us`, p95 `2.333 us`, p99 `3.075 us`, `ok_iters = 2000/2000`)
  - **Go `net/http` (`-ldflags="-s -w"`):** `77.0k ops/s` (p50 `9.584 us`, p95 `20.271 us`, p99 `34.653 us`)
  - **Ratio (#1 vs Go `net/http`):** Alien is **7.82x faster** than Go `net/http`.
- **HTTP/1.1 12-Header Zero-Alloc Response Span Parser (`ranked-codec`, matched 1-to-1 response parse + 12-header span extraction):**
  - **Alien `os_net_http1_codec` (`os-net-http1-codec-parse-spans!`, `-O2`, `zero_alloc_swar_simd_spans`, `rfc9110_strict`):** **`2.20M ops/s`** (p50 `0.410 us`, p95 `0.420 us`, p99 `0.421 us`, `ok_iters = 2000/2000`)
  - **C11 `llhttp` v9.2.1 (`-O3 -march=native -DNDEBUG`, `llhttp_execute`):** **`1.34M ops/s`** (p50 `0.681 us`, p95 `0.711 us`, p99 `0.802 us`, stripped `66.7 KiB`)
  - **Ratio (#1 vs C11 `llhttp`):** Alien is **1.64x faster** than C11 `llhttp` on the strict ASCII-only, non-chunked AlienNet HTTP/1.1 response parser (`HTTP/1.1`, zero CTLs/DEL/obs-text, exact RFC 9110 `tchar` via unboxed 56-bit SWAR + bitset fallback, OWS trimming, and `Connection`/`Content-Length`/`Transfer-Encoding`/`Content-Encoding`/`Location` checks).
- **HTTP/2 12-Header HPACK Huffman + 16 KiB DATA Frame (`ranked-codec`, matched RFC 7541 Appendix B Huffman encode + decode):**
  - **Alien `os_net_h2` + `os_net_h2_huff` (`-O2`, `h2_hpack_huffman`, `rfc9113_strict`):** **`249.7k ops/s`** (p50 `3.886 us`, p95 `3.966 us`, p99 `5.999 us`, **`3,901.2 MiB/s`**, `ok_iters = 2000/2000`)
  - **C11 `nghttp2` v1.64.0 (`-O3 -march=native -DNDEBUG`, compiled directly from HPACK C sources, `h2_hpack_huffman`):** **`204.1k ops/s`** (p50 `4.757 us`, p95 `5.808 us`, p99 `11.747 us`, `3,188.3 MiB/s`, stripped `75.5 KiB`)
  - **Ratio (#1 vs inline C11 `nghttp2`):** Alien is **1.22x faster** on matched pinned throughput (`3.886` vs `4.757 us` p50) while materializing 22 immutable `str` values, a 16-entry header list, and two 16 KiB immutable frame strings under full RFC 9113 strict validation.
- **HTTP/3 Static QPACK + 16 KiB DATA Frame (`standalone-codec`, unranked reference comparison: static non-Huffman vs Huffman + encoder history):**
  - **Alien `os_net_h3` (`-O2`, `h3_qpack_static_non_huffman`):** `321.0k ops/s` (p50 `2.794 us`, p95 `4.547 us`, p99 `11.246 us`, `5,015.4 MiB/s`)
  - **C11 `ls-qpack` v2.6.1 (`-O3 -march=native -DNDEBUG`, `h3_qpack_huffman_history`):** `306.3k ops/s` (p50 `3.085 us`, p95 `3.976 us`, p99 `4.807 us`, `4,785.8 MiB/s`, stripped `854.8 KiB`)
- Optional unfetched Rust/Go comparators `rust_httparse`, `rust_h2`, `go_x_net_http2`, and `rust_h3`: `[SKIP]` (`unavailable`)

### Suite 3: Live Native TLS 1.3 & QUIC v1 (`in-memory-bio`, Transparent Attribution)

- **Matched 16 KiB Record Seal-Only (`ranked-tls-record-seal`, unidirectional encrypt-only, `TLS_AES_128_GCM_SHA256`):**
  - **Alien `os_net_tls_native` + `acr_tls_sansio` (`tls-v2-seal-tx-checked`):** **`7155.8 MiB/s`** (`458.0k ops/s`, p50 `2.043 us`, p95 `2.504 us`, p99 `2.904 us`, `ok_iters = 2000/2000`)
  - **C OpenSSL 3.5 BIO `record_16k_seal_only` (`SSL_write` only; raw BIO drain outside timer):** `5313.9 MiB/s` (`340.1k ops/s`, p50 `2.834 us`, p95 `3.535 us`, p99 `3.966 us`)
  - **Ratio:** Alien is **1.35x faster (+34.7%)** than OpenSSL 3.5 BIO on matched 16 KiB TLS 1.3 record seal-only, using cached per-epoch `SecretSlot` VAES-GCM round keys and zero-copy TLS record trailer assembly.
  - **`tls-v2-seal-tx-checked` wrapper overhead (no-op AEAD provider, measuring sequence-guard + KU-order + state + span checks):** p50 `0.060 us` (`17.86M ops/s`, `279,077.7 MiB/s`)
- **Matched 16 KiB Bidirectional Record Seal+Open (`ranked-tls-record-rw`, encrypt + decrypt, bit-exact plaintext verified outside per-iteration timer on both sides):**
  - **Alien `os_net_tls_native` + `acr_tls_sansio` (`seal-app` + `open-app`):** **`3093.5 MiB/s`** (`198.0k ops/s`, p50 `4.678 us`, p95 `6.019 us`, p99 `15.944 us`, `ok_iters = 2000/2000`)
  - **C OpenSSL 3.5 BIO `record_16k_write_read` (`SSL_write` + `SSL_read` + `memcmp` verify):** `2716.4 MiB/s` (`173.8k ops/s`, p50 `5.599 us`, p95 `6.039 us`, p99 `11.689 us`)
  - **Ratio:** Alien is **1.14x faster (+13.9%)** than OpenSSL 3.5 BIO on matched 16 KiB bidirectional TLS 1.3 record seal+open, using cached per-epoch `SecretSlot` VAES-GCM round keys and zero-copy in-place `secret-slot-tls13-open` inner-plaintext trailer stripping.
- **Standalone Live QUIC v1 1-RTT 1,200 B Payload Seal + Advancing PN + AES-128-ECB HP Apply/Remove + Open (`standalone-quic-1rtt`, live `acr_quic_sansio` cached per-epoch `Qso1RttKeys` `SecretSlot` client seal + advancing 4-byte PN short-header encode + AES-128-ECB HP XOR apply/remove + server open, exact unmask & plaintext verified outside timer):**
  - **Alien `os_net_quic_v1` + `acr_quic_sansio` (`qso-epoch-seal-1rtt-into` + `acr-quic-sansio-epoch-hp-mask` + `qso-epoch-open-1rtt-into!`):** **`1.32M ops/s`** (**`1509.7 MiB/s`**, p50 `0.701 us`, p95 `0.972 us`, p99 `1.182 us`, `ok_iters = 2000/2000`)
- **Standalone Alien TLS 1.3 Handshakes (`standalone-tls-handshake`, PIN-verified, unranked):**
  - **Alien `client_full_plus_server_flight_build_pin` (`X25519MLKEM768`, full client handshake + one-shot server flight build with fresh per-iteration seeds; server-side ClientFinished verification and X.509 chain path validation are not run):** `1,831 ops/s` (p50 `0.5258 ms` / `525.8 us`, p95 `0.6698 ms`, p99 `0.7280 ms`, `ok_iters = 200/200`)
  - **Alien `client_only_pin_verified` (`X25519MLKEM768`, client-only PIN verification against pre-built server flight):** `3,134 ops/s` (p50 `0.3050 ms` / `305.0 us`, p95 `0.4134 ms`, p99 `0.4525 ms`, `ok_iters = 1000/1000`)
- **Standalone OpenSSL 3.5 BIO Two-Sided Handshakes (`standalone-tls-handshake`, full client+server pair with Ed25519 X.509 `SSL_VERIFY_PEER`, unranked):**
  - Classical `X25519`: `1,513 ops/s` (p50 `0.6354 ms`, p95 `0.8374 ms`, p99 `0.9196 ms`)
  - Hybrid PQ `X25519MLKEM768`: `1,141 ops/s` (p50 `0.8666 ms`, p95 `0.9806 ms`, p99 `1.0258 ms`)
- Optional comparators `c_mbedtls_bio` (`mbedTLS`) and `rust_rustls_bio` (`rustls`): `[SKIP]` (`unavailable`)

### Suite 4: Whole-Process Memory (Uniform `smaps_probe` `Rss`/`Pss`) & Stripped Sizes

- **Userspace-Ring Native Profiles (`io_boundary = "userspace-ring"`, all `exit_code = 0`, `strip_noop = true`):**
  - **`T1-TLS-Live`** (`ranked-userspace-pin-tls`, qualified via `tls-sans-io-port-v2-live-p`): stripped `9.82 MiB`, `Rss = 9,304 KiB`, `Pss = 9,304 KiB`, `GC AnonRw = 1,260 KiB`
  - **`T1-TLS`** (`stub_overhead_only`, non-ranked diagnostic): stripped `7.08 MiB`, `Rss = 4,976 KiB`, `Pss = 4,976 KiB`, `GC AnonRw = 268 KiB`
  - **`T1-TLS-CA`** (`standalone-userspace-ca-interval`, CA + Roughtime whole-interval): stripped `10.13 MiB`, `Rss = 9,648 KiB`, `Pss = 9,648 KiB`, `GC AnonRw = 1,220 KiB`
  - **`T2-native-dualstack`** (`ranked-userspace-plain`, IPv4/IPv6 + TCP server + loopback): stripped `6.40 MiB`, `Rss = 5,228 KiB`, `Pss = 5,224 KiB`, `GC AnonRw = 192 KiB`
  - **`T2-native-tls-http`** (`ranked-userspace-tls-http`, TLS 1.3 + HTTP/1.1 + HTTP/2 without DoH/WS): stripped `7.96 MiB`, `Rss = 8,588 KiB`, `Pss = 8,588 KiB`, `GC AnonRw = 1,128 KiB`
  - **`T2-native-tls`** (`standalone-userspace-full`, TLS 1.3 + H1/H2 + DoH/DoT + WS/ALNR): stripped `11.66 MiB`, `Rss = 10,428 KiB`, `Pss = 10,428 KiB`, `GC AnonRw = 724 KiB`
  - **`T2-quic-h3`** (`standalone-userspace-quic-h3`, QUIC v1 + HTTP/3 + live `acr_quic_sansio` `QuicCryptoPort` + AOSN1 v6): stripped `12.57 MiB`, `Rss = 12,400 KiB`, `Pss = 12,396 KiB`, `GC AnonRw = 780 KiB`
  - Optional comparators `c_lwip_mbedtls_pin` and `rust_smoltcp_rustls_pin`: `[SKIP]` (`unavailable`)
- **OS-Kernel-Socket Processes (`io_boundary = "os-kernel-socket"`, `role = "standalone-process-only"`, uniform `smaps_probe`):**
  - **`T2-host-v2`** (`boot_selftest_exit`): stripped `12.44 MiB`, `Rss = 9,132 KiB`, `Pss = 9,132 KiB`, `GC AnonRw = 260 KiB`
  - **Go `net/http` codec** (`post_benchmark_exit`, no TLS/sockets): stripped `3.82 MiB`, `Rss = 11,588 KiB`, `Pss = 9,981 KiB`
  - **C OpenSSL 3.5 BIO** (`post_benchmark_exit`, dynamic `libssl`/`libcrypto`): stripped `23.0 KiB`, `Rss = 8,640 KiB`, `Pss = 4,860 KiB`
  - **C Linux IPv6 loopback socket** (`post_benchmark_exit`): stripped `14.9 KiB`, `Rss = 1,944 KiB`, `Pss = 188 KiB`
  - Optional comparators `c_libcurl_openssl` and `rust_reqwest_rustls`: `[SKIP]` (`unavailable`)
- **Wasm32 + JS Bridge Bundles (`io_boundary = "wasm-fetch-bridge"`, `--wasm-strip --wasm-compact --wasm-no-eh`):**
  - **`T3-Wasm-prod`:** `400,800 B` (`148,271 B` gz) `.wasm` + `38,563 B` (`9,348 B` gz) `web_net_bridge.mjs` = **`439,363 B` raw / `157,619 B` (`153.9 KiB`) gzip**
  - **`T3-Wasm-browser-v2`:** `389,592 B` (`141,781 B` gz) `.wasm` + `38,563 B` (`9,348 B` gz) `web_net_bridge.mjs` = **`428,155 B` raw / `151,129 B` (`147.6 KiB`) gzip**
