/*
 * tests/media/sdk_c_test.c -- Comprehensive C11 SDK & concurrency stress test (Wave 11).
 *
 * Tests BOTH AMM_PROFILE=0 (decode-only) and AMM_PROFILE=1 (full), mixed -fshort-enums ABI,
 * validation edge cases, short AmmLimits allocation, encode output-slot overlap, exact NV21
 * length, large out_cap > 256 MiB, orientation-6 JPEG/WebP decode parity, PNG/WebP-LL/VP8/JPEG
 * encode, NV21 camera grading, POSIX cancellation safety, teardown failure, and deterministic
 * barrier/condvar-synchronized lifecycle/startup-failure/trap/shutdown stress
 * (clean under -O2 -DNDEBUG -Wall -Wextra -Werror -Wpedantic, ASan/UBSan, Valgrind, Helgrind).
 */
#if !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#include <pthread.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "amm_core.h"

#ifdef AMM_TESTING
extern int32_t amm_alien_lib_init(void);
extern int32_t amm_alien_lib_thread_detach(void);
extern int32_t amm_alien_lib_shutdown(void);
extern int64_t amm_native_exif_orient(const void *in_ptr, int64_t in_len,
                                      void *err_ptr, int64_t err_cap);
extern int64_t amm_native_decode(const void *in_ptr, int64_t in_len, const void *limits_ptr,
                                 void *alloc_ctx, void *meta_ptr,
                                 void *err_ptr, int64_t err_cap);
#endif

/* Always-active check macro (never stripped by -DNDEBUG). */
#define CHECK(cond) do { if (!(cond)) { \
    fprintf(stderr, "CHECK FAILED at %s:%d: %s\n", __FILE__, __LINE__, #cond); abort(); } } while (0)
#define M64_PLUS1  ((size_t)64u * 1024u * 1024u + 1u)
#define M256_PLUS1 ((size_t)256u * 1024u * 1024u + 1u)

/* Minimal valid 1x1 RGBA8 PNG (68 bytes). */
static const uint8_t k_tiny_png[] = {
    0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d,
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00,
    0x0d, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0xf8, 0xcf, 0xc0, 0xf0,
    0x1f, 0x00, 0x05, 0x00, 0x01, 0xff, 0x89, 0x99, 0x3d, 0x1d, 0x00, 0x00,
    0x00, 0x00, 0x49, 0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82
};

/* Minimal valid 3x3 VP8 WebP (from Wave 8 parity fixture). */
static const uint8_t k_tiny_vp8_webp[] = {
    0x52, 0x49, 0x46, 0x46, 0x52, 0x00, 0x00, 0x00, 0x57, 0x45, 0x42, 0x50,
    0x56, 0x50, 0x38, 0x20, 0x46, 0x00, 0x00, 0x00, 0x50, 0x02, 0x00, 0x9d,
    0x01, 0x2a, 0x03, 0x00, 0x03, 0x00, 0x01, 0x10, 0x34, 0x25, 0xa4, 0x02,
    0x74, 0x4c, 0x80, 0x7e, 0x80, 0x01, 0xd9, 0xb7, 0x5b, 0x18, 0x00, 0x00,
    0xfe, 0xf9, 0x3d, 0x25, 0xb1, 0xa3, 0x74, 0x0a, 0xf9, 0x00, 0xc6, 0x24,
    0x27, 0xcf, 0x8f, 0x52, 0x9d, 0x0d, 0xf2, 0x75, 0x03, 0x75, 0x40, 0x82,
    0x82, 0xaf, 0x55, 0x70, 0xbf, 0x5e, 0x0d, 0xfa, 0x8a, 0x8e, 0x9c, 0x6f,
    0xad, 0x87, 0x2a, 0x00, 0x00, 0x00
};

static uint32_t *alloc_short_limits(void) {
    uint32_t *p = (uint32_t *)malloc(sizeof(uint32_t));
    CHECK(p != NULL);
    *p = (uint32_t)sizeof(uint32_t);
    return p;
}

static void test_abi_layout(void) {
    static const struct { size_t got, want; } k_abi[] = {
        { sizeof(AmmError), 4u }, { sizeof(AmmPixelFormat), 4u }, { sizeof(AmmContainerFormat), 4u },
        { offsetof(AmmLimits, struct_size), 0u }, { offsetof(AmmLimits, max_width), 4u },
        { offsetof(AmmLimits, max_height), 8u }, { offsetof(AmmLimits, max_pixels), 16u },
        { offsetof(AmmLimits, max_bytes), 24u }, { offsetof(AmmLimits, max_frames), 32u },
        { offsetof(AmmLimits, max_input_bytes), 36u }, { offsetof(AmmLimits, max_output_bytes), 40u },
        { offsetof(AmmLimits, auto_orient), 44u }, { sizeof(AmmLimits), 48u },
        { offsetof(AmmImage, struct_size), 0u }, { offsetof(AmmImage, data), 8u },
        { offsetof(AmmImage, len), 16u }, { offsetof(AmmImage, width), 24u },
        { offsetof(AmmImage, height), 28u }, { offsetof(AmmImage, channels), 32u },
        { offsetof(AmmImage, pixel_format), 36u }, { offsetof(AmmImage, orientation), 40u },
        { offsetof(AmmImage, orientation_applied), 41u }, { sizeof(AmmImage), 48u },
    };
    CHECK(amm_abi_version() == 1u);
    for (size_t i = 0; i < sizeof(k_abi) / sizeof(k_abi[0]); ++i) CHECK(k_abi[i].got == k_abi[i].want);
}

static void test_abi_and_validation(void) {
    test_abi_layout();
    AmmLimits def = amm_limits_default();
    CHECK(def.struct_size == sizeof(AmmLimits) && def.max_frames == 64u && def.auto_orient == 1u);

    /* EXIF orientation validation & caps (must not poison worker). */
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), NULL) == AMM_ERR_INVALID_ARG);
    const struct { const uint8_t *in; size_t len; AmmError want; } k_exif[] = {
        { NULL, 10u, AMM_ERR_INVALID_ARG }, { k_tiny_png, 0u, AMM_ERR_INVALID_ARG },
        { k_tiny_png, M64_PLUS1, AMM_ERR_LIMIT_EXCEEDED },
        { k_tiny_png, M256_PLUS1, AMM_ERR_INVALID_ARG },
        { k_tiny_png, sizeof(k_tiny_png), AMM_OK },
    };
    for (size_t i = 0; i < sizeof(k_exif) / sizeof(k_exif[0]); ++i) {
        uint8_t ori = 7u;
        CHECK(amm_exif_orientation(k_exif[i].in, k_exif[i].len, &ori) == k_exif[i].want && ori == 1u);
    }

    AmmImage img;
    memset(&img, 0, sizeof(img));
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, &img) == AMM_ERR_INVALID_ARG);
    amm_image_init(&img);
    uint32_t *short_lim = alloc_short_limits();
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), (const AmmLimits *)short_lim, &img) == AMM_ERR_INVALID_ARG);
    free(short_lim);

    AmmLimits bad_lim = def, small_lim = def, big_in_lim = def;
    bad_lim.max_frames = 0u;
    small_lim.max_input_bytes = 8u;
    big_in_lim.max_input_bytes = 134217728u; /* 128 MiB */
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), &bad_lim, &img) == AMM_ERR_INVALID_ARG);
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), &small_lim, &img) == AMM_ERR_LIMIT_EXCEEDED);
    CHECK(amm_decode(k_tiny_png, M64_PLUS1, &big_in_lim, &img) == AMM_ERR_LIMIT_EXCEEDED);
    CHECK(amm_decode(k_tiny_png, M256_PLUS1, &big_in_lim, &img) == AMM_ERR_INVALID_ARG);

    /* Decode PNG, verify non-NULL out->data rejection, then decode VP8 WebP. */
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, &img) == AMM_OK);
    CHECK(img.data != NULL && img.width == 1u && img.height == 1u && img.channels == 4u &&
          img.pixel_format == AMM_PIX_RGBA8 && img.orientation == 1u && img.orientation_applied == 0u);
    uint8_t *saved_ptr = img.data;
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, &img) == AMM_ERR_INVALID_ARG && img.data == saved_ptr);
    amm_image_free(&img);
    CHECK(img.data == NULL && img.struct_size == sizeof(AmmImage));
    CHECK(amm_decode(k_tiny_vp8_webp, sizeof(k_tiny_vp8_webp), NULL, &img) == AMM_OK &&
          img.width == 3u && img.height == 3u && img.channels == 4u);
    amm_image_free(&img);

    /* Overlap checks (exif out inside in; decode out/in, out/limits, R581 partial tail). */
    uint8_t png_copy[sizeof(k_tiny_png)];
    memcpy(png_copy, k_tiny_png, sizeof(k_tiny_png));
    CHECK(amm_exif_orientation(png_copy, sizeof(png_copy), &png_copy[0]) == AMM_ERR_INVALID_ARG &&
          memcmp(png_copy, k_tiny_png, sizeof(k_tiny_png)) == 0);
    {
        union { AmmImage img_u; uint8_t raw[sizeof(AmmImage)]; } ai;
        uint8_t snap[sizeof(AmmImage)];
        amm_image_init(&ai.img_u); ai.img_u.width = 7u;
        memcpy(snap, ai.raw, sizeof(snap));
        CHECK(amm_decode(ai.raw, sizeof(ai.raw), NULL, &ai.img_u) == AMM_ERR_INVALID_ARG &&
              memcmp(ai.raw, snap, sizeof(snap)) == 0);
        union { AmmImage img_u; AmmLimits lim_u; } al;
        amm_image_init(&al.img_u);
        CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), &al.lim_u, &al.img_u) == AMM_ERR_INVALID_ARG &&
              al.img_u.struct_size == sizeof(AmmImage));
        union { uint64_t align[16]; uint8_t raw[128]; } lbuf;
        memset(&lbuf, 0, sizeof(lbuf));
        AmmImage oval; amm_image_init(&oval); oval.width = 7u;
        memcpy(lbuf.raw, &def, sizeof(def));
        memcpy(lbuf.raw + 8, &oval, sizeof(oval));
        uint8_t lsnap[sizeof(lbuf.raw)];
        memcpy(lsnap, lbuf.raw, sizeof(lsnap));
        CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), (const AmmLimits *)(const void *)lbuf.raw,
                         (AmmImage *)(void *)(lbuf.raw + 8)) == AMM_ERR_INVALID_ARG &&
              strstr(amm_last_error(), "overlapping") != NULL && memcmp(lbuf.raw, lsnap, sizeof(lsnap)) == 0);
    }

    static const uint8_t garbage[8] = {1, 2, 3, 4, 5, 6, 7, 8};
    CHECK(amm_decode(garbage, sizeof(garbage), NULL, &img) == AMM_ERR_UNSUPPORTED_FORMAT && amm_last_error()[0] != '\0');

    /* Encode output-slot overlap & single-NULL tests (valid in BOTH profiles). */
    uint8_t sentinel = 0x5au, *ob = &sentinel, px[16];
    size_t ol = 12345u;
    memset(px, 0x77, sizeof(px));
    CHECK(amm_encode(px, sizeof(px), 2u, 2u, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL, &ob, NULL) == AMM_ERR_INVALID_ARG && ob == NULL);
    ob = &sentinel;
    CHECK(amm_encode(px, sizeof(px), 2u, 2u, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL, NULL, &ol) == AMM_ERR_INVALID_ARG && ol == 0u);
    uint8_t *alias_buf = &sentinel, *saved_alias = alias_buf;
    size_t alias_len = 999u;
    CHECK(amm_encode((const uint8_t *)&alias_buf, sizeof(alias_buf), 2u, 1u, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL,
                     &alias_buf, &alias_len) == AMM_ERR_INVALID_ARG && alias_buf == saved_alias && alias_len == 999u);
    union { uint8_t *p; size_t n; } shared;
    shared.n = 0x12345678u;
    CHECK(amm_encode(px, sizeof(px), 2u, 2u, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL, &shared.p, &shared.n) == AMM_ERR_INVALID_ARG &&
          shared.n == 0x12345678u);
}

#if AMM_PROFILE == 0
static void test_profile_decode_only(void) {
    uint8_t px[12] = {0}, nv21[24] = {0}, rgba[64] = {0}, dummy = 0u, *out_buf = NULL;
    size_t out_len = 0u;
    CHECK(amm_encode(px, sizeof(px), 2u, 2u, AMM_PIX_RGB8, AMM_FMT_PNG, 75u, NULL, &out_buf, &out_len) == AMM_ERR_PROFILE_DISABLED &&
          out_buf == NULL && out_len == 0u);
    CHECK(amm_camera_nv21_grade(nv21, sizeof(nv21), 4u, 4u, 4u, 4u, 4u, 4u, 0u, 1u, rgba, sizeof(rgba)) == AMM_ERR_PROFILE_DISABLED);

    AmmProbe pr; amm_probe_init(&pr); pr.width = 777u;
    CHECK(amm_probe(k_tiny_png, sizeof(k_tiny_png), NULL) == AMM_ERR_INVALID_ARG);
    pr.struct_size = 0u;
    CHECK(amm_probe(k_tiny_png, sizeof(k_tiny_png), &pr) == AMM_ERR_INVALID_ARG && pr.width == 777u);
    pr.struct_size = (uint32_t)sizeof(AmmProbe);
    CHECK(amm_probe(k_tiny_png, sizeof(k_tiny_png), &pr) == AMM_ERR_PROFILE_DISABLED && pr.width == 777u);
    CHECK(amm_probe((const uint8_t *)&pr, sizeof(pr), &pr) == AMM_ERR_PROFILE_DISABLED && pr.width == 777u);

    AmmImage reg; amm_image_init(&reg); reg.width = 555u;
    CHECK(amm_decode_region(k_tiny_png, sizeof(k_tiny_png), 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_PROFILE_DISABLED && reg.width == 555u);
    CHECK(amm_decode_region((const uint8_t *)&reg, sizeof(reg), 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_PROFILE_DISABLED && reg.width == 555u);
    reg.data = &dummy;
    CHECK(amm_decode_region(k_tiny_png, sizeof(k_tiny_png), 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_INVALID_ARG && reg.data == &dummy);

    AmmImage th; amm_image_init(&th); th.width = 444u;
    CHECK(amm_decode_thumbnail(k_tiny_png, sizeof(k_tiny_png), 8u, 8u, NULL, &th) == AMM_ERR_PROFILE_DISABLED && th.width == 444u);
    CHECK(amm_decode_thumbnail((const uint8_t *)&th, sizeof(th), 8u, 8u, NULL, &th) == AMM_ERR_PROFILE_DISABLED && th.width == 444u);
    th.data = &dummy;
    CHECK(amm_decode_thumbnail(k_tiny_png, sizeof(k_tiny_png), 8u, 8u, NULL, &th) == AMM_ERR_INVALID_ARG && th.data == &dummy);

    AmmMeta mt; amm_meta_init(&mt); mt.icc_len = 333u;
    CHECK(amm_extract_meta(k_tiny_png, sizeof(k_tiny_png), &mt) == AMM_ERR_PROFILE_DISABLED && mt.icc_len == 333u);
    CHECK(amm_extract_meta((const uint8_t *)&mt, sizeof(mt), &mt) == AMM_ERR_PROFILE_DISABLED && mt.icc_len == 333u);
    mt.icc_data = &dummy;
    CHECK(amm_extract_meta(k_tiny_png, sizeof(k_tiny_png), &mt) == AMM_ERR_INVALID_ARG && mt.icc_data == &dummy);
    mt.icc_data = NULL; mt.icc_len = 0u;
    amm_meta_free(&mt); amm_meta_free(&mt); amm_meta_free(NULL);
}
#else
static uint8_t *inject_jpeg_exif_ori(const uint8_t *jpg, size_t jpg_len, uint8_t ori, size_t *out_len) {
    static const uint8_t tiff_hdr[26] = {
        0x49, 0x49, 42, 0, 8, 0, 0, 0, 1, 0,
        0x12, 0x01, 3, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    };
    size_t seg_len = 2u + 6u + sizeof(tiff_hdr), total = 2u + 2u + seg_len + (jpg_len - 2u);
    uint8_t *buf = (uint8_t *)malloc(total);
    CHECK(buf != NULL);
    buf[0] = 0xff; buf[1] = 0xd8; buf[2] = 0xff; buf[3] = 0xe1;
    buf[4] = (uint8_t)((seg_len >> 8) & 0xffu); buf[5] = (uint8_t)(seg_len & 0xffu);
    memcpy(buf + 6, "Exif\0", 6u);
    memcpy(buf + 12, tiff_hdr, sizeof(tiff_hdr));
    buf[12 + 18] = ori;
    memcpy(buf + 12 + sizeof(tiff_hdr), jpg + 2, jpg_len - 2u);
    *out_len = total;
    return buf;
}

static void test_full_encode_decode(const uint8_t *rgb, size_t rgb_len,
                                    const uint8_t *rgba, size_t rgba_len, uint32_t w, uint32_t h) {
    uint8_t *enc = NULL;
    size_t enc_len = 0u;
    uint32_t *short_lim = alloc_short_limits();
    CHECK(amm_encode(rgba, rgba_len, w, h, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u,
                     (const AmmLimits *)short_lim, &enc, &enc_len) == AMM_ERR_INVALID_ARG);
    free(short_lim);
    CHECK(amm_encode(rgba, rgba_len, w, h, AMM_PIX_RGBA8, AMM_FMT_JPEG, 75u, NULL, &enc, &enc_len) == AMM_ERR_INVALID_ARG);
    CHECK(amm_encode(rgba, rgba_len, w, h, AMM_PIX_RGBA8, AMM_FMT_WEBP_VP8, 75u, NULL, &enc, &enc_len) == AMM_ERR_INVALID_ARG);

    /* PNG, WebP-LL (lossless exact), and WebP-VP8 round-trips. */
    const struct { const uint8_t *px; size_t len; AmmPixelFormat pfmt; AmmContainerFormat fmt; int exact; } k_rt[] = {
        { rgba, rgba_len, AMM_PIX_RGBA8, AMM_FMT_PNG, 1 },
        { rgba, rgba_len, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 1 },
        { rgb, rgb_len, AMM_PIX_RGB8, AMM_FMT_WEBP_VP8, 0 },
    };
    AmmImage dec; amm_image_init(&dec);
    for (size_t i = 0; i < sizeof(k_rt) / sizeof(k_rt[0]); ++i) {
        CHECK(amm_encode(k_rt[i].px, k_rt[i].len, w, h, k_rt[i].pfmt, k_rt[i].fmt, 75u, NULL, &enc, &enc_len) == AMM_OK);
        CHECK(amm_decode(enc, enc_len, NULL, &dec) == AMM_OK && dec.width == w && dec.height == h);
        if (k_rt[i].exact) CHECK(dec.len == k_rt[i].len && memcmp(dec.data, k_rt[i].px, k_rt[i].len) == 0);
        amm_image_free(&dec); amm_buffer_free(enc);
    }

    /* Large (128 MiB) & tight (64 B / 80 B / 20 B) max_output_bytes + JPEG q=0. */
    AmmLimits lbig = amm_limits_default(), lsmall = amm_limits_default(), l80 = amm_limits_default();
    lbig.max_output_bytes = 128u * 1024u * 1024u;
    lsmall.max_output_bytes = 64u;
    l80.max_output_bytes = 80u;
    CHECK(amm_encode(rgb, rgb_len, w, h, AMM_PIX_RGB8, AMM_FMT_JPEG, 0u, &lbig, &enc, &enc_len) == AMM_OK && enc && enc_len > 0u);
    amm_buffer_free(enc);
    CHECK(amm_encode(rgb, rgb_len, w, h, AMM_PIX_RGB8, AMM_FMT_WEBP_VP8, 75u, &lbig, &enc, &enc_len) == AMM_OK && enc && enc_len > 0u);
    amm_buffer_free(enc);
    CHECK(amm_encode(rgb, rgb_len, w, h, AMM_PIX_RGB8, AMM_FMT_JPEG, 95u, &lsmall, &enc, &enc_len) == AMM_ERR_LIMIT_EXCEEDED && !enc && !enc_len);
    CHECK(amm_encode(rgb, rgb_len, w, h, AMM_PIX_RGB8, AMM_FMT_WEBP_VP8, 75u, &lsmall, &enc, &enc_len) == AMM_ERR_LIMIT_EXCEEDED && !enc && !enc_len);
    uint8_t px1[4] = {10u, 20u, 30u, 255u};
    CHECK(amm_encode(px1, sizeof(px1), 1u, 1u, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75u, &l80, &enc, &enc_len) == AMM_OK && enc && enc_len > 0u && enc_len <= 80u);
    amm_buffer_free(enc);
    l80.max_output_bytes = 20u;
    CHECK(amm_encode(px1, sizeof(px1), 1u, 1u, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75u, &l80, &enc, &enc_len) == AMM_ERR_LIMIT_EXCEEDED && !enc && !enc_len);
    CHECK(amm_encode(px1, sizeof(px1), 1u, 1u, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75u, &lbig, &enc, &enc_len) == AMM_OK && enc && enc_len > 0u);
    amm_buffer_free(enc);

    /* JPEG EXIF orientation 6 auto_orient=1 vs auto_orient=0. */
    CHECK(amm_encode(rgb, rgb_len, w, h, AMM_PIX_RGB8, AMM_FMT_JPEG, 85u, NULL, &enc, &enc_len) == AMM_OK);
    size_t ori6_len = 0u;
    uint8_t *ori6 = inject_jpeg_exif_ori(enc, enc_len, 6u, &ori6_len), parsed_ori = 1u;
    amm_buffer_free(enc);
    CHECK(amm_exif_orientation(ori6, ori6_len, &parsed_ori) == AMM_OK && parsed_ori == 6u);
    for (uint8_t ao = 0u; ao <= 1u; ++ao) {
        AmmLimits lim = amm_limits_default(); lim.auto_orient = ao;
        CHECK(amm_decode(ori6, ori6_len, &lim, &dec) == AMM_OK &&
              dec.width == (ao ? h : w) && dec.height == (ao ? w : h) &&
              dec.orientation == 6u && dec.orientation_applied == ao);
        amm_image_free(&dec);
    }
    free(ori6);

    /* NV21 camera grading: exact len, +1 rejection, >256 MiB out_cap, overlap, bad stride. */
    uint8_t nv21[16u * 16u + 8u * 16u], nv21_extra[sizeof(nv21) + 1u], out_rgba[8u * 8u * 4u];
    memset(nv21, 128, sizeof(nv21)); memset(nv21_extra, 128, sizeof(nv21_extra));
    CHECK(amm_camera_nv21_grade(nv21, sizeof(nv21), 16u, 16u, 16u, 16u, 8u, 8u, 1u, 42u, out_rgba, sizeof(out_rgba)) == AMM_OK);
    CHECK(amm_camera_nv21_grade(nv21_extra, sizeof(nv21_extra), 16u, 16u, 16u, 16u, 8u, 8u, 1u, 42u, out_rgba, sizeof(out_rgba)) == AMM_ERR_INVALID_ARG);
    CHECK(amm_camera_nv21_grade(nv21, sizeof(nv21), 16u, 16u, 16u, 16u, 8u, 8u, 1u, 42u, out_rgba, (size_t)300u * 1024u * 1024u) == AMM_OK);
    CHECK(amm_camera_nv21_grade(nv21, sizeof(nv21), 16u, 16u, 16u, 16u, 4u, 4u, 0u, 1u, nv21, 64u) == AMM_ERR_INVALID_ARG);
    CHECK(amm_camera_nv21_grade(nv21, sizeof(nv21), 16u, 16u, 1u, 16u, 8u, 8u, 0u, 1u, out_rgba, 1u) == AMM_ERR_INVALID_ARG);
}

static void test_full_probe_region_thumb(const uint8_t *rgba, size_t rgba_len, uint32_t w, uint32_t h) {
    uint8_t *png_buf = NULL;
    size_t png_len = 0u;
    CHECK(amm_encode(rgba, rgba_len, w, h, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL, &png_buf, &png_len) == AMM_OK);

    static const uint8_t k_idx_png[] = {
        0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d,
        0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x03,
        0x08, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x03, 0x50, 0x4c, 0x54, 0x45, 0x11, 0x22, 0x33, 0x00, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x01, 0x74, 0x52, 0x4e, 0x53, 0x80, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x44, 0x41, 0x54, 0x00, 0x00, 0x00, 0x00
    };
    static const uint8_t k_sof2_jpg[] = {
        0xff, 0xd8, 0xff, 0xc2, 0x00, 0x11, 0x08, 0x00, 0x06, 0x00, 0x0a, 0x03,
        0x01, 0x11, 0x00, 0x02, 0x11, 0x01, 0x03, 0x11, 0x01, 0xff, 0xd9
    };
    static const uint8_t k_cmyk_jpg[] = {
        0xff, 0xd8, 0xff, 0xc0, 0x00, 0x14, 0x08, 0x00, 0x08, 0x00, 0x0c, 0x04,
        0x01, 0x11, 0x00, 0x02, 0x11, 0x01, 0x03, 0x11, 0x01, 0x04, 0x11, 0x00, 0xff, 0xd9
    };
    static const uint8_t k_12bit_jpg[] = {
        0xff, 0xd8, 0xff, 0xc1, 0x00, 0x11, 0x0c, 0x00, 0x06, 0x00, 0x0a, 0x03,
        0x01, 0x11, 0x00, 0x02, 0x11, 0x01, 0x03, 0x11, 0x01, 0xff, 0xd9
    };
    static const uint8_t k_gif[] = { 'G', 'I', 'F', '8', '9', 'a', 4, 0, 3, 0, 0, 0, 0, 0x3b };
    static const uint8_t k_bmp[54] = {
        'B', 'M', 54, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0,
        40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0
    };
    static const uint8_t k_webp_anim[] = {
        'R', 'I', 'F', 'F', 22, 0, 0, 0, 'W', 'E', 'B', 'P',
        'V', 'P', '8', 'X', 10, 0, 0, 0, 0x02, 0, 0, 0, 4, 0, 0, 3, 0, 0
    };
    const struct { const uint8_t *d; size_t n; int ok; uint32_t fmt, w, h, ch, bd, prog; } k_pr[] = {
        { png_buf, png_len, 1, AMM_FMT_PNG, w, h, 4u, 8u, 0u },
        { k_idx_png, sizeof(k_idx_png), 1, AMM_FMT_PNG, 2u, 3u, 4u, 8u, 0u },
        { k_sof2_jpg, sizeof(k_sof2_jpg), 1, AMM_FMT_JPEG, 10u, 6u, 3u, 0u, 1u },
        { k_cmyk_jpg, sizeof(k_cmyk_jpg), 1, AMM_FMT_JPEG, 12u, 8u, 4u, 0u, 0u },
        { k_12bit_jpg, sizeof(k_12bit_jpg), 0, 0u, 0u, 0u, 0u, 0u, 0u },
        { k_gif, sizeof(k_gif), 1, AMM_FMT_GIF, 4u, 3u, 4u, 0u, 0u },
        { k_bmp, sizeof(k_bmp), 1, AMM_FMT_BMP, 2u, 2u, 3u, 0u, 0u },
        { k_webp_anim, sizeof(k_webp_anim), 1, AMM_FMT_WEBP_ANIM, 5u, 4u, 4u, 0u, 0u },
    };
    for (size_t i = 0; i < sizeof(k_pr) / sizeof(k_pr[0]); ++i) {
        AmmProbe pr; amm_probe_init(&pr);
        AmmError rc = amm_probe(k_pr[i].d, k_pr[i].n, &pr);
        if (!k_pr[i].ok) {
            CHECK(rc != AMM_OK && pr.struct_size == (uint32_t)sizeof(AmmProbe) && pr.format == 0u);
        } else {
            CHECK(rc == AMM_OK && pr.format == k_pr[i].fmt && pr.width == k_pr[i].w &&
                  pr.height == k_pr[i].h && pr.channels == k_pr[i].ch && pr.progressive == k_pr[i].prog);
            if (k_pr[i].bd) CHECK(pr.bit_depth == k_pr[i].bd);
            if (i == 0u) CHECK(pr.interlaced == 0u && pr.orientation == 1u);
        }
    }

    /* Region decode: pixel parity + asymmetric AmmLimits + max_output_bytes cap. */
    AmmImage reg; amm_image_init(&reg);
    CHECK(amm_decode_region(png_buf, png_len, 2u, 1u, 5u, 3u, NULL, &reg) == AMM_OK &&
          reg.width == 5u && reg.height == 3u && reg.channels == 4u && reg.len == 60u &&
          reg.orientation == 1u && reg.orientation_applied == 0u);
    for (uint32_t ry = 0u; ry < 3u; ++ry)
        for (uint32_t rx = 0u; rx < 5u; ++rx)
            CHECK(memcmp(reg.data + ((size_t)ry * 5u + rx) * 4u,
                         rgba + ((size_t)(ry + 1u) * w + rx + 2u) * 4u, 4u) == 0);
    amm_image_free(&reg);

    AmmLimits lim = amm_limits_default();
    lim.max_width = 7u; lim.max_height = 10u;
    CHECK(amm_decode_region(png_buf, png_len, 0u, 0u, 2u, 2u, &lim, &reg) == AMM_ERR_LIMIT_EXCEEDED &&
          reg.data == NULL && reg.struct_size == (uint32_t)sizeof(AmmImage));
    lim.max_width = 8u; lim.max_height = 4u;
    CHECK(amm_decode_region(png_buf, png_len, 0u, 0u, 2u, 2u, &lim, &reg) == AMM_OK);
    amm_image_free(&reg);
    lim = amm_limits_default(); lim.max_output_bytes = 59u;
    CHECK(amm_decode_region(png_buf, png_len, 2u, 1u, 5u, 3u, &lim, &reg) == AMM_ERR_LIMIT_EXCEEDED);
    lim.max_output_bytes = 60u;
    CHECK(amm_decode_region(png_buf, png_len, 2u, 1u, 5u, 3u, &lim, &reg) == AMM_OK);
    amm_image_free(&reg);

    /* Thumbnail contract: pre-submit preservation, post-submit reset, EXIF orient=6. */
    AmmImage th; amm_image_init(&th); th.width = 987u;
    CHECK(amm_decode_thumbnail(png_buf, png_len, 0u, 8u, NULL, &th) == AMM_ERR_INVALID_ARG && th.width == 987u);
    CHECK(amm_decode_thumbnail(png_buf, png_len, 8u, 65536u, NULL, &th) == AMM_ERR_INVALID_ARG && th.width == 987u);
    CHECK(amm_decode_thumbnail((const uint8_t *)&th, sizeof(th), 8u, 8u, NULL, &th) == AMM_ERR_INVALID_ARG && th.width == 987u);
    CHECK(amm_decode_thumbnail(png_buf, M256_PLUS1, 8u, 8u, NULL, &th) == AMM_ERR_INVALID_ARG && th.width == 987u);
    CHECK(amm_decode_thumbnail(png_buf, M64_PLUS1, 8u, 8u, NULL, &th) == AMM_ERR_LIMIT_EXCEEDED && th.width == 987u);
    const uint8_t bad_bytes[4] = {1, 2, 3, 4};
    CHECK(amm_decode_thumbnail(bad_bytes, sizeof(bad_bytes), 8u, 8u, NULL, &th) == AMM_ERR_UNSUPPORTED_FORMAT &&
          th.width == 0u && th.data == NULL && th.struct_size == (uint32_t)sizeof(AmmImage));
    amm_buffer_free(png_buf);

    uint8_t *jb16 = NULL, rgb16[16 * 12 * 3];
    size_t jl16 = 0u, o6len = 0u;
    for (size_t i = 0; i < sizeof(rgb16); ++i) rgb16[i] = (uint8_t)((i * 7u) & 0xffu);
    CHECK(amm_encode(rgb16, sizeof(rgb16), 16u, 12u, AMM_PIX_RGB8, AMM_FMT_JPEG, 90u, NULL, &jb16, &jl16) == AMM_OK);
    uint8_t *jo6 = inject_jpeg_exif_ori(jb16, jl16, 6u, &o6len);
    amm_buffer_free(jb16);
    for (uint8_t ao = 0u; ao <= 1u; ++ao) {
        AmmLimits lt = amm_limits_default(); lt.auto_orient = ao;
        CHECK(amm_decode_thumbnail(jo6, o6len, 8u, 8u, &lt, &th) == AMM_OK &&
              th.width == (ao ? 6u : 8u) && th.height == (ao ? 8u : 6u) &&
              th.channels == 3u && th.orientation == 6u && th.orientation_applied == ao);
        amm_image_free(&th);
    }
    free(jo6);
}

static void test_full_meta(const uint8_t *rgb, size_t rgb_len, uint32_t w, uint32_t h) {
    uint8_t *jpg_buf = NULL;
    size_t jpg_len = 0u, o6_len = 0u;
    CHECK(amm_encode(rgb, rgb_len, w, h, AMM_PIX_RGB8, AMM_FMT_JPEG, 85u, NULL, &jpg_buf, &jpg_len) == AMM_OK);
    uint8_t *o6 = inject_jpeg_exif_ori(jpg_buf, jpg_len, 6u, &o6_len);
    amm_buffer_free(jpg_buf);

    AmmMeta meta; amm_meta_init(&meta);
    CHECK(amm_extract_meta(o6, o6_len, &meta) == AMM_OK &&
          meta.icc_data == NULL && meta.icc_len == 0u &&
          meta.exif_data != NULL && meta.exif_len == 26u &&
          meta.exif_data[0] == 'I' && meta.exif_data[1] == 'I' && meta.exif_data[2] == 42u &&
          meta.xmp_data == NULL && meta.xmp_len == 0u);
    amm_meta_free(&meta);
    CHECK(meta.struct_size == (uint32_t)sizeof(AmmMeta) && meta.exif_data == NULL && meta.exif_len == 0u);
    amm_meta_free(&meta);

#ifdef AMM_TESTING
    extern void amm_test_set_fail_meta_slot(int slot);
    static const uint8_t icc_hdr[14] = {'I','C','C','_','P','R','O','F','I','L','E',0,1,1};
    static const uint8_t xmp_hdr[29] = "http://ns.adobe.com/xap/1.0/";
    static const uint8_t xmp_body[12] = {'<','x',':','x','m','p','m','e','t','a','/','>'};
    uint8_t *j3 = (uint8_t *)malloc(o6_len + (2u + 2u + 14u + 16u) + (2u + 2u + 29u + 12u));
    CHECK(j3 != NULL);
    size_t p3 = 0u;
    j3[p3++] = 0xFFu; j3[p3++] = 0xD8u;
    j3[p3++] = 0xFFu; j3[p3++] = 0xE2u; j3[p3++] = 0u; j3[p3++] = 32u;
    memcpy(j3 + p3, icc_hdr, 14u); p3 += 14u; memset(j3 + p3, 0x41, 16u); p3 += 16u;
    j3[p3++] = 0xFFu; j3[p3++] = 0xE1u; j3[p3++] = 0u; j3[p3++] = 43u;
    memcpy(j3 + p3, xmp_hdr, 29u); p3 += 29u; memcpy(j3 + p3, xmp_body, 12u); p3 += 12u;
    memcpy(j3 + p3, o6 + 2u, o6_len - 2u);
    size_t j3_len = p3 + (o6_len - 2u);

    for (int fail_slot = 1; fail_slot <= 2; ++fail_slot) {
        AmmMeta mf; amm_meta_init(&mf);
        amm_test_set_fail_meta_slot(fail_slot);
        AmmError rcf = amm_extract_meta(j3, j3_len, &mf);
        amm_test_set_fail_meta_slot(-1);
        CHECK(rcf == AMM_ERR_OOM && mf.struct_size == (uint32_t)sizeof(AmmMeta) &&
              !mf.icc_data && !mf.exif_data && !mf.xmp_data &&
              !mf.icc_len && !mf.exif_len && !mf.xmp_len);
    }
    AmmMeta m3; amm_meta_init(&m3);
    CHECK(amm_extract_meta(j3, j3_len, &m3) == AMM_OK &&
          m3.icc_data && m3.icc_len == 16u && m3.exif_data && m3.exif_len == 26u &&
          m3.xmp_data && m3.xmp_len == 12u);
    amm_meta_free(&m3);
    free(j3);
#endif
    free(o6);
}

static void test_profile_full(void) {
    const uint32_t w = 8u, h = 4u;
    uint8_t rgb[8u * 4u * 3u], rgba[8u * 4u * 4u];
    for (uint32_t y = 0u; y < h; ++y)
        for (uint32_t x = 0u; x < w; ++x) {
            size_t i = (size_t)(y * w + x);
            rgb[i * 3u + 0u] = rgba[i * 4u + 0u] = (uint8_t)((x * 31u) & 0xffu);
            rgb[i * 3u + 1u] = rgba[i * 4u + 1u] = (uint8_t)((y * 63u) & 0xffu);
            rgb[i * 3u + 2u] = rgba[i * 4u + 2u] = (uint8_t)(((x + y) * 19u) & 0xffu);
            rgba[i * 4u + 3u] = 255u;
        }
    test_full_encode_decode(rgb, sizeof(rgb), rgba, sizeof(rgba), w, h);
    test_full_probe_region_thumb(rgba, sizeof(rgba), w, h);
    test_full_meta(rgb, sizeof(rgb), w, h);
}
#endif

#ifdef AMM_TESTING
typedef struct { int id; AmmError rc; char msg[512]; } CallerArg;

static pthread_mutex_t g_sync_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t  g_sync_cv = PTHREAD_COND_INITIALIZER;
static int g_barrier_count = 0, g_hook_reached = 0, g_hook_release = 0;

static void copy_last_err(char dst[512]) {
    const char *e = amm_last_error();
    size_t n = strlen(e);
    if (n >= 512u) n = 511u;
    memcpy(dst, e, n); dst[n] = '\0';
}

static void reset_sync(void) {
    pthread_mutex_lock(&g_sync_mu);
    g_barrier_count = g_hook_reached = g_hook_release = 0;
    pthread_mutex_unlock(&g_sync_mu);
}

static void sync_hook_wait(void) {
    pthread_mutex_lock(&g_sync_mu);
    g_hook_reached = 1; pthread_cond_broadcast(&g_sync_cv);
    while (!g_hook_release) pthread_cond_wait(&g_sync_cv, &g_sync_mu);
    pthread_mutex_unlock(&g_sync_mu);
}

static void sync_wait_reached(void) {
    pthread_mutex_lock(&g_sync_mu);
    while (!g_hook_reached) pthread_cond_wait(&g_sync_cv, &g_sync_mu);
    pthread_mutex_unlock(&g_sync_mu);
}

static void sync_release_after_ms(long ms) {
    struct timespec sl = { 0, ms * 1000000L };
    nanosleep(&sl, NULL);
    pthread_mutex_lock(&g_sync_mu);
    g_hook_release = 1; pthread_cond_broadcast(&g_sync_cv);
    pthread_mutex_unlock(&g_sync_mu);
}

static void *tls_err_thread(void *v) {
    CallerArg *a = (CallerArg *)v;
    uint8_t ori = 1u;
    static const uint8_t bad[4] = {1, 2, 3, 4};
    if (a->id == 0) a->rc = amm_exif_orientation(NULL, 0u, &ori);
    else if (a->id == 1) a->rc = amm_exif_orientation(bad, sizeof(bad), &ori);
    else a->rc = amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, NULL);
    pthread_mutex_lock(&g_sync_mu);
    g_barrier_count++; pthread_cond_broadcast(&g_sync_cv);
    while (g_barrier_count < 3) pthread_cond_wait(&g_sync_cv, &g_sync_mu);
    pthread_mutex_unlock(&g_sync_mu);
    copy_last_err(a->msg);
    return NULL;
}

static void *exif_caller_thread(void *v) {
    CallerArg *a = (CallerArg *)v;
    uint8_t ori = 1u;
    a->rc = amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori);
    return NULL;
}

static void *shutdown_thread(void *v) {
    CallerArg *a = (CallerArg *)v;
    a->rc = amm_shutdown();
    copy_last_err(a->msg);
    return NULL;
}

static void test_s1_tls_and_clean_shutdown(void) {
    reset_sync();
    pthread_t th[3];
    CallerArg ca[3];
    memset(ca, 0, sizeof(ca));
    for (int i = 0; i < 3; ++i) { ca[i].id = i; CHECK(pthread_create(&th[i], NULL, tls_err_thread, &ca[i]) == 0); }
    for (int i = 0; i < 3; ++i) { CHECK(pthread_join(th[i], NULL) == 0 && ca[i].rc != AMM_OK && ca[i].msg[0] != '\0'); }
    CHECK(strcmp(ca[0].msg, ca[1].msg) != 0 && strcmp(ca[1].msg, ca[2].msg) != 0 && strcmp(ca[0].msg, ca[2].msg) != 0);
    CHECK(amm_shutdown() == AMM_OK && amm_shutdown() == AMM_OK);
    uint8_t ori = 1u;
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_SHUTDOWN);
}

static void test_s2_starting_race(void) {
    reset_sync();
    AmmTestHooks h; memset(&h, 0, sizeof(h)); h.on_starting_hook = sync_hook_wait;
    amm_test_set_hooks(&h);
    pthread_t t1, t2, ts;
    CallerArg a1 = {0, AMM_OK, ""}, a2 = {1, AMM_OK, ""}, as = {2, AMM_OK, ""};
    CHECK(pthread_create(&t1, NULL, exif_caller_thread, &a1) == 0);
    sync_wait_reached();
    CHECK(pthread_create(&t2, NULL, exif_caller_thread, &a2) == 0);
    CHECK(pthread_create(&ts, NULL, shutdown_thread, &as) == 0);
    sync_release_after_ms(5);
    CHECK(pthread_join(t1, NULL) == 0 && pthread_join(t2, NULL) == 0 && pthread_join(ts, NULL) == 0);
    CHECK(as.rc == AMM_OK && (a1.rc == AMM_OK || a1.rc == AMM_ERR_SHUTDOWN) && (a2.rc == AMM_OK || a2.rc == AMM_ERR_SHUTDOWN));
}

static void test_startup_fail(int fail_pt, int fail_init) {
    AmmTestHooks h; memset(&h, 0, sizeof(h));
    h.fail_pthread_create = fail_pt; h.fail_lib_init = fail_init;
    amm_test_set_hooks(&h);
    uint8_t ori = 1u;
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
    CHECK(amm_shutdown() == AMM_ERR_TRAPPED && amm_last_error()[0] != '\0');
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
}
static void test_s3_pthread_create_fail(void) { test_startup_fail(1, 0); }
static void test_s4_lib_init_fail(void) { test_startup_fail(0, 1); }

static void test_s4_teardown_fail(void) {
    uint8_t ori = 1u;
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_OK);
    AmmTestHooks h; memset(&h, 0, sizeof(h)); h.fail_teardown = 1;
    amm_test_set_hooks(&h);
    CHECK(amm_shutdown() == AMM_ERR_TRAPPED && strstr(amm_last_error(), "teardown failed") != NULL);
    CHECK(amm_shutdown() == AMM_ERR_TRAPPED);
}

static void test_s5_trap_during_draining(void) {
    uint8_t ori = 1u;
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_OK);
    reset_sync();
    AmmTestHooks h; memset(&h, 0, sizeof(h));
    h.on_cmd_enter_hook = sync_hook_wait; h.force_trap_once = 1;
    amm_test_set_hooks(&h);

    pthread_t t1, t2, t3, ts;
    CallerArg a1 = {0, AMM_OK, ""}, a2 = {1, AMM_OK, ""}, a3 = {2, AMM_OK, ""}, as = {3, AMM_OK, ""};
    CHECK(pthread_create(&t1, NULL, exif_caller_thread, &a1) == 0);
    sync_wait_reached();
    CHECK(pthread_create(&t2, NULL, exif_caller_thread, &a2) == 0 &&
          pthread_create(&t3, NULL, exif_caller_thread, &a3) == 0 &&
          pthread_create(&ts, NULL, shutdown_thread, &as) == 0);
    sync_release_after_ms(10);
    CHECK(pthread_join(t1, NULL) == 0 && pthread_join(t2, NULL) == 0 &&
          pthread_join(t3, NULL) == 0 && pthread_join(ts, NULL) == 0);
    CHECK(as.rc == AMM_ERR_TRAPPED && as.msg[0] != '\0' && a1.rc == AMM_ERR_TRAPPED &&
          (a2.rc == AMM_ERR_TRAPPED || a2.rc == AMM_ERR_SHUTDOWN) &&
          (a3.rc == AMM_ERR_TRAPPED || a3.rc == AMM_ERR_SHUTDOWN));

    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
    CHECK(amm_exif_orientation(k_tiny_png, M256_PLUS1, &ori) == AMM_ERR_INVALID_ARG);
    CHECK(amm_exif_orientation(k_tiny_png, M64_PLUS1, &ori) == AMM_ERR_LIMIT_EXCEEDED);
    AmmImage dimg; amm_image_init(&dimg);
    AmmLimits bl = amm_limits_default(); bl.max_input_bytes = 134217728u;
    CHECK(amm_decode(k_tiny_png, M256_PLUS1, &bl, &dimg) == AMM_ERR_INVALID_ARG);
    CHECK(amm_decode(k_tiny_png, M64_PLUS1, &bl, &dimg) == AMM_ERR_LIMIT_EXCEEDED);
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, &dimg) == AMM_ERR_TRAPPED);

#if AMM_PROFILE >= 1
    AmmProbe pr; amm_probe_init(&pr); pr.struct_size = 0u;
    CHECK(amm_probe(k_tiny_png, sizeof(k_tiny_png), &pr) == AMM_ERR_INVALID_ARG);
    pr.struct_size = (uint32_t)sizeof(AmmProbe);
    CHECK(amm_probe(k_tiny_png, M256_PLUS1, &pr) == AMM_ERR_INVALID_ARG);
    CHECK(amm_probe(k_tiny_png, M64_PLUS1, &pr) == AMM_ERR_LIMIT_EXCEEDED);
    CHECK(amm_probe(k_tiny_png, sizeof(k_tiny_png), &pr) == AMM_ERR_TRAPPED);

    AmmImage reg; amm_image_init(&reg);
    AmmLimits bad_lim = amm_limits_default(); bad_lim.max_output_bytes = 0u;
    CHECK(amm_decode_region(k_tiny_png, sizeof(k_tiny_png), 0u, 0u, 1u, 1u, &bad_lim, &reg) == AMM_ERR_INVALID_ARG);
    CHECK(amm_decode_region(k_tiny_png, M256_PLUS1, 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_INVALID_ARG);
    CHECK(amm_decode_region(k_tiny_png, M64_PLUS1, 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_LIMIT_EXCEEDED);
    CHECK(amm_decode_region(k_tiny_png, sizeof(k_tiny_png), 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_TRAPPED);

    AmmMeta mt; amm_meta_init(&mt);
    CHECK(amm_extract_meta(k_tiny_png, M256_PLUS1, &mt) == AMM_ERR_INVALID_ARG);
    CHECK(amm_extract_meta(k_tiny_png, M64_PLUS1, &mt) == AMM_ERR_LIMIT_EXCEEDED);
    CHECK(amm_extract_meta(k_tiny_png, sizeof(k_tiny_png), &mt) == AMM_ERR_TRAPPED);
#endif
}

static void test_s6_cancel_safety(void) {
    uint8_t ori = 1u;
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_OK);
    reset_sync();
    AmmTestHooks h; memset(&h, 0, sizeof(h)); h.on_cmd_enter_hook = sync_hook_wait;
    amm_test_set_hooks(&h);
    pthread_t t1;
    CallerArg a1 = {0, AMM_OK, ""};
    CHECK(pthread_create(&t1, NULL, exif_caller_thread, &a1) == 0);
    sync_wait_reached();
    CHECK(pthread_cancel(t1) == 0);
    sync_release_after_ms(5);
    CHECK(pthread_join(t1, NULL) == 0);
    amm_test_set_hooks(NULL);
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_OK && ori == 1u);
    CHECK(amm_shutdown() == AMM_OK);
}

static void test_s7_direct_ffi_guards(void) {
    CHECK(amm_alien_lib_init() == 0);
    char ebuf[256];
    uint8_t meta[24], lwire[56] = {0}, dummy_ctx[32] = {0};
    const uint64_t lw64[6] = {16384u, 16384u, 16777216u, 67108864u, 64u, 134217728u};
    for (int i = 0; i < 6; ++i)
        for (int b = 0; b < 8; ++b) lwire[i * 8 + b] = (uint8_t)((lw64[i] >> (b * 8)) & 0xFFu);
    lwire[48] = 1u;
    const uint32_t mout = 67108864u;
    for (int b = 0; b < 4; ++b) lwire[52 + b] = (uint8_t)((mout >> (b * 8)) & 0xFFu);
    CHECK(amm_native_exif_orient(k_tiny_png, (int64_t)67108865, ebuf, (int64_t)sizeof(ebuf)) == -3);
    CHECK(amm_native_exif_orient(k_tiny_png, (int64_t)sizeof(k_tiny_png), ebuf, (int64_t)sizeof(ebuf)) == 1);
    CHECK(amm_native_decode(k_tiny_png, (int64_t)67108865, lwire, dummy_ctx, meta, ebuf, (int64_t)sizeof(ebuf)) == -3);
    CHECK(amm_native_exif_orient(k_tiny_png, (int64_t)sizeof(k_tiny_png), ebuf, (int64_t)sizeof(ebuf)) == 1);
    CHECK(amm_alien_lib_thread_detach() == 0 && amm_alien_lib_shutdown() == 0);
}
#endif

int main(int argc, char **argv) {
#ifdef AMM_TESTING
    if (argc >= 2) {
        static const struct { const char *name; void (*fn)(void); } k_cases[] = {
            { "s2", test_s2_starting_race }, { "s3", test_s3_pthread_create_fail },
            { "s4", test_s4_lib_init_fail }, { "s4_td", test_s4_teardown_fail },
            { "s5", test_s5_trap_during_draining }, { "s6", test_s6_cancel_safety },
            { "s7", test_s7_direct_ffi_guards },
        };
        for (size_t i = 0; i < sizeof(k_cases) / sizeof(k_cases[0]); ++i) {
            if (strcmp(argv[1], k_cases[i].name) == 0) {
                k_cases[i].fn();
                printf("AMM_SDK_C_TEST_OK (profile=%d case=%s)\n", AMM_PROFILE, k_cases[i].name);
                return 0;
            }
        }
    }
#else
    (void)argc; (void)argv;
#endif
    test_abi_and_validation();
#if AMM_PROFILE == 0
    test_profile_decode_only();
#else
    test_profile_full();
    AmmMeta post_shut_meta; amm_meta_init(&post_shut_meta);
    {
        uint8_t px[12] = {10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110, 120}, *jb = NULL;
        size_t jl = 0u, ol = 0u;
        CHECK(amm_encode(px, sizeof(px), 2u, 2u, AMM_PIX_RGB8, AMM_FMT_JPEG, 85u, NULL, &jb, &jl) == AMM_OK);
        uint8_t *o6 = inject_jpeg_exif_ori(jb, jl, 6u, &ol);
        amm_buffer_free(jb);
        CHECK(amm_extract_meta(o6, ol, &post_shut_meta) == AMM_OK &&
              post_shut_meta.exif_data != NULL && post_shut_meta.exif_len == 26u);
        free(o6);
    }
#endif
#ifdef AMM_TESTING
    test_s1_tls_and_clean_shutdown();
#else
    CHECK(amm_shutdown() == AMM_OK);
#endif
#if AMM_PROFILE >= 1
    amm_meta_free(&post_shut_meta);
    CHECK(post_shut_meta.exif_data == NULL && post_shut_meta.struct_size == (uint32_t)sizeof(AmmMeta));
    uint8_t *eb = NULL, nv_dummy[6] = {0}, rgba_dummy[16] = {0};
    size_t el = 0u;
    CHECK(amm_encode(NULL, 0u, 1u, 1u, AMM_PIX_RGB8, 99u, 75u, NULL, &eb, &el) == AMM_ERR_UNSUPPORTED_FORMAT && !eb && !el);
    CHECK(amm_camera_nv21_grade(nv_dummy, sizeof(nv_dummy), 16u, 16u, 1u, 16u, 8u, 8u, 0u, 1u, rgba_dummy, 1u) == AMM_ERR_INVALID_ARG);
#endif
    printf("AMM_SDK_C_TEST_OK (profile=%d)\n", AMM_PROFILE);
    return 0;
}
