/* tests/ml/fixtures/m12_opus_r16_fptrap_driver.c -- FE_INVALID | FE_OVERFLOW probes for the two kernel paths
 * that no public daemon verb can pin precisely (Opus R16, Neon review 702923da findings 3a and 3b).
 *
 * Built and run by tests/ml/m12_opt4_dq_and_fptrap_r16_test.aln under
 * `feenableexcept(FE_INVALID | FE_OVERFLOW)`, once per compiler and ISA tier. Each probe returns 0 only if the
 * kernel computes nothing on the lanes it then discards; before the fix each one died with SIGFPE.
 *
 *   adc_pad   IVF-PQ ADC over a list whose last T16 block holds one live vector: the 15 padding lanes carry
 *             code 0, and summing lut[m][0] = 1.96e38 over the M = 2 sub-quantizers overflowed.
 *   max_prod  TBE_QUANT_FWD's own overflow guard, `255.0f * scale`, evaluated in f32 on an extreme but finite
 *             row ([-3e38, 3e38] gives scale ~2.35e36), so the guard trapped before it could route the row to
 *             the double path.
 */
#define _GNU_SOURCE
#define main rt_daemon_main
#include "alien_ml_rt.c"
#undef main

#include <fenv.h>

int feenableexcept(int);

/* IVF-PQ ADC with one live lane out of sixteen. */
static int probe_adc_pad(void) {
    static float lut[2 * RT_ANN_PQ_KSUB];
    static uint8_t codes[2 * 16];
    float out[16];
    int m;
    for (m = 0; m < 2; ++m) {
        lut[m * RT_ANN_PQ_KSUB + 0] = 1.96e38f; /* code 0: the padding lanes' entry */
        lut[m * RT_ANN_PQ_KSUB + 1] = 0.0f;     /* code 1: the live lane's entry */
    }
    memset(codes, 0, sizeof(codes));
    codes[0 * 16 + 0] = 1;
    codes[1 * 16 + 0] = 1;
#if defined(__AVX512F__)
    {
        __m512 acc = _mm512_setzero_ps();
        __mmask16 k = rt_ann_blk_mask(1, 0);
        for (m = 0; m < 2; ++m) {
            __m512i idx = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(codes + m * 16)));
            acc = rt_ann_adc_step(acc, idx, lut + m * RT_ANN_PQ_KSUB, k);
        }
        _mm512_storeu_ps(out, acc);
    }
#else
    rt_ann_adc16(codes, lut, 2, 1, 0.0f, out);
#endif
    return out[0] == 0.0f ? 0 : 1;
}

/* TBE_QUANT_FWD over a row whose finite range forces the double-precision dequantize path. */
static int probe_max_prod(void) {
    enum { D = 17, ROWS = 1 };
    uint8_t q[D];
    float params[2 * ROWS];
    float dst[D];
    float scale = (float)(6.0e38 / 255.0);
    RtTbeQuantFwdCtx c;
    int64_t idx[1] = {0};
    int d;
    for (d = 0; d < D; ++d) q[d] = 128u;
    params[0] = scale;
    params[1] = -3.0e38f;
    memset(&c, 0, sizeof(c));
    c.q_data = q;
    c.q_params = params;
    c.psw = NULL;
    c.out = dst;
    c.B = 1;
    c.T = 1;
    c.D = D;
    c.q_stride = D;
    c.bits = 8;
    c.mode = 0;
    c.pf_dist = 0;
    rt_tbe_quant_fwd_one_bag(&c, idx, NULL, 0, 0, 1, -1, dst);
    return isfinite(dst[0]) ? 0 : 1;
}

int main(void) {
    int rc;
    feenableexcept(FE_INVALID | FE_OVERFLOW);
    rc = probe_adc_pad();
    if (rc != 0) {
        printf("FAIL adc_pad\n");
        return rc;
    }
    rc = probe_max_prod();
    if (rc != 0) {
        printf("FAIL max_prod\n");
        return rc;
    }
    printf("M12_OPUS_R16_FPTRAP_DRIVER_OK\n");
    return 0;
}
