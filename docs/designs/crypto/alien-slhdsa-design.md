<p><img src="../../assets/alien-logo.svg" alt="Alien logo" width="44"></p>

# Alien SLH-DSA: Pure Zero-Dependency FIPS 205 Stateless Hash-Based Signatures (Design)

- **Status:** approved (unanimous 3-way adversarial design review, 0C/0H/0M; see [`docs/design-review.md`](../../design-review.md)).
- **Scope:** [`lib/secret_mods/crypto_slhdsa_hash.aln`](../../../lib/secret_mods/crypto_slhdsa_hash.aln), [`lib/secret_mods/crypto_slhdsa_internal.aln`](../../../lib/secret_mods/crypto_slhdsa_internal.aln), [`lib/secret_mods/crypto_slhdsa.aln`](../../../lib/secret_mods/crypto_slhdsa.aln), Wave 1 CT fix in [`lib/crypto.aln`](../../../lib/crypto.aln) (Section 4.1 invariant 3).
  - Opt-in Wave 3 [`lib/secret_mods/crypto_slhdsa_secret.aln`](../../../lib/secret_mods/crypto_slhdsa_secret.aln), [`tests/crypto/pqc/slhdsa_test.aln`](../../../tests/crypto/pqc/slhdsa_test.aln), [`tests/crypto/openssl_diff/diff_slhdsa_openssl.aln`](../../../tests/crypto/openssl_diff/diff_slhdsa_openssl.aln), [`bench/crypto/`](../../../bench/crypto/) additions (Section 5.4), [`bench/verify/crypto/SlhDsaExtracted.lean`](../../../bench/verify/crypto/SlhDsaExtracted.lean) and [`bench/verify/crypto/SlhDsaExtractedProof.lean`](../../../bench/verify/crypto/SlhDsaExtractedProof.lean).
- **Reuses (read-only in Wave 1):** [`lib/crypto_sha3.aln`](../../../lib/crypto_sha3.aln) (`shake128`, `shake256`, `sha3-256`, `sha3-384`, `sha3-512`, `shake-x4` for public `F4`/`H4`/`T_l4` paths, `x4-out`), [`lib/ct.aln`](../../../lib/ct.aln) (`ct-eq`), [`lib/result.aln`](../../../lib/result.aln) (`Result`, `Ok`, `Err`), builtins `sha256`, `hmac-sha256`, `bytes-sha384`, `bytes-sha512`, `bytes-keccak-sponge`, `bytes-keccak-xof4x`, and `lib/crypto.aln` `hmac-sha512` (after the CT fix).
  - Wave 3 also reuses [`lib/secret_mods/crypto_secret.aln`](../../../lib/secret_mods/crypto_secret.aln) (`csprng-bytes`, `SecretBuf`), [`lib/crypto_safe.aln`](../../../lib/crypto_safe.aln), [`lib/pki_mods/x509_pqc.aln`](../../../lib/pki_mods/x509_pqc.aln).
- **Compiler / AIR impact:** none in Wave 1; Wave 2 may add a narrow SHA-2 midstate runtime helper gated on profiling against OpenSSL 3.5.9 (Section 3.3); Wave 3 adds audited CT-taint summaries in [`tools/ir_verify/xa_irv_ct_air.aln`](../../../tools/ir_verify/xa_irv_ct_air.aln) if any `u8-vec` / `bytes-from-tvec` / `strbuf-push-str` helper is used on a CT-checked path (Section 4.2).

## Contents

1. [Goals, Threat Model and Non-Goals](#1-goals-threat-model-and-non-goals)
2. [Parameter Sets, Byte Layouts and Public API / ABI](#2-parameter-sets-byte-layouts-and-public-api--abi)
3. [Architecture and Performance Plan](#3-architecture-and-performance-plan)
4. [Security, Constant-Time and Formal Assurance Plan](#4-security-constant-time-and-formal-assurance-plan)
5. [Verification, Interoperability and Benchmark Plan](#5-verification-interoperability-and-benchmark-plan)
6. [Phased Wave Delivery Plan](#6-phased-wave-delivery-plan)

## 1. Goals, Threat Model and Non-Goals

### 1.1 Goals

- **Complete the NIST Post-Quantum Triad:** FIPS 205 SLH-DSA (SPHINCS+) joins FIPS 203 ML-KEM ([`lib/crypto_mlkem.aln`](../../../lib/crypto_mlkem.aln)) and FIPS 204 ML-DSA ([`lib/crypto_mldsa.aln`](../../../lib/crypto_mldsa.aln)) under one `--caps none --strict-types` architecture; security rests only on symmetric hash properties, a conservative hedge for long-lived trust anchors (AlienOS boot packages `AOSU1`/`AOSV1`, offline CA roots, release signing; signatures `7.67 KiB` to `48.7 KiB`).
- **Full FIPS 205 Coverage:** all 12 sets (`SLH-DSA-SHA2-{128,192,256}{s,f}`, `SLH-DSA-SHAKE-{128,192,256}{s,f}`), Pure `SLH-DSA` (Section 10.2.1, `0..255`-byte contexts) and Pre-Hash `HashSLH-DSA` (Section 10.2.2, enforced `>= 8n`-bit strength), deterministic and hedged (`addrnd`) signing, and explicit `3n`-byte seed keygen for ACVP KAT determinism.
- **Strict Zero-Bloat and Modularity:** core compiles under `--caps none --strict-types` (statically zero `!io`, `!fs-ro`, `!fs`, `!net`, `!exec`, `!ffi`, `!actors`, `!try`); `0 B` added to binaries not importing `crypto_slhdsa`, import-size budget for importers (Section 5.3); `lib/**/*.aln <= 2,000 LOC`, every function `<= 150 LOC`, target `<= 80-100 LOC`. Acyclic pure core `crypto_slhdsa_hash` <- `crypto_slhdsa_internal` <- `crypto_slhdsa`:
  - `lib/secret_mods/crypto_slhdsa_hash.aln` (~450 LOC): parameter table, `ADRS`/`ADRS^c` codecs, `TreeIdx`, `base_2b` (Section 2.5), `H_msg` / `PRF` / `PRF_msg` / `F` / `H` / `T_l` for SHAKE and SHA2 (Cat 1 and Cat 3/5), `MGF1-SHA-256` / `MGF1-SHA-512`, 4-way batched SHAKE helpers.
  - `lib/secret_mods/crypto_slhdsa_internal.aln` (~550 LOC, internal/ACVP core; imports `crypto_slhdsa_hash`, `ct`, `result`): WOTS+, iterative TreeHash XMSS, Hypertree, FORS, `ct/ct-eq` root comparison; exports only raw-`str` entrypoints (never `SlhSigningKey`/`SlhVerifyKey`, Section 2.4).
  - `lib/secret_mods/crypto_slhdsa.aln` (~350 LOC, public API): opaque keys with UNEXPORTED constructors and secret accessors, Pure (`0x00`) / Pre-Hash (`0x01`) framing, `>= 8n`-bit pre-hash strength, `SLHDSA-MAX-MSG-BYTES` / `SLHDSA-MAX-HASH-MSG-BYTES`, safe-by-default `PK.root` validation.
- **Competitive Native Performance (`#1` vs OpenSSL 3.5.9 Target on Benchmarked Sets):** 4-lane AVX2 `bytes-keccak-xof4x` batching on SHAKE sets (Section 3.2), pre-padded `PK.seed` blocks plus Wave 2 midstate gate on SHA2 sets (Section 3.3), benchmarked on Cat 1 (`128f`, `128s`) and Cat 5 (`256f`) (Section 5.4).

### 1.2 Threat Model

- **Hostile untrusted inputs and explicit message-size caps:** attackers may supply arbitrary malformed keys, signatures, contexts, or messages; every public entrypoint validates lengths, parameter tags, `|ctx| <= 255`, pre-hash strength, and these ceilings before any concatenation or hash loop, failing closed via `Err` or `false` (zero panics, zero OOB reads):
  - `SLHDSA-MAX-MSG-BYTES = 67,100,000` B (public Pure `M`); `SLHDSA-MAX-HASH-MSG-BYTES = 67,108,000` B (Pre-Hash; `PH(M)` hashes `M` once and `M'` is at most `332` B).
  - `SLHDSA-MAX-MPRIME-BYTES = 67,100,257` B (`SLHDSA-MAX-MSG-BYTES + 257`) for internal `M'` (`0x00 || toByte(|ctx|, 1) || ctx || M`), leaving `8,607` B below the `67,108,864`-byte concat cap in [`src/air/rt/xa_air_rt_core.aln`](../../../src/air/rt/xa_air_rt_core.aln) for `R || PK.seed || PK.root` (`<= 96` B) plus the 128-byte HMAC-SHA-512 ipad.
- **Explicit memory-complexity separation:** TreeHash scratch `O(h' + a)` (Section 3.4); signature `O(|SIG|)` (`7,856` B to `49,856` B, one pre-sized `!strbuf`); Pure-mode framing `O(|M|)` (two allocations, `M' = prefix || M` and `R || PK.seed || PK.root || M'`, so multi-megabyte images should use `HashSLH-DSA` or stay below `SLHDSA-MAX-MSG-BYTES`); host OOM is outside the pure API's `Result` boundary.
- **Local timing and cache side channels (native x86-64 and AArch64 only):** a signing observer learns nothing about `SK.seed`, `SK.prf`, `addrnd`, or unreleased WOTS+/FORS private leaves beyond the released `SIG` (Section 4.1). Per [`docs/designs/crypto/crypto-audit-scope.md`](crypto-audit-scope.md) Sections 5 and 8, `wasm32` has no MIR CT-taint analysis and no CT claim.
- **Memory disclosure and process-boundary scope (audit-scope Section 8):** pure `--caps none` keys hide secret bytes behind closures (print/log-safe); Wave 3 `lib/secret_mods/crypto_slhdsa_secret.aln` keeps `SK.seed || SK.prf` in non-moving wipeable `SecretBuf` (`MADV_DONTDUMP`, `MADV_WIPEONFORK`, best-effort `mlock(2)`, fence-backed `ffi-zeroize!`); intermediate GC `str` values from pure hashing are dropped, not wiped (documented, never overstated).

### 1.3 Non-Goals

- **No FIPS 140-3 or Common Criteria validation claim** (internally assured only); **no stateful hash-based schemes (LMS / HSS / XMSS-MT)** (state-reuse hazards); **no non-standard or pre-FIPS SPHINCS+ variants** (Haraka, SHA-256-simple/robust Round 3 tweakables, `lg_w != 4`).
- **No TLS 1.3 handshake leaf-certificate signing in v1** (signature size, slow `s` signing): Wave 3 adds X.509 SPKI/PKCS#8 for root/code-signing certificates; TLS integration is deferred unless explicitly requested.

## 2. Parameter Sets, Byte Layouts and Public API / ABI

### 2.1 All 12 Standardized FIPS 205 Parameter Sets

All sets fix `lg_w = 4` (`w = 16`): `len_1 = 2*n`, `len_2 = floor(log2(len_1 * 15) / 4) + 1 = 3` (since `32*15 = 480`, `48*15 = 720`, and `64*15 = 960` all lie in `[256, 4096)`), `len = len_1 + 3`; `m = ceil(k*a / 8) + ceil((h - h') / 8) + ceil(h' / 8)`; `PK` is `2*n` B, `SK` `4*n` B, signature `(1 + k*(1 + a) + h + d*len)*n` B. Values match FIPS 205 Table 2, cross-verified byte-for-byte against live OpenSSL 3.5.9 (constructors from Section 2.4):

- **`SLH-DSA-SHA2-128s` (`SlhSha2_128s`, OID `"2.16.840.1.101.3.4.3.20"`) and `SLH-DSA-SHAKE-128s` (`SlhShake_128s`, OID `"2.16.840.1.101.3.4.3.26"`):** category 1 (128-bit); `n = 16`, `h = 63`, `d = 7`, `h' = 9`, `a = 12`, `k = 14`, `len = 35` (`32 + 3`), `m = 30` (`21 + 7 + 2`); `PK = 32 B`, `SK = 64 B`, `SIG = 7,856 B` (`7.67 KiB`).
- **`SLH-DSA-SHA2-128f` (`SlhSha2_128f`, OID `"2.16.840.1.101.3.4.3.21"`) and `SLH-DSA-SHAKE-128f` (`SlhShake_128f`, OID `"2.16.840.1.101.3.4.3.27"`):** category 1 (128-bit); `n = 16`, `h = 66`, `d = 22`, `h' = 3`, `a = 6`, `k = 33`, `len = 35` (`32 + 3`), `m = 34` (`25 + 8 + 1`); `PK = 32 B`, `SK = 64 B`, `SIG = 17,088 B` (`16.7 KiB`).
- **`SLH-DSA-SHA2-192s` (`SlhSha2_192s`, OID `"2.16.840.1.101.3.4.3.22"`) and `SLH-DSA-SHAKE-192s` (`SlhShake_192s`, OID `"2.16.840.1.101.3.4.3.28"`):** category 3 (192-bit); `n = 24`, `h = 63`, `d = 7`, `h' = 9`, `a = 14`, `k = 17`, `len = 51` (`48 + 3`), `m = 39` (`30 + 7 + 2`); `PK = 48 B`, `SK = 96 B`, `SIG = 16,224 B` (`15.8 KiB`).
- **`SLH-DSA-SHA2-192f` (`SlhSha2_192f`, OID `"2.16.840.1.101.3.4.3.23"`) and `SLH-DSA-SHAKE-192f` (`SlhShake_192f`, OID `"2.16.840.1.101.3.4.3.29"`):** category 3 (192-bit); `n = 24`, `h = 66`, `d = 22`, `h' = 3`, `a = 8`, `k = 33`, `len = 51` (`48 + 3`), `m = 42` (`33 + 8 + 1`); `PK = 48 B`, `SK = 96 B`, `SIG = 35,664 B` (`34.8 KiB`).
- **`SLH-DSA-SHA2-256s` (`SlhSha2_256s`, OID `"2.16.840.1.101.3.4.3.24"`) and `SLH-DSA-SHAKE-256s` (`SlhShake_256s`, OID `"2.16.840.1.101.3.4.3.30"`):** category 5 (256-bit); `n = 32`, `h = 64`, `d = 8`, `h' = 8`, `a = 14`, `k = 22`, `len = 67` (`64 + 3`), `m = 47` (`39 + 7 + 1`); `PK = 64 B`, `SK = 128 B`, `SIG = 29,792 B` (`29.1 KiB`).
- **`SLH-DSA-SHA2-256f` (`SlhSha2_256f`, OID `"2.16.840.1.101.3.4.3.25"`) and `SLH-DSA-SHAKE-256f` (`SlhShake_256f`, OID `"2.16.840.1.101.3.4.3.31"`):** category 5 (256-bit); `n = 32`, `h = 68`, `d = 17`, `h' = 4`, `a = 9`, `k = 35`, `len = 67` (`64 + 3`), `m = 49` (`40 + 8 + 1`); `PK = 64 B`, `SK = 128 B`, `SIG = 49,856 B` (`48.7 KiB`).

### 2.2 Exact Byte Layouts (FIPS 205 Sections 9 and 10)

- **Seed input to `slhdsa-keygen-from-seed` (`3*n` B):** `SK.seed (n B) || SK.prf (n B) || PK.seed (n B)` (FIPS 205 Algorithm 18 `slh_keygen_internal`). **Public Key `PK` (`2*n` B):** `PK.seed (n B) || PK.root (n B)`. **Secret Key `SK` (`4*n` B):** `SK.seed (n B) || SK.prf (n B) || PK.seed (n B) || PK.root (n B)`.
- **Safe-by-default key validation:** `slhdsa-expand-sk` checks exact length `4*n`, recomputes `PK.root = xmss_node(SK.seed, 0, h', PK.seed, ADRS(layer = d - 1))`, and compares it to `SK[3n..4n)` with `ct/ct-eq`, rejecting corrupted or mismatched-root keys.
  - Raw-`str` one-shot signers (`slhdsa-sign`, `slhdsa-sign-deterministic`, `slhdsa-hash-sign`, `slhdsa-hash-sign-deterministic`) validate `PK.root` the same way before calling `slhdsa-sign-expanded*`, preventing cross-parameter-set WOTS+/FORS key reuse.
  - This costs one `h'`-height XMSS tree per raw call, so high-throughput and benchmark callers expand once and reuse `slhdsa-sign-expanded*`, or use `slhdsa-expand-sk-unchecked` (exact length `4*n` only) for pre-authenticated local keys.
- **Signature `SIG` (`sig_bytes` B):** `R` (`n` B, `PRF_msg(SK.prf, opt_rand, M')`) || `SIG_FORS` (`k * (1 + a) * n` B: `k` records, each the revealed FORS secret (`n` B) then its `a`-node auth path (`a * n` B, bottom-up from height `0` to `a - 1`)) || `SIG_HT` (`(h + d * len) * n` B: `d` XMSS signatures for layers `0` through `d - 1`, each a WOTS+ signature (`len * n` B) then its `h'`-node auth path (`h' * n` B, bottom-up from height `0` to `h' - 1`)).

### 2.3 Pure `SLH-DSA` vs Pre-Hash `HashSLH-DSA` and Signing Modes

- **Pure `SLH-DSA` (FIPS 205 Section 10.2.1, Algorithms 22 and 24):** `M' = 0x00 || toByte(|ctx|, 1) || ctx || M`, failing closed when `|ctx| > 255` or `|M| > SLHDSA-MAX-MSG-BYTES`.
- **Pre-Hash `HashSLH-DSA` (FIPS 205 Section 10.2.2, Algorithms 23 and 25):** `M' = 0x01 || toByte(|ctx|, 1) || ctx || OID_DER || PH(M)`, failing closed when `|ctx| > 255` or `|M| > SLHDSA-MAX-HASH-MSG-BYTES`.
  - **Enforced pre-hash security strength (FIPS 205 Section 10.2.2):** default `slhdsa-hash-*` requires `PH` to give at least `8*n` bits of collision and second-preimage resistance, returning `Err` (sign) or `false` (verify) otherwise.
    - Category 1 (`128s`, `128f`, `8n = 128` bits) allows all 8 `PreHash` variants; Category 3 (`192s`, `192f`, `8n = 192` bits) only `>= 192`-bit ones (`PhSha384`, `PhSha512`, `PhSha3_384`, `PhSha3_512`, `PhShake256_512`); Category 5 (`256s`, `256f`, `8n = 256` bits) only `>= 256`-bit ones (`PhSha512`, `PhSha3_512`, `PhShake256_512`).
  - `OID_DER` is the complete DER `OBJECT IDENTIFIER` TLV (tag `0x06`, length byte, content octets) selected strictly from the closed `PreHash` ADT, so callers cannot inject OID bytes or confuse pure (`0x00`) and pre-hash (`0x01`) domains. Variants (algorithm, OID, digest, collision strength):
    - `PhSha256` (`SHA-256`, OID `"2.16.840.1.101.3.4.2.1"`, 32 B, 128-bit); `PhSha384` (`SHA-384`, OID `"2.16.840.1.101.3.4.2.2"`, 48 B, 192-bit); `PhSha512` (`SHA-512`, OID `"2.16.840.1.101.3.4.2.3"`, 64 B, 256-bit); `PhSha3_256` (`SHA3-256`, OID `"2.16.840.1.101.3.4.2.8"`, 32 B, 128-bit).
    - `PhSha3_384` (`SHA3-384`, OID `"2.16.840.1.101.3.4.2.9"`, 48 B, 192-bit); `PhSha3_512` (`SHA3-512`, OID `"2.16.840.1.101.3.4.2.10"`, 64 B, 256-bit); `PhShake128_256` (`SHAKE128(M, 256)`, OID `"2.16.840.1.101.3.4.2.11"`, 32 B, 128-bit); `PhShake256_512` (`SHAKE256(M, 512)`, OID `"2.16.840.1.101.3.4.2.12"`, 64 B, 256-bit).
- **Hedged vs Deterministic Signing (FIPS 205 Algorithm 19 / Section 10.2.1):** hedged (recommended default) uses a fresh `n`-byte `addrnd` from the OS CSPRNG (`opt_rand = addrnd`); deterministic (explicit opt-in `*-deterministic`) uses `opt_rand = PK.seed` per Algorithm 19 `slh_sign_internal` (NOT `0^n`, unlike FIPS 204 ML-DSA).
- **Internal ACVP and Core Kernel Entrypoints Isolated Out of Main Module:** per FIPS 205 Section 9, `slh-keygen-internal`, `slh-sign-internal`, `slh-verify-internal`, `slh-sign-core-expanded`, `slh-verify-core-expanded`, and ACVP-only `slh-hash-sign-internal-allow-weak` / `slh-hash-verify-internal-allow-weak` (raw `str` keys/messages, raw `M'` without `0x00 || |ctx| || ctx` framing) are NOT exported from `lib/secret_mods/crypto_slhdsa.aln`; they live only in `lib/secret_mods/crypto_slhdsa_internal.aln`.
  - [`tests/crypto/crypto_footgun_audit.aln`](../../../tests/crypto/crypto_footgun_audit.aln) enforces an exact allowlist: among all files under `lib/`, ONLY `lib/secret_mods/crypto_slhdsa.aln` may import `crypto_slhdsa_internal` (verified by a named negative-control self-test).

### 2.4 Public Alien Types, Trust Boundary and Function Signatures (`lib/secret_mods/crypto_slhdsa.aln`)

All functions in `lib/secret_mods/crypto_slhdsa.aln` compile with `--caps none --strict-types`. Trust boundary:

- **Compile-time separation and runtime binding:** `SlhSigningKey` and `SlhVerifyKey` are distinct nominal structs (the typechecker rejects one where the other is expected), each binding its `ParamSet` tag at construction and carrying it into every expanded sign/verify call.
- **Raw FIPS wire-encoding limit:** raw `PK` (`2n` B) and `SK` (`4n` B) carry no algorithm identifier (e.g. `SLH-DSA-SHA2-128s` and `SLH-DSA-SHAKE-128f` both have 32-byte `PK`, 64-byte `SK`), so callers of raw-byte APIs or `slhdsa-expand-pk`/`slhdsa-expand-sk` MUST authenticate `ParamSet` metadata externally (e.g. X.509/PKCS#8 OID, Wave 3).
  - The `PK.root` recheck (Section 2.2) detects mismatched secret-key sets with probability `1 - 2^{-8n}`; `slhdsa-expand-pk` and `slhdsa-expand-sk-unchecked` check only byte length.
- **Unexported struct constructors and secret accessors (matching `lib/crypto_safe.aln`):** `make-slhsigningkey`, `slhsigningkey-sk-fn`, `slhsigningkey-pk-pad`, `make-slhverifykey`, `slhverifykey-pk-pad`, `make-slhkeypair` are **UNEXPORTED**; keys come only from `slhdsa-keygen-from-seed`, `slhdsa-expand-sk`, `slhdsa-expand-sk-unchecked`, `slhdsa-expand-pk`, and printing/logging a `SlhSigningKey` or `SlhKeyPair` cannot reveal `SK.seed` or `SK.prf`.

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

Exported API surface of `lib/secret_mods/crypto_slhdsa.aln`:

- **Constants and parameter metadata:** `SLHDSA-MAX-MSG-BYTES` (`67100000`), `SLHDSA-MAX-HASH-MSG-BYTES` (`67108000`); `(slhdsa-param-from-name (name str)) -> (res/Result ParamSet str)` (accepts `"SLH-DSA-SHA2-128s"` .. `"SLH-DSA-SHAKE-256f"`); `(slhdsa-param-name (p ParamSet)) -> str`; `(slhdsa-param-oid (p ParamSet)) -> str` (dotted-decimal `"2.16.840.1.101.3.4.3.20"` .. `"2.16.840.1.101.3.4.3.31"`).
  - `(slhdsa-pk-len (p ParamSet)) -> i64`, `(slhdsa-sk-len (p ParamSet)) -> i64`, `(slhdsa-sig-len (p ParamSet)) -> i64`, `(slhdsa-n (p ParamSet)) -> i64`
- **Key generation, expansion and explicit serialization:**
  - `(slhdsa-keygen-from-seed (p ParamSet) (seed str)) -> (res/Result SlhKeyPair str)` (`len seed == 3*n`, fail-closed otherwise); `(slhdsa-expand-pk (p ParamSet) (pk str)) -> (res/Result SlhVerifyKey str)` (`len pk == 2*n`)
  - `(slhdsa-expand-sk (p ParamSet) (sk str)) -> (res/Result SlhSigningKey str)` (`len sk == 4*n` and `PK.root` recomputed and verified via `ct/ct-eq`); `(slhdsa-expand-sk-unchecked (p ParamSet) (sk str)) -> (res/Result SlhSigningKey str)` (`len sk == 4*n` only; for already-validated local storage)
  - `(slhdsa-keypair-vk (kp SlhKeyPair)) -> SlhVerifyKey`, `(slhdsa-keypair-sk (kp SlhKeyPair)) -> SlhSigningKey`, `(slhdsa-signing-key-param (sk SlhSigningKey)) -> ParamSet`, `(slhdsa-verify-key-param (vk SlhVerifyKey)) -> ParamSet`
  - `(slhdsa-export-pk (vk SlhVerifyKey)) -> str`, `(slhdsa-signing-key-pk (sk SlhSigningKey)) -> str`, `(slhdsa-export-sk (sk SlhSigningKey)) -> str` (explicit raw-byte export for persistence / interop / ACVP)
- **Pure `SLH-DSA` signing and verification** (raw one-shot signers are safe-by-default per Section 2.2, then call the expanded variant):
  - `(slhdsa-sign (p ParamSet) (sk str) (msg str) (ctx str) (addrnd str)) -> (res/Result str str)` (also `len addrnd == n`, `len ctx <= 255`, `len msg <= SLHDSA-MAX-MSG-BYTES`); `(slhdsa-sign-deterministic (p ParamSet) (sk str) (msg str) (ctx str)) -> (res/Result str str)` (`opt_rand = PK.seed`)
  - `(slhdsa-sign-expanded (sk SlhSigningKey) (msg str) (ctx str) (addrnd str)) -> (res/Result str str)`, `(slhdsa-sign-expanded-deterministic (sk SlhSigningKey) (msg str) (ctx str)) -> (res/Result str str)`
  - `(slhdsa-verify (p ParamSet) (pk str) (msg str) (ctx str) (sig str)) -> bool`, `(slhdsa-verify-expanded (vk SlhVerifyKey) (msg str) (ctx str) (sig str)) -> bool`
- **Pre-Hash `HashSLH-DSA` signing and verification (enforcing `>= 8n`-bit pre-hash strength; raw signers safe-by-default):**
  - `(slhdsa-hash-sign (p ParamSet) (ph PreHash) (sk str) (msg str) (ctx str) (addrnd str)) -> (res/Result str str)` (calls `slhdsa-hash-sign-expanded`); `(slhdsa-hash-sign-deterministic (p ParamSet) (ph PreHash) (sk str) (msg str) (ctx str)) -> (res/Result str str)` (calls `slhdsa-hash-sign-expanded-deterministic`)
  - `(slhdsa-hash-sign-expanded (sk SlhSigningKey) (ph PreHash) (msg str) (ctx str) (addrnd str)) -> (res/Result str str)`, `(slhdsa-hash-sign-expanded-deterministic (sk SlhSigningKey) (ph PreHash) (msg str) (ctx str)) -> (res/Result str str)`
  - `(slhdsa-hash-verify (p ParamSet) (ph PreHash) (pk str) (msg str) (ctx str) (sig str)) -> bool`, `(slhdsa-hash-verify-expanded (vk SlhVerifyKey) (ph PreHash) (msg str) (ctx str) (sig str)) -> bool`

Exported API surface of `lib/secret_mods/crypto_slhdsa_internal.aln` (consumed only by `lib/secret_mods/crypto_slhdsa.aln` per `crypto_footgun_audit.aln`):

- `SLHDSA-MAX-MPRIME-BYTES` (`67100257`, i.e., `SLHDSA-MAX-MSG-BYTES + 257`); `(slh-keygen-internal (p ParamSet) (seed str)) -> (res/Result (pair str str) str)` (`len seed == 3*n`; returns `(pk-bytes, sk-bytes)`)
- `(slh-sign-internal (p ParamSet) (sk-bytes str) (msg-prime str) (opt-rand str)) -> (res/Result str str)` (`len sk-bytes == 4*n`, `len opt-rand == n`, `len msg-prime <= SLHDSA-MAX-MPRIME-BYTES`, raw `M'` without `0x00 || |ctx| || ctx`)
- `(slh-verify-internal (p ParamSet) (pk-bytes str) (msg-prime str) (sig str)) -> bool` (`len pk-bytes == 2*n`, `len sig == sig_bytes`, `len msg-prime <= SLHDSA-MAX-MPRIME-BYTES`, raw `M'`)
- `(slh-sign-core-expanded (p ParamSet) (sk-seed str) (sk-prf str) (pk-seed str) (pk-root str) (pk-pad str) (m-prime str) (opt-rand str)) -> (res/Result str str)` and `(slh-verify-core-expanded (p ParamSet) (pk-seed str) (pk-root str) (pk-pad str) (m-prime str) (sig str)) -> bool` (unwrapped kernels; `sk-fn` unwrapped once at the boundary; both validate `len m-prime <= SLHDSA-MAX-MPRIME-BYTES` and reuse cached `pk-pad` / midstate)
- `(slh-hash-sign-internal-allow-weak (p ParamSet) (ph PreHash) (sk-bytes str) (msg str) (ctx str) (opt-rand str)) -> (res/Result str str)`, `(slh-hash-verify-internal-allow-weak (p ParamSet) (ph PreHash) (pk-bytes str) (msg str) (ctx str) (sig str)) -> bool` (ACVP-only weak-prehash entrypoints)

### 2.5 Overflow-Free 61-Bit Fixnum Arithmetic: `TreeIdx`, `base_2b`, and Digest Split

Alien `i64` fixnums are 61-bit signed (`[-2^60, 2^60 - 1]`, 60 non-negative bits), so `idx_tree` (up to 64 bits) and `base_2b` (unmasked accumulation in FIPS 205 Algorithm 4) need fixnum-safe forms:

- **Split-64 `TreeIdx` (`h - h' <= 64`):** `idx_tree` is `54` bits (`128s`/`192s`), `56` bits (`256s`), `63` bits (`128f`/`192f`), or `64` bits (`256f`), so one `i64` would overflow on `128f`, `192f`, `256f`; `lib/secret_mods/crypto_slhdsa_hash.aln` uses two unsigned 32-bit halves:
  ```lisp
  ;; Exact 64-bit unsigned hypertree index: value = hi * 2^32 + lo, with 0 <= hi, lo < 2^32.
  (struct TreeIdx (hi i64) (lo i64))
  ```
  - **Hypertree step (`1 <= h' <= 31`, covering all FIPS 205 `h' in {3, 4, 8, 9}`):** mask `hi` to its low `hp` bits **before** shifting left so every intermediate stays `< 2^32` (28 bits of headroom below `2^60`): `idx_leaf = fxand lo (fx- (fxshl 1 hp) 1)`, `next_lo = fxor (fxshr lo hp) (fxshl (fxand hi (fx- (fxshl 1 hp) 1)) (fx- 32 hp))`, `next_hi = fxshr hi hp`.
  - **ADRS serialization:** bytes `4..7` of 32-byte `ADRS` are always `0x00000000`, bytes `8..11` are `be32(hi)`, bytes `12..15` are `be32(lo)`; in 22-byte `ADRS^c`, bytes `1..4` are `be32(hi)` and bytes `5..8` are `be32(lo)`.
- **MSB-first fixnum-safe `base_2b(X, b, out_len)` (FIPS 205 Algorithm 4):** extracts `out_len` `b`-bit digits (`b = 4` for WOTS+, `b = a in {6, 8, 9, 12, 14}` for FORS) **MSB-first** (e.g. `X = 0x80 0x00`, `b = 14` yields first digit `8192`, never `1`).
  - With state `(total, bits)`: while `bits < b`, `total = fxor (fxshl total 8) (byte X in)` and `bits = fx+ bits 8`; then `bits = fx- bits b`, emit `digit = fxand (fxshr total bits) (fx- (fxshl 1 b) 1)`, and **immediately mask** `total = fxand total (fx- (fxshl 1 bits) 1)`.
  - `bits` before extraction is at most `b + 7 <= 14 + 7 = 21`, so `total` stays `< 2^22` (38 bits below `2^60`), safe even on 40-byte FORS digests (`256f`).
- **Exact byte-rounded `H_msg` digest split (FIPS 205 Algorithms 19 and 20):** `digest = H_msg(R, PK.seed, PK.root, M')` has length `m = ka_bytes + tree_bytes + leaf_bytes`:
  - `ka_bytes = floor((k * a + 7) / 8)`: `md = digest[0 .. ka_bytes)` feeds `base_2b(md, a, k)` for the `k` FORS indices.
  - `tree_bytes = floor((h - h' + 7) / 8)` (`7` or `8` bytes): `tmp_idx_tree = digest[ka_bytes .. ka_bytes + tree_bytes)` is left-padded to 8 bytes if `tree_bytes == 7`, loaded as big-endian 32-bit `(hi, lo)`, and `hi` is masked to `(h - h') - 32` low bits (`fxand hi (fx- (fxshl 1 rem) 1)` when `rem < 32`, unchanged when `rem == 32` in `256f`).
  - `leaf_bytes = floor((h' + 7) / 8)` (`1` or `2` bytes): `tmp_idx_leaf = digest[ka_bytes + tree_bytes .. m)` is decoded big-endian and masked to `h'` low bits (`idx_leaf = fxand raw_leaf (fx- (fxshl 1 hp) 1)`).
- **FORS global leaf index and Hypertree verification recurrence:** FORS (FIPS 205 Algorithms 15-17) writes `i * 2^a + indices[i]` (`fx+ (fxshl i a) idx_i`) to `ADRS.tree_index` for tree `i in [0, k)` and index `indices[i] in [0, 2^a)`.
  - `ht_verify` (FIPS 205 Algorithm 13) starts from `node = PK_FORS` (from `fors_pkFromSig`); for layer `j = 0` through `d - 1` it sets `ADRS(layer = j, tree = idx_tree)`, computes `node = xmss_pkFromSig(idx_leaf, SIG_XMSS[j], node, PK.seed, ADRS)`, and when `j < d - 1` advances `(idx_leaf, idx_tree)` with the `TreeIdx` step; it accepts iff `ct/ct-eq(node, PK.root)` is true.

## 3. Architecture and Performance Plan

### 3.1 Hash Instantiations and ADRS Layouts (FIPS 205 Section 11)

- **32-byte `ADRS` (SHAKE sets):** `0..3`: `layer address` (`be32`); `4..15`: `tree address` (`0x00000000 || be32(hi) || be32(lo)`); `16..19`: `type` (`0 = WOTS_HASH`, `1 = WOTS_PK`, `2 = TREE`, `3 = FORS_TREE`, `4 = FORS_ROOTS`, `5 = WOTS_PRF`, `6 = FORS_PRF`); `20..31`: type-specific fields (`key pair address`, `chain address`/`tree height`, `hash address`/`tree index`).
- **22-byte `ADRS^c` (SHA2 sets, FIPS 205 Section 11.2):** `0`: `ADRS[3]` (low byte of `layer`, valid since `d <= 22 < 256`); `1..8`: `ADRS[8..15]` (`be32(hi) || be32(lo)`); `9`: `ADRS[19]` (`type` in `0..6`); `10..21`: `ADRS[20..31]` (all three 4-byte type-specific fields).
- **`setTypeAndClear` and address restoration invariant:** every type transition zeroes bytes `20..31` of `ADRS` (`10..21` of `ADRS^c`); callers explicitly restore `key_pair_address` and type-specific fields after each transition (e.g. `WOTS_PRF -> WOTS_HASH -> WOTS_PK`, `FORS_PRF -> FORS_TREE -> FORS_ROOTS`, copying `layer`/`tree`/`key_pair` into `skADRS`).
- **SHAKE Instantiations (all 6 SHAKE sets, Section 11.1):** `H_msg(R, PK.seed, PK.root, M') = SHAKE256(R || PK.seed || PK.root || M', 8*m)`; `PRF(PK.seed, SK.seed, ADRS) = SHAKE256(PK.seed || ADRS || SK.seed, 8*n)`; `PRF_msg(SK.prf, opt_rand, M') = SHAKE256(SK.prf || opt_rand || M', 8*n)`; `F / H / T_l(PK.seed, ADRS, M_x) = SHAKE256(PK.seed || ADRS || M_x, 8*n)`.
- **SHA2 Category 1 (`128s`, `128f`, `n = 16`, Section 11.2.1):** `PRF`, `F`, `H`, `T_l` use `sha256` over `PK.seed || toByte(0, 48)` (one 64-byte block) then `ADRS^c || M_x`, truncated to 16 bytes; `PRF_msg = Trunc_16(hmac-sha256(SK.prf, opt_rand || M'))`.
  - `H_msg = MGF1-SHA-256(R || PK.seed || sha256(R || PK.seed || PK.root || M'), m)`; MGF1 appends a **4-byte big-endian counter starting at `0`** (`be32(0), be32(1), ...`): `128s` (`m = 30 <= 32`) uses 1 counter block, `128f` (`m = 34`) uses 2.
- **SHA2 Category 3 and 5 (`192s`, `192f`, `256s`, `256f`, `n = 24` or `32`, Section 11.2.2):** `PRF` and `F` use `sha256` over `PK.seed || toByte(0, 64 - n) || ADRS^c || M_1`; `H` and `T_l` use `bytes-sha512` over `PK.seed || toByte(0, 128 - n) || ADRS^c || M_x`; both truncated to `n` bytes.
  - `PRF_msg = Trunc_n(crypto/hmac-sha512(SK.prf, opt_rand || M'))` (zero duplication, after the Section 4.1 invariant 3 fix); `H_msg = MGF1-SHA-512(R || PK.seed || bytes-sha512(R || PK.seed || PK.root || M'), m)`, same counter, 1 block since `m <= 49 <= 64`.

### 3.2 4-Lane AVX2 Keccak Batching for SHAKE Sets (`#1` vs OpenSSL 3.5.9 Target)

- OpenSSL 3.5.9 runs scalar Keccak-f[1600] per `EVP_MD` call; Alien's AVX2 4-lane builtin `bytes-keccak-xof4x` (exposed as `crypto_sha3/shake-x4` + `crypto_sha3/x4-out`) has a bit-identical portable 4-state fallback on AArch64, `wasm32`, and `ALIEN_NO_HW_PQC=1`.
- Secret `PRF4` paths call `bytes-keccak-xof4x` directly with nested binary `cat` (`rt_str_append2`), never through `crypto_sha3/shake-x4`'s 4-argument variadic `cat`; public `F4`/`H4`/`T_l4` calls reuse `crypto_sha3/shake-x4` (or `shake-x4` is upgraded to nested binary `cat`).
- Wave 2 batches SHAKE256 sites 4-way (same permutation count, up to ~3.5x fewer vectorized permutation **calls**, target confirmed by Wave 2 benchmarks):
  - **WOTS+ public key generation (`wots_genPK`):** all `len` chains (`35`, `51`, `67`) have length `w - 1 = 15`: 1 `PRF4` + 15 `F4` per batch (`9` / `13` / `17` batches). **WOTS+ signing and verification (`wots_sign`, `wots_pkFromSig`):** digits `msg[i]` are public relative to `SIG` (Section 4.1), so 4 chains run in lockstep to `max(steps_0..3)` with per-lane capture.
  - **FORS leaf generation and authentication paths (`fors_sign`):** `2^a` leaves (`64` to `16,384`, multiple of 4 since `a >= 6`), one iterative TreeHash pass yields auth path and root, batching 4 leaves (`PRF4` -> `F4` -> `H2` -> `H1`). **XMSS TreeHash (`xmss_node`, `xmss_sign`):** `2^{h'}` leaves (`8` to `512`, multiple of 4 since `h' >= 3`), one pass yields auth path and root without subtree recomputation, batching WOTS+ chains and height-1/2 `H` 4-way.
  - **Per-call `xof4x` state-allocation note and fallback:** `bytes-keccak-xof4x` returns an 800-byte 4-lane state per call; if that erodes the gain on short `n`-byte (`16`..`32` B) squeezes, fall back to (a) scalar `shake256` where batching is not a net win or (b) a narrow `bytes-keccak-xof4x-n` helper under the Section 3.3 profiling and fixed-point rules.

### 3.3 SHA2 Throughput Plan and Wave 2 Midstate Gate

- **Wave 1 (zero runtime changes):** SHA2 sets call hardware-dispatched `sha256` (x86-64 SHA-NI / AArch64 SHA-2), `hmac-sha256`, `bytes-sha512` (x86-64 BMI2+AVX / AArch64 SHA512H), caching the `PK.seed || toByte(0, B - n)` prefix block in `SlhSigningKey` / `SlhVerifyKey`.
- **Wave 2 Midstate Profiling Gate:** block 0 of `PRF`, `F`, `H`, `T_l` is *always* `PK.seed || toByte(0, B - n)`, so a block-0 midstate removes half the compressions of `PRF`, `F`, `H` and 1 block per `T_l` call:
  - `PRF`/`F`: `64 + 22 + n` = `102`, `110`, or `118` B (`+9` B pad = `111..127 <= 128` B = 2 SHA-256 blocks); Cat 1 `H`: `64 + 22 + 32 = 118` B (`+9` B pad = `127 <= 128` B); Cat 3/5 `H`: `128 + 22 + 2n = 198` or `214` B (`+17` B pad = `215..231 <= 256` B = 2 SHA-512 blocks); `T_l`: `B + 22 + l*n` bytes (`ceil((B + 22 + l*n + pad) / B)` blocks, e.g. 10-18).
  - **Go/No-Go Rule:** after Wave 1, benchmark `SLH-DSA-SHA2-128f`, `SLH-DSA-SHA2-128s`, `SLH-DSA-SHA2-256f` against OpenSSL 3.5.9; if Alien matches or beats it, no runtime change; if it trails, add a minimal general-purpose `bytes-sha256-midstate` / `bytes-sha256-from-midstate` pair (and `bytes-sha512-midstate` / `bytes-sha512-from-midstate` if Cat 5 trails) reusing `rt_sha256_blocks_shani` and `rt_sha512_blocks_hw`, zero new ISA encoders.
  - **Fallback & Gates:** any Wave 2 runtime helper must pass Stage-2 == Stage-3 fixed-point, `make templates-check`, `--ct-leaf`, CT-taint summaries in `tools/ir_verify/xa_irv_ct_air.aln`, and bit-identical x86-64 / AArch64 / `wasm32` / `ALIEN_NO_HW_SHA=1` parity.

### 3.4 Bounded Scratch Buffers and Honest Allocation Model

- **Compact ADRS assembly (CT-compatible in Wave 1):** public `ADRS` (`32` B) / `ADRS^c` (`22` B) are built with CT-summarized `strbuf-push-u32!` / `strbuf-push-byte!` and passed as `str` into secret leaves (`PRF`, `F`); hash builtins (`sha256`, `bytes-sha512`, `bytes-keccak-sponge`) take `str`, so each call still allocates an input `str` (less GC churn, not allocation-free).
- **Iterative TreeHash (zero recursion DoS):** `xmss_node` and `fors_node` use an iterative `(node str, height i64)` stack of depth `h' + 1 <= 10` (XMSS) / `a + 1 <= 15` (FORS): at most `15 * 32 = 480` bytes of node payload plus bounded metadata (measured in Wave 1), `O(h' + a)` scratch and zero call-stack growth on native, mobile, `wasm32`.
- **Pre-sized signature assembly:** one `!strbuf` of exact capacity `sig_bytes` (`7,856` to `49,856` B) receives `R`, `SIG_FORS`, `SIG_HT` in order.

### 3.5 Cross-Target Parity

- **x86-64 Linux:** AVX2 `bytes-keccak-xof4x` + scalar Keccak leaf + SHA-NI `sha256` + BMI2/AVX `bytes-sha512`. **AArch64 Linux (`qemu-aarch64`):** portable 4-state `bytes-keccak-xof4x` + SHA-2 `sha256` + SHA512H `bytes-sha512`.
- **`wasm32-web` and `wasm32-wasi`:** portable scalar Keccak + SHA-256/SHA-512, bit-identical outputs on all 12 sets, `0 B` delta for programs not importing `crypto_slhdsa`.

## 4. Security, Constant-Time and Formal Assurance Plan

### 4.1 Constant-Time Analysis and Per-Layer Staged CT-Probe Contract

CT applies strictly to **native x86-64 and AArch64** (`wasm32` has no MIR CT analysis; audit-scope Sections 5 and 8).
Because `--ct-check <fn>:<i,j,...>` marks only function parameters, hash CT summaries propagate input taint into outputs, and `--ct-declassify` permits only constant-return-tail result-selection branches (never clearing taint on returned bytes), SLH-DSA uses a **4-kernel per-layer staged CT-probe architecture** split at the `R`, `PK_FORS`, and XMSS `root_j` output-recoverability boundaries (FIPS 205 Sections 4 and 11):

- **Strictly secret values:** `SK.seed` (`n` B), `SK.prf` (`n` B), `addrnd` (`n` B), and unreleased WOTS+ / FORS private leaves returned by `PRF(PK.seed, SK.seed, ADRS)` before being hashed into public chains or leaves. Each kernel's `--ct-check` proves zero secret-dependent branches, memory loads, or addresses.
- **Kernel 1 (`slhdsa-prf-msg`):** secret `sk-prf`, `addrnd`; public `pk-seed`, `m-prime`; -> `R`, across SHAKE, SHA2 Cat 1 (`hmac-sha256`), SHA2 Cat 3/5 (`crypto/hmac-sha512`).
- **Audited recoverability bridge 1 (`R` -> digest & indices):** `R` is `SIG[0..n)`; with `M'`, `PK.seed`, `PK.root`, an observer recovers `H_msg(R, PK.seed, PK.root, M')`, `md`, `idx_tree`, `idx_leaf`, and FORS indices `base_2b(md, a, k)`, so they are public relative to `SIG`.
- **Kernel 2 (`slhdsa-fors-sign`):** secret `sk-seed`; public `pk-seed`, `md`, `idx-tree`, `idx-leaf`; -> `SIG_FORS`, `PK_FORS` (FORS secret derivation, 4x batched leaf sweeps, TreeHash auth-path selection).
- **Audited recoverability bridge 2 (`PK_FORS` -> layer-0 WOTS+ message):** `PK_FORS = fors_pkFromSig(SIG_FORS, md, PK.seed, ADRS)` is recoverable from `SIG`, hence public.
- **Kernel 3 (`slhdsa-xmss-sign-layer`):** secret `sk-seed`; public `pk-seed`, `msg-node`, `layer`, `idx-tree`, `idx-leaf`; -> `SIG_XMSS_j` (WOTS+ signature + `h'`-node auth path) and `root_j` (4x batched WOTS+ lane capture, TreeHash path selection).
- **Audited recoverability bridge 3 (`root_j` -> layer `j+1` WOTS+ message):** `root_j = xmss_pkFromSig(SIG_XMSS_j, msg_node_j, PK.seed, ADRS)` is recoverable from `SIG`, so `msg_node_{j+1} = root_j` and its message/checksum digits are public.
- **Kernel 4 (`slhdsa-xmss-node` / `slhdsa-wots-pk-from-sk`):** secret `sk-seed`; public `pk-seed`, `layer`, `idx-tree`, `idx-leaf`; -> keygen `PK.root`.
- **Honest verification boundary:** `--ct-check` machine-checks all 4 kernels (plus leaf probes and kernel-level negative controls); the thin hypertree-threading glue passing `R`, `PK_FORS`, `root_j` between kernels is verified by code review against the three bridges (NOT by one unsplit `sign-from-R` probe).

Implementation invariants (by construction and review in Waves 1-2, `--ct-check` on Kernel 1 in Wave 1, machine-checked on all 4 kernels from Wave 3; same scope recorded in `crypto-audit-scope.md`):

1. `SK.seed` enters **only** `PRF(PK.seed, SK.seed, ADRS)` with fixed public input length (`2*n + 32` for SHAKE, `64 + 22 + n` for SHA2).
2. `SK.prf` and `addrnd` enter **only** `PRF_msg(SK.prf, opt_rand, M')` with public length `|M'|`.
3. Secret-handling code **never** builds 1-byte strings from secret bytes (secret-indexed `rt_d_byte_strs` hazard). Wave 1 changes `xor-const-loop` (pad construction in `hmac-sha512` and `hmac-sha256-prep`) and `bytes-xor-loop` in `lib/crypto.aln` from `(bytes-byte (fxxor (byte s i) mask))` + `bytes-concat` to CT-summarized `strbuf-new` + `strbuf-push-byte!` + `strbuf-to-str`, closing the cache channel for all `crypto/hmac-sha512`, `crypto/hmac-sha256`, and HKDF/PBKDF2 callers.
   - Regressions run on the RFC 4231 HMAC-SHA-256/512 and HKDF suites ([`tests/crypto/wycheproof_corpus_test.aln`](../../../tests/crypto/wycheproof_corpus_test.aln), [`tests/crypto/openssl_diff/diff_openssl_fuzz.aln`](../../../tests/crypto/openssl_diff/diff_openssl_fuzz.aln)).
4. `sk-fn` is unwrapped once at the outer `lib/secret_mods/crypto_slhdsa.aln` boundary into explicit `(sk-seed, sk-prf, pk-seed, pk-root)` kernel arguments (no closure calls inside CT-checked functions); `sub` uses only compile-time constant lengths (`16`, `24`, `32` via per-`n` dispatch, never a runtime `n` that could admit length `1` and hit `rt_d_byte_strs` in `rt_b_substring`).
   - Every secret concatenation (3- and 4-part `PRF` / `PRF_msg`, secret `PRF4` into `bytes-keccak-xof4x`) uses nested binary `cat` (`rt_str_append2`), never 3/4-argument variadic `cat` (`rt_b_string_append`).
5. Every WOTS+ secret leaf enters `F` for a public chain step count `msg[i]`, every FORS secret leaf at a public tree/leaf position; no secret byte controls a branch, loop bound, or array index anywhere in keygen or signing.
6. Hash builtins (`sha256`, `hmac-sha256`, `bytes-sha512`, `bytes-keccak-sponge`, `bytes-keccak-xof4x`) are branch-free on data, carry CT summaries in `tools/ir_verify/xa_irv_ct_air.aln`, and have x86-64/AArch64 hardware leaves audited by `alien-ir-verify --ct-leaf`.

### 4.2 CT-Taint Verification, `SecretBuf` and Purity Audit Integration

- **MIR CT-Taint (`alien-ir-verify --ct-check`, Wave 1 Kernel 1 `PRF_msg` + Wave 3 all 4 production kernels):** Wave 1 checks `slhdsa-prf-msg` (SHA2 Cat 3/5 via fixed `crypto/hmac-sha512`) with already-summarized ops (`rt_str_append2`, `strbuf-new`, `strbuf-push-{byte,u16,u32}!`, `strbuf-to-str`, `rt_b_substring` with constant `16`/`24`/`32`); Wave 3 records and enforces invariant 4 plus audited summaries for `u8-vec` / `bytes-from-tvec` / `strbuf-push-str` if used on any CT-checked path.
  - **Per-layer staged probes (AIR-L Level A and post-RA MIR Level B on x86-64 and AArch64, `-O1` and `-O2`):** Kernels 1-4 (Section 4.1) plus leaf probes `slhdsa-prf`, `slhdsa-wots-chain-from-sk`, `slhdsa-fors-skgen`, `ct/ct-eq`; glue between Kernels 1-3 is reviewed against the bridges (no unsplit `sign-from-R` probe, no `--ct-declassify` data declassification).
  - **Negative controls:** Wave 1 restores `bytes-byte` in `hmac-sha512` and confirms `--ct-check` rejects `slhdsa-prf-msg`; Wave 3 injects a secret-dependent branch or secret-indexed lookup into each of `slhdsa-prf-msg`, `slhdsa-fors-sign`, `slhdsa-xmss-sign-layer` (including 4-lane capture and TreeHash path selection) and confirms every mutation is rejected.
- **Secret residue handling (`lib/secret_mods/crypto_slhdsa_secret.aln`, Wave 3):** pure `SlhSigningKey` hides `sk` behind unexported `sk-fn`; `lib/secret_mods/crypto_slhdsa_secret.aln` (`!fs-ro !ffi`) adds `SlhSecretKey` on `SecretBuf` (`ffi-secret-alloc` with `MADV_DONTDUMP`/`MADV_WIPEONFORK`, optional `mlock(2)`, fence-backed `ffi-zeroize!` on `slhdsa-secret-free!`).
  - `slhdsa-keygen-os` / `slhdsa-sign-os` drawing `3*n`-byte seeds and `n`-byte `addrnd` from `csprng-bytes`. **Honest scope:** only `SecretBuf` pages are guaranteed wiped (Section 1.2).
- **Purity & `crypto_slhdsa_internal` import-allowlist invariants (`tests/crypto/crypto_footgun_audit.aln`):** the three pure modules stay in the `--caps none --strict-types` inventory; Wave 3 adds `lib/secret_mods/crypto_slhdsa_secret.aln` (`!ffi !fs-ro`) to the effectful-adapter exclusion list beside `lib/secret_mods/crypto_secret.aln`; the Wave 1 exact allowlist rule is Section 2.3.
  - **Named tests:** (1) Wave 1 negative-control self-test: a synthetic `lib/` module other than `lib/secret_mods/crypto_slhdsa.aln` importing `crypto_slhdsa_internal` fails; (2) `--caps none --strict-types` compile gate over `crypto_slhdsa_hash`, `crypto_slhdsa_internal`, `crypto_slhdsa`; (3) Wave 3 source-only pass confirming `crypto_slhdsa_secret.aln` is excluded while the pure modules are audited; (4) Wave 3 negative control: adding an effect (e.g. `!io` or `!ffi`) to a pure module fails.

### 4.3 Hostile-Input and CVE-Class Defense

- **Strict front-door validation:** every entrypoint rejects wrong lengths (`PK != 2n`, `SK != 4n`, `SIG != sig_bytes`, `seed != 3n`, `addrnd != n`), `|ctx| > 255`, weak `PreHash` pairings (`< 8n` bits), `|msg| > SLHDSA-MAX-MSG-BYTES` (internal `|m'| > SLHDSA-MAX-MPRIME-BYTES`, Pre-Hash `|msg| > SLHDSA-MAX-HASH-MSG-BYTES`), and invalid parameter names before allocating scratch or concatenating.
- **Constant-time root comparison (zero cancellation):** `slhdsa-verify` uses `ct/ct-eq`, an **OR reduction of bytewise XOR differences** (`diff |= a[i] ^ b[i]`, never XOR-accumulate); `tests/crypto/pqc/slhdsa_test.aln` flips two distinct `PK.root` bytes by `0x01` and must reject.
- **Zero attacker-controlled recursion or unbounded TreeHash allocation:** all loop bounds (`d <= 22`, `h' <= 9`, `k <= 35`, `a <= 14`, `len <= 67`, `w = 16`) come only from the static `ParamSet` table.
- **Domain-separation enforcement (public API boundary):** `0x00`/`0x01` framing, the closed `PreHash` ADT, and keeping `slh-*-internal` out of `lib/secret_mods/crypto_slhdsa.aln` prevent cross-mode confusion and OID smuggling; the footgun audit covers [`lib/`](../../../lib/), and [`tools/`](../../../tools/), `examples/`, [`bench/`](../../../bench/) can be enrolled similarly while allowing [`tests/`](../../../tests/).

### 4.4 Lean 4.36.0 Formal Proofs (`bench/verify/crypto/SlhDsaExtracted.lean` + `SlhDsaExtractedProof.lean`)

Zero-drift `alien-lean --typed` extraction bridge (`SlhDsaExtracted.lean`, 14 `AlienNative` bridges) paired with Init-only Lean 4.36.0 proofs (`SlhDsaExtractedProof.lean`, 11 public theorems, 11/11 live-mutant-bound in `test-crypto-mutants.aln`), audited by `bench/verify/run_verify.aln --verify-acr-file` (`0 sorry`, `0 axiom`, `0 opaque`, `0 native_decide`, `-DwarningAsError=true`, 100% public theorems `#print axioms` audited) and wired into `Makefile` `verify-crypto`:

1. **Parameter Table Completeness (FIPS 205 Table 2, `slh_params_fips205_table2_exact`):** exact parameter records (`n`, `h`, `d`, `h'`, `a`, `k`, `m`, `pk_bytes`, `sk_bytes`, `sig_bytes`, names, OIDs) for all 12 standardized SHA2/SHAKE parameter sets.
2. **ADRS Type Tag Distinctness (`adrs_tags_exact_and_distinct`):** exact constants and pairwise distinctness for all 7 FIPS 205 ADRS type tags (`0..6`).
3. **Section 10.2.2 Pre-Hash Security-Strength Enforcement (`slh_prehash_bits_exact`, `slh_prehash_ok_fips205_sound`):** exact collision-strength mapping and rejection of any `(ParamSet, PreHash)` pair below `8 * n` bits.
4. **Split-64 `TreeIdx` Step Refinement (`tree_idx_step_leaf_sound`, `tree_idx_step_next_sound`):** exact 64-bit Euclidean recomposition (`mod 2^hp`, `/ 2^hp`), 61-bit fixnum safety, and universal `AlienNative` bridges for both leaf extraction and next-tree step (with separate low-word shift and cross-word carry live mutants).
5. **Byte-Order Involution, Message Ceilings & Constant-Time 4-Lane Bit-Packers (`bswap32_fx_exact_involutive_bridge`, `slhdsa_msg_caps_exact`, `pack4_exact_injective_bridge`, `pack4_nib_exact_injective_bridge`, `pack_chain4_sched_exact_injective_bridge`):** exact 32-bit byte-swap involution, front-door message caps, and injective 4-lane word packing.

*Historical supersession note:* An earlier uncoupled reference-model file (`bench/verify/crypto/SlhDsaProofs.lean`, 20 theorems) also modeled `ADRS`/`ADRS^c` byte layout injectivity, `base_2b` big-endian bit slicing, WOTS+ checksum bounds, iterative TreeHash stack depth (`<= z + 1`), and pure vs. pre-hash framing disjointness. Those 16 non-extracted reference-model theorems were retired in Wave B (accepted loss of symbolic generality over uncoupled shadow models), with scoped executable evidence in `tests/crypto/pqc/slhdsa_test.aln` (direct `base_2b`, `setTypeAndClear`, single-pair pure vs. `HashSLH-DSA` two-way cross-rejection, 96-pair pre-hash strength matrix, and 18 offline KATs across 7 parameter sets) and `tests/crypto/openssl_diff/diff_slhdsa_openssl.aln` (7 sets / 204 checks in default `verify-crypto`; all 12 sets / 344 checks with standalone `--full`). TreeHash internal stack depth (`<= z + 1`) is not directly asserted by those tests; see [`crypto-audit-scope.md`](crypto-audit-scope.md#4-lean-4-proof-inventory-extraction-vs-reference-model) for the full obligation-by-obligation disposition.

## 5. Verification, Interoperability and Benchmark Plan

### 5.1 Live OpenSSL 3.5.9 Differential Oracle

The Pure-Alien driver `tests/crypto/openssl_diff/diff_slhdsa_openssl.aln` (`--link-exe --link-lib crypto`, [`tests/crypto/openssl_diff/ossl_ffi.aln`](../../../tests/crypto/openssl_diff/ossl_ffi.aln) + `openssl` CLI; OpenSSL 3.5.9 supports all 12 sets) is in the driver list and expected-marker check of [`tests/crypto/run_verify_crypto.aln`](../../../tests/crypto/run_verify_crypto.aln) (`make verify-crypto`):

- **Bidirectional Keygen:** identical `3*n`-byte seeds (`OSSL_PKEY_PARAM_SLH_DSA_SEED`) give bit-identical `PK` (`2n` B) and `SK` (`4n` B) on all 12 sets.
- **Bidirectional Deterministic and Hedged Signing:** bit-identical `SIG` on all 12 sets for deterministic vs `deterministic=1` and hedged (`addrnd`) vs `OSSL_SIGNATURE_PARAM_TEST_ENTROPY` (`"test-entropy"`), with a **control test** that changing `"test-entropy"` changes `R` (`SIG[0..n)`); cross-verification both ways.
- **Context Strings and Pre-Framed `HashSLH-DSA` Cross-Check:** contexts of 0, 1, 32, 255 bytes plus 256-byte rejection. OpenSSL 3.5.9 lacks native `HashSLH-DSA` (`EVP_SIGNATURE-SLH-DSA(7ossl)`), so the driver passes pre-framed `M' = 0x01 || |ctx| || ctx || OID_DER || PH(M)` with `message-encoding=0` (`slh_sign_internal`/`slh_verify_internal` parity, negative control that framing happens exactly once); full `HashSLH-DSA` conformance comes from ACVP (Section 5.2).
- **Hostile Mutations:** single-bit flips in `R`, `SIG_FORS`, `SIG_HT`, `PK.seed`, `PK.root`, `ctx`, `M`; truncated/oversized keys and signatures; cross-set verification (`128s` key with `128f` sig, `SHA2` key with `SHAKE` sig): all must reject cleanly.

### 5.2 Official NIST ACVP FIPS 205 KAT Vectors and Local Boundary Tests

`tests/crypto/pqc/slhdsa_test.aln` (distinct from HPKE-only [`tests/crypto/pqc/pqc_slhdsa_hpke_test.aln`](../../../tests/crypto/pqc/pqc_slhdsa_hpke_test.aln); wired into [`tests/run_pkg_test.aln`](../../../tests/run_pkg_test.aln) and `run_verify_crypto.aln`) has three labeled corpora:

1. **Official NIST ACVP-Server FIPS 205 Vectors (provenance-pinned):** verbatim from `usnistgov/ACVP-Server` (`SLH-DSA-keyGen-FIPS205`, `SLH-DSA-sigGen-FIPS205`, `SLH-DSA-sigVer-FIPS205`), header records release tag, prompt/expected JSON SHA-256 digests, `tgId`/`tcId`; all 12 sets across **Pure (`external`)**, **Pre-Hash (`preHash` with `OID_DER` + `PH(M)`)**, **Internal (`internal`)**, deterministic and hedged.
   - **Exact 8-value ACVP `PreHash` subset & explicit skip accounting:** `SHA2-256`, `SHA2-384`, `SHA2-512`, `SHA3-256`, `SHA3-384`, `SHA3-512`, `SHAKE-128`, `SHAKE-256`; weak pairings among them (e.g. `SHA2-256` with `256s`) run via `slh-hash-sign-internal-allow-weak` / `slh-hash-verify-internal-allow-weak` while asserting the default `slhdsa-hash-*` API rejects them; for `SHA2-224`, `SHA2-512/224`, `SHA2-512/256`, `SHA3-224` the runner MUST log and count every skipped `tcId` with its reason.
2. **Local Boundary, Codec and Failure-Mode Vectors:**
   - `base_2b` (`X = 0x80 0x00, b = 14 -> 8192`, 40-byte FORS digest), `H_msg` split and `idx_leaf mod 2^{h'}`, FORS index `i * 2^a + idx_i`, `setTypeAndClear` + restoration, `ht_verify`; `TreeIdx` with maximal halves (`hi = 2^32 - 1, lo = 2^32 - 1`), bit 62 (`128f`/`192f`), bit 63 (`256f`).
   - Size: success at `|M| = 67,100,000` (`SLHDSA-MAX-MSG-BYTES`) with BOTH `|ctx| = 0` (`|M'| = 67,100,002`) and `|ctx| = 255` (`|M'| = 67,100,257`); rejection (`Err`/`false`, zero panic) at `|M| = 67,100,001` and internal `|M'| = 67,100,258` (`SLHDSA-MAX-MPRIME-BYTES + 1`); `SLHDSA-MAX-HASH-MSG-BYTES` boundaries across one-shot, expanded, internal, pre-hash APIs.
   - Strength (e.g. `PhSha256` accepted on `128s`/`128f`, rejected on `192*`/`256*`; `PhSha384` accepted on `128*`/`192*`, rejected on `256*`; `PhSha512` accepted on all 12); `slhdsa-expand-sk` root-mismatch rejection vs `slhdsa-expand-sk-unchecked`; `SLH-DSA-SHA2-128s` raw `SK` to `slhdsa-sign SlhSha2_128f` rejected (`Err`); two-position `0x01 0x01` `PK.root` flip for `ct/ct-eq`.
3. **OpenSSL 3.5.9 Differential Cases:** Section 5.1.

### 5.3 Cross-Target, Test-Time Budget and Import-Size Verification

- **Two-tier test-time budget (`--fast` vs `--full`):** `s`-variant keygen/signing (`128s`/`192s`/`256s`) is slow under `qemu-aarch64`, `wasm32`, `GC64K`. `--fast` (default in `make test-lib-fast`, `< 15 s` on native x86-64, Wave 1 timing check): 6 `f`-variants end-to-end, pinned `s`-variant ACVP KATs (no live `s` keygen; only `128s` single-shot sign/verify), all codec/boundary/rejection tests.
  - `--full` (`make verify-crypto`, release gates): live keygen + sign + verify on all 12 sets across `-O1`, `-O2`, `GC64K`, `ALIEN_NO_HW_PQC=1`, `ALIEN_NO_HW_SHA=1`, AArch64 (`qemu-aarch64`, `[SKIP]` if absent), `wasm32-wasi`/`wasm32-web`.
- **Import-size and zero-bloat budget:** `0 B` delta without `crypto_slhdsa` (e.g. Web Live under its `819,200 B` ceiling in `crypto_footgun_audit.aln`); measure and ratchet stripped x86-64 and `--wasm-strip` size of a minimal driver that **imports** `crypto_slhdsa` (DCE must trim unused `lib/crypto.aln` exports when pulling `crypto/hmac-sha512`).

### 5.4 Benchmark Methodology (`bench/crypto/`)

Extends [`bench/crypto/run.aln`](../../../bench/crypto/run.aln), [`bench/crypto/alien_arm.aln`](../../../bench/crypto/alien_arm.aln), [`bench/crypto/baseline_openssl.c`](../../../bench/crypto/baseline_openssl.c), [`bench/crypto/baseline_go.go`](../../../bench/crypto/baseline_go.go) under [`bench/crypto/README.md`](../../../bench/crypto/README.md) invariants:

- **Timer boundary separated from setup (fairness invariant):** both arms do keygen, expansion (`slhdsa-expand-sk`/`-pk` vs `EVP_PKEY`), and verify reference signatures **before** the timer (slow `128s` signing never skews `verify` ops/s); identical message/context inputs and deterministic signing (`opt_rand = PK.seed` / `deterministic=1`); verify status checked fail-closed inside the timed loop.
- **Go arm parity (`baseline_go.go`):** Go lacks FIPS 205, so it emits `SKIP` lines for every SLH-DSA workload in exact order so `bench/crypto/run.aln` `cmp-vlines` passes.
- **Pinned, interleaved, bit-exact:** `taskset -c <cpu-pin>`, 5 interleaved rounds with rotating arm order, median ops/s and IQR%; each workload prints `<workload>/<iters>=<SHA-256>` in `verify` and any mismatch aborts before timing.
- **Benchmark workloads (14 workloads covering Cat 1 `f`/`s` and Cat 5 `256f` across both SHAKE and SHA2):**
  - **Category 1 fast:** `slhdsa_shake_128f_keygen` (100), `slhdsa_shake_128f_sign` (20), `slhdsa_shake_128f_verify` (200); `slhdsa_sha2_128f_keygen` (100), `slhdsa_sha2_128f_sign` (20), `slhdsa_sha2_128f_verify` (200)
  - **Category 1 small:** `slhdsa_shake_128s_sign` (5), `slhdsa_shake_128s_verify` (500); `slhdsa_sha2_128s_sign` (5), `slhdsa_sha2_128s_verify` (500)
  - **Category 5 fast (SHA-512 Cat 3/5 path & SHAKE-256):** `slhdsa_shake_256f_sign` (10), `slhdsa_shake_256f_verify` (100); `slhdsa_sha2_256f_sign` (10), `slhdsa_sha2_256f_verify` (100)

## 6. Phased Wave Delivery Plan

- **Wave 1 -- Pure Core 12-Set Library, Official ACVP KATs and OpenSSL 3.5.9 Interop:** `lib/crypto.aln` CT fix with zero HMAC/HKDF regressions (Section 4.1 invariant 3); the acyclic pure core (Sections 1.1, 2) with zero AIR/runtime changes, invariants 1-6, size caps, weak-prehash rejection, safe-by-default `PK.root`.
  - Kernel 1 `--ct-check` + negative control; TreeHash scratch and `--fast` (`< 15 s`) measurements; `tests/crypto/pqc/slhdsa_test.aln` (Section 5.2, incl. `|ctx| in {0, 255}` and `128s -> 128f` raw-key rejection) and `tests/crypto/openssl_diff/diff_slhdsa_openssl.aln` (Section 5.1); `-O1`/`-O2`/GC64K, `qemu-aarch64`, `wasm32`, footgun allowlist + self-test, import-size checks (Section 5.3).
- **Wave 2 -- 4x Keccak & SHA2 Throughput Optimization and Benchmarks:** Section 3.2 batching (with short-squeeze fallback if 800-B state overhead dominates); Section 3.3 profiling and midstate gate; all 14 workloads in `bench/crypto/{run.aln,alien_arm.aln,baseline_openssl.c,baseline_go.go}` with bit-exact SHA-256 parity vs OpenSSL 3.5.9 and pinned results published in `bench/crypto/README.md`.
- **Wave 3 -- Formal Proofs, CT-Taint, `SecretBuf`, X.509 and AlienOS Boot Integration:** `SlhDsaExtractedProof.lean` (Section 4.4); CT summaries if needed and all 4 staged probes with kernel negative controls on x86-64/AArch64 `-O1`/`-O2` (Section 4.2); SLH-DSA cases in [`tests/crypto/adversarial_cve_suite.aln`](../../../tests/crypto/adversarial_cve_suite.aln).
  - `lib/secret_mods/crypto_slhdsa_secret.aln` with its exclusion invariant and source-only/`--caps`/negative-control tests in `crypto_footgun_audit.aln`; typed key wrappers in `lib/crypto_safe.aln`.
  - FIPS 205 OIDs (`2.16.840.1.101.3.4.3.20`..`.31`), SPKI, PKCS#8 codecs in `lib/pki_mods/x509_pqc.aln` (verified against OpenSSL 3.5.9 X.509), `crypto-audit-scope.md` update, optional SLH-DSA root-anchor signing profile for AlienOS boot packages (`AOSU1`/`AOSV1`).
