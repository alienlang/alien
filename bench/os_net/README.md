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
  - 64 B segment: **1.50M seg/s** (p50 `0.571 us`, p95 `0.671 us`, p99 `0.812 us`, `91.5 MiB/s`)
  - 1,220 B segment: **2.01M seg/s** (p50 `0.371 us`, p95 `0.621 us`, p99 `0.761 us`, **`2,342.0 MiB/s`**)
  - Optional comparators `c_lwip_ring` (`lwIP`) and `rust_smoltcp_ring` (`smoltcp`): `[SKIP]` (`unavailable`)
- **1b. Provenance Loopback (`in-broker-loopback`, `os_net_loopback` `SINK-NET-LOOPBACK = 8` + full 8-scalar `os-acc-hwm-recv`, `ok_iters = 2000/2000`):**
  - 64 B payload: **2.24M msg/s** (p50 `0.361 us`, p95 `0.400 us`, p99 `0.631 us`, `136.6 MiB/s`)
  - 1,220 B payload: **2.18M msg/s** (p50 `0.351 us`, p95 `0.400 us`, p99 `0.611 us`, **`2,535.5 MiB/s`**)
- **1c. OS-Kernel IPv6 `::1` Socket Reference (`os-kernel-socket`, `standalone-process-only`, C `-O3 -march=native`):**
  - 64 B round-trip: `141.2k ops/s` (p50 `6.250 us`, p99 `16.094 us`, `17.2 MiB/s`)
  - 1,220 B round-trip: `122.0k ops/s` (p50 `7.631 us`, p99 `20.250 us`, `283.9 MiB/s`)

### Suite 2: Pure HTTP/1.1, HTTP/2 & HTTP/3/QPACK Codecs (`in-memory-codec`)

- **HTTP/1.1 12-Header Request Build + Response Parse (matched 1-to-1 work, pre-parsed URL):**
  - **Alien `os_net_http1_codec`:** **199.0k ops/s** (p50 `4.697 us`, p95 `5.168 us`, p99 `13.611 us`, `ok_iters = 2000/2000`)
  - **Go `net/http` (`-ldflags="-s -w"`):** `57.0k ops/s` (p50 `13.911 us`, p95 `27.151 us`, p99 `54.373 us`)
  - **Ratio:** Alien is **3.49x faster** than Go `net/http` with exact operation parity and strict RFC 9110 validation active.
- **Pure HTTP/2 (`os_net_h2`, standalone, 12-header HPACK encode+decode + 16 KiB DATA frame):**
  - **219.5k ops/s** (p50 `4.067 us`, p95 `5.338 us`, p99 `14.992 us`, **`3,429.1 MiB/s`**)
- **Pure HTTP/3 (`os_net_h3`, standalone, static non-Huffman QPACK + 16 KiB DATA frame):**
  - **46.0k ops/s** (p50 `20.041 us`, p95 `29.824 us`, p99 `44.066 us`, `719.0 MiB/s`)
- Optional comparators `c_llhttp`, `rust_httparse`, `c_nghttp2`, `rust_h2`, `go_x_net_http2`, `c_ls_qpack`, and `rust_h3`: `[SKIP]` (`unavailable`)

### Suite 3: Live Native TLS 1.3 (`in-memory-bio`, Transparent Attribution)

- **Matched 16 KiB Record Seal-Only (`ranked-tls-record-seal`, unidirectional encrypt-only, `TLS_AES_128_GCM_SHA256`):**
  - **Alien `os_net_tls_native` + `acr_tls_sansio` (`tls-v2-seal-tx-checked`):** **`6034.3 MiB/s`** (`386.2k ops/s`, p50 `2.303 us`, p95 `3.095 us`, p99 `3.916 us`, `ok_iters = 2000/2000`)
  - **C OpenSSL 3.5 BIO `record_16k_seal_only` (`SSL_write` only; raw BIO drain outside timer):** `5000.3 MiB/s` (`320.0k ops/s`, p50 `2.885 us`, p95 `3.766 us`, p99 `4.066 us`)
  - **Ratio:** Alien is **1.21x faster (+20.7%)** than OpenSSL 3.5 BIO on matched 16 KiB TLS 1.3 record seal-only, using cached per-epoch `SecretSlot` VAES-GCM round keys and zero-copy TLS record trailer assembly.
  - **`tls-v2-seal-tx-checked` wrapper overhead (no-op AEAD provider, measuring sequence-guard + KU-order + state + span checks):** p50 `0.060 us` (`8.18M ops/s`, `127,869.4 MiB/s`)
- **OpenSSL 3.5 Bidirectional 16 KiB Record Write+Read (`standalone-tls-record-rw`, encrypt + decrypt):**
  - `2,316.1 MiB/s` (`148.2k ops/s`, p50 `6.720 us`, p95 `7.291 us`, p99 `16.675 us`)
- **Standalone TLS 1.3 Handshakes (`standalone-tls-handshake`, unmatched scopes, unranked):**
  - **Alien `os_net_tls_native` + `acr_tls_sansio` (client-only PIN-verified, `X25519MLKEM768`, qualified via `tls-sans-io-port-v2-live-p`):** `2,960 ops/s` (p50 `0.3238 ms` / `323.8 us`, p95 `0.4137 ms` / `413.7 us`, p99 `0.4779 ms` / `477.9 us`)
  - **C OpenSSL 3.5 BIO (full client+server pair, Ed25519 X.509 `SSL_VERIFY_PEER`):**
    - Classical `X25519`: `1,409 ops/s` (p50 `0.7101 ms` / `710.1 us`, p95 `0.7933 ms` / `793.3 us`, p99 `0.8408 ms` / `840.8 us`)
    - Hybrid PQ `X25519MLKEM768`: `946 ops/s` (p50 `1.0488 ms` / `1,048.8 us`, p95 `1.1754 ms` / `1,175.4 us`, p99 `1.2442 ms` / `1,244.2 us`)
- Optional comparators `c_mbedtls_bio` (`mbedTLS`) and `rust_rustls_bio` (`rustls`): `[SKIP]` (`unavailable`)

### Suite 4: Whole-Process Memory (Uniform `smaps_probe` `Rss`/`Pss`) & Stripped Sizes

- **Userspace-Ring Native Profiles (`io_boundary = "userspace-ring"`, all `exit_code = 0`, `strip_noop = true`):**
  - **`T1-TLS-Live`** (`ranked-userspace-pin-tls`, qualified via `tls-sans-io-port-v2-live-p`): stripped `9.41 MiB`, `Rss = 9,312 KiB`, `Pss = 9,312 KiB`, `GC AnonRw = 1,280 KiB`
  - **`T1-TLS`** (`stub_overhead_only`, non-ranked diagnostic): stripped `6.74 MiB`, `Rss = 4,964 KiB`, `Pss = 4,964 KiB`, `GC AnonRw = 268 KiB`
  - **`T1-TLS-CA`** (`standalone-userspace-ca-interval`, CA + Roughtime whole-interval): stripped `9.71 MiB`, `Rss = 9,796 KiB`, `Pss = 9,796 KiB`, `GC AnonRw = 1,240 KiB`
  - **`T2-native-dualstack`** (`ranked-userspace-plain`, IPv4/IPv6 + TCP server + loopback): stripped `6.09 MiB`, `Rss = 5,604 KiB`, `Pss = 5,600 KiB`, `GC AnonRw = 188 KiB`
  - **`T2-native-tls-http`** (`ranked-userspace-tls-http`, without DoH/WS): `unavailable` (dedicated split profile not yet emitted)
  - **`T2-native-tls`** (`standalone-userspace-full`, TLS 1.3 + H1/H2 + DoH/DoT + WS/ALNR): stripped `11.08 MiB`, `Rss = 9,984 KiB`, `Pss = 9,984 KiB`, `GC AnonRw = 728 KiB`
  - Optional comparators `c_lwip_mbedtls_pin` and `rust_smoltcp_rustls_pin`: `[SKIP]` (`unavailable`)
- **OS-Kernel-Socket Processes (`io_boundary = "os-kernel-socket"`, `role = "standalone-process-only"`, uniform `smaps_probe`):**
  - **`T2-host-v2`** (`boot_selftest_exit`): stripped `11.56 MiB`, `Rss = 9,124 KiB`, `Pss = 9,124 KiB`, `GC AnonRw = 260 KiB`
  - **Go `net/http` codec** (`post_benchmark_exit`, no TLS/sockets): stripped `3.82 MiB`, `Rss = 11,224 KiB`, `Pss = 9,619 KiB`
  - **C OpenSSL 3.5 BIO** (`post_benchmark_exit`, dynamic `libssl`/`libcrypto`): stripped `23.0 KiB`, `Rss = 8,632 KiB`, `Pss = 4,386 KiB`
  - **C Linux IPv6 loopback socket** (`post_benchmark_exit`): stripped `14.9 KiB`, `Rss = 1,944 KiB`, `Pss = 188 KiB`
  - Optional comparators `c_libcurl_openssl` and `rust_reqwest_rustls`: `[SKIP]` (`unavailable`)
- **Wasm32 + JS Bridge Bundles (`io_boundary = "wasm-fetch-bridge"`, `--wasm-strip --wasm-compact --wasm-no-eh`):**
  - **`T3-Wasm-prod`:** `548,965 B` (`199,421 B` gz) `.wasm` + `49,349 B` (`11,693 B` gz) `web_net_bridge.mjs` = **`598,314 B` raw / `211,114 B` (`206.2 KiB`) gzip**
  - **`T3-Wasm-browser-v2`:** `526,970 B` (`187,061 B` gz) `.wasm` + `49,349 B` (`11,693 B` gz) `web_net_bridge.mjs` = **`576,319 B` raw / `198,754 B` (`194.1 KiB`) gzip**
