/* Minimal hardware FP-register bracket bridge for Pure-Alien tests/ml_mobile/rt_fenv_test.aln
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.1 and 10.2). Arms hostile FPCR/MXCSR, runs probes
 * inside ampk_fenv_call, reads back post-call registers, and restores + verifies HX_CONTRACT_CONTROL
 * before returning so no Alien code executes under a hostile FP environment. */
#include <stddef.h>
#include <stdint.h>

#include "fenv_hostile.h"

#include "ampk_fenv.h"
#include "ampk_kernels.h"

#if defined(__aarch64__)
#define FT_ARCH_KIND 1
#define FT_INVALID_BITS(control, status) ((status) & 1u)
_Static_assert(HX_CONTRACT_CONTROL == 0u && HX_HOSTILE_CONTROL == 0x07C00000u && HX_HOSTILE_STATUS == 0x08000098u,
               "AArch64 FPCR/FPSR ABI pin");
#elif defined(__x86_64__)
#define FT_ARCH_KIND 0
#define FT_INVALID_BITS(control, status) ((control) & 1u)
_Static_assert(HX_CONTRACT_CONTROL == 0x1F80u && HX_HOSTILE_CONTROL == 0xFFF8u && HX_HOSTILE_STATUS == 0u,
               "x86-64 MXCSR ABI pin");
#else
#error "fenv_test needs AArch64 or x86-64"
#endif

typedef struct {
    uint64_t c0, s0, c2, s2, c3, s3, control_in, invalid_raised, invalid256_raised, invalid_ctrl_raised;
    uint32_t direct, tiny, sub, round, tie;
    int32_t snan_status, snan256_status, nonfinite, range, range256, call_rc;
    uint32_t pad;
} fenv_res;

_Static_assert(AMPK_ERR_NONFINITE == 5 && AMPK_ERR_RANGE == 6, "ampk status ABI pin");
_Static_assert(sizeof(fenv_res) == 128 && offsetof(fenv_res, c0) == 0 && offsetof(fenv_res, s0) == 8 &&
               offsetof(fenv_res, c2) == 16 && offsetof(fenv_res, s2) == 24 &&
               offsetof(fenv_res, c3) == 32 && offsetof(fenv_res, s3) == 40 &&
               offsetof(fenv_res, control_in) == 48 && offsetof(fenv_res, invalid_raised) == 56 &&
               offsetof(fenv_res, invalid256_raised) == 64 && offsetof(fenv_res, invalid_ctrl_raised) == 72 &&
               offsetof(fenv_res, direct) == 80 && offsetof(fenv_res, tiny) == 84 &&
               offsetof(fenv_res, sub) == 88 && offsetof(fenv_res, round) == 92 &&
               offsetof(fenv_res, tie) == 96 && offsetof(fenv_res, snan_status) == 100 &&
               offsetof(fenv_res, snan256_status) == 104 && offsetof(fenv_res, nonfinite) == 108 &&
               offsetof(fenv_res, range) == 112 && offsetof(fenv_res, range256) == 116 &&
               offsetof(fenv_res, call_rc) == 120,
               "fenv_res LP64 ABI pin");

/* Volatile probe operands prevent compile-time folding across all optimization levels. */
static volatile float v_tiny[2] = {0x1p-126f, 0.5f};
static volatile float v_sub[2] = {0x1p-127f, 2.0f};
static volatile float v_round[4] = {1.0f, 0x1.8p-24f, 1.0f, 1.0f};
static volatile float v_tie[4] = {1.0f, 0x1p-24f, 1.0f, 1.0f};
static volatile uint32_t v_nan_bits = 0x7FC00000u;
static volatile uint32_t v_snan_bits = 0x7F800001u;
static volatile float v_big = 1e38f;
static volatile float v_sink = 0.0f;
static fenv_res g_res;

typedef struct { const ampk_tier *t; fenv_res *o; } probe_ctx;

/* Execute all contract probes + sNaN positive control + direct volatile multiply inside ampk_fenv_call. */
static int probe_cb(void *ctx) {
    const ampk_tier *t = ((probe_ctx *)ctx)->t;
    fenv_res *o = ((probe_ctx *)ctx)->o;
    float a[2], b[2], x[32], x256[256];
    uint8_t blk[AMPK_A8_32_BYTES], blk256[AMPK_A8_256_BYTES];
    uint64_t status_in, cb, sb, ca, sa;
    ampk_fenv_read(&o->control_in, &status_in);
#if defined(__aarch64__)
    /* Clear sticky FPSR flags inside the bracket (leaving FPCR untouched) so sNaN probes
     * and the positive control observe a clean IOC bit even when the caller had IOC=1,
     * and so ampk_fenv_leave must actively restore the caller's FPSR on exit. */
    __asm__ __volatile__("msr fpsr, xzr" ::: "memory");
#endif
    for (int i = 0; i < 32; i++) x[i] = 1.0f;
    x[5] = ampk_bits_f32(v_snan_bits);
    ampk_fenv_read(&cb, &sb);
    o->snan_status = t->quant_a8_32(x, 32, blk);
    ampk_fenv_read(&ca, &sa);
    o->invalid_raised = (FT_INVALID_BITS(ca, sa) & ~FT_INVALID_BITS(cb, sb)) != 0u;
    for (int i = 0; i < 256; i++) x256[i] = 1.0f;
    x256[173] = ampk_bits_f32(v_snan_bits);
    ampk_fenv_read(&cb, &sb);
    o->snan256_status = t->quant_a8_256(x256, 256, blk256);
    ampk_fenv_read(&ca, &sa);
    o->invalid256_raised = (FT_INVALID_BITS(ca, sa) & ~FT_INVALID_BITS(cb, sb)) != 0u;
    /* Positive control: an FP add on v_snan_bits must raise the hardware invalid-operation flag. */
    ampk_fenv_read(&cb, &sb);
    v_sink = ampk_bits_f32(v_snan_bits) + 1.0f;
    ampk_fenv_read(&ca, &sa);
    o->invalid_ctrl_raised = (FT_INVALID_BITS(ca, sa) & ~FT_INVALID_BITS(cb, sb)) != 0u;
    x256[173] = v_big;
    o->range256 = t->quant_a8_256(x256, 256, blk256);
    a[0] = v_tiny[0]; b[0] = v_tiny[1]; o->tiny = ampk_f32_bits(t->dot_f32(a, b, 1));
    a[0] = v_sub[0];  b[0] = v_sub[1];  o->sub  = ampk_f32_bits(t->dot_f32(a, b, 1));
    a[0] = v_round[0]; a[1] = v_round[1]; b[0] = v_round[2]; b[1] = v_round[3];
    o->round = ampk_f32_bits(t->dot_f32(a, b, 2));
    a[0] = v_tie[0]; a[1] = v_tie[1]; b[0] = v_tie[2]; b[1] = v_tie[3];
    o->tie = ampk_f32_bits(t->dot_f32(a, b, 2));
    for (int i = 0; i < 32; i++) x[i] = (float)i;
    x[7] = ampk_bits_f32(v_nan_bits); o->nonfinite = t->quant_a8_32(x, 32, blk);
    x[7] = v_big;                     o->range     = t->quant_a8_32(x, 32, blk);
    float da = v_sub[0], db = v_sub[1];
    o->direct = ampk_f32_bits(da * db);
    return 0;
}

const void *ft_find_tier(const char *name);
const char *ft_tier_name(const void *t);
int32_t ft_arch_kind(void);
const void *ft_run_case(const void *t, uint64_t control, uint64_t status);

const void *ft_find_tier(const char *name) { return (const void *)ampk_find_tier(name); }
const char *ft_tier_name(const void *t) { return t ? ((const ampk_tier *)t)->name : ""; }
int32_t ft_arch_kind(void) { return FT_ARCH_KIND; }

/* Arm hostile FP state, run probes inside ampk_fenv_call, read back registers, and restore + read contract state. */
const void *ft_run_case(const void *t, uint64_t control, uint64_t status) {
    if (!t) return NULL;
    g_res = (fenv_res){0};
    g_res.call_rc = -1;
    probe_ctx pc = {(const ampk_tier *)t, &g_res};
    hx_fenv_set(control, status);
    ampk_fenv_read(&g_res.c0, &g_res.s0);
    g_res.call_rc = ampk_fenv_call(probe_cb, &pc);
    ampk_fenv_read(&g_res.c2, &g_res.s2);
    hx_fenv_set(HX_CONTRACT_CONTROL, 0u);
    ampk_fenv_read(&g_res.c3, &g_res.s3);
    return (const void *)&g_res;
}
