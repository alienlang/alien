# Zero-Copy C-ABI Crypto Entry Points in Alien: Phase 1 Measurement & Design

- **Worktree & Commit:** `<local-worktree>`, branch `wip/crypto-cabi-zc-1f94` off `origin/main` (`4f15cf874`, clean working tree; Phase 1 is measurement and design only, zero repo edits or pushes)
- **Host & Toolchain:** AMD EPYC-Genoa x86-64 (`166` online CPUs `0-165`; flags include `aes`, `pclmulqdq`, `vaes`, `vpclmulqdq`, `avx2`, `avx512f`, `avx512vl`, `avx512ifma`, `sha_ni`, `fsgsbase`, `la57`), `gcc 11.5.0`, `OpenSSL 3.5.9 29 Sep 2026`, Alien built from `build/seed-alien-compiler` with Stage-2 == Stage-3 fixed point verified (`41,959,424 B`)
- **Scratch Benchmark Directory:** `<scratch-dir>` (raw capture `<scratch-dir>`, cross-checked against `<scratch-dir>`)

---

## Executive Verdict on the Claim

The unverified claim from the earlier session is **confirmed as real, large, and broader than AEAD alone**:

- **AES-128-GCM overhead (`--lib` vs primitive):**
  - Default `--lib-tc=gs` with `c-bytes` + `c-mut-bytes` (`gs_mb`) pays **1.43x to 1.62x** over Alien's one-shot primitive (`prim_1s`), and **1.56x to 1.89x** over a zero-copy C-ABI leaf calling Alien's own hardware kernel (`zc_leaf`).
  - Cached-key `SecretSlot` over `--lib-tc=gs` (`gs_ss`) pays **1.51x to 1.75x** over Alien's zero-alloc FBIP primitive (`prim_ss`), and up to **1.94x** on a second quiet-core capture (`16 KiB` open on core 165).
  - Switching to `--lib-tc=r15` with `c-bytes` + `c-ptr`/`ffi-write-bytes` (`r15_ptr`) still pays **1.20x to 1.55x** over `prim_1s` (**1.35x to 1.66x** over `zc_leaf`).
- **AES-256-GCM overhead (`--lib` vs primitive):**
  - `gs_mb` pays **1.41x to 1.59x** over `prim_1s` (**1.54x to 1.89x** over `zc_leaf`); `gs_ss` pays **1.47x to 1.66x** over `prim_ss`; `r15_ptr` pays **1.21x to 1.49x** over `prim_1s`.
- **ChaCha20-Poly1305 overhead (`--lib` vs primitive):**
  - `gs_mb` pays **1.24x to 1.43x** over `prim_1s` (**1.25x to 1.50x** over `zc_leaf`); `r15_ptr` pays **1.16x to 1.23x** over `prim_1s` (matching the claimed `1.07x` to `1.21x` range closely).
- **SHA-256 & HMAC-SHA256 overhead (`--lib` vs primitive):**
  - SHA-256 `gs_mb` pays **1.09x to 2.11x** over `prim` (`2.02x` at 16 B, `2.11x` at 64 B, `1.49x` at 256 B), causing current `--lib` SHA-256 to **lose to OpenSSL 3.5.9 at all 6/6 sizes (1.09x to 1.53x slower)** even though Alien's primitive beats OpenSSL at all 6/6 sizes.
  - HMAC-SHA256 `gs_mb` pays **1.09x to 1.44x** over `prim_1s` (**1.10x to 1.55x** over `zc_leaf`).
- **End-to-end impact vs OpenSSL 3.5.9 one-shot EVP:**
  - Today's best `c-bytes` + `c-mut-bytes` `--lib` wrapper (`gs_mb`) **loses to OpenSSL 3.5.9 on 23 of 48 workloads** (all 6 SHA-256 sizes, 256 B / 8 KiB / 16 KiB AES-128-GCM and AES-256-GCM, 8 KiB open and 16 KiB ChaCha20-Poly1305, and 8 KiB / 16 KiB HMAC-SHA256).
  - Prototyping the designed zero-copy C-ABI entry points directly on top of Alien's own compiled hardware leaves (`zc_leaf`, with full NULL, negative-length, tag-length, overlap, and auth-failure wipe checks) **beats OpenSSL 3.5.9 on 48 of 48 workloads (100% `#1`, 1.01x to 2.73x faster)**.

---

## 1. How a C Caller Reaches Alien Crypto Through `--lib` Today

### 1.1 Existing `export-c` Wrappers

- **Zero pre-built C-ABI crypto wrappers exist in `lib/crypto*.aln`.** A repository-wide `git grep "export-c" lib/` confirms that no module in `lib/crypto*.aln` defines `(export-c ...)` entry points. The only crypto-adjacent C-ABI exports are application-specific AlienDB Mobile frame sealing exports in `lib/db_mobile/profile_seal*.aln` (`adm_seal_*`) and a test fixture in `tests/crypto/secret_slot_mt_lib_test.aln`.
- A C caller embedding Alien crypto via `--lib` must author a custom `.aln` facade exporting wrappers around the compiler builtins:
  - `bytes-aes128-gcm-seal`, `bytes-aes128-gcm-open`, `bytes-aes256-gcm-seal`, `bytes-aes256-gcm-open` (`src/air/rt/xa_air_rt_w1_data_aead.aln:860-874`)
  - `bytes-chacha20-poly1305-seal`, `bytes-chacha20-poly1305-open` (`src/air/rt/xa_air_rt_w1_data_aead.aln:925-985`)
  - `sha256`, `hmac-sha256` (`src/air/rt/xa_air_rt_w1_data_str.aln:1126,1353`)
  - `bytes-hmac-sha256-init`, `bytes-hmac-sha256-mac` (`src/air/rt/xa_air_rt_w1_data_hmac.aln:126,253`)
  - `secret-slot-from-ffi`, `secret-slot-aead-seal`, `secret-slot-aead-open`, `secret-slot-aead-seal-into`, `secret-slot-aead-open-into` (`src/air/rt/xa_air_rt_w1_data_siv.aln:476,839-960`)

### 1.2 How Borrowed Buffers Cross the C-ABI Boundary Today

- **`c-bytes` (read-only input slice, `(const uint8_t *p, size_t n)` -> Alien `str`):**
  - Marshaled by `rt_ffi_cbytes_to_val` (`src/air/rt/xa_air_rt_pal_ffi.aln:152-164`).
  - **Not zero-copy:** Validates `0 <= n <= 1 GiB`, checks `p != 0` and pointer wraparound, then calls `rt_str_alloc(n)` on the 4 MiB GC nursery and copies all `n` bytes via `memcpy` (lowered to `rep movsq` for `>= 64 B` in `crypto_gs.o`).
  - For a one-shot AEAD call taking `key`, `nonce`, `aad`, and `pt`/`ct` as `c-bytes`, this performs **4 GC nursery allocations and 4 copies on entry**, and places raw secret key bytes onto the moving GC heap.
- **`c-mut-bytes` (commit `dc227c04b`, mutable output slice, `(uint8_t *p, size_t n)` -> Alien `mut-bytes`, heap tag 5, subtag 96):**
  - Marshaled by `rt_ffi_cmutbytes_to_val` (`src/air/rt/xa_air_rt_pal.aln:2384-2437`).
  - Avoids copying the output buffer *on entry*, instead allocating a 32-byte GC nursery descriptor, executing an atomic `lock xadd` on global `rt_mut_bytes_gen`, registering a 48-byte LIFO revocation slot at `TC+74240..77311` (revoked automatically by `rt_ffi_cleanup_free_node` on normal exit or trap unwind), and setting sticky bit 2 on `rt_ext_bytes_state`.
  - **Gap for crypto:** Only the media/generic `mut-bytes-*` builtins (`mut-bytes-copy-from!`, `mut-bytes-swizzle4!`, `mut-bytes-color-conv!`, `mut-bytes-yuv420-to-rgba!`, `mut-bytes-png-unfilter-row!`) resolve subtag 96 via `rt_mut_bytes_resolve` / `rt_mut_bytes_src_resolve`. **Zero crypto builtins accept `mut-bytes`, `ext-bytes`, or raw `c-ptr`.**
  - Every `bytes-aes*-gcm-*`, `bytes-chacha20-poly1305-*`, `sha256`, and `hmac-sha256` builtin requires tag 2 (`str`) on every input and unconditionally allocates a fresh GC `str` for its output (`plen + 16` or `32` bytes). `secret-slot-aead-{seal,open}-into` requires tag 5 / subtag 248 (`u8-vec`) for `src`/`dst` and tag 2 (`str`) for `nonce`/`aad`.
  - Consequently, even with commit `dc227c04b`, an AEAD `export-c` wrapper must copy all inputs from C to GC `str`, let the builtin allocate a fresh GC `str` output, and then copy that output from GC `str` to C via `mut-bytes-copy-from!` (or `ffi-write-bytes` with `c-ptr`). That is **2 full payload copies + 3 small copies + 5 to 6 GC nursery allocations per call**, sweeping cold L2/L3 cache lines across the 4 MiB nursery and triggering periodic minor GC collections (every ~124 calls at 16 KiB).
- **`c-ptr` + `ffi-read-str` / `ffi-write-bytes`:**
  - Eliminates the `c-mut-bytes` 32 B descriptor, `lock xadd`, and LIFO cleanup unwind on the output side (saving ~20 to 168 ns/op in our measurements), but still pays the exact same 2 full payload copies, 5 GC allocations, and general `--lib` trampoline.
- **Why TC-free leaf C-ABI (`src/be/x64/xa_be_x64_leaf.aln`, `src/be/xa_be_leaf_frame.aln`, `src/be/xa_be_leaf_a64.aln`) does not fire today:**
  - Unified TC-free leaf C-ABI rejects `c-bytes`, `c-mut-bytes`, and any `call.rt` into the crypto runtime. Even the `c-str` TC-free leaf path (`src/comp/xa_ffi_abi.aln:1934`) only whitelists 7 read-only string scanners (`rt_lib_cstr_*`).
  - Therefore every crypto `export-c` today pays the full general `--lib` trampoline (`rt_lib_enter`, `pthread_getspecific`, `rdgsbase`/`wrgsbase` under `--lib-tc=gs`, counted GC frame setup, and 4-slot TC save/restore).
- **Pre-existing AArch64 `--lib` hardware-dispatch bug discovered during inspection:**
  - On `aarch64-linux`, `aarch64-linux-android`, and `aarch64-apple-{darwin,ios,ios-sim}` `--lib` builds, `_start` never runs so `rt_cli_envp == 0`.
  - `rt_aead_hw_probe` (`src/comp/xa_comp_aead_a64.aln:1070-1078`) returns `1` (portable software fallback!) immediately when `rt_cli_envp == 0`, silently disabling AESE/AESMC/PMULL AES-GCM and NEON ChaCha20-Poly1305 in **every** AArch64 `--lib` binary.
  - Likewise, `a64_detect_cpu_features` is skipped when `lib-p` is true (`src/xa_comp_mod_obj.aln:1508`) and `rt_pal_init_fsgsbase` is `(portable (ret))` on AArch64 (`src/air/rt/xa_air_rt_pal.aln:234`), leaving `rt_has_sha_ni == 0` (scalar SHA-256 fallback) on `aarch64-linux --lib` and `aarch64-linux-android --lib` (Apple arm64 statically initializes `rt_has_sha_ni = 1`).
  - Furthermore, all hand-emitted AArch64 AEAD leaves in `src/comp/xa_comp_aead_a64.aln` end with `str xzr, [x28, #224]` (clearing `TC.mv-marker`), whereas `rt_sha256_blocks_shani` (`src/be/a64/xa_be_a64_prog_a.aln:2728-2765`) does not touch `x28`. Any TC-free AArch64 entry point calling those AEAD leaves would dereference the C caller's uninitialized `x28` unless those spurious `str-x 31 28 224` instructions are removed.

---

## 2. Paired C Benchmark Against OpenSSL 3.5.9 EVP

### 2.1 Reproduction Commands & Environment

- **Build Alien toolchain (CPUs 64-111, Stage-2 == Stage-3 verified):**
  ```bash
  taskset -c 64-111 make -j8 NO_RENDER=1 NO_CACHE=1 \
    BOOTSTRAP_BIN=$PWD/build/seed-alien-compiler all
  ```
- **Compile scratch `--lib-tc=gs` and `--lib-tc=r15` static libraries (under `<scratch-dir>`):**
  ```bash
  taskset -c 64-111 ./build/alien -O2 --lib --lib-tc=gs --lib-prefix gs_ --strict-types \
    --file <scratch-dir> \
    --out-obj <scratch-dir> \
    --emit-header <scratch-dir>
  ar rcs <scratch-dir> <scratch-dir>

  taskset -c 64-111 ./build/alien -O2 --lib --lib-tc=r15 --lib-prefix r15_ --strict-types \
    --file <scratch-dir> \
    --out-obj <scratch-dir> \
    --emit-header <scratch-dir>
  ar rcs <scratch-dir> <scratch-dir>
  ```
- **Globalize the 6 already-TC-free x86-64 hardware leaves on a `/tmp` copy only (zero `%gs:` refs verified via `objdump -d`) to measure the exact zero-copy C-ABI leaf prototype `zc_leaf`:**
  ```bash
  objcopy \
    --globalize-symbol=rt_aead_hw_probe \
    --globalize-symbol=rt_aead_aes128_gcm_hw \
    --globalize-symbol=rt_aead_aes256_gcm_hw \
    --globalize-symbol=rt_aead_chacha20_avx2 \
    --globalize-symbol=rt_aead_chacha20_avx512 \
    --globalize-symbol=rt_sha256_blocks_shani \
    <scratch-dir> <scratch-dir>
  ar rcs <scratch-dir> <scratch-dir>
  ```
- **Compile & run paired C harness on quiet core 161 (11 interleaved rounds, median ns/op):**
  ```bash
  gcc -std=c11 -O3 -march=native -Wall -Wextra -Werror \
    -I<scratch-dir> <scratch-dir> \
    <scratch-dir> <scratch-dir> \
    -lcrypto -pthread -lm -o <scratch-dir>

  mpstat -P 160-165 1 2
  taskset -c 161 <scratch-dir> | tee <scratch-dir>
  mpstat -P 160-165 1 2
  ```
- **Quiet-core check (`mpstat`):** This VM exposes 166 online CPUs (`0-165`), so `160-165` is the online subset of `160-167`. Pre-run average idle on core 161 was **99.00%** (SMT sibling 160: **93.50%**); post-run average idle on core 161 was **100.00%** (SMT sibling 160: **87.50%**). `rt_aead_hw_probe(0)` returned `0xdf` (AES-NI + PCLMULQDQ + AVX2 + VAES + VPCLMULQDQ + AVX-512 + IFMA); `rt_has_sha_ni` was active (`1`).
- **Correctness parity:** Before timing each of the 48 `(alg, op, size)` rows, the harness verified 100% bit-exact output parity against OpenSSL 3.5.9 across all arms, tamper rejection (`-1` / `-2`), `zc_leaf` exact in-place (`dst == src`) seal and open, `zc_leaf` partial-overlap rejection (`-1`), and `zc_leaf` output zeroing on tag mismatch.
- **Arm definitions (median ns/op across 11 interleaved rounds; 16 B AAD for AEAD, 32 B key for HMAC-SHA256):**
  - `ossl_1s`: OpenSSL 3.5.9 one-shot EVP with pre-fetched `EVP_CIPHER`/`EVP_MD`/`EVP_MAC` and reused CTX, passing fresh key per call (`EVP_EncryptInit_ex2(ctx, ciph, key, iv, NULL)` / `EVP_MAC_init(ctx, key, 32, NULL)`).
  - `ossl_ck`: OpenSSL 3.5.9 cached-key EVP (key pre-expanded once on CTX; per-op `EVP_EncryptInit_ex2(ctx, NULL, NULL, iv, NULL)` / `EVP_MAC_init(ctx, NULL, 0, NULL)`).
  - `gs_mb` / `r15_mb`: Current Alien `--lib` (`--lib-tc=gs` / `--lib-tc=r15`) using `c-bytes` inputs + `c-mut-bytes` output calling `bytes-*` / `sha256` / `hmac-sha256`.
  - `gs_ptr` / `r15_ptr`: Current Alien `--lib` (`--lib-tc=gs` / `--lib-tc=r15`) using `c-bytes` inputs + `c-ptr` + `ffi-write-bytes` output.
  - `gs_ss` / `r15_ss`: Current Alien `--lib` with pre-loaded `SecretSlot` key handle + `c-bytes` inputs + `ffi-write-bytes` output.
  - `prim_1s` / `prim`: Alien primitive loop inside `--lib` (zero C-to-GC input copy, zero C-ABI trampoline per op; still allocates output `str` inside `bytes-*`).
  - `prim_ss` / `prim_ck`: Alien zero-alloc FBIP `secret-slot-aead-{seal,open}-into` (cached expanded key) or `bytes-hmac-sha256-mac` (cached 64 B midstate) inside Alien loop.
  - `zc_leaf`: Zero-copy `noinline` C-ABI prototype with full validation, overlap rejection, and `store-rel + fence` scratch/auth-fail wipes calling Alien's own compiled HW leaves directly.

### 2.2 Trampoline & Copy Micro-Probes (Median ns/op, Core 161)

- **Empty `export-c` call overhead:**
  - `nop_leaf_gs`: **2.08 ns/op** (TC-free leaf C-ABI, `--lib-tc=gs`)
  - `nop_leaf_r15`: **2.12 ns/op** (TC-free leaf C-ABI, `--lib-tc=r15`)
  - `nop_tramp_r15`: **15.84 ns/op** (general `--lib` trampoline, `--lib-tc=r15`: `pthread_getspecific` + TC state save/restore, zero `%gs:`)
  - `nop_tramp_gs`: **50.92 ns/op** (general `--lib` trampoline, `--lib-tc=gs`: adds `rdgsbase` + `wrgsbase` pair = **+35.1 ns/op**)
- **Pure copy + marshaling + trampoline overhead (4 `c-bytes` inputs `16+12+16+sz` B + 1 output copy of `sz` B, zero crypto):**
  - `16 B`: `c_2xmemcpy=7.9` | `gs_mb=146.0` | `gs_ptr=115.1` | `r15_mb=113.5` | `r15_ptr=74.7` ns/op
  - `64 B`: `c_2xmemcpy=14.7` | `gs_mb=131.9` | `gs_ptr=100.5` | `r15_mb=106.7` | `r15_ptr=57.0` ns/op
  - `256 B`: `c_2xmemcpy=15.5` | `gs_mb=151.4` | `gs_ptr=118.1` | `r15_mb=105.4` | `r15_ptr=82.0` ns/op
  - `1,024 B`: `c_2xmemcpy=31.2` | `gs_mb=154.9` | `gs_ptr=137.3` | `r15_mb=119.5` | `r15_ptr=95.8` ns/op
  - `8,192 B`: `c_2xmemcpy=203.1` | `gs_mb=562.4` | `gs_ptr=437.5` | `r15_mb=512.6` | `r15_ptr=442.5` ns/op
  - `16,384 B`: `c_2xmemcpy=481.2` | `gs_mb=978.0` | `gs_ptr=903.1` | `r15_mb=976.8` | `r15_ptr=854.5` ns/op
- **Why 16 KiB copy overhead (`855-978 ns`, plus `~180-250 ns` for the builtin's own output `rt_str_alloc`) exceeds L1-hot `2x memcpy` (`481 ns`):**
  - `rt_ffi_cbytes_to_val` and `rt_b_bytes_*` bump-allocate across a 4 MiB nursery (larger than Genoa's 1 MiB L2 cache), turning L1-hot copies into L3 write-allocate misses via `rep movsq` and triggering minor GC every ~124 calls at 16 KiB.
  - `c-mut-bytes` adds an extra 32 B nursery allocation (with the 16 KiB input string live in a GC root slot), a global `lock xadd` on `rt_mut_bytes_gen`, and LIFO cleanup unwind (+20 to +168 ns over `ffi-write-bytes`).

### 2.3 AES-128-GCM Results (Median ns/op, 11 Rounds, Core 161)

- **16 B seal:**
  - OpenSSL: `ossl_1s=378.0`, `ossl_ck=119.7`
  - Alien current `--lib`: `gs_mb=266.8`, `gs_ptr=254.5`, `r15_mb=248.9`, `r15_ptr=210.7`, `gs_ss=225.7`, `r15_ss=180.6`
  - Alien primitive & zero-copy: `prim_1s=164.7`, `prim_ss=137.2`, `zc_leaf=141.1`
  - Ratios: `gs_mb/prim_1s=1.62x`, `gs_mb/zc_leaf=1.89x`, `gs_ss/prim_ss=1.64x`, `gs_mb/ossl_1s=0.71x`, `zc_leaf/ossl_1s=0.37x` (`2.68x` faster than OpenSSL)
- **16 B open:**
  - OpenSSL: `ossl_1s=378.8`, `ossl_ck=123.9`
  - Alien current `--lib`: `gs_mb=261.2`, `gs_ptr=241.9`, `r15_mb=223.5`, `r15_ptr=204.2`, `gs_ss=217.3`, `r15_ss=176.3`
  - Alien primitive & zero-copy: `prim_1s=170.2`, `prim_ss=136.8`, `zc_leaf=139.0`
  - Ratios: `gs_mb/prim_1s=1.53x`, `gs_mb/zc_leaf=1.88x`, `gs_ss/prim_ss=1.59x`, `gs_mb/ossl_1s=0.69x`, `zc_leaf/ossl_1s=0.37x` (`2.73x` faster)
- **64 B seal:**
  - OpenSSL: `ossl_1s=375.7`, `ossl_ck=131.4`
  - Alien current `--lib`: `gs_mb=285.3`, `gs_ptr=283.9`, `r15_mb=244.5`, `r15_ptr=218.7`, `gs_ss=249.7`, `r15_ss=198.4`
  - Alien primitive & zero-copy: `prim_1s=175.8`, `prim_ss=165.2`, `zc_leaf=151.1`
  - Ratios: `gs_mb/prim_1s=1.62x`, `gs_mb/zc_leaf=1.89x`, `gs_ss/prim_ss=1.51x`, `gs_mb/ossl_1s=0.76x`, `zc_leaf/ossl_1s=0.40x` (`2.49x` faster)
- **64 B open:**
  - OpenSSL: `ossl_1s=360.6`, `ossl_ck=120.5`
  - Alien current `--lib`: `gs_mb=273.6`, `gs_ptr=253.1`, `r15_mb=239.0`, `r15_ptr=214.5`, `gs_ss=237.0`, `r15_ss=185.8`
  - Alien primitive & zero-copy: `prim_1s=176.3`, `prim_ss=139.4`, `zc_leaf=145.5`
  - Ratios: `gs_mb/prim_1s=1.55x`, `gs_mb/zc_leaf=1.88x`, `gs_ss/prim_ss=1.70x`, `gs_mb/ossl_1s=0.76x`, `zc_leaf/ossl_1s=0.40x` (`2.48x` faster)
- **256 B seal:**
  - OpenSSL: `ossl_1s=375.7`, `ossl_ck=139.9`
  - Alien current `--lib`: `gs_mb=402.7`, `gs_ptr=378.2`, `r15_mb=370.2`, `r15_ptr=340.2`, `gs_ss=274.9`, `r15_ss=234.4`
  - Alien primitive & zero-copy: `prim_1s=271.4`, `prim_ss=173.9`, `zc_leaf=251.6`
  - Ratios: `gs_mb/prim_1s=1.48x`, `gs_mb/zc_leaf=1.60x`, `gs_ss/prim_ss=1.58x`, `gs_mb/ossl_1s=1.07x` (**LOSS**), `zc_leaf/ossl_1s=0.67x` (`1.49x` faster)
- **256 B open:**
  - OpenSSL: `ossl_1s=368.8`, `ossl_ck=140.4`
  - Alien current `--lib`: `gs_mb=391.9`, `gs_ptr=363.5`, `r15_mb=356.5`, `r15_ptr=325.0`, `gs_ss=257.9`, `r15_ss=219.5`
  - Alien primitive & zero-copy: `prim_1s=265.4`, `prim_ss=159.1`, `zc_leaf=235.2`
  - Ratios: `gs_mb/prim_1s=1.48x`, `gs_mb/zc_leaf=1.67x`, `gs_ss/prim_ss=1.62x`, `gs_mb/ossl_1s=1.06x` (**LOSS**), `zc_leaf/ossl_1s=0.64x` (`1.57x` faster)
- **1,024 B seal:**
  - OpenSSL: `ossl_1s=506.5`, `ossl_ck=265.2`
  - Alien current `--lib`: `gs_mb=492.5`, `gs_ptr=468.3`, `r15_mb=459.7`, `r15_ptr=434.2`, `gs_ss=377.3`, `r15_ss=327.7`
  - Alien primitive & zero-copy: `prim_1s=341.8`, `prim_ss=241.6`, `zc_leaf=315.4`
  - Ratios: `gs_mb/prim_1s=1.44x`, `gs_mb/zc_leaf=1.56x`, `gs_ss/prim_ss=1.56x`, `gs_mb/ossl_1s=0.97x`, `zc_leaf/ossl_1s=0.62x` (`1.61x` faster)
- **1,024 B open:**
  - OpenSSL: `ossl_1s=511.8`, `ossl_ck=269.2`
  - Alien current `--lib`: `gs_mb=484.5`, `gs_ptr=458.6`, `r15_mb=451.2`, `r15_ptr=418.1`, `gs_ss=354.7`, `r15_ss=313.6`
  - Alien primitive & zero-copy: `prim_1s=338.9`, `prim_ss=229.0`, `zc_leaf=302.8`
  - Ratios: `gs_mb/prim_1s=1.43x`, `gs_mb/zc_leaf=1.60x`, `gs_ss/prim_ss=1.55x`, `gs_mb/ossl_1s=0.95x`, `zc_leaf/ossl_1s=0.59x` (`1.69x` faster)
- **8,192 B seal:**
  - OpenSSL: `ossl_1s=1237.9`, `ossl_ck=987.5`
  - Alien current `--lib`: `gs_mb=1541.4`, `gs_ptr=1457.8`, `r15_mb=1612.5`, `r15_ptr=1418.0`, `gs_ss=1475.1`, `r15_ss=1353.5`
  - Alien primitive & zero-copy: `prim_1s=1027.6`, `prim_ss=917.0`, `zc_leaf=990.2`
  - Ratios: `gs_mb/prim_1s=1.50x`, `gs_mb/zc_leaf=1.56x`, `gs_ss/prim_ss=1.61x`, `gs_mb/ossl_1s=1.25x` (**LOSS**), `zc_leaf/ossl_1s=0.80x` (`1.25x` faster)
- **8,192 B open:**
  - OpenSSL: `ossl_1s=1244.8`, `ossl_ck=987.8`
  - Alien current `--lib`: `gs_mb=1548.8`, `gs_ptr=1483.6`, `r15_mb=1585.8`, `r15_ptr=1463.0`, `gs_ss=1451.3`, `r15_ss=1391.6`
  - Alien primitive & zero-copy: `prim_1s=1025.2`, `prim_ss=892.6`, `zc_leaf=969.0`
  - Ratios: `gs_mb/prim_1s=1.51x`, `gs_mb/zc_leaf=1.60x`, `gs_ss/prim_ss=1.63x`, `gs_mb/ossl_1s=1.24x` (**LOSS**), `zc_leaf/ossl_1s=0.78x` (`1.28x` faster)
- **16,384 B seal:**
  - OpenSSL: `ossl_1s=2080.1`, `ossl_ck=1838.2`
  - Alien current `--lib`: `gs_mb=2928.1`, `gs_ptr=2760.2`, `r15_mb=2966.9`, `r15_ptr=2685.0`, `gs_ss=2750.9`, `r15_ss=2621.7`
  - Alien primitive & zero-copy: `prim_1s=1822.3`, `prim_ss=1702.7`, `zc_leaf=1772.3`
  - Ratios: `gs_mb/prim_1s=1.61x`, `gs_mb/zc_leaf=1.65x`, `gs_ss/prim_ss=1.62x`, `gs_mb/ossl_1s=1.41x` (**LOSS**), `zc_leaf/ossl_1s=0.85x` (`1.17x` faster)
- **16,384 B open:**
  - OpenSSL: `ossl_1s=2076.9`, `ossl_ck=1804.9`
  - Alien current `--lib`: `gs_mb=2947.7`, `gs_ptr=2826.3`, `r15_mb=2966.7`, `r15_ptr=2849.7`, `gs_ss=2891.3`, `r15_ss=2809.8`
  - Alien primitive & zero-copy: `prim_1s=1841.2`, `prim_ss=1655.2`, `zc_leaf=1717.0`
  - Ratios: `gs_mb/prim_1s=1.60x`, `gs_mb/zc_leaf=1.72x`, `gs_ss/prim_ss=1.75x`, `gs_mb/ossl_1s=1.42x` (**LOSS**), `zc_leaf/ossl_1s=0.83x` (`1.21x` faster)

### 2.4 AES-256-GCM Results (Median ns/op, 11 Rounds, Core 161)

- **16 B seal:** `ossl_1s=370.4`, `ossl_ck=124.9` | `gs_mb=272.0`, `gs_ptr=261.4`, `r15_mb=238.6`, `r15_ptr=221.4`, `gs_ss=222.4`, `r15_ss=180.0` | `prim_1s=178.0`, `prim_ss=145.4`, `zc_leaf=151.2` | `gs_mb/p1s=1.53x`, `gs_mb/zc=1.80x`, `gs_mb/o1s=0.73x`, `zc/o1s=0.41x` (`2.45x` faster)
- **16 B open:** `ossl_1s=370.1`, `ossl_ck=119.3` | `gs_mb=275.4`, `gs_ptr=260.6`, `r15_mb=238.8`, `r15_ptr=218.1`, `gs_ss=217.1`, `r15_ss=178.2` | `prim_1s=180.7`, `prim_ss=137.5`, `zc_leaf=148.2` | `gs_mb/p1s=1.52x`, `gs_mb/zc=1.86x`, `gs_mb/o1s=0.74x`, `zc/o1s=0.40x` (`2.50x` faster)
- **64 B seal:** `ossl_1s=373.7`, `ossl_ck=126.3` | `gs_mb=295.3`, `gs_ptr=273.3`, `r15_mb=257.9`, `r15_ptr=236.7`, `gs_ss=246.6`, `r15_ss=204.9` | `prim_1s=185.3`, `prim_ss=150.6`, `zc_leaf=156.6` | `gs_mb/p1s=1.59x`, `gs_mb/zc=1.89x`, `gs_mb/o1s=0.79x`, `zc/o1s=0.42x` (`2.39x` faster)
- **64 B open:** `ossl_1s=371.6`, `ossl_ck=119.8` | `gs_mb=296.3`, `gs_ptr=275.4`, `r15_mb=259.0`, `r15_ptr=233.7`, `gs_ss=244.6`, `r15_ss=196.9` | `prim_1s=190.3`, `prim_ss=147.1`, `zc_leaf=156.6` | `gs_mb/p1s=1.56x`, `gs_mb/zc=1.89x`, `gs_mb/o1s=0.80x`, `zc/o1s=0.42x` (`2.37x` faster)
- **256 B seal:** `ossl_1s=392.0`, `ossl_ck=150.7` | `gs_mb=443.6`, `gs_ptr=410.8`, `r15_mb=401.5`, `r15_ptr=371.5`, `gs_ss=305.2`, `r15_ss=255.3` | `prim_1s=298.1`, `prim_ss=196.2`, `zc_leaf=273.9` | `gs_mb/p1s=1.49x`, `gs_mb/zc=1.62x`, `gs_mb/o1s=1.13x` (**LOSS**), `zc/o1s=0.70x` (`1.43x` faster)
- **256 B open:** `ossl_1s=387.7`, `ossl_ck=143.4` | `gs_mb=418.3`, `gs_ptr=388.9`, `r15_mb=381.8`, `r15_ptr=351.0`, `gs_ss=277.7`, `r15_ss=237.8` | `prim_1s=286.2`, `prim_ss=174.2`, `zc_leaf=253.9` | `gs_mb/p1s=1.46x`, `gs_mb/zc=1.65x`, `gs_mb/o1s=1.08x` (**LOSS**), `zc/o1s=0.65x` (`1.53x` faster)
- **1,024 B seal:** `ossl_1s=536.9`, `ossl_ck=291.0` | `gs_mb=534.6`, `gs_ptr=507.8`, `r15_mb=501.4`, `r15_ptr=468.4`, `gs_ss=403.7`, `r15_ss=356.9` | `prim_1s=379.8`, `prim_ss=274.2`, `zc_leaf=345.6` | `gs_mb/p1s=1.41x`, `gs_mb/zc=1.55x`, `gs_mb/o1s=1.00x`, `zc/o1s=0.64x` (`1.55x` faster)
- **1,024 B open:** `ossl_1s=540.0`, `ossl_ck=290.3` | `gs_mb=524.5`, `gs_ptr=497.2`, `r15_mb=490.2`, `r15_ptr=454.6`, `gs_ss=384.3`, `r15_ss=342.0` | `prim_1s=366.8`, `prim_ss=252.8`, `zc_leaf=336.4` | `gs_mb/p1s=1.43x`, `gs_mb/zc=1.56x`, `gs_mb/o1s=0.97x`, `zc/o1s=0.62x` (`1.61x` faster)
- **8,192 B seal:** `ossl_1s=1426.5`, `ossl_ck=1147.1` | `gs_mb=1749.6`, `gs_ptr=1641.3`, `r15_mb=1796.2`, `r15_ptr=1590.5`, `gs_ss=1661.4`, `r15_ss=1571.0` | `prim_1s=1201.8`, `prim_ss=1071.9`, `zc_leaf=1133.6` | `gs_mb/p1s=1.46x`, `gs_mb/zc=1.54x`, `gs_mb/o1s=1.23x` (**LOSS**), `zc/o1s=0.79x` (`1.26x` faster)
- **8,192 B open:** `ossl_1s=1399.9`, `ossl_ck=1132.2` | `gs_mb=1707.2`, `gs_ptr=1629.2`, `r15_mb=1762.0`, `r15_ptr=1620.9`, `gs_ss=1558.6`, `r15_ss=1493.9` | `prim_1s=1150.9`, `prim_ss=1010.9`, `zc_leaf=1089.2` | `gs_mb/p1s=1.48x`, `gs_mb/zc=1.57x`, `gs_mb/o1s=1.22x` (**LOSS**), `zc/o1s=0.78x` (`1.29x` faster)
- **16,384 B seal:** `ossl_1s=2417.1`, `ossl_ck=2097.7` | `gs_mb=3177.2`, `gs_ptr=3038.1`, `r15_mb=3202.2`, `r15_ptr=2972.7`, `gs_ss=2978.3`, `r15_ss=2911.7` | `prim_1s=2101.7`, `prim_ss=1956.5`, `zc_leaf=2022.9` | `gs_mb/p1s=1.51x`, `gs_mb/zc=1.57x`, `gs_mb/o1s=1.31x` (**LOSS**), `zc/o1s=0.84x` (`1.19x` faster)
- **16,384 B open:** `ossl_1s=2412.9`, `ossl_ck=2089.0` | `gs_mb=3206.6`, `gs_ptr=3139.1`, `r15_mb=3219.2`, `r15_ptr=3077.4`, `gs_ss=3082.7`, `r15_ss=2976.3` | `prim_1s=2072.2`, `prim_ss=1893.1`, `zc_leaf=1954.3` | `gs_mb/p1s=1.55x`, `gs_mb/zc=1.64x`, `gs_mb/o1s=1.33x` (**LOSS**), `zc/o1s=0.81x` (`1.23x` faster)

### 2.5 ChaCha20-Poly1305 Results (Median ns/op, 11 Rounds, Core 161)

- **16 B seal:** `ossl_1s=644.4`, `ossl_ck=442.8` | `gs_mb=414.1`, `gs_ptr=396.5`, `r15_mb=378.5`, `r15_ptr=358.3` | `prim_1s=294.6`, `prim_ss=317.1`, `zc_leaf=282.3` | `gs_mb/p1s=1.41x`, `r15_ptr/p1s=1.22x`, `gs_mb/zc=1.47x`, `gs_mb/o1s=0.64x`, `zc/o1s=0.44x` (`2.28x` faster)
- **16 B open:** `ossl_1s=634.4`, `ossl_ck=433.7` | `gs_mb=396.9`, `gs_ptr=382.5`, `r15_mb=361.1`, `r15_ptr=341.8` | `prim_1s=292.0`, `prim_ss=317.3`, `zc_leaf=312.8` | `gs_mb/p1s=1.36x`, `r15_ptr/p1s=1.17x`, `gs_mb/zc=1.27x`, `gs_mb/o1s=0.63x`, `zc/o1s=0.49x` (`2.03x` faster)
- **64 B seal:** `ossl_1s=644.1`, `ossl_ck=449.1` | `gs_mb=442.0`, `gs_ptr=420.5`, `r15_mb=404.9`, `r15_ptr=374.6` | `prim_1s=311.7`, `prim_ss=332.7`, `zc_leaf=295.3` | `gs_mb/p1s=1.42x`, `r15_ptr/p1s=1.20x`, `gs_mb/zc=1.50x`, `gs_mb/o1s=0.69x`, `zc/o1s=0.46x` (`2.18x` faster)
- **64 B open:** `ossl_1s=660.3`, `ossl_ck=463.2` | `gs_mb=425.7`, `gs_ptr=401.4`, `r15_mb=393.1`, `r15_ptr=359.1` | `prim_1s=314.2`, `prim_ss=332.2`, `zc_leaf=327.1` | `gs_mb/p1s=1.35x`, `r15_ptr/p1s=1.14x`, `gs_mb/zc=1.30x`, `gs_mb/o1s=0.64x`, `zc/o1s=0.50x` (`2.02x` faster)
- **256 B seal:** `ossl_1s=713.5`, `ossl_ck=491.3` | `gs_mb=549.5`, `gs_ptr=502.8`, `r15_mb=508.5`, `r15_ptr=472.8` | `prim_1s=385.2`, `prim_ss=411.9`, `zc_leaf=373.3` | `gs_mb/p1s=1.43x`, `r15_ptr/p1s=1.23x`, `gs_mb/zc=1.47x`, `gs_mb/o1s=0.77x`, `zc/o1s=0.52x` (`1.91x` faster)
- **256 B open:** `ossl_1s=719.1`, `ossl_ck=506.8` | `gs_mb=530.9`, `gs_ptr=503.0`, `r15_mb=500.7`, `r15_ptr=470.7` | `prim_1s=392.3`, `prim_ss=409.6`, `zc_leaf=398.2` | `gs_mb/p1s=1.35x`, `r15_ptr/p1s=1.20x`, `gs_mb/zc=1.33x`, `gs_mb/o1s=0.74x`, `zc/o1s=0.55x` (`1.81x` faster)
- **1,024 B seal:** `ossl_1s=885.5`, `ossl_ck=677.6` | `gs_mb=716.5`, `gs_ptr=681.7`, `r15_mb=681.7`, `r15_ptr=636.5` | `prim_1s=544.7`, `prim_ss=569.9`, `zc_leaf=506.4` | `gs_mb/p1s=1.32x`, `r15_ptr/p1s=1.17x`, `gs_mb/zc=1.41x`, `gs_mb/o1s=0.81x`, `zc/o1s=0.57x` (`1.75x` faster)
- **1,024 B open:** `ossl_1s=903.8`, `ossl_ck=702.8` | `gs_mb=718.8`, `gs_ptr=689.2`, `r15_mb=686.8`, `r15_ptr=645.3` | `prim_1s=537.9`, `prim_ss=578.9`, `zc_leaf=538.7` | `gs_mb/p1s=1.34x`, `r15_ptr/p1s=1.20x`, `gs_mb/zc=1.33x`, `gs_mb/o1s=0.80x`, `zc/o1s=0.60x` (`1.68x` faster)
- **8,192 B seal:** `ossl_1s=3288.2`, `ossl_ck=3075.2` | `gs_mb=3196.3`, `gs_ptr=3042.7`, `r15_mb=3251.3`, `r15_ptr=2990.3` | `prim_1s=2586.9`, `prim_ss=2585.7`, `zc_leaf=2519.6` | `gs_mb/p1s=1.24x`, `r15_ptr/p1s=1.16x`, `gs_mb/zc=1.27x`, `gs_mb/o1s=0.97x`, `zc/o1s=0.77x` (`1.31x` faster)
- **8,192 B open:** `ossl_1s=3319.7`, `ossl_ck=3093.2` | `gs_mb=3343.4`, `gs_ptr=3248.3`, `r15_mb=3390.5`, `r15_ptr=3220.2` | `prim_1s=2681.9`, `prim_ss=2718.7`, `zc_leaf=2668.5` | `gs_mb/p1s=1.25x`, `r15_ptr/p1s=1.20x`, `gs_mb/zc=1.25x`, `gs_mb/o1s=1.01x` (**LOSS**), `zc/o1s=0.80x` (`1.24x` faster)
- **16,384 B seal:** `ossl_1s=6055.9`, `ossl_ck=5827.0` | `gs_mb=6205.9`, `gs_ptr=5922.4`, `r15_mb=6457.1`, `r15_ptr=5948.7` | `prim_1s=4904.6`, `prim_ss=4889.8`, `zc_leaf=4841.1` | `gs_mb/p1s=1.27x`, `r15_ptr/p1s=1.21x`, `gs_mb/zc=1.28x`, `gs_mb/o1s=1.02x` (**LOSS**), `zc/o1s=0.80x` (`1.25x` faster)
- **16,384 B open:** `ossl_1s=6094.0`, `ossl_ck=5873.3` | `gs_mb=6592.3`, `gs_ptr=6417.8`, `r15_mb=6869.9`, `r15_ptr=6323.8` | `prim_1s=5229.5`, `prim_ss=5162.1`, `zc_leaf=5127.2` | `gs_mb/p1s=1.26x`, `r15_ptr/p1s=1.21x`, `gs_mb/zc=1.29x`, `gs_mb/o1s=1.08x` (**LOSS**), `zc/o1s=0.84x` (`1.19x` faster)

### 2.6 SHA-256 & HMAC-SHA256 Results (Median ns/op, 11 Rounds, Core 161)

- **SHA-256:**
  - `16 B`: `ossl_evp=96.2` | `gs_mb=147.1`, `gs_ptr=138.3`, `r15_mb=111.2`, `r15_ptr=96.5` | `prim=73.0`, `zc_leaf=81.4` (`74.1` on core 165) | `gs_mb/prim=2.02x`, `gs_mb/ossl=1.53x` (**LOSS**), `zc/ossl=0.85x` (`1.18x` faster)
  - `64 B`: `ossl_evp=137.8` | `gs_mb=200.4`, `gs_ptr=185.1`, `r15_mb=159.4`, `r15_ptr=148.7` | `prim=95.1`, `zc_leaf=95.9` | `gs_mb/prim=2.11x`, `gs_mb/ossl=1.45x` (**LOSS**), `zc/ossl=0.70x` (`1.44x` faster)
  - `256 B`: `ossl_evp=270.7` | `gs_mb=344.0`, `gs_ptr=330.7`, `r15_mb=309.0`, `r15_ptr=293.1` | `prim=231.6`, `zc_leaf=228.1` | `gs_mb/prim=1.49x`, `gs_mb/ossl=1.27x` (**LOSS**), `zc/ossl=0.84x` (`1.19x` faster)
  - `1,024 B`: `ossl_evp=848.4` | `gs_mb=939.0`, `gs_ptr=911.5`, `r15_mb=907.0`, `r15_ptr=893.9` | `prim=801.3`, `zc_leaf=792.1` | `gs_mb/prim=1.17x`, `gs_mb/ossl=1.11x` (**LOSS**), `zc/ossl=0.93x` (`1.07x` faster)
  - `8,192 B`: `ossl_evp=6027.0` | `gs_mb=6765.5`, `gs_ptr=6418.2`, `r15_mb=6537.8`, `r15_ptr=6237.1` | `prim=5833.8`, `zc_leaf=5820.0` | `gs_mb/prim=1.16x`, `gs_mb/ossl=1.12x` (**LOSS**), `zc/ossl=0.97x` (`1.04x` faster)
  - `16,384 B`: `ossl_evp=11540.1` | `gs_mb=12558.6`, `gs_ptr=12114.1`, `r15_mb=12501.1`, `r15_ptr=12060.8` | `prim=11474.2`, `zc_leaf=11460.4` | `gs_mb/prim=1.09x`, `gs_mb/ossl=1.09x` (**LOSS**), `zc/ossl=0.99x` (`1.01x` faster, SHA-NI hardware floor)
- **HMAC-SHA256:**
  - `16 B`: `ossl_1s=506.2`, `ossl_ck=208.7` | `gs_mb=318.8`, `gs_ptr=311.6`, `r15_mb=272.4`, `r15_ptr=238.6` | `prim_1s=222.0`, `prim_ck=135.1`, `zc_leaf=205.9` | `gs_mb/p1s=1.44x`, `gs_mb/zc=1.55x`, `gs_mb/o1s=0.63x`, `zc/o1s=0.41x` (`2.46x` faster)
  - `64 B`: `ossl_1s=531.9`, `ossl_ck=252.8` | `gs_mb=373.5`, `gs_ptr=347.4`, `r15_mb=336.8`, `r15_ptr=316.2` | `prim_1s=274.7`, `prim_ck=167.4`, `zc_leaf=267.9` | `gs_mb/p1s=1.36x`, `gs_mb/zc=1.39x`, `gs_mb/o1s=0.70x`, `zc/o1s=0.50x` (`1.99x` faster)
  - `256 B`: `ossl_1s=695.8`, `ossl_ck=402.4` | `gs_mb=539.0`, `gs_ptr=509.9`, `r15_mb=508.1`, `r15_ptr=488.5` | `prim_1s=422.6`, `prim_ck=317.1`, `zc_leaf=417.2` | `gs_mb/p1s=1.28x`, `gs_mb/zc=1.29x`, `gs_mb/o1s=0.77x`, `zc/o1s=0.60x` (`1.67x` faster)
  - `1,024 B`: `ossl_1s=1177.6`, `ossl_ck=920.6` | `gs_mb=1075.9`, `gs_ptr=1052.6`, `r15_mb=1047.2`, `r15_ptr=1033.2` | `prim_1s=960.1`, `prim_ck=842.5`, `zc_leaf=935.2` | `gs_mb/p1s=1.12x`, `gs_mb/zc=1.15x`, `gs_mb/o1s=0.91x`, `zc/o1s=0.79x` (`1.26x` faster)
  - `8,192 B`: `ossl_1s=6304.9`, `ossl_ck=5987.6` | `gs_mb=6521.3`, `gs_ptr=6435.7`, `r15_mb=6595.2`, `r15_ptr=6317.8` | `prim_1s=5987.0`, `prim_ck=5848.6`, `zc_leaf=5931.0` | `gs_mb/p1s=1.09x`, `gs_mb/zc=1.10x`, `gs_mb/o1s=1.03x` (**LOSS**), `zc/o1s=0.94x` (`1.06x` faster)
  - `16,384 B`: `ossl_1s=11977.2`, `ossl_ck=11687.8` | `gs_mb=12835.5`, `gs_ptr=12436.9`, `r15_mb=12840.7`, `r15_ptr=12421.2` | `prim_1s=11636.6`, `prim_ck=11521.3`, `zc_leaf=11645.2` | `gs_mb/p1s=1.10x`, `gs_mb/zc=1.10x`, `gs_mb/o1s=1.07x` (**LOSS**), `zc/o1s=0.97x` (`1.03x` faster)

---

## 3. Zero-Copy C-ABI Crypto Design

### 3.1 Why Pure `c-mut-bytes` / `c-const-bytes` Over the General Trampoline Is Insufficient

- Extending `c-mut-bytes` with a read-only `c-const-bytes` borrowed slice through the general `--lib` trampoline would eliminate payload `memcpy`, but **would still fail the zero-allocation and `#1` latency goals**:
  - 6 borrowed slices (`key`, `nonce`, `aad`, `src`, `dst`, `tag`) would still allocate `6 x 32 B = 192 B` on the GC nursery, execute 6 global `lock xadd` instructions on `rt_mut_bytes_gen` (~60 to 90 ns), push/pop 6 LIFO cleanup slots (~25 ns), and pay `50.9 ns` (`--lib-tc=gs`) or `15.8 ns` (`--lib-tc=r15`) for `rt_lib_enter` + TC save/restore.
  - At `16 B` to `256 B` SHA-256 (`74-228 ns` kernel vs `87-271 ns` OpenSSL), adding `100-160 ns` of trampoline and descriptor overhead would still lose to OpenSSL 3.5.9.
- **Recommended architecture:** Portable Alien-S v2 `no-tc` zero-copy runtime kernels (`rt_zc_*`) exposed as `!ffi` builtins (`ffi-aes128-gcm-seal`, etc.) with a thin, verified **TC-free `export-c` C-ABI leaf shim** (same 3-symbol layout `c-sym` / `xa_lf_fast_<c-sym>` / `xa_lf_slow_<c-sym>` as `docs/ALIEN-LEAF-CABI-DESIGN.md`), packaged in a new opt-in library module `lib/secret_mods/crypto_cabi.aln`.
  - **Zero heap allocations, zero copies, zero `%gs:` / `r15` / `x28` TC dependency, zero 56-bit pointer tagging limits** (handles full 64-bit `LA57` and ARM64 TBI/PAC pointers natively).

### 3.2 Public C-ABI Surface & Error Contract (`lib/secret_mods/crypto_cabi.aln`)

All lengths use signed `int64_t` (`i64` in `export-c` bound to full 64-bit Alien `int` so `--strict-c-abi` passes and negative lengths from C arrive intact rather than trapping on 61-bit bounds). Return values are deterministic signed `int64_t` status codes (zero allocation, zero `alien_last_error()` mutation on expected argument or auth errors):

- `>= 0`: success, exact byte count written to `dst` (`src_len` for AEAD seal/open, `32` for SHA-256 / HMAC-SHA256)
- `-1` (`ALIEN_CRYPTO_ERR_ARG`): invalid argument (NULL with positive length, negative length, length `> 1 GiB`, invalid key/nonce/tag length, `dst_cap < required`, 64-bit pointer wraparound, or forbidden buffer overlap); zero writes performed to `dst` or `tag_out`
- `-2` (`ALIEN_CRYPTO_ERR_AUTH`): constant-time tag verification failed on `open`; `dst[0..src_len)` has been wiped to zero with DSE-immune `store-rel + fence` before returning
- `-3` (`ALIEN_CRYPTO_ERR_CAP`): Tier-1 sandbox `!ffi` denial (defensive gate if invoked via Alien `!ffi` inside a sandbox)

**Eight core one-shot C99 entry points (12 params max, well within FFI v2's 16-param cap across SysV x86-64, AArch64, and Win64):**

```c
int64_t alien_aes128_gcm_seal(
    const uint8_t *key, int64_t key_len,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    uint8_t *dst, int64_t dst_cap,
    uint8_t *tag_out, int64_t tag_len);

int64_t alien_aes128_gcm_open(
    const uint8_t *key, int64_t key_len,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    const uint8_t *tag, int64_t tag_len,
    uint8_t *dst, int64_t dst_cap);

int64_t alien_aes256_gcm_seal( /* same 12-param signature, key_len == 32 */ );
int64_t alien_aes256_gcm_open( /* same 12-param signature, key_len == 32 */ );
int64_t alien_chacha20_poly1305_seal( /* same 12-param signature, key_len == 32 */ );
int64_t alien_chacha20_poly1305_open( /* same 12-param signature, key_len == 32 */ );

int64_t alien_sha256(
    const uint8_t *msg, int64_t msg_len,
    uint8_t *out, int64_t out_cap);

int64_t alien_hmac_sha256(
    const uint8_t *key, int64_t key_len,
    const uint8_t *msg, int64_t msg_len,
    uint8_t *out, int64_t out_cap);
```

- **Why detached `(tag, tag_len)`:** Directly enforces explicit tag-length validation (`tag_len == 16`), matches `rt_w1d_aes_gcm_dispatch` / `rt_w1d_cc_aead_hw` `ctx[56]` natively, and supports contiguous `ct || tag` buffers with zero copies (`dst = buf, tag_out = buf + src_len`, including in-place `src == dst == buf`).
- **Optional Phase 2b follow-on:** Pre-expanded key zero-copy variants (`alien_sslot_aead_{seal,open}` backed by `SecretSlot`'s expanded AES-GCM key/H-power cache, and `alien_hmac_sha256_{init,mac}` backed by a caller-owned 64-byte midstate buffer) for small-packet TLS/QUIC hosts that reuse keys across many messages.

### 3.3 Exact Validation, Overlap, Constant-Time Tag, and Wipe Invariants

Every validation runs on **public** pointers and lengths before any cryptographic write:

- **Length & capacity checks:**
  - Reject any negative length (`< 0`) or length exceeding `MAX_BUF = 1073741824` (`1 GiB = 2^30`, safely below GCM's `2^36 - 32` B and ChaCha20's `2^38 - 64` B limits and guaranteeing `(len << 3)` never overflows).
  - Exact fixed-length checks: `key_len == 16` (AES-128) or `32` (AES-256, ChaCha20), `nonce_len == 12`, `tag_len == 16`.
  - Capacity checks: `dst_cap >= src_len` (AEAD), `out_cap >= 32` (SHA-256 / HMAC-SHA256).
- **NULL & 64-bit unsigned wraparound checks (`rt_zc_span_bad(p, n, max_n)`):**
  - Mandatory non-empty buffers (`key` for AEAD, `nonce`, `tag`/`tag_out`, `out` for SHA-256/HMAC) reject `p == 0`.
  - Possibly-empty buffers (`aad`, `src`, `dst`, `msg`, HMAC `key`) permit `p == 0` **only when `n == 0`** (verified across all x86-64 HW, AArch64 HW, and SW kernels: zero dereferences occur when length is 0) and reject `p == 0` whenever `n > 0`.
  - For every span with `n > 0`, reject if `(p + n) <u p` (unsigned 64-bit wraparound; also check `dst + dst_cap` does not wrap when `dst_cap > 0`).
- **Overlap checks (`rt_zc_overlaps(a, alen, b, blen)` = `alen > 0 && blen > 0 && a <u (b + blen) && b <u (a + alen)`):**
  - Checked against the **actually written extent** (`dst[0..src_len)`, `tag_out[0..16)`, `out[0..32)`) so a caller passing a single contiguous `uint8_t buf[N + 16]` with `dst = buf, dst_cap = N + 16, tag_out = buf + N` is accepted cleanly.
  - **AEAD `seal`:**
    - `dst[0..src_len)` vs `src[0..src_len)`: allowed iff disjoint OR `dst == src` exactly (reject partial overlap -> `-1`).
    - `dst[0..src_len)` vs `key`, `nonce`, `aad`, `tag_out`: must be disjoint (reject any overlap -> `-1`).
    - `tag_out[0..16)` vs `src`, `key`, `nonce`, `aad`: must be disjoint (reject any overlap -> `-1`).
  - **AEAD `open`:**
    - `dst[0..src_len)` vs `src[0..src_len)`: allowed iff disjoint OR `dst == src` exactly (reject partial overlap -> `-1`).
    - `dst[0..src_len)` vs `key`, `nonce`, `aad`, `tag`: must be disjoint (reject any overlap -> `-1`). Rejecting `dst` vs `tag` overlap is security-critical: on x86-64 one-pass AES-GCM open, decrypting into `dst` happens before comparing `tag`, so overlap would let ciphertext overwrite the reference tag before verification.
  - **SHA-256 & HMAC-SHA256:**
    - `out[0..32)` vs `msg[0..msg_len)`: allowed iff disjoint OR `out == msg` exactly (`rt_sha256_raw` / `rt_hmac_sha256_raw` finish reading `msg` into stack `st[32]` before writing `out`); reject partial overlap -> `-1`.
    - HMAC-SHA256 `out[0..32)` vs `key[0..key_len)`: must be disjoint (reject overlap -> `-1`).
  - Read-only inputs may alias each other freely.
- **In-place safety verification across every shipped kernel:**
  - Verified line-by-line in `src/xa_comp_aead_x64.aln`, `src/comp/xa_comp_aead_simd_x64.aln`, `src/comp/xa_comp_aead_a64.aln`, `src/air/rt/xa_air_rt_w1_data_aead.aln`, and `src/air/rt/xa_air_rt_w1_data_str.aln`: every x86-64 AES-GCM path (16-block ZMM `zaes-ctr`, 11/8/4-block ZMM tails `ztail11`/`ztail`, 8-block YMM VAES, 4-block AES-NI, 1-block, and byte tail), AArch64 AESE/PMULL AES-GCM, x86-64 AVX-512/AVX2 and AArch64 NEON ChaCha20-Poly1305, portable SW AES-GCM and ChaCha20-Poly1305, and SHA-256 / HMAC-SHA256 are 100% safe when `dst == src`.
- **Constant-time tag compare:**
  - Hardware leaves compare both 64-bit tag words via `pxor` + `or` (`rt_aead_aes*_gcm_hw`, `rt_aead_chacha20_*`) or `eor` + `orr` (AArch64) with at most 1 verdict branch (`--ct-leaf` audited).
  - Portable SW fallback `rt_w1d_aead_tag_eq` (`src/air/rt/xa_air_rt_w1_data_aead.aln:736`): replace `(if (== d 0) 1 0)` with branchless `(select (== d 0) 1 0)` so `-O1` never lowers `tag_eq` to a secret conditional branch.
- **Mandatory output zeroing on authentication failure:**
  - AArch64 AES-GCM open, all ChaCha20-Poly1305 open paths (x86-64 AVX-512/AVX2, AArch64 NEON, SW), and SW AES-GCM open are two-pass (they verify before decrypting and return `0` leaving `dst` untouched).
  - On `rc != 1`, both `rt_zc_aes_gcm_open_ctx` and `rt_zc_chacha_open_ctx` unconditionally wipe `dst[0..src_len)` (when `src_len > 0`) via `rt_zc_zero_bytes(dst, src_len)` (8-byte `store-rel i64` + tail `store-rel i8` + `fence`, immune to dead-store elimination) and return `-2`. This adds zero cost to the happy path while guaranteeing a uniform zero-output-on-failure contract on every target and CPU fallback.

### 3.4 Required Runtime, Compiler, and Library Changes

#### Runtime Changes (Portable Alien-S v2 + AArch64 HW Probe & Leaves)

1. **Mark raw crypto kernels `(attrs noguard no-tc)`** (eliminating the `movq $0, %gs:0xe0` / `[r15+0xe0]` / `str xzr, [x28, #224]` `TC.mv-marker` epilogue write that `objdump -d` revealed on every non-`no-tc` routine):
   - `src/air/rt/xa_air_rt_w1_data_aead.aln`: `rt_w1d_aead_hw_flags` (upgrade to `load-acq`/`store-rel` for lock-free thread-safe lazy init), `rt_w1d_aead_tag_eq` (use branchless `select`), `rt_w1d_aead_zero_buf`, `rt_w1d_aes_gcm_dispatch`, `rt_w1d_aes_gcm_sw*`, `rt_w1d_aes_*`, `rt_w1d_ghash_*`, `rt_w1d_gcm_tag_sw`, `rt_w1d_cc_aead_hw`, `rt_w1d_cc_ctx_init`, `rt_w1d_chacha20_*_sw`, `rt_w1d_poly1305_*`.
   - `src/air/rt/xa_air_rt_w1_data_str.aln` & `src/air/rt/xa_air_rt_w1_data.aln`: `rt_sha256_raw`, `rt_hmac_sha256_raw`, `rt_w1d_sha256_blocks_scalar`, plus a `no-tc` lock-free lazy probe `rt_w1d_sha256_hw_flag()` (`0=unprobed`, `1=scalar`, `2=HW SHA-NI/ARMv8-SHA2`, `load-acq`/`store-rel`) so SHA-256/HMAC-SHA256 dispatch to hardware even before `alien_lib_init()`.
2. **Add `src/air/rt/xa_air_rt_w1_data_zc_crypto.aln` (new Stage-0 runtime shard, `<= 450 LOC`, every routine `<= 100 LOC`, wired into `Makefile` `COMPILER_MODULES` and all 5 synced module lists checked by Phase 0):**
   - `no-tc` helpers: `rt_zc_span_bad`, `rt_zc_overlaps`, `rt_zc_zero_bytes`, `rt_zc_aead_check_seal`, `rt_zc_aead_check_open`.
   - `no-tc` single-pointer (`args ptr`, 12 x `i64` = `96 B`) AEAD kernels (avoiding Alien's `TC[512..]` extra-argument convention completely!): `rt_zc_aes128_gcm_seal_ctx`, `rt_zc_aes128_gcm_open_ctx`, `rt_zc_aes256_gcm_seal_ctx`, `rt_zc_aes256_gcm_open_ctx`, `rt_zc_chacha20_poly1305_seal_ctx`, `rt_zc_chacha20_poly1305_open_ctx`.
   - `no-tc` direct register-arg hash kernels: `rt_zc_sha256_raw(mp, mlen, op, ocap)` (4 regs) and `rt_zc_hmac_sha256_raw(kp, klen, mp, mlen, op, ocap)` (6 regs).
   - Boxed `!ffi` fallback wrappers `rt_ffi_zc_*` (checking `sandbox == 2 -> -3`, unboxing `val` ptr/len via `rt_ffi_val_to_u64`/`rt_ffi_val_to_i64` with Wasm32 linear-memory bounds check on `wasm32`, packing `args[12]` on stack, and calling `rt_zc_*`).
   - Update `src/air/rt/xa_air_rt_link.aln` reachability graph and `xa-rt-aead-needed-p` (`src/xa_comp_aead_{x64,simd_x64,a64}.aln`) so zero crypto code is linked when unused (`HELLO_WORLD_CRYPTO_SYMS=0` preserved).
   - Regenerate x86-64 templates via `make templates` (`src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl_{data,pal}.aln`).
3. **Fix AArch64 `--lib` hardware dispatch & `no-tc` compliance (closes Findings A64-1 and A64-2):**
   - `src/comp/xa_comp_aead_a64.aln`: remove the spurious `(cons (list 'str-x 31 28 224))` epilogue write from raw `i64`-returning leaves (`rt_aead_aes128_gcm_hw`, `rt_aead_aes256_gcm_hw`, `rt_aead_chacha20_avx2`, `rt_aead_hw_probe`), making every AArch64 crypto leaf truly `no-tc` (zero `x28`, zero `x18`, zero `TPIDR_EL0`).
   - `src/air/rt/xa_air_rt_pal.aln` + `src/air/rt/xa_air_rt_w1_data_aead.aln`: in `--lib`/`--out-obj` builds (`rt_cli_envp == 0`), probe `getauxval(AT_HWCAP=16)` + `getenv("ALIEN_NO_HW_AEAD")` / `getenv("ALIEN_NO_SHA_NI")` on `aarch64-linux` / `aarch64-linux-android` (bits 1=ASIMD, 3=AES, 4=PMULL, 6=SHA2), and honor Apple arm64's mandatory AES+PMULL+NEON+SHA2 baseline + `getenv` overrides on `aarch64-apple-{darwin,ios,ios-sim}`. Static zero-libc `aarch64-linux --out-elf` keeps its existing `rt_cli_envp` `auxv` walk with zero libc imports. Also honor `getenv("ALIEN_NO_HW_AEAD")` in x86-64 `--lib` builds.

#### Compiler Changes (Builtins & Direct TC-Free C-ABI Leaf Shims)

1. **Builtin & Type/Cap Registration (`src/air/xa_air_lower.aln`, `src/comp/xa_comp_word.aln`, `src/comp/types/xa_comp_types.aln`, `src/comp/types/xa_comp_caps.aln`, `src/be/x64/xa_be_x64.aln`, `src/be/a64/xa_be_a64_abi.aln`, `src/xa_be_wasm*.aln`, `tools/ir_verify/xa_irv_{air,core,mir_policy,a64_csp*}.aln`):**
   - Register the 8 `!ffi` builtins (`ffi-aes128-gcm-seal`, `ffi-aes128-gcm-open`, `ffi-aes256-gcm-seal`, `ffi-aes256-gcm-open`, `ffi-chacha20-poly1305-seal`, `ffi-chacha20-poly1305-open`, `ffi-sha256`, `ffi-hmac-sha256`) with signature `(int ...) -> i64 !ffi`, adding `xa-word-rt-arity12-p` for the 6 12-arg AEAD fallback wrappers.
   - Because all 8 are `!ffi`, `--caps none` and Tier-1 sandboxes continue to reject foreign pointer access fail-closed.
2. **Direct TC-Free C-ABI Leaf Emitter (`src/be/x64/xa_be_x64_leaf.aln` and `src/be/xa_be_leaf_a64.aln`, ~80 LOC per backend):**
   - Recognize an `(export-c "c_sym" fn ...)` whose AIR-L target `fn` is a direct forwarder from its `N` `(c-ptr, i64)` parameters in exact order to one of the 8 `rt_ffi_zc_*` builtins returning `i64`.
   - Emit the standard 3-symbol leaf layout (`c_sym` / `xa_lf_fast_<c_sym>` / `xa_lf_slow_<c_sym>`) with `.note.alien.leaf` metadata and `-g` DWARF CFI:
     - `c_sym`: 2 acquire loads (`rt_lib_init_state != 1` or `rt_lib_err_active != 0` or `rt_lib_init_errbuf[0] != 0` -> branch to `xa_lf_slow_<c_sym>`). This preserves lazy `alien_lib_init()` and `alien_last_error()` clearing equivalence at `~0.5 ns` cost.
     - `xa_lf_fast_<c_sym>` for 4-arg `sha256` and 6-arg `hmac_sha256`: frameless 1-instruction tail jump (`jmp rt_zc_sha256_raw` / `jmp rt_zc_hmac_sha256_raw` on x86-64; `b rt_zc_sha256_raw` / `b rt_zc_hmac_sha256_raw` on AArch64).
     - `xa_lf_fast_<c_sym>` for 12-arg AEAD exports:
       - **x86-64 (SysV, both `--lib-tc=gs` and `--lib-tc=r15`, plus Android x64):** `push rbp; mov rbp, rsp; sub rsp, 96` (16-byte aligned!), store `rdi..r9` to `[rsp+0..40]`, copy incoming stack args 6..11 `[rbp+16..56]` to `[rsp+48..88]` using scratch `rax`/`r10`, `mov rdi, rsp; call rt_zc_<alg>_ctx; mov rsp, rbp; pop rbp; ret`. Zero `%gs:`, zero `rdgsbase`/`wrgsbase`, zero `r15` clobber.
       - **AArch64 (Linux, Android, Apple Darwin/iOS):** `stp x29, x30, [sp, #-112]!; mov x29, sp` (16-byte aligned!), store `x0..x7` into `[sp+16..72]` (`4 x stp`), copy incoming stack args 8..11 `[sp+112..136]` into `[sp+80..104]` (`2 x ldp` + `2 x stp`; all 8-byte aligned on both Linux AAPCS64 and Apple arm64), `add x0, sp, #16; bl rt_zc_<alg>_ctx; ldp x29, x30, [sp], #112; ret`. Zero `x28`, zero `x18`, zero `TPIDR_EL0`.
     - `xa_lf_slow_<c_sym>`: unchanged general trampoline (executes once if host skipped `alien_lib_init()`, or after a prior error on another export, calling the exact same `rt_zc_*` kernel).

#### Target Coverage Summary (`--lib-tc=gs`, `--lib-tc=r15`, AArch64, Win64, Wasm32)

- **`x86-64-linux --lib --lib-tc=gs`:** Fast TC-free leaf emits zero `%gs:`, zero `rdgsbase`/`wrgsbase`, zero `arch_prctl`, zero `pthread_getspecific`, and zero `r15` writes. Both `gs` and `r15` libraries achieve identical `~2 ns` entry overhead!
- **`x86-64-linux --lib --lib-tc=r15` & `x86-64-linux-android --lib`:** Identical TC-free leaf machine code; `r15` is callee-saved and untouched by both the shim and every `no-tc` `rt_zc_*` + HW leaf routine (passes `tc-r15` zero-`%gs:`/zero-FSGSBASE audit).
- **`aarch64-linux --lib`, `aarch64-linux-android --lib`, `aarch64-apple-{darwin,ios,ios-sim} --lib`:** Fast TC-free leaf + `no-tc` `rt_zc_*` + cleaned AArch64 leaves (`str-x 31 28 224` removed) + `getauxval(AT_HWCAP)` / Apple mandatory baseline probe unlock full hardware AESE/AESMC/PMULL AES-GCM, NEON ChaCha20-Poly1305, and ARMv8 SHA-256 with zero `x28`, `x18`, or `TPIDR_EL0` accesses.
- **`x86-64-pc-windows-msvc --lib` (Win64):** Uses the general Win64 trampoline (`xa_lf_slow_*`) in Wave 1 because Win64 treats `xmm6..xmm15` as callee-saved whereas the x86-64 AES-NI/AVX leaves clobber all XMM/YMM/ZMM registers (the Win64 general trampoline already saves/restores `xmm6..xmm15` with SEH unwind metadata; a dedicated Win64 fast shim saving `xmm6..xmm15` is an easy Phase 2b follow-on if needed).
- **`wasm32 --lib`:** Uses the Wasm32 export trampoline + `rt_ffi_zc_*` with live linear-memory bounds validation (`rt_ffi_ptr_add_raw`) and zero copies between Wasm linear memory and the portable CT kernels.

#### Library Module (`lib/secret_mods/crypto_cabi.aln`)

- Opt-in module (`!ffi`) defining the 8 thin forwarding functions and `(export-c "alien_*" ...)` declarations (plus C header generation via `--emit-header` and `--lib-prefix` support for lifecycle symbols). Pure `--caps none` `lib/crypto*.aln` modules remain completely untouched and retain `--caps none --strict-types` isolation.

---

### 3.5 Constant-Time Verification (`tools/ir_verify/xa_irv_ct*.aln`) Without Exemptions

The goal is **zero unverified exemptions**: every new instruction executed on secret data must be statically verified by `alien-ir-verify --ct-check` (Level A AIR-L + Level B post-RA x86-64 MIR and AArch64 MIR) or `alien-ir-verify --ct-leaf` (machine-code ELF/.o byte audit).

1. **Direct Level A + Level B `--ct-check` over the new Alien-S `rt_zc_*` and raw crypto routines:**
   - **Add raw borrowed-buffer parameter kind `p` in `xct-parse-spec` (`tools/ir_verify/xa_irv_ct_air.aln:1510`) and Level B (`xa_irv_ct.aln`, `xa_irv_ct_a64.aln`):**
     - `p` initializes a raw `i64`/`ptr` parameter as a **public** pointer pointing into a fresh `"obj"` memory region whose **contents are secret** (`cs = t`, `ms = nil`), matching C borrowed secret buffers (`key`, `src`, `tag`, `aad`). Lengths and pointer values remain public, so any secret-dependent length/pointer/overlap branch fails closed immediately.
   - **Model `l.alloca` and `v.load`/`v.store` in Level A (`tools/ir_verify/xa_irv_ct_air.aln:2274-2295`):**
     - `l.alloca N` allocates a fresh private stack region `(site, ms=nil, cs=nil, kind="obj")` with exact 8-byte aligned field tracking (`xct-fld-init`, already implemented for structs). Storing public pointers/lengths/flags into `ctx[0..104]` keeps every `ctx` control slot provably public while secret scratch slots (`st`, `blk`, `ipad`, `opad`, `otk`, `tag`) carry exact secret taint.
     - `v.load` / `v.store` check that the base address is public and propagate region content taint (required by `rt_sha256_raw` and `rt_hmac_sha256_raw` vector IV copies).
     - Level B (`xa_irv_ct.aln` and `xa_irv_ct_a64.aln`) already models stack frames (`xcb-slot` / `xcb-set-slot`) and XMM/YMM/NEON vector moves; verify any remaining `store-rel` / `fence` MIR opcodes in Level B x86-64/AArch64 are explicitly modeled as public-address memory stores / no-op barriers.
   - **Add a runtime-routine AIR-L/MIR dump entry (`xa-dump-air-rt-mir-to` / `xa-dump-air-rt-a64-mir-to`)** so `alien-ir-verify --ct-check` runs Level A + Level B directly on:
     - `rt_zc_span_bad`, `rt_zc_overlaps`, `rt_zc_zero_bytes`, `rt_zc_aead_check_{seal,open}`
     - `rt_zc_aes{128,256}_gcm_{seal,open}_ctx`, `rt_zc_chacha20_poly1305_{seal,open}_ctx` (with `--ct-declassify` solely on the single returned open auth verdict, matching `bytes-aes128-gcm-open`)
     - `rt_zc_sha256_raw`, `rt_zc_hmac_sha256_raw`, `rt_sha256_raw`, `rt_hmac_sha256_raw`
     - `rt_w1d_aead_tag_eq` (with **zero** declassifications after switching to branchless `select`!), `rt_w1d_aes_gcm_sw_inner`, `rt_w1d_chacha20_xor_sw`, `rt_w1d_poly1305_aead`
     - Run at BOTH `-O1` and `-O2`, on BOTH `x86-64` and `aarch64`!
2. **Sound, non-exempt leaf summaries for already `--ct-leaf`-audited HW leaves:**
   - Add exact summaries in `xct-rt-kind` (`tools/ir_verify/xa_irv_ct_air.aln:847`) for the 6 hardware leaves (`rt_aead_hw_probe`, `rt_aead_aes128_gcm_hw`, `rt_aead_aes256_gcm_hw`, `rt_aead_chacha20_avx2`, `rt_aead_chacha20_avx512`, `rt_sha256_blocks_shani`) and the 8 `rt_ffi_zc_*` builtins:
     - Require `ctx` pointer and every `ctx` pointer/length/mode/flag word (`ctx[0..104]`) to be **public** (failing closed if any address or length is secret!).
     - Propagate secret content taint from input buffer regions (`key`, `nonce`, `aad`, `src`, `tag`) into output buffer regions (`dst`, `tag_out`, `st`).
     - Return public `1` (seal/hash) or a declassified `0/1` auth verdict (open, discharging the 1 verdict branch already enforced by `--ct-leaf` `max-verdicts = 1`).
3. **End-to-end `--ct-leaf` ELF64 `.o` audit on shipped `--lib` objects:**
   - `xcl-elf` (`tools/ir_verify/xa_irv_ct_leaf.aln:1372`) already parses `ET_REL` (`.o`) objects!
   - Wire `alien-ir-verify --ct-leaf` directly onto `-g` `--lib` objects built for `x86-64-linux --lib-tc=gs`, `x86-64-linux --lib-tc=r15`, and `aarch64-linux` (and verify the tiny `xa_lf_fast_*` shims themselves with `--ct-leaf` policy kind `0` public-args-only / `0` verdict branches, confirming zero secret branches, zero `%gs:`, zero `r15`/`x28` touches!).
   - Add negative CT regression tests (secret length passed to `rt_zc_sha256_raw` / `rt_zc_aes128_gcm_seal_ctx`, secret `dst` pointer, secret branch injected into `rt_w1d_aead_tag_eq`) confirming fail-closed rejection at both Level A and Level B!

---

## 4. Recommended Implementation Plan & Effort Estimate

- **Wave 1 (Runtime `no-tc` kernels + AArch64 `--lib` HW probe/leaf fix, ~1.5-2 days):**
  - Promote raw AEAD/SHA-256/HMAC routines to `(attrs noguard no-tc)` (`load-acq`/`store-rel` lazy HW flags, branchless `select` in `rt_w1d_aead_tag_eq`).
  - Fix AArch64 `--lib` hardware probing (`getauxval(AT_HWCAP)` on Linux/Android, mandatory baseline + `getenv` on Apple) and remove spurious `str-x 31 28 224` from AArch64 AEAD leaves; add x86-64 `--lib` `getenv("ALIEN_NO_HW_AEAD")`.
  - Add `src/air/rt/xa_air_rt_w1_data_zc_crypto.aln` (`rt_zc_*` + `rt_ffi_zc_*`), wire into `Makefile` + all 5 module lists + runtime shaker (`HELLO_WORLD_CRYPTO_SYMS=0`), regenerate templates (`make templates`), verify Stage-2 == Stage-3 fixed point.
- **Wave 2 (Compiler builtins + TC-free C-ABI leaf shims + `lib/secret_mods/crypto_cabi.aln`, ~1-1.5 days):**
  - Register the 8 `!ffi` builtins (`arity12` for AEAD, `4`/`6` for SHA-256/HMAC-SHA256) in lowering, word/type/cap/MIR-policy tables, and Wasm32 backend.
  - Add the 3-symbol TC-free leaf emitter for `rt_ffi_zc_*` forwarders in `src/be/x64/xa_be_x64_leaf.aln` (`--lib-tc=gs` and `--lib-tc=r15`) and `src/be/xa_be_leaf_a64.aln` (Linux/Android/Apple arm64) with `.note.alien.leaf` + `-g` DWARF CFI metadata.
  - Add `lib/secret_mods/crypto_cabi.aln` and docs updates (`docs/CRYPTOGRAPHY.md`, `docs/MULTI-TARGET.md`, `docs/api-reference.md`).
- **Wave 3 (Zero-exemption CT verification + C/AArch64/ASan test suite + benchmarks, ~1.5 days):**
  - Add `p` raw-buffer spec, `l.alloca` + `v.load`/`v.store` modeling, and non-exempt leaf summaries to `tools/ir_verify/xa_irv_ct*.aln` + runtime MIR dump support; verify all `rt_zc_*` + SW fallbacks at `-O1`/`-O2` on x86-64 and AArch64 plus `--ct-leaf` on `.o` libraries (`gs`, `r15`, `aarch64`) + negative CT tests.
  - Add `tests/crypto/cabi_zero_copy_test.aln` (linked C harness under ASan/UBSan + `qemu-aarch64` + `--lib-tc=gs` & `--lib-tc=r15` coexistence + 8-thread concurrent stress + OpenSSL 3.5.9 differential parity across 0..64 KiB + NULL/negative/overflow/bad-tag/partial-overlap/in-place/auth-fail-wipe/pre-init/post-error tests), wired into `make verify-crypto` and `tools/xa_run_tests.aln`.
  - Re-run the paired 48-point C benchmark vs OpenSSL 3.5.9 (`bench/crypto/`) and complete 3-LLM adversarial audit (`independent reviewer` + `Codex` + `independent reviewer`).
- **Total Estimated Effort:** **4 to 5 engineering days** (~700-950 net LOC across runtime, compiler, CT verifier, `lib/secret_mods/crypto_cabi.aln`, and tests, excluding regenerated templates/assembled compiler), with zero AIR opcode bloat and a proven **1.10x to 2.11x** C-ABI speedup that flips Alien from **25/48** to **48/48 (100% `#1`)** against OpenSSL 3.5.9 EVP.
