# Classical + PQC Crypto Benchmark Suite

Pinned, interleaved, SHA-256-cross-verified comparison of Alien `-O2` against OpenSSL 3.5 (C `-O3 -march=native`, EVP APIs) and the Go standard library (`crypto/*`) across Alien's full classical and post-quantum crypto stack. It follows the conventions of [`bench/crypto_proto/run.aln`](../crypto_proto/run.aln).

## Reproduce

```sh
mkdir -p /tmp/crypto-bench
./bench/crypto/run.aln /tmp/crypto-bench 7 5    # <scratch-dir> <cpu-pin> [rounds, default 5]
```

The runner needs `build/alien` (override with `$ALIEN_BIN`), `taskset` and `uptime`. The OpenSSL arm (`gcc` + OpenSSL >= 3.5 headers and `-lcrypto`, override the compiler with `$CC`) and the Go arm (Go >= 1.26, override with `$ALIEN_GO_BIN`) are optional: a missing tool or a failed build prints `[SKIP] ...` and the run continues with the remaining arms.

| File | Role |
| --- | --- |
| [`run.aln`](run.aln) | Pure-Alien runner: builds every arm, checks digest parity, runs pinned interleaved rounds, prints the Markdown report |
| [`alien_arm.aln`](alien_arm.aln) | Alien arm, compiled `-O2 --strict-types --caps io` (builtins + `lib/exp/crypto*`, `lib/exp/x509_crypto.aln`) |
| [`baseline_openssl.c`](baseline_openssl.c) | OpenSSL EVP arm, `gcc -std=c11 -O3 -march=native -Wall -Wextra -Werror ... -lcrypto` |
| [`baseline_go.go`](baseline_go.go) | Go stdlib arm, `go build` with no external modules |

## Workloads

Each workload is a fixed-count deterministic loop. Inputs are the shared pattern `byte[i] = (i * mul + add) & 255`. Where possible each iteration's output feeds the next iteration (a chain), so the final output depends on every iteration.

| Workload | Iters | Alien API | Loop |
| --- | ---: | --- | --- |
| `aes128gcm_16k` | 20,000 | `bytes-aes128-gcm-seal` / `-open` (VAES + VPCLMULQDQ, else AES-NI + PCLMULQDQ) | seal 16 KiB, open and check, next plaintext = ciphertext |
| `aes256gcm_16k` | 20,000 | `bytes-aes256-gcm-seal` / `-open` (same leaves, 14 rounds) | same chain as `aes128gcm_16k` |
| `chacha20poly1305_16k` | 10,000 | `bytes-chacha20-poly1305-seal` / `-open` (fused 8-block AVX2 / AVX-512VL ChaCha20 + Poly1305) | same chain as AES-GCM |
| `sha256_64k` | 10,000 | `sha256` builtin (SHA-NI) | hash a fixed 64 KiB buffer |
| `sha512_64k` | 10,000 | `bytes-sha512` builtin (BMI2 + AVX leaf) | hash a fixed 64 KiB buffer |
| `sha3_256_16k` | 2,000 | `exp.crypto_sha3/sha3-256` (x86-64 scalar Keccak leaf) | hash a fixed 16 KiB buffer |
| `x25519` | 1,000 | `exp.crypto/x25519` | RFC 7748 section 5.2 iteration `(k, u) <- (X25519(k, u), k)` |
| `ed25519_sign` | 1,000 | `exp.crypto/ed25519-sign-expanded` (key from `ed25519-expand-key` once) | RFC 8032 sign, next message = signature |
| `ed25519_verify` | 1,000 | `exp.crypto/ed25519-verify` | verify one fixed signature |
| `p256_sign` | 1,000 | `exp.x509_crypto/p256-sign` (`exp.crypto_p256` core) | RFC 6979 ECDSA P-256/SHA-256, next message = `r \|\| s` |
| `p256_verify` | 1,000 | `exp.x509_crypto/p256-verify` (`exp.crypto_p256` core) | hash + verify one fixed signature |
| `mlkem768_keygen` | 1,000 | `exp.crypto_mlkem/mlkem768-keygen-internal` | FIPS 203 keygen from `d \|\| z`, next `d` = first 32 bytes of `ek` |
| `mlkem768_encaps` | 1,000 | `exp.crypto_mlkem/mlkem-encaps-expanded` (key from `mlkem768-expand-ek` once) | derandomized encaps, next `m` = shared secret |
| `mlkem768_decaps` | 1,000 | `exp.crypto_mlkem/mlkem-decaps-expanded` (key from `mlkem768-expand-dk` once) | decaps one fixed ciphertext, check shared secret |
| `mldsa65_sign` | 100 | `exp.crypto_mldsa/mldsa-sign-expanded-deterministic` (key from `mldsa-expand-sk` once) | FIPS 204 deterministic (`rnd = 0^32`), empty context, next message = signature |
| `mldsa65_verify` | 300 | `exp.crypto_mldsa/mldsa-verify-expanded` (key from `mldsa-expand-pk` once) | verify one fixed signature |

Like the OpenSSL `EVP_PKEY` and Go key objects, which decode and expand a key once when it is created, the Alien arm expands each Ed25519, ML-KEM and ML-DSA key once outside the timed loop (the expanded-key calls return the same bytes as the one-shot APIs, and the digest check covers them). The baselines use the matching deterministic entry points. OpenSSL: `OSSL_PKEY_PARAM_ML_KEM_SEED`, the `ikme` encapsulation parameter, `OSSL_PKEY_PARAM_ML_DSA_SEED`, `deterministic=1` message signing, and `nonce-type=1` (RFC 6979) ECDSA. Go: `mlkem.NewDecapsulationKey768`, `mlkemtest.Encapsulate768`, `mldsa.PrivateKey.SignDeterministic`, and `ecdsa.PrivateKey.Sign(nil, ...)` (RFC 6979). Go's standard library does not export ChaCha20-Poly1305 (it lives in `golang.org/x/crypto`), so the Go arm reports that workload as `SKIP` instead of pulling in an external module.

## Verification Invariants

- **Bit-exact digest parity before any timing.** Each arm's `verify` action runs every workload at its timed iteration count and prints `<workload>/<iters>=<SHA-256 of final output>`. The runner takes Alien as the reference and fails closed on any digest, workload-name or iteration-count mismatch. Only an explicit `SKIP` is tolerated, and it is reported. On the reference host all 16 workloads match OpenSSL and 15/16 match Go (ChaCha20-Poly1305 skipped).
- **Known-answer anchor.** The `x25519` loop is the RFC 7748 1,000-iteration test, so its final output is the published `684cf59b...532c51` value in every arm.
- **Fail-closed loops.** AEAD opens, decapsulations and every signature verification are checked inside the timed loop. A rejection aborts the arm, so a broken verifier cannot be timed as fast.
- **Same work in every arm.** Arms use identical inputs, iteration counts and chaining. The timed region is one call of the workload function, after a 10% warmup call. It includes the same small one-time setup (input generation, key derivation, one reference signature or encapsulation) in every arm, which is under about 2% of the timed region.
- **Pinned and interleaved.** Every process runs under `taskset -c <cpu-pin>`. Each round measures every workload on every arm, and arm order rotates per workload and per round so ordering and cache warmth do not favor any arm. Cells report the median over rounds, with the interquartile range as a percentage of the median time. Ratios are Alien throughput divided by baseline throughput. Values under `0.97x` (outside a 3% noise band) are bolded as gaps.

## Baseline Measurements

AMD EPYC Genoa x86-64 (AES-NI, PCLMULQDQ, VAES, VPCLMULQDQ, SHA-NI, AVX2, AVX-512, BMI2), Linux, one pinned core (`taskset -c 7`), 3 interleaved rounds (`./bench/crypto/run.aln <dir> 7 3`), OpenSSL 3.5.9, Go 1.27.3, Alien `-O2` from this branch. Throughput: MB/s (10^6 bytes; AEAD rows count each 16 KiB payload once per seal+open pair) or ops/s.

| Workload | Iters | Unit | Alien -O2 | OpenSSL | Go | Alien/OpenSSL | Alien/Go |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| aes128gcm_16k | 20000 | MB/s | 2,354 (+-3.5%) | 7,758 (+-0.8%) | 2,354 (+-1.1%) | **0.30x** | 1.00x |
| aes256gcm_16k | 20000 | MB/s | 1,960 (+-0.8%) | 6,766 (+-0.7%) | 2,142 (+-7.9%) | **0.29x** | **0.91x** |
| chacha20poly1305_16k | 10000 | MB/s | 1,203 (+-0.3%) | 1,648 (+-0.1%) | SKIP | **0.73x** | n/a |
| sha256_64k | 10000 | MB/s | 1,449 (+-0.1%) | 1,450 (+-0.1%) | 1,447 (+-0.1%) | 1.00x | 1.00x |
| sha512_64k | 10000 | MB/s | 645 (+-0.3%) | 840 (+-1.6%) | 729 (+-0.9%) | **0.77x** | **0.88x** |
| sha3_256_16k | 2000 | MB/s | 385 (+-0.5%) | 434 (+-0.1%) | 315 (+-0.2%) | **0.89x** | 1.22x |
| x25519 | 1000 | ops/s | 7,788 (+-0.2%) | 15,258 (+-0.3%) | 11,643 (+-0.4%) | **0.51x** | **0.67x** |
| ed25519_sign | 1000 | ops/s | 20,349 (+-0.4%) | 31,954 (+-0.6%) | 46,465 (+-0.2%) | **0.64x** | **0.44x** |
| ed25519_verify | 1000 | ops/s | 5,449 (+-0.2%) | 10,813 (+-0.6%) | 19,955 (+-0.6%) | **0.50x** | **0.27x** |
| p256_sign | 1000 | ops/s | 14,735 (+-0.4%) | 44,175 (+-0.5%) | 39,129 (+-0.1%) | **0.33x** | **0.38x** |
| p256_verify | 1000 | ops/s | 5,697 (+-0.1%) | 17,040 (+-0.4%) | 14,923 (+-0.1%) | **0.33x** | **0.38x** |
| mlkem768_keygen | 1000 | ops/s | 34,051 (+-0.2%) | 21,144 (+-0.1%) | 15,171 (+-0.6%) | 1.61x | 2.24x |
| mlkem768_encaps | 1000 | ops/s | 60,852 (+-0.3%) | 34,163 (+-0.2%) | 14,926 (+-0.2%) | 1.78x | 4.08x |
| mlkem768_decaps | 1000 | ops/s | 38,651 (+-0.6%) | 21,982 (+-0.4%) | 15,063 (+-0.1%) | 1.76x | 2.57x |
| mldsa65_sign | 100 | ops/s | 1,262 (+-0.2%) | 1,005 (+-0.1%) | 1,364 (+-0.1%) | 1.25x | **0.92x** |
| mldsa65_verify | 300 | ops/s | 12,783 (+-0.2%) | 5,385 (+-0.1%) | 11,023 (+-0.1%) | 2.37x | 1.16x |

### SIMD PQC, scalar Keccak and pre-expanded keys: before vs after

Same host and settings (`./bench/crypto/run.aln <dir> 7 3`), before and after: a scalar x86-64 Keccak-f[1600] leaf behind every Keccak builtin; the AVX2 4-lane Keccak (`bytes-keccak-xof4x`) batching four SHAKE streams for the ML-KEM matrix and CBD noise and the ML-DSA `ExpandA` / `ExpandS` / `ExpandMask`; AVX2 4-lane `i64-vec-ntt` and the new `i64-vec-pqmul` builtin (AVX2 leaf, portable fallback) for the ML-DSA pointwise products and the ML-KEM BaseCaseMultiply; and the expanded-key APIs (`mlkem768-expand-ek` / `-expand-dk`, `mldsa-expand-sk` / `-expand-pk`, `ed25519-expand-key`) in the Alien arm, mirroring the key objects of both baselines. Every output stayed bit-identical (16/16 OpenSSL digests, 15/16 Go); `ALIEN_NO_HW_PQC=1` selects the portable runtime code with the same results. The other rows did not change.

| Workload | Unit | Before | After | Speedup | After / OpenSSL | After / Go |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| sha3_256_16k | MB/s | 250 | 385 | 1.54x | 0.89x | 1.22x |
| ed25519_sign | ops/s | 10,529 | 20,349 | 1.93x | 0.64x | 0.44x |
| mlkem768_keygen | ops/s | 18,446 | 34,051 | 1.85x | 1.61x | 2.24x |
| mlkem768_encaps | ops/s | 16,242 | 60,852 | 3.75x | 1.78x | 4.08x |
| mlkem768_decaps | ops/s | 12,353 | 38,651 | 3.13x | 1.76x | 2.57x |
| mldsa65_sign | ops/s | 468 | 1,262 | 2.70x | 1.25x | 0.92x |
| mldsa65_verify | ops/s | 3,693 | 12,783 | 3.46x | 2.37x | 1.16x |

### Hardware AEAD and SHA-512 leaves: before vs after

Same host and settings (`./bench/crypto/run.aln <dir> 7 5`), before and after the 8-block VAES + VPCLMULQDQ AES-GCM loop with GHASH stitched into the AES rounds and one-pass opens, the fused 8-block AVX2 / AVX-512VL ChaCha20 + radix-2^64 Poly1305 leaf, and the `bytes-sha512` / `bytes-sha384` builtins (BMI2 `rorx` rounds with a 2-word AVX message schedule on x86-64; previously `exp.crypto/sha512` ran pure-Alien split 32-bit lanes, measured here on the same 64 KiB input with the previous library). The before columns are medians of 5 pinned runs of the previous build. All outputs stayed bit-identical: 16/16 digests match OpenSSL and 15/16 match Go. Each AEAD row is one seal plus one open of 16 KiB, so a single seal or open runs at about twice the table figure (16 KiB AES-128-GCM seal: 5.1 GB/s VAES, 2.8 GB/s with `ALIEN_NO_HW_AEAD=2`; AES-256-GCM seal: 4.6 GB/s).

| Workload | Unit | Before | After | Speedup | After / OpenSSL | After / Go |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| aes128gcm_16k | MB/s | 1,332 | 2,258 | 1.7x | 0.29x | 0.96x |
| aes256gcm_16k | MB/s | n/a (new workload) | 1,962 | n/a | 0.30x | 0.93x |
| chacha20poly1305_16k | MB/s | 337 | 1,199 | 3.6x | 0.73x | n/a |
| sha512_64k | MB/s | 59 (`exp.crypto/sha512`) | 645 | 10.9x | 0.77x | 0.88x |

### PQC and SHA-3 acceleration: before vs after

Measured with `./bench/crypto/run.aln <dir> 0 3` (one pinned core, `taskset -c 0`, 3 interleaved rounds) on the same host, before and after moving Keccak-f[1600] and the sponge into the constant-time runtime builtins `bytes-keccak-f1600` / `bytes-keccak-absorb` / `bytes-keccak-sponge`, the ML-KEM and ML-DSA NTTs into the runtime builtin `i64-vec-ntt`, and replacing the quadratic oblivious ML-DSA `ExpandS` and `SampleInBall` loops with an `O(n log n)` order-preserving compaction network (plus a variable-time `SampleInBall` for the public challenge in verification). Every output stayed bit-identical: the runner's SHA-256 digests still match OpenSSL on 14/14 workloads and Go on 13/14. The other workloads did not change.

| Workload | Unit | Before | After | Speedup | After / OpenSSL | After / Go |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| sha3_256_16k | MB/s | 62 | 288 | 4.6x | 0.66x | 0.94x |
| mlkem768_keygen | ops/s | 7,509 | 18,055 | 2.4x | 0.85x | 1.19x |
| mlkem768_encaps | ops/s | 6,991 | 16,247 | 2.3x | 0.47x | 1.10x |
| mlkem768_decaps | ops/s | 5,519 | 12,160 | 2.2x | 0.55x | 0.81x |
| mldsa65_sign | ops/s | 90 | 459 | 5.1x | 0.46x | 0.34x |
| mldsa65_verify | ops/s | 783 | 3,898 | 5.0x | 0.73x | 0.35x |

### P-256 comb and safegcd: before vs after

Measured with `./bench/crypto/run.aln <dir> 7 5` (one pinned core, `taskset -c 7`, 5 interleaved rounds) on the same host, before and after moving P-256 into [`lib/exp/crypto_p256.aln`](../../lib/exp/crypto_p256.aln): allocation-free 5x52-bit Montgomery limbs on unboxed `(values ...)` with an unrolled radix-2^26 product, a precomputed 16 x 8 odd-multiple fixed-base comb for `[k]G` (masked full-table scans, no per-call table build or 256-doubling ladder), constant-time safegcd inversions mod `p` and `n` in place of Fermat chains, and wNAF-7 (G) / wNAF-5 (Q) interleaved verification in place of the BigInt `mod-inv` and Shamir ladder. Every output stayed bit-identical (14/14 OpenSSL digests, 13/14 Go); signing stays constant time.

| Workload | Unit | Before | After | Speedup | After / OpenSSL | After / Go |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| p256_sign | ops/s | 1,606 | 14,706 (+-0.4%) | 9.2x | 0.34x | 0.38x |
| p256_verify | ops/s | 2,913 | 5,641 (+-1.4%) | 1.94x | 0.33x | 0.38x |

Verification remains bound by its 256 variable-base doublings (8 field products each); the pure-Alien field product costs about 40 ns versus about 10 ns for OpenSSL's assembly.

### Gaps (targets for follow-up optimization)

Ordered by how far Alien trails the fastest baseline (all rows from the main table above):

| Workload | Fastest baseline | Gap | Notes |
| --- | --- | ---: | --- |
| `ed25519_verify` | Go | 3.7x | variable-time `[k]A` and base multiply on the pure-Alien 5x51-bit field product |
| `aes256gcm_16k` | OpenSSL | 3.5x | same as AES-128-GCM with 14 rounds |
| `aes128gcm_16k` | OpenSSL | 3.3x | 8-block ymm VAES loop; OpenSSL runs 16 blocks per iteration in zmm registers with AVX-512 VAES / VPCLMULQDQ; includes one 16 KiB copy per chain step |
| `p256_sign` | OpenSSL | 3.0x | 60 comb mixed additions, 12 Jacobian doublings and two safegcd inversions on the pure-Alien field product, plus RFC 6979 HMAC-DRBG nonce derivation |
| `p256_verify` | OpenSSL | 3.0x | 256 variable-base Jacobian doublings on the pure-Alien 5x52-bit field product (no assembly multiplier) |
| `ed25519_sign` | Go | 2.3x | one fixed-base comb multiplication and an inversion on the pure-Alien field product (the public key is now computed once) |
| `x25519` | OpenSSL | 2.0x | 5x51-bit ladder; baselines use tuned 64-bit or assembly field multiplies |
| `chacha20poly1305_16k` | OpenSSL | 1.4x | fused 8-block ymm leaf with scalar Poly1305; OpenSSL uses zmm ChaCha20 and vectorized Poly1305 |
| `sha512_64k` | OpenSSL | 1.3x | scalar `rorx` rounds are bound by integer-pipe throughput; x86-64 has no SHA-512 instructions on this CPU |
| `sha3_256_16k` | OpenSSL | 1.13x | scalar Keccak leaf versus OpenSSL's lane-complementing assembly (Alien is 1.22x faster than Go) |
| `mldsa65_sign` | Go | 1.08x | fixed-work oblivious `SampleInBall` compaction and pure-Alien hint / decompose passes (Alien is 1.25x faster than OpenSSL) |
| `sha256_64k` | parity | 1.0x | SHA-NI builtin matches OpenSSL and Go |
| `mlkem768_*`, `mldsa65_verify` | none | n/a | Alien leads both baselines |

Numbers move with compiler and library changes. Re-run `./bench/crypto/run.aln` after any crypto performance change and update this table from its output.
