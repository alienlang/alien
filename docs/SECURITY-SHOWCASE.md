# Alien Security & Built-In Cryptography Showcase

Alien ships a zero-dependency cryptography stack compiled by its own self-hosted compiler across Linux (`x86-64`, `aarch64`), macOS/iOS, Android, Windows, and WebAssembly (`wasm32-web`, `wasm32-wasi`), with no OpenSSL, BoringSSL, libsodium, or C runtime dependency. Every claim below maps directly to a reproducible command in this repository.

> **Honest assurance status:** Alien's built-in cryptography has **not** undergone an independent external third-party audit and is **not** FIPS 140-3 or Common Criteria validated. Everything below is internal, machine-checked assurance designed to make real-world misuse hard and third-party auditing concrete. For full caveats, threat model, and out-of-scope boundaries, see [`CRYPTO-AUDIT-SCOPE.md`](CRYPTO-AUDIT-SCOPE.md) (v3.0).

---

## 1. Compile-Time Misuse Resistance (`lib/crypto_safe.aln`)

Most real-world cryptographic compromises come from caller misuse (reused nonces, swapped keys across roles, unauthenticated decryption) rather than broken math. [`lib/crypto_safe.aln`](../lib/crypto_safe.aln) eliminates those classes in the type system under `--caps none --strict-types`:

- **Compile-time nonce-reuse prevention (`!AeadStream`):** linear/unique stream state (`!AeadStream`) is consumed on every seal call and returns the next state with a monotonically incremented counter. Passing the same stream state twice is a **compile-time error** (verified by 12 negative compiler-rejection tests in [`tests/crypto/crypto_safe_static_test.aln`](../tests/crypto/crypto_safe_static_test.aln)).
- **Nonce-misuse-resistant AEAD (RFC 8452 `AES-256-GCM-SIV`):** hardware-accelerated (`bytes-aes256-gcm-siv-{seal,open}` backed by 16-block ZMM VAES + VPCLMULQDQ Montgomery POLYVAL at **7,743 MB/s**, **22.6x** OpenSSL 3.5.9 on 16 KiB) with pure `--caps none` fallback, verified against RFC 8452 C.2/C.3 vectors, 840 OpenSSL 3.5.9 differential checks (`diff_gcm_siv_openssl.py`), and two-level CT-taint audits. Even accidental nonce repetition cannot recover the authentication key or leak XORed plaintexts.
- **Zero-GC-residue `SecretSlot` key storage:** 4,096 x 128 B non-moving slab (`512 KiB`, `MADV_DONTDUMP` + `MADV_WIPEONFORK`) with opaque generation-checked fixnum handles, CAS spinlock, DSE-immune `store-rel + fence` wipe, and zero `!ffi`. Integrated into `lib/crypto_safe.aln` (`Aead256SlotKey`, `GcmSiv256SlotKey`, `SecretSlot`-backed affine `AeadStream`/`AeadOpenStream` wiped on close/final), live TLS 1.3 (`lib/acr_tls_pqc.aln`, `lib/acr_tls.aln`), gRPC-TLS (`lib/acr_grpc_tls.aln`), and QUIC (`lib/acr_quic_crypto.aln`), verified with a live `/proc/self/mem` zero-residue test (`tests/crypto/secret_slot_residue_test.aln`).
- **Domain-separated nominal keys:** opaque nominal key types prevent passing a signing key where an AEAD key is expected or reusing raw key material across distinct protocols without HKDF domain separation.
- **Live ecosystem adoption:** [`lib/db/backup_enc.aln`](../lib/db/backup_enc.aln) (AlienDB ADBE v1 encrypted backups) imports `lib/crypto_safe.aln` read-only for RFC 8452 `AES-256-GCM-SIV` under `--caps none` and `--target wasm32`.

```bash
# Run functional, GC64K, AArch64 (qemu-aarch64), and compile-time misuse rejection tests:
build/alien-run --lib-dir lib tests/crypto/crypto_safe_test.aln
```

---

## 2. Built-In Constant-Time Verification (`--ct-check` & `--ct-leaf`)

Alien embeds constant-time verification directly into the compiler's IR verifier ([`tools/ir_verify/`](../tools/ir_verify/)) so both library authors and application developers can check secret-handling functions against compiled output:

- **Two-level compiler IR taint (`alien-ir-verify --ct-check`):** analyzes both AIR-L (Level A) and post-register-allocation MIR (Level B) on **x86-64 and AArch64** at `-O1` and `-O2`, with field-sensitive struct tracking (`1,004` checks in [`tests/crypto/ct_taint_test.aln`](../tests/crypto/ct_taint_test.aln) plus `20` SLH-DSA checks in [`tests/crypto/slhdsa_ct_taint_test.aln`](../tests/crypto/slhdsa_ct_taint_test.aln), zero pinned findings). Rejects secret-dependent branches, secret memory addresses, variable-latency divides/shifts, secret allocation lengths, and unmodeled opcodes fail-closed.
- **User-facing annotations (`--ct-check-all`):** annotate any function with `;; ct-check: 0s,1s` and run `--ct-check-all` to get actionable violation classes (`secret branch`, `secret address`, etc.) with offending IR/MIR locations and remediation hints. See [`examples/crypto_ct_verified.aln`](../examples/crypto_ct_verified.aln) (49 checks in [`tests/crypto/user_ct_ergonomics_test.aln`](../tests/crypto/user_ct_ergonomics_test.aln)).
- **Machine-code leaf auditor (`alien-ir-verify --ct-leaf`):** decodes raw machine bytes of every hand-emitted crypto leaf (x86-64 VAES/VPCLMULQDQ/AVX-512/AVX-512 IFMA/AVX2/BMI2/ADX/SHA-NI and AArch64 AESE/PMULL/NEON/SHA-1/SHA-2/SHA-3) directly from `-g` ELF binaries, verifying modeled opcodes, public addresses/branches, exact verdict-branch budgets, and vector-register/stack-frame zeroization at `ret` (`160` end-to-end checks in [`tests/crypto/ct_leaf_audit_test.aln`](../tests/crypto/ct_leaf_audit_test.aln) + `71/71` decoder/taint unit tests).

```bash
# Verify annotated user functions on x86-64 and AArch64 (no QEMU needed for static MIR audit):
build/alien-ir-verify --file examples/crypto_ct_verified.aln --ct-check-all
build/alien-ir-verify --arch aarch64 --file examples/crypto_ct_verified.aln --ct-check-all

# Inspect an intentional secret-branch violation diagnostic:
build/alien-ir-verify --file examples/crypto_ct_verified.aln --ct-check insecure-early-exit-eq:0s,1s
```

---

## 3. Zero-Drift Lean 4.36.0 Extraction Proofs

Across [`bench/verify/crypto/`](../bench/verify/crypto/), **27** Lean 4.36.0 files (including `SlhDsaProofs.lean` with 20 FIPS 205 proofs) prove **0 sorry**, **0 axiom**, **0 opaque**, **0 native_decide**, **0 macro**, `-DwarningAsError=true`, and 100% `#print axioms` auditing (`Init`/`Std` only, zero Mathlib):

- **9 directly extracted bridge modules (`alien-lean`):** `Field25519` (72 theorems), `Scalar25519` (23), `MlKemNtt`, `MlDsaNtt`, `P256` (53 incl. SafeGCD `divsteps_26_invariants`), `AesCt`, `Poly1305`, `ChaChaGhash`, and `TlsQuicKeySchedule` (33), covering full 7/8-layer ML-KEM & ML-DSA NTT round-trips, general P-256 Montgomery mul/sq, universal 128-bit GHASH Karatsuba equivalence, bitsliced AES S-box/MixColumns, Poly1305 mod `2^130 - 5`, Curve25519 field/scalar arithmetic, and TLS/QUIC suite & record-limit guards.
- **Zero silent drift:** `make verify-crypto-lean` runs all 27 proof files in parallel (`sh/run-parallel`), runs live extraction drift checks (`check-*-extraction.aln --check`), and runs negative tamper checks confirming that hand-editing a single literal in an extracted Lean bridge fails the gate.

```bash
# Run all 27 crypto Lean 4.36.0 proof files in parallel + drift checks + tamper rejections:
VERIFY_JOBS=12 make verify-crypto-lean
```

---

## 4. Capability-Isolated Parsers, CVE Fuzzing & Static Footgun Linting

- **Static zero-capability isolation (`--caps none`):** **31** pure cryptographic and parser modules (ASN.1/DER, X.509, PEM, JWT/JWKS, AEAD, ECC, ML-KEM, ML-DSA, SLH-DSA, `crypto_safe`) compile under `--caps none --strict-types` -- the compiler statically rejects any filesystem, network, process, or FFI call inside them. Zero crypto symbols appear in a hello-world ELF (`HELLO_WORLD_CRYPTO_SYMS=0`).
- **Hostile-input CVE-class red-team suite:** [`tests/crypto/adversarial_cve_suite.aln`](../tests/crypto/adversarial_cve_suite.aln) runs **190** targeted CVE-class checks (DER/X.509/PEM/JWKS/TLS/QUIC parser abuse, algorithm confusion, IP-literal hostname rejection, negative timestamp fail-closed checks, Bleichenbacher padding, low-order points) plus **2,800** deterministic fuzz mutations across `-O1`, `-O2`, and 64 KiB GC stress.
- **Repo-wide static crypto footgun linter:** [`tests/crypto/crypto_footgun_audit.aln`](../tests/crypto/crypto_footgun_audit.aln) scans the repository for non-CT equality on auth tags/secrets, weak/legacy algorithms, clock-seeded RNG, `alg=none` bypasses, and unpinned TLS, while enforcing the 31-module `--caps none` invariant and Web Live binary-size budget (`<= 819,200 B`).

```bash
# Run the repo-wide static crypto footgun audit + 31-module --caps none check:
build/alien-run --lib-dir lib tests/crypto/crypto_footgun_audit.aln --caps
```

---

## 5. Post-Quantum by Default at Native Speed (+ Compact Wasm32)

- **Complete NIST post-quantum triad:** FIPS 203 ML-KEM (`lib/crypto_mlkem*.aln`), FIPS 204 ML-DSA (`lib/crypto_mldsa*.aln`), and FIPS 205 SLH-DSA (`lib/crypto_slhdsa*.aln`, all 12 SHA2/SHAKE parameter sets, Pure + Pre-Hash `HashSLH-DSA`, 344/344 bit-exact OpenSSL 3.5.9 differential checks). TLS 1.3 and QUIC negotiate `X25519MLKEM768` (`0x11EC`) by default with ML-DSA-44/65/87 certificate support.
- **Native throughput vs OpenSSL 3.5.9 & Go 1.27.3** (single-source [`bench/crypto/results.json`](../bench/crypto/results.json), pinned core 163 on AMD EPYC Genoa x86-64, 7 interleaved runs, 16/16 SHA-256 output digest parity with OpenSSL and 15/15 with Go):
  - **Faster or equal to both OpenSSL 3.5.9 and Go 1.27.3 on all 16/16 workloads:**
  - **5/5 PQC + 5/5 ECC faster than both:** `mlkem768_encaps` **2.54x** OpenSSL / **4.73x** Go; `mlkem768_decaps` **2.46x** / **3.20x**; `mlkem768_keygen` **1.83x** / **2.40x**; `mldsa65_verify` **3.46x** / **3.83x**; `mldsa65_sign` **1.80x** / **1.40x**; `ed25519_sign` **2.53x** / **1.48x**; `ed25519_verify` **2.40x** / **1.18x**; `x25519` **1.22x** / **1.58x**; `p256_sign` **1.05x** / **1.28x**; `p256_verify` **1.02x** / **1.23x**.
  - **6/6 AEAD & hashes faster or equal:** `aes128gcm_16k` **1.03x** OpenSSL / **2.08x** Go; `aes256gcm_16k` **1.07x** / **2.03x**; `chacha20poly1305_16k` **1.17x** OpenSSL (AVX-512 IFMA); `sha256_64k` **1.01x** OpenSSL / **1.00x** Go; `sha512_64k` **1.07x** / **1.20x**; `sha3_256_16k` **1.26x** / **1.50x** (AVX-512VL Keccak); plus `AES-256-GCM-SIV` (16 KiB) **7,743 MB/s** (**22.6x** OpenSSL 3.5.9), `SLH-DSA-SHA2-128f` **1.89x / 1.67x / 1.85x** (keygen/sign/verify), and `SLH-DSA-SHAKE-128f` **1.38x / 1.22x / 1.26x** OpenSSL 3.5.9.
- **Zero-bloat opt-in Wasm32 parity:** [`tests/crypto/wasm32_crypto_test.aln`](../tests/crypto/wasm32_crypto_test.aln) verifies bit-exact SHA-256 and 20 crypto transcript digests (including arbitrary-IV AES-GCM, BLAKE2b, and legacy SHA-1/HMAC-SHA1 builtins) across native x86-64, `wasm32-web`, and `wasm32-wasi` (Node 24 and Bun 1.3.11) with tree-shaken minimal `.wasm` footprints of **110-141 KB** and zero PQC/X.509/TLS transitive pull-in unless imported.

---

## 6. One-Command Full Strict Verification

```bash
# Run all 8 verification steps (78 checks, 0 skips allowed in strict mode):
VERIFY_CRYPTO_STRICT=1 make verify-crypto
# Expected:
# === verify-crypto: 78 passed, 0 failed, proofs: 28 file(s) / 1380 theorem(s), 0 distinct skip(s) ===
# VERIFY_CRYPTO_OK
```

For the full primitive-by-primitive assurance table, threat model, known gaps (including GC-string key lifetimes vs `SecretBuf` vaults), and external audit checklist, read [`CRYPTO-AUDIT-SCOPE.md`](CRYPTO-AUDIT-SCOPE.md) and [`CRYPTOGRAPHY.md`](CRYPTOGRAPHY.md).
