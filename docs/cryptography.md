# Alien Cryptography: Architecture, Assurance & Security Disclaimers

Alien ships a self-contained, zero-dependency cryptography stack written directly in Alien, paired with hardware-dispatched runtime leaves for AEAD, hashing, Keccak, NTT/PQMul, ECC, and non-moving `SecretSlot` key storage. Code that handles secrets is designed to avoid secret-dependent branches, memory addresses and divides. With AVX2 on x86-64, the NTT and PQMul builtins branch on whether an input is outside [exact ranges](#3-known-side-channel-gaps-explicitly-tracked--actively-being-closed); for generated or checked keys, ML-KEM and ML-DSA inputs are inside. The checks behind that design have limits, listed in [Known Side-Channel Gaps](#3-known-side-channel-gaps-explicitly-tracked--actively-being-closed). This page explains the architecture, misuse-resistant APIs, formal and constant-time checks, **explicit security disclaimers and limitations**, the `make verify-crypto` gate, and pinned benchmark results.

> **Related docs:** [README](../README.md) · [Security Showcase](security-showcase.md) · [External Audit Scope](designs/crypto/crypto-audit-scope.md) · [Dual-Body Verified Hardware Leaves](verified-hardware-leaves.md) · [Verification & Security](verification-and-security.md) · [Multi-Target & FFI v2](multi-target.md) · [ACR Runtime](acr.md) · [API Reference](api-reference.md) · [Opt-in `lib/` Catalog](../lib/README.md)

## Table of Contents

1. [Overview: Why Alien Uses Pure Zero-Dependency Cryptography](#1-overview-why-alien-uses-pure-zero-dependency-cryptography)
2. [What Alien Crypto Does Well](#2-what-alien-crypto-does-well)
3. [Primitive-by-Primitive Assurance Matrix](#3-primitive-by-primitive-assurance-matrix)
4. [Important Security Disclaimers & Current Limitations](#4-important-security-disclaimers--current-limitations)
5. [Quickstart Examples & Verification Commands](#5-quickstart-examples--verification-commands)
6. [The `make verify-crypto` Gate](#6-the-make-verify-crypto-gate)
7. [Performance Snapshot](#7-performance-snapshot)
8. [Zero-Copy C-ABI Static Library (`lib/secret_mods/crypto_cabi.aln`)](#8-zero-copy-c-abi-static-library-libsecret_modscrypto_cabialn)

Auditors: the self-contained external audit scoping package (primitive inventory, threat model, reproduction commands, and priority checklist) is [`crypto-audit-scope.md`](designs/crypto/crypto-audit-scope.md).

---

## 1. Overview: Why Alien Uses Pure Zero-Dependency Cryptography

Alien's core design invariant is **zero external dependencies** across compilation, linking, and runtime execution:

- **Zero OpenSSL / BoringSSL across all 10 targets:** Static Linux ELF64 binaries (`x86-64-linux`, `aarch64-linux`) are completely libc-free. Library and archive targets (Linux `--lib`, Apple Mach-O, Android NDK, Windows COFF64, `wasm32`) link only the platform system library, never an external crypto library. Zero crypto symbols are linked into a hello-world ELF (`HELLO_WORLD_CRYPTO_SYMS=0`).
- **Static `--caps none --strict-types` isolation:** **39** pure cryptographic and parser modules compile under `--caps none --strict-types` (including `crypto*`, `crypto_stream`, `crypto_xeddsa`, `crypto_blake3`, ML-KEM, ML-DSA, SLH-DSA, HPKE, `crypto_safe`, `asn1`, `x509*`, `pem`, `noise`, `noise_pq`, `age`, `argon2`, `bech32`, and `webauth*`). The compiler statically proves they perform zero filesystem, network, process-exec, or FFI I/O.
- **Hardware-accelerated runtime primitives (`--ct-leaf` audited):**
  - [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln): x86-64 leaves for AES-128/256-GCM (VAES+VPCLMULQDQ / AES-NI+PCLMULQDQ), AVX2 ChaCha20-Poly1305, SHA-512, Keccak 1x/4x, AVX2 NTT/PQMul, and BMI2+ADX/AVX2 Curve25519/Ed25519 and P-256 (`rt_p256_dbl_hw`, `rt_p256_madd_hw`, `rt_fe25519_ed_dbl_hw`, `rt_fe25519_ed_add_hw`, `rt_ecc_lookup_hw` with 64-table P-256 comb & Co-Z Straus).
  - [`src/comp/xa_comp_modexp_x64.aln`](../src/comp/xa_comp_modexp_x64.aln): x86-64 AVX-512 IFMA52 (1x 20x52-bit, 1x 40x52-bit, lockstep dual 2x 20x52-bit CRT, and 32-entry ZMM gather with pure-ZMM Kogge-Stone normalization) and BMI2+ADX+AVX2 Montgomery modexp leaves for `bytes-modexp-ct` and `bytes-modexp-ct-x2`.
  - [`src/comp/xa_comp_aead_simd_x64.aln`](../src/comp/xa_comp_aead_simd_x64.aln): AVX-512 leaves
    `rt_aead_aes256_gcm_siv_hw` (16-block ZMM VAES + VPCLMULQDQ Montgomery POLYVAL),
    `rt_sha512_blocks_avx512` (4-word AVX-512VL schedule + 4.0-cycle/round dependency-schedule staggered
    rounds), `rt_aead_chacha20_avx512` (16-block ZMM ChaCha20 + 8-way ZMM Poly1305), and standalone SIMD
    ChaCha20 leaves `rt_aead_chacha20_block_hw` (frameless AVX-512VL 1-op `vprold` / SSSE3 `pshufb`) and
    `rt_aead_chacha20_xor_hw` (16-block vertical ZMM + 4-block horizontal ZMM + 8-block AVX2 + 1-block
    tail).
  - [`src/comp/xa_comp_aead_a64.aln`](../src/comp/xa_comp_aead_a64.aln): AArch64 Linux/Android `AT_HWCAP`-gated leaves for AESE/AESMC + PMULL/PMULL2 AES-GCM, NEON ChaCha20-Poly1305, ARMv8 SHA-1/SHA-2/SHA-512, FEAT_SHA3 Keccak, and NEON polynomial kernels.
  - Portable Alien-S data-runtime shards: [`xa_air_rt_w1_data_aead.aln`](../src/air/rt/xa_air_rt_w1_data_aead.aln), [`xa_air_rt_w1_data_siv.aln`](../src/air/rt/xa_air_rt_w1_data_siv.aln) (`bytes-aes256-gcm-siv-{seal,open}`, `secret-slot-*` builtins with lazily mapped sharded expanded AES-GCM/TLS 1.3 key cache, and compiled P-256 comb), and [`xa_air_rt_w1_data_blake2b.aln`](../src/air/rt/xa_air_rt_w1_data_blake2b.aln) (`bytes-blake2b`).
  - Additional portable CT shards: [`xa_air_rt_w1_data_sha1.aln`](../src/air/rt/xa_air_rt_w1_data_sha1.aln) (`bytes-sha1`/`bytes-hmac-sha1`), [`xa_air_rt_w1_data_hmac.aln`](../src/air/rt/xa_air_rt_w1_data_hmac.aln) (reusable keyed `bytes-hmac-sha256-{init,mac}` and zero-allocation QUIC v1 1-RTT packet protection `secret-slot-quic-1rtt-{seal,open}-into`), and [`xa_air_rt_w1_data_modexp.aln`](../src/air/rt/xa_air_rt_w1_data_modexp.aln) (`bytes-modexp-ct`, `bytes-modexp-ct-x2`).
- **Direct Lean 4 formal verifiability:** Pure immutable cryptographic cores map directly to Lean 4.36.0 via `alien-lean` extraction and reference models without modeling C pointer aliasing or undefined behavior.

---

---

## 7. Performance Snapshot

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/crypto/crypto-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/crypto/crypto-1-light.svg"><img src="assets/bench/crypto/crypto-1-light.svg" alt="Alien Cryptography vs OpenSSL 3.5.9 and Go 1.27: Core Primitives" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/crypto/crypto-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/crypto/crypto-2-light.svg"><img src="assets/bench/crypto/crypto-2-light.svg" alt="Alien Cryptography vs OpenSSL 3.5.9: PQC, TLS 1.3 and QUIC" width="390"></picture>
</p>


Measured on AMD EPYC Genoa x86-64 (pinned core 91, 1 thread/core, 11 interleaved rounds, OpenSSL 3.5.9, Go 1.27.3 `GOFIPS140=off`, Alien `-O2`), with **16/16 SHA-256 bit-exact digest parity with OpenSSL 3.5.9** (15/16 Go with 1 SKIP for ChaCha20-Poly1305). See [`bench/crypto/results.json`](../bench/crypto/results.json), [`bench/crypto/tls_results.json`](../bench/crypto/tls_results.json), and [`bench/crypto/README.md`](../bench/crypto/README.md).

Without the withdrawn comparisons, Alien is **faster than OpenSSL 3.5.9 on 10 of 11 workloads (`1.04x-3.50x`) and faster than Go 1.27.3 on 10 of 11 (`1.18x-3.97x`), with SHA-NI hardware-floor parity on `sha256_64k`** (`1,449` MB/s Alien vs `1,451` OpenSSL and `1,448` Go, `1.00x`):

- **Post-Quantum (3/3 faster than OpenSSL, 4/4 faster than Go):**
  - `mlkem768_encaps`: **73,392 ops/s** (`+-0.8%`) vs OpenSSL 29,296 (**2.51x**). The comparison with Go was withdrawn because the Go loop used a test-only entry point that loads the key for every call; a corrected measurement follows.
  - `mlkem768_decaps`: **47,822 ops/s** (`+-1.8%`) vs OpenSSL 19,397 (**2.47x**) vs Go 14,848 (**3.22x**)
  - `mlkem768_keygen`: **39,628 ops/s** (`+-1.4%`) vs Go 14,967 (**2.65x**). The comparison with OpenSSL was withdrawn because the OpenSSL loop created a new context for every operation; a corrected measurement follows.
  - `mldsa65_verify`: **18,943 ops/s** (`+-1.3%`) vs OpenSSL 5,416 (**3.50x**) vs Go 4,769 (**3.97x**), for a key that is kept; when the key arrives as bytes the advantage is smaller
  - `mldsa65_sign`: **1,907 ops/s** (`+-1.4%`) vs Go 1,377 (**1.38x**). The comparison with OpenSSL was withdrawn because the OpenSSL loop created a new context for every operation; a corrected measurement follows.
- **Elliptic-Curve Cryptography (2/2 faster than OpenSSL, 2/2 faster than Go):**
  - `ed25519_sign`: **63,670 ops/s** (`+-0.9%`) vs OpenSSL 30,720 (**2.07x**) vs Go 46,307 (**1.37x**)
  - `ed25519_verify`: **23,168 ops/s** (`+-1.3%`) vs OpenSSL 11,478 (**2.02x**) vs Go 19,585 (**1.18x**)
  - `x25519`: The X25519 comparison was withdrawn because the OpenSSL and Go loops also loaded a new private key for every multiplication and computed its public key; a corrected measurement follows.
  - `p256_sign`: **54,920 ops/s** (`+-2.4%`). The comparison with OpenSSL was withdrawn because OpenSSL was forced into deterministic nonces and decoded each signature again, and the comparison with Go because the Go loop decoded each signature again; a corrected measurement follows.
  - `p256_verify`: **19,779 ops/s** (`+-0.9%`). The comparison with OpenSSL was withdrawn because the Alien loop started from an already decoded signature, while OpenSSL decoded it in every call, and the comparison with Go because the Go loop encoded the signature again for every call; a corrected measurement follows.
- **Hashes & AEAD (5/6 faster than OpenSSL, 4/5 faster than Go, plus SHA-NI hardware-floor parity on SHA-256; AEAD rows time 16 KiB seal + open pairs with pre-expanded keys and reused buffers):**
  - `aes128gcm_16k`: **8,503 MB/s** (`+-1.1%`) vs OpenSSL 7,476 (**1.14x**) vs Go 2,316 (**3.67x**)
  - `aes256gcm_16k`: **7,187 MB/s** (`+-1.1%`) vs OpenSSL 6,557 (**1.10x**) vs Go 2,129 (**3.38x**)
  - `chacha20poly1305_16k`: **2,180 MB/s** (`+-0.4%`) vs OpenSSL 1,641 (**1.33x**) vs Go `SKIP`
  - `sha256_64k`: **1,449 MB/s** (`+-0.2%`) vs OpenSSL 1,451 (`1.00x`) vs Go 1,448 (`1.00x`; parity at the SHA-NI `sha256rnds2` dependency-chain floor)
  - `sha512_64k`: **861 MB/s** (`+-1.3%`) vs OpenSSL 826 (**1.04x**) vs Go 726 (**1.19x**)
  - `sha3_256_16k`: **495 MB/s** (`+-0.3%`) vs OpenSSL 433 (**1.14x**) vs Go 314 (**1.58x**)
- **Protocol Suites (`bench/crypto/tls_results.json` & [`bench/crypto_proto`](../bench/crypto_proto/)):**
  - `TLS 1.3 SansIO, QUIC 1-RTT & Noise AESGCM`
    ([`bench/crypto/tls_results.json`](../bench/crypto/tls_results.json), **11/11 = 100% `#1`** vs OpenSSL
    3.5.9, `1.05x-2.32x`, pinned core 91, 11 interleaved rounds,
    setup/certgen/handshake-for-record-rows/warmup/teardown outside timing on both arms, OpenSSL swapping
    two plaintext buffer pointers instead of copying the plaintext and Alien feeding `sansio-open-app` plaintext
    directly into the next iteration; handshake rows pair Alien's production SansIO client against a minimal
    bench responder executing all server crypto, cookie-only RFC 8446 Section 4.1.4 stateless HMAC-SHA256
    HRR cookie verification + CH1-hash reconstruction, strict RFC 8446 Section 4.4.2/4.4.3 mTLS Client
    Certificate chain + clientAuth EKU + empty per-entry extensions + exact 68-byte Ed25519
    CertificateVerify validation, and CT Finished HMAC, without generic ClientHello suite/group negotiation,
    vs OpenSSL full `libssl`): 1-RTT X25519 **4,861 ops/s** (**2.06x**), PQ `X25519MLKEM768` **2,541 ops/s**
    (**1.63x**), HRR+cookie **4,444 ops/s** (**2.02x**), mTLS PQ **2,086 ops/s** (**1.81x**), 16 KiB
    AES-128-GCM **6,981 MB/s** (**1.50x**), 1200 B AES-128-GCM **2,398 MB/s** (**2.32x**), 16 KiB
    AES-256-GCM **6,082 MB/s** (**1.40x**), 16 KiB ChaCha20-Poly1305 **1,892 MB/s** (**1.34x**), QUIC 1-RTT
    1200 B with cached AES-128-ECB HP **2,876 MB/s** (**1.12x**), QUIC 1-RTT 16 KiB **8,288 MB/s**
    (**1.11x**), and `Noise_XX_25519_AESGCM_SHA256` 10 MiB **7,315 MB/s** (**1.05x**). The four handshake ratios compare different amounts of work, because OpenSSL runs its full server and Alien a minimal one; a client-only measurement follows. In the TLS record rows OpenSSL copied each record twice in its transport and Alien not at all, which favors Alien; the corrected runner copies once on both sides.
  - `Argon2id, Noise XX ChaChaPoly & age` ([`bench/crypto_proto/run.aln`](../bench/crypto_proto/run.aln),
    faster than our own portable C on **3/3** compared workloads, on 4 distinct quiet cores `163,19,161,165`, 11 interleaved
    rounds, 6/6 SHA-256 digests matched): Argon2id 64 MiB **37.7 ms** `p=1` (**1.52x** our own portable C `57.2 ms`) / **14.5
    ms** `p=4` (**1.39x** our own portable C `20.1 ms`), Noise XX **473.0 ms** 1k HS (**1.10x** our own portable C `518.3 ms`) / **6.9 ms** 10
    MiB enc+dec, `age` 10 MiB **5.2 ms** enc / **5.0 ms** dec. The comparisons with C for the 10 MiB Noise and `age` rows were withdrawn because the C side was our own portable code without hand-written vector instructions, not a library; a corrected measurement follows.
- **Separate pinned head-to-head measurements (outside `bench/crypto/results.json` and `bench/crypto/tls_results.json`, SHA-256 bit-exact with OpenSSL 3.5.9):**
  - `AES-256-GCM-SIV` (16 KiB, RFC 8452): Alien `-O2` (16-block ZMM VAES + VPCLMULQDQ Montgomery POLYVAL) **7,743 MB/s** vs OpenSSL 3.5.9 342 MB/s (**22.6x faster**)
  - `SLH-DSA-SHA2-128f` (FIPS 205, pure `--caps none` + SHA-256 midstate): Keygen **2,674 ops/s** vs OpenSSL 1,416 (**1.89x**), Sign **100.6 ops/s** vs OpenSSL 60.3 (**1.67x**), Verify **1,793 ops/s** vs OpenSSL 968 (**1.85x**)
  - `SLH-DSA-SHAKE-128f` (FIPS 205, pure `--caps none` + 4-lane AVX2 Keccak): Keygen **677 ops/s** vs OpenSSL 489 (**1.38x**), Sign **25.6 ops/s** vs OpenSSL 20.9 (**1.22x**), Verify **433 ops/s** vs OpenSSL 343 (**1.26x**)
  - `SLH-DSA-SHA2-256f` (FIPS 205, pure `--caps none` + SHA-256 midstate): Keygen **661 ops/s** vs OpenSSL 362 (**1.83x**), Sign **21.8 ops/s** vs OpenSSL 16.2 (**1.35x**), Verify **919 ops/s** vs OpenSSL 613 (**1.50x**)
- **Zero-Copy C-ABI ([`bench/crypto/cabi_results.json`](../bench/crypto/cabi_results.json), pinned core 189,
  11 interleaved rounds vs OpenSSL 3.5.9 one-shot EVP, `<= 3.0%` cross-arm OpenSSL drift and bit-exact
  parity across all 48 sizes and algorithms; `--lib-tc=gs` AEAD `1.14x-2.79x`, `--lib-tc=r15` AEAD
  `1.16x-2.83x`, `46` faster `>= 1.02x` + `2` parity on `gs` and `45` faster + `3` parity on `r15`, `0`
  gaps, with machine-code `--ct-leaf` proof of zero `%gs:`/`r15` fast-path instructions and observed 16 B
  open median `117.17 ns` `gs` vs `116.05 ns` `r15`):**
  - `AES-128-GCM` (16 B to 16 KiB, 16 B AAD):
    - Seal: **1.21x-2.61x faster** (`122.5 ns` vs `319.2 ns` at 16 B; `15,983 MB/s` vs `13,254 MB/s` at 16 KiB)
    - Open: **1.26x-2.79x faster** (`117.2 ns` vs `326.4 ns` at 16 B; `16,863 MB/s` vs `13,346 MB/s` at 16 KiB)
  - `AES-256-GCM` (16 B to 16 KiB, 16 B AAD):
    - Seal: **1.14x-2.57x faster** (`126.7 ns` vs `325.2 ns` at 16 B; `1,231.3 ns` vs `1,409.0 ns` at 16 KiB)
    - Open: **1.29x-2.76x faster** (`121.3 ns` vs `334.3 ns` at 16 B; `1,109.2 ns` vs `1,430.6 ns` at 16 KiB)
  - `ChaCha20-Poly1305` (16 B to 16 KiB, 16 B AAD):
    - Seal: **1.47x-2.10x faster** (`329.8 ns` vs `692.4 ns` at 16 B; `3,453.7 ns` vs `5,072.5 ns` at 16 KiB)
    - Open: **1.29x-2.07x faster** (`323.5 ns` vs `653.5 ns` at 16 B; `4,006.3 ns` vs `5,150.9 ns` at 16 KiB)
  - `SHA-256` (16 B to 16 KiB): **1.05x-1.34x faster** at 16 B to 1 KiB (`69.9 ns` vs `78.1 ns` at 16 B; `98.5 ns` vs `131.9 ns` at 64 B), and SHA-NI hardware-floor parity at 8 KiB to 16 KiB (`11,412.9 ns` vs `11,459.9 ns`, where both hit the SHA-NI `sha256rnds2` dependency-chain floor measured by hardware counters in `bench/crypto/results.json`)
  - `HMAC-SHA256` (16 B to 16 KiB, 32 B key): **1.02x-2.34x faster** (`195.0 ns` vs `455.7 ns` at 16 B; `11,557.0 ns` vs `11,813.8 ns` at 16 KiB; note the OpenSSL baseline re-keys per call to match the one-shot C-ABI surface)

---

---

## 2. What Alien Crypto Does Well

### Strict Canonical RFC Enforcement

Alien's cryptographic primitives fail closed on non-canonical encodings, malformed inputs, and malleable signatures:

- **X25519 (RFC 7748):** Applies RFC 7748 scalar clamping, masks bit 255 on u-coordinate decode, and rejects all-zero low-order shared secrets in constant time (`lib/crypto.aln`).
- **Ed25519 (RFC 8032):** Enforces canonical `0 <= S < L`, canonical `y < p` decoding, rejection of non-zero sign bits when `x = 0`, and `[8]P = O` small-order torsion rejection on both `R` and `A`. Opaque `ed25519-expand-key` derives the public key internally from the seed, preventing double-public-key nonce reuse bugs.
- **ChaCha20 & AEAD (RFC 8439 / SP 800-38D / RFC 8452):** Enforces 32-bit block counter bounds, verifies 16-byte authentication tags in constant time before releasing plaintext (wiping one-pass hardware output buffers on mismatch), and provides nonce-misuse-resistant RFC 8452 `AES-256-GCM-SIV`.
- **Complete NIST Post-Quantum Triad (FIPS 202 / 203 / 204 / 205) & RFC 9180 HPKE:**
  - **SHA-3 & SHAKE (FIPS 202)** ([`lib/crypto_sha3.aln`](../lib/crypto_sha3.aln)): Constant-time Keccak-f[1600] builtins plus 4-lane AVX2 `bytes-keccak-xof4x`.
  - **ML-KEM-512, ML-KEM-768 & ML-KEM-1024 (FIPS 203)** ([`lib/crypto_mlkem.aln`](../lib/crypto_mlkem.aln), [`lib/crypto_mlkem_ntt.aln`](../lib/crypto_mlkem_ntt.aln)): Complete FIPS 203 triad (`k = 2, 3, 4`). Enforces FIPS 203 7.2 modulus checks (`coeff < 3329`), division-free Barrett `Compress_d`, constant-time FO implicit rejection, expanded keys (`mlkem{512,768,1024}-expand-{ek,dk}`), and TLS `X25519MLKEM768` (`0x11EC`).
  - **ML-DSA-44 / 65 / 87 (FIPS 204)** ([`lib/crypto_mldsa.aln`](../lib/crypto_mldsa.aln), [`lib/crypto_mldsa_ntt.aln`](../lib/crypto_mldsa_ntt.aln)): Hedged/deterministic signing with oblivious `O(n log n)` `ExpandS`/`SampleInBall` compaction, combined 4-bound rejection mask, AVX2 NTT/PQMul builtins, strict context-length (`<= 255`) and hint checks, and expanded keys (`mldsa-expand-{sk,pk}`).
  - **SLH-DSA (FIPS 205)** ([`lib/secret_mods/crypto_slhdsa.aln`](../lib/secret_mods/crypto_slhdsa.aln),
    [`lib/secret_mods/crypto_slhdsa_hash.aln`](../lib/secret_mods/crypto_slhdsa_hash.aln),
    [`lib/secret_mods/crypto_slhdsa_internal.aln`](../lib/secret_mods/crypto_slhdsa_internal.aln), opt-in
    [`lib/secret_mods/crypto_slhdsa_secret.aln`](../lib/secret_mods/crypto_slhdsa_secret.aln)): All 12 standardized `SHA2`/`SHAKE`
    `{128,192,256}{s,f}` sets, Pure + Pre-Hash `HashSLH-DSA`, 4-lane AVX2 Keccak (`PRF4`/`F4`/`H4`), 344/344
    OpenSSL 3.5.9 diff checks, 18 KATs, 20/20 CT-taint checks, and 20 Lean 4 proofs.
  - **HPKE + X-Wing (RFC 9180 / `0x647A`)** ([`lib/crypto_hpke.aln`](../lib/crypto_hpke.aln)): `DHKEM(X25519, HKDF-SHA256)` and `MLKEM768-X25519` across all 4 HPKE modes with AES-128-GCM, AES-256-GCM, and ChaCha20-Poly1305.
- **TLS 1.3 (RFC 8446) & QUIC v1 (RFC 9000/9001 subset):**
  - Supports `TLS_AES_128_GCM_SHA256`, `TLS_AES_256_GCM_SHA384`, and `TLS_CHACHA20_POLY1305_SHA256`, default `X25519MLKEM768` (`0x11EC`), ML-DSA-44/65/87 certificates (`0x0904`-`0x0906`), ALPN, mTLS, opt-in PSK session tickets, RFC 6125 mandatory SAN/IP validation (no CN fallback), single-owner socket epochs (`rt_acr_tcp_owner_cas`), conservative record budgets (`2^23` AES-GCM / `2^36` ChaCha20), and `SecretSlot` live traffic keys with abort/EOF wipes.
- **Strict Codecs (RFC 4648):** Hex, Base64, Base64url, and unpadded Base64url decoders reject odd lengths, invalid characters, bad padding, and non-canonical trailing bits.

### Branch-Free, Table-Free Masked Core Paths

- **X25519 & Ed25519:** Fixed 255-step Montgomery ladder (`fp-select`), masked fixed-base comb scans, one leaf for the whole ladder on x86-64 and AArch64 (`rt_x25519_ladder_hw`), hardware leaves for x86-64 (BMI2+ADX, AVX2) and AArch64 (base instruction set) (`rt_fe25519_{mul,sq,add,sub}_hw`, `rt_fe25519_ed_{dbl,add}_hw`, `rt_ecc_lookup_hw`), and CT fixed-limb `mod L` scalar reduction (`lib/crypto_scalar25519.aln`).
- **ECDSA P-256:** 64-table fixed-base comb with masked full-table scans, BMI2+ADX hardware leaves (`rt_p256_{dbl,madd}_hw`), Co-Z Straus verification, constant-time SafeGCD inversions, and fixed-limb Montgomery `mod p` / `mod n` arithmetic (`lib/secret_mods/crypto_p256.aln`).
- **Symmetric & MAC primitives:** Table-free Boyar-Peralta bitsliced AES (`lib/crypto_aes_ct.aln`), ARX ChaCha20, branch-free 5x26-bit Poly1305, Karatsuba GHASH, and full-length constant-time comparisons (`ct-eq`, `bytes-ct-eq`, `secret-slot-ct-eq`, `secret-ct-eq`).

### Misuse-Resistant by Construction (`crypto_safe`)

Most real-world AEAD and signature compromises are API misuse rather than broken math. [`lib/crypto_safe.aln`](../lib/crypto_safe.aln) (`--caps none --strict-types`) turns those mistakes into compile-time errors:

- **Nonce reuse is a compile-time uniqueness error:** `AeadStream` and `AeadOpenStream` are affine unique `!record` handles backed by `SecretSlot` and wiped on close/final. `aead-stream-seal!` consumes the handle and returns the advanced state; sealing twice with the same handle is rejected at compile time (even under `--no-typecheck`).
  - Nonces are derived internally (`IV XOR (0^3 || final || BE64(counter))`), never caller-supplied.
  - Keys and IVs are HKDF-derived per direction (`'client` vs `'server`) and caller context, preventing reflection.
  - Senders fail closed at per-key limits (`2^24` messages / `2^38` bytes for AES-256-GCM; `2^48` for ChaCha20-Poly1305); receivers verify before releasing plaintext and close on first tamper/replay/truncation.
- **Stateless nonce misuse is survivable:** `aes256-gcm-siv-seal` / `aes256-gcm-siv-open` implement RFC 8452 AES-256-GCM-SIV (backed by hardware `bytes-aes256-gcm-siv-{seal,open}` with pure bitsliced fallback). Repeated nonces reveal only `(aad, plaintext)` equality.
- **Key confusion is a compile-time type error:** Nominal key types (`Aead256Key`, `Aead256SlotKey`, `GcmSiv256Key`, `GcmSiv256SlotKey`, `Ed25519SignKey`/`VerifyKey`, `MlDsa65SignKey`/`VerifyKey`, `HybridKemSecretKey`/`PublicKey`) validate lengths and key well-formedness on construction, never export raw secret bytes, compare via `key-ct-eq`, and derive subkeys via domain-separated `derive-subkey`.

```lisp
(import crypto_safe :as cs)
(import result :as res)

;; Seal one message client -> server and open it on the server side.
(def main () -> str
  (match (cs/aead256-key "0123456789abcdef0123456789abcdef")
    ((res/Err e) e)
    ((res/Ok key)
     (let* (((tx cs/AeadStream) (cs/aead-stream-new key 'chacha20-poly1305 'client "transcript"))
            ((tx cs/AeadStream) (cs/aead-stream-seal! tx "hdr" "hello"))
            ((rx cs/AeadOpenStream) (cs/aead-open-stream-new key 'chacha20-poly1305 'server "transcript")))
       (match (cs/aead-stream-out tx)
         ((res/Err e) e)
         ((res/Ok ct)
          (let (((rx cs/AeadOpenStream) (cs/aead-stream-open! rx "hdr" ct)))
            (match (cs/aead-open-stream-out rx)
              ((res/Ok pt) pt)
              ((res/Err e) e)))))))))
```

<details>
<summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
import crypto_safe as cs;

import result as res;

/// Seal one message client -> server and open it on the server side.
pub fn main() -> str {
  match cs::aead256_key("0123456789abcdef0123456789abcdef") {
    res::err(e) => e,
    res::ok(key) =>
      {
        let tx: cs::aeadstream =
          cs::aead_stream_new(
            key,
            'chacha20_poly1305,
            'client,
            "transcript"
          );
        let tx: cs::aeadstream = `cs/aead-stream-seal!`(tx, "hdr", "hello");
        let rx: cs::aeadopenstream =
          cs::aead_open_stream_new(
            key,
            'chacha20_poly1305,
            'server,
            "transcript"
          );
        match cs::aead_stream_out(tx) {
          res::err(e) => e,
          res::ok(ct) =>
            let_par {
              rx: cs::aeadopenstream = `cs/aead-stream-open!`(rx, "hdr", ct)
            } {
              match cs::aead_open_stream_out(rx) {
                res::ok(pt) => pt,
                res::err(e) => e,
              }
            },
        }
      },
  }
}
```

</details>

```lisp
(import crypto_safe :as cs)
(import result :as res)

;; Stateless at-rest encryption: a repeated nonce cannot leak the key stream.
(def main () -> str
  (match (cs/gcm-siv256-key "0123456789abcdef0123456789abcdef")
    ((res/Err e) e)
    ((res/Ok key)
     (match (cs/aes256-gcm-siv-seal key "fixed-nonce!" "file.txt" "attack at dawn")
       ((res/Err e) e)
       ((res/Ok ct)
        (match (cs/aes256-gcm-siv-open key "fixed-nonce!" "file.txt" ct)
          ((res/Ok pt) pt)
          ((res/Err e) e)))))))
```

<details>
<summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
import crypto_safe as cs;

import result as res;

/// Stateless at-rest encryption: a repeated nonce cannot leak the key stream.
pub fn main() -> str {
  match cs::gcm_siv256_key("0123456789abcdef0123456789abcdef") {
    res::err(e) => e,
    res::ok(key) =>
      match
        cs::aes256_gcm_siv_seal(
          key,
          "fixed-nonce!",
          "file.txt",
          "attack at dawn"
        )
      {
        res::err(e) => e,
        res::ok(ct) =>
          match cs::aes256_gcm_siv_open(key, "fixed-nonce!", "file.txt", ct) {
            res::ok(pt) => pt,
            res::err(e) => e,
          },
      },
  }
}
```

</details>

Run either with `build/alien --strict-types --caps none --lib-dir lib --file <file> --run main`. Verified by [`tests/crypto/crypto_safe_test.aln`](../tests/crypto/crypto_safe_test.aln), [`tests/crypto/crypto_safe_static_test.aln`](../tests/crypto/crypto_safe_static_test.aln) (12 compile-time misuse rejections + CT audit), and [`tests/crypto/openssl_diff/diff_gcm_siv_openssl.aln`](../tests/crypto/openssl_diff/diff_gcm_siv_openssl.aln) (840 OpenSSL 3.5.9 checks).

### Formal Verification, Differential Fuzzing & CT-Taint Suite (Shipped on `main`)

Alien's cryptography assurance is continuously enforced by [`make verify-crypto`](#6-the-make-verify-crypto-gate):

- **Lean 4.36.0 kernel-checked proofs ([`AlienPrelude.lean`](../bench/verify/AlienPrelude.lean) + [`AlienTypedPrelude.lean`](../bench/verify/AlienTypedPrelude.lean) + `34` crypto files = `36` files / `1,732` public theorems, including `1,286` crypto public / `1,808` total):** All pass `run_verify.aln --verify-acr-file` with `0 sorry`, `0 axiom`, `0 opaque`, `0 native_decide`, `Init`/`Std` only, `-DwarningAsError=true`, and 100% `#print axioms` auditing. See the [proof inventory](designs/crypto/crypto-audit-scope.md#4-lean-4-proof-inventory-extraction-vs-reference-model) for exact per-file details:
  - **15 proof files over 14 zero-drift `alien-lean` extractions:**
    [`Field25519ExtractedProof.lean`](../bench/verify/crypto/Field25519ExtractedProof.lean) (72),
    [`Scalar25519ExtractedProof.lean`](../bench/verify/crypto/Scalar25519ExtractedProof.lean) (23),
    [`P256ExtractedProof.lean`](../bench/verify/crypto/P256ExtractedProof.lean) (70 incl. SafeGCD
    `divsteps_26_invariants`),
    [`MlKemNttExtractedProof.lean`](../bench/verify/crypto/MlKemNttExtractedProof.lean) (57),
    [`MlDsaNttExtractedProof.lean`](../bench/verify/crypto/MlDsaNttExtractedProof.lean) (92, incl. canonical FIPS 204 hint decoding),
    [`AesCtExtractedProof.lean`](../bench/verify/crypto/AesCtExtractedProof.lean) (67),
    [`Poly1305ExtractedProof.lean`](../bench/verify/crypto/Poly1305ExtractedProof.lean) (37),
    [`ChaChaGhashExtractedProof.lean`](../bench/verify/crypto/ChaChaGhashExtractedProof.lean) (55),
    [`TlsQuicKeyScheduleExtractedProof.lean`](../bench/verify/crypto/TlsQuicKeyScheduleExtractedProof.lean)
    (33), [`TlsQuicHelpersExtractedProof.lean`](../bench/verify/crypto/TlsQuicHelpersExtractedProof.lean)
    (13, byte comparison, big-endian codecs and QUIC preference word), [`QuicKeyUpdateExtractedProof.lean`](../bench/verify/crypto/QuicKeyUpdateExtractedProof.lean)
    (4, RFC 9001 s6.2 `sku-can-initiate-phase-ok`), [`TlsSansIoExtractedProof.lean`](../bench/verify/crypto/TlsSansIoExtractedProof.lean) (32),
    [`NoiseExtractedProof.lean`](../bench/verify/crypto/NoiseExtractedProof.lean) (28),
    [`SlhDsaExtractedProof.lean`](../bench/verify/crypto/SlhDsaExtractedProof.lean) (11, FIPS 205, 11/11 live-mutant-bound), and
    [`Asn1DerExtractedProof.lean`](../bench/verify/crypto/Asn1DerExtractedProof.lean) (9, live `lib/asn1.aln` DER INTEGER canonical uniqueness & BIT STRING pad checks).
  - **5 reference-model proof files (imported by extracted proofs; 0 uncoupled crypto debt files):**
    [`Field25519Proofs.lean`](../bench/verify/crypto/Field25519Proofs.lean) (132),
    [`Ed25519Proofs.lean`](../bench/verify/crypto/Ed25519Proofs.lean) (71),
    [`Poly1305Proofs.lean`](../bench/verify/crypto/Poly1305Proofs.lean) (75),
    [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean) (196), and
    [`MlKemProofs.lean`](../bench/verify/crypto/MlKemProofs.lean) (123).
- **89,245+ live OpenSSL 3.5.9 / reference-oracle differential checks (`0 mismatches`):**
  - Classical + runtime AEAD (`diff_openssl_fuzz.aln`, 41,484), SHA-3 / ML-KEM-512/768/1024 / hybrids
    (`diff_pqc_openssl.aln`, 42,608), ML-DSA (`diff_mldsa_openssl.aln`, 1,080), **FIPS 205 SLH-DSA**
    (`diff_slhdsa_openssl.aln`, 344/344 across all 12 sets), **Post-Quantum Hybrid Noise**
    (`diff_noise_pq_openssl.aln`, 864 parity checks across all 36 Alien-defined hybrid suites incl.
    bidirectional rekey), **CT AES-256-CBC + PKCS#7 & O(1)-Live-State Streaming SHA-256/HMAC/CBC**
    (`diff_crypto_stream_openssl.aln`, 720 checks across 60 trials x HW/SW modes with HMAC keys `0..200 B`),
    **Signal XEdDSA (XEd25519) & BLAKE3** (`diff_crypto_xeddsa_blake3.aln`, 724 checks: 60 XEdDSA trials
    verified against live OpenSSL 3.5.9 `X25519` + `Ed25519` across both sign bits + 4 sparse
    `268,435,329 B` oversized-message O(1) bounds checks paired with a genuine valid signature + 60 BLAKE3
    trials `0..16,500 B` verified against an official-vector-anchored top-down recursive Merkle-tree spec
    oracle including keyed XOF, 32 B/48 B `derive_key` with `> 2 KiB` contexts, and high-offset seeks up to
    `2^60 - 1`), JWKS/JWS (`diff_webauth_jwks_openssl.aln`, 96), HPKE/X-Wing (`diff_hpke_xwing.aln`, 485),
    and RFC 8452 AES-256-GCM-SIV (`diff_gcm_siv_openssl.aln`, 840).
  - Additional live OpenSSL checks: 1,289-length HW AEAD v2 sweep ([`hw_aead_v2_driver.aln`](../tests/crypto/hw_aead_v2_driver.aln)), ML-DSA X.509 interop ([`pqc_x509_ssh_test.aln`](../tests/crypto/pqc/pqc_x509_ssh_test.aln)), **7/7** live OpenSSL 3.5.9 `libssl` TLS 1.3 sans-I/O interop cases ([`tls_sansio_openssl_test.aln`](../tests/crypto/tls_sansio_openssl_test.aln)), and live OpenSSL TLS 1.3 / QUIC handshakes.
- **Two-level CT-taint verifier (`alien-ir-verify --ct-check`):** reads
  [compiler dumps, not the shipped bytes](#constant-time-taint-verification---ct-check). **4,232** checks in
  [`tests/crypto/constant_time/ct_taint_test.aln`](../tests/crypto/constant_time/ct_taint_test.aln) (a suite total that
  also counts hand-written dumps and command-line checks; including end-to-end
  [`lib/secret_mods/crypto_xeddsa.aln`](../lib/secret_mods/crypto_xeddsa.aln) `xeddsa-sign` with secret key/message/nonce and
  [`lib/secret_mods/crypto_blake3.aln`](../lib/secret_mods/crypto_blake3.aln) `blake3-keyed`, `blake3-keyed-xof` [48 B + 131 B],
  `blake3-derive-key` [32 B + 48 B + 131 B], and `blake3-keyed-verify`, extracted
  `pkcs7-scan-ct`/`pkcs7-pad-len-ct`/`ct-slice`/`ct-cat-slice` from
  [`lib/secret_mods/crypto_stream.aln`](../lib/secret_mods/crypto_stream.aln), `bytes-sha256-compress`,
  `bytes-aes256-cbc-{encrypt,decrypt}`, Noise rev 34 AESGCM & chained DH+ML-KEM SHA-256 HKDF+AESGCM
  composition probes, QUIC sans-I/O, SHA-512/SHA-384, variable-shift taint, cross-label GPR and stack-slot
  equality tracking, `secret-slot-aead-{seal,open}-into` / `secret-slot-quic-1rtt-{seal,open}-into` /
  `bytes-aes256-gcm-siv` / `bytes-modexp-ct` / `bytes-chacha20-{block,xor}` /
  `bytes-aes128-ccm-star-{seal,open}` / keyed HMAC summaries, and all 40 borrowed-buffer `rt_zc_*` /
  `rt_w1d_aead_tag_eq` / `rt_zc_zero_bytes` runtime kernels plus boxed `rt_ffi_zc_*` wrappers under
  `--ct-rt`, zero pinned findings) plus **20/20** SLH-DSA checks in
  [`tests/crypto/constant_time/slhdsa_ct_taint_test.aln`](../tests/crypto/constant_time/slhdsa_ct_taint_test.aln) across x86-64 and
  AArch64 at `-O1` and `-O2`.
- **Machine-code leaf auditor (`alien-ir-verify --ct-leaf`):** reads the machine code of named functions.
  **1,423** suite checks in
  [`tests/crypto/constant_time/ct_leaf_audit_test.aln`](../tests/crypto/constant_time/ct_leaf_audit_test.aln) (`1,084` real `-g`
  ELF/object/negative checks + `1` JIT ECC fuel check covering every x86-64 and AArch64 hardware crypto leaf
  including `rt_aead_aes256_cbc_hw`, all C-ABI zero-copy entry/fast/slow shims
  `alien_*`/`xa_lf_fast_alien_*`/`xa_lf_slow_alien_*`, and AArch64 outlined/TC trampoline helpers across
  `--lib-tc=gs`, `--lib-tc=r15`, and `aarch64-linux`, plus `338` synthetic `--ct-leaf-hex` regressions),
  complemented by 123/123 leaf-audit unit tests in `alien-ir-verify --selftest`.
- **Execution traces ([`ct_trace_test.aln`](../tests/crypto/constant_time/ct_trace_test.aln)):** runs the
  AArch64 machine code of 31 named library operations under `qemu-aarch64`:
  - **Executed blocks (`93` checks):** Each operation runs on five variants, and must execute the same blocks for
    all of them at `-O2`, at `-O2` without hardware leaves, and at `-Os`. One PEM operation (`pem-tail`) varies only
    the public length after the key.
  - **Addresses and divides (`9` checks):** Nine operations must also use the same load and store addresses and
    divide operands for two secrets at `-O2`.
  - **ML-KEM decapsulation** runs as a whole, with its re-encryption and implicit rejection.
  - **ML-DSA-44 signing** is compared only up to the last block of `crypto_mldsa/hints` in the run that gets there first.
    The accept decision and packing after it, and later attempts of the longer run, are not compared. The runs
    differ in message and randomness, not in the key.
  - The suite total of `110` adds two decoder runs with a lowered output limit, one sanity check of the
    guest, four controls that must be caught, and one check that a damaged trace stops the comparison.
  - A pass is evidence for the secrets that ran, not a proof.
- **Zero-residue `SecretSlot` verification:** [`tests/crypto/secret_slot_residue_test.aln`](../tests/crypto/secret_slot_residue_test.aln) scans live `/proc/self/mem` to confirm zero traffic-key residue on the GC heap and scrubbed slots after wipe.
- **Hostile CVE fuzzing & repo footgun linting:**
  [`tests/crypto/adversarial_cve_suite.aln`](../tests/crypto/adversarial_cve_suite.aln) (444 CVE checks +
  3,600 fuzz mutations: 1,600 asserted + 2,000 crash-only),
  [`tests/crypto/crypto_footgun_audit.aln`](../tests/crypto/crypto_footgun_audit.aln)
  (18 rules / 301 v2 self-test cases, 39 `--caps none` modules + Web Live import-size budget `62,920 <= 819,200 B`),
  [`tests/crypto/zc_runtime_test.aln`](../tests/crypto/zc_runtime_test.aln) (`nm` dead-stripping proof of
  zero `rt_zc_*` / `rt_aead_*` symbols in x86-64 and AArch64 hello-world ELFs), AArch64 SIMD parity
  ([`a64_simd_crypto_test.aln`](../tests/crypto/a64_simd_crypto_test.aln)), Wasm32 parity
  ([`wasm32_crypto_test.aln`](../tests/crypto/wasm32_crypto_test.aln), 26 transcript pins incl.
  SLH-DSA-SHA2-128s, Argon2id/Argon2i with PHC, Bech32/Bech32m, and X.509 CRL + minimal probe and
  full-driver tree-shaking budgets), Wycheproof/ACVP-style suites, and `dudect` timing harnesses.

---

## 3. Primitive-by-Primitive Assurance Matrix

Each entry reflects the live state of the repository, distinguishing constant-time paths from public-input verifiers:

- **SHA-256 / HMAC-SHA256 / keyed HMAC-SHA256:**
  - **Standard:** FIPS 180-4 / RFC 2104 / RFC 4231
  - **Modules:** `sha256`, `hmac-sha256` ([`src/air/rt/xa_air_rt_w1_data_str.aln`](../src/air/rt/xa_air_rt_w1_data_str.aln)), `bytes-hmac-sha256-{init,mac}` ([`src/air/rt/xa_air_rt_w1_data_hmac.aln`](../src/air/rt/xa_air_rt_w1_data_hmac.aln)), [`lib/crypto.aln`](../lib/crypto.aln), [`lib/crypto_hash.aln`](../lib/crypto_hash.aln)
  - **CT & Verification:** Data-independent compression (x86-64 SHA-NI + ARMv8 SHA-2 `--ct-leaf` audited + scalar fallback); pair with `ct-eq` / `bytes-ct-eq`; OpenSSL diff + HW parity tests.
- **SHA-512 / SHA-384 / HMAC-SHA512:**
  - **Standard:** FIPS 180-4 / RFC 4231
  - **Modules:** `bytes-sha512` / `bytes-sha384` ([`src/air/rt/xa_air_rt_w1_data_aead.aln`](../src/air/rt/xa_air_rt_w1_data_aead.aln), [`src/comp/xa_comp_aead_simd_x64.aln`](../src/comp/xa_comp_aead_simd_x64.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`src/comp/xa_comp_aead_a64.aln`](../src/comp/xa_comp_aead_a64.aln)), [`lib/crypto.aln`](../lib/crypto.aln)
  - **CT & Verification:** 4-word AVX-512VL leaf (`rt_sha512_blocks_avx512`), BMI2+AVX fallback, ARMv8.2 SHA512H, and portable fallback (`ALIEN_NO_HW_SHA=1`); `--ct-leaf` audited; 4,101-length HW/portable parity + OpenSSL diff.
- **SHA-3 / SHAKE (FIPS 202):**
  - **Modules:** [`lib/crypto_sha3.aln`](../lib/crypto_sha3.aln), Keccak 1x/4x builtins ([`src/air/rt/xa_air_rt_w1_data_aead.aln`](../src/air/rt/xa_air_rt_w1_data_aead.aln))
  - **CT & Verification:** Branch-free Keccak-f[1600] + 4-lane AVX2 `bytes-keccak-xof4x` (`--ct-leaf` audited); 42,608-check SHA-3 / ML-KEM / hybrids differential suite (42,074 SHA-3/SHAKE checks incl. every rate boundary).
- **BLAKE2b / Argon2d,i,id / Bech32(m):**
  - **Standard:** RFC 7693 / RFC 9106 / BIP-173,350
  - **Modules:** `bytes-blake2b` ([`src/air/rt/xa_air_rt_w1_data_blake2b.aln`](../src/air/rt/xa_air_rt_w1_data_blake2b.aln)), [`lib/argon2.aln`](../lib/argon2.aln), [`lib/bech32.aln`](../lib/bech32.aln)
  - **CT & Verification:** Native CT 64-bit BLAKE2b with scrubbed scratch; Argon2i/Argon2id pass-0 data-independent indexing (Argon2d data-dependent by spec); uniform CT Bech32 scanning; 8,000+ hostile fuzz tests.
- **SHA-1 / HMAC-SHA1 *(legacy/compat only)*:**
  - **Standard:** FIPS 180-4 / RFC 2104 / RFC 9155
  - **Modules:** `bytes-sha1` / `bytes-hmac-sha1` ([`src/air/rt/xa_air_rt_w1_data_sha1.aln`](../src/air/rt/xa_air_rt_w1_data_sha1.aln)), [`lib/crypto_hash.aln`](../lib/crypto_hash.aln)
  - **CT & Verification:** x86-64 SHA-NI + AArch64 ARMv8 SHA-1 leaves (`--ct-leaf` audited) + scalar fallback. Collision-broken; use only for legacy protocols (Git/WebSocket/TOTP).
- **HKDF-SHA256 / PBKDF2-HMAC-SHA256 / `bytes-modexp-ct` / `bytes-modexp-ct-x2`:**
  - **Standard:** RFC 5869 / RFC 8018 / CT Montgomery modexp (1x and dual-CRT 2x)
  - **Modules:** [`lib/crypto.aln`](../lib/crypto.aln), [`src/air/rt/xa_air_rt_w1_data_modexp.aln`](../src/air/rt/xa_air_rt_w1_data_modexp.aln), [`src/comp/xa_comp_modexp_x64.aln`](../src/comp/xa_comp_modexp_x64.aln)
  - **CT & Verification:**
    - Constant-time for fixed lengths: 5-bit fixed windows (`32` entries; 4-bit for short exponents), divide-free 64-bit-per-step `R mod N` setup (zero `div` instructions), masked linear ZMM/AVX2 table gather, and full `12,864 B` scratch + `15 KiB` dead-frame `store-rel + fence` wipe.
    - 3-tier x86-64 dispatch (`--ct-leaf` audited across all 7 arithmetic/gather modexp leaves): AVX-512 IFMA52 (1x 20x52, 1x 40x52, lockstep 2x 20x52 CRT), BMI2+ADX+AVX2, and portable SW.
    - Pinned 7-round Genoa benchmark vs OpenSSL 3.5.9 ([`run_modexp.aln`](../bench/crypto/run_modexp.aln), [`modexp_results.json`](../bench/crypto/modexp_results.json), pinned core 168, 4/4 SHA-256 bit-exact): `1x 1024-bit` `213.6 us` (`1.43x` / `1.43x`), `2x 1024-bit` RSA-2048 CRT `244.2 us` (`1.12x` / `1.10x`), `1x 2048-bit` `806.2 us` (`2.68x` / `2.70x`), `2x 2048-bit` RSA-4096 CRT `1,618.9 us` (`1.09x` / `1.06x` vs fresh / precomp `BN_MONT_CTX`).
- **ChaCha20 & ChaCha20-Poly1305 (RFC 8439):**
  - **Modules:** [`lib/crypto.aln`](../lib/crypto.aln), [`src/comp/xa_comp_aead_simd_x64.aln`](../src/comp/xa_comp_aead_simd_x64.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`src/comp/xa_comp_aead_a64.aln`](../src/comp/xa_comp_aead_a64.aln)
  - **CT & Verification:** 16-block ZMM ChaCha20 + 8-way ZMM Poly1305 (`rt_aead_chacha20_avx512`), AVX2, NEON, and portable paths; `--ct-leaf` + `--ct-check` audited; Lean 4 extracted `Poly1305ExtractedProof` (37) + `ChaChaGhashExtractedProof` (55) + reference models.
- **AES-128/256 Bitsliced & AES-128/256-GCM (FIPS 197 / SP 800-38D):**
  - **Modules:** [`lib/crypto_aes_ct.aln`](../lib/crypto_aes_ct.aln), [`src/air/rt/xa_air_rt_w1_data_aead.aln`](../src/air/rt/xa_air_rt_w1_data_aead.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`src/comp/xa_comp_aead_a64.aln`](../src/comp/xa_comp_aead_a64.aln)
  - **CT & Verification:** Table-free Boyar-Peralta bitsliced AES (`AesCtExtractedProof`, 67 thms, `--ct-check` audited); VAES+VPCLMULQDQ, AES-NI+PCLMULQDQ, AArch64 AESE+PMULL leaves (`--ct-leaf` audited) with one-pass wipe on tag mismatch and arbitrary-IV `-iv` builtins.
- **AES-256-GCM-SIV & `crypto_safe` Streams (RFC 8452):**
  - **Modules:** [`src/air/rt/xa_air_rt_w1_data_siv.aln`](../src/air/rt/xa_air_rt_w1_data_siv.aln), [`src/comp/xa_comp_aead_simd_x64.aln`](../src/comp/xa_comp_aead_simd_x64.aln), [`lib/crypto_safe.aln`](../lib/crypto_safe.aln)
  - **CT & Verification:** 16-block ZMM VAES + VPCLMULQDQ Montgomery POLYVAL leaf (`rt_aead_aes256_gcm_siv_hw`, `--ct-leaf` audited) + CT pure fallback (`--ct-check` audited); `SecretSlot`-backed affine streams; 840 OpenSSL diff checks + 12 compile-time misuse rejections.
- **BLAKE3 (Official Specification 2021-11-02):**
  - **Modules:** [`lib/secret_mods/crypto_blake3.aln`](../lib/secret_mods/crypto_blake3.aln) (pure `--caps none --strict-types`, imports only `result` and `ct`, zero `src/` changes)
  - **CT & Verification:** ARX-only 7-round compression; one-shot hash, 32-byte keyed MAC (`blake3-keyed`,
    `blake3-keyed-xof`, `blake3-keyed-verify`), `derive_key` KDF, arbitrary XOF + random-access seek
    (`0 <= offset <= 2^60 - 1`, single-call `outlen <= 256 MiB` requiring `~2 * outlen` live heap;
    stream bounded slices via `blake3-root-output` + `blake3-output-read` on constrained Wasm32 heaps, as
    exceeding host/Wasm memory traps OOM), and O(1)-live-state streaming (`PEAK_LIVE = 33,944 B <= 64 KiB`
    on 4 MiB, x86-64 `-O2`) with amortized O(1) persistent cons-list CV stack and non-printable
    `(i64-vec 16)` block buffer (`str`/`format-sexp` redact buffered key material and CVs). `--ct-check`
    Level A + Level B PASS on x86-64 and AArch64 (`-O1`/`-O2`) for `blake3-keyed`, `blake3-keyed-xof` (48
    B + 131 B), `blake3-derive-key` (32 B + 48 B + 131 B), and `blake3-keyed-verify` (message/output lengths
    are public; streaming `Blake3State`/`Blake3Output` paths are listed in Section 4 under Known
    Side-Channel Gaps). Verified by 120 unit/official-131B-KAT/streaming/seek/redaction checks
    (`crypto_blake3_test.aln`), 420 top-down recursive Merkle-tree differential checks
    (`diff_crypto_xeddsa_blake3.aln`), AArch64 QEMU, and Wasm32 parity.
- **X25519, Ed25519 & Signal XEdDSA / XEd25519 (RFC 7748 / RFC 8032 / XEdDSA rev. 2016-10-20):**
  - **Modules:** [`lib/crypto.aln`](../lib/crypto.aln), [`lib/secret_mods/crypto_xeddsa.aln`](../lib/secret_mods/crypto_xeddsa.aln), [`lib/crypto_field25519.aln`](../lib/crypto_field25519.aln), [`lib/crypto_scalar25519.aln`](../lib/crypto_scalar25519.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln)
  - **CT & Verification:** Masked ladder & comb + BMI2/ADX hardware leaves (`rt_fe25519_ed_{dbl,add}_hw`,
    `rt_ecc_lookup_hw`, `--ct-leaf` audited); branch-free XEdDSA `calculate_key_pair` sign-bit negation (RFC
    7748 clamping, mandatory fresh secret 64-byte random `nonce64`, `268,435,328 B` API message ceiling
    returning `Err`/`false` in O(1); peak heap `~2-3 * len(msg)` for contiguous SHA-512 transcript
    materialization, so constrained targets such as default `wasm32-web` can hit a runtime OOM trap well
    below `268,435,328 B` and callers should bound untrusted inputs or sign a fixed-size domain-separated
    pre-hash) and end-to-end `xeddsa-sign` (secret `priv32`, `msg`, `nonce64`) `--ct-check` Level A + Level
    B PASS on x86-64 and AArch64 (`-O1`/`-O2`; closure-backed `XEd25519SignKey` / `xed25519-sign` is listed
    in Section 4 under Known Side-Channel Gaps); Lean 4 `Field25519ExtractedProof` (72) +
    `Scalar25519ExtractedProof` (23) + reference models; 33 unit/KAT/adversarial checks
    (`crypto_xeddsa_test.aln`), 304 live OpenSSL 3.5.9 `X25519` + `Ed25519` and `268,435,329 B`
    oversized-message differential checks (`diff_crypto_xeddsa_blake3.aln`), birational Montgomery<->Edwards
    canonical checks (`u < p - 1`, strict `s < L`, cofactorless non-torsion `A`/`R`), opaque typed keys,
    AArch64 QEMU, and Wasm32 parity. Public verify is vartime.
- **ECDSA & ECDH P-256 / P-384 + Wireless Crypto Suite (`C-WL1..C-WL6`):**
  - **Modules:** [`lib/secret_mods/crypto_p256.aln`](../lib/secret_mods/crypto_p256.aln), [`lib/crypto_wl.aln`](../lib/crypto_wl.aln), [`lib/secret_mods/crypto_wl_ecc.aln`](../lib/secret_mods/crypto_wl_ecc.aln), [`lib/pki_mods/x509_crypto.aln`](../lib/pki_mods/x509_crypto.aln), [`lib/acr_tls_mods/acr_tls_crypto.aln`](../lib/acr_tls_mods/acr_tls_crypto.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln)
  - **CT & Verification:** Constant-time P-256 signing/keygen (64-table masked comb) and variable-base ECDH
    (5-bit odd-signed affine window, `T_lo` BMI2+ADX `rt_p256_{dbl,madd}_hw`, native x86-64 half-delta
    59-bit `safegcd` inversion in `rt_p256_mont_sq_hw(n=0)` verified against Fermat `a^(p-2) mod p` KATs and
    `--ct-leaf` audited), constant-time `bytes-hmac-sha384-{init,mac}` and
    `bytes-aes128-ccm-star-{seal,open}` builtins (`64/64` `crypto_wl` + `52/52` `crypto_wl_ecc` dual-ISA
    `--ct-check-all` PASS, faster on **6/6** vs OpenSSL 3.5.9 and on **2/2** (SAE) vs our own code on OpenSSL's big-number functions in
    [`bench/alien_os/results/aliennet_wl_crypto_results.json`](../bench/alien_os/results/aliennet_wl_crypto_results.json));
    Co-Z Straus vartime verify on public inputs; Lean 4 `P256ExtractedProof` (70 thms covering pure-Alien
    `lib/secret_mods/crypto_p256.aln` including SafeGCD `divsteps_26_invariants`).
- **ML-KEM-512/768/1024 (FIPS 203) & ML-DSA-44/65/87 (FIPS 204):**
  - **Modules:** [`lib/crypto_mlkem*.aln`](../lib/crypto_mlkem.aln), [`lib/crypto_mldsa*.aln`](../lib/crypto_mldsa.aln)
  - **CT & Verification:** NTT/PQMul (`k = 1..4` via AVX2/NEON `i64-vec-pqmul`; the AVX2 leaves branch on an [input range test](#3-known-side-channel-gaps-explicitly-tracked--actively-being-closed), which ML-KEM and ML-DSA inputs pass for generated or checked keys), Barrett `Compress_d`, FO implicit rejection, oblivious `ExpandS`/`SampleInBall`, combined reject mask (`--ct-check` + `--ct-leaf` audited across `k = 2, 3`); Lean 4 extracted NTT round-trips + 42,608-check SHA-3 / ML-KEM-512/768/1024 / hybrids driver (`diff_pqc_openssl.aln`) + 1,080 ML-DSA checks (945 OpenSSL).
- **SLH-DSA (FIPS 205, all 12 SHA2/SHAKE `{128,192,256}{s,f}` sets):**
  - **Modules:** [`lib/secret_mods/crypto_slhdsa.aln`](../lib/secret_mods/crypto_slhdsa.aln), [`lib/secret_mods/crypto_slhdsa_hash.aln`](../lib/secret_mods/crypto_slhdsa_hash.aln), [`lib/secret_mods/crypto_slhdsa_internal.aln`](../lib/secret_mods/crypto_slhdsa_internal.aln), opt-in [`lib/secret_mods/crypto_slhdsa_secret.aln`](../lib/secret_mods/crypto_slhdsa_secret.aln)
  - **CT & Verification:** Pure + Pre-Hash `HashSLH-DSA`, 4-lane AVX2 Keccak (`PRF4`/`F4`/`H4`), 344/344 bit-exact OpenSSL 3.5.9 diff checks, 18 offline KATs, 20/20 CT-taint checks across x86-64 & AArch64, and 11 live-mutant-bound extracted Lean 4 proofs ([`SlhDsaExtractedProof.lean`](../bench/verify/crypto/SlhDsaExtractedProof.lean)).
- **HPKE + X-Wing (`0x647A`), Noise + Alien-defined Post-Quantum Hybrid Noise (`XX`/`IK`/`NK` over `25519+MLKEM{512,768,1024}`), `age`, X.509 / ML-DSA X.509, JWT/JWKS, RSA Verify:**
  - **Modules:** [`lib/crypto_hpke.aln`](../lib/crypto_hpke.aln), [`lib/secret_mods/noise.aln`](../lib/secret_mods/noise.aln), [`lib/secret_mods/noise_pq.aln`](../lib/secret_mods/noise_pq.aln), [`lib/age.aln`](../lib/age.aln), [`lib/pki_mods/x509*.aln`](../lib/pki_mods/x509.aln), [`lib/secret_mods/webauth*.aln`](../lib/secret_mods/webauth.aln)
  - **CT & Verification:** `--caps none` isolation (`0 B` classical Noise bloat), FIPS 203 Section 7.2/7.3
    key validation + X25519 pubkey/all-zero-product validation + `SecretSlot` transport (post-`ekem` flights
    and completed transport keys have PQ confidentiality/forward secrecy; `XX` flight 0 is cleartext and
    `IK`/`NK` flight 0 uses responder static `es`+`skem` without forward secrecy; `IK`/`NK` add PQ responder
    auth via `skem`; `XX` and `IK` initiator auth are X25519-only), canonical DER/PEM/JWKS checks,
    Bleichenbacher-safe RSA public verify, OpenSSL-backed reference parity (`864` PQ Noise checks across all
    36 suites) + hostile CVE fuzz suites.
- **TLS 1.3, gRPC-TLS & QUIC v1:**
  - **Modules:** [`lib/acr_tls_mods/acr_tls*.aln`](../lib/acr_tls_mods/acr_tls.aln), [`lib/acr_tls_mods/acr_grpc_tls.aln`](../lib/acr_tls_mods/acr_grpc_tls.aln), [`lib/acr_tls_mods/acr_quic*.aln`](../lib/acr_tls_mods/acr_quic.aln)
  - **CT & Verification:** Default `X25519MLKEM768`, ML-DSA certs, single-owner epochs, `SecretSlot` live traffic keys with abort/EOF wipes, Lean 4 `TlsQuicKeyScheduleExtractedProof` (33) + `TlsQuicHelpersExtractedProof` (13) + `QuicKeyUpdateExtractedProof` (4) + `TlsSansIoExtractedProof` (32) + `Asn1DerExtractedProof` (9), live OpenSSL interop on x86-64 & AArch64.
- **OS CSPRNG, `SecretSlot` & `SecretBuf`:**
  - **Modules:** `sys-random-bytes` ([`src/xa_air_rt_w1_sys.aln`](../src/xa_air_rt_w1_sys.aln)), `secret-slot-*` builtins ([`src/air/rt/xa_air_rt_w1_data_siv.aln`](../src/air/rt/xa_air_rt_w1_data_siv.aln) and [`src/air/rt/xa_air_rt_w1_data_hmac.aln`](../src/air/rt/xa_air_rt_w1_data_hmac.aln)), [`lib/secret_mods/crypto_secret.aln`](../lib/secret_mods/crypto_secret.aln)
  - **CT & Verification:** Native `getrandom`/`arc4random_buf`/`BCryptGenRandom` with zero userspace pool; non-moving `MADV_DONTDUMP` + `MADV_WIPEONFORK` storage with DSE-immune `store-rel + fence` wipes; live `/proc/self/mem` zero-residue test (`secret_slot_residue_test.aln`).

---

## 4. Important Security Disclaimers & Current Limitations

Please read these disclaimers carefully before using Alien's built-in cryptography in security-critical deployments:

### 1. No Independent External Cryptographic Audit Yet

The scoping package prepared for an independent firm is [`crypto-audit-scope.md`](designs/crypto/crypto-audit-scope.md); no external audit has been performed or commissioned yet. Alien's cryptography stack undergoes Lean 4 formal verification, OpenSSL 3.5.9 differential fuzzing, two-level CT-taint checking, machine-code leaf auditing, and multi-model adversarial review, but internal verification does **not** replace an independent third-party cryptographic audit.

### 2. Not FIPS 140-3 or Common Criteria Validated

Alien's built-in primitives are **not** FIPS 140-3, FIPS 140-2, or Common Criteria validated. Do not claim regulatory FIPS compliance using Alien's built-in cryptography.

### 3. Known Side-Channel Gaps (Explicitly Tracked & Actively Being Closed)

- **Hand-emitted assembly leaves and C-ABI shims sit outside MIR CT-taint:** Machine-code leaves in
  `src/xa_comp_aead_{x64,simd_x64,a64}.aln`, `src/comp/xa_comp_modexp_x64.aln` (plus
  `xa-rt-aead-aes256-cbc-onto` in [`src/be/x64/xa_be_x64.aln`](../src/be/x64/xa_be_x64.aln)), and the C-ABI
  entry/fast/slow shims (`alien_*`, `xa_lf_fast_alien_*`, `xa_lf_slow_alien_*`) never pass through MIR, so
  [`alien-ir-verify --ct-leaf`](#machine-code-leaf-audit---ct-leaf) audits their machine code directly
  (`1,423` checks across x86-64 `--lib-tc=gs`/`r15` + AArch64). General-purpose register residue (outside ECC,
  ChaCha20, ModExp, and AArch64 `x30`/ECB/CBC key regs) and per-instruction latency beyond divides/bit-scans
  are not modeled.
- **Unreached high-level drivers:** `alien-ir-verify --ct-check` has zero pinned findings (`4,232` + `20`
  checks), including field-sensitive struct slots (`EdPoint`, `DecapsKey`, `SignState`), packed-vector
  metadata separation (`i64-vec`, `i32-vec`, `u8-vec`), and borrowed-buffer zero-copy runtime kernels
  (`rt_zc_*`, `rt_w1d_aead_tag_eq`, `rt_zc_zero_bytes` via `--ct-rt`). The ML-KEM re-encryption step inside
  decapsulation, the ML-DSA rejection-loop driver, closure-backed `XEd25519SignKey`
  (`xed25519-sign-key`/`xed25519-sign`, whose `h.clo.new`/`call.clo` ops are unmodeled; raw `xeddsa-sign` is
  verified), struct-backed streaming BLAKE3 drivers (`blake3-init-keyed`, `blake3-init-derive-key`,
  `blake3-update`, `blake3-finalize*`, `blake3-root-output`, `blake3-output-read`, where
  `Blake3State`/`Blake3Output` mix public length/counter metadata with secret CVs; one-shot `blake3-keyed`,
  `blake3-keyed-xof`, `blake3-derive-key`, and `blake3-keyed-verify` are verified with public message/output
  lengths), and `wasm32` code generation are not covered by CT-taint as a whole and rest on construction, review,
  and differential/`dudect` testing. Selected coefficient kernels of re-encryption pass CT-taint on their own (not whole
  encryption, nor the `cbd-vec` loop that expands and samples the noise). Execution traces cover whole
  decapsulation, with re-encryption, and ML-DSA-44 signing up to its last hint block, on AArch64 only.
  In `secret-slot-quic-1rtt-open-into`, unmasked packet-number length (`1..4`
  bytes) and `full_pn >= 2^62` range rejection follow standard QUIC stack branching behavior before AEAD
  open.
- **`--ct-check` does not read the shipped code:** It reads AIR-L and post-RA MIR that the compiler dumps in a
  separate compile of the source at `-O1` and `-O2`. That code is closely related to the shipped code, but not
  identical to it. `-Os` code is not dumped. The leaf audit and the execution traces read machine code, but only of
  the functions and operations they name.
- **Input ranges of `i64-vec-ntt` and `i64-vec-pqmul`:** With AVX2 on x86-64, both builtins branch on whether an input
  lane `x` is out of range. The AArch64 leaves have no such branch.
  - `i64-vec-ntt` tests every lane of each polynomial it transforms: `-2^30 <= x < 2^30` in mode `0`,
    `-2^29 <= x < 2^29` in mode `1`, `-2^15 <= x < 2^15` in mode `2` and `-2^13 <= x < 2^13` in mode `3`.
  - `i64-vec-pqmul` tests only the polynomials that `spec` selects: `-2^29 <= x < 2^29` for ML-DSA (in mode `1` also for
    the old contents of the destination polynomial) and `-2^15 <= x < 2^15` for ML-KEM.
  - `crypto_mldsa_ntt/product-at` runs in `i64-vec-pqmul` when `count = 256` and each of its three offsets is a multiple
    of 256 in `[0, 65536)`. `crypto_mlkem_ntt/basemul-acc-at` does when `1 <= k <= 4` and each of its three offsets and
    the stride `as` is a multiple of 256 in `[0, 65536)`. Other calls run coefficient loops, which do not test the range.
  - When a lane is out of range, the AVX2 code returns without writing and portable code computes the same result. Control
    flow, and so timing, can then depend on the input.
  - `--ct-check` does not check input ranges, and an out-of-range input does not by itself make it fail. An x86-64 check
    that passes with secret lanes prints a note about the range. A check that fails for another reason, such as a
    secret offset, does not print it.
  - For generated or checked keys, `crypto_mldsa` and `crypto_mlkem` inputs are inside every range. In absolute value they
    are at most `8380416` (`q - 1`) for ML-DSA. For ML-KEM they are at most `3327` for the forward transform, `2340` for
    the inverse and `3328` for the products. Other callers with secret lanes must keep them in range themselves.
  - The expanded-key functions `mlkem-encaps-expanded`, `mlkem-decaps-expanded`, `mldsa-sign-expanded`,
    `mldsa-sign-expanded-deterministic` and `mldsa-verify-expanded` do not make a key checked, because they recheck
    only the rank or parameter set and the sizes of the key fields, not the ranges of the key coefficients or
    whether the fields agree with each other, so pass them only keys returned by `mlkem{512,768,1024}-expand-{ek,dk}`,
    `mldsa-expand-sk` or `mldsa-expand-pk`. For `mlkem{512,768,1024}-expand-dk`, validation performs the FIPS 203
    Section 7.3 decapsulation-key length and `H(ek)` hash checks, the FIPS 203 Section 7.2 `< q` coefficient range
    check on the embedded `ek` (`t-hat`), and (as an Alien addition beyond FIPS 203 Section 7.3) the `< q` coefficient
    range check on `dk_pke` (`s-hat`), so `decapskey-ekey` returns an `EncapsKey` built from that validated embedded
    `ek`. `mlkem{512,768,1024}-expand-dk` does not perform an algebraic consistency check between `s-hat` and the
    embedded `ek` (not required by FIPS 203 Section 7.3); consequently, a decapsulation key whose `s-hat` does not match
    the embedded `ek` is accepted by `expand-dk`, and decapsulation returns the implicit-rejection secret without an
    error whenever re-encryption does not match the ciphertext.
  - These bounds for `crypto_mlkem` and `crypto_mldsa` inputs were derived by hand.
    [`pq_range_gate_test.aln`](../tests/crypto/constant_time/pq_range_gate_test.aln) (`35` checks) runs both libraries with
    the out-of-range exits turned into traps.
- **Heap-metadata integrity boundary:** Level B MIR CT-taint assumes runtime heap-metadata integrity: object
  headers (`[obj+0]`), runtime-owned vector/string length words (`[obj+8]`), arena-epoch trailer words
  (`[obj+totb-8]`), slab refcount words (`[obj-40]`), and slab freeze-memo words (`[obj+totb]`) (the
  metadata words the x86-64 leaf `rt_x64_wr_slow` reads) are written only by the runtime and stay disjoint
  from bounds-checked payload elements. A store past the end of an object that lands on a neighbour's
  metadata is outside the checker: heap-store bounds are a property of compiler-generated bounds checks, not
  something `--ct-check` verifies on MIR supplied with `--air-file`. Level B is stricter than the `meta0`
  summary of `rt_w1d_vec_writable` used at Level A and on AArch64, which trusts headers outright: it rejects
  unattributed object pointers and secret headers or TLS words (including `gs:[70112]`), requires an
  unmodified (clean-header) metadata prefix for runtime containers (`[0..16)` on `str`/`i64vec`, `[0..8)` on
  `sbuf`), and permits a visibly rewritten header only when field tracking proves `fld[0]` is a public
  header with bit 2 clear (so slab refcount and freeze-memo reads at `[r10-40]` and `[r10+([r10]>>8)]` are
  never reached) and, for vector subtags (`56`/`88`/`104`/`136`/`184`/`248`), proves exact `totb` with a
  public length `fld[8]` and (whenever `totb == min_totb(sub, len) + 8` or `len` is unknown) a public
  arena-epoch trailer `fld[totb-8]`.
- **`dudect` is statistical sampling, not proof:** Timing rows in `ct_dudect_harness.aln` and [`ct_dudect_linked.aln`](../tests/crypto/constant_time/ct_dudect_linked.aln) are informational; only the intentional non-CT positive control gates CI.
- **TLS / QUIC scope:** TLS 1.3 has no 0-RTT and does not negotiate composite certificates; QUIC is a subset implementation.
- **Direct Lean extraction covers algebraic and key-schedule cores, not the entire compiler/runtime:** **11** bridge modules are directly extracted via `alien-lean` with zero-drift checks, while higher-level protocol and SLH-DSA proofs model the shipped algorithms in Lean.

### 4. Garbage-Collected Memory & Secret Zeroization

Alien strings (`str`) are immutable and managed by Alien's two-generation copying GC, so raw `str` keys cannot be deterministically wiped. Alien provides two non-moving, wipeable storage mechanisms off the GC heap:

- **`SecretSlot` runtime slab (zero `!ffi`, [`src/air/rt/xa_air_rt_w1_data_siv.aln`](../src/air/rt/xa_air_rt_w1_data_siv.aln), [`src/air/rt/xa_air_rt_w1_data_hmac.aln`](../src/air/rt/xa_air_rt_w1_data_hmac.aln)):**
  - A `4,096 x 128 B` (`512 KiB`) non-moving slab plus a lazily mapped 16-shard `256 x 2,048 B` (`512 KiB`,
    demand-paged) expanded AES-GCM, TLS 1.3, and QUIC 1-RTT key/GHASH/ECB cache, both mapped with
    `MADV_DONTDUMP` + `MADV_WIPEONFORK` and accessed through the `secret-slot-*` builtins (including
    zero-allocation FBIP `!u8-vec` `secret-slot-aead-{seal,open}-into` and
    `secret-slot-quic-1rtt-{seal,open}-into`) using opaque generation-checked fixnum handles, per-slot
    seqlocks and per-entry locks, and DSE-immune `store-rel + fence` wipes.
  - Integrated directly into [`lib/crypto_safe.aln`](../lib/crypto_safe.aln) (`Aead256SlotKey`,
    `GcmSiv256SlotKey`, `SecretSlot`-backed affine `AeadStream`/`AeadOpenStream` wiped on close/final), live
    TLS 1.3 ([`lib/acr_tls_mods/acr_tls_pqc.aln`](../lib/acr_tls_mods/acr_tls_pqc.aln), [`lib/acr_tls_mods/acr_tls.aln`](../lib/acr_tls_mods/acr_tls.aln) with
    lane-scoped duplex slot ownership and abort/EOF wipes), gRPC-TLS
    ([`lib/acr_tls_mods/acr_grpc_tls.aln`](../lib/acr_tls_mods/acr_grpc_tls.aln)), and QUIC
    ([`lib/acr_tls_mods/acr_quic_crypto.aln`](../lib/acr_tls_mods/acr_quic_crypto.aln),
    [`lib/acr_tls_mods/acr_quic_sansio_core.aln`](../lib/acr_tls_mods/acr_quic_sansio_core.aln)).
  - Verified by [`tests/crypto/secret_slot_residue_test.aln`](../tests/crypto/secret_slot_residue_test.aln) and [`tests/crypto/quic_1rtt_zc_test.aln`](../tests/crypto/quic_1rtt_zc_test.aln), which scan live `/proc/self/mem` to confirm zero traffic-key GC residue and zero unauthenticated plaintext residue on authentication failure.
- **Opt-in `SecretBuf` pages (`!ffi`, [`lib/secret_mods/crypto_secret.aln`](../lib/secret_mods/crypto_secret.aln)):**
  - Page-aligned private anonymous mappings (`MADV_DONTDUMP`, `MADV_WIPEONFORK`, optional best-effort `mlock` via `secret-new-locked`/`secret-lock!`) with 56-bit generation cookies, RAII `with-secret`, and DSE-immune `rt_ffi_zeroize` wipes (verified by `-O2` `objdump`). Used for arbitrary-size vaults (TLS ticket keys, handshake seeds, QUIC key phases, opt-in `lib/secret_mods/crypto_slhdsa_secret.aln`).
- **Scope of the guarantee:** Live traffic keys in `crypto_safe`, TLS 1.3, gRPC-TLS, and QUIC avoid the GC heap via `SecretSlot`. However, **handshake ephemeral scalars/transcripts and non-slot `str` callers still pass through the GC heap until vaulted** (`SecretBuf`/`SecretSlot`), and `SIGKILL` skips userspace wipes (the kernel discards pages and `MADV_DONTDUMP` keeps them out of core files).

### 5. OS Entropy Source Unification

- Alien's runtime PAL (`rt_pal_getrandom` in [`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) and [`src/xa_air_rt_pal_win.aln`](../src/xa_air_rt_pal_win.aln)) calls the native OS CSPRNG: Linux/Android `getrandom(2)`, Apple `arc4random_buf`, and Windows `BCryptGenRandom`.
- `sys-random-bytes` (`!fs-ro`) and `secret-slot-random` retry `EINTR`/short reads and fail closed on any other error, with zero userspace entropy pool or clock fallback (fork-safe by construction).

### 6. When to Use Alien Built-In Crypto vs. External Libraries

- **Zero-dependency static Linux binaries, `wasm32`, or mobile `--lib` archives:** **Alien built-in (`crypto*` / `acr_tls`)** provides single-binary portability, `--caps none` isolation, Lean 4 proofs, and strict RFC checks.
- **Pure verifiable business logic (hashing, HMAC, HKDF, AEAD, Ed25519/X25519/P-256, ML-KEM/ML-DSA/SLH-DSA/HPKE):** **Alien built-in (`crypto*` / `crypto_safe`)** with `--caps none --strict-types` and `SecretSlot` keys.
- **Regulatory FIPS 140-3 / Common Criteria compliance required:** **External FIPS-validated library / proxy** (e.g. BoringSSL, OpenSSL FIPS provider, or TLS termination proxy via Alien FFI v2 in [Multi-Target & C-ABI](multi-target.md)).
- **Mandated independent third-party crypto audit:** **External audited library / proxy** until Alien completes an independent external audit.
- **Multi-tenant hosts exposed to co-resident local cache-timing attackers:** **External hardened library / proxy** (or strictly CT-taint-audited primitives on x86-64 / AArch64 with `SecretSlot`/`SecretBuf` key storage).

### 7. TLS 1.3 PSK Session Tickets

Server resumption is opt-in (`'session-tickets` for a fresh random key, or `'ticket-key` with a 32-byte secret). mTLS configurations do not issue or accept tickets, and there is no 0-RTT. Treat tickets from `acr-tls-take-ticket` as credentials; expired tickets and bad binders fail closed.

---

## 5. Quickstart Examples & Verification Commands

### Pure End-to-End Example (`--caps none --strict-types`)

The following complete program performs RFC 7748 X25519 key agreement, RFC 5869 HKDF-SHA256 key derivation, RFC 8439 ChaCha20-Poly1305 authenticated encryption, and RFC 8032 Ed25519 signing/verification with zero I/O capabilities:

```lisp
(import crypto :as c)
(import result :as res)

;; Pure X25519 + HKDF-SHA256 + ChaCha20-Poly1305 AEAD + Ed25519 sign/verify roundtrip.
(def roundtrip ((alice-sk str) (bob-sk str) (sign-seed str) (nonce str) (aad str) (msg str)) -> (res/Result str str)
  (match (c/x25519-base bob-sk)
    ((res/Err e) (res/Err e))
    ((res/Ok bob-pk)
     (match (c/x25519 alice-sk bob-pk)
       ((res/Err e) (res/Err e))
       ((res/Ok shared)
        (match (c/hkdf-sha256 "" shared "alien-demo-aead-v1" 32)
          ((res/Err e) (res/Err e))
          ((res/Ok aead-key)
           (match (c/chacha20-poly1305-seal aead-key nonce aad msg)
             ((res/Err e) (res/Err e))
             ((res/Ok ct-tag)
              (match (c/ed25519-public-key sign-seed)
                ((res/Err e) (res/Err e))
                ((res/Ok verify-pk)
                 (match (c/ed25519-sign sign-seed ct-tag)
                   ((res/Err e) (res/Err e))
                   ((res/Ok sig)
                    (if (not (c/ed25519-verify verify-pk ct-tag sig))
                      (res/Err "signature verification failed")
                      (c/chacha20-poly1305-open aead-key nonce aad ct-tag)))))))))))))))

(def main () -> str
  ;; Fixed test inputs for a deterministic pure demo (never hardcode keys or nonces in production).
  (let* ((alice-sk (c/sha256 "demo-alice-secret"))
         (bob-sk (c/sha256 "demo-bob-secret"))
         (sign-seed (c/sha256 "demo-ed25519-seed"))
         (nonce (sub (c/sha256 "demo-nonce-1") 0 12)))
    (match (roundtrip alice-sk bob-sk sign-seed nonce "hdr:v1" "hello zero-dep crypto")
      ((res/Ok pt) pt)
      ((res/Err e) (cat "ERR: " e)))))
```

Compile and run with strict types and zero capabilities:

```bash
./build/alien --caps none --strict-types --lib-dir lib -O2 --file demo_crypto.aln --run main
# => "hello zero-dep crypto"
```

### Constant-Time Taint Verification (`--ct-check`)

`alien-ir-verify --ct-check <fn>:<i,j,...>` looks for secret parameters of the named function that reach a timing sink, and fails closed on anything it does not model. It reads two compiler dumps of the source, at `-O1` and at `-O2`. The dumps are closely related to the shipped code, but not identical to it, and there is no `-Os` dump. Input ranges are [not checked](#3-known-side-channel-gaps-explicitly-tracked--actively-being-closed).

- **Level A** ([`tools/ir_verify/xa_irv_ct_air.aln`](../tools/ir_verify/xa_irv_ct_air.aln)) analyzes target-independent AIR-L using a `(value-taint, region-set)` lattice, field-sensitive heap slots, and interprocedural summaries.
- **Level B** analyzes the dumped post-RA MIR on both x86-64 ([`tools/ir_verify/xa_irv_ct.aln`](../tools/ir_verify/xa_irv_ct.aln)) and AArch64 ([`tools/ir_verify/xa_irv_ct_a64.aln`](../tools/ir_verify/xa_irv_ct_a64.aln), `--arch aarch64`), tracking physical registers, flags (`RFLAGS`/`NZCV`), exact spill slots, and thread-context value slots.
- **Rejected sinks:** Secret branch conditions, secret switch/jump-table indices, secret memory bases/indices, secret divides (`div`/`idiv`/`sdiv`/`udiv`/`srem`), secret variable shifts (`cl`/`lslv`/`lsrv`/`asrv`/`rorv`), secret allocation lengths, secret floating-point operands, unaudited runtime calls, and unmodeled opcodes. Branchless `cmovcc`/`csel`/`adc`/`sbb`/`mul` and constant shifts are allowed and propagate taint.
- **Field-sensitive struct slots:** Fresh allocations and struct parameters (`[...]` boxed or `r[...]` raw `i64`) track exact 8-byte aligned words independently, collapsing conservatively to region-wide taint on any unknown offset or runtime write.
- **Built-in CT summaries:** Models `sha256`, `hmac-sha256`, `bytes-hmac-sha256-{init,mac}`, `bytes-aes256-gcm-siv-{seal,open}`, `bytes-modexp-ct`, Keccak builtins, `i64-vec-{ntt,pqmul,ecc}`, `cat`, `sub` (ruling out 1-byte interned lookup on secrets), and `rt_alloc`.

```bash
build/alien-ir-verify --file prog.aln --ct-check ed-reduce64-ct:0s --ct-check ct-select-bytes:0x,1s,2s
build/alien-ir-verify --arch aarch64 --file prog.aln --ct-check ed-reduce64-ct:0s
build/alien --strict-types --lib-dir lib -O2 --file tests/crypto/constant_time/ct_taint_test.aln --run main      # 4,232 checks
build/alien-run --lib-dir lib tests/crypto/constant_time/slhdsa_ct_taint_test.aln                                 # 20 SLH-DSA checks
```

#### Checking your own code

To check an application function, add a `;; ct-check: <i,j,...>` line to its docblock and run `--ct-check-all` (nonzero exit on any violation). A pass means that the check found no secret-dependent branch, address, divide or other listed sink in the `-O1` and `-O2` dumps. It is not a timing measurement and does not cover input ranges. See [`examples/crypto_ct_verified.aln`](../examples/crypto_ct_verified.aln):

```bash
build/alien --strict-types --caps none --file examples/crypto_ct_verified.aln --run main
build/alien-ir-verify --file examples/crypto_ct_verified.aln --ct-check-all                  # x86-64, exit 0
build/alien-ir-verify --arch aarch64 --file examples/crypto_ct_verified.aln --ct-check-all   # AArch64, exit 0
build/alien-ir-verify --file examples/crypto_ct_verified.aln --ct-check insecure-early-exit-eq:0s,1s   # exit 1
```

- **Specs:** Suffixes name secret parameter kinds (`s` secret-byte string, `x` secret fixnum, `v`/`n` i64-vec, `[...]`/`r[...]` struct field list). `--ct-declassify <fn>` or `;; ct-declassify` permits intentional verdict-only declassification.
- **Diagnostics:** Each failure names the level (`[A]` AIR-L or `[B]` post-RA MIR), instruction index, violation `class:`, and one-line `hint:` remediation, followed by `CT-CHECK SUMMARY PASS|FAIL`.

### Machine-Code Leaf Audit (`--ct-leaf`)

`alien-ir-verify --ct-leaf <elf>` decodes the machine code of the hand-emitted crypto leaves and C-ABI shims that it finds by name in a `-g` x86-64 or AArch64 ELF executable or object ([`xa_irv_ct_leaf.aln`](../tools/ir_verify/xa_irv_ct_leaf.aln), [`xa_irv_ct_leaf_a64.aln`](../tools/ir_verify/xa_irv_ct_leaf_a64.aln)) and runs a taint fixpoint over every path. `--leaf <sym>` selects functions, and `--ct-leaf-hex <hex>` reads raw instruction bytes instead of a file:

- **Allowlist:** Every byte must decode to a modeled opcode (legacy, SSE, VEX, EVEX, AArch64); unknown opcodes, inline data, indirect branches, divides, and secret bit-scans fail closed.
- **Calls:** Hardware leaves may not call anything. The C-ABI shims and their trampoline helpers may call only the functions that the audit models for each kind of shim. For example, `xa_lf_slow_alien_aes128_gcm_open` passes with calls.
- **AArch64 trampoline helpers:** the slow path of a guarded shim has no data-flow audit of its own. A guarded shim passes only if that path is, word for word, the trampoline that the compiler emits for its number of arguments, with its branches, and if each helper that it calls, and the save-restore helper below them, is a [reviewed build](../tools/ir_verify/xa_irv_ct_leaf_pin.aln) in the same file, for `--otel` when the frame is the `--otel` one. A reviewed build passes by its hash also where the data-flow rules cannot follow it (the `--otel` depth saves and the `--a64-lse` atomics). A file that has `rt_ffi_set_last_err_val_h`, for `ffi-handle-take`, must call it in every catch helper that the audit reaches, whether that helper passes the data-flow rules or passes as a reviewed build; the audit refuses the plain setter there, by name and from a shim alike. A hash says nothing about the bodies that a helper calls (`rt_ffi_cleanup_unwind`, `rt_otel_unwind_to_depth` and the other runtime functions): those are trusted by name.
- **AArch64 stock slow shims:** the data-flow rules check these, and they track where each path is in the trampoline. A return after the entry helper must have gone through the helper that matches its path, the exit helper on the normal path and the fast or reentrant catch helper in the handler the entry was given for it, so a dropped or swapped helper fails even where the paths have met again. At every call of a trampoline helper the save buffer that the shim passes in `x9` must lie inside its frame, and at exit and catch nothing may have been stored into it since the entry helper filled it, through any register and on any path. The buffer is 152 bytes, or 168 when the entry helper of the file is a reviewed `--otel` build, which keeps two OTel depths in the last 16. The reviewed `--otel` builds of the catch helpers pass only in such a file. A helper that the data-flow rules can follow passes them in either kind of file, so the audit does not check that the catch helpers of an `--otel` file restore the depths. This covers the stock shims of `-g` objects at `-O1` and `-O2`, with and without `--otel`, `--a64-lse` and `ffi-handle-take`; those of a `-Os` object or of a shared library are refused.
- **x86-64 stock slow shims:** the trampoline is inline, so the rules require its work instead of a helper. Each catch handler must call the file's error setter (`rt_ffi_set_last_err_val_h` when the file has it, for `ffi-handle-take`), then the arena unwind and the cleanup unwind, in that order and however the handler was reached. A store into one of the TCB slots that every exit and catch handler puts back, the saved host base at `TCB[70032]` among them, owes that slot's restore from that store on, and a call that could throw owes all of them again. Apart from the frame slot and the saved host base, which an exit puts back last, no store counts as a restore until a catch handler has been installed on every path and a call that could throw has run on every path after it. The handler indices alone didn't say that, because they join by union while the restore obligations join by intersection, and a back edge reaches the reentrant entry stores again with a handler already installed, in a state the reentrant flag kept apart from the first entry. A second pass checks those facts, and it runs only when the audit itself is clean. It repeats the fixpoint for an x86-64 slow shim with facts that joins intersect, then keeps nothing but the common-slot return failure, so it can only add a refusal and it can't move the audit's widening threshold. Reaching that threshold inside the second pass is a failure of its own. Storing the trap IP, the entry depth or the frame slot shuts the call fact again, because a later turn of the trampoline must not inherit a call from an earlier one, whether its back edge leaves before the first call or from the end of an exit; only the two slots an exit puts back after the depth may still earn their bits then. Auditing a whole stock object of 142 leaves takes about 1.2x as long with the pass, roughly 350 ms rather than 290 ms. In a shim that itself uses `%gs:` or restores the base, which is how the audit tells the `gs` build from the `r15` one, `rt_lib_enter` switches `%gs.base` when it finds a TCB, so the path where its result is nonzero owes the base back from that call, through `wrgsbase`, `arch_prctl`, or a base compare that came out equal; the zero result is the real failed attach and may return -3 with nothing switched. That equal edge discharges `TCB[70032]` only while every store of the slot ran under a differing base compare, so an entry that stores the slot on both edges doesn't get it discharged for free. A `gs` shim that never touches `%gs:` and never restores the base wouldn't be told apart from the `r15` one, and no stock shim is like that. This covers `-g` objects at `-O1` and `-O2` in both thread-context builds, with and without `ffi-handle-take`. An `--otel` stock object is refused, because its catch handlers call `rt_otel_unwind_to_depth` and its catch records are wider, and the rules model neither.
  - **Not enforced there:** a restore store still only has to carry the tag that the rules keep for its slot. The tag says which slot a value came from, not that the slot still held its entry value when it was read, and the opaque tags absorb constant zero in a join, so saving a slot after overwriting it, or joining zero with a saved pointer, isn't refused. A scalar slot accepts any unbounded public scalar, or the zero a fresh path writes where that applies; the rules can't tell the entry depth at `TCB[70040]`, decremented or not, from another scalar, notice a depth that was never raised, or refuse that zero on a reentrant path. The caller's base and the saved host base share one tag, so a compare, a `TCB[70032]` restore and a `wrgsbase` can each be holding either of them. The cleanup unwind on the normal path stays conditional, on a cleanup top that the rules cannot tell from a fresh load of the same slot, and the rules don't track which further slots only a fresh or only a reentrant path puts back. A call that could throw has to run before restores count, but the audit doesn't check that the call was the export itself on either target. It also doesn't check that the entry dispatches on `TCB[70040]` the right way round, refuse a second `rt_lib_enter` before the trap IP write, drop the installed-handler fact when zero or the saved trap IP goes back to `TCB[360]` (the call fact is what a depth or frame-slot store shuts), require the entry to store `TCB[70032]` at all, or check restores on the noreturn catch-depth trap.
- **Branches:** Conditional branches must test public flags/registers. The [policy tables](../tools/ir_verify/xa_irv_ct_leaf.aln) allow two exceptions, the accept/reject branch of a hardware AEAD open and the input range gates of the AVX2 NTT/PQMul leaves:
  - **AEAD leaves pinned by SHA-256:** `rt_aead_aes128_gcm_fast_hw`, `rt_aead_aes256_gcm_fast_hw` and `rt_aead_aes256_gcm_siv_hw` on x86-64; `rt_aead_aes128_gcm_hw`, `rt_aead_aes256_gcm_hw` and the ChaCha20-Poly1305 leaf (symbol `rt_aead_chacha20_avx2`) on AArch64. The machine code of the leaf must match a [reviewed hash](../tools/ir_verify/xa_irv_ct_leaf_pin.aln) and must have exactly one such branch.
  - **AEAD leaves decided by shape:** `rt_aead_aes128_gcm_hw`, `rt_aead_aes256_gcm_hw`, `rt_aead_chacha20_avx2` and `rt_aead_chacha20_avx512` on x86-64. The leaf may have at most one branch on secret data, taken at most once on any path. It must be a `je` or `jne` directly after a 64-bit `or r1, r2` of two different registers, or after `ptest x, x` or `vptest x, x`. The audit checks this shape only, not what the registers hold, so it does not show that the branch tests the tag.
  - **Range gates:** four in `rt_ntt_avx2` and two in `rt_pqmul_avx2`. The audit checks the gate instructions and their bounds, not that inputs stay within them.
- **Addresses & zeroization:** Load/store bases and indices must be public with exact stack-offset tracking. At every `ret`, the stack must be balanced and all vector registers (`xmm`/`ymm`/`zmm`, `v0..v31`) and frame scratch cells must be scrubbed of secrets (x86-64 ECC leaves also require clean GPRs and flags).

```bash
build/alien --file prog.aln --bin prog -g [--target aarch64-linux]
build/alien-ir-verify --ct-leaf prog
build/alien-ir-verify --ct-leaf-hex "488b07 4885c0 7400 c3"            # fails: secret jz
build/alien --strict-types --lib-dir lib -O2 --file tests/crypto/constant_time/ct_leaf_audit_test.aln --run main   # 1,423 checks
```

---

## 6. The `make verify-crypto` Gate

`make verify-crypto` ([`tests/crypto/run_verify_crypto.aln`](../tests/crypto/run_verify_crypto.aln)) is the canonical CI gate for Alien's cryptography stack. Set `VERIFY_CRYPTO_STRICT=1` so **any** `[SKIP]` fails closed.

- **1. Lean 4.36.0 Proof & Extraction Gate (`make verify-crypto-lean`):** Verifies `AlienPrelude.lean` + `AlienTypedPrelude.lean` + all **34** files in [`bench/verify/crypto/`](../bench/verify/crypto/) (**36** files / **1,732** public theorems, including **1,286** crypto public theorems with **86** generated `AlienNative` typed-to-`AVal` bridges across 11 of the 12 `--typed` modules) in parallel (`0 sorry`, `0 axiom`, `#print axioms` audited), **11/11** live extraction drift checks, and **10/10** negative hand-edit rejections.
  - `make verify-crypto-mutants` runs 206 live semantic-mutation controls across all 14 crypto extracted outputs (including 11/11 public theorems in `SlhDsaExtractedProof.lean` with separate low-word shift and cross-word carry kills, 5/5 claim-specific kills across all 5 canonical ML-DSA hint-decoding theorems, 3/3 kills on QUIC `sku-can-initiate-phase-ok` phase, ACK, and first-TX-PN floor checks, 9/9 kills across all 3 general-decoder ASN.1 DER roots including 5/5 public semantic DER INTEGER theorems, and 100% root coverage across 11 modules: `Poly1305Extracted` 3/3, `MlKemNttExtracted` 6/6, `Scalar25519Extracted` 3/3, `AesCtExtracted` 6/6, `Field25519Extracted` 9/9, `SlhDsaExtracted` 19/19, `Asn1DerExtracted` 3/3, `QuicKeyUpdateExtracted` 1/1, `P256Extracted` 31/31, `TlsQuicKeyScheduleExtracted` 35/35, and `TlsSansIoExtracted` 37/37; 189/193 roots probed so far, not exhaustive mutation of all 193 registered roots yet), plus fail-closed export/root coverage reconciliation across all 22 production source files ([`crypto_coverage_manifest.txt`](../bench/verify/crypto/crypto_coverage_manifest.txt)). Each isolated edit must trigger extraction drift, an attributed proof error in the target theorem or a verified bridge dependency, and a kernel-checked counterexample bound to the frozen target statement. The `mlkem-q` accessor and compression rounding are tested independently.
- **2. Pure & Linked Crypto Suites (`run_pkg_test.aln crypto`):** Compiles pure `--caps none --strict-types` modules standalone and runs functional, Wycheproof-style, ACVP-style, P-256, SLH-DSA (18 offline KATs), SHA-256/512 HW parity, BLAKE2b, SHA-1, and `dudect` suites across `-O1`, `-O2`, GC64K, and AArch64 QEMU.
- **3. Hardening, `SecretSlot`, HW AEAD v2 & PQ X.509:** Runs `adversarial_cve_suite.aln`,
  [`aes_ct_test.aln`](../tests/crypto/constant_time/aes_ct_test.aln),
  [`csprng_secret_test.aln`](../tests/crypto/csprng_secret_test.aln), `secret_slot_residue_test.aln` (live
  `/proc/self/mem` scan), [`secret_slot_mt_lib_test.aln`](../tests/crypto/secret_slot_mt_lib_test.aln),
  `quic_1rtt_zc_test.aln` (zero-allocation RFC 9001 A.2/A.3/A.5, `--gc-stats` 0-byte allocation proof,
  AArch64, `/proc/self/mem` zeroing, and OpenSSL parity), `tls_sansio_openssl_test.aln` (7/7 live OpenSSL
  `libssl` interop), `hw_aead_v2_driver.aln`, `a64_simd_crypto_test.aln`, `pqc_x509_ssh_test.aln`,
  `wasm32_crypto_test.aln` (26 transcript pins incl. SLH-DSA-SHA2-128s, Argon2id/Argon2i with PHC,
  Bech32/Bech32m, and X.509 CRL + minimal probe and full-driver tree-shaking budgets),
  [`user_ct_ergonomics_test.aln`](../tests/crypto/constant_time/user_ct_ergonomics_test.aln), and
  `crypto_safe_static_test.aln`.
- **4. `dudect` Positive Control:** Runs [`tests/crypto/constant_time/ct_dudect_harness.aln`](../tests/crypto/constant_time/ct_dudect_harness.aln) and gates on non-CT control detection.
- **5. Live OpenSSL 3.5.9 / Reference Differential Fuzzers (11 Pure-Alien drivers):** Runs
  `diff_openssl_fuzz.aln`, `diff_pqc_openssl.aln`, `diff_mldsa_openssl.aln`, `diff_slhdsa_openssl.aln`
  (344/344 checks with `--full`), `diff_noise_pq_openssl.aln` (864 parity checks across all 36 hybrid
  suites), `diff_crypto_stream_openssl.aln` (720 checks across HW + SW modes for CT AES-256-CBC/PKCS#7, EtM,
  and streaming SHA-256/HMAC/CBC with HMAC keys `0..200 B`, plus 65/256 MiB large-bounds checks),
  `diff_crypto_xeddsa_blake3.aln` (724 checks: 60 XEdDSA trials verified against live OpenSSL 3.5.9
  `X25519` + `Ed25519` across both sign bits + 4 sparse `268,435,329 B` oversized-message O(1) bounds checks
  paired with a genuine valid signature + 60 BLAKE3 trials `0..16,500 B` verified against an
  official-vector-anchored top-down recursive Merkle-tree spec oracle incl. keyed XOF, `derive_key` with
  `> 2 KiB` contexts, and high-offset seeks up to `2^60 - 1`), `diff_webauth_jwks_openssl.aln`,
  `diff_hpke_xwing.aln`, `diff_gcm_siv_openssl.aln`, and `diff_aes_gcm_any_iv_openssl.aln` (**0
  mismatches**).
- **6. CT-Taint & Machine-Code Leaf Audit:** Runs `ct_taint_test.aln` (**4,232** checks), `slhdsa_ct_taint_test.aln` (**20** checks), and `ct_leaf_audit_test.aln` (**1,423** checks: `1,084` ELF/object/negative + `1` JIT fuel + `338` synthetic `--ct-leaf-hex`; the 123 leaf-audit unit tests run separately inside `alien-ir-verify --selftest`).
- **7. Post-Quantum ACR TLS 1.3 & QUIC:** Runs [`t63_acr_tls_aes256_mldsa_pq.aln`](../tests/acr/t63_acr_tls_aes256_mldsa_pq.aln) and [`t64_acr_quic_pq_hw_aead.aln`](../tests/acr/t64_acr_quic_pq_hw_aead.aln) on x86-64 (`-O1`, `-O2`) and AArch64 (`qemu-aarch64`) with live OpenSSL interop.
- **8. Static Crypto Footgun Audit:** Runs `crypto_footgun_audit.aln` enforcing **18** repo-wide source footgun rules (**301** v2 self-test cases), **39** pure `--caps none` modules, and the Web Live import-size budget (`62,920 <= 819,200 B`); hello-world dead-stripping of `rt_zc_*` / `rt_aead_*` symbols on x86-64 and AArch64 ELFs is verified separately by [`tests/crypto/zc_runtime_test.aln`](../tests/crypto/zc_runtime_test.aln).

```bash
# Lean 4 proof & extraction provenance gate only (zero python3; also run by `make verify`)
make verify-crypto-lean

# Full 8-step cryptography CI gate (strict mode forbids any skipped check)
VERIFY_CRYPTO_STRICT=1 make verify-crypto

# ACR TLS 1.3 + M4 single-owner + X25519MLKEM768 + PSK/HW AEAD suites
./build/alien --acr --strict-types --lib-dir lib --lib-dir tests/acr -O2 --file tests/acr/net/tls/t_m4_tls_hardening.aln --run main
./build/alien --acr --strict-types --lib-dir lib -O2 --file tests/acr/net/tls/t62_acr_hw_aead_tls_psk.aln --run main
./build/alien --acr --strict-types --lib-dir lib -O2 --file tests/acr/t63_acr_tls_aes256_mldsa_pq.aln --run main
./build/alien --acr --strict-types --lib-dir lib -O2 --acr-workers 4 --file tests/acr/t64_acr_quic_pq_hw_aead.aln
```

---

---

## 8. Zero-Copy C-ABI Static Library (`lib/secret_mods/crypto_cabi.aln`)

C and C++ hosts embedding Alien via `--lib` can link [`lib/secret_mods/crypto_cabi.aln`](../lib/secret_mods/crypto_cabi.aln) and include the companion C99 header [`lib/crypto_cabi.h`](../lib/crypto_cabi.h) to call Alien's hardware-dispatched crypto kernels directly on caller-owned buffers with zero copying, zero GC allocation, and zero thread-context access on the hot path.

- **30 C99 entry points (signed `int64_t` lengths, detached 16-byte AEAD tag pointer and length):**
  - **One-shot AEAD, Hash/MAC, AES-ECB, and ChaCha20 Stream/HP (17):**
    - `alien_aes128_gcm_seal(key, key_len, nonce, nonce_len, aad, aad_len, src, src_len, dst, dst_cap, tag_out, tag_cap)`
    - `alien_aes128_gcm_open(key, key_len, nonce, nonce_len, aad, aad_len, src, src_len, tag, tag_len, dst, dst_cap)` / `alien_aes128_gcm_open_noclobb(...)`
    - `alien_aes256_gcm_seal(...)` / `alien_aes256_gcm_open(...)` / `alien_aes256_gcm_open_noclobb(...)`
    - `alien_chacha20_poly1305_seal(...)` / `alien_chacha20_poly1305_open(...)` / `alien_chacha20_poly1305_open_noclobb(...)`
    - `alien_sha256(msg, msg_len, out, out_cap)`
    - `alien_hmac_sha256(key, key_len, msg, msg_len, out, out_cap)`
    - `alien_hmac_sha256_trunc(key, key_len, msg, msg_len, out, out_len)` (`1 <= out_len <= 32`; writes exact `out_len` prefix bytes and wipes its 32-byte stack buffer via release stores + fence)
    - `alien_aes128_ecb_block(key, key_len, in16, in_len, out16, out_cap)` / `alien_aes256_ecb_block(...)` (one-shot single-block AES-ECB via AES-NI / ARMv8-CE / portable bitsliced SW; returns `16`)
    - `alien_chacha20_block(key, key_len, counter, nonce, nonce_len, out, out_cap)`
    - `alien_chacha20_hp_mask(key, key_len, sample, sample_len, mask_out, mask_cap)`
    - `alien_chacha20_xor(key, key_len, counter, nonce, nonce_len, src, src_len, dst, dst_cap)`
  - **Pre-expanded reusable AES-128 & AES-256 ECB / QUIC HP and GCM contexts (18):**
    - Caller-owned aligned opaque structs: `alien_aes128_ecb_ctx_t` (`256` B, `16`-byte aligned), `alien_aes256_ecb_ctx_t` (`320` B, `16`-byte aligned), `alien_aes128_gcm_ctx_t` (`2048` B, `64`-byte aligned), `alien_aes256_gcm_ctx_t` (`2048` B, `64`-byte aligned).
    - `alien_aes{128,256}_ecb_ctx_{init,encrypt_block,hp_mask,wipe}` (`encrypt_block` returns `16`, `hp_mask` returns `5` for QUIC header protection; `init` and idempotent 8-byte-aligned `wipe` return `0`).
    - `alien_aes{128,256}_gcm_ctx_{init,seal,open,open_noclobb,wipe}` (11-argument `seal`/`open`/`open_noclobb` skipping per-call AES key expansion and caching GHASH `H..H^16` powers inside the 2048 B context; lock-free concurrent read-only reuse across threads; uninitialized, wrong-algorithm, wiped, or stale-flags contexts fail closed with `-1`).
  - **Zero-copy stack-only HKDF-SHA256 & TLS 1.3 / QUIC HKDF-Expand-Label (3):**
    - `alien_hkdf_sha256_extract(salt, salt_len, ikm, ikm_len, prk_out, prk_cap)` (NULL/empty salt defaults to 32 zero bytes per RFC 5869; returns `32`).
    - `alien_hkdf_sha256_expand(prk, prk_len, info, info_len, okm_out, okm_len)` (`prk_len >= 32`, `0 <= okm_len <= 8160`; returns `okm_len`).
    - `alien_hkdf_sha256_expand_label(secret, secret_len, label, label_len, ctx, ctx_len, okm_out, okm_len)` (RFC 8446 / RFC 9001 `"tls13 "` `HkdfLabel` formatted directly on stack, `secret_len >= 32`, `1 <= label_len <= 249`, `ctx_len <= 255`, `okm_len <= 8160`; returns `okm_len`).
- **Native Alien pre-expanded handles (`lib/crypto.aln`, `lib/acr_tls_mods/acr_quic_crypto.aln`):**
  - `Aes128EcbKey`, `Aes256EcbKey`, `Aes128GcmKey`, and `Aes256GcmKey` wrap off-heap `SecretSlot` key
    schedules
    (`aes{128,256}-{ecb,gcm}-key-{new,encrypt,hp-mask,encrypt-into,hp-mask-into,seal,open,seal-into,open-into,wipe!}`)
    under `--caps none`, alongside `hkdf-expand-label` backed by `bytes-hkdf-sha256-expand-label` and the
    non-allocating `secret-slot-aes128-ecb-u64` / `secret-slot-aes128-hp-mask5` builtins (used directly by
    `quic-slot-aes128-hp-mask5` and `unmask-short-slot-cipher` for zero-allocation RFC 9001 AES-128 QUIC
    header protection).
- **Return codes (`int64_t`):**
  - `>= 0`: success; exact byte count written to `dst` / `out` / `mask_out` (`0` for `*_init`/`*_wipe`, `src_len` for AEAD seal/open and ChaCha20 XOR, `64` for ChaCha20 block, `16` for AES-ECB block, `5` for QUIC HP mask, `32` for SHA-256/HMAC-SHA256/HKDF-Extract, `out_len` for truncated HMAC-SHA256 and HKDF-Expand/Expand-Label).
  - `-1` (`ALIEN_CRYPTO_ERR_ARG`): invalid argument (NULL for required or non-empty buffer, negative length,
    length `> 1 GiB`, invalid key/nonce/tag/label length, `out_len` outside `[1, 32]` for truncated HMAC,
    `prk_len < 32` for HKDF-Expand, `secret_len < 32` or `label_len < 1` for HKDF-Expand-Label, misaligned
    `< 8 B` context pointer on `init`/`wipe`/op, `dst_cap < src_len`, `out_cap` too small, ChaCha20 XOR
    32-bit block-counter overflow, 64-bit unsigned pointer wraparound, AArch64 TBI 56-bit virtual-address
    wraparound after masking bits `[63:56]`, or forbidden buffer overlap). Zero bytes are written to `dst`,
    `tag_out`, `mask_out`, or `out`.
  - `-2` (`ALIEN_CRYPTO_ERR_AUTH`): the authentication tag did not match on `open`.
    - Both kinds of `open` need exclusive access to `dst`: no other thread may read or write it during the call.
    - Standard `*_open` entry points may hold unauthenticated plaintext in `dst` during the call. They zero
      `dst[0..src_len)` before they return `-2`; with `dst == src` that also clears the ciphertext.
    - Verify-first `*_open_noclobb` variants write no plaintext before the tag matches. On `-2` the contents of
      `dst[0..src_len)` are unchanged, for disjoint and in-place (`dst == src`) calls. Portable code may write the
      same bytes back, so `dst` must be writable.
  - `-3` (`ALIEN_CRYPTO_ERR_RUNTIME`): library runtime/trampoline error on native `--lib` targets (for example, failed lazy initialization or a native call after `alien_lib_shutdown()`). Call `alien_last_error()` for details. On Wasm32, `alien_lib_shutdown()` is a no-op (valid calls continue to succeed after it), and `--wasm-no-eh` builds trap on runtime exceptions instead of returning `-3` (standard Wasm32 EH builds return `-3` on caught runtime errors).
  - **Tier-1 sandbox enforcement:** invoking the underlying boxed Alien `!ffi` builtins from inside a Tier-1 sandbox raises a capability violation (`rt_sb_cap_err`), matching every other `ffi-*` builtin.
- **Aliasing and in-place rules:**
  - Exact in-place operation (`dst == src` for AEAD, `out == in` for ECB, `out == msg` for SHA-256 and HMAC-SHA256) and contiguous `ct || tag` layouts (`dst = buf, dst_cap = N + 16, tag_out = buf + N`) are supported.
  - Partial overlap between `dst` and `src`, any overlap between `dst` and `ctx`/`key`/`nonce`/`aad`/`tag`/`tag_out`, any overlap between `tag_out` and `ctx`/`src`/`key`/`nonce`/`aad`, partial overlap between `out` and `msg`, and any overlap between HMAC `out` and `key` fail closed with `-1` before any write.
- **Target execution model and zero-bloat shaking:**
  - **x86-64 SysV (`--lib-tc=gs` and `--lib-tc=r15`, Linux and Android) and AArch64 (Linux, Android, Apple
    macOS/iOS):** After `alien_lib_init()`, calls execute a TC-free leaf fast path (`alien_*` ->
    `xa_lf_fast_alien_*` -> `rt_zc_*`) with zero `%gs:`, `rdgsbase`/`wrgsbase`, `r15`, `x28`, `x18`, or
    `TPIDR_EL0` accesses and zero per-thread TC attachment. Calling before `alien_lib_init()` or while
    `alien_last_error()` is set routes automatically through `xa_lf_slow_alien_*` for lazy initialization or
    error clearing.
  - **Windows x64 (`x86-64-pc-windows-msvc`) and Wasm32 (`wasm32`):** Fall back cleanly through their general export trampolines (`rt_ffi_zc_*`). Wasm32 additionally validates every `(ptr, len)` and `(ptr, cap)` span against live linear memory `[4096, memory.size * 65536]` (rejecting the reserved first 4 KiB page `[1, 4096)` as well as out-of-bounds spans), returning `-1` without trapping.
  - **Zero bloat when unused:** Programs and `--lib` libraries that do not import `crypto_cabi`, call the `ffi-*` crypto builtins, or call managed `crypto/hkdf-expand` / `crypto/hkdf-expand-label` (which share `rt_zc_hkdf_sha256_*`) link zero `rt_zc_*` or `rt_ffi_zc_*` symbols, and single-algorithm users shake out unused algorithms.
- **Constant-time check coverage:**
  - **Runtime kernels (`alien-ir-verify --air-file <dump> --ct-rt --ct-check`):** All 40 live zero-copy
    runtime kernels (`rt_zc_aes{128,256}_gcm_{seal,open,open_noclobb}_ctx`,
    `rt_zc_chacha20_poly1305_{seal,open,open_noclobb}_ctx`, `rt_zc_aes{128,256}_ecb_block_raw`,
    `rt_zc_aes{128,256}_ecb_ctx_{init,encrypt_block,hp_mask,wipe}`,
    `rt_zc_aes{128,256}_gcm_ctx_{init,seal_ctx,open_ctx,open_noclobb_ctx,wipe}`,
    `rt_zc_hkdf_sha256_{extract,expand,expand_label}_raw`, `rt_zc_chacha20_{block,hp_mask,xor}_raw`,
    `rt_zc_sha256_raw`, `rt_zc_hmac_sha256{,_trunc}_raw`, `rt_w1d_aead_tag_eq`, `rt_zc_zero_bytes`) pass
    Level A (AIR-L) and Level B (post-RA MIR) at both `-O1` and `-O2` on both x86-64 and AArch64
    (`160/160`), treating key, nonce, AAD, plaintext/ciphertext, message, sample, tag, and output buffer
    contents as secret (`p` / `c[...]`) and only lengths, pointers, counters, and return codes as public.
    Scalar `l.select` lowers branchlessly (`cmovcc` on x86-64 even under spills, `csel` on AArch64), and
    software AEAD open paths use branchless masked updates.
  - **C-ABI entry shims (`alien-ir-verify --ct-leaf <obj.o>`):** Audits all 114 C-ABI shims (`38` exports x
    `3`: `alien_*`, `xa_lf_fast_alien_*`, `xa_lf_slow_alien_*`) plus the 5 AArch64 outlined/TC trampoline
    helpers and every linked hardware leaf directly from `-g` ELF object bytes across `--lib-tc=gs`,
    `--lib-tc=r15`, and `aarch64-linux`, checking TC-free fast-path isolation, exact incoming stack-arg read
    windows, catch-handler reachability, and zero secret dereferences, branches, or TCB stores.

```bash
# Build a zero-copy C-ABI static library (supports --lib-tc=gs or --lib-tc=r15)
./build/alien -O2 --lib --lib-tc=gs --strict-types --strict-c-abi --verify-ir \
  --file lib/secret_mods/crypto_cabi.aln --out-obj libalien_crypto.o
ar rcs libalien_crypto.a libalien_crypto.o

# Link from C with lib/crypto_cabi.h
cc -std=c11 -O3 -Ilib app.c libalien_crypto.a -pthread -o app
```
