/*
 * tests/media/sdk_c_test.c -- Comprehensive C11 SDK & concurrency stress test (Wave 11).
 *
 * Tests BOTH AMM_PROFILE=0 (decode-only) and AMM_PROFILE=1 (full), mixed -fshort-enums ABI,
 * validation edge cases, orientation-6 JPEG/WebP decode parity, PNG/WebP-LL/VP8/JPEG encode,
 * NV21 camera grading, and deterministic 3-caller lifecycle/startup-failure/trap/shutdown stress
 * (clean under -Wall -Wextra -Werror -Wpedantic, ASan/UBSan, Valgrind, and TSan).
 */
#if !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#include <assert.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "amm_core.h"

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
    assert(amm_abi_version() == 1u);
    assert(sizeof(AmmError) == 4u);
    assert(sizeof(AmmPixelFormat) == 4u);
    assert(sizeof(AmmContainerFormat) == 4u);

    AmmLimits def = amm_limits_default();
    assert(def.struct_size == sizeof(AmmLimits));
    assert(def.max_frames == 64u);
    assert(def.auto_orient == 1u);

    /* NULL out_orientation -> INVALID_ARG */
    assert(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), NULL) == AMM_ERR_INVALID_ARG);

    /* Short/NULL input -> INVALID_ARG, out_orientation reset to 1 */
    uint8_t ori = 7u;
    assert(amm_exif_orientation(NULL, 10u, &ori) == AMM_ERR_INVALID_ARG);
    assert(ori == 1u);
    ori = 7u;
    assert(amm_exif_orientation(k_tiny_png, 0u, &ori) == AMM_ERR_INVALID_ARG);
    assert(ori == 1u);

    /* Valid PNG EXIF -> orientation 1 */
    assert(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_OK);
    assert(ori == 1u);

    /* Bad out->struct_size -> INVALID_ARG */
    AmmImage img;
    memset(&img, 0, sizeof(img));
    assert(amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, &img) == AMM_ERR_INVALID_ARG);

    /* Bad limits->struct_size -> INVALID_ARG */
    amm_image_init(&img);
    AmmLimits bad_lim = def;
    bad_lim.struct_size = 12u;
    assert(amm_decode(k_tiny_png, sizeof(k_tiny_png), &bad_lim, &img) == AMM_ERR_INVALID_ARG);

    /* max_frames == 0 -> INVALID_ARG */
    bad_lim = def;
    bad_lim.max_frames = 0u;
    assert(amm_decode(k_tiny_png, sizeof(k_tiny_png), &bad_lim, &img) == AMM_ERR_INVALID_ARG);

    /* max_input_bytes exceeded -> LIMIT_EXCEEDED */
    AmmLimits small_lim = def;
    small_lim.max_input_bytes = 8u;
    assert(amm_decode(k_tiny_png, sizeof(k_tiny_png), &small_lim, &img) == AMM_ERR_LIMIT_EXCEEDED);

    /* Decode PNG with limits == NULL */
    assert(amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, &img) == AMM_OK);
    assert(img.data != NULL);
    assert(img.width == 1u && img.height == 1u && img.channels == 4u);
    assert(img.pixel_format == AMM_PIX_RGBA8);
    assert(img.orientation == 1u && img.orientation_applied == 0u);

    /* Non-NULL out->data second-decode rejection must fail with INVALID_ARG and preserve out->data! */
    uint8_t *saved_ptr = img.data;
    assert(amm_decode(k_tiny_png, sizeof(k_tiny_png), NULL, &img) == AMM_ERR_INVALID_ARG);
    assert(img.data == saved_ptr);
    amm_image_free(&img);
    assert(img.data == NULL && img.struct_size == sizeof(AmmImage));

    /* Decode VP8 WebP */
    assert(amm_decode(k_tiny_vp8_webp, sizeof(k_tiny_vp8_webp), NULL, &img) == AMM_OK);
    assert(img.width == 3u && img.height == 3u && img.channels == 4u);
    amm_image_free(&img);

    /* Unknown format -> UNSUPPORTED_FORMAT */
    static const uint8_t garbage[8] = {1, 2, 3, 4, 5, 6, 7, 8};
    assert(amm_decode(garbage, sizeof(garbage), NULL, &img) == AMM_ERR_UNSUPPORTED_FORMAT);
    assert(amm_last_error()[0] != '\0');
}

#if AMM_PROFILE == 0
static void test_profile_decode_only(void) {
    uint8_t px[12] = {0};
    uint8_t *out_buf = NULL;
    size_t out_len = 0u;
    assert(amm_encode(px, sizeof(px), 2u, 2u, AMM_PIX_RGB8, AMM_FMT_PNG, 75u, NULL,
                      &out_buf, &out_len) == AMM_ERR_PROFILE_DISABLED);
    assert(out_buf == NULL && out_len == 0u);

    uint8_t nv21[24] = {0};
    uint8_t rgba[64] = {0};
    assert(amm_camera_nv21_grade(nv21, sizeof(nv21), 4u, 4u, 4u, 4u, 4u, 4u, 0u, 1u,
                                 rgba, sizeof(rgba)) == AMM_ERR_PROFILE_DISABLED);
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
    assert(buf != NULL);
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

    /* Reject RGBA8 for JPEG & WebP-VP8 */
    uint8_t *enc = NULL;
    size_t enc_len = 0u;
    assert(amm_encode(rgba, sizeof(rgba), w, h, AMM_PIX_RGBA8, AMM_FMT_JPEG, 75u, NULL,
                      &enc, &enc_len) == AMM_ERR_INVALID_ARG);
    assert(amm_encode(rgba, sizeof(rgba), w, h, AMM_PIX_RGBA8, AMM_FMT_WEBP_VP8, 75u, NULL,
                      &enc, &enc_len) == AMM_ERR_INVALID_ARG);

    /* Encode & round-trip PNG */
    assert(amm_encode(rgba, sizeof(rgba), w, h, AMM_PIX_RGBA8, AMM_FMT_PNG, 75u, NULL,
                      &enc, &enc_len) == AMM_OK);
    AmmImage dec;
    amm_image_init(&dec);
    assert(amm_decode(enc, enc_len, NULL, &dec) == AMM_OK);
    assert(dec.width == w && dec.height == h && dec.len == sizeof(rgba));
    assert(memcmp(dec.data, rgba, sizeof(rgba)) == 0);
    amm_image_free(&dec);
    amm_buffer_free(enc);

    /* Encode & round-trip WebP-LL */
    assert(amm_encode(rgba, sizeof(rgba), w, h, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75u, NULL,
                      &enc, &enc_len) == AMM_OK);
    assert(amm_decode(enc, enc_len, NULL, &dec) == AMM_OK);
    assert(dec.width == w && dec.height == h && dec.len == sizeof(rgba));
    assert(memcmp(dec.data, rgba, sizeof(rgba)) == 0);
    amm_image_free(&dec);
    amm_buffer_free(enc);

    /* Encode & decode WebP-VP8 */
    assert(amm_encode(rgb, sizeof(rgb), w, h, AMM_PIX_RGB8, AMM_FMT_WEBP_VP8, 75u, NULL,
                      &enc, &enc_len) == AMM_OK);
    assert(amm_decode(enc, enc_len, NULL, &dec) == AMM_OK);
    assert(dec.width == w && dec.height == h);
    amm_image_free(&dec);
    amm_buffer_free(enc);

    /* Encode JPEG, inject EXIF orientation 6, verify auto_orient=1 vs auto_orient=0 parity */
    assert(amm_encode(rgb, sizeof(rgb), w, h, AMM_PIX_RGB8, AMM_FMT_JPEG, 85u, NULL,
                      &enc, &enc_len) == AMM_OK);
    size_t ori6_len = 0u;
    uint8_t *ori6 = inject_jpeg_exif_ori(enc, enc_len, 6u, &ori6_len);
    amm_buffer_free(enc);

    uint8_t parsed_ori = 1u;
    assert(amm_exif_orientation(ori6, ori6_len, &parsed_ori) == AMM_OK);
    assert(parsed_ori == 6u);

    AmmLimits lim = amm_limits_default();
    lim.auto_orient = 1u;
    assert(amm_decode(ori6, ori6_len, &lim, &dec) == AMM_OK);
    assert(dec.width == h && dec.height == w);
    assert(dec.orientation == 6u && dec.orientation_applied == 1u);
    amm_image_free(&dec);

    lim.auto_orient = 0u;
    assert(amm_decode(ori6, ori6_len, &lim, &dec) == AMM_OK);
    assert(dec.width == w && dec.height == h);
    assert(dec.orientation == 6u && dec.orientation_applied == 0u);
    amm_image_free(&dec);
    free(ori6);

    /* NV21 camera grading + overlap rejection */
    uint8_t nv21[16u * 16u + 8u * 16u];
    memset(nv21, 128, sizeof(nv21));
    uint8_t out_rgba[8u * 8u * 4u];
    assert(amm_camera_nv21_grade(nv21, sizeof(nv21), 16u, 16u, 16u, 16u, 8u, 8u, 1u, 42u,
                                 out_rgba, sizeof(out_rgba)) == AMM_OK);
    assert(amm_camera_nv21_grade(nv21, sizeof(nv21), 16u, 16u, 16u, 16u, 4u, 4u, 0u, 1u,
                                 nv21, 64u) == AMM_ERR_INVALID_ARG);
}
#endif

#ifdef AMM_TESTING
typedef struct {
    int      id;
    AmmError rc;
    int      err_nonempty;
} CallerArg;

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
    a->err_nonempty = (amm_last_error()[0] != '\0') ? 1 : 0;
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
    return NULL;
}

static void test_s1_tls_and_clean_shutdown(void) {
    /* S1: Concurrent amm_last_error() isolation across 3 threads */
    pthread_t th[3];
    CallerArg ca[3];
    for (int i = 0; i < 3; i++) {
        ca[i].id = i;
        ca[i].rc = AMM_OK;
        ca[i].err_nonempty = 0;
        assert(pthread_create(&th[i], NULL, tls_err_thread, &ca[i]) == 0);
    }
    for (int i = 0; i < 3; i++) {
        assert(pthread_join(th[i], NULL) == 0);
        assert(ca[i].rc != AMM_OK);
        assert(ca[i].err_nonempty == 1);
    }

    /* Shut down cleanly and verify idempotence + post-shutdown AMM_ERR_SHUTDOWN */
    assert(amm_shutdown() == AMM_OK);
    assert(amm_shutdown() == AMM_OK);
    uint8_t ori = 1u;
    assert(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_SHUTDOWN);
}

static void test_s2_starting_race(void) {
    /* S2: Two first-time callers racing amm_shutdown() during AMM_LC_STARTING */
    AmmTestHooks h;
    memset(&h, 0, sizeof(h));
    h.delay_start_ms = 30;
    amm_test_set_hooks(&h);

    pthread_t t1, t2, ts;
    CallerArg a1 = {0, AMM_OK, 0}, a2 = {1, AMM_OK, 0}, as = {2, AMM_OK, 0};
    assert(pthread_create(&t1, NULL, exif_caller_thread, &a1) == 0);
    assert(pthread_create(&t2, NULL, exif_caller_thread, &a2) == 0);
    struct timespec sl = {0, 5000000L}; /* 5 ms: lands squarely inside AMM_LC_STARTING */
    nanosleep(&sl, NULL);
    assert(pthread_create(&ts, NULL, shutdown_thread, &as) == 0);

    assert(pthread_join(t1, NULL) == 0);
    assert(pthread_join(t2, NULL) == 0);
    assert(pthread_join(ts, NULL) == 0);
    assert(as.rc == AMM_OK);
    assert(a1.rc == AMM_OK || a1.rc == AMM_ERR_SHUTDOWN);
    assert(a2.rc == AMM_OK || a2.rc == AMM_ERR_SHUTDOWN);
}

static void test_s3_pthread_create_fail(void) {
    /* S3: Forced pthread_create() startup failure -> AMM_ERR_TRAPPED, 0 thread leaks */
    AmmTestHooks h;
    memset(&h, 0, sizeof(h));
    h.fail_pthread_create = 1;
    amm_test_set_hooks(&h);
    uint8_t ori = 1u;
    assert(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
    assert(amm_shutdown() == AMM_ERR_TRAPPED);
    assert(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
}

static void test_s4_lib_init_fail(void) {
    /* S4: Forced amm_alien_lib_init() failure -> worker joined, AMM_ERR_TRAPPED, 0 leaks */
    AmmTestHooks h;
    memset(&h, 0, sizeof(h));
    h.fail_lib_init = 1;
    amm_test_set_hooks(&h);
    uint8_t ori = 1u;
    assert(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
    assert(amm_shutdown() == AMM_ERR_TRAPPED);
    assert(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
}

static void test_s5_trap_during_draining(void) {
    /* S5: 3 queued callers racing recoverable 0 trap sentinel + amm_shutdown() during DRAINING */
    uint8_t ori = 1u;
    assert(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_OK);

    AmmTestHooks h;
    memset(&h, 0, sizeof(h));
    h.delay_cmd_ms = 40;
    h.force_trap_once = 1;
    amm_test_set_hooks(&h);

    pthread_t t1, t2, t3, ts;
    CallerArg a1 = {0, AMM_OK, 0}, a2 = {1, AMM_OK, 0}, a3 = {2, AMM_OK, 0}, as = {3, AMM_OK, 0};
    assert(pthread_create(&t1, NULL, exif_caller_thread, &a1) == 0);
    struct timespec sl1 = {0, 5000000L};
    nanosleep(&sl1, NULL);
    assert(pthread_create(&t2, NULL, exif_caller_thread, &a2) == 0);
    assert(pthread_create(&t3, NULL, exif_caller_thread, &a3) == 0);
    nanosleep(&sl1, NULL);
    /* Shutdown enters DRAINING while t1 is in-flight and about to return 0 trap sentinel! */
    assert(pthread_create(&ts, NULL, shutdown_thread, &as) == 0);

    assert(pthread_join(t1, NULL) == 0);
    assert(pthread_join(t2, NULL) == 0);
    assert(pthread_join(t3, NULL) == 0);
    assert(pthread_join(ts, NULL) == 0);

    /* Trap-during-DRAINING MUST return AMM_ERR_TRAPPED and still clean up runtime! */
    assert(as.rc == AMM_ERR_TRAPPED);
    assert(a1.rc == AMM_ERR_TRAPPED);
    assert(a2.rc == AMM_ERR_TRAPPED || a2.rc == AMM_ERR_SHUTDOWN);
    assert(a3.rc == AMM_ERR_TRAPPED || a3.rc == AMM_ERR_SHUTDOWN);
    assert(amm_exif_orientation(k_tiny_png, sizeof(k_tiny_png), &ori) == AMM_ERR_TRAPPED);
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
        if (strcmp(argv[1], "s5") == 0) {
            test_s5_trap_during_draining();
            printf("AMM_SDK_C_TEST_OK (profile=%d case=s5)\n", AMM_PROFILE);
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
#endif
#ifdef AMM_TESTING
    test_s1_tls_and_clean_shutdown();
#else
    assert(amm_shutdown() == AMM_OK);
#endif
    printf("AMM_SDK_C_TEST_OK (profile=%d)\n", AMM_PROFILE);
    return 0;
}
