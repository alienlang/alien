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
| `aes128gcm_16k` | 20,000 | `bytes-aes128-gcm-seal` / `-open` (AES-NI + PCLMULQDQ) | seal 16 KiB, open and check, next plaintext = ciphertext |
| `chacha20poly1305_16k` | 10,000 | `bytes-chacha20-poly1305-seal` / `-open` (AVX2) | same chain as AES-GCM |
| `sha256_64k` | 10,000 | `sha256` builtin (SHA-NI) | hash a fixed 64 KiB buffer |
| `sha3_256_16k` | 2,000 | `exp.crypto_sha3/sha3-256` | hash a fixed 16 KiB buffer |
| `x25519` | 1,000 | `exp.crypto/x25519` | RFC 7748 section 5.2 iteration `(k, u) <- (X25519(k, u), k)` |
| `ed25519_sign` | 1,000 | `exp.crypto/ed25519-sign` | RFC 8032 sign, next message = signature |
| `ed25519_verify` | 1,000 | `exp.crypto/ed25519-verify` | verify one fixed signature |
| `p256_sign` | 1,000 | `exp.x509_crypto/p256-sign` (`exp.crypto_p256` core) | RFC 6979 ECDSA P-256/SHA-256, next message = `r \|\| s` |
| `p256_verify` | 1,000 | `exp.x509_crypto/p256-verify` (`exp.crypto_p256` core) | hash + verify one fixed signature |
| `mlkem768_keygen` | 1,000 | `exp.crypto_mlkem/mlkem768-keygen-internal` | FIPS 203 keygen from `d \|\| z`, next `d` = first 32 bytes of `ek` |
| `mlkem768_encaps` | 1,000 | `exp.crypto_mlkem/mlkem768-encaps-internal` | derandomized encaps, next `m` = shared secret |
| `mlkem768_decaps` | 1,000 | `exp.crypto_mlkem/mlkem768-decaps` | decaps one fixed ciphertext, check shared secret |
| `mldsa65_sign` | 100 | `exp.crypto_mldsa/mldsa-sign-deterministic` | FIPS 204 deterministic (`rnd = 0^32`), empty context, next message = signature |
| `mldsa65_verify` | 300 | `exp.crypto_mldsa/mldsa-verify` | verify one fixed signature |

The baselines use the matching deterministic entry points. OpenSSL: `OSSL_PKEY_PARAM_ML_KEM_SEED`, the `ikme` encapsulation parameter, `OSSL_PKEY_PARAM_ML_DSA_SEED`, `deterministic=1` message signing, and `nonce-type=1` (RFC 6979) ECDSA. Go: `mlkem.NewDecapsulationKey768`, `mlkemtest.Encapsulate768`, `mldsa.PrivateKey.SignDeterministic`, and `ecdsa.PrivateKey.Sign(nil, ...)` (RFC 6979). Go's standard library does not export ChaCha20-Poly1305 (it lives in `golang.org/x/crypto`), so the Go arm reports that workload as `SKIP` instead of pulling in an external module.

## Verification Invariants

- **Bit-exact digest parity before any timing.** Each arm's `verify` action runs every workload at its timed iteration count and prints `<workload>/<iters>=<SHA-256 of final output>`. The runner takes Alien as the reference and fails closed on any digest, workload-name or iteration-count mismatch. Only an explicit `SKIP` is tolerated, and it is reported. On the reference host all 14 workloads match OpenSSL and 13/14 match Go (ChaCha20-Poly1305 skipped).
- **Known-answer anchor.** The `x25519` loop is the RFC 7748 1,000-iteration test, so its final output is the published `684cf59b...532c51` value in every arm.
- **Fail-closed loops.** AEAD opens, decapsulations and every signature verification are checked inside the timed loop. A rejection aborts the arm, so a broken verifier cannot be timed as fast.
- **Same work in every arm.** Arms use identical inputs, iteration counts and chaining. The timed region is one call of the workload function, after a 10% warmup call. It includes the same small one-time setup (input generation, key derivation, one reference signature or encapsulation) in every arm, which is under about 2% of the timed region.
- **Pinned and interleaved.** Every process runs under `taskset -c <cpu-pin>`. Each round measures every workload on every arm, and arm order rotates per workload and per round so ordering and cache warmth do not favor any arm. Cells report the median over rounds, with the interquartile range as a percentage of the median time. Ratios are Alien throughput divided by baseline throughput. Values under `0.97x` (outside a 3% noise band) are bolded as gaps.

## Baseline Measurements

AMD EPYC Genoa x86-64 (AES-NI, PCLMULQDQ, SHA-NI, AVX2, AVX-512), Linux, one pinned core (`taskset -c 7`), 5 interleaved rounds, OpenSSL 3.5.9, Go 1.27.3, Alien `-O2` from this branch. Throughput: MB/s (10^6 bytes; AEAD rows count each 16 KiB payload once per seal+open pair) or ops/s.

| Workload | Iters | Unit | Alien -O2 | OpenSSL | Go | Alien/OpenSSL | Alien/Go |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| aes128gcm_16k | 20000 | MB/s | 594 (+-0.3%) | 7,682 (+-0.4%) | 2,349 (+-0.3%) | **0.08x** | **0.25x** |
| chacha20poly1305_16k | 10000 | MB/s | 335 (+-0.5%) | 1,646 (+-0.5%) | SKIP | **0.20x** | n/a |
| sha256_64k | 10000 | MB/s | 1,447 (+-0.1%) | 1,445 (+-0.1%) | 1,445 (+-0.1%) | 1.00x | 1.00x |
| sha3_256_16k | 2000 | MB/s | 50 (+-0.6%) | 433 (+-0.3%) | 307 (+-0.4%) | **0.12x** | **0.16x** |
| x25519 | 1000 | ops/s | 7,325 (+-1.2%) | 15,211 (+-0.9%) | 11,634 (+-0.3%) | **0.48x** | **0.63x** |
| ed25519_sign | 1000 | ops/s | 8,803 (+-1.2%) | 32,022 (+-0.2%) | 46,301 (+-0.5%) | **0.27x** | **0.19x** |
| ed25519_verify | 1000 | ops/s | 4,876 (+-0.2%) | 10,878 (+-0.2%) | 19,852 (+-0.2%) | **0.45x** | **0.25x** |
| p256_sign | 1000 | ops/s | 1,606 (+-0.1%) (pre-comb, see below) | 43,964 (+-0.3%) | 38,997 (+-0.4%) | **0.04x** | **0.04x** |
| p256_verify | 1000 | ops/s | 2,913 (+-0.3%) (pre-comb, see below) | 17,000 (+-0.1%) | 14,876 (+-0.1%) | **0.17x** | **0.20x** |
| mlkem768_keygen | 1000 | ops/s | 6,479 (+-1.0%) | 21,045 (+-1.5%) | 14,992 (+-0.8%) | **0.31x** | **0.43x** |
| mlkem768_encaps | 1000 | ops/s | 6,070 (+-0.3%) | 33,964 (+-0.2%) | 14,558 (+-1.0%) | **0.18x** | **0.42x** |
| mlkem768_decaps | 1000 | ops/s | 4,744 (+-2.2%) | 21,898 (+-0.5%) | 14,882 (+-0.2%) | **0.22x** | **0.32x** |
| mldsa65_sign | 100 | ops/s | 83 (+-0.9%) | 1,000 (+-0.7%) | 1,355 (+-0.3%) | **0.08x** | **0.06x** |
| mldsa65_verify | 300 | ops/s | 762 (+-1.2%) | 5,336 (+-1.3%) | 10,974 (+-0.6%) | **0.14x** | **0.07x** |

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

Ordered by how far Alien trails the fastest baseline (PQC and SHA-3 rows from the after run above, P-256 rows from the P-256 run above, the others from the table above):

| Workload | Fastest baseline | Gap | Notes |
| --- | --- | ---: | --- |
| `aes128gcm_16k` | OpenSSL | 12.9x | HW builtin runs far below AES-NI/VAES peak; includes one 16 KiB copy per chain step |
| `ed25519_sign` | Go | 5.3x | `ed25519-sign` recomputes the public key from the seed on every call (an extra base-point multiply) |
| `chacha20poly1305_16k` | OpenSSL | 4.9x | AVX2 4-block keystream; OpenSSL selects wider SIMD paths on this CPU |
| `ed25519_verify` | Go | 4.1x | variable-time `[k]A` and base multiply |
| `mldsa65_sign` | Go | 3.0x | re-expands the key (matrix `A`, `s1`, `s2`, `t0`) from `xi` on every call; fixed-work oblivious `ExpandS` / `SampleInBall` compaction and scalar `i64-vec-ntt` |
| `p256_verify` | OpenSSL | 3.0x | 256 variable-base Jacobian doublings on the pure-Alien 5x52-bit field product (no assembly multiplier) |
| `p256_sign` | OpenSSL | 3.0x | 60 comb mixed additions, 12 Jacobian doublings and two safegcd inversions on the pure-Alien field product, plus RFC 6979 HMAC-DRBG nonce derivation |
| `mldsa65_verify` | Go | 2.8x | SHAKE128 matrix expansion plus scalar NTT and pointwise products |
| `mlkem768_encaps` | OpenSSL | 2.1x | scalar runtime Keccak and NTT versus OpenSSL assembly Keccak |
| `x25519` | OpenSSL | 2.1x | 5x51-bit ladder; baselines use tuned 64-bit or assembly field multiplies |
| `mlkem768_decaps` | OpenSSL | 1.8x | re-encrypt + FO comparison, Keccak + NTT bound |
| `sha3_256_16k` | OpenSSL | 1.5x | portable scalar `bytes-keccak-*` runtime code versus OpenSSL's hand-scheduled assembly |
| `mlkem768_keygen` | OpenSSL | 1.2x | SHAKE128 matrix expansion bound (already 1.19x faster than Go) |
| `sha256_64k` | parity | 1.0x | SHA-NI builtin matches OpenSSL and Go |

Numbers move with compiler and library changes. Re-run `./bench/crypto/run.aln` after any crypto performance change and update this table from its output.
