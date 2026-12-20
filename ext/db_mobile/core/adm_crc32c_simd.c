/*
 * AlienDB Mobile Native C11 Core: Hardware-Accelerated Castagnoli CRC32C Leaf.
 *
 * Temporary narrow SIMD boundary strictly for `adm_crc32c_update` and `adm_crc32c`:
 * all ADMK/ADMT/ADMD/ADMF/ADMN codecs and validators live in pure Alien
 * (`lib/db_mobile/host_codec_native.aln`). Retire this file into pure `.aln` once
 * Alien's compiler exposes a seeded hardware `ffi-crc32c-update` leaf intrinsic
 * matching small-buffer (16 B / 80 B) CRC32C latency (~3.1 ns vs ~92 ns without seed).
 */
#include "adm_types.h"

#include <stdatomic.h>
#include <string.h>

#if (defined(__x86_64__) || defined(_M_X64)) && (defined(__GNUC__) || defined(__clang__))
#include <cpuid.h>
#include <immintrin.h>
#define ADM_X64_HW_CRC 1
#elif defined(__aarch64__) && defined(__ARM_FEATURE_CRC32)
#include <arm_acle.h>
#define ADM_A64_HW_CRC 1
#endif

/* Portable bitwise-free 16-entry nibble Castagnoli CRC32C fallback (poly 0x82F63B78u). */
static const uint32_t k_crc32c_nib[16] = {
    0x00000000u, 0x105EC76Fu, 0x20BD8EDEu, 0x30E349B1u, 0x417B1DBCu, 0x5125DAD3u, 0x61C69362u, 0x7198540Du,
    0x82F63B78u, 0x92A8FC17u, 0xA24BB5A6u, 0xB21572C9u, 0xC38D26C4u, 0xD3D3E1ABu, 0xE330A81Au, 0xF36E6F75u
};

static uint32_t adm_crc32c_sw(uint32_t crc, const uint8_t *data, size_t len) {
    uint32_t c = crc ^ 0xFFFFFFFFu;
    for (size_t i = 0u; i < len; i++) {
        c ^= (uint32_t)data[i];
        c = (c >> 4) ^ k_crc32c_nib[c & 0x0Fu];
        c = (c >> 4) ^ k_crc32c_nib[c & 0x0Fu];
    }
    return c ^ 0xFFFFFFFFu;
}

#if defined(ADM_X64_HW_CRC)
__attribute__((target("sse4.2")))
static uint32_t adm_crc32c_sse42_raw(uint32_t c, const uint8_t *p, size_t len) {
    uint64_t acc = (uint64_t)c;
    while (len >= 8u) {
        uint64_t w = 0u;
        memcpy(&w, p, 8u);
        acc = _mm_crc32_u64(acc, w);
        p += 8u;
        len -= 8u;
    }
    uint32_t acc32 = (uint32_t)acc;
    while (len > 0u) {
        acc32 = _mm_crc32_u8(acc32, *p++);
        len--;
    }
    return acc32;
}

__attribute__((target("sse4.2,pclmul")))
static uint32_t adm_crc32c_pclmul(uint32_t crc, const uint8_t *p, size_t len) {
    uint32_t c = crc ^ 0xFFFFFFFFu;
    if (len < 64u) {
        return adm_crc32c_sse42_raw(c, p, len) ^ 0xFFFFFFFFu;
    }
    __m128i x0 = _mm_xor_si128(_mm_loadu_si128((const __m128i *)(const void *)p), _mm_cvtsi32_si128((int)c));
    __m128i x1 = _mm_loadu_si128((const __m128i *)(const void *)(p + 16u));
    __m128i x2 = _mm_loadu_si128((const __m128i *)(const void *)(p + 32u));
    __m128i x3 = _mm_loadu_si128((const __m128i *)(const void *)(p + 48u));
    p += 64u;
    len -= 64u;
    if (len >= 64u) {
        const __m128i k512 = _mm_set_epi64x((long long)0x09e4addf8ULL, (long long)0x0740eef02ULL);
        do {
            x0 = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(x0, k512, 0x11), _mm_clmulepi64_si128(x0, k512, 0x00)),
                               _mm_loadu_si128((const __m128i *)(const void *)p));
            x1 = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(x1, k512, 0x11), _mm_clmulepi64_si128(x1, k512, 0x00)),
                               _mm_loadu_si128((const __m128i *)(const void *)(p + 16u)));
            x2 = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(x2, k512, 0x11), _mm_clmulepi64_si128(x2, k512, 0x00)),
                               _mm_loadu_si128((const __m128i *)(const void *)(p + 32u)));
            x3 = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(x3, k512, 0x11), _mm_clmulepi64_si128(x3, k512, 0x00)),
                               _mm_loadu_si128((const __m128i *)(const void *)(p + 48u)));
            p += 64u;
            len -= 64u;
        } while (len >= 64u);
    }
    const __m128i k256 = _mm_set_epi64x((long long)0x0ba4fc28eULL, (long long)0x1384aa63aULL);
    x2 = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(x0, k256, 0x00), _mm_clmulepi64_si128(x0, k256, 0x11)), x2);
    x3 = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(x1, k256, 0x00), _mm_clmulepi64_si128(x1, k256, 0x11)), x3);
    const __m128i k128 = _mm_set_epi64x((long long)0x14cd00bd6ULL, (long long)0x0f20c0dfeULL);
    x3 = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(x2, k128, 0x00), _mm_clmulepi64_si128(x2, k128, 0x11)), x3);
    uint64_t acc = _mm_crc32_u64(0u, (uint64_t)_mm_cvtsi128_si64(x3));
    acc = _mm_crc32_u64(acc, (uint64_t)_mm_cvtsi128_si64(_mm_srli_si128(x3, 8)));
    return adm_crc32c_sse42_raw((uint32_t)acc, p, len) ^ 0xFFFFFFFFu;
}

__attribute__((target("avx2,vpclmulqdq,pclmul,sse4.2")))
static uint32_t adm_crc32c_vpclmul(uint32_t crc, const uint8_t *p, size_t len) {
    if (len < 128u) {
        return adm_crc32c_pclmul(crc, p, len);
    }
    uint32_t c = crc ^ 0xFFFFFFFFu;
    __m256i y0 = _mm256_xor_si256(_mm256_loadu_si256((const __m256i *)(const void *)p),
                                  _mm256_zextsi128_si256(_mm_cvtsi32_si128((int)c)));
    __m256i y1 = _mm256_loadu_si256((const __m256i *)(const void *)(p + 32u));
    __m256i y2 = _mm256_loadu_si256((const __m256i *)(const void *)(p + 64u));
    __m256i y3 = _mm256_loadu_si256((const __m256i *)(const void *)(p + 96u));
    p += 128u;
    len -= 128u;
    if (len >= 128u) {
        const __m256i k1024 = _mm256_set_epi64x((long long)0x00d3b6092ULL, (long long)0x06992cea2ULL,
                                                (long long)0x00d3b6092ULL, (long long)0x06992cea2ULL);
        do {
            y0 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y0, k1024, 0x11), _mm256_clmulepi64_epi128(y0, k1024, 0x00)),
                                  _mm256_loadu_si256((const __m256i *)(const void *)p));
            y1 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y1, k1024, 0x11), _mm256_clmulepi64_epi128(y1, k1024, 0x00)),
                                  _mm256_loadu_si256((const __m256i *)(const void *)(p + 32u)));
            y2 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y2, k1024, 0x11), _mm256_clmulepi64_epi128(y2, k1024, 0x00)),
                                  _mm256_loadu_si256((const __m256i *)(const void *)(p + 64u)));
            y3 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y3, k1024, 0x11), _mm256_clmulepi64_epi128(y3, k1024, 0x00)),
                                  _mm256_loadu_si256((const __m256i *)(const void *)(p + 96u)));
            p += 128u;
            len -= 128u;
        } while (len >= 128u);
    }
    const __m256i k512 = _mm256_set_epi64x((long long)0x09e4addf8ULL, (long long)0x0740eef02ULL,
                                           (long long)0x09e4addf8ULL, (long long)0x0740eef02ULL);
    y2 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y0, k512, 0x00), _mm256_clmulepi64_epi128(y0, k512, 0x11)), y2);
    y3 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y1, k512, 0x00), _mm256_clmulepi64_epi128(y1, k512, 0x11)), y3);
    const __m256i k256 = _mm256_set_epi64x((long long)0x0ba4fc28eULL, (long long)0x1384aa63aULL,
                                           (long long)0x0ba4fc28eULL, (long long)0x1384aa63aULL);
    y3 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y2, k256, 0x00), _mm256_clmulepi64_epi128(y2, k256, 0x11)), y3);
    while (len >= 32u) {
        y3 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y3, k256, 0x00), _mm256_clmulepi64_epi128(y3, k256, 0x11)),
                              _mm256_loadu_si256((const __m256i *)(const void *)p));
        p += 32u;
        len -= 32u;
    }
    const __m128i k128 = _mm_set_epi64x((long long)0x14cd00bd6ULL, (long long)0x0f20c0dfeULL);
    __m128i lo128 = _mm256_castsi256_si128(y3);
    __m128i x = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(lo128, k128, 0x00),
                                            _mm_clmulepi64_si128(lo128, k128, 0x11)),
                              _mm256_extracti128_si256(y3, 1));
    uint64_t acc = _mm_crc32_u64(0u, (uint64_t)_mm_cvtsi128_si64(x));
    acc = _mm_crc32_u64(acc, (uint64_t)_mm_cvtsi128_si64(_mm_srli_si128(x, 8)));
    return adm_crc32c_sse42_raw((uint32_t)acc, p, len) ^ 0xFFFFFFFFu;
}

__attribute__((target("xsave")))
static uint64_t adm_xgetbv0(void) { return (uint64_t)_xgetbv(0u); }

static _Atomic int g_adm_crc32c_mode = 0;

static int adm_crc32c_detect_mode(void) {
    unsigned int eax = 0u, ebx = 0u, ecx = 0u, edx = 0u;
    int mode = 1;
    if (__get_cpuid(1u, &eax, &ebx, &ecx, &edx) && (ecx & (1u << 20))) {
        mode = 2;
        if (ecx & (1u << 1)) {
            mode = 3;
            if ((ecx & ((1u << 27) | (1u << 28))) == ((1u << 27) | (1u << 28)) && (adm_xgetbv0() & 6u) == 6u) {
                unsigned int eax7 = 0u, ebx7 = 0u, ecx7 = 0u, edx7 = 0u;
                if (__get_cpuid_count(7u, 0u, &eax7, &ebx7, &ecx7, &edx7) &&
                    (ebx7 & (1u << 5)) && (ecx7 & (1u << 10))) {
                    mode = 4;
                }
            }
        }
    }
    atomic_store_explicit(&g_adm_crc32c_mode, mode, memory_order_relaxed);
    return mode;
}
#endif

uint32_t adm_crc32c_update(uint32_t crc, const uint8_t *data, size_t len) {
    if (len == 0u || data == NULL) {
        return crc;
    }
#if defined(ADM_X64_HW_CRC)
    int mode = atomic_load_explicit(&g_adm_crc32c_mode, memory_order_relaxed);
    if (mode == 0) {
        mode = adm_crc32c_detect_mode();
    }
    if (mode == 4) {
        return adm_crc32c_vpclmul(crc, data, len);
    }
    if (mode == 3) {
        return adm_crc32c_pclmul(crc, data, len);
    }
    if (mode == 2) {
        return adm_crc32c_sse42_raw(crc ^ 0xFFFFFFFFu, data, len) ^ 0xFFFFFFFFu;
    }
#elif defined(ADM_A64_HW_CRC)
    uint32_t c = crc ^ 0xFFFFFFFFu;
    const uint8_t *p = data;
    while (len >= 8u) {
        uint64_t w = 0u;
        memcpy(&w, p, 8u);
        c = __crc32cd(c, w);
        p += 8u;
        len -= 8u;
    }
    while (len > 0u) {
        c = __crc32cb(c, *p++);
        len--;
    }
    return c ^ 0xFFFFFFFFu;
#endif
    return adm_crc32c_sw(crc, data, len);
}

uint32_t adm_crc32c(const uint8_t *data, size_t len) {
    return adm_crc32c_update(0u, data, len);
}
