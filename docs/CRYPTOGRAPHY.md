# Alien Cryptography: Architecture, Assurance & Security Disclaimers

Alien ships a self-contained, zero-dependency cryptography stack written directly in Alien (plus hardware-dispatched SHA-256/HMAC-SHA256 in the portable Alien-S runtime). This page explains why Alien uses pure native cryptography, what the current implementation does well, the exact assurance status of every primitive in today's codebase, and the **explicit security disclaimers and current limitations** you should evaluate before deploying it in production.

> **Related docs:** [README](../README.md) · [Crypto Design Spec](ALIEN-CRYPTO-DESIGN.md) · [Verification & Security](verification-and-security.md) · [Multi-Target & FFI v2](MULTI-TARGET.md) · [ACR Runtime](ACR.md) · [API Reference](api-reference.md) · [Opt-in `lib/exp/` Catalog](../lib/exp/README.md)

## Table of Contents

1. [Overview: Why Alien Uses Pure Zero-Dependency Cryptography](#1-overview-why-alien-uses-pure-zero-dependency-cryptography)
2. [What Alien Crypto Does Well](#2-what-alien-crypto-does-well)
3. [Primitive-by-Primitive Assurance Matrix](#3-primitive-by-primitive-assurance-matrix)
4. [Important Security Disclaimers & Current Limitations](#4-important-security-disclaimers--current-limitations)
5. [Quickstart Examples & Verification Commands](#5-quickstart-examples--verification-commands)

---

## 1. Overview: Why Alien Uses Pure Zero-Dependency Cryptography

Alien's core design invariant is **zero external dependencies** across compilation, linking, and runtime execution:

- **Zero OpenSSL / BoringSSL across all 10 targets**: Static Linux ELF64 executables (`x86-64-linux`, `aarch64-linux`) are fully libc-free. Library and archive targets (`--lib` on Linux, Apple Mach-O `aarch64-apple-darwin`/`aarch64-apple-ios`/`aarch64-apple-ios-sim`, Android NDK `aarch64-linux-android`/`x86-64-linux-android`, Windows COFF64 `x86-64-pc-windows-msvc`, and WebAssembly `wasm32-unknown-unknown`/`wasm32-wasi`) link only the platform system library (`libc`/`pthread`, `libSystem`, Bionic `libc.so`, or Windows system DLLs), never an external crypto library. Every target compiles the exact same pure-Alien crypto modules with no OpenSSL ABI mismatch or dynamic `.so`/`.dylib` version drift.
- **Static `--caps none --strict-types` capability isolation**: The core cryptographic libraries ([`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/exp/crypto_field25519.aln`](../lib/exp/crypto_field25519.aln), [`lib/exp/crypto_hash.aln`](../lib/exp/crypto_hash.aln), [`lib/exp/asn1.aln`](../lib/exp/asn1.aln), and [`lib/exp/webauth.aln`](../lib/exp/webauth.aln)) compile under `--caps none --strict-types`. The compiler statically proves they perform zero filesystem, network, process-exec, or FFI I/O.
- **Native speed without external assembly or C**:
  - Compile-time unrolled macro kernels for ChaCha20 (`chacha20-double-round` / `chacha20-unrolled-xor64`), Karatsuba GHASH (`ghash-karatsuba-step`), and 25519 field arithmetic (`fp-wide` / `fp-carry` in [`lib/exp/crypto_field25519.aln`](../lib/exp/crypto_field25519.aln)) keep state in unboxed machine registers with minimal per-block allocation.
  - Five 51-bit radix limbs using widening `fxmulhi` (`floor(a * b / 2^60)`) implement `GF(2^255 - 19)` multiplication, squaring, and inversion with a fixed carry schedule.
  - A compile-time radix-16 fixed-base comb table (`ed-comb-table-lit`, 26,880 bytes in affine Niels form) accelerates Ed25519 key generation and signing (and X25519 base-point multiplication in [`lib/acr_tls.aln`](../lib/acr_tls.aln); `exp.crypto/x25519-base` uses the Montgomery ladder with `u = 9`).
  - Hardware SHA-NI (`rt_sha256_blocks_shani` in [`src/xa_comp_mod_tramp.aln`](../src/xa_comp_mod_tramp.aln) and [`src/xa_air_rt_w1_data_str.aln`](../src/xa_air_rt_w1_data_str.aln)) accelerates runtime `sha256` and `hmac-sha256` on x86-64 CPUs with SHA-NI, with a portable scalar fallback (`rt_w1d_sha256_block_scalar`) elsewhere.
- **Direct Lean 4 formal verifiability**: Because the cryptographic core is pure and immutable, functions map directly to mathematical functions in Lean 4 without modeling C pointer aliasing, manual `malloc`/`free` framing, or signed-integer undefined behavior.

---

## 2. What Alien Crypto Does Well

### Strict Canonical RFC Enforcement

Alien's cryptographic primitives fail closed on non-canonical encodings, malformed inputs, and malleable signatures:

- **X25519 (RFC 7748)**: Applies RFC 7748 scalar clamping (`x25519-clamp-scalar`), ignores bit 255 on u-coordinate decode (`fp-load`), and rejects all-zero low-order shared secrets in constant time (`x25519` in [`lib/exp/crypto.aln`](../lib/exp/crypto.aln)).
- **Ed25519 (RFC 8032)**: Enforces strict canonical signature verification (`ed25519-verify`): `0 <= S < L` (`ed-scalar-lt-l`), canonical `y < p` decoding, rejection of non-zero sign bits when `x = 0` (`ed-decode-point`), and explicit `[8]P = O` small-order torsion point rejection on both `R` and `A` (`ed-small-order-p`).
- **ChaCha20 & ChaCha20-Poly1305 AEAD (RFC 8439)**: Enforces 32-bit block counter bounds and rejects counter wrap (`chacha20-check-inputs`), and strictly verifies the 16-byte Poly1305 tag in constant time before decrypting any plaintext (`chacha20-poly1305-open`).
- **TLS 1.3 (RFC 8446)**: [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`lib/acr_tls_asn1.aln`](../lib/acr_tls_asn1.aln), and [`lib/acr_tls_msg.aln`](../lib/acr_tls_msg.aln) implement `TLS_AES_128_GCM_SHA256` (0x1301) and `TLS_CHACHA20_POLY1305_SHA256` (0x1303) with ALPN negotiation, mutual TLS (mTLS) client authentication, X.509 v3 `BasicConstraints`, `KeyUsage`, `ExtendedKeyUsage`, `NameConstraints`, and RFC 6125 SAN/IP hostname validation, plus 64-bit record sequence nonce-exhaustion guards (`tls-seq-ok`) that fail closed before wrapping.
- **TLS 1.3 single-owner record state (M4)**: reads and writes consume one shared socket epoch. Only the latest state can authenticate buffered input, seal a record, or transfer ownership. ACR resumes short socket sends from the exact unsent suffix of the sealed ciphertext. A failed write with an unknown offset closes the socket rather than retrying or resealing. `tls-split` ([`lib/acr_grpc_tls.aln`](../lib/acr_grpc_tls.aln)) retires the original epoch in one atomic transition. Old handles cannot read, write, close, or split the handed-off connection.
- **TLS 1.3 record budgets (RFC 8446 5.5)**: Alien applies a conservative per-key limit of `2^23` records for AES-128-GCM and `2^36` for ChaCha20-Poly1305. Both writers reserve the final allowed record for `KeyUpdate` or a terminal alert, and both readers reject records once the limit is reached.
- **TLS 1.3 trust (fail closed)**: `acr-tls-connect` and the HTTPS helpers trust only the system CA bundle with RFC 6125 DNS/IP identity checks; `acr-tls-connect-opts` refuses to connect without `'ca-pem` or `'pin` unless `'insecure-skip-verify` is set, and the explicitly unauthenticated client is `acr-tls-connect-insecure`.
- **TLS 1.3 `X25519MLKEM768` (`0x11EC`)**: servers enable and prefer the hybrid group by default (HelloRetryRequest when a client lists it without a share); clients offer it with `'groups "x25519mlkem768,x25519"`. The shares and the 64-byte secret come from [`lib/exp/crypto_mlkem.aln`](../lib/exp/crypto_mlkem.aln); interop with OpenSSL 3.5 `s_server` / `s_client -groups X25519MLKEM768` is tested in [`tests/acr/t_m4_tls_hardening.aln`](../tests/acr/t_m4_tls_hardening.aln).
- **Strict Codecs (RFC 4648)**: Hex, Base64, Base64url, and unpadded Base64url decoders in [`lib/exp/crypto.aln`](../lib/exp/crypto.aln) reject odd lengths, invalid characters, bad padding, and non-canonical trailing bits.

### Branch-Free, Table-Free Masked Core Paths

- **X25519 Montgomery ladder** (`x25519-ladder`): Uses bit-masked constant-time conditional swaps (`fp-select` / `fp-mask`) and fixed-length 255-step execution.
- **Ed25519 fixed-base scalar multiplication** (`ed-scalarmult-base`): Walks the compile-time radix-16 comb using full masked row scans and masked sign selection (`ed-comb-madd`), avoiding secret-dependent branches or table indices.
- **ChaCha20, Poly1305 & GHASH**: ChaCha20 operates purely on unboxed ARX words; Poly1305 (`poly1305-finish`) selects `h` vs `h - (2^130 - 5)` branch-free via bit masks; GHASH (`ghash-karatsuba-step`) uses table-free Karatsuba carry-less integer multiplication.
- **Constant-time tag/MAC comparisons**: `ct-eq` ([`lib/exp/crypto.aln`](../lib/exp/crypto.aln)), `bytes-ct-eq` ([`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln)), and `rt_w2p_ct_eq` ([`src/xa_air_rt_w2_par_tcp.aln`](../src/xa_air_rt_w2_par_tcp.aln)) accumulate XOR differences across the full length without early exit on mismatch.

### Planned Formal Verification & Hardening Roadmap (Not Yet Implemented)

Today's repository verifies cryptography through RFC test vectors, negative security tests, OpenSSL 3.x TLS interoperability tests, and QUIC/HTTP2 protocol state-machine proofs ([`bench/verify/acr/QuicH2Safety.lean`](../bench/verify/acr/QuicH2Safety.lean)). The following deeper assurance tracks are **planned (not yet implemented in the repository)**:

- **Mechanized Lean 4 primitive proofs (`0 sorry`, planned)**: Proving field arithmetic limb bounds and reduction soundness (`GF(2^255 - 19)`), Poly1305/AEAD invariants, Ed25519 group laws, and TLS 1.3 handshake/nonce state-machine invariants under `bench/verify/crypto/`.
- **Post-Quantum Cryptography & Hybrid Key Exchange (planned, not yet landed on `main`)**: Aligned with **NIST IR 8547** (Oct 2026 transition guidance), **FIPS 202** (SHA-3/SHAKE), **FIPS 203** (ML-KEM-768/1024), **FIPS 204** (ML-DSA-44/65/87), **IETF RFC 9881/9935/9964**, **TLS 1.3 `X25519MLKEM768`** (`0x11EC`, `draft-ietf-tls-ecdhe-mlkem-05`), and **SSH `mlkem768x25519-sha256`** (`draft-ietf-sshm-mlkem-hybrid-kex-10`) -- verified differentially against OpenSSL 3.5+ and proved in Lean 4 (NTT, Barrett/Montgomery reduction mod 3329/8380417, FIPS 203 modulus validation, and constant-time Fujisaki-Okamoto implicit rejection).
- **Differential fuzzing against OpenSSL (planned)**: Automated cross-checking of Alien primitives against OpenSSL on randomized and adversarial edge-case inputs (today, OpenSSL is used only in TLS/key interop tests).
- **Statistical timing checks (`dudect`, planned)**: Measuring secret-dependent timing variance on compiled native binaries to catch regressions in both source and compiler codegen.

---

## 3. Primitive-by-Primitive Assurance Matrix

The table below reflects the **exact state of today's repository**, distinguishing constant-time paths from paths that currently use variable-time arithmetic or table lookups.

| Primitive | Standard / RFC | Module | Capabilities | Constant-Time Status | Formal Verification & Testing Status |
|---|---|---|---|---|---|
| **SHA-256** | FIPS 180-4 / RFC 6234 | Builtin `sha256` ([`src/xa_air_rt_w1_data_str.aln`](../src/xa_air_rt_w1_data_str.aln)), [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/exp/crypto_hash.aln`](../lib/exp/crypto_hash.aln) | Pure (`--caps none`) | Constant-time over block data (x86-64 SHA-NI `rt_sha256_blocks_shani` + scalar ARX fallback) | Verified against FIPS 180-4 vectors in [`tests/exp_crypto_test.aln`](../tests/exp_crypto_test.aln) & runtime test suite across `-O1`/`-O2`/GC64K/AArch64 |
| **HMAC-SHA256** | RFC 2104 / RFC 4231 | Builtin `hmac-sha256`, [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/exp/crypto_hash.aln`](../lib/exp/crypto_hash.aln) | Pure (`--caps none`) | Constant-time compression; pair with `ct-eq` / `bytes-ct-eq` for tag verification | All 7 RFC 4231 vectors in [`tests/exp_crypto_test.aln`](../tests/exp_crypto_test.aln); runtime TCP auth checks |
| **SHA-512 / HMAC-SHA512** | FIPS 180-4 / RFC 4231 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln) | Pure (`--caps none`) | Constant-time ARX over block data (split 32-bit lanes in fixnums) | FIPS 180-4 & all 7 RFC 4231 vectors in [`tests/exp_crypto_test.aln`](../tests/exp_crypto_test.aln) |
| **SHA-1** *(legacy/compat only)* | FIPS 180-4 / RFC 3174 | [`lib/exp/crypto_hash.aln`](../lib/exp/crypto_hash.aln) | Pure (`--caps none`) | Constant-time ARX; **cryptographically broken for collision resistance** (use only for legacy formats like Git/WebSocket) | Tested in hash/Git/WebSocket suites |
| **HKDF-SHA256** | RFC 5869 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln) | Pure (`--caps none`) | Constant-time over fixed output length (bounded `L <= 255 * 32`) | All 3 RFC 5869 vectors + length-bound rejections in [`tests/exp_crypto_test.aln`](../tests/exp_crypto_test.aln) |
| **PBKDF2-HMAC-SHA256** | RFC 8018 (PKCS #5) | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln) | Pure (`--caps none`) | Constant-time for fixed `(password-len, salt-len, iterations, dklen)` | RFC 8018; RFC 6070 inputs with published SHA-256 outputs + parameter validation in [`tests/exp_crypto_test.aln`](../tests/exp_crypto_test.aln) |
| **ChaCha20** | RFC 8439 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure (`--caps none`) | Branch-free, table-free ARX; enforces u32 counter-wrap check | RFC 8439 test vectors + counter-overflow tests in [`tests/exp_crypto_test.aln`](../tests/exp_crypto_test.aln) |
| **Poly1305** | RFC 8439 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure (`--caps none`) | Branch-free, table-free 5x26-bit limbs with masked final reduction | RFC 8439 test vectors in [`tests/exp_crypto_test.aln`](../tests/exp_crypto_test.aln); no Lean 4 proofs yet (planned) |
| **ChaCha20-Poly1305** | RFC 8439 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`lib/acr_quic.aln`](../lib/acr_quic.aln) | Pure (`--caps none`) | Branch-free, table-free; verify-before-decrypt with `ct-eq` / `bytes-ct-eq` | RFC 8439 AEAD vectors + 1-bit tamper rejections in [`tests/exp_crypto_test.aln`](../tests/exp_crypto_test.aln) & [`tests/acr/t21_acr_tls_https.aln`](../tests/acr/t21_acr_tls_https.aln) |
| **AES-128 / AES-256 (bitsliced)** | FIPS 197 | [`lib/exp/crypto_aes_ct.aln`](../lib/exp/crypto_aes_ct.aln) | Pure (`--caps none`) | **Constant-time**: table-free Boyar-Peralta S-box circuit on 3-block bit planes, masked-shift ShiftRows, planewise branch-free `xtime` MixColumns, bitsliced key schedule; no secret-indexed loads or secret branches | FIPS 197 B/C.1/C.3 + SP 800-38A + all 256 S-box entries + random parity vs a table reference + `dudect` Welch t-test in [`tests/crypto/aes_ct_test.aln`](../tests/crypto/aes_ct_test.aln); OpenSSL 3.x ECB/CTR diff-fuzz in [`tests/crypto/diff_openssl_fuzz.py`](../tests/crypto/diff_openssl_fuzz.py) |
| **AES-128-GCM** | FIPS 197 / NIST SP 800-38D | [`src/xa_air_rt_w1_data_aead.aln`](../src/xa_air_rt_w1_data_aead.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure builtins | AES-NI and PCLMULQDQ on supported x86-64; portable fallback uses an arithmetic S-box and masked GHASH. Both check the tag before decrypting. | NIST vectors, OpenSSL differential oracle, and live TLS/PSK interop in [`tests/acr/t62_acr_hw_aead_tls_psk.aln`](../tests/acr/t62_acr_hw_aead_tls_psk.aln) |
| **X25519** | RFC 7748 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/exp/crypto_field25519.aln`](../lib/exp/crypto_field25519.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure (`--caps none`) | Branch-free, table-free 5x51-bit Montgomery ladder (`fp-select`; `acr_tls` `x25519-base` also uses the masked fixed-base comb); CT low-order rejection | RFC 7748 vectors + 1,000-iteration test + low-order rejections in [`tests/exp_crypto_test.aln`](../tests/exp_crypto_test.aln); no Lean 4 proofs yet (planned) |
| **Ed25519** | RFC 8032 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/exp/crypto_field25519.aln`](../lib/exp/crypto_field25519.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln) | Pure (`--caps none`) | **CT signing**: fixed-base `[s]B` comb is masked/branch-free; scalar `mod L` reduction (`ed-reduce64-ct`, `ed-scalar-muladd-ct` in [`lib/exp/crypto_scalar25519.aln`](../lib/exp/crypto_scalar25519.aln)) is constant-time fixed-limb in both `exp.crypto` and `acr_tls` (`ed-sign-core`, `ed-hash-to-scalar`). Verification `[k]A` is intentionally vartime (public inputs). | All 5 RFC 8032 vectors + malleability, canonical decoding, and torsion rejections in [`tests/exp_crypto_test.aln`](../tests/exp_crypto_test.aln) |
| **ECDSA P-256** | FIPS 186-4 / SEC 2 / RFC 6979 | [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure core (exported via `acr_tls`) | **Variable-time**: signing currently uses BigInt / decimal-string arithmetic and a BigInt ladder (not side-channel hardened). Verification operates on public inputs. | RFC 6979 vectors, SEC1/PKCS8 parsing, and OpenSSL 3.x cross-verification in [`tests/acr/t34_acr_tls_mtls_aesgcm.aln`](../tests/acr/t34_acr_tls_mtls_aesgcm.aln) & [`tests/acr/t28_acr_tls_ca_p256.aln`](../tests/acr/t28_acr_tls_ca_p256.aln) |
| **RSA-PSS / PKCS1-v1.5 Verify** | RFC 8017 (verify only) | [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure core (exported via `acr_tls`) | Variable-time BigInt modular exponentiation (public certificate/signature verification only; no private-key RSA signing) | X.509 / TLS 1.3 certificate chain verification in [`tests/acr/t21_acr_tls_https.aln`](../tests/acr/t21_acr_tls_https.aln) & [`tests/acr/t_hunt4c_x509_usage.aln`](../tests/acr/t_hunt4c_x509_usage.aln) |
| **TLS 1.3 (and QUIC)** | RFC 8446 (and Alien QUIC subset) | [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`lib/acr_tls_msg.aln`](../lib/acr_tls_msg.aln), [`lib/acr_quic.aln`](../lib/acr_quic.aln) | `!io`, `!net`, `!fs-ro`, `!actors` (`--acr`) | Inherits cipher/signing CT status above; Finished/MAC checks use `bytes-ct-eq`; nonce-exhaustion guard (`tls-seq-ok`), runtime-enforced single-owner record state, one-shot split and RFC 8446 5.5 record budgets (TLS). TLS rejects all-zero X25519 shared secrets via `bytes-ct-eq`; QUIC (`lib/acr_quic.aln`) currently checks all-zero shared secrets with `equal` (non-CT). QUIC uses ChaCha20-Poly1305 across all packet spaces with a compact TLS 1.3-style Ed25519 handshake, so Alien QUIC peers interoperate only with other Alien peers (not RFC 9001 AES-GCM stacks). | [`tests/acr/t21_acr_tls_https.aln`](../tests/acr/t21_acr_tls_https.aln), [`tests/acr/t_m4_tls_hardening.aln`](../tests/acr/t_m4_tls_hardening.aln), [`tests/acr/t34_acr_tls_mtls_aesgcm.aln`](../tests/acr/t34_acr_tls_mtls_aesgcm.aln), [`tests/acr/t28_acr_tls_ca_p256.aln`](../tests/acr/t28_acr_tls_ca_p256.aln), [`tests/acr/t_hunt4c_x509_usage.aln`](../tests/acr/t_hunt4c_x509_usage.aln), and Lean 4 QUIC/H2 protocol safety ([`bench/verify/acr/QuicH2Safety.lean`](../bench/verify/acr/QuicH2Safety.lean)) |
| **ASN.1 / DER / X.509** | X.690 / RFC 5280 / RFC 6125 / RFC 7468 | [`lib/exp/asn1.aln`](../lib/exp/asn1.aln), [`lib/acr_tls_asn1.aln`](../lib/acr_tls_asn1.aln) | Pure (`--caps none` for `exp.asn1`; `!fs-ro` for system CA load) | Public certificate/wire parsing with strict byte, depth, and node bounds | Bounded DER/PEM/X.509 unit tests + TLS 1.3 path/SAN/KeyUsage/NameConstraints tests ([`tests/acr/t28_acr_tls_ca_p256.aln`](../tests/acr/t28_acr_tls_ca_p256.aln), [`tests/acr/t_hunt4c_x509_usage.aln`](../tests/acr/t_hunt4c_x509_usage.aln)) |
| **X.509 PKI / ECDSA P-256 sign / OpenSSH keys (`exp.x509`)** | RFC 5280 / RFC 6125 / RFC 6979 / RFC 8017 / RFC 4055 / OpenSSH `SSHSIG` | [`lib/exp/x509.aln`](../lib/exp/x509.aln), [`lib/exp/x509_crypto.aln`](../lib/exp/x509_crypto.aln), [`lib/exp/x509_ext.aln`](../lib/exp/x509_ext.aln), [`lib/exp/x509_verify.aln`](../lib/exp/x509_verify.aln), [`lib/exp/ssh_key.aln`](../lib/exp/ssh_key.aln), [`lib/exp/pem.aln`](../lib/exp/pem.aln) | Pure (`--caps none --strict-types`) | **P-256 signing and key derivation are constant-time by construction** (fixed 64-window ladder with complete projective formulas, masked table selection, branch-free field reduction, fixed-limb Montgomery arithmetic mod `n`; only the RFC 6979 candidate accept bit and the public signature are released), but they are not yet covered by CT-taint or `dudect` evidence. RSA and P-384/P-521 verification use variable-time BigInt on public inputs, bounded by RSA `3 <= e < 2^32` / 16,384-bit caps and a per-chain signature-work budget. | RFC 6979 vectors, Bleichenbacher/PKI hostile suite + 65,000 mutants, adversarial-review regressions, and live OpenSSL / `ssh-keygen` / system CA-bundle oracle in [`tests/exp_x509_test.aln`](../tests/exp_x509_test.aln), [`tests/exp_x509_hostile_test.aln`](../tests/exp_x509_hostile_test.aln), [`tests/exp_x509_regress_test.aln`](../tests/exp_x509_regress_test.aln), [`tests/exp_x509_oracle_test.aln`](../tests/exp_x509_oracle_test.aln) |
| **JWT / HOTP / TOTP** | RFC 7515 / RFC 7519 / RFC 4226 / RFC 6238 | [`lib/exp/webauth.aln`](../lib/exp/webauth.aln) | Pure (`--caps none`) | Uses `exp.crypto` HMAC-SHA256/512, Ed25519, and `ct-eq`; fixed signature widths and strict policy bounds | Tested in `exp.webauth` regression suite |
| **OS CSPRNG & wipeable secret storage** | getrandom(2) / `arc4random_buf` / `BCryptGenRandom` | Builtin `sys-random-bytes` ([`src/xa_air_rt_w1_sys.aln`](../src/xa_air_rt_w1_sys.aln)), [`lib/exp/crypto_secret.aln`](../lib/exp/crypto_secret.aln) (`csprng-bytes`, `SecretBuf`, `secret-wipe!`, `with-secret`) | `!fs-ro` (entropy), `!ffi` (`SecretBuf`), `!try` (`with-secret`) | `secret-ct-eq` / `secret-ct-eq-bytes` scan the full public length with no data-dependent branch | Entropy, lifecycle, smaps flag, unmap-on-error and `-O2` disassembly checks in [`tests/crypto/csprng_secret_test.aln`](../tests/crypto/csprng_secret_test.aln) across `-O1`/`-O2`/GC64K/AArch64 |
| **SCRAM-SHA-256** | RFC 5802 / RFC 7677 | [`lib/exp/db/acr_pg_auth.aln`](../lib/exp/db/acr_pg_auth.aln) | Pure verification core (`scram-verify-and-sign`); `!io`/`!net` handshake | Constant-time `ClientProof` check via `exp.crypto/ct-eq`; iteration cap `[1, 1000000]` against CPU DoS | Tested in AlienDB PostgreSQL v3.0 wire & `pg8000` real-client suites |

---

## 4. Important Security Disclaimers & Current Limitations

Please read these disclaimers carefully before using Alien's built-in cryptography in security-critical deployments:

### 1. No Independent External Cryptographic Audit Yet

Alien's cryptography stack is hand-rolled and undergoes internal RFC-vector testing, OpenSSL TLS interoperability testing, and adversarial red-team review, but it has **NOT yet undergone an independent third-party cryptographic audit** by a specialized external security firm.

### 2. Not FIPS 140-3 or Common Criteria Validated

Alien's built-in primitives are **not** FIPS 140-3, FIPS 140-2, or Common Criteria validated. Do not claim regulatory FIPS compliance using Alien's built-in cryptography.

### 3. Known Side-Channel Gaps (Explicitly Tracked & Actively Being Closed)

The following concrete side-channel limitations exist in today's codebase:

- **AEAD compiler output is not formally constant-time verified**: The runtime AES and ChaCha20-Poly1305 paths avoid secret-indexed lookups and verify the full tag before decryption. Known-answer tests and OpenSSL differential tests check correctness, not timing behavior.
- **ECDSA P-256 signing is currently variable-time**: [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln) implements `ecdsa-p256-sign-impl` using variable-time arbitrary-precision BigInt / decimal-string arithmetic. Prefer **Ed25519** for signing until fixed-limb constant-time P-256 lands.
- **Compiler `-O2` codegen is not yet universally verified constant-time**: Even when source code is written branch-free with bitwise masks, optimizing compiler passes across x86-64, AArch64, and `wasm32` are not yet proven free of secret-dependent branch introduction or value-dependent instruction timing. MIR-level constant-time taint verification is planned (not yet implemented on `main`).
- **Post-Quantum Cryptography (PQC) is opt-in on TLS clients**: TLS 1.3 key exchange supports `X25519MLKEM768` (servers prefer it when offered; clients opt in with `'groups`), but certificate signatures remain classical (Ed25519 / P-256 / RSA), and the `acr_tls` client defaults to X25519 only. The ML-KEM constant-time claims are those of [`lib/exp/crypto_mlkem.aln`](../lib/exp/crypto_mlkem.aln); no CT-taint or `dudect` evidence covers the TLS server encapsulation path yet.

### 4. Garbage-Collected Memory & Secret Zeroization

Alien strings (`str`) are immutable and managed by Alien's two-generation copying garbage collector (Cheney nursery + old generation). Consequently:

- Private keys, seeds, passwords, and session keys stored in `str` **cannot be deterministically zeroized** (`explicit_bzero` / `memset_s`) when a function returns.
- Copying GC collections may leave stale copies of key material in nursery/old-generation heap pages or core dumps until those pages are overwritten or unmapped.

**Opt-in wipeable storage (`SecretBuf`, [`lib/exp/crypto_secret.aln`](../lib/exp/crypto_secret.aln))**: key bytes can instead live in a `SecretBuf`, which is never part of the GC heap:

- `secret-new` / `secret-from-bytes` / `secret-random` allocate through the `ffi-secret-alloc` builtin: a private anonymous, page-aligned mapping that the collector never scans, copies or compacts. On Linux it is marked `MADV_DONTDUMP` (left out of core dumps) and `MADV_WIPEONFORK` (a forked child sees zero bytes), both best-effort; on Apple and Windows those hints are no-ops.
- `secret-wipe!` and `secret-free!` clear the bytes with the `ffi-zeroize!` builtin. Its runtime routine (`rt_ffi_zeroize`, [`src/xa_air_rt_pal_ffi.aln`](../src/xa_air_rt_pal_ffi.aln)) writes zeros with release-ordered AIR stores (`l.store.rel`, which no AIR pass merges, sinks or deletes) and ends with a full fence, so dead-store elimination cannot drop a wipe that no later code reads, even right before the unmap. [`tests/crypto/csprng_secret_test.aln`](../tests/crypto/csprng_secret_test.aln) disassembles an `-O2 -g` build with `objdump -d` and checks that the callers still branch to `rt_ffi_zeroize` and that it keeps its zero stores and its fence.
- `with-secret` / `with-secret-from` run a function on a fresh buffer and wipe and unmap it on return and on error (the error is re-raised).
- Each handle carries a random 56-bit cookie that is mirrored in a header inside the mapping; every accessor checks it, so a stale handle whose address was re-used by a later mapping is rejected.

**Scope of the guarantee**: only the `SecretBuf` pages are wiped. Bytes copied into GC `str` values (the input of `secret-from-bytes`, the output of `secret-to-bytes`, the transient `csprng-bytes` chunks of `secret-random`, and any `str` passed to the existing `exp.crypto` / `acr_tls` APIs), register residue and stack spill slots are not erased. The pages are not `mlock`ed and can be written to swap. `SIGKILL`, a crash or `exit` without `secret-free!` skips the wipe (the kernel still discards the pages, and `MADV_DONTDUMP` keeps them out of core files). Using a handle after `secret-free!` while its address is still unmapped faults (fail-stop) instead of reading other memory.

### 5. OS Entropy Source Unification

- Alien's portable runtime PAL (`rt_pal_getrandom` in [`src/xa_air_rt_pal.aln`](../src/xa_air_rt_pal.aln) and [`src/xa_air_rt_pal_win.aln`](../src/xa_air_rt_pal_win.aln)) calls the native OS CSPRNG on each platform: Linux/Android `getrandom(2)` (syscall 318 on x86-64, 278 on AArch64), Apple `arc4random_buf`, and Windows `BCryptGenRandom` (system-preferred RNG, chunked, any non-zero status fails).
- The `sys-random-bytes` builtin (`rt_b_sys_random_bytes`, up to 256 bytes per call, `!fs-ro`) loops until every byte is filled, retries `EINTR` (`-4`) and short reads, and raises on any other error. It never falls back to a clock or a userspace PRNG.
- Every key, seed, nonce and challenge in the TLS 1.3 (`lib/acr_tls.aln`: ephemeral X25519 keys, hello randoms, self-signed certificate seeds), QUIC (`lib/acr_quic_wire.aln` `random-seed`), WebSocket (`lib/acr_ws_wire.aln` `acr-ws-rand-bytes`), AlienDB mTLS RPC (`lib/exp/db/acr_mtls.aln`) and PostgreSQL SCRAM (`lib/exp/db/acr_pg_auth.aln`) paths now calls `sys-random-bytes` directly, replacing the earlier Linux-only `/proc/sys/kernel/random/uuid` reads. `csprng-bytes` in [`lib/exp/crypto_secret.aln`](../lib/exp/crypto_secret.aln) serves any length up to 64 MiB in 256-byte chunks.
- Fork safety: there is no userspace entropy pool, buffer or seed anywhere in these paths, so a forked child (or any child process) always draws fresh kernel bytes and can never replay its parent's stream.
- Remaining non-key uses: the runtime seeds its symbol-table hash from `getrandom` with a fixed fallback (hash flooding resistance only, never key material), and the `alien` CLI names its staging files from a procfs UUID (an unpredictable name, not a key) and uses a private `mktemp -d` directory when that read fails. The pure `exp.crypto*` modules take every random input (keys, `d`/`z`/`m` seeds, nonces) as an explicit argument, and `lib/acr_chaos.aln`'s SplitMix64 is a deterministic simulation PRNG, not a key source.

### 6. When to Use Alien Built-In Crypto vs. External Libraries

| Scenario | Recommended Choice |
|---|---|
| Zero-dependency static Linux binaries, `wasm32`, or mobile `--lib` archives | **Alien built-in (`exp.crypto` / `acr_tls`)** is a strong fit: single-binary portability, `--caps none` isolation, and strict RFC canonical checks. |
| Pure verifiable business logic (hashing, HMAC, HKDF, AEAD, Ed25519/X25519) | **Alien built-in (`exp.crypto`)** with `--caps none --strict-types` and ChaCha20-Poly1305 / Ed25519. |
| Regulatory FIPS 140-3 / Common Criteria compliance required | **External FIPS-validated library / proxy** (e.g. BoringSSL, OpenSSL FIPS provider, or a dedicated TLS termination proxy, or bind via Alien FFI v2 in [Multi-Target & C-ABI](MULTI-TARGET.md)). |
| Mandated independent third-party crypto audit | **External audited library / proxy** until Alien completes an independent external audit. |
| Multi-tenant hosts exposed to co-resident local cache-timing attackers | **External hardened library / proxy** (or strictly ChaCha20-Poly1305 + Ed25519 once CT scalar reduction and MIR CT verification complete, keeping long-lived keys in `SecretBuf`). |

---

### 7. TLS 1.3 PSK session tickets

Server resumption is opt-in: use `'session-tickets` for a fresh random key per server configuration, or supply `'ticket-key` with a high-entropy 32-byte secret. Configurations that request a client certificate do not issue or accept tickets. There is no 0-RTT. Use `acr-tls-connect-opts` and retain the value from `acr-tls-take-ticket` after a successful application read. Supply it as `'session-ticket` on a later connection using the same endpoint, trust policy, credentials and ALPN configuration. Treat it as a credential: it contains a resumption PSK and must not be logged, shared, or accepted from untrusted storage. The server rejects expired tickets and ignores tickets with inconsistent advertised age; a bad binder on an eligible ticket aborts the connection.

## 5. Quickstart Examples & Verification Commands

### Pure End-to-End Example (`--caps none --strict-types`)

The following complete program performs RFC 7748 X25519 key agreement, RFC 5869 HKDF-SHA256 key derivation, RFC 8439 ChaCha20-Poly1305 authenticated encryption, and RFC 8032 Ed25519 signing/verification with zero I/O capabilities:

```lisp
(import exp.crypto :as c)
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

### Running the Crypto Test & Verification Gates

```bash
# 1. Pure RFC vector & edge-case suite for exp.crypto (203 checks, --caps none --strict-types)
./build/alien --caps none --strict-types --lib-dir lib -O2 --file tests/exp_crypto_test.aln --run main

# 2. Same suite at -O1 to verify -O1 == -O2 parity
./build/alien --caps none --strict-types --lib-dir lib -O1 --file tests/exp_crypto_test.aln --run main

# 2b. Bitsliced AES KATs + differential parity (pure) and dudect timing sanity
./build/alien --strict-types --lib-dir lib -O2 --file tests/crypto/aes_ct_test.aln --bin /tmp/aes_ct_test
/tmp/aes_ct_test --call main && /tmp/aes_ct_test --call dudect

# 3. ACR TLS 1.3 + HTTPS + OpenSSL interop & NIST AES-128-GCM / RFC 6979 ECDSA / mTLS suites
./build/alien --acr --lib-dir lib -O2 --file tests/acr/t21_acr_tls_https.aln --run main
./build/alien --acr --lib-dir lib -O2 --file tests/acr/t34_acr_tls_mtls_aesgcm.aln --run main
# (Or run the full ACR test suite via ./tests/acr/run-acr-tests.aln)

# 4. OS CSPRNG + SecretBuf lifecycle + -O2 wipe disassembly (objdump / qemu-aarch64 optional, [SKIP] if absent)
./build/alien-run --lib-dir lib tests/crypto/csprng_secret_test.aln

# 5. Full formal verification suite (Lean 4 kernel checks, 0 sorry)
make verify
```

### Constant-Time Taint Verification (`--ct-check`)

`alien-ir-verify --ct-check <fn>:<i,j,...>` checks that the named function never lets a secret parameter reach a
timing sink. It runs two analyses over the compiler's own output and fails closed on anything it does not model:

- **Level A** ([`tools/ir_verify/xa_irv_ct_air.aln`](../tools/ir_verify/xa_irv_ct_air.aln)) works on target-independent
  AIR-L. It tracks a `(value-taint, region-set)` lattice with known bits, a conservative region store for heap
  content and interprocedural call contexts.
- **Level B** ([`tools/ir_verify/xa_irv_ct.aln`](../tools/ir_verify/xa_irv_ct.aln)) works on the final post-RA x86-64
  MIR. It tracks physical registers, `RFLAGS`, exact stack spill slots and the same region store.

Both levels reject the following:

- Secret branch conditions (`br`/`jcc` on secret `RFLAGS`, including `cmp`, `setcc`, `jcc` chains), secret `switch`
  indices and indirect jumps or calls.
- Secret base or index registers in memory operands (table lookups).
- Secret `div`/`idiv`/`sdiv`/`srem` operands and secret variable shift counts (`cl`).
- Secret allocation lengths and secret floating-point operands.
- Runtime helpers without an audited CT summary. Level B rejects them unconditionally, with no blind whitelist.
- Unmodeled opcodes.

`cmovcc`, `setcc`, `adc` and `sbb` are allowed, and their results carry the flags' taint.

Write the specification as follows:

- Each secret index may carry a type precondition: `s` for a string with secret bytes, `v` for an i64-vec with secret
  elements, or `x` for a secret fixnum. Without a suffix, the AIR-L parameter facts decide. An unknown kind is
  treated as a secret value with secret content.
- `--ct-declassify <fn>` allows secret branches in `<fn>` only when both targets do nothing but select and return
  constants, for example the 1-bit result of `bytes-ct-eq` after the full scan.

```bash
build/alien-ir-verify --file prog.aln --ct-check ed-reduce64-ct:0s --ct-check ct-select-bytes:0x,1s,2s
build/alien-ir-verify --file prog.aln --ct-check bytes-ct-eq:0s,1s --ct-declassify bytes-ct-eq-loop
build/alien-run tests/crypto/ct_taint_test.aln   # real CT functions at -O1/-O2 plus negative cases
```

The analysis assumes the following:

- Memory accesses stay in bounds.
- Object header and length words are below `2^60`.
- Indices are non-negative only where a dominating unsigned bounds check against a non-negative length proves it.
- Arguments are passed in registers. Secret parameters at index 6 or above are not modeled at Level B.
- AArch64 and `wasm32` post-RA code is not assessed.
