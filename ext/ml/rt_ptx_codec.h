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

static inline uint32_t rt_ptxz_rd32(const unsigned char *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

/* True when img starts with the packed-PTX magic. */
static inline int rt_ptxz_is_packed(const void *img) {
    return img != NULL && memcmp(img, RT_PTXZ_MAGIC, 8) == 0;
}

/* zlib CRC-32 (polynomial 0xEDB88320) of n bytes; the 1 KiB table lives on the stack, so this is reentrant. */
static inline uint32_t rt_ptxz_crc32(const unsigned char *p, size_t n) {
    uint32_t tab[256];
    for (uint32_t i = 0; i < 256u; ++i) {
        uint32_t c = i;
        for (int k = 0; k < 8; ++k) c = (c & 1u) ? 0xEDB88320u ^ (c >> 1) : c >> 1;
        tab[i] = c;
    }
    uint32_t crc = 0xFFFFFFFFu;
    for (size_t i = 0; i < n; ++i) crc = tab[(crc ^ p[i]) & 0xFFu] ^ (crc >> 8);
    return crc ^ 0xFFFFFFFFu;
}

/* ---------------------------------------------------------------------------------------------------------------
 * Minimal bounded LZMA (LZMA-Alone) decoder after the public-domain LZMA specification decoder.
 * ------------------------------------------------------------------------------------------------------------- */

#define RT_LZ_NSTATES 12
#define RT_LZ_POS_MAX 16 /* pb <= 4 */

typedef struct {
    const unsigned char *in;
    const unsigned char *end;
    uint32_t range;
    uint32_t code;
    int err;
} rt_lz_rc;

typedef struct {
    uint16_t choice, choice2;
    uint16_t low[RT_LZ_POS_MAX][8], mid[RT_LZ_POS_MAX][8], high[256];
} rt_lz_len;

typedef struct {
    uint16_t is_match[RT_LZ_NSTATES][RT_LZ_POS_MAX], is_rep[RT_LZ_NSTATES], is_rep_g0[RT_LZ_NSTATES];
    uint16_t is_rep_g1[RT_LZ_NSTATES], is_rep_g2[RT_LZ_NSTATES], is_rep0_long[RT_LZ_NSTATES][RT_LZ_POS_MAX];
    uint16_t pos_slot[4][64], pos_special[115], align[16];
    rt_lz_len len, rep_len;
} rt_lz_probs;

static inline void rt_lz_fill(uint16_t *p, size_t n) {
    for (size_t i = 0; i < n; ++i) p[i] = 1024;
}

static inline void rt_lz_normalize(rt_lz_rc *rc) {
    if (rc->range < (1u << 24)) {
        rc->range <<= 8;
        if (rc->in >= rc->end) {
            rc->err = 1;
            rc->code <<= 8;
        } else {
            rc->code = (rc->code << 8) | *rc->in++;
        }
    }
}

static inline unsigned rt_lz_bit(rt_lz_rc *rc, uint16_t *p) {
    uint32_t bound = (rc->range >> 11) * (uint32_t)*p;
    unsigned b;
    if (rc->code < bound) {
        rc->range = bound;
        *p = (uint16_t)(*p + ((2048u - *p) >> 5));
        b = 0;
    } else {
        rc->range -= bound;
        rc->code -= bound;
        *p = (uint16_t)(*p - (*p >> 5));
        b = 1;
    }
    rt_lz_normalize(rc);
    return b;
}

static inline uint32_t rt_lz_direct(rt_lz_rc *rc, unsigned n) {
    uint32_t r = 0;
    while (n--) {
        rc->range >>= 1;
        uint32_t b = rc->code >= rc->range ? 1u : 0u;
        if (b) rc->code -= rc->range;
        r = (r << 1) | b;
        rt_lz_normalize(rc);
    }
    return r;
}

static inline unsigned rt_lz_tree(rt_lz_rc *rc, uint16_t *probs, unsigned nbits) {
    unsigned m = 1;
    for (unsigned i = 0; i < nbits; ++i) m = (m << 1) + rt_lz_bit(rc, &probs[m]);
    return m - (1u << nbits);
}

static inline unsigned rt_lz_tree_rev(rt_lz_rc *rc, uint16_t *probs, unsigned nbits) {
    unsigned m = 1, sym = 0;
    for (unsigned i = 0; i < nbits; ++i) {
        unsigned b = rt_lz_bit(rc, &probs[m]);
        m = (m << 1) + b;
        sym |= b << i;
    }
    return sym;
}

static inline unsigned rt_lz_len_decode(rt_lz_rc *rc, rt_lz_len *l, unsigned pos_state) {
    if (rt_lz_bit(rc, &l->choice) == 0) return rt_lz_tree(rc, l->low[pos_state], 3);
    if (rt_lz_bit(rc, &l->choice2) == 0) return 8u + rt_lz_tree(rc, l->mid[pos_state], 3);
    return 16u + rt_lz_tree(rc, l->high, 8);
}

static inline uint32_t rt_lz_dist_decode(rt_lz_rc *rc, rt_lz_probs *pr, unsigned len) {
    unsigned len_state = len < 3u ? len : 3u;
    unsigned slot = rt_lz_tree(rc, pr->pos_slot[len_state], 6);
    if (slot < 4u) return slot;
    unsigned ndirect = (slot >> 1) - 1u;
    uint32_t dist = (2u | (slot & 1u)) << ndirect;
    if (slot < 14u) return dist + rt_lz_tree_rev(rc, pr->pos_special + dist - slot, ndirect);
    dist += rt_lz_direct(rc, ndirect - 4u) << 4;
    return dist + rt_lz_tree_rev(rc, pr->align, 4);
}

/* Literal decode (plain, or matched against match_byte while state >= 7). */
static inline unsigned rt_lz_literal(rt_lz_rc *rc, uint16_t *probs, int matched, unsigned match_byte) {
    unsigned sym = 1;
    if (matched) {
        do {
            unsigned mbit = (match_byte >> 7) & 1u;
            match_byte <<= 1;
            unsigned b = rt_lz_bit(rc, &probs[((1u + mbit) << 8) + sym]);
            sym = (sym << 1) | b;
            if (mbit != b) break;
        } while (sym < 0x100u);
    }
    while (sym < 0x100u) sym = (sym << 1) | rt_lz_bit(rc, &probs[sym]);
    return sym - 0x100u;
}

/* Decodes an LZMA-Alone stream src[0, n) into exactly out_len bytes of out. Returns RT_PTXZ_OK or an error. */
static inline int rt_lz_decode(const unsigned char *src, size_t n, unsigned char *out, size_t out_len) {
    if (n < 13u + 5u || src[0] >= 225u) return RT_PTXZ_EFORMAT;
    unsigned d = src[0], lc = d % 9u, lp = (d / 9u) % 5u, pb = d / 45u;
    if (lc + lp > 4u || pb > 4u) return RT_PTXZ_EFORMAT;
    uint32_t size_lo = rt_ptxz_rd32(src + 5), size_hi = rt_ptxz_rd32(src + 9);
    int size_known = !(size_lo == 0xFFFFFFFFu && size_hi == 0xFFFFFFFFu);
    if (size_known && (size_hi != 0u || (size_t)size_lo != out_len)) return RT_PTXZ_EFORMAT;
    size_t nlit = (size_t)0x300u << (lc + lp);
    rt_lz_probs *pr = (rt_lz_probs *)malloc(sizeof(rt_lz_probs));
    uint16_t *lit = (uint16_t *)malloc(nlit * sizeof(uint16_t));
    if (!pr || !lit) {
        free(pr);
        free(lit);
        return RT_PTXZ_ENOMEM;
    }
    rt_lz_fill((uint16_t *)pr, sizeof(rt_lz_probs) / sizeof(uint16_t));
    rt_lz_fill(lit, nlit);
    rt_lz_rc rc = {src + 13, src + n, 0xFFFFFFFFu, 0u, 0};
    int rcz = 0;
    if (rc.end - rc.in < 5 || *rc.in++ != 0) rcz = 1;
    for (int i = 0; i < 4 && !rcz; ++i) rc.code = (rc.code << 8) | *rc.in++;
    int status = rcz || rc.code == rc.range ? RT_PTXZ_ECORRUPT : RT_PTXZ_OK;
    size_t pos = 0;
    uint32_t rep0 = 0, rep1 = 0, rep2 = 0, rep3 = 0;
    unsigned state = 0, pb_mask = (1u << pb) - 1u, lp_mask = (1u << lp) - 1u;
    int done = 0;
    while (status == RT_PTXZ_OK && !done && !rc.err) {
        if (size_known && pos == out_len) {
            done = 1;
            break;
        }
        unsigned ps = (unsigned)pos & pb_mask;
        if (rt_lz_bit(&rc, &pr->is_match[state][ps]) == 0) {
            if (pos >= out_len) { status = RT_PTXZ_ECORRUPT; break; }
            unsigned prev = pos ? out[pos - 1] : 0u;
            uint16_t *probs = lit + 0x300u * ((((unsigned)pos & lp_mask) << lc) + (prev >> (8u - lc)));
            int matched = state >= 7u;
            if (matched && (size_t)rep0 >= pos) { status = RT_PTXZ_ECORRUPT; break; }
            out[pos] = (unsigned char)rt_lz_literal(&rc, probs, matched, matched ? out[pos - rep0 - 1u] : 0u);
            ++pos;
            state = state < 4u ? 0u : (state < 10u ? state - 3u : state - 6u);
            continue;
        }
        unsigned len;
        if (rt_lz_bit(&rc, &pr->is_rep[state]) != 0) {
            if (pos == 0) { status = RT_PTXZ_ECORRUPT; break; }
            if (rt_lz_bit(&rc, &pr->is_rep_g0[state]) == 0) {
                if (rt_lz_bit(&rc, &pr->is_rep0_long[state][ps]) == 0) {
                    if (pos >= out_len || (size_t)rep0 >= pos) { status = RT_PTXZ_ECORRUPT; break; }
                    state = state < 7u ? 9u : 11u;
                    out[pos] = out[pos - rep0 - 1u];
                    ++pos;
                    continue;
                }
            } else {
                uint32_t dist;
                if (rt_lz_bit(&rc, &pr->is_rep_g1[state]) == 0) {
                    dist = rep1;
                } else {
                    if (rt_lz_bit(&rc, &pr->is_rep_g2[state]) == 0) {
                        dist = rep2;
                    } else {
                        dist = rep3;
                        rep3 = rep2;
                    }
                    rep2 = rep1;
                }
                rep1 = rep0;
                rep0 = dist;
            }
            len = rt_lz_len_decode(&rc, &pr->rep_len, ps);
            state = state < 7u ? 8u : 11u;
        } else {
            rep3 = rep2;
            rep2 = rep1;
            rep1 = rep0;
            len = rt_lz_len_decode(&rc, &pr->len, ps);
            state = state < 7u ? 7u : 10u;
            rep0 = rt_lz_dist_decode(&rc, pr, len);
            if (rep0 == 0xFFFFFFFFu) {
                done = 1; /* end marker */
                break;
            }
        }
        size_t copy = (size_t)len + 2u;
        if ((size_t)rep0 >= pos || copy > out_len - pos) { status = RT_PTXZ_ECORRUPT; break; }
        for (size_t i = 0; i < copy; ++i, ++pos) out[pos] = out[pos - rep0 - 1u];
    }
    if (status == RT_PTXZ_OK && (rc.err || !done || pos != out_len)) status = RT_PTXZ_ECORRUPT;
    if (status == RT_PTXZ_OK && !size_known && rc.code != 0u) status = RT_PTXZ_ECORRUPT;
    free(pr);
    free(lit);
    return status;
}

/* Total byte length (header + payload) a packed blob declares, or 0 when its header is invalid. */
static inline size_t rt_ptxz_blob_size(const void *blob) {
    if (!rt_ptxz_is_packed(blob)) return 0;
    const unsigned char *b = (const unsigned char *)blob;
    uint32_t orig = rt_ptxz_rd32(b + 8), comp = rt_ptxz_rd32(b + 16);
    if (orig == 0u || orig > RT_PTXZ_MAX_ORIG || comp < 18u || comp > RT_PTXZ_MAX_COMP) return 0;
    return (size_t)RT_PTXZ_HDR_BYTES + comp;
}

/* Decodes the packed blob blob[0, avail) into a fresh NUL-terminated heap buffer (*out, *out_len excludes the NUL)
 * after checking the header against avail, the exact decoded length and the CRC-32. The caller frees *out. */
static inline int rt_ptxz_decode(const void *blob, size_t avail, char **out, size_t *out_len) {
    if (out) *out = NULL;
    if (out_len) *out_len = 0;
    if (!blob || !out || !out_len || avail < RT_PTXZ_HDR_BYTES) return RT_PTXZ_EFORMAT;
    size_t total = rt_ptxz_blob_size(blob);
    if (total == 0 || total > avail) return RT_PTXZ_EFORMAT;
    const unsigned char *b = (const unsigned char *)blob;
    size_t orig = rt_ptxz_rd32(b + 8);
    unsigned char *buf = (unsigned char *)malloc(orig + 1u);
    if (!buf) return RT_PTXZ_ENOMEM;
    int rc = rt_lz_decode(b + RT_PTXZ_HDR_BYTES, total - RT_PTXZ_HDR_BYTES, buf, orig);
    if (rc == RT_PTXZ_OK && rt_ptxz_crc32(buf, orig) != rt_ptxz_rd32(b + 12)) rc = RT_PTXZ_ECRC;
    if (rc != RT_PTXZ_OK) {
        free(buf);
        return rc;
    }
    buf[orig] = 0;
    *out = (char *)buf;
    *out_len = orig;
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
    uintptr_t p = (uintptr_t)img, b = (uintptr_t)rt_ptxz_pool;
    if (p < b || p - b >= rt_ptxz_pool_size) return 0;
    size_t off = (size_t)(p - b), lo = 0, hi = rt_ptxz_index_count;
    while (lo < hi) {
        size_t mid = lo + (hi - lo) / 2u;
        if ((size_t)rt_ptxz_index[mid][0] < off) lo = mid + 1u;
        else hi = mid;
    }
    return lo < rt_ptxz_index_count && (size_t)rt_ptxz_index[lo][0] == off ? (size_t)rt_ptxz_index[lo][1] : 0u;
}
#elif defined(RT_PTXZ_TEST_REGISTRY)
#define RT_PTXZ_TEST_SLOTS 64

/* Unit-test registry (ext/ml/test_rt_ptx_codec.c): adds (img, len) when add is set; returns the registered length of
 * img, or 0. */
static inline size_t rt_ptxz_test_registry(const void *img, size_t len, int add) {
    static const void *ptrs[RT_PTXZ_TEST_SLOTS];
    static size_t lens[RT_PTXZ_TEST_SLOTS];
    static size_t n = 0;
    static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
    size_t out = 0;
    pthread_mutex_lock(&mu);
    for (size_t i = 0; i < n && out == 0; ++i) {
        if (ptrs[i] == img) out = lens[i];
    }
    if (add && out == 0 && n < RT_PTXZ_TEST_SLOTS) {
        ptrs[n] = img;
        lens[n++] = len;
        out = len;
    }
    pthread_mutex_unlock(&mu);
    return out;
}

static inline void rt_ptxz_test_register(const void *img, size_t len) { (void)rt_ptxz_test_registry(img, len, 1); }

static inline size_t rt_ptxz_registry_len(const void *img) { return rt_ptxz_test_registry(img, 0, 0); }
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
    if (rc != RT_PTXZ_OK) return rc == RT_PTXZ_ENOMEM ? RT_PTXZ_CUDA_ERROR_OUT_OF_MEMORY : RT_PTXZ_CUDA_ERROR_INVALID_IMAGE;
    int r = real(mod, ptx, nopt, opts, vals);
    free(ptx);
    return r;
}

#define RT_PTXZ_SLOTS 4

/* Real cuModuleLoadDataEx pointers seen by dlsym (one per distinct driver library), guarded by *lock. */
static inline rt_ptxz_load_fn *rt_ptxz_slots(pthread_mutex_t **lock) {
    static rt_ptxz_load_fn slots[RT_PTXZ_SLOTS];
    static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
    *lock = &mu;
    return slots;
}

static inline rt_ptxz_load_fn rt_ptxz_slot_get(int i) {
    pthread_mutex_t *mu;
    rt_ptxz_load_fn *s = rt_ptxz_slots(&mu);
    pthread_mutex_lock(mu);
    rt_ptxz_load_fn f = s[i];
    pthread_mutex_unlock(mu);
    return f;
}

static inline int rt_ptxz_shim0(struct CUmod_st **m, const void *img, unsigned int n, int *o, void **v) {
    return rt_ptxz_load_with(rt_ptxz_slot_get(0), m, img, n, o, v);
}
static inline int rt_ptxz_shim1(struct CUmod_st **m, const void *img, unsigned int n, int *o, void **v) {
    return rt_ptxz_load_with(rt_ptxz_slot_get(1), m, img, n, o, v);
}
static inline int rt_ptxz_shim2(struct CUmod_st **m, const void *img, unsigned int n, int *o, void **v) {
    return rt_ptxz_load_with(rt_ptxz_slot_get(2), m, img, n, o, v);
}
static inline int rt_ptxz_shim3(struct CUmod_st **m, const void *img, unsigned int n, int *o, void **v) {
    return rt_ptxz_load_with(rt_ptxz_slot_get(3), m, img, n, o, v);
}

/* dlsym wrapper: returns a decoding shim for cuModuleLoadDataEx (keyed by the real function, so every driver
 * library gets its own shim) and the plain symbol for every other name, or when all shim slots are in use. */
static inline void *rt_ptxz_dlsym(void *handle, const char *name) {
    void *sym = dlsym(handle, name);
    if (!sym || !name || strcmp(name, "cuModuleLoadDataEx") != 0) return sym;
    rt_ptxz_load_fn real;
    memcpy(&real, &sym, sizeof(real));
    static const rt_ptxz_load_fn shims[RT_PTXZ_SLOTS] = {rt_ptxz_shim0, rt_ptxz_shim1, rt_ptxz_shim2, rt_ptxz_shim3};
    pthread_mutex_t *mu;
    rt_ptxz_load_fn *s = rt_ptxz_slots(&mu);
    int pick = -1;
    pthread_mutex_lock(mu);
    for (int i = 0; i < RT_PTXZ_SLOTS && pick < 0; ++i) {
        if (s[i] == real) pick = i;
    }
    for (int i = 0; i < RT_PTXZ_SLOTS && pick < 0; ++i) {
        if (s[i] == NULL) {
            s[i] = real;
            pick = i;
        }
    }
    pthread_mutex_unlock(mu);
    if (pick < 0) return sym;
    void *out;
    memcpy(&out, &shims[pick], sizeof(out));
    return out;
}

/* Every later dlsym call in the translation unit (the runtime's driver loaders) goes through the wrapper. */
#define dlsym(handle, name) rt_ptxz_dlsym((handle), (name))

#endif /* ALIEN_ML_RT_PTX_CODEC_H */
