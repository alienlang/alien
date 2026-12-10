/* Shared Wave 6 vision (SigLIP base patch16 224 and CLIP ViT-B/32) ABI: pinned preprocessing, the AMPK-RS1
 * fixed-point resize, op immediates and the Region 4 vision workspace (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections
 * 5.2, 6.1, 6.3, 7.2 and 9.4). Shared bit for bit by lib/ml_mobile/ref_vision.aln, lib/ml_mobile/packer_vision.aln,
 * ext/ml_mobile/ampk_ops_vision.c and ext/ml_mobile/ampk_run.c.
 *
 * Pinned preprocessing per architecture (HuggingFace preprocessor_config.json of the pinned checkpoints):
 *   SigLIP (arch 7): bicubic resize of the whole image to image_size x image_size (no aspect preservation, no
 *     crop), rescale 1/255, normalize with mean 0.5 and std 0.5 on every channel.
 *   CLIP (arch 8): bicubic resize of the shortest edge to image_size (the long edge becomes
 *     floor(image_size * long / short)), centre crop image_size x image_size at ((W - s) / 2, (H - s) / 2),
 *     rescale 1/255, normalize with the OpenAI CLIP mean and std below.
 *
 * AMPK-RS1 resize: PIL's separable antialiased bicubic (a = -0.5) structure computed entirely in integers. For an
 * n -> N axis and absolute output index o, with S = max(n, N) and c2 = (2 o + 1) n:
 *   xmin = max(0, floor((c2 - 4 S + N) / (2 N))), xmax = min(n, floor((c2 + 4 S + N) / (2 N)));
 *   tap x in [xmin, xmax): A = |(2 x + 1) N - c2|, T = floor((A * 2^17 + 2 S) / (4 S)) (|t| in Q16);
 *   W = bicubic(T) in Q16: T < 2^16: round((3 T^3 - 5 T^2 2^16 + 2^49) / 2^33);
 *                          T < 2^17: round((-T^3 + 5 T^2 2^16 - 8 T 2^32 + 2^50) / 2^33); else 0
 *   (round = half away from zero); ww = sum W; k = round(W 2^22 / ww) (k = 0 when ww <= 0).
 * Horizontal pass first (only the input rows the vertical pass reads, each exactly once, in ascending order),
 * then vertical, each output byte clip8(2^21 + sum p k) with clip8(v) = 0 for v <= 0, else min(255, v >> 22).
 * The intermediate rows are bytes, as in PIL. RGB_IN is the cropped result, HWC row-major.
 *
 * IMAGE_NORM writes the normalized image CHW planar: out[c * s * s + y * s + x] =
 *   ((f32(RGB_IN[(y * s + x) * 3 + c]) / 255.0f) - mean[c]) / std[c], each binary32 operation rounded once.
 * PATCH_EMBED row p (py = p / side, px = p % side, side = s / patch) is the 8-partial dot of weight row o with the
 *   gathered patch g[e], e = c * ps * ps + ky * ps + kx, g[e] = in[c * s * s + (py * ps + ky) * s + px * ps + kx],
 *   plus the optional bias; every output is checked finite.
 * CLS_PREPEND writes the class token as row 0 and input rows 0 .. i0 - 1 as rows 1 .. i0.
 * POOL mode 0 copies row 0; mode 1 is the 8-partial (lane j mod 8) mean over T_src rows divided by f32(T_src),
 *   checked finite; mode 2 is full-mode attention with the packed probe query tensor as its single query row.
 * L2_NORM checks its input finite, takes a = max |x|, writes +0 everywhere when a == 0, otherwise s = x / a,
 *   q = 8-partial sum of s * s, y = s / sqrt(q). */
#ifndef AMPK_VISION_ABI_H
#define AMPK_VISION_ABI_H

#include <stdint.h>

/* Host image limits (Section 7.2). */
#define AMPK_VIS_MAX_EDGE 4096u
#define AMPK_VIS_MAX_STRIDE 1048576u

/* AMPK-RS1 fixed-point precision: Q22 coefficients (PIL PRECISION_BITS) and Q16 tap distances. */
#define AMPK_VIS_COEF_BITS 22u
#define AMPK_VIS_T_BITS 16u

/* GELU variants (op immediate i1) and POOL modes (op immediate i0). */
enum { AMPK_GELU_ERF = 0, AMPK_GELU_TANH = 1, AMPK_GELU_QUICK = 2 };
enum { AMPK_POOL_CLS = 0, AMPK_POOL_MEAN = 1, AMPK_POOL_PROBE = 2 };

/* Pinned binary32 normalization constants. */
#define AMPK_SIGLIP_MEAN_BITS 0x3F000000u /* 0.5 */
#define AMPK_SIGLIP_STD_BITS 0x3F000000u  /* 0.5 */
#define AMPK_CLIP_MEAN0_BITS 0x3EF6813Au  /* 0.48145466 */
#define AMPK_CLIP_MEAN1_BITS 0x3EEA685Eu  /* 0.4578275 */
#define AMPK_CLIP_MEAN2_BITS 0x3ED100FFu  /* 0.40821073 */
#define AMPK_CLIP_STD0_BITS 0x3E8989D0u   /* 0.26862954 */
#define AMPK_CLIP_STD1_BITS 0x3E85C974u   /* 0.26130258 */
#define AMPK_CLIP_STD2_BITS 0x3E8D32A8u   /* 0.27577711 */
#define AMPK_VIS_255_BITS 0x437F0000u     /* 255.0 */

/* Largest tap count of one AMPK-RS1 output sample for an image_size s target: floor(4 S / N) + 1 taps, with
 * S <= 4096 when downsampling (N >= s) and 4 S / N = 4 when upsampling. */
static inline uint32_t ampk_vis_kmax(uint32_t s) {
    uint32_t k = 16384u / s + 1u;
    return k < 5u ? 5u : k;
}

/* Region 4 vision workspace (after the per-thread scratch): x tap starts and counts, x coefficients, the current
 * row's y coefficients, the ring of horizontally resampled rows and one source row for row-provider callers. */
typedef struct {
    uint64_t xmin_off, xlen_off, xk_off, yk_off, ring_off, row_off, size;
} ampk_vis_ws_layout;

/* 64-byte aligned offsets of the vision workspace for image_size s (1 <= s <= 1024). */
static inline void ampk_vis_ws(uint32_t s, ampk_vis_ws_layout *w) {
    uint64_t km = ampk_vis_kmax(s), c = 0u;
    w->xmin_off = c;
    c += (4ull * s + 63u) & ~63ull;
    w->xlen_off = c;
    c += (4ull * s + 63u) & ~63ull;
    w->xk_off = c;
    c += (4ull * s * km + 63u) & ~63ull;
    w->yk_off = c;
    c += (4ull * km + 63u) & ~63ull;
    w->ring_off = c;
    c += (3ull * s * km + 63u) & ~63ull;
    w->row_off = c;
    c += 3ull * AMPK_VIS_MAX_EDGE;
    w->size = c;
}

/* Full resize target (W, H) and crop origin (x0, y0) of a w x h image for architecture arch and image_size s. */
static inline void ampk_vis_geometry(uint32_t arch, uint32_t s, uint32_t w, uint32_t h, uint64_t *out_w,
                                     uint64_t *out_h, uint64_t *x0, uint64_t *y0) {
    uint64_t fw = s, fh = s;
    if (arch == 8u) {
        if (w <= h) fh = ((uint64_t)s * h) / w;
        else fw = ((uint64_t)s * w) / h;
    }
    *out_w = fw;
    *out_h = fh;
    *x0 = (fw - s) / 2u;
    *y0 = (fh - s) / 2u;
}

#endif /* AMPK_VISION_ABI_H */
