# Alien Cryptography: Architecture, Assurance & Security Disclaimers

Alien ships a self-contained, zero-dependency cryptography stack written directly in Alien (plus hardware-dispatched SHA-256/HMAC-SHA256, AES-128-GCM, and AVX2 ChaCha20-Poly1305 in the portable Alien-S runtime). This page explains why Alien uses pure native cryptography, what the current implementation does well, the exact assurance status of every primitive in today's codebase, the **explicit security disclaimers and current limitations** you should evaluate before deploying it in production, and the canonical `make verify-crypto` CI gate.

> **Related docs:** [README](../README.md) · [Security Showcase](SECURITY-SHOWCASE.md) · [External Audit Scope](CRYPTO-AUDIT-SCOPE.md) · [Verification & Security](verification-and-security.md) · [Multi-Target & FFI v2](MULTI-TARGET.md) · [ACR Runtime](ACR.md) · [API Reference](api-reference.md) · [Opt-in `lib/` Catalog](../lib/README.md)

## Table of Contents

1. [Overview: Why Alien Uses Pure Zero-Dependency Cryptography](#1-overview-why-alien-uses-pure-zero-dependency-cryptography)
2. [What Alien Crypto Does Well](#2-what-alien-crypto-does-well)
3. [Primitive-by-Primitive Assurance Matrix](#3-primitive-by-primitive-assurance-matrix)
4. [Important Security Disclaimers & Current Limitations](#4-important-security-disclaimers--current-limitations)
5. [Quickstart Examples & Verification Commands](#5-quickstart-examples--verification-commands)
6. [The `make verify-crypto` Gate](#6-the-make-verify-crypto-gate)
7. [Performance Snapshot](#7-performance-snapshot)

Auditors: the self-contained external audit scoping package (primitive inventory, threat model, reproduction commands and priority checklist) is [`CRYPTO-AUDIT-SCOPE.md`](CRYPTO-AUDIT-SCOPE.md).

---

## 1. Overview: Why Alien Uses Pure Zero-Dependency Cryptography

Alien's core design invariant is **zero external dependencies** across compilation, linking, and runtime execution:

- **Zero OpenSSL / BoringSSL across all 10 targets**: Static Linux ELF64 executables (`x86-64-linux`, `aarch64-linux`) are fully libc-free. Library and archive targets (`--lib` on Linux, Apple Mach-O `aarch64-apple-darwin`/`aarch64-apple-ios`/`aarch64-apple-ios-sim`, Android NDK `aarch64-linux-android`/`x86-64-linux-android`, Windows COFF64 `x86-64-pc-windows-msvc`, and WebAssembly `wasm32-unknown-unknown`/`wasm32-wasi`) link only the platform system library (`libc`/`pthread`, `libSystem`, Bionic `libc.so`, or Windows system DLLs), never an external crypto library. Every target compiles the exact same pure-Alien crypto modules with no OpenSSL ABI mismatch or dynamic `.so`/`.dylib` version drift.
- **Static `--caps none --strict-types` capability isolation**: All core pure cryptographic modules ([`lib/crypto.aln`](../lib/crypto.aln), [`lib/crypto_field25519.aln`](../lib/crypto_field25519.aln), [`lib/crypto_scalar25519.aln`](../lib/crypto_scalar25519.aln), [`lib/crypto_hash.aln`](../lib/crypto_hash.aln), [`lib/crypto_aes_ct.aln`](../lib/crypto_aes_ct.aln), [`lib/crypto_sha3.aln`](../lib/crypto_sha3.aln), [`lib/crypto_mlkem_ntt.aln`](../lib/crypto_mlkem_ntt.aln), [`lib/crypto_mlkem.aln`](../lib/crypto_mlkem.aln), [`lib/crypto_mldsa_ntt.aln`](../lib/crypto_mldsa_ntt.aln), [`lib/crypto_mldsa.aln`](../lib/crypto_mldsa.aln), and [`lib/crypto_hpke.aln`](../lib/crypto_hpke.aln)), along with [`lib/asn1.aln`](../lib/asn1.aln), [`lib/x509.aln`](../lib/x509.aln), [`lib/noise.aln`](../lib/noise.aln), [`lib/age.aln`](../lib/age.aln), [`lib/argon2.aln`](../lib/argon2.aln), [`lib/bech32.aln`](../lib/bech32.aln), [`lib/webauth.aln`](../lib/webauth.aln), and the misuse-resistant layer [`lib/crypto_safe.aln`](../lib/crypto_safe.aln), compile under `--caps none --strict-types`. The compiler statically proves they perform zero filesystem, network, process-exec, or FFI I/O.
- **Native speed without external assembly or C**:
  - Compile-time unrolled macro kernels for ChaCha20 (`chacha20-double-round` / `chacha20-unrolled-xor64`), Karatsuba GHASH (`ghash-karatsuba-step`), and 25519 field arithmetic (`fp-wide` / `fp-carry` in [`lib/crypto_field25519.aln`](../lib/crypto_field25519.aln)) keep state in unboxed machine registers with minimal per-block allocation.
  - Five 51-bit radix limbs using widening `fxmulhi` (`floor(a * b / 2^60)`) implement `GF(2^255 - 19)` multiplication, squaring, and inversion with a fixed carry schedule; constant-time radix-`2^21` limbs implement Ed25519 scalar `mod L` arithmetic ([`lib/crypto_scalar25519.aln`](../lib/crypto_scalar25519.aln)).
  - A compile-time radix-16 fixed-base comb table (`ed-comb-table-lit`, 26,880 bytes in affine Niels form) accelerates Ed25519 key generation and signing (and X25519 base-point multiplication in [`lib/acr_tls.aln`](../lib/acr_tls.aln); `crypto/x25519-base` uses the Montgomery ladder with `u = 9`).
  - Hardware runtime dispatch accelerates SHA-256/HMAC-SHA256 (`rt_sha256_blocks_shani` in [`src/xa_comp_mod_tramp.aln`](../src/xa_comp_mod_tramp.aln) + ARMv8 SHA-2), AES-128/256-GCM (4-block pipelined AES-NI + Karatsuba PCLMULQDQ GHASH), and ChaCha20-Poly1305 (AVX2) in [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), AES-128-ECB and four-block AES-128/256-GCM (AESE/AESMC + PMULL/PMULL2), four-block ChaCha20-Poly1305 (NEON), Keccak-f[1600] (FEAT_SHA3), and polynomial arithmetic (NEON) on AArch64 Linux and Android in [`src/xa_comp_aead_a64.aln`](../src/xa_comp_aead_a64.aln), with `AT_HWCAP` dispatch and portable constant-time arithmetic fallbacks in [`src/xa_air_rt_w1_data_aead.aln`](../src/xa_air_rt_w1_data_aead.aln) and [`src/xa_air_rt_w1_data_str.aln`](../src/xa_air_rt_w1_data_str.aln).
- **Direct Lean 4 formal verifiability**: Because the cryptographic core is pure and immutable, functions map directly to mathematical functions in Lean 4 -- both as hand-checked mathematical models and via direct `alien-lean` extraction (`Field25519Extracted.lean`, `Scalar25519Extracted.lean`, `MlKemNttExtracted.lean`, `MlDsaNttExtracted.lean`, `AesCtExtracted.lean`, `Poly1305Extracted.lean`) -- without modeling C pointer aliasing, manual `malloc`/`free` framing, or signed-integer undefined behavior.

---

## 2. What Alien Crypto Does Well

### Strict Canonical RFC Enforcement

Alien's cryptographic primitives fail closed on non-canonical encodings, malformed inputs, and malleable signatures:

- **X25519 (RFC 7748)**: Applies RFC 7748 scalar clamping (`x25519-clamp-scalar`), ignores bit 255 on u-coordinate decode (`fp-load`), and rejects all-zero low-order shared secrets in constant time (`x25519` in [`lib/crypto.aln`](../lib/crypto.aln)).
- **Ed25519 (RFC 8032)**: Enforces strict canonical signature verification (`ed25519-verify`): `0 <= S < L` (`ed-scalar-lt-l`), canonical `y < p` decoding, rejection of non-zero sign bits when `x = 0` (`ed-decode-point`), and explicit `[8]P = O` small-order torsion point rejection on both `R` and `A` (`ed-small-order-p`). `ed25519-expand-key` derives the clamped scalar, nonce prefix and public key once for `ed25519-sign-expanded` (one base-point multiplication per signature instead of two). The expanded key is opaque: its public key is always derived from the seed inside the module, so a caller cannot pair a seed with a mismatched public key (the double-public-key flaw that leaks the secret scalar through reused nonces).
- **ChaCha20 & ChaCha20-Poly1305 AEAD (RFC 8439)**: Enforces 32-bit block counter bounds and rejects counter wrap (`chacha20-check-inputs`), and strictly verifies the 16-byte Poly1305 tag in constant time before decrypting any plaintext (`chacha20-poly1305-open`).
- **Post-Quantum Cryptography (NIST FIPS 202 / 203 / 204 & RFC 9180 HPKE)**:
  - **SHA-3 & SHAKE (FIPS 202)** ([`lib/crypto_sha3.aln`](../lib/crypto_sha3.aln)): Keccak-f[1600] and the sponge run in the constant-time runtime builtins [`bytes-keccak-f1600`, `bytes-keccak-absorb` and `bytes-keccak-sponge`](api-reference.md#6-cryptography-13), supporting SHA3-224/256/384/512 and SHAKE128/256 with streaming squeeze and rate-boundary testing. `shake-x4` / `x4-out` / `x4-xof` run four independent SHAKE streams in one [`bytes-keccak-xof4x`](api-reference.md#6-cryptography-13) pass (an AVX2 4-lane Keccak leaf on x86-64, portable elsewhere or with `ALIEN_NO_HW_PQC=1`), and a stream that needs more output keeps squeezing from its own final state.
  - **ML-KEM-768 & ML-KEM-1024 (FIPS 203)** ([`lib/crypto_mlkem.aln`](../lib/crypto_mlkem.aln), [`lib/crypto_mlkem_ntt.aln`](../lib/crypto_mlkem_ntt.aln)): Enforces FIPS 203 7.2 encapsulation-key modulus validation (`coeff < 3329`), division-free Barrett `Compress_d` (anti-KyberSlash), constant-time Fujisaki-Okamoto implicit rejection, seed-only `(d, z)` key representation, and TLS 1.3 `X25519MLKEM768` (`0x11EC`). SampleNTT and the CBD PRFs batch four SHAKE streams per pass; `mlkem768-expand-ek` / `mlkem1024-expand-ek` and `mlkem768-expand-dk` / `mlkem1024-expand-dk` validate a key once and cache its decoded `t-hat` (and `s-hat`), the expanded matrix `A-hat` and `H(ek)` for `mlkem-encaps-expanded` / `mlkem-decaps-expanded`, which return the same bytes as the one-shot calls.
  - **ML-DSA-44 / 65 / 87 (FIPS 204)** ([`lib/crypto_mldsa.aln`](../lib/crypto_mldsa.aln), [`lib/crypto_mldsa_ntt.aln`](../lib/crypto_mldsa_ntt.aln)): Pure hedged/deterministic FIPS 204 with fixed-work oblivious `ExpandS`/`SampleInBall` (an order-preserving `O(n log n)` compaction network over every candidate), a variable-time `SampleInBall` only for the public challenge in verification, NTTs in the constant-time [`i64-vec-ntt`](api-reference.md#6-cryptography-13) builtin, combined 4-bound rejection mask (anti-TCHES 2024), strict context-length (`<= 255`) and hint-canonicality checks. `ExpandA`, `ExpandS` and `ExpandMask` batch four SHAKE streams per pass; `mldsa-expand-sk` caches NTT(`A`), NTT(`s1`), NTT(`s2`), NTT(`t0`), `tr` and `K` for `mldsa-sign-expanded` / `mldsa-sign-expanded-deterministic`, and `mldsa-expand-pk` caches NTT(`A`), NTT(`t1 2^d`) and `tr` for `mldsa-verify-expanded`; the signatures and verdicts equal those of `mldsa-sign*` / `mldsa-verify`.
  - **HPKE + X-Wing PQ Hybrid (RFC 9180 / `0x647A`)** ([`lib/crypto_hpke.aln`](../lib/crypto_hpke.aln)): Supports `DHKEM(X25519, HKDF-SHA256)` and hybrid `MLKEM768-X25519` (`0x647A`, X-Wing combiner) across `mode_base`, `mode_psk`, `mode_auth`, and `mode_auth_psk`, with bitsliced AES-128-GCM, AES-256-GCM and ChaCha20-Poly1305 AEADs and SP 800-38D sequence bounds.
- **TLS 1.3 (RFC 8446)**: [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`lib/acr_tls_asn1.aln`](../lib/acr_tls_asn1.aln), [`lib/acr_tls_msg.aln`](../lib/acr_tls_msg.aln), [`lib/acr_tls_psk.aln`](../lib/acr_tls_psk.aln), and [`lib/acr_tls_pqc.aln`](../lib/acr_tls_pqc.aln) implement `TLS_AES_128_GCM_SHA256` (0x1301), `TLS_AES_256_GCM_SHA384` (0x1302, hash-agile SHA-384 key schedule, transcript, Finished, KeyUpdate and 48-byte PSK binders) and `TLS_CHACHA20_POLY1305_SHA256` (0x1303) with ALPN negotiation, mutual TLS (mTLS) client authentication, opt-in PSK session resumption (RFC 8446 4.2.11), X.509 v3 `BasicConstraints`, `KeyUsage`, `ExtendedKeyUsage`, `NameConstraints`, and RFC 6125 mandatory SAN/IP hostname validation (no CN fallback), plus 64-bit record sequence nonce-exhaustion guards (`tls-seq-ok`) that fail closed before wrapping.
- **TLS 1.3 single-owner record state (M4)**: reads and writes consume one shared socket epoch (`rt_acr_tcp_owner_cas`). Only the latest state can authenticate buffered input, seal a record, or transfer ownership. ACR resumes short socket sends from the exact unsent suffix of the sealed ciphertext. A failed write with an unknown offset closes the socket rather than retrying or resealing. `tls-split` ([`lib/acr_grpc_tls.aln`](../lib/acr_grpc_tls.aln)) retires the original epoch in one atomic transition. Old handles cannot read, write, close, or split the handed-off connection.
- **TLS 1.3 record budgets (RFC 8446 5.5)**: Alien applies a conservative per-key limit of `2^23` records for AES-128-GCM and AES-256-GCM and `2^36` for ChaCha20-Poly1305. Both writers reserve the final allowed record for `KeyUpdate` or a terminal alert, and both readers reject records once the limit is reached.
- **TLS 1.3 trust (fail closed)**: `acr-tls-connect` and the HTTPS helpers trust only the system CA bundle with RFC 6125 DNS/IP identity checks; `acr-tls-connect-opts` refuses to connect without `'ca-pem` or `'pin` unless `'insecure-skip-verify` is set, and the explicitly unauthenticated client is `acr-tls-connect-insecure`.
- **TLS 1.3 `X25519MLKEM768` (`0x11EC`), default on**: servers enable and prefer the hybrid group by default (HelloRetryRequest when a client lists it without a share), and clients send `X25519MLKEM768` and `X25519` key shares by default, so they negotiate the hybrid with PQ-capable servers and fall back to `X25519` against classical-only servers without a retry (`'groups "x25519"` restricts a client to classical key exchange). The shares and the 64-byte secret come from [`lib/crypto_mlkem.aln`](../lib/crypto_mlkem.aln); interop with OpenSSL 3.5 `s_server` / `s_client` is tested in [`tests/acr/t_m4_tls_hardening.aln`](../tests/acr/t_m4_tls_hardening.aln) and [`tests/acr/t63_acr_tls_aes256_mldsa_pq.aln`](../tests/acr/t63_acr_tls_aes256_mldsa_pq.aln).
- **TLS 1.3 ML-DSA certificates (`0x0904` / `0x0905` / `0x0906`)**: clients advertise ML-DSA-44/65/87 in `signature_algorithms` and CertificateRequest, verify ML-DSA-signed X.509 chains and pure ML-DSA CertificateVerify signatures (RFC 8446 4.4.3 context string, empty ML-DSA context), and servers and mTLS clients sign with seed-bearing ML-DSA PKCS #8 keys (`'key-kind "mldsa65"`, `acr-tls-parse-ec-key`). Bidirectional OpenSSL 3.5 interop runs in [`tests/acr/t63_acr_tls_aes256_mldsa_pq.aln`](../tests/acr/t63_acr_tls_aes256_mldsa_pq.aln) on x86-64 and AArch64.
- **Strict Codecs (RFC 4648)**: Hex, Base64, Base64url, and unpadded Base64url decoders in [`lib/crypto.aln`](../lib/crypto.aln) reject odd lengths, invalid characters, bad padding, and non-canonical trailing bits.

### Branch-Free, Table-Free Masked Core Paths

- **X25519 Montgomery ladder** (`x25519-ladder`): Uses bit-masked constant-time conditional swaps (`fp-select` / `fp-mask`) and fixed-length 255-step execution.
- **Ed25519 fixed-base scalar multiplication & scalar reduction**: `ed-scalarmult-base` walks the compile-time radix-16 comb using full masked row scans and masked sign selection (`ed-comb-madd`), and `ed-reduce64-ct` / `ed-scalar-muladd-ct` ([`lib/crypto_scalar25519.aln`](../lib/crypto_scalar25519.aln)) perform constant-time fixed-limb `mod L` reduction in both `crypto` and `acr_tls`.
- **Bitsliced AES, ChaCha20, Poly1305 & GHASH**: [`lib/crypto_aes_ct.aln`](../lib/crypto_aes_ct.aln) uses a table-free Boyar-Peralta bitsliced S-box circuit; ChaCha20 operates purely on unboxed ARX words; Poly1305 (`poly1305-finish`) selects `h` vs `h - (2^130 - 5)` branch-free via bit masks; GHASH (`ghash-karatsuba-step`) uses table-free Karatsuba carry-less integer multiplication.
- **Constant-time tag/MAC comparisons**: `ct-eq` ([`lib/crypto.aln`](../lib/crypto.aln)), `bytes-ct-eq` ([`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln)), `secret-ct-eq` ([`lib/crypto_secret.aln`](../lib/crypto_secret.aln)), and `rt_w2p_ct_eq` ([`src/xa_air_rt_w2_par_tcp.aln`](../src/xa_air_rt_w2_par_tcp.aln)) accumulate XOR differences across the full length without early exit on mismatch.

### Misuse-Resistant by Construction (`crypto_safe`)

Most real-world AEAD and signature compromises are API misuse, not broken primitives: a repeated nonce, a key used for the wrong algorithm, plaintext released before the tag is checked, or a weak default. The opt-in [`lib/crypto_safe.aln`](../lib/crypto_safe.aln) module (pure `--caps none --strict-types`, no new primitives) uses Alien's type system to turn these into compile errors:

- **Nonce reuse is a compile-time uniqueness error.** `AeadStream` and `AeadOpenStream` are affine unique `!record` handles. `aead-stream-seal!` consumes the handle and returns the advanced one, with the ciphertext in its `:out` field (read it with `aead-stream-out`). Encrypting twice with one handle is rejected by the compiler (`Uniqueness error: aliased/double use of unique variable ...`), and so are an unannotated binder, a closure capture and a `progn` double use. The rejection also holds under `--no-typecheck`.
  - Nonces are never caller-supplied: each message uses `IV XOR (0^3 || final || BE64(counter))`.
  - Keys and IVs are derived per direction (client to server vs server to client) with HKDF-SHA256 from the key, algorithm and a caller context such as a transcript hash. A message reflected back to its sender fails authentication.
  - Senders refuse (sticky `Err`, no nonce consumed) at the per-key limit: AES-256-GCM `2^24` messages and `2^38` bytes, ChaCha20-Poly1305 `2^48` messages. `aead-stream-limit!` can only lower a limit.
  - Receivers verify before releasing plaintext and close the stream on the first failure (tamper, replay, reordering, wrong context), and `aead-stream-seal-final!` / `aead-stream-open-final!` detect truncation.
  - Boundary: the type system stops *accidental* reuse. Deliberately copying the opaque state out of a handle into a fresh record literal is not prevented (Alien has no nominal unique structs), and two streams created for the same `(key, alg, role, context)` repeat nonces. Use one fresh key or context per session.
- **Stateless nonce misuse is survivable.** `aes256-gcm-siv-seal` / `aes256-gcm-siv-open` implement RFC 8452 AES-256-GCM-SIV over the bitsliced `crypto_aes_ct` core and the existing software GHASH (POLYVAL through the RFC 8452 Appendix A mapping, no new tables). A repeated 12-byte nonce reveals only whether two `(aad, plaintext)` pairs are equal.
- **Key confusion is a compile-time type error.** `Aead256Key`, `GcmSiv256Key`, `Ed25519SignKey`, `Ed25519VerifyKey`, `MlDsa65SignKey`, `MlDsa65VerifyKey`, `HybridKemSecretKey` and `HybridKemPublicKey` are distinct nominal structs.
  - Their constructors are the only way to build them, and they check lengths, Ed25519 point validity (no small-order keys) and ML-KEM-768 modulus validity.
  - Passing a signing key where a verifying key is expected, or an AEAD key where a GCM-SIV key is expected, fails to compile.
  - Secret bytes are never exported; keys compare only through constant-time `key-ct-eq`, and `derive-subkey` is domain-separated HKDF-SHA256 (an empty domain is rejected).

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

Run either with `build/alien --strict-types --caps none --lib-dir lib --file <file> --run main`. Evidence: [`tests/crypto/crypto_safe_test.aln`](../tests/crypto/crypto_safe_test.aln) (one-command driver, `build/alien-run tests/crypto/crypto_safe_test.aln`, running the two suites below at -O1, -O2, GC64K and AArch64), [`tests/crypto/crypto_safe_suite.aln`](../tests/crypto/crypto_safe_suite.aln) (RFC 8452 Appendix C.2 / C.3 vectors, stream wire-format KATs, reflection / replay / truncation / limit rejection, typed RFC 8032 Ed25519, ML-DSA-65 and X25519MLKEM768 round trips), [`tests/crypto/crypto_safe_static_test.aln`](../tests/crypto/crypto_safe_static_test.aln) (12 compile-time rejection cases with exact diagnostics via `build/alien --check-only`, and `--ct-check` on the GCM-SIV secret paths for x86-64 and AArch64 with a mutation control) and [`tests/crypto/diff_gcm_siv_openssl.py`](../tests/crypto/diff_gcm_siv_openssl.py) (840 OpenSSL 3.5.9 `AES-256-GCM-SIV` checks).

### Formal Verification, Differential Fuzzing & CT-Taint Suite (Shipped on `main`)

Alien's cryptography assurance is continuously enforced by [`make verify-crypto`](#6-the-make-verify-crypto-gate):

- **Lean 4.36.0 kernel-checked crypto proofs** (`0 sorry`, `0 axiom`, `0 opaque`, `0 native_decide`, `Init`/`Std` and exact project-module allowlist, `-DwarningAsError=true`, all public theorems axiom-audited via [`bench/verify/run_verify.aln`](../bench/verify/run_verify.aln)). See the [proof inventory](CRYPTO-AUDIT-SCOPE.md#4-lean-4-proof-inventory-extraction-vs-reference-model) for current public theorem counts and the distinction between extracted source proofs, generic extractor lemmas and reference models:
  - [`Field25519Proofs.lean`](../bench/verify/crypto/Field25519Proofs.lean) (**132** theorems): 5x51-bit `GF(2^255 - 19)` arithmetic, `fxmulhi` carry chains, `fp-inv`, and RFC 7748 Montgomery ladder invariants.
  - [`Field25519Extracted.lean`](../bench/verify/crypto/Field25519Extracted.lean) (**84** theorems) + [`Field25519ExtractedProof.lean`](../bench/verify/crypto/Field25519ExtractedProof.lean) (**72** theorems): direct `alien-lean` extraction of `lib/crypto_field25519.aln` with fresh re-extraction provenance check (any stale or hand-edited byte fails closed).
  - [`Poly1305Proofs.lean`](../bench/verify/crypto/Poly1305Proofs.lean) (**75** theorems): 5x26-bit `GF(2^130 - 5)` limb bounds, exact `h1 < 2B - 1` domain, carry reduction, and branch-free final subtraction.
  - [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean) (**196** theorems): ChaCha20 quarter-round bijection, counter-wrap bounds, Karatsuba GHASH `GF(2^128)` soundness, and AES-GCM / bitsliced S-box algebraic laws.
  - [`Ed25519Proofs.lean`](../bench/verify/crypto/Ed25519Proofs.lean) (**71** theorems): twisted Edwards curve group laws, CT radix-`2^21` `mod L` scalar reduction, and canonical RFC 8032 signature/torsion checks.
  - [`TlsAndAsn1Proofs.lean`](../bench/verify/crypto/TlsAndAsn1Proofs.lean) (**70** theorems): TLS 1.3 single-owner tx/rx non-rollback, one-shot `tls-split`, RFC 8446 5.5 / QUIC RFC 9001 AEAD record limits, and DER / PKCS#1 v1.5 / PSS canonicality.
  - [`Scalar25519Extracted.lean`](../bench/verify/crypto/Scalar25519Extracted.lean) (**84** theorems) + [`Scalar25519ExtractedProof.lean`](../bench/verify/crypto/Scalar25519ExtractedProof.lean) (**23** theorems): direct `alien-lean` extraction of `cond-add-l`, `sub-l-borrow` and `muladd-inner` from the unchanged `lib/crypto_scalar25519.aln`: exact 61-bit fixnum arithmetic, the CT `s < L` borrow chain (rejecting `s + L`), the branch-free final `+ L` step with canonical output in `[0, L)`, and overflow-free schoolbook diagonals below `2^46`, bridged to `Ed25519Proofs`.
  - [`MlKemNttExtracted.lean`](../bench/verify/crypto/MlKemNttExtracted.lean) (**84** theorems) + [`MlKemNttExtractedProof.lean`](../bench/verify/crypto/MlKemNttExtractedProof.lean): direct `alien-lean` extraction of `montgomery-reduce`, `barrett-reduce`, `fqmul`, `compress-d` and `decompress-d` from `lib/crypto_mlkem_ntt.aln`: exact Montgomery/Barrett reduction mod `q = 3329` with range bounds, FIPS 203 `Compress_d`/`Decompress_d` equality and round-trip circular-distance bounds for `d in {1, 4, 5, 10, 11}`, butterfly/basemul algebra, and the full seven-layer coefficient round trip with Montgomery normalization. Both extractions are rechecked byte for byte by [`check-crypto-extraction.aln`](../bench/verify/crypto/check-crypto-extraction.aln).
  - [`MlKemProofs.lean`](../bench/verify/crypto/MlKemProofs.lean) (**123** theorems): FIPS 203 ML-KEM-768/1024 3-pass fused NTT/INTT, deferred basemul, Barrett `Compress_d` circular-distance bounds, 7.2 modulus validation, whole-key `dec-d12`, and CT FO implicit rejection.
  - [`MlDsaNttExtracted.lean`](../bench/verify/crypto/MlDsaNttExtracted.lean) (**84** theorems) + [`MlDsaNttExtractedProof.lean`](../bench/verify/crypto/MlDsaNttExtractedProof.lean) + [`MlDsaProofs.lean`](../bench/verify/crypto/MlDsaProofs.lean) (**17** theorems): direct extraction of scalar FIPS 204 arithmetic, including Montgomery reduction, rounding, both hint parameter sets, and norm and reject masks. The eight-layer coefficient proof composes the extracted arithmetic and verifies the scaled forward/inverse round trip and its normalization, not the native `i64-vec-ntt` implementation.
  - [`P256Extracted.lean`](../bench/verify/crypto/P256Extracted.lean) (**84** theorems) + [`P256ExtractedProof.lean`](../bench/verify/crypto/P256ExtractedProof.lean): direct extraction of the radix-52 field and scalar core. Field addition, subtraction, negation, canonicalization, Montgomery multiplication and squaring, scalar addition and reduction, and mask semantics are proved. The field Montgomery proof rules out 61-bit overflow throughout the extracted multiply and square.
  - [`AesCtExtracted.lean`](../bench/verify/crypto/AesCtExtracted.lean) (**84** theorems) + [`AesCtExtractedProof.lean`](../bench/verify/crypto/AesCtExtractedProof.lean) (**67** theorems): direct `alien-lean` extraction of the bitsliced AES core of `lib/crypto_aes_ct.aln`. The 113-gate S-box circuit equals the FIPS 197 S-box (`affine(b^254)` in `GF(2^8)`) on every byte in every lane, `rcon-next` is exact `xtime` (linear and bijective), the `ct-mix-round` planes are FIPS 197 MixColumns + AddRoundKey on every 3-lane state (inverted by InvMixColumns), `shift-rows` is exact ShiftRows, and no plane operation wraps a 61-bit fixnum.
  - [`Poly1305Extracted.lean`](../bench/verify/crypto/Poly1305Extracted.lean) (**84** theorems) + [`Poly1305ExtractedProof.lean`](../bench/verify/crypto/Poly1305ExtractedProof.lean) (**37** theorems): direct `alien-lean` extraction of the Poly1305 clamp, multiply-reduce (the macro body of the full-block loop) and freeze limbs of `lib/crypto.aln`: exact RFC 8439 2.5 clamp mask, zero 61-bit overflow, congruence modulo `2^130 - 5` and canonical final reduction. Both extractions are rechecked byte for byte by `run_verify.aln` and [`check-aes-poly-extraction.aln`](../bench/verify/crypto/check-aes-poly-extraction.aln).
  - [`ChaChaGhashExtracted.lean`](../bench/verify/crypto/ChaChaGhashExtracted.lean) (**84** theorems) + [`ChaChaGhashExtractedProof.lean`](../bench/verify/crypto/ChaChaGhashExtractedProof.lean): direct `alien-lean` extraction of the live ChaCha20 quarter-round macro (`lib/crypto.aln`) and the software GHASH carry-less multiply and GCM reduction (`lib/crypto_hpke.aln`). The quarter round is proved for every u32 input (61-bit fixnum bounds, both inverse laws, the RFC 8439 2.3.2 block); the full GHASH Karatsuba multiply and reduction equal polynomial multiplication modulo `x^128 + x^7 + x^2 + x + 1` for every pair of 128-bit operands. Rechecked byte for byte by [`check-chacha-ghash-extraction.aln`](../bench/verify/crypto/check-chacha-ghash-extraction.aln).
  - [`QuicTlsStateProofs.lean`](../bench/verify/crypto/QuicTlsStateProofs.lean) (**91** theorems, reference model): RFC 9001 Section 6 QUIC 1-RTT Key Update (commit only after next-phase authentication, `rx_phase = updates mod 2` on every reachable state, the 6.2 initiation guard) and Section 6.6 AEAD confidentiality / integrity limits, plus the TLS 1.3 dual-hash key schedule widths, PSK suite binding, HelloRetryRequest transcript binding and the `X25519MLKEM768` share sizes, zero-share rejection and combiner injectivity.
  - [`TlsQuicKeyScheduleExtractedProof.lean`](../bench/verify/crypto/TlsQuicKeyScheduleExtractedProof.lean): extracted TLS suite widths and sequence/record guards, QUIC nonce boundary and replay/header guards, and AEAD counter updates. HKDF, TLS nonce construction, authenticated Key Update, and socket-owner CAS are not extracted. The [drift checker](../bench/verify/crypto/check-tls-quic-extraction.aln) uses the same source manifest as the proof gate.
- **86,437 live OpenSSL 3.5.9 / reference-oracle differential checks (`0 mismatches`)** across 6 drivers:
  - [`tests/crypto/diff_openssl_fuzz.py`](../tests/crypto/diff_openssl_fuzz.py): 7,020 cases x 4 modes (`-O1`, `-O2`, `-O2 GC64K`, `aarch64-linux` under QEMU) = **28,080** runs across 26 classical operations, plus **13,302** runtime AEAD checks (2,217 cases x 6 modes: `-O1`, `-O2`, GC64K, AArch64, narrow 4-block AES-NI and forced portable) and **102** direct ChaCha20-Poly1305 leaf checks (total **41,484** checks).
  - [`tests/crypto/diff_pqc_openssl.py`](../tests/crypto/diff_pqc_openssl.py): **42,452** live OpenSSL 3.5.9 checks across SHA-3/SHAKE (all rate boundaries), ML-KEM-768/1024, and `X25519MLKEM768`.
  - [`tests/crypto/diff_mldsa_openssl.py`](../tests/crypto/diff_mldsa_openssl.py): **1,080** checks (945 live OpenSSL 3.5.9 checks + 135 production decoder checks) across ML-DSA-44/65/87 in x86-64 (`-O1`, `-O2`, GC64K) and `aarch64-linux` (`-O1`, `-O2`).
  - [`tests/crypto/diff_webauth_jwks_openssl.py`](../tests/crypto/diff_webauth_jwks_openssl.py): **96/96** live bidirectional OpenSSL 3.5.9 JWKS/JWS checks across all 10 asymmetric algorithms (`RS256/384/512`, `PS256/384/512`, `ES256/384/512`, `EdDSA`) + `jwt-sign-es256` across `-O1`, `-O2`, GC64K, and AArch64 QEMU.
  - [`tests/crypto/diff_hpke_xwing.py`](../tests/crypto/diff_hpke_xwing.py): **485** live bidirectional RFC 9180 HPKE (all 4 modes x AES-128-GCM / AES-256-GCM / ChaCha20-Poly1305) and X-Wing (`0x647A` `MLKEM768-X25519`) checks against an independent Python + OpenSSL 3.5.9 reference oracle.
  - [`tests/crypto/diff_gcm_siv_openssl.py`](../tests/crypto/diff_gcm_siv_openssl.py): **840** live OpenSSL 3.5.9 `AES-256-GCM-SIV` (RFC 8452) seal, open, nonce-reuse and tamper checks against `crypto_safe` across `-O1`, `-O2`, GC64K and `aarch64-linux` (`-O1`, `-O2`).
- **Windows x64 and Apple Silicon audit of the hand-written leaves**: the x86-64 AEAD and SHA-512 leaves ([`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln)) clobber `xmm0..xmm15` and are linked only for x86-64 SysV targets (Linux and Android); `x86-64-pc-windows-msvc` links the portable stubs of `xa-air-rt-w1d-aead-nonx64-stubs`, because Win64 makes `xmm6..xmm15` callee-saved and the leaves carry no SEH unwind records. Win64 code itself never relies on `xmm6..xmm15` across internal calls (the Win64 register-allocator descriptor allocates only `xmm0..xmm5`), and every Win64 entry from foreign code (C-ABI exports, callbacks, library lifecycle wrappers) saves and restores `xmm6..xmm15`. The AArch64 leaves ([`src/xa_comp_aead_a64.aln`](../src/xa_comp_aead_a64.aln)) probe `AT_HWCAP` through the auxv that Linux places after `envp`; Apple targets have no such auxv, so `aarch64-apple-*` builds link the portable stubs instead of guessing features. [`tests/crypto/hw_aead_v2_driver.aln`](../tests/crypto/hw_aead_v2_driver.aln) checks both properties by scanning Windows and macOS objects for the leaf encodings, with `aarch64-linux-android` as the positive control.
- **Further live OpenSSL interop in the gate** (not counted in the 86,437 above): [`tests/crypto/hw_aead_v2_driver.aln`](../tests/crypto/hw_aead_v2_driver.aln) compares AES-128/256-GCM over 1,289 swept lengths in `0..16384` against the live OpenSSL libcrypto oracle in 6 sweeps (x86-64 hardware dispatch, `ALIEN_NO_HW_AEAD=2` 4-block AES-NI, `ALIEN_NO_HW_AEAD=1`, `-O1` GC64K, AArch64 hardware under `qemu-aarch64 -cpu max`, and the 328-length AArch64 portable subset: 6,773 digest comparisons) plus NIST KATs, tamper checks and the Windows x64 / Apple arm64 leaf-linkage audit in 17 checks; [`tests/crypto/pqc_x509_ssh_test.aln`](../tests/crypto/pqc_x509_ssh_test.aln) runs bidirectional ML-DSA-44/65/87 certificate, SPKI and PKCS#8 interop with OpenSSL at `-O1` and `-O2`; [`tests/acr/t63_acr_tls_aes256_mldsa_pq.aln`](../tests/acr/t63_acr_tls_aes256_mldsa_pq.aln) and [`tests/acr/t64_acr_quic_pq_hw_aead.aln`](../tests/acr/t64_acr_quic_pq_hw_aead.aln) run live OpenSSL `s_server` / `s_client` TLS 1.3 and QUIC hybrid handshakes on x86-64 and AArch64.
- **Two-level constant-time taint verifier (`alien-ir-verify --ct-check`)**: Checks AIR-L ([`tools/ir_verify/xa_irv_ct_air.aln`](../tools/ir_verify/xa_irv_ct_air.aln)) and post-RA MIR on both x86-64 ([`tools/ir_verify/xa_irv_ct.aln`](../tools/ir_verify/xa_irv_ct.aln)) and AArch64 ([`tools/ir_verify/xa_irv_ct_a64.aln`](../tools/ir_verify/xa_irv_ct_a64.aln)), verified by **757** positive, negative, live-audit and mutation checks spanning both targets in [`tests/crypto/ct_taint_test.aln`](../tests/crypto/ct_taint_test.aln) (zero pinned findings). Coalesced `-O2` bounds windows (one `j <u len << 3` check plus a signed `j - k >= 0` low-end check covering several constant offsets of `j`) are proven in bounds through SSA offset identities (Level A) and through non-negative fixnum and lower-bound refinement of the checked registers (Level B), so vector stores at those offsets never smear secrets into the length word. These identities persist across blocks, so Level A rejects AIR-L input that is not in SSA form or uses the reserved `@`/`:` characters in value names, and state-dependent identities (the `(sar (shl x 3) 3) == x` fixnum check) stay block-local.
- **Machine-code leaf audit (`alien-ir-verify --ct-leaf`)**: Decodes and checks every hand-emitted x86-64 and AArch64 crypto leaf ([`tools/ir_verify/xa_irv_ct_leaf.aln`](../tools/ir_verify/xa_irv_ct_leaf.aln), [`tools/ir_verify/xa_irv_ct_leaf_a64.aln`](../tools/ir_verify/xa_irv_ct_leaf_a64.aln)), verified against real `-g` binaries and synthetic machine-code negatives in [`tests/crypto/ct_leaf_audit_test.aln`](../tests/crypto/ct_leaf_audit_test.aln) and by the auditor's built-in unit regressions.
- **AArch64 SIMD parity**: [`tests/crypto/a64_simd_crypto_test.aln`](../tests/crypto/a64_simd_crypto_test.aln) compares bit-exact AEAD, SHA-2, SHA3 and PQC transcripts across `-O1`, `-O2`, GC64K, individual hardware opt-outs and Cortex-A53 emulation. When QEMU is available, the crypto gate requires the test's success marker. The test checks QEMU traces to distinguish hardware dispatch from a portable-only pass.
- **Adversarial vectors & timing sanity**: Wycheproof-derived classical corpus (946 assertions, [`tests/crypto/wycheproof_corpus_test.aln`](../tests/crypto/wycheproof_corpus_test.aln)), ACVP-style FIPS 203 / 204 known-answer suite (271 assertions, [`tests/crypto/acvp_pqc_kat_test.aln`](../tests/crypto/acvp_pqc_kat_test.aln)), both pinned against OpenSSL 3.5.9 but generated locally (not the upstream JSON corpus or an ACVP certificate), the curated Wycheproof/ACVP/FIPS 203 suite ([`tests/crypto/wycheproof_acvp_test.aln`](../tests/crypto/wycheproof_acvp_test.aln)), SHA-256 and SHA-512 HW/scalar parity ([`tests/crypto/sha256_hw_parity_test.aln`](../tests/crypto/sha256_hw_parity_test.aln), [`tests/crypto/sha512_hw_parity_test.aln`](../tests/crypto/sha512_hw_parity_test.aln)), and `dudect` Welch t-test harnesses ([`tests/crypto/ct_dudect_harness.aln`](../tests/crypto/ct_dudect_harness.aln), [`tests/crypto/ct_dudect_linked.aln`](../tests/crypto/ct_dudect_linked.aln)).

---

## 3. Primitive-by-Primitive Assurance Matrix

The table below reflects the **exact state of today's repository**, distinguishing constant-time paths from paths that currently use variable-time arithmetic or operate on public inputs.

- **SHA-256:**
  - **Standard / RFC:** FIPS 180-4 / RFC 6234
  - **Module:** Builtin `sha256` ([`src/xa_air_rt_w1_data_str.aln`](../src/xa_air_rt_w1_data_str.aln)), [`lib/crypto.aln`](../lib/crypto.aln), [`lib/crypto_hash.aln`](../lib/crypto_hash.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Constant-time over block data (x86-64 SHA-NI `rt_sha256_blocks_shani` + ARMv8 SHA-2 + scalar ARX fallback)
  - **Formal Verification & Testing Status:** FIPS 180-4 vectors ([`tests/crypto_test.aln`](../tests/crypto_test.aln)), HW/scalar parity across x86-64 & AArch64 ([`tests/crypto/sha256_hw_parity_test.aln`](../tests/crypto/sha256_hw_parity_test.aln)), OpenSSL 3.5.9 diff-fuzz
- **HMAC-SHA256:**
  - **Standard / RFC:** RFC 2104 / RFC 4231
  - **Module:** Builtin `hmac-sha256`, [`lib/crypto.aln`](../lib/crypto.aln), [`lib/crypto_hash.aln`](../lib/crypto_hash.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Constant-time compression; pair with `ct-eq` / `bytes-ct-eq` for tag verification
  - **Formal Verification & Testing Status:** All 7 RFC 4231 vectors, OpenSSL 3.5.9 diff-fuzz, runtime TCP auth checks
- **SHA-512 / SHA-384 / HMAC-SHA512:**
  - **Standard / RFC:** FIPS 180-4 / RFC 4231
  - **Module:** Builtins `bytes-sha512` / `bytes-sha384` ([`src/xa_air_rt_w1_data_aead.aln`](../src/xa_air_rt_w1_data_aead.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`src/xa_comp_aead_a64.aln`](../src/xa_comp_aead_a64.aln)), [`lib/crypto.aln`](../lib/crypto.aln), [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln), [`lib/x509_crypto.aln`](../lib/x509_crypto.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Data-independent control flow over block data: ARMv8.2 `SHA512H`/`SHA512H2` leaf when `AT_HWCAP` bit 21 is set, x86-64 BMI2 `rorx` rounds with a 2-word AVX schedule, portable unrolled compressor otherwise (`ALIEN_NO_HW_SHA=1` forces it); frames and vector registers zeroed before return
  - **Formal Verification & Testing Status:** FIPS 180-4 & all 7 RFC 4231 vectors, HW/portable parity over 4,101 lengths on x86-64 & AArch64 ([`tests/crypto/sha512_hw_parity_test.aln`](../tests/crypto/sha512_hw_parity_test.aln)), OpenSSL 3.5.9 diff-fuzz
- **SHA-3 / SHAKE:**
  - **Standard / RFC:** FIPS 202
  - **Module:** [`lib/crypto_sha3.aln`](../lib/crypto_sha3.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Constant-time Keccak-f[1600] sponge (runtime builtins, branch-free on data)
  - **Formal Verification & Testing Status:** Rate-boundary OpenSSL 3.5.9 differential sweep ([`tests/crypto/diff_pqc_openssl.py`](../tests/crypto/diff_pqc_openssl.py)) + [`tests/crypto/pqc_mlkem_test.aln`](../tests/crypto/pqc_mlkem_test.aln)
- **SHA-1** *(legacy/compat only)*:
  - **Standard / RFC:** FIPS 180-4 / RFC 3174
  - **Module:** [`lib/crypto_hash.aln`](../lib/crypto_hash.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Constant-time ARX; **cryptographically broken for collision resistance** (use only for legacy formats like Git/WebSocket)
  - **Formal Verification & Testing Status:** Tested in hash/Git/WebSocket suites
- **HKDF-SHA256:**
  - **Standard / RFC:** RFC 5869
  - **Module:** [`lib/crypto.aln`](../lib/crypto.aln), [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Constant-time over fixed output length (bounded `L <= 255 * 32`)
  - **Formal Verification & Testing Status:** All 3 RFC 5869 vectors + length-bound rejections + OpenSSL 3.5.9 diff-fuzz
- **PBKDF2-HMAC-SHA256:**
  - **Standard / RFC:** RFC 8018 (PKCS #5)
  - **Module:** [`lib/crypto.aln`](../lib/crypto.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Constant-time for fixed `(password-len, salt-len, iterations, dklen)`
  - **Formal Verification & Testing Status:** RFC 8018 / RFC 6070 vectors + OpenSSL 3.5.9 diff-fuzz
- **BLAKE2b / Argon2d,i,id / Bech32(m):**
  - **Standard / RFC:** RFC 7693 / RFC 9106 / BIP-173,350
  - **Module:** [`lib/argon2.aln`](../lib/argon2.aln), [`lib/bech32.aln`](../lib/bech32.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Argon2i / Argon2id pass-0 first half use data-independent indexing (Argon2d is data-dependent by spec); PHC tag verify uses `ct-eq`; Bech32 uses uniform CT scanning
  - **Formal Verification & Testing Status:** 244 checks + 8,000 hostile fuzz inputs + OpenSSL/hashlib/BIP-350 oracle vectors in [`tests/crypto_proto_test.aln`](../tests/crypto_proto_test.aln) & [`tests/crypto_proto_hostile_test.aln`](../tests/crypto_proto_hostile_test.aln)
- **ChaCha20:**
  - **Standard / RFC:** RFC 8439
  - **Module:** [`lib/crypto.aln`](../lib/crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Branch-free, table-free ARX (fused 8-block AVX2 / AVX-512VL leaf on x86-64, NEON 4-block keystream on AArch64 Linux, scalar fallback); enforces u32 counter-wrap check
  - **Formal Verification & Testing Status:** [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean) (196 thms) + [`ChaChaGhashExtractedProof.lean`](../bench/verify/crypto/ChaChaGhashExtractedProof.lean) (extracted quarter round and universal GHASH multiplication), RFC 8439 vectors, OpenSSL 3.5.9 diff-fuzz
- **Poly1305:**
  - **Standard / RFC:** RFC 8439
  - **Module:** [`lib/crypto.aln`](../lib/crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Branch-free, table-free 5x26-bit limbs with masked final reduction
  - **Formal Verification & Testing Status:** [`Poly1305Proofs.lean`](../bench/verify/crypto/Poly1305Proofs.lean) (75 thms) + [`Poly1305ExtractedProof.lean`](../bench/verify/crypto/Poly1305ExtractedProof.lean) (37 thms), RFC 8439 vectors, OpenSSL 3.5.9 diff-fuzz
- **ChaCha20-Poly1305:**
  - **Standard / RFC:** RFC 8439
  - **Module:** [`lib/crypto.aln`](../lib/crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`lib/acr_quic.aln`](../lib/acr_quic.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Table-free fused leaves: 8-block AVX2 on x86-64 (AVX-512VL `vprold` and BMI2 `mulx` when present), 4-block NEON on AArch64 Linux. Both authenticate while decrypting into a private output buffer, compare the full tag, and wipe on mismatch. The portable path verifies before decrypting
  - **Formal Verification & Testing Status:** [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean) + [`Poly1305Proofs.lean`](../bench/verify/crypto/Poly1305Proofs.lean), OpenSSL 3.5.9 diff-fuzz (HW & forced portable), Wycheproof vectors
- **AES-128 / AES-256 (bitsliced):**
  - **Standard / RFC:** FIPS 197
  - **Module:** [`lib/crypto_aes_ct.aln`](../lib/crypto_aes_ct.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** **Constant-time**: table-free Boyar-Peralta S-box circuit on 3-block bit planes, masked-shift ShiftRows, planewise branch-free `xtime` MixColumns, bitsliced key schedule; no secret-indexed loads or secret branches
  - **Formal Verification & Testing Status:** [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean) + [`AesCtExtractedProof.lean`](../bench/verify/crypto/AesCtExtractedProof.lean) (67 thms, extracted S-box / MixColumns / ShiftRows), FIPS 197 / SP 800-38A / 638 checks in [`tests/crypto/aes_ct_test.aln`](../tests/crypto/aes_ct_test.aln) + `dudect` in [`tests/crypto/aes_ct_dudect.aln`](../tests/crypto/aes_ct_dudect.aln), OpenSSL 3.5.9 diff-fuzz
- **AES-128-GCM / AES-256-GCM:**
  - **Standard / RFC:** FIPS 197 / NIST SP 800-38D
  - **Module:** [`src/xa_air_rt_w1_data_aead.aln`](../src/xa_air_rt_w1_data_aead.aln), [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`src/xa_comp_aead_a64.aln`](../src/xa_comp_aead_a64.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln)
  - **Capabilities:** Pure builtins
  - **Constant-Time Status:** 8-block VAES + VPCLMULQDQ (2 blocks per ymm, GHASH over `H^1..H^8` stitched into the AES rounds) on x86-64 CPUs with VAES, else 4-block pipelined AES-NI with aggregated Karatsuba PCLMULQDQ GHASH (`H^1..H^4`); 4-block AESE/AESMC with Karatsuba PMULL/PMULL2 GHASH stitched into seal rounds on AArch64 Linux when `AT_HWCAP` has AES and PMULL (no inline `.text` data); portable fallback uses arithmetic S-box and masked GHASH; the x86-64 leaves open in one pass (hash + decrypt, constant-time tag compare, output wiped on mismatch) and zero their 1,312-byte frame and every xmm register before return; AArch64 and portable verify before decrypting; `ALIEN_NO_HW_AEAD=1` forces the portable path and `=2` the 4-block AES-NI loop
  - **Formal Verification & Testing Status:** [`ChaChaGhashAesProofs.lean`](../bench/verify/crypto/ChaChaGhashAesProofs.lean), NIST vectors, 13,302 HW/portable/AArch64 OpenSSL 3.5.9 runtime AEAD diff checks, AES-256-GCM NIST test cases 13-16 plus a 0..16384-byte HW/portable/AArch64 OpenSSL sweep ([`tests/crypto/hw_aead_v2_test.aln`](../tests/crypto/hw_aead_v2_test.aln), [`tests/crypto/hw_aead_v2_driver.aln`](../tests/crypto/hw_aead_v2_driver.aln)), live TLS/PSK interop ([`tests/acr/t62_acr_hw_aead_tls_psk.aln`](../tests/acr/t62_acr_hw_aead_tls_psk.aln))
- **AES-256-GCM-SIV, nonce-unique AEAD streams, typed keys:**
  - **Standard / RFC:** RFC 8452 / RFC 8439 / SP 800-38D / RFC 5869
  - **Module:** [`lib/crypto_safe.aln`](../lib/crypto_safe.aln)
  - **Capabilities:** Pure (`--caps none --strict-types`)
  - **Constant-Time Status:** GCM-SIV per-nonce key derivation, POLYVAL (over the fused `crypto_hpke` GHASH segment loop), tag block and little-endian CTR pass `--ct-check` on x86-64 and AArch64; tags compared with `ct-eq`; plaintext released only after verification. Streams reuse the ChaCha20-Poly1305 and AES-256-GCM paths above
  - **Formal Verification & Testing Status:** RFC 8452 C.2 / C.3 vectors, stream KATs and rejection cases ([`tests/crypto/crypto_safe_suite.aln`](../tests/crypto/crypto_safe_suite.aln), driver [`tests/crypto/crypto_safe_test.aln`](../tests/crypto/crypto_safe_test.aln)), 12 compile-time misuse rejections + CT audit ([`tests/crypto/crypto_safe_static_test.aln`](../tests/crypto/crypto_safe_static_test.aln)), 840 OpenSSL 3.5.9 checks ([`tests/crypto/diff_gcm_siv_openssl.py`](../tests/crypto/diff_gcm_siv_openssl.py))
- **X25519:**
  - **Standard / RFC:** RFC 7748
  - **Module:** [`lib/crypto.aln`](../lib/crypto.aln), [`lib/crypto_field25519.aln`](../lib/crypto_field25519.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Branch-free, table-free 5x51-bit Montgomery ladder (`fp-select`; `acr_tls` `x25519-base` uses masked fixed-base comb); CT low-order rejection
  - **Formal Verification & Testing Status:** [`Field25519Proofs.lean`](../bench/verify/crypto/Field25519Proofs.lean) (132 thms) + [`Field25519Extracted.lean`](../bench/verify/crypto/Field25519Extracted.lean) (84 thms) / [`Field25519ExtractedProof.lean`](../bench/verify/crypto/Field25519ExtractedProof.lean) (72 thms), RFC 7748 1,000-iter, Wycheproof, OpenSSL 3.5.9 diff-fuzz
- **Ed25519:**
  - **Standard / RFC:** RFC 8032
  - **Module:** [`lib/crypto.aln`](../lib/crypto.aln), [`lib/crypto_field25519.aln`](../lib/crypto_field25519.aln), [`lib/crypto_scalar25519.aln`](../lib/crypto_scalar25519.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** **CT signing**: fixed-base `[s]B` comb is masked/branch-free; scalar `mod L` (`ed-reduce64-ct`, `ed-scalar-muladd-ct`) is CT fixed-limb in both `crypto` and `acr_tls` and audited by `--ct-check`. Verification `[k]A` is intentionally vartime (public inputs).
  - **Formal Verification & Testing Status:** [`Ed25519Proofs.lean`](../bench/verify/crypto/Ed25519Proofs.lean) (71 thms) + [`Scalar25519ExtractedProof.lean`](../bench/verify/crypto/Scalar25519ExtractedProof.lean) (23 thms + extraction check), 3,047 scalar checks ([`tests/crypto/scalar25519_test.aln`](../tests/crypto/scalar25519_test.aln)), RFC 8032 / Wycheproof / OpenSSL 3.5.9 diff-fuzz
- **ML-KEM-768 / 1024 + TLS/SSH Hybrids:**
  - **Standard / RFC:** FIPS 203 / `0x11EC` / `mlkem768x25519-sha256`
  - **Module:** [`lib/crypto_mlkem.aln`](../lib/crypto_mlkem.aln), [`lib/crypto_mlkem_ntt.aln`](../lib/crypto_mlkem_ntt.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Constant-time NTT, division-free Barrett `Compress_d`, masked FO implicit rejection, 7.2 modulus validation
  - **Formal Verification & Testing Status:** [`MlKemProofs.lean`](../bench/verify/crypto/MlKemProofs.lean) (123 thms) + [`MlKemNttExtractedProof.lean`](../bench/verify/crypto/MlKemNttExtractedProof.lean) (including the coefficient round trip), 42,452 live OpenSSL 3.5.9 checks ([`tests/crypto/diff_pqc_openssl.py`](../tests/crypto/diff_pqc_openssl.py)), 100 KAT checks ([`tests/crypto/pqc_mlkem_test.aln`](../tests/crypto/pqc_mlkem_test.aln))
- **ML-DSA-44 / 65 / 87:**
  - **Standard / RFC:** FIPS 204
  - **Module:** [`lib/crypto_mldsa.aln`](../lib/crypto_mldsa.aln), [`lib/crypto_mldsa_ntt.aln`](../lib/crypto_mldsa_ntt.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Oblivious fixed-work `ExpandS`/`SampleInBall`, combined 4-bound reject mask (anti-TCHES 2024); public verify intentionally vartime
  - **Formal Verification & Testing Status:** [`MlDsaNttExtractedProof.lean`](../bench/verify/crypto/MlDsaNttExtractedProof.lean) (including the coefficient round trip) + [`MlDsaProofs.lean`](../bench/verify/crypto/MlDsaProofs.lean) (17 thms) + extraction check, ACVP-style KATs, 1,080 checks (945 live OpenSSL 3.5.9 + 135 production decoder) across x86-64 & AArch64 ([`tests/crypto/diff_mldsa_openssl.py`](../tests/crypto/diff_mldsa_openssl.py))
- **HPKE + X-Wing PQ Hybrid:**
  - **Standard / RFC:** RFC 9180 / `0x647A`
  - **Module:** [`lib/crypto_hpke.aln`](../lib/crypto_hpke.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Composes CT X25519, ML-KEM-768, bitsliced AES-128-GCM / AES-256-GCM, and ChaCha20-Poly1305 with SP 800-38D sequence bounds
  - **Formal Verification & Testing Status:** 71 checks (`mode_base`/`psk`/`auth`/`auth_psk` + X-Wing `0x647A` KATs) in [`tests/crypto/pqc_slhdsa_hpke_test.aln`](../tests/crypto/pqc_slhdsa_hpke_test.aln); 485 bidirectional checks against an independent Python + OpenSSL oracle in [`tests/crypto/diff_hpke_xwing.py`](../tests/crypto/diff_hpke_xwing.py)
- **Noise Protocol & `age` Encryption:**
  - **Standard / RFC:** Noise `XX`/`IK`/`NK` / age v1
  - **Module:** [`lib/noise.aln`](../lib/noise.aln), [`lib/age.aln`](../lib/age.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Built on `crypto` X25519, ChaCha20-Poly1305, HKDF, and `bech32` CT key encoding
  - **Formal Verification & Testing Status:** Vector + hostile fuzz suites in [`tests/crypto_proto_test.aln`](../tests/crypto_proto_test.aln) & [`tests/crypto_proto_hostile_test.aln`](../tests/crypto_proto_hostile_test.aln)
- **ECDSA P-256:**
  - **Standard / RFC:** FIPS 186-4 / SEC 2 / RFC 6979
  - **Module:** [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln)
  - **Capabilities:** Pure core (exported via `acr_tls`)
  - **Constant-Time Status:** **Signing and key derivation are constant-time by construction**: `acr_tls_crypto` delegates them to the fixed-limb Montgomery P-256 core of `crypto_p256` (re-exported by `x509_crypto`; no BigInt on `d`, `k`, `k^-1` or `s`), covered by linked native `dudect` rows ([`tests/crypto/ct_dudect_linked.aln`](../tests/crypto/ct_dudect_linked.aln)): key derivation with low/high Hamming-weight `d` feeds the fixed-base comb directly, and signing with low/high Hamming-weight `d` covers the `d`-dependence of RFC 6979 nonce derivation and `r*d mod n` (the signing nonce `k` is pseudorandom in both classes, so `k`-dependence of the comb is covered only through the key-derivation row). Verification operates on public inputs.
  - **Formal Verification & Testing Status:** [`P256ExtractedProof.lean`](../bench/verify/crypto/P256ExtractedProof.lean) (including field Montgomery multiplication and squaring), RFC 6979 vectors, OpenSSL `nonce-type:1` edge-scalar vectors, [`tests/crypto/p256_fast_test.aln`](../tests/crypto/p256_fast_test.aln), Wycheproof corpus, SEC1/PKCS8 parsing, OpenSSL 3.5.9 diff-fuzz & mTLS interop ([`tests/acr/t34_acr_tls_mtls_aesgcm.aln`](../tests/acr/t34_acr_tls_mtls_aesgcm.aln))
- **RSA-PSS / PKCS1-v1.5 Verify:**
  - **Standard / RFC:** RFC 8017 (verify only)
  - **Module:** [`lib/acr_tls_crypto.aln`](../lib/acr_tls_crypto.aln), [`lib/acr_tls.aln`](../lib/acr_tls.aln)
  - **Capabilities:** Pure core (exported via `acr_tls`)
  - **Constant-Time Status:** Variable-time BigInt modular exponentiation (public certificate/signature verification only; no private-key RSA signing)
  - **Formal Verification & Testing Status:** [`TlsAndAsn1Proofs.lean`](../bench/verify/crypto/TlsAndAsn1Proofs.lean) canonical PKCS#1/PSS checks, OpenSSL 3.5.9 diff-fuzz, X.509 chain tests
- **TLS 1.3 (and QUIC):**
  - **Standard / RFC:** RFC 8446 (and Alien QUIC subset)
  - **Module:** [`lib/acr_tls.aln`](../lib/acr_tls.aln), [`lib/acr_tls_msg.aln`](../lib/acr_tls_msg.aln), [`lib/acr_tls_psk.aln`](../lib/acr_tls_psk.aln), [`lib/acr_quic.aln`](../lib/acr_quic.aln)
  - **Capabilities:** `!io`, `!fs-ro`, `!actors` (`--acr`)
  - **Constant-Time Status:** Inherits cipher/signing CT status above; Finished/MAC checks use `bytes-ct-eq`; runtime single-owner epoch (`rt_acr_tcp_owner_cas`), one-shot `tls-split`, RFC 8446 5.5 budgets, fail-closed trust + mandatory SAN, default `X25519MLKEM768` (`0x11EC`), `TLS_AES_256_GCM_SHA384`, ML-DSA CertificateVerify, and PSK resumption. QUIC (`lib/acr_quic.aln`) checks all-zero X25519 shares with constant-time `ct-eq`, supports `X25519MLKEM768`, `TLS_AES_256_GCM_SHA384` (SHA-384 key schedule and 48-byte key update secrets), ML-DSA-44/65/87 server certificates and CertificateVerify ([`lib/acr_quic_pqc.aln`](../lib/acr_quic_pqc.aln)) and hardware-dispatched AEAD, and is a subset implementation (verified with live OpenSSL `s_client -quic` interop).
  - **Formal Verification & Testing Status:** [`TlsAndAsn1Proofs.lean`](../bench/verify/crypto/TlsAndAsn1Proofs.lean) (70 thms), [`QuicTlsStateProofs.lean`](../bench/verify/crypto/QuicTlsStateProofs.lean) (91 thms), [`QuicH2Safety.lean`](../bench/verify/acr/QuicH2Safety.lean), [`tests/acr/t_m4_tls_hardening.aln`](../tests/acr/t_m4_tls_hardening.aln), [`tests/acr/t62_acr_hw_aead_tls_psk.aln`](../tests/acr/t62_acr_hw_aead_tls_psk.aln), [`tests/acr/t63_acr_tls_aes256_mldsa_pq.aln`](../tests/acr/t63_acr_tls_aes256_mldsa_pq.aln), [`tests/acr/t64_acr_quic_pq_hw_aead.aln`](../tests/acr/t64_acr_quic_pq_hw_aead.aln), [`tests/acr/t21_acr_tls_https.aln`](../tests/acr/t21_acr_tls_https.aln), [`tests/acr/t34_acr_tls_mtls_aesgcm.aln`](../tests/acr/t34_acr_tls_mtls_aesgcm.aln)
- **ASN.1 / DER / X.509:**
  - **Standard / RFC:** X.690 / RFC 5280 / RFC 6125 / RFC 7468
  - **Module:** [`lib/asn1.aln`](../lib/asn1.aln), [`lib/acr_tls_asn1.aln`](../lib/acr_tls_asn1.aln)
  - **Capabilities:** Pure (`--caps none` for `asn1`; `!fs-ro` for system CA load)
  - **Constant-Time Status:** Public certificate/wire parsing with strict byte, depth, and node bounds
  - **Formal Verification & Testing Status:** [`TlsAndAsn1Proofs.lean`](../bench/verify/crypto/TlsAndAsn1Proofs.lean), bounded DER/PEM/X.509 unit tests + TLS 1.3 path/SAN/KeyUsage/NameConstraints tests
- **X.509 PKI / ECDSA P-256 sign (`x509`):**
  - **Standard / RFC:** RFC 5280 / RFC 6125 / RFC 6979 / RFC 8017 / RFC 4055
  - **Module:** [`lib/x509.aln`](../lib/x509.aln), [`lib/x509_crypto.aln`](../lib/x509_crypto.aln), [`lib/x509_ext.aln`](../lib/x509_ext.aln), [`lib/x509_verify.aln`](../lib/x509_verify.aln), [`lib/pem.aln`](../lib/pem.aln)
  - **Capabilities:** Pure (`--caps none --strict-types`)
  - **Constant-Time Status:** **P-256 signing and key derivation are constant-time by construction** (`crypto_p256`: precomputed fixed-base comb with masked full-table scans and exception-free mixed additions, complete projective formulas for the final combination, branch-free field reduction, fixed-limb Montgomery arithmetic mod `n`, constant-time safegcd inversions), covered by linked native `dudect` key-derivation (comb on `d`) and signing (`d`-dependence) rows through `acr_tls` and CT-taint audits. RSA and P-384/P-521 verification use variable-time BigInt on public inputs, bounded by `3 <= e < 2^32` / 16,384-bit caps and a per-chain signature-work budget.
  - **Formal Verification & Testing Status:** RFC 6979 vectors, Bleichenbacher/PKI hostile suite + 65,000 mutants, adversarial-review regressions, and live OpenSSL / system CA-bundle oracle in [`tests/x509_test.aln`](../tests/x509_test.aln), [`tests/x509_hostile_test.aln`](../tests/x509_hostile_test.aln), [`tests/x509_regress_test.aln`](../tests/x509_regress_test.aln), [`tests/x509_oracle_test.aln`](../tests/x509_oracle_test.aln)
- **ML-DSA X.509 certificates:**
  - **Standard / RFC:** draft-ietf-lamps-dilithium-certificates / FIPS 204
  - **Module:** [`lib/x509_pqc.aln`](../lib/x509_pqc.aln)
  - **Capabilities:** Pure (`--caps none --strict-types`)
  - **Constant-Time Status:** ML-DSA AlgorithmIdentifier parameters must be absent; exact SPKI / PKCS#8 (`seed`, `expanded`, `both`) lengths; `both` keys checked against the seed with `ct-eq`.
  - **Formal Verification & Testing Status:** Live OpenSSL 3.5.9 bidirectional ML-DSA-44/65/87 chain, SPKI and PKCS#8 interop in [`tests/crypto/pqc_x509_ssh_test.aln`](../tests/crypto/pqc_x509_ssh_test.aln)
- **JWT / JWKS / HOTP / TOTP:**
  - **Standard / RFC:** RFC 7515 / 7517 / 7518 / 7519 / 8037 / 8725 / 4226 / 6238
  - **Module:** [`lib/webauth.aln`](../lib/webauth.aln), [`lib/webauth_jwks.aln`](../lib/webauth_jwks.aln)
  - **Capabilities:** Pure (`--caps none`)
  - **Constant-Time Status:** Symmetric `HS256`/`HS512` & `EdDSA` use `crypto` + `ct-eq`; asymmetric JWKS (`RS256/384/512`, `PS256/384/512`, `ES256/384/512`, `EdDSA`) & `jwt-sign-es256` reuse `x509_crypto` (CT-by-construction P-256 signing, Bleichenbacher-safe RSA PKCS#1/PSS verify). Strictly pins `kty`/`crv`/`alg`/`kid`/`use`/`key_ops`, rejects `alg=none`, `HS*`/`kty=oct` confusion, `jku`/`jwk`/`x5u`/`x5c`/`crit`/`b64`, private JWKS fields, `< 2048`-bit RSA, off-curve EC, and missing `kid` on multi-key JWKS.
  - **Formal Verification & Testing Status:** `webauth_test`, [`tests/crypto/webauth_jwks_test.aln`](../tests/crypto/webauth_jwks_test.aln) (incl. E2E `web.oidc` hook), 96/96 live OpenSSL 3.5.9 bidirectional checks ([`tests/crypto/diff_webauth_jwks_openssl.py`](../tests/crypto/diff_webauth_jwks_openssl.py))
- **OS CSPRNG & wipeable secret storage:**
  - **Standard / RFC:** `getrandom(2)` / `arc4random_buf` / `BCryptGenRandom`
  - **Module:** Builtin `sys-random-bytes` ([`src/xa_air_rt_w1_sys.aln`](../src/xa_air_rt_w1_sys.aln)), [`lib/crypto_secret.aln`](../lib/crypto_secret.aln) (`csprng-bytes`, `SecretBuf`, `secret-wipe!`, `with-secret`)
  - **Capabilities:** `!fs-ro` (entropy), `!ffi` (`SecretBuf`), `!try` (`with-secret`)
  - **Constant-Time Status:** `secret-ct-eq` / `secret-ct-eq-bytes` scan the full public length with no data-dependent branch; DSE-immune `rt_ffi_zeroize` verified by `-O2` `objdump`
  - **Formal Verification & Testing Status:** Full CSPRNG/SecretBuf suite (entropy, lifecycle, `MADV_DONTDUMP`/`MADV_WIPEONFORK` smaps, `mlock` VmLck and `ulimit -l 0` fallback, unmap-on-error, `-O2` disassembly, AArch64 parity, `--caps none` separation) in [`tests/crypto/csprng_secret_test.aln`](../tests/crypto/csprng_secret_test.aln)

---

## 4. Important Security Disclaimers & Current Limitations

Please read these disclaimers carefully before using Alien's built-in cryptography in security-critical deployments:

### 1. No Independent External Cryptographic Audit Yet

The scoping package prepared for an independent firm is [`CRYPTO-AUDIT-SCOPE.md`](CRYPTO-AUDIT-SCOPE.md); no external audit has been performed or commissioned as of this revision.

Alien's cryptography stack is hand-rolled and undergoes Lean 4 formal verification, live OpenSSL 3.5.9 differential fuzzing (86,437 checks), two-level CT-taint checking, and multi-model adversarial review, but it has **NOT yet undergone an independent third-party cryptographic audit** by a specialized external security firm.

### 2. Not FIPS 140-3 or Common Criteria Validated

Alien's built-in primitives are **not** FIPS 140-3, FIPS 140-2, or Common Criteria validated. Do not claim regulatory FIPS compliance using Alien's built-in cryptography.

### 3. Known Side-Channel Gaps (Explicitly Tracked & Actively Being Closed)

The following concrete side-channel limitations exist in today's codebase:

- **Hand-emitted assembly leaves sit outside MIR CT-taint**: The hand-emitted machine-code leaves (AES-NI/PCLMULQDQ, AVX2 and PQC in [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), AESE/PMULL in [`src/xa_comp_aead_a64.aln`](../src/xa_comp_aead_a64.aln), SHA-NI / ARMv8 SHA-2 blocks) never pass through MIR, so `alien-ir-verify --ct-check` does not see them. [`alien-ir-verify --ct-leaf`](#machine-code-leaf-audit---ct-leaf) audits their emitted bytes instead, under a model that treats all pointed-to data as secret and declassifies a declared number of verdict branches per leaf; general-purpose register residue at return and per-instruction latency beyond divides and bit scans are not modeled, and the leaves are also covered by OpenSSL differential tests and `dudect` sampling. The [WebAssembly crypto parity suite](../tests/crypto/README.md#webassembly-crypto-parity) checks functional outputs, not constant-time behavior.
- **No pinned CT-taint findings**: the bitsliced AES rounds and key schedule, ML-DSA `decompose-ct`, and the P-256 field, scalar, inversion and comb code all pass `--ct-check` on both targets (see the [`--ct-check` section](#constant-time-taint-verification---ct-check)). Heap regions are field-sensitive, so the Ed25519 `Field` arithmetic (and RFC 8032 point formulas over a test-only `EdPoint` of `Field`s), the ML-KEM decapsulation core over `DecapsKey` and the ML-DSA kernels over `SignState` pass too. What the verifier still does not reach is the ML-KEM re-encryption step and the ML-DSA rejection-loop driver; those rest on construction, review and `dudect` sampling.
- **`dudect` is statistical sampling, not proof**: the timing rows in `ct_dudect_harness.aln` and `ct_dudect_linked.aln` are informational; only the intentional non-CT positive control is gated.
- **TLS PQC scope**: TLS 1.3 negotiates `X25519MLKEM768` by default and ML-DSA-44/65/87 certificates; composite or hybrid certificate signatures are not negotiated by `acr_tls`, TLS 1.3 has no 0-RTT, and QUIC is a subset implementation.
- **Direct Lean extraction covers key algebraic cores, not the entire compiler/runtime**: the proof gate includes direct `alien-lean` extraction of `Field25519`, `Scalar25519`, `P256`, scalar `MlKemNtt` and `MlDsaNtt`, bitsliced `AesCt`, `Poly1305` limbs, and the ChaCha20 quarter round and GHASH word arithmetic (`ChaChaGhash`), while full higher-level protocol and AEAD proofs model the shipped algorithms in Lean rather than extracting every line of `lib/` and `src/`.

**Resolved in Wave 6 (caveats retired from this list)**: `acr_tls_crypto` ECDSA P-256 signing and key derivation now delegate to the constant-time fixed-limb `x509_crypto` core (previously variable-time BigInt); QUIC checks all-zero X25519 shares with `ct-eq` (previously a non-CT comparison); `alien-ir-verify --ct-check` Level B now covers AArch64 post-RA MIR as well as x86-64 (previously x86-64 only); and TLS 1.3 clients offer `X25519MLKEM768` by default (previously opt-in). Each is exercised by `make verify-crypto` (Steps 2, 6 and 7).

**Resolved in Wave 7 (caveats retired from this list)**: the TLS 1.3 SHA-384 key schedule and HMAC-SHA384 now run on the hardware-dispatched `bytes-sha384` builtin (previously the portable pure-Alien SHA-512 core); QUIC negotiates `TLS_AES_256_GCM_SHA384` and serves ML-DSA-44/65/87 certificates, at parity with TLS; TLS ticket keys, client tickets and handshake seeds, and QUIC 1-RTT secrets, can be held in `SecretBuf` vaults ([`lib/acr_tls_vault.aln`](../lib/acr_tls_vault.aln), [`lib/acr_quic_pqc.aln`](../lib/acr_quic_pqc.aln); the live connection still keeps its own GC-string copies, which are dropped but not wiped); P-256, ML-DSA, ChaCha20 and GHASH arithmetic gained extraction-grounded Lean proofs and QUIC Key Update / TLS dual-hash / hybrid key exchange gained a state-machine model (`QuicTlsStateProofs`); the CT-taint suite has zero pinned findings and the hand-emitted leaves are audited at the machine-code level by `--ct-leaf`.

### 4. Garbage-Collected Memory & Secret Zeroization

Alien strings (`str`) are immutable and managed by Alien's two-generation copying garbage collector (Cheney nursery + old generation). Consequently:

- Private keys, seeds, passwords, and session keys stored in `str` **cannot be deterministically zeroized** (`explicit_bzero` / `memset_s`) when a function returns.
- Copying GC collections may leave stale copies of key material in nursery/old-generation heap pages or core dumps until those pages are overwritten or unmapped.

**Opt-in wipeable storage (`SecretBuf`, [`lib/crypto_secret.aln`](../lib/crypto_secret.aln))**: key bytes can instead live in a `SecretBuf`, which is never part of the GC heap:

- `secret-new` / `secret-from-bytes` / `secret-random` allocate through the `ffi-secret-alloc` builtin: a private anonymous, page-aligned mapping that the collector never scans, copies or compacts. On Linux it is marked `MADV_DONTDUMP` (left out of core dumps) and `MADV_WIPEONFORK` (a forked child sees zero bytes), both best-effort; on Apple and Windows those hints are no-ops.
- `secret-wipe!` and `secret-free!` clear the bytes with the `ffi-zeroize!` builtin. Its runtime routine (`rt_ffi_zeroize`, [`src/xa_air_rt_pal_ffi.aln`](../src/xa_air_rt_pal_ffi.aln)) writes zeros with release-ordered AIR stores (`l.store.rel`, which no AIR pass merges, sinks or deletes) and ends with a full fence, so dead-store elimination cannot drop a wipe that no later code reads, even right before the unmap. [`tests/crypto/csprng_secret_test.aln`](../tests/crypto/csprng_secret_test.aln) disassembles an `-O2 -g` build with `objdump -d` and checks that the callers still branch to `rt_ffi_zeroize` and that it keeps its zero stores and its fence.
- `with-secret` / `with-secret-from` run a function on a fresh buffer and wipe and unmap it on return and on error (the error is re-raised).
- Each handle carries a random 56-bit cookie that is mirrored in a header inside the mapping; every accessor checks it, so a stale handle whose address was re-used by a later mapping is rejected.
- `secret-free!` (alias `secret-wipe-and-free!`, list form `secret-free-all!`) wipes the key bytes, re-reads every one and raises if any is nonzero, then wipes the header and unmaps. `secret-retire!` performs the wipe but keeps the pages mapped with a retired header (every live accessor rejects the handle), so `secret-retired-residue` can count nonzero bytes straight from the raw pages before `secret-unmap!`. `secret-clone`, `secret-slice` and `secret-concat` derive new buffers page to page with `ffi-memcpy`, never through a GC `str`.

**TLS and QUIC vaults**: the pure modules (`crypto`, `crypto_mlkem`, `crypto_mldsa`, `webauth`, `age`, `noise`) stay `--caps none`. For TLS, [`lib/acr_tls_vault.aln`](../lib/acr_tls_vault.aln) holds a server ticket encryption key or a client resumption ticket in a `SecretBuf` (`acr-tls-ticket-vault-new`, `acr-tls-server-cfg-vault`, `acr-tls-ticket-vault-take`, `acr-tls-scrub-ticket!`), and `acr-tls-scrub` / `acr-tls-close-scrub` in `lib/acr_tls.aln` return a connection handle with every traffic key, IV, traffic and resumption secret and ticket dropped, for the caller to rebind. `acr-tls-ephemeral-vault-new` / `acr-tls-connect-vault` derive a client's ephemeral X25519 and ML-KEM-768 private shares and hello random from a single-use vaulted seed (the `'ephemeral-seed` option of `acr-tls-connect-opts`) and wipe it before connecting, `acr-tls-secrets-vault` copies the live traffic and resumption secrets into a `SecretBuf`, and `acr-tls-scrub-conn!` unmaps every such vault on handshake completion or close and returns the scrubbed handle. For QUIC, [`lib/acr_quic_pqc.aln`](../lib/acr_quic_pqc.aln) vaults 32-byte SHA-256 or 48-byte SHA-384 1-RTT secrets (`quic-secret-vault`), derives each RFC 9001 Section 6 key phase into a new vault while wiping and unmapping the previous one (`quic-ku-vault-next!`), and wipes everything at teardown (`quic-vault-scrub-all!`).

**Scope of the guarantee**: only the `SecretBuf` pages are wiped. Bytes copied into GC `str` values (the input of `secret-from-bytes`, the output of `secret-to-bytes`, the transient `csprng-bytes` chunks of `secret-random`, and any `str` passed to the existing `crypto` / `acr_tls` APIs, including the derived ticket key inside a `TLSServerCfg`), register residue and stack spill slots are not erased. Plain `SecretBuf` pages are not `mlock`ed and can be written to swap; `secret-new-locked` and `secret-lock!` request `mlock(2)` (through `ffi-secret-alloc` with a negated size) and fall back to an unlocked buffer (`secret-locked-p` nil, the `-EPERM` / `-ENOMEM` errno in `secret-lock-status`) when `RLIMIT_MEMLOCK` refuses it, so key creation never fails for lack of privilege; slices, clones and concatenations of a locked buffer request the lock too, and `secret-free!` wipes before the `munmap` that releases it. `SIGKILL`, a crash or `exit` without `secret-free!` skips the wipe (the kernel still discards the pages, and `MADV_DONTDUMP` keeps them out of core files). Using a handle after `secret-free!` while its address is still unmapped faults (fail-stop) instead of reading other memory.

### 5. OS Entropy Source Unification

- Alien's portable runtime PAL (`rt_pal_getrandom` in [`src/xa_air_rt_pal_lib.aln`](../src/xa_air_rt_pal_lib.aln) and [`src/xa_air_rt_pal_win.aln`](../src/xa_air_rt_pal_win.aln)) calls the native OS CSPRNG on each platform: Linux/Android `getrandom(2)` (syscall 318 on x86-64, 278 on AArch64), Apple `arc4random_buf`, and Windows `BCryptGenRandom` (system-preferred RNG, chunked, any non-zero status fails).
- The `sys-random-bytes` builtin (`rt_b_sys_random_bytes`, up to 256 bytes per call, `!fs-ro`) loops until every byte is filled, retries `EINTR` (`-4`) and short reads, and raises on any other error. It never falls back to a clock or a userspace PRNG.
- Every key, seed, nonce and challenge in the TLS 1.3 (`lib/acr_tls.aln`), QUIC (`lib/acr_quic_wire.aln`), WebSocket (`lib/acr_ws_wire.aln`), and AlienDB mTLS RPC (`lib/db/acr_mtls.aln`) paths calls `sys-random-bytes` directly. `csprng-bytes` in [`lib/crypto_secret.aln`](../lib/crypto_secret.aln) serves any length up to 64 MiB in 256-byte chunks.
- Fork safety: there is no userspace entropy pool, buffer or seed anywhere in these paths, so a forked child (or any child process) always draws fresh kernel bytes and can never replay its parent's stream.

### 6. When to Use Alien Built-In Crypto vs. External Libraries

- **Zero-dependency static Linux binaries, `wasm32`, or mobile `--lib` archives:** **Alien built-in (`crypto*` / `acr_tls`)** is a strong fit: single-binary portability, `--caps none` isolation, Lean 4 proofs, and strict RFC canonical checks.
- **Pure verifiable business logic (hashing, HMAC, HKDF, AEAD, Ed25519/X25519, ML-KEM/ML-DSA/HPKE):** **Alien built-in (`crypto*`)** with `--caps none --strict-types` and ChaCha20-Poly1305 / bitsliced AES / Ed25519 / PQC primitives.
- **Regulatory FIPS 140-3 / Common Criteria compliance required:** **External FIPS-validated library / proxy** (e.g. BoringSSL, OpenSSL FIPS provider, or a dedicated TLS termination proxy, or bind via Alien FFI v2 in [Multi-Target & C-ABI](MULTI-TARGET.md)).
- **Mandated independent third-party crypto audit:** **External audited library / proxy** until Alien completes an independent external audit.
- **Multi-tenant hosts exposed to co-resident local cache-timing attackers:** **External hardened library / proxy** (or strictly CT-taint-audited primitives on x86-64 / AArch64, keeping long-lived keys in `SecretBuf`).

### 7. TLS 1.3 PSK Session Tickets

Server resumption is opt-in: use `'session-tickets` for a fresh random key per server configuration, or supply `'ticket-key` with a high-entropy 32-byte secret. Configurations that request a client certificate do not issue or accept tickets. There is no 0-RTT. Use `acr-tls-connect-opts` and retain the value from `acr-tls-take-ticket` after a successful application read. Supply it as `'session-ticket` on a later connection using the same endpoint, trust policy, groups, credentials and ALPN configuration. Treat it as a credential: it contains a resumption PSK and must not be logged, shared, or accepted from untrusted storage. The server rejects expired tickets and ignores tickets with inconsistent advertised age; a bad binder on an eligible ticket aborts the connection.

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

`alien-ir-verify --ct-check <fn>:<i,j,...>` checks that the named function never lets a secret parameter reach a timing sink. It runs two analyses over the compiler's own output and fails closed on anything it does not model:

- **Level A** ([`tools/ir_verify/xa_irv_ct_air.aln`](../tools/ir_verify/xa_irv_ct_air.aln)) works on target-independent AIR-L. It tracks a `(value-taint, region-set)` lattice with known bits, a conservative region store for heap content, and interprocedural call contexts.
- **Level B** works on the final post-RA MIR of either backend. On x86-64 ([`tools/ir_verify/xa_irv_ct.aln`](../tools/ir_verify/xa_irv_ct.aln)) it tracks physical registers, `RFLAGS`, exact stack spill slots, and the same region store. On AArch64 ([`tools/ir_verify/xa_irv_ct_a64.aln`](../tools/ir_verify/xa_irv_ct_a64.aln), selected by `--arch aarch64` / `--target aarch64-linux` or an `xa-air-a64-mir-dump`) it reuses that machine state with `x0..x30`, `sp`, `v0..v31` and `NZCV`, models `xzr`, `sp`-relative frames and `stp`/`ldp` pairs, the `x28` thread control block, decoded logical immediates and bitfield moves, and arguments in `x0..x7`.

Both levels reject secret branch conditions (`br`/`jcc` on secret `RFLAGS`, `b.cond` on secret `NZCV`, `cbz`/`cbnz`/`tbz`/`tbnz` on a secret register), secret `switch` indices, indirect jumps/calls (jump-table `jmp`/`br` through a public register to the audited table targets is allowed), secret memory base/index operands, secret `div`/`idiv`/`sdiv`/`udiv`/`srem` operands, secret variable shift counts (`cl`, `lslv`/`lsrv`/`asrv`/`rorv`), secret allocation lengths, secret floating-point operands, secret stores into the thread control block (except an exact 8-byte write of a statically tagged fixnum, or of a public pointer on AArch64, into a GC-scanned value slot: the x86-64 multi-value roots `gs:[232..264)` and the extra-argument area `[512..8704)`, whose taint the slot keeps for every reader), unaudited runtime helpers (Level B has no blind whitelist), and unmodeled opcodes (including AArch64 exclusive/LSE atomics and system registers). `cmovcc`, `setcc`, `adc`, `sbb`, `csel`/`csinc`/`csinv`/`csneg`/`cset`, `mul`/`madd`/`msub`/`smulh`/`umulh` and constant shifts are permitted and propagate taint. AIR-L has no `l.fmin`/`l.fmax` opcode and neither MIR has a `minsd`/`maxsd`/`fmin`/`fmax` form, so any future floating-point min/max lowering fails closed as an unmodeled opcode until it is modeled.

```bash
build/alien-ir-verify --file prog.aln --ct-check ed-reduce64-ct:0s --ct-check ct-select-bytes:0x,1s,2s
build/alien-ir-verify --file prog.aln --ct-check bytes-ct-eq:0s,1s --ct-declassify bytes-ct-eq-loop
build/alien-ir-verify --arch aarch64 --file prog.aln --ct-check ed-reduce64-ct:0s   # AArch64 Level B
build/alien --strict-types --lib-dir lib -O2 --file tests/crypto/ct_taint_test.aln --run main   # 757 checks at -O1/-O2 on x86-64 and AArch64
```

#### Checking your own code

Any application function can be checked the same way, and the exit code is nonzero on any violation, so one line gates CI. The runnable walk-through is [`examples/crypto_ct_verified.aln`](../examples/crypto_ct_verified.aln): a constant-time HMAC-SHA256 request check (`verify-api-hmac`), a masked key selection (`select-fallback-key`) and a deliberately leaky `insecure-early-exit-eq`:

```bash
build/alien --strict-types --caps none --file examples/crypto_ct_verified.aln --run main
build/alien-ir-verify --file examples/crypto_ct_verified.aln --ct-check-all                  # x86-64, exit 0
build/alien-ir-verify --arch aarch64 --file examples/crypto_ct_verified.aln --ct-check-all   # AArch64, exit 0
build/alien-ir-verify --file examples/crypto_ct_verified.aln --ct-check insecure-early-exit-eq:0s,1s   # exit 1
```

- **Specs**: `<fn>:<i,j,...>` names the secret parameter positions. A suffix states the parameter's type: `s` string with secret bytes and a public length, `x` secret fixnum, `v` / `n` i64-vec, `[...]` / `r[...]` struct field list. An index without a suffix also treats the dynamic type guard as secret, so it usually fails on a public `def`. `--ct-check` is repeatable, and one value may list several specs (`--ct-check bytes-ct-eq:0s,1s,select-fallback-key:0x,1s,2s`).
- **`--ct-check-all`**: checks every `def` of `--file` whose `;;` docblock has a `;; ct-check: <i,j,...>` line. A docblock line that is exactly `;; ct-declassify` declassifies that def (as `--ct-declassify`); prose that merely starts with those words does not. It fails closed when the file has no annotation, and on an empty `;; ct-check:` line, a second `;; ct-check:` line in one docblock, or an annotation not directly above a `(def name ...)` header (each reported with its line number).
- **Reports**: each header keeps the stable `CT-CHECK PASS|FAIL [tag] spec levelA=.. levelB=..` prefix and adds `isa=x86-64|aarch64`, `opt=-O1|-O2`, the resolved `fn=` and the `secret=` positions with their kinds. Every violation names the level (`[A]` AIR-L op, `[B]` MIR instruction index and the instruction itself) and is followed by a `class:` line with a one-line `hint:`. The classes are secret branch, secret memory index, secret division, secret variable shift, secret alloc length, secret floating-point operand, secret type-guard trap, unaudited call, secret runtime-state store and unmodeled (fail closed). A final `CT-CHECK SUMMARY PASS|FAIL: <p> of <n> checks passed` line closes the run.

```text
CT-CHECK FAIL [O1] insecure-early-exit-eq:0s,1s levelA=fail levelB=fail isa=x86-64 opt=-O1 fn=insecure-early-exit-eq secret=#0:str,#1:str
  violation: [A] insecure-early-exit-eq: block lb_12: secret branch condition (br c12)
    class: secret branch; hint: replace the secret branch with a masked select (fxand/fxxor with a 0/-1 mask) or compare with bytes-ct-eq / ct-eq; if it only builds the returned verdict, pass --ct-declassify <fn>
  violation: [B] insecure-early-exit-eq (xfn_195): inst 30 (5 "ne" 2338): jcc ne on secret RFLAGS (secret branch)
    class: secret branch; hint: ...
```

Evidence: [`tests/crypto/user_ct_ergonomics_test.aln`](../tests/crypto/user_ct_ergonomics_test.aln) (alien-run script, run by `make verify-crypto` step 3) runs the example, requires every annotated function to PASS and `insecure-early-exit-eq` to FAIL with its class and hint on both targets at `-O1` and `-O2`, and checks the `hmac-sha256` / `sha256` summaries (a secret branch or table index on the digest fails, a branch on its public length passes).

Live audits (both targets, both levels, `-O1` and `-O2`): `crypto_scalar25519` (`ed-reduce64-ct`, `ed-scalar-muladd-ct`, `ed-scalar-lt-l-ct`), the ML-KEM Barrett/Montgomery/`fqmul`/`compress-d`/`decompress-d` arithmetic, full forward/inverse NTT and the FO compare / masked select (`ct-diff-mask`, `ct-select-bytes`), the ML-DSA Montgomery/`reduce32`/`caddq`/`freeze`/`high-bits`/`low-bits`/`make-hint`/`use-hint` arithmetic, NTT, the allocation-free `decompose-ct` (`(values r1 r0)`, used by signing), the combined 4-bound reject mask, hint generation and the oblivious `ExpandS` / `SampleInBall` compactions, SHA3-256, SHA3-512 and SHAKE128 (the Keccak builtins carry a CT summary: public pointer, lengths, rate and domain byte), full bitsliced AES-128 / AES-256 block encryption and the AES key schedule, the Ed25519 masked comb-table scan, the allocation-free X25519 ladder (`x25519-raw` with its `fp5-*` limb arithmetic and inversion), the ChaCha20 quarter round and full block, the Poly1305 clamp, limb update, full-block loop, freeze and finish, the GHASH `GF(2^128)` multiply, and in `crypto_p256` the limb helpers, masked comb-table scans, digit recoding, 5-limb reductions, field and scalar Montgomery arithmetic, both safegcd inversions and the whole comb scalar multiplication `comb-mul`. Test-only probes injected into module scope keep private kernels reachable on both targets. The suite also mutates audited functions (a secret branch or index in the P-256 comb scan, a secret branch in the AES MixColumns output, a secret-length allocation in `decompose-ct`) and requires each mutant to fail. Expected failures are negative audits only: an `i64-vec-ntt` call with a secret offset or vector length (its result keeps the input's fixnum-range status, so a zero-count copy launders nothing), a 4-way `bytes-keccak-xof4x` with a secret output length and an `i64-vec-pqmul` with a secret spec.

The model behind these passes: a store of a statically tagged fixnum (or, on AArch64, a public pointer) into an exact GC-scanned thread-context value slot keeps its taint for every reader, both in a flow-insensitive per-slot map and in path-tracked pseudo-registers that follow the value into callees (extra arguments) and back out of them (multi-value results, mv-count and marker), so the AArch64 multi-value receive protocol is decided exactly; a thread-context word read where the path has no tracked value (an untracked word, or a tracked one before its store, after a runtime helper call or a store through an unattributed pointer, or where paths disagree) falls back to the flow-insensitive map widened to its taint and region set only (a frame address in it becomes unattributed), so it never prunes a branch; a value slot nothing writes reads fail-closed; arguments past the register limit of the entry function are seeded into their extra-argument slots; the pinned heap pointer (x86-64 `r12`, AArch64 `x27`) points into one region holding every inline-allocated object, and each copy of it at a bump site starts a fresh field-tracked region for the object allocated there (whose stores also join into the shared region); the runtime's empty-string root `rt_val_empty_str` is a public constant string; `hmac-sha256` (`rt_b_hmac_sha256`) and `sha256` (`rt_b_sha256`) carry CT summaries (public string pointers and lengths, which select the key-preparation path and fix the block count; the SHA-256 compression is data-independent, scalar or the `--ct-leaf`-audited SHA-NI / ARMv8 leaf; the 32-byte digest's content takes the key and message content taint); two-string `cat` (`rt_str_append2`) and `sub` (`rt_b_substring`) carry CT summaries (public pointers, lengths and bounds; the result may share an operand; since the runtime interns every 1-byte substring through a lookup in `rt_d_byte_strs` indexed by its byte, `sub` of a secret string fails unless the tracked exact length sets of the source (the empty-string root, `bytes-sha512` / `bytes-sha384` digests, sponge outputs of known length, and earlier `cat` / `sub` results) and known bounds rule out a 1-byte result); `rt_alloc` and `rt_b_i64_vec_from_list` carry CT summaries (public length; a public list pointer whose reachable content is public, since the runtime walks the spine, sizes the allocation and dispatches on every element tag; fresh region); values loaded from immutable constant cells (`xq_*`, `xsym_*`, `xbig_*`) point into public constant data; masking with a non-negative fixnum yields a non-negative fixnum; an `h.const` fixnum literal is its tagged word; the true edge of a tag test refines the tested word to a tagged fixnum; and AArch64 `ccmp`, wide `movn`/`movk` constants, bitmask immediates and the NEON `v-sub`/`v-fsub`/`v-and`/`v-eor` forms (5-operand and 4-operand 16B) are modeled (dst taint = vn | vm; `v-fsub` on a secret is a floating-point sink).

**Field-sensitive struct slots.** Every exact, aligned 8-byte word of a fresh allocation (`l.alloc`, `rt_alloc`, an inline heap bump) keeps its own abstract value (taint, known bits and region set), so a public field, a public pointer field (whose pointee keeps its own taint) and a secret field of the same object stay apart; the `l.alloc` header word starts as its header operand (a secret header taints both slot 0 and the region-wide bits). Slots are weak updates per allocation site and every store also joins the object's region-wide bits. Any other write into the object (an unknown or indexed offset, a narrower or unaligned store, `memcpy`, a runtime helper write, a store through an unattributed pointer) drops its slots for good, and every load that is not an exact slot hit falls back to the region-wide bits, so a lost offset never passes. A struct parameter of the entry function takes a field list instead of a kind suffix: `[...]` for a boxed struct, `r[...]` for a raw `i64` struct, one entry per declared field in order: `p` / `x` public / secret fixnum-range untagged `i64` scalar (as the top-level `x` and `n`), `s` / `S` string with secret / public bytes, `v` / `V` i64-vec with secret / public elements, `n` i64-vec with secret fixnum-range elements (also a top-level suffix), `P` public object, a decimal public constant (`.` separates adjacent constants) or a nested field list. The verifier builds the struct as the compiler lays it out (header, length, type symbol, fields) and reads every other word as secret; an entry that never returns under its field list (the struct's own shape checks trap on every path, as when the list does not match the struct) fails closed.

```bash
build/alien-ir-verify --file prog.aln --ct-check 'crypto_field25519/fp-mul:0r[xxxxx],1r[xxxxx]'   # two Field structs, five secret limbs each
build/alien-ir-verify --file prog.aln --ct-check 'crypto_mlkem/pke-decrypt-s:0n,2r[3.2.10.4]'   # s-hat, ML-KEM-768 Params
```

An index is non-negative when it is proven so by a dominating unsigned bounds check, or by loop induction: both levels record a signed upper bound `x < K` (`K < 2^16`) on the edge where it holds, so a non-negative counter stays in `[0, 2^16)` and adding a small constant keeps it non-negative; `-O2` loop versioning drops the per-iteration bounds checks this replaces.

Assumptions: memory accesses stay in bounds; object headers/lengths are below `2^60`; compiled code initializes every word of a fresh object before reading it, and an inline-allocated object is reached only through the heap-pointer copy taken at its bump site; a struct field list states the struct's real layout (a list that only mismatches on some paths is not detected); secret parameters of the entry function past the register limit (6 on x86-64, 8 on AArch64) are modeled through their thread-context extra-argument slots when every parameter is an integer or pointer; the GC root scanner treats a secret tagged fixnum in a scanned slot as it does one in a frame GC slot; runtime helper calls clobber the AArch64 caller-saved registers `x0..x17`, `x30` and every vector register; `wasm32` code is not assessed.


### Machine-Code Leaf Audit (`--ct-leaf`)

The hardware leaves are emitted byte by byte by the compiler's own encoders, so `alien-ir-verify --ct-leaf <elf>` audits the bytes that actually ship. It reads the `.symtab` of a `-g` x86-64 or AArch64 ELF, extracts the `STT_FUNC` range of every known leaf (or each `--leaf <sym>`, which must exist), decodes it with a pure Alien decoder ([`xa_irv_ct_leaf.aln`](../tools/ir_verify/xa_irv_ct_leaf.aln) for x86-64 legacy, SSE, VEX and the EVEX rotate group, [`xa_irv_ct_leaf_a64.aln`](../tools/ir_verify/xa_irv_ct_leaf_a64.aln) for AArch64) and runs a taint fixpoint over every path:

- **Allowlist**: every byte must decode to a modeled instruction. Unknown opcodes, literal-pool loads, unreachable non-padding bytes (inline data), calls, indirect branches, writeback addressing, `div`/`idiv`/`udiv`/`sdiv`/`fdiv`/`fsqrt` and bit scans of secret operands fail.
- **Branches**: `jcc`, `b.cond`, `cbz`/`cbnz` and `tbz`/`tbnz` must test public flags or registers. A leaf may declare verdict branches (an `or`/`orr` of two registers or a `vptest` directly followed by the branch on its result): 1 for each hardware GCM and ChaCha20-Poly1305 open (tag compare), and on x86-64, 4 for `rt_ntt_avx2` and 2 for `rt_pqmul_avx2` (exact-range gates). On AArch64 the OR fold must be unshifted and 64-bit, followed by a 64-bit zero test with no branch that can enter at the test and bypass the fold. The AArch64 ChaCha20-Poly1305 policy also pins the two tag loads and XORs immediately before the fold. This checks the compare sequence, not the arithmetic that computed the tag; the QEMU regression tests tampering in every tag byte. The count is enforced per execution path (states are split by verdicts taken so far, with `cbz`/`cbnz` zero / nonzero edge refinement), so a verdict inside an early-exit compare loop fails.
- **Addresses**: load and store bases and indices must be public. The stack pointer is tracked as an exact offset range from entry; public counters carry unsigned upper bounds refined by unsigned compares, so a byte-copy loop into a 16-byte stack block is bounded. 8- and 16-bit register writes keep the untouched upper bits (only 32/64-bit zero idioms clear a register), and a wide stack reload keeps a bound only when it was written by one wide store. A secret store at an unbounded stack offset, and any stack pointer stored outside the frame, fail.
- **Zeroization**: at every `ret` the stack pointer must be balanced, and no xmm/ymm low or high half, `v0..v31` register or frame cell (key schedules, keystream, GHASH and hash state) may hold secret data. Legacy SSE writes keep the ymm upper half, VEX writes and `vzeroupper` clear it. The AArch64 leaves that use `v8..v15` restore the caller's ABI-preserved `d8..d15` halves after clearing leaf secrets, then wipe those save slots too.

Leaf inputs: every byte read through an argument pointer is secret (keys, plaintext, ciphertext, tags, hash state, Keccak and NTT tables); fields of the AEAD context struct, lengths, counters and probe inputs (CPUID, `XGETBV`, `envp`, `AT_HWCAP`) are public. The auditor also checks the AArch64 AES-128 ECB key-schedule registers `x1..x4` and `x9` for residual secrets at return. Other general-purpose registers are outside the wipe check.

```bash
build/alien --file prog.aln --bin prog -g [--target aarch64-linux]
build/alien-ir-verify --ct-leaf prog                                   # every known leaf in the binary
build/alien-ir-verify --ct-leaf prog --leaf rt_aead_aes256_gcm_hw      # exactly these symbols
build/alien-ir-verify --ct-leaf-hex "488b07 4885c0 7400 c3"            # raw stream (fails: secret jz)
build/alien --strict-types -O2 --file tests/crypto/ct_leaf_audit_test.aln --run main
build/alien-run tests/crypto/a64_simd_crypto_test.aln
```

---

## 6. The `make verify-crypto` Gate

`make verify-crypto` ([`tests/crypto/run_verify_crypto.aln`](../tests/crypto/run_verify_crypto.aln)) is the single canonical CI gate for Alien's entire cryptography stack. Set `VERIFY_CRYPTO_STRICT=1` (or pass `--strict`) on merge/CI runners with Lean 4.36.0, OpenSSL 3.5+, and `qemu-aarch64` so **any** `[SKIP]` fails closed (exit 1).

`make verify-crypto-lean` runs Step 1 alone (`--lean-only`, zero Python, wired into `make verify`): every file in the [proof inventory](CRYPTO-AUDIT-SCOPE.md#4-lean-4-proof-inventory-extraction-vs-reference-model), positive byte-for-byte extraction checks, and hand-edit rejection checks for Field25519, ML-DSA, P-256, ChaCha20/GHASH, and TLS/QUIC.

Run `VERIFY_CRYPTO_STRICT=1 make verify-crypto` on a host with Lean 4.36.0, OpenSSL 3.5.9 and `qemu-aarch64`. A successful strict run reports no failures or skips and prints `VERIFY_CRYPTO_OK`.

- **1. Lean 4.36.0 Proof & Extraction Gate:**
  - **What Runs:** Every Lean file under [`bench/verify/crypto/`](../bench/verify/crypto/) via `run_verify.aln --verify-acr-file`, fresh extraction checks and rejection of hand-edited bridge files
  - **Live Verified Result:** Every public theorem axiom-audited, 5 hand-edit rejection checks and 6 drift checks; see the [proof inventory](CRYPTO-AUDIT-SCOPE.md#4-lean-4-proof-inventory-extraction-vs-reference-model)
- **2. Pure & Linked Crypto Suites (`run_pkg_test.aln crypto`):**
  - **What Runs:** Standalone `--caps none --strict-types -O2` compile of all 14 pure crypto/PQC/JWKS/P-256/safe modules + `crypto_test` (209 checks + 3 MiB RSS/latency bounds), `scalar25519` (3,047 checks), `pqc_mlkem` (100 checks), `pqc_mldsa`, `pqc_slhdsa_hpke` (71 checks), `webauth_jwks`, `wycheproof_corpus` (946 checks), `acvp_pqc_kat` (271 checks), `p256_fast`, `wycheproof_acvp`, `sha256_hw_parity`, `sha512_hw_parity` (4,101 lengths + 7 FIPS 180-4 answers), `ct_dudect_linked` across `-O1`, `-O2`, GC64K, and AArch64 QEMU
  - **Live Verified Result:** **100% PASS** across all native, GC64K, and AArch64 QEMU modes (`0 skips` with `qemu-aarch64`)
- **3. Bitsliced AES, OS CSPRNG / `SecretBuf`, HW AEAD v2 & PQ X.509:**
  - **What Runs:** [`tests/crypto/aes_ct_test.aln`](../tests/crypto/aes_ct_test.aln) (`-O1`, `-O2`, GC64K) + [`tests/crypto/csprng_secret_test.aln`](../tests/crypto/csprng_secret_test.aln) (with auto `--qemu`) + [`tests/crypto/hw_aead_v2_test.aln`](../tests/crypto/hw_aead_v2_test.aln) through [`hw_aead_v2_driver.aln`](../tests/crypto/hw_aead_v2_driver.aln) (x86-64 hardware dispatch and `ALIEN_NO_HW_AEAD=1`, `-O1`/`-O2`/GC64K, AArch64 under `qemu-aarch64 -cpu max` with op-log evidence of AESE/PMULL, live OpenSSL oracle) + [`tests/crypto/pqc_x509_ssh_test.aln`](../tests/crypto/pqc_x509_ssh_test.aln) (`-O1`, `-O2`)
  - **Live Verified Result:** `AES_CT_TEST PASS n=638`; `PASS csprng_secret_test pass=75 fail=0 skip=0`; `PASS hw_aead_v2_test pass=17 fail=0 skip=0` (1,289-length OpenSSL sweep); `PQC_X509_SSH_OK` (ML-DSA-44/65/87 OpenSSL interop)
- **4. `dudect` Positive Control:**
  - **What Runs:** [`tests/crypto/ct_dudect_harness.aln`](../tests/crypto/ct_dudect_harness.aln) (`-O2`, 256 MiB heap)
  - **Live Verified Result:** `DUDECT_SANITY_OK` (gates on intentional non-CT control detection; CT rows printed for inspection)
- **5. Live OpenSSL 3.5.9 Differential Fuzzers:**
  - **What Runs:** `diff_openssl_fuzz.py` (41,484 checks), `diff_pqc_openssl.py` (42,452 checks), `diff_mldsa_openssl.py` (1,080 checks), `diff_webauth_jwks_openssl.py` (96 checks), `diff_hpke_xwing.py` (485 checks), `diff_gcm_siv_openssl.py` (840 checks)
  - **Live Verified Result:** **86,437 live OpenSSL 3.5.9 / reference-oracle checks, `0 mismatches`** across `-O1`, `-O2`, GC64K, AArch64 QEMU, HW AEAD, and forced portable fallback
- **6. Two-Level CT-Taint Verifier & Machine-Code Leaf Audit:**
  - **What Runs:** `alien-ir-verify --ct-check` via [`tests/crypto/ct_taint_test.aln`](../tests/crypto/ct_taint_test.aln) and `alien-ir-verify --ct-leaf` via [`tests/crypto/ct_leaf_audit_test.aln`](../tests/crypto/ct_leaf_audit_test.aln) (both fail-closed)
  - **Live Verified Result:** `CT_TAINT_TESTS_PASSED 757 checks`, `CT_LEAF_AUDIT_PASSED`
- **7. Post-Quantum ACR TLS 1.3 / QUIC:**
  - **What Runs:** [`tests/acr/t63_acr_tls_aes256_mldsa_pq.aln`](../tests/acr/t63_acr_tls_aes256_mldsa_pq.aln) (`TLS_AES_256_GCM_SHA384`, ML-DSA CertificateVerify, default `X25519MLKEM768`) and [`tests/acr/t64_acr_quic_pq_hw_aead.aln`](../tests/acr/t64_acr_quic_pq_hw_aead.aln) (QUIC HW AEAD parity, `X25519MLKEM768`, `TLS_AES_256_GCM_SHA384` with key update, ML-DSA-44/65/87 certificates, `SecretBuf` secret vaults, `ALIEN_NO_HW_AEAD=1` child) via `build/alien --acr --strict-types` at `-O1` and `-O2` on x86-64 and `-O2` on AArch64 under `qemu-aarch64`
  - **Live Verified Result:** `PASS t63_acr_tls_aes256_mldsa_pq` and `PASS t64_acr_quic_pq_hw_aead offline=111 vaults=11 live=7 live-pq=6 openssl-pq=2 openssl-aes256=2 nohw-child=1` on all 3 configurations, live OpenSSL 3.5.9 interop included

```bash
# Lean 4 proof & extraction provenance gate only (zero python3; also run by `make verify`)
make verify-crypto-lean

# Full 7-step cryptography CI gate (strict mode forbids any skipped check)
VERIFY_CRYPTO_STRICT=1 make verify-crypto

# ACR TLS 1.3 + M4 single-owner + X25519MLKEM768 + PSK/HW AEAD suites
./build/alien --acr --strict-types --lib-dir lib -O2 --file tests/acr/t_m4_tls_hardening.aln --run main
./build/alien --acr --strict-types --lib-dir lib -O2 --file tests/acr/t62_acr_hw_aead_tls_psk.aln --run main
./build/alien --acr --strict-types --lib-dir lib -O2 --file tests/acr/t63_acr_tls_aes256_mldsa_pq.aln --run main
./build/alien --acr --strict-types --lib-dir lib -O2 --acr-workers 4 --file tests/acr/t64_acr_quic_pq_hw_aead.aln

# AES-128/256-GCM hardware vs portable vs AArch64 against the live OpenSSL oracle
./build/alien-run --lib-dir lib tests/crypto/hw_aead_v2_driver.aln
```

---

## 7. Performance Snapshot

From [`bench/crypto/README.md`](../bench/crypto/README.md) (AMD EPYC Genoa x86-64, one pinned core, OpenSSL 3.5.9, Go 1.27.3, Alien `-O2`; every arm's outputs are SHA-256 digest-matched before timing: 16/16 OpenSSL, 15/16 Go with ChaCha20-Poly1305 not exported by Go's standard library). "After" is the final Wave 7 run (`./bench/crypto/run.aln <dir> 7 5`, 5 pinned interleaved rounds); "Before" is the Wave 6 build on the same host, before the scalar x86-64 Keccak leaf, the AVX2 4-lane Keccak / NTT / NTT-domain product leaves and the pre-expanded key APIs (the Alien arm expands each key once, as the OpenSSL and Go key objects do):

- **sha3_256_16k:**
  - **Unit:** MB/s
  - **Before:** 250
  - **After:** 368
  - **Speedup:** 1.47x
  - **After / OpenSSL:** 0.85x
  - **After / Go:** 1.17x
- **mlkem768_keygen:**
  - **Unit:** ops/s
  - **Before:** 18,446
  - **After:** 34,485
  - **Speedup:** 1.87x
  - **After / OpenSSL:** 1.63x
  - **After / Go:** 2.28x
- **mlkem768_encaps:**
  - **Unit:** ops/s
  - **Before:** 16,242
  - **After:** 64,089
  - **Speedup:** 3.95x
  - **After / OpenSSL:** 1.89x
  - **After / Go:** 4.35x
- **mlkem768_decaps:**
  - **Unit:** ops/s
  - **Before:** 12,353
  - **After:** 40,135
  - **Speedup:** 3.25x
  - **After / OpenSSL:** 1.83x
  - **After / Go:** 2.69x
- **mldsa65_sign:**
  - **Unit:** ops/s
  - **Before:** 468
  - **After:** 1,297
  - **Speedup:** 2.77x
  - **After / OpenSSL:** 1.30x
  - **After / Go:** 0.95x
- **mldsa65_verify:**
  - **Unit:** ops/s
  - **Before:** 3,693
  - **After:** 13,448
  - **Speedup:** 3.64x
  - **After / OpenSSL:** 2.55x
  - **After / Go:** 1.23x

Classical rows from the same run (AEAD rows count one 16 KiB seal + open pair): `sha256_64k` 1,449 MB/s (1.00x OpenSSL), `sha512_64k` 643 MB/s (0.78x), `aes128gcm_16k` 2,264 MB/s (0.30x OpenSSL, 0.97x Go; about 5.2 GB/s single-pass VAES seal in the HW AEAD v2 driver), `aes256gcm_16k` 1,964 MB/s (0.29x; about 4.4 GB/s seal), `chacha20poly1305_16k` 1,188 MB/s (0.72x), `x25519` 10,127 ops/s (0.67x OpenSSL, 0.87x Go), `ed25519_sign` 20,469 ops/s (0.65x OpenSSL), `p256_sign` 13,904 ops/s (0.32x), `p256_verify` 5,134 ops/s (0.30x). Alien favors constant-time construction over peak speed; the README's gap table lists the remaining optimization targets.
