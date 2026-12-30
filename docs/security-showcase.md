# Alien Security & Built-In Cryptography Showcase

Alien ships a zero-dependency cryptography stack compiled by its own self-hosted compiler across Linux (`x86-64`, `aarch64`), macOS/iOS, Android, Windows, and WebAssembly (`wasm32-web`, `wasm32-wasi`), with no OpenSSL, BoringSSL, libsodium, or C runtime dependency. Every claim below maps directly to a reproducible command in this repository.

> **Honest assurance status:** Alien's built-in cryptography has **not** undergone an independent external third-party audit and is **not** FIPS 140-3 or Common Criteria validated. Everything below is internal, machine-checked assurance designed to make real-world misuse hard and third-party auditing concrete. For full caveats, threat model, and out-of-scope boundaries, see [`crypto-audit-scope.md`](designs/crypto/crypto-audit-scope.md) (v3.1).

---

## 1. Compile-Time Misuse Resistance (`lib/crypto_safe.aln`)

Most real-world cryptographic compromises come from caller misuse (reused nonces, swapped keys across roles, unauthenticated decryption) rather than broken math. [`lib/crypto_safe.aln`](../lib/crypto_safe.aln) eliminates those classes in the type system under `--caps none --strict-types`:

- **Compile-time nonce-reuse prevention (`!AeadStream`):** linear/unique stream state (`!AeadStream`) is consumed on every seal call and returns the next state with a monotonically incremented counter. Passing the same stream state twice is a **compile-time error** (verified by 12 negative compiler-rejection tests in [`tests/crypto/crypto_safe_static_test.aln`](../tests/crypto/crypto_safe_static_test.aln)).
- **Nonce-misuse-resistant AEAD (RFC 8452 `AES-256-GCM-SIV`):** hardware-accelerated
  (`bytes-aes256-gcm-siv-{seal,open}` backed by 16-block ZMM VAES + VPCLMULQDQ Montgomery POLYVAL at **7,743
  MB/s**, **22.6x** OpenSSL 3.5.9 on 16 KiB in a separate pinned measurement) with pure `--caps none`
  fallback, verified against RFC 8452 C.2/C.3 vectors, 840 OpenSSL 3.5.9 differential checks
  (`diff_gcm_siv_openssl.aln`), and two-level CT-taint audits. Even accidental nonce repetition cannot
  recover the authentication key or leak XORed plaintexts.
- **Zero-GC-residue `SecretSlot` key storage:** 4,096 x 128 B non-moving slab (`512 KiB`, `MADV_DONTDUMP` +
  `MADV_WIPEONFORK`) with opaque generation-checked fixnum handles, CAS spinlock, DSE-immune
  `store-rel + fence` wipe, and zero `!ffi`. Integrated into `lib/crypto_safe.aln` (`Aead256SlotKey`,
  `GcmSiv256SlotKey`, `SecretSlot`-backed affine `AeadStream`/`AeadOpenStream` wiped on close/final), live
  TLS 1.3 ([`lib/acr_tls_mods/acr_tls_pqc.aln`](../lib/acr_tls_mods/acr_tls_pqc.aln), [`lib/acr_tls_mods/acr_tls.aln`](../lib/acr_tls_mods/acr_tls.aln)),
  gRPC-TLS ([`lib/acr_tls_mods/acr_grpc_tls.aln`](../lib/acr_tls_mods/acr_grpc_tls.aln)), and QUIC
  ([`lib/acr_tls_mods/acr_quic_crypto.aln`](../lib/acr_tls_mods/acr_quic_crypto.aln)), verified with a live `/proc/self/mem`
  zero-residue test
  ([`tests/crypto/secret_slot_residue_test.aln`](../tests/crypto/secret_slot_residue_test.aln)).
- **Domain-separated nominal keys:** opaque nominal key types prevent passing a signing key where an AEAD key is expected or reusing raw key material across distinct protocols without HKDF domain separation.
- **Live ecosystem adoption:** [`lib/db/backup_enc.aln`](../lib/db/backup_enc.aln) (AlienDB ADBE v1 encrypted backups) imports `lib/crypto_safe.aln` read-only for RFC 8452 `AES-256-GCM-SIV` under `--caps none` and `--target wasm32`.

```bash
# Run functional, GC64K, AArch64 (qemu-aarch64), and compile-time misuse rejection tests:
build/alien-run --lib-dir lib tests/crypto/crypto_safe_test.aln
```

---

## 2. Built-In Constant-Time Checks (`--ct-check` & `--ct-leaf`)

Alien's IR verifier ([`tools/ir_verify/`](../tools/ir_verify/)) includes constant-time checks that library authors and application developers can run on secret-handling functions. They look for secret-dependent branches, memory addresses and divides. They do not measure timing, and [their limits](cryptography.md#3-known-side-channel-gaps-explicitly-tracked--actively-being-closed) are documented:

- **Two-level compiler IR taint (`alien-ir-verify --ct-check`):** analyzes compiler dumps of AIR-L (Level A) and
  post-register-allocation MIR (Level B) on **x86-64 and AArch64** at `-O1` and `-O2`, with field-sensitive
  struct tracking and cross-label GPR and stack-slot equality tracking. The dumps are closely related to the
  shipped code, but not identical to it, and `-Os` is not dumped (`4,232` checks in
  [`tests/crypto/constant_time/ct_taint_test.aln`](../tests/crypto/constant_time/ct_taint_test.aln), including
  hand-written dumps and command-line checks, plus `20` SLH-DSA checks in
  [`tests/crypto/constant_time/slhdsa_ct_taint_test.aln`](../tests/crypto/constant_time/slhdsa_ct_taint_test.aln), zero pinned
  findings). Rejects secret-dependent branches, secret memory addresses, variable-latency divides/shifts,
  secret allocation lengths, and unmodeled opcodes fail-closed.
- **User-facing annotations (`--ct-check-all`):** annotate any function with `;; ct-check: 0s,1s` and run `--ct-check-all` to get actionable violation classes (`secret branch`, `secret address`, etc.) with offending IR/MIR locations and remediation hints. See [`examples/crypto_ct_verified.aln`](../examples/crypto_ct_verified.aln) (57 checks in [`tests/crypto/constant_time/user_ct_ergonomics_test.aln`](../tests/crypto/constant_time/user_ct_ergonomics_test.aln)).
- **Machine-code leaf auditor (`alien-ir-verify --ct-leaf`):** decodes the machine code of named
  hand-emitted crypto leaves (x86-64 VAES/VPCLMULQDQ/AVX-512/AVX-512 IFMA/AVX2/BMI2/ADX/SHA-NI and AArch64
  AESE/AESD/PMULL/NEON/SHA-1/SHA-2/SHA-3) from `-g` ELF executables and objects or from raw hex bytes, checking
  modeled opcodes, public addresses/branches, declared exceptions, and vector-register/stack-frame zeroization at `ret`
  (`1,416` suite checks in [`tests/crypto/constant_time/ct_leaf_audit_test.aln`](../tests/crypto/constant_time/ct_leaf_audit_test.aln):
  `1,077` ELF/object/negative + `1` JIT fuel + `338` synthetic `--ct-leaf-hex`, plus `123/123` leaf-audit
  unit tests in `alien-ir-verify --selftest`).
  - AEAD opens pinned by a reviewed SHA-256 must have exactly one accept/reject branch: the AArch64 GCM and
    ChaCha20-Poly1305 leaves, and the x86-64 short-message GCM (`_fast_`) and GCM-SIV leaves.
  - The other x86-64 GCM and ChaCha20-Poly1305 opens are decided by shape. Their limit of one such branch is an
    upper bound, not an exact budget, and the audit checks the instructions around the branch, not that it tests the tag.
  - The AVX2 NTT and NTT-domain product leaves branch on input range tests, four and two of them.

```bash
# Verify annotated user functions on x86-64 and AArch64 (no QEMU needed for static MIR audit):
build/alien-ir-verify --file examples/crypto_ct_verified.aln --ct-check-all
build/alien-ir-verify --arch aarch64 --file examples/crypto_ct_verified.aln --ct-check-all

# Inspect an intentional secret-branch violation diagnostic:
build/alien-ir-verify --file examples/crypto_ct_verified.aln --ct-check insecure-early-exit-eq:0s,1s
```

---

## 3. Zero-Drift Lean 4.36.0 Extraction Proofs

Across [`bench/verify/crypto/`](../bench/verify/crypto/), `AlienPrelude.lean` + `AlienTypedPrelude.lean` + **34** crypto Lean 4.36.0 files (**36** files / **1,732** public theorems total, including **1,286** crypto public theorems) prove **0 sorry**, **0 axiom**, **0 opaque**, **0 native_decide**, **0 macro**, `-DwarningAsError=true`, and 100% `#print axioms` auditing (`Init`/`Std` only, zero Mathlib):

- **15 extraction proof modules over 14 extractions (603 public theorems + 86 generated `AlienNative` typed-to-`AVal` bridge theorems across 11 of the 12 `--typed` extracted modules):** `Field25519` (72 theorems), `Scalar25519` (23), `MlKemNtt` (57), `MlDsaNtt` (92),
  `P256` (70 incl. SafeGCD `divsteps_26_invariants`), `AesCt` (67), `Poly1305` (37), `ChaChaGhash` (55),
  `TlsQuicKeySchedule` (33), `TlsQuicHelpers` (13), `QuicKeyUpdate` (4: RFC 9001 s6.2 `sku-can-initiate-phase-ok`), `TlsSansIo` (32: RFC 8446 HRR/mTLS/record/suite guards + QUIC RFC 9001
  `bswap32` involution/injectivity), `Noise` (28: Noise rev 34 64-bit `inc_nonce_pair`
  monotonicity/exhaustion, `bswap32` involution and 64-bit AESGCM word-pair injectivity, XX/IK/NK wire
  overheads), `SlhDsa` (11: FIPS 205 exact Table 2 parameter sets, ADRS tags, Section 10.2.2
  pre-hash guards, split-64 `TreeIdx` div/mod + `AlienNative` bridges, `bswap32_fx`, message ceilings,
  and CT 4-lane bit-packers; 11/11 live-mutant-bound), and `Asn1Der` (9: live `lib/asn1.aln` DER
  INTEGER canonical uniqueness & BIT STRING pad checks; 3/3 roots live-mutant-bound).
- **Zero silent drift:** `make verify-crypto-lean` runs all 36 proof files (34 crypto files + 2 shared preludes) in parallel (`sh/run-parallel`), runs **11/11** live extraction drift checks (`check-*-extraction.aln --check`), runs **10/10** negative tamper checks confirming that hand-editing a single literal in an extracted Lean bridge fails the gate, and kills **206/206** live semantic mutants across all 14 outputs.

```bash
# Run all 36 Lean 4.36.0 proof files (34 crypto + 2 preludes) in parallel + drift checks + tamper rejections + 206/206 live mutants:
VERIFY_JOBS=16 make verify-crypto-lean
```

---

## 4. Capability-Isolated Parsers, CVE Fuzzing & Static Footgun Linting

- **Static zero-capability isolation (`--caps none`):** **39** pure cryptographic and parser modules (ASN.1/DER, X.509/CRL, PEM, JWT/JWKS, AEAD, ECC, ML-KEM, ML-DSA, SLH-DSA, Noise rev 34, `noise_pq`, `crypto_safe`, `crypto_stream`, `crypto_xeddsa`, `crypto_blake3`) compile under `--caps none --strict-types` -- the compiler statically rejects any filesystem, network, process, or FFI call inside them. Zero crypto symbols appear in a hello-world ELF (`HELLO_WORLD_CRYPTO_SYMS=0`).
- **Hostile-input CVE-class red-team suite:** [`tests/crypto/adversarial_cve_suite.aln`](../tests/crypto/adversarial_cve_suite.aln) runs **444** targeted CVE-class checks (DER/X.509/PEM/JWKS/TLS/QUIC parser abuse, algorithm confusion, IP-literal hostname rejection, negative timestamp fail-closed checks, Bleichenbacher padding, low-order points) plus **3,600** deterministic fuzz mutations (1,600 asserted + 2,000 crash-only) across `-O1`, `-O2`, and 64 KiB GC stress.
- **Repo-wide static crypto footgun linter:** [`tests/crypto/crypto_footgun_audit.aln`](../tests/crypto/crypto_footgun_audit.aln) scans the repository (**18** rules, **301** v2 self-test cases) for non-CT equality on auth tags/secrets, weak/legacy algorithms, clock-seeded RNG, `alg=none` bypasses, and unpinned TLS, while enforcing the 39-module `--caps none` invariant and Web Live binary-size budget (`62,920 <= 819,200 B`).

```bash
# Run the repo-wide static crypto footgun audit + 39-module --caps none check:
build/alien-run --lib-dir lib tests/crypto/crypto_footgun_audit.aln --caps
```

---

## 5. Post-Quantum by Default at Native Speed (+ Compact Wasm32)

- **Complete NIST post-quantum triad:** FIPS 203 ML-KEM (`lib/crypto_mlkem*.aln`), FIPS 204 ML-DSA (`lib/crypto_mldsa*.aln`), and FIPS 205 SLH-DSA (`lib/secret_mods/crypto_slhdsa*.aln`, all 12 SHA2/SHAKE parameter sets, Pure + Pre-Hash `HashSLH-DSA`, 344/344 bit-exact OpenSSL 3.5.9 differential checks). TLS 1.3 and QUIC negotiate `X25519MLKEM768` (`0x11EC`) by default with ML-DSA-44/65/87 certificate support.
- **Native throughput vs OpenSSL 3.5.9 & Go 1.27.3** (single-source [`bench/crypto/results.json`](../bench/crypto/results.json) & [`bench/crypto/tls_results.json`](../bench/crypto/tls_results.json), plus separate pinned measurements noted below):
  - **Core suite without the [withdrawn](../bench/crypto/README.md#baseline-measurements) comparisons (pinned core 91, 11 interleaved rounds): faster than OpenSSL 3.5.9 on 10/11
    (`1.04x-3.50x`) and faster than Go 1.27.3 on 10/11 (`1.18x-3.97x`), with SHA-NI hardware-floor parity on
    SHA-256 (`1,449` vs `1,451` OpenSSL / `1,448 MB/s` Go, `1.00x`):** PQC (`2.47x-3.50x` OpenSSL on 3/3,
    `1.38x-3.97x` Go on 4/4; the ML-DSA-65 verification ratios are for a key that is kept; when the key arrives as bytes the advantage is smaller), ECC (`2.02x-2.07x` OpenSSL on 2/2, `1.18x-1.37x` Go on 2/2), and AEAD & hashes (`1.04x-1.33x`
    OpenSSL on 5/6 and `1.19x-3.67x` Go on 4/5, plus SHA-256 parity at the `sha256rnds2` dependency-chain
    floor).
  - **11/11 = 100% TLS 1.3 SansIO, QUIC 1-RTT & Noise AESGCM workloads faster than OpenSSL 3.5.9
    (`1.05x-2.32x`, pinned core 91, 11 interleaved rounds,
    setup/certgen/handshake-for-record-rows/warmup/teardown outside timing on both arms, OpenSSL swapping
    two plaintext buffer pointers instead of copying the plaintext and Alien feeding `sansio-open-app` plaintext
    directly into the next iteration; handshake rows pair Alien's production SansIO client against a minimal
    bench responder doing full server crypto, cookie-only stateless HMAC-SHA256 HRR verification + CH1-hash
    reconstruction, strict RFC 8446 mTLS Certificate/CertificateVerify validation with empty per-entry
    extensions, and CT Finished HMAC, without generic ClientHello suite/group negotiation, vs OpenSSL full
    `libssl`):** 1-RTT X25519 (`4,861 ops/s`, `2.06x`), PQ `X25519MLKEM768` (`2,541 ops/s`, `1.63x`),
    HRR+cookie (`4,444 ops/s`, `2.02x`), mTLS PQ (`2,086 ops/s`, `1.81x`), 1200B/16KiB TLS 1.3 records
    across AES-128-GCM, AES-256-GCM, and ChaCha20-Poly1305 (`1.34x-2.32x`, verified by cross-arm plaintext
    SHA-256 equality and **7/7** live OpenSSL 3.5.9 `libssl` interop cases), QUIC 1-RTT 1200 B with cached
    AES-128-ECB HP (`2,876 MB/s`, `1.12x`), QUIC 1-RTT 16 KiB (`8,288 MB/s`, `1.11x`), and
    `Noise_XX_25519_AESGCM_SHA256` 10 MiB (`7,315 MB/s`, `1.05x`). The four handshake ratios compare different amounts of work, because OpenSSL runs its full server and Alien a minimal one; a client-only measurement follows. In the TLS record rows OpenSSL copied each record twice in its transport and Alien not at all, which favors Alien; the corrected runner copies once on both sides.
  - **3/3 compared protocol workloads faster than our own portable C ([`bench/crypto_proto`](../bench/crypto_proto), 4 distinct quiet cores `163,19,161,165`, 11 interleaved rounds, 6/6 SHA-256 digests matched across all arms):** `Noise` XX ChaChaPoly (`1.10x` 1k HS vs our own portable C) and Argon2id 64 MiB (`1.52x` `p=1` / `1.39x` `p=4` vs our own portable C). The comparisons with C for the 10 MiB Noise and `age` rows were withdrawn because the C side was our own portable code without hand-written vector instructions, not a library; a corrected measurement follows.
  - **Separate pinned head-to-head measurements (outside `results.json` and `tls_results.json`):** `AES-256-GCM-SIV` **7,743 MB/s** (**22.6x** OpenSSL 3.5.9) and `SLH-DSA` (`1.22x-1.89x` OpenSSL 3.5.9).
- **Zero-bloat opt-in Wasm32 parity:**
  [`tests/crypto/wasm32_crypto_test.aln`](../tests/crypto/wasm32_crypto_test.aln) verifies bit-exact SHA-256
  and **26** crypto transcript digests (including OpenSSL-pinned `noise-aesgcm` with 32-bit carry,
  arbitrary-IV AES-GCM, BLAKE2b, legacy SHA-1/HMAC-SHA1, streaming CBC/EtM, Signal XEdDSA, BLAKE3 with
  bounded chunked XOF reads and 32-bit carry seek, SLH-DSA-SHA2-128s, Argon2id/Argon2i with PHC,
  Bech32/Bech32m, and X.509 CRL) across native x86-64, `wasm32-web`, and `wasm32-wasi`
  (Node & Bun) with minimal `.wasm` name-section shaking and enforced default-build budgets
  (`crypto_sha256` `25,263`/`25,497 B` vs `114,688 B` budget, `field25519` `74,741`/`74,990 B` vs
  `153,600 B` budget, HS256-only `webauth_hs256` `202,020`/`202,271 B` vs `245,760 B` budget with zero
  PQC/Argon2/Bech32/Ed25519/SHA-512/ECC symbols, and `full_crypto_driver` `1,398,858`/`1,399,189 B` vs
  `1,572,864 B` budget for `wasm32-web`/`wasm32-wasi`).

---

## 6. One-Command Full Strict Verification

```bash
# Run all 8 verification steps (0 skips allowed in strict mode):
VERIFY_CRYPTO_STRICT=1 VERIFY_JOBS=16 make verify-crypto
# Verifies 36 Lean 4.36.0 files / 1,732 public theorems (1,286 crypto public), 11 OpenSSL/reference diff drivers, 4,232 CT-taint + 1,416 CT-leaf checks,
# 7/7 live OpenSSL 3.5.9 libssl interop cases, Wasm32 parity (26 pins), and 39 pure --caps none modules (0 skips).
```

For the full primitive-by-primitive assurance table, threat model, known gaps (including GC-string key lifetimes vs `SecretBuf` vaults), and external audit checklist, read [`crypto-audit-scope.md`](designs/crypto/crypto-audit-scope.md) and [`cryptography.md`](cryptography.md).
