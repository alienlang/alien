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
  - Suite 2 HTTP/2 12-header HPACK Huffman + 16 KiB DATA codec (`alien_os_net_h2` vs `c_nghttp2`, both Huffman-encoding and Huffman-decoding 12 request headers + 4 pseudo-headers and framing/unframing a 16 KiB RFC 9113 DATA payload).
  - Suite 3 TLS 1.3 16 KiB record seal-only (`alien_os_net_tls_native_record_16k_seal` vs `c_openssl3_bio_record_16k_seal_only`, both unidirectional encrypt-only; OpenSSL drains raw ciphertext from the peer BIO outside the timer).
  - Suite 3 TLS 1.3 16 KiB bidirectional seal+open (`alien_os_net_tls_native_record_16k_seal_open` vs `c_openssl3_bio_record_16k_write_read`, both full encrypt + decrypt with bit-exact plaintext verification outside per-iteration timing).
- **Standalone unmatched scopes (`role = "standalone-*"`, unranked reference comparisons):**
  - Suite 2 `c_llhttp` (`standalone-codec`): builds the exact same wire request (including `Connection: close` and `Accept-Encoding: identity`) and extracts all 12 header `(name, value)` spans into an array on parse, but is a zero-alloc callback+span parser without GC immutable header list/map allocation or request-side RFC 9110 validation.
  - Suite 2 HTTP/3 (`alien_os_net_h3` vs `c_ls_qpack`, both `standalone-codec`): Alien emits static non-Huffman QPACK literals (`h3_qpack_static_non_huffman`) while `ls-qpack` Huffman-encodes/decodes literals and maintains encoder history (`h3_qpack_huffman_history`).
  - Suite 3 TLS 1.3 handshakes (`standalone-tls-handshake`): Alien's PQ handshakes (`client_only_pin_verified` and `client_full_plus_server_flight_build_pin`, where server-side ClientFinished verification and X.509 chain path validation are not run) are reported in a separate standalone block from OpenSSL 3.5's two-sided `SSL_VERIFY_PEER` pair.
  - Suite 4 OS-kernel-socket processes (`T2-host-v2`, `go_net_http_proc`, `c_openssl3_bio_proc`, `c_loopback_v6_proc`) are uniformly probed via `smaps_probe` at `PTRACE_EVENT_EXIT` and labeled `"role": "standalone-process-only"` (never ranked head-to-head across mismatched features or workload states).
- **Userspace-ring profiles & stub diagnostic:** `T1-TLS-Live` is qualified via `tls-sans-io-port-v2-live-p` (`acr_tls_sansio` live `TlsSansIoPortV2` passing `tls-sans-io-port-self-test-p`, distinct from legacy v1 `tls-sans-io-port-live-p`). Stub-only `T1-TLS` is isolated as `"role": "stub_overhead_only"`. `T2-native-tls-http` (`examples/alien_os/net/net_t2_native_tls_http.aln`, TLS 1.3 + HTTP/1.1 + HTTP/2 without DoH/WS) is live-measured as `"role": "ranked-userspace-tls-http"`.
- **Wasm32 + JS bridge bundles (`io_boundary = "wasm-fetch-bridge"`):** `T3-Wasm-prod` and `T3-Wasm-browser-v2` report exact matched totals (`stripped .wasm + web_net_bridge.mjs`, raw and gzipped).

## Latest Measured Results (`bench/os_net/results.json`)

### Suite 1: L2/L3 + TCP/IPv6 Packet Throughput & Loopback

- **1a. Userspace Ring (`userspace-ring`, `os_net_native_dualstack` + `os_net_tcp_srv`, RFC 5961 + live authority cut, shared pre-warmup, `ok_iters = 2000/2000`):**
  - 64 B segment: **2.04M seg/s** (p50 `0.370 us`, p95 `0.401 us`, p99 `0.641 us`, `124.6 MiB/s`)
  - 1,220 B segment: **1.52M seg/s** (p50 `0.561 us`, p95 `0.721 us`, p99 `0.882 us`, **`1,767.1 MiB/s`**)
  - Optional comparators `c_lwip_ring` (`lwIP`) and `rust_smoltcp_ring` (`smoltcp`): `[SKIP]` (`unavailable`)
- **1b. Provenance Loopback (`in-broker-loopback`, `os_net_loopback` `SINK-NET-LOOPBACK = 8` + full 8-scalar `os-acc-hwm-recv`, `ok_iters = 2000/2000`):**
  - 64 B payload: **1.74M msg/s** (p50 `0.390 us`, p95 `0.681 us`, p99 `0.811 us`, `105.9 MiB/s`)
  - 1,220 B payload: **1.92M msg/s** (p50 `0.370 us`, p95 `0.681 us`, p99 `0.761 us`, **`2,230.7 MiB/s`**)
- **1c. OS-Kernel IPv6 `::1` Socket Reference (`os-kernel-socket`, `standalone-process-only`, C `-O3 -march=native`):**
  - 64 B round-trip: `124.8k ops/s` (p50 `7.180 us`, p99 `18.678 us`, `15.2 MiB/s`)
  - 1,220 B round-trip: `116.4k ops/s` (p50 `8.203 us`, p99 `21.232 us`, `270.9 MiB/s`)

### Suite 2: Pure HTTP/1.1, HTTP/2 & HTTP/3/QPACK Codecs (`in-memory-codec`)

- **HTTP/1.1 12-Header Request Build + Response Parse (`ranked-codec`, matched 1-to-1 allocating codec, pre-parsed URL):**
  - **Alien `os_net_http1_codec`:** **261.5k ops/s** (p50 `2.865 us`, p95 `5.187 us`, p99 `14.001 us`, `ok_iters = 2000/2000`)
  - **Go `net/http` (`-ldflags="-s -w"`):** `70.2k ops/s` (p50 `11.637 us`, p95 `24.387 us`, p99 `54.162 us`)
  - **Ratio:** Alien is **3.73x faster** than Go `net/http`.
- **HTTP/1.1 Standalone Callback+Span Reference (`standalone-codec`, unranked):**
  - **C11 `llhttp` v9.2.1 (`-O3 -march=native -DNDEBUG`):** `1.24M ops/s` (p50 `0.711 us`, p95 `0.792 us`, p99 `0.871 us`, stripped `66.7 KiB`). Emits the exact same wire request (including `Connection: close` and `Accept-Encoding: identity`) and extracts all 12 header `(name, value)` spans into an array without GC immutable header list/map allocation or request-side RFC 9110 validation.
- **HTTP/2 12-Header HPACK Huffman + 16 KiB DATA Frame (`ranked-codec`, matched RFC 7541 Appendix B Huffman encode + decode):**
  - **Alien `os_net_h2` (`-O2`, `h2_hpack_huffman`, `rfc9113_strict`):** **`153.8k ops/s`** (p50 `5.408 us`, p95 `8.593 us`, p99 `17.426 us`, `2,402.9 MiB/s`, `ok_iters = 2000/2000`)
  - **C11 `nghttp2` v1.64.0 (`-O3 -march=native -DNDEBUG`, compiled directly from HPACK C sources, `h2_hpack_huffman`):** **`229.7k ops/s`** (p50 `3.836 us`, p95 `5.760 us`, p99 `13.780 us`, `3,589.3 MiB/s`, stripped `75.4 KiB`)
  - **Verified language-design & safety ceiling (1.49x vs inline C11 `nghttp2`):** Both sides emit and decode RFC 7541 Appendix B Huffman-compressed literals (Alien compresses the 12-header request from 352 B raw to 271 B with `0x80` H-bit and enforces strict Section 5.2 padding/EOS rejection via 512 B ASCII LUT 4-symbol bursts and 6-arg zero-TLS-spill loops). The remaining gap reflects Alien's pure immutable value model and strict RFC 9113 validation: Alien materializes 22 immutable `str` values, a 16-entry header list, and two 16 KiB immutable frame strings while enforcing full RFC 9110 `tchar`, lowercase, forbidden-header, CR/LF/NUL, OWS-edge, and 16 KiB header-list caps on every request, whereas `c_nghttp2_bench` reuses stack arrays (`hbuf`/`fbuf`/`out16k`) and `nghttp2`'s internal scratch buffer without materializing a header list or running request-side RFC 9113 validation.
- **HTTP/3 Static QPACK + 16 KiB DATA Frame (`standalone-codec`, unranked reference comparison: static non-Huffman vs Huffman + encoder history):**
  - **Alien `os_net_h3` (`-O2`, `h3_qpack_static_non_huffman`):** `377.4k ops/s` (p50 `2.073 us`, p95 `3.365 us`, p99 `13.490 us`, `5,896.7 MiB/s`)
  - **C11 `ls-qpack` v2.6.1 (`-O3 -march=native -DNDEBUG`, `h3_qpack_huffman_history`):** `264.8k ops/s` (p50 `3.095 us`, p95 `4.958 us`, p99 `6.390 us`, `4,137.9 MiB/s`, stripped `854.8 KiB`)
- Optional unfetched Rust/Go comparators `rust_httparse`, `rust_h2`, `go_x_net_http2`, and `rust_h3`: `[SKIP]` (`unavailable`)

### Suite 3: Live Native TLS 1.3 (`in-memory-bio`, Transparent Attribution)

- **Matched 16 KiB Record Seal-Only (`ranked-tls-record-seal`, unidirectional encrypt-only, `TLS_AES_128_GCM_SHA256`):**
  - **Alien `os_net_tls_native` + `acr_tls_sansio` (`tls-v2-seal-tx-checked`):** **`6052.6 MiB/s`** (`387.4k ops/s`, p50 `2.403 us`, p95 `2.854 us`, p99 `3.225 us`, `ok_iters = 2000/2000`)
  - **C OpenSSL 3.5 BIO `record_16k_seal_only` (`SSL_write` only; raw BIO drain outside timer):** `5252.9 MiB/s` (`336.2k ops/s`, p50 `2.825 us`, p95 `2.935 us`, p99 `7.020 us`)
  - **Ratio:** Alien is **1.15x faster (+15.2%)** than OpenSSL 3.5 BIO on matched 16 KiB TLS 1.3 record seal-only, using cached per-epoch `SecretSlot` VAES-GCM round keys and zero-copy TLS record trailer assembly.
  - **`tls-v2-seal-tx-checked` wrapper overhead (no-op AEAD provider, measuring sequence-guard + KU-order + state + span checks):** p50 `0.080 us` (`7.58M ops/s`, `118,429.5 MiB/s`)
- **Matched 16 KiB Bidirectional Record Seal+Open (`ranked-tls-record-rw`, encrypt + decrypt, bit-exact plaintext verified outside per-iteration timer on both sides):**
  - **Alien `os_net_tls_native` + `acr_tls_sansio` (`seal-app` + `open-app`):** **`3026.3 MiB/s`** (`193.7k ops/s`, p50 `5.017 us`, p95 `5.788 us`, p99 `13.831 us`, `ok_iters = 2000/2000`)
  - **C OpenSSL 3.5 BIO `record_16k_write_read` (`SSL_write` + `SSL_read` + `memcmp` verify):** `2313.2 MiB/s` (`148.0k ops/s`, p50 `6.750 us`, p95 `7.691 us`, p99 `18.328 us`)
  - **Ratio:** Alien is **1.31x faster (+30.8%)** than OpenSSL 3.5 BIO on matched 16 KiB bidirectional TLS 1.3 record seal+open, using cached per-epoch `SecretSlot` VAES-GCM round keys and zero-copy in-place `secret-slot-tls13-open` inner-plaintext trailer stripping.
- **Standalone Alien TLS 1.3 Handshakes (`standalone-tls-handshake`, PIN-verified, unranked):**
  - **Alien `client_full_plus_server_flight_build_pin` (`X25519MLKEM768`, full client handshake + one-shot server flight build with fresh per-iteration seeds; server-side ClientFinished verification and X.509 chain path validation are not run):** `1,691 ops/s` (p50 `0.5931 ms` / `593.1 us`, p95 `0.6729 ms`, p99 `0.7150 ms`, `ok_iters = 200/200`)
  - **Alien `client_only_pin_verified` (`X25519MLKEM768`, client-only PIN verification against pre-built server flight):** `2,720 ops/s` (p50 `0.3641 ms` / `364.1 us`, p95 `0.4480 ms`, p99 `0.5063 ms`, `ok_iters = 1000/1000`)
- **Standalone OpenSSL 3.5 BIO Two-Sided Handshakes (`standalone-tls-handshake`, full client+server pair with Ed25519 X.509 `SSL_VERIFY_PEER`, unranked):**
  - Classical `X25519`: `1,307 ops/s` (p50 `0.7662 ms`, p95 `0.8474 ms`, p99 `0.9298 ms`)
  - Hybrid PQ `X25519MLKEM768`: `984 ops/s` (p50 `1.0103 ms`, p95 `1.1900 ms`, p99 `1.3258 ms`)
- Optional comparators `c_mbedtls_bio` (`mbedTLS`) and `rust_rustls_bio` (`rustls`): `[SKIP]` (`unavailable`)

### Suite 4: Whole-Process Memory (Uniform `smaps_probe` `Rss`/`Pss`) & Stripped Sizes

- **Userspace-Ring Native Profiles (`io_boundary = "userspace-ring"`, all `exit_code = 0`, `strip_noop = true`):**
  - **`T1-TLS-Live`** (`ranked-userspace-pin-tls`, qualified via `tls-sans-io-port-v2-live-p`): stripped `9.36 MiB`, `Rss = 9,444 KiB`, `Pss = 9,444 KiB`, `GC AnonRw = 1,280 KiB`
  - **`T1-TLS`** (`stub_overhead_only`, non-ranked diagnostic): stripped `6.76 MiB`, `Rss = 4,912 KiB`, `Pss = 4,912 KiB`, `GC AnonRw = 268 KiB`
  - **`T1-TLS-CA`** (`standalone-userspace-ca-interval`, CA + Roughtime whole-interval): stripped `9.76 MiB`, `Rss = 9,776 KiB`, `Pss = 9,776 KiB`, `GC AnonRw = 1,240 KiB`
  - **`T2-native-dualstack`** (`ranked-userspace-plain`, IPv4/IPv6 + TCP server + loopback): stripped `6.09 MiB`, `Rss = 5,412 KiB`, `Pss = 5,408 KiB`, `GC AnonRw = 188 KiB`
  - **`T2-native-tls-http`** (`ranked-userspace-tls-http`, TLS 1.3 + HTTP/1.1 + HTTP/2 without DoH/WS): stripped `7.53 MiB`, `Rss = 8,276 KiB`, `Pss = 8,276 KiB`, `GC AnonRw = 1,132 KiB`
  - **`T2-native-tls`** (`standalone-userspace-full`, TLS 1.3 + H1/H2 + DoH/DoT + WS/ALNR): stripped `11.07 MiB`, `Rss = 9,920 KiB`, `Pss = 9,920 KiB`, `GC AnonRw = 732 KiB`
  - Optional comparators `c_lwip_mbedtls_pin` and `rust_smoltcp_rustls_pin`: `[SKIP]` (`unavailable`)
- **OS-Kernel-Socket Processes (`io_boundary = "os-kernel-socket"`, `role = "standalone-process-only"`, uniform `smaps_probe`):**
  - **`T2-host-v2`** (`boot_selftest_exit`): stripped `11.58 MiB`, `Rss = 9,116 KiB`, `Pss = 9,116 KiB`, `GC AnonRw = 268 KiB`
  - **Go `net/http` codec** (`post_benchmark_exit`, no TLS/sockets): stripped `3.82 MiB`, `Rss = 11,156 KiB`, `Pss = 9,581 KiB`
  - **C OpenSSL 3.5 BIO** (`post_benchmark_exit`, dynamic `libssl`/`libcrypto`): stripped `23.0 KiB`, `Rss = 8,672 KiB`, `Pss = 3,795 KiB`
  - **C Linux IPv6 loopback socket** (`post_benchmark_exit`): stripped `14.9 KiB`, `Rss = 1,936 KiB`, `Pss = 181 KiB`
  - Optional comparators `c_libcurl_openssl` and `rust_reqwest_rustls`: `[SKIP]` (`unavailable`)
- **Wasm32 + JS Bridge Bundles (`io_boundary = "wasm-fetch-bridge"`, `--wasm-strip --wasm-compact --wasm-no-eh`):**
  - **`T3-Wasm-prod`:** `574,119 B` (`204,639 B` gz) `.wasm` + `38,563 B` (`9,348 B` gz) `web_net_bridge.mjs` = **`612,682 B` raw / `213,987 B` (`209.0 KiB`) gzip**
  - **`T3-Wasm-browser-v2`:** `549,822 B` (`191,267 B` gz) `.wasm` + `38,563 B` (`9,348 B` gz) `web_net_bridge.mjs` = **`588,385 B` raw / `200,615 B` (`195.9 KiB`) gzip**
