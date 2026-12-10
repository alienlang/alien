/*
 * Alien Mobile Media C11 Core SDK: Public ABI-stable header (Wave 11).
 *
 * Fixed-width types throughout (100% immune to -fshort-enums).
 * Default profile is AMM_PROFILE=0 (decode-only); set -DAMM_PROFILE=1 for full
 * (decode + EXIF + PNG/WebP-LL/WebP-VP8/JPEG encode + NV21 camera grading).
 */
#ifndef AMM_CORE_H
#define AMM_CORE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#ifndef AMM_PROFILE
#define AMM_PROFILE 0
#endif

#define AMM_ABI_VERSION_CURRENT UINT32_C(1)

/* Frozen error codes (0..9), identical across C11, Swift, Kotlin/JNI, and raw Wasm32. */
typedef int32_t AmmError;
#define AMM_OK                   INT32_C(0)
#define AMM_ERR_INVALID_ARG      INT32_C(1)
#define AMM_ERR_UNSUPPORTED_FORMAT INT32_C(2)
#define AMM_ERR_LIMIT_EXCEEDED   INT32_C(3)
#define AMM_ERR_CORRUPT_INPUT    INT32_C(4)
#define AMM_ERR_OOM              INT32_C(5)
#define AMM_ERR_ENCODE_FAILED    INT32_C(6)
#define AMM_ERR_PROFILE_DISABLED INT32_C(7)
#define AMM_ERR_TRAPPED          INT32_C(8)
#define AMM_ERR_SHUTDOWN         INT32_C(9)

/* Pixel format identifiers (fixed-width uint32_t). */
typedef uint32_t AmmPixelFormat;
#define AMM_PIX_GRAY8            UINT32_C(1)
#define AMM_PIX_RGB8             UINT32_C(2)
#define AMM_PIX_RGBA8            UINT32_C(3)

/* Container format identifiers (fixed-width uint32_t). */
typedef uint32_t AmmContainerFormat;
#define AMM_FMT_PNG              UINT32_C(1)
#define AMM_FMT_WEBP_LL          UINT32_C(2)
#define AMM_FMT_WEBP_VP8         UINT32_C(3)
#define AMM_FMT_JPEG             UINT32_C(4)

/* Caller-supplied decode/encode admission limits (struct_size must equal sizeof(AmmLimits)). */
typedef struct AmmLimits {
    uint32_t struct_size;
    uint32_t max_width;
    uint32_t max_height;
    uint64_t max_pixels;
    uint64_t max_bytes;
    uint32_t max_frames;
    uint32_t max_input_bytes;
    uint32_t max_output_bytes;
    uint8_t  auto_orient;
} AmmLimits;

/* Decoded raster image (initialize with amm_image_init; release data with amm_image_free). */
typedef struct AmmImage {
    uint32_t struct_size;
    uint8_t *data;
    size_t   len;
    uint32_t width;
    uint32_t height;
    uint8_t  channels;
    uint32_t pixel_format;
    uint8_t  orientation;
    uint8_t  orientation_applied;
} AmmImage;

/* Returns the frozen ABI version (1). */
uint32_t amm_abi_version(void);

/* Zero-initializes img and sets img->struct_size = sizeof(AmmImage). */
void amm_image_init(AmmImage *img);

/* Returns default native limits (16384x16384, 16 MP, 64 MiB raster, 64 frames, 64 MiB I/O, auto_orient=1). */
AmmLimits amm_limits_default(void);

/* Decodes PNG, WebP, JPEG, GIF, or BMP into caller-owned out->data (free via amm_image_free). */
AmmError amm_decode(const uint8_t *in, size_t in_len, const AmmLimits *limits, AmmImage *out);

/* Strictly parses EXIF orientation (1..8) from encoded image bytes; sets *out_orientation = 1 on failure. */
AmmError amm_exif_orientation(const uint8_t *in, size_t in_len, uint8_t *out_orientation);

/* Encodes packed 8-bit pixels to PNG, WebP-LL, WebP-VP8, or JPEG (AMM_PROFILE=1; free via amm_buffer_free).
 * quality is 0..100 (JPEG clamps 0 to 1); limits->max_output_bytes enforces the exact output cap across all formats. */
AmmError amm_encode(const uint8_t *pixels, size_t pixels_len, uint32_t w, uint32_t h,
                    AmmPixelFormat pix_fmt, AmmContainerFormat dst_fmt, uint8_t quality,
                    const AmmLimits *limits, uint8_t **out_buf, size_t *out_len);

/* Grades an NV21 camera frame into caller-owned out_rgba[0..out_cap) (AMM_PROFILE=1). */
AmmError amm_camera_nv21_grade(const uint8_t *nv21, size_t nv21_len, uint32_t src_w, uint32_t src_h,
                               uint32_t y_stride, uint32_t uv_stride, uint32_t dst_w, uint32_t dst_h,
                               uint32_t preset_id, uint32_t frame_seed, uint8_t *out_rgba, size_t out_cap);

/* Returns thread-local UTF-8 diagnostic string for the most recent error on the calling thread. */
const char *amm_last_error(void);

/* Drains in-flight work, stops the owned worker thread, and releases Alien runtime state. */
AmmError amm_shutdown(void);

/* Frees out->data and resets img via amm_image_init. Safe on NULL or already-freed images. */
void amm_image_free(AmmImage *img);

/* Frees a buffer returned by amm_encode. Safe on NULL. */
void amm_buffer_free(uint8_t *buf);

/* Host allocator callback invoked by lib/media_ffi_*_native.aln. */
void *amm_host_alloc(void *vctx, int64_t nbytes);

#ifdef AMM_TESTING
/* Deterministic test hooks for lifecycle, startup-failure, and trap-sentinel stress testing. */
typedef struct AmmTestHooks {
    int  fail_pthread_create;
    int  fail_lib_init;
    int  delay_start_ms;
    int  delay_cmd_ms;
    int  force_trap_once;
    int  fail_teardown;
    void (*on_starting_hook)(void);
    void (*on_cmd_enter_hook)(void);
} AmmTestHooks;

void amm_test_set_hooks(const AmmTestHooks *hooks);
void amm_test_reset_after_shutdown(void);
#endif

#ifdef __cplusplus
}
#endif

#endif /* AMM_CORE_H */
