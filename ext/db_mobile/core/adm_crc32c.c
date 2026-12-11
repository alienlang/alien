/*
 * AlienDB Mobile Native C11 Core: Castagnoli CRC32C, byte-identical ADMK/ADMT/ADMD/ADMF
 * & ADMN slot-header codecs, and name/edition/boot-id/engine-filename validators.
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

/* 256-entry lookup table for Castagnoli CRC32C (reflected polynomial 0x82F63B78u). */
static const uint32_t k_crc32c_tab[256] = {
    0x00000000u, 0xF26B8303u, 0xE13B70F7u, 0x1350F3F4u, 0xC79A971Fu, 0x35F1141Cu, 0x26A1E7E8u, 0xD4CA64EBu,
    0x8AD958CFu, 0x78B2DBCCu, 0x6BE22838u, 0x9989AB3Bu, 0x4D43CFD0u, 0xBF284CD3u, 0xAC78BF27u, 0x5E133C24u,
    0x105EC76Fu, 0xE235446Cu, 0xF165B798u, 0x030E349Bu, 0xD7C45070u, 0x25AFD373u, 0x36FF2087u, 0xC494A384u,
    0x9A879FA0u, 0x68EC1CA3u, 0x7BBCEF57u, 0x89D76C54u, 0x5D1D08BFu, 0xAF768BBCu, 0xBC267848u, 0x4E4DFB4Bu,
    0x20BD8EDEu, 0xD2D60DDDu, 0xC186FE29u, 0x33ED7D2Au, 0xE72719C1u, 0x154C9AC2u, 0x061C6936u, 0xF477EA35u,
    0xAA64D611u, 0x580F5512u, 0x4B5FA6E6u, 0xB93425E5u, 0x6DFE410Eu, 0x9F95C20Du, 0x8CC531F9u, 0x7EAEB2FAu,
    0x30E349B1u, 0xC288CAB2u, 0xD1D83946u, 0x23B3BA45u, 0xF779DEAEu, 0x05125DADu, 0x1642AE59u, 0xE4292D5Au,
    0xBA3A117Eu, 0x4851927Du, 0x5B016189u, 0xA96AE28Au, 0x7DA08661u, 0x8FCB0562u, 0x9C9BF696u, 0x6EF07595u,
    0x417B1DBCu, 0xB3109EBFu, 0xA0406D4Bu, 0x522BEE48u, 0x86E18AA3u, 0x748A09A0u, 0x67DAFA54u, 0x95B17957u,
    0xCBA24573u, 0x39C9C670u, 0x2A993584u, 0xD8F2B687u, 0x0C38D26Cu, 0xFE53516Fu, 0xED03A29Bu, 0x1F682198u,
    0x5125DAD3u, 0xA34E59D0u, 0xB01EAA24u, 0x42752927u, 0x96BF4DCCu, 0x64D4CECFu, 0x77843D3Bu, 0x85EFBE38u,
    0xDBFC821Cu, 0x2997011Fu, 0x3AC7F2EBu, 0xC8AC71E8u, 0x1C661503u, 0xEE0D9600u, 0xFD5D65F4u, 0x0F36E6F7u,
    0x61C69362u, 0x93AD1061u, 0x80FDE395u, 0x72966096u, 0xA65C047Du, 0x5437877Eu, 0x4767748Au, 0xB50CF789u,
    0xEB1FCBADu, 0x197448AEu, 0x0A24BB5Au, 0xF84F3859u, 0x2C855CB2u, 0xDEEEDFB1u, 0xCDBE2C45u, 0x3FD5AF46u,
    0x7198540Du, 0x83F3D70Eu, 0x90A324FAu, 0x62C8A7F9u, 0xB602C312u, 0x44694011u, 0x5739B3E5u, 0xA55230E6u,
    0xFB410CC2u, 0x092A8FC1u, 0x1A7A7C35u, 0xE811FF36u, 0x3CDB9BDDu, 0xCEB018DEu, 0xDDE0EB2Au, 0x2F8B6829u,
    0x82F63B78u, 0x709DB87Bu, 0x63CD4B8Fu, 0x91A6C88Cu, 0x456CAC67u, 0xB7072F64u, 0xA457DC90u, 0x563C5F93u,
    0x082F63B7u, 0xFA44E0B4u, 0xE9141340u, 0x1B7F9043u, 0xCFB5F4A8u, 0x3DDE77ABu, 0x2E8E845Fu, 0xDCE5075Cu,
    0x92A8FC17u, 0x60C37F14u, 0x73938CE0u, 0x81F80FE3u, 0x55326B08u, 0xA759E80Bu, 0xB4091BFFu, 0x466298FCu,
    0x1871A4D8u, 0xEA1A27DBu, 0xF94AD42Fu, 0x0B21572Cu, 0xDFEB33C7u, 0x2D80B0C4u, 0x3ED04330u, 0xCCBBC033u,
    0xA24BB5A6u, 0x502036A5u, 0x4370C551u, 0xB11B4652u, 0x65D122B9u, 0x97BAA1BAu, 0x84EA524Eu, 0x7681D14Du,
    0x2892ED69u, 0xDAF96E6Au, 0xC9A99D9Eu, 0x3BC21E9Du, 0xEF087A76u, 0x1D63F975u, 0x0E330A81u, 0xFC588982u,
    0xB21572C9u, 0x407EF1CAu, 0x532E023Eu, 0xA145813Du, 0x758FE5D6u, 0x87E466D5u, 0x94B49521u, 0x66DF1622u,
    0x38CC2A06u, 0xCAA7A905u, 0xD9F75AF1u, 0x2B9CD9F2u, 0xFF56BD19u, 0x0D3D3E1Au, 0x1E6DCDEEu, 0xEC064EEDu,
    0xC38D26C4u, 0x31E6A5C7u, 0x22B65633u, 0xD0DDD530u, 0x0417B1DBu, 0xF67C32D8u, 0xE52CC12Cu, 0x1747422Fu,
    0x49547E0Bu, 0xBB3FFD08u, 0xA86F0EFCu, 0x5A048DFFu, 0x8ECEE914u, 0x7CA56A17u, 0x6FF599E3u, 0x9D9E1AE0u,
    0xD3D3E1ABu, 0x21B862A8u, 0x32E8915Cu, 0xC083125Fu, 0x144976B4u, 0xE622F5B7u, 0xF5720643u, 0x07198540u,
    0x590AB964u, 0xAB613A67u, 0xB831C993u, 0x4A5A4A90u, 0x9E902E7Bu, 0x6CFBAD78u, 0x7FAB5E8Cu, 0x8DC0DD8Fu,
    0xE330A81Au, 0x115B2B19u, 0x020BD8EDu, 0xF0605BEEu, 0x24AA3F05u, 0xD6C1BC06u, 0xC5914FF2u, 0x37FACCF1u,
    0x69E9F0D5u, 0x9B8273D6u, 0x88D28022u, 0x7AB90321u, 0xAE7367CAu, 0x5C18E4C9u, 0x4F48173Du, 0xBD23943Eu,
    0xF36E6F75u, 0x0105EC76u, 0x12551F82u, 0xE03E9C81u, 0x34F4F86Au, 0xC69F7B69u, 0xD5CF889Du, 0x27A40B9Eu,
    0x79B737BAu, 0x8BDCB4B9u, 0x988C474Du, 0x6AE7C44Eu, 0xBE2DA0A5u, 0x4C4623A6u, 0x5F16D052u, 0xAD7D5351u
};

/* Portable Castagnoli CRC32C via 256-entry lookup table. */
static uint32_t adm_crc32c_sw(uint32_t crc, const uint8_t *data, size_t len) {
    uint32_t c = crc ^ 0xFFFFFFFFu;
    for (size_t i = 0; i < len; i++) {
        c = k_crc32c_tab[(c ^ (uint32_t)data[i]) & 0xFFu] ^ (c >> 8);
    }
    return c ^ 0xFFFFFFFFu;
}

#if defined(ADM_X64_HW_CRC)
/* 1-way SSE4.2 hardware CRC32C (64-bit word + byte tail, strict memcpy for alignment/UBSan safety). */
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

/* 128-bit 4-way SSE4.2 + PCLMULQDQ Castagnoli CRC32C (k512/k256/k128 fold -> 2x crc32q + tail). */
__attribute__((target("sse4.2,pclmul")))
static uint32_t adm_crc32c_pclmul(uint32_t crc, const uint8_t *p, size_t len) {
    uint32_t c = crc ^ 0xFFFFFFFFu;
    if (len < 64u) {
        return adm_crc32c_sse42_raw(c, p, len) ^ 0xFFFFFFFFu;
    }
    __m128i x0 = _mm_loadu_si128((const __m128i *)(const void *)p);
    __m128i x1 = _mm_loadu_si128((const __m128i *)(const void *)(p + 16u));
    __m128i x2 = _mm_loadu_si128((const __m128i *)(const void *)(p + 32u));
    __m128i x3 = _mm_loadu_si128((const __m128i *)(const void *)(p + 48u));
    x0 = _mm_xor_si128(x0, _mm_cvtsi32_si128((int)c));
    p += 64u;
    len -= 64u;
    if (len >= 64u) {
        const __m128i k512 = _mm_set_epi64x((long long)0x09e4addf8ULL, (long long)0x0740eef02ULL);
        do {
            __m128i t0 = _mm_clmulepi64_si128(x0, k512, 0x00);
            __m128i t1 = _mm_clmulepi64_si128(x1, k512, 0x00);
            __m128i t2 = _mm_clmulepi64_si128(x2, k512, 0x00);
            __m128i t3 = _mm_clmulepi64_si128(x3, k512, 0x00);
            x0 = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(x0, k512, 0x11), t0),
                               _mm_loadu_si128((const __m128i *)(const void *)p));
            x1 = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(x1, k512, 0x11), t1),
                               _mm_loadu_si128((const __m128i *)(const void *)(p + 16u)));
            x2 = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(x2, k512, 0x11), t2),
                               _mm_loadu_si128((const __m128i *)(const void *)(p + 32u)));
            x3 = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(x3, k512, 0x11), t3),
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
    uint64_t lo = (uint64_t)_mm_cvtsi128_si64(x3);
    uint64_t hi = (uint64_t)_mm_cvtsi128_si64(_mm_srli_si128(x3, 8));
    uint64_t acc = _mm_crc32_u64(0u, lo);
    acc = _mm_crc32_u64(acc, hi);
    return adm_crc32c_sse42_raw((uint32_t)acc, p, len) ^ 0xFFFFFFFFu;
}

/* 256-bit 4-way AVX2 + VPCLMULQDQ Castagnoli CRC32C (128 B/iter -> 2x crc32q + tail). */
__attribute__((target("avx2,vpclmulqdq,pclmul,sse4.2")))
static uint32_t adm_crc32c_vpclmul(uint32_t crc, const uint8_t *p, size_t len) {
    if (len < 128u) {
        return adm_crc32c_pclmul(crc, p, len);
    }
    uint32_t c = crc ^ 0xFFFFFFFFu;
    __m256i y0 = _mm256_loadu_si256((const __m256i *)(const void *)p);
    __m256i y1 = _mm256_loadu_si256((const __m256i *)(const void *)(p + 32u));
    __m256i y2 = _mm256_loadu_si256((const __m256i *)(const void *)(p + 64u));
    __m256i y3 = _mm256_loadu_si256((const __m256i *)(const void *)(p + 96u));
    y0 = _mm256_xor_si256(y0, _mm256_zextsi128_si256(_mm_cvtsi32_si128((int)c)));
    p += 128u;
    len -= 128u;
    if (len >= 128u) {
        const __m256i k1024 = _mm256_set_epi64x((long long)0x00d3b6092ULL, (long long)0x06992cea2ULL,
                                                (long long)0x00d3b6092ULL, (long long)0x06992cea2ULL);
        do {
            __m256i t0 = _mm256_clmulepi64_epi128(y0, k1024, 0x00);
            __m256i t1 = _mm256_clmulepi64_epi128(y1, k1024, 0x00);
            __m256i t2 = _mm256_clmulepi64_epi128(y2, k1024, 0x00);
            __m256i t3 = _mm256_clmulepi64_epi128(y3, k1024, 0x00);
            y0 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y0, k1024, 0x11), t0),
                                  _mm256_loadu_si256((const __m256i *)(const void *)p));
            y1 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y1, k1024, 0x11), t1),
                                  _mm256_loadu_si256((const __m256i *)(const void *)(p + 32u)));
            y2 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y2, k1024, 0x11), t2),
                                  _mm256_loadu_si256((const __m256i *)(const void *)(p + 64u)));
            y3 = _mm256_xor_si256(_mm256_xor_si256(_mm256_clmulepi64_epi128(y3, k1024, 0x11), t3),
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
    __m128i hi128 = _mm256_extracti128_si256(y3, 1);
    __m128i x = _mm_xor_si128(_mm_xor_si128(_mm_clmulepi64_si128(lo128, k128, 0x00),
                                            _mm_clmulepi64_si128(lo128, k128, 0x11)), hi128);
    uint64_t lo = (uint64_t)_mm_cvtsi128_si64(x);
    uint64_t hi = (uint64_t)_mm_cvtsi128_si64(_mm_srli_si128(x, 8));
    uint64_t acc = _mm_crc32_u64(0u, lo);
    acc = _mm_crc32_u64(acc, hi);
    return adm_crc32c_sse42_raw((uint32_t)acc, p, len) ^ 0xFFFFFFFFu;
}

__attribute__((target("xsave")))
static uint64_t adm_xgetbv0(void) {
    return (uint64_t)_xgetbv(0u);
}

static _Atomic int g_adm_crc32c_mode = 0;

static int adm_crc32c_detect_mode(void) {
    unsigned int eax = 0u, ebx = 0u, ecx = 0u, edx = 0u;
    int mode = 1; /* SW fallback */
    if (__get_cpuid(1u, &eax, &ebx, &ecx, &edx) && (ecx & (1u << 20))) {
        mode = 2; /* SSE4.2 */
        if (ecx & (1u << 1)) {
            mode = 3; /* SSE4.2 + PCLMULQDQ */
            if ((ecx & ((1u << 27) | (1u << 28))) == ((1u << 27) | (1u << 28)) &&
                (adm_xgetbv0() & 6u) == 6u) {
                unsigned int eax7 = 0u, ebx7 = 0u, ecx7 = 0u, edx7 = 0u;
                if (__get_cpuid_count(7u, 0u, &eax7, &ebx7, &ecx7, &edx7) &&
                    (ebx7 & (1u << 5)) && (ecx7 & (1u << 10))) {
                    mode = 4; /* AVX2 + VPCLMULQDQ + SSE4.2 */
                }
            }
        }
    }
    atomic_store_explicit(&g_adm_crc32c_mode, mode, memory_order_relaxed);
    return mode;
}
#endif

/* Compute Castagnoli CRC32C using runtime-probed HW acceleration (VPCLMUL/PCLMUL/SSE4.2/ARMv8) with SW fallback. */
uint32_t adm_crc32c_update(uint32_t crc, const uint8_t *data, size_t len) {
    if (len == 0u) {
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

bool adm_durability_valid(uint8_t mode, uint8_t cls) {
    if (mode == ADM_DUR_MODE_NONE && cls == ADM_DUR_CLASS_NONE) {
        return true;
    }
    if ((mode == ADM_DUR_MODE_NORMAL || mode == ADM_DUR_MODE_FULL) &&
        (cls == ADM_DUR_CLASS_TERM || cls == ADM_DUR_CLASS_POWER)) {
        return true;
    }
    return false;
}

static bool is_lower_hex(unsigned char c) {
    return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f');
}

bool adm_edition_id_valid(const char *ed_id) {
    if (ed_id == NULL) {
        return false;
    }
    for (size_t i = 0; i < ADM_EDITION_ID_BYTES; i++) {
        if (!is_lower_hex((unsigned char)ed_id[i])) {
            return false;
        }
    }
    return ed_id[ADM_EDITION_ID_BYTES] == '\0';
}

bool adm_edition_dir_valid(const char *dir_name) {
    if (dir_name == NULL) {
        return false;
    }
    if (dir_name[0] != 'e' || dir_name[1] != 'd' || dir_name[2] != '-') {
        return false;
    }
    return adm_edition_id_valid(dir_name + 3);
}

bool adm_raw_name_valid(const char *name) {
    if (name == NULL) {
        return false;
    }
    size_t n = 0;
    while (name[n] != '\0') {
        unsigned char c = (unsigned char)name[n];
        bool ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                  (c >= '0' && c <= '9') || c == '_' || c == '-';
        if (!ok || n >= ADM_MAX_NAME_BYTES) {
            return false;
        }
        n++;
    }
    return n >= 1;
}

AdmStatus adm_encode_name(const char *raw_name, char *out, size_t out_cap) {
    if (!adm_raw_name_valid(raw_name) || out == NULL || out_cap == 0) {
        return ADM_ERR_BAD_ARG;
    }
    size_t w = 0;
    for (size_t i = 0; raw_name[i] != '\0'; i++) {
        unsigned char c = (unsigned char)raw_name[i];
        if (c >= 'A' && c <= 'Z') {
            if (w + 2 >= out_cap) {
                return ADM_ERR_BAD_ARG;
            }
            out[w++] = '+';
            out[w++] = (char)(c + 32);
        } else {
            if (w + 1 >= out_cap) {
                return ADM_ERR_BAD_ARG;
            }
            out[w++] = (char)c;
        }
    }
    out[w] = '\0';
    return ADM_OK;
}

bool adm_enc_name_valid(const char *enc_name) {
    if (enc_name == NULL) {
        return false;
    }
    size_t n = strlen(enc_name);
    if (n < 1 || n > ADM_MAX_ENC_NAME_BYTES) {
        return false;
    }
    size_t i = 0;
    size_t dec_len = 0;
    while (i < n) {
        if (dec_len >= ADM_MAX_NAME_BYTES) {
            return false;
        }
        unsigned char c = (unsigned char)enc_name[i];
        if (c == '+') {
            if (i + 1 >= n) {
                return false;
            }
            unsigned char c2 = (unsigned char)enc_name[i + 1];
            if (c2 < 'a' || c2 > 'z') {
                return false;
            }
            i += 2;
            dec_len++;
        } else if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '-') {
            i++;
            dec_len++;
        } else {
            return false;
        }
    }
    return dec_len >= 1 && dec_len <= ADM_MAX_NAME_BYTES;
}

static bool ascii_ieq_unknown(const char *s, size_t n) {
    static const char k_unk[7] = {'u', 'n', 'k', 'n', 'o', 'w', 'n'};
    if (n != 7) {
        return false;
    }
    for (size_t i = 0; i < 7; i++) {
        unsigned char c = (unsigned char)s[i];
        if (c >= 'A' && c <= 'Z') {
            c = (unsigned char)(c + 32);
        }
        if ((char)c != k_unk[i]) {
            return false;
        }
    }
    return true;
}

bool adm_boot_id_valid(const char *boot_id) {
    if (boot_id == NULL) {
        return false;
    }
    size_t n = strlen(boot_id);
    if (n < 1 || n > ADM_MAX_BOOT_BYTES) {
        return false;
    }
    if ((n == 1 && boot_id[0] == '.') ||
        (n == 2 && boot_id[0] == '.' && boot_id[1] == '.') ||
        ascii_ieq_unknown(boot_id, n)) {
        return false;
    }
    for (size_t i = 0; i < n; i++) {
        unsigned char c = (unsigned char)boot_id[i];
        bool ok = (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') ||
                  (c >= 'a' && c <= 'z') || c == '-' || c == '.' ||
                  c == ':' || c == '_';
        if (!ok) {
            return false;
        }
    }
    return true;
}

bool adm_bridge_query_tag_valid(const char *query_tag) {
    if (query_tag == NULL) {
        return false;
    }
    size_t n = strlen(query_tag);
    if (n < 1u || n > ADM_BRIDGE_MAX_NAME_BYTES) {
        return false;
    }
    unsigned char prev = 0u;
    for (size_t i = 0; i < n; i++) {
        unsigned char c = (unsigned char)query_tag[i];
        if (c == '.' && prev == '.') {
            return false;
        }
        bool ok = (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') ||
                  (c >= 'a' && c <= 'z') || c == '-' || c == '.' ||
                  c == ':' || c == '_';
        if (!ok) {
            return false;
        }
        prev = c;
    }
    return true;
}

static bool canon_u60_dec(const char *s, size_t off, size_t end, bool allow_zero) {
    static const char k_u60_max[20] = "1152921504606846975";
    if (end <= off) {
        return false;
    }
    size_t n = end - off;
    if (n > 19) {
        return false;
    }
    if (n == 1) {
        unsigned char c = (unsigned char)s[off];
        return c >= (unsigned char)(allow_zero ? '0' : '1') && c <= '9';
    }
    if (s[off] < '1' || s[off] > '9') {
        return false;
    }
    for (size_t i = off + 1; i < end; i++) {
        if (s[i] < '0' || s[i] > '9') {
            return false;
        }
    }
    if (n == 19) {
        return memcmp(s + off, k_u60_max, 19) <= 0;
    }
    return true;
}

static bool any_log_filename_valid(const char *fname, size_t n) {
    if (n < 10 || n > 28) {
        return false;
    }
    if (memcmp(fname, "log-", 4) != 0 || memcmp(fname + n - 5, ".adml", 5) != 0) {
        return false;
    }
    return canon_u60_dec(fname, 4, n - 5, false);
}

static bool any_seg_filename_valid(const char *fname, size_t n) {
    if (n < 12 || n > 32) {
        return false;
    }
    if (memcmp(fname, "seg-", 4) != 0 || memcmp(fname + n - 5, ".adms", 5) != 0) {
        return false;
    }
    size_t dash = 0;
    for (size_t i = 4; i < n - 5; i++) {
        if (fname[i] == '-') {
            dash = i;
            break;
        }
    }
    if (dash <= 4) {
        return false;
    }
    return canon_u60_dec(fname, 4, dash, false) &&
           canon_u60_dec(fname, dash + 1, n - 5, true);
}

bool adm_engine_file_name_valid(const char *fname) {
    if (fname == NULL) {
        return false;
    }
    if (strcmp(fname, "manifest.0") == 0 || strcmp(fname, "manifest.1") == 0 ||
        strcmp(fname, "genesis.adms") == 0) {
        return true;
    }
    size_t n = strlen(fname);
    return any_log_filename_valid(fname, n) || any_seg_filename_valid(fname, n);
}

bool adm_post_create_engine_file(const char *fname) {
    if (!adm_engine_file_name_valid(fname)) {
        return false;
    }
    if (strcmp(fname, "manifest.0") == 0 || strcmp(fname, "manifest.1") == 0 ||
        strcmp(fname, "genesis.adms") == 0 || strcmp(fname, "log-1.adml") == 0) {
        return false;
    }
    return true;
}

AdmStatus adm_intent_failed_filename(bool boot_known, const char *boot_id, char *out, size_t out_cap) {
    if (out == NULL || out_cap == 0) {
        return ADM_ERR_BAD_ARG;
    }
    if (!boot_known) {
        const char *unk = ".intent-failed-unknown";
        size_t need = strlen(unk) + 1;
        if (out_cap < need) {
            return ADM_ERR_BAD_ARG;
        }
        memcpy(out, unk, need);
        return ADM_OK;
    }
    if (!adm_boot_id_valid(boot_id)) {
        return ADM_ERR_BAD_ARG;
    }
    size_t bl = strlen(boot_id);
    if (out_cap < 15 + bl + 1) {
        return ADM_ERR_BAD_ARG;
    }
    memcpy(out, ".intent-failed-", 15);
    memcpy(out + 15, boot_id, bl + 1);
    return ADM_OK;
}

bool adm_intent_failed_active(const char *fname, bool cur_boot_known, const char *cur_boot_id) {
    if (fname == NULL) {
        return false;
    }
    size_t n = strlen(fname);
    if (n < 15 || memcmp(fname, ".intent-failed-", 15) != 0) {
        return false;
    }
    const char *suffix = fname + 15;
    if (!cur_boot_known || !adm_boot_id_valid(cur_boot_id)) {
        return true;
    }
    if (strcmp(suffix, "unknown") == 0) {
        return true;
    }
    if (!adm_boot_id_valid(suffix)) {
        return true;
    }
    return strcmp(suffix, cur_boot_id) == 0;
}

/*
 * ADMK / ADMT layout (lib/db_mobile/store.aln):
 *   magic(4) ver(4) mode(1) cls(1) pad(2) heap_budget(8) name_len(2)
 *   ed_id(16) enc_name(nl) crc32c(4) => total = 42 + nl.
 */
static AdmStatus enc_creation_rec(const char magic[4], const AdmCreationRec *rec,
                                  uint8_t *out, size_t out_cap, size_t *out_len) {
    if (rec == NULL || out == NULL || out_len == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (!adm_durability_valid(rec->mode, rec->cls) ||
        rec->heap_budget < 1 || rec->heap_budget > ADM_U60_MAX ||
        !adm_edition_id_valid(rec->ed_id) || !adm_enc_name_valid(rec->enc_name)) {
        return ADM_ERR_BAD_ARG;
    }
    size_t nl = strlen(rec->enc_name);
    size_t body_len = 38u + nl;
    size_t total = body_len + 4u;
    if (out_cap < total) {
        return ADM_ERR_BAD_ARG;
    }
    memcpy(out, magic, 4);
    adm_put_le32(out + 4, ADM_REC_VERSION);
    out[8] = rec->mode;
    out[9] = rec->cls;
    adm_put_le16(out + 10, 0u);
    adm_put_le64(out + 12, rec->heap_budget);
    adm_put_le16(out + 20, (uint16_t)nl);
    memcpy(out + 22, rec->ed_id, ADM_EDITION_ID_BYTES);
    memcpy(out + 38, rec->enc_name, nl);
    uint32_t crc = adm_crc32c(out, body_len);
    adm_put_le32(out + body_len, crc);
    *out_len = total;
    return ADM_OK;
}

static AdmStatus dec_creation_rec(const char magic[4], const uint8_t *buf, size_t len,
                                  const char *exp_ed, const char *exp_enc_name,
                                  AdmCreationRec *out) {
    if (buf == NULL || exp_ed == NULL || exp_enc_name == NULL || out == NULL) {
        return ADM_ERR_BAD_RECORD;
    }
    if (len < 43u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint16_t nl = adm_get_le16(buf + 20);
    if (len != (size_t)42u + (size_t)nl || nl < 1u || nl > ADM_MAX_ENC_NAME_BYTES) {
        return ADM_ERR_BAD_RECORD;
    }
    if (memcmp(buf, magic, 4) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + 4) != ADM_REC_VERSION) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + len - 4u) != adm_crc32c(buf, len - 4u)) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le16(buf + 10) != 0u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint8_t mode = buf[8];
    uint8_t cls = buf[9];
    uint64_t hb = adm_get_le64(buf + 12);
    if (!adm_durability_valid(mode, cls) || hb < 1u || hb > ADM_U60_MAX) {
        return ADM_ERR_BAD_RECORD;
    }
    char ed[ADM_EDITION_ID_BYTES + 1];
    char nm[ADM_MAX_ENC_NAME_BYTES + 1];
    memcpy(ed, buf + 22, ADM_EDITION_ID_BYTES);
    ed[ADM_EDITION_ID_BYTES] = '\0';
    memcpy(nm, buf + 38, nl);
    nm[nl] = '\0';
    if (!adm_edition_id_valid(ed) || !adm_enc_name_valid(nm)) {
        return ADM_ERR_BAD_RECORD;
    }
    if (strcmp(ed, exp_ed) != 0 || strcmp(nm, exp_enc_name) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    out->mode = mode;
    out->cls = cls;
    out->heap_budget = hb;
    memcpy(out->ed_id, ed, ADM_EDITION_ID_BYTES + 1);
    memcpy(out->enc_name, nm, nl + 1u);
    return ADM_OK;
}

AdmStatus adm_admk_encode(const AdmCreationRec *rec, uint8_t *out, size_t out_cap, size_t *out_len) {
    return enc_creation_rec("ADMK", rec, out, out_cap, out_len);
}

AdmStatus adm_admk_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmCreationRec *out) {
    return dec_creation_rec("ADMK", buf, len, exp_ed, exp_enc_name, out);
}

AdmStatus adm_admt_encode(const AdmCreationRec *rec, uint8_t *out, size_t out_cap, size_t *out_len) {
    return enc_creation_rec("ADMT", rec, out, out_cap, out_len);
}

AdmStatus adm_admt_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmCreationRec *out) {
    return dec_creation_rec("ADMT", buf, len, exp_ed, exp_enc_name, out);
}

/*
 * ADMD layout (lib/db_mobile/store.aln):
 *   magic(4) ver(4) mode(1) cls(1) pad(2) name_len(2) ed_id(16) enc_name(nl) crc32c(4) => 34 + nl.
 */
AdmStatus adm_admd_encode(const AdmDestroyRec *rec, uint8_t *out, size_t out_cap, size_t *out_len) {
    if (rec == NULL || out == NULL || out_len == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (!adm_durability_valid(rec->mode, rec->cls) ||
        !adm_edition_id_valid(rec->ed_id) || !adm_enc_name_valid(rec->enc_name)) {
        return ADM_ERR_BAD_ARG;
    }
    size_t nl = strlen(rec->enc_name);
    size_t body_len = 30u + nl;
    size_t total = body_len + 4u;
    if (out_cap < total) {
        return ADM_ERR_BAD_ARG;
    }
    memcpy(out, "ADMD", 4);
    adm_put_le32(out + 4, ADM_REC_VERSION);
    out[8] = rec->mode;
    out[9] = rec->cls;
    adm_put_le16(out + 10, 0u);
    adm_put_le16(out + 12, (uint16_t)nl);
    memcpy(out + 14, rec->ed_id, ADM_EDITION_ID_BYTES);
    memcpy(out + 30, rec->enc_name, nl);
    uint32_t crc = adm_crc32c(out, body_len);
    adm_put_le32(out + body_len, crc);
    *out_len = total;
    return ADM_OK;
}

AdmStatus adm_admd_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmDestroyRec *out) {
    if (buf == NULL || exp_ed == NULL || exp_enc_name == NULL || out == NULL) {
        return ADM_ERR_BAD_RECORD;
    }
    if (len < 35u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint16_t nl = adm_get_le16(buf + 12);
    if (len != (size_t)34u + (size_t)nl || nl < 1u || nl > ADM_MAX_ENC_NAME_BYTES) {
        return ADM_ERR_BAD_RECORD;
    }
    if (memcmp(buf, "ADMD", 4) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + 4) != ADM_REC_VERSION) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + len - 4u) != adm_crc32c(buf, len - 4u)) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le16(buf + 10) != 0u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint8_t mode = buf[8];
    uint8_t cls = buf[9];
    if (!adm_durability_valid(mode, cls)) {
        return ADM_ERR_BAD_RECORD;
    }
    char ed[ADM_EDITION_ID_BYTES + 1];
    char nm[ADM_MAX_ENC_NAME_BYTES + 1];
    memcpy(ed, buf + 14, ADM_EDITION_ID_BYTES);
    ed[ADM_EDITION_ID_BYTES] = '\0';
    memcpy(nm, buf + 30, nl);
    nm[nl] = '\0';
    if (!adm_edition_id_valid(ed) || !adm_enc_name_valid(nm)) {
        return ADM_ERR_BAD_RECORD;
    }
    if (strcmp(ed, exp_ed) != 0 || strcmp(nm, exp_enc_name) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    out->mode = mode;
    out->cls = cls;
    memcpy(out->ed_id, ed, ADM_EDITION_ID_BYTES + 1);
    memcpy(out->enc_name, nm, nl + 1u);
    return ADM_OK;
}

/*
 * ADMF layout (lib/db_mobile/store.aln):
 *   magic(4) ver(4) boot_known(1) pad(3) name_len(2) boot_len(2)
 *   ed_id(16) enc_name(nl) boot_id(bl) crc32c(4) => 36 + nl + bl.
 */
AdmStatus adm_admf_encode(const AdmWriteFailedRec *rec, uint8_t *out, size_t out_cap, size_t *out_len) {
    if (rec == NULL || out == NULL || out_len == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (!adm_edition_id_valid(rec->ed_id) || !adm_enc_name_valid(rec->enc_name)) {
        return ADM_ERR_BAD_ARG;
    }
    size_t bl = strlen(rec->boot_id);
    if (rec->boot_known) {
        if (!adm_boot_id_valid(rec->boot_id)) {
            return ADM_ERR_BAD_ARG;
        }
    } else if (bl != 0u) {
        return ADM_ERR_BAD_ARG;
    }
    size_t nl = strlen(rec->enc_name);
    size_t body_len = 32u + nl + bl;
    size_t total = body_len + 4u;
    if (out_cap < total) {
        return ADM_ERR_BAD_ARG;
    }
    memcpy(out, "ADMF", 4);
    adm_put_le32(out + 4, ADM_REC_VERSION);
    out[8] = rec->boot_known ? 1u : 0u;
    out[9] = 0u;
    out[10] = 0u;
    out[11] = 0u;
    adm_put_le16(out + 12, (uint16_t)nl);
    adm_put_le16(out + 14, (uint16_t)bl);
    memcpy(out + 16, rec->ed_id, ADM_EDITION_ID_BYTES);
    memcpy(out + 32, rec->enc_name, nl);
    if (bl > 0u) {
        memcpy(out + 32 + nl, rec->boot_id, bl);
    }
    uint32_t crc = adm_crc32c(out, body_len);
    adm_put_le32(out + body_len, crc);
    *out_len = total;
    return ADM_OK;
}

AdmStatus adm_admf_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmWriteFailedRec *out) {
    if (buf == NULL || exp_ed == NULL || exp_enc_name == NULL || out == NULL) {
        return ADM_ERR_BAD_RECORD;
    }
    if (len < 37u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint16_t nl = adm_get_le16(buf + 12);
    uint16_t bl = adm_get_le16(buf + 14);
    if (nl < 1u || nl > ADM_MAX_ENC_NAME_BYTES || bl > ADM_MAX_BOOT_BYTES ||
        len != (size_t)36u + (size_t)nl + (size_t)bl) {
        return ADM_ERR_BAD_RECORD;
    }
    if (memcmp(buf, "ADMF", 4) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + 4) != ADM_REC_VERSION) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + len - 4u) != adm_crc32c(buf, len - 4u)) {
        return ADM_ERR_BAD_RECORD;
    }
    if (buf[9] != 0u || buf[10] != 0u || buf[11] != 0u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint8_t bkb = buf[8];
    if (bkb != 0u && bkb != 1u) {
        return ADM_ERR_BAD_RECORD;
    }
    char ed[ADM_EDITION_ID_BYTES + 1];
    char nm[ADM_MAX_ENC_NAME_BYTES + 1];
    char bid[ADM_MAX_BOOT_BYTES + 1];
    memcpy(ed, buf + 16, ADM_EDITION_ID_BYTES);
    ed[ADM_EDITION_ID_BYTES] = '\0';
    memcpy(nm, buf + 32, nl);
    nm[nl] = '\0';
    if (bl > 0u) {
        memcpy(bid, buf + 32 + nl, bl);
    }
    bid[bl] = '\0';
    if (!adm_edition_id_valid(ed) || !adm_enc_name_valid(nm) ||
        strcmp(ed, exp_ed) != 0 || strcmp(nm, exp_enc_name) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    if (bkb == 0u && bl != 0u) {
        return ADM_ERR_BAD_RECORD;
    }
    if (bkb == 1u && !adm_boot_id_valid(bid)) {
        return ADM_ERR_BAD_RECORD;
    }
    out->boot_known = (bkb == 1u);
    memcpy(out->boot_id, bid, bl + 1u);
    memcpy(out->ed_id, ed, ADM_EDITION_ID_BYTES + 1);
    memcpy(out->enc_name, nm, nl + 1u);
    return ADM_OK;
}

/*
 * ADMN 64 KiB manifest slot structural validity & header extraction (lib/db_mobile/segment.aln):
 *   0..3: "ADMN", 4..7: ver=1, 8..15: gen (u60 >= 1), 16: mode, 17: cls, 20..27: heap_budget (u60),
 *   65532..65535: CRC32C over 0..65532.
 */
AdmStatus adm_admn_slot_header(const uint8_t *slot, size_t len, AdmSlotHeader *out) {
    if (slot == NULL || out == NULL || len != ADM_ADMN_SLOT_BYTES) {
        return ADM_ERR_BAD_RECORD;
    }
    if (memcmp(slot, "ADMN", 4) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(slot + 4) != ADM_ADMN_VERSION) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(slot + ADM_ADMN_SLOT_BYTES - 4u) !=
        adm_crc32c(slot, ADM_ADMN_SLOT_BYTES - 4u)) {
        return ADM_ERR_BAD_RECORD;
    }
    uint64_t gen = adm_get_le64(slot + 8);
    if (gen < 1u || gen > ADM_U60_MAX) {
        return ADM_ERR_BAD_RECORD;
    }
    uint8_t mode = slot[16];
    uint8_t cls = slot[17];
    if (!adm_durability_valid(mode, cls)) {
        return ADM_ERR_BAD_RECORD;
    }
    uint64_t raw_bud = adm_get_le64(slot + 20);
    out->generation = gen;
    out->dur_mode = mode;
    out->dur_class = cls;
    out->heap_budget = (raw_bud > ADM_U60_MAX) ? INT64_C(-1) : (int64_t)raw_bud;
    return ADM_OK;
}
