# Alien Cryptography: External Audit Scope & Readiness Package

This document is the self-contained scoping package for an **independent third-party cryptographic audit** of Alien's built-in cryptography. It lists every primitive in scope, where its code lives and how large it is, which capability boundary it runs under, its constant-time (CT) status and machine-checked CT-taint coverage, which Lean 4 theorems exist for it (separating proofs about **directly extracted** source from proofs about **hand-written reference models**), which differential and adversarial tests run against it, and what is explicitly out of scope. It ends with a threat model, single-command reproduction instructions and a prioritized checklist for auditors.

> **Status:** Alien's cryptography has **not** undergone an independent external audit. Everything below is internal assurance (formal proofs, differential testing, CT-taint analysis, statistical timing tests and internal adversarial review). It is not FIPS 140-3 or Common Criteria validated.
>
> **Related docs:** [Cryptography Architecture & Disclaimers](CRYPTOGRAPHY.md) · [Crypto Design Spec](ALIEN-CRYPTO-DESIGN.md) · [Verification & Security](verification-and-security.md) · [Crypto Benchmarks](../bench/crypto/README.md) · [`tests/crypto/README.md`](../tests/crypto/README.md)

## Table of Contents

1. [Audit Target & Ground Rules](#1-audit-target--ground-rules)
2. [Assurance Evidence at a Glance](#2-assurance-evidence-at-a-glance)
3. [Primitive Inventory](#3-primitive-inventory)
4. [Lean 4 Proof Inventory: Extraction vs Reference Model](#4-lean-4-proof-inventory-extraction-vs-reference-model)
5. [Constant-Time Evidence & Its Limits](#5-constant-time-evidence--its-limits)
6. [Reproducible Verification](#6-reproducible-verification)
7. [Threat Model](#7-threat-model)
8. [Out of Scope & Known Boundaries](#8-out-of-scope--known-boundaries)
9. [Priority Audit Focus Checklist](#9-priority-audit-focus-checklist)

---

## 1. Audit Target & Ground Rules

- **Pin a commit.** Record `git rev-parse HEAD` at kickoff; every count in this document was measured on the revision that added it and must be re-measured on the pinned commit with the commands in [Section 6](#6-reproducible-verification).
- **Language and toolchain.** All primitives are written in Alien (an S-expression language) and compiled by Alien's own self-hosted compiler to static x86-64 and AArch64 ELF binaries with no libc, OpenSSL or C code. Hardware AEAD and SHA leaves are machine code emitted by the compiler's own encoders (no external assembler). The compiler is therefore part of the trusted computing base (TCB); its Stage-2 == Stage-3 byte-for-byte fixed point is checked by `make`.
- **Two tiers of code.**
  - *Pure library modules* under [`lib/exp/`](../lib/exp/) compile under `--caps none --strict-types`: the compiler statically rejects any filesystem, network, process or FFI effect in them.
  - *Runtime builtins* under [`src/`](../src/) (AES-GCM, ChaCha20-Poly1305, SHA-256, Keccak, `i64-vec-ntt`, CSPRNG, zeroization) are written in Alien-S (a typed runtime dialect lowered through the same AIR pipeline), plus hand-emitted ISA-specific leaves.
- **Protocol layer.** TLS 1.3 and QUIC live in [`lib/acr_tls*.aln`](../lib/acr_tls.aln) and [`lib/acr_quic*.aln`](../lib/acr_quic.aln) and run under the opt-in ACR actor runtime (`--acr`), with `!io`, `!fs-ro` and `!actors` capabilities (sockets go through the `--acr` runtime's `!io` builtins).

## 2. Assurance Evidence at a Glance

Runtime evidence below comes from a baseline `VERIFY_CRYPTO_STRICT=1 make verify-crypto` run on x86-64 with Lean 4.36.0, OpenSSL 3.5.9, OpenSSH `ssh-keygen` and `qemu-aarch64`. The current proof inventory is in [Section 4](#4-lean-4-proof-inventory-extraction-vs-reference-model).

| Evidence | Measured value | Source |
|---|---|---|
| Lean 4.36.0 proof gate | 0 `sorry` / `axiom` / `opaque` / `native_decide` / `macro`, `-DwarningAsError=true`, all public theorems axiom-audited | [Section 4](#4-lean-4-proof-inventory-extraction-vs-reference-model), [`bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) |
| Extraction drift checks | Live re-extraction plus negative checks (hand-edited artifacts must be rejected) | `check-mldsa-extraction.aln`, `check-p256-extraction.aln`, `check-crypto-extraction.aln`, `check-aes-poly-extraction.aln` |
| OpenSSL 3.5.9 differential checks | **83,335**, 0 mismatches (39,172 classical + runtime AEAD; 42,452 SHA-3 / ML-KEM / hybrids; 1,080 ML-DSA of which 945 are OpenSSL checks; 50 SLH-DSA; 96 JWKS/JWS; 485 RFC 9180 HPKE / X-Wing) | [`tests/crypto/diff_*.py`](../tests/crypto/) |
| HW AEAD v2 OpenSSL sweep | 1,289 lengths in `0..16384`, 6 sweeps (6,773 digest comparisons) across hardware, `ALIEN_NO_HW_AEAD=2` (4-block AES-NI), `ALIEN_NO_HW_AEAD=1` and AArch64, plus the Windows x64 / Apple arm64 leaf-linkage audit; 17/17 checks | [`tests/crypto/hw_aead_v2_driver.aln`](../tests/crypto/hw_aead_v2_driver.aln) |
| Live protocol interop | ML-DSA-44/65/87 X.509 with OpenSSL, `mlkem768x25519-sha256` with `ssh-keygen`, TLS 1.3 and QUIC `X25519MLKEM768` with OpenSSL `s_server` / `s_client` on x86-64 and AArch64 | `pqc_x509_ssh_test.aln`, `t63_acr_tls_aes256_mldsa_pq.aln`, `t64_acr_quic_pq_hw_aead.aln` |
| CT-taint verifier | **369** checks spanning AIR-L (Level A) and post-RA MIR (Level B) on **x86-64 and AArch64** at `-O1` and `-O2` | [`tests/crypto/ct_taint_test.aln`](../tests/crypto/ct_taint_test.aln) |
| Statistical timing | `dudect` Welch t-test harnesses (7 CT rows + gated non-CT positive control; 7 linked native experiments + early-exit control) | [`ct_dudect_harness.aln`](../tests/crypto/ct_dudect_harness.aln), [`ct_dudect_linked.aln`](../tests/crypto/ct_dudect_linked.aln) |
| Adversarial vectors | **946** Wycheproof-derived assertions over every classical primitive (AES-128/256-GCM, ChaCha20-Poly1305, X25519, Ed25519, ECDSA P-256, RSA PKCS#1 v1.5 / PSS, HMAC, HKDF, PBKDF2) and **355** ACVP-style FIPS 203 / 204 / 205 known-answer and edge assertions (ML-KEM-768/1024, ML-DSA-44/65/87, SLH-DSA-SHAKE/SHA2-128f/s), every expected value pinned against OpenSSL 3.5.9, at `-O1`/`-O2`/GC64K and AArch64; plus the earlier curated set. Vectors are generated locally in the upstream Wycheproof and ACVP test-group taxonomy (**not** an import of the upstream JSON files and **not** an ACVP certificate) | [`wycheproof_corpus_test.aln`](../tests/crypto/wycheproof_corpus_test.aln), [`acvp_pqc_kat_test.aln`](../tests/crypto/acvp_pqc_kat_test.aln), [`wycheproof_acvp_test.aln`](../tests/crypto/wycheproof_acvp_test.aln) |

## 3. Primitive Inventory

Line counts are physical lines (`wc -l`) on the revision that added this document. "CT-taint" means the named functions pass `alien-ir-verify --ct-check` at both levels on both targets; "not audited" means no function of that primitive is checked by the verifier today (its CT status rests on construction, review and `dudect` sampling). OpenSSL, Wycheproof-style and `dudect` columns refer to the drivers in [Section 2](#2-assurance-evidence-at-a-glance).

| Primitive | Standard | Code (lines) | Capability | Constant-time status / CT-taint | Lean 4 | Tests | Known boundaries |
|---|---|---|---|---|---|---|---|
| SHA-256, HMAC-SHA256 | FIPS 180-4, RFC 2104/4231 | Builtin in [`src/xa_air_rt_w1_data_str.aln`](../src/xa_air_rt_w1_data_str.aln) (2,032), SHA-NI leaf in [`src/xa_comp_mod_tramp.aln`](../src/xa_comp_mod_tramp.aln) (2,533), [`lib/exp/crypto.aln`](../lib/exp/crypto.aln) (1,595), [`lib/exp/crypto_hash.aln`](../lib/exp/crypto_hash.aln) (189) | Pure builtin / `--caps none` | Data-independent compression; HW leaves are hand-emitted. Not audited | None | OpenSSL diff (`sha256`, `hmac_sha256`), HW/scalar parity at 518 lengths on both targets | Tag compare must use `ct-eq` / `bytes-ct-eq` |
| SHA-512 / HMAC-SHA512 / HKDF / PBKDF2 | FIPS 180-4, RFC 4231/5869/8018 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln) (709) | `--caps none` | Split 32-bit lanes, data-independent. Not audited | None | OpenSSL diff (`sha512`, `hmac_sha512`, `hkdf_sha256`, `pbkdf2_sha256`), Wycheproof corpus (block-size keys, HKDF-SHA256/512 `255 * HashLen` limits, `iterations = 0`) | TLS SHA-384 uses this portable core |
| SHA-3 / SHAKE | FIPS 202 | Keccak builtins in [`src/xa_air_rt_w1_data_aead.aln`](../src/xa_air_rt_w1_data_aead.aln) (1,861), [`lib/exp/crypto_sha3.aln`](../lib/exp/crypto_sha3.aln) (121) | `--caps none` | Branch-free builtins with a CT summary (public pointer, lengths, rate, domain byte); SHA3-256/512 and SHAKE128 callers pass CT-taint | None | 42,452-check PQC OpenSSL driver incl. every rate boundary | Builtin bodies are trusted through the summary |
| ChaCha20, Poly1305, ChaCha20-Poly1305 | RFC 8439 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), AVX2 leaf in [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln) (2,021), portable runtime in [`src/xa_air_rt_w1_data_aead.aln`](../src/xa_air_rt_w1_data_aead.aln), [`lib/acr_quic_crypto.aln`](../lib/acr_quic_crypto.aln) (868) | `--caps none` / pure builtin | ARX, masked Poly1305 final subtraction, verify-before-decrypt. Not audited (pure-Alien and leaf) | `ChaChaGhashAesProofs` (model), `Poly1305Proofs` (model), `Poly1305ExtractedProof` (extraction) | OpenSSL diff (`chacha20_xor`, `poly1305`, seal/open, runtime AEAD incl. forced portable and AArch64, 7 AVX2 leaf cases), Wycheproof corpus (15/16/17-byte padding, every tag byte), `dudect` rows | AVX2 leaf outside MIR |
| AES-128/256 bitsliced | FIPS 197, SP 800-38A | [`lib/exp/crypto_aes_ct.aln`](../lib/exp/crypto_aes_ct.aln) (331) | `--caps none` | Table-free Boyar-Peralta S-box; S-box circuit and linear layers pass CT-taint; rounds and key schedule are **pinned fail-closed findings** (secret planes through TCB scratch slots) | `AesCtExtractedProof` (extraction, 67) + `ChaChaGhashAesProofs` | 638 checks at `-O1`/`-O2`/GC64K, OpenSSL diff (`aes_ct_ecb`, `aes_ct_ctr`) | Used by HPKE and the portable path |
| AES-128/256-GCM (runtime) | FIPS 197, SP 800-38D | [`src/xa_air_rt_w1_data_aead.aln`](../src/xa_air_rt_w1_data_aead.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`src/xa_comp_aead_a64.aln`](../src/xa_comp_aead_a64.aln) (776) | Pure builtin | VAES + VPCLMULQDQ or AES-NI + PCLMULQDQ (x86-64), AESE/AESMC + PMULL (AArch64, `AT_HWCAP`-gated); arithmetic S-box + masked GHASH fallback (`ALIEN_NO_HW_AEAD=1`). Not audited (hand-emitted leaves) | `ChaChaGhashAesProofs` (model, GHASH and GCM algebra) | Runtime AEAD OpenSSL diff (2,217 cases x 6 modes), HW AEAD v2 sweep, NIST SP 800-38D cases 1-4 / 13-16, QEMU op-log evidence, Wycheproof corpus (runtime and pure paths: tag / AAD / ciphertext mutations, inc32 wrap) | Only 96-bit IVs (other Wycheproof-valid IV sizes fail closed); feature-detection and dispatch are in scope |
| X25519 | RFC 7748 | [`lib/exp/crypto_field25519.aln`](../lib/exp/crypto_field25519.aln) (323), [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln) (1,981) | `--caps none` | Fixed 255-step ladder with masked swaps; CT low-order rejection; `acr_tls` base uses a masked comb. Ladder not audited | `Field25519Proofs` (model, 132), `Field25519ExtractedProof` (extraction, 72) | RFC 7748 1,000-iteration, OpenSSL diff (`x25519`, `x25519_base`), Wycheproof corpus (all low-order encodings, twist points, `u >= p`), `dudect` | |
| Ed25519 | RFC 8032 | [`lib/exp/crypto.aln`](../lib/exp/crypto.aln), [`lib/exp/crypto_scalar25519.aln`](../lib/exp/crypto_scalar25519.aln) (185), [`lib/acr_tls.aln`](../lib/acr_tls.aln) | `--caps none` | Masked fixed-base comb; scalar `mod L` (`ed-reduce64-ct`, `ed-scalar-muladd-ct`, `ed-scalar-lt-l-ct`) passes CT-taint; verification vartime on public data | `Ed25519Proofs` (model, 71), `Scalar25519ExtractedProof` (extraction, 23) | 3,047 scalar checks, OpenSSL diff (sign/verify/pub, TLS variants), Wycheproof corpus (S >= L, small-order and non-canonical A / R, lengths), `dudect` | Comb table scan not audited |
| ECDSA P-256 (sign, keygen, verify) | FIPS 186-4, RFC 6979 | [`lib/exp/crypto_p256.aln`](../lib/exp/crypto_p256.aln), re-exported by [`lib/exp/x509_crypto.aln`](../lib/exp/x509_crypto.aln), delegated from [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln) | `--caps none` | Precomputed fixed-base comb (masked full-table scans, exception-free mixed additions), complete formulas for the final combination, allocation-free fixed-limb Montgomery mod `p` and `n`, constant-time safegcd inversions; the limb helpers, the masked comb-table limb scan over packed `i64-vec` tables and the limb-based comb digit recoding pass CT-taint on both targets (on AArch64 also the 5-limb reductions, the masked 5-limb lookup and the divstep kernel); **pinned findings**: the safegcd batch updates (`i64-vec` limb range unproven) on both targets, and on x86-64 the 5-limb returns (thread-control-block slots) and the 8-argument divstep kernel (stack arguments) | `P256ExtractedProof` (field add/sub/neg, scalar add/reduce, mask semantics) | OpenSSL diff (`ecdsa_p256_*`), RFC 6979 vectors, [`tests/crypto/p256_fast_test.aln`](../tests/crypto/p256_fast_test.aln) (comb vs reference ladder, table provenance, edge cases), Wycheproof corpus (range, DER, key and extreme-scalar classes on both verifiers), linked `dudect` (key derivation, signing) | Verify is variable-time wNAF on public data |
| RSA PKCS#1 v1.5 / PSS verify | RFC 8017 | [`lib/exp/x509_crypto.aln`](../lib/exp/x509_crypto.aln), [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln) | `--caps none` | Public-key only (no RSA private operations). Not applicable | `TlsAndAsn1Proofs` (model, encoding canonicality) | OpenSSL diff (`rsa_pkcs1_verify`, `rsa_pss_verify`), Bleichenbacher hostile suite, Wycheproof corpus (DigestInfo, padding, salt, trailer, range and exponent classes on both verifiers) | `3 <= e < 2^32`, 16,384-bit cap |
| ML-KEM-768/1024 | FIPS 203 | [`lib/exp/crypto_mlkem.aln`](../lib/exp/crypto_mlkem.aln) (484), [`lib/exp/crypto_mlkem_ntt.aln`](../lib/exp/crypto_mlkem_ntt.aln) (728), `i64-vec-ntt` & `i64-vec-pqmul` builtins | `--caps none` | Barrett/Montgomery/`fqmul`/`compress-d`/`decompress-d` and full NTT/INTT pass CT-taint; FO implicit rejection masked (not audited end-to-end) | `MlKemProofs` (model, 123), `MlKemNttExtractedProof` (extraction, 54) | 100 KAT checks, 42,452-check OpenSSL driver, ACVP-style suite (boundary seeds, Section 7.2 modulus checks, `H(ek)` mismatch, FO rejection KATs), linked `dudect` (valid vs FO rejection) | |
| ML-DSA-44/65/87 | FIPS 204 | [`lib/exp/crypto_mldsa.aln`](../lib/exp/crypto_mldsa.aln) (577), [`lib/exp/crypto_mldsa_ntt.aln`](../lib/exp/crypto_mldsa_ntt.aln) (299) | `--caps none` | Oblivious `ExpandS` / `SampleInBall` compaction, combined reject mask; reductions, hints and NTT pass CT-taint; `decompose` is a **pinned finding** (`rt_alloc`); verify vartime | `MlDsaProofs` (model), `MlDsaNttExtractedProof` (extracted scalar arithmetic and masks) | 1,080 checks on x86-64 and AArch64 (945 OpenSSL), ACVP-style suite (contexts 0 / 4 / 255 / 256 bytes, hint and `z` bound encodings) | Full signing loop not audited |
| SLH-DSA (SHAKE-128f/s, SHA2-128f/s) | FIPS 205 | [`lib/exp/crypto_slhdsa.aln`](../lib/exp/crypto_slhdsa.aln) (587) | `--caps none` | Hash-based; secret material flows only through hash calls. Not audited | None | 50/50 OpenSSL keygen and cross-sign/verify, ACVP-style KATs for all 4 sets | Not negotiated in TLS |
| HPKE + X-Wing | RFC 9180, `0x647A` | [`lib/exp/crypto_hpke.aln`](../lib/exp/crypto_hpke.aln) (1,015) | `--caps none` | Composition of the primitives above | None | 121 checks (all 4 modes + X-Wing KATs), 485-check bidirectional differential against an independent Python + OpenSSL RFC 9180 / X-Wing oracle (4 modes x AES-128-GCM / AES-256-GCM / ChaCha20-Poly1305) | OpenSSL has no HPKE API, so the oracle is a reference implementation over OpenSSL primitives |
| TLS 1.3 (+ `X25519MLKEM768`, ML-DSA certs, PSK) | RFC 8446, `0x11EC`, `0x0904`-`0x0906` | [`lib/acr_tls.aln`](../lib/acr_tls.aln) (1,981), [`acr_tls_msg.aln`](../lib/acr_tls_msg.aln) (1,048), [`acr_tls_asn1.aln`](../lib/acr_tls_asn1.aln) (1,080), [`acr_tls_psk.aln`](../lib/acr_tls_psk.aln) (366), [`acr_tls_pqc.aln`](../lib/acr_tls_pqc.aln) (118), [`acr_tls_vault.aln`](../lib/acr_tls_vault.aln) (87), [`acr_grpc_tls.aln`](../lib/acr_grpc_tls.aln) (366) | `!io !fs-ro !actors` (`--acr`) | Inherits primitive status; Finished/binder compares use `bytes-ct-eq`. Not audited | `TlsAndAsn1Proofs` (model, 70: single-owner epochs, record limits, DER canonicality) | `t63` (x86-64 `-O1`/`-O2`, AArch64), `t62`, `t_m4_tls_hardening`, `t34` mTLS, live OpenSSL interop | No 0-RTT; no SLH-DSA / composite certs |
| QUIC v1 (+ hybrid, AES-256-GCM-SHA384, ML-DSA, HW AEAD) | RFC 9000/9001 subset | [`lib/acr_quic.aln`](../lib/acr_quic.aln) (1,998), [`acr_quic_crypto.aln`](../lib/acr_quic_crypto.aln) (868), [`acr_quic_wire.aln`](../lib/acr_quic_wire.aln) (1,172), [`acr_quic_cc.aln`](../lib/acr_quic_cc.aln) (323), [`acr_quic_pqc.aln`](../lib/acr_quic_pqc.aln) (55) | `!io !fs-ro !actors` (`--acr`) | Zero-share checks with `ct-eq`; header protection rows in linked `dudect`. Not audited | `QuicH2Safety` (model, in [`bench/verify/acr/`](../bench/verify/acr/)) | `t64` (111 offline vectors incl. pinned SHA-384 schedule, 11 `SecretBuf` vault checks, 13 live handshakes incl. ML-DSA-44/65/87 with key updates, 4 OpenSSL PQ / AES-256-GCM-SHA384 interop, `ALIEN_NO_HW_AEAD=1` child) on x86-64 and AArch64 | Subset implementation |
| ASN.1 / X.509 / PEM / SSH keys | X.690, RFC 5280/6125/7468, OpenSSH | [`lib/exp/asn1.aln`](../lib/exp/asn1.aln) (1,434), [`x509.aln`](../lib/exp/x509.aln) (1,510), [`x509_ext.aln`](../lib/exp/x509_ext.aln) (1,137), [`x509_verify.aln`](../lib/exp/x509_verify.aln) (421), [`pem.aln`](../lib/exp/pem.aln) (416), [`ssh_key.aln`](../lib/exp/ssh_key.aln) (599) | `--caps none` | Public-data parsing with byte, depth and node bounds | `TlsAndAsn1Proofs` (model, DER) | Hostile PKI suite (65,000 mutants), live OpenSSL / `ssh-keygen` oracle | Parsers are a primary DoS surface |
| ML-DSA X.509, SSH `mlkem768x25519-sha256` | LAMPS ML-DSA certs, OpenSSH hybrid KEX, RFC 4253 | [`lib/exp/x509_pqc.aln`](../lib/exp/x509_pqc.aln) (367), [`lib/exp/ssh_pq.aln`](../lib/exp/ssh_pq.aln) (292) | `--caps none` | `both` keys checked with `ct-eq`; all-zero X25519 secret rejected in CT | None | `pqc_x509_ssh_test` at `-O1`/`-O2` with live OpenSSL + `ssh-keygen` | |
| JWT / JWKS / OTP | RFC 7515-7519, 8037, 8725, 4226, 6238 | [`lib/exp/webauth.aln`](../lib/exp/webauth.aln) (929), [`lib/exp/webauth_jwks.aln`](../lib/exp/webauth_jwks.aln) (515) | `--caps none` | `ct-eq` for HMAC tags; P-256 via `exp.x509_crypto` | None | 96/96 OpenSSL JWKS/JWS on 4 configurations | Algorithm-confusion policy is in scope |
| Noise, age, Argon2, Bech32 | Noise XX/IK/NK, age v1, RFC 9106, BIP-173/350 | [`noise.aln`](../lib/exp/noise.aln) (568), [`age.aln`](../lib/exp/age.aln) (548), [`argon2.aln`](../lib/exp/argon2.aln) (1,102), [`bech32.aln`](../lib/exp/bech32.aln) (396) | `--caps none` | Argon2d data-dependent by spec; Bech32 uniform scanning. Not audited | None | 244 checks + 8,000 hostile inputs | Lower priority |
| OS CSPRNG, `SecretBuf`, zeroization | `getrandom(2)`, `arc4random_buf`, `BCryptGenRandom` | [`src/xa_air_rt_w1_sys.aln`](../src/xa_air_rt_w1_sys.aln) (1,709), [`src/xa_air_rt_pal_ffi.aln`](../src/xa_air_rt_pal_ffi.aln) (2,703), [`lib/exp/crypto_secret.aln`](../lib/exp/crypto_secret.aln) (374), [`lib/exp/crypto_secret_ops.aln`](../lib/exp/crypto_secret_ops.aln) (231) | `!fs-ro` (entropy), `!ffi` (`SecretBuf`) | No userspace pool or fallback; `secret-ct-eq` full-length scan; zeroization survives `-O2` (checked with `objdump`) | None | 132/132 checks incl. AArch64 parity, `mlock` VmLck/`ulimit -l 0` fallback and raw post-wipe page inspection | GC `str` copies cannot be wiped |
| CT-taint verifier (assurance tool) | n/a | [`tools/ir_verify/xa_irv_ct_air.aln`](../tools/ir_verify/xa_irv_ct_air.aln) (1,423), [`xa_irv_ct.aln`](../tools/ir_verify/xa_irv_ct.aln) (1,130), [`xa_irv_ct_a64.aln`](../tools/ir_verify/xa_irv_ct_a64.aln) (802) | Tool | A false PASS here undermines every CT-taint row above | None | 369 positive / negative / synthetic MIR checks | Soundness review requested |

## 4. Lean 4 Proof Inventory: Extraction vs Reference Model

The proof gate runs `./bench/verify/run_verify.aln --verify-acr-file <file>` on every file (`Init`/`Std` imports only, exact project-module allowlist, `lean -DwarningAsError=true`, one audited `#print axioms` per public theorem). Counts are the gate's own public-theorem counts.

- **Extraction-grounded** files state theorems about Lean definitions that `alien-lean` generated from the shipped `.aln` source. The bridge modules are re-extracted on every gate run and any stale or hand-edited byte fails. They model the source arithmetic (including 61-bit fixnum wrapping) on the stated input ranges, **not** the compiled machine code or its timing.
- **Reference-model** files state theorems about Lean definitions written by hand to mirror the shipped algorithm. A divergence between model and code would not be caught by Lean; it is covered only by tests and review.

| File | Lines | Public theorems | Kind | What it covers |
|---|---:|---:|---|---|
| [`Field25519Extracted.lean`](../bench/verify/crypto/Field25519Extracted.lean) | 2,014 | 84 | Extraction bridge | `alien-lean` output for `lib/exp/crypto_field25519.aln` (84 generic value-model lemmas) |
| [`Field25519ExtractedProof.lean`](../bench/verify/crypto/Field25519ExtractedProof.lean) | 487 | 72 | **Extraction** | Field limb arithmetic over the extracted definitions |
| [`Scalar25519Extracted.lean`](../bench/verify/crypto/Scalar25519Extracted.lean) | 1,953 | 84 | Extraction bridge | `cond-add-l`, `sub-l-borrow`, `muladd-inner` from `crypto_scalar25519.aln` |
| [`Scalar25519ExtractedProof.lean`](../bench/verify/crypto/Scalar25519ExtractedProof.lean) | 453 | 23 | **Extraction** | CT `s < L` borrow chain, canonical `[0, L)` output, overflow-free diagonals |
| [`MlKemNttExtracted.lean`](../bench/verify/crypto/MlKemNttExtracted.lean) | 2,012 | 84 | Extraction bridge | Montgomery / Barrett / `fqmul` / `compress-d` / `decompress-d` |
| [`MlKemNttExtractedProof.lean`](../bench/verify/crypto/MlKemNttExtractedProof.lean) | 460 | 54 | **Extraction** | Exact reduction mod 3329 with ranges, FIPS 203 `Compress_d` / `Decompress_d` |
| [`MlDsaNttExtracted.lean`](../bench/verify/crypto/MlDsaNttExtracted.lean) | 2,117 | 84 | Extraction bridge | Scalar FIPS 204 source slice; generic value-model lemmas |
| [`MlDsaNttExtractedProof.lean`](../bench/verify/crypto/MlDsaNttExtractedProof.lean) | 1,639 | 84 | **Extraction** | Montgomery and butterfly arithmetic, Power2Round, both Decompose parameter sets, bounded hint round trips, norm and reject mask semantics |
| [`P256Extracted.lean`](../bench/verify/crypto/P256Extracted.lean) | 2,216 | 84 | Extraction bridge | Macro-expanded field and scalar limbs, including multiplication and squaring |
| [`P256ExtractedProof.lean`](../bench/verify/crypto/P256ExtractedProof.lean) | 608 | 38 | **Extraction** | Field addition, subtraction, negation and canonicalization; scalar addition and reduction; borrow chains and mask semantics |
| [`AesCtExtracted.lean`](../bench/verify/crypto/AesCtExtracted.lean) | 1,989 | 84 | Extraction bridge | Bitsliced AES core of `crypto_aes_ct.aln` |
| [`AesCtExtractedProof.lean`](../bench/verify/crypto/AesCtExtractedProof.lean) | 641 | 67 | **Extraction** | 113-gate S-box equals FIPS 197 S-box, MixColumns, ShiftRows, `rcon-next` |
| [`Poly1305Extracted.lean`](../bench/verify/crypto/Poly1305Extracted.lean) | 1,953 | 84 | Extraction bridge | Poly1305 clamp, multiply-reduce and freeze limbs of `crypto.aln` |
| [`Poly1305ExtractedProof.lean`](../bench/verify/crypto/Poly1305ExtractedProof.lean) | 299 | 37 | **Extraction** | RFC 8439 clamp, no 61-bit overflow, congruence mod `2^130 - 5`, canonical freeze |
| [`Field25519Proofs.lean`](../bench/verify/crypto/Field25519Proofs.lean) | 1,576 | 132 | Reference model | `GF(2^255 - 19)` arithmetic, inversion, ladder invariants |
| [`Ed25519Proofs.lean`](../bench/verify/crypto/Ed25519Proofs.lean) | 1,029 | 71 | Reference model | Edwards group laws, scalar reduction, canonical signature checks |
| [`Poly1305Proofs.lean`](../bench/verify/crypto/Poly1305Proofs.lean) | 1,610 | 75 | Reference model | 5x26-bit limb bounds, carry reduction, final subtraction |
| [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean) | 2,335 | 196 | Reference model | ChaCha20 quarter-round, counters, GHASH `GF(2^128)`, AES-GCM algebra |
| [`MlKemProofs.lean`](../bench/verify/crypto/MlKemProofs.lean) | 3,496 | 123 | Reference model | NTT / INTT, basemul, `Compress_d`, modulus check, FO rejection |
| [`MlDsaProofs.lean`](../bench/verify/crypto/MlDsaProofs.lean) | 267 | 17 | Reference model | ML-DSA reductions and rounding |
| [`TlsAndAsn1Proofs.lean`](../bench/verify/crypto/TlsAndAsn1Proofs.lean) | 2,124 | 70 | Reference model | TLS single-owner epochs, record limits, DER / PKCS#1 / PSS canonicality |
| **Total** | | **1,647** | | 375 in extraction proof files + 588 bridge lemmas (7 x 84) + 684 reference model |

**Remaining extraction gaps**: P-256's general Montgomery multiplication and squaring (including all intermediate bounds), point arithmetic and safegcd are not proved. The ML-DSA butterfly theorems use the extracted reduction but do not prove the live `i64-vec-ntt` builtin or the full forward/inverse transform. Mask theorems establish which values the masks select or reject, not timing guarantees.

**No Lean coverage**: SHA-2, HMAC, HKDF, PBKDF2, SHA-3, SLH-DSA, HPKE, RSA arithmetic, X.509 path validation, JWKS policy, CSPRNG, zeroization, and the TLS / QUIC handshake state machines beyond the modeled invariants.

## 5. Constant-Time Evidence & Its Limits

Three independent kinds of evidence exist, and none of them alone is a CT proof of the shipped binary:

1. **Construction**: masked selects, fixed iteration counts, no secret-indexed tables, no secret division or variable shifts, verify-before-decrypt.
2. **`alien-ir-verify --ct-check`**: two-level taint analysis over the compiler's own output. Level A runs on AIR-L; Level B runs on post-RA MIR for **both** x86-64 ([`xa_irv_ct.aln`](../tools/ir_verify/xa_irv_ct.aln)) and AArch64 ([`xa_irv_ct_a64.aln`](../tools/ir_verify/xa_irv_ct_a64.aln)). It rejects secret branches, secret memory addresses, secret division and variable shifts, secret allocation lengths, unaudited runtime calls and unmodeled opcodes. Functions that pass on both targets at `-O1` and `-O2`: `bytes-ct-eq`, `ct-diff-mask`, `ct-select-bytes`, the Ed25519 scalar functions, ML-KEM reductions and NTT/INTT, ML-DSA reductions, hints and NTT, SHA3-256/512 and SHAKE128 callers, the bitsliced AES S-box circuit and linear layers, and the P-256 limb helpers, masked comb-table scan and comb digit recoding. Pinned findings that fail closed: ML-DSA `decompose` (`rt_alloc`), the bitsliced AES rounds and key schedule (secret planes through thread-control-block slots), `i64-vec-ntt` with a secret offset or length, the P-256 safegcd batch updates (limb range of their `i64-vec` state unproven), and on x86-64 the P-256 5-limb returns (thread-control-block slots) and 8-argument divstep kernel (stack arguments). Details: [CRYPTOGRAPHY.md, `--ct-check`](CRYPTOGRAPHY.md#constant-time-taint-verification---ct-check).
3. **`dudect`**: Welch t-tests on native timings. Informational only; only the intentional non-CT positive control gates CI.

**Not covered by any machine check**: the hand-emitted AES-NI / PCLMULQDQ / AVX2 / SHA-NI leaves and their AArch64 AESE / PMULL / SHA-2 counterparts (they never pass through MIR), the X25519 ladder, the Ed25519 comb scan, ChaCha20 / Poly1305 / GHASH in pure Alien, full ML-KEM decapsulation and ML-DSA signing, and `wasm32` code generation.

## 6. Reproducible Verification

Prerequisites (checked and installable with `./tools/scripts/setup-deps.sh --check` / `./tools/scripts/setup-deps.sh`): a POSIX shell with coreutils, `make`, Lean 4.36.0 (`lean` on `PATH` or in `$HOME/.local/bin`), OpenSSL 3.5+ with ML-KEM / ML-DSA / SLH-DSA, `/usr/bin/python3` (OpenSSL oracle drivers only), OpenSSH `ssh-keygen`, and `qemu-aarch64` for AArch64 runs on x86-64 hosts. A one-time cold bootstrap needs a C11 compiler.

```bash
# Build the self-hosted toolchain (checks the Stage-2 == Stage-3 fixed point)
make

# The full 7-step cryptography gate; strict mode turns every [SKIP] into a failure
VERIFY_CRYPTO_STRICT=1 make verify-crypto
# expected: 0 failed, 0 distinct skip(s), and VERIFY_CRYPTO_OK

# Lean 4 proofs and extraction drift checks only (no python3; also part of `make verify`)
make verify-crypto-lean

# One proof file through the same static gate
./bench/verify/run_verify.aln --verify-acr-file bench/verify/crypto/Scalar25519ExtractedProof.lean

# Constant-time taint check of a single function (x86-64, then AArch64 Level B)
build/alien-ir-verify --file prog.aln --ct-check ed-reduce64-ct:0s
build/alien-ir-verify --arch aarch64 --file prog.aln --ct-check ed-reduce64-ct:0s

# Classical + PQC benchmark versus OpenSSL and Go (digest parity is checked before timing)
mkdir -p /tmp/crypto-bench && ./bench/crypto/run.aln /tmp/crypto-bench 7 5
```

Gate steps (implemented in [`tests/crypto/run_verify_crypto.aln`](../tests/crypto/run_verify_crypto.aln)): (1) all crypto Lean files + hand-edit rejection + extraction drift checks; (2) `tests/run_exp_pkg_test.aln crypto` (15 zero-capability module compiles, functional suites at `-O1`/`-O2`/GC64K/AArch64); (3) bitsliced AES, CSPRNG / `SecretBuf`, HW AEAD v2 (hardware, `ALIEN_NO_HW_AEAD=1`, `qemu-aarch64`) and ML-DSA X.509 / SSH PQ KEX; (4) `dudect` positive control; (5) 6 OpenSSL differential drivers; (6) CT-taint suite; (7) post-quantum ACR TLS / QUIC suites on x86-64 and AArch64.

## 7. Threat Model

**Assets**: long-term private keys (Ed25519, P-256, ML-DSA, ML-KEM seeds, X25519), TLS / QUIC traffic and resumption secrets, session tickets, password hashes, and the integrity of verified signatures and certificate chains.

**Adversaries in scope**:

- **Active network attacker** (on-path, can inject, drop, replay, reorder and modify TLS 1.3 / QUIC traffic, and run malicious servers or clients): downgrade, key-share and HelloRetryRequest manipulation, PSK binder and ticket confusion, record-limit and sequence wrap, KeyUpdate, Finished and CertificateVerify forgery, transcript confusion between SHA-256 and SHA-384 suites.
- **Malicious input supplier**: hostile DER / PEM / X.509 / JWKS / SSH key / ciphertext / signature encodings aimed at memory exhaustion, parser confusion, signature malleability, algorithm confusion (`alg=none`, `HS*` vs `kty=oct`), low-order points, invalid ML-KEM keys and Bleichenbacher-style oracles.
- **Remote and same-host timing attacker** able to time operations on secrets (no physical access): secret-dependent branches, memory addresses, variable-latency instructions, early-exit comparisons.
- **Post-compromise memory disclosure** (core dumps, forked children, freed pages) against key material.

**Out of the model**: physical side channels (power, EM, acoustic), fault injection and Rowhammer, speculative-execution attacks beyond avoiding secret-dependent branches and addresses, a compromised OS kernel or hypervisor, and a malicious compiler binary (the compiler is in the TCB; its fixed point and differential tests are the mitigation).

## 8. Out of Scope & Known Boundaries

- **No external audit yet; no FIPS / CC validation.** This package exists to start one.
- **Hand-emitted machine-code leaves** (AEAD and SHA on both ISAs) are outside MIR CT-taint; they are tested differentially and by `dudect` only.
- **Lean reference models** (684 public theorems) are not tied to the source by extraction; model-to-code divergence is a review target.
- **Extraction semantics**: `alien-lean` models the source language (61-bit fixnum wrapping, Alien value model), not the compiled code; the extractor and the compiler are both trusted.
- **`wasm32`** code generation is not assessed for constant-time behavior.
- **Garbage-collected `str` values** holding secrets cannot be deterministically wiped and may be copied by the collector; only `SecretBuf` pages are wiped (and only `secret-new-locked` / `secret-lock!` buffers are `mlock`ed, best effort).
- **Adversarial vectors** are generated locally in the Wycheproof and ACVP test-group taxonomy and pinned against OpenSSL 3.5.9; they are not an import of the upstream Wycheproof JSON corpus and not an ACVP certificate. Wycheproof-valid AES-GCM IV sizes other than 96 bits are rejected by policy.
- **Protocol scope**: TLS 1.3 only (no TLS 1.2, no 0-RTT); SLH-DSA and composite certificates are not negotiated; QUIC is a subset implementation; SHA-384 in TLS uses the portable SHA-512 core.
- **Performance** (see [`bench/crypto/README.md`](../bench/crypto/README.md)) is not an audit target, but constant-time choices explain the gaps (for example `p256_sign` at 0.34x OpenSSL).

## 9. Priority Audit Focus Checklist

Ordered by estimated risk times exposure. Each item names the files to start from.

1. **Hand-emitted AEAD, SHA-512 and PQC leaves**: 8-block VAES + VPCLMULQDQ and 4-block AES-NI + PCLMULQDQ GCM, the fused AVX2 / AVX-512VL ChaCha20-Poly1305 leaf, the BMI2 + AVX SHA-512 leaf, and the scalar and AVX2 4-lane Keccak-f[1600], AVX2 ML-DSA / ML-KEM NTT and NTT-domain product leaves with their exact-range gates ([`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln)), AESE / PMULL, NEON ChaCha20 and SHA512H ([`src/xa_comp_aead_a64.aln`](../src/xa_comp_aead_a64.aln)): constant-time behavior, the one-pass x86-64 opens (decrypt, constant-time tag compare, output wipe on mismatch), counter and length overflow, tail handling, frame and register wiping, CPUID / OSXSAVE / XCR0 / `AT_HWCAP` dispatch and the `ALIEN_NO_HW_AEAD=1|2` / `ALIEN_NO_HW_SHA=1` / `ALIEN_NO_HW_PQC=1` fallbacks ([`src/xa_air_rt_w1_data_aead.aln`](../src/xa_air_rt_w1_data_aead.aln)).
2. **P-256 signing and key derivation**: the precomputed comb tables and their exception-freedom argument, complete formulas, safegcd inversions, Montgomery scalar arithmetic and RFC 6979 nonce generation in [`lib/exp/crypto_p256.aln`](../lib/exp/crypto_p256.aln), and the delegation from [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln) (including the pinned x86-64 thread-control-block return-slot finding).
3. **ML-KEM decapsulation and hybrids**: FO implicit rejection, 7.2 modulus check, `X25519MLKEM768` combiner and zero-share handling in TLS ([`lib/acr_tls_pqc.aln`](../lib/acr_tls_pqc.aln)), QUIC ([`lib/acr_quic_crypto.aln`](../lib/acr_quic_crypto.aln)) and SSH ([`lib/exp/ssh_pq.aln`](../lib/exp/ssh_pq.aln)).
4. **ML-DSA signing side channels**: rejection loop, oblivious `ExpandS` / `SampleInBall` compaction, hint generation and the pinned `decompose` finding ([`lib/exp/crypto_mldsa.aln`](../lib/exp/crypto_mldsa.aln), [`lib/exp/crypto_mldsa_ntt.aln`](../lib/exp/crypto_mldsa_ntt.aln)).
5. **TLS 1.3 state machine**: key schedule (SHA-256 and SHA-384), HelloRetryRequest, PSK binders and ticket cipher binding, KeyUpdate, record budgets, single-owner epochs, ML-DSA CertificateVerify, certificate path validation, SAN / NameConstraints ([`lib/acr_tls.aln`](../lib/acr_tls.aln), [`lib/acr_tls_msg.aln`](../lib/acr_tls_msg.aln), [`lib/acr_tls_psk.aln`](../lib/acr_tls_psk.aln), [`lib/acr_tls_asn1.aln`](../lib/acr_tls_asn1.aln)).
6. **QUIC packet protection**: header protection, packet number recovery, key update, Initial secrets and CRYPTO reassembly limits ([`lib/acr_quic.aln`](../lib/acr_quic.aln), [`lib/acr_quic_wire.aln`](../lib/acr_quic_wire.aln)).
7. **Parsers on hostile input**: DER / X.509 / PEM / SSH / JWKS bounds and canonicality, RSA verify padding checks, ML-DSA AlgorithmIdentifier strictness ([`lib/exp/asn1.aln`](../lib/exp/asn1.aln), [`lib/exp/x509*.aln`](../lib/exp/x509.aln), [`lib/exp/webauth_jwks.aln`](../lib/exp/webauth_jwks.aln)).
8. **Assurance-tool soundness**: false-PASS risks in the CT-taint verifier ([`tools/ir_verify/`](../tools/ir_verify/)) and semantic gaps between the `alien-lean` value model and the runtime ([`tools/lean/`](../tools/lean/), [`bench/verify/run_verify.aln`](../bench/verify/run_verify.aln)).
9. **Key lifecycle**: `SecretBuf` allocation, wipe and unmap, `rt_ffi_zeroize` surviving optimization, and residual GC copies ([`lib/exp/crypto_secret.aln`](../lib/exp/crypto_secret.aln), [`src/xa_air_rt_pal_ffi.aln`](../src/xa_air_rt_pal_ffi.aln)); CSPRNG plumbing ([`src/xa_air_rt_w1_sys.aln`](../src/xa_air_rt_w1_sys.aln)).
10. **Unaudited CT paths**: X25519 ladder, Ed25519 comb scan, pure-Alien ChaCha20 / Poly1305 / GHASH, HPKE and SLH-DSA compositions.
