/* AArch64 primitives and LP64 layout pins that Pure-Alien E2E binaries cannot express themselves:
 *   - `-DAMPK_A64_BRIDGE_RUNTIME`: rt_runtime_a64.aln (text Llama / Q8_0 KV / K-quant / GQA5)
 *   - `-DAMPK_A64_BRIDGE_SPEECH`:  rt_speech_a64.aln  (Whisper en+multi / Silero VAD v5)
 *   - (no domain define needed):   rt_vision_a64.aln  (SigLIP / CLIP; calls ampk_image_embed directly)
 * rt_a64_common.aln maps, binds and loads the model. Linked with nolibc_start.c under qemu-aarch64. */
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#include "ampk_meta_tail.h"
#include "harness_io.h" /* Pins AMPK_OK, the block sizes and the 22-slot ampk_tier vtable. */

#if !defined(__aarch64__)
#error "mlm_a64_bridge.c needs AArch64"
#endif

#define FIELD(T, f, off, n) (offsetof(T, f) == (off) && sizeof(((T *)0)->f) == (n))
_Static_assert(sizeof(void *) == 8u && sizeof(size_t) == 8u && sizeof(int) == 4u &&
               __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && sizeof(ampk_xxh64_state) <= 128u &&
               _Alignof(ampk_xxh64_state) <= 8u, "a64 LP64 little-endian and XXH64 ABI pin");
_Static_assert(AMPK_M_MODEL_KIND == 0u && AMPK_M_VOCAB == 64u && AMPK_M_AUDIO_WINDOW == 92u &&
               AMPK_M_IMAGE_SIZE == 96u && AMPK_M_MERGES == 164u && AMPK_META_PREFIX_BYTES == 512u &&
               AMPK_PREFIX_BYTES == 1152u && AMPK_MIN_WORKER_STACK == 65536u && AMPK_ROLE_MAX == 13u &&
               AMPK_ROLE_LOGIT_MASK == 13u && AMPK_SEC_META == 1 && AMPK_SEC_TENSORS == 2 && AMPK_SEC_WEIGHTS == 3 &&
               AMPK_SEC_PLAN == 4 && AMPK_SEC_MEMPLAN == 5 && AMPK_SEC_TOKENIZER == 6, "META, section and role pin");
_Static_assert(sizeof(ampk_sampling) == 48u && FIELD(ampk_sampling, temperature, 0, 8) &&
               FIELD(ampk_sampling, top_k, 8, 4) && FIELD(ampk_sampling, top_p, 16, 8) &&
               FIELD(ampk_sampling, min_p, 24, 8) && FIELD(ampk_sampling, repetition_penalty, 32, 8) &&
               FIELD(ampk_sampling, seed, 40, 8), "ampk_sampling ABI pin");
_Static_assert(sizeof(ampk_open_opts) == 64u && FIELD(ampk_open_opts, threads, 8, 4) && sizeof(ampk_diag) == 16u &&
               sizeof(ampk_err) == 16u && sizeof(ampk_section) == 32u && FIELD(ampk_section, offset, 8, 8) &&
               FIELD(ampk_section, size, 16, 8) && sizeof(ampk_prefix_info) == 576u &&
               FIELD(ampk_prefix_info, sec, 16, 512) && FIELD(ampk_prefix_info, idx, 528, 28) &&
               FIELD(ampk_prefix_info, idx[0], 528, 4), "a64 open options, scratch and section table pin");
#define LAY(f, off, n) FIELD(ampk_layout, f, off, n)
_Static_assert(sizeof(ampk_layout) == 296u && LAY(r1_off, 24, 8) && LAY(r2_off, 40, 8) && LAY(r3_off, 56, 8) &&
               LAY(r3_size, 64, 8) && LAY(r4_off, 72, 8) && LAY(r5_off, 88, 8) && LAY(slab_size, 104, 8) &&
               LAY(meta_off, 216, 8) && LAY(tensors_off, 224, 8) && LAY(plan_off, 232, 8) &&
               LAY(memplan_off, 240, 8) && LAY(tok_off, 248, 8) && LAY(eff_ctx, 288, 4), "ampk_layout ABI pin");
#define MODEL(f, off, n) FIELD(ampk_model, f, off, n)
_Static_assert(sizeof(ampk_model) == 3792u && MODEL(eff_ctx, 8, 4) && MODEL(eff_threads, 12, 4) &&
               MODEL(slab_base, 32, 8) && MODEL(slab_size, 40, 8) && MODEL(weights_base, 48, 8) &&
               MODEL(weights_size, 56, 8) && MODEL(pi, 104, 576) && MODEL(pi.sec[0].offset, 128, 8) &&
               MODEL(pi.sec[0].size, 136, 8) && MODEL(pi.meta, 672, 8) && MODEL(lay, 680, 296) &&
               MODEL(meta_sec, 2112, 8) && MODEL(tensors_sec, 2120, 8) && MODEL(plan_sec, 2128, 8) &&
               MODEL(memplan_sec, 2136, 8) && MODEL(r2_static, 2144, 8) && MODEL(r3_kv, 2152, 8) &&
               MODEL(r4_scratch, 2160, 8) && MODEL(role_ptr, 2176, 112) && MODEL(role_ptr[0], 2176, 8) &&
               MODEL(role_size, 2288, 112) && MODEL(role_size[0], 2288, 8) && MODEL(tier, 2400, 8) &&
               MODEL(wm, 2476, 1096), "ampk_model ABI pin, including 14-entry role tables");

const void *a64_tier_canon(int32_t kind);
uint32_t a64_fpcr_get(void);
void a64_fpcr_set(uint32_t v);
uint32_t a64_scale_f32(int32_t v, uint32_t scale_bits);
int a64_validate_meta_tail(const uint8_t *tail, uint64_t n, uint32_t vocab, uint32_t kind, ampk_err *err);
int a64_validate_loaded_sections(ampk_model *m, uint8_t *r1, uint64_t meta_end, ampk_err *err);

const void *a64_tier_canon(int32_t kind) {
    const ampk_tier *const tiers[4] = {&ampk_tier_scalar, &ampk_tier_neon, &ampk_tier_dotprod, &ampk_tier_i8mm};
    return (kind >= 0 && kind < 4) ? (const void *)tiers[kind] : NULL;
}

uint32_t a64_fpcr_get(void) {
    uint64_t v = 0u;
    __asm__ volatile("mrs %0, fpcr" : "=r"(v) :: "memory");
    return (uint32_t)v;
}
void a64_fpcr_set(uint32_t v) { __asm__ volatile("msr fpcr, %0" :: "r"((uint64_t)v) : "memory"); }

typedef struct { int32_t v; uint32_t scale_bits, out_bits; } a64_scale_req;
static int a64_scale_cb(void *arg) {
    a64_scale_req *r = (a64_scale_req *)arg;
    r->out_bits = ampk_f32_bits((float)r->v * ampk_bits_f32(r->scale_bits));
    return AMPK_OK;
}
uint32_t a64_scale_f32(int32_t v, uint32_t scale_bits) {
    a64_scale_req req = {v, scale_bits, 0u};
    (void)ampk_fenv_call(a64_scale_cb, &req);
    return req.out_bits;
}

/* The hosted loader's validators are static functions in ampk_meta_tail.h, so Alien cannot link to them. */
int a64_validate_meta_tail(const uint8_t *tail, uint64_t n, uint32_t vocab, uint32_t kind, ampk_err *err) {
    return ampk_validate_meta_tail(tail, n, vocab, kind, err);
}
int a64_validate_loaded_sections(ampk_model *m, uint8_t *r1, uint64_t meta_end, ampk_err *err) {
    return ampk_validate_loaded_sections(m, r1, meta_end, err);
}

#if defined(AMPK_A64_BRIDGE_RUNTIME)
_Static_assert(sizeof(ampk_fenv_saved) == 16u, "ampk_fenv_saved ABI pin");
uint32_t a64_dot_f16_f32(const void *w, const void *x, uint64_t n);
uint32_t a64_expdiff_f32(uint32_t a, uint32_t b);
uint32_t a64_dot_f16_f32(const void *w, const void *x, uint64_t n) {
    return ampk_f32_bits(ampk_dot_f16_f32((const uint8_t *)w, (const float *)x, (size_t)n));
}
uint32_t a64_expdiff_f32(uint32_t a, uint32_t b) {
    return ampk_f32_bits(ampk_expdiff_f32(ampk_bits_f32(a), ampk_bits_f32(b)));
}
#endif

#if defined(AMPK_A64_BRIDGE_SPEECH)
#define WM(f, off, n) FIELD(ampk_whisper_meta, f, off, n)
_Static_assert(WM(valid, 0, 4) && WM(multilingual, 8, 4) && WM(sot, 16, 4) && WM(prev, 20, 4) && WM(nots, 24, 4) &&
               WM(transcribe, 36, 4) && WM(lang_count, 64, 4) && WM(langs[0], 72, 4), "ampk_whisper_meta ABI pin");
#endif
