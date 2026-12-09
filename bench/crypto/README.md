# Classical + PQC Crypto Benchmark Suite

Pinned, interleaved, SHA-256-cross-verified comparison of Alien `-O2` against OpenSSL 3.5 (C `-O3 -march=native`, EVP APIs) and the Go standard library (`crypto/*`) across Alien's full classical and post-quantum crypto stack. It follows the conventions of [`bench/crypto_proto/run.aln`](../crypto_proto/run.aln).

## Reproduce

```sh
mkdir -p /tmp/crypto-bench
GOFIPS140=off ./bench/crypto/run.aln /tmp/crypto-bench 7 5    # <scratch-dir> <cpu-pin> [rounds, default 5]
```

The runner needs `build/alien` (override with `$ALIEN_BIN`), `taskset` and `uptime`. The OpenSSL arm (`gcc` + OpenSSL >= 3.5 headers and `-lcrypto`, override the compiler with `$CC`) and the Go arm (Go >= 1.26, override with `$ALIEN_GO_BIN`) are optional: a missing tool or a failed build prints `[SKIP] ...` and the run continues with the remaining arms.

- **[`run.aln`](run.aln):** Pure-Alien runner: builds every arm, checks digest parity, runs pinned interleaved rounds, prints the Markdown report
- **[`alien_arm.aln`](alien_arm.aln):** Alien arm, compiled `-O2 --strict-types --caps io` (builtins + `lib/crypto*`, `lib/x509_crypto.aln`)
- **[`baseline_openssl.c`](baseline_openssl.c):** OpenSSL EVP arm, `gcc -std=c11 -O3 -march=native -Wall -Wextra -Werror ... -lcrypto`
- **[`baseline_go.go`](baseline_go.go):** Go stdlib arm, `go build` with no external modules

## Workloads

Each workload is a fixed-count deterministic loop. Inputs are the shared pattern `byte[i] = (i * mul + add) & 255`. Where possible each iteration's output feeds the next iteration (a chain), so the final output depends on every iteration.

- **`aes128gcm_16k`:**
  - **Iters:** 20,000
  - **Alien API:** `bytes-aes128-gcm-seal` / `-open` (VAES + VPCLMULQDQ, else AES-NI + PCLMULQDQ)
  - **Loop:** seal 16 KiB, open and check, next plaintext = ciphertext
- **`aes256gcm_16k`:**
  - **Iters:** 20,000
  - **Alien API:** `bytes-aes256-gcm-seal` / `-open` (same leaves, 14 rounds)
  - **Loop:** same chain as `aes128gcm_16k`
- **`chacha20poly1305_16k`:**
  - **Iters:** 10,000
  - **Alien API:** `bytes-chacha20-poly1305-seal` / `-open` (fused 8-block AVX2 / AVX-512VL ChaCha20 + Poly1305)
  - **Loop:** same chain as AES-GCM
- **`sha256_64k`:**
  - **Iters:** 10,000
  - **Alien API:** `sha256` builtin (SHA-NI)
  - **Loop:** hash a fixed 64 KiB buffer
- **`sha512_64k`:**
  - **Iters:** 10,000
  - **Alien API:** `bytes-sha512` builtin (BMI2 + AVX leaf)
  - **Loop:** hash a fixed 64 KiB buffer
- **`sha3_256_16k`:**
  - **Iters:** 2,000
  - **Alien API:** `crypto_sha3/sha3-256` (x86-64 scalar Keccak leaf)
  - **Loop:** hash a fixed 16 KiB buffer
- **`x25519`:**
  - **Iters:** 1,000
  - **Alien API:** `crypto/x25519`
  - **Loop:** RFC 7748 section 5.2 iteration `(k, u) <- (X25519(k, u), k)`
- **`ed25519_sign`:**
  - **Iters:** 1,000
  - **Alien API:** `crypto/ed25519-sign-expanded` (key from `ed25519-expand-key` once)
  - **Loop:** RFC 8032 sign, next message = signature
- **`ed25519_verify`:**
  - **Iters:** 1,000
  - **Alien API:** `crypto/ed25519-verify`
  - **Loop:** verify one fixed signature
- **`p256_sign`:**
  - **Iters:** 1,000
  - **Alien API:** `x509_crypto/p256-sign` (`crypto_p256` core)
  - **Loop:** RFC 6979 ECDSA P-256/SHA-256, next message = `r || s`
- **`p256_verify`:**
  - **Iters:** 1,000
  - **Alien API:** `x509_crypto/p256-verify` (`crypto_p256` core)
  - **Loop:** hash + verify one fixed signature
- **`mlkem768_keygen`:**
  - **Iters:** 1,000
  - **Alien API:** `crypto_mlkem/mlkem768-keygen-internal`
  - **Loop:** FIPS 203 keygen from `d || z`, next `d` = first 32 bytes of `ek`
- **`mlkem768_encaps`:**
  - **Iters:** 1,000
  - **Alien API:** `crypto_mlkem/mlkem-encaps-expanded` (key from `mlkem768-expand-ek` once)
  - **Loop:** derandomized encaps, next `m` = shared secret
- **`mlkem768_decaps`:**
  - **Iters:** 1,000
  - **Alien API:** `crypto_mlkem/mlkem-decaps-expanded` (key from `mlkem768-expand-dk` once)
  - **Loop:** decaps one fixed ciphertext, check shared secret
- **`mldsa65_sign`:**
  - **Iters:** 100
  - **Alien API:** `crypto_mldsa/mldsa-sign-expanded-deterministic` (key from `mldsa-expand-sk` once)
  - **Loop:** FIPS 204 deterministic (`rnd = 0^32`), empty context, next message = signature
- **`mldsa65_verify`:**
  - **Iters:** 300
  - **Alien API:** `crypto_mldsa/mldsa-verify-expanded` (key from `mldsa-expand-pk` once)
  - **Loop:** verify one fixed signature

Like the OpenSSL `EVP_PKEY` and Go key objects, which decode and expand a key once when it is created, the Alien arm expands each Ed25519, ML-KEM and ML-DSA key once outside the timed loop (the expanded-key calls return the same bytes as the one-shot APIs, and the digest check covers them). The baselines use the matching deterministic entry points. OpenSSL: `OSSL_PKEY_PARAM_ML_KEM_SEED`, the `ikme` encapsulation parameter, `OSSL_PKEY_PARAM_ML_DSA_SEED`, `deterministic=1` message signing, and `nonce-type=1` (RFC 6979) ECDSA. Go: `mlkem.NewDecapsulationKey768`, `mlkemtest.Encapsulate768`, `mldsa.PrivateKey.SignDeterministic`, and `ecdsa.PrivateKey.Sign(nil, ...)` (RFC 6979). Go's standard library does not export ChaCha20-Poly1305 (it lives in `golang.org/x/crypto`), so the Go arm reports that workload as `SKIP` instead of pulling in an external module.

## Verification Invariants

- **Bit-exact digest parity before any timing.** Each arm's `verify` action runs every workload at its timed iteration count and prints `<workload>/<iters>=<SHA-256 of final output>`. The runner takes Alien as the reference and fails closed on any digest, workload-name or iteration-count mismatch. Only an explicit `SKIP` is tolerated, and it is reported. On the reference host all 16 workloads match OpenSSL and 15/16 match Go (ChaCha20-Poly1305 skipped).
- **Known-answer anchor.** The `x25519` loop is the RFC 7748 1,000-iteration test, so its final output is the published `684cf59b...532c51` value in every arm.
- **Fail-closed loops.** AEAD opens, decapsulations and every signature verification are checked inside the timed loop. A rejection aborts the arm, so a broken verifier cannot be timed as fast.
- **Same work in every arm.** Arms use identical inputs, iteration counts and chaining. The timed region is one call of the workload function, after a 10% warmup call. It includes the same small one-time setup (input generation, key derivation, one reference signature or encapsulation) in every arm, which is under about 2% of the timed region.
- **Pinned and interleaved.** Every process runs under `taskset -c <cpu-pin>`. Each round measures every workload on every arm, and arm order rotates per workload and per round so ordering and cache warmth do not favor any arm. Cells report the median over rounds, with the interquartile range as a percentage of the median time. Ratios are Alien throughput divided by baseline throughput. Values under `0.97x` (outside a 3% noise band) are bolded as gaps.

## Baseline Measurements

AMD EPYC Genoa x86-64, Linux, one pinned core (`taskset -c 7`), five interleaved rounds, OpenSSL 3.5.9, Go 1.27.3 and Alien `-O2` with BMI2+ADX ECC. `GOFIPS140=off` selects the Go standard library rather than the host's certified module, which lacks ML-DSA. Before timing, all 16 Alien SHA-256 output digests matched OpenSSL and all 15 workloads exported by Go matched Go. The host was shared; P-256 verify had a 15.3% interquartile range. Throughput: MB/s (10^6 bytes, counting each AEAD payload once per seal+open pair) or ops/s.

- **aes128gcm_16k:**
  - **Iters:** 20000
  - **Unit:** MB/s
  - **Alien -O2:** 5,621 (+-0.2%)
  - **OpenSSL:** 7,013 (+-3.3%)
  - **Go:** 2,278 (+-4.5%)
  - **Alien/OpenSSL:** **0.80x**
  - **Alien/Go:** 2.47x
- **aes256gcm_16k:**
  - **Iters:** 20000
  - **Unit:** MB/s
  - **Alien -O2:** 5,082 (+-1.4%)
  - **OpenSSL:** 6,459 (+-0.3%)
  - **Go:** 2,076 (+-1.2%)
  - **Alien/OpenSSL:** **0.79x**
  - **Alien/Go:** 2.45x
- **chacha20poly1305_16k:**
  - **Iters:** 10000
  - **Unit:** MB/s
  - **Alien -O2:** 1,165 (+-3.9%)
  - **OpenSSL:** 1,618 (+-1.0%)
  - **Go:** SKIP
  - **Alien/OpenSSL:** **0.72x**
  - **Alien/Go:** n/a
- **sha256_64k:**
  - **Iters:** 10000
  - **Unit:** MB/s
  - **Alien -O2:** 1,435 (+-0.6%)
  - **OpenSSL:** 1,437 (+-0.5%)
  - **Go:** 1,428 (+-0.9%)
  - **Alien/OpenSSL:** 1.00x
  - **Alien/Go:** 1.00x
- **sha512_64k:**
  - **Iters:** 10000
  - **Unit:** MB/s
  - **Alien -O2:** 633 (+-0.5%)
  - **OpenSSL:** 823 (+-1.6%)
  - **Go:** 719 (+-2.2%)
  - **Alien/OpenSSL:** **0.77x**
  - **Alien/Go:** **0.88x**
- **sha3_256_16k:**
  - **Iters:** 2000
  - **Unit:** MB/s
  - **Alien -O2:** 374 (+-4.0%)
  - **OpenSSL:** 421 (+-0.6%)
  - **Go:** 310 (+-0.6%)
  - **Alien/OpenSSL:** **0.89x**
  - **Alien/Go:** 1.21x
- **x25519:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 16,302 (+-3.0%)
  - **OpenSSL:** 14,687 (+-1.9%)
  - **Go:** 11,091 (+-2.6%)
  - **Alien/OpenSSL:** 1.11x
  - **Alien/Go:** 1.47x
- **ed25519_sign:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 34,360 (+-2.8%)
  - **OpenSSL:** 30,409 (+-2.3%)
  - **Go:** 45,634 (+-1.0%)
  - **Alien/OpenSSL:** 1.13x
  - **Alien/Go:** **0.75x**
- **ed25519_verify:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 15,227 (+-0.7%)
  - **OpenSSL:** 11,126 (+-6.1%)
  - **Go:** 18,310 (+-10.0%)
  - **Alien/OpenSSL:** 1.37x
  - **Alien/Go:** **0.83x**
- **p256_sign:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 26,848 (+-4.6%)
  - **OpenSSL:** 41,003 (+-0.6%)
  - **Go:** 35,765 (+-2.0%)
  - **Alien/OpenSSL:** **0.65x**
  - **Alien/Go:** **0.75x**
- **p256_verify:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 9,897 (+-15.3%)
  - **OpenSSL:** 16,374 (+-3.3%)
  - **Go:** 14,349 (+-1.4%)
  - **Alien/OpenSSL:** **0.60x**
  - **Alien/Go:** **0.69x**
- **mlkem768_keygen:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 34,196 (+-1.5%)
  - **OpenSSL:** 19,358 (+-1.9%)
  - **Go:** 14,627 (+-1.4%)
  - **Alien/OpenSSL:** 1.77x
  - **Alien/Go:** 2.34x
- **mlkem768_encaps:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 64,434 (+-5.6%)
  - **OpenSSL:** 28,744 (+-1.6%)
  - **Go:** 14,158 (+-3.4%)
  - **Alien/OpenSSL:** 2.24x
  - **Alien/Go:** 4.55x
- **mlkem768_decaps:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 40,393 (+-2.7%)
  - **OpenSSL:** 18,977 (+-2.1%)
  - **Go:** 14,672 (+-1.2%)
  - **Alien/OpenSSL:** 2.13x
  - **Alien/Go:** 2.75x
- **mldsa65_sign:**
  - **Iters:** 100
  - **Unit:** ops/s
  - **Alien -O2:** 1,801 (+-0.9%)
  - **OpenSSL:** 992 (+-0.5%)
  - **Go:** 1,353 (+-1.3%)
  - **Alien/OpenSSL:** 1.82x
  - **Alien/Go:** 1.33x
- **mldsa65_verify:**
  - **Iters:** 300
  - **Unit:** ops/s
  - **Alien -O2:** 17,710 (+-1.0%)
  - **OpenSSL:** 5,338 (+-0.8%)
  - **Go:** 4,696 (+-2.7%)
  - **Alien/OpenSSL:** 3.32x
  - **Alien/Go:** 3.77x

### SIMD PQC, scalar Keccak and pre-expanded keys: before vs after

Measured on the same host before Wave 7 (`./bench/crypto/run.aln <dir> 7 3`), before and after: a scalar x86-64 Keccak-f[1600] leaf behind every Keccak builtin; the AVX2 4-lane Keccak (`bytes-keccak-xof4x`) batching four SHAKE streams for the ML-KEM matrix and CBD noise and the ML-DSA `ExpandA` / `ExpandS` / `ExpandMask`; AVX2 4-lane `i64-vec-ntt` and the new `i64-vec-pqmul` builtin (AVX2 leaf, portable fallback) for the ML-DSA pointwise products and the ML-KEM BaseCaseMultiply; and the expanded-key APIs (`mlkem768-expand-ek` / `-expand-dk`, `mldsa-expand-sk` / `-expand-pk`, `ed25519-expand-key`) in the Alien arm, mirroring the key objects of both baselines. Every output stayed bit-identical (16/16 OpenSSL digests, 15/16 Go); `ALIEN_NO_HW_PQC=1` selects the portable runtime code with the same results. The other rows did not change.

- **sha3_256_16k:**
  - **Unit:** MB/s
  - **Before:** 250
  - **After:** 385
  - **Speedup:** 1.54x
  - **After / OpenSSL:** 0.89x
  - **After / Go:** 1.22x
- **ed25519_sign:**
  - **Unit:** ops/s
  - **Before:** 10,529
  - **After:** 20,349
  - **Speedup:** 1.93x
  - **After / OpenSSL:** 0.64x
  - **After / Go:** 0.44x
- **mlkem768_keygen:**
  - **Unit:** ops/s
  - **Before:** 18,446
  - **After:** 34,051
  - **Speedup:** 1.85x
  - **After / OpenSSL:** 1.61x
  - **After / Go:** 2.24x
- **mlkem768_encaps:**
  - **Unit:** ops/s
  - **Before:** 16,242
  - **After:** 60,852
  - **Speedup:** 3.75x
  - **After / OpenSSL:** 1.78x
  - **After / Go:** 4.08x
- **mlkem768_decaps:**
  - **Unit:** ops/s
  - **Before:** 12,353
  - **After:** 38,651
  - **Speedup:** 3.13x
  - **After / OpenSSL:** 1.76x
  - **After / Go:** 2.57x
- **mldsa65_sign:**
  - **Unit:** ops/s
  - **Before:** 468
  - **After:** 1,262
  - **Speedup:** 2.70x
  - **After / OpenSSL:** 1.25x
  - **After / Go:** 0.92x
- **mldsa65_verify:**
  - **Unit:** ops/s
  - **Before:** 3,693
  - **After:** 12,783
  - **Speedup:** 3.46x
  - **After / OpenSSL:** 2.37x
  - **After / Go:** 1.16x

### Hardware AEAD and SHA-512 leaves: before vs after

Measured on the same host before Wave 7 (`./bench/crypto/run.aln <dir> 7 5`), before and after the 8-block VAES + VPCLMULQDQ AES-GCM loop with GHASH stitched into the AES rounds and one-pass opens, the fused 8-block AVX2 / AVX-512VL ChaCha20 + radix-2^64 Poly1305 leaf, and the `bytes-sha512` / `bytes-sha384` builtins (BMI2 `rorx` rounds with a 2-word AVX message schedule on x86-64; previously `crypto/sha512` ran pure-Alien split 32-bit lanes, measured here on the same 64 KiB input with the previous library). The before columns are medians of 5 pinned runs of the previous build. All outputs stayed bit-identical: 16/16 digests match OpenSSL and 15/16 match Go. Each AEAD row is one seal plus one open of 16 KiB, so a single seal or open runs at about twice the table figure (16 KiB AES-128-GCM seal: 5.1 GB/s VAES, 2.8 GB/s with `ALIEN_NO_HW_AEAD=2`; AES-256-GCM seal: 4.6 GB/s).

- **aes128gcm_16k:**
  - **Unit:** MB/s
  - **Before:** 1,332
  - **After:** 2,258
  - **Speedup:** 1.7x
  - **After / OpenSSL:** 0.29x
  - **After / Go:** 0.96x
- **aes256gcm_16k:**
  - **Unit:** MB/s
  - **Before:** n/a (new workload)
  - **After:** 1,962
  - **Speedup:** n/a
  - **After / OpenSSL:** 0.30x
  - **After / Go:** 0.93x
- **chacha20poly1305_16k:**
  - **Unit:** MB/s
  - **Before:** 337
  - **After:** 1,199
  - **Speedup:** 3.6x
  - **After / OpenSSL:** 0.73x
  - **After / Go:** n/a
- **sha512_64k:**
  - **Unit:** MB/s
  - **Before:** 59 (`crypto/sha512`)
  - **After:** 645
  - **Speedup:** 10.9x
  - **After / OpenSSL:** 0.77x
  - **After / Go:** 0.88x

### PQC and SHA-3 acceleration: before vs after

Measured with `./bench/crypto/run.aln <dir> 0 3` (one pinned core, `taskset -c 0`, 3 interleaved rounds) on the same host, before and after moving Keccak-f[1600] and the sponge into the constant-time runtime builtins `bytes-keccak-f1600` / `bytes-keccak-absorb` / `bytes-keccak-sponge`, the ML-KEM and ML-DSA NTTs into the runtime builtin `i64-vec-ntt`, and replacing the quadratic oblivious ML-DSA `ExpandS` and `SampleInBall` loops with an `O(n log n)` order-preserving compaction network (plus a variable-time `SampleInBall` for the public challenge in verification). Every output stayed bit-identical: the runner's SHA-256 digests still match OpenSSL on 14/14 workloads and Go on 13/14. The other workloads did not change.

- **sha3_256_16k:**
  - **Unit:** MB/s
  - **Before:** 62
  - **After:** 288
  - **Speedup:** 4.6x
  - **After / OpenSSL:** 0.66x
  - **After / Go:** 0.94x
- **mlkem768_keygen:**
  - **Unit:** ops/s
  - **Before:** 7,509
  - **After:** 18,055
  - **Speedup:** 2.4x
  - **After / OpenSSL:** 0.85x
  - **After / Go:** 1.19x
- **mlkem768_encaps:**
  - **Unit:** ops/s
  - **Before:** 6,991
  - **After:** 16,247
  - **Speedup:** 2.3x
  - **After / OpenSSL:** 0.47x
  - **After / Go:** 1.10x
- **mlkem768_decaps:**
  - **Unit:** ops/s
  - **Before:** 5,519
  - **After:** 12,160
  - **Speedup:** 2.2x
  - **After / OpenSSL:** 0.55x
  - **After / Go:** 0.81x
- **mldsa65_sign:**
  - **Unit:** ops/s
  - **Before:** 90
  - **After:** 459
  - **Speedup:** 5.1x
  - **After / OpenSSL:** 0.46x
  - **After / Go:** 0.34x
- **mldsa65_verify:**
  - **Unit:** ops/s
  - **Before:** 783
  - **After:** 3,898
  - **Speedup:** 5.0x
  - **After / OpenSSL:** 0.73x
  - **After / Go:** 0.35x

### P-256 comb and safegcd: before vs after

Measured with `./bench/crypto/run.aln <dir> 7 5` (one pinned core, `taskset -c 7`, 5 interleaved rounds) on the same host, before and after moving P-256 into [`lib/crypto_p256.aln`](../../lib/crypto_p256.aln): allocation-free 5x52-bit Montgomery limbs on unboxed `(values ...)` with an unrolled radix-2^26 product, a precomputed 16 x 8 odd-multiple fixed-base comb for `[k]G` (masked full-table scans, no per-call table build or 256-doubling ladder), constant-time safegcd inversions mod `p` and `n` in place of Fermat chains, and wNAF-7 (G) / wNAF-5 (Q) interleaved verification in place of the BigInt `mod-inv` and Shamir ladder. Every output stayed bit-identical (14/14 OpenSSL digests, 13/14 Go); signing stays constant time.

- **p256_sign:**
  - **Unit:** ops/s
  - **Before:** 1,606
  - **After:** 14,706 (+-0.4%)
  - **Speedup:** 9.2x
  - **After / OpenSSL:** 0.34x
  - **After / Go:** 0.38x
- **p256_verify:**
  - **Unit:** ops/s
  - **Before:** 2,913
  - **After:** 5,641 (+-1.4%)
  - **Speedup:** 1.94x
  - **After / OpenSSL:** 0.33x
  - **After / Go:** 0.38x

Verification remains bound by its 256 variable-base doublings (8 field products each); the pure-Alien field product costs about 40 ns versus about 10 ns for OpenSSL's assembly.

### Gaps (targets for follow-up optimization)

Ordered by how far Alien trails the fastest baseline (all rows from the Wave 7 table above):

- **`ed25519_verify`:**
  - **Fastest baseline:** Go
  - **Gap:** 3.69x
  - **Notes:** variable-time `[k]A` and base multiply on the pure-Alien 5x51-bit field product
- **`aes256gcm_16k`:**
  - **Fastest baseline:** OpenSSL
  - **Gap:** 3.39x
  - **Notes:** same as AES-128-GCM with 14 rounds
- **`aes128gcm_16k`:**
  - **Fastest baseline:** OpenSSL
  - **Gap:** 3.35x
  - **Notes:** 8-block ymm VAES loop; OpenSSL runs 16 blocks per iteration in zmm registers with AVX-512 VAES / VPCLMULQDQ; includes one 16 KiB copy per chain step
- **`p256_verify`:**
  - **Fastest baseline:** OpenSSL
  - **Gap:** 3.31x
  - **Notes:** 256 variable-base Jacobian doublings on the pure-Alien 5x52-bit field product (no assembly multiplier)
- **`p256_sign`:**
  - **Fastest baseline:** OpenSSL
  - **Gap:** 3.16x
  - **Notes:** 60 comb mixed additions, 12 Jacobian doublings and two safegcd inversions on the pure-Alien field product, plus RFC 6979 HMAC-DRBG nonce derivation
- **`ed25519_sign`:**
  - **Fastest baseline:** Go
  - **Gap:** 2.20x
  - **Notes:** one fixed-base comb multiplication and an inversion on the pure-Alien field product (the public key is computed once)
- **`x25519`:**
  - **Fastest baseline:** OpenSSL
  - **Gap:** 1.50x
  - **Notes:** allocation-free 5x51-bit flat-limb ladder; baselines use tuned 64-bit or assembly field multiplies
- **`chacha20poly1305_16k`:**
  - **Fastest baseline:** OpenSSL
  - **Gap:** 1.39x
  - **Notes:** fused 8-block ymm leaf with scalar Poly1305; OpenSSL uses zmm ChaCha20 and vectorized Poly1305
- **`sha512_64k`:**
  - **Fastest baseline:** OpenSSL
  - **Gap:** 1.28x
  - **Notes:** scalar `rorx` rounds are bound by integer-pipe throughput; x86-64 has no SHA-512 instructions on this CPU
- **`sha3_256_16k`:**
  - **Fastest baseline:** OpenSSL
  - **Gap:** 1.18x
  - **Notes:** scalar Keccak leaf versus OpenSSL's lane-complementing assembly (Alien is 1.17x faster than Go)
- **`mldsa65_sign`:**
  - **Fastest baseline:** Go
  - **Gap:** 1.05x
  - **Notes:** fixed-work oblivious `SampleInBall` compaction and pure-Alien hint / decompose passes (Alien is 1.30x faster than OpenSSL)
- **`sha256_64k`:**
  - **Fastest baseline:** parity
  - **Gap:** 1.0x
  - **Notes:** SHA-NI builtin matches OpenSSL and Go
- **`mlkem768_*`, `mldsa65_verify`:**
  - **Fastest baseline:** none
  - **Gap:** n/a
  - **Notes:** Alien leads both baselines (1.63x-1.89x OpenSSL and 2.28x-4.35x Go on ML-KEM-768; 2.55x OpenSSL and 1.23x Go on ML-DSA-65 verify)

Numbers move with compiler and library changes. Re-run `./bench/crypto/run.aln` after any crypto performance change and update this table from its output.
