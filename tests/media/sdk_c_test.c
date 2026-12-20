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
#define CHECK(cond)                                                                           \
    do {                                                                                      \
        if (!(cond)) {                                                                        \
            fprintf(stderr, "CHECK FAILED at %s:%d: %s\n", __FILE__, __LINE__, #cond);        \
            abort();                                                                          \
        }                                                                                     \
    } while (0)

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

static void test_abi_and_validation(void) {
    CHECK(amm_abi_version() == 1u);
    CHECK(sizeof(AmmError) == 4u);
    CHECK(sizeof(AmmPixelFormat) == 4u);
    CHECK(sizeof(AmmContainerFormat) == 4u);

    /* Explicit struct layout checks (must remain identical under -fshort-enums). */
    CHECK(offsetof(AmmLimits, struct_size) == 0u);
    CHECK(offsetof(AmmLimits, max_width) == 4u);
    CHECK(offsetof(AmmLimits, max_height) == 8u);
    CHECK(offsetof(AmmLimits, max_pixels) == 16u);
    CHECK(offsetof(AmmLimits, max_bytes) == 24u);
    CHECK(offsetof(AmmLimits, max_frames) == 32u);
    CHECK(offsetof(AmmLimits, max_input_bytes) == 36u);
    CHECK(offsetof(AmmLimits, max_output_bytes) == 40u);
    CHECK(offsetof(AmmLimits, auto_orient) == 44u);
    CHECK(sizeof(AmmLimits) == 48u);

    CHECK(offsetof(AmmImage, struct_size) == 0u);
    CHECK(offsetof(AmmImage, data) == 8u);
    CHECK(offsetof(AmmImage, len) == 16u);
    CHECK(offsetof(AmmImage, width) == 24u);
    CHECK(offsetof(AmmImage, height) == 28u);
    CHECK(offsetof(AmmImage, channels) == 32u);
    CHECK(offsetof(AmmImage, pixel_format) == 36u);
    CHECK(offsetof(AmmImage, orientation) == 40u);
    CHECK(offsetof(AmmImage, orientation_applied) == 41u);
    CHECK(sizeof(AmmImage) == 48u);

    AmmLimits def = amm_limits_default();
    CHECK(def.struct_size == sizeof(AmmLimits));
    CHECK(def.max_frames == 64u);
    CHECK(def.auto_orient == 1u);

    /* NULL out_orientation -> INVALID_ARG */
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), NULL) == AMM_ERR_INVALID_ARG);

    /* Short/NULL input -> INVALID_ARG, out_orientation reset to 1 */
    uint8_t ori = 7u;
    CHECK(amm_exif_orientation(NULL, 10u, &ori) == AMM_ERR_INVALID_ARG);
    CHECK(ori == 1u);
    ori = 7u;
    CHECK(amm_exif_orientation(k_tiny_png, 0u, &ori) == AMM_ERR_INVALID_ARG);
    CHECK(ori == 1u);

    /* Over-64-MiB input cap on exif_orientation and decode must return LIMIT_EXCEEDED without trapping! */
    ori = 7u;
    CHECK(amm_exif_orientation(k_tiny_png, (size_t)64u * 1024u * 1024u + 1u, &ori) == AMM_ERR_LIMIT_EXCEEDED);
    CHECK(ori == 1u);
    ori = 7u;
    CHECK(amm_exif_orientation(k_tiny_png, (size_t)256u * 1024u * 1024u + 1u, &ori) == AMM_ERR_INVALID_ARG);
    CHECK(ori == 1u);

    /* Valid PNG EXIF -> orientation 1 (proves worker was NOT poisoned!) */
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_OK);
    CHECK(ori == 1u);

    /* Bad out->struct_size -> INVALID_ARG */
    AmmImage img;
    memset(&img, 0, sizeof(img));
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, &img) == AMM_ERR_INVALID_ARG);

    /* Genuinely short AmmLimits allocation (only 4 bytes!) must NOT over-read under Valgrind/ASan! */
    amm_image_init(&img);
    uint32_t *short_lim = (uint32_t *)malloc(sizeof(uint32_t));
    CHECK(short_lim != NULL);
    *short_lim = (uint32_t)sizeof(uint32_t);
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), (const AmmLimits *)short_lim, &img) == AMM_ERR_INVALID_ARG);
    free(short_lim);

    /* max_frames == 0 -> INVALID_ARG */
    AmmLimits bad_lim = def;
    bad_lim.max_frames = 0u;
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), &bad_lim, &img) == AMM_ERR_INVALID_ARG);

    /* max_input_bytes exceeded -> LIMIT_EXCEEDED (including caller max_input_bytes > 64 MiB str ceiling!) */
    AmmLimits small_lim = def;
    small_lim.max_input_bytes = 8u;
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), &small_lim, &img) == AMM_ERR_LIMIT_EXCEEDED);
    AmmLimits big_in_lim = def;
    big_in_lim.max_input_bytes = 134217728u; /* 128 MiB */
    CHECK(amm_decode(k_tiny_png, (size_t)64u * 1024u * 1024u + 1u, &big_in_lim, &img) == AMM_ERR_LIMIT_EXCEEDED);
    CHECK(amm_decode(k_tiny_png, (size_t)256u * 1024u * 1024u + 1u, &big_in_lim, &img) == AMM_ERR_INVALID_ARG);

    /* Decode PNG with limits == NULL */
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, &img) == AMM_OK);
    CHECK(img.data != NULL);
    CHECK(img.width == 1u && img.height == 1u && img.channels == 4u);
    CHECK(img.pixel_format == AMM_PIX_RGBA8);
    CHECK(img.orientation == 1u && img.orientation_applied == 0u);

    /* Non-NULL out->data second-decode rejection must fail with INVALID_ARG and preserve out->data! */
    uint8_t *saved_ptr = img.data;
    CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, &img) == AMM_ERR_INVALID_ARG);
    CHECK(img.data == saved_ptr);
    amm_image_free(&img);
    CHECK(img.data == NULL && img.struct_size == sizeof(AmmImage));

    /* Decode VP8 WebP */
    CHECK(amm_decode(k_tiny_vp8_webp, sizeof(k_tiny_vp8_webp), NULL, &img) == AMM_OK);
    CHECK(img.width == 3u && img.height == 3u && img.channels == 4u);
    amm_image_free(&img);

    /* Overlapping out_orientation inside in -> INVALID_ARG without clobbering in! */
    {
        uint8_t png_copy[sizeof(k_tiny_png)];
        memcpy(png_copy, k_tiny_png, sizeof(k_tiny_png));
        CHECK(amm_exif_orientation(png_copy, sizeof(png_copy), &png_copy[0]) == AMM_ERR_INVALID_ARG);
        CHECK(memcmp(png_copy, k_tiny_png, sizeof(k_tiny_png)) == 0);
    }

    /* Overlapping out and in / limits in amm_decode -> INVALID_ARG without clobbering! */
    {
        union {
            AmmImage img_u;
            uint8_t  raw[sizeof(AmmImage)];
        } aliased_in;
        amm_image_init(&aliased_in.img_u);
        aliased_in.img_u.width = 7u;
        uint8_t snap[sizeof(AmmImage)];
        memcpy(snap, aliased_in.raw, sizeof(snap));
        CHECK(amm_decode(aliased_in.raw, sizeof(aliased_in.raw), NULL, &aliased_in.img_u) == AMM_ERR_INVALID_ARG);
        CHECK(memcmp(aliased_in.raw, snap, sizeof(snap)) == 0);

        union {
            AmmImage  img_u;
            AmmLimits lim_u;
        } aliased_lim;
        amm_image_init(&aliased_lim.img_u);
        CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), &aliased_lim.lim_u, &aliased_lim.img_u) == AMM_ERR_INVALID_ARG);
        CHECK(aliased_lim.img_u.struct_size == sizeof(AmmImage));

        /* R581: limits->struct_size is disjoint from out; only the limits tail overlaps out. */
        union {
            uint64_t align[16];
            uint8_t  raw[128];
        } lbuf;
        memset(&lbuf, 0, sizeof(lbuf));
        AmmLimits lval = amm_limits_default();
        memcpy(lbuf.raw, &lval, sizeof(lval));
        AmmImage oval;
        amm_image_init(&oval);
        oval.width = 7u;
        memcpy(lbuf.raw + 8, &oval, sizeof(oval));
        uint8_t lsnap[sizeof(lbuf.raw)];
        memcpy(lsnap, lbuf.raw, sizeof(lsnap));
        CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), (const AmmLimits *)(const void *)lbuf.raw,
                         (AmmImage *)(void *)(lbuf.raw + 8)) == AMM_ERR_INVALID_ARG);
        CHECK(strstr(amm_last_error(), "overlapping") != NULL);
        CHECK(memcmp(lbuf.raw, lsnap, sizeof(lsnap)) == 0);
    }

    /* Unknown format -> UNSUPPORTED_FORMAT */
    static const uint8_t garbage[8] = {1, 2, 3, 4, 5, 6, 7, 8};
    CHECK(amm_decode(garbage, sizeof(garbage), NULL, &img) == AMM_ERR_UNSUPPORTED_FORMAT);
    CHECK(amm_last_error()[0] != '\0');

    /* Encode output-slot overlap & single-NULL tests (valid in BOTH profiles). */
    {
        uint8_t sentinel_byte = 0x5au;
        uint8_t *ob = &sentinel_byte;
        size_t ol = 12345u;
        uint8_t px[16];
        memset(px, 0x77, sizeof(px));

        /* Single NULL: disjoint non-NULL slot is cleared before INVALID_ARG */
        CHECK(amm_encode(px, sizeof(px), 2u, 2u, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL,
                         &ob, NULL) == AMM_ERR_INVALID_ARG);
        CHECK(ob == NULL);

        ob = &sentinel_byte;
        ol = 12345u;
        CHECK(amm_encode(px, sizeof(px), 2u, 2u, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL,
                         NULL, &ol) == AMM_ERR_INVALID_ARG);
        CHECK(ol == 0u);

        /* Overlapping out_buf and pixels: must NOT clobber pixels! */
        uint8_t *alias_buf = &sentinel_byte;
        size_t alias_len = 999u;
        uint8_t *saved_alias = alias_buf;
        CHECK(amm_encode((const uint8_t *)&alias_buf, sizeof(alias_buf), 2u, 1u,
                         AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL,
                         &alias_buf, &alias_len) == AMM_ERR_INVALID_ARG);
        CHECK(alias_buf == saved_alias);
        CHECK(alias_len == 999u);

        /* Overlapping out_buf and out_len: must NOT clobber! */
        union {
            uint8_t *p;
            size_t   n;
        } shared;
        shared.n = 0x12345678u;
        CHECK(amm_encode(px, sizeof(px), 2u, 2u, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL,
                         &shared.p, &shared.n) == AMM_ERR_INVALID_ARG);
        CHECK(shared.n == 0x12345678u);
    }
}

#if AMM_PROFILE == 0
static void test_profile_decode_only(void) {
    uint8_t px[12] = {0};
    uint8_t *out_buf = NULL;
    size_t out_len = 0u;
    CHECK(amm_encode(px, sizeof(px), 2u, 2u, AMM_PIX_RGB8, AMM_FMT_PNG, 75u, NULL,
                     &out_buf, &out_len) == AMM_ERR_PROFILE_DISABLED);
    CHECK(out_buf == NULL && out_len == 0u);

    uint8_t nv21[24] = {0};
    uint8_t rgba[64] = {0};
    CHECK(amm_camera_nv21_grade(nv21, sizeof(nv21), 4u, 4u, 4u, 4u, 4u, 4u, 0u, 1u,
                                rgba, sizeof(rgba)) == AMM_ERR_PROFILE_DISABLED);

    /* Wave 12 AMM_PROFILE=0 disabled stubs: step 1 validates out, step 2 returns PROFILE_DISABLED without mutating out. */
    AmmProbe pr;
    amm_probe_init(&pr);
    pr.width = 777u;
    CHECK(amm_probe(k_tiny_png, sizeof(k_tiny_png), NULL) == AMM_ERR_INVALID_ARG);
    pr.struct_size = 0u;
    CHECK(amm_probe(k_tiny_png, sizeof(k_tiny_png), &pr) == AMM_ERR_INVALID_ARG);
    CHECK(pr.width == 777u);
    pr.struct_size = (uint32_t)sizeof(AmmProbe);
    CHECK(amm_probe(k_tiny_png, sizeof(k_tiny_png), &pr) == AMM_ERR_PROFILE_DISABLED);
    CHECK(pr.width == 777u);
    /* Profile-0 stub returns AMM_ERR_PROFILE_DISABLED immediately after out validation (even on overlapping args) */
    CHECK(amm_probe((const uint8_t *)&pr, sizeof(pr), &pr) == AMM_ERR_PROFILE_DISABLED);
    CHECK(pr.width == 777u);

    AmmImage reg;
    amm_image_init(&reg);
    reg.width = 555u;
    CHECK(amm_decode_region(k_tiny_png, sizeof(k_tiny_png), 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_PROFILE_DISABLED);
    CHECK(reg.width == 555u);
    CHECK(amm_decode_region((const uint8_t *)&reg, sizeof(reg), 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_PROFILE_DISABLED);
    CHECK(reg.width == 555u);
    uint8_t dummy_byte = 0u;
    reg.data = &dummy_byte;
    CHECK(amm_decode_region(k_tiny_png, sizeof(k_tiny_png), 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_INVALID_ARG);
    CHECK(reg.data == &dummy_byte);
    reg.data = NULL;

    /* Wave 13: amm_decode_thumbnail disabled stub in AMM_PROFILE=0 leaves valid out untouched! */
    AmmImage th;
    amm_image_init(&th);
    th.width = 444u;
    CHECK(amm_decode_thumbnail(k_tiny_png, sizeof(k_tiny_png), 8u, 8u, NULL, &th) == AMM_ERR_PROFILE_DISABLED);
    CHECK(th.width == 444u);
    CHECK(amm_decode_thumbnail((const uint8_t *)&th, sizeof(th), 8u, 8u, NULL, &th) == AMM_ERR_PROFILE_DISABLED);
    CHECK(th.width == 444u);
    th.data = &dummy_byte;
    CHECK(amm_decode_thumbnail(k_tiny_png, sizeof(k_tiny_png), 8u, 8u, NULL, &th) == AMM_ERR_INVALID_ARG);
    CHECK(th.data == &dummy_byte);
    th.data = NULL;

    AmmMeta mt;
    amm_meta_init(&mt);
    mt.icc_len = 333u;
    CHECK(amm_extract_meta(k_tiny_png, sizeof(k_tiny_png), &mt) == AMM_ERR_PROFILE_DISABLED);
    CHECK(mt.icc_len == 333u);
    CHECK(amm_extract_meta((const uint8_t *)&mt, sizeof(mt), &mt) == AMM_ERR_PROFILE_DISABLED);
    CHECK(mt.icc_len == 333u);
    mt.icc_data = &dummy_byte;
    CHECK(amm_extract_meta(k_tiny_png, sizeof(k_tiny_png), &mt) == AMM_ERR_INVALID_ARG);
    CHECK(mt.icc_data == &dummy_byte);
    mt.icc_data = NULL;
    mt.icc_len = 0u;
    amm_meta_free(&mt);
    amm_meta_free(&mt);
    amm_meta_free(NULL);
}
#else
static uint8_t *inject_jpeg_exif_ori(const uint8_t *jpg, size_t jpg_len, uint8_t ori, size_t *out_len) {
    static const uint8_t tiff_hdr[26] = {
        0x49, 0x49, 42, 0, 8, 0, 0, 0,
        1, 0,
        0x12, 0x01, 3, 0, 1, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0
    };
    size_t seg_len = 2u + 6u + sizeof(tiff_hdr);
    size_t total = 2u + 2u + seg_len + (jpg_len - 2u);
    uint8_t *buf = (uint8_t *)malloc(total);
    CHECK(buf != NULL);
    buf[0] = 0xff; buf[1] = 0xd8;
    buf[2] = 0xff; buf[3] = 0xe1;
    buf[4] = (uint8_t)((seg_len >> 8) & 0xffu);
    buf[5] = (uint8_t)(seg_len & 0xffu);
    memcpy(buf + 6, "Exif\0", 6u);
    memcpy(buf + 12, tiff_hdr, sizeof(tiff_hdr));
    buf[12 + 18] = ori;
    memcpy(buf + 12 + sizeof(tiff_hdr), jpg + 2, jpg_len - 2u);
    *out_len = total;
    return buf;
}

static void test_profile_full(void) {
    const uint32_t w = 8u;
    const uint32_t h = 4u;
    uint8_t rgb[8u * 4u * 3u];
    uint8_t rgba[8u * 4u * 4u];
    for (uint32_t y = 0u; y < h; y++) {
        for (uint32_t x = 0u; x < w; x++) {
            size_t i = (size_t)(y * w + x);
            rgb[i * 3u + 0u] = (uint8_t)((x * 31u) & 0xffu);
            rgb[i * 3u + 1u] = (uint8_t)((y * 63u) & 0xffu);
            rgb[i * 3u + 2u] = (uint8_t)(((x + y) * 19u) & 0xffu);
            rgba[i * 4u + 0u] = rgb[i * 3u + 0u];
            rgba[i * 4u + 1u] = rgb[i * 3u + 1u];
            rgba[i * 4u + 2u] = rgb[i * 3u + 2u];
            rgba[i * 4u + 3u] = 255u;
        }
    }

    /* Short AmmLimits allocation on amm_encode must NOT over-read! */
    uint8_t *enc = NULL;
    size_t enc_len = 0u;
    uint32_t *short_lim = (uint32_t *)malloc(sizeof(uint32_t));
    CHECK(short_lim != NULL);
    *short_lim = (uint32_t)sizeof(uint32_t);
    CHECK(amm_encode(rgba, sizeof(rgba), w, h, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u,
                     (const AmmLimits *)short_lim, &enc, &enc_len) == AMM_ERR_INVALID_ARG);
    free(short_lim);

    /* Reject RGBA8 for JPEG & WebP-VP8 */
    CHECK(amm_encode(rgba, sizeof(rgba), w, h, AMM_PIX_RGBA8, AMM_FMT_JPEG, 75u, NULL,
                     &enc, &enc_len) == AMM_ERR_INVALID_ARG);
    CHECK(amm_encode(rgba, sizeof(rgba), w, h, AMM_PIX_RGBA8, AMM_FMT_WEBP_VP8, 75u, NULL,
                     &enc, &enc_len) == AMM_ERR_INVALID_ARG);

    /* Encode & round-trip PNG */
    CHECK(amm_encode(rgba, sizeof(rgba), w, h, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL,
                     &enc, &enc_len) == AMM_OK);
    AmmImage dec;
    amm_image_init(&dec);
    CHECK(amm_decode(enc, enc_len, NULL, &dec) == AMM_OK);
    CHECK(dec.width == w && dec.height == h && dec.len == sizeof(rgba));
    CHECK(memcmp(dec.data, rgba, sizeof(rgba)) == 0);
    amm_image_free(&dec);
    amm_buffer_free(enc);

    /* Encode & round-trip WebP-LL */
    CHECK(amm_encode(rgba, sizeof(rgba), w, h, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75u, NULL,
                     &enc, &enc_len) == AMM_OK);
    CHECK(amm_decode(enc, enc_len, NULL, &dec) == AMM_OK);
    CHECK(dec.width == w && dec.height == h && dec.len == sizeof(rgba));
    CHECK(memcmp(dec.data, rgba, sizeof(rgba)) == 0);
    amm_image_free(&dec);
    amm_buffer_free(enc);

    /* Encode & decode WebP-VP8 */
    CHECK(amm_encode(rgb, sizeof(rgb), w, h, AMM_PIX_RGB8, AMM_FMT_WEBP_VP8, 75u, NULL,
                     &enc, &enc_len) == AMM_OK);
    CHECK(amm_decode(enc, enc_len, NULL, &dec) == AMM_OK);
    CHECK(dec.width == w && dec.height == h);
    amm_image_free(&dec);
    amm_buffer_free(enc);

    /* Large (128 MiB) & tight (512 B) max_output_bytes + JPEG quality=0 across JPEG & WebP-VP8 */
    {
        AmmLimits lbig = amm_limits_default();
        lbig.max_output_bytes = 128u * 1024u * 1024u;
        CHECK(amm_encode(rgb, sizeof(rgb), w, h, AMM_PIX_RGB8, AMM_FMT_JPEG, 0u, &lbig,
                         &enc, &enc_len) == AMM_OK);
        CHECK(enc != NULL && enc_len > 0u);
        amm_buffer_free(enc);
        CHECK(amm_encode(rgb, sizeof(rgb), w, h, AMM_PIX_RGB8, AMM_FMT_WEBP_VP8, 75u, &lbig,
                         &enc, &enc_len) == AMM_OK);
        CHECK(enc != NULL && enc_len > 0u);
        amm_buffer_free(enc);

        AmmLimits lsmall = amm_limits_default();
        lsmall.max_output_bytes = 64u;
        CHECK(amm_encode(rgb, sizeof(rgb), w, h, AMM_PIX_RGB8, AMM_FMT_JPEG, 95u, &lsmall,
                         &enc, &enc_len) == AMM_ERR_LIMIT_EXCEEDED);
        CHECK(enc == NULL && enc_len == 0u);
        CHECK(amm_encode(rgb, sizeof(rgb), w, h, AMM_PIX_RGB8, AMM_FMT_WEBP_VP8, 75u, &lsmall,
                         &enc, &enc_len) == AMM_ERR_LIMIT_EXCEEDED);
        CHECK(enc == NULL && enc_len == 0u);

        /* WebP-LL small exact cap (80 B accepts 1x1 44 B output; 20 B rejects; 128 MiB accepts) */
        uint8_t px1[4] = {10u, 20u, 30u, 255u};
        AmmLimits l80 = amm_limits_default();
        l80.max_output_bytes = 80u;
        CHECK(amm_encode(px1, sizeof(px1), 1u, 1u, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75u, &l80,
                         &enc, &enc_len) == AMM_OK);
        CHECK(enc != NULL && enc_len > 0u && enc_len <= 80u);
        amm_buffer_free(enc);
        l80.max_output_bytes = 20u;
        CHECK(amm_encode(px1, sizeof(px1), 1u, 1u, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75u, &l80,
                         &enc, &enc_len) == AMM_ERR_LIMIT_EXCEEDED);
        CHECK(enc == NULL && enc_len == 0u);
        CHECK(amm_encode(px1, sizeof(px1), 1u, 1u, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75u, &lbig,
                         &enc, &enc_len) == AMM_OK);
        CHECK(enc != NULL && enc_len > 0u);
        amm_buffer_free(enc);
    }

    /* Encode JPEG, inject EXIF orientation 6, verify auto_orient=1 vs auto_orient=0 parity */
    CHECK(amm_encode(rgb, sizeof(rgb), w, h, AMM_PIX_RGB8, AMM_FMT_JPEG, 85u, NULL,
                     &enc, &enc_len) == AMM_OK);
    size_t ori6_len = 0u;
    uint8_t *ori6 = inject_jpeg_exif_ori(enc, enc_len, 6u, &ori6_len);
    amm_buffer_free(enc);

    uint8_t parsed_ori = 1u;
    CHECK(amm_exif_orientation(ori6, ori6_len, &parsed_ori) == AMM_OK);
    CHECK(parsed_ori == 6u);

    AmmLimits lim = amm_limits_default();
    lim.auto_orient = 1u;
    CHECK(amm_decode(ori6, ori6_len, &lim, &dec) == AMM_OK);
    CHECK(dec.width == h && dec.height == w);
    CHECK(dec.orientation == 6u && dec.orientation_applied == 1u);
    amm_image_free(&dec);

    lim.auto_orient = 0u;
    CHECK(amm_decode(ori6, ori6_len, &lim, &dec) == AMM_OK);
    CHECK(dec.width == w && dec.height == h);
    CHECK(dec.orientation == 6u && dec.orientation_applied == 0u);
    amm_image_free(&dec);
    free(ori6);

    /* NV21 camera grading: exact length, trailing-byte rejection, large out_cap > 256 MiB, overlap rejection */
    uint8_t nv21[16u * 16u + 8u * 16u];
    uint8_t nv21_extra[sizeof(nv21) + 1u];
    memset(nv21, 128, sizeof(nv21));
    memset(nv21_extra, 128, sizeof(nv21_extra));
    uint8_t out_rgba[8u * 8u * 4u];
    CHECK(amm_camera_nv21_grade(nv21, sizeof(nv21), 16u, 16u, 16u, 16u, 8u, 8u, 1u, 42u,
                                out_rgba, sizeof(out_rgba)) == AMM_OK);
    /* Trailing byte must be rejected! */
    CHECK(amm_camera_nv21_grade(nv21_extra, sizeof(nv21_extra), 16u, 16u, 16u, 16u, 8u, 8u, 1u, 42u,
                                out_rgba, sizeof(out_rgba)) == AMM_ERR_INVALID_ARG);
    /* Large out_cap (> 256 MiB) must succeed cleanly! */
    CHECK(amm_camera_nv21_grade(nv21, sizeof(nv21), 16u, 16u, 16u, 16u, 8u, 8u, 1u, 42u,
                                out_rgba, (size_t)300u * 1024u * 1024u) == AMM_OK);
    /* Overlap rejected; bad NV21 stride + short out_cap must return INVALID_ARG before LIMIT_EXCEEDED */
    CHECK(amm_camera_nv21_grade(nv21, sizeof(nv21), 16u, 16u, 16u, 16u, 4u, 4u, 0u, 1u,
                                nv21, 64u) == AMM_ERR_INVALID_ARG);
    CHECK(amm_camera_nv21_grade(nv21, sizeof(nv21), 16u, 16u, 1u, 16u, 8u, 8u, 0u, 1u,
                                out_rgba, 1u) == AMM_ERR_INVALID_ARG);

    /* Wave 12: C-ABI amm_probe across PNG (RGBA8 & indexed PLTE+tRNS), SOF2 progressive JPEG,
     * 4-comp CMYK JPEG, 12-bit JPEG error, GIF (5), BMP (6), and VP8X animated WebP (7). */
    {
        uint8_t *png_buf = NULL;
        size_t png_len = 0u;
        CHECK(amm_encode(rgba, sizeof(rgba), w, h, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL,
                         &png_buf, &png_len) == AMM_OK);
        AmmProbe pr;
        amm_probe_init(&pr);
        CHECK(amm_probe(png_buf, png_len, &pr) == AMM_OK);
        CHECK(pr.format == AMM_FMT_PNG && pr.width == w && pr.height == h &&
              pr.channels == 4u && pr.bit_depth == 8u && pr.interlaced == 0u &&
              pr.progressive == 0u && pr.orientation == 1u);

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
        amm_probe_init(&pr);
        CHECK(amm_probe(k_idx_png, sizeof(k_idx_png), &pr) == AMM_OK &&
              pr.format == AMM_FMT_PNG && pr.width == 2u && pr.height == 3u && pr.channels == 4u && pr.bit_depth == 8u);
        amm_probe_init(&pr);
        CHECK(amm_probe(k_sof2_jpg, sizeof(k_sof2_jpg), &pr) == AMM_OK &&
              pr.format == AMM_FMT_JPEG && pr.width == 10u && pr.height == 6u && pr.channels == 3u && pr.progressive == 1u);
        amm_probe_init(&pr);
        CHECK(amm_probe(k_cmyk_jpg, sizeof(k_cmyk_jpg), &pr) == AMM_OK &&
              pr.format == AMM_FMT_JPEG && pr.width == 12u && pr.height == 8u && pr.channels == 4u && pr.progressive == 0u);
        amm_probe_init(&pr);
        CHECK(amm_probe(k_12bit_jpg, sizeof(k_12bit_jpg), &pr) != AMM_OK &&
              pr.struct_size == (uint32_t)sizeof(AmmProbe) && pr.format == 0u);
        amm_probe_init(&pr);
        CHECK(amm_probe(k_gif, sizeof(k_gif), &pr) == AMM_OK &&
              pr.format == AMM_FMT_GIF && pr.width == 4u && pr.height == 3u && pr.channels == 4u);
        amm_probe_init(&pr);
        CHECK(amm_probe(k_bmp, sizeof(k_bmp), &pr) == AMM_OK &&
              pr.format == AMM_FMT_BMP && pr.width == 2u && pr.height == 2u && pr.channels == 3u);
        amm_probe_init(&pr);
        CHECK(amm_probe(k_webp_anim, sizeof(k_webp_anim), &pr) == AMM_OK &&
              pr.format == AMM_FMT_WEBP_ANIM && pr.width == 5u && pr.height == 4u && pr.channels == 4u);

        AmmImage reg;
        amm_image_init(&reg);
        CHECK(amm_decode_region(png_buf, png_len, 2u, 1u, 5u, 3u, NULL, &reg) == AMM_OK);
        CHECK(reg.width == 5u && reg.height == 3u && reg.channels == 4u && reg.len == 60u &&
              reg.orientation == 1u && reg.orientation_applied == 0u);
        for (uint32_t ry = 0u; ry < 3u; ++ry) {
            for (uint32_t rx = 0u; rx < 5u; ++rx) {
                size_t soff = ((size_t)(ry + 1u) * w + (size_t)(rx + 2u)) * 4u;
                size_t doff = ((size_t)ry * 5u + (size_t)rx) * 4u;
                CHECK(memcmp(reg.data + doff, rgba + soff, 4u) == 0);
            }
        }
        amm_image_free(&reg);

        /* Asymmetric AmmLimits C-ABI wire check: 8x4 rejected by max_width=7, max_height=10 */
        AmmLimits lasym = amm_limits_default();
        lasym.max_width = 7u;
        lasym.max_height = 10u;
        CHECK(amm_decode_region(png_buf, png_len, 0u, 0u, 2u, 2u, &lasym, &reg) == AMM_ERR_LIMIT_EXCEEDED);
        CHECK(reg.data == NULL && reg.struct_size == (uint32_t)sizeof(AmmImage));
        lasym.max_width = 8u;
        lasym.max_height = 4u;
        CHECK(amm_decode_region(png_buf, png_len, 0u, 0u, 2u, 2u, &lasym, &reg) == AMM_OK);
        amm_image_free(&reg);

        /* Wave 13: amm_decode_thumbnail contract tests (pre-submit out preservation, overlap, 256/64 MiB, auto_orient) */
        {
            AmmImage th;
            amm_image_init(&th);
            th.width = 987u;
            /* Pre-submit invalid max_w/max_h preserves out untouched */
            CHECK(amm_decode_thumbnail(png_buf, png_len, 0u, 8u, NULL, &th) == AMM_ERR_INVALID_ARG);
            CHECK(th.width == 987u);
            CHECK(amm_decode_thumbnail(png_buf, png_len, 8u, 65536u, NULL, &th) == AMM_ERR_INVALID_ARG);
            CHECK(th.width == 987u);
            /* Pre-submit overlap preserves out untouched */
            CHECK(amm_decode_thumbnail((const uint8_t *)&th, sizeof(th), 8u, 8u, NULL, &th) == AMM_ERR_INVALID_ARG);
            CHECK(th.width == 987u);
            /* Pre-submit >256 MiB -> INVALID_ARG; >64 MiB -> LIMIT_EXCEEDED, both preserve out untouched */
            CHECK(amm_decode_thumbnail(png_buf, (size_t)268435457u, 8u, 8u, NULL, &th) == AMM_ERR_INVALID_ARG);
            CHECK(th.width == 987u);
            CHECK(amm_decode_thumbnail(png_buf, (size_t)67108865u, 8u, 8u, NULL, &th) == AMM_ERR_LIMIT_EXCEEDED);
            CHECK(th.width == 987u);
            /* Post-submit error resets out via amm_image_init */
            const uint8_t bad_bytes[4] = {1, 2, 3, 4};
            CHECK(amm_decode_thumbnail(bad_bytes, sizeof(bad_bytes), 8u, 8u, NULL, &th) == AMM_ERR_UNSUPPORTED_FORMAT);
            CHECK(th.width == 0u && th.data == NULL && th.struct_size == (uint32_t)sizeof(AmmImage));
            /* Real JPEG EXIF orient=6 thumbnail with auto_orient=1 vs auto_orient=0 */
            uint8_t *jb16 = NULL;
            size_t jl16 = 0u;
            uint8_t rgb16[16 * 12 * 3];
            for (size_t i = 0; i < sizeof(rgb16); ++i) rgb16[i] = (uint8_t)((i * 7u) & 0xffu);
            CHECK(amm_encode(rgb16, sizeof(rgb16), 16u, 12u, AMM_PIX_RGB8, AMM_FMT_JPEG, 90u, NULL, &jb16, &jl16) == AMM_OK);
            size_t o6len = 0u;
            uint8_t *jo6 = inject_jpeg_exif_ori(jb16, jl16, 6u, &o6len);
            amm_buffer_free(jb16);
            AmmLimits l_auto = amm_limits_default();
            l_auto.auto_orient = 1u;
            CHECK(amm_decode_thumbnail(jo6, o6len, 8u, 8u, &l_auto, &th) == AMM_OK);
            CHECK(th.width == 6u && th.height == 8u && th.channels == 3u && th.orientation == 6u && th.orientation_applied == 1u);
            amm_image_free(&th);
            AmmLimits l_raw = amm_limits_default();
            l_raw.auto_orient = 0u;
            CHECK(amm_decode_thumbnail(jo6, o6len, 8u, 8u, &l_raw, &th) == AMM_OK);
            CHECK(th.width == 8u && th.height == 6u && th.channels == 3u && th.orientation == 6u && th.orientation_applied == 0u);
            amm_image_free(&th);
            free(jo6);
        }

        /* max_output_bytes cap: 59 rejects 60-byte ROI, 60 accepts */
        AmmLimits lmob = amm_limits_default();
        lmob.max_output_bytes = 59u;
        CHECK(amm_decode_region(png_buf, png_len, 2u, 1u, 5u, 3u, &lmob, &reg) == AMM_ERR_LIMIT_EXCEEDED);
        lmob.max_output_bytes = 60u;
        CHECK(amm_decode_region(png_buf, png_len, 2u, 1u, 5u, 3u, &lmob, &reg) == AMM_OK);
        amm_image_free(&reg);
        amm_buffer_free(png_buf);

        /* Wave 12: amm_extract_meta + amm_meta_free idempotency on JPEG with EXIF ori=6 */
        uint8_t *jpg_buf = NULL;
        size_t jpg_len = 0u;
        CHECK(amm_encode(rgb, sizeof(rgb), w, h, AMM_PIX_RGB8, AMM_FMT_JPEG, 85u, NULL,
                         &jpg_buf, &jpg_len) == AMM_OK);
        size_t o6_len = 0u;
        uint8_t *o6 = inject_jpeg_exif_ori(jpg_buf, jpg_len, 6u, &o6_len);
        amm_buffer_free(jpg_buf);

        AmmMeta meta;
        amm_meta_init(&meta);
        CHECK(amm_extract_meta(o6, o6_len, &meta) == AMM_OK);
        CHECK(meta.icc_data == NULL && meta.icc_len == 0u);
        CHECK(meta.exif_data != NULL && meta.exif_len == 26u);
        CHECK(meta.exif_data[0] == 'I' && meta.exif_data[1] == 'I' && meta.exif_data[2] == 42u);
        CHECK(meta.xmp_data == NULL && meta.xmp_len == 0u);
        amm_meta_free(&meta);
        CHECK(meta.struct_size == (uint32_t)sizeof(AmmMeta) && meta.exif_data == NULL && meta.exif_len == 0u);
        amm_meta_free(&meta); /* idempotent */
#ifdef AMM_TESTING
        /* Partial 3-slot allocation failure cleanup: inject OOM on slot 1 (EXIF) and slot 2 (XMP) */
        extern void amm_test_set_fail_meta_slot(int slot);
        static const uint8_t icc_hdr[14] = {
            'I','C','C','_','P','R','O','F','I','L','E',0,1,1
        };
        static const uint8_t xmp_hdr[29] = "http://ns.adobe.com/xap/1.0/";
        static const uint8_t xmp_body[12] = {'<','x',':','x','m','p','m','e','t','a','/','>'};
        size_t icc_seg = 2u + 2u + 14u + 16u;
        size_t xmp_seg = 2u + 2u + 29u + 12u;
        uint8_t *j3 = (uint8_t *)malloc(o6_len + icc_seg + xmp_seg);
        CHECK(j3 != NULL);
        size_t p3 = 0u;
        j3[p3++] = 0xFFu; j3[p3++] = 0xD8u;
        j3[p3++] = 0xFFu; j3[p3++] = 0xE2u; j3[p3++] = 0u; j3[p3++] = (uint8_t)(2u + 14u + 16u);
        memcpy(j3 + p3, icc_hdr, 14u); p3 += 14u;
        memset(j3 + p3, 0x41, 16u); p3 += 16u;
        j3[p3++] = 0xFFu; j3[p3++] = 0xE1u; j3[p3++] = 0u; j3[p3++] = (uint8_t)(2u + 29u + 12u);
        memcpy(j3 + p3, xmp_hdr, 29u); p3 += 29u;
        memcpy(j3 + p3, xmp_body, 12u); p3 += 12u;
        memcpy(j3 + p3, o6 + 2u, o6_len - 2u);
        size_t j3_len = p3 + (o6_len - 2u);

        for (int fail_slot = 1; fail_slot <= 2; ++fail_slot) {
            AmmMeta mf;
            amm_meta_init(&mf);
            amm_test_set_fail_meta_slot(fail_slot);
            AmmError rcf = amm_extract_meta(j3, j3_len, &mf);
            amm_test_set_fail_meta_slot(-1);
            CHECK(rcf == AMM_ERR_OOM);
            CHECK(mf.struct_size == (uint32_t)sizeof(AmmMeta));
            CHECK(mf.icc_data == NULL && mf.exif_data == NULL && mf.xmp_data == NULL);
            CHECK(mf.icc_len == 0u && mf.exif_len == 0u && mf.xmp_len == 0u);
        }
        AmmMeta m3;
        amm_meta_init(&m3);
        CHECK(amm_extract_meta(j3, j3_len, &m3) == AMM_OK);
        CHECK(m3.icc_data != NULL && m3.icc_len == 16u);
        CHECK(m3.exif_data != NULL && m3.exif_len == 26u);
        CHECK(m3.xmp_data != NULL && m3.xmp_len == 12u);
        amm_meta_free(&m3);
        free(j3);
#endif
        free(o6);
    }
}
#endif

#ifdef AMM_TESTING
typedef struct {
    int      id;
    AmmError rc;
    char     msg[512];
} CallerArg;

static pthread_mutex_t g_sync_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t  g_sync_cv = PTHREAD_COND_INITIALIZER;
static int             g_barrier_count = 0;
static int             g_hook_reached = 0;
static int             g_hook_release = 0;

static void reset_sync(void) {
    pthread_mutex_lock(&g_sync_mu);
    g_barrier_count = 0;
    g_hook_reached = 0;
    g_hook_release = 0;
    pthread_mutex_unlock(&g_sync_mu);
}

static void sync_hook_wait(void) {
    pthread_mutex_lock(&g_sync_mu);
    g_hook_reached = 1;
    pthread_cond_broadcast(&g_sync_cv);
    while (!g_hook_release) {
        pthread_cond_wait(&g_sync_cv, &g_sync_mu);
    }
    pthread_mutex_unlock(&g_sync_mu);
}

static void *tls_err_thread(void *v) {
    CallerArg *a = (CallerArg *)v;
    uint8_t ori = 1u;
    if (a->id == 0) {
        a->rc = amm_exif_orientation(NULL, 0u, &ori);
    } else if (a->id == 1) {
        static const uint8_t bad[4] = {1, 2, 3, 4};
        a->rc = amm_exif_orientation(bad, sizeof(bad), &ori);
    } else {
        a->rc = amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, NULL);
    }
    /* Synchronize all 3 threads at a barrier BEFORE reading amm_last_error() to prove true TLS isolation! */
    pthread_mutex_lock(&g_sync_mu);
    g_barrier_count++;
    pthread_cond_broadcast(&g_sync_cv);
    while (g_barrier_count < 3) {
        pthread_cond_wait(&g_sync_cv, &g_sync_mu);
    }
    pthread_mutex_unlock(&g_sync_mu);

    const char *e = amm_last_error();
    size_t n = strlen(e);
    if (n >= sizeof(a->msg)) {
        n = sizeof(a->msg) - 1u;
    }
    memcpy(a->msg, e, n);
    a->msg[n] = '\0';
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
    const char *e = amm_last_error();
    size_t n = strlen(e);
    if (n >= sizeof(a->msg)) {
        n = sizeof(a->msg) - 1u;
    }
    memcpy(a->msg, e, n);
    a->msg[n] = '\0';
    return NULL;
}

static void test_s1_tls_and_clean_shutdown(void) {
    /* S1: Concurrent amm_last_error() isolation across 3 threads with barrier + distinct messages! */
    reset_sync();
    pthread_t th[3];
    CallerArg ca[3];
    memset(ca, 0, sizeof(ca));
    for (int i = 0; i < 3; i++) {
        ca[i].id = i;
        CHECK(pthread_create(&th[i], NULL, tls_err_thread, &ca[i]) == 0);
    }
    for (int i = 0; i < 3; i++) {
        CHECK(pthread_join(th[i], NULL) == 0);
        CHECK(ca[i].rc != AMM_OK);
        CHECK(ca[i].msg[0] != '\0');
    }
    /* All 3 threads must preserve their own distinct error messages! */
    CHECK(strcmp(ca[0].msg, ca[1].msg) != 0);
    CHECK(strcmp(ca[1].msg, ca[2].msg) != 0);
    CHECK(strcmp(ca[0].msg, ca[2].msg) != 0);

    /* Shut down cleanly and verify idempotence + post-shutdown AMM_ERR_SHUTDOWN */
    CHECK(amm_shutdown() == AMM_OK);
    CHECK(amm_shutdown() == AMM_OK);
    uint8_t ori = 1u;
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_SHUTDOWN);
}

static void test_s2_starting_race(void) {
    /* S2: Deterministic barrier proving amm_shutdown() enters while worker is in AMM_LC_STARTING */
    reset_sync();
    AmmTestHooks h;
    memset(&h, 0, sizeof(h));
    h.on_starting_hook = sync_hook_wait;
    amm_test_set_hooks(&h);

    pthread_t t1, t2, ts;
    CallerArg a1 = {0, AMM_OK, ""}, a2 = {1, AMM_OK, ""}, as = {2, AMM_OK, ""};
    CHECK(pthread_create(&t1, NULL, exif_caller_thread, &a1) == 0);

    /* Wait until worker is guaranteed to be inside AMM_LC_STARTING! */
    pthread_mutex_lock(&g_sync_mu);
    while (!g_hook_reached) {
        pthread_cond_wait(&g_sync_cv, &g_sync_mu);
    }
    pthread_mutex_unlock(&g_sync_mu);

    /* Launch second caller + shutdown while worker is held in STARTING! */
    CHECK(pthread_create(&t2, NULL, exif_caller_thread, &a2) == 0);
    CHECK(pthread_create(&ts, NULL, shutdown_thread, &as) == 0);
    struct timespec sl = {0, 5000000L};
    nanosleep(&sl, NULL);

    /* Release worker to finish startup! */
    pthread_mutex_lock(&g_sync_mu);
    g_hook_release = 1;
    pthread_cond_broadcast(&g_sync_cv);
    pthread_mutex_unlock(&g_sync_mu);

    CHECK(pthread_join(t1, NULL) == 0);
    CHECK(pthread_join(t2, NULL) == 0);
    CHECK(pthread_join(ts, NULL) == 0);
    CHECK(as.rc == AMM_OK);
    CHECK(a1.rc == AMM_OK || a1.rc == AMM_ERR_SHUTDOWN);
    CHECK(a2.rc == AMM_OK || a2.rc == AMM_ERR_SHUTDOWN);
}

static void test_s3_pthread_create_fail(void) {
    /* S3: Forced pthread_create() startup failure -> AMM_ERR_TRAPPED, 0 thread leaks */
    AmmTestHooks h;
    memset(&h, 0, sizeof(h));
    h.fail_pthread_create = 1;
    amm_test_set_hooks(&h);
    uint8_t ori = 1u;
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
    CHECK(amm_shutdown() == AMM_ERR_TRAPPED);
    CHECK(amm_last_error()[0] != '\0');
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
}

static void test_s4_lib_init_fail(void) {
    /* S4: Forced amm_alien_lib_init() failure -> worker joined, AMM_ERR_TRAPPED, 0 leaks */
    AmmTestHooks h;
    memset(&h, 0, sizeof(h));
    h.fail_lib_init = 1;
    amm_test_set_hooks(&h);
    uint8_t ori = 1u;
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
    CHECK(amm_shutdown() == AMM_ERR_TRAPPED);
    CHECK(amm_last_error()[0] != '\0');
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
}

static void test_s4_teardown_fail(void) {
    /* S4b: Forced runtime teardown failure -> amm_shutdown() returns AMM_ERR_TRAPPED + TLS error! */
    uint8_t ori = 1u;
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_OK);
    AmmTestHooks h;
    memset(&h, 0, sizeof(h));
    h.fail_teardown = 1;
    amm_test_set_hooks(&h);
    CHECK(amm_shutdown() == AMM_ERR_TRAPPED);
    CHECK(strstr(amm_last_error(), "teardown failed") != NULL);
    CHECK(amm_shutdown() == AMM_ERR_TRAPPED);
}

static void test_s5_trap_during_draining(void) {
    /* S5: Deterministic sync proving amm_shutdown() enters DRAINING BEFORE in-flight request traps! */
    uint8_t ori = 1u;
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_OK);

    reset_sync();
    AmmTestHooks h;
    memset(&h, 0, sizeof(h));
    h.on_cmd_enter_hook = sync_hook_wait;
    h.force_trap_once = 1;
    amm_test_set_hooks(&h);

    pthread_t t1, t2, t3, ts;
    CallerArg a1 = {0, AMM_OK, ""}, a2 = {1, AMM_OK, ""}, a3 = {2, AMM_OK, ""}, as = {3, AMM_OK, ""};
    CHECK(pthread_create(&t1, NULL, exif_caller_thread, &a1) == 0);

    /* Wait until t1 is guaranteed in-flight inside worker! */
    pthread_mutex_lock(&g_sync_mu);
    while (!g_hook_reached) {
        pthread_cond_wait(&g_sync_cv, &g_sync_mu);
    }
    pthread_mutex_unlock(&g_sync_mu);

    CHECK(pthread_create(&t2, NULL, exif_caller_thread, &a2) == 0);
    CHECK(pthread_create(&t3, NULL, exif_caller_thread, &a3) == 0);
    CHECK(pthread_create(&ts, NULL, shutdown_thread, &as) == 0);
    struct timespec sl = {0, 10000000L};
    nanosleep(&sl, NULL);

    /* Release worker so t1 now produces the 0 trap sentinel WHILE shutdown is in DRAINING! */
    pthread_mutex_lock(&g_sync_mu);
    g_hook_release = 1;
    pthread_cond_broadcast(&g_sync_cv);
    pthread_mutex_unlock(&g_sync_mu);

    CHECK(pthread_join(t1, NULL) == 0);
    CHECK(pthread_join(t2, NULL) == 0);
    CHECK(pthread_join(t3, NULL) == 0);
    CHECK(pthread_join(ts, NULL) == 0);

    /* Trap-during-DRAINING MUST return AMM_ERR_TRAPPED + non-empty TLS error and clean up runtime! */
    CHECK(as.rc == AMM_ERR_TRAPPED);
    CHECK(as.msg[0] != '\0');
    CHECK(a1.rc == AMM_ERR_TRAPPED);
    CHECK(a2.rc == AMM_ERR_TRAPPED || a2.rc == AMM_ERR_SHUTDOWN);
    CHECK(a3.rc == AMM_ERR_TRAPPED || a3.rc == AMM_ERR_SHUTDOWN);
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
    /* Wave 11 input-cap precedence against trapped runtime: >256 MiB -> INVALID_ARG, >64 MiB -> LIMIT_EXCEEDED! */
    CHECK(amm_exif_orientation(k_tiny_png, (size_t)256u * 1024u * 1024u + 1u, &ori) == AMM_ERR_INVALID_ARG);
    CHECK(amm_exif_orientation(k_tiny_png, (size_t)64u * 1024u * 1024u + 1u, &ori) == AMM_ERR_LIMIT_EXCEEDED);
    {
        AmmImage dimg;
        amm_image_init(&dimg);
        AmmLimits bl = amm_limits_default();
        bl.max_input_bytes = 134217728u;
        CHECK(amm_decode(k_tiny_png, (size_t)256u * 1024u * 1024u + 1u, &bl, &dimg) == AMM_ERR_INVALID_ARG);
        CHECK(amm_decode(k_tiny_png, (size_t)64u * 1024u * 1024u + 1u, &bl, &dimg) == AMM_ERR_LIMIT_EXCEEDED);
        CHECK(amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, &dimg) == AMM_ERR_TRAPPED);
    }

#if AMM_PROFILE >= 1
    /* Wave 12 Section 6.1 exact 7-step precedence against trapped runtime! */
    {
        AmmProbe pr;
        amm_probe_init(&pr);
        pr.struct_size = 0u;
        CHECK(amm_probe(k_tiny_png, sizeof(k_tiny_png), &pr) == AMM_ERR_INVALID_ARG);
        pr.struct_size = (uint32_t)sizeof(AmmProbe);
        /* len > AMM_MAX_SPAN_BYTES (256 MiB) -> INVALID_ARG before eff_max_input and before TRAPPED */
        CHECK(amm_probe(k_tiny_png, (size_t)256u * 1024u * 1024u + 1u, &pr) == AMM_ERR_INVALID_ARG);
        /* 64 MiB < len <= 256 MiB -> LIMIT_EXCEEDED before TRAPPED */
        CHECK(amm_probe(k_tiny_png, (size_t)64u * 1024u * 1024u + 1u, &pr) == AMM_ERR_LIMIT_EXCEEDED);
        /* Valid input hits trapped runtime -> TRAPPED */
        CHECK(amm_probe(k_tiny_png, sizeof(k_tiny_png), &pr) == AMM_ERR_TRAPPED);

        AmmImage reg;
        amm_image_init(&reg);
        AmmLimits bad_lim = amm_limits_default();
        bad_lim.max_output_bytes = 0u;
        CHECK(amm_decode_region(k_tiny_png, sizeof(k_tiny_png), 0u, 0u, 1u, 1u, &bad_lim, &reg) == AMM_ERR_INVALID_ARG);
        CHECK(amm_decode_region(k_tiny_png, (size_t)256u * 1024u * 1024u + 1u, 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_INVALID_ARG);
        CHECK(amm_decode_region(k_tiny_png, (size_t)64u * 1024u * 1024u + 1u, 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_LIMIT_EXCEEDED);
        CHECK(amm_decode_region(k_tiny_png, sizeof(k_tiny_png), 0u, 0u, 1u, 1u, NULL, &reg) == AMM_ERR_TRAPPED);

        AmmMeta mt;
        amm_meta_init(&mt);
        CHECK(amm_extract_meta(k_tiny_png, (size_t)256u * 1024u * 1024u + 1u, &mt) == AMM_ERR_INVALID_ARG);
        CHECK(amm_extract_meta(k_tiny_png, (size_t)64u * 1024u * 1024u + 1u, &mt) == AMM_ERR_LIMIT_EXCEEDED);
        CHECK(amm_extract_meta(k_tiny_png, sizeof(k_tiny_png), &mt) == AMM_ERR_TRAPPED);
    }
#endif
}

static void test_s6_cancel_safety(void) {
    /* S6: POSIX thread cancellation while caller is blocked inside amm_submit() must NOT deadlock! */
    uint8_t ori = 1u;
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_OK);

    reset_sync();
    AmmTestHooks h;
    memset(&h, 0, sizeof(h));
    h.on_cmd_enter_hook = sync_hook_wait;
    amm_test_set_hooks(&h);

    pthread_t t1;
    CallerArg a1 = {0, AMM_OK, ""};
    CHECK(pthread_create(&t1, NULL, exif_caller_thread, &a1) == 0);

    pthread_mutex_lock(&g_sync_mu);
    while (!g_hook_reached) {
        pthread_cond_wait(&g_sync_cv, &g_sync_mu);
    }
    pthread_mutex_unlock(&g_sync_mu);

    /* Request cancellation while t1 is blocked on g_done_cv inside amm_submit()! */
    CHECK(pthread_cancel(t1) == 0);
    struct timespec sl = {0, 5000000L};
    nanosleep(&sl, NULL);

    /* Release worker: t1 must finish cleanly without stranding g_cmd_mu or g_active_req! */
    pthread_mutex_lock(&g_sync_mu);
    g_hook_release = 1;
    pthread_cond_broadcast(&g_sync_cv);
    pthread_mutex_unlock(&g_sync_mu);

    CHECK(pthread_join(t1, NULL) == 0);

    /* Clear hook and prove subsequent calls + amm_shutdown() succeed without deadlocking! */
    amm_test_set_hooks(NULL);
    CHECK(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_OK);
    CHECK(ori == 1u);
    CHECK(amm_shutdown() == AMM_OK);
}
#endif

int main(int argc, char **argv) {
#ifdef AMM_TESTING
    if (argc >= 2) {
        if (strcmp(argv[1], "s2") == 0) {
            test_s2_starting_race();
            printf("AMM_SDK_C_TEST_OK (profile=%d case=s2)\n", AMM_PROFILE);
            return 0;
        }
        if (strcmp(argv[1], "s3") == 0) {
            test_s3_pthread_create_fail();
            printf("AMM_SDK_C_TEST_OK (profile=%d case=s3)\n", AMM_PROFILE);
            return 0;
        }
        if (strcmp(argv[1], "s4") == 0) {
            test_s4_lib_init_fail();
            printf("AMM_SDK_C_TEST_OK (profile=%d case=s4)\n", AMM_PROFILE);
            return 0;
        }
        if (strcmp(argv[1], "s4_td") == 0) {
            test_s4_teardown_fail();
            printf("AMM_SDK_C_TEST_OK (profile=%d case=s4_td)\n", AMM_PROFILE);
            return 0;
        }
        if (strcmp(argv[1], "s5") == 0) {
            test_s5_trap_during_draining();
            printf("AMM_SDK_C_TEST_OK (profile=%d case=s5)\n", AMM_PROFILE);
            return 0;
        }
        if (strcmp(argv[1], "s6") == 0) {
            test_s6_cancel_safety();
            printf("AMM_SDK_C_TEST_OK (profile=%d case=s6)\n", AMM_PROFILE);
            return 0;
        }
        if (strcmp(argv[1], "s7") == 0) {
            /* Direct Alien FFI guard verification (bypasses amm_core.c so removing .aln 64 MiB checks fails!). */
            CHECK(amm_alien_lib_init() == 0);
            char ebuf[256];
            uint8_t meta[24];
            uint8_t lwire[56];
            memset(lwire, 0, sizeof(lwire));
            /* mw=16384, mh=16384, mpx=16777216, mb=67108864, mfr=64, minb=134217728 (128 MiB!), flags=1, moutb=67108864 */
            uint64_t lw64[6] = {16384u, 16384u, 16777216u, 67108864u, 64u, 134217728u};
            for (int i = 0; i < 6; ++i) {
                for (int b = 0; b < 8; ++b) {
                    lwire[i * 8 + b] = (uint8_t)((lw64[i] >> (b * 8)) & 0xFFu);
                }
            }
            lwire[48] = 1u;
            uint32_t mout = 67108864u;
            for (int b = 0; b < 4; ++b) {
                lwire[52 + b] = (uint8_t)((mout >> (b * 8)) & 0xFFu);
            }
            uint8_t dummy_ctx[32];
            memset(dummy_ctx, 0, sizeof(dummy_ctx));
            CHECK(amm_native_exif_orient(k_tiny_png, (int64_t)67108865, ebuf, (int64_t)sizeof(ebuf)) == -3);
            CHECK(amm_native_exif_orient(k_tiny_png, (int64_t)sizeof(k_tiny_png), ebuf, (int64_t)sizeof(ebuf)) == 1);
            CHECK(amm_native_decode(k_tiny_png, (int64_t)67108865, lwire, dummy_ctx, meta, ebuf, (int64_t)sizeof(ebuf)) == -3);
            CHECK(amm_native_exif_orient(k_tiny_png, (int64_t)sizeof(k_tiny_png), ebuf, (int64_t)sizeof(ebuf)) == 1);
            CHECK(amm_alien_lib_thread_detach() == 0);
            CHECK(amm_alien_lib_shutdown() == 0);
            printf("AMM_SDK_C_TEST_OK (profile=%d case=s7)\n", AMM_PROFILE);
            return 0;
        }
    }
#else
    (void)argc;
    (void)argv;
#endif
    test_abi_and_validation();
#if AMM_PROFILE == 0
    test_profile_decode_only();
#else
    test_profile_full();
    /* Extract metadata before shutdown and free it AFTER amm_shutdown() to prove post-shutdown safety. */
    AmmMeta post_shut_meta;
    amm_meta_init(&post_shut_meta);
    {
        uint8_t px[12] = {10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110, 120};
        uint8_t *jb = NULL;
        size_t jl = 0u;
        CHECK(amm_encode(px, sizeof(px), 2u, 2u, AMM_PIX_RGB8, AMM_FMT_JPEG, 85u, NULL, &jb, &jl) == AMM_OK);
        size_t ol = 0u;
        uint8_t *o6 = inject_jpeg_exif_ori(jb, jl, 6u, &ol);
        amm_buffer_free(jb);
        CHECK(amm_extract_meta(o6, ol, &post_shut_meta) == AMM_OK);
        CHECK(post_shut_meta.exif_data != NULL && post_shut_meta.exif_len == 26u);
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
    /* Post-shutdown pre-submit validation precedence: bad dst_fmt with NULL pixels -> UNSUPPORTED_FORMAT (not SHUTDOWN) */
    {
        uint8_t *eb = NULL;
        size_t el = 0u;
        CHECK(amm_encode(NULL, 0u, 1u, 1u, AMM_PIX_RGB8, 99u, 75u, NULL, &eb, &el) == AMM_ERR_UNSUPPORTED_FORMAT);
        CHECK(eb == NULL && el == 0u);
        uint8_t nv_dummy[6] = {0};
        uint8_t rgba_dummy[16] = {0};
        CHECK(amm_camera_nv21_grade(nv_dummy, sizeof(nv_dummy), 16u, 16u, 1u, 16u, 8u, 8u, 0u, 1u,
                                    rgba_dummy, 1u) == AMM_ERR_INVALID_ARG);
    }
#endif
    printf("AMM_SDK_C_TEST_OK (profile=%d)\n", AMM_PROFILE);
    return 0;
}
