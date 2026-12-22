/* Shared Wave 6 vision (SigLIP/CLIP) ABI: AMPK-RS1 resize, op immediates, and Region 4 workspace
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.2, 6.1, 6.3, 7.2, 9.4; ref_vision.aln). */
#ifndef AMPK_VISION_ABI_H
#define AMPK_VISION_ABI_H

#include <stdint.h>

#define AMPK_VIS_MAX_EDGE 4096u
#define AMPK_VIS_MAX_STRIDE 1048576u
#define AMPK_VIS_COEF_BITS 22u
#define AMPK_VIS_T_BITS 16u

enum { AMPK_GELU_ERF = 0, AMPK_GELU_TANH = 1, AMPK_GELU_QUICK = 2 };
enum { AMPK_POOL_CLS = 0, AMPK_POOL_MEAN = 1, AMPK_POOL_PROBE = 2 };

#define AMPK_SIGLIP_MEAN_BITS 0x3F000000u
#define AMPK_SIGLIP_STD_BITS 0x3F000000u
#define AMPK_CLIP_MEAN0_BITS 0x3EF6813Au
#define AMPK_CLIP_MEAN1_BITS 0x3EEA685Eu
#define AMPK_CLIP_MEAN2_BITS 0x3ED100FFu
#define AMPK_CLIP_STD0_BITS 0x3E8989D0u
#define AMPK_CLIP_STD1_BITS 0x3E85C974u
#define AMPK_CLIP_STD2_BITS 0x3E8D32A8u
#define AMPK_VIS_255_BITS 0x437F0000u

/* Largest tap count of one AMPK-RS1 output sample for image_size s. */
static inline uint32_t ampk_vis_kmax(uint32_t s) { uint32_t k = 16384u / s + 1u; return k < 5u ? 5u : k; }

/* 64-byte aligned Region 4 vision workspace layout for image_size s (1 <= s <= 1024). */
typedef struct { uint64_t xmin_off, xlen_off, xk_off, yk_off, ring_off, row_off, size; } ampk_vis_ws_layout;

static inline void ampk_vis_ws(uint32_t s, ampk_vis_ws_layout *w) {
    uint64_t km = ampk_vis_kmax(s), c = 0u;
    w->xmin_off = c; c += (4ull * s + 63u) & ~63ull;
    w->xlen_off = c; c += (4ull * s + 63u) & ~63ull;
    w->xk_off = c;   c += (4ull * s * km + 63u) & ~63ull;
    w->yk_off = c;   c += (4ull * km + 63u) & ~63ull;
    w->ring_off = c; c += (3ull * s * km + 63u) & ~63ull;
    w->row_off = c;  w->size = c + 3ull * AMPK_VIS_MAX_EDGE;
}

/* Full resize target (W, H) and crop origin (x0, y0) of a w x h image. */
static inline void ampk_vis_geometry(uint32_t arch, uint32_t s, uint32_t w, uint32_t h,
                                     uint64_t *out_w, uint64_t *out_h, uint64_t *x0, uint64_t *y0) {
    uint64_t fw = s, fh = s;
    if (arch == 8u) { if (w <= h) fh = ((uint64_t)s * h) / w; else fw = ((uint64_t)s * w) / h; }
    *out_w = fw; *out_h = fh; *x0 = (fw - s) / 2u; *y0 = (fh - s) / 2u;
}

#endif /* AMPK_VISION_ABI_H */
