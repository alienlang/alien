#ifndef ALIEN_ML_RT_FEATPREP_OPS_H
#define ALIEN_ML_RT_FEATPREP_OPS_H

#ifndef ALIEN_ML_HAVE_W7_DLPACK_FEAT_LEAVES
#error "ext/ml/rt_featprep_ops.h requires freestanding Alien-S leaf object rt_w7_featprep_leaves.o (-DALIEN_ML_HAVE_W7_DLPACK_FEAT_LEAVES)"
#endif

#if defined(__AVX512F__) || defined(__AVX2__)
#include <immintrin.h>
#endif

/* CPU feature preprocessing (LE hash bytes; generation-tagged tensor handles). */

#define FP_P1 UINT64_C(11400714785074694791)
#define FP_P2 UINT64_C(14029467366897019727)
#define FP_P3 UINT64_C(1609587929392839161)
#define FP_P4 UINT64_C(9650029242287828579)
#define FP_P5 UINT64_C(2870177450012600261)
#define FP_M1 UINT64_C(0x87c37b91114253d5)
#define FP_M2 UINT64_C(0x4cf5ad432745937f)
#define FP_F1 UINT64_C(0xff51afd7ed558ccd)
#define FP_F2 UINT64_C(0xc4ceb9fe1a85ec53)

/* Vocab u64 tensor: magic, dense count, then (key, index+1) entries (0=empty); RtSlot.is_vocab isolates sessions. */
#define FP_VOCAB_MAGIC UINT64_C(0x4650564f43414231)

/* 4096-row Welford chunks + ascending Chan merge (pool-size independent; ignores nonfinite). */
#define FP_STATS_CHUNK 4096

/* Per-col config (mode 1: mean/std, mode 2: min/max; clip then log1p(max(x,0))). */
#define FP_DENSE_MAX_COLS 60

typedef enum { FP_MUR32, FP_MUR128, FP_XXH64 } FpHash;

/* Exact invariant u64 modulo via 128-bit Barrett reciprocal for d in [1, INT64_MAX]. */
typedef struct {
    uint64_t d, m;
    unsigned shift;
    bool pow2;
} FpFastDiv;

typedef struct {
    uint64_t count;
    double mean, m2, min, max;
} FpStats;

typedef struct {
    double fill, lo, hi, center, denom;
    bool log, norm;
} FpDenseCol;

typedef struct {
    uint64_t key;
    size_t stamp;
} FpSeen;

/* ABI layout & constant pins consumed by ext/ml/kernels/rt_w7_featprep_leaves.aln. */
_Static_assert(sizeof(size_t) == 8 && sizeof(bool) == 1 &&
    DT_F32 == 0 && DT_F64 == 1 && DT_I64 == 4 && DT_U8 == 9 &&
    FP_MUR32 == 0 && FP_MUR128 == 1 && FP_XXH64 == 2 &&
    FP_VOCAB_MAGIC == UINT64_C(0x4650564f43414231) &&
    FP_STATS_CHUNK == 4096 && FP_DENSE_MAX_COLS == 60 &&
    RT_MAX_SLOT_BYTES == (64ULL << 30) && RT_POOL_MAX_THREADS <= 64, "featprep ABI constants");
_Static_assert(sizeof(FpFastDiv) == 24 && offsetof(FpFastDiv, d) == 0 && offsetof(FpFastDiv, m) == 8 &&
    offsetof(FpFastDiv, shift) == 16 && offsetof(FpFastDiv, pow2) == 20, "FpFastDiv layout");
_Static_assert(sizeof(FpSeen) == 16 && offsetof(FpSeen, key) == 0 && offsetof(FpSeen, stamp) == 8, "FpSeen layout");

#if defined(__GNUC__) || defined(__clang__)
#define FP_CONST __attribute__((const))
#define FP_NOINLINE_CONST __attribute__((const, noinline))
#define FP_ALWAYS_INLINE __attribute__((always_inline))
#define FP_ALIGN64 __attribute__((aligned(64)))
#else
#define FP_CONST
#define FP_NOINLINE_CONST
#define FP_ALWAYS_INLINE
#define FP_ALIGN64
#endif

typedef int64_t w7fi;
typedef const uint8_t *w7fcu;
typedef uint8_t *w7fu;
#define W7FC w7fcu, w7fi
#define W7FM w7fu, w7fi
extern w7fi w7fp_fastdiv_init(w7fi, W7FM);
extern w7fi w7fp_split(w7fi, w7fi, w7fi) FP_CONST;
extern w7fi w7fp_table_capacity(w7fi, w7fi, w7fi);
extern w7fi w7fp_vocab_validate(W7FC, w7fi, w7fi);
extern w7fi w7fp_quantiles_extract(W7FC, W7FM, W7FM, W7FM, w7fi, w7fi, w7fi);
extern w7fi w7fp_slice_pack_range(W7FC, W7FC, W7FM, w7fi, w7fi, w7fi, w7fi, w7fi, w7fi);
extern w7fi w7fp_slice_up_offs(W7FC, w7fi, w7fi, w7fi, W7FM);
extern w7fi w7fp_verb_id(W7FC);
extern w7fi w7fp_parse_hash_alg(W7FC, w7fi);
extern w7fi w7fp_hex_decode(W7FC, W7FM, w7fi);
extern w7fi w7fp_load_feature_check(w7fi, w7fi, w7fi, w7fi, w7fi);
extern w7fi w7fp_slice_plan(w7fi, w7fi, w7fi, w7fi, w7fi, w7fi, w7fi, W7FM);
extern w7fi w7fp_hash_plan(w7fi, w7fi, w7fi, W7FM);
#undef W7FM
#undef W7FC

static inline size_t fp_strnlen(const char *s, size_t max_n) {
    size_t n = 0;
    while (n < max_n && s[n] != '\0') ++n;
    return n;
}

static inline uint32_t fp_rot32(uint32_t x, unsigned n) { return (x << n) | (x >> (32 - n)); }
static inline uint64_t fp_rot64(uint64_t x, unsigned n) { return (x << n) | (x >> (64 - n)); }

static inline uint64_t fp_le(const uint8_t *p, size_t n) {
    uint64_t x = 0;
    for (size_t i = 0; i < n; ++i) x |= (uint64_t)p[i] << (8 * i);
    return x;
}

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
static inline uint32_t fp_le32(const uint8_t *p) { uint32_t x; memcpy(&x, p, sizeof(x)); return x; }
static inline uint64_t fp_le64(const uint8_t *p) { uint64_t x; memcpy(&x, p, sizeof(x)); return x; }
#else
static inline uint32_t fp_le32(const uint8_t *p) { return (uint32_t)fp_le(p, 4); }
static inline uint64_t fp_le64(const uint8_t *p) { return fp_le(p, 8); }
#endif

static inline uint32_t fp_m32_key(uint32_t x) {
    return fp_rot32(x * UINT32_C(0xcc9e2d51), 15) * UINT32_C(0x1b873593);
}

static inline uint32_t fp_m32_block(uint32_t h, uint32_t x) {
    return fp_rot32(h ^ fp_m32_key(x), 13) * 5 + UINT32_C(0xe6546b64);
}

static inline uint32_t fp_m32_final(uint32_t h) {
    h = (h ^ (h >> 16)) * UINT32_C(0x85ebca6b);
    h = (h ^ (h >> 13)) * UINT32_C(0xc2b2ae35);
    return h ^ (h >> 16);
}

static inline uint64_t fp_mix64(uint64_t h) {
    h = (h ^ (h >> 33)) * FP_F1;
    h = (h ^ (h >> 33)) * FP_F2;
    return h ^ (h >> 33);
}

static inline uint64_t fp_m128_final(uint64_t a, uint64_t b, size_t n) {
    a = (a ^ n) + (b ^ n);
    b = (b ^ n) + a;
    return fp_mix64(a) + fp_mix64(b);
}

static inline uint64_t fp_xround(uint64_t h, uint64_t key) { return fp_rot64(h + key * FP_P2, 31) * FP_P1; }
static inline uint64_t fp_xword(uint64_t h, uint64_t key) { return fp_rot64(h ^ fp_xround(0, key), 27) * FP_P1 + FP_P4; }
static inline uint64_t fp_xfinal(uint64_t h) {
    h = (h ^ (h >> 33)) * FP_P2;
    h = (h ^ (h >> 29)) * FP_P3;
    return h ^ (h >> 32);
}

static inline uint64_t fp_hash_id(FpHash alg, uint64_t x, uint64_t seed) {
    if (alg == FP_MUR32) return fp_m32_final(fp_m32_block(fp_m32_block((uint32_t)seed, (uint32_t)x), (uint32_t)(x >> 32)) ^ 8);
    if (alg == FP_MUR128) return fp_m128_final(seed ^ (fp_rot64(x * FP_M1, 31) * FP_M2), seed, 8);
    return fp_xfinal(fp_xword(seed + FP_P5 + 8, x));
}

static uint64_t fp_hash_bytes(FpHash alg, const uint8_t *p, size_t n, uint64_t seed) {
    size_t i = 0;
    if (alg == FP_MUR32) {
        uint32_t h = (uint32_t)seed;
        for (; n - i >= 4; i += 4) h = fp_m32_block(h, fp_le32(p + i));
        uint32_t tail = (i < n) ? (uint32_t)fp_le(p + i, n - i) : 0u;
        return fp_m32_final(h ^ fp_m32_key(tail) ^ (uint32_t)n);
    }
    if (alg == FP_MUR128) {
        uint64_t a = seed, b = seed;
        for (; n - i >= 16; i += 16) {
            a ^= fp_rot64(fp_le64(p + i) * FP_M1, 31) * FP_M2;
            a = (fp_rot64(a, 27) + b) * 5 + UINT32_C(0x52dce729);
            b ^= fp_rot64(fp_le64(p + i + 8) * FP_M2, 33) * FP_M1;
            b = (fp_rot64(b, 31) + a) * 5 + UINT32_C(0x38495ab5);
        }
        size_t tail = n - i;
        if (tail) {
            a ^= fp_rot64(fp_le(p + i, tail < 8 ? tail : 8) * FP_M1, 31) * FP_M2;
            if (tail > 8) b ^= fp_rot64(fp_le(p + i + 8, tail - 8) * FP_M2, 33) * FP_M1;
        }
        return fp_m128_final(a, b, n);
    }
    uint64_t h = seed + FP_P5;
    if (n >= 32) {
        uint64_t v[4] = {seed + FP_P1 + FP_P2, seed + FP_P2, seed, seed - FP_P1};
        for (; n - i >= 32; i += 32)
            for (size_t j = 0; j < 4; ++j) v[j] = fp_xround(v[j], fp_le64(p + i + 8 * j));
        h = fp_rot64(v[0], 1) + fp_rot64(v[1], 7) + fp_rot64(v[2], 12) + fp_rot64(v[3], 18);
        for (size_t j = 0; j < 4; ++j) h = (h ^ fp_xround(0, v[j])) * FP_P1 + FP_P4;
    }
    h += n;
    for (; n - i >= 8; i += 8) h = fp_xword(h, fp_le64(p + i));
    if (n - i >= 4) {
        h = fp_rot64(h ^ ((uint64_t)fp_le32(p + i) * FP_P1), 23) * FP_P2 + FP_P3;
        i += 4;
    }
    for (; i < n; ++i) h = fp_rot64(h ^ ((uint64_t)p[i] * FP_P5), 11) * FP_P1;
    return fp_xfinal(h);
}

static inline bool fp_pow2(uint64_t n) { return n != 0 && (n & (n - 1)) == 0; }
static inline uint64_t fp_bucket(uint64_t h, uint64_t n) {
    return !n ? h : fp_pow2(n) ? h & (n - 1) : h % n;
}

#define FP_SC(p, n) ((w7fcu)(p)), ((w7fi)(n))
#define FP_SM(p, n) ((w7fu)(p)), ((w7fi)(n))

typedef struct {
    uint64_t m, shift;
} FpFastDivMS;

static FP_NOINLINE_CONST FpFastDivMS fp_fastdiv_slow(uint64_t d) {
    FpFastDiv fd = {0};
    (void)w7fp_fastdiv_init((w7fi)d, FP_SM(&fd, sizeof(fd)));
    return (FpFastDivMS){fd.m, fd.shift};
}

static inline FpFastDiv fp_fastdiv_init(uint64_t d) {
    if (d == 0 || fp_pow2(d)) return (FpFastDiv){d, 0, 0, true};
    FpFastDivMS ms = fp_fastdiv_slow(d);
    return (FpFastDiv){d, ms.m, (unsigned)ms.shift, false};
}

static inline uint64_t fp_fastdiv_rem(uint64_t h, FpFastDiv fd) {
    if (!fd.d) return h;
    if (fd.pow2) return h & (fd.d - 1);
#if defined(__SIZEOF_INT128__)
    uint64_t q = (uint64_t)(((unsigned __int128)h * fd.m) >> 64) >> fd.shift;
    uint64_t r = h - q * fd.d;
    if (r >= fd.d) r -= fd.d;
    return r;
#else
    return h % fd.d;
#endif
}

/* Divide work without a potentially overflowing n * tid. */
static inline size_t fp_split(size_t n, int tid, int nt) {
    if (nt <= 1) return tid <= 0 ? 0 : n;
    return (size_t)w7fp_split((int64_t)n, (int64_t)tid, (int64_t)nt);
}

static inline void fp_run(RtState *st, size_t units, size_t grain, RtPoolTaskFn fn, void *ctx) {
    if (units <= grain) {
        fn(ctx, 0, 1);
        return;
    }
    size_t nt = units / grain + (units % grain != 0);
    if (nt > RT_POOL_MAX_THREADS) nt = RT_POOL_MAX_THREADS;
    rt_pool_run(&st->pool, (int)nt, fn, ctx);
}

/* Pure control-register DAZ/FZ check: executes zero FP instructions and sets zero MXCSR flags. */
static inline bool fp_daz_enabled(void) {
#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
    return (rt_mxcsr_get() & (1u << 6)) != 0u;
#elif defined(__i386__) && defined(__SSE__) && (defined(__GNUC__) || defined(__clang__))
    uint32_t m = 0;
    __asm__ volatile("stmxcsr %0" : "=m"(m));
    return (m & (1u << 6)) != 0u;
#elif defined(__aarch64__) && (defined(__GNUC__) || defined(__clang__))
    return (rt_mxcsr_get() & (1u << 24)) != 0u;
#else
    return false;
#endif
}

static bool fp_offsets_ok(const RtSlot *offsets, int64_t len) {
    if (offsets->dtype != DT_I64 || offsets->numel <= 0) return false;
    const int64_t *p = offsets->host_ptr;
    if (p[0] != 0 || p[offsets->numel - 1] != len) return false;
    for (int64_t i = 1; i < offsets->numel; ++i)
        if (p[i] < p[i - 1] || p[i] > len) return false;
    return true;
}

static const double fp_log1p_c[8] = {1.0/17.0, 1.0/15.0, 1.0/13.0, 1.0/11.0, 1.0/9.0, 1.0/7.0, 1.0/5.0, 1.0/3.0};

#if defined(__AVX512F__)
/* One qword per ID for the 64-bit hashes. */
static inline __m512i fp_v64(uint64_t x) {
    int64_t bits;
    memcpy(&bits, &x, sizeof(bits));
    return _mm512_set1_epi64(bits);
}

static inline __m512i fp_vmul64v(__m512i x, __m512i y) {
#if defined(__AVX512DQ__)
    return _mm512_mullo_epi64(x, y);
#else
    __m512i cross = _mm512_add_epi64(_mm512_mul_epu32(_mm512_srli_epi64(x, 32), y),
                                     _mm512_mul_epu32(x, _mm512_srli_epi64(y, 32)));
    return _mm512_add_epi64(_mm512_mul_epu32(x, y), _mm512_slli_epi64(cross, 32));
#endif
}

static inline __m512i fp_vmul64(__m512i x, uint64_t k) { return fp_vmul64v(x, fp_v64(k)); }

static inline __m512i fp_vmix64(__m512i h) {
    h = fp_vmul64(_mm512_xor_si512(h, _mm512_srli_epi64(h, 33)), FP_F1);
    h = fp_vmul64(_mm512_xor_si512(h, _mm512_srli_epi64(h, 33)), FP_F2);
    return _mm512_xor_si512(h, _mm512_srli_epi64(h, 33));
}

static inline __m512i fp_v32(uint32_t x) {
    int32_t bits;
    memcpy(&bits, &x, sizeof(bits));
    return _mm512_set1_epi32(bits);
}

static inline __m512i fp_vm32block(__m512i h, __m512i x) {
    x = _mm512_mullo_epi32(x, fp_v32(UINT32_C(0xcc9e2d51)));
    x = _mm512_mullo_epi32(_mm512_rol_epi32(x, 15), fp_v32(UINT32_C(0x1b873593)));
    h = _mm512_rol_epi32(_mm512_xor_si512(h, x), 13);
    return _mm512_add_epi32(_mm512_add_epi32(h, _mm512_slli_epi32(h, 2)), fp_v32(UINT32_C(0xe6546b64)));
}

/* Deinterleave the low/high halves of 16 IDs, then run one hash per dword. */
static inline __m512i fp_hash_m32x16(const uint64_t *in, uint32_t seed) {
    __m512i a = _mm512_loadu_si512(in), b = _mm512_loadu_si512(in + 8);
    __m512i even = _mm512_setr_epi32(0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30);
    __m512i odd = _mm512_add_epi32(even, fp_v32(1));
    __m512i lo = _mm512_permutex2var_epi32(a, even, b);
    __m512i hi = _mm512_permutex2var_epi32(a, odd, b);
    __m512i h = fp_vm32block(fp_vm32block(fp_v32(seed), lo), hi);
    h = _mm512_xor_si512(h, fp_v32(8));
    h = _mm512_mullo_epi32(_mm512_xor_si512(h, _mm512_srli_epi32(h, 16)), fp_v32(UINT32_C(0x85ebca6b)));
    h = _mm512_mullo_epi32(_mm512_xor_si512(h, _mm512_srli_epi32(h, 13)), fp_v32(UINT32_C(0xc2b2ae35)));
    return _mm512_xor_si512(h, _mm512_srli_epi32(h, 16));
}

/* Exact u32 modulo via 32-bit reciprocal with one correction step. */
static inline __m512i fp_m32_rem(__m512i h, __m512i d, __m512i reciprocal) {
    __m512i even = _mm512_srli_epi64(_mm512_mul_epu32(h, reciprocal), 32);
    __m512i odd = _mm512_mul_epu32(_mm512_srli_epi64(h, 32), reciprocal);
    __m512i q = _mm512_mask_blend_epi32(0xaaaa, even, odd);
    __m512i r = _mm512_sub_epi32(h, _mm512_mullo_epi32(q, d));
    return _mm512_mask_sub_epi32(r, _mm512_cmp_epu32_mask(r, d, _MM_CMPINT_GE), r, d);
}

static inline __m512i fp_vxword(__m512i h, __m512i key) {
    __m512i k = fp_vmul64(_mm512_rol_epi64(fp_vmul64(key, FP_P2), 31), FP_P1);
    return _mm512_add_epi64(fp_vmul64(_mm512_rol_epi64(_mm512_xor_si512(h, k), 27), FP_P1), fp_v64(FP_P4));
}

static inline __m512i fp_vxfinal(__m512i h) {
    h = fp_vmul64(_mm512_xor_si512(h, _mm512_srli_epi64(h, 33)), FP_P2);
    h = fp_vmul64(_mm512_xor_si512(h, _mm512_srli_epi64(h, 29)), FP_P3);
    return _mm512_xor_si512(h, _mm512_srli_epi64(h, 32));
}

static __m512i fp_hash8(FpHash alg, const uint64_t *in, uint64_t seed) {
    __m512i x = _mm512_loadu_si512(in);
    if (alg == FP_MUR128) {
        __m512i k = fp_vmul64(_mm512_rol_epi64(fp_vmul64(x, FP_M1), 31), FP_M2);
        __m512i b = fp_v64(seed ^ 8);
        __m512i a = _mm512_add_epi64(_mm512_xor_si512(k, b), b);
        return _mm512_add_epi64(fp_vmix64(a), fp_vmix64(_mm512_add_epi64(b, a)));
    }
    return fp_vxfinal(fp_vxword(fp_v64(seed + FP_P5 + 8), x));
}

static inline __m512i fp_vcross8(__m512i vinit, const uint64_t *in0, const uint64_t *in1, const uint64_t *in2, size_t k) {
    __m512i h = fp_vxword(fp_vxword(vinit, _mm512_loadu_si512(in0 + k)), _mm512_loadu_si512(in1 + k));
    return fp_vxfinal(in2 ? fp_vxword(h, _mm512_loadu_si512(in2 + k)) : h);
}

/* AVX-512 f64 log1p(x) for finite x >= 0 (bit-identical to fp_log1p_f64). */
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC push_options
#pragma GCC optimize ("fp-contract=off")
#endif
static inline __m512d fp_vlog1p_pd(__m512d x) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    const __m512d one = _mm512_set1_pd(1.0);
    __m512d u = _mm512_add_pd(one, x);
    __mmask8 small = _mm512_cmp_pd_mask(x, one, _CMP_LT_OQ);
    __m512d c = _mm512_mask_mov_pd(_mm512_sub_pd(one, _mm512_sub_pd(u, x)),
                                   small, _mm512_sub_pd(x, _mm512_sub_pd(u, one)));

    /* Range reduction: u = 2^k * m with m in [sqrt(0.5), sqrt(2)], |t| <= 0.171573. */
    __m512i ui = _mm512_castpd_si512(u);
    __m512i adj = _mm512_add_epi64(ui, _mm512_set1_epi64(INT64_C(0x00095f619980c433)));
    __m512i k64 = _mm512_sub_epi64(_mm512_srli_epi64(adj, 52), _mm512_set1_epi64(1023));
    __m512d m = _mm512_castsi512_pd(_mm512_sub_epi64(ui, _mm512_slli_epi64(k64, 52)));
    __m512d kd = _mm512_cvtepi32_pd(_mm512_cvtepi64_epi32(k64));

    __m512d t = _mm512_div_pd(_mm512_sub_pd(m, one), _mm512_add_pd(m, one));
    __m512d s = _mm512_mul_pd(t, t);
    __m512d p = _mm512_set1_pd(fp_log1p_c[0]);
    for (int i = 1; i < 8; ++i) p = _mm512_add_pd(_mm512_mul_pd(p, s), _mm512_set1_pd(fp_log1p_c[i]));
    p = _mm512_add_pd(_mm512_mul_pd(p, s), one);
    __m512d logm = _mm512_mul_pd(_mm512_add_pd(t, t), p);

    __m512d corr = _mm512_div_pd(c, u);
    const __m512d ln2_hi = _mm512_set1_pd(0x1.62e42fefa3800p-1);
    const __m512d ln2_lo = _mm512_set1_pd(0x1.ef35793c76730p-45);
    __m512d lo = _mm512_add_pd(_mm512_add_pd(_mm512_mul_pd(kd, ln2_lo), logm), corr);
    __m512d res = _mm512_add_pd(_mm512_mul_pd(kd, ln2_hi), lo);
    return _mm512_mask_mov_pd(res, _mm512_cmp_pd_mask(u, one, _CMP_EQ_OQ), x);
}
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC pop_options
#endif

/* Vectorized AVX-512 exact 64-bit unsigned modulo (8 lanes at once) for non-pow2 d <= INT64_MAX. */
static inline __m512i fp_vfastdiv_rem8(__m512i h, __m512i vd, __m512i vm, __m512i vm_hi, unsigned shift) {
    __m512i lo_mask = _mm512_set1_epi64(INT64_C(0xffffffff));
    __m512i vh_hi = _mm512_srli_epi64(h, 32);
    __m512i p0 = _mm512_mul_epu32(h, vm);
    __m512i p1 = _mm512_mul_epu32(vh_hi, vm);
    __m512i p2 = _mm512_mul_epu32(h, vm_hi);
    __m512i p3 = _mm512_mul_epu32(vh_hi, vm_hi);
    __m512i mid = _mm512_add_epi64(_mm512_srli_epi64(p0, 32),
                  _mm512_add_epi64(_mm512_and_si512(p1, lo_mask), _mm512_and_si512(p2, lo_mask)));
    __m512i hi64 = _mm512_add_epi64(p3,
                   _mm512_add_epi64(_mm512_srli_epi64(p1, 32),
                   _mm512_add_epi64(_mm512_srli_epi64(p2, 32), _mm512_srli_epi64(mid, 32))));
    __m512i q = _mm512_srli_epi64(hi64, shift);
    __m512i r = _mm512_sub_epi64(h, fp_vmul64v(q, vd));
    return _mm512_mask_sub_epi64(r, _mm512_cmp_epu64_mask(r, vd, _MM_CMPINT_GE), r, vd);
}
#elif defined(__AVX2__)
static inline __m256i fp_v32(uint32_t x) {
    int32_t bits;
    memcpy(&bits, &x, sizeof(bits));
    return _mm256_set1_epi32(bits);
}

static inline __m256i fp_vm32block(__m256i h, __m256i x) {
    x = _mm256_mullo_epi32(x, fp_v32(UINT32_C(0xcc9e2d51)));
    x = _mm256_or_si256(_mm256_slli_epi32(x, 15), _mm256_srli_epi32(x, 17));
    x = _mm256_mullo_epi32(x, fp_v32(UINT32_C(0x1b873593)));
    h = _mm256_xor_si256(h, x);
    h = _mm256_or_si256(_mm256_slli_epi32(h, 13), _mm256_srli_epi32(h, 19));
    return _mm256_add_epi32(_mm256_add_epi32(h, _mm256_slli_epi32(h, 2)), fp_v32(UINT32_C(0xe6546b64)));
}

static inline __m256i fp_hash_m32x8(const uint64_t *in, uint32_t seed) {
    __m256 a = _mm256_castsi256_ps(_mm256_loadu_si256((const __m256i *)(const void *)in));
    __m256 b = _mm256_castsi256_ps(_mm256_loadu_si256((const __m256i *)(const void *)(in + 4)));
    /* Shuffle within 128-bit halves, then restore the original ID order. */
    __m256i lo = _mm256_permute4x64_epi64(_mm256_castps_si256(_mm256_shuffle_ps(a, b, 0x88)), 0xd8);
    __m256i hi = _mm256_permute4x64_epi64(_mm256_castps_si256(_mm256_shuffle_ps(a, b, 0xdd)), 0xd8);
    __m256i h = fp_vm32block(fp_vm32block(fp_v32(seed), lo), hi);
    h = _mm256_xor_si256(h, fp_v32(8));
    h = _mm256_mullo_epi32(_mm256_xor_si256(h, _mm256_srli_epi32(h, 16)), fp_v32(UINT32_C(0x85ebca6b)));
    h = _mm256_mullo_epi32(_mm256_xor_si256(h, _mm256_srli_epi32(h, 13)), fp_v32(UINT32_C(0xc2b2ae35)));
    return _mm256_xor_si256(h, _mm256_srli_epi32(h, 16));
}

static inline __m256i fp_m32_rem(__m256i h, __m256i d, __m256i reciprocal) {
    __m256i even = _mm256_srli_epi64(_mm256_mul_epu32(h, reciprocal), 32);
    __m256i odd = _mm256_mul_epu32(_mm256_srli_epi64(h, 32), reciprocal);
    __m256i q = _mm256_blend_epi32(even, odd, 0xaa);
    __m256i r = _mm256_sub_epi32(h, _mm256_mullo_epi32(q, d));
    __m256i sign = fp_v32(UINT32_C(0x80000000));
    __m256i dm1 = _mm256_sub_epi32(d, fp_v32(1));
    __m256i ge = _mm256_cmpgt_epi32(_mm256_xor_si256(r, sign), _mm256_xor_si256(dm1, sign));
    return _mm256_sub_epi32(r, _mm256_and_si256(ge, d));
}
#endif

/* Scalar f64 log1p(x) for finite x >= 0 (bit-identical to fp_vlog1p_pd). */
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC push_options
#pragma GCC optimize ("fp-contract=off")
#endif
static inline double fp_log1p_f64(double x) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    const double one = 1.0;
    double u = one + x;
    double c = (x < one) ? (x - (u - one)) : (one - (u - x));

    /* Range reduction: u = 2^k * m with m in [sqrt(0.5), sqrt(2)], |t| <= 0.171573. */
    uint64_t ui;
    memcpy(&ui, &u, sizeof(ui));
    uint64_t adj = ui + UINT64_C(0x00095f619980c433);
    int64_t k64 = (int64_t)(adj >> 52) - INT64_C(1023);
    uint64_t mi = ui - ((uint64_t)k64 << 52);
    double m;
    memcpy(&m, &mi, sizeof(m));
    double kd = (double)(int32_t)k64;

    double t = (m - one) / (m + one);
    double s = t * t;
    double p = fp_log1p_c[0];
    for (int i = 1; i < 8; ++i) p = p * s + fp_log1p_c[i];
    p = p * s + one;
    double logm = (t + t) * p;

    double corr = c / u;
    const double ln2_hi = 0x1.62e42fefa3800p-1;
    const double ln2_lo = 0x1.ef35793c76730p-45;
    double lo = (kd * ln2_lo + logm) + corr;
    double res = kd * ln2_hi + lo;
    return (u == one) ? x : res;
}
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC pop_options
#endif

typedef struct {
    const uint64_t *ids[3];
    const int64_t *off;
    const uint8_t *bytes;
    uint64_t *out;
    size_t n;
    uint64_t seed, buckets;
    FpFastDiv fd;
    FpHash alg;
    int arity;
} FpHashTask;

static void fp_hash_worker(void *ctx, int tid, int nt) {
    const FpHashTask *t = ctx;
    size_t i = fp_split(t->n, tid, nt), end = fp_split(t->n, tid + 1, nt);
    if (i >= end) return;
    size_t n = end - i;
    if (t->off) {
        const FpFastDiv fd = t->fd;
        for (; i < end; ++i) {
            size_t start = (size_t)t->off[i], len = (size_t)t->off[i + 1] - start;
            const uint8_t *ptr = (len && t->bytes) ? (t->bytes + start) : NULL;
            t->out[i] = fp_fastdiv_rem(fp_hash_bytes(t->alg, ptr, len, t->seed), fd);
        }
    } else if (t->arity > 1) {
        const FpFastDiv fd = t->fd;
        uint64_t *out = t->out + i;
        size_t k = 0;
#if defined(__AVX512F__)
        const uint64_t *in0 = t->ids[0] + i, *in1 = t->ids[1] + i;
        const uint64_t *in2 = t->arity == 3 ? t->ids[2] + i : NULL;
        __m512i vinit = fp_v64(t->seed + FP_P5 + (uint64_t)t->arity * 8);
        size_t n8 = n & ~(size_t)7;
        if (fd.pow2) {
            __m512i mask = fp_v64(t->buckets - 1);
            for (; k < n8; k += 8) _mm512_storeu_si512(out + k, _mm512_and_si512(fp_vcross8(vinit, in0, in1, in2, k), mask));
        } else {
            __m512i vd = fp_v64(fd.d), vm = fp_v64(fd.m), vm_hi = _mm512_srli_epi64(vm, 32);
            for (; k < n8; k += 8) _mm512_storeu_si512(out + k, fp_vfastdiv_rem8(fp_vcross8(vinit, in0, in1, in2, k), vd, vm, vm_hi, fd.shift));
        }
#endif
        for (; k < n; ++k) {
            uint64_t h = t->seed + FP_P5 + (uint64_t)t->arity * 8;
            for (int j = 0; j < t->arity; ++j) h = fp_xword(h, t->ids[j][i + k]);
            out[k] = fp_fastdiv_rem(fp_xfinal(h), fd);
        }
    } else if (t->alg == FP_MUR32) {
        /* u32 hash: buckets > UINT32_MAX are a no-op; keep 32-bit reciprocal path fast. */
        const uint64_t *in = t->ids[0] + i;
        uint64_t *out = t->out + i;
        bool use_mask = t->buckets > UINT32_MAX || !t->buckets || fp_pow2(t->buckets);
        uint32_t seed = (uint32_t)t->seed, d = (uint32_t)t->buckets;
        uint32_t sm = t->buckets > UINT32_MAX ? UINT32_MAX : (d - 1);
        uint32_t reciprocal = use_mask ? 0 : (uint32_t)((UINT64_C(1) << 32) / d);
        size_t k = 0;
#if defined(__AVX512F__)
        size_t n16 = n & ~(size_t)15;
        __m512i vm = fp_v32(sm), vd = fp_v32(d), vr = fp_v32(reciprocal);
        for (; k < n16; k += 16) {
            __m512i h = fp_hash_m32x16(in + k, seed);
            h = use_mask ? _mm512_and_si512(h, vm) : fp_m32_rem(h, vd, vr);
            _mm512_storeu_si512(out + k, _mm512_cvtepu32_epi64(_mm512_castsi512_si256(h)));
            _mm512_storeu_si512(out + k + 8, _mm512_cvtepu32_epi64(_mm512_extracti64x4_epi64(h, 1)));
        }
#elif defined(__AVX2__)
        size_t n8 = n & ~(size_t)7;
        __m256i vm = fp_v32(sm), vd = fp_v32(d), vr = fp_v32(reciprocal);
        for (; k < n8; k += 8) {
            __m256i h = fp_hash_m32x8(in + k, seed);
            h = use_mask ? _mm256_and_si256(h, vm) : fp_m32_rem(h, vd, vr);
            _mm256_storeu_si256((__m256i *)(void *)(out + k), _mm256_cvtepu32_epi64(_mm256_castsi256_si128(h)));
            _mm256_storeu_si256((__m256i *)(void *)(out + k + 4), _mm256_cvtepu32_epi64(_mm256_extracti128_si256(h, 1)));
        }
#endif
        for (; k < n; ++k) {
            uint32_t h = (uint32_t)fp_hash_id(FP_MUR32, in[k], seed);
            if (use_mask) {
                out[k] = h & sm;
            } else {
                uint32_t q = (uint32_t)(((uint64_t)h * reciprocal) >> 32);
                uint32_t r = h - q * d;
                out[k] = r >= d ? r - d : r;
            }
        }
    } else {
        const FpFastDiv fd = t->fd;
        const uint64_t *in = t->ids[0] + i;
        uint64_t *out = t->out + i;
        const uint64_t seed = t->seed;
        const FpHash alg = t->alg;
        size_t k = 0;
#if defined(__AVX512F__)
        size_t n8 = n & ~(size_t)7;
        if (fd.pow2) {
            __m512i mask = fp_v64(t->buckets - 1);
            for (; k < n8; k += 8) {
                __m512i h = fp_hash8(alg, in + k, seed);
                _mm512_storeu_si512(out + k, _mm512_and_si512(h, mask));
            }
        } else {
            __m512i vd = fp_v64(fd.d), vm = fp_v64(fd.m), vm_hi = _mm512_srli_epi64(vm, 32);
            for (; k < n8; k += 8) {
                __m512i h = fp_hash8(alg, in + k, seed);
                _mm512_storeu_si512(out + k, fp_vfastdiv_rem8(h, vd, vm, vm_hi, fd.shift));
            }
        }
#endif
        for (; k < n; ++k) out[k] = fp_fastdiv_rem(fp_hash_id(alg, in[k], seed), fd);
    }
}

typedef struct {
    RtState *st;
    bool batch;
    const uint64_t *regs;
    int cur;
    uint64_t *out;
    char *code, *err;
    size_t errsz;
} FpRpc;

static int fp_alloc(const FpRpc *r, RtDtype dt, int64_t n) {
    int slot = rt_alloc_slot_ex(r->st, dt, n, false, r->out, r->err, r->errsz);
    if (slot < 0) strcpy(r->code, "ERR_ALLOC");
    return slot;
}

static inline bool fp_err(const FpRpc *r, const char *c, const char *m) {
    return rt_op_err(r->code, r->err, r->errsz, c, m);
}

static inline void fp_drop_slot(const FpRpc *r, int slot) {
    rt_free_slot_idx(r->st, slot);
    *r->out = 0;
}

static bool fp_vocab_build(const FpRpc *r, const RtSlot *ids, const RtSlot *counts, int64_t min_count) {
    const int64_t n = ids->numel;
    int64_t eligible = min_count <= 1 ? n : 0;
    const int64_t *freq = counts ? counts->host_ptr : NULL;
    if (freq) {
        eligible = 0;
        for (int64_t i = 0; i < n; ++i) {
            if (freq[i] < 0) return fp_err(r, "ERR_INVALID_ARG", "negative vocab count");
            if (freq[i] >= min_count) ++eligible;
        }
    }
    int64_t cap = w7fp_table_capacity(eligible, 16, (w7fi)(RT_MAX_SLOT_BYTES - 16));
    if (cap <= 0) return fp_err(r, "ERR_INVALID_ARG", "vocab table exceeds slot limit");
    int slot = rt_alloc_slot(r->st, DT_U64, 2 + 2 * cap, r->out, r->err, r->errsz);
    if (slot < 0) return rt_op_err(r->code, NULL, 0, "ERR_ALLOC", "");
    uint64_t *base = r->st->slots[slot].host_ptr, *restrict table = base + 2, count = 0;
    const uint64_t *restrict keys = ids->host_ptr;
    const int64_t *restrict freq_r = freq;
    const size_t mask = (size_t)cap - 1;
    for (int64_t i = 0; i < n; ++i) {
        if ((freq_r ? freq_r[i] : 1) < min_count) continue;
        uint64_t x = keys[i];
        size_t p = (size_t)fp_mix64(x) & mask;
        while (table[2 * p + 1] && table[2 * p] != x) p = (p + 1) & mask;
        if (!table[2 * p + 1]) {
            table[2 * p] = x;
            table[2 * p + 1] = ++count;
        }
    }
    base[0] = FP_VOCAB_MAGIC;
    base[1] = count;
    r->st->slots[slot].is_vocab = true;
    return true;
}

typedef struct {
    const uint64_t *ids, *table;
    uint64_t *out;
    size_t n, cap;
    uint64_t count, seed, oov;
    atomic_bool invalid;
} FpVocabTask;

static inline FP_ALWAYS_INLINE bool fp_vocab_probe_one(
    const uint64_t *restrict table, size_t cap, size_t mask,
    uint64_t count, uint64_t seed, FpFastDiv fd, uint64_t x, size_t p, uint64_t *restrict out) {
    uint64_t y = 0;
    size_t probes = 0;
    do {
        y = table[2 * p + 1];
        if (y - 1 >= count || table[2 * p] == x) break;
        p = (p + 1) & mask;
    } while (++probes < cap);
    if (y > count || probes == cap) return false;
    *out = y ? y - 1 : count + fp_fastdiv_rem(fp_hash_id(FP_XXH64, x, seed), fd);
    return true;
}

#if defined(__AVX512F__)
static inline FP_ALWAYS_INLINE bool fp_vocab_probe8(
    const uint64_t *restrict table, size_t cap, size_t mask, uint64_t count, uint64_t seed,
    FpFastDiv fd, const uint64_t *restrict ids, uint64_t *restrict out, const uint64_t *restrict pos) {
    for (int k = 0; k < 8; ++k) {
        if (!fp_vocab_probe_one(table, cap, mask, count, seed, fd, ids[k], (size_t)pos[k], &out[k])) return false;
    }
    return true;
}
#endif

static void fp_vocab_worker(void *ctx, int tid, int nt) {
    FpVocabTask *t = ctx;
    size_t i = fp_split(t->n, tid, nt), end = fp_split(t->n, tid + 1, nt);
    if (i >= end) return;
    const uint64_t *restrict table = t->table;
    const size_t cap = t->cap, mask = cap - 1;
    const uint64_t count = t->count, seed = t->seed;
    FpFastDiv fd = fp_fastdiv_init(t->oov);
#if defined(__AVX512F__)
    const __m512i vmask = fp_v64((uint64_t)mask);
    if (end - i >= 16) {
        uint64_t cur_pos[8], nxt_pos[8];
        _mm512_storeu_si512(cur_pos, _mm512_and_si512(fp_vmix64(_mm512_loadu_si512(t->ids + i)), vmask));
        for (int k = 0; k < 8; ++k) _mm_prefetch((const char *)(table + 2 * (size_t)cur_pos[k]), _MM_HINT_T0);
        for (; i + 16 <= end; i += 8) {
            _mm512_storeu_si512(nxt_pos, _mm512_and_si512(fp_vmix64(_mm512_loadu_si512(t->ids + i + 8)), vmask));
            for (int k = 0; k < 8; ++k) _mm_prefetch((const char *)(table + 2 * (size_t)nxt_pos[k]), _MM_HINT_T0);
            if (!fp_vocab_probe8(table, cap, mask, count, seed, fd, t->ids + i, t->out + i, cur_pos)) goto fail;
            memcpy(cur_pos, nxt_pos, sizeof(cur_pos));
        }
        if (!fp_vocab_probe8(table, cap, mask, count, seed, fd, t->ids + i, t->out + i, cur_pos)) goto fail;
        i += 8;
    }
#endif
    for (; i < end; ++i) {
        uint64_t x = t->ids[i];
        if (!fp_vocab_probe_one(table, cap, mask, count, seed, fd, x, (size_t)fp_mix64(x) & mask, &t->out[i])) goto fail;
    }
    return;
fail:
    atomic_store_explicit(&t->invalid, true, memory_order_relaxed);
}

typedef struct {
    const float *in;
    FpStats *chunks;
    size_t n, nchunks;
} FpStatsTask;

/* Native non-contracted hardware-FP Welford chunk worker (preserves caller FP env & native throughput). */
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC push_options
#pragma GCC optimize ("fp-contract=off")
#endif
static void fp_stats_worker(void *ctx, int tid, int nt) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    const FpStatsTask *t = ctx;
    for (size_t c = (size_t)tid; c < t->nchunks; c += (size_t)nt) {
        FpStats s = {0, 0, 0, INFINITY, -INFINITY};
        size_t begin = c * FP_STATS_CHUNK, end = t->n - begin;
        if (end > FP_STATS_CHUNK) end = FP_STATS_CHUNK;
        for (size_t i = 0; i < end; ++i) {
            double x = t->in[begin + i];
            if (!isfinite(x)) continue;
            double delta = x - s.mean;
            s.mean += delta / (double)++s.count;
            s.m2 += delta * (x - s.mean);
            if (x < s.min) s.min = x;
            if (x > s.max) s.max = x;
        }
        t->chunks[c] = s;
    }
}

static void fp_stats_merge_native(const FpStats *chunks, size_t nc, double vals[5]) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    FpStats s = {0, 0, 0, NAN, NAN};
    for (size_t i = 0; i < nc; ++i) {
        FpStats b = chunks[i];
        if (!b.count) continue;
        if (!s.count) { s = b; continue; }
        uint64_t count = s.count + b.count;
        double d = b.mean - s.mean, w = (double)b.count / (double)count;
        s.mean += d * w;
        s.m2 += b.m2 + d * d * (double)s.count * w;
        s.count = count;
        if (b.min < s.min) s.min = b.min;
        if (b.max > s.max) s.max = b.max;
    }
    vals[0] = (double)s.count;
    vals[1] = s.mean;
    vals[2] = s.m2;
    vals[3] = s.min;
    vals[4] = s.max;
}

typedef struct {
    const float *in[FP_DENSE_MAX_COLS];
    FpDenseCol cfg[FP_DENSE_MAX_COLS];
    float *out;
    size_t n, cols;
    atomic_bool invalid;
} FpDenseTask;

static inline bool fp_dense_scalar_one(float v, FpDenseCol c, float *out) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    double x = v;
    if (!isfinite(x)) x = c.fill;
    if (x < c.lo) x = c.lo;
    if (x > c.hi) x = c.hi;
    if (c.log) x = fp_log1p_f64(x > 0.0 ? x : 0.0);
    if (c.norm) x = (x - c.center) / c.denom;
    if (!isfinite(x) || x > FLT_MAX || x < -FLT_MAX) return false;
    *out = (float)x;
    return true;
}

static void fp_dense_worker(void *ctx, int tid, int nt) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    FpDenseTask *t = ctx;
    size_t begin = fp_split(t->n, tid, nt), end = fp_split(t->n, tid + 1, nt);
    const size_t cols = t->cols;
#if defined(__AVX512F__)
    enum { DBLK = 64 };
    _Alignas(64) float colbuf[FP_DENSE_MAX_COLS][DBLK];
    const __m512d vzero = _mm512_setzero_pd(), vflt_max = _mm512_set1_pd((double)FLT_MAX), vflt_neg = _mm512_set1_pd(-(double)FLT_MAX);
    const __m512i vabs_mask = _mm512_set1_epi64(INT64_C(0x7fffffffffffffff)), vinf_bits = _mm512_set1_epi64(INT64_C(0x7ff0000000000000));
    for (size_t i0 = begin; i0 < end; i0 += DBLK) {
        size_t cnt = end - i0;
        if (cnt > DBLK) cnt = DBLK;
        size_t full8 = cnt & ~(size_t)7;
        for (size_t j = 0; j < cols; ++j) {
            const FpDenseCol c = t->cfg[j];
            const float *src = t->in[j] + i0;
            float *dst = colbuf[j];
            const __m512d vfill = _mm512_set1_pd(c.fill), vlo = _mm512_set1_pd(c.lo), vhi = _mm512_set1_pd(c.hi);
            const __m512d vcen = _mm512_set1_pd(c.center), vden = _mm512_set1_pd(c.denom);
            for (size_t r = 0; r < full8; r += 8) {
                __m512d x = _mm512_cvtps_pd(_mm256_loadu_ps(src + r));
                /* Bitmask exponent test: avoids (+/-Inf - +/-Inf) FE_INVALID trap. */
                __mmask8 fin = _mm512_cmplt_epu64_mask(
                    _mm512_and_si512(_mm512_castpd_si512(x), vabs_mask), vinf_bits);
                x = _mm512_mask_mov_pd(vfill, fin, x);
                x = _mm512_mask_mov_pd(x, _mm512_cmp_pd_mask(x, vlo, _CMP_LT_OQ), vlo);
                x = _mm512_mask_mov_pd(x, _mm512_cmp_pd_mask(x, vhi, _CMP_GT_OQ), vhi);
                if (c.log) {
                    __m512d xpos = _mm512_mask_mov_pd(vzero, _mm512_cmp_pd_mask(x, vzero, _CMP_GT_OQ), x);
                    x = fp_vlog1p_pd(xpos);
                }
                if (c.norm) x = _mm512_div_pd(_mm512_sub_pd(x, vcen), vden);
                __mmask8 ok = (__mmask8)(_mm512_cmp_pd_mask(x, vflt_neg, _CMP_GE_OQ) &
                                         _mm512_cmp_pd_mask(x, vflt_max, _CMP_LE_OQ));
                if (__builtin_expect(ok != 0xFFu, 0)) {
                    atomic_store_explicit(&t->invalid, true, memory_order_relaxed);
                    return;
                }
                _mm256_store_ps(dst + r, _mm512_cvtpd_ps(x));
            }
            for (size_t r = full8; r < cnt; ++r) {
                if (!fp_dense_scalar_one(src[r], c, &dst[r])) {
                    atomic_store_explicit(&t->invalid, true, memory_order_relaxed);
                    return;
                }
            }
        }
        /* Transpose colbuf[cols][cnt] -> t->out[(i0+r)*cols + j]. */
        float *out_base = t->out + i0 * cols;
        if (cols == 1) {
            memcpy(out_base, colbuf[0], cnt * sizeof(float));
        } else {
            size_t r = 0;
            for (; r + 4 <= cnt; r += 4) {
                float *o0 = out_base + r * cols;
                float *o1 = o0 + cols, *o2 = o1 + cols, *o3 = o2 + cols;
                size_t j = 0;
                for (; j + 4 <= cols; j += 4) {
                    __m128 a = _mm_load_ps(colbuf[j + 0] + r);
                    __m128 b = _mm_load_ps(colbuf[j + 1] + r);
                    __m128 c = _mm_load_ps(colbuf[j + 2] + r);
                    __m128 d = _mm_load_ps(colbuf[j + 3] + r);
                    _MM_TRANSPOSE4_PS(a, b, c, d);
                    _mm_storeu_ps(o0 + j, a);
                    _mm_storeu_ps(o1 + j, b);
                    _mm_storeu_ps(o2 + j, c);
                    _mm_storeu_ps(o3 + j, d);
                }
                for (; j < cols; ++j) {
                    o0[j] = colbuf[j][r + 0];
                    o1[j] = colbuf[j][r + 1];
                    o2[j] = colbuf[j][r + 2];
                    o3[j] = colbuf[j][r + 3];
                }
            }
            for (; r < cnt; ++r) {
                float *orow = out_base + r * cols;
                for (size_t j = 0; j < cols; ++j) orow[j] = colbuf[j][r];
            }
        }
    }
#else
    for (size_t i = begin; i < end; ++i) {
        for (size_t j = 0; j < cols; ++j) {
            if (!fp_dense_scalar_one(t->in[j][i], t->cfg[j], &t->out[i * cols + j])) {
                atomic_store_explicit(&t->invalid, true, memory_order_relaxed);
                return;
            }
        }
    }
#endif
}
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC pop_options
#endif

/* LIST_SLICE: slice then optionally dedup in encounter order; returns packed i64 [offsets, values]. */
typedef struct {
    const int64_t *o;
    const uint64_t *v;
    uint8_t *small_lens;
    uint64_t *out_packed;
    size_t rows, limit;
    bool last;
    int mode; /* 0=copy, 3=dedup, 4=pack */
    uint64_t *scratch_vals, *row_lens;
    size_t total, packed_n, cap, maxspan;
} FpSliceHdr;

typedef struct {
    FpSliceHdr h;
    size_t up_off[RT_POOL_MAX_THREADS + 1];
    size_t chunk_used[RT_POOL_MAX_THREADS], chunk_dst[RT_POOL_MAX_THREADS];
    atomic_bool oom;
    atomic_bool failed;
} FpSliceTask;

static inline size_t fp_slice_dedup_small(const uint64_t *src, size_t len, uint64_t *dst) {
    if (!len) return 0;
    uint64_t d0 = src[0], d1 = d0, d2 = d0, d3 = d0;
    dst[0] = d0;
    size_t u = 1;
    for (size_t j = 1; j < len; ++j) {
        uint64_t x = src[j];
        if (x == d0 || x == d1 || x == d2 || x == d3) continue;
        if (u > 4) {
            bool dup = false;
            for (size_t k = 4; k < u; ++k) if (dst[k] == x) { dup = true; break; }
            if (dup) continue;
        } else if (u == 1) d1 = x;
        else if (u == 2) d2 = x;
        else if (u == 3) d3 = x;
        dst[u++] = x;
    }
    return u;
}

static inline size_t fp_slice_span(const int64_t *o, size_t i, size_t limit, bool last, size_t *out_s) {
    size_t s = (size_t)o[i], en = (size_t)o[i + 1], len = en - s;
    if (len > limit) {
        len = limit;
        if (last) s = en - len;
    }
    *out_s = s;
    return len;
}

static size_t fp_slice_dedup_rows(
    const int64_t *o, const uint64_t *v, FpSeen *seen, uint64_t *dst, uint64_t *row_out,
    size_t limit, size_t cap, bool last, bool prefix_mode, size_t begin, size_t end) {
    size_t used = 0;
    const size_t mask = cap ? (cap - 1) : 0;
    for (size_t i = begin; i < end; ++i) {
        size_t s = 0, len = fp_slice_span(o, i, limit, last, &s), prev = used;
        if (len <= 1) {
            if (len) dst[used++] = v[s];
        } else if (len <= 16) {
            used += fp_slice_dedup_small(v + s, len, dst + used);
        } else {
            size_t stamp = (i - begin) + 1;
            for (size_t j = 0; j < len; ++j) {
                uint64_t x = v[s + j];
                size_t p = (size_t)fp_mix64(x) & mask;
                while (seen[p].stamp == stamp && seen[p].key != x) p = (p + 1) & mask;
                if (seen[p].stamp == stamp) continue;
                seen[p] = (FpSeen){x, stamp};
                dst[used++] = x;
            }
        }
        row_out[i] = prefix_mode ? used : (used - prev);
    }
    return used;
}

static inline size_t fp_split_leaf(size_t n, int tid, int nt) { size_t t = (size_t)tid, d = (size_t)nt; return (n / d) * t + ((n % d) * t) / d; }

static FP_ALIGN64 void fp_slice_small_count_worker(void *ctx, int tid, int nt) {
    FpSliceTask *t = ctx;
    const FpSliceHdr *h = &t->h;
    size_t begin = fp_split_leaf(h->rows, tid, nt), end = fp_split_leaf(h->rows, tid + 1, nt);
    uint64_t tmp[16];
    size_t used = 0;
    for (size_t i = begin; i < end; ++i) {
        size_t s = (size_t)h->o[i], e = (size_t)h->o[i + 1], len = e - s;
        if (len > h->limit) { len = h->limit; if (h->last) s = e - len; }
        size_t u = (len <= 1) ? len : fp_slice_dedup_small(h->v + s, len, tmp);
        h->small_lens[i] = (uint8_t)u;
        used += u;
    }
    t->chunk_used[tid] = used;
}

static FP_ALIGN64 void fp_slice_small_write_worker(void *ctx, int tid, int nt) {
    const FpSliceTask *t = ctx;
    const FpSliceHdr *h = &t->h;
    size_t begin = fp_split_leaf(h->rows, tid, nt), end = fp_split_leaf(h->rows, tid + 1, nt);
    size_t off = t->chunk_dst[tid];
    uint64_t *out_off = h->out_packed;
    uint64_t *out_vals = h->out_packed + h->rows + 1;
    for (size_t i = begin; i < end; ++i) {
        size_t s = (size_t)h->o[i], e = (size_t)h->o[i + 1], len = e - s;
        if (len > h->limit) { len = h->limit; if (h->last) s = e - len; }
        size_t u = h->small_lens[i];
        if (u == len) {
            for (size_t j = 0; j < len; ++j) out_vals[off + j] = h->v[s + j];
        } else {
            fp_slice_dedup_small(h->v + s, len, out_vals + off);
        }
        off += u;
        out_off[i + 1] = off;
    }
}

static void fp_slice_worker(void *ctx, int tid, int nt) {
    FpSliceTask *t = ctx;
    const FpSliceHdr *h = &t->h;
    const int64_t *restrict o = h->o;
    const uint64_t *restrict v = h->v;
    size_t rows = h->rows, limit = h->limit, b = fp_split(rows, tid, nt), e = fp_split(rows, tid + 1, nt);
    bool last = h->last;
    if (h->mode == 0) {
        uint64_t *restrict packed = h->out_packed, *dst = packed + rows + 1;
        for (size_t i = b; i < e; ++i) {
            size_t s = 0, len = fp_slice_span(o, i, limit, last, &s);
            if (len) memcpy(dst + packed[i], v + s, len * sizeof(uint64_t));
        }
    } else if (h->mode == 3) {
        FpSeen *seen = h->maxspan > 16 ? calloc(h->cap, sizeof(*seen)) : NULL;
        if (h->maxspan > 16 && !seen) {
            atomic_store_explicit(&t->oom, true, memory_order_relaxed);
            return;
        }
        t->chunk_used[tid] = fp_slice_dedup_rows(o, v, seen, h->scratch_vals + t->up_off[tid],
                                                 h->row_lens, limit, h->cap, last, false, b, e);
        free(seen);
    } else {
        w7fi p_n = (w7fi)(h->packed_n * 8), r_n = (w7fi)(rows * 8);
        if (!w7fp_slice_pack_range(FP_SC(h->row_lens, r_n), FP_SC(h->scratch_vals, h->total * 8),
                                   FP_SM(h->out_packed, p_n), (w7fi)rows, (w7fi)b, (w7fi)e,
                                   (w7fi)t->chunk_dst[tid], (w7fi)t->up_off[tid], (w7fi)t->chunk_used[tid])) {
            atomic_store_explicit(&t->failed, true, memory_order_relaxed);
        } else if (t->chunk_used[tid] > 0) {
            memcpy(h->out_packed + rows + 1 + t->chunk_dst[tid],
                   h->scratch_vals + t->up_off[tid],
                   t->chunk_used[tid] * sizeof(uint64_t));
        }
    }
}

static inline void fp_slice_dispatch(RtState *st, int nt, RtPoolTaskFn fn, FpSliceTask *task) {
    if (nt > 1) rt_pool_run(&st->pool, nt, fn, task);
    else fn(task, 0, 1);
}

static bool fp_list_slice(const FpRpc *r, const RtSlot *vals, const RtSlot *off, size_t limit,
                          bool last, bool unique) {
    RtState *st = r->st;
    const int64_t *o = off->host_ptr;
    size_t rows = (size_t)off->numel - 1, total = 0, maxspan = 0;
    for (size_t i = 0; i < rows; ++i) {
        size_t len = (size_t)(o[i + 1] - o[i]);
        if (len > limit) len = limit;
        total += len;
        if (len > maxspan) maxspan = len;
    }
    int64_t pl[4] = {0};
    w7fi prc = 0;
    for (int pass = 0; pass < 2; ++pass) {
        int nth = st->pool.initialized ? st->pool.nthreads : 0;
        prc = w7fp_slice_plan((w7fi)rows, (w7fi)total, (w7fi)maxspan, unique ? 1 : 0,
                              nth, RT_POOL_MAX_THREADS, (w7fi)RT_MAX_SLOT_BYTES, FP_SM(pl, sizeof(pl)));
        if (prc != 2) break;
        rt_pool_init(&st->pool);
    }
    if (prc == 0) return fp_err(r, "ERR_INVALID_ARG", "slice exceeds slot limit");
    size_t cap = (size_t)pl[0], cells = (size_t)pl[1];
    int nt = (int)pl[2], path = (int)pl[3];
    const uint64_t *v = vals->host_ptr;

    if (path == 0) {
        int slot = fp_alloc(r, DT_I64, (int64_t)cells);
        if (slot < 0) return false;
        uint64_t *packed = st->slots[slot].host_ptr;
        if (total == (size_t)o[rows]) {
            memcpy(packed, o, (rows + 1) * sizeof(uint64_t));
            if (total > 0) memcpy(packed + rows + 1, v, total * sizeof(uint64_t));
            return true;
        }
        packed[0] = 0;
        size_t acc = 0;
        for (size_t i = 0; i < rows; ++i) {
            size_t len = (size_t)(o[i + 1] - o[i]);
            if (len > limit) len = limit;
            acc += len;
            packed[i + 1] = acc;
        }
        if (total > 0) {
            FpSliceTask task;
            task.h = (FpSliceHdr){.o = o, .v = v, .out_packed = packed, .rows = rows, .limit = limit, .last = last};
            fp_run(st, rows, 4096, fp_slice_worker, &task);
        }
        return true;
    }
    /* Path 1: zero-scratch two-pass dedup (maxspan<=16); Path 2: parallel hash-dedup + pack. */
    if (path == 1 || path == 2) {
        FpSliceTask task;
        task.h = (FpSliceHdr){.o = o, .v = v, .rows = rows, .total = total,
                              .limit = limit, .cap = cap, .maxspan = maxspan, .last = last};
        atomic_init(&task.oom, false);
        atomic_init(&task.failed, false);
        const char *ec = NULL, *em = NULL;
        int slot = -1;
        if (path == 1) {
            task.h.small_lens = malloc(rows);
            if (!task.h.small_lens) goto par_oom;
        } else {
            task.h.scratch_vals = total ? malloc(total * sizeof(uint64_t)) : NULL;
            task.h.row_lens = malloc(rows * sizeof(uint64_t));
            if ((total && !task.h.scratch_vals) || !task.h.row_lens) goto par_oom;
            if (!w7fp_slice_up_offs(FP_SC(o, off->nbytes), (w7fi)rows, (w7fi)limit,
                                    (w7fi)nt, FP_SM(task.up_off, (size_t)(nt + 1) * sizeof(size_t)))) {
                ec = "ERR_INVALID_ARG";
                em = "slice offsets invalid";
                goto par_done;
            }
        }
        task.h.mode = 3;
        if (path == 1) fp_slice_dispatch(st, nt, fp_slice_small_count_worker, &task);
        else fp_slice_dispatch(st, nt, fp_slice_worker, &task);
        if (atomic_load_explicit(&task.oom, memory_order_relaxed)) {
            ec = "ERR_ALLOC";
            em = "slice set allocation failed";
            goto par_done;
        }
        size_t used = 0;
        for (int t = 0; t < nt; ++t) {
            task.chunk_dst[t] = used;
            used += task.chunk_used[t];
        }
        task.h.packed_n = rows + 1 + used;
        slot = fp_alloc(r, DT_I64, (int64_t)task.h.packed_n);
        if (slot >= 0) {
            task.h.out_packed = st->slots[slot].host_ptr;
            task.h.out_packed[0] = 0;
            task.h.mode = 4;
            if (path == 1) fp_slice_dispatch(st, nt, fp_slice_small_write_worker, &task);
            else fp_slice_dispatch(st, nt, fp_slice_worker, &task);
            if (atomic_load_explicit(&task.failed, memory_order_relaxed)) {
                fp_drop_slot(r, slot);
                slot = -1;
                goto par_fail;
            }
        }
        goto par_done;
    par_oom:
        ec = "ERR_ALLOC";
        em = "slice scratch allocation failed";
        goto par_done;
    par_fail:
        ec = "ERR_INVALID_ARG";
        em = "slice dedup failed";
    par_done:
        free(task.h.small_lens);
        free(task.h.scratch_vals);
        free(task.h.row_lens);
        return ec ? fp_err(r, ec, em) : (slot >= 0);
    }
    FpSeen *seen = maxspan > 16 ? calloc(cap, sizeof(*seen)) : NULL;
    if (maxspan > 16 && !seen) return fp_err(r, "ERR_ALLOC", "slice set allocation failed");
    uint64_t *packed = malloc(cells * sizeof(uint64_t));
    if (!packed) {
        free(seen);
        return fp_err(r, "ERR_ALLOC", "slice scratch allocation failed");
    }
    packed[0] = 0;
    size_t used = fp_slice_dedup_rows(o, v, seen, packed + rows + 1, packed + 1,
                                      limit, cap, last, true, 0, rows);
    cells = rows + 1 + used;
    int slot = fp_alloc(r, DT_I64, (int64_t)cells);
    if (slot >= 0) memcpy(st->slots[slot].host_ptr, packed, cells * sizeof(*packed));
    free(packed);
    free(seen);
    return slot >= 0;
}

static inline bool fp_verb(const char *v) {
    return w7fp_verb_id(FP_SC(v, fp_strnlen(v, 32))) != 0;
}

static RtSlot *fp_ref(const FpRpc *r, const char *tok) {
    uint64_t h;
    if (!resolve_ref(r->st, tok, r->batch, r->regs, r->cur, &h, r->code, r->err, r->errsz)) return NULL;
    RtSlot *s = rt_lookup_handle(r->st, h);
    if (!s) fp_err(r, "ERR_STALE_HANDLE", "stale feature buffer");
    return s;
}

/* Small host operands use ordinary batch registers (last-use recycling + rollback). */
static bool fp_load_feature(const FpRpc *r, char **s, int nt) {
    RtDtype dt = DT_F32;
    int64_t n = 0;
    if (nt < 3 || !rt_parse_dtype(s[1], &dt) || !rt_parse_i64(s[2], &n))
        return fp_err(r, "ERR_PARSE", "invalid batch feature payload header");
    int64_t hex_len = (nt == 4) ? (int64_t)fp_strnlen(s[3], 8193) : 0;
    int64_t bytes = w7fp_load_feature_check(r->batch ? 1 : 0, (int64_t)dt, n, nt, hex_len);
    if (bytes == -1) return fp_err(r, "ERR_PARSE", "invalid batch feature payload header");
    if (bytes < 0) return fp_err(r, "ERR_PARSE", "invalid batch feature payload length");
    int slot = fp_alloc(r, dt, n);
    if (slot < 0) return false;
    if (bytes != 0 && w7fp_hex_decode(FP_SC(s[3], bytes * 2), FP_SM(r->st->slots[slot].host_ptr, bytes), bytes) == 0) {
        fp_drop_slot(r, slot);
        return fp_err(r, "ERR_PARSE", "invalid batch feature payload byte");
    }
    return true;
}

static bool fp_hash_parse(const char *s, const char *seed, FpHash *alg, uint64_t *out_seed) {
    if (!rt_parse_u64(seed, out_seed)) return false;
    int64_t id = w7fp_parse_hash_alg(FP_SC(s, fp_strnlen(s, 32)), (w7fi)*out_seed);
    if (id < 0) return false;
    *alg = (FpHash)id;
    return true;
}

/* HASH_IDS | HASH_BYTES | HASH_BUCKET | HASHED_CROSS dispatch. */
static bool fp_exec_hash(const FpRpc *r, char **s, int nt, int64_t vid) {
    FpHashTask t = {0};
    if (vid == 4) {
        if (nt < 5 || !rt_parse_u64(s[1], &t.seed) || !rt_parse_u64(s[2], &t.buckets)) goto parse;
    } else {
        if (nt < 4 || !fp_hash_parse(s[1], s[2], &t.alg, &t.seed) || (vid == 3 && !rt_parse_u64(s[3], &t.buckets))) goto parse;
    }
    int64_t hp[3] = {0};
    int64_t prc = w7fp_hash_plan(vid, nt, (w7fi)t.buckets, FP_SM(hp, sizeof(hp)));
    if (prc == 0) goto parse;
    if (prc < 0) goto invalid;
    int first = (int)hp[1];
    if (hp[0] == 2) {
        t.arity = (int)hp[2];
        for (int i = 0; i < t.arity; ++i) {
            RtSlot *col = fp_ref(r, s[first + i]);
            if (!col) return false;
            if (col->dtype != DT_I64 || (i && t.n != (size_t)col->numel)) goto invalid;
            t.n = (size_t)col->numel;
            t.ids[i] = col->host_ptr;
        }
    } else {
        RtSlot *a = fp_ref(r, s[first]);
        if (!a) return false;
        if (hp[0] == 1) {
            RtSlot *b = fp_ref(r, s[first + 1]);
            if (!b) return false;
            if (b->dtype != DT_U8 || !fp_offsets_ok(a, b->numel)) goto invalid;
            t.n = (size_t)a->numel - 1;
            t.off = a->host_ptr;
            t.bytes = b->host_ptr;
        } else {
            if (a->dtype != DT_I64) goto invalid;
            t.n = (size_t)a->numel;
            t.ids[0] = a->host_ptr;
        }
    }
    int slot = fp_alloc(r, t.buckets ? DT_I64 : DT_U64, (int64_t)t.n);
    if (slot < 0) return false;
    t.out = r->st->slots[slot].host_ptr;
    if (t.off || t.arity > 1 || t.alg != FP_MUR32) t.fd = fp_fastdiv_init(t.buckets);
    fp_run(r->st, t.n, 4096, fp_hash_worker, &t);
    return true;
parse:
    return fp_err(r, "ERR_PARSE", "invalid hash arguments or seed");
invalid:
    return fp_err(r, "ERR_INVALID_ARG", "invalid hash dtype, offsets, shape or buckets");
}

static bool fp_exec(const FpRpc *r, char **s, int nt) {
    RtState *st = r->st;
    if (st->is_cuda) return fp_err(r, "ERR_INVALID_ARG", "feature preprocessing requires CPU backend");
    int64_t vid = w7fp_verb_id(FP_SC(s[0], fp_strnlen(s[0], 32)));
    if (vid >= 1 && vid <= 4) return fp_exec_hash(r, s, nt, vid);
    if (vid == 11) return fp_load_feature(r, s, nt);
    if (vid == 7) {
        if (nt < 3 || nt - 2 > FP_DENSE_MAX_COLS) goto parse;
        RtSlot *cfg = fp_ref(r, s[1]);
        if (!cfg) return false;
        if (cfg->dtype != DT_F64 || cfg->numel != (nt - 2) * 8) goto invalid;
        const double *d = cfg->host_ptr;
        FpDenseTask t = {.cols = (size_t)(nt - 2), .invalid = ATOMIC_VAR_INIT(false)};
        /* Native hardware-FP config validation preserves caller rounding mode & DAZ/FTZ semantics. */
        for (size_t i = 0; i < t.cols; ++i, d += 8) {
            RtSlot *a = fp_ref(r, s[i + 2]);
            if (!a) return false;
            if (a->dtype != DT_F32 || (i && t.n != (size_t)a->numel)) goto invalid;
            t.n = (size_t)a->numel;
            t.in[i] = a->host_ptr;
            for (size_t j = 0; j < 8; ++j) if (!isfinite(d[j])) goto invalid;
            if (d[1] > d[2] || (d[3] != 0 && d[3] != 1) || (d[4] != 0 && d[4] != 1 && d[4] != 2) ||
                d[7] <= 0 || (d[4] == 1 && d[6] < 0) || (d[4] == 2 && d[6] < d[5])) goto invalid;
            double scale = d[4] == 2 ? d[6] - d[5] : d[6];
            if (!isfinite(scale)) goto invalid;
            t.cfg[i] = (FpDenseCol){d[0], d[1], d[2], d[5], scale < d[7] ? d[7] : scale, d[3] != 0, d[4] != 0};
        }
        int64_t cells;
        if (__builtin_mul_overflow((int64_t)t.n, (int64_t)t.cols, &cells) ||
            (uint64_t)cells > RT_MAX_SLOT_BYTES / sizeof(float)) goto invalid;
        int slot = fp_alloc(r, DT_F32, cells);
        if (slot < 0) return false;
        t.out = st->slots[slot].host_ptr;
        fp_run(st, t.n, 1024, fp_dense_worker, &t);
        if (atomic_load_explicit(&t.invalid, memory_order_relaxed)) {
            fp_drop_slot(r, slot);
            return fp_err(r, "ERR_INVALID_ARG", "dense output exceeds finite f32 range");
        }
        return true;
    }
    if (vid == 8 || vid == 9) {
        bool quant = (vid == 9);
        uint64_t k = 0;
        if (nt != (quant ? 3 : 2) || (quant && !rt_parse_u64(s[2], &k))) goto parse;
        if (quant && (!k || k > INT32_MAX)) goto invalid;
        RtSlot *a = fp_ref(r, s[1]);
        if (!a) return false;
        if (a->dtype != DT_F32) goto invalid;
        /* Interior edges at sorted[floor(i*n/k)] for i=1..k-1, skipping repeated
         * edges. Sample selection is left to the caller. Nonfinite samples are ignored. */
        if (quant) {
            if (k == 1 || a->numel == 0) return fp_alloc(r, DT_F32, 0) >= 0;
            float *buf = ((uint64_t)a->nbytes <= SIZE_MAX / 2) ? malloc(a->nbytes * 2) : NULL;
            if (!buf) return fp_err(r, "ERR_ALLOC", "quantile scratch allocation failed");
            uint64_t hist[4 * 256];
            w7fi m = w7fp_quantiles_extract(FP_SC(a->host_ptr, a->nbytes), FP_SM(buf, a->nbytes),
                                            FP_SM(buf + a->numel, a->nbytes), FP_SM(hist, sizeof(hist)),
                                            a->numel, (w7fi)k, (w7fi)fp_daz_enabled());
            int slot = m >= 0 ? fp_alloc(r, DT_F32, m) : -1;
            if (slot >= 0 && m > 0) memcpy(st->slots[slot].host_ptr, buf, (size_t)m * sizeof(*buf));
            free(buf);
            if (m < 0) goto invalid;
            return slot >= 0;
        }
        size_t n = (size_t)a->numel, nc = (n + FP_STATS_CHUNK - 1) / FP_STATS_CHUNK;
        FpStats *chunks = nc ? calloc(nc, sizeof(*chunks)) : NULL;
        if (nc && !chunks) return fp_err(r, "ERR_ALLOC", "stats scratch allocation failed");
        FpStatsTask task = {a->host_ptr, chunks, n, nc};
        if (nc) fp_run(st, nc, 1, fp_stats_worker, &task);
        double vals[5];
        fp_stats_merge_native(chunks, nc, vals);
        free(chunks);
        int slot = fp_alloc(r, DT_F64, 5);
        if (slot < 0) return false;
        memcpy(st->slots[slot].host_ptr, vals, sizeof(vals));
        return true;
    }
    if (vid == 5) {
        int64_t min_count;
        if (nt != 4 || !rt_parse_i64(s[3], &min_count)) goto parse;
        RtSlot *v = fp_ref(r, s[1]), *c = NULL;
        if (!v) return false;
        if (strcmp(s[2], "none") != 0 && !(c = fp_ref(r, s[2]))) return false;
        if (v->dtype != DT_I64 || min_count < 0 || (c && (c->dtype != DT_I64 || c->numel != v->numel))) goto invalid;
        return fp_vocab_build(r, v, c, min_count);
    }
    if (vid == 6) {
        uint64_t oov, seed;
        if (nt != 5 || !rt_parse_u64(s[3], &oov) || !rt_parse_u64(s[4], &seed)) goto parse;
        RtSlot *a = fp_ref(r, s[1]), *v = a ? fp_ref(r, s[2]) : NULL;
        if (!v) return false;
        if (a->dtype != DT_I64 || v->dtype != DT_U64 || !v->is_vocab) goto invalid;
        int64_t cap = w7fp_vocab_validate(FP_SC(v->host_ptr, v->nbytes), v->numel, (w7fi)oov);
        if (cap <= 0) goto invalid;
        const uint64_t *p = v->host_ptr;
        int slot = fp_alloc(r, DT_I64, a->numel);
        if (slot < 0) return false;
        FpVocabTask t = {a->host_ptr, p + 2, st->slots[slot].host_ptr, (size_t)a->numel, (size_t)cap,
                         p[1], seed, oov, ATOMIC_VAR_INIT(false)};
        fp_run(st, t.n, 4096, fp_vocab_worker, &t);
        if (atomic_load_explicit(&t.invalid, memory_order_relaxed)) {
            fp_drop_slot(r, slot);
            goto invalid;
        }
        return true;
    }
    if (vid == 10) {
        uint64_t limit, last, unique;
        if (nt != 6 || !rt_parse_u64(s[3], &limit) || !rt_parse_u64(s[4], &last) || !rt_parse_u64(s[5], &unique)) goto parse;
        RtSlot *v = fp_ref(r, s[1]), *o = v ? fp_ref(r, s[2]) : NULL;
        if (!o) return false;
        if (v->dtype != DT_I64 || !fp_offsets_ok(o, v->numel) || last > 1 || unique > 1 || limit > SIZE_MAX) goto invalid;
        return fp_list_slice(r, v, o, (size_t)limit, last, unique);
    }
parse:
    return fp_err(r, "ERR_PARSE", "invalid feature preprocessing arguments");
invalid:
    return fp_err(r, "ERR_INVALID_ARG", "invalid feature dtype, size, or parameter");
}

#undef FP_ALIGN64
#undef FP_ALWAYS_INLINE
#undef FP_NOINLINE_CONST
#undef FP_CONST
#undef FP_SM
#undef FP_SC

#endif
