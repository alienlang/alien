/* Floating-point environment test (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.1 and 10.2). A caller
 * that enables flush to zero, denormals-are-zero, another rounding mode, traps or sticky flags gets the
 * contract results inside the bracket, on success and on error returns, and exactly its control and
 * status registers back after it. Usage: fenv_test [TIER] */
#include "fenv_hostile.h"
#include "harness_io.h"

#include "ampk_fenv.h"
#include "ampk_kernels.h"

typedef struct {
    const char *label;
    uint64_t control;
    uint64_t status;
} env_case;

#define CONTRACT_CONTROL HX_CONTRACT_CONTROL
/* The invalid-operation flag: FPSR.IOC (bit 0) on AArch64, MXCSR.IE (bit 0) on x86-64. */
#if defined(__aarch64__)
#define HX_INVALID_BITS(control, status) ((status) & 1u)
#else
#define HX_INVALID_BITS(control, status) ((control) & 1u)
#endif
#define raw_set hx_fenv_set

#if defined(__aarch64__)
static const env_case k_cases[] = {
    {"default", 0, 0},
    {"flush, toward zero, default NaN", HX_HOSTILE_CONTROL, HX_HOSTILE_STATUS},
    /* Round toward minus infinity, FZ16, IOE and IXE trap enables (RAZ/WI on most cores); IOC, DZC. */
    {"toward minus, traps", (2u << 22) | (1u << 19) | (1u << 8) | (1u << 12), (1u << 0) | (1u << 1)},
    {"toward plus, every flag", (1u << 22), 0x1Fu},
    /* FEAT_AFP: FIZ, AH and NEP (RES0 where unimplemented; the test compares what the CPU kept). */
    {"alternate FP behavior", (1u << 0) | (1u << 1) | (1u << 2) | (1u << 24), 0},
};
#elif defined(__x86_64__)
static const env_case k_cases[] = {
    {"default", 0x1F80u, 0},
    {"flush, toward zero, sticky flags", HX_HOSTILE_CONTROL, HX_HOSTILE_STATUS},
    /* Round down with precision, underflow and overflow traps unmasked; sticky IE. */
    {"toward minus, traps unmasked", (0x1F80u & ~0x1C00u) | 0x2000u | 0x0001u, 0},
    {"toward plus, flush", 0x1F80u | 0x4000u | 0x8000u, 0},
};
#else
#error "fenv_test needs AArch64 or x86-64"
#endif

/* Probes run inside the bracket. The operands sit in volatile storage so nothing folds at compile time. */
static volatile float v_tiny[2] = {0x1p-126f, 0.5f};
static volatile float v_sub[2] = {0x1p-127f, 2.0f};
static volatile float v_round[4] = {1.0f, 0x1.8p-24f, 1.0f, 1.0f};
static volatile float v_tie[4] = {1.0f, 0x1p-24f, 1.0f, 1.0f};
static volatile float v_nan;
static volatile uint32_t v_snan_bits = 0x7F800001u;
static volatile float v_big = 1e38f;

typedef struct {
    uint64_t control_in;
    uint32_t direct;
    int snan_status;
    uint64_t invalid_raised;
    int snan256_status;
    uint64_t invalid256_raised;
    uint32_t tiny, sub, round, tie;
    int nonfinite, range, range256;
} probe_out;

static void run_probes(const ampk_tier *t, probe_out *o) {
    float a[2], b[2], x[32], x256[256];
    uint8_t blk[AMPK_A8_32_BYTES], blk256[AMPK_A8_256_BYTES];
    uint64_t status_in, c_before, s_before, c_after, s_after;
    ampk_fenv_read(&o->control_in, &status_in);
    /* First probe: signaling NaN in A8_32 and A8_256 must fail without raising the invalid flag. */
    for (int i = 0; i < 32; i++) x[i] = 1.0f;
    x[5] = ampk_bits_f32(v_snan_bits);
    ampk_fenv_read(&c_before, &s_before);
    o->snan_status = t->quant_a8_32(x, 32, blk);
    ampk_fenv_read(&c_after, &s_after);
    o->invalid_raised = (HX_INVALID_BITS(c_after, s_after) & ~HX_INVALID_BITS(c_before, s_before)) != 0;
    for (int i = 0; i < 256; i++) x256[i] = 1.0f;
    x256[173] = ampk_bits_f32(v_snan_bits);
    ampk_fenv_read(&c_before, &s_before);
    o->snan256_status = t->quant_a8_256(x256, 256, blk256);
    ampk_fenv_read(&c_after, &s_after);
    o->invalid256_raised = (HX_INVALID_BITS(c_after, s_after) & ~HX_INVALID_BITS(c_before, s_before)) != 0;
    x256[173] = v_big;
    o->range256 = t->quant_a8_256(x256, 256, blk256);
    a[0] = v_tiny[0];
    b[0] = v_tiny[1];
    o->tiny = ampk_f32_bits(t->dot_f32(a, b, 1));
    a[0] = v_sub[0];
    b[0] = v_sub[1];
    o->sub = ampk_f32_bits(t->dot_f32(a, b, 1));
    a[0] = v_round[0];
    a[1] = v_round[1];
    b[0] = v_round[2];
    b[1] = v_round[3];
    o->round = ampk_f32_bits(t->dot_f32(a, b, 2));
    a[0] = v_tie[0];
    a[1] = v_tie[1];
    b[0] = v_tie[2];
    b[1] = v_tie[3];
    o->tie = ampk_f32_bits(t->dot_f32(a, b, 2));
    for (int i = 0; i < 32; i++) x[i] = (float)i;
    x[7] = v_nan;
    o->nonfinite = t->quant_a8_32(x, 32, blk);
    x[7] = v_big;
    o->range = t->quant_a8_32(x, 32, blk);
}

static int expect(const char *label, const char *what, uint64_t got, uint64_t want) {
    if (got == want) return 0;
    hx_puts(2, "[FAIL] fenv ");
    hx_puts(2, label);
    hx_puts(2, ": ");
    hx_puts(2, what);
    hx_puts(2, " got ");
    hx_put_hex32(2, (uint32_t)got);
    hx_puts(2, " want ");
    hx_put_hex32(2, (uint32_t)want);
    hx_puts(2, "\n");
    return 1;
}

/* The work the bracket runs: the probes, plus a multiply written right here (operands from volatile storage),
 * which must also see the contract environment because it runs inside ampk_fenv_call. */
typedef struct {
    const ampk_tier *t;
    probe_out *o;
} probe_ctx;

static int probe_cb(void *ctx) {
    probe_ctx *pc = ctx;
    run_probes(pc->t, pc->o);
    float a = v_sub[0], b = v_sub[1];
    pc->o->direct = ampk_f32_bits(a * b);
    return 0;
}

/* One caller environment: set it, read back what the hardware kept, run the bracket, compare. */
static int run_case(const ampk_tier *t, const env_case *c) {
    uint64_t c0, s0, c2, s2;
    probe_out o;
    probe_ctx pc = {t, &o};
    raw_set(c->control, c->status);
    ampk_fenv_read(&c0, &s0);
    ampk_fenv_call(probe_cb, &pc);
    ampk_fenv_read(&c2, &s2);
    raw_set(CONTRACT_CONTROL, 0); /* sane state before any reporting */
    int bad = 0;
    bad += expect(c->label, "control inside", o.control_in, CONTRACT_CONTROL);
    bad += expect(c->label, "signaling NaN status", (uint64_t)o.snan_status, AMPK_ERR_NONFINITE);
    bad += expect(c->label, "invalid flag raised by a signaling NaN input", o.invalid_raised, 0);
    bad += expect(c->label, "A8_256 signaling NaN status", (uint64_t)o.snan256_status, AMPK_ERR_NONFINITE);
    bad += expect(c->label, "A8_256 invalid flag raised by a signaling NaN input", o.invalid256_raised, 0);
    bad += expect(c->label, "A8_256 scale overflow status", (uint64_t)o.range256, AMPK_ERR_RANGE);
    bad += expect(c->label, "2^-126 * 0.5 (no flush)", o.tiny, 0x00400000u);
    bad += expect(c->label, "2^-127 * 2 (no denormals-are-zero)", o.sub, 0x00800000u);
    bad += expect(c->label, "2^-127 * 2 written in the bracketed work", o.direct, 0x00800000u);
    bad += expect(c->label, "1 + 1.5 * 2^-24 (nearest even)", o.round, 0x3F800001u);
    bad += expect(c->label, "1 + 2^-24, an exact tie (to even, not up)", o.tie, 0x3F800000u);
    bad += expect(c->label, "NaN input status", (uint64_t)o.nonfinite, AMPK_ERR_NONFINITE);
    bad += expect(c->label, "scale overflow status", (uint64_t)o.range, AMPK_ERR_RANGE);
    bad += expect(c->label, "control after", c2, c0);
    bad += expect(c->label, "status after", s2, s0);
    return bad;
}

int hx_main(int argc, char **argv) {
    const ampk_tier *t = ampk_find_tier(argc > 1 ? argv[1] : "scalar");
    if (t == 0) {
        hx_puts(2, "[FAIL] fenv: unknown or unavailable tier\n");
        return 2;
    }
    uint32_t nan_bits = 0x7FC00000u;
    v_nan = ampk_bits_f32(nan_bits);
    int bad = 0;
    for (size_t i = 0; i < sizeof k_cases / sizeof k_cases[0]; i++) bad += run_case(t, &k_cases[i]);
    if (bad != 0) return 1;
    hx_puts(1, "[PASS] fenv: every caller environment restored exactly, contract results inside (tier ");
    hx_puts(1, t->name);
    hx_puts(1, ")\n");
    return 0;
}
