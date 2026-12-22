<p><img src="../../assets/alien-logo.svg" alt="Alien logo" width="44"></p>

# Alien SLH-DSA: Pure Zero-Dependency FIPS 205 Stateless Hash-Based Signatures (Design)

- **Status:** approved (unanimous 3-way adversarial design review: Claude Opus 5.5 + Gemini 4 Neon + GPT-6.1 Sol, 0C/0H/0M across all reviewers; see [`docs/design-review.md`](../../design-review.md)).
- **Scope:** [`lib/crypto_slhdsa_hash.aln`](../../../lib/crypto_slhdsa_hash.aln), [`lib/crypto_slhdsa_internal.aln`](../../../lib/crypto_slhdsa_internal.aln), [`lib/crypto_slhdsa.aln`](../../../lib/crypto_slhdsa.aln), narrowly scoped Wave 1 CT fix in [`lib/crypto.aln`](../../../lib/crypto.aln) (`xor-const-loop` and `bytes-xor-loop` pad/XOR byte construction), opt-in Wave 3 [`lib/crypto_slhdsa_secret.aln`](../../../lib/crypto_slhdsa_secret.aln), [`tests/crypto/slhdsa_test.aln`](../../../tests/crypto/slhdsa_test.aln), [`tests/crypto/diff_slhdsa_openssl.aln`](../../../tests/crypto/diff_slhdsa_openssl.aln), [`bench/crypto/`](../../../bench/crypto/) additions (`run.aln`, `alien_arm.aln`, `baseline_openssl.c`, `baseline_go.go`), and [`bench/verify/crypto/SlhDsaProofs.lean`](../../../bench/verify/crypto/SlhDsaProofs.lean).
- **Reuses:** [`lib/crypto_sha3.aln`](../../../lib/crypto_sha3.aln) (`shake128`, `shake256`, `sha3-256`, `sha3-384`, `sha3-512`, `shake-x4` for public `F4`/`H4`/`T_l4` paths, `x4-out`), [`lib/ct.aln`](../../../lib/ct.aln) (`ct-eq`), [`lib/result.aln`](../../../lib/result.aln) (`Result`, `Ok`, `Err`), and existing zero-dependency runtime builtins (`sha256`, `hmac-sha256`, `bytes-sha384`, `bytes-sha512`, `bytes-keccak-sponge`, `bytes-keccak-xof4x` called directly with nested binary `cat` on secret `PRF4` paths) read-only in Wave 1; [`lib/crypto.aln`](../../../lib/crypto.aln) (`hmac-sha512`) with a narrowly scoped Wave 1 CT fix replacing `bytes-byte` + `bytes-concat` in both `xor-const-loop` and `bytes-xor-loop` with CT-summarized `strbuf-new` + `strbuf-push-byte!` + `strbuf-to-str`. Wave 3 opt-in wrappers additionally reuse [`lib/crypto_secret.aln`](../../../lib/crypto_secret.aln) (`csprng-bytes`, `SecretBuf`), [`lib/crypto_safe.aln`](../../../lib/crypto_safe.aln), and [`lib/x509_pqc.aln`](../../../lib/x509_pqc.aln).
- **Compiler / AIR impact:** zero compiler, AIR, or runtime changes in Wave 1. Wave 2 includes an optional, narrow SHA-2 midstate runtime helper gated on profiling against OpenSSL 3.5.9 (Section 3.3). Wave 3 adds audited CT-taint summaries in [`tools/ir_verify/xa_irv_ct_air.aln`](../../../tools/ir_verify/xa_irv_ct_air.aln) if any `u8-vec` / `bytes-from-tvec` / `strbuf-push-str` helper is used on a CT-checked path (Section 4.2).

## Contents

1. [Goals, Threat Model and Non-Goals](#1-goals-threat-model-and-non-goals)
2. [Parameter Sets, Byte Layouts and Public API / ABI](#2-parameter-sets-byte-layouts-and-public-api--abi)
3. [Architecture and Performance Plan](#3-architecture-and-performance-plan)
4. [Security, Constant-Time and Formal Assurance Plan](#4-security-constant-time-and-formal-assurance-plan)
5. [Verification, Interoperability and Benchmark Plan](#5-verification-interoperability-and-benchmark-plan)
6. [Phased Wave Delivery Plan](#6-phased-wave-delivery-plan)

---

## 1. Goals, Threat Model and Non-Goals

### 1.1 Goals

- **Complete the NIST Post-Quantum Triad:** Alien already ships pure zero-dependency FIPS 203 ML-KEM ([`lib/crypto_mlkem.aln`](../../../lib/crypto_mlkem.aln)) and FIPS 204 ML-DSA ([`lib/crypto_mldsa.aln`](../../../lib/crypto_mldsa.aln)). Adding FIPS 205 SLH-DSA (Stateless Hash-Based Digital Signatures / SPHINCS+) completes all three standardized NIST post-quantum algorithms under one uniform `--caps none --strict-types` architecture.
- **Conservative Hash-Based Hedge:** Unlike lattice schemes (ML-KEM, ML-DSA), SLH-DSA security reduces solely to standard symmetric hash-function properties (preimage resistance, second-preimage resistance, and pseudorandomness of SHA-2 or SHAKE256), with zero algebraic or structured-lattice assumptions. This makes SLH-DSA the ideal conservative backup for long-lived trust anchors: AlienOS signed boot packages (`AOSU1`/`AOSV1`), offline CA root certificates, and software release signing, where verification is fast and signature size (`7.67 KiB` to `48.7 KiB`) is amortized over infrequent root or release signatures.
- **Full FIPS 205 Coverage:** Support all 12 standardized FIPS 205 parameter sets (`SLH-DSA-SHA2-{128,192,256}{s,f}` and `SLH-DSA-SHAKE-{128,192,256}{s,f}`), both Pure `SLH-DSA` (Section 10.2.1 with `0..255`-byte context strings) and Pre-Hash `HashSLH-DSA` (Section 10.2.2 with enforced `>= 8n`-bit pre-hash security strength), deterministic and hedged (`addrnd`) signing, and explicit `3n`-byte seed keygen for NIST ACVP KAT determinism.
- **Strict Zero-Bloat and Modularity:**
  - The core library compiles under `--caps none --strict-types` (statically zero `!io`, `!fs-ro`, `!fs`, `!net`, `!exec`, `!ffi`, `!actors`, `!try`).
  - Purely opt-in: `0 B` added to binaries that do not import `crypto_slhdsa`, plus an explicit import-size budget check for binaries that do import `crypto_slhdsa` (Section 5.3).
  - Complies strictly with the repository File & Function Size Policy (`lib/**/*.aln <= 2,000 LOC`, every function `<= 150 LOC`, target `<= 80-100 LOC`).
  - Split cleanly into an acyclic three-module pure core (`crypto_slhdsa_hash` <- `crypto_slhdsa_internal` <- `crypto_slhdsa`):
    - `lib/crypto_slhdsa_hash.aln` (~450 LOC): pure parameter table, 32-byte `ADRS` and 22-byte `ADRS^c` codecs, overflow-free split-64 `TreeIdx` arithmetic, MSB-first `base_2b`, `H_msg` / `PRF` / `PRF_msg` / `F` / `H` / `T_l` instantiations for SHAKE and SHA2 (Cat 1 and Cat 3/5), `MGF1-SHA-256` / `MGF1-SHA-512`, and 4-way batched SHAKE helpers (reusing `crypto/hmac-sha512` from [`lib/crypto.aln`](../../../lib/crypto.aln) after the Wave 1 CT fix to `xor-const-loop` and `bytes-xor-loop`).
    - `lib/crypto_slhdsa_internal.aln` (~550 LOC, internal/ACVP core): imports `crypto_slhdsa_hash` (plus `ct`, `result`); implements WOTS+, iterative TreeHash XMSS, Hypertree, FORS, and constant-time root comparison via [`lib/ct.aln`](../../../lib/ct.aln) (`ct/ct-eq`), and exports raw-byte FIPS 205 Section 9 core entrypoints (`slh-keygen-internal`, `slh-sign-internal`, `slh-verify-internal`), unwrapped expanded-key kernels (`slh-sign-core-expanded`, `slh-verify-core-expanded`), and ACVP-only `slh-hash-sign-internal-allow-weak` / `slh-hash-verify-internal-allow-weak` taking raw `str` arguments (never `SlhSigningKey`/`SlhVerifyKey`). [`tests/crypto/crypto_footgun_audit.aln`](../../../tests/crypto/crypto_footgun_audit.aln) restricts [`lib/`](../../../lib/) imports of `crypto_slhdsa_internal` exclusively to `lib/crypto_slhdsa.aln`.
    - `lib/crypto_slhdsa.aln` (~350 LOC, public API): imports `crypto_slhdsa_hash` and `crypto_slhdsa_internal`; owns opaque `SlhSigningKey`, `SlhVerifyKey`, and `SlhKeyPair` with constructors and secret accessors strictly UNEXPORTED; enforces Pure (`0x00`) / Pre-Hash (`0x01`) framing, `>= 8n`-bit pre-hash strength, `SLHDSA-MAX-MSG-BYTES` / `SLHDSA-MAX-HASH-MSG-BYTES`, and safe-by-default `PK.root` validation.
- **Competitive Native Performance (`#1` vs OpenSSL 3.5.9 Target on Benchmarked Sets):** Leverage Alien's existing 4-lane AVX2 `bytes-keccak-xof4x` builtin to batch 4 independent WOTS+ chains, FORS leaves, and Merkle hashes in parallel on SHAKE parameter sets, and pre-padded `PK.seed` blocks (plus a Wave 2 midstate gate) on SHA2 parameter sets, benchmarked across Category 1 (`128f`, `128s`) and Category 5 (`256f`) sets for both SHA2 and SHAKE (Section 5.4).

### 1.2 Threat Model

- **Hostile untrusted inputs and explicit message-size caps:** An active attacker may supply arbitrary malformed public keys, private keys, signatures, context strings, or messages. Every public entrypoint validates lengths, parameter tags, `|ctx| <= 255`, pre-hash strength, and explicit message-size ceilings before performing any concatenation or hash loop:
  - `SLHDSA-MAX-MSG-BYTES = 67,100,000` B for public Pure `M`.
  - `SLHDSA-MAX-MPRIME-BYTES = 67,100,257` B (`SLHDSA-MAX-MSG-BYTES + 257`) for internal `M'` (`0x00 || toByte(|ctx|, 1) || ctx || M` with `|ctx| <= 255`), leaving `8,607` B headroom below Alien's `67,108,864`-byte string concatenation cap in [`src/xa_air_rt_core.aln`](../../../src/xa_air_rt_core.aln) for `R || PK.seed || PK.root` (`<= 96` B) plus the 128-byte HMAC-SHA-512 ipad.
  - `SLHDSA-MAX-HASH-MSG-BYTES = 67,108,000` B for Pre-Hash mode (where `PH(M)` hashes `M` once and `M'` is at most `332` B).
  - All validation failures fail closed via `Err` or `false` with zero panics and zero OOB reads.
- **Explicit memory-complexity separation:**
  - **TreeHash scratch stack:** strictly bounded `O(h' + a)` (`<= 15` nodes, at most `480` bytes of node hash payload plus bounded stack/container metadata; actual scratch allocation measured in Wave 1).
  - **Signature output:** `O(|SIG|)` (`7,856` B to `49,856` B in one pre-sized `!strbuf`).
  - **One-shot message framing temporaries:** `O(|M|)` (in Pure mode, one-shot hash builtins require building `M' = prefix || M` and `R || PK.seed || PK.root || M'`, i.e., two `O(|M|)` allocations; in Pre-Hash mode, `PH(M)` hashes `M` once and `M'` is at most `332` B). Callers signing multi-megabyte release images should prefer `HashSLH-DSA` or stay below `SLHDSA-MAX-MSG-BYTES`.
  - **Environmental OOM:** host out-of-memory conditions are outside the pure API's `Result` boundary.
- **Local timing and cache side channels (native x86-64 and AArch64 only):** On native x86-64 and AArch64 targets, an attacker observing signing execution must learn nothing about `SK.seed`, `SK.prf`, `addrnd`, or unreleased WOTS+/FORS private leaves beyond values recoverable from the released signature `SIG` (Section 4.1). Matching [`docs/designs/crypto/crypto-audit-scope.md`](crypto-audit-scope.md) Section 5 and Section 8, `wasm32` has no MIR CT-taint analysis and no constant-time guarantee is claimed for `wasm32`.
- **Memory disclosure and process-boundary scope:** Matching [`docs/designs/crypto/crypto-audit-scope.md`](crypto-audit-scope.md) Section 8, pure `--caps none` keys hide secret bytes behind closures so printing/logging cannot expose them, while Wave 3 `lib/crypto_slhdsa_secret.aln` stores `SK.seed || SK.prf` in non-moving, wipeable `SecretBuf` mappings (`MADV_DONTDUMP`, `MADV_WIPEONFORK`, best-effort `mlock(2)`, fence-backed `ffi-zeroize!`). Intermediate GC `str` values produced during pure hashing are dropped rather than wiped; this boundary is documented explicitly and never overstated.

### 1.3 Non-Goals

- **No FIPS 140-3 or Common Criteria validation claim:** Like the rest of Alien's cryptography stack, SLH-DSA is internally assured (OpenSSL 3.5.9 differential testing, official NIST ACVP FIPS 205 KATs, CT-taint, Lean 4 proofs) and is not externally audited or FIPS-validated.
- **No stateful hash-based schemes (LMS / HSS / XMSS-MT):** Only stateless FIPS 205 SLH-DSA is in scope; stateful signing carries catastrophic state-reuse hazards.
- **No non-standard or pre-FIPS SPHINCS+ variants:** Haraka, SHA-256-simple/robust Round 3 tweakables, and custom Winternitz parameters (`lg_w != 4`) are out of scope.
- **No TLS 1.3 handshake leaf-certificate signing in v1:** SLH-DSA signatures (`7.67 KiB` to `48.7 KiB`) and slow `s`-variant signing are poorly matched to interactive TLS handshakes compared to ML-DSA. X.509 SPKI/PKCS#8 codecs land in Wave 3 for root/code-signing certificates; TLS handshake integration is deferred unless explicitly requested.

---

## 2. Parameter Sets, Byte Layouts and Public API / ABI

### 2.1 All 12 Standardized FIPS 205 Parameter Sets

Every standardized FIPS 205 parameter set fixes the Winternitz parameter `lg_w = 4` (`w = 16`), giving `len_1 = 2*n`, `len_2 = floor(log2(len_1 * 15) / 4) + 1 = 3` (since `32*15 = 480`, `48*15 = 720`, and `64*15 = 960` all lie in `[256, 4096)`), and `len = len_1 + 3`. Message digest length is `m = ceil(k*a / 8) + ceil((h - h') / 8) + ceil(h' / 8)`. Public key size is `2*n`, secret key size is `4*n`, and signature size is `(1 + k*(1 + a) + h + d*len)*n`.

All 12 sets below match FIPS 205 Table 2 and were cross-verified byte-for-byte against live OpenSSL 3.5.9 on this host (labeled with their `ParamSet` ADT constructors from Section 2.4):

- **`SLH-DSA-SHA2-128s` (`SlhSha2_128s`, OID `"2.16.840.1.101.3.4.3.20"`) and `SLH-DSA-SHAKE-128s` (`SlhShake_128s`, OID `"2.16.840.1.101.3.4.3.26"`):**
  - **Security category:** 1 (128-bit)
  - **Parameters:** `n = 16`, `h = 63`, `d = 7`, `h' = 9`, `a = 12`, `k = 14`, `lg_w = 4`, `len = 35` (`32 + 3`), `m = 30` (`21 + 7 + 2`)
  - **Sizes:** `PK = 32 B`, `SK = 64 B`, `SIG = 7,856 B` (`7.67 KiB`)
- **`SLH-DSA-SHA2-128f` (`SlhSha2_128f`, OID `"2.16.840.1.101.3.4.3.21"`) and `SLH-DSA-SHAKE-128f` (`SlhShake_128f`, OID `"2.16.840.1.101.3.4.3.27"`):**
  - **Security category:** 1 (128-bit)
  - **Parameters:** `n = 16`, `h = 66`, `d = 22`, `h' = 3`, `a = 6`, `k = 33`, `lg_w = 4`, `len = 35` (`32 + 3`), `m = 34` (`25 + 8 + 1`)
  - **Sizes:** `PK = 32 B`, `SK = 64 B`, `SIG = 17,088 B` (`16.7 KiB`)
- **`SLH-DSA-SHA2-192s` (`SlhSha2_192s`, OID `"2.16.840.1.101.3.4.3.22"`) and `SLH-DSA-SHAKE-192s` (`SlhShake_192s`, OID `"2.16.840.1.101.3.4.3.28"`):**
  - **Security category:** 3 (192-bit)
  - **Parameters:** `n = 24`, `h = 63`, `d = 7`, `h' = 9`, `a = 14`, `k = 17`, `lg_w = 4`, `len = 51` (`48 + 3`), `m = 39` (`30 + 7 + 2`)
  - **Sizes:** `PK = 48 B`, `SK = 96 B`, `SIG = 16,224 B` (`15.8 KiB`)
- **`SLH-DSA-SHA2-192f` (`SlhSha2_192f`, OID `"2.16.840.1.101.3.4.3.23"`) and `SLH-DSA-SHAKE-192f` (`SlhShake_192f`, OID `"2.16.840.1.101.3.4.3.29"`):**
  - **Security category:** 3 (192-bit)
  - **Parameters:** `n = 24`, `h = 66`, `d = 22`, `h' = 3`, `a = 8`, `k = 33`, `lg_w = 4`, `len = 51` (`48 + 3`), `m = 42` (`33 + 8 + 1`)
  - **Sizes:** `PK = 48 B`, `SK = 96 B`, `SIG = 35,664 B` (`34.8 KiB`)
- **`SLH-DSA-SHA2-256s` (`SlhSha2_256s`, OID `"2.16.840.1.101.3.4.3.24"`) and `SLH-DSA-SHAKE-256s` (`SlhShake_256s`, OID `"2.16.840.1.101.3.4.3.30"`):**
  - **Security category:** 5 (256-bit)
  - **Parameters:** `n = 32`, `h = 64`, `d = 8`, `h' = 8`, `a = 14`, `k = 22`, `lg_w = 4`, `len = 67` (`64 + 3`), `m = 47` (`39 + 7 + 1`)
  - **Sizes:** `PK = 64 B`, `SK = 128 B`, `SIG = 29,792 B` (`29.1 KiB`)
- **`SLH-DSA-SHA2-256f` (`SlhSha2_256f`, OID `"2.16.840.1.101.3.4.3.25"`) and `SLH-DSA-SHAKE-256f` (`SlhShake_256f`, OID `"2.16.840.1.101.3.4.3.31"`):**
  - **Security category:** 5 (256-bit)
  - **Parameters:** `n = 32`, `h = 68`, `d = 17`, `h' = 4`, `a = 9`, `k = 35`, `lg_w = 4`, `len = 67` (`64 + 3`), `m = 49` (`40 + 8 + 1`)
  - **Sizes:** `PK = 64 B`, `SK = 128 B`, `SIG = 49,856 B` (`48.7 KiB`)

### 2.2 Exact Byte Layouts (FIPS 205 Sections 9 and 10)

- **Seed input to `slhdsa-keygen-from-seed` (`3*n` B):** `SK.seed (n B) || SK.prf (n B) || PK.seed (n B)` (matches FIPS 205 Algorithm 18 `slh_keygen_internal`).
- **Public Key `PK` (`2*n` B):** `PK.seed (n B) || PK.root (n B)`.
- **Secret Key `SK` (`4*n` B):** `SK.seed (n B) || SK.prf (n B) || PK.seed (n B) || PK.root (n B)`.
  - **Safe-by-default key validation:** `slhdsa-expand-sk` validates exact length `4*n`, recomputes `PK.root = xmss_node(SK.seed, 0, h', PK.seed, ADRS(layer = d - 1))`, and compares it against `SK[3n..4n)` with `ct/ct-eq`, rejecting corrupted or mismatched-root keys imported from untrusted storage. Raw-`str` one-shot signing entrypoints (`slhdsa-sign`, `slhdsa-sign-deterministic`, `slhdsa-hash-sign`, `slhdsa-hash-sign-deterministic`) are likewise **safe-by-default**: they validate `PK.root` via `slhdsa-expand-sk` before calling `slhdsa-sign-expanded*`, preventing cross-parameter-set WOTS+/FORS key reuse on mismatched or corrupted raw keys. Because this adds one `h'`-height XMSS tree evaluation per one-shot raw call, high-throughput and benchmark callers should import once with `slhdsa-expand-sk` and reuse `slhdsa-sign-expanded*` (or opt into `slhdsa-expand-sk-unchecked` when loading pre-authenticated local keys, which checks only exact length `4*n`).
- **Signature `SIG` (`sig_bytes` B):**
  - `R` (`n` B): randomizer produced by `PRF_msg(SK.prf, opt_rand, M')`.
  - `SIG_FORS` (`k * (1 + a) * n` B): `k` sequential records, each containing the revealed FORS secret value (`n` B) followed by its `a`-node authentication path (`a * n` B, bottom-up from height `0` to `a - 1`).
  - `SIG_HT` (`(h + d * len) * n` B): `d` sequential XMSS signatures for layers `0` through `d - 1`, each containing a WOTS+ signature (`len * n` B) followed by its `h'`-node XMSS authentication path (`h' * n` B, bottom-up from height `0` to `h' - 1`).

### 2.3 Pure `SLH-DSA` vs Pre-Hash `HashSLH-DSA` and Signing Modes

- **Pure `SLH-DSA` (FIPS 205 Section 10.2.1, Algorithms 22 and 24):**
  - Domain-separated message: `M' = 0x00 || toByte(|ctx|, 1) || ctx || M`, failing closed when `|ctx| > 255` or `|M| > SLHDSA-MAX-MSG-BYTES` (`67,100,000` B).
- **Pre-Hash `HashSLH-DSA` (FIPS 205 Section 10.2.2, Algorithms 23 and 25):**
  - Domain-separated message: `M' = 0x01 || toByte(|ctx|, 1) || ctx || OID_DER || PH(M)`, failing closed when `|ctx| > 255` or `|M| > SLHDSA-MAX-HASH-MSG-BYTES` (`67,108,000` B).
  - **Enforced pre-hash security strength (FIPS 205 Section 10.2.2):** The default `slhdsa-hash-*` API enforces that `PH` provides at least `8*n` bits of collision and second-preimage resistance, returning `Err` (sign) or `false` (verify) on weak pairings:
    - **Category 1 (`128s`, `128f`, `8n = 128` bits):** all 8 `PreHash` variants allowed (`PhSha256`, `PhSha384`, `PhSha512`, `PhSha3_256`, `PhSha3_384`, `PhSha3_512`, `PhShake128_256`, `PhShake256_512`).
    - **Category 3 (`192s`, `192f`, `8n = 192` bits):** only `>= 192`-bit collision-strength variants allowed (`PhSha384`, `PhSha512`, `PhSha3_384`, `PhSha3_512`, `PhShake256_512`); `PhSha256`, `PhSha3_256`, and `PhShake128_256` are rejected.
    - **Category 5 (`256s`, `256f`, `8n = 256` bits):** only `>= 256`-bit collision-strength variants allowed (`PhSha512`, `PhSha3_512`, `PhShake256_512`); all 128-bit and 192-bit pre-hashes are rejected.
  - `OID_DER` is the complete DER-encoded `OBJECT IDENTIFIER` TLV (tag `0x06`, length byte, content octets) selected strictly from the closed `PreHash` ADT below, so callers cannot inject arbitrary OID bytes or confuse pure (`0x00`) and pre-hash (`0x01`) domains:
    - `PhSha256` (`SHA-256`, OID `"2.16.840.1.101.3.4.2.1"`, 32 B digest, 128-bit collision strength)
    - `PhSha384` (`SHA-384`, OID `"2.16.840.1.101.3.4.2.2"`, 48 B digest, 192-bit collision strength)
    - `PhSha512` (`SHA-512`, OID `"2.16.840.1.101.3.4.2.3"`, 64 B digest, 256-bit collision strength)
    - `PhSha3_256` (`SHA3-256`, OID `"2.16.840.1.101.3.4.2.8"`, 32 B digest, 128-bit collision strength)
    - `PhSha3_384` (`SHA3-384`, OID `"2.16.840.1.101.3.4.2.9"`, 48 B digest, 192-bit collision strength)
    - `PhSha3_512` (`SHA3-512`, OID `"2.16.840.1.101.3.4.2.10"`, 64 B digest, 256-bit collision strength)
    - `PhShake128_256` (`SHAKE128(M, 256)`, OID `"2.16.840.1.101.3.4.2.11"`, 32 B digest, 128-bit collision strength)
    - `PhShake256_512` (`SHAKE256(M, 512)`, OID `"2.16.840.1.101.3.4.2.12"`, 64 B digest, 256-bit collision strength)
- **Hedged vs Deterministic Signing (FIPS 205 Algorithm 19 / Section 10.2.1):**
  - **Hedged (recommended default):** caller passes a fresh `n`-byte `addrnd` from the OS CSPRNG; `opt_rand = addrnd`.
  - **Deterministic (explicit opt-in `*-deterministic` functions):** per FIPS 205 Algorithm 19 (`slh_sign_internal`), when `addrnd` is omitted, `opt_rand = PK.seed` (NOT `0^n`, unlike FIPS 204 ML-DSA).
- **Internal ACVP and Core Kernel Entrypoints Isolated Out of Main Module:** Per FIPS 205 Section 9, `slh-keygen-internal`, `slh-sign-internal`, `slh-verify-internal`, `slh-sign-core-expanded`, `slh-verify-core-expanded`, and ACVP-only `slh-hash-sign-internal-allow-weak` / `slh-hash-verify-internal-allow-weak` (taking raw `str` key/message bytes and raw `M'` without `0x00 || |ctx| || ctx` framing) are NOT exported from `lib/crypto_slhdsa.aln`. They live strictly in `lib/crypto_slhdsa_internal.aln`. [`tests/crypto/crypto_footgun_audit.aln`](../../../tests/crypto/crypto_footgun_audit.aln) enforces an exact allowlist: ONLY `lib/crypto_slhdsa.aln` (among all files under `lib/`) may import `crypto_slhdsa_internal`; any other `lib/` module importing `crypto_slhdsa_internal` fails the footgun audit (verified by a named negative-control self-test).

### 2.4 Public Alien Types, Trust Boundary and Function Signatures (`lib/crypto_slhdsa.aln`)

All functions in `lib/crypto_slhdsa.aln` compile with `--caps none --strict-types`.

- **Honest misuse-prevention and trust boundary:**
  - **Compile-time separation:** `SlhSigningKey` and `SlhVerifyKey` are distinct nominal structs; the typechecker rejects passing a signing key where a verification key is expected (and vice versa).
  - **Runtime parameter-set binding on expanded handles:** `SlhSigningKey` and `SlhVerifyKey` bind their `ParamSet` tag at construction and carry it into every expanded sign/verify call.
  - **Raw FIPS wire-encoding limit:** Raw FIPS 205 `PK` (`2n` B) and `SK` (`4n` B) encodings contain no algorithm identifier (for example, `SLH-DSA-SHA2-128s` and `SLH-DSA-SHAKE-128f` both have 32-byte `PK` and 64-byte `SK`). Callers using raw-byte APIs or `slhdsa-expand-pk`/`slhdsa-expand-sk` MUST authenticate the `ParamSet` metadata externally (e.g., via X.509/PKCS#8 OID in Wave 3). Both `slhdsa-expand-sk` and all raw-`str` one-shot signing entrypoints (`slhdsa-sign`, `slhdsa-sign-deterministic`, `slhdsa-hash-sign`, `slhdsa-hash-sign-deterministic`) recompute and verify `PK.root` under the supplied `ParamSet`, detecting mismatched parameter sets on secret keys with overwhelming probability (`1 - 2^{-8n}`), whereas `slhdsa-expand-pk` and `slhdsa-expand-sk-unchecked` check only byte length.
  - **Unexported struct constructors and secret accessors (matching [`lib/crypto_safe.aln`](../../../lib/crypto_safe.aln)):** `make-slhsigningkey`, `slhsigningkey-sk-fn`, `slhsigningkey-pk-pad`, `make-slhverifykey`, `slhverifykey-pk-pad`, and `make-slhkeypair` are **UNEXPORTED** from `lib/crypto_slhdsa.aln`. External callers can obtain `SlhSigningKey` and `SlhVerifyKey` only through `slhdsa-keygen-from-seed`, `slhdsa-expand-sk`, `slhdsa-expand-sk-unchecked`, and `slhdsa-expand-pk`, and printing/logging a `SlhSigningKey` or `SlhKeyPair` cannot reveal `SK.seed` or `SK.prf`.

```lisp
;; Nominal FIPS 205 parameter set tag (all 12 standardized sets).
(data ParamSet
  (SlhSha2_128s)  (SlhSha2_128f)  (SlhSha2_192s)  (SlhSha2_192f)  (SlhSha2_256s)  (SlhSha2_256f)
  (SlhShake_128s) (SlhShake_128f) (SlhShake_192s) (SlhShake_192f) (SlhShake_256s) (SlhShake_256f))

;; Approved FIPS 205 Section 10.2.2 pre-hash algorithms.
(data PreHash
  (PhSha256) (PhSha384) (PhSha512)
  (PhSha3_256) (PhSha3_384) (PhSha3_512)
  (PhShake128_256) (PhShake256_512))

;; Opaque pre-expanded signing key (secret bytes hidden behind closure; caches pk-pad / midstate).
;; Constructor and sk-fn accessor are UNEXPORTED; cannot be confused with SlhVerifyKey.
(struct SlhSigningKey (param ParamSet) (pk str) (sk-fn (fn () str)) (pk-pad str))

;; Opaque pre-expanded verification key (caches pk-pad / midstate).
;; Constructor is UNEXPORTED.
(struct SlhVerifyKey (param ParamSet) (pk str) (pk-pad str))

;; Opaque key pair returned by keygen (carries opaque handles, never raw sk bytes).
;; Constructor is UNEXPORTED; use slhdsa-export-pk / slhdsa-export-sk for explicit serialization.
(struct SlhKeyPair (param ParamSet) (vk SlhVerifyKey) (sk SlhSigningKey))
```

Exported API surface of `lib/crypto_slhdsa.aln`:

- **Constants and parameter metadata:**
  - `SLHDSA-MAX-MSG-BYTES` (`67100000`), `SLHDSA-MAX-HASH-MSG-BYTES` (`67108000`)
  - `(slhdsa-param-from-name (name str)) -> (res/Result ParamSet str)` (accepts `"SLH-DSA-SHA2-128s"` .. `"SLH-DSA-SHAKE-256f"`)
  - `(slhdsa-param-name (p ParamSet)) -> str`
  - `(slhdsa-param-oid (p ParamSet)) -> str` (returns exact dotted-decimal OID string `"2.16.840.1.101.3.4.3.20"` .. `"2.16.840.1.101.3.4.3.31"`)
  - `(slhdsa-pk-len (p ParamSet)) -> i64`, `(slhdsa-sk-len (p ParamSet)) -> i64`, `(slhdsa-sig-len (p ParamSet)) -> i64`, `(slhdsa-n (p ParamSet)) -> i64`
- **Key generation, expansion and explicit serialization:**
  - `(slhdsa-keygen-from-seed (p ParamSet) (seed str)) -> (res/Result SlhKeyPair str)` (`len seed == 3*n`, fail-closed otherwise)
  - `(slhdsa-expand-sk (p ParamSet) (sk str)) -> (res/Result SlhSigningKey str)` (`len sk == 4*n` and `PK.root` recomputed and verified via `ct/ct-eq`)
  - `(slhdsa-expand-sk-unchecked (p ParamSet) (sk str)) -> (res/Result SlhSigningKey str)` (`len sk == 4*n` only; for already-validated local storage)
  - `(slhdsa-expand-pk (p ParamSet) (pk str)) -> (res/Result SlhVerifyKey str)` (`len pk == 2*n`)
  - `(slhdsa-keypair-vk (kp SlhKeyPair)) -> SlhVerifyKey`, `(slhdsa-keypair-sk (kp SlhKeyPair)) -> SlhSigningKey`
  - `(slhdsa-signing-key-param (sk SlhSigningKey)) -> ParamSet`, `(slhdsa-verify-key-param (vk SlhVerifyKey)) -> ParamSet`
  - `(slhdsa-export-pk (vk SlhVerifyKey)) -> str`, `(slhdsa-signing-key-pk (sk SlhSigningKey)) -> str`
  - `(slhdsa-export-sk (sk SlhSigningKey)) -> str` (explicit raw-byte export for persistence / interop / ACVP)
- **Pure `SLH-DSA` signing and verification:**
  - `(slhdsa-sign (p ParamSet) (sk str) (msg str) (ctx str) (addrnd str)) -> (res/Result str str)` (safe-by-default: validates `PK.root` via `slhdsa-expand-sk`, `len addrnd == n`, `len ctx <= 255`, `len msg <= SLHDSA-MAX-MSG-BYTES`, then calls `slhdsa-sign-expanded`)
  - `(slhdsa-sign-deterministic (p ParamSet) (sk str) (msg str) (ctx str)) -> (res/Result str str)` (safe-by-default: validates `PK.root` via `slhdsa-expand-sk`, then calls `slhdsa-sign-expanded-deterministic` with `opt_rand = PK.seed`)
  - `(slhdsa-sign-expanded (sk SlhSigningKey) (msg str) (ctx str) (addrnd str)) -> (res/Result str str)`
  - `(slhdsa-sign-expanded-deterministic (sk SlhSigningKey) (msg str) (ctx str)) -> (res/Result str str)`
  - `(slhdsa-verify (p ParamSet) (pk str) (msg str) (ctx str) (sig str)) -> bool`
  - `(slhdsa-verify-expanded (vk SlhVerifyKey) (msg str) (ctx str) (sig str)) -> bool`
- **Pre-Hash `HashSLH-DSA` signing and verification (enforcing `>= 8n`-bit pre-hash strength):**
  - `(slhdsa-hash-sign (p ParamSet) (ph PreHash) (sk str) (msg str) (ctx str) (addrnd str)) -> (res/Result str str)` (safe-by-default: validates `PK.root` via `slhdsa-expand-sk`, then calls `slhdsa-hash-sign-expanded`)
  - `(slhdsa-hash-sign-deterministic (p ParamSet) (ph PreHash) (sk str) (msg str) (ctx str)) -> (res/Result str str)` (safe-by-default: validates `PK.root` via `slhdsa-expand-sk`, then calls `slhdsa-hash-sign-expanded-deterministic`)
  - `(slhdsa-hash-sign-expanded (sk SlhSigningKey) (ph PreHash) (msg str) (ctx str) (addrnd str)) -> (res/Result str str)`
  - `(slhdsa-hash-sign-expanded-deterministic (sk SlhSigningKey) (ph PreHash) (msg str) (ctx str)) -> (res/Result str str)`
  - `(slhdsa-hash-verify (p ParamSet) (ph PreHash) (pk str) (msg str) (ctx str) (sig str)) -> bool`
  - `(slhdsa-hash-verify-expanded (vk SlhVerifyKey) (ph PreHash) (msg str) (ctx str) (sig str)) -> bool`

Exported API surface of `lib/crypto_slhdsa_internal.aln` (imports `crypto_slhdsa_hash`; raw-byte FIPS 205 Section 9 core and unwrapped kernels consumed by `lib/crypto_slhdsa.aln`; `lib/` imports restricted strictly to `lib/crypto_slhdsa.aln` by `crypto_footgun_audit.aln`):

- `SLHDSA-MAX-MPRIME-BYTES` (`67100257`, i.e., `SLHDSA-MAX-MSG-BYTES + 257`)
- `(slh-keygen-internal (p ParamSet) (seed str)) -> (res/Result (pair str str) str)` (`len seed == 3*n`; returns `(pk-bytes, sk-bytes)`)
- `(slh-sign-internal (p ParamSet) (sk-bytes str) (msg-prime str) (opt-rand str)) -> (res/Result str str)` (`len sk-bytes == 4*n`, `len opt-rand == n`, `len msg-prime <= SLHDSA-MAX-MPRIME-BYTES`, raw `M'` without `0x00 || |ctx| || ctx`)
- `(slh-verify-internal (p ParamSet) (pk-bytes str) (msg-prime str) (sig str)) -> bool` (`len pk-bytes == 2*n`, `len sig == sig_bytes`, `len msg-prime <= SLHDSA-MAX-MPRIME-BYTES`, raw `M'`)
- `(slh-sign-core-expanded (p ParamSet) (sk-seed str) (sk-prf str) (pk-seed str) (pk-root str) (pk-pad str) (m-prime str) (opt-rand str)) -> (res/Result str str)` (unwrapped signing kernel called by `lib/crypto_slhdsa.aln` after unwrapping `sk-fn` once at the boundary; validates `len m-prime <= SLHDSA-MAX-MPRIME-BYTES` and reuses cached `pk-pad` / midstate)
- `(slh-verify-core-expanded (p ParamSet) (pk-seed str) (pk-root str) (pk-pad str) (m-prime str) (sig str)) -> bool` (unwrapped verification kernel called by `lib/crypto_slhdsa.aln`; validates `len m-prime <= SLHDSA-MAX-MPRIME-BYTES` and reuses cached `pk-pad` / midstate)
- `(slh-hash-sign-internal-allow-weak (p ParamSet) (ph PreHash) (sk-bytes str) (msg str) (ctx str) (opt-rand str)) -> (res/Result str str)` (ACVP-only weak-prehash signing entrypoint)
- `(slh-hash-verify-internal-allow-weak (p ParamSet) (ph PreHash) (pk-bytes str) (msg str) (ctx str) (sig str)) -> bool` (ACVP-only weak-prehash verification entrypoint)

### 2.5 Overflow-Free 61-Bit Fixnum Arithmetic: `TreeIdx`, `base_2b`, and Digest Split

Alien `i64` fixnums are 61-bit signed integers (`[-2^60, 2^60 - 1]`), providing 60 non-negative bits. Both `idx_tree` (up to 64 bits) and `base_2b` (unmasked byte accumulation in FIPS 205 Algorithm 4) require explicit fixnum-safe formulations:

- **Split-64 `TreeIdx` (`h - h' <= 64`):**
  - `idx_tree` has width `54` bits (`128s`/`192s`), `56` bits (`256s`), `63` bits (`128f`/`192f`), or `64` bits (`256f`). Representing `idx_tree` as one `i64` would overflow on `128f`, `192f`, and `256f`.
  - `lib/crypto_slhdsa_hash.aln` represents `idx_tree` as two unsigned 32-bit halves:
    ```lisp
    ;; Exact 64-bit unsigned hypertree index: value = hi * 2^32 + lo, with 0 <= hi, lo < 2^32.
    (struct TreeIdx (hi i64) (lo i64))
    ```
  - **Hypertree step (`1 <= h' <= 31`, covering all FIPS 205 `h' in {3, 4, 8, 9}`):** mask `hi` to its low `hp` bits **before** shifting left so every intermediate stays strictly `< 2^32` (28 bits of headroom below `2^60`):
    - `idx_leaf = fxand lo (fx- (fxshl 1 hp) 1)`
    - `next_lo = fxor (fxshr lo hp) (fxshl (fxand hi (fx- (fxshl 1 hp) 1)) (fx- 32 hp))`
    - `next_hi = fxshr hi hp`
  - **ADRS serialization:** bytes `4..7` of 32-byte `ADRS` are always `0x00000000`, bytes `8..11` are `be32(hi)`, bytes `12..15` are `be32(lo)`; in 22-byte `ADRS^c`, bytes `1..4` are `be32(hi)` and bytes `5..8` are `be32(lo)`.
- **MSB-first fixnum-safe `base_2b(X, b, out_len)` (FIPS 205 Algorithm 4):**
  - Extracts `out_len` digits of width `b` (`b = 4` for WOTS+, `b = a in {6, 8, 9, 12, 14}` for FORS) **MSB-first** from byte string `X` (for example, `X = 0x80 0x00`, `b = 14` yields first digit `8192`, never `1`).
  - Maintaining `(total, bits)` while stepping through `X`: while `bits < b`, shift `total = fxor (fxshl total 8) (byte X in)` and `bits = fx+ bits 8`; then decrement `bits = fx- bits b`, emit `digit = fxand (fxshr total bits) (fx- (fxshl 1 b) 1)`, and **immediately mask** `total = fxand total (fx- (fxshl 1 bits) 1)`.
  - Because `bits` before extraction is at most `b + 7 <= 14 + 7 = 21`, `total` is always strictly `< 2^22` (38 bits below `2^60`), preventing fixnum overflow even on 40-byte FORS digests (`256f`).
- **Exact byte-rounded `H_msg` digest split (FIPS 205 Algorithms 19 and 20):**
  - Given `digest = H_msg(R, PK.seed, PK.root, M')` of length `m = ka_bytes + tree_bytes + leaf_bytes`:
    - `ka_bytes = floor((k * a + 7) / 8)`: `md = digest[0 .. ka_bytes)` feeds `base_2b(md, a, k)` for the `k` FORS indices.
    - `tree_bytes = floor((h - h' + 7) / 8)` (`7` or `8` bytes): `tmp_idx_tree = digest[ka_bytes .. ka_bytes + tree_bytes)` is left-padded to 8 bytes if `tree_bytes == 7`, loaded as `(hi, lo)` big-endian 32-bit halves, and `hi` is masked to `(h - h') - 32` low bits (`fxand hi (fx- (fxshl 1 rem) 1)` when `rem < 32`, unchanged when `rem == 32` in `256f`).
    - `leaf_bytes = floor((h' + 7) / 8)` (`1` or `2` bytes): `tmp_idx_leaf = digest[ka_bytes + tree_bytes .. m)` is decoded big-endian and masked to `h'` low bits (`idx_leaf = fxand raw_leaf (fx- (fxshl 1 hp) 1)`).
- **FORS global leaf index and Hypertree verification recurrence:**
  - **FORS (FIPS 205 Algorithms 15-17):** for tree `i in [0, k)` and extracted index `indices[i] in [0, 2^a)`, the global FORS leaf address written to `ADRS.tree_index` is `i * 2^a + indices[i]` (`fx+ (fxshl i a) idx_i`).
  - **Hypertree verification (`ht_verify`, FIPS 205 Algorithm 13):** initialize `node = PK_FORS` (reconstructed by `fors_pkFromSig`). For layer `j = 0` through `d - 1`, set `ADRS(layer = j, tree = idx_tree)`, compute `node = xmss_pkFromSig(idx_leaf, SIG_XMSS[j], node, PK.seed, ADRS)`, and when `j < d - 1` advance `(idx_leaf, idx_tree)` using the `TreeIdx` step above. Verification accepts iff `ct/ct-eq(node, PK.root)` is true.

---

## 3. Architecture and Performance Plan

### 3.1 Hash Instantiations and ADRS Layouts (FIPS 205 Section 11)

- **32-byte `ADRS` (SHAKE sets):**
  - `0..3`: `layer address` (`be32`)
  - `4..15`: `tree address` (`0x00000000 || be32(hi) || be32(lo)`)
  - `16..19`: `type` (`0 = WOTS_HASH`, `1 = WOTS_PK`, `2 = TREE`, `3 = FORS_TREE`, `4 = FORS_ROOTS`, `5 = WOTS_PRF`, `6 = FORS_PRF`)
  - `20..31`: type-specific fields (`key pair address`, `chain address`/`tree height`, `hash address`/`tree index`).
  - **`setTypeAndClear` and address restoration invariant:** Every type transition (`setTypeAndClear`) zeroes bytes `20..31` of `ADRS` (`10..21` of `ADRS^c`). Callers explicitly restore `key_pair_address` and type-specific fields after every transition (e.g., `WOTS_PRF -> WOTS_HASH -> WOTS_PK`, `FORS_PRF -> FORS_TREE -> FORS_ROOTS`, and copying `layer`/`tree`/`key_pair` into `skADRS`).
- **22-byte `ADRS^c` (SHA2 sets, FIPS 205 Section 11.2):**
  - `0`: `ADRS[3]` (low byte of `layer`, valid since `d <= 22 < 256`)
  - `1..8`: `ADRS[8..15]` (`be32(hi) || be32(lo)`)
  - `9`: `ADRS[19]` (`type` in `0..6`)
  - `10..21`: `ADRS[20..31]` (all three 4-byte type-specific fields)
- **SHAKE Instantiations (all 6 SHAKE sets, Section 11.1):**
  - `H_msg(R, PK.seed, PK.root, M') = SHAKE256(R || PK.seed || PK.root || M', 8*m)`
  - `PRF(PK.seed, SK.seed, ADRS) = SHAKE256(PK.seed || ADRS || SK.seed, 8*n)`
  - `PRF_msg(SK.prf, opt_rand, M') = SHAKE256(SK.prf || opt_rand || M', 8*n)`
  - `F / H / T_l(PK.seed, ADRS, M_x) = SHAKE256(PK.seed || ADRS || M_x, 8*n)`
- **SHA2 Category 1 (`128s`, `128f`, `n = 16`, Section 11.2.1):**
  - All tweakable hashes (`PRF`, `F`, `H`, `T_l`) use `sha256` with `PK.seed || toByte(0, 48)` (one 64-byte block) followed by `ADRS^c || M_x`, truncated to 16 bytes.
  - `PRF_msg = Trunc_16(hmac-sha256(SK.prf, opt_rand || M'))`.
  - `H_msg = MGF1-SHA-256(R || PK.seed || sha256(R || PK.seed || PK.root || M'), m)`, where MGF1 appends a **4-byte big-endian counter starting at `0`** (`be32(0), be32(1), ...`): `128s` (`m = 30 <= 32`) uses 1 SHA-256 counter block, and `128f` (`m = 34`) uses 2 SHA-256 counter blocks.
- **SHA2 Category 3 and 5 (`192s`, `192f`, `256s`, `256f`, `n = 24` or `32`, Section 11.2.2):**
  - `PRF` and `F` use `sha256` with `PK.seed || toByte(0, 64 - n) || ADRS^c || M_1`, truncated to `n` bytes.
  - `H` and `T_l` use `bytes-sha512` with `PK.seed || toByte(0, 128 - n) || ADRS^c || M_x`, truncated to `n` bytes.
  - `PRF_msg = Trunc_n(crypto/hmac-sha512(SK.prf, opt_rand || M'))`, reusing `hmac-sha512` from [`lib/crypto.aln`](../../../lib/crypto.aln) with zero duplication. Wave 1 includes a narrowly scoped CT fix in `lib/crypto.aln` replacing `(bytes-byte (fxxor (byte s i) mask))` + `bytes-concat` in both `xor-const-loop` (used by `hmac-sha512` and `hmac-sha256-prep` pad construction) and `bytes-xor-loop` with CT-summarized `strbuf-new` + `strbuf-push-byte!` + `strbuf-to-str`, eliminating the `rt_d_byte_strs` cache side channel across all `crypto/hmac-sha512`, `crypto/hmac-sha256`, and HKDF/PBKDF2 callers.
  - `H_msg = MGF1-SHA-512(R || PK.seed || bytes-sha512(R || PK.seed || PK.root || M'), m)` with 4-byte big-endian counter starting at `0` (1 SHA-512 counter block since `m <= 49 <= 64`).

### 3.2 4-Lane AVX2 Keccak Batching for SHAKE Sets (`#1` vs OpenSSL 3.5.9 Target)

SLH-DSA runtime is >95% symmetric hash evaluations. On x86-64, OpenSSL 3.5.9 invokes scalar Keccak-f[1600] through `EVP_MD` per hash call. Alien already ships an AVX2 4-lane Keccak-f[1600] runtime builtin (`bytes-keccak-xof4x`, exposed as `crypto_sha3/shake-x4` + `crypto_sha3/x4-out`) with a bit-identical portable 4-state fallback on AArch64, `wasm32`, and `ALIEN_NO_HW_PQC=1`. Secret `PRF4` paths call `bytes-keccak-xof4x` directly with nested binary `cat` (`rt_str_append2`) rather than routing secret inputs through `crypto_sha3/shake-x4`'s 4-argument variadic `cat` (while reusing `crypto_sha3/shake-x4` for public `F4`/`H4`/`T_l4` calls, or upgrading `shake-x4` itself to nested binary `cat`).

Wave 2 applies 4-way SHAKE256 batching across parallel hash sites in SLH-DSA. Four-way batching preserves the total number of independent cryptographic Keccak permutations while reducing vectorized permutation **calls** by up to ~3.5x (target speedup, to be confirmed by Wave 2 benchmarks):

- **WOTS+ public key generation (`wots_genPK`):** All `len` chains (`35`, `51`, or `67`) have identical length `w - 1 = 15`. Processing 4 chains in lockstep executes 1 `PRF4` + 15 `F4` 4-way calls per batch (`9` / `13` / `17` 4-way batches instead of `35` / `51` / `67` serial chains).
- **WOTS+ signing and verification (`wots_sign`, `wots_pkFromSig`):** Because every WOTS+ message digit `msg[i]` is public relative to the released signature (Section 4.1), 4 chains run in lockstep up to `max(steps_0..3)` with per-lane capture at each lane's target step.
- **FORS leaf generation and authentication paths (`fors_sign`):** Each FORS tree has `2^a` leaves (`64` to `16,384`, always a multiple of 4 since `a >= 6`). A single iterative TreeHash pass computes both the authentication path and the tree root in one sweep, batching 4 consecutive leaves (`PRF4` -> `F4` -> `H2` -> `H1`) in AVX2 per inner step.
- **XMSS TreeHash (`xmss_node`, `xmss_sign`):** Each XMSS subtree has `2^{h'}` leaves (`8` to `512`, always a multiple of 4 since `h' >= 3`). A single iterative TreeHash pass computes both the `h'`-node authentication path and the subtree root without redundant subtree recomputation, batching WOTS+ chains and height-1/2 internal `H` hashes in 4-way passes.
- **Per-call `xof4x` state-allocation note and fallback:** `bytes-keccak-xof4x` returns an 800-byte 4-lane state buffer per call. If Wave 2 profiling shows that 800-byte state allocation overhead erodes the AVX2 gain on short `n`-byte (`16`..`32` B) squeezes, Wave 2 falls back to either (a) scalar `shake256` on sites where 4-way batching is not a net win, or (b) a narrow 4-way fixed-output squeeze helper (`bytes-keccak-xof4x-n`) gated on the same profiling and fixed-point rules as Section 3.3.

### 3.3 SHA2 Throughput Plan and Wave 2 Midstate Gate

- **Wave 1 (zero runtime changes):** SHA2 sets call the existing hardware-dispatched builtins `sha256` (x86-64 SHA-NI / AArch64 SHA-2), `hmac-sha256`, and `bytes-sha512` (x86-64 BMI2+AVX / AArch64 SHA512H), caching the pre-built `PK.seed || toByte(0, B - n)` prefix block in `SlhSigningKey` and `SlhVerifyKey`.
- **Wave 2 Midstate Profiling Gate:** In FIPS 205 SHA2 sets, block 0 of `PRF`, `F`, `H`, and `T_l` is *always* the constant `PK.seed || toByte(0, B - n)`:
  - `PRF` and `F` hash `64 + 22 + n` bytes (`102`, `110`, or `118` B; `+9` B pad = `111..127 <= 128` B = 2 SHA-256 blocks). Precomputing block 0 eliminates **half** (1 of 2) of all SHA-256 compressions in `PRF` and `F`.
  - `H` hashes `64 + 22 + 32 = 118` B (`+9` B pad = `127 <= 128` B = 2 SHA-256 blocks) for Cat 1, and `128 + 22 + 2n = 198` or `214` B (`+17` B pad = `215..231 <= 256` B = 2 SHA-512 blocks) for Cat 3/5. Precomputing block 0 likewise eliminates **half** (1 of 2) of all compressions in `H`.
  - `T_l` hashes `B + 22 + l*n` bytes (`ceil((B + 22 + l*n + pad) / B)` blocks, e.g., 10-18 blocks for `WOTS_PK`/`FORS_ROOTS`), where precomputing block 0 saves 1 block per call.
  - **Go/No-Go Rule:** After Wave 1 lands, Wave 2 benchmarks `SLH-DSA-SHA2-128f`, `SLH-DSA-SHA2-128s`, and `SLH-DSA-SHA2-256f` (directly exercising both SHA-256 Cat 1 and SHA-512 Cat 3/5 paths) against OpenSSL 3.5.9. If Alien already matches or beats OpenSSL 3.5.9 without midstate builtins, no runtime change is made. If Alien trails OpenSSL 3.5.9 on SHA2 sets, Wave 2 adds a minimal, general-purpose runtime pair (`bytes-sha256-midstate` / `bytes-sha256-from-midstate`, and `bytes-sha512-midstate` / `bytes-sha512-from-midstate` if Cat 5 trails) reusing `rt_sha256_blocks_shani` and `rt_sha512_blocks_hw` with zero new ISA encoders.
  - **Fallback & Gates:** Any Wave 2 runtime helper must pass Stage-2 == Stage-3 fixed-point, `make templates-check`, `--ct-leaf`, CT-taint summaries in [`tools/ir_verify/xa_irv_ct_air.aln`](../../../tools/ir_verify/xa_irv_ct_air.aln), and bit-identical x86-64 / AArch64 / `wasm32` / `ALIEN_NO_HW_SHA=1` parity.

### 3.4 Bounded Scratch Buffers and Honest Allocation Model

- **Compact ADRS assembly (CT-compatible in Wave 1):** Public `ADRS` (`32` B) and `ADRS^c` (`22` B) buffers are built with `strbuf-push-u32!` / `strbuf-push-byte!` (which already carry CT-taint summaries in [`tools/ir_verify/xa_irv_ct_air.aln`](../../../tools/ir_verify/xa_irv_ct_air.aln)) and passed as `str` into secret-handling leaves (`PRF`, `F`). Note honestly: because Alien's hash builtins (`sha256`, `bytes-sha512`, `bytes-keccak-sponge`) take `str` inputs, each hash call allocates a fresh input `str`; avoiding intermediate byte-packing copies reduces GC churn rather than making hashing allocation-free.
- **Iterative TreeHash (zero recursion DoS):** Both `xmss_node` and `fors_node` use an iterative stack of `(node str, height i64)` entries whose depth is strictly bounded by `h' + 1 <= 10` (XMSS) and `a + 1 <= 15` (FORS) -- at most `15 * 32 = 480` bytes of node hash payload, plus bounded stack/container metadata (actual scratch allocation measured in Wave 1). This guarantees `O(h' + a)` TreeHash scratch memory and zero call-stack growth on native, mobile, and `wasm32` targets.
- **Pre-sized signature assembly:** Signing allocates a single `!strbuf` with exact capacity `sig_bytes` (`7,856` to `49,856` B) and pushes `R`, `SIG_FORS`, and `SIG_HT` sequentially, eliminating repeated signature-buffer reallocation.

### 3.5 Cross-Target Parity

- **x86-64 Linux:** AVX2 `bytes-keccak-xof4x` + scalar Keccak leaf + SHA-NI `sha256` + BMI2/AVX `bytes-sha512`.
- **AArch64 Linux (`qemu-aarch64`):** portable 4-state `bytes-keccak-xof4x` + SHA-2 `sha256` + SHA512H `bytes-sha512`.
- **`wasm32-web` and `wasm32-wasi`:** portable scalar Keccak + portable SHA-256/SHA-512, bit-identical outputs on all 12 sets, and `0 B` binary delta for programs that do not import `crypto_slhdsa`.

---

## 4. Security, Constant-Time and Formal Assurance Plan

### 4.1 Constant-Time Analysis and Per-Layer Staged CT-Probe Contract

Constant-time guarantees apply strictly to **native x86-64 and AArch64 targets** (`wasm32` has no MIR CT analysis; [`docs/designs/crypto/crypto-audit-scope.md`](crypto-audit-scope.md) Sections 5 and 8).

Per FIPS 205 Sections 4 and 11, SLH-DSA separates strictly secret values from **output-relative public values**. Because `--ct-check <fn>:<i,j,...>` marks only function parameters (never intermediate values computed inside a function) and hash CT summaries propagate input-content taint into outputs (and `--ct-declassify` permits only constant-return-tail result-selection branches, never clearing taint on returned byte strings), SLH-DSA uses an implementable **4-kernel per-layer staged CT-probe architecture** across the `R`, `PK_FORS`, and XMSS `root_j` output-recoverability boundaries:

- **Strictly secret values:** `SK.seed` (`n` B), `SK.prf` (`n` B), `addrnd` (`n` B), and unreleased WOTS+ / FORS private leaf elements returned by `PRF(PK.seed, SK.seed, ADRS)` prior to being hashed into public chains or leaves.
- **Kernel 1 (`slhdsa-prf-msg`):** `sk-prf` and `addrnd` are marked secret; `pk-seed` and `m-prime` are public -> produces `R`. `--ct-check` proves zero secret-dependent branches, memory loads, or addresses across SHAKE, SHA2 Cat 1 (`hmac-sha256`), and SHA2 Cat 3/5 (`crypto/hmac-sha512`).
- **Audited recoverability bridge 1 (`R` -> digest & indices):** `R` is literally `SIG[0..n)` of the released public signature `SIG`. Any attacker observing signing execution also observes `SIG` (hence `R`), `M'`, `PK.seed`, and `PK.root`, and therefore deterministically recovers `H_msg(R, PK.seed, PK.root, M')`, `md`, `idx_tree`, `idx_leaf`, and all FORS indices `base_2b(md, a, k)`, so those values are public relative to `SIG`.
- **Kernel 2 (`slhdsa-fors-sign`):** `sk-seed` is marked secret; `pk-seed`, `md`, `idx-tree`, and `idx-leaf` are public -> produces `SIG_FORS` and `PK_FORS`. `--ct-check` proves zero secret-dependent branches, memory loads, or addresses across FORS secret derivation, 4x batched leaf sweeps, and TreeHash authentication-path selection.
- **Audited recoverability bridge 2 (`PK_FORS` -> layer-0 WOTS+ message):** `PK_FORS = fors_pkFromSig(SIG_FORS, md, PK.seed, ADRS)` is deterministically recoverable from the released public signature `SIG`, so `PK_FORS` (the layer-0 WOTS+ message) is public relative to `SIG`.
- **Kernel 3 (`slhdsa-xmss-sign-layer`):** `sk-seed` is marked secret; `pk-seed`, `msg-node`, `layer`, `idx-tree`, and `idx-leaf` are public -> produces `SIG_XMSS_j` (WOTS+ signature + `h'`-node auth path) and `root_j` (including 4x batched WOTS+ lane capture and TreeHash path selection). `--ct-check` proves zero secret-dependent branches, memory loads, or addresses on `sk-seed`.
- **Audited recoverability bridge 3 (`root_j` -> layer `j+1` WOTS+ message):** each `root_j = xmss_pkFromSig(SIG_XMSS_j, msg_node_j, PK.seed, ADRS)` is deterministically recoverable from `SIG`, so layer `j+1`'s input `msg_node_{j+1} = root_j` (and its WOTS+ message/checksum digits) is public relative to `SIG`.
- **Kernel 4 (`slhdsa-xmss-node` / `slhdsa-wots-pk-from-sk`):** `sk-seed` is marked secret; `pk-seed`, `layer`, `idx-tree`, and `idx-leaf` are public -> covers keygen `PK.root` computation with zero secret-dependent branches, memory loads, or addresses.
- **Honest verification boundary:** `--ct-check` machine-checks all 4 production kernels above (plus leaf probes and kernel-level negative controls), while the thin outer hypertree-threading glue passing `R`, `PK_FORS`, and `root_j` between those 4 kernels is verified by code review against the three audited output-recoverability bridges above (NOT by a single unsplit `sign-from-R` probe).

Implementation invariants (enforced by construction and review in Waves 1-2, with `--ct-check` on Kernel 1 `slhdsa-prf-msg` in Wave 1, and machine-checked across all 4 production kernels from Wave 3; recorded with the same scope in [`docs/designs/crypto/crypto-audit-scope.md`](crypto-audit-scope.md)):

1. `SK.seed` enters **only** `PRF(PK.seed, SK.seed, ADRS)` with fixed public input length (`2*n + 32` for SHAKE, `64 + 22 + n` for SHA2).
2. `SK.prf` and `addrnd` enter **only** `PRF_msg(SK.prf, opt_rand, M')` with public message length `|M'|`.
3. Secret-handling code **never** constructs 1-byte strings from secret bytes (avoiding the secret-indexed `rt_d_byte_strs` lookup hazard). Wave 1 fixes both `xor-const-loop` and `bytes-xor-loop` in [`lib/crypto.aln`](../../../lib/crypto.aln) to use CT-summarized `strbuf-new` + `strbuf-push-byte!` + `strbuf-to-str` instead of `bytes-byte` + `bytes-concat`, runs the existing RFC 4231 HMAC-SHA-256/512 and HKDF regression suites ([`tests/crypto/wycheproof_corpus_test.aln`](../../../tests/crypto/wycheproof_corpus_test.aln), [`tests/crypto/diff_openssl_fuzz.aln`](../../../tests/crypto/diff_openssl_fuzz.aln)), and runs a Wave 1 `--ct-check` test on `slhdsa-prf-msg` for SHA2 Cat 3/5 plus a negative control restoring `bytes-byte`.
4. Secret-bearing `SK.seed` / `SK.prf` extraction unwraps `sk-fn` once at the outer `lib/crypto_slhdsa.aln` boundary into explicit `(sk-seed, sk-prf, pk-seed, pk-root)` arguments passed to CT-checked kernels (avoiding opaque closure indirection inside CT-checked functions), and uses `sub` strictly with compile-time constant lengths (`16`, `24`, `32` via per-`n` dispatch, never a runtime `n` that could admit length `1` and trigger `rt_d_byte_strs` in `rt_b_substring`). Every secret concatenation -- including all 3- and 4-part scalar `PRF` / `PRF_msg` concatenations and secret `PRF4` paths calling `bytes-keccak-xof4x` directly -- uses nested binary `cat` (`rt_str_append2`), never 3/4-argument variadic `cat` (`rt_b_string_append`).
5. Every WOTS+ secret leaf enters `F` for a public chain step count `msg[i]`, and every FORS secret leaf enters `F` at a public tree/leaf position. No secret byte ever controls a branch, loop bound, or array index anywhere in keygen or signing.
6. All underlying runtime hash builtins (`sha256`, `hmac-sha256`, `bytes-sha512`, `bytes-keccak-sponge`, `bytes-keccak-xof4x`) are branch-free on data, carry CT summaries in [`tools/ir_verify/xa_irv_ct_air.aln`](../../../tools/ir_verify/xa_irv_ct_air.aln), and have their x86-64/AArch64 hardware leaves audited by `alien-ir-verify --ct-leaf`.

### 4.2 CT-Taint Verification, `SecretBuf` and Purity Audit Integration

- **MIR CT-Taint (`alien-ir-verify --ct-check`, Wave 1 Kernel 1 `PRF_msg` + Wave 3 all 4 production kernels):**
  - **CT-summary inventory:** Wave 1 verifies Kernel 1 `slhdsa-prf-msg` (including SHA2 Cat 3/5 via the fixed `crypto/hmac-sha512`) using already-summarized ops (`rt_str_append2`, `strbuf-new`, `strbuf-push-{byte,u16,u32}!`, `strbuf-to-str`, `rt_b_substring` with compile-time constant lengths `16`/`24`/`32`). Wave 3 records and enforces: (a) nested binary `cat` (`rt_str_append2`) on EVERY secret concatenation (all 3/4-part scalar `PRF`/`PRF_msg` concatenations and secret `PRF4` paths calling `bytes-keccak-xof4x` directly, while reusing `crypto_sha3/shake-x4` for public `F4`/`H4`/`T_l4` calls or upgrading `shake-x4` itself to nested binary `cat`), (b) `sub` with compile-time constant lengths `16`/`24`/`32` via per-`n` dispatch, (c) explicit `(sk-seed, sk-prf, pk-seed, pk-root)` kernel arguments unwrapped once at the boundary (no opaque `sk-fn` closure calls inside CT-checked functions), and (d) audited summaries for `u8-vec` / `bytes-from-tvec` / `strbuf-push-str` if used on any CT-checked path.
  - **Per-layer staged probes (AIR-L Level A and post-RA MIR Level B on x86-64 and AArch64, `-O1` and `-O2`):**
    - Kernel 1 probe: `slhdsa-prf-msg` (`sk-prf`, `addrnd` secret; `pk-seed`, `m-prime` public -> `R`) across SHAKE, SHA2 Cat 1, and SHA2 Cat 3/5.
    - Kernel 2 probe: `slhdsa-fors-sign` (`sk-seed` secret; `pk-seed`, `md`, `idx-tree`, `idx-leaf` public -> `SIG_FORS`, `PK_FORS`).
    - Kernel 3 probe: `slhdsa-xmss-sign-layer` (`sk-seed` secret; `pk-seed`, `msg-node`, `layer`, `idx-tree`, `idx-leaf` public -> `SIG_XMSS_j`, `root_j`, covering 4x batched WOTS+ lane capture and TreeHash path selection).
    - Kernel 4 probe: `slhdsa-xmss-node` / `slhdsa-wots-pk-from-sk` (`sk-seed` secret; `pk-seed`, `layer`, `idx-tree`, `idx-leaf` public -> keygen `PK.root`).
    - Supporting leaf probes: `slhdsa-prf`, `slhdsa-wots-chain-from-sk`, `slhdsa-fors-skgen`, `ct/ct-eq`.
    - Outer hypertree-threading glue passing `R` / `PK_FORS` / `root_j` between Kernels 1-3 is verified by code review against the three audited output-recoverability bridges in Section 4.1 (without claiming an unsplit `sign-from-R` probe or relying on `--ct-declassify` for data declassification).
  - **Negative controls:** Wave 1 includes a negative control restoring `bytes-byte` in `hmac-sha512` to confirm `--ct-check` rejects `slhdsa-prf-msg`; Wave 3 includes kernel-level negative mutation controls injecting a secret-dependent branch or secret-indexed lookup into each of `slhdsa-prf-msg`, `slhdsa-fors-sign`, and `slhdsa-xmss-sign-layer` (including 4-lane capture and TreeHash path selection) and confirming `--ct-check` rejects every mutation.
- **Secret residue handling (`lib/crypto_slhdsa_secret.aln`, Wave 3):**
  - Pure `--caps none` `SlhSigningKey` wraps `sk` behind an unexported closure (`sk-fn`), preventing accidental formatting/logging leaks.
  - Wave 3 `lib/crypto_slhdsa_secret.aln` (`!fs-ro !ffi`) provides `SlhSecretKey` backed by `SecretBuf` (`ffi-secret-alloc` with `MADV_DONTDUMP`/`MADV_WIPEONFORK`, optional `mlock(2)`, and fence-backed `ffi-zeroize!` on `slhdsa-secret-free!`), plus `slhdsa-keygen-os` and `slhdsa-sign-os` drawing `3*n`-byte keygen seeds and `n`-byte `addrnd` directly from `csprng-bytes`.
  - **Honest scope:** Only the `SecretBuf` backing pages are guaranteed wiped; transient GC `str` buffers created inside pure hashing calls are dropped, not wiped (matching [`docs/designs/crypto/crypto-audit-scope.md`](crypto-audit-scope.md) Section 8).
- **Purity & `crypto_slhdsa_internal` import-allowlist invariants (`tests/crypto/crypto_footgun_audit.aln`):**
  - **Pure inventory:** `lib/crypto_slhdsa_hash.aln`, `lib/crypto_slhdsa_internal.aln`, and `lib/crypto_slhdsa.aln` all remain strictly inside the pure `--caps none --strict-types` inventory. In Wave 3, `lib/crypto_slhdsa_secret.aln` (`!ffi !fs-ro`) is added to the effectful-adapter exclusion list alongside `lib/crypto_secret.aln`.
  - **Exact allowlist rule (Wave 1):** Among all files under `lib/`, ONLY `lib/crypto_slhdsa.aln` may import `crypto_slhdsa_internal`; any other `lib/` module importing `crypto_slhdsa_internal` fails `crypto_footgun_audit.aln`.
  - **Named tests:** (1) Wave 1 negative-control self-test inside `crypto_footgun_audit.aln` confirming a synthetic `lib/` module (other than `lib/crypto_slhdsa.aln`) importing `crypto_slhdsa_internal` fails the audit, (2) `--caps none --strict-types` compilation gate over all three pure modules (`crypto_slhdsa_hash`, `crypto_slhdsa_internal`, `crypto_slhdsa`), (3) Wave 3 source-only footgun audit pass confirming `crypto_slhdsa_secret.aln` is excluded while the three pure modules are audited, and (4) Wave 3 negative control confirming that adding an effect (e.g. `!io` or `!ffi`) to any of the three pure modules fails the audit.

### 4.3 Hostile-Input and CVE-Class Defense

- **Strict front-door validation:** Every entrypoint rejects wrong lengths (`PK != 2n`, `SK != 4n`, `SIG != sig_bytes`, `seed != 3n`, `addrnd != n`), `|ctx| > 255`, weak `PreHash` pairings (`< 8n` bits), `|msg| > SLHDSA-MAX-MSG-BYTES` (or `|m'| > SLHDSA-MAX-MPRIME-BYTES` in internal kernels, or `|msg| > SLHDSA-MAX-HASH-MSG-BYTES` in Pre-Hash mode), and invalid parameter names before allocating scratch buffers or concatenating messages.
- **Constant-time root comparison (zero cancellation):** `slhdsa-verify` compares the reconstructed hypertree root against `PK.root` using [`lib/ct.aln`](../../../lib/ct.aln) (`ct/ct-eq`), which computes an **OR reduction of bytewise XOR differences** (`diff |= a[i] ^ b[i]`, never XOR-accumulate). `tests/crypto/slhdsa_test.aln` includes an explicit two-position cancellation regression (flipping two distinct bytes by `0x01` in `PK.root` must reject).
- **Zero attacker-controlled recursion or unbounded TreeHash allocation:** All loop bounds (`d <= 22`, `h' <= 9`, `k <= 35`, `a <= 14`, `len <= 67`, `w = 16`) come solely from the static `ParamSet` table.
- **Domain-separation enforcement (public API boundary):** Pure (`0x00`) vs Pre-Hash (`0x01`) framing, the closed `PreHash` ADT, and isolating `slh-*-internal` out of `lib/crypto_slhdsa.aln` enforce cross-mode domain separation and prevent arbitrary OID smuggling at the `lib/crypto_slhdsa.aln` public API boundary. [`tests/crypto/crypto_footgun_audit.aln`](../../../tests/crypto/crypto_footgun_audit.aln) enforces the `crypto_slhdsa_internal` import allowlist (`lib/crypto_slhdsa.aln` only) across `lib/` (and [`tools/`](../../../tools/), `examples/`, and [`bench/`](../../../bench/) can be enrolled similarly while allowing [`tests/`](../../../tests/)).

### 4.4 Lean 4.36.0 Formal Proof Plan (`bench/verify/crypto/SlhDsaProofs.lean`)

Wave 3 adds an Init-only Lean 4.36.0 proof module `bench/verify/crypto/SlhDsaProofs.lean`, audited by `./bench/verify/run_verify.aln --verify-acr-file` (`0 sorry`, `0 axiom`, `0 opaque`, `0 native_decide`, `-DwarningAsError=true`, 100% public theorems `#print axioms` audited) and wired into `Makefile` `verify-crypto`:

- **Kind:** Reference-model proofs over the exact FIPS 205 data layouts and algorithms (clearly classified as reference-model in [`docs/designs/crypto/crypto-audit-scope.md`](crypto-audit-scope.md), with an optional Wave 3 extraction bridge for `TreeIdx` / `ADRS` / `base_2b` if `alien-lean` covers the scalar helpers cleanly).
- **Theorem groups:**
  1. **Parameter Table Completeness (FIPS 205 Table 2):** For all 12 parameter sets, `h = d * h'`, `len_1 = 2 * n`, `len_2 = 3`, `len = len_1 + len_2`, `m = ceil(k*a/8) + ceil((h - h')/8) + ceil(h'/8)`, `pk_bytes = 2 * n`, `sk_bytes = 4 * n`, `sig_bytes = (1 + k*(1 + a) + h + d*len) * n`, `d < 256`, `h - h' <= 64`, and `sig_bytes` matches the exact byte constants in Section 2.1.
  2. **ADRS and `ADRS^c` Injectivity & Domain Separation:** Both the 32-byte `ADRS` encoder and the 22-byte `ADRS^c` compressed encoder are injective on all valid `(layer < d, tree < 2^(h-h'), type in 0..6, fields)` tuples; any two distinct `ADRS` types (`WOTS_HASH..FORS_PRF`) produce disjoint byte strings; `setTypeAndClear` zeroes all 12 trailing type-specific bytes.
  3. **`base_2b` Big-Endian Bit-Stream Semantics, Fixnum Safety and WOTS+ Checksum:** Prove that the masked iterative `base_2b(X, b, out_len)` algorithm equals slicing the **big-endian bit stream** of `X` into `out_len` contiguous `b`-bit chunks (`digit[i] = bits[i*b .. (i+1)*b)` MSB-first, guaranteeing e.g. `base_2b([0x80, 0x00], 14, 1) = [8192]`), that every digit satisfies `< 2^b`, and that the masked accumulator satisfies `total < 2^(b+8) <= 2^22 < 2^60` at every step for all `1 <= b <= 14`. For `b = 4` and `len_1 in {32, 48, 64}`, prove `0 <= csum <= 960 < 2^12`, so `csum << 4 < 2^16` fits in 2 bytes without truncation and `base_2b(toByte(csum << 4, 2), 4, 3)` is exact.
  4. **Split-64 `TreeIdx` Fixnum Refinement (Pre-Masked Shift):** For all `0 <= hi, lo < 2^32` and `1 <= hp <= 31` (covering all FIPS 205 `h' in {3, 4, 8, 9}` and maximal halves `hi = 2^32 - 1, lo = 2^32 - 1`), prove that every intermediate expression in `idx_leaf = fxand lo (fx- (fxshl 1 hp) 1)`, `next_lo = fxor (fxshr lo hp) (fxshl (fxand hi (fx- (fxshl 1 hp) 1)) (fx- 32 hp))`, and `next_hi = fxshr hi hp` stays strictly within `[0, 2^32)` (and hence strictly within `[0, 2^60)`), and equals exact unsigned 64-bit `(idx_tree mod 2^{hp}, idx_tree / 2^{hp})`.
  5. **Iterative TreeHash Stack-Height Bound:** For any height `z >= 0`, iterative TreeHash maintains strictly decreasing heights on its stack, never exceeds `z + 1` stack entries (`<= 10` for XMSS, `<= 15` for FORS), and terminates after `2^z` leaves with a single root of height `z`.
  6. **Pure vs Pre-Hash Domain Separation and Strength Enforcement:** For all `ctx1, ctx2` with `|ctx| <= 255` and all messages `M1, M2`, Pure `SLH-DSA` framing (`0x00 || ...`) and `HashSLH-DSA` framing (`0x01 || ...`) are provably disjoint; every accepted `(ParamSet, PreHash)` pair in the default API satisfies `collision_bits(ph) >= 8 * n(p)`.

---

## 5. Verification, Interoperability and Benchmark Plan

### 5.1 Live OpenSSL 3.5.9 Differential Oracle

OpenSSL 3.5.9 on this host natively supports all 12 standardized FIPS 205 parameter sets (`SLH-DSA-SHA2-{128,192,256}{s,f}` and `SLH-DSA-SHAKE-{128,192,256}{s,f}`). The Pure-Alien differential driver (`tests/crypto/diff_slhdsa_openssl.aln`, linked via `--link-exe --link-lib crypto` using [`tests/crypto/ossl_ffi.aln`](../../../tests/crypto/ossl_ffi.aln) + `openssl` CLI) is wired into the driver list and expected-marker check in [`tests/crypto/run_verify_crypto.aln`](../../../tests/crypto/run_verify_crypto.aln) (`make verify-crypto`). It verifies:

- **Bidirectional Keygen:** From identical `3*n`-byte seeds (`OSSL_PKEY_PARAM_SLH_DSA_SEED`), Alien and OpenSSL produce bit-identical `PK` (`2n` B) and `SK` (`4n` B) across all 12 sets.
- **Bidirectional Deterministic and Hedged Signing:**
  - Alien deterministic sign == OpenSSL `deterministic=1` sign (bit-identical `SIG` across all 12 sets).
  - Alien hedged sign (`addrnd`) == OpenSSL `OSSL_SIGNATURE_PARAM_TEST_ENTROPY` (`"test-entropy"`) sign (bit-identical `SIG` across all 12 sets), paired with an explicit **control test** verifying that changing `"test-entropy"` changes `R` (`SIG[0..n)`) so silently ignored parameters cannot pass.
  - Cross-verification in both directions (Alien signs -> OpenSSL verifies; OpenSSL signs -> Alien verifies).
- **Context Strings and Pre-Framed `HashSLH-DSA` Cross-Check:**
  - Pure `SLH-DSA` with empty, 1-byte, 32-byte, and 255-byte contexts, plus 256-byte rejection.
  - OpenSSL 3.5.9 does **not** implement native `HashSLH-DSA` preprocessing (`EVP_SIGNATURE-SLH-DSA(7ossl)`). The OpenSSL driver therefore cross-checks `HashSLH-DSA` by passing externally framed `M' = 0x01 || |ctx| || ctx || OID_DER || PH(M)` with `message-encoding=0` to OpenSSL (validating `slh_sign_internal`/`slh_verify_internal` parity and asserting framing occurs exactly once via a negative control), while full end-to-end `HashSLH-DSA` `0x01`/`OID_DER`/`PH(M)` conformance is independently validated by the official NIST ACVP FIPS 205 vectors in Section 5.2.
- **Hostile Mutations:** Single-bit flips in `R`, `SIG_FORS`, `SIG_HT`, `PK.seed`, `PK.root`, `ctx`, and `M`; truncated and oversized keys/signatures; cross-parameter-set verification (`128s` key with `128f` sig, `SHA2` key with `SHAKE` sig) -- all must reject cleanly.

### 5.2 Official NIST ACVP FIPS 205 KAT Vectors and Local Boundary Tests

`tests/crypto/slhdsa_test.aln` (distinct from the existing HPKE-only [`tests/crypto/pqc_slhdsa_hpke_test.aln`](../../../tests/crypto/pqc_slhdsa_hpke_test.aln); wired into [`tests/run_pkg_test.aln`](../../../tests/run_pkg_test.aln) and [`tests/crypto/run_verify_crypto.aln`](../../../tests/crypto/run_verify_crypto.aln)) separates three clearly labeled test corpora:

1. **Official NIST ACVP-Server FIPS 205 Vectors (provenance-pinned):** Curated test vectors extracted verbatim from the official NIST `usnistgov/ACVP-Server` FIPS 205 release (`SLH-DSA-keyGen-FIPS205`, `SLH-DSA-sigGen-FIPS205`, `SLH-DSA-sigVer-FIPS205`), recording exact upstream release tag, prompt/expected JSON SHA-256 digests, and `tgId`/`tcId` case IDs in the test header. Covers all 12 parameter sets across **Pure (`external`)**, **Pre-Hash (`preHash` with `OID_DER` + `PH(M)`)**, and **Internal (`internal`)** interfaces, both deterministic and hedged.
   - **Exact 8-value ACVP `PreHash` subset & explicit skip accounting:** Alien's `PreHash` ADT covers the 8 algorithms `SHA2-256`, `SHA2-384`, `SHA2-512`, `SHA3-256`, `SHA3-384`, `SHA3-512`, `SHAKE-128`, and `SHAKE-256`. ACVP vectors using weak pairings within those 8 algorithms (for example `SHA2-256` with `256s`) are executed via `slh-hash-sign-internal-allow-weak` and `slh-hash-verify-internal-allow-weak` while verifying the default `slhdsa-hash-*` API rejects them. For ACVP vectors using the 4 unsupported pre-hash algorithms (`SHA2-224`, `SHA2-512/224`, `SHA2-512/256`, `SHA3-224`), the ACVP runner MUST log and count every skipped `tcId` with its explicit reason so zero vectors are silently dropped.
2. **Local Boundary, Codec and Failure-Mode Vectors:**
   - Direct unit tests for MSB-first `base_2b` (`X = 0x80 0x00, b = 14 -> 8192`, 40-byte FORS digest), `H_msg` byte-rounded split and `idx_leaf mod 2^{h'}`, FORS global index `i * 2^a + idx_i`, `setTypeAndClear` zeroing + address restoration, and `ht_verify` recurrence.
   - Split-64 `TreeIdx` boundary vectors with maximal halves (`hi = 2^32 - 1, lo = 2^32 - 1`), bit 62 set (`128f`/`192f`), and bit 63 set (`256f`).
   - Message-size boundary tests: successful sign/verify at `|M| = 67,100,000` (`SLHDSA-MAX-MSG-BYTES`) with BOTH `|ctx| = 0` (`|M'| = 67,100,002`) and `|ctx| = 255` (`|M'| = 67,100,257`), rejection (`Err`/`false`, zero panic) at `|M| = 67,100,001` and internal `|M'| = 67,100,258` (`SLHDSA-MAX-MPRIME-BYTES + 1`), plus `SLHDSA-MAX-HASH-MSG-BYTES` boundary checks across one-shot, expanded, internal, and pre-hash APIs.
   - Pre-hash security-strength acceptance and rejection tests (e.g., `PhSha256` accepted on `128s`/`128f`, rejected on `192*`/`256*`; `PhSha384` accepted on `128*`/`192*`, rejected on `256*`; `PhSha512` accepted on all 12).
   - Safe-by-default raw-key validation tests: `slhdsa-expand-sk` root-mismatch rejection vs `slhdsa-expand-sk-unchecked`, a cross-parameter-set raw-key test verifying that passing a `SLH-DSA-SHA2-128s` raw `SK` to `slhdsa-sign SlhSha2_128f` is rejected (`Err`), and a two-position `0x01 0x01` `PK.root` flip regression for `ct/ct-eq`.
3. **OpenSSL 3.5.9 Differential Cases:** Run via `tests/crypto/diff_slhdsa_openssl.aln` (Section 5.1).

### 5.3 Cross-Target, Test-Time Budget and Import-Size Verification

- **Two-tier test-time budget (`--fast` vs `--full`):** Slow `s`-variant keygen and signing (`128s`/`192s`/`256s`) are expensive under interpreters/emulators (`qemu-aarch64`, `wasm32`, `GC64K`).
  - `--fast` (default in `make test-lib-fast`, target `< 15 s` on native x86-64, verified by a Wave 1 timing check): tests all 6 `f`-variants end-to-end (keygen, sign, verify), verifies pinned official `s`-variant ACVP keygen/sign/verify KATs (zero live `s`-variant keygen except `128s` single-shot sign/verify), and runs all codec/boundary/rejection tests.
  - `--full` (`make verify-crypto` and release gates): exercises live keygen + sign + verify across all 6 `s`-variants and all 6 `f`-variants (all 12 parameter sets), across `-O1`, `-O2`, `GC64K`, `ALIEN_NO_HW_PQC=1`, `ALIEN_NO_HW_SHA=1`, AArch64 (`qemu-aarch64`, reporting `[SKIP]` if absent), and `wasm32-wasi`/`wasm32-web`.
- **Import-size and zero-bloat budget:**
  - Verify `0 B` delta on binaries that do not import `crypto_slhdsa` (e.g., Web Live remains under its existing `819,200 B` ceiling in `crypto_footgun_audit.aln`).
  - Measure and ratchet actual stripped native x86-64 and `--wasm-strip` binary size of a minimal driver that **imports** `crypto_slhdsa` (confirming dead-code elimination trims unused `lib/crypto.aln` exports when pulling `crypto/hmac-sha512`).

### 5.4 Benchmark Methodology (`bench/crypto/`)

Extends [`bench/crypto/run.aln`](../../../bench/crypto/run.aln), [`bench/crypto/alien_arm.aln`](../../../bench/crypto/alien_arm.aln), [`bench/crypto/baseline_openssl.c`](../../../bench/crypto/baseline_openssl.c), and [`bench/crypto/baseline_go.go`](../../../bench/crypto/baseline_go.go) under the invariants of [`bench/crypto/README.md`](../../../bench/crypto/README.md):

- **Timer boundary separated from setup (fairness invariant):** For SLH-DSA sign and verify workloads, both `alien_arm.aln` and `baseline_openssl.c` perform one-time setup (keygen, key expansion via `slhdsa-expand-sk`/`-pk` vs OpenSSL `EVP_PKEY`, and reference-signature generation for verify workloads) **before** starting the timer, so a slow `128s` signing call never contaminates `verify` ops/s. Identical message/context inputs and deterministic signing (`opt_rand = PK.seed` / `deterministic=1`) are pinned across both arms; verify checks return status fail-closed inside the timed loop.
- **Go arm parity (`baseline_go.go`):** Because the Go standard library does not ship FIPS 205 SLH-DSA, `bench/crypto/baseline_go.go` emits `SKIP` lines for every SLH-DSA workload in exact order so `bench/crypto/run.aln` `cmp-vlines` passes without a workload-count mismatch.
- **Pinned, interleaved, bit-exact:** `taskset -c <cpu-pin>`, 5 interleaved rounds with rotating arm order, median ops/s and IQR% reported. Every workload prints `<workload>/<iters>=<SHA-256>` in `verify`; any digest mismatch aborts before timing.
- **Benchmark workloads (14 workloads covering Cat 1 `f`/`s` and Cat 5 `256f` across both SHAKE and SHA2):**
  - **Category 1 fast:** `slhdsa_shake_128f_keygen` (100), `slhdsa_shake_128f_sign` (20), `slhdsa_shake_128f_verify` (200); `slhdsa_sha2_128f_keygen` (100), `slhdsa_sha2_128f_sign` (20), `slhdsa_sha2_128f_verify` (200)
  - **Category 1 small:** `slhdsa_shake_128s_sign` (5), `slhdsa_shake_128s_verify` (500); `slhdsa_sha2_128s_sign` (5), `slhdsa_sha2_128s_verify` (500)
  - **Category 5 fast (directly benchmarks SHA-512 Cat 3/5 path & SHAKE-256):** `slhdsa_shake_256f_sign` (10), `slhdsa_shake_256f_verify` (100); `slhdsa_sha2_256f_sign` (10), `slhdsa_sha2_256f_verify` (100)

---

## 6. Phased Wave Delivery Plan

- **Wave 1 -- Pure Core 12-Set Library, Official ACVP KATs and OpenSSL 3.5.9 Interop:**
  - Fix both `xor-const-loop` and `bytes-xor-loop` in [`lib/crypto.aln`](../../../lib/crypto.aln) to use CT-summarized `strbuf-new` + `strbuf-push-byte!` + `strbuf-to-str` instead of `bytes-byte` + `bytes-concat`, eliminating the `rt_d_byte_strs` lookup leak across all `crypto/hmac-sha512`, `crypto/hmac-sha256`, and HKDF/PBKDF2 callers; verify zero regressions via the existing RFC 4231 HMAC-SHA-256/512 and HKDF regression tests ([`tests/crypto/wycheproof_corpus_test.aln`](../../../tests/crypto/wycheproof_corpus_test.aln) and [`tests/crypto/diff_openssl_fuzz.aln`](../../../tests/crypto/diff_openssl_fuzz.aln)).
  - Implement the acyclic pure core `lib/crypto_slhdsa_hash.aln`, `lib/crypto_slhdsa_internal.aln`, and `lib/crypto_slhdsa.aln` (`--caps none --strict-types`, `<= 2,000` LOC/file, `<= 150` LOC/fn, zero AIR/runtime changes, reusing `crypto/hmac-sha512` and `ct/ct-eq`, avoiding 1-byte secret strings, using nested binary `cat` on every secret concatenation, constant-length `sub` (`16`/`24`/`32`) and boundary `sk-fn` unwrapping, enforcing `SLHDSA-MAX-MSG-BYTES` / `SLHDSA-MAX-MPRIME-BYTES` / `SLHDSA-MAX-HASH-MSG-BYTES`, weak-prehash rejection, and safe-by-default `PK.root` validation in `slhdsa-expand-sk` and all raw-`str` one-shot signing entrypoints).
  - Run a Wave 1 `--ct-check` test on Kernel 1 `slhdsa-prf-msg` for SHA2 Cat 3/5 (plus a negative control restoring `bytes-byte`), and measure actual TreeHash scratch allocation and `--fast` wall-clock budget (`< 15 s`).
  - Land `tests/crypto/slhdsa_test.aln` (official provenance-pinned NIST ACVP FIPS 205 vectors for Pure, Pre-Hash with explicit 8-value subset + logged/counted skips for the 4 unsupported algorithms, and Internal + local boundary/codec/failure-mode tests including `|M| = 67,100,000` with `|ctx| in {0, 255}` and `67,100,001`/`67,100,258` rejections, and cross-parameter raw-key rejection `128s -> 128f` with `--fast`/`--full` tiers) and `tests/crypto/diff_slhdsa_openssl.aln` (wired into `run_verify_crypto.aln`, using `"test-entropy"` + control test and `message-encoding=0` pre-framed cross-check).
  - Verify `-O1`/`-O2`/GC64K, AArch64 (`qemu-aarch64`), `wasm32`, `crypto_footgun_audit.aln` (exact `lib/crypto_slhdsa.aln`-only import allowlist for `crypto_slhdsa_internal` across `lib/` + negative-control self-test), and import-size + zero-bloat checks.
- **Wave 2 -- 4x Keccak & SHA2 Throughput Optimization and Benchmarks:**
  - Add 4-lane AVX2 `bytes-keccak-xof4x` batching across WOTS+ chains, FORS leaf sweeps, and XMSS TreeHash (calling `bytes-keccak-xof4x` directly with nested binary `cat` on secret `PRF4` paths, and with the Section 3.2 short-squeeze fallback if 800-B state overhead dominates).
  - Profile SHA2 Cat 1 (`128f`, `128s`) and Cat 5 (`256f`) against OpenSSL 3.5.9; execute the Section 3.3 midstate gate if SHA2 trails OpenSSL (with Stage-2 == Stage-3 fixed-point, `make templates-check`, `--ct-leaf`, and cross-target parity gates).
  - Wire all 14 SLH-DSA workloads into `bench/crypto/{run.aln,alien_arm.aln,baseline_openssl.c,baseline_go.go}` with setup separated from timing, verify bit-exact SHA-256 parity with OpenSSL 3.5.9, and publish pinned measurements in [`bench/crypto/README.md`](../../../bench/crypto/README.md).
- **Wave 3 -- Formal Proofs, CT-Taint, `SecretBuf`, X.509 and AlienOS Boot Integration:**
  - Land `bench/verify/crypto/SlhDsaProofs.lean` (`0 sorry`, 100% `#print axioms` audited, including big-endian `base_2b` bit-stream semantics and pre-masked `TreeIdx` fixnum refinement) wired into `Makefile` `verify-crypto`.
  - Add CT-taint summaries (if needed) in [`tools/ir_verify/xa_irv_ct_air.aln`](../../../tools/ir_verify/xa_irv_ct_air.aln) and the 4-kernel per-layer staged CT-taint probes (`slhdsa-prf-msg`, `slhdsa-fors-sign`, `slhdsa-xmss-sign-layer`, and `slhdsa-xmss-node` / `slhdsa-wots-pk-from-sk`, plus kernel-level negative controls injecting a secret-dependent branch/index into each of `slhdsa-prf-msg`, `slhdsa-fors-sign`, and `slhdsa-xmss-sign-layer`, with the thin outer hypertree-threading glue audited by code review against the three Section 4.1 output-recoverability bridges) on x86-64 and AArch64 (`-O1`/`-O2`), plus SLH-DSA hostile-input cases in [`tests/crypto/adversarial_cve_suite.aln`](../../../tests/crypto/adversarial_cve_suite.aln).
  - Land `lib/crypto_slhdsa_secret.aln` (`SecretBuf` + `csprng-bytes` wrappers), wire its exclusion invariant + source-only/`--caps`/negative-control tests in [`tests/crypto/crypto_footgun_audit.aln`](../../../tests/crypto/crypto_footgun_audit.aln), and add typed key wrappers in [`lib/crypto_safe.aln`](../../../lib/crypto_safe.aln).
  - Add FIPS 205 OIDs (`2.16.840.1.101.3.4.3.20`..`.31`), SPKI, and PKCS#8 codecs in [`lib/x509_pqc.aln`](../../../lib/x509_pqc.aln) (verified against OpenSSL 3.5.9 X.509), update [`docs/designs/crypto/crypto-audit-scope.md`](crypto-audit-scope.md), and add an optional SLH-DSA root-anchor signing profile for AlienOS boot packages (`AOSU1`/`AOSV1`).
