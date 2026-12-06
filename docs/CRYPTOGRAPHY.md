# Alien Cryptography: Architecture, Assurance & Security Disclaimers

Alien ships a self-contained, zero-dependency cryptography stack written directly in Alien (plus hardware-dispatched SHA-256/HMAC-SHA256, AES-128-GCM, and AVX2 ChaCha20-Poly1305 in the portable Alien-S runtime). This page explains why Alien uses pure native cryptography, what the current implementation does well, the exact assurance status of every primitive in today's codebase, the **explicit security disclaimers and current limitations** you should evaluate before deploying it in production, and the canonical `make verify-crypto` CI gate.

> **Related docs:** [README](../README.md) · [Crypto Design Spec](ALIEN-CRYPTO-DESIGN.md) · [Verification & Security](verification-and-security.md) · [Multi-Target & FFI v2](MULTI-TARGET.md) · [ACR Runtime](ACR.md) · [API Reference](api-reference.md) · [Opt-in `lib/exp/` Catalog](../lib/exp/README.md)

## Table of Contents

1. [Overview: Why Alien Uses Pure Zero-Dependency Cryptography](#1-overview-why-alien-uses-pure-zero-dependency-cryptography)
2. [What Alien Crypto Does Well](#2-what-alien-crypto-does-well)
3. [Primitive-by-Primitive Assurance Matrix](#3-primitive-by-primitive-assurance-matrix)
4. [Important Security Disclaimers & Current Limitations](#4-important-security-disclaimers--current-limitations)
5. [Quickstart Examples & Verification Commands](#5-quickstart-examples--verification-commands)
6. [The `make verify-crypto` Gate](#6-the-make-verify-crypto-gate)

---

## 1. Overview: Why Alien Uses Pure Zero-Dependency Cryptography

Alien's core design invariant is **zero external dependencies** across compilation, linking, and runtime execution:

- **Zero OpenSSL / BoringSSL across all 10 targets**: Static Linux ELF64 executables (`x86-64-linux`, `aarch64-linux`) are fully libc-free. Library and archive targets (`--lib` on Linux, Apple Mach-O `aarch64-apple-darwin`/`aarch64-apple-ios`/`aarch64-apple-ios-sim`, Android NDK `aarch64-linux-android`/`x86-64-linux-android`, Windows COFF64 `x86-64-pc-windows-msvc`, and WebAssembly `wasm32-unknown-unknown`/`wasm32-wasi`) link only the platform system library (`libc`/`pthread`, `libSystem`, Bionic `libc.so`, or Windows system DLLs), never an external crypto library. Every target compiles the exact same pure-Alien crypto modules with no OpenSSL ABI mismatch or dynamic `.so`/`.dylib` version drift.
- **Static `--caps none --strict-types` capability isolation**: All 12 core pure cryptographic modules ([`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/exp/crypto_field25519.aln`](../lib/exp/crypto_field25519.aln), [`lib/exp/crypto_scalar25519.aln`](../lib/exp/crypto_scalar25519.aln), [`lib/exp/crypto_hash.aln`](../lib/exp/crypto_hash.aln), [`lib/exp/crypto_aes_ct.aln`](../lib/exp/crypto_aes_ct.aln), [`lib/exp/crypto_sha3.aln`](../lib/exp/crypto_sha3.aln), [`lib/exp/crypto_mlkem_ntt.aln`](../lib/exp/crypto_mlkem_ntt.aln), [`lib/exp/crypto_mlkem.aln`](../lib/exp/crypto_mlkem.aln), [`lib/exp/crypto_mldsa_ntt.aln`](../lib/exp/crypto_mldsa_ntt.aln), [`lib/exp/crypto_mldsa.aln`](../lib/exp/crypto_mldsa.aln), [`lib/exp/crypto_slhdsa.aln`](../lib/exp/crypto_slhdsa.aln), and [`lib/exp/crypto_hpke.aln`](../lib/exp/crypto_hpke.aln)), along with [`lib/exp/asn1.aln`](../lib/exp/asn1.aln), [`lib/exp/x509.aln`](../lib/exp/x509.aln), [`lib/exp/ssh_key.aln`](../lib/exp/ssh_key.aln), [`lib/exp/noise.aln`](../lib/exp/noise.aln), [`lib/exp/age.aln`](../lib/exp/age.aln), [`lib/exp/argon2.aln`](../lib/exp/argon2.aln), [`lib/exp/bech32.aln`](../lib/exp/bech32.aln), and [`lib/exp/webauth.aln`](../lib/exp/webauth.aln), compile under `--caps none --strict-types`. The compiler statically proves they perform zero filesystem, network, process-exec, or FFI I/O.
- **Native speed without external assembly or C**:
  - Compile-time unrolled macro kernels for ChaCha20 (`chacha20-double-round` / `chacha20-unrolled-xor64`), Karatsuba GHASH (`ghash-karatsuba-step`), and 25519 field arithmetic (`fp-wide` / `fp-carry` in [`lib/exp/crypto_field25519.aln`](../lib/exp/crypto_field25519.aln)) keep state in unboxed machine registers with minimal per-block allocation.
  - Five 51-bit radix limbs using widening `fxmulhi` (`floor(a * b / 2^60)`) implement `GF(2^255 - 19)` multiplication, squaring, and inversion with a fixed carry schedule; constant-time radix-`2^21` limbs implement Ed25519 scalar `mod L` arithmetic ([`lib/exp/crypto_scalar25519.aln`](../lib/exp/crypto_scalar25519.aln)).
  - A compile-time radix-16 fixed-base comb table (`ed-comb-table-lit`, 26,880 bytes in affine Niels form) accelerates Ed25519 key generation and signing (and X25519 base-point multiplication in [`lib/acr_tls.aln`](../lib/acr_tls.aln); `exp.crypto/x25519-base` uses the Montgomery ladder with `u = 9`).
  - Hardware runtime dispatch accelerates SHA-256/HMAC-SHA256 (`rt_sha256_blocks_shani` in [`src/xa_comp_mod_tramp.aln`](../src/xa_comp_mod_tramp.aln) + ARMv8 SHA-2), AES-128/256-GCM (4-block pipelined AES-NI + Karatsuba PCLMULQDQ GHASH), and ChaCha20-Poly1305 (AVX2) in [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), AES-128-ECB and AES-128/256-GCM on AArch64 (AESE/AESMC + PMULL/PMULL2, gated on `AT_HWCAP`) in [`src/xa_comp_aead_a64.aln`](../src/xa_comp_aead_a64.aln), with portable constant-time arithmetic fallbacks in [`src/xa_air_rt_w1_data_aead.aln`](../src/xa_air_rt_w1_data_aead.aln) and [`src/xa_air_rt_w1_data_str.aln`](../src/xa_air_rt_w1_data_str.aln).
- **Direct Lean 4 formal verifiability**: Because the cryptographic core is pure and immutable, functions map directly to mathematical functions in Lean 4 -- both as hand-checked mathematical models and via direct `alien-lean` extraction (`Field25519Extracted.lean`, `Scalar25519Extracted.lean`, `MlKemNttExtracted.lean`, `MlDsaNttExtracted.lean`, `AesCtExtracted.lean`, `Poly1305Extracted.lean`) -- without modeling C pointer aliasing, manual `malloc`/`free` framing, or signed-integer undefined behavior.

---

## 2. What Alien Crypto Does Well

### Strict Canonical RFC Enforcement

Alien's cryptographic primitives fail closed on non-canonical encodings, malformed inputs, and malleable signatures:

- **X25519 (RFC 7748)**: Applies RFC 7748 scalar clamping (`x25519-clamp-scalar`), ignores bit 255 on u-coordinate decode (`fp-load`), and rejects all-zero low-order shared secrets in constant time (`x25519` in [`lib/exp/crypto.aln`](../lib/exp/crypto.aln)).
- **Ed25519 (RFC 8032)**: Enforces strict canonical signature verification (`ed25519-verify`): `0 <= S < L` (`ed-scalar-lt-l`), canonical `y < p` decoding, rejection of non-zero sign bits when `x = 0` (`ed-decode-point`), and explicit `[8]P = O` small-order torsion point rejection on both `R` and `A` (`ed-small-order-p`).
- **ChaCha20 & ChaCha20-Poly1305 AEAD (RFC 8439)**: Enforces 32-bit block counter bounds and rejects counter wrap (`chacha20-check-inputs`), and strictly verifies the 16-byte Poly1305 tag in constant time before decrypting any plaintext (`chacha20-poly1305-open`).
- **Post-Quantum Cryptography (NIST FIPS 202 / 203 / 204 / 205 & RFC 9180 HPKE)**:
  - **SHA-3 & SHAKE (FIPS 202)** ([`lib/exp/crypto_sha3.aln`](../lib/exp/crypto_sha3.aln)): Pure Keccak-f[1600] supporting SHA3-256/384/512 and SHAKE128/256 with streaming squeeze and rate-boundary testing.
  - **ML-KEM-768 & ML-KEM-1024 (FIPS 203)** ([`lib/exp/crypto_mlkem.aln`](../lib/exp/crypto_mlkem.aln), [`lib/exp/crypto_mlkem_ntt.aln`](../lib/exp/crypto_mlkem_ntt.aln)): Enforces FIPS 203 7.2 encapsulation-key modulus validation (`coeff < 3329`), division-free Barrett `Compress_d` (anti-KyberSlash), constant-time Fujisaki-Okamoto implicit rejection, seed-only `(d, z)` key representation, TLS 1.3 `X25519MLKEM768` (`0x11EC`), and SSH `mlkem768x25519-sha256`.
  - **ML-DSA-44 / 65 / 87 (FIPS 204)** ([`lib/exp/crypto_mldsa.aln`](../lib/exp/crypto_mldsa.aln), [`lib/exp/crypto_mldsa_ntt.aln`](../lib/exp/crypto_mldsa_ntt.aln)): Pure hedged/deterministic FIPS 204 with fixed-work oblivious `ExpandS`/`SampleInBall`, combined 4-bound rejection mask (anti-TCHES 2024), strict context-length (`<= 255`) and hint-canonicality checks.
  - **SLH-DSA (FIPS 205)** ([`lib/exp/crypto_slhdsa.aln`](../lib/exp/crypto_slhdsa.aln)): Pure stateless hash-based signatures (`SLH-DSA-SHAKE-128f/s`, `SLH-DSA-SHA2-128f/s`) supporting deterministic and hedged modes plus domain context strings.
  - **HPKE + X-Wing PQ Hybrid (RFC 9180 / `0x647A`)** ([`lib/exp/crypto_hpke.aln`](../lib/exp/crypto_hpke.aln)): Supports `DHKEM(X25519, HKDF-SHA256)` and hybrid `MLKEM768-X25519` (`0x647A`, X-Wing combiner) across `mode_base`, `mode_psk`, `mode_auth`, and `mode_auth_psk`, with bitsliced AES-128-GCM and ChaCha20-Poly1305 AEADs and SP 800-38D sequence bounds.
- **TLS 1.3 (RFC 8446)**: [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`lib/acr_tls_asn1.aln`](../lib/acr_tls_asn1.aln), [`lib/acr_tls_msg.aln`](../lib/acr_tls_msg.aln), and [`lib/acr_tls_psk.aln`](../lib/acr_tls_psk.aln) implement `TLS_AES_128_GCM_SHA256` (0x1301) and `TLS_CHACHA20_POLY1305_SHA256` (0x1303) with ALPN negotiation, mutual TLS (mTLS) client authentication, opt-in PSK session resumption (RFC 8446 4.2.11), X.509 v3 `BasicConstraints`, `KeyUsage`, `ExtendedKeyUsage`, `NameConstraints`, and RFC 6125 mandatory SAN/IP hostname validation (no CN fallback), plus 64-bit record sequence nonce-exhaustion guards (`tls-seq-ok`) that fail closed before wrapping.
- **TLS 1.3 single-owner record state (M4)**: reads and writes consume one shared socket epoch (`rt_acr_tcp_owner_cas`). Only the latest state can authenticate buffered input, seal a record, or transfer ownership. ACR resumes short socket sends from the exact unsent suffix of the sealed ciphertext. A failed write with an unknown offset closes the socket rather than retrying or resealing. `tls-split` ([`lib/acr_grpc_tls.aln`](../lib/acr_grpc_tls.aln)) retires the original epoch in one atomic transition. Old handles cannot read, write, close, or split the handed-off connection.
- **TLS 1.3 record budgets (RFC 8446 5.5)**: Alien applies a conservative per-key limit of `2^23` records for AES-128-GCM and `2^36` for ChaCha20-Poly1305. Both writers reserve the final allowed record for `KeyUpdate` or a terminal alert, and both readers reject records once the limit is reached.
- **TLS 1.3 trust (fail closed)**: `acr-tls-connect` and the HTTPS helpers trust only the system CA bundle with RFC 6125 DNS/IP identity checks; `acr-tls-connect-opts` refuses to connect without `'ca-pem` or `'pin` unless `'insecure-skip-verify` is set, and the explicitly unauthenticated client is `acr-tls-connect-insecure`.
- **TLS 1.3 `X25519MLKEM768` (`0x11EC`)**: servers enable and prefer the hybrid group by default (HelloRetryRequest when a client lists it without a share); clients offer it with `'groups "x25519mlkem768,x25519"`. The shares and the 64-byte secret come from [`lib/exp/crypto_mlkem.aln`](../lib/exp/crypto_mlkem.aln); interop with OpenSSL 3.5 `s_server` / `s_client -groups X25519MLKEM768` is tested in [`tests/acr/t_m4_tls_hardening.aln`](../tests/acr/t_m4_tls_hardening.aln).
- **Strict Codecs (RFC 4648)**: Hex, Base64, Base64url, and unpadded Base64url decoders in [`lib/exp/crypto.aln`](../lib/exp/crypto.aln) reject odd lengths, invalid characters, bad padding, and non-canonical trailing bits.

### Branch-Free, Table-Free Masked Core Paths

- **X25519 Montgomery ladder** (`x25519-ladder`): Uses bit-masked constant-time conditional swaps (`fp-select` / `fp-mask`) and fixed-length 255-step execution.
- **Ed25519 fixed-base scalar multiplication & scalar reduction**: `ed-scalarmult-base` walks the compile-time radix-16 comb using full masked row scans and masked sign selection (`ed-comb-madd`), and `ed-reduce64-ct` / `ed-scalar-muladd-ct` ([`lib/exp/crypto_scalar25519.aln`](../lib/exp/crypto_scalar25519.aln)) perform constant-time fixed-limb `mod L` reduction in both `exp.crypto` and `acr_tls`.
- **Bitsliced AES, ChaCha20, Poly1305 & GHASH**: [`lib/exp/crypto_aes_ct.aln`](../lib/exp/crypto_aes_ct.aln) uses a table-free Boyar-Peralta bitsliced S-box circuit; ChaCha20 operates purely on unboxed ARX words; Poly1305 (`poly1305-finish`) selects `h` vs `h - (2^130 - 5)` branch-free via bit masks; GHASH (`ghash-karatsuba-step`) uses table-free Karatsuba carry-less integer multiplication.
- **Constant-time tag/MAC comparisons**: `ct-eq` ([`lib/exp/crypto.aln`](../lib/exp/crypto.aln)), `bytes-ct-eq` ([`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln)), `secret-ct-eq` ([`lib/exp/crypto_secret.aln`](../lib/exp/crypto_secret.aln)), and `rt_w2p_ct_eq` ([`src/xa_air_rt_w2_par_tcp.aln`](../src/xa_air_rt_w2_par_tcp.aln)) accumulate XOR differences across the full length without early exit on mismatch.

### Formal Verification, Differential Fuzzing & CT-Taint Suite (Shipped on `main`)

Alien's cryptography assurance is continuously enforced by [`make verify-crypto`](#6-the-make-verify-crypto-gate):

- **1,005 Lean 4.36.0 kernel-checked crypto theorems across 18 files** (`0 sorry`, `0 axiom`, `0 opaque`, `0 native_decide`, `Init`/`Std` only, `-DwarningAsError=true`, **1,005/1,005 `#print axioms`** audited via [`bench/verify/run_verify.aln`](../bench/verify/run_verify.aln)):
  - [`Field25519Proofs.lean`](../bench/verify/crypto/Field25519Proofs.lean) (**132** theorems): 5x51-bit `GF(2^255 - 19)` arithmetic, `fxmulhi` carry chains, `fp-inv`, and RFC 7748 Montgomery ladder invariants.
  - [`Field25519Extracted.lean`](../bench/verify/crypto/Field25519Extracted.lean) (**13** theorems) + [`Field25519ExtractedProof.lean`](../bench/verify/crypto/Field25519ExtractedProof.lean) (**72** theorems): direct `alien-lean` extraction of `lib/exp/crypto_field25519.aln` with fresh re-extraction provenance check (any stale or hand-edited byte fails closed).
  - [`Poly1305Proofs.lean`](../bench/verify/crypto/Poly1305Proofs.lean) (**75** theorems): 5x26-bit `GF(2^130 - 5)` limb bounds, exact `h1 < 2B - 1` domain, carry reduction, and branch-free final subtraction.
  - [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean) (**196** theorems): ChaCha20 quarter-round bijection, counter-wrap bounds, Karatsuba GHASH `GF(2^128)` soundness, and AES-GCM / bitsliced S-box algebraic laws.
  - [`Ed25519Proofs.lean`](../bench/verify/crypto/Ed25519Proofs.lean) (**71** theorems): twisted Edwards curve group laws, CT radix-`2^21` `mod L` scalar reduction, and canonical RFC 8032 signature/torsion checks.
  - [`TlsAndAsn1Proofs.lean`](../bench/verify/crypto/TlsAndAsn1Proofs.lean) (**70** theorems): TLS 1.3 single-owner tx/rx non-rollback, one-shot `tls-split`, RFC 8446 5.5 / QUIC RFC 9001 AEAD record limits, and DER / PKCS#1 v1.5 / PSS canonicality.
  - [`Scalar25519Extracted.lean`](../bench/verify/crypto/Scalar25519Extracted.lean) (**13** theorems) + [`Scalar25519ExtractedProof.lean`](../bench/verify/crypto/Scalar25519ExtractedProof.lean) (**23** theorems): direct `alien-lean` extraction of `cond-add-l`, `sub-l-borrow` and `muladd-inner` from the unchanged `lib/exp/crypto_scalar25519.aln`: exact 61-bit fixnum arithmetic, the CT `s < L` borrow chain (rejecting `s + L`), the branch-free final `+ L` step with canonical output in `[0, L)`, and overflow-free schoolbook diagonals below `2^46`, bridged to `Ed25519Proofs`.
  - [`MlKemNttExtracted.lean`](../bench/verify/crypto/MlKemNttExtracted.lean) (**13** theorems) + [`MlKemNttExtractedProof.lean`](../bench/verify/crypto/MlKemNttExtractedProof.lean) (**54** theorems): direct `alien-lean` extraction of `montgomery-reduce`, `barrett-reduce`, `fqmul`, `compress-d` and `decompress-d` from `lib/exp/crypto_mlkem_ntt.aln`: exact Montgomery/Barrett reduction mod `q = 3329` with range bounds, FIPS 203 `Compress_d`/`Decompress_d` equality and round-trip circular-distance bounds for `d in {1, 4, 5, 10, 11}`, and butterfly/basemul algebra over the extracted reductions, bridged to `MlKemProofs`. Both extractions are rechecked byte for byte by [`check-crypto-extraction.aln`](../bench/verify/crypto/check-crypto-extraction.aln).
  - [`MlKemProofs.lean`](../bench/verify/crypto/MlKemProofs.lean) (**123** theorems): FIPS 203 ML-KEM-768/1024 3-pass fused NTT/INTT, deferred basemul, Barrett `Compress_d` circular-distance bounds, 7.2 modulus validation, whole-key `dec-d12`, and CT FO implicit rejection.
  - [`MlDsaNttExtracted.lean`](../bench/verify/crypto/MlDsaNttExtracted.lean) (**3** theorems) + [`MlDsaProofs.lean`](../bench/verify/crypto/MlDsaProofs.lean) (**17** theorems): direct `alien-lean` extraction of ML-DSA NTT + Montgomery/Barrett reduction mod `q = 8380417` with live extraction check (`check-mldsa-extraction.aln`).
  - [`AesCtExtracted.lean`](../bench/verify/crypto/AesCtExtracted.lean) (**13** theorems) + [`AesCtExtractedProof.lean`](../bench/verify/crypto/AesCtExtractedProof.lean) (**67** theorems): direct `alien-lean` extraction of the bitsliced AES core of `lib/exp/crypto_aes_ct.aln`. The 113-gate S-box circuit equals the FIPS 197 S-box (`affine(b^254)` in `GF(2^8)`) on every byte in every lane, `rcon-next` is exact `xtime` (linear and bijective), the `ct-mix-round` planes are FIPS 197 MixColumns + AddRoundKey on every 3-lane state (inverted by InvMixColumns), `shift-rows` is exact ShiftRows, and no plane operation wraps a 61-bit fixnum.
  - [`Poly1305Extracted.lean`](../bench/verify/crypto/Poly1305Extracted.lean) (**13** theorems) + [`Poly1305ExtractedProof.lean`](../bench/verify/crypto/Poly1305ExtractedProof.lean) (**37** theorems): direct `alien-lean` extraction of the Poly1305 clamp, multiply-reduce (the macro body of the full-block loop) and freeze limbs of `lib/exp/crypto.aln`: exact RFC 8439 2.5 clamp mask, zero 61-bit overflow, congruence modulo `2^130 - 5` and canonical final reduction. Both extractions are rechecked byte for byte by `run_verify.aln` and [`check-aes-poly-extraction.aln`](../bench/verify/crypto/check-aes-poly-extraction.aln).
- **82,850 live OpenSSL 3.5.9 differential checks (`0 mismatches`)** across 5 drivers:
  - [`tests/crypto/diff_openssl_fuzz.py`](../tests/crypto/diff_openssl_fuzz.py): 7,020 cases x 4 modes (`-O1`, `-O2`, `-O2 GC64K`, `aarch64-linux` under QEMU) = **28,080** runs across 26 classical operations, plus **11,085** runtime HW/portable/AArch64 AEAD checks and **7** direct AVX2 counter-leaf checks (total **39,172** checks).
  - [`tests/crypto/diff_pqc_openssl.py`](../tests/crypto/diff_pqc_openssl.py): **42,452** live OpenSSL 3.5.9 checks across SHA-3/SHAKE (all rate boundaries), ML-KEM-768/1024, `X25519MLKEM768`, and `mlkem768x25519-sha256`.
  - [`tests/crypto/diff_mldsa_openssl.py`](../tests/crypto/diff_mldsa_openssl.py): **1,080** live OpenSSL 3.5.9 checks across ML-DSA-44/65/87 in x86-64 (`-O1`, `-O2`, GC64K) and `aarch64-linux` (`-O1`, `-O2`).
  - [`tests/crypto/diff_slhdsa_openssl.py`](../tests/crypto/diff_slhdsa_openssl.py): **50/50** live OpenSSL 3.5.9 keygen + deterministic/hedged cross-sign/verify checks for SLH-DSA-SHAKE-128f/s and SLH-DSA-SHA2-128f.
  - [`tests/crypto/diff_webauth_jwks_openssl.py`](../tests/crypto/diff_webauth_jwks_openssl.py): **96/96** live bidirectional OpenSSL 3.5.9 JWKS/JWS checks across all 10 asymmetric algorithms (`RS256/384/512`, `PS256/384/512`, `ES256/384/512`, `EdDSA`) + `jwt-sign-es256` across `-O1`, `-O2`, GC64K, and AArch64 QEMU.
- **Two-level constant-time taint verifier (`alien-ir-verify --ct-check`)**: Checks AIR-L ([`tools/ir_verify/xa_irv_ct_air.aln`](../tools/ir_verify/xa_irv_ct_air.aln)) and post-RA MIR on both x86-64 ([`tools/ir_verify/xa_irv_ct.aln`](../tools/ir_verify/xa_irv_ct.aln)) and AArch64 ([`tools/ir_verify/xa_irv_ct_a64.aln`](../tools/ir_verify/xa_irv_ct_a64.aln)), verified by **301** positive, negative and live-audit checks in [`tests/crypto/ct_taint_test.aln`](../tests/crypto/ct_taint_test.aln).
- **Adversarial vectors & timing sanity**: Curated Wycheproof/ACVP/FIPS 203 adversarial suite ([`tests/crypto/wycheproof_acvp_test.aln`](../tests/crypto/wycheproof_acvp_test.aln)), SHA-256 HW/scalar parity ([`tests/crypto/sha256_hw_parity_test.aln`](../tests/crypto/sha256_hw_parity_test.aln)), and `dudect` Welch t-test harnesses ([`tests/crypto/ct_dudect_harness.aln`](../tests/crypto/ct_dudect_harness.aln), [`tests/crypto/ct_dudect_linked.aln`](../tests/crypto/ct_dudect_linked.aln)).

---

## 3. Primitive-by-Primitive Assurance Matrix

The table below reflects the **exact state of today's repository**, distinguishing constant-time paths from paths that currently use variable-time arithmetic or operate on public inputs.

| Primitive | Standard / RFC | Module | Capabilities | Constant-Time Status | Formal Verification & Testing Status |
|---|---|---|---|---|---|
| **SHA-256** | FIPS 180-4 / RFC 6234 | Builtin `sha256` ([`src/xa_air_rt_w1_data_str.aln`](../src/xa_air_rt_w1_data_str.aln)), [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/exp/crypto_hash.aln`](../lib/exp/crypto_hash.aln) | Pure (`--caps none`) | Constant-time over block data (x86-64 SHA-NI `rt_sha256_blocks_shani` + ARMv8 SHA-2 + scalar ARX fallback) | FIPS 180-4 vectors ([`tests/exp_crypto_test.aln`](../tests/exp_crypto_test.aln)), HW/scalar parity across x86-64 & AArch64 ([`tests/crypto/sha256_hw_parity_test.aln`](../tests/crypto/sha256_hw_parity_test.aln)), OpenSSL 3.5.9 diff-fuzz |
| **HMAC-SHA256** | RFC 2104 / RFC 4231 | Builtin `hmac-sha256`, [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/exp/crypto_hash.aln`](../lib/exp/crypto_hash.aln) | Pure (`--caps none`) | Constant-time compression; pair with `ct-eq` / `bytes-ct-eq` for tag verification | All 7 RFC 4231 vectors, OpenSSL 3.5.9 diff-fuzz, runtime TCP auth checks |
| **SHA-512 / HMAC-SHA512** | FIPS 180-4 / RFC 4231 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln) | Pure (`--caps none`) | Constant-time ARX over block data (split 32-bit lanes in fixnums) | FIPS 180-4 & all 7 RFC 4231 vectors + OpenSSL 3.5.9 diff-fuzz |
| **SHA-3 / SHAKE** | FIPS 202 | [`lib/exp/crypto_sha3.aln`](../lib/exp/crypto_sha3.aln) | Pure (`--caps none`) | Constant-time Keccak-f[1600] ARX sponge over fixed-length inputs | Rate-boundary OpenSSL 3.5.9 differential sweep ([`tests/crypto/diff_pqc_openssl.py`](../tests/crypto/diff_pqc_openssl.py)) + [`tests/crypto/pqc_mlkem_test.aln`](../tests/crypto/pqc_mlkem_test.aln) |
| **SHA-1** *(legacy/compat only)* | FIPS 180-4 / RFC 3174 | [`lib/exp/crypto_hash.aln`](../lib/exp/crypto_hash.aln) | Pure (`--caps none`) | Constant-time ARX; **cryptographically broken for collision resistance** (use only for legacy formats like Git/WebSocket) | Tested in hash/Git/WebSocket suites |
| **HKDF-SHA256** | RFC 5869 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln) | Pure (`--caps none`) | Constant-time over fixed output length (bounded `L <= 255 * 32`) | All 3 RFC 5869 vectors + length-bound rejections + OpenSSL 3.5.9 diff-fuzz |
| **PBKDF2-HMAC-SHA256** | RFC 8018 (PKCS #5) | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln) | Pure (`--caps none`) | Constant-time for fixed `(password-len, salt-len, iterations, dklen)` | RFC 8018 / RFC 6070 vectors + OpenSSL 3.5.9 diff-fuzz |
| **BLAKE2b / Argon2d,i,id / Bech32(m)** | RFC 7693 / RFC 9106 / BIP-173,350 | [`lib/exp/argon2.aln`](../lib/exp/argon2.aln), [`lib/exp/bech32.aln`](../lib/exp/bech32.aln) | Pure (`--caps none`) | Argon2i / Argon2id pass-0 first half use data-independent indexing (Argon2d is data-dependent by spec); PHC tag verify uses `ct-eq`; Bech32 uses uniform CT scanning | 244 checks + 8,000 hostile fuzz inputs + OpenSSL/hashlib/BIP-350 oracle vectors in [`tests/exp_crypto_proto_test.aln`](../tests/exp_crypto_proto_test.aln) & [`tests/exp_crypto_proto_hostile_test.aln`](../tests/exp_crypto_proto_hostile_test.aln) |
| **ChaCha20** | RFC 8439 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln) | Pure (`--caps none`) | Branch-free, table-free ARX (AVX2 4-block leaf on x86-64 + scalar fallback); enforces u32 counter-wrap check | [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean) (196 thms), RFC 8439 vectors, OpenSSL 3.5.9 diff-fuzz |
| **Poly1305** | RFC 8439 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure (`--caps none`) | Branch-free, table-free 5x26-bit limbs with masked final reduction | [`Poly1305Proofs.lean`](../bench/verify/crypto/Poly1305Proofs.lean) (75 thms) + [`Poly1305ExtractedProof.lean`](../bench/verify/crypto/Poly1305ExtractedProof.lean) (37 thms), RFC 8439 vectors, OpenSSL 3.5.9 diff-fuzz |
| **ChaCha20-Poly1305** | RFC 8439 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`lib/acr_quic.aln`](../lib/acr_quic.aln) | Pure (`--caps none`) | Branch-free, table-free; verify-before-decrypt with `ct-eq` / `bytes-ct-eq` (AVX2 + portable fallback) | [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean) + [`Poly1305Proofs.lean`](../bench/verify/crypto/Poly1305Proofs.lean), OpenSSL 3.5.9 diff-fuzz (HW & forced portable), Wycheproof vectors |
| **AES-128 / AES-256 (bitsliced)** | FIPS 197 | [`lib/exp/crypto_aes_ct.aln`](../lib/exp/crypto_aes_ct.aln) | Pure (`--caps none`) | **Constant-time**: table-free Boyar-Peralta S-box circuit on 3-block bit planes, masked-shift ShiftRows, planewise branch-free `xtime` MixColumns, bitsliced key schedule; no secret-indexed loads or secret branches | [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean) + [`AesCtExtractedProof.lean`](../bench/verify/crypto/AesCtExtractedProof.lean) (67 thms, extracted S-box / MixColumns / ShiftRows), FIPS 197 / SP 800-38A / 638 checks + `dudect` in [`tests/crypto/aes_ct_test.aln`](../tests/crypto/aes_ct_test.aln), OpenSSL 3.5.9 diff-fuzz |
| **AES-128-GCM / AES-256-GCM** | FIPS 197 / NIST SP 800-38D | [`src/xa_air_rt_w1_data_aead.aln`](../src/xa_air_rt_w1_data_aead.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`src/xa_comp_aead_a64.aln`](../src/xa_comp_aead_a64.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure builtins | 4-block pipelined AES-NI with aggregated Karatsuba PCLMULQDQ GHASH (`H^1..H^4`) on supported x86-64, AESE/AESMC + PMULL/PMULL2 on AArch64 when `AT_HWCAP` has AES and PMULL (constants materialized via instructions, 0 inline `.text` data); portable fallback uses arithmetic S-box and masked GHASH; verify-before-decrypt; `ALIEN_NO_HW_AEAD=1` forces the portable path | [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean), NIST vectors, 11,085 HW/portable/AArch64 OpenSSL 3.5.9 diff checks, AES-256-GCM NIST test cases 13-16 plus a 0..16384-byte HW/portable/AArch64 OpenSSL sweep ([`tests/crypto/hw_aead_v2_test.aln`](../tests/crypto/hw_aead_v2_test.aln), [`tests/crypto/hw_aead_v2_driver.aln`](../tests/crypto/hw_aead_v2_driver.aln)), live TLS/PSK interop ([`tests/acr/t62_acr_hw_aead_tls_psk.aln`](../tests/acr/t62_acr_hw_aead_tls_psk.aln)) |
| **X25519** | RFC 7748 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/exp/crypto_field25519.aln`](../lib/exp/crypto_field25519.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure (`--caps none`) | Branch-free, table-free 5x51-bit Montgomery ladder (`fp-select`; `acr_tls` `x25519-base` uses masked fixed-base comb); CT low-order rejection | [`Field25519Proofs.lean`](../bench/verify/crypto/Field25519Proofs.lean) (132 thms) + [`Field25519Extracted.lean`](../bench/verify/crypto/Field25519Extracted.lean) / [`Field25519ExtractedProof.lean`](../bench/verify/crypto/Field25519ExtractedProof.lean) (85 thms), RFC 7748 1,000-iter, Wycheproof, OpenSSL 3.5.9 diff-fuzz |
| **Ed25519** | RFC 8032 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/exp/crypto_field25519.aln`](../lib/exp/crypto_field25519.aln), [`lib/exp/crypto_scalar25519.aln`](../lib/exp/crypto_scalar25519.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure (`--caps none`) | **CT signing**: fixed-base `[s]B` comb is masked/branch-free; scalar `mod L` (`ed-reduce64-ct`, `ed-scalar-muladd-ct`) is CT fixed-limb in both `exp.crypto` and `acr_tls` and audited by `--ct-check`. Verification `[k]A` is intentionally vartime (public inputs). | [`Ed25519Proofs.lean`](../bench/verify/crypto/Ed25519Proofs.lean) (71 thms) + [`Scalar25519ExtractedProof.lean`](../bench/verify/crypto/Scalar25519ExtractedProof.lean) (23 thms + extraction check), 3,047 scalar checks ([`tests/crypto/scalar25519_test.aln`](../tests/crypto/scalar25519_test.aln)), RFC 8032 / Wycheproof / OpenSSL 3.5.9 diff-fuzz |
| **ML-KEM-768 / 1024 + TLS/SSH Hybrids** | FIPS 203 / `0x11EC` / `mlkem768x25519-sha256` | [`lib/exp/crypto_mlkem.aln`](../lib/exp/crypto_mlkem.aln), [`lib/exp/crypto_mlkem_ntt.aln`](../lib/exp/crypto_mlkem_ntt.aln) | Pure (`--caps none`) | Constant-time NTT, division-free Barrett `Compress_d`, masked FO implicit rejection, 7.2 modulus validation | [`MlKemProofs.lean`](../bench/verify/crypto/MlKemProofs.lean) (123 thms) + [`MlKemNttExtractedProof.lean`](../bench/verify/crypto/MlKemNttExtractedProof.lean) (54 thms + extraction check), 42,452 live OpenSSL 3.5.9 checks ([`tests/crypto/diff_pqc_openssl.py`](../tests/crypto/diff_pqc_openssl.py)), 98 KAT checks ([`tests/crypto/pqc_mlkem_test.aln`](../tests/crypto/pqc_mlkem_test.aln)) |
| **ML-DSA-44 / 65 / 87** | FIPS 204 | [`lib/exp/crypto_mldsa.aln`](../lib/exp/crypto_mldsa.aln), [`lib/exp/crypto_mldsa_ntt.aln`](../lib/exp/crypto_mldsa_ntt.aln) | Pure (`--caps none`) | Oblivious fixed-work `ExpandS`/`SampleInBall`, combined 4-bound reject mask (anti-TCHES 2024); public verify intentionally vartime | [`MlDsaNttExtracted.lean`](../bench/verify/crypto/MlDsaNttExtracted.lean) + [`MlDsaProofs.lean`](../bench/verify/crypto/MlDsaProofs.lean) (20 thms + extraction check), 1,080 live OpenSSL 3.5.9 checks across x86-64 & AArch64 ([`tests/crypto/diff_mldsa_openssl.py`](../tests/crypto/diff_mldsa_openssl.py)) |
| **SLH-DSA (SHAKE/SHA2-128f/s)** | FIPS 205 | [`lib/exp/crypto_slhdsa.aln`](../lib/exp/crypto_slhdsa.aln) | Pure (`--caps none`) | Stateless hash-based (WOTS+/FORS/XMSS hypertree over SHAKE256/SHA-256); deterministic and hedged modes + context strings | 50/50 live OpenSSL 3.5.9 keygen + cross-sign/verify checks ([`tests/crypto/diff_slhdsa_openssl.py`](../tests/crypto/diff_slhdsa_openssl.py)) + [`tests/crypto/pqc_slhdsa_hpke_test.aln`](../tests/crypto/pqc_slhdsa_hpke_test.aln) |
| **HPKE + X-Wing PQ Hybrid** | RFC 9180 / `0x647A` | [`lib/exp/crypto_hpke.aln`](../lib/exp/crypto_hpke.aln) | Pure (`--caps none`) | Composes CT X25519, ML-KEM-768, bitsliced AES-128-GCM, and ChaCha20-Poly1305 with SP 800-38D sequence bounds | 121 checks (`mode_base`/`psk`/`auth`/`auth_psk` + X-Wing `0x647A` KATs) in [`tests/crypto/pqc_slhdsa_hpke_test.aln`](../tests/crypto/pqc_slhdsa_hpke_test.aln) |
| **Noise Protocol & `age` Encryption** | Noise `XX`/`IK`/`NK` / age v1 | [`lib/exp/noise.aln`](../lib/exp/noise.aln), [`lib/exp/age.aln`](../lib/exp/age.aln) | Pure (`--caps none`) | Built on `exp.crypto` X25519, ChaCha20-Poly1305, HKDF, and `exp.bech32` CT key encoding | Vector + hostile fuzz suites in [`tests/exp_crypto_proto_test.aln`](../tests/exp_crypto_proto_test.aln) & [`tests/exp_crypto_proto_hostile_test.aln`](../tests/exp_crypto_proto_hostile_test.aln) |
| **ECDSA P-256** | FIPS 186-4 / SEC 2 / RFC 6979 | [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure core (exported via `acr_tls`) | **Signing and key derivation are constant-time by construction**: `acr_tls_crypto` delegates them to the fixed-limb Montgomery P-256 core of `exp.x509_crypto` (no BigInt on `d`, `k`, `k^-1` or `s`), covered by linked native `dudect` rows ([`tests/crypto/ct_dudect_linked.aln`](../tests/crypto/ct_dudect_linked.aln)): key derivation with low/high Hamming-weight `d` feeds the ladder directly, and signing with low/high Hamming-weight `d` covers the `d`-dependence of RFC 6979 nonce derivation and `r*d mod n` (the signing nonce `k` is pseudorandom in both classes, so `k`-dependence of the ladder is covered only through the key-derivation row). Verification operates on public inputs. | RFC 6979 vectors, OpenSSL `nonce-type:1` edge-scalar vectors, SEC1/PKCS8 parsing, OpenSSL 3.5.9 diff-fuzz & mTLS interop ([`tests/acr/t34_acr_tls_mtls_aesgcm.aln`](../tests/acr/t34_acr_tls_mtls_aesgcm.aln)) |
| **RSA-PSS / PKCS1-v1.5 Verify** | RFC 8017 (verify only) | [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | Pure core (exported via `acr_tls`) | Variable-time BigInt modular exponentiation (public certificate/signature verification only; no private-key RSA signing) | [`TlsAndAsn1Proofs.lean`](../bench/verify/crypto/TlsAndAsn1Proofs.lean) canonical PKCS#1/PSS checks, OpenSSL 3.5.9 diff-fuzz, X.509 chain tests |
| **TLS 1.3 (and QUIC)** | RFC 8446 (and Alien QUIC subset) | [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`lib/acr_tls_msg.aln`](../lib/acr_tls_msg.aln), [`lib/acr_tls_psk.aln`](../lib/acr_tls_psk.aln), [`lib/acr_quic.aln`](../lib/acr_quic.aln) | `!io`, `!net`, `!fs-ro`, `!actors` (`--acr`) | Inherits cipher/signing CT status above; Finished/MAC checks use `bytes-ct-eq`; runtime single-owner epoch (`rt_acr_tcp_owner_cas`), one-shot `tls-split`, RFC 8446 5.5 budgets, fail-closed trust + mandatory SAN, `X25519MLKEM768` (`0x11EC`), and PSK resumption. QUIC (`lib/acr_quic.aln`) checks all-zero X25519 shares with constant-time `ct-eq` and is Alien-to-Alien only. | [`TlsAndAsn1Proofs.lean`](../bench/verify/crypto/TlsAndAsn1Proofs.lean) (70 thms), [`QuicH2Safety.lean`](../bench/verify/acr/QuicH2Safety.lean), [`tests/acr/t_m4_tls_hardening.aln`](../tests/acr/t_m4_tls_hardening.aln), [`tests/acr/t62_acr_hw_aead_tls_psk.aln`](../tests/acr/t62_acr_hw_aead_tls_psk.aln), [`tests/acr/t21_acr_tls_https.aln`](../tests/acr/t21_acr_tls_https.aln), [`tests/acr/t34_acr_tls_mtls_aesgcm.aln`](../tests/acr/t34_acr_tls_mtls_aesgcm.aln) |
| **ASN.1 / DER / X.509** | X.690 / RFC 5280 / RFC 6125 / RFC 7468 | [`lib/exp/asn1.aln`](../lib/exp/asn1.aln), [`lib/acr_tls_asn1.aln`](../lib/acr_tls_asn1.aln) | Pure (`--caps none` for `exp.asn1`; `!fs-ro` for system CA load) | Public certificate/wire parsing with strict byte, depth, and node bounds | [`TlsAndAsn1Proofs.lean`](../bench/verify/crypto/TlsAndAsn1Proofs.lean), bounded DER/PEM/X.509 unit tests + TLS 1.3 path/SAN/KeyUsage/NameConstraints tests |
| **X.509 PKI / ECDSA P-256 sign / OpenSSH keys (`exp.x509`)** | RFC 5280 / RFC 6125 / RFC 6979 / RFC 8017 / RFC 4055 / OpenSSH `SSHSIG` | [`lib/exp/x509.aln`](../lib/exp/x509.aln), [`lib/exp/x509_crypto.aln`](../lib/exp/x509_crypto.aln), [`lib/exp/x509_ext.aln`](../lib/exp/x509_ext.aln), [`lib/exp/x509_verify.aln`](../lib/exp/x509_verify.aln), [`lib/exp/ssh_key.aln`](../lib/exp/ssh_key.aln), [`lib/exp/pem.aln`](../lib/exp/pem.aln) | Pure (`--caps none --strict-types`) | **P-256 signing and key derivation are constant-time by construction** (fixed 64-window ladder with complete projective formulas, masked table selection, branch-free field reduction, fixed-limb Montgomery arithmetic mod `n`), covered by linked native `dudect` key-derivation (ladder on `d`) and signing (`d`-dependence) rows through `acr_tls` and CT-taint audits. RSA and P-384/P-521 verification use variable-time BigInt on public inputs, bounded by `3 <= e < 2^32` / 16,384-bit caps and a per-chain signature-work budget. | RFC 6979 vectors, Bleichenbacher/PKI hostile suite + 65,000 mutants, adversarial-review regressions, and live OpenSSL / `ssh-keygen` / system CA-bundle oracle in [`tests/exp_x509_test.aln`](../tests/exp_x509_test.aln), [`tests/exp_x509_hostile_test.aln`](../tests/exp_x509_hostile_test.aln), [`tests/exp_x509_regress_test.aln`](../tests/exp_x509_regress_test.aln), [`tests/exp_x509_oracle_test.aln`](../tests/exp_x509_oracle_test.aln) |
| **ML-DSA X.509 certificates / SSH `mlkem768x25519-sha256` KEX** | draft-ietf-lamps-dilithium-certificates / FIPS 204 / draft-ietf-sshm-mlkem-hybrid-kex / RFC 4253 | [`lib/exp/x509_pqc.aln`](../lib/exp/x509_pqc.aln), [`lib/exp/ssh_pq.aln`](../lib/exp/ssh_pq.aln) | Pure (`--caps none --strict-types`) | ML-DSA AlgorithmIdentifier parameters must be absent; exact SPKI / PKCS#8 (`seed`, `expanded`, `both`) lengths; `both` keys checked against the seed with `ct-eq`. SSH KEX reuses the `exp.crypto_mlkem` combiner, encodes `K` as an SSH string and rejects all-zero X25519 secrets in constant time. | Live OpenSSL 3.5.9 bidirectional ML-DSA-44/65/87 chain, SPKI and PKCS#8 interop plus `ssh-keygen` host key KEX and signature interop in [`tests/crypto/pqc_x509_ssh_test.aln`](../tests/crypto/pqc_x509_ssh_test.aln) |
| **JWT / JWKS / HOTP / TOTP** | RFC 7515 / 7517 / 7518 / 7519 / 8037 / 8725 / 4226 / 6238 | [`lib/exp/webauth.aln`](../lib/exp/webauth.aln), [`lib/exp/webauth_jwks.aln`](../lib/exp/webauth_jwks.aln) | Pure (`--caps none`) | Symmetric `HS256`/`HS512` & `EdDSA` use `exp.crypto` + `ct-eq`; asymmetric JWKS (`RS256/384/512`, `PS256/384/512`, `ES256/384/512`, `EdDSA`) & `jwt-sign-es256` reuse `exp.x509_crypto` (CT-by-construction P-256 signing, Bleichenbacher-safe RSA PKCS#1/PSS verify). Strictly pins `kty`/`crv`/`alg`/`kid`/`use`/`key_ops`, rejects `alg=none`, `HS*`/`kty=oct` confusion, `jku`/`jwk`/`x5u`/`x5c`/`crit`/`b64`, private JWKS fields, `< 2048`-bit RSA, off-curve EC, and missing `kid` on multi-key JWKS. | `exp_webauth_test`, [`tests/crypto/webauth_jwks_test.aln`](../tests/crypto/webauth_jwks_test.aln) (incl. E2E `exp.web.oidc` hook), 96/96 live OpenSSL 3.5.9 bidirectional checks ([`tests/crypto/diff_webauth_jwks_openssl.py`](../tests/crypto/diff_webauth_jwks_openssl.py)) |
| **OS CSPRNG & wipeable secret storage** | `getrandom(2)` / `arc4random_buf` / `BCryptGenRandom` | Builtin `sys-random-bytes` ([`src/xa_air_rt_w1_sys.aln`](../src/xa_air_rt_w1_sys.aln)), [`lib/exp/crypto_secret.aln`](../lib/exp/crypto_secret.aln) (`csprng-bytes`, `SecretBuf`, `secret-wipe!`, `with-secret`) | `!fs-ro` (entropy), `!ffi` (`SecretBuf`), `!try` (`with-secret`) | `secret-ct-eq` / `secret-ct-eq-bytes` scan the full public length with no data-dependent branch; DSE-immune `rt_ffi_zeroize` verified by `-O2` `objdump` | 55/55 checks (entropy, lifecycle, `MADV_DONTDUMP`/`MADV_WIPEONFORK` smaps, unmap-on-error, `-O2` disassembly, AArch64 parity) in [`tests/crypto/csprng_secret_test.aln`](../tests/crypto/csprng_secret_test.aln) |
| **SCRAM-SHA-256** | RFC 5802 / RFC 7677 | [`lib/exp/db/acr_pg_auth.aln`](../lib/exp/db/acr_pg_auth.aln) | Pure verification core (`scram-verify-and-sign`); `!io`/`!net` handshake | Constant-time `ClientProof` check via `exp.crypto/ct-eq`; iteration cap `[1, 1000000]` against CPU DoS | Tested in AlienDB PostgreSQL v3.0 wire & `pg8000` real-client suites |

---

## 4. Important Security Disclaimers & Current Limitations

Please read these disclaimers carefully before using Alien's built-in cryptography in security-critical deployments:

### 1. No Independent External Cryptographic Audit Yet

Alien's cryptography stack is hand-rolled and undergoes Lean 4 formal verification (1,005 theorems across 18 files), live OpenSSL 3.5.9 differential fuzzing (82,850 checks), two-level CT-taint checking, and multi-model adversarial review, but it has **NOT yet undergone an independent third-party cryptographic audit** by a specialized external security firm.

### 2. Not FIPS 140-3 or Common Criteria Validated

Alien's built-in primitives are **not** FIPS 140-3, FIPS 140-2, or Common Criteria validated. Do not claim regulatory FIPS compliance using Alien's built-in cryptography.

### 3. Known Side-Channel Gaps (Explicitly Tracked & Actively Being Closed)

The following concrete side-channel limitations exist in today's codebase:

- **AEAD compiler output is not universally CT-taint verified**: The runtime AES-128/256-GCM and ChaCha20-Poly1305 paths avoid secret-indexed lookups and verify the full tag before decryption, and `alien-ir-verify --ct-check` covers audited pure functions on AIR-L and on x86-64 and AArch64 post-RA MIR, but `wasm32` codegen and the hand-emitted runtime leaves are not yet formally CT-taint proven.
- **Post-Quantum Cryptography (PQC) is opt-in on TLS clients**: TLS 1.3 key exchange supports `X25519MLKEM768` (servers prefer it when offered; clients opt in with `'groups "x25519mlkem768,x25519"`), but TLS certificate signatures remain classical (Ed25519 / P-256 / RSA). ML-DSA X.509 certificates are available in `exp.x509` (via `exp.x509_pqc`) and SLH-DSA in `exp.crypto_slhdsa`, but `acr_tls` does not yet negotiate them.
- **Direct Lean extraction covers key algebraic cores, not the entire compiler/runtime**: 18 Lean 4.36.0 files verify 1,005 theorems (including direct `alien-lean` extraction of `Field25519`, `Scalar25519`, `MlKemNtt`, `MlDsaNtt`, bitsliced `AesCt`, and `Poly1305` limbs), while full higher-level protocol and AEAD proofs model the shipped algorithms in Lean rather than extracting every line of `lib/` and `src/`.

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
- Every key, seed, nonce and challenge in the TLS 1.3 (`lib/acr_tls.aln`), QUIC (`lib/acr_quic_wire.aln`), WebSocket (`lib/acr_ws_wire.aln`), AlienDB mTLS RPC (`lib/exp/db/acr_mtls.aln`) and PostgreSQL SCRAM (`lib/exp/db/acr_pg_auth.aln`) paths calls `sys-random-bytes` directly. `csprng-bytes` in [`lib/exp/crypto_secret.aln`](../lib/exp/crypto_secret.aln) serves any length up to 64 MiB in 256-byte chunks.
- Fork safety: there is no userspace entropy pool, buffer or seed anywhere in these paths, so a forked child (or any child process) always draws fresh kernel bytes and can never replay its parent's stream.

### 6. When to Use Alien Built-In Crypto vs. External Libraries

| Scenario | Recommended Choice |
|---|---|
| Zero-dependency static Linux binaries, `wasm32`, or mobile `--lib` archives | **Alien built-in (`exp.crypto*` / `acr_tls`)** is a strong fit: single-binary portability, `--caps none` isolation, Lean 4 proofs, and strict RFC canonical checks. |
| Pure verifiable business logic (hashing, HMAC, HKDF, AEAD, Ed25519/X25519, ML-KEM/ML-DSA/SLH-DSA/HPKE) | **Alien built-in (`exp.crypto*`)** with `--caps none --strict-types` and ChaCha20-Poly1305 / bitsliced AES / Ed25519 / PQC primitives. |
| Regulatory FIPS 140-3 / Common Criteria compliance required | **External FIPS-validated library / proxy** (e.g. BoringSSL, OpenSSL FIPS provider, or a dedicated TLS termination proxy, or bind via Alien FFI v2 in [Multi-Target & C-ABI](MULTI-TARGET.md)). |
| Mandated independent third-party crypto audit | **External audited library / proxy** until Alien completes an independent external audit. |
| Multi-tenant hosts exposed to co-resident local cache-timing attackers | **External hardened library / proxy** (or strictly CT-taint-audited ChaCha20-Poly1305 + Ed25519 + bitsliced AES on x86-64, keeping long-lived keys in `SecretBuf`). |

### 7. TLS 1.3 PSK Session Tickets

Server resumption is opt-in: use `'session-tickets` for a fresh random key per server configuration, or supply `'ticket-key` with a high-entropy 32-byte secret. Configurations that request a client certificate do not issue or accept tickets. There is no 0-RTT. Use `acr-tls-connect-opts` and retain the value from `acr-tls-take-ticket` after a successful application read. Supply it as `'session-ticket` on a later connection using the same endpoint, trust policy, groups, credentials and ALPN configuration. Treat it as a credential: it contains a resumption PSK and must not be logged, shared, or accepted from untrusted storage. The server rejects expired tickets and ignores tickets with inconsistent advertised age; a bad binder on an eligible ticket aborts the connection.

---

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

### Constant-Time Taint Verification (`--ct-check`)

`alien-ir-verify --ct-check <fn>:<i,j,...>` checks that the named function never lets a secret parameter reach a timing sink. It runs two analyses over the compiler's own output and fails closed on anything it does not model:

- **Level A** ([`tools/ir_verify/xa_irv_ct_air.aln`](../tools/ir_verify/xa_irv_ct_air.aln)) works on target-independent AIR-L. It tracks a `(value-taint, region-set)` lattice with known bits, a conservative region store for heap content, and interprocedural call contexts.
- **Level B** works on the final post-RA MIR of either backend. On x86-64 ([`tools/ir_verify/xa_irv_ct.aln`](../tools/ir_verify/xa_irv_ct.aln)) it tracks physical registers, `RFLAGS`, exact stack spill slots, and the same region store. On AArch64 ([`tools/ir_verify/xa_irv_ct_a64.aln`](../tools/ir_verify/xa_irv_ct_a64.aln), selected by `--arch aarch64` / `--target aarch64-linux` or an `xa-air-a64-mir-dump`) it reuses that machine state with `x0..x30`, `sp`, `v0..v31` and `NZCV`, models `xzr`, `sp`-relative frames and `stp`/`ldp` pairs, the `x28` thread control block, decoded logical immediates and bitfield moves, and arguments in `x0..x7`.

Both levels reject secret branch conditions (`br`/`jcc` on secret `RFLAGS`, `b.cond` on secret `NZCV`, `cbz`/`cbnz`/`tbz`/`tbnz` on a secret register), secret `switch` indices, indirect jumps/calls (jump-table `jmp`/`br` through a public register to the audited table targets is allowed), secret memory base/index operands, secret `div`/`idiv`/`sdiv`/`udiv`/`srem` operands, secret variable shift counts (`cl`, `lslv`/`lsrv`/`asrv`/`rorv`), secret allocation lengths, secret floating-point operands, secret stores into the thread control block, unaudited runtime helpers (Level B has no blind whitelist), and unmodeled opcodes (including AArch64 exclusive/LSE atomics and system registers). `cmovcc`, `setcc`, `adc`, `sbb`, `csel`/`csinc`/`csinv`/`csneg`/`cset`, `mul`/`madd`/`msub`/`smulh`/`umulh` and constant shifts are permitted and propagate taint. AIR-L has no `l.fmin`/`l.fmax` opcode and neither MIR has a `minsd`/`maxsd`/`fmin`/`fmax` form, so any future floating-point min/max lowering fails closed as an unmodeled opcode until it is modeled.

```bash
build/alien-ir-verify --file prog.aln --ct-check ed-reduce64-ct:0s --ct-check ct-select-bytes:0x,1s,2s
build/alien-ir-verify --file prog.aln --ct-check bytes-ct-eq:0s,1s --ct-declassify bytes-ct-eq-loop
build/alien-ir-verify --arch aarch64 --file prog.aln --ct-check ed-reduce64-ct:0s   # AArch64 Level B
build/alien --strict-types --lib-dir lib -O2 --file tests/crypto/ct_taint_test.aln --run main   # 301 checks at -O1/-O2 on x86-64 and AArch64
```

Live audits (both targets, both levels, `-O1` and `-O2`): `exp.crypto_scalar25519` (`ed-reduce64-ct`, `ed-scalar-muladd-ct`, `ed-scalar-lt-l-ct`), the ML-KEM Barrett/Montgomery/`fqmul`/`compress-d`/`decompress-d` arithmetic and full forward/inverse NTT, the ML-DSA Montgomery/`reduce32`/`caddq`/`freeze`/`high-bits`/`low-bits`/`make-hint`/`use-hint` arithmetic and NTT, the bitsliced AES S-box circuit and linear layers, and the P-256 `ct-sel`/`borrow52`/`mul52-lo`/`mul52-hi`/`ct-eq-mask` primitives pass. Pinned findings that still fail closed on both targets: ML-DSA `decompose` and the P-256 `Fe256` limb constructors allocate their struct results through the unaudited `rt_alloc` (unoptimized `make-parts` also dispatches on the tag of each secret field via `rt_val_to_raw_i64`); the bitsliced AES rounds pass their eight secret planes (11 arguments, 8 return values) through thread-control-block scratch slots; and Level A cannot prove the fixnum range of AES key-schedule words that `at` boxes. On x86-64 alone, the AES key schedule also passes a seventh (secret) argument through a thread-control-block slot.

Assumptions: memory accesses stay in bounds; object headers/lengths are below `2^60`; register-passed secret parameters at index `< 6` (x86-64) or `< 8` (AArch64) are modeled at Level B; runtime helper calls clobber the AArch64 caller-saved registers `x0..x17`, `x30` and every vector register; `wasm32` code is not assessed.

---

## 6. The `make verify-crypto` Gate

`make verify-crypto` ([`tests/crypto/run_verify_crypto.aln`](../tests/crypto/run_verify_crypto.aln)) is the single canonical CI gate for Alien's entire cryptography stack. Set `VERIFY_CRYPTO_STRICT=1` (or pass `--strict`) on merge/CI runners with Lean 4.36.0, OpenSSL 3.5+, and `qemu-aarch64` so **any** `[SKIP]` fails closed (exit 1).

`make verify-crypto-lean` runs Step 1 alone (`--lean-only`, zero Python, wired into `make verify`).

| Step | What Runs | Live Verified Result |
|---|---|---|
| **1. Lean 4.36.0 Proof & Extraction Gate** | All 18 files under [`bench/verify/crypto/`](../bench/verify/crypto/) via `run_verify.aln --verify-acr-file` + hand-edited `Field25519Extracted.lean` rejection + [`check-mldsa-extraction.aln`](../bench/verify/crypto/check-mldsa-extraction.aln) + [`check-crypto-extraction.aln --check`](../bench/verify/crypto/check-crypto-extraction.aln) + [`check-aes-poly-extraction.aln --check`](../bench/verify/crypto/check-aes-poly-extraction.aln) | **18 files / 1,005 public theorems** (`1,005/1,005` `#print axioms`, `0 sorry`, `0 axiom`, `0 opaque`, `0 native_decide`), all provenance checks PASS |
| **2. Pure & Linked Crypto Suites (`run_exp_pkg_test.aln crypto`)** | Standalone `--caps none --strict-types -O2` compile of all 13 pure crypto/PQC/JWKS modules + `exp_crypto` (203 checks + 3 MiB RSS/latency bounds), `scalar25519` (3,047 checks), `pqc_mlkem` (98 checks), `pqc_mldsa`, `pqc_slhdsa_hpke` (121 checks), `webauth_jwks`, `wycheproof_acvp`, `sha256_hw_parity`, `ct_dudect_linked` across `-O1`, `-O2`, GC64K, and AArch64 QEMU | **100% PASS** across all native, GC64K, and AArch64 QEMU modes (`0 skips` with `qemu-aarch64`) |
| **3. Bitsliced AES & OS CSPRNG / `SecretBuf`** | [`tests/crypto/aes_ct_test.aln`](../tests/crypto/aes_ct_test.aln) (`-O1`, `-O2`, GC64K) + [`tests/crypto/csprng_secret_test.aln`](../tests/crypto/csprng_secret_test.aln) (with auto `--qemu`) | `AES_CT_TEST PASS n=638`; `PASS csprng_secret_test pass=55 fail=0 skip=0` |
| **4. `dudect` Positive Control** | [`tests/crypto/ct_dudect_harness.aln`](../tests/crypto/ct_dudect_harness.aln) (`-O2`, 256 MiB heap) | `DUDECT_SANITY_OK` (gates on intentional non-CT control detection; CT rows printed for inspection) |
| **5. Live OpenSSL 3.5.9 Differential Fuzzers** | `diff_openssl_fuzz.py` (39,172 checks), `diff_pqc_openssl.py` (42,452 checks), `diff_mldsa_openssl.py` (1,080 checks), `diff_slhdsa_openssl.py` (50 checks), `diff_webauth_jwks_openssl.py` (96 checks) | **82,850 live OpenSSL 3.5.9 checks, `0 mismatches`** across `-O1`, `-O2`, GC64K, AArch64 QEMU, HW AEAD, and forced portable fallback |
| **6. Two-Level CT-Taint Verifier** | `alien-ir-verify --ct-check` via [`tests/crypto/ct_taint_test.aln`](../tests/crypto/ct_taint_test.aln) (fail-closed) | `CT_TAINT_TESTS_PASSED 301 checks` |

```bash
# Lean 4 proof & extraction provenance gate only (zero python3; also run by `make verify`)
make verify-crypto-lean

# Full 6-step cryptography CI gate (strict mode forbids any skipped check)
VERIFY_CRYPTO_STRICT=1 make verify-crypto

# ACR TLS 1.3 + M4 single-owner + X25519MLKEM768 + PSK/HW AEAD suites
./build/alien --acr --strict-types --lib-dir lib -O2 --file tests/acr/t_m4_tls_hardening.aln --run main
./build/alien --acr --strict-types --lib-dir lib -O2 --file tests/acr/t62_acr_hw_aead_tls_psk.aln --run main
```
