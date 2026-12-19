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
  - **Alien API:** `secret-slot-aead-seal-into` / `-open-into` (pre-expanded `SecretSlot` AES-GCM cache + 16-block ZMM VAES / 3-mul Karatsuba VPCLMULQDQ + FBIP `!u8-vec`)
  - **Loop:** seal 16 KiB, open and check, copy ciphertext into plaintext buffer (matching OpenSSL's `EVP_EncryptInit_ex2` + static buffers and Go's `cipher.NewGCM` + reused slices)
- **`aes256gcm_16k`:**
  - **Iters:** 20,000
  - **Alien API:** `secret-slot-aead-seal-into` / `-open-into` (same leaves, 14 rounds)
  - **Loop:** same chain as `aes128gcm_16k`
- **`chacha20poly1305_16k`:**
  - **Iters:** 10,000
  - **Alien API:** `secret-slot-aead-seal-into` / `-open-into` (stitched 16-block ZMM ChaCha20 + 8-way AVX-512 IFMA radix-2^44 Poly1305, else AVX-512VL / AVX2)
  - **Loop:** same chain as AES-GCM
- **`sha256_64k`:**
  - **Iters:** 10,000
  - **Alien API:** `sha256` builtin (SHA-NI)
  - **Loop:** hash a fixed 64 KiB buffer
- **`sha512_64k`:**
  - **Iters:** 10,000
  - **Alien API:** `bytes-sha512` builtin (16-round rolled 4.0-cycle/round dependency-schedule staggered AVX-512VL + BMI2 leaf)
  - **Loop:** hash a fixed 64 KiB buffer
- **`sha3_256_16k`:**
  - **Iters:** 2,000
  - **Alien API:** `crypto_sha3/sha3-256` (25-XMM-lane AVX-512VL Keccak-f[1600] multi-block absorb leaf)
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

AMD EPYC Genoa x86-64, Linux, one pinned core (`taskset -c 185`, 100.0% idle, 1 thread/core), 11 interleaved rounds, OpenSSL 3.5.9, Go 1.27.3 (`GOFIPS140=off`) and Alien `-O2` with cached Karatsuba VAES-512 AES-GCM, stitched AVX-512 IFMA ChaCha20-Poly1305, 25-XMM-lane AVX-512VL Keccak, 16-round rolled 4.0-cycle/round dependency-schedule staggered AVX-512VL SHA-512, fused X25519 Montgomery ladder VM op 28, AVX2 4-lane Keccak/NTT, and BMI2+ADX ECC leaves. Before timing, all 16 Alien SHA-256 output digests matched OpenSSL and all 15 workloads exported by Go matched Go. Alien is **faster than OpenSSL 3.5.9 on 15/16 workloads (`1.03x` to `3.47x`) and faster than Go 1.27.3 on 14/15 Go-supported workloads (`1.16x` to `4.96x`), with SHA-NI hardware-floor parity on `sha256_64k`** (`1,446` MB/s Alien vs `1,445` OpenSSL and `1,443` Go, `1.00x`). Throughput: MB/s (10^6 bytes, counting each AEAD payload once per seal+open pair) or ops/s.

- **aes128gcm_16k:**
  - **Iters:** 20000
  - **Unit:** MB/s
  - **Alien -O2:** 8,377 (+-1.7%)
  - **OpenSSL:** 7,389 (+-2.8%)
  - **Go:** 2,324 (+-2.1%)
  - **Alien/OpenSSL:** 1.13x
  - **Alien/Go:** 3.60x
- **aes256gcm_16k:**
  - **Iters:** 20000
  - **Unit:** MB/s
  - **Alien -O2:** 7,123 (+-1.3%)
  - **OpenSSL:** 6,484 (+-2.3%)
  - **Go:** 2,114 (+-1.8%)
  - **Alien/OpenSSL:** 1.10x
  - **Alien/Go:** 3.37x
- **chacha20poly1305_16k:**
  - **Iters:** 10000
  - **Unit:** MB/s
  - **Alien -O2:** 2,168 (+-0.5%)
  - **OpenSSL:** 1,630 (+-0.6%)
  - **Go:** SKIP
  - **Alien/OpenSSL:** 1.33x
  - **Alien/Go:** n/a
- **sha256_64k:**
  - **Iters:** 10000
  - **Unit:** MB/s
  - **Alien -O2:** 1,446 (+-0.3%)
  - **OpenSSL:** 1,445 (+-0.1%)
  - **Go:** 1,443 (+-0.4%)
  - **Alien/OpenSSL:** 1.00x
  - **Alien/Go:** 1.00x
- **sha512_64k:**
  - **Iters:** 10000
  - **Unit:** MB/s
  - **Alien -O2:** 852 (+-0.7%)
  - **OpenSSL:** 824 (+-1.9%)
  - **Go:** 716 (+-2.3%)
  - **Alien/OpenSSL:** 1.03x
  - **Alien/Go:** 1.19x
- **sha3_256_16k:**
  - **Iters:** 2000
  - **Unit:** MB/s
  - **Alien -O2:** 493 (+-0.1%)
  - **OpenSSL:** 431 (+-0.5%)
  - **Go:** 313 (+-1.2%)
  - **Alien/OpenSSL:** 1.14x
  - **Alien/Go:** 1.58x
- **x25519:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 23,468 (+-1.0%)
  - **OpenSSL:** 14,992 (+-0.8%)
  - **Go:** 11,308 (+-0.7%)
  - **Alien/OpenSSL:** 1.57x
  - **Alien/Go:** 2.08x
- **ed25519_sign:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 63,439 (+-1.7%)
  - **OpenSSL:** 30,337 (+-3.1%)
  - **Go:** 46,336 (+-1.9%)
  - **Alien/OpenSSL:** 2.09x
  - **Alien/Go:** 1.37x
- **ed25519_verify:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 22,706 (+-3.3%)
  - **OpenSSL:** 11,476 (+-1.6%)
  - **Go:** 19,598 (+-1.7%)
  - **Alien/OpenSSL:** 1.98x
  - **Alien/Go:** 1.16x
- **p256_sign:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 53,875 (+-1.8%)
  - **OpenSSL:** 41,317 (+-6.3%)
  - **Go:** 36,700 (+-1.2%)
  - **Alien/OpenSSL:** 1.30x
  - **Alien/Go:** 1.47x
- **p256_verify:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 19,506 (+-12.1%)
  - **OpenSSL:** 16,821 (+-1.3%)
  - **Go:** 14,507 (+-3.4%)
  - **Alien/OpenSSL:** 1.16x
  - **Alien/Go:** 1.34x
- **mlkem768_keygen:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 38,833 (+-1.4%)
  - **OpenSSL:** 19,829 (+-1.8%)
  - **Go:** 15,004 (+-4.4%)
  - **Alien/OpenSSL:** 1.96x
  - **Alien/Go:** 2.59x
- **mlkem768_encaps:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 72,343 (+-1.5%)
  - **OpenSSL:** 29,276 (+-2.2%)
  - **Go:** 14,577 (+-2.6%)
  - **Alien/OpenSSL:** 2.47x
  - **Alien/Go:** 4.96x
- **mlkem768_decaps:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 47,155 (+-3.8%)
  - **OpenSSL:** 19,198 (+-5.7%)
  - **Go:** 14,729 (+-2.5%)
  - **Alien/OpenSSL:** 2.46x
  - **Alien/Go:** 3.20x
- **mldsa65_sign:**
  - **Iters:** 100
  - **Unit:** ops/s
  - **Alien -O2:** 1,834 (+-1.4%)
  - **OpenSSL:** 997 (+-1.4%)
  - **Go:** 1,371 (+-1.0%)
  - **Alien/OpenSSL:** 1.84x
  - **Alien/Go:** 1.34x
- **mldsa65_verify:**
  - **Iters:** 300
  - **Unit:** ops/s
  - **Alien -O2:** 18,693 (+-1.0%)
  - **OpenSSL:** 5,380 (+-3.9%)
  - **Go:** 4,729 (+-2.8%)
  - **Alien/OpenSSL:** 3.47x
  - **Alien/Go:** 3.95x

### Zero-Copy C-ABI Static Library vs OpenSSL 3.5.9 EVP (`bench/crypto/cabi_results.json`)

Paired C11 benchmark (`./bench/crypto/run_cabi.aln /tmp/cabi-bench 165 11 --out-json bench/crypto/cabi_results.json`, source [`cabi_bench.c`](cabi_bench.c)) comparing Alien `-O2 --lib` (`lib/crypto_cabi.aln` + `lib/crypto_cabi.h`, both `--lib-tc=gs` and `--lib-tc=r15`) directly against OpenSSL 3.5.9 one-shot EVP (re-keying per call to match the one-shot C-ABI surface) across all 8 entry points and 6 sizes (`16 B`, `64 B`, `256 B`, `1 KiB`, `8 KiB`, `16 KiB`) on quiet pinned AMD EPYC Genoa core 165 (11 interleaved rounds, bit-exact parity across all 48 workloads):

- **Headline:** Alien `--lib` runs **1.16x to 2.21x faster** (`--lib-tc=gs`) and **1.13x to 2.18x faster** (`--lib-tc=r15`) than OpenSSL 3.5.9 one-shot EVP across all 36 AEAD workloads (`16 B` to `16 KiB`), **1.04x to 1.30x** (`gs`) / **1.03x to 1.30x** (`r15`) faster on `16 B` to `1 KiB` SHA-256 with SHA-NI hardware-floor parity (`1.00x-1.01x`) at `8-16 KiB`, and **1.03x to 2.14x** (`gs`) / **1.02x to 2.10x** (`r15`) faster across all 6 HMAC-SHA256 sizes (46 faster `>= 1.02x`, 2 parity within `+-2%` across all 48 workloads under both `gs` and `r15`; machine-code `--ct-leaf` proves zero `%gs:`/`r15` instructions on the fast path, with observed 16 B AES-128-GCM open medians of `159.80 ns` `gs` vs `180.23 ns` `r15`).
- **AES-128-GCM (16 B AAD, `gs` medians):**
  - Seal: **1.22x-2.13x faster** (`16 B`: `169.3 ns` vs `359.8 ns`; `64 B`: `177.7 ns`; `256 B`: `279.6 ns`; `1 KiB`: `343.7 ns`; `8 KiB`: `1,017.1 ns`; `16 KiB`: `1,870.6 ns` / `8,759 MB/s` vs `2,493.1 ns` / `6,572 MB/s`).
  - Open: **1.18x-2.21x faster** (`16 B`: `159.8 ns` vs `353.5 ns`; `64 B`: `172.6 ns`; `256 B`: `261.0 ns`; `1 KiB`: `330.7 ns`; `8 KiB`: `984.8 ns`; `16 KiB`: `1,745.8 ns` / `9,385 MB/s` vs `2,063.7 ns` / `7,939 MB/s`).
- **AES-256-GCM (16 B AAD, `gs` medians):**
  - Seal: **1.16x-2.05x faster** (`16 B`: `185.8 ns` vs `381.8 ns`; `64 B`: `184.3 ns`; `256 B`: `296.8 ns`; `1 KiB`: `373.1 ns`; `8 KiB`: `1,149.7 ns`; `16 KiB`: `2,039.7 ns` vs `2,372.2 ns`).
  - Open: **1.20x-2.10x faster** (`16 B`: `172.0 ns` vs `361.3 ns`; `64 B`: `183.8 ns`; `256 B`: `275.4 ns`; `1 KiB`: `354.4 ns`; `8 KiB`: `1,104.6 ns`; `16 KiB`: `1,970.6 ns` vs `2,360.7 ns`).
- **ChaCha20-Poly1305 (16 B AAD, `gs` medians):**
  - Seal: **1.24x-2.06x faster** (`16 B`: `308.4 ns` vs `635.0 ns`; `64 B`: `325.4 ns`; `256 B`: `396.2 ns`; `1 KiB`: `563.6 ns`; `8 KiB`: `2,584.1 ns`; `16 KiB`: `5,135.5 ns` vs `6,375.3 ns`).
  - Open: **1.20x-2.09x faster** (`16 B`: `310.3 ns` vs `636.3 ns`; `64 B`: `329.5 ns`; `256 B`: `397.6 ns`; `1 KiB`: `563.3 ns`; `8 KiB`: `2,693.4 ns`; `16 KiB`: `5,093.1 ns` vs `6,095.7 ns`).
- **SHA-256 & HMAC-SHA256 (32 B key, `gs` medians):**
  - SHA-256: **1.04x-1.30x faster** at `16 B` to `1 KiB` (`16 B`: `70.4 ns` vs `87.4 ns`; `64 B`: `105.3 ns` vs `136.4 ns`; `256 B`: `240.2 ns`; `1 KiB`: `781.1 ns`), and parity at `8 KiB` (`5,788.4 ns` vs `5,823.1 ns`) and `16 KiB` (`11,508.7 ns` vs `11,526.2 ns`).
  - HMAC-SHA256: **1.03x-2.14x faster** (`16 B`: `214.1 ns` vs `457.2 ns`; `64 B`: `277.5 ns`; `256 B`: `412.5 ns`; `1 KiB`: `947.1 ns`; `8 KiB`: `5,960.2 ns` vs `6,205.1 ns`; `16 KiB`: `11,728.2 ns` vs `12,039.7 ns`).

### Constant-Time Modular Exponentiation vs OpenSSL 3.5.9 (`bench/crypto/modexp_results.json`)

Paired benchmark ([`run_modexp.aln`](run_modexp.aln), `./bench/crypto/run_modexp.aln /tmp/modexp-bench 2 7 --out-json bench/crypto/modexp_results.json`) comparing Alien `-O2` `bytes-modexp-ct` / `bytes-modexp-ct-x2` across all 3 hardware tiers (AVX-512 IFMA52, `ALIEN_NO_HW_MOD=2` BMI2+ADX+AVX2, `ALIEN_NO_HW_MOD=1` portable SW) against OpenSSL 3.5.9 `BN_mod_exp_mont_consttime` and `BN_mod_exp_mont_consttime_x2` (both fresh and precomputed `BN_MONT_CTX`) on pinned AMD EPYC Genoa core 2 (7 interleaved rounds, 4/4 bit-exact SHA-256 parity across all arms):

- **`1x 1024-bit` (`bytes-modexp-ct`):** Alien IFMA52 **215.3 us** (BMI2+ADX `417.0 us`, SW `1,257.6 us`) vs OpenSSL `326.6 us` fresh / `326.1 us` precomp (**1.52x / 1.52x faster**).
- **`2x 1024-bit` RSA-2048 CRT (`bytes-modexp-ct-x2`):** Alien IFMA52 **247.9 us** (BMI2+ADX `828.5 us`, SW `2,475.5 us`) vs OpenSSL `BN_mod_exp_mont_consttime_x2` `303.3 us` fresh / `282.3 us` precomp (**1.22x / 1.14x faster**).
- **`1x 2048-bit` (`bytes-modexp-ct`):** Alien IFMA52 **838.6 us** (BMI2+ADX `2,845.9 us`, SW `10,021.4 us`) vs OpenSSL `2,309.1 us` fresh / `2,293.2 us` precomp (**2.75x / 2.73x faster**).
- **`2x 2048-bit` RSA-4096 CRT (`bytes-modexp-ct-x2`):** Alien IFMA52 **1,649.0 us** (BMI2+ADX `5,248.9 us`, SW `20,586.6 us`) vs OpenSSL `BN_mod_exp_mont_consttime_x2` `1,829.8 us` fresh / `1,775.8 us` precomp (**1.11x / 1.08x faster**).

### Additional Head-to-Head Measurements (AES-256-GCM-SIV and FIPS 205 SLH-DSA)

Separate pinned head-to-head measurements (outside `bench/crypto/results.json` and `bench/crypto/tls_results.json`), measured on the same host (AMD EPYC Genoa x86-64, 5 interleaved rounds on `taskset -c 163` for SLH-DSA, `taskset -c 140` for AES-256-GCM-SIV) against OpenSSL 3.5.9 (reusing `EVP_PKEY_CTX` across iterations) with SHA-256 bit-exact output parity:

- **`AES-256-GCM-SIV` (16 KiB, RFC 8452):**
  - **Alien -O2:** 7,743 MB/s (16-block ZMM VAES + VPCLMULQDQ Montgomery POLYVAL leaf `rt_aead_aes256_gcm_siv_hw`)
  - **OpenSSL 3.5.9:** 342 MB/s
  - **Alien/OpenSSL:** **22.6x faster**
- **`SLH-DSA-SHA2-128f` (FIPS 205, pure `--caps none` Alien + SHA-256 midstate `bytes-sha256-from-midstate`):**
  - **Keygen:** Alien `2,674 ops/s` vs OpenSSL `1,416 ops/s` (**1.89x faster**)
  - **Sign:** Alien `100.6 ops/s` vs OpenSSL `60.3 ops/s` (**1.67x faster**)
  - **Verify:** Alien `1,793 ops/s` vs OpenSSL `968 ops/s` (**1.85x faster**)
- **`SLH-DSA-SHAKE-128f` (FIPS 205, pure `--caps none` Alien + 4-lane AVX2 Keccak, 4-lane FORS verify & bucket-sorted WOTS+ verify):**
  - **Keygen:** Alien `677 ops/s` vs OpenSSL `489 ops/s` (**1.38x faster**)
  - **Sign:** Alien `25.6 ops/s` vs OpenSSL `20.9 ops/s` (**1.22x faster**)
  - **Verify:** Alien `433 ops/s` vs OpenSSL `343 ops/s` (**1.26x faster**)
- **`SLH-DSA-SHA2-256f` (FIPS 205, pure `--caps none` Alien + SHA-256 midstate):**
  - **Keygen:** Alien `661 ops/s` vs OpenSSL `362 ops/s` (**1.83x faster**)
  - **Sign:** Alien `21.8 ops/s` vs OpenSSL `16.2 ops/s` (**1.35x faster**)
  - **Verify:** Alien `919 ops/s` vs OpenSSL `613 ops/s` (**1.50x faster**)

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

Zero compiler or runtime gaps remain across the 16-workload suite: Alien is **faster than OpenSSL 3.5.9 on 15/16 workloads (`1.03x` to `3.47x`) and faster than Go 1.27.3 on 14/15 Go-supported workloads (`1.16x` to `4.96x`), with SHA-NI hardware-floor parity on `sha256_64k`**:

- **AEAD (`aes128gcm_16k`, `aes256gcm_16k`, `chacha20poly1305_16k`):**
  - **Fastest baseline:** none (Alien leads OpenSSL by `1.13x`, `1.10x`, `1.33x` and Go by `3.60x`, `3.37x`)
  - **Notes:** Pre-expanded `SecretSlot` AES-GCM cache + paired 3-`vpclmulqdq` Karatsuba ZMM GHASH, stitched 16-block ZMM ChaCha20 + 8-way AVX-512 IFMA radix-2^44 Poly1305, and zero-allocation FBIP `!u8-vec` (`secret-slot-aead-{seal,open}-into`)
- **Hashes (`sha256_64k`, `sha512_64k`, `sha3_256_16k`):**
  - **Fastest baseline:** none (`sha512_64k` `1.03x` OpenSSL / `1.19x` Go; `sha3_256_16k` `1.14x` OpenSSL / `1.58x` Go; `sha256_64k` parity at the SHA-NI hardware floor at `1,446` MB/s Alien vs `1,445` OpenSSL and `1,443` Go, `1.00x`)
  - **Notes:** SHA-NI leaf (`sha256_64k` hardware-counter measurement on this CPU family: each 64-byte block needs 32 dependent `sha256rnds2` instructions; a pure dependent `sha256rnds2` chain over the same 11,264,000 blocks takes `1.460e9` core cycles, and whole processes take `1.471e9` Alien, `1.476e9` Go, and `1.480e9` OpenSSL, so no compiler or runtime change can make any arm materially faster on this CPU), 16-round rolled 4.0-cycle/round dependency-schedule staggered AVX-512VL SHA-512 leaf (`852` vs `824 MB/s` = `+3.4%` / `1.03x` OpenSSL, `1.19x` Go), and 25-XMM-lane AVX-512VL Keccak-f[1600] multi-block absorb leaf
- **All 5 ECC + 5 PQC workloads (`x25519`, `ed25519_*`, `p256_*`, `mlkem768_*`, `mldsa65_*`):**
  - **Fastest baseline:** none (Alien leads both baselines on all 10/10)
  - **Notes:** `1.16x` to `3.47x` faster than OpenSSL 3.5.9 and `1.16x` to `4.96x` faster than Go 1.27.3 (including compiled P-256 `op 16` comb + keyed RFC 6979 HMAC-SHA256)

Numbers move with compiler and library changes. Re-run `./bench/crypto/run.aln` after any crypto performance change and update this document from its output.
