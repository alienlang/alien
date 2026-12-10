/* Section 7.11 Apple -dead_strip footprint gate executable (docs/ALIEN-ML-MOBILE-DESIGN.md).
 * Linked twice with `-Wl,-dead_strip` and stripped:
 *   1. `-DAMPK_GATE_EMPTY`: empty baseline binary without libampk.a, ampk_apple.o or ampk_metal.o.
 *   2. Normal build: references every public ampk_* function in the profile plus ampk_apple.m and
 *      ampk_metal.m (linked with -framework Foundation -framework Metal).
 * The gated footprint is `delta(sum of size -m sections) + delta(__LINKEDIT size from otool -l)`. */
#include <stdint.h>
#include <stdio.h>

#if !defined(AMPK_GATE_EMPTY)
#include "ampk.h"
#if !defined(AMPK_GATE_SPEECH)
#include "ampk_metal.h"
#endif
extern int ampk_apple_is_ios_on_mac(void);
extern int ampk_apple_phys_footprint(uint64_t *out_cur, uint64_t *out_peak, int *out_peak_valid);
#endif

static volatile uintptr_t g_keep;

int main(int argc, char **argv) {
    (void)argv;
    uintptr_t acc = (uintptr_t)argc;
#if !defined(AMPK_GATE_EMPTY)
    acc ^= (uintptr_t)&ampk_open_path;
    acc ^= (uintptr_t)&ampk_open_fd;
    acc ^= (uintptr_t)&ampk_open_reader;
    acc ^= (uintptr_t)&ampk_budget;
    acc ^= (uintptr_t)&ampk_verify_hash;
    acc ^= (uintptr_t)&ampk_close;
    acc ^= (uintptr_t)&ampk_prefill;
    acc ^= (uintptr_t)&ampk_sample;
    acc ^= (uintptr_t)&ampk_append;
    acc ^= (uintptr_t)&ampk_decode;
    acc ^= (uintptr_t)&ampk_reset;
    acc ^= (uintptr_t)&ampk_logits;
    acc ^= (uintptr_t)&ampk_token_bytes;
#if !defined(AMPK_GATE_SPEECH)
    acc ^= (uintptr_t)&ampk_tokenize;
    acc ^= (uintptr_t)&ampk_metal_open_stats_get;
#endif
#if !defined(AMPK_GATE_TEXT)
    acc ^= (uintptr_t)&ampk_audio_encode;
    acc ^= (uintptr_t)&ampk_vad_step;
    acc ^= (uintptr_t)&ampk_vad_reset;
#endif
#if !defined(AMPK_GATE_TEXT) && !defined(AMPK_GATE_SPEECH)
    acc ^= (uintptr_t)&ampk_image_embed;
#endif
    acc ^= (uintptr_t)&ampk_apple_is_ios_on_mac;
    acc ^= (uintptr_t)&ampk_apple_phys_footprint;
    acc ^= (uintptr_t)&ampk_metal_active_profile;
    acc ^= (uintptr_t)&ampk_metal_open_stats_get;
    if (argc > 99) {
        ampk_err e = {0, NULL};
        ampk_model *m = NULL;
        (void)ampk_open_path(argv[1], NULL, &m, &e);
        if (m) ampk_close(m);
    }
#endif
    g_keep = acc;
    return (int)(g_keep == 0u);
}
