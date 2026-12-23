/* ext/ml/rt_ptx_codec.h -- Packed-PTX decoder and transparent cuModuleLoadDataEx interception for alien-ml-rt.
 *
 * `make ml-runtime` runs tools/scripts/pack-ptx.aln, which replaces every large embedded PTX string literal of
 * the ext/ml headers with a packed blob in a generated overlay (ext/ml/build/ptx_z/), and compiles the overlay with
 * `-include ext/ml/rt_ptx_codec.h`. The sources on disk stay unchanged. A packed blob is
 *
 *   magic "\177APTXZ1\n" (8 bytes) | orig_len u32 LE | crc32 u32 LE (zlib CRC-32 of the PTX) | comp_len u32 LE |
 *   comp_len bytes of an LZMA-Alone stream (13-byte header, end marker allowed)
 *
 * The packer stores every blob in one pool (rt_ptxz_pool, with an {offset, length} index) and turns each packed
 * PTX name into a pointer into that pool; a blob's first byte is non-zero, so `PTX[0] != '\0'` presence checks
 * behave as before. Every module load goes through the driver's cuModuleLoadDataEx, which the runtime resolves
 * with dlsym: the `dlsym` macro below hands out a shim for that one symbol. The shim passes every image that is not
 * a registered pool blob (cubins, user or runtime-generated PTX) straight through without reading it; for a
 * registered blob it decodes only that module into a heap buffer, checks the exact length and CRC-32,
 * calls the real loader, and frees the buffer immediately, so only modules a GPU actually loads are ever
 * expanded and none stays resident. Decoding is bounded by the header lengths and fails closed (the shim returns
 * CUDA_ERROR_INVALID_IMAGE, or CUDA_ERROR_OUT_OF_MEMORY) on any truncated, oversized or corrupted stream.
 *
 * Strict C11, no dependencies beyond libc, libdl and pthreads; every function is static inline so translation
 * units that never call them stay warning-free under -Wall -Wextra -Werror.
 */
#ifndef ALIEN_ML_RT_PTX_CODEC_H
#define ALIEN_ML_RT_PTX_CODEC_H

/* rt_common.h defines _GNU_SOURCE before its system headers; this header is force-included first, so it must
 * select the same feature set before including anything. */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <dlfcn.h>
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define RT_PTXZ_MAGIC "\177APTXZ1\n"
#define RT_PTXZ_HDR_BYTES 20u
#define RT_PTXZ_MAX_ORIG (64u * 1024u * 1024u)
#define RT_PTXZ_MAX_COMP (64u * 1024u * 1024u)

enum {
    RT_PTXZ_OK = 0,
    RT_PTXZ_EFORMAT = -1,  /* bad magic, header, props or lengths */
    RT_PTXZ_ECORRUPT = -2, /* truncated or invalid LZMA stream, or wrong decoded length */
    RT_PTXZ_ENOMEM = -3,
    RT_PTXZ_ECRC = -4      /* decoded bytes do not match the recorded CRC-32 */
};

/* CUresult values the shim returns on its own failures (kept numeric: this header precedes the CUDA typedefs). */
#define RT_PTXZ_CUDA_ERROR_INVALID_VALUE 1
#define RT_PTXZ_CUDA_ERROR_OUT_OF_MEMORY 2
#define RT_PTXZ_CUDA_ERROR_INVALID_IMAGE 200

/* Freestanding Typed Alien-S leaves (ext/ml/rt_ptx_codec_leaves.aln +
 * ext/ml/kernels/rt_w10b_path_cluster_leaves_a.aln). */
#ifndef ALIEN_ML_HAVE_W10B_PATH_CLUSTER_LEAVES
#error "ext/ml/rt_ptx_codec.h requires -DALIEN_ML_HAVE_W10B_PATH_CLUSTER_LEAVES + rt_w10b_path_cluster_leaves_a.o"
#endif

typedef struct { int64_t total, orig, crc, comp, scratch_bytes; } W10bPtxzPlan;
_Static_assert(sizeof(W10bPtxzPlan) == 40 && offsetof(W10bPtxzPlan, total) == 0 && offsetof(W10bPtxzPlan, orig) == 8 &&
                   offsetof(W10bPtxzPlan, crc) == 16 && offsetof(W10bPtxzPlan, comp) == 24 &&
                   offsetof(W10bPtxzPlan, scratch_bytes) == 32 && sizeof(uintptr_t) == 8 && sizeof(size_t) == 8,
               "W10bPtxzPlan layout");

extern int64_t ptxz_as_crc32(const unsigned char *data, int64_t data_len, unsigned char *tab, int64_t tab_len);
extern int64_t ptxz_lz_decode(const unsigned char *src, int64_t src_len, unsigned char *out, int64_t out_len,
                              unsigned char *probs, int64_t probs_len);
extern int64_t w10b_ptxz_plan_hdr(const uint8_t *blob, int64_t blen, int64_t avail, int64_t check_lz, uint8_t *out,
                                  int64_t olen);
extern int64_t w10b_ptxz_pool_lookup(int64_t img_addr, int64_t pool_base, int64_t pool_size, const uint8_t *index_bytes,
                                     int64_t index_bytes_len, int64_t index_count);
extern int64_t w10b_ptxz_slot_op(const uint8_t *name, int64_t nlen, uint8_t *keys, int64_t klen, uint8_t *vals,
                                 int64_t vlen, int64_t cap, int64_t key, int64_t val, int64_t add);
extern int64_t w10b_ptxz_map_rc(int64_t decode_rc, int64_t got_crc, int64_t want_crc, int64_t to_cuda);

static inline uint32_t rt_ptxz_rd32(const unsigned char *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

/* Total byte length (header + payload) a packed blob declares, or 0 when its header is invalid. */
static inline size_t rt_ptxz_blob_size(const void *blob) {
    if (!blob) return 0;
    W10bPtxzPlan pl;
    return w10b_ptxz_plan_hdr((const uint8_t *)blob, (int64_t)RT_PTXZ_HDR_BYTES, 0, 0, (uint8_t *)&pl,
                              (int64_t)sizeof(pl)) == 0
               ? (size_t)pl.total
               : 0u;
}

/* Decodes the packed blob blob[0, avail) into a fresh NUL-terminated heap buffer (*out, *out_len excludes the NUL)
 * after checking the header against avail, the exact decoded length and the CRC-32. The caller frees *out.
 * ptxz_lz_decode enforces strict fail-closed termination (rc.code == 0 and rc.pos == n on all streams; no trailing
 * bytes or superfluous EOS markers on known-size headers), and ptxz_as_crc32 uses a reentrant 1 KiB stack table. */
static inline int rt_ptxz_decode(const void *blob, size_t avail, char **out, size_t *out_len) {
    if (out) *out = NULL;
    if (out_len) *out_len = 0;
    if (!blob || !out || !out_len || avail < RT_PTXZ_HDR_BYTES || avail > (size_t)INT64_MAX) return RT_PTXZ_EFORMAT;
    W10bPtxzPlan pl;
    if (w10b_ptxz_plan_hdr((const uint8_t *)blob, (int64_t)avail, (int64_t)avail, 1, (uint8_t *)&pl,
                           (int64_t)sizeof(pl)) != 0)
        return RT_PTXZ_EFORMAT;
    unsigned char *buf = (unsigned char *)malloc((size_t)pl.orig + 1u);
    unsigned char *scratch = buf ? (unsigned char *)malloc((size_t)pl.scratch_bytes) : NULL;
    if (!buf || !scratch) {
        free(scratch);
        free(buf);
        return RT_PTXZ_ENOMEM;
    }
    int rc = (int)ptxz_lz_decode((const unsigned char *)blob + RT_PTXZ_HDR_BYTES, pl.comp, buf, pl.orig, scratch,
                                 pl.scratch_bytes);
    free(scratch);
    uint32_t tab[256];
    uint32_t got_crc = rc == RT_PTXZ_OK ? (uint32_t)ptxz_as_crc32(buf, pl.orig, (unsigned char *)tab, sizeof(tab)) : 0u;
    rc = (int)w10b_ptxz_map_rc(rc, (int64_t)got_crc, pl.crc, 0);
    if (rc != RT_PTXZ_OK) {
        free(buf);
        return rc;
    }
    buf[pl.orig] = 0;
    *out = (char *)buf;
    *out_len = (size_t)pl.orig;
    return RT_PTXZ_OK;
}

/* ---------------------------------------------------------------------------------------------------------------
 * cuModuleLoadDataEx interception
 * ------------------------------------------------------------------------------------------------------------- */

/* Exact C prototype of CUresult (*)(CUmodule *, const void *, unsigned int, CUjit_option *, void **)
 * matching rt_device_abi.h (CUmodule = struct CUmod_st *, CUjit_option = int) for strict -fsanitize=function. */
struct CUmod_st;
typedef int (*rt_ptxz_load_fn)(struct CUmod_st **, const void *, unsigned int, int *, void **);

/* ---------------------------------------------------------------------------------------------------------------
 * Blob registry: the shim only ever decodes pointers to packer-emitted blobs, with their exact compile-time length.
 * Any other image (user or runtime-generated PTX, cubins) passes through without a single byte being read, so a
 * caller-supplied buffer that happens to start with the magic can never drive an out-of-bounds read.
 * ------------------------------------------------------------------------------------------------------------- */
#if defined(RT_PTXZ_HAVE_POOL)
/* The packed build defines these once in the runtime translation unit (generated rt_ptxz_pool.h): every blob lives
 * in rt_ptxz_pool, and rt_ptxz_index lists each blob's {offset, length} in ascending offset order. */
extern const unsigned char rt_ptxz_pool[];
extern const size_t rt_ptxz_pool_size;
extern const uint32_t rt_ptxz_index[][2];
extern const size_t rt_ptxz_index_count;

/* Exact byte length of the packer-emitted blob starting at img, or 0 when img is not one. */
static inline size_t rt_ptxz_registry_len(const void *img) {
    return (size_t)w10b_ptxz_pool_lookup((int64_t)(uintptr_t)img, (int64_t)(uintptr_t)rt_ptxz_pool,
                                         (int64_t)rt_ptxz_pool_size, (const uint8_t *)rt_ptxz_index,
                                         (int64_t)(rt_ptxz_index_count * sizeof(rt_ptxz_index[0])),
                                         (int64_t)rt_ptxz_index_count);
}
#elif defined(RT_PTXZ_TEST_REGISTRY)
#define RT_PTXZ_TEST_SLOTS 64

/* Unit-test registry (ext/ml/test_rt_ptx_codec.c): adds (img, len) when add is set; returns the registered length of
 * img, or 0. */
static inline size_t rt_ptxz_test_registry(const void *img, size_t len, int add) {
    static uint64_t ptrs[RT_PTXZ_TEST_SLOTS], lens[RT_PTXZ_TEST_SLOTS];
    static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
    uint8_t z = 0;
    pthread_mutex_lock(&mu);
    int64_t out = w10b_ptxz_slot_op(&z, 0, (uint8_t *)ptrs, (int64_t)sizeof(ptrs), (uint8_t *)lens,
                                    (int64_t)sizeof(lens), RT_PTXZ_TEST_SLOTS, (int64_t)(uintptr_t)img, (int64_t)len,
                                    add ? 1 : 0);
    pthread_mutex_unlock(&mu);
    return out > 0 ? (size_t)out : 0u;
}

static inline void rt_ptxz_test_register(const void *img, size_t len) {
    (void)rt_ptxz_test_registry(img, len, 1);
}

static inline size_t rt_ptxz_registry_len(const void *img) {
    return rt_ptxz_test_registry(img, 0, 0);
}
#else
/* Without a registry nothing is packed: every image passes through. */
static inline size_t rt_ptxz_registry_len(const void *img) {
    (void)img;
    return 0;
}
#endif

/* Loads img through real: images outside the blob registry pass straight through untouched; registered blobs are
 * decoded with their exact registered length, loaded, and freed. */
static inline int rt_ptxz_load_with(rt_ptxz_load_fn real, struct CUmod_st **mod, const void *img,
                                    unsigned int nopt, int *opts, void **vals) {
    if (!real) return RT_PTXZ_CUDA_ERROR_INVALID_VALUE;
    size_t avail = img ? rt_ptxz_registry_len(img) : 0u;
    if (avail == 0) return real(mod, img, nopt, opts, vals);
    if (avail < RT_PTXZ_HDR_BYTES || rt_ptxz_blob_size(img) != avail) return RT_PTXZ_CUDA_ERROR_INVALID_IMAGE;
    char *ptx = NULL;
    size_t len = 0;
    int rc = rt_ptxz_decode(img, avail, &ptx, &len);
    if (rc != RT_PTXZ_OK) return (int)w10b_ptxz_map_rc(rc, 0, 0, 1);
    int r = real(mod, ptx, nopt, opts, vals);
    free(ptx);
    return r;
}

#define RT_PTXZ_SLOTS 4

/* Real cuModuleLoadDataEx pointers seen by dlsym (one per distinct driver library), guarded by *lock. */
static inline uint64_t *rt_ptxz_slots(pthread_mutex_t **lock) {
    static uint64_t slots[RT_PTXZ_SLOTS];
    static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
    *lock = &mu;
    return slots;
}
static inline rt_ptxz_load_fn rt_ptxz_slot_get(int i) {
    pthread_mutex_t *mu;
    uint64_t *s = rt_ptxz_slots(&mu);
    pthread_mutex_lock(mu);
    uint64_t raw = s[i];
    pthread_mutex_unlock(mu);
    rt_ptxz_load_fn f = NULL;
    memcpy(&f, &raw, sizeof(f));
    return f;
}

static inline int rt_ptxz_shim0(struct CUmod_st **m, const void *i, unsigned int n, int *o, void **v) {
    return rt_ptxz_load_with(rt_ptxz_slot_get(0), m, i, n, o, v);
}
static inline int rt_ptxz_shim1(struct CUmod_st **m, const void *i, unsigned int n, int *o, void **v) {
    return rt_ptxz_load_with(rt_ptxz_slot_get(1), m, i, n, o, v);
}
static inline int rt_ptxz_shim2(struct CUmod_st **m, const void *i, unsigned int n, int *o, void **v) {
    return rt_ptxz_load_with(rt_ptxz_slot_get(2), m, i, n, o, v);
}
static inline int rt_ptxz_shim3(struct CUmod_st **m, const void *i, unsigned int n, int *o, void **v) {
    return rt_ptxz_load_with(rt_ptxz_slot_get(3), m, i, n, o, v);
}

/* dlsym wrapper: returns a decoding shim for cuModuleLoadDataEx (keyed by the real function, so every driver
 * library gets its own shim) and the plain symbol for every other name, or when all shim slots are in use. */
static inline void *rt_ptxz_dlsym(void *handle, const char *name) {
    void *sym = dlsym(handle, name);
    if (!sym || !name || !name[0]) return sym;
    uint64_t real_bits = 0;
    memcpy(&real_bits, &sym, sizeof(real_bits));
    static const rt_ptxz_load_fn shims[RT_PTXZ_SLOTS] = {rt_ptxz_shim0, rt_ptxz_shim1, rt_ptxz_shim2, rt_ptxz_shim3};
    pthread_mutex_t *mu;
    uint64_t *s = rt_ptxz_slots(&mu);
    uint8_t z = 0;
    pthread_mutex_lock(mu);
    int64_t pick = w10b_ptxz_slot_op((const uint8_t *)name, (int64_t)strlen(name), (uint8_t *)s,
                                     (int64_t)(RT_PTXZ_SLOTS * sizeof(uint64_t)), &z, 0, RT_PTXZ_SLOTS,
                                     (int64_t)real_bits, 0, 1);
    pthread_mutex_unlock(mu);
    if (pick < 0 || pick >= RT_PTXZ_SLOTS) return sym;
    void *out;
    memcpy(&out, &shims[pick], sizeof(out));
    return out;
}

/* Every later dlsym call in the translation unit (the runtime's driver loaders) goes through the wrapper. */
#define dlsym(handle, name) rt_ptxz_dlsym((handle), (name))

#endif /* ALIEN_ML_RT_PTX_CODEC_H */
