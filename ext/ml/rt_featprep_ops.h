#ifndef ALIEN_ML_RT_FEATPREP_OPS_H
#define ALIEN_ML_RT_FEATPREP_OPS_H

#if defined(__AVX512F__) || defined(__AVX2__)
#include <immintrin.h>
#endif

/* CPU feature preprocessing. All results use ordinary generation-tagged tensor
 * handles, including the vocabulary table, so FREE and epoch cleanup apply.
 * Hash bytes are interpreted in little-endian order on every host. */

#define FP_P1 UINT64_C(11400714785074694791)
#define FP_P2 UINT64_C(14029467366897019727)
#define FP_P3 UINT64_C(1609587929392839161)
#define FP_P4 UINT64_C(9650029242287828579)
#define FP_P5 UINT64_C(2870177450012600261)
#define FP_M1 UINT64_C(0x87c37b91114253d5)
#define FP_M2 UINT64_C(0x4cf5ad432745937f)
#define FP_F1 UINT64_C(0xff51afd7ed558ccd)
#define FP_F2 UINT64_C(0xc4ceb9fe1a85ec53)

typedef enum { FP_MUR32, FP_MUR128, FP_XXH64 } FpHash;

static inline uint32_t fp_rot32(uint32_t x, unsigned n) { return (x << n) | (x >> (32 - n)); }
static inline uint64_t fp_rot64(uint64_t x, unsigned n) { return (x << n) | (x >> (64 - n)); }

static uint64_t fp_le(const uint8_t *p, size_t n) {
    uint64_t x = 0;
    for (size_t i = 0; i < n; ++i) x |= (uint64_t)p[i] << (8 * i);
    return x;
}

static uint32_t fp_m32_key(uint32_t x) {
    return fp_rot32(x * UINT32_C(0xcc9e2d51), 15) * UINT32_C(0x1b873593);
}

static uint32_t fp_m32_block(uint32_t h, uint32_t x) {
    return fp_rot32(h ^ fp_m32_key(x), 13) * 5 + UINT32_C(0xe6546b64);
}

static uint32_t fp_m32_final(uint32_t h) {
    h = (h ^ (h >> 16)) * UINT32_C(0x85ebca6b);
    h = (h ^ (h >> 13)) * UINT32_C(0xc2b2ae35);
    return h ^ (h >> 16);
}

static uint64_t fp_mix64(uint64_t h) {
    h = (h ^ (h >> 33)) * FP_F1;
    h = (h ^ (h >> 33)) * FP_F2;
    return h ^ (h >> 33);
}

static uint64_t fp_m128_final(uint64_t a, uint64_t b, size_t n) {
    a = (a ^ n) + (b ^ n);
    b = (b ^ n) + a;
    return fp_mix64(a) + fp_mix64(b);
}

static uint64_t fp_xround(uint64_t h, uint64_t key) { return fp_rot64(h + key * FP_P2, 31) * FP_P1; }
static uint64_t fp_xword(uint64_t h, uint64_t key) { return fp_rot64(h ^ fp_xround(0, key), 27) * FP_P1 + FP_P4; }
static uint64_t fp_xfinal(uint64_t h) {
    h = (h ^ (h >> 33)) * FP_P2;
    h = (h ^ (h >> 29)) * FP_P3;
    return h ^ (h >> 32);
}

static uint64_t fp_hash_id(FpHash alg, uint64_t x, uint64_t seed) {
    if (alg == FP_MUR32) return fp_m32_final(fp_m32_block(fp_m32_block((uint32_t)seed, (uint32_t)x), (uint32_t)(x >> 32)) ^ 8);
    if (alg == FP_MUR128) return fp_m128_final(seed ^ (fp_rot64(x * FP_M1, 31) * FP_M2), seed, 8);
    return fp_xfinal(fp_xword(seed + FP_P5 + 8, x));
}

static uint64_t fp_hash_bytes(FpHash alg, const uint8_t *p, size_t n, uint64_t seed) {
    size_t i = 0;
    if (alg == FP_MUR32) {
        uint32_t h = (uint32_t)seed;
        for (; n - i >= 4; i += 4) h = fp_m32_block(h, (uint32_t)fp_le(p + i, 4));
        return fp_m32_final(h ^ fp_m32_key((uint32_t)fp_le(p + i, n - i)) ^ (uint32_t)n);
    }
    if (alg == FP_MUR128) {
        uint64_t a = seed, b = seed;
        for (; n - i >= 16; i += 16) {
            a ^= fp_rot64(fp_le(p + i, 8) * FP_M1, 31) * FP_M2;
            a = (fp_rot64(a, 27) + b) * 5 + UINT32_C(0x52dce729);
            b ^= fp_rot64(fp_le(p + i + 8, 8) * FP_M2, 33) * FP_M1;
            b = (fp_rot64(b, 31) + a) * 5 + UINT32_C(0x38495ab5);
        }
        size_t tail = n - i;
        a ^= fp_rot64(fp_le(p + i, tail < 8 ? tail : 8) * FP_M1, 31) * FP_M2;
        if (tail > 8) b ^= fp_rot64(fp_le(p + i + 8, tail - 8) * FP_M2, 33) * FP_M1;
        return fp_m128_final(a, b, n);
    }
    uint64_t h = seed + FP_P5;
    if (n >= 32) {
        uint64_t v[4] = {seed + FP_P1 + FP_P2, seed + FP_P2, seed, seed - FP_P1};
        for (; n - i >= 32; i += 32)
            for (size_t j = 0; j < 4; ++j) v[j] = fp_xround(v[j], fp_le(p + i + 8 * j, 8));
        h = fp_rot64(v[0], 1) + fp_rot64(v[1], 7) + fp_rot64(v[2], 12) + fp_rot64(v[3], 18);
        for (size_t j = 0; j < 4; ++j) h = (h ^ fp_xround(0, v[j])) * FP_P1 + FP_P4;
    }
    h += n;
    for (; n - i >= 8; i += 8) h = fp_xword(h, fp_le(p + i, 8));
    if (n - i >= 4) {
        h = fp_rot64(h ^ (fp_le(p + i, 4) * FP_P1), 23) * FP_P2 + FP_P3;
        i += 4;
    }
    for (; i < n; ++i) h = fp_rot64(h ^ ((uint64_t)p[i] * FP_P5), 11) * FP_P1;
    return fp_xfinal(h);
}

#if defined(__AVX512F__)
/* One qword per ID for the 64-bit hashes. */
static inline __m512i fp_v64(uint64_t x) {
    int64_t bits;
    memcpy(&bits, &x, sizeof(bits));
    return _mm512_set1_epi64(bits);
}

static inline __m512i fp_vmul64(__m512i x, uint64_t k) {
    __m512i y = fp_v64(k);
#if defined(__AVX512DQ__)
    return _mm512_mullo_epi64(x, y);
#else
    __m512i cross = _mm512_add_epi64(_mm512_mul_epu32(_mm512_srli_epi64(x, 32), y),
                                   _mm512_mul_epu32(x, _mm512_srli_epi64(y, 32)));
    return _mm512_add_epi64(_mm512_mul_epu32(x, y), _mm512_slli_epi64(cross, 32));
#endif
}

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

/* For fixed d, floor(h * floor(2^32/d) / 2^32) is at most one below
 * floor(h/d) for every u32 hash. One unsigned correction gives exact h % d. */
static inline __m512i fp_m32_rem(__m512i h, __m512i d, __m512i reciprocal) {
    __m512i even = _mm512_srli_epi64(_mm512_mul_epu32(h, reciprocal), 32);
    __m512i odd = _mm512_mul_epu32(_mm512_srli_epi64(h, 32), reciprocal);
    __m512i q = _mm512_mask_blend_epi32(0xaaaa, even, odd);
    __m512i r = _mm512_sub_epi32(h, _mm512_mullo_epi32(q, d));
    return _mm512_mask_sub_epi32(r, _mm512_cmp_epu32_mask(r, d, _MM_CMPINT_GE), r, d);
}

static __m512i fp_hash8(FpHash alg, const uint64_t *in, uint64_t seed) {
    __m512i x = _mm512_loadu_si512(in), h;
    if (alg == FP_MUR128) {
        __m512i k = fp_vmul64(_mm512_rol_epi64(fp_vmul64(x, FP_M1), 31), FP_M2);
        __m512i b = fp_v64(seed ^ 8);
        __m512i a = _mm512_add_epi64(_mm512_xor_si512(k, b), b);
        return _mm512_add_epi64(fp_vmix64(a), fp_vmix64(_mm512_add_epi64(b, a)));
    }
    x = fp_vmul64(_mm512_rol_epi64(fp_vmul64(x, FP_P2), 31), FP_P1);
    h = _mm512_xor_si512(fp_v64(seed + FP_P5 + 8), x);
    h = _mm512_add_epi64(fp_vmul64(_mm512_rol_epi64(h, 27), FP_P1), fp_v64(FP_P4));
    h = fp_vmul64(_mm512_xor_si512(h, _mm512_srli_epi64(h, 33)), FP_P2);
    h = fp_vmul64(_mm512_xor_si512(h, _mm512_srli_epi64(h, 29)), FP_P3);
    return _mm512_xor_si512(h, _mm512_srli_epi64(h, 32));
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

static inline bool fp_pow2(uint64_t n) { return n != 0 && (n & (n - 1)) == 0; }
static inline uint64_t fp_bucket(uint64_t h, uint64_t n) {
    return !n ? h : fp_pow2(n) ? h & (n - 1) : h % n;
}

/* Divide work without a potentially overflowing n * tid. */
static inline size_t fp_split(size_t n, int tid, int nt) {
    size_t t = (size_t)tid, d = (size_t)nt;
    return (n / d) * t + ((n % d) * t) / d;
}

static void fp_run(RtState *st, size_t units, size_t grain, RtPoolTaskFn fn, void *ctx) {
    size_t nt = units / grain + (units % grain != 0);
    if (nt > RT_POOL_MAX_THREADS) nt = RT_POOL_MAX_THREADS;
    rt_pool_run(&st->pool, (int)nt, fn, ctx);
}

static bool fp_offsets_ok(const RtSlot *offsets, int64_t len) {
    if (offsets->dtype != DT_I64 || offsets->numel == 0) return false;
    const int64_t *p = offsets->host_ptr;
    if (p[0] != 0 || p[offsets->numel - 1] != len) return false;
    for (int64_t i = 1; i < offsets->numel; ++i)
        if (p[i] < p[i - 1] || p[i] > len) return false;
    return true;
}

typedef struct {
    const uint64_t *ids[3];
    const int64_t *off;
    const uint8_t *bytes;
    uint64_t *out;
    size_t n;
    uint64_t seed, buckets;
    FpHash alg;
    int arity;
} FpHashTask;

static void fp_hash_worker(void *ctx, int tid, int nt) {
    const FpHashTask *t = ctx;
    size_t i = fp_split(t->n, tid, nt), end = fp_split(t->n, tid + 1, nt);
    if (t->bytes) {
        for (; i < end; ++i) {
            size_t start = (size_t)t->off[i], len = (size_t)t->off[i + 1] - start;
            t->out[i] = fp_bucket(fp_hash_bytes(t->alg, t->bytes + start, len, t->seed), t->buckets);
        }
    } else if (t->arity > 1) {
        for (; i < end; ++i) {
            uint64_t h = t->seed + FP_P5 + (uint64_t)t->arity * 8;
            for (int j = 0; j < t->arity; ++j) h = fp_xword(h, t->ids[j][i]);
            t->out[i] = fp_bucket(fp_xfinal(h), t->buckets);
        }
    } else {
#if defined(__AVX512F__) || defined(__AVX2__)
        if (t->alg == FP_MUR32) {
            /* The hash is at most UINT32_MAX; buckets larger than that are
             * a no-op. Widen after masking to keep two sets of dword lanes. */
            uint32_t seed = (uint32_t)t->seed, mask = (uint32_t)(t->buckets - 1);
            bool use_mask = t->buckets > UINT32_MAX || !t->buckets || fp_pow2(t->buckets);
            uint32_t d = (uint32_t)t->buckets;
            uint32_t reciprocal = use_mask ? 0 : (uint32_t)((UINT64_C(1) << 32) / d);
#if defined(__AVX512F__)
            const size_t lanes = 16;
            __m512i vm = fp_v32(t->buckets > UINT32_MAX ? UINT32_MAX : mask);
            __m512i vd = fp_v32(d), vr = fp_v32(reciprocal);
            for (; end - i >= lanes; i += lanes) {
                __m512i h = fp_hash_m32x16(t->ids[0] + i, seed);
                h = use_mask ? _mm512_and_si512(h, vm) : fp_m32_rem(h, vd, vr);
                _mm512_storeu_si512(t->out + i, _mm512_cvtepu32_epi64(_mm512_castsi512_si256(h)));
                _mm512_storeu_si512(t->out + i + 8, _mm512_cvtepu32_epi64(_mm512_extracti64x4_epi64(h, 1)));
            }
#else
            const size_t lanes = 8;
            __m256i vm = fp_v32(t->buckets > UINT32_MAX ? UINT32_MAX : mask);
            __m256i vd = fp_v32(d), vr = fp_v32(reciprocal);
            for (; end - i >= lanes; i += lanes) {
                __m256i h = fp_hash_m32x8(t->ids[0] + i, seed);
                h = use_mask ? _mm256_and_si256(h, vm) : fp_m32_rem(h, vd, vr);
                _mm256_storeu_si256((__m256i *)(void *)(t->out + i), _mm256_cvtepu32_epi64(_mm256_castsi256_si128(h)));
                _mm256_storeu_si256((__m256i *)(void *)(t->out + i + 4), _mm256_cvtepu32_epi64(_mm256_extracti128_si256(h, 1)));
            }
#endif
        }
#endif
#if defined(__AVX512F__)
        else if (t->buckets == 0 || fp_pow2(t->buckets)) {
            __m512i mask = fp_v64(t->buckets - 1);
            for (; end - i >= 8; i += 8) {
                __m512i h = fp_hash8(t->alg, t->ids[0] + i, t->seed);
                _mm512_storeu_si512(t->out + i, _mm512_and_si512(h, mask));
            }
        } else {
            for (; end - i >= 8; i += 8) {
                uint64_t lanes[8];
                _mm512_storeu_si512(lanes, fp_hash8(t->alg, t->ids[0] + i, t->seed));
                for (size_t j = 0; j < 8; ++j) t->out[i + j] = lanes[j] % t->buckets;
            }
        }
#endif
        for (; i < end; ++i) t->out[i] = fp_bucket(fp_hash_id(t->alg, t->ids[0][i], t->seed), t->buckets);
    }
}

/* The table is stored in a u64 tensor: magic, dense count, then (key, index+1)
 * entries. Zero denotes an empty entry; keys use all 64 bits. A type tag keyed
 * by slot generation distinguishes built tables from ordinary u64 tensors.
 * There is one RtState per daemon process; slot recycling invalidates old tags. */
#define FP_VOCAB_MAGIC UINT64_C(0x4650564f43414231)
static uint64_t fp_vocab_gen[RT_MAX_SLOTS];

static bool fp_table_capacity(size_t n, size_t entry_size, size_t *cap) {
    size_t need, bytes;
    if (__builtin_mul_overflow(n, (size_t)2, &need)) return false;
    size_t c = 1;
    while (c < need) {
        if (__builtin_mul_overflow(c, (size_t)2, &c)) return false;
    }
    if (__builtin_mul_overflow(c, entry_size, &bytes) || bytes > RT_MAX_SLOT_BYTES - 16) return false;
    *cap = c;
    return true;
}

static bool fp_vocab_build(RtState *st, const RtSlot *ids, const RtSlot *counts, int64_t min_count,
                           uint64_t *out, char *code, char *err, size_t errsz) {
    size_t cap, eligible = min_count <= 1 ? (size_t)ids->numel : 0;
    const int64_t *freq = counts ? counts->host_ptr : NULL;
    if (freq) {
        eligible = 0;
        for (int64_t i = 0; i < ids->numel; ++i) {
            if (freq[i] < 0) return rt_op_err(code, err, errsz, "ERR_INVALID_ARG", "negative vocab count");
            if (freq[i] >= min_count) ++eligible;
        }
    }
    if (!fp_table_capacity(eligible, 16, &cap))
        return rt_op_err(code, err, errsz, "ERR_INVALID_ARG", "vocab table exceeds slot limit");
    int slot = rt_alloc_slot(st, DT_U64, (int64_t)(2 + 2 * cap), out, err, errsz);
    if (slot < 0) return rt_op_err(code, NULL, 0, "ERR_ALLOC", "");
    uint64_t *base = st->slots[slot].host_ptr, *table = base + 2;
    const uint64_t *keys = ids->host_ptr;
    uint64_t count = 0;
    for (int64_t i = 0; i < ids->numel; ++i) {
        if ((freq ? freq[i] : 1) < min_count) continue;
        uint64_t x = keys[i];
        size_t p = (size_t)fp_mix64(x) & (cap - 1);
        while (table[2 * p + 1] && table[2 * p] != x) p = (p + 1) & (cap - 1);
        if (!table[2 * p + 1]) { table[2 * p] = x; table[2 * p + 1] = ++count; }
    }
    base[0] = FP_VOCAB_MAGIC;
    base[1] = count;
    fp_vocab_gen[slot] = st->slots[slot].gen;
    return true;
}

typedef struct {
    const uint64_t *ids, *table;
    uint64_t *out;
    size_t n, cap;
    uint64_t count, seed, oov;
    atomic_bool invalid;
} FpVocabTask;

static void fp_vocab_worker(void *ctx, int tid, int nt) {
    FpVocabTask *t = ctx;
    size_t end = fp_split(t->n, tid + 1, nt);
    for (size_t i = fp_split(t->n, tid, nt); i < end; ++i) {
        uint64_t x = t->ids[i], y = 0;
        size_t p = (size_t)fp_mix64(x) & (t->cap - 1), probes = 0;
        do {
            y = t->table[2 * p + 1];
            if (y > t->count) break;
            if (!y || t->table[2 * p] == x) break;
            p = (p + 1) & (t->cap - 1);
        } while (++probes < t->cap);
        if (y > t->count || probes == t->cap) {
            atomic_store_explicit(&t->invalid, true, memory_order_relaxed);
            return;
        }
        t->out[i] = y ? y - 1 : t->count + fp_bucket(fp_hash_id(FP_XXH64, x, t->seed), t->oov);
    }
}

/* Fixed 4096-row Welford chunks plus an ascending Chan merge make stats
 * independent of pool size, even outside deterministic mode. Nonfinite values
 * are excluded. Empty stats have count/mean/M2 0 and min/max NaN. */
#define FP_STATS_CHUNK 4096

typedef struct { uint64_t count; double mean, m2, min, max; } FpStats;
typedef struct { const float *in; FpStats *chunks; size_t n, nchunks; } FpStatsTask;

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

static bool fp_stats(RtState *st, const RtSlot *in, uint64_t *out, char *code, char *err, size_t errsz) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    size_t n = (size_t)in->numel, nc = (n + FP_STATS_CHUNK - 1) / FP_STATS_CHUNK;
    FpStats *chunks = nc ? calloc(nc, sizeof(*chunks)) : NULL;
    if (nc && !chunks) return rt_op_err(code, err, errsz, "ERR_ALLOC", "stats scratch allocation failed");
    FpStatsTask task = {in->host_ptr, chunks, n, nc};
    fp_run(st, nc, 1, fp_stats_worker, &task);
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
    free(chunks);
    int slot = rt_alloc_slot_ex(st, DT_F64, 5, false, out, err, errsz);
    if (slot < 0) return rt_op_err(code, NULL, 0, "ERR_ALLOC", "");
    double vals[5] = {(double)s.count, s.mean, s.m2, s.min, s.max};
    memcpy(st->slots[slot].host_ptr, vals, sizeof(vals));
    return true;
}
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC pop_options
#endif

/* Per-column config: fill, lo, hi, log flag, norm mode, a, b, epsilon.
 * Mode 1: a=mean, b=std. Mode 2: a=min, b=max. Clip then log1p(max(x,0)). */
#define FP_DENSE_MAX_COLS 60

typedef struct { double fill, lo, hi, center, denom; bool log, norm; } FpDenseCol;
typedef struct {
    const float *in[FP_DENSE_MAX_COLS];
    FpDenseCol cfg[FP_DENSE_MAX_COLS];
    float *out;
    size_t n, cols;
    atomic_bool invalid;
} FpDenseTask;

static void fp_dense_worker(void *ctx, int tid, int nt) {
    FpDenseTask *t = ctx;
    size_t begin = fp_split(t->n, tid, nt), end = fp_split(t->n, tid + 1, nt);
    for (size_t i = begin; i < end; ++i) {
        for (size_t j = 0; j < t->cols; ++j) {
            FpDenseCol c = t->cfg[j];
            double x = t->in[j][i];
            if (!isfinite(x)) x = c.fill;
            if (x < c.lo) x = c.lo;
            if (x > c.hi) x = c.hi;
            if (c.log) x = log1p(x > 0 ? x : 0);
            if (c.norm) x = (x - c.center) / c.denom;
            if (!isfinite(x) || x > FLT_MAX || x < -FLT_MAX) {
                atomic_store_explicit(&t->invalid, true, memory_order_relaxed);
                return;
            }
            t->out[i * t->cols + j] = (float)x;
        }
    }
}

static int fp_cmp_float(const void *a, const void *b) {
    float x = *(const float *)a, y = *(const float *)b;
    return (x > y) - (x < y);
}

/* Interior edges at sorted[floor(i*n/k)] for i=1..k-1, skipping repeated
 * edges. Sample selection is left to the caller. Nonfinite samples are ignored. */
static bool fp_quantiles(RtState *st, const RtSlot *in, uint64_t k, uint64_t *out,
                         char *code, char *err, size_t errsz) {
    const float *p = in->host_ptr;
    float *tmp = in->numel ? malloc(in->nbytes) : NULL;
    if (in->numel && !tmp) return rt_op_err(code, err, errsz, "ERR_ALLOC", "quantile scratch allocation failed");
    size_t n = 0, m = 0;
    for (int64_t i = 0; i < in->numel; ++i) if (isfinite(p[i])) tmp[n++] = p[i] == 0 ? 0.0f : p[i];
    if (n) {
        qsort(tmp, n, sizeof(*tmp), fp_cmp_float);
        /* Quotient/remainder decomposition avoids widening i*n. k <= INT32_MAX. */
        if (k > n) {
            /* All sample ranks are represented when k exceeds n. */
            for (size_t i = 0; i < n; ++i)
                if (m == 0 || tmp[i] != tmp[m - 1]) tmp[m++] = tmp[i];
        } else {
            for (uint64_t i = 1; i < k; ++i) {
                size_t rank = (size_t)(i * (n / k) + (i * (n % k)) / k);
                if (m == 0 || tmp[rank] != tmp[m - 1]) tmp[m++] = tmp[rank];
            }
        }
    }
    int slot = rt_alloc_slot_ex(st, DT_F32, (int64_t)m, false, out, err, errsz);
    if (slot >= 0 && m) memcpy(st->slots[slot].host_ptr, tmp, m * sizeof(*tmp));
    free(tmp);
    return slot >= 0 || rt_op_err(code, NULL, 0, "ERR_ALLOC", "");
}

/* Slice first, then optionally deduplicate the retained IDs in encounter order.
 * LIST_SLICE returns one packed i64 tensor, [offsets (B+1), values]. */
typedef struct { uint64_t key; size_t stamp; } FpSeen;

static bool fp_list_slice(RtState *st, const RtSlot *vals, const RtSlot *off, size_t limit,
                           bool last, bool unique, uint64_t *out, char *code, char *err, size_t errsz) {
    const int64_t *o = off->host_ptr;
    const uint64_t *v = vals->host_ptr;
    size_t rows = (size_t)off->numel - 1, total = 0, maxspan = 0, cap = 0;
    for (size_t i = 0; i < rows; ++i) {
        size_t len = (size_t)(o[i + 1] - o[i]);
        if (len > limit) len = limit;
        total += len; /* bounded by validated final CSR offset */
        if (len > maxspan) maxspan = len;
    }
    size_t cells = rows + 1 + total, bytes;
    if (__builtin_mul_overflow(cells, sizeof(uint64_t), &bytes) || bytes > RT_MAX_SLOT_BYTES ||
        (unique && !fp_table_capacity(maxspan, sizeof(FpSeen), &cap)))
        return rt_op_err(code, err, errsz, "ERR_INVALID_ARG", "slice exceeds slot limit");
    FpSeen *seen = unique && maxspan > 1 ? calloc(cap, sizeof(*seen)) : NULL;
    if (unique && maxspan > 1 && !seen) return rt_op_err(code, err, errsz, "ERR_ALLOC", "slice set allocation failed");
    /* The non-dedup path writes the final slot directly. Dedup uses a bounded
     * scratch buffer to discover the exact output length without probing twice. */
    int slot = -1;
    uint64_t *packed;
    if (seen) packed = malloc(bytes);
    else {
        slot = rt_alloc_slot_ex(st, DT_I64, (int64_t)cells, false, out, err, errsz);
        packed = slot < 0 ? NULL : st->slots[slot].host_ptr;
    }
    if (!packed) {
        if (seen) snprintf(err, errsz, "slice scratch allocation failed");
        free(seen);
        return rt_op_err(code, NULL, 0, "ERR_ALLOC", "");
    }
    size_t used = 0;
    packed[0] = 0;
    for (size_t i = 0; i < rows; ++i) {
        size_t begin = (size_t)o[i], end = (size_t)o[i + 1];
        size_t len = end - begin;
        if (len > limit) { len = limit; if (last) begin = end - len; }
        uint64_t *dst = packed + rows + 1;
        if (!seen || len <= 1) {
            if (len) memcpy(dst + used, v + begin, len * sizeof(*v));
            used += len;
        } else {
            for (size_t j = 0; j < len; ++j) {
                uint64_t x = v[begin + j];
                size_t p = (size_t)fp_mix64(x) & (cap - 1);
                while (seen[p].stamp == i + 1 && seen[p].key != x) p = (p + 1) & (cap - 1);
                if (seen[p].stamp == i + 1) continue;
                seen[p] = (FpSeen){x, i + 1};
                dst[used++] = x;
            }
        }
        packed[i + 1] = used;
    }
    if (seen) {
        cells = rows + 1 + used;
        slot = rt_alloc_slot_ex(st, DT_I64, (int64_t)cells, false, out, err, errsz);
        if (slot >= 0) memcpy(st->slots[slot].host_ptr, packed, cells * sizeof(*packed));
        free(packed);
        free(seen);
    }
    return slot >= 0 || rt_op_err(code, NULL, 0, "ERR_ALLOC", "");
}

static bool fp_verb(const char *v) {
    return strcmp(v, "HASH_IDS") == 0 || strcmp(v, "HASH_BYTES") == 0 ||
           strcmp(v, "HASH_BUCKET") == 0 || strcmp(v, "HASHED_CROSS") == 0 ||
           strcmp(v, "VOCAB_BUILD") == 0 || strcmp(v, "VOCAB_REMAP") == 0 ||
           strcmp(v, "DENSE_TRANSFORM") == 0 || strcmp(v, "DENSE_STATS") == 0 ||
           strcmp(v, "QUANTILE_BOUNDARIES") == 0 || strcmp(v, "LIST_SLICE") == 0;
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

static RtSlot *fp_ref(const FpRpc *r, const char *tok) {
    uint64_t h;
    if (!resolve_ref(r->st, tok, r->batch, r->regs, r->cur, &h, r->code, r->err, r->errsz)) return NULL;
    RtSlot *s = rt_lookup_handle(r->st, h);
    if (!s) rt_op_err(r->code, r->err, r->errsz, "ERR_STALE_HANDLE", "stale feature buffer");
    return s;
}

static int fp_alloc(const FpRpc *r, RtDtype dt, int64_t n) {
    int slot = rt_alloc_slot_ex(r->st, dt, n, false, r->out, r->err, r->errsz);
    if (slot < 0) strcpy(r->code, "ERR_ALLOC");
    return slot;
}

static bool fp_hash_parse(const char *s, const char *seed, FpHash *alg, uint64_t *out_seed) {
    if (strcmp(s, "murmur32") == 0) *alg = FP_MUR32;
    else if (strcmp(s, "murmur128") == 0) *alg = FP_MUR128;
    else if (strcmp(s, "xxh64") == 0) *alg = FP_XXH64;
    else return false;
    return rt_parse_u64(seed, out_seed) && (*alg == FP_XXH64 || *out_seed <= UINT32_MAX);
}

/* HASH_IDS alg seed ids; HASH_BYTES alg seed offsets bytes;
 * HASH_BUCKET alg seed buckets ids|offsets bytes; HASHED_CROSS seed buckets a b [c]. */
static bool fp_exec_hash(const FpRpc *r, char **s, int nt) {
    FpHashTask t = {0};
    bool bucket = strcmp(s[0], "HASH_BUCKET") == 0;
    bool cross = strcmp(s[0], "HASHED_CROSS") == 0;
    if (cross) {
        if ((nt != 5 && nt != 6) || !rt_parse_u64(s[1], &t.seed) || !rt_parse_u64(s[2], &t.buckets)) goto parse;
        if (!t.buckets || t.buckets > INT64_MAX) goto invalid;
        t.arity = nt - 3;
        for (int i = 0; i < t.arity; ++i) {
            RtSlot *col = fp_ref(r, s[3 + i]);
            if (!col) return false;
            if (col->dtype != DT_I64 || (i && t.n != (size_t)col->numel)) goto invalid;
            t.n = (size_t)col->numel;
            t.ids[i] = col->host_ptr;
        }
    } else {
        int first = bucket ? 4 : 3;
        bool strings = bucket ? nt == 6 : strcmp(s[0], "HASH_BYTES") == 0;
        if (nt != first + 1 + strings || !fp_hash_parse(s[1], s[2], &t.alg, &t.seed) ||
            (bucket && !rt_parse_u64(s[3], &t.buckets))) goto parse;
        if (bucket && (!t.buckets || t.buckets > INT64_MAX)) goto invalid;
        RtSlot *a = fp_ref(r, s[first]);
        if (!a) return false;
        if (strings) {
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
    fp_run(r->st, t.n, 4096, fp_hash_worker, &t);
    return true;
parse:
    return rt_op_err(r->code, r->err, r->errsz, "ERR_PARSE", "invalid hash arguments or seed");
invalid:
    return rt_op_err(r->code, r->err, r->errsz, "ERR_INVALID_ARG", "invalid hash dtype, offsets, shape or buckets");
}

static bool fp_exec(const FpRpc *r, char **s, int nt) {
    RtState *st = r->st;
    if (st->is_cuda) return rt_op_err(r->code, r->err, r->errsz, "ERR_INVALID_ARG", "feature preprocessing requires CPU backend");
    if (strncmp(s[0], "HASH", 4) == 0) return fp_exec_hash(r, s, nt);
    if (strcmp(s[0], "DENSE_TRANSFORM") == 0) {
        if (nt < 3 || nt - 2 > FP_DENSE_MAX_COLS) goto parse;
        RtSlot *cfg = fp_ref(r, s[1]);
        if (!cfg) return false;
        if (cfg->dtype != DT_F64 || cfg->numel != (nt - 2) * 8) goto invalid;
        const double *d = cfg->host_ptr;
        FpDenseTask t = {.cols = (size_t)(nt - 2), .invalid = ATOMIC_VAR_INIT(false)};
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
        if (__builtin_mul_overflow((int64_t)t.n, (int64_t)t.cols, &cells) || (uint64_t)cells > RT_MAX_SLOT_BYTES / sizeof(float)) goto invalid;
        int slot = fp_alloc(r, DT_F32, cells);
        if (slot < 0) return false;
        t.out = st->slots[slot].host_ptr;
        fp_run(st, t.n, 1024, fp_dense_worker, &t);
        if (atomic_load_explicit(&t.invalid, memory_order_relaxed)) {
            rt_free_slot_idx(st, slot);
            *r->out = 0;
            return rt_op_err(r->code, r->err, r->errsz, "ERR_INVALID_ARG", "dense output exceeds finite f32 range");
        }
        return true;
    }
    if (strcmp(s[0], "DENSE_STATS") == 0 || strcmp(s[0], "QUANTILE_BOUNDARIES") == 0) {
        bool quant = strcmp(s[0], "QUANTILE_BOUNDARIES") == 0;
        uint64_t k = 0;
        if (nt != (quant ? 3 : 2) || (quant && !rt_parse_u64(s[2], &k))) goto parse;
        if (quant && (!k || k > INT32_MAX)) goto invalid;
        RtSlot *a = fp_ref(r, s[1]);
        if (!a) return false;
        if (a->dtype != DT_F32) goto invalid;
        if (quant) return fp_quantiles(st, a, k, r->out, r->code, r->err, r->errsz);
        return fp_stats(st, a, r->out, r->code, r->err, r->errsz);
    }
    if (strcmp(s[0], "VOCAB_BUILD") == 0) {
        int64_t min_count;
        if (nt != 4 || !rt_parse_i64(s[3], &min_count)) goto parse;
        RtSlot *v = fp_ref(r, s[1]), *c = NULL;
        if (!v) return false;
        if (strcmp(s[2], "none") != 0 && !(c = fp_ref(r, s[2]))) return false;
        if (v->dtype != DT_I64 || min_count < 0 || (c && (c->dtype != DT_I64 || c->numel != v->numel))) goto invalid;
        return fp_vocab_build(st, v, c, min_count, r->out, r->code, r->err, r->errsz);
    }
    if (strcmp(s[0], "VOCAB_REMAP") == 0) {
        uint64_t oov, seed;
        if (nt != 5 || !rt_parse_u64(s[3], &oov) || !rt_parse_u64(s[4], &seed)) goto parse;
        RtSlot *a = fp_ref(r, s[1]);
        if (!a) return false;
        RtSlot *v = fp_ref(r, s[2]);
        if (!v) return false;
        if (a->dtype != DT_I64 || v->dtype != DT_U64 || fp_vocab_gen[v - st->slots] != v->gen ||
            v->numel < 4 || (v->numel & 1)) goto invalid;
        size_t cap = (size_t)(v->numel - 2) / 2;
        const uint64_t *p = v->host_ptr;
        if (p[0] != FP_VOCAB_MAGIC || !fp_pow2(cap) || p[1] > cap / 2 || !oov || oov > INT64_MAX - p[1]) goto invalid;
        int slot = fp_alloc(r, DT_I64, a->numel);
        if (slot < 0) return false;
        FpVocabTask t = {a->host_ptr, p + 2, st->slots[slot].host_ptr, (size_t)a->numel, cap,
                         p[1], seed, oov, ATOMIC_VAR_INIT(false)};
        fp_run(st, t.n, 4096, fp_vocab_worker, &t);
        if (atomic_load_explicit(&t.invalid, memory_order_relaxed)) {
            rt_free_slot_idx(st, slot);
            *r->out = 0;
            goto invalid;
        }
        return true;
    }
    if (strcmp(s[0], "LIST_SLICE") == 0) {
        uint64_t limit, last, unique;
        if (nt != 6 || !rt_parse_u64(s[3], &limit) || !rt_parse_u64(s[4], &last) || !rt_parse_u64(s[5], &unique)) goto parse;
        RtSlot *v = fp_ref(r, s[1]);
        if (!v) return false;
        RtSlot *o = fp_ref(r, s[2]);
        if (!o) return false;
        if (v->dtype != DT_I64 || !fp_offsets_ok(o, v->numel) || last > 1 || unique > 1 || limit > SIZE_MAX) goto invalid;
        return fp_list_slice(st, v, o, (size_t)limit, last, unique, r->out, r->code, r->err, r->errsz);
    }
parse:
    return rt_op_err(r->code, r->err, r->errsz, "ERR_PARSE", "invalid feature preprocessing arguments");
invalid:
    return rt_op_err(r->code, r->err, r->errsz, "ERR_INVALID_ARG", "invalid feature dtype, size, or parameter");
}

#endif
