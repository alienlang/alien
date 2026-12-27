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
- **`mldsa65_keygen`:**
  - **Iters:** 300
  - **Alien API:** `crypto_mldsa/mldsa-keygen`
  - **Loop:** FIPS 204 keygen from `xi`, next `xi` = first 32 bytes of the public key. Newer than the result tables below, which do not have it yet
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

- **Bit-exact digest parity before any timing.** Each arm's `verify` action runs every workload at its timed iteration count and prints `<workload>/<iters>=<SHA-256 of final output>`. The runner takes Alien as the reference and fails closed on any digest, workload-name or iteration-count mismatch. Only an explicit `SKIP` is tolerated, and it is reported. The suite has 17 workloads. The 16 of the recorded runs below all match OpenSSL on the reference host, and 15 of them match Go (ChaCha20-Poly1305 skipped). `mldsa65_keygen` is newer and has no recorded result yet.
- **Known-answer anchor.** The `x25519` loop is the RFC 7748 1,000-iteration test, so its final output is the published `684cf59b...532c51` value in every arm.
- **Fail-closed loops.** AEAD opens, decapsulations and every signature verification are checked inside the timed loop. A rejection aborts the arm, so a broken verifier cannot be timed as fast.
- **Same work in every arm, except `x25519`, `p256_sign` in OpenSSL and `mlkem768_encaps` in Go** (these comparisons are withdrawn, see below; the other workloads are being checked again). Arms use identical inputs, iteration counts and chaining. The timed region is one call of the workload function, after a 10% warmup call. It includes the same small one-time setup (input generation, key derivation, one reference signature or encapsulation) in every arm, which is under about 2% of the timed region.
- **Pinned and interleaved.** Every process runs under `taskset -c <cpu-pin>`. Each round measures every workload on every arm, and arm order rotates per workload and per round so ordering and cache warmth do not favor any arm. Cells report the median over rounds, with the interquartile range as a percentage of the median time. Ratios are Alien throughput divided by baseline throughput. Values under `0.97x` (outside a 3% noise band) are bolded as gaps.

## Baseline Measurements

AMD EPYC Genoa x86-64, Linux, one pinned core (`taskset -c 91`, 1 thread/core), 11 interleaved rounds, OpenSSL 3.5.9, Go 1.27.3 (`GOFIPS140=off`) and Alien `-O2` with cached Karatsuba VAES-512 AES-GCM, stitched AVX-512 IFMA ChaCha20-Poly1305, 25-XMM-lane AVX-512VL Keccak, 16-round rolled 4.0-cycle/round dependency-schedule staggered AVX-512VL SHA-512, fused X25519 Montgomery ladder VM op 28, AVX2 4-lane Keccak/NTT, and BMI2+ADX ECC leaves. Before timing, all 16 Alien SHA-256 output digests matched OpenSSL and all 15 workloads exported by Go matched Go. Without the withdrawn comparisons, Alien is **faster than OpenSSL 3.5.9 on 13 of 14 workloads (`1.04x` to `3.50x`) and faster than Go 1.27.3 on 12 of 13 (`1.18x` to `3.97x`), with SHA-NI hardware-floor parity on `sha256_64k`** (`1,449` MB/s Alien vs `1,451` OpenSSL and `1,448` Go, `1.00x`; `perf stat`: `1.479e9` Alien cycles vs `1.485e9` OpenSSL cycles). Throughput: MB/s (10^6 bytes, counting each AEAD payload once per seal+open pair) or ops/s.

- **aes128gcm_16k:**
  - **Iters:** 20000
  - **Unit:** MB/s
  - **Alien -O2:** 8,503 (+-1.1%)
  - **OpenSSL:** 7,476 (+-1.8%)
  - **Go:** 2,316 (+-2.4%)
  - **Alien/OpenSSL:** 1.14x
  - **Alien/Go:** 3.67x
- **aes256gcm_16k:**
  - **Iters:** 20000
  - **Unit:** MB/s
  - **Alien -O2:** 7,187 (+-1.1%)
  - **OpenSSL:** 6,557 (+-0.5%)
  - **Go:** 2,129 (+-1.3%)
  - **Alien/OpenSSL:** 1.10x
  - **Alien/Go:** 3.38x
- **chacha20poly1305_16k:**
  - **Iters:** 10000
  - **Unit:** MB/s
  - **Alien -O2:** 2,180 (+-0.4%)
  - **OpenSSL:** 1,641 (+-0.6%)
  - **Go:** SKIP
  - **Alien/OpenSSL:** 1.33x
  - **Alien/Go:** n/a
- **sha256_64k:**
  - **Iters:** 10000
  - **Unit:** MB/s
  - **Alien -O2:** 1,449 (+-0.2%)
  - **OpenSSL:** 1,451 (+-0.3%)
  - **Go:** 1,448 (+-0.3%)
  - **Alien/OpenSSL:** 1.00x
  - **Alien/Go:** 1.00x
- **sha512_64k:**
  - **Iters:** 10000
  - **Unit:** MB/s
  - **Alien -O2:** 861 (+-1.3%)
  - **OpenSSL:** 826 (+-1.9%)
  - **Go:** 726 (+-0.9%)
  - **Alien/OpenSSL:** 1.04x
  - **Alien/Go:** 1.19x
- **sha3_256_16k:**
  - **Iters:** 2000
  - **Unit:** MB/s
  - **Alien -O2:** 495 (+-0.3%)
  - **OpenSSL:** 433 (+-0.4%)
  - **Go:** 314 (+-1.6%)
  - **Alien/OpenSSL:** 1.14x
  - **Alien/Go:** 1.58x
- **x25519:** The X25519 comparison was withdrawn because the OpenSSL and Go loops also loaded a new private key for every multiplication and computed its public key; a corrected measurement follows.
- **ed25519_sign:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 63,670 (+-0.9%)
  - **OpenSSL:** 30,720 (+-1.3%)
  - **Go:** 46,307 (+-1.1%)
  - **Alien/OpenSSL:** 2.07x
  - **Alien/Go:** 1.37x
- **ed25519_verify:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 23,168 (+-1.3%)
  - **OpenSSL:** 11,478 (+-1.1%)
  - **Go:** 19,585 (+-2.5%)
  - **Alien/OpenSSL:** 2.02x
  - **Alien/Go:** 1.18x
- **p256_sign:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 54,920 (+-2.4%)
  - **Go:** 37,111 (+-1.0%)
  - **Alien/OpenSSL:** The comparison with OpenSSL was withdrawn because OpenSSL was forced into deterministic nonces and decoded each signature again; a corrected measurement follows.
  - **Alien/Go:** 1.48x
- **p256_verify:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 19,779 (+-0.9%)
  - **OpenSSL:** 17,050 (+-0.5%)
  - **Go:** 14,602 (+-1.1%)
  - **Alien/OpenSSL:** 1.16x
  - **Alien/Go:** 1.35x
- **mlkem768_keygen:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 39,628 (+-1.4%)
  - **OpenSSL:** 20,013 (+-0.5%)
  - **Go:** 14,967 (+-1.0%)
  - **Alien/OpenSSL:** 1.98x
  - **Alien/Go:** 2.65x
- **mlkem768_encaps:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 73,392 (+-0.8%)
  - **OpenSSL:** 29,296 (+-2.6%)
  - **Alien/OpenSSL:** 2.51x
  - **Alien/Go:** The comparison with Go was withdrawn because the Go loop used a test-only entry point that loads the key for every call; a corrected measurement follows.
- **mlkem768_decaps:**
  - **Iters:** 1000
  - **Unit:** ops/s
  - **Alien -O2:** 47,822 (+-1.8%)
  - **OpenSSL:** 19,397 (+-0.7%)
  - **Go:** 14,848 (+-1.1%)
  - **Alien/OpenSSL:** 2.47x
  - **Alien/Go:** 3.22x
- **mldsa65_sign:**
  - **Iters:** 100
  - **Unit:** ops/s
  - **Alien -O2:** 1,907 (+-1.4%)
  - **OpenSSL:** 1,006 (+-3.0%)
  - **Go:** 1,377 (+-1.8%)
  - **Alien/OpenSSL:** 1.90x
  - **Alien/Go:** 1.38x
- **mldsa65_verify:**
  - **Iters:** 300
  - **Unit:** ops/s
  - **Alien -O2:** 18,943 (+-1.3%)
  - **OpenSSL:** 5,416 (+-1.3%)
  - **Go:** 4,769 (+-1.6%)
  - **Alien/OpenSSL:** 3.50x
  - **Alien/Go:** 3.97x
  - **Note:** both ratios are for a key that is kept; when the key arrives as bytes the advantage is smaller

### Zero-Copy C-ABI Static Library vs OpenSSL 3.5.9 EVP (`bench/crypto/cabi_results.json`)

Paired C11 benchmark (`./bench/crypto/run_cabi.aln /tmp/cabi-bench 189 11 --out-json bench/crypto/cabi_results.json`, source [`cabi_bench.c`](cabi_bench.c), executing `vzeroupper` with explicit `ymm0..ymm15` clobbers between independent algorithm families so OpenSSL 3.5.9 AVX-512 ChaCha20 does not leave dirty upper YMM/ZMM state across SHA-256) comparing Alien `-O2 --lib` (`lib/crypto_cabi.aln` + `lib/crypto_cabi.h`, both `--lib-tc=gs` and `--lib-tc=r15`) directly against OpenSSL 3.5.9 one-shot EVP (re-keying per call to match the one-shot C-ABI surface) across all 8 entry points and 6 sizes (`16 B`, `64 B`, `256 B`, `1 KiB`, `8 KiB`, `16 KiB`) on pinned AMD EPYC Genoa core 189 (11 interleaved rounds, `<= 3.0%` cross-arm OpenSSL drift across all 48 workloads, bit-exact parity across all 48 workloads):

- **Headline:** Alien `--lib` runs **1.14x to 2.79x faster** (`--lib-tc=gs`) and **1.16x to 2.83x faster** (`--lib-tc=r15`) than OpenSSL 3.5.9 one-shot EVP across all 36 AEAD workloads (`16 B` to `16 KiB`, up to `16,863 MB/s` on 16 KiB AES-128-GCM open), **1.05x to 1.34x** (`gs`) / **1.04x to 1.39x** (`r15`) faster on `16 B` to `1 KiB` SHA-256 with SHA-NI hardware-floor parity (`1.00x-1.01x`, within `+-2%` noise) at `8-16 KiB`, and **1.02x to 2.34x** (`gs`) / **1.02x to 2.31x** (`r15`) faster across all 6 HMAC-SHA256 sizes (`46` faster `>= 1.02x` and `2` parity within `+-2%` on `gs`; `45` faster and `3` parity on `r15`; `0` gaps; machine-code `--ct-leaf` proves zero `%gs:`/`r15` instructions on the fast path).
- **AES-128-GCM (16 B AAD, `gs` medians):**
  - Seal: **1.21x-2.61x faster** (`16 B`: `122.5 ns` vs `319.2 ns`; `64 B`: `166.3 ns`; `256 B`: `198.0 ns`; `1 KiB`: `251.1 ns`; `8 KiB`: `613.5 ns`; `16 KiB`: `1,025.1 ns` / `15,983 MB/s` vs `1,236.2 ns` / `13,254 MB/s`).
  - Open: **1.26x-2.79x faster** (`16 B`: `117.2 ns` vs `326.4 ns`; `64 B`: `152.9 ns`; `256 B`: `181.8 ns`; `1 KiB`: `229.3 ns`; `8 KiB`: `575.6 ns`; `16 KiB`: `971.6 ns` / `16,863 MB/s` vs `1,227.7 ns` / `13,346 MB/s`).
- **AES-256-GCM (16 B AAD, `gs` medians):**
  - Seal: **1.14x-2.57x faster** (`16 B`: `126.7 ns` vs `325.2 ns`; `64 B`: `170.0 ns`; `256 B`: `215.0 ns`; `1 KiB`: `267.2 ns`; `8 KiB`: `712.2 ns`; `16 KiB`: `1,231.3 ns` vs `1,409.0 ns`).
  - Open: **1.29x-2.76x faster** (`16 B`: `121.3 ns` vs `334.3 ns`; `64 B`: `161.1 ns`; `256 B`: `194.5 ns`; `1 KiB`: `240.3 ns`; `8 KiB`: `643.0 ns`; `16 KiB`: `1,109.2 ns` vs `1,430.6 ns`).
- **ChaCha20-Poly1305 (16 B AAD, `gs` medians):**
  - Seal: **1.47x-2.10x faster** (`16 B`: `329.8 ns` vs `692.4 ns`; `64 B`: `342.4 ns`; `256 B`: `413.1 ns`; `1 KiB`: `468.1 ns`; `8 KiB`: `1,884.6 ns`; `16 KiB`: `3,453.7 ns` vs `5,072.5 ns`).
  - Open: **1.29x-2.07x faster** (`16 B`: `323.5 ns` vs `653.5 ns`; `64 B`: `340.9 ns`; `256 B`: `415.2 ns`; `1 KiB`: `455.1 ns`; `8 KiB`: `2,113.0 ns`; `16 KiB`: `4,006.3 ns` vs `5,150.9 ns`).
- **SHA-256 & HMAC-SHA256 (32 B key, `gs` medians):**
  - SHA-256: **1.05x-1.34x faster** at `16 B` to `1 KiB` (`16 B`: `69.9 ns` vs `78.1 ns`; `64 B`: `98.5 ns` vs `131.9 ns`; `256 B`: `230.0 ns`; `1 KiB`: `759.7 ns`), and SHA-NI hardware-floor parity at `8 KiB` (`5,749.6 ns` vs `5,808.2 ns`) and `16 KiB` (`11,412.9 ns` vs `11,459.9 ns`).
  - HMAC-SHA256: **1.02x-2.34x faster** (`16 B`: `195.0 ns` vs `455.7 ns`; `64 B`: `266.0 ns`; `256 B`: `400.2 ns`; `1 KiB`: `933.4 ns`; `8 KiB`: `5,906.0 ns` vs `6,144.6 ns`; `16 KiB`: `11,557.0 ns` vs `11,813.8 ns`).

### Constant-Time Modular Exponentiation vs OpenSSL 3.5.9 (`bench/crypto/modexp_results.json`)

Paired benchmark ([`run_modexp.aln`](run_modexp.aln), `./bench/crypto/run_modexp.aln /tmp/modexp-bench 168 7 --out-json bench/crypto/modexp_results.json`) comparing Alien `-O2` `bytes-modexp-ct` / `bytes-modexp-ct-x2` across all 3 hardware tiers (AVX-512 IFMA52, `ALIEN_NO_HW_MOD=2` BMI2+ADX+AVX2, `ALIEN_NO_HW_MOD=1` portable SW) against OpenSSL 3.5.9 `BN_mod_exp_mont_consttime` and `BN_mod_exp_mont_consttime_x2` (both fresh and precomputed `BN_MONT_CTX`) on pinned AMD EPYC Genoa core 168 (7 interleaved rounds, 4/4 bit-exact SHA-256 parity across all arms):

- **`1x 1024-bit` (`bytes-modexp-ct`):** Alien IFMA52 **213.6 us** (BMI2+ADX `396.3 us`, SW `1,204.4 us`) vs OpenSSL `305.6 us` fresh / `305.9 us` precomp (**1.43x / 1.43x faster**).
- **`2x 1024-bit` RSA-2048 CRT (`bytes-modexp-ct-x2`):** Alien IFMA52 **244.2 us** (BMI2+ADX `794.5 us`, SW `2,405.4 us`) vs OpenSSL `BN_mod_exp_mont_consttime_x2` `274.2 us` fresh / `269.7 us` precomp (**1.12x / 1.10x faster**).
- **`1x 2048-bit` (`bytes-modexp-ct`):** Alien IFMA52 **806.2 us** (BMI2+ADX `2,535.8 us`, SW `10,077.1 us`) vs OpenSSL `2,158.2 us` fresh / `2,178.6 us` precomp (**2.68x / 2.70x faster**).
- **`2x 2048-bit` RSA-4096 CRT (`bytes-modexp-ct-x2`):** Alien IFMA52 **1,618.9 us** (BMI2+ADX `5,063.7 us`, SW `20,069.1 us`) vs OpenSSL `BN_mod_exp_mont_consttime_x2` `1,766.2 us` fresh / `1,721.8 us` precomp (**1.09x / 1.06x faster**).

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

Without the withdrawn comparisons (`x25519`, `p256_sign` against OpenSSL, `mlkem768_encaps` against Go), Alien is **faster than OpenSSL 3.5.9 on 13 of 14 workloads (`1.04x` to `3.50x`) and faster than Go 1.27.3 on 12 of 13 (`1.18x` to `3.97x`), with SHA-NI hardware-floor parity on `sha256_64k`** (`mldsa65_keygen` has no recorded result yet):

- **AEAD (`aes128gcm_16k`, `aes256gcm_16k`, `chacha20poly1305_16k`):**
  - **Fastest baseline:** none (Alien leads OpenSSL by `1.14x`, `1.10x`, `1.33x` and Go by `3.67x`, `3.38x`)
  - **Notes:** Pre-expanded `SecretSlot` AES-GCM cache + paired 3-`vpclmulqdq` Karatsuba ZMM GHASH, stitched 16-block ZMM ChaCha20 + 8-way AVX-512 IFMA radix-2^44 Poly1305, and zero-allocation FBIP `!u8-vec` (`secret-slot-aead-{seal,open}-into`)
- **Hashes (`sha256_64k`, `sha512_64k`, `sha3_256_16k`):**
  - **Fastest baseline:** none (`sha512_64k` `1.04x` OpenSSL / `1.19x` Go; `sha3_256_16k` `1.14x` OpenSSL / `1.58x` Go; `sha256_64k` parity at the SHA-NI hardware floor at `1,449` MB/s Alien vs `1,451` OpenSSL and `1,448` Go, `1.00x`)
  - **Notes:** SHA-NI leaf (`sha256_64k` hardware-counter measurement on this CPU family: each 64-byte block needs 32 dependent `sha256rnds2` instructions; a pure dependent `sha256rnds2` chain over the same 11,264,000 blocks takes `1.460e9` core cycles, and whole processes take `1.479e9` Alien vs `1.485e9` OpenSSL cycles, so no compiler or runtime change can make any arm materially faster on this CPU), 16-round rolled 4.0-cycle/round dependency-schedule staggered AVX-512VL SHA-512 leaf (`861` vs `826 MB/s` = `+4.2%` / `1.04x` OpenSSL, `1.19x` Go), and 25-XMM-lane AVX-512VL Keccak-f[1600] multi-block absorb leaf
- **4 ECC + 5 PQC workloads (`ed25519_*`, `p256_*`, `mlkem768_*`, `mldsa65_*`):**
  - **Fastest baseline:** none (Alien leads OpenSSL on all 8 compared workloads and Go on all 8)
  - **Notes:** `1.16x` to `3.50x` faster than OpenSSL 3.5.9 and `1.18x` to `3.97x` faster than Go 1.27.3 (including compiled P-256 `op 16` comb + keyed RFC 6979 HMAC-SHA256)

Numbers move with compiler and library changes. Re-run `./bench/crypto/run.aln` after any crypto performance change and update this document from its output.
