/*
 * lib/crypto_cabi.h -- Zero-copy C99/C++ ABI for Alien `--lib` crypto static libraries
 *
 * Companion header for `lib/crypto_cabi.aln`.
 *
 * Build a static library:
 *   alien -O2 --lib --strict-types --strict-c-abi --file lib/crypto_cabi.aln \
 *         --out-obj alien_crypto.o
 *   ar rcs libalien_crypto.a alien_crypto.o
 *
 * Execution model:
 * - On x86-64 SysV (Linux/Android, both `--lib-tc=gs` and `--lib-tc=r15`) and AArch64
 *   (Linux, Android, Apple macOS/iOS), calls after `alien_lib_init()` execute a
 *   thread-context-free fast path with zero copying, zero heap allocation, zero locks,
 *   and zero `%gs:` / `r15` / `x28` / `TPIDR_EL0` accesses.
 * - On Windows x64 (`x86-64-pc-windows-msvc`) and Wasm32 (`wasm32`), calls execute
 *   through the general export trampoline. Wasm32 additionally enforces live linear-memory
 *   bounds on every `(ptr, len)` / `(ptr, cap)` / context struct span within `[4096, memory.size * 65536]`
 *   (rejecting the reserved first 4 KiB page `[1, 4096)` as well as any span extending
 *   past live linear memory), returning `-1` without trapping.
 * - Calling any entry point before `alien_lib_init()` (or while `alien_last_error()`
 *   is active) routes automatically through the slow path to perform lazy initialization
 *   or error clearing, then future calls run on the TC-free fast path. `alien_lib_init()`
 *   pre-warms linked hardware capability probes before publishing ready state so no
 *   subsequent fast-path call invokes `getenv` or `getauxval`.
 * - All entry points are thread-safe once initialized (or concurrently during lazy
 *   initialization). An initialized `alien_aes*_ctx_t` is strictly read-only during
 *   `encrypt_block`, `hp_mask`, `seal`, and `open`, so any number of threads may reuse
 *   one initialized context concurrently with zero synchronization (synchronize externally
 *   before calling `init` or `wipe`).
 *
 * Return codes (signed int64_t):
 * - >= 0 : success (`0` for `*_init`/`*_wipe`, `16` for ECB block, `5` for HP mask,
 *          `64` for ChaCha20 block, `src_len` for AEAD seal/open and ChaCha20 XOR,
 *          `32` for SHA-256 / HMAC-SHA256 / HKDF-Extract, `out_len` for HKDF-Expand /
 *          HKDF-Expand-Label and truncated HMAC-SHA256).
 * - -1   : ALIEN_CRYPTO_ERR_ARG -- invalid argument: negative length, length > limit,
 *          NULL pointer for a required or non-empty buffer, unaligned (< 8 B) or
 *          uninitialized/wrong-alg/wiped/stale-flags context, invalid key/nonce/tag/label
 *          length, insufficient output capacity, 64-bit unsigned pointer wraparound,
 *          AArch64 TBI 56-bit virtual-address wraparound after masking bits [63:56], or
 *          forbidden buffer overlap. Zero bytes are written to output buffers on -1.
 * - -2   : ALIEN_CRYPTO_ERR_AUTH -- constant-time authentication tag verification failed
 *          on `open`. Standard `*_open` entry points guarantee `dst[0..src_len)` is wiped
 *          to zero via release stores + memory fence before returning; `*_open_noclobb`
 *          variants verify the tag before writing `dst`, leaving `dst` untouched on `-2`.
 * - -3   : ALIEN_CRYPTO_ERR_RUNTIME -- library runtime/trampoline error on native `--lib`
 *          targets (for example, failed lazy initialization or a native call after
 *          `alien_lib_shutdown()`). Call `alien_last_error()` for details. On Wasm32,
 *          `alien_lib_shutdown()` is a no-op (valid calls continue to succeed after it),
 *          and builds compiled with `--wasm-no-eh` trap on runtime exceptions instead of
 *          returning `-3` (normal Wasm32 EH builds return `-3` on caught runtime errors).
 * - Sandbox: invoking the underlying boxed Alien `!ffi` builtins (`ffi-*`) from inside a
 *          Tier-1 sandbox raises a capability violation (`rt_sb_cap_err`).
 *
 * Buffer aliasing rules:
 * - AEAD (one-shot and `*_gcm_ctx_*`): exact in-place (`dst == src`) and contiguous
 *   `ct || tag` (`dst = buf, dst_cap = N + 16, tag_out = buf + N`) are supported. Partial
 *   overlap of `dst` with `src`, or any overlap of `dst`/`tag_out` with `ctx`/`key`/
 *   `nonce`/`aad`/`tag` (or of `dst` with `tag_out`) returns `-1` with zero writes.
 * - ECB (`*_ecb_ctx_*`): exact in-place (`out == in`) is supported; partial overlap of
 *   `out` with `in` or any overlap of `out` with `ctx` returns `-1`. `init` requires
 *   `ctx` disjoint from `key`.
 * - SHA-256 & HMAC-SHA256: exact in-place (`out == msg`) is supported; partial overlap
 *   of `out` with `msg`, or any overlap of HMAC `out` with `key`, returns `-1`.
 * - HKDF-SHA256: `out`/`prk_out` must be disjoint from all input buffers (`salt`, `ikm`,
 *   `prk`, `info`, `secret`, `label`, `ctx`).
 */

#ifndef ALIEN_CRYPTO_CABI_H
#define ALIEN_CRYPTO_CABI_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Status and error codes returned by all `alien_*` zero-copy crypto entry points. */
#define ALIEN_CRYPTO_ERR_ARG     ((int64_t)-1)
#define ALIEN_CRYPTO_ERR_AUTH    ((int64_t)-2)
#define ALIEN_CRYPTO_ERR_RUNTIME ((int64_t)-3)

/* Fixed algorithm lengths and maximum supported buffer lengths. */
#define ALIEN_CRYPTO_MAX_BUF          ((int64_t)1073741824LL)
#define ALIEN_CRYPTO_AES128_KEY_LEN   ((int64_t)16)
#define ALIEN_CRYPTO_AES256_KEY_LEN   ((int64_t)32)
#define ALIEN_CRYPTO_AES_BLOCK_LEN    ((int64_t)16)
#define ALIEN_CRYPTO_CHACHA_KEY_LEN   ((int64_t)32)
#define ALIEN_CRYPTO_CHACHA_BLOCK_LEN ((int64_t)64)
#define ALIEN_CRYPTO_HP_SAMPLE_LEN    ((int64_t)16)
#define ALIEN_CRYPTO_HP_MASK_LEN      ((int64_t)5)
#define ALIEN_CRYPTO_NONCE_LEN        ((int64_t)12)
#define ALIEN_CRYPTO_TAG_LEN          ((int64_t)16)
#define ALIEN_CRYPTO_SHA256_LEN       ((int64_t)32)
#define ALIEN_CRYPTO_HKDF_MAX_OUT     ((int64_t)8160)
#define ALIEN_CRYPTO_HKDF_MIN_LABEL   ((int64_t)1)
#define ALIEN_CRYPTO_HKDF_MAX_LABEL   ((int64_t)249)
#define ALIEN_CRYPTO_HKDF_MAX_CTX     ((int64_t)255)

/* Caller-owned pre-expanded key-schedule context sizes and alignments. */
#define ALIEN_AES128_ECB_CTX_SIZE     256
#define ALIEN_AES128_ECB_CTX_ALIGN    16
#define ALIEN_AES256_ECB_CTX_SIZE     320
#define ALIEN_AES256_ECB_CTX_ALIGN    16
#define ALIEN_AES128_GCM_CTX_SIZE     2048
#define ALIEN_AES256_GCM_CTX_SIZE     2048
#define ALIEN_AES_GCM_CTX_ALIGN       64

#if defined(__cplusplus) && __cplusplus >= 201103L
#define ALIEN_CRYPTO_ALIGNAS(n) alignas(n)
#elif defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
#define ALIEN_CRYPTO_ALIGNAS(n) _Alignas(n)
#elif defined(__GNUC__) || defined(__clang__)
#define ALIEN_CRYPTO_ALIGNAS(n) __attribute__((aligned(n)))
#elif defined(_MSC_VER)
#define ALIEN_CRYPTO_ALIGNAS(n) __declspec(align(n))
#else
#define ALIEN_CRYPTO_ALIGNAS(n)
#endif

/*
 * Opaque caller-owned pre-expanded AES key-schedule context structs.
 * Allocate on the stack, statically, or on the heap; initialize with `*_init`, reuse
 * read-only across any number of calls and threads, and zeroize with `*_wipe` when done.
 * Uninitialized, wrong-algorithm, wiped, or stale-hw-flags contexts fail closed with `-1`.
 * `*_wipe` requires an 8-byte-aligned full-size context buffer, is idempotent, and erases all bytes.
 */
typedef struct alien_aes128_ecb_ctx {
  ALIEN_CRYPTO_ALIGNAS(ALIEN_AES128_ECB_CTX_ALIGN) uint8_t opaque[ALIEN_AES128_ECB_CTX_SIZE];
} alien_aes128_ecb_ctx_t;

typedef struct alien_aes256_ecb_ctx {
  ALIEN_CRYPTO_ALIGNAS(ALIEN_AES256_ECB_CTX_ALIGN) uint8_t opaque[ALIEN_AES256_ECB_CTX_SIZE];
} alien_aes256_ecb_ctx_t;

typedef struct alien_aes128_gcm_ctx {
  ALIEN_CRYPTO_ALIGNAS(ALIEN_AES_GCM_CTX_ALIGN) uint8_t opaque[ALIEN_AES128_GCM_CTX_SIZE];
} alien_aes128_gcm_ctx_t;

typedef struct alien_aes256_gcm_ctx {
  ALIEN_CRYPTO_ALIGNAS(ALIEN_AES_GCM_CTX_ALIGN) uint8_t opaque[ALIEN_AES256_GCM_CTX_SIZE];
} alien_aes256_gcm_ctx_t;

/*
 * Standard Alien `--lib` lifecycle exports (unprefixed defaults).
 * When including a `--emit-header` generated header in the same translation unit:
 * - Include the `--emit-header` generated header BEFORE `lib/crypto_cabi.h` (required
 *   order): defining `ALIEN_FFI_EXPORTS_H` first suppresses duplicate lifecycle and
 *   `void *`-typed export prototypes here while still exposing all `ALIEN_CRYPTO_*`
 *   constants. Including `lib/crypto_cabi.h` before the generated header will trigger
 *   conflicting `uint8_t *` vs `void *` prototypes unless `ALIEN_CRYPTO_NO_EXPORT_DECLS`
 *   and `ALIEN_CRYPTO_NO_LIFECYCLE_DECLS` are defined first.
 * - For a `--lib-prefix <pfx>` generated header, define both
 *   `ALIEN_CRYPTO_NO_LIFECYCLE_DECLS` and `ALIEN_CRYPTO_NO_EXPORT_DECLS` before
 *   including this header alongside the generated header (or include this header alone
 *   with `ALIEN_CRYPTO_NO_LIFECYCLE_DECLS` for typed `uint8_t *` crypto prototypes).
 */
#if !defined(ALIEN_CRYPTO_NO_LIFECYCLE_DECLS) && !defined(ALIEN_FFI_EXPORTS_H)
uint32_t alien_abi_version(void);
int32_t alien_lib_init(void);
int32_t alien_lib_thread_detach(void);
int32_t alien_lib_shutdown(void);
const char *alien_last_error(void);
#endif

#if !defined(ALIEN_CRYPTO_NO_EXPORT_DECLS) && !defined(ALIEN_FFI_EXPORTS_H)

/* --------------------------------------------------------------------------
 * One-shot AEAD, SHA-256, and HMAC-SHA256 entry points
 * -------------------------------------------------------------------------- */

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

int64_t alien_aes256_gcm_seal(
    const uint8_t *key, int64_t key_len,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    uint8_t *dst, int64_t dst_cap,
    uint8_t *tag_out, int64_t tag_len);

int64_t alien_aes256_gcm_open(
    const uint8_t *key, int64_t key_len,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    const uint8_t *tag, int64_t tag_len,
    uint8_t *dst, int64_t dst_cap);

int64_t alien_chacha20_poly1305_seal(
    const uint8_t *key, int64_t key_len,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    uint8_t *dst, int64_t dst_cap,
    uint8_t *tag_out, int64_t tag_len);

int64_t alien_chacha20_poly1305_open(
    const uint8_t *key, int64_t key_len,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    const uint8_t *tag, int64_t tag_len,
    uint8_t *dst, int64_t dst_cap);

int64_t alien_sha256(
    const uint8_t *msg, int64_t msg_len,
    uint8_t *out, int64_t out_cap);

int64_t alien_hmac_sha256(
    const uint8_t *key, int64_t key_len,
    const uint8_t *msg, int64_t msg_len,
    uint8_t *out, int64_t out_cap);

/*
 * Truncated RFC 2104 HMAC-SHA256 (`1 <= out_len <= 32`).
 * Computes the full 32-byte MAC into a stack buffer, copies `out_len` bytes to `out`,
 * and wipes the stack buffer with release stores + fence. Returns `out_len` or `-1`.
 */
int64_t alien_hmac_sha256_trunc(
    const uint8_t *key, int64_t key_len,
    const uint8_t *msg, int64_t msg_len,
    uint8_t *out, int64_t out_len);

/*
 * One-shot AES-128-ECB / AES-256-ECB single 16-byte block (`key_len == 16/32`, `in_len == 16`, `out_cap >= 16`).
 * Allows exact `out16 == in16`; rejects `out16` overlap with `key` or partial overlap with `in16`. Returns 16 or -1.
 */
int64_t alien_aes128_ecb_block(
    const uint8_t *key, int64_t key_len,
    const uint8_t *in16, int64_t in_len,
    uint8_t *out16, int64_t out_cap);

int64_t alien_aes256_ecb_block(
    const uint8_t *key, int64_t key_len,
    const uint8_t *in16, int64_t in_len,
    uint8_t *out16, int64_t out_cap);

/*
 * Verify-first non-clobbering one-shot AEAD open variants.
 * Authenticate `(aad, src)` and compare `tag` in constant time BEFORE writing `dst`.
 * On authentication failure, return `ALIEN_CRYPTO_ERR_AUTH` (`-2`) with `dst` 100% unmodified
 * (safe for both disjoint and in-place `dst == src` buffers).
 */
int64_t alien_aes128_gcm_open_noclobb(
    const uint8_t *key, int64_t key_len,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    const uint8_t *tag, int64_t tag_len,
    uint8_t *dst, int64_t dst_cap);

int64_t alien_aes256_gcm_open_noclobb(
    const uint8_t *key, int64_t key_len,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    const uint8_t *tag, int64_t tag_len,
    uint8_t *dst, int64_t dst_cap);

int64_t alien_chacha20_poly1305_open_noclobb(
    const uint8_t *key, int64_t key_len,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    const uint8_t *tag, int64_t tag_len,
    uint8_t *dst, int64_t dst_cap);

/*
 * RFC 8439 ChaCha20 single 64-byte keystream block.
 * Requires `key_len == 32`, `nonce_len == 12`, `0 <= counter <= 0xFFFFFFFF`, `out != NULL`, `out_cap >= 64`.
 * `out[0..64)` must not overlap `key[0..32)` or `nonce[0..12)`.
 * Writes 64 keystream bytes to `out` and returns `64`, or `ALIEN_CRYPTO_ERR_ARG` (`-1`).
 */
int64_t alien_chacha20_block(
    const uint8_t *key, int64_t key_len,
    int64_t counter,
    const uint8_t *nonce, int64_t nonce_len,
    uint8_t *out, int64_t out_cap);

/*
 * RFC 9001 Section 5.4.4 QUIC ChaCha20 header-protection mask.
 * Requires `key_len == 32`, `sample_len == 16`, `mask_out != NULL`, `mask_cap >= 5`.
 * `mask_out[0..5)` must not overlap `key[0..32)` or `sample[0..16)`.
 * Writes 5 mask bytes to `mask_out` and returns `5`, or `ALIEN_CRYPTO_ERR_ARG` (`-1`).
 */
int64_t alien_chacha20_hp_mask(
    const uint8_t *key, int64_t key_len,
    const uint8_t *sample, int64_t sample_len,
    uint8_t *mask_out, int64_t mask_cap);

/*
 * RFC 8439 ChaCha20 stream XOR encryption / decryption.
 * Requires `key_len == 32`, `nonce_len == 12`, `0 <= counter <= 0xFFFFFFFF`, `dst_cap >= src_len`,
 * and `counter + ceil(src_len / 64) <= 2^32`. Allows exact `dst == src` in-place operation and
 * aliasing among read-only inputs (`key`, `nonce`, `src`); rejects partial `dst`/`src` overlap
 * and any overlap of `dst[0..src_len)` with `key` or `nonce`.
 * Returns `src_len` on success, or `ALIEN_CRYPTO_ERR_ARG` (`-1`).
 */
int64_t alien_chacha20_xor(
    const uint8_t *key, int64_t key_len,
    int64_t counter,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *src, int64_t src_len,
    uint8_t *dst, int64_t dst_cap);

/* --------------------------------------------------------------------------
 * Pre-expanded reusable AES-128 & AES-256 ECB contexts (QUIC HP & single block)
 * -------------------------------------------------------------------------- */

int64_t alien_aes128_ecb_ctx_init(
    alien_aes128_ecb_ctx_t *ctx,
    const uint8_t *key, int64_t key_len);

int64_t alien_aes128_ecb_ctx_encrypt_block(
    const alien_aes128_ecb_ctx_t *ctx,
    const uint8_t *in16, int64_t in_len,
    uint8_t *out16, int64_t out_cap);

int64_t alien_aes128_ecb_ctx_hp_mask(
    const alien_aes128_ecb_ctx_t *ctx,
    const uint8_t *sample16, int64_t sample_len,
    uint8_t *mask5, int64_t mask_cap);

/* `*_wipe` requires a non-NULL, 8-byte aligned pointer to full-size context storage
 * (256 B / 320 B / 2048 B), zeroes it via release stores + fence, and is idempotent
 * (calling wipe on an already-wiped or zeroed valid storage buffer returns 0). */
int64_t alien_aes128_ecb_ctx_wipe(alien_aes128_ecb_ctx_t *ctx);

int64_t alien_aes256_ecb_ctx_init(
    alien_aes256_ecb_ctx_t *ctx,
    const uint8_t *key, int64_t key_len);

int64_t alien_aes256_ecb_ctx_encrypt_block(
    const alien_aes256_ecb_ctx_t *ctx,
    const uint8_t *in16, int64_t in_len,
    uint8_t *out16, int64_t out_cap);

int64_t alien_aes256_ecb_ctx_hp_mask(
    const alien_aes256_ecb_ctx_t *ctx,
    const uint8_t *sample16, int64_t sample_len,
    uint8_t *mask5, int64_t mask_cap);

int64_t alien_aes256_ecb_ctx_wipe(alien_aes256_ecb_ctx_t *ctx);

/* --------------------------------------------------------------------------
 * Pre-expanded reusable AES-128 & AES-256 GCM AEAD contexts (zero per-record expansion)
 * -------------------------------------------------------------------------- */

int64_t alien_aes128_gcm_ctx_init(
    alien_aes128_gcm_ctx_t *ctx,
    const uint8_t *key, int64_t key_len);

int64_t alien_aes128_gcm_ctx_seal(
    const alien_aes128_gcm_ctx_t *ctx,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    uint8_t *dst, int64_t dst_cap,
    uint8_t *tag_out, int64_t tag_cap);

int64_t alien_aes128_gcm_ctx_open(
    const alien_aes128_gcm_ctx_t *ctx,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    const uint8_t *tag, int64_t tag_len,
    uint8_t *dst, int64_t dst_cap);

/* Verify-first non-clobbering open on pre-expanded AES-128-GCM ctx (`dst` unmodified on `-2`). */
int64_t alien_aes128_gcm_ctx_open_noclobb(
    const alien_aes128_gcm_ctx_t *ctx,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    const uint8_t *tag, int64_t tag_len,
    uint8_t *dst, int64_t dst_cap);

int64_t alien_aes128_gcm_ctx_wipe(alien_aes128_gcm_ctx_t *ctx);

int64_t alien_aes256_gcm_ctx_init(
    alien_aes256_gcm_ctx_t *ctx,
    const uint8_t *key, int64_t key_len);

int64_t alien_aes256_gcm_ctx_seal(
    const alien_aes256_gcm_ctx_t *ctx,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    uint8_t *dst, int64_t dst_cap,
    uint8_t *tag_out, int64_t tag_cap);

int64_t alien_aes256_gcm_ctx_open(
    const alien_aes256_gcm_ctx_t *ctx,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    const uint8_t *tag, int64_t tag_len,
    uint8_t *dst, int64_t dst_cap);

/* Verify-first non-clobbering open on pre-expanded AES-256-GCM ctx (`dst` unmodified on `-2`). */
int64_t alien_aes256_gcm_ctx_open_noclobb(
    const alien_aes256_gcm_ctx_t *ctx,
    const uint8_t *nonce, int64_t nonce_len,
    const uint8_t *aad, int64_t aad_len,
    const uint8_t *src, int64_t src_len,
    const uint8_t *tag, int64_t tag_len,
    uint8_t *dst, int64_t dst_cap);

int64_t alien_aes256_gcm_ctx_wipe(alien_aes256_gcm_ctx_t *ctx);

/* --------------------------------------------------------------------------
 * Zero-copy stack-only HKDF-SHA256 & TLS 1.3 / QUIC HKDF-Expand-Label
 * Output buffer must not overlap any input buffer.
 * -------------------------------------------------------------------------- */

/* RFC 5869 Section 2.2: NULL or 0-length salt uses 32 zero bytes; writes 32 B and returns 32, or -1. */
int64_t alien_hkdf_sha256_extract(
    const uint8_t *salt, int64_t salt_len,
    const uint8_t *ikm, int64_t ikm_len,
    uint8_t *prk_out, int64_t prk_cap);

/* RFC 5869 Section 2.3: prk_len >= 32, 0 <= out_len <= 8160; returns out_len, or -1. */
int64_t alien_hkdf_sha256_expand(
    const uint8_t *prk, int64_t prk_len,
    const uint8_t *info, int64_t info_len,
    uint8_t *out, int64_t out_len);

/* RFC 8446 Section 7.1: secret_len >= 32, 1 <= label_len <= 249, 0 <= ctx_len <= 255, 0 <= out_len <= 8160; returns out_len, or -1. */
int64_t alien_hkdf_sha256_expand_label(
    const uint8_t *secret, int64_t secret_len,
    const uint8_t *label, int64_t label_len,
    const uint8_t *ctx, int64_t ctx_len,
    uint8_t *out, int64_t out_len);
#endif /* !ALIEN_CRYPTO_NO_EXPORT_DECLS && !ALIEN_FFI_EXPORTS_H */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_CRYPTO_CABI_H */
