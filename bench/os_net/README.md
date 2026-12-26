# AlienOS Networking v3 Comparative Benchmarks (`bench/os_net/`)

Reproducible, apples-to-apples benchmark suite for AlienOS Networking v3 (`lib/os/net_*.aln`), implementing Sections 8.1 and 8.2 of [`docs/designs/os/alien-os-networking-v3-design.md`](../../docs/designs/os/alien-os-networking-v3-design.md).

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os/os-net-1-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os/os-net-1-light.svg">
    <img alt="AlienNet v3 Suites 1-3 Throughput" src="../../docs/assets/bench/os/os-net-1-light.svg" width="390">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os/os-net-2-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os/os-net-2-light.svg">
    <img alt="AlienNet v3 Suite 4 Memory and Wasm Bundles" src="../../docs/assets/bench/os/os-net-2-light.svg" width="390">
  </picture>
</p>

## Reproducing

- Run the pure-Alien harness end-to-end (compiles Alien `-O2` binaries, Wasm32 + JS bridge bundles, and C/Rust/Go baselines, pins execution via `taskset -c ${ALIEN_BENCH_CPU:-0}`, runs fail-closed 3-round median measurements validating `ok_iters == iters` on every round, asserts `tx_pkts == 5301` on `lwIP` and `smoltcp` and exact full-packet SHA-256 + `wire_hdr` + `tag` `--verify-vec` parity on QUIC without overwriting outputs on any comparator error, probes every native binary uniformly via `smaps_probe`, writes [`results.json`](results.json) atomically, and renders the four responsive Light/Dark SVGs):
  - `build/alien-run --lib-dir lib bench/os_net/run_bench.aln`
  - Or via Make: `make bench-aliennet`
- Publish a refresh from the first full run in which every ranked rival reaches at least 90% of its previously recorded throughput, never judging by Alien's own numbers. This rejects runs where host load slows a rival and inflates Alien's ratio. The current results are the 8th consecutive run under this rule. A later series of 32 runs, made for the current loopback loop on a loaded shared host, was rejected in full. A full run keeps the inlined-loopback entry of `verifications`, but that entry counts toward no win until its paired rounds are repeated. It drops the HTTP/2 codec check.
- The results section below and the SVGs are rendered from [`results.json`](results.json). Regenerate them with `--render-charts`. Verify that both match it byte for byte with:
  - `build/alien-run --lib-dir lib bench/os_net/run_bench.aln --check`
- All Alien binaries compile with `build/alien -O2` keeping every `os.net_access`, `K17`, RFC 5961, HPACK, QPACK, TLS 1.3, and QUIC v1 check active. Alien ELFs are already emitted stripped (`strip_noop: true`, so `unstripped_bytes == stripped_bytes`).
- C baselines (including zero-alloc custom-pbuf `lwIP 2.2.0` with matched RX payload copy + immediate `tcp_ack_now`, `llhttp v9.2.1`, `nghttp2 v1.64.0`, `ls-qpack v2.6.1`, `c_loopback_ring.c`, and OpenSSL `c_openssl_bio.c` / `c_openssl_quic_1rtt.c`) compile directly from source with `gcc -O3 -march=native -DNDEBUG`, Rust baselines (`smoltcp v0.12.0` with `set_ack_delay(None)` and `rust_loopback_ring.rs`) compile with `rustc -C opt-level=3 -C target-cpu=native`, and Go baselines compile with `go build -ldflags="-s -w"`.
- Optional unfetched external comparators (`httparse`, `h2`, `x/net/http2`, `h3`, `mbedTLS`, `rustls`, `libcurl+OpenSSL`, `reqwest+rustls`) probe local install paths, print `[SKIP]`, and record `"status": "unavailable"` in [`results.json`](results.json) (never fabricated). See `tools/scripts/setup-deps.sh` for SHA-256 pinned optional versions.

## Pairing Matrix Discipline (Sections 8.1 and 8.2)

Every row in [`results.json`](results.json) declares `id`, `status`, `role`, `io_boundary`, `exercised_features`, `included_artifacts`, and `metrics`:

- **Matched ranked pairs across Suites 1-3:** Only workloads performing equivalent operations are ranked head-to-head:
  - Suite 1a IPv4/TCP userspace ring on dual-stack stacks (`alien_os_net_dualstack_ring` vs `c_lwip_ring` [`lwIP 2.2.0` `NO_SYS=1` custom `pbuf` + RX payload copy + `tcp_ack_now`, `tx_pkts = 5301` asserted] and `rust_smoltcp_ring` [`smoltcp 0.12.0` with `set_ack_delay(None)`, `tx_pkts = 5301` asserted]): all three execute 40+payload B IPv4+TCP RX delivery, non-fragmented IPv4 + src/dst IP + port + sequence/window validation, RX payload copy/consume, and exact 1-ACK-per-segment wire emission (`5301` TX packets = 1 SYN-ACK + 5,300 segments; Alien refreshes live authority per segment on a pre-accepted `WireRing` slot while lwIP/smoltcp also perform PCB/socket lookup inside `ip4_input`/`iface.poll`).
  - Suite 1b in-broker provenance loopback ring (`alien_os_net_loopback` vs matched `c_loopback_ring` and `rust_loopback_ring`): all three time a matched steady-state `key56` fast path (verifying steady-state provenance fixed point, 64 KiB queue bound, 56-bit identity key, timestamp range, and 64 B / 1,220 B payload copy, with cold fallback to full lease/NS7/NS8/`os_acc_hwm_recv` admission; timed fixtures use zero leases and fixed-point provenance). Alien also bounds the delivered-byte counter below 2^60 and rejects upper state bits (38 to 63) and negative queue counts on that path; C11 and Rust do not.
  - Suite 2 HTTP/1.1 12-header allocating codec (`alien_os_net_http1_codec` vs `go_net_http`).
  - Suite 2 HTTP/1.1 12-header zero-alloc response span parser (`alien_os_net_http1_span_parse` vs `c_llhttp`, compact `<= 8,449 B` / `vl <= 4,095 B` packed spans with exact fallback to the unpacked RFC 9110 reference parser on special headers).
  - Suite 2 HTTP/2 12-header HPACK Huffman + 16 KiB DATA codec (`alien_os_net_h2` vs `c_nghttp2`, poisoning and verifying decoded output bytes every iteration plus full 16 KiB comparison).
  - Suite 3 TLS 1.3 16 KiB record seal-only (`alien_os_net_tls_native_record_16k_seal` vs `c_openssl3_bio_record_16k_seal_only`).
  - Suite 3 TLS 1.3 16 KiB record seal + open (`alien_os_net_tls_native_record_16k_seal_open` vs `c_openssl3_bio_record_16k_write_read`).
  - Suite 3 QUIC v1 1-RTT 1,200 B payload packet protection (`alien_os_net_quic_1rtt_1200b_seal_open` vs `c_openssl3_quic_1rtt`, live `--verify-vec` exact token parity asserted by `run_bench.aln` directly through the timed epoch-key seal + TX/RX HP unmask + open path on the full 1,229 B protected packet SHA-256, wire header and GCM tag listed in the results below, OpenSSL version read via `pkg-config`).
- **Standalone unmatched scopes (`role = "standalone-*"`, unranked reference comparisons):**
  - Suite 2 HTTP/3 (`alien_os_net_h3` vs `c_ls_qpack`, both `standalone-codec`): Alien emits static non-Huffman QPACK literals (`h3_qpack_static_non_huffman`) while `ls-qpack` uses Huffman + encoder history (`h3_qpack_huffman_history`).
  - Suite 3 TLS 1.3 handshakes (`standalone-tls-handshake`): Alien's PQ PIN-verified handshakes are reported separately from OpenSSL's two-sided `SSL_VERIFY_PEER` pair.
  - Suite 4 OS-kernel-socket processes (`T2-host-v2`, `go_net_http_proc`, `c_openssl3_bio_proc`, `c_loopback_v6_proc`) are uniformly probed via `smaps_probe` at `PTRACE_EVENT_EXIT`.
- **Userspace-ring profiles & stub diagnostic:** `T1-TLS-Live` is qualified via `tls-sans-io-port-v2-live-p`. Stub-only `T1-TLS` is isolated as `"role": "stub_overhead_only"`.
- **Wasm32 + JS bridge bundles (`io_boundary = "wasm-fetch-bridge"`):** `T3-Wasm-prod` and `T3-Wasm-browser-v2` report exact matched totals (`stripped .wasm + web_net_bridge.mjs`, raw and gzipped).

<!-- OS_NET_BENCH:START -->
<!-- Generated from results.json by run_bench.aln --render-charts. Do not edit by hand. -->

## Latest Measured Results (`bench/os_net/results.json`)

- Suites 1-3 score: 6/7 Ranked #1. Loopback counts as won only when Alien beats both C11 and Rust, including every inlined variant below, at both 64 B and 1,220 B; the 64 B row is `Active WIP (optimization in progress)`.

### Suite 1: L2/L3 + TCP/IP Packet Throughput & Loopback

- **1a. IPv4/TCP Userspace Ring on Dual-Stack Stacks (`userspace-ring`, `ranked-userspace`, `ok_iters = 2000/2000`, 3-round median):**
  - **Alien `os.net_native_dualstack` + `os.net_tcp_srv` (zero-alloc affine wire-packet ring, live authority refresh, non-fragmented IPv4 src/dst IP + ports + RFC 5961 + RX payload copy + full 40 B IPv4+TCP ACK):**
    - 64 B segment: `10.02M seg/s` (p50 `0.060 us`, p95 `0.061 us`, p99 `0.070 us`, `611.7 MiB/s`)
    - 1,220 B segment: `10.09M seg/s` (p50 `0.060 us`, p95 `0.071 us`, p99 `0.100 us`, `11,744.7 MiB/s`)
  - `c_lwip_ring`: `[SKIP]` (`unavailable`)
  - `rust_smoltcp_ring`: `[SKIP]` (`unavailable`)
- **1b. Provenance Loopback Ring (`in-broker-loopback`, `ranked-loopback`, matched `key56` + `qb + plen <= 65536` steady-state fast path + payload copy across Alien, C11, and Rust; Alien also checks byte counter < 2^60, state bits 38 to 63 and for negative queue counts, `ok_iters = 20000/20000` = 2,000 batches x 10 ops):**
  - **Alien `os.net_loopback` (checked steady-state step + payload copy):**
    - 64 B payload: `94.81M msg/s` (p50 `0.007 us`, p95 `0.008 us`, p99 `0.008 us`, `5,786.5 MiB/s`)
    - 1,220 B payload: `51.47M msg/s` (p50 `0.015 us`, p95 `0.016 us`, p99 `0.018 us`, `59,879.8 MiB/s`)
  - **C11 `-O3 -march=native` (`c_loopback_ring.c`, matched general fast path, stripped `14.7 KiB`):**
    - 64 B payload: `96.91M msg/s` (p50 `0.007 us`, p95 `0.007 us`, p99 `0.007 us`, `5,914.8 MiB/s`)
    - 1,220 B payload: `46.85M msg/s` (p50 `0.018 us`, p95 `0.018 us`, p99 `0.019 us`, `54,504.1 MiB/s`)
  - **Rust `-O3 -C target-cpu=native` (`rust_loopback_ring.rs`, matched general fast path, stripped `368.8 KiB`):**
    - 64 B payload: `66.87M msg/s` (p50 `0.011 us`, p95 `0.012 us`, p99 `0.012 us`, `4,081.2 MiB/s`)
    - 1,220 B payload: `45.85M msg/s` (p50 `0.018 us`, p95 `0.018 us`, p99 `0.018 us`, `53,347.9 MiB/s`)
  - **64 B vs matched rivals (Active WIP):** Alien trails C11 `-O3` at **0.98x** median (**1.00x** p50) and beats Rust `-O3` at **1.42x** median (**1.57x** p50); `Active WIP (optimization in progress)`.
  - **1,220 B vs matched rivals (#1):** Alien beats C11 `-O3` at **1.10x** median (**1.20x** p50) and beats Rust `-O3` at **1.12x** median (**1.20x** p50).
  - **Inlining caveat (`verifications` in [`results.json`](results.json), 300 interleaved rounds on `f30143751c` plus the loopback change recorded with them):** the published C11 and Rust steps are `noinline` / `#[inline(never)]`, while Alien's compiler inlines its step into the timed loop. With the C11 step inlined too, C11 reaches `96.7M msg/s` at 64 B. In paired runs at 64 B Alien trails inlined C11 at `0.99x` and beats inlined Rust at `1.49x`; at 1,220 B it beats inlined C11 at `1.06x` and beats inlined Rust at `1.13x`. `#1` at either size requires beating both inlined steps as well, and at 64 B also inlined C11 with an inline copy.
  - **Published out-of-line steps in the same rounds:** at 64 B Alien beats C11 at `1.10x` and beats Rust at `1.54x`; at 1,220 B it beats C11 at `1.12x` and beats Rust at `1.17x`. Alien's loop for payloads up to 64 B copies them inline, while C11 calls libc `memcpy`. In 200 separate rounds with two inline 32 B moves in C11 instead, at 64 B Alien beats the out-of-line C11 step at `1.02x` and trails the inlined one at `0.93x`. The ranked rows above predate this loop: host load slowed a rival below the 90% floor in every refresh attempt so far.
- **1c. OS-Kernel IPv6 `::1` Socket Reference (`os-kernel-socket`, `standalone-process-only`, C `-O3 -march=native`):**
  - 64 B round-trip: `207.4k ops/s` (p50 `4.376 us`, p95 `6.200 us`, p99 `8.853 us`, `25.3 MiB/s`)
  - 1,220 B round-trip: `188.9k ops/s` (p50 `4.697 us`, p95 `7.220 us`, p99 `11.036 us`, `439.6 MiB/s`)

### Suite 2: Pure HTTP/1.1, HTTP/2 & HTTP/3/QPACK Codecs (`in-memory-codec`)

- **HTTP/1.1 12-Header Request Build + Response Parse (`ranked-codec`, matched 1-to-1 allocating codec, pre-parsed URL):**
  - **Alien `os.net_http1_codec`:** `1.37M ops/s` (p50 `0.601 us`, `ok_iters = 2000/2000`)
  - **Go `net/http` (`-ldflags="-s -w"`):** `120.5k ops/s` (p50 `6.350 us`)
  - **Ratio (#1 vs Go `net/http`):** Alien is **11.37x faster (+1037.5%)** than Go `net/http`.
- **HTTP/1.1 12-Header Zero-Alloc Response Span Parser (`ranked-codec`, matched 1-to-1 response parse + 12-header span extraction):**
  - **Alien `os.net_http1_codec` (`os-net-http1-codec-parse-spans-packed!`, `-O2`, `zero_alloc_swar_simd_spans`, `rfc9110_strict`):** `3.92M ops/s` (p50 `0.220 us`, `ok_iters = 2000/2000`)
  - **C11 `llhttp` v9.2.1 (`-O3 -march=native -DNDEBUG`, `llhttp_execute`):** `2.95M ops/s` (p50 `0.291 us`, stripped `66.7 KiB`)
  - **Ratio (#1 vs C11 `llhttp`):** Alien is **1.33x faster (+33.0%)** than C11 `llhttp`.
- **HTTP/2 12-Header HPACK Huffman + 16 KiB DATA Frame (`ranked-codec`, matched RFC 7541 Appendix B Huffman encode + decode + poisoned payload verify):**
  - **Alien `os.net_h2` + `os.net_h2_huff` (`-O2`, `h2_hpack_huffman`, `rfc9113_strict`):** `394.3k ops/s` (p50 `2.444 us`, `6,160.9 MiB/s`, `ok_iters = 2000/2000`)
  - **C11 `nghttp2` v1.64.0 (`-O3 -march=native -DNDEBUG`, compiled directly from HPACK C sources, `h2_hpack_huffman`):** `290.0k ops/s` (p50 `3.245 us`, `4,530.7 MiB/s`, stripped `75.5 KiB`)
  - **Ratio (#1 vs C11 `nghttp2`):** Alien is **1.36x faster (+36.0%)** than C11 `nghttp2`.
  - **Current codec check (240 interleaved rounds, pinned, shared host):** the ranked row above predates the single-pass [Huffman encoder](../../lib/os/net_proto_mods/net_h2_huff.aln) and later codec tuning. On the codec at `f9ffc57ee1`, median throughput under host load is Alien `380.7k ops/s` and nghttp2 `269.4k ops/s`, with a median paired throughput ratio `1.38x` and a median paired p50 ratio `1.39x`. The ranked row understates the current codec until the next full refresh. A slow timing cluster hit Alien in `64` rounds and nghttp2 in `78`. The HTTP/3 row below also predates later codec tuning.
- **HTTP/3 Static QPACK + 16 KiB DATA Frame (`standalone-codec`, unranked reference comparison: static non-Huffman vs Huffman + encoder history):**
  - **Alien `os.net_h3` (`-O2`, `h3_qpack_static_non_huffman`):** `705.0k ops/s` (p50 `1.252 us`, p95 `1.753 us`, p99 `4.276 us`, `11,015.2 MiB/s`)
  - **C11 `ls-qpack` v2.6.1 (`-O3 -march=native -DNDEBUG`, `h3_qpack_huffman_history`):** `399.2k ops/s` (p50 `2.384 us`, p95 `2.463 us`, p99 `3.646 us`, `6,237.6 MiB/s`, stripped `854.8 KiB`)
- Optional unfetched Rust/Go comparators `rust_httparse`, `rust_h2`, `go_x_net_http2`, and `rust_h3`: `[SKIP]` (`unavailable`)

### Suite 3: Live Native TLS 1.3 & QUIC v1 (`in-memory-bio`, Transparent Attribution)

- **Matched 16 KiB Record Seal-Only (`ranked-tls-record-seal`, unidirectional encrypt-only, `TLS_AES_128_GCM_SHA256`):**
  - **Alien `os.net_tls_native` + `acr_tls_sansio` (`tls-v2-seal-tx-checked`):** `13,938.7 MiB/s` (`892.1k ops/s`, p50 `1.041 us`, `ok_iters = 2000/2000`)
  - **C OpenSSL 3.5.10 BIO `record_16k_seal_only` (`SSL_write` only; raw BIO drain outside timer):** `8,767.3 MiB/s` (`561.1k ops/s`, p50 `1.743 us`)
  - **Ratio (#1 vs OpenSSL 3.5.10 BIO):** Alien is **1.59x faster (+59.0%)** than OpenSSL 3.5.10 BIO.
  - **`tls-v2-seal-tx-checked` wrapper overhead (no-op AEAD provider):** p50 `0.049 us` (`22.00M ops/s`, `343,780.6 MiB/s`)
- **Matched 16 KiB Record Seal + Open (`ranked-tls-record-rw`, encrypt + decrypt, bit-exact plaintext verified outside timer):**
  - **Alien `os.net_tls_native` + `acr_tls_sansio` (`seal-app` + `open-app`):** `7,067.2 MiB/s` (`452.3k ops/s`, p50 `2.083 us`, p95 `2.213 us`, p99 `10.325 us`, `ok_iters = 2000/2000`)
  - **C OpenSSL 3.5.10 BIO `record_16k_write_read` (`SSL_write` + `SSL_read` + `memcmp` verify):** `4,485.7 MiB/s` (`287.1k ops/s`, p50 `3.405 us`, p95 `3.495 us`, p99 `5.108 us`)
  - **Ratio (#1 vs OpenSSL 3.5.10 BIO):** Alien is **1.58x faster (+57.5%)** than OpenSSL 3.5.10 BIO.
- **Matched Live QUIC v1 1-RTT 1,200 B Payload Seal + Advancing PN + AES-128-ECB HP Apply/Remove + Open (`ranked-quic-1rtt`, live exact-token full-packet SHA-256 + RX HP unmask `--verify-vec` parity asserted):**
  - **Alien `os.net_quic_v1` + `acr_quic_sansio` (`qso-epoch-seal-1rtt-into` + `qso-epoch-hp-mask!` + `qso-epoch-open-1rtt-into!`):** `2,365.6 MiB/s` (`2.07M ops/s`, p50 `0.471 us`, `ok_iters = 2000/2000`)
  - **C OpenSSL 3.5.10 EVP (`c_openssl_quic_1rtt.c`):** `2,103.4 MiB/s` (`1.84M ops/s`, p50 `0.521 us`, stripped `18.8 KiB`)
  - **Ratio (#1 vs OpenSSL 3.5.10 EVP):** Alien is **1.12x faster (+12.5%)** than OpenSSL 3.5.10 EVP.
  - **Byte-exact packet:** SHA-256 `181222408e9e15679334a858d9abad121a32e1ac01bc554e103f7cec39ed41bd`, wire header `4353525633534349440cea148c`, GCM tag `3b0d9d9a19d0f8be21ed45712b4b491c`.
- **Standalone Alien TLS 1.3 Handshakes (`standalone-tls-handshake`, PIN-verified, unranked):**
  - **Alien `client_full_plus_server_flight_build_pin` (`X25519MLKEM768`):** `2,907 ops/s` (p50 `0.3419 ms`, p95 `0.3607 ms`, p99 `0.3926 ms`, `ok_iters = 200/200`)
  - **Alien `client_only_pin_verified` (`X25519MLKEM768`):** `4,597 ops/s` (p50 `0.2118 ms`, p95 `0.2398 ms`, p99 `0.2909 ms`, `ok_iters = 1000/1000`)
  - **Protocol scope:** PIN-verified only; the pair fixture uses a one-shot server flight with fresh per-iteration seeds and omits server-side client `Finished` verification and X.509 chain path validation (unlike OpenSSL's two-sided `SSL_VERIFY_PEER` pair below).
- **Standalone OpenSSL 3.5.10 BIO Two-Sided Handshakes (`standalone-tls-handshake`, Ed25519 X.509 `SSL_VERIFY_PEER`, unranked):**
  - Classical `X25519`: `2,301 ops/s` (p50 `0.4329 ms`, p95 `0.4603 ms`, p99 `0.4861 ms`)
  - Hybrid PQ `X25519MLKEM768`: `1,647 ops/s` (p50 `0.6055 ms`, p95 `0.6337 ms`, p99 `0.6548 ms`)
- Optional comparators `c_mbedtls_bio` (`mbedTLS`) and `rust_rustls_bio` (`rustls`): `[SKIP]` (`unavailable`)

### Suite 4: Whole-Process Memory (Uniform `smaps_probe` `Rss`/`Pss`) & Stripped Sizes

- **Userspace-Ring Native Profiles (`io_boundary = "userspace-ring"`, all `exit_code = 0`, `strip_noop = true`):**
  - **`T1-TLS-Live`** (`ranked-userspace-pin-tls`, qualified via `tls-sans-io-port-v2-live-p`): stripped `2.07 MiB`, `Pss = 3,128 KiB`
  - **`T1-TLS`** (`stub_overhead_only`, non-ranked diagnostic): stripped `609.9 KiB`, `Pss = 736 KiB`
  - **`T1-TLS-CA`** (`standalone-userspace-ca-interval`, CA + Roughtime whole-interval): stripped `2.10 MiB`, `Pss = 3,196 KiB`
  - **`T2-native-dualstack`** (`ranked-userspace-plain`, IPv4/IPv6 + TCP server + loopback): stripped `648.4 KiB`, `Pss = 748 KiB`
  - **`T2-native-tls-http`** (`ranked-userspace-tls-http`, TLS 1.3 + HTTP/1.1 + HTTP/2 without DoH/WS): stripped `2.40 MiB`, `Pss = 3,264 KiB`
  - **`T2-native-tls`** (`standalone-userspace-full`, TLS 1.3 + H1/H2 + DoH/DoT + WS/ALNR): stripped `2.17 MiB`, `Pss = 2,704 KiB`
  - **`T2-quic-h3`** (`standalone-userspace-quic-h3`, QUIC v1 + HTTP/3 + live `acr_quic_sansio` `QuicCryptoPort` + AOSN1 v6): stripped `5.53 MiB`, `Pss = 5,676 KiB`
  - Optional comparators `c_lwip_mbedtls_pin` and `rust_smoltcp_rustls_pin`: `[SKIP]` (`unavailable`)
- **OS-Kernel-Socket Processes (`io_boundary = "os-kernel-socket"`, `standalone-process-only`, uniform `smaps_probe`):**
  - **`T2-host-v2`** (`boot_selftest_exit`): `Pss = 3,388 KiB`
  - **Go `net/http` codec** (`post_benchmark_exit`, no TLS/sockets): stripped `3.82 MiB`, `Pss = 9,765 KiB`
  - **C OpenSSL 3.5.10 BIO** (`post_benchmark_exit`, dynamic `libssl`/`libcrypto`): `Pss = 5,765 KiB`
  - **C Linux IPv6 loopback socket** (`post_benchmark_exit`): stripped `14.9 KiB`, `Pss = 188 KiB`
  - Optional comparators `c_libcurl_openssl` and `rust_reqwest_rustls`: `[SKIP]` (`unavailable`)
- **Wasm32 + JS Bridge Bundles (`io_boundary = "wasm-fetch-bridge"`, `--wasm-strip --wasm-compact --wasm-no-eh`):**
  - **`T3-Wasm-prod`:** `358,102 B` `.wasm` + `web_net_bridge.mjs` = **`147,577 B` gzip**
  - **`T3-Wasm-browser-v2`:** `339,700 B` `.wasm` + `web_net_bridge.mjs` = **`139,807 B` gzip**
<!-- OS_NET_BENCH:END -->
