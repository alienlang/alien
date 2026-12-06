# Alien Cryptography: Architecture, Formal Verification, Side-Channel Hardening & Post-Quantum Migration Design

- **Status**: Approved v4.1 (Unanimously Approved across Opus 5.5, Codex/Sol 6.2, and Neon 4)
- **Scope**: Opt-in cryptographic libraries (`lib/exp/crypto*.aln`, `lib/exp/asn1.aln`, `lib/exp/webauth.aln`, `lib/acr_tls*.aln`, `lib/acr_quic*.aln`), Lean 4 extraction (`tools/lean/`), two-level AIR-L + x86-64 MIR constant-time verification (`tools/ir_verify/`), Lean 4 proof suite (`bench/verify/crypto/`), differential & timing tests (`tests/crypto/`), and user documentation (`docs/CRYPTOGRAPHY.md`).
- **Core Alien Impact**: Zero runtime cost to non-crypto programs; all proof tools remain zero-`sorry`, zero-`opaque`, zero-Mathlib, and fail-closed.

---

## 1. Motivation, Threat Model, Goals & Non-Goals

Alien ships self-contained, pure-Alien cryptographic primitives (`exp.crypto`, `exp.crypto_field25519`, `exp.crypto_hash`, `acr_tls`, `acr_quic`) alongside runtime-accelerated SHA-256/HMAC-SHA256 (`rt_w1d_sha256_block_scalar`, x86-64 SHA-NI `rt_sha256_blocks_shani`). Hand-rolling cryptography delivers three concrete advantages for Alien:

1. **Zero OpenSSL/BoringSSL linkage across targets**: Static Linux ELF64 executables (`x86-64-linux`, `aarch64-linux`) are fully libc-free; `--lib` and OS-integrated targets (Apple Mach-O `libSystem`/`arc4random_buf`, Android Bionic, Windows Win32/`BCryptGenRandom`, `wasm32`) link only minimal platform system libraries, never an external C crypto stack.
2. **Capability isolation (`--caps none --strict-types`)**: `lib/exp/crypto.aln`, `lib/exp/crypto_field25519.aln`, `lib/exp/crypto_hash.aln`, `lib/exp/asn1.aln`, and `lib/exp/webauth.aln` compile under `--caps none --strict-types`, statically forbidding hidden I/O, network access, or ambient mutable state.
3. **High-leverage formal verifiability**: Pure functional code with exact integers and fixed-width 61-bit fixnums maps cleanly to Lean 4 without C pointer aliasing, manual `malloc`/`free` framing, or signed-integer undefined behavior -- following the verified-cryptography paradigm established by Fiat-Crypto (Coq), HACL* (F*), and Libcrux/Formosa.

### Concrete Gaps Tracked by This Design

1. **Silent 61-bit fixnum wraparound**: `fx+`, `fx-`, `fx*`, `fxshl` wrap modulo `2^61` without trapping. Carry-bound bugs on rare high-weight inputs are invisible to RFC vectors and random fuzzing.
2. **Duplicate implementations (`exp.crypto` vs `acr_tls`)**: Poly1305, ChaCha20, ChaCha20-Poly1305, Ed25519, SHA-512, and HKDF exist in parallel copies. For example, `lib/exp/crypto.aln`'s `poly1305-finish` includes a second `h1 -> h2` carry step whereas `lib/acr_tls.aln` omits it; while the loop-exit invariant (`h0,h2,h3,h4 < 2^26`, `h1 < 2^26 + 21`) keeps `poly1305-mac` safe on reachable states, the standalone `acr_tls` finalizer fails on out-of-invariant inputs such as `(B, B-1, 1, 0, 0)` where `B = 2^26`.
3. **Variable-time secret paths**:
   - **Ed25519 scalar `mod L` in BOTH libraries**: `lib/exp/crypto.aln` (`ed-reduce64`, `ed-scalar-muladd` -- remediated in M3 via `lib/exp/crypto_scalar25519.aln`) and `lib/acr_tls.aln` (`ed-sign-core`) / `lib/acr_tls_crypto.aln` (`ed-hash-to-scalar`), which used decimal-string BigInt conversions on every TLS/QUIC handshake signature (remediated in M4: both now call `ed-scalar-muladd-ct` / `ed-reduce64-ct`).
   - **ECDSA P-256 signing (`lib/acr_tls_crypto.aln`)**: `ecdsa-p256-sign-impl` uses decimal-string BigInt arithmetic (`P256Point`), a branching `p256-ladder` (`(if (fx= bit 1) ...)`), BigInt modular inversion mod `n`, and variable-time RFC 6979 candidate validation.
   - **Software AES-128 (`lib/acr_tls.aln`)**: Used a 256-byte lookup table S-box (`aes-sbox`), which is cache-timing vulnerable on shared CPUs (remediated in M4: AES-128-GCM now runs on the bitsliced table-free `lib/exp/crypto_aes_ct.aln`, which also provides AES-256 and the RFC 9001 AES header-protection mask).
4. **TLS & QUIC connection state reusability (nonce-reuse & stream-desync hazard)**: `acr-tls-write` returns a new `TLSConnection` without linearly consuming the old one, `acr-tls-close-notify` returns only `bool`, and `tls-record-write` (`lib/acr_grpc_tls.aln`) takes a reusable `GrpcTlsDir`. Reusing a prior value repeats `(key, nonce)`, and failing mid-write without atomic pending-ciphertext resumption desynchronizes the implicit record sequence number.
5. **`alien-lean` extraction & proof-gate gap**: `tools/lean/xa_lean_frontend.aln` rejects `fxmulhi` and byte/word builtins (`bytes-u*-at`, `strbuf-push-u*!`), models `AVal.str` via UTF-8 `String`, and `bench/verify/run_verify.aln:2266` (`rv-import-root-allowed-p`) checks only first-component roots and does not yet authorize audited extracted crypto bridge modules.
6. **OS entropy portability**: `lib/acr_tls.aln` (`random-uuid`/`random32`) and `lib/acr_quic_wire.aln` (`random-seed`) read Linux `/proc/sys/kernel/random/uuid`, even though `sys-random-bytes` (`src/xa_air_rt_w1_sys.aln:1683`, `!fs-ro`, backed by `rt_pal_getrandom` -> `getrandom`/`arc4random_buf`/`BCryptGenRandom`) already exists in the runtime.
7. **Post-Quantum Cryptography (PQC)**: Classical-only TLS 1.3 and key agreement leave long-lived traffic exposed to "harvest now, decrypt later" adversaries; NIST IR 8547 (`https://csrc.nist.gov/pubs/ir/8547/final`, Oct 2026) and IETF hybrid drafts standardize immediate migration to `X25519MLKEM768` and `ML-DSA`.

### Threat Model & Explicit Non-Goals

**In Scope**:
- Remote network attackers sending arbitrary malformed ciphertexts, signatures, public keys, X.509/DER/PEM payloads, TLS 1.3/QUIC flights, JWTs, or SCRAM messages.
- Harvest-now-decrypt-later quantum adversaries targeting recorded key exchanges (mitigated by Section 4 PQC hybrid `X25519MLKEM768` and `ML-DSA`).
- Remote and co-resident timing / cache-timing attackers observing execution latency or shared cache lines during secret-key operations.
- Buggy or adversarial code refactors introducing carry-bound, canonicality, malleability, downgrade, or nonce-reuse regressions.

**Explicit Non-Goals (Disclosed Honestly in `docs/CRYPTOGRAPHY.md`)**:
- Physical side channels (electromagnetic emanations, power DPA, fault injection).
- Speculative-execution attacks (Spectre/Meltdown/MDS) beyond constant-time architectural discipline.
- Formal regulatory certification (FIPS 140-3 CMVP, Common Criteria EAL).
- CompCert/Jasmin-level full verified machine-code compiler across all AIR passes; lowering risk is mitigated via `alien-ir-verify`, two-level CT-taint analysis, Lean proofs of critical runtime logic, and multi-target differential fuzzing against OpenSSL 3.5+.
- Erasing copies of secret keys held in immutable GC-managed `str` objects, registers, or stack spills (addressed partially via opt-in `!secret-buf` backing-storage zeroization in M4, with exact scope disclosed).

---

## 2. Current vs. Target Cryptographic Inventory

| Layer | Modules | Shipped Baseline | Planned Target State |
|---|---|---|---|
| **Runtime (Alien-S / ASM)** | `src/xa_air_rt_w1_data*.aln`, `src/xa_comp_mod_tramp.aln`, `src/xa_air_rt_w1_sys.aln`, `src/xa_air_rt_w2_par_tcp.aln`, `src/xa_air_rt_pal*.aln` | SHA-256 scalar + x86-64 SHA-NI (`ALIEN_NO_SHA_NI=1`), HMAC-SHA256, `rt_w2p_ct_eq`, `sys-random-bytes` (up to 256 B via `rt_pal_getrandom`, `!fs-ro`) | Planned HW AEAD (`src/xa_air_rt_w1_crypto.aln`: AES-NI/PCLMULQDQ + AVX2 ChaCha20-Poly1305) & ARMv8 SHA-256 HW parity; OpenSSL 3.5+ differential fuzzing (HW + scalar + AArch64) |
| **Shared Field & Scalar Core** | `lib/exp/crypto_field25519.aln`, `lib/exp/crypto_scalar25519.aln` | 5x51-bit GF(`2^255-19`), X25519 ladder, Ed25519 CT comb (`#385`), CT fixed-limb Ed25519 scalar `mod L` | Direct Lean 4 extraction (`Field25519Extracted.lean`) with full 256-entry comb-table check |
| **Pure Classical Suite** | `lib/exp/crypto.aln`, `lib/exp/crypto_hash.aln` | `--caps none --strict-types` RFC suite (SHA-1/256/512, HMAC, HKDF, PBKDF2, ChaCha20, Poly1305, AEAD, X25519, Ed25519) | Single authoritative pure implementation; Lean 4 proofs + OpenSSL diff-fuzz + `dudect` |
| **Pure Post-Quantum Suite** | `lib/exp/crypto_sha3.aln`, `lib/exp/crypto_mlkem{_ntt,}.aln`, `lib/exp/crypto_mldsa{_ntt,}.aln` | Planned (M5) | FIPS 202 (SHA-3/SHAKE128/256), FIPS 203 (ML-KEM-768/1024 + `X25519MLKEM768` `0x11EC` + SSH `mlkem768x25519-sha256` combiner), FIPS 204 (ML-DSA-44/65/87), seed-only private keys, Lean 4 proofs (model + extracted bridges), CT-taint + `dudect`, OpenSSL 3.5+ live interop |
| **TLS 1.3 & QUIC Stack** | `lib/acr_tls*.aln`, `lib/acr_grpc_tls.aln`, `lib/acr_quic*.aln`, `lib/exp/web/tls_split.aln` | TLS 1.3 (`AES_128_GCM`, `CHACHA20_POLY1305`), ECDSA P-256 (BigInt), RSA verify, SW AES S-box, procfs UUID RNG, duplicate Poly1305/ChaCha/Ed25519 | Dedup onto shared core; atomic single-writer nonce safety + RFC 8446/9001 AEAD limits; `sys-random-bytes` via PAL; CT fixed-limb P-256 (`lib/exp/crypto_p256.aln`); bitsliced SW AES fallback; TLS 1.3 `X25519MLKEM768` (`0x11EC`) + `mldsa65` (`0x0905`) |
| **ASN.1 / PKI / Auth** | `lib/exp/asn1.aln`, `lib/exp/webauth.aln`, `lib/exp/web/auth.aln`, `lib/exp/db/acr_pg_auth.aln`, planned `lib/exp/{x509*,ssh_key,noise,age,argon2}.aln` | Pure DER/PEM/X.509, JWT/HOTP/TOTP, SCRAM-SHA-256 | Strict DER/RSA/ECDSA Lean proofs + RFC 9881/9935/9964 PQC OIDs + OpenSSL/ssh-keygen differential tests |

**Wave R0 Size-Cap Discipline**: `tools/size_ratchet.sexp` enforces `max-waivers 0` across `lib/` (`<= 2,000` LOC), `src/` and `tools/` (`<= 3,000` LOC), and every function (`<= 150` LOC). Because `tools/lean/xa_lean_prelude.aln` (2,596 LOC), `tools/ir_verify/xa_irv_air.aln` (2,199 LOC), `tools/ir_verify/xa_irv_tests_neg_{a,b}.aln` (2,180 / 2,347 LOC), and `lib/acr_tls.aln` (1,801 LOC) have limited headroom, all new passes, preludes, and tests live in dedicated shards: `tools/lean/xa_lean_prelude_bytes.aln`, `tools/lean/xa_lean_selftest_bytes.aln`, `tools/ir_verify/xa_irv_ct_air.aln`, `tools/ir_verify/xa_irv_ct.aln`, `tools/ir_verify/xa_irv_tests_ct.aln`, `lib/exp/crypto_scalar25519.aln`, `lib/exp/crypto_p256.aln`, `lib/exp/crypto_sha3.aln`, `lib/exp/crypto_mlkem*.aln`, and `lib/exp/crypto_mldsa*.aln`. Every milestone runs `./build/alien-test --only 0` (file + function ratchets).

---

## 3. Four-Layer Assurance Architecture

### 3.1 Layer 1: Extending `alien-lean` for Zero-Drift Crypto Extraction (`tools/lean/`)

Scope: Layer 1 extends **`alien-lean` only** (`tools/verify/` `--verify-native` remains unchanged and fail-closed on crypto word ops). `alien --lean` already bundles modules and expands macros (`tools/alien_cli/xa_cli_compile.aln:1048`); we reuse that pipeline verbatim.

#### Phase 1A: Exact `fxmulhi` Support + First Live Extracted Bridge (M1)
- Verified against `src/xa_air_rt_core.aln:930-937`: `rt_b_fxmulhi` computes `floor(a * b / 2^60)` wrapped modulo `2^61` (flooring toward negative infinity; only `(-2^60, -2^60)` wraps to `-2^60`).
- Lean 4 prelude definition (Init-only):
  ```lean
  @[simp] def aFxMulHiInt (a b : Int) : Int :=
    aFxWrap (Int.fdiv (aFxWrap a * aFxWrap b) aFxHalf)
  @[simp] def aFxMulHi : AVal -> AVal -> AVal
    | AVal.int a, AVal.int b =>
        if aIsFix a && aIsFix b then AVal.int (aFxMulHiInt a b) else AVal.err "not-fixnum"
    | _, _ => AVal.err "not-fixnum"
  ```
- Native `_typed` emitter emits `aFxMulHiInt` only when both operands have statically established fix61 ranges (`xa_lean_typed.aln`).
- Verified in `xa_lean_selftest_core.aln` on positive, negative, zero, max 51-bit limb products, and `(-2^60, -2^60)` plus negative BigInt rejection tests.
- **First Live Extracted Bridge (in M1, alongside the proof-gate allowlist update)**: Extract `Field` arithmetic (`fp-add`, `fp-sub`, `fp-mul`, `fp-square`, `fp-a24`, `fp-select`, `fp-chain250`, `fp-inv`, `ct-eq-mask`) directly from `lib/exp/crypto_field25519.aln` into `Field25519CoreExtracted.lean` and prove direct source-to-spec equivalence with `0 sorry` and zero `AValModel` dependence!

#### Phase 1B: Byte-Exact `AVal.str` & Word/Builder Semantics (`tools/lean/xa_lean_prelude_bytes.aln`, M2)
- **Single Sound Representation**: Alien has one runtime string tag (tag 2), where `(equal "abc" (bytes-concat ...))` is `t`. Phase 1B replaces `AVal.str (s : String)` with `AVal.str (bs : List UInt8)` in `tools/lean/xa_lean_prelude_bytes.aln`, migrating `xa_lean_prelude.aln`, `xa_lean_typed.aln`, `xa_lean_selftest_*.aln`, `tools/lean/xa_lean_selftest_bytes.aln` (NEW), and `bench/verify/{alien_extracted,contracts_demo}.lean`.
- **Exact Runtime Parity & Error Precedence**:
  - UTF-8 source literals embed via `String.toUTF8.toList` (retaining fail-closed rejection of invalid UTF-8 in source literals); raw byte constructors (`bytes-byte`, `bytes-u32`, `bytes-u64`, `bytes-concat`, `strbuf-to-str`) construct exact `List UInt8` values.
  - `byte` / `char-code-at`: matches `src/xa_air_rt_w1_data_poly.aln:1036-1047` -- requires a string and a fixnum offset (BigInt offset returns `AVal.err "not-fixnum"`), normalizes negative indices (`if i < 0 then i + n else i`), returns byte `0..255` in bounds, and `AVal.err "oob"` out of bounds.
  - `sub` / `substring`: preserves negative-index normalization and `[0, n]` clamping (`xa_lean_prelude.aln:2249-2260`), exact on all byte sequences without `aUnmodelled` (migrating the `non-utf8-sub` witness to verify exact byte slicing).
  - `aStrToSym`, `aPrint`, `aParseIntChars`: return `aUnmodelled` on non-UTF-8 byte lists where UTF-8 interpretation is required, and fail-closed `aUnmodelled` propagation is preserved across compound operations.
  - `bytes-u{16,32,56,64}-at` and `bytes-u{16,32}be-at`: require a string and fixnum offset (exact runtime tag check + error precedence) and `0 <= off && off + width <= bs.length` (else `AVal.err "oob"`). `bytes-u64-at` returns arbitrary `Int` in `[0, 2^64 - 1]` (NOT marked `fix61` in `xa_lean_typed.aln` because values `>= 2^60` promote to BigInt at runtime).
  - `strbuf-new`, `strbuf-len`, `strbuf-push-byte!`, `strbuf-push-u{16,32,56,64}!`, `strbuf-push-str!`, `strbuf-to-str`: modeled as pure immutable `AVal.strbuf (bs : List UInt8)` values (observationally equivalent for both affine `!strbuf` in-place writes and shared copy-on-write per `src/xa_air_rt_w1_data_bytes.aln:303`). Exact runtime argument check & integer-conversion precedence (integer conversion/range check before builder mutation, exact low-width truncation for `u16/u32/u56/u64` and `0..255` range check for `push-byte!`, plus constructor size caps) are specified and tested in `xa_lean_selftest_bytes.aln` alongside invalid UTF-8 round trips, BigInt offsets, and negative/oversized builder values.
  - Still-unmodeled builtins (`bytes-f64-at`, `bytes-f32-at`, `bytes-f64be-at`, `bytes-xxh*`, `strbuf-push-f64!`, `strbuf-push-f32!`, `strbuf-push-backref!`, `u8-vec-copy-str`) remain fail-closed in BOTH call and value position.
- **No Vacuous `AValModel` Escape**: Every crypto bridge theorem MUST prove equality to a concrete mathematical result without depending on an arbitrary `AValModel` interpretation.
- **Comb-Table Refactor & Full 256-Entry Correspondence**: Refactor `ed-comb-entry` (`lib/exp/crypto_field25519.aln:303`) into `ed-comb-entry-tbl ((tbl str) (row i64) (digit i64))` with `(def ed-comb-entry (row digit) (ed-comb-entry-tbl (ed-comb-table) row digit))`. Bind the Lean proof directly to the **exact emitted 26,880-byte production literal** from `ed-comb-table-lit` and kernel-check all `32 * 8 = 256` Niels entries incrementally (`[k]B_j = [k-1]B_j + B_j`, avoiding `native_decide` and keeping elaboration fast!) plus proving `ed-comb-entry-tbl` over those exact bytes (row stride 840, entry stride 105, 5x51-bit limb decoding, identity `m0` mask, and sign swap).

---

### 3.2 Layer 2: Lean 4 Proof Suite & Exact Provenance Gate (`bench/verify/crypto/`)

All files in `bench/verify/crypto/` are checked by `./bench/verify/run_verify.aln --verify-acr-file <file>` (`Init`/`Std` only, `0 sorry`, `0 axiom`, `0 opaque`, `0 native_decide`, `0 macro`, `lean -DwarningAsError=true`, 100% `#print axioms` coverage).

- **Exact Full-Module Allowlist & Artifact Provenance (Landed in M1 with the First Extracted Bridge)**:
  - Upgrade `rv-import-reject-reason` / `rv-import-root-allowed-p` (`bench/verify/run_verify.aln:2266`) so project-local extracted bridge modules are matched by **exact full module name** (NOT first-component prefix -- preventing `Field25519Extracted.Anything` from slipping through!), while keeping `Init`/`Std` hierarchy imports unchanged.
  - Inside `make verify-crypto`:
    1. Regenerate every extracted bridge `.lean` freshly from current `.aln` sources in an isolated build directory and fail closed if checked-in artifacts are stale or differ.
    2. Run `--verify-acr-file` directly on EVERY generated bridge module AND every downstream proof module, auditing transitive imports in an isolated `LEAN_PATH`.
    3. Verify **expected theorem statements** (not only theorem names!) and axiom closures (`propext`, `Classical.choice`, `Quot.sound` only) against a locked obligation manifest.
  - Explicitly label every obligation in docs and CI output as either **[Extracted Source Bridge]** (directly over `alien-lean` output from `.aln`) or **[Hand-Modeled Spec/Protocol]** (documenting the abstraction boundary).

#### Named Proof Obligations by Module

1. **`bench/verify/crypto/Field25519Proofs.lean` [Hand-Modeled] + `Field25519Extracted.lean` [Extracted Source Bridge]**
   - `fxmulhi_split_exact`: Exact reconstruction `lo + (mid + 512 * fxMulHi x y) * 2^51 = x * y` accounting for deliberate 61-bit wrapping in `fx*` inside `fp-wide`.
   - `fp_{add,sub,mul,square,a24}_no_overflow_and_mod_p`: Signed bounds on non-wrapping intermediate differences (`fp-sub` with `2p` limb biases), non-overflow `< 2^60` on all carry-chain additions, preservation of `BoundedField` (`v0,v2,v3,v4 < 2^51`, `v1 < 2^51 + 128`), and exact congruence mod `p = 2^255 - 19`.
   - `fp_to_bytes_canonical_trunc`: Correct high-bit truncation in `fp-store` and exact canonical output `< p` for all `BoundedField a` (including `a in [p, 2p)`).
   - `fp_chain250_and_fp_inv_spec`: `fp-chain250` produces `(z^(2^250-1), z^11)` mod `p`; `fp-inv` computes `z^(p-2)` mod `p` with `0 -> 0`.
   - `ed_comb_recode_and_256_table_exact`: Exact signed radix-16 scalar reconstruction for all `s < 2^255`, exact `-1`/`0` mask predicates, and full 256-entry correspondence bound to the emitted production comb literal.
   - `x25519_birational_equiv`: Projective birational equivalence `u = (Z + Y)/(Z - Y)` between `acr_tls` comb-based `x25519-base` and RFC 7748 Montgomery ladder on `u = 9`.

2. **`bench/verify/crypto/Poly1305Proofs.lean` [Hand-Modeled; Extracted Bridge in M2]**
   - `poly1305_clamp_and_step_spec`: RFC 8439 clamping bounds, `< 2^58` overflow freedom for `d0..d4`, loop-invariant preservation (`h0,h2,h3,h4 < B`, `h1 < B + 21` where `B = 2^26`), and exact polynomial step mod `2^130 - 5`.
   - `poly1305_finish_canonical`: Prove exact canonical reduction to `(h mod (2^130 - 5) + s) mod 2^128` for `lib/exp/crypto.aln`'s 2-carry finalizer under **explicit input bounds** covering BOTH reachable post-loop states (`h0, h2, h3, h4 < B`, `h1 < 2B - 1`, where `B = 2^26`, under which the second carry is redundant) AND the wider standalone domain **`h0 < 2B, h1 < 2B - 1, h2 < B - 1, h3 < B, h4 < B`** (which mathematically guarantees all five limbs are strictly `< B` after the second `h1 -> h2` carry, admits the out-of-invariant standalone witness `(B, B-1, 1, 0, 0)` that breaks `lib/acr_tls.aln`, and excludes `(B, 2B-1, B-2, 1, 0)` -- which is added as an explicit out-of-domain regression witness), motivating unification.

3. **`bench/verify/crypto/ChaChaGhashAesProofs.lean` [Hand-Modeled; Extracted Bridge in M2]**
   - `ghash_clmul_karatsuba_gf128_spec`: Exact `GF(2)[x]` equality of `clmul-32x16` (including zero carry cross-talk bounds across the 3 mod-3 bit classes), Karatsuba 64x64/128x128 recombination, bit-reflected mapping, reduction mod `x^128 + x^7 + x^2 + x + 1`, zero-padding, and 64-bit bit-length block encoding.
   - `aes128_full_round_spec`: Exact FIPS 197 equivalence for `aes-xtime`, `aes-mix-column` SWAR, and (in M4) **bitsliced SubBytes + SubWord + full KeySchedule + final round**.
   - `chacha20_aead_spec`: Quarter-round bijectivity, single-invocation block-0 separation (`chacha20-check-inputs` / `aes-gcm-inputs-ok`), `ct-eq` soundness/completeness, and full AEAD verify-before-decrypt non-release (cross-invocation nonce uniqueness is proved separately in TLS/QUIC).

4. **`bench/verify/crypto/Ed25519Proofs.lean` [Hand-Modeled; Scalar Extracted Bridge in M2]**
   - `ed25519_group_law`: Prove `ed-add`, `ed-double`, and `ed-comb-madd` satisfy the **twisted Edwards affine group law** (not merely curve closure) on projective equivalence classes with zero exceptional denominators.
   - `ed25519_canonical_and_torsion`: Canonical `y < p` & `x = 0` sign check in `ed-decode-point`; exact `ed-scalar-lt-l` (`< L`, rejecting `S + L`); exact characterization that `[8]P = O` rejects **pure torsion** points (8 points; mixed-order points of order `2L/4L/8L` are permitted under uncofactored RFC 8032 unless subgroup-checked -- policy stated explicitly).
   - `ed25519_sign_verify_completeness`: Qualified completeness (`ed25519-verify(pk, msg, ed25519-sign(seed, msg)) = true` whenever reduced nonce `r != 0 mod L`, since the strict verifier rejects identity `R`).
   - `ed25519_ct_scalar_mod_l_spec`: Exact congruence mod `L` and zero 61-bit overflow for `lib/exp/crypto_scalar25519.aln` (`ed-reduce64-ct`, `ed-scalar-muladd-ct`).

5. **`bench/verify/crypto/TlsAndAsn1Proofs.lean` [Hand-Modeled Protocol & Parser Specs]**
   - **TLS 1.3 & QUIC Role-Split Handshake & Peer Authentication Safety**:
     - Separate key derivation, installation, sending, and plaintext release by role (noting that per RFC 9001, QUIC servers derive/install 1-RTT keys before client Finished).
     - Model explicit role-specific authentication predicates: transcript-bound `Finished` verification PLUS, whenever certificate authentication applies (server always; client under mTLS), certificate-chain / trust-policy validation, **peer identity binding** (matching the leaf certificate's RFC 6125 SAN DNS name / IP address against the caller's intended reference server name/IP under CA auth, or matching an explicit pin bound to the intended peer), AND `CertificateVerify` signature verification over the exact role-specific transcript hash. Gate authenticated peer identity and application-data release on these explicit predicates (never treating `Finished` alone as certificate identity!). Note that today both `lib/acr_quic.aln:627` (empty pin) and `lib/acr_tls.aln` (`acr-tls-connect` / `acr-tls-connect-opts` without a CA bundle or pin) can accept a validly signed untrusted server key/cert; M4 requires ALL authenticated TLS and QUIC client entry points to **fail closed** when no trust policy (CA bundle or pin) is configured, isolates any intentionally unauthenticated/dev API behind an explicit `insecure` name, and adds negative tests confirming validly signed untrusted certs AND trusted CA chains issued for the **wrong hostname/IP identity** cannot release application data on either TLS or QUIC.
     - Prove all-zero X25519 shared secret aborts before HKDF-Extract, and negotiated suite/ALPN stay within offered sets. Add tests for transcript tampering, untrusted certificates, and failure of required client authentication.
   - **Protocol-Specific Nonce Safety, Recoverability & Suite-Specific AEAD Limits**:
     - **TLS 1.3 (TCP Byte Stream, RFC 8446 §5.5)**: Enforce **single-owner, non-rollback state for BOTH transmit AND receive directions** (write sequence/epoch/pending-ciphertext AND receive sequence/epoch/read-ahead buffer `rbuf`) inside a non-clonable, non-reconstructible affine handle or private actor-owned connection, so reading twice from a stale handle with a complete buffered record can never re-authenticate or redeliver plaintext. Make `spend_seq + seal_record + install_pending_ciphertext` one atomic, non-rollback writer transition. Any ownership transfer (specifically `tls-split` in `lib/acr_grpc_tls.aln:324`, which transfers traffic keys, read-ahead state, and sequence counters into split reader/writer actors) MUST be a **one-shot consuming transfer** that invalidates the original handle and rejects both a second split and any subsequent read or write through the original handle. On partial socket write with a known byte offset, the writer resumes **only the exact unsent suffix** of that already-sealed ciphertext; on unknown offset, cancellation, exception, `close_notify`, or `KeyUpdate` failure, the writer transitions permanently to `Poisoned/Closed` (never skipping a sequence number and never re-encrypting under stale state). Enforce `TLS_AES_128_GCM_SHA256` confidentiality limit `2^24.5` full-size records per traffic key (`acr_tls` initiates `KeyUpdate` ahead of the limit and closes fail-closed if hit before rotation completes; any tighter byte cap is a conservative local policy, not attributed to SP 800-38D's `2^36`-byte single-message bound) and `2^64 - 1` sequence limit for `TLS_CHACHA20_POLY1305_SHA256`.
     - **QUIC (UDP Datagrams, RFC 9001 §6.6)**: Separate UDP datagram state machine tied explicitly to the shipped QUIC handshake (M4 gates on completing the RFC 9001 TLS 1.3 QUIC migration with AES-128-GCM / ChaCha20-Poly1305 and key-phase updates, OR maintaining a production-linked model of Alien's existing raw-Ed25519 QUIC transitions until RFC 9001 lands). In ALL cases, **QUIC Initial packet space is explicitly excluded from confidentiality, peer-authentication, and cross-connection key-separation claims** (because Initial keys derive deterministically from the public `original_destination_connection_id` and start at packet number 0); confidentiality, authentication, and cross-connection key-separation apply strictly to Handshake and 1-RTT spaces after ephemeral ECDHE derivation. QUIC submits whole datagrams and retransmits lost frames in **newly sealed packets with fresh packet numbers** (never byte-suffix resumption, and packet numbers do **NOT** reset on key phase update). Enforce per-suite RFC 9001 §6.6 limits counted across ALL Handshake/1-RTT key phases in the connection: **`2^36` failed AEAD decryptions** for `AEAD_CHACHA20_POLY1305` (no practical confidentiality limit), and **`2^23` encrypted packets confidentiality limit + `2^52` failed AEAD decryptions** for `AES_128/256_GCM`, closing the connection fail-closed when any budget is exhausted.
     - Prove within-epoch nonce injectivity (XOR bijectivity) and state HKDF key-separation assumptions explicitly across epochs, directions, and connections (excluding QUIC Initial space).
   - **Strict DER, ECDSA & RSA Acceptance**:
     - `der-positive-integer` minimal canonical encoding & injectivity; `ecdsa-der-rs` canonical parsing + `ecdsa-p256-verify-impl` `1 <= r, s < n` check.
     - Full EMSA-PKCS1-v1_5 acceptance equivalence (`rsa-recover` bounds + full `0x00 || 0x01 || 0xff* (>=8) || 0x00 || DigestInfo || SHA256(msg)` exact match).
     - Full EMSA-PSS acceptance equivalence (`emBits = modBits - 1`, exact encoded lengths, TLS SHA-256 salt length `32 B`, **rejecting non-zero unused top bits of `maskedDB` BEFORE MGF1 unmasking**, THEN clearing the corresponding top bits of `DB`, exact `0x00* || 0x01` prefix, `0xbc` trailer, and exact hash match).

---

### 3.3 Layer 3: Side-Channel Hardening & Two-Level Constant-Time Verification

#### 1. Constant-Time Fixed-Limb Ed25519 Scalar Reduction (`lib/exp/crypto_scalar25519.aln`)
- Signed radix-`2^21` fixed-limb arithmetic (13 limbs for 256-bit scalars, 25 limbs covering `0..2^512 - 1` for SHA-512 / `r + k*a`, worst-case intermediate `< 2^46` well inside 61-bit signed fixnums `[-2^60, 2^60)`), zero BigInt, zero `mod`, zero secret branches.
- Wire into **BOTH** `lib/exp/crypto.aln` (landed in M3) AND `lib/acr_tls.aln` / `lib/acr_tls_crypto.aln` (`ed-sign-core`, `ed-hash-to-scalar` in M4) so TLS/QUIC handshakes also have zero BigInt/decimal-string secret ops.

#### 2. Constant-Time Fixed-Limb ECDSA P-256 (`lib/exp/crypto_p256.aln`, M4 post-HW-AEAD)
- **Field Arithmetic mod `p_256`**: 5×52-bit Montgomery (`p_256 = -1 mod 2^64`, `mu = 1`, using `fxmulhi`) OR 9×29-bit Solinas (never mix 5×52 limbs with 32-bit-aligned Solinas).
- **Scalar Arithmetic mod `n_256`**: Separate CT fixed-limb 5×52-bit Montgomery (or Barrett) multiplier mod `n_256` for `k^(n-2) mod n`, `k^(-1) * (z + r * d) mod n`, and branch-free `p256-scalar-ok` (`1 <= k < n`).
- **Point Multiplication & Affine Conversion**: Complete prime-order Renes-Costello-Batina addition formulas (branch-free for all inputs including identity and doubling), masked fixed-window comb for `[k]G` and `[d]G`, and Fermat inversion `z^(p-2) mod p`.
- **RFC 6979 & DER Release Policy**: Scope CT claim honestly to the audited per-candidate core (disclosing the `~2^-32` RFC 6979 `k >= n` retry timing event, or offering a fixed-work/extra-bits hedged variant), and perform variable-width DER encoding **only after** explicit public release of fixed-width `(r, s)`.

#### 3. Bitsliced Software AES-128 Fallback & PAL Entropy (`sys-random-bytes`, M4)
- Pair planned x86-64 hardware AES-NI + PCLMULQDQ (`w10b`) with a **bitsliced constant-time software AES-128** fallback (SubBytes, SubWord, KeySchedule, ShiftRows, MixColumns all branch-free and table-free) for AArch64, `wasm32`, and non-AES-NI x86-64.
- Replace `/proc/sys/kernel/random/uuid` reads in `lib/acr_tls.aln` (`random-uuid`/`random32`) and `lib/acr_quic_wire.aln` (`random-seed`) with Alien's existing **`sys-random-bytes`** (`src/xa_air_rt_w1_sys.aln:1683`, `!fs-ro`, backed by `rt_pal_getrandom` -> `getrandom`/`arc4random_buf`/`BCryptGenRandom`), verifying PAL failure/short-read/`EINTR` behavior per claimed target. Switch `lib/acr_quic.aln`'s all-zero X25519 check from `equal` to `bytes-ct-eq`.

#### 4. Two-Level Constant-Time Taint Verifier (`tools/ir_verify/xa_irv_ct_air.aln` + `xa_irv_ct.aln`)
Because `tools/ir_verify/xa_irv_mir.aln` verifies **post-RA physical-register x86-64 MIR only**, we implement a sound, explicitly scoped two-level analysis:

- **Level A (Target-Independent AIR-L CT-Taint, `tools/ir_verify/xa_irv_ct_air.aln`)**:
  - Covers `x86-64` and `AArch64` virtual registers, tracks heap-object content taint (`Field`, `i64-vec`, `str` slices/buffers), computes interprocedural `(value-taint, pointee-taint)` call summaries, and emits per-function object taint summaries into `--ct-spec` for Level B.
- **Level B (Post-RA x86-64 MIR CT-Taint, `tools/ir_verify/xa_irv_ct.aln`, tests in `tools/ir_verify/xa_irv_tests_ct.aln`)**:
  - Operates directly on the final x86-64 MIR artifact (`xa-dump-air-mir-to` / `xa-dump-air-mir-o2-to`), bound to the emitted code and linked helper variants (explicitly scoped to MIR trace noninterference; unaudited targets like `wasm32` and post-RA AArch64 are reported as **not assessed**).
  - **Two-Part Taint Lattice + Conservative Region Store `(value-taint, region-set)`**:
    - Maintain a shared **conservative region memory store** mapping abstract memory regions to `content-taint`. Every GPR (`rax..r15`, tracking partial registers conservatively), XMM register, and stack spill slot (`[rbp - off]`) carries BOTH `value-taint` (is the scalar/address itself secret?) and pointer provenance (`region-set`).
    - Every memory store joins the stored value's `value-taint` into **every possibly-aliased region** in the shared region store (preventing secret-store-through-alias-A / load-through-alias-B evasion!), preserving pointer provenance across loads and spills.
    - Loading through a public pointer whose target regions contain secret content yields `value-taint = secret` WITHOUT tripping the secret-address sink; object metadata words (tag/length) are classified public **only when statically proved** by allocation/layout provenance (never assumed for unproved pointers); any unattributable heap load defaults conservatively to `value-taint = secret` (fail-closed!).
    - Tracks **`RFLAGS`** taint across EVERY flag-writing instruction (conservatively joining partially preserved flags such as `inc`/`dec` or shift-by-0!), propagates `RFLAGS` taint through **every flag-reading instruction** -- including **`cmovcc`, `setcc`, `adc`, and `sbb`** -- to their destination register (preventing secret carry via `sbb` from becoming an untainted address operand!), and **fails closed on any unmodeled MIR opcode** (every admitted opcode must have an explicit, sound transfer rule covering all implicit operand reads and writes).
  - **Transitive Call & Indirect Control-Flow Soundness (Zero Blind Whitelist)**:
    - Every reachable call MUST have EITHER an audited body checked by the same pass OR a target-specific CT summary specifying pointee/global reads & writes, aliases, return taint, register clobbers, and public length/address preconditions!
    - Reject **indirect control transfers** (`jmp reg`, `call reg`) unless targets are statically proved public AND exhaustively audited.
    - Any unknown or unverified helper (`rt_big_*`, `rt_b_str`, `rt_b_equal`, `rt_b_fx_div`, `rt_b_fx_mod`, `rt_b_substring`, etc.) **fails closed** even when register arguments appear untainted (preventing hidden secret-pointee or secret-global leaks).
  - **Forbidden Sinks (on `value-taint = secret`)**:
    - Conditional branches (`jcc` on tainted `RFLAGS`; requiring `-O2` elision of fixnum tag guards or explicit zero-trap proof), `switch` jump tables, and unaudited indirect control transfers.
    - Memory address operands (base, index, or dynamic offset of loads/stores).
    - Variable-latency instructions (`idiv`/`div`), secret shift counts (`shl`/`shr`/`sar` by secret `cl`), and secret-dependent allocation sizes or allocation/GC counts (requiring an **allocation-free audited boundary** for tight CT cores or proven equal-allocation-shape traces).
  - **Explicit Declassification Policy (`--ct-spec`)**: Only named outputs at named release points may be declassified (e.g., `ct-eq` 1-bit result after full scan, X25519 all-zero check, AEAD tag validity bit after full MAC compare, ML-DSA outer retry count + accepted signature). In particular, **ML-KEM's FO re-encryption compare (`c == c'`) is NEVER declassified**.
  - **CPU ISA Scope & Self-Tests**: Document CPU guarantees (x86-64 `cmov`/BMI2; AArch64 `csel`/`PSTATE.DIT` when AArch64 post-RA is added). Negative self-tests in `xa_irv_tests_ct.aln` MUST reject: loading from a public pointer to a secret key and branching or indexing, **store-through-one-alias / load-through-another**, **secret-derived lengths**, **indirect branches**, `cmp` -> `setcc` -> `jcc`, **secret carry through `sbb`/`adc` feeding a memory address**, **unmodeled opcode fail-closed**, secret spill reload into `jcc`, secret shift count, secret `idiv`, and unverified runtime call!

#### 5. Opt-In Wipeable Backing Storage (`!secret-buf`, M4b RFC)
- Affine `(!secret-buf N)` backed by pinned non-moving memory (`MADV_DONTDUMP` on Linux) with volatile `explicit_bzero` scrubbing on drop/exit.
- **Honest Scope**: Guarantees zeroization of the `!secret-buf` backing allocation only; does NOT erase copies converted into immutable GC `str` values, register residuals, or stack spill frames, and explicitly specifies copy, swap, core-dump, and abnormal-exit behavior in `docs/CRYPTOGRAPHY.md`.

---

## 4. Post-Quantum Cryptography (PQC) & Hybrid Migration Architecture

Aligned with NIST IR 8547 (`https://csrc.nist.gov/pubs/ir/8547/final`, Oct 2026), FIPS 202/203/204/205 (`https://csrc.nist.gov/projects/post-quantum-cryptography`), and IETF 2026 RFCs/drafts (pinned revisions below), Alien adds pure (`--caps none --strict-types`), constant-time, Lean-verified lattice-based PQC.

### 4.1 Normative Standards, Pinned Revisions & Parameters

| Standard / Pinned Revision | Normative Parameters & Wire Spec | Module(s) |
|---|---|---|
| **NIST FIPS 202** | SHA-3-256, SHA-3-512, SHAKE128, SHAKE256 (Keccak-f[1600] sponge + streaming XOF) | `lib/exp/crypto_sha3.aln` |
| **NIST FIPS 203** + **SP 800-227** | `q = 3329`, `n = 256`; **ML-KEM-768**: `(k=3, eta1=2, eta2=2, du=10, dv=4)`, `ek=1184 B, dk=2400 B, ct=1088 B, ss=32 B`; **ML-KEM-1024**: `(k=4, eta1=2, eta2=2, du=11, dv=5)`, `ek=1568 B, dk=3168 B, ct=1568 B, ss=32 B`. Mandatory §7.2 `ek` check (`len(ek) == 384*k + 32` AND `ByteEncode_12(ByteDecode_12(ek[0..384*k])) == ek[0..384*k]`, leaving the trailing 32-byte seed `rho = ek[384*k..384*k+32]` unconstrained) & §7.3 `ct`/`dk` length checks (plus `H(ek) == dk[768k+32..768k+64]` and seed check if expanded `dk` import is exposed). Division-free Barrett `Compress_d` (zero `fx/`/`fx%`, preventing KyberSlash!). | `lib/exp/crypto_mlkem_ntt.aln`, `lib/exp/crypto_mlkem.aln` |
| **IETF `draft-ietf-tls-ecdhe-mlkem-05`** + **RFC 9794** | **TLS 1.3 `X25519MLKEM768` (`NamedGroup = 0x11EC = 4588`)**: client share `ek_mlkem768 (1184) \|\| pk_x25519 (32)` = 1216 B; server share `ct_mlkem768 (1088) \|\| pk_x25519 (32)` = 1120 B; shared secret `ss_mlkem768 (32) \|\| ss_x25519 (32)` = 64 B into TLS 1.3 HKDF-Extract, rejecting all-zero X25519 secret. | `lib/exp/crypto_mlkem.aln` + `lib/acr_tls*.aln` |
| **IETF `draft-ietf-sshm-mlkem-hybrid-kex-10`** | **SSH `mlkem768x25519-sha256`** combiner helper (note: Alien does not ship a full SSH transport yet): `C_INIT = ek_mlkem768 (1184) \|\| pk_x25519 (32)`, `S_REPLY = ct_mlkem768 (1088) \|\| pk_x25519 (32)`, `K = SHA-256(ss_mlkem768 \|\| ss_x25519)` encoded as SSH `string` (NOT `mpint`) in exchange hash. | `lib/exp/crypto_mlkem.aln` |
| **NIST FIPS 204** + **RFC 9881** / **RFC 9964** + **`draft-ietf-tls-mldsa-06`** | `q = 8380417 = 2^23 - 2^13 + 1`, `n = 256`; **ML-DSA-44** `(k=4,l=4,eta=2,tau=39,beta=78,gamma1=2^17,gamma2=(q-1)/88,omega=80)`, **ML-DSA-65** `(k=6,l=5,eta=4,tau=49,beta=196,gamma1=2^19,gamma2=(q-1)/32,omega=55)`, **ML-DSA-87** `(k=8,l=7,eta=2,tau=60,beta=120,gamma1=2^19,gamma2=(q-1)/32,omega=75)`. Pure ML-DSA framing `M' = 0x00 \|\| len(ctx) \|\| ctx \|\| M` rejecting `len(ctx) > 255` fail-closed (HashML-DSA `0x01\|\|...\|\|OID\|\|PH(M)` explicitly unsupported in M5; TLS 1.3 CertificateVerify uses empty FIPS `ctx = ""` with TLS CertificateVerify content as `M`). Default hedged signing (`rnd` from `sys-random-bytes`, deterministic opt-in per §5.2). OIDs `2.16.840.1.101.3.4.3.{17,18,19}`, TLS SignatureSchemes `mldsa44(0x0904)`, `mldsa65(0x0905)`, `mldsa87(0x0906)`. | `lib/exp/crypto_mldsa_ntt.aln`, `lib/exp/crypto_mldsa.aln` |
| **`draft-rosomakho-lamps-mldsa-mlkem-seed-only-00`** | **Seed-only private keys**: 64-byte `(d \|\| z)` for ML-KEM, 32-byte `xi` for ML-DSA. | `lib/exp/crypto_mlkem.aln`, `lib/exp/crypto_mldsa.aln` |
| **Future Roadmap (M6)** | **FIPS 205 / SP 800-230** (SLH-DSA stateless hash-based signatures) & **NIST HQC** (IR 8545 backup KEM once FIPS draft publishes). | Tracked in M6 |

### 4.2 PQC Constant-Time Policy & Formal Verification Obligations

1. **PQC Constant-Time Policy (Mandatory M5 Gate!)**:
   - **ML-KEM (`mlkem-keygen`, `mlkem-encaps`, `mlkem-decaps`, `X25519MLKEM768` combiner)**:
     - Division-free Barrett multiply-and-shift `Compress_d` (zero `fx/`/`fx%`, immune to KyberSlash).
     - `mlkem-encaps` (including the actual linked TLS server call path!) marks fresh secret `m`, derived coins `r`, and unreleased shared-secret material `K` as secret throughout encryption and packing.
     - `mlkem-decaps`: every correctly sized ciphertext runs the full decrypt + re-encrypt path, compares all `1088`/`1568` ciphertext bytes via full-length CT compare (`c == c'` is **never** declassified!), and selects `K'` vs `J(z || c)` by full-width bitmask with no distinct rejection status or timing.
   - **ML-DSA (`mldsa-keygen`, `mldsa-sign`, defending against TCHES 2024 "Rejected Challenges")**:
     - **Oblivious Fixed-Work Sampling for `ExpandS` and `SampleInBall`**: Standard rejection sampling in `ExpandS` (driven by secret `rho'`) and Fisher-Yates indexing in `SampleInBall` (computing `c` before signature acceptance) leak secret-dependent branches and memory indices. Both samplers MUST use **fixed-work oblivious algorithms**: squeeze a fixed public SHAKE256 byte budget (chosen so budget exhaustion probability is `< 2^-128`), scan every candidate byte/nibble with branch-free masked write-cursor updates (zero secret branches, zero secret-indexed loads/stores -- using full 256-slot masked scans for `SampleInBall` swaps!), and **fail closed** returning an explicit error (never a partial/biased polynomial) on the negligible `< 2^-128` budget exhaustion (disclosed as an observable abort event). Both samplers carry dedicated unit, fail-closed exhaustion, and Level A/B CT-taint acceptance tests!
     - Declassify **ONLY** the outer rejection-loop iteration count and final accepted signature (and explicitly exclude outer retry count timing from CT claims!).
     - Rejected `y`, `w`, `c`, `z`, `r0`, and `ct0` remain strictly secret; **ALL** four inner bound checks (`||z||_inf < gamma1 - beta`, `||r0||_inf < gamma2 - beta`, `||c*t0||_inf < gamma2`, `weight(h) <= omega`) scan **every** coefficient with bitwise masks and are **all evaluated unconditionally and combined into a single accept/reject mask** before the single outer retry branch (so *which* bound failed is NEVER leaked!).
   - Gate `mlkem-keygen`, `mlkem-encaps` (incl. TLS server path), `mlkem-decaps`, `X25519MLKEM768` combiner, `mldsa-keygen` (incl. oblivious `ExpandS`), and `mldsa-sign` (incl. oblivious `SampleInBall`) under Level A + Level B CT-taint at `-O1` and `-O2`, plus native `dudect` with a positive leak control!

2. **PQC Lean 4 Proof Obligations (`0 sorry`, Init-only, `--verify-acr-file`, explicitly split Hand-Modeled vs Extracted)**:
   - **`bench/verify/crypto/MlKemProofs.lean` [Hand-Modeled] + `MlKemNttExtracted.lean` [Extracted Source Bridge]**:
     - **Extracted bridge**: Direct extraction of `barrett_reduce`, `mont_reduce`, `ct_butterfly`, `gs_butterfly`, and division-free `compress_d` from `lib/exp/crypto_mlkem_ntt.aln` proving exact congruence mod `3329` and zero overflow across all 7 NTT layers.
     - **Hand-modeled obligations**: NTT/INTT invertibility & `basemul` in `Z_3329[X]/(X^2 - zeta)`; exact FIPS 203 `Compress_d`/`Decompress_d` circular distance mod `q` (`dist_q(Decompress_d(Compress_d(x)), x) <= round(q / 2^(d+1))`) + exact FIPS rounding & packing; §7.2 `len(ek) == 384*k + 32` and `ByteEncode_12(ByteDecode_12(ek[0..384*k])) == ek[0..384*k]` (preserving arbitrary trailing 32-byte seed `rho`) and §7.3 length validation; FO full-width masked selection (returns `K'` iff `c == c'`, else `J(z || c)`); `X25519MLKEM768` (`0x11EC`) share/combiner injectivity (`1184+32=1216`, `1088+32=1120`, `32+32=64`) and all-zero X25519 rejection. Separate extracted gates for SHA-3/SHAKE, codecs, and full KEM follow once Phase 1B byte extraction lands.
   - **`bench/verify/crypto/MlDsaProofs.lean` [Hand-Modeled] + `MlDsaNttExtracted.lean` [Extracted Source Bridge]**:
     - **Extracted bridge**: Direct extraction of Montgomery reduction mod `q = 8380417` and `Power2Round`/`Decompose` from `lib/exp/crypto_mldsa_ntt.aln`.
     - **Hand-modeled obligations**: Exact `Power2Round` (`r1 * 2^13 + r0 = r mod q` with **`-4096 < r0 <= 4096`**); exact `Decompose` including the **`r - r0 = q - 1 -> (r1 = 0, r0 = r0 - 1)`** boundary case; `MakeHint`/`UseHint` exact reconstruction; pure ML-DSA `0x00 || len(ctx) || ctx || M` framing & `len(ctx) <= 255` rejection; strict verifier checks (`||z||_inf < gamma1 - beta`, canonical monotone hint endpoints, strictly increasing indices **within each polynomial**, `weight <= omega`, zero unused bytes, and exact recomputed `c_tilde` match).

3. **Live OpenSSL 3.5+ PQC Differential & TLS 1.3 Interop**:
   - Cross-encaps/decaps (`ML-KEM-768`, `ML-KEM-1024`, `X25519MLKEM768`), explicitly verifying **tampered-ciphertext FO fallback bytes** match OpenSSL 3.5+!
   - Cross-sign/verify (`ML-DSA-44`, `ML-DSA-65`, `ML-DSA-87`) with context strings, tampered hints, and out-of-range `z`, PLUS live TLS 1.3 `X25519MLKEM768` handshake **AND** live TLS 1.3 `ML-DSA` CertificateVerify interop against OpenSSL 3.5+!

---

## 5. Empirical Assurance & Documentation Standards (`tests/crypto/`, `docs/CRYPTOGRAPHY.md`)

1. **Differential Fuzzing (`tests/crypto/diff_openssl_fuzz.py`, `diff_pqc_openssl.py`)**:
   - **Alien-First Scripting Exception & CI vs Local Skip Policy**: Python is used strictly as an external oracle test driver calling `libcrypto.so.3` (OpenSSL 3.5+) via `ctypes` and Python `hashlib`. Local developer runs print `[SKIP]` and exit 0 when `libcrypto.so.3`/`openssl` is absent (keeping optional external tools outside Alien's core build/proof dependency set), whereas **merge/CI gates MUST run on a pinned, feature-probed OpenSSL 3.5+ runner with explicit executed-test counts** -- a `[SKIP]` or `INCONCLUSIVE` timing result NEVER satisfies an M3, M4, or M5 merge gate!
   - Exact byte comparison on deterministic primitives; cross-verification / matched-nonce checks on randomized ECDSA/RSA/ML-DSA paths; tested across `-O1`, `-O2`, `--gc-size 65536`, `ALIEN_NO_SHA_NI=1`, and `aarch64` (`qemu-aarch64` is functional evidence only, never timing evidence).
2. **`dudect`-Style Timing Harness (`tests/crypto/ct_dudect_harness.aln`)**:
   - Explicitly framed as **statistical non-detection of timing leaks under stated test conditions** (never a proof of constant-time execution).
   - Runs on real native CPUs with fixed public input shapes, warmup rounds, large fixed `--gc-size` plus explicit GC-count reporting (confirming whether zero collections occurred), explicit percentile cropping, multiple independent trials, and an intentional **positive leak control**; noisy/inconclusive runs report `INCONCLUSIVE` rather than `PASS`.
3. **Dedicated Documentation (`docs/CRYPTOGRAPHY.md`)**:
   - Publishes ONLY currently shipped assurance, strictly separating extracted Lean 4 proofs, hand-modeled Lean 4 proofs, CT-taint audited functions, and empirical tests, with prominent disclaimers (no independent 3rd-party audit yet, not FIPS 140-3 validated, GC-string secret lifetimes, and clear guidance to use BoringSSL/OpenSSL via FFI v2 or a FIPS proxy for regulated/high-threat workloads).

---

## 6. Evidence-Based Merge Gates & Phased Milestones

Every change merges strictly on **verifiable technical evidence for named obligations** (never provider count alone; transient API errors or blocked reviews are recorded cleanly and never weaken gates):
1. `./build/alien-test --only 0` (Wave R0 file & function ratchets) + `./build/alien-fmt --check` + `IP_HITS=0`.
2. `./bench/verify/run_verify.aln --verify-acr-file <file>` (`0 sorry`, `-DwarningAsError=true`, 100% `#print axioms`, exact statement & provenance check on extracted bridges) for every `.lean` file; `alien-lean --self-test` for `tools/lean/`; `alien-ir-verify --self-test` for `tools/ir_verify/`.
3. Functional regression + OpenSSL 3.5+ differential tests across `-O1`, `-O2`, `GC64K`, and `aarch64`.
4. Independent adversarial review verifying every named obligation before merging onto `origin/main`.

| Milestone | Concrete Deliverables | Named Acceptance Gates |
|---|---|---|
| **M0 (Design & Docs)** | Converged `docs/ALIEN-CRYPTO-DESIGN.md` + `docs/CRYPTOGRAPHY.md` + `README`/`docs/README`/`verification-and-security` links | Design convergence; `sync-doc-links.aln --check`; `IP_HITS=0`; shipped-only matrix |
| **M1 (First Extracted Slice + Exact Gate + Classical Lean Proofs)** | Phase 1A `fxmulhi` in `tools/lean/`; exact full-module allowlist + fresh provenance check in `bench/verify/run_verify.aln:2266`; first live extracted `Field25519CoreExtracted.lean` bridge (`0 sorry`, zero `AValModel`); `bench/verify/crypto/{Field25519Proofs,Poly1305Proofs,ChaChaGhashAesProofs,Ed25519Proofs,TlsAndAsn1Proofs}.lean` + `make verify-crypto` | `alien-lean --self-test` pass; freshly generated extracted `Field` bridge theorem & statement check pass; all 5 proof files pass `--verify-acr-file`; Phase 0 pass |
| **M2 (Byte-Exact Extraction & Full `Field25519` + 256-Entry Comb Bridge)** | Phase 1B `tools/lean/xa_lean_prelude_bytes.aln` + `xa_lean_selftest_bytes.aln` (`List UInt8` `AVal.str`, exact negative-index `byte`/`sub`, `bytes-u*-at`, `strbuf-*`); `ed-comb-entry-tbl` refactor + `Field25519Extracted.lean` with full 256-entry production-literal check | Existing 512+ `make verify` theorems green; invalid UTF-8 / BigInt-offset / builder-precedence tests pass; `Field25519Extracted.lean` freshly generated & kernel-checked (`0 sorry`) |
| **M3 (Classical CT Hardening, Two-Level CT-Taint & Diff-Fuzz)** | `lib/exp/crypto_scalar25519.aln` wired into `exp.crypto`; `tests/crypto/{diff_openssl_fuzz.py,ct_dudect_harness.aln}`; Level A (`xa_irv_ct_air.aln`) + Level B (`xa_irv_ct.aln`, `xa_irv_tests_ct.aln`) conservative region-store CT-taint verifier | Pinned OpenSSL 3.5+ CI gate: 0 mismatches (6k+ executed cases, no skip, `-O1/-O2/GC64K/a64`); positive + negative CT-taint self-tests (incl. alias store/load, secret-derived lengths, indirect branches, `setcc`/`cmovcc`, `sbb`/`adc` carry-to-address, unmodeled-opcode fail-closed, unknown-call fail-closed) pass; **Level A+B CT-taint at `-O1`/`-O2` + native `dudect` (positive control triggers, no leak detected under stated test conditions, non-inconclusive)** pass on `ed-reduce64-ct`, `ed-scalar-muladd-ct`, `x25519`, `ed25519-sign`, `poly1305-mac`, `ct-eq`, and the **linked `exp.crypto` `chacha20-poly1305-seal`/`open` paths** |
| **M4 (Post-`w10b` TLS/QUIC Hardening & Ownership)** | Single-owner non-rollback TLS transmit AND receive state (write seq/epoch/pending-ct + read seq/epoch/`rbuf`) + atomic writer transition + one-shot `tls-split` handoff + RFC 8446 §5.5 limits; separate QUIC UDP datagram state machine (tied to gated RFC 9001 QUIC migration or production-linked private-handshake model, explicitly excluding Initial from confidentiality/auth/cross-connection key separation) + RFC 9001 §6.6 per-suite limits (`2^36` ChaCha20 / `2^52` & `2^23` AES-GCM); fail-closed missing-trust enforcement across BOTH TLS (`acr-tls-connect`/`acr-tls-connect-opts`) and QUIC (`acr_quic`) authenticated clients (isolating any intentionally unauthenticated API behind an explicit `insecure` name); `lib/exp/crypto_p256.aln` (CT mod `p` & mod `n`); wire `crypto_scalar25519` into `acr_tls`; bitsliced SW AES fallback; `sys-random-bytes` in `acr_tls`/`acr_quic_wire`; Poly1305/ChaCha/Ed25519 dedup; `!secret-buf` RFC | All ACR TLS/QUIC/gRPC/DB/Web tests green; HW-vs-scalar OpenSSL parity (pinned CI, no skip); zero TLS perf regression; **Level A+B CT-taint at `-O1`/`-O2` + native `dudect`** pass on `ecdsa-p256-sign` (per-candidate core + mod-`n` inverse), **the full linked AES-GCM and ChaCha20-Poly1305 seal/open paths across `acr_tls` and `acr_quic` (including GHASH, Poly1305, tag verification, key schedule, and dispatch with EVERY shipped HW and SW backend forced)**, **QUIC header protection (`hp-mask`, both ChaCha20 and AES-128-ECB)**, and the `acr_tls` Ed25519 scalar path; **named M4 negative tests** pass: partial TLS write resends exact unsent suffix, unknown offset/cancel/exception poisons writer, old write handle cannot be reused, **stale read handle with a complete buffered record is rejected without redelivering plaintext**, **double-`tls-split` and post-handoff read/write through the original handle are rejected**, `KeyUpdate` triggers before `2^24.5` AES-GCM records, QUIC send failure/loss retransmits with fresh packet numbers, QUIC forgery budget (`2^36` ChaCha20 / `2^52` AES-GCM) closes connection, **both TLS (`acr-tls-connect` & `acr-tls-connect-opts` without CA/pin) and QUIC (empty-pin) fail closed on validly signed untrusted server flights without releasing app data**, **both TLS and QUIC reject a trusted CA chain issued for the wrong hostname/IP identity**, and TLS/QUIC handshakes reject transcript tampering / untrusted cert / failed required client auth |
| **M5 (Post-Quantum Cryptography -- FIPS 202/203/204 + Hybrid TLS)** | `lib/exp/crypto_sha3.aln`, `lib/exp/crypto_mlkem{_ntt,}.aln` (ML-KEM-768/1024, `X25519MLKEM768` `0x11EC`, SSH `mlkem768x25519-sha256` combiner), `lib/exp/crypto_mldsa{_ntt,}.aln` (ML-DSA-44/65/87 with fixed-work oblivious `ExpandS` & `SampleInBall`), `bench/verify/crypto/{MlKemProofs,MlKemNttExtracted,MlDsaProofs,MlDsaNttExtracted}.lean`, TLS 1.3 `X25519MLKEM768` + `mldsa65` integration | Pinned OpenSSL 3.5+ CI gate (executed, no skip): live cross-encaps/decaps (incl. FO fallback bytes!), cross-sign/verify, live TLS 1.3 `X25519MLKEM768` handshake + live ML-DSA CertificateVerify interop (0 mismatches); `MlKem*` & `MlDsa*` proofs pass `--verify-acr-file` (`0 sorry`); dedicated unit + fail-closed budget-exhaustion tests for oblivious `ExpandS` and `SampleInBall`; **Level A+B CT-taint at `-O1`/`-O2` + native `dudect` (non-inconclusive)** pass on `mlkem-keygen`, `mlkem-encaps` (incl. TLS server path), `mlkem-decaps`, `X25519MLKEM768` combiner, `mldsa-keygen` (`ExpandS`), and `mldsa-sign` (`SampleInBall`) |
