/* Bit-exact kernel harness for tests/ml_mobile/test_kernels_bitexact.aln. Reads the compact binary
 * KHV1 vector file produced by tests/ml_mobile/kernels_pack.aln (encoding lib/ml_mobile/ref_numerics.aln
 * expectations), runs every record through the selected tier, and fails on any mismatch, malformed
 * record, or record-count divergence. Uses no libc so the same file builds hosted (x86-64/AArch64),
 * freestanding AArch64 (AMPK_NOLIBC), and freestanding WebAssembly (harness_wasm.c).
 * With --hostile the caller environment is flush-to-zero, round toward zero, and sticky flags
 * (fenv_hostile.h): every record must still match and caller control/status registers must restore
 * exactly. Where available (native + AArch64), inputs sit at the end of guard-paged buffers so any
 * past-the-end read faults.
 * Usage: kernels_harness VECTOR_FILE [TIER [--hostile]] */
#include "fenv_hostile.h"
#include "harness_io.h"

#include "ampk_fenv.h"
#include "ampk_kernels.h"
#include "ampk_math.h"

/* Upper bounds of one record, so every buffer is static (no allocator in freestanding builds). */
#define MAX_FLOATS (1u << 16)
#define MAX_BLOCKS (MAX_FLOATS / 32u)
#define MAX_KBLOCKS (MAX_FLOATS / 256u)
#define MAX_L2_M 16u
#define MAX_L2_NB 32u
#define GUARD_BYTES 64u
#define GUARD_FILL 0xA5u

/* KHV1 binary record tags pinned to tests/ml_mobile/kernels_pack.aln. */
enum khv_tag {
    KHV_H2F = 1, KHV_F2H = 2, KHV_QA8 = 3, KHV_QA256 = 4,
    KHV_DQ8 = 5, KHV_DQ4 = 6, KHV_DQ4K = 7, KHV_DQ6K = 8,
    KHV_DL18 = 9, KHV_DL14 = 10, KHV_DL28 = 11, KHV_DL24 = 12,
    KHV_DF32 = 13, KHV_DF16 = 14, KHV_SF32 = 15, KHV_SSQ = 16,
    KHV_SSQD = 17, KHV_ARSC = 18, KHV_ROPE = 19, KHV_SILU = 20,
    KHV_F2H4 = 21, KHV_MAX = 22, KHV_MIN = 23, KHV_RELU = 24
};

static float g_x_static[MAX_FLOATS];
static float g_y_static[MAX_FLOATS];
static float g_aux0[256];
static float g_aux1[256];
static float g_out_f[2080];
static uint8_t g_w_static[MAX_BLOCKS * AMPK_Q8_0_BYTES];
static uint8_t g_a_static[MAX_BLOCKS * AMPK_A8_32_BYTES];
static uint8_t g_wq3[MAX_KBLOCKS * AMPK_Q6_K_Q_BYTES];
static uint8_t g_wh3[MAX_KBLOCKS * AMPK_Q6_K_HDR_BYTES];
static uint8_t g_ws2[MAX_L2_NB * 16u];
static uint8_t g_got[MAX_BLOCKS * AMPK_A8_32_BYTES + GUARD_BYTES];
static uint8_t g_want[MAX_BLOCKS * AMPK_A8_32_BYTES];

static float *g_xb = g_x_static, *g_yb = g_y_static;
static uint8_t *g_wb = g_w_static, *g_ab = g_a_static;
static float *g_x, *g_y;
static uint8_t *g_w, *g_a;
static long n_fail = 0;

/* Switch to guarded input buffers; returns 0 when the platform cannot provide them (Wasm32). */
static int use_guarded_inputs(void) {
    float *x = hx_guarded(sizeof g_x_static), *y = hx_guarded(sizeof g_y_static);
    uint8_t *w = hx_guarded(sizeof g_w_static), *a = hx_guarded(sizeof g_a_static);
    if (x == 0 || y == 0 || w == 0 || a == 0) return 0;
    g_xb = x;
    g_yb = y;
    g_wb = w;
    g_ab = a;
    return 1;
}

typedef struct {
    const uint8_t *buf;
    size_t pos;
    size_t len;
} bin_cur;

/* Read little-endian u16 from binary cursor c with overflow-safe bounds check. */
static int rd_u16(bin_cur *c, uint16_t *out) {
    if (c->len - c->pos < 2u) return 0;
    const uint8_t *p = c->buf + c->pos;
    *out = (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8));
    c->pos += 2u;
    return 1;
}

/* Read little-endian u32 from binary cursor c with overflow-safe bounds check. */
static int rd_u32(bin_cur *c, uint32_t *out) {
    if (c->len - c->pos < 4u) return 0;
    const uint8_t *p = c->buf + c->pos;
    *out = (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
    c->pos += 4u;
    return 1;
}

/* Copy exact n raw bytes from binary cursor c into out. */
static int rd_bytes(bin_cur *c, uint8_t *out, size_t n) {
    if (c->len - c->pos < n) return 0;
    if (n > 0u) AMPK_MEMCPY(out, c->buf + c->pos, n);
    c->pos += n;
    return 1;
}

/* Read n little-endian IEEE-754 binary32 floats from binary cursor c into out. */
static int rd_f32s(bin_cur *c, float *out, size_t n) {
    if (n > MAX_FLOATS || c->len - c->pos < n * 4u) return 0;
    for (size_t i = 0; i < n; i++) {
        uint32_t u = 0;
        (void)rd_u32(c, &u);
        out[i] = ampk_bits_f32(u);
    }
    return 1;
}

/* Read n little-endian u32 words from binary cursor c into out. */
static int rd_u32s(bin_cur *c, uint32_t *out, size_t n) {
    if (n > MAX_FLOATS || c->len - c->pos < n * 4u) return 0;
    for (size_t i = 0; i < n; i++) (void)rd_u32(c, &out[i]);
    return 1;
}

/* Return index of first differing byte, or n when equal. */
static size_t first_difference(const uint8_t *a, const uint8_t *b, size_t n) {
    for (size_t i = 0; i < n; i++) {
        if (a[i] != b[i]) return i;
    }
    return n;
}

/* Report one 32-bit mismatch (capped at first 10 diagnostics). */
static void report(const char *kind, long idx, uint32_t got, uint32_t want) {
    n_fail++;
    if (n_fail <= 10) {
        hx_puts(2, "[FAIL] ");
        hx_puts(2, kind);
        hx_puts(2, " record ");
        hx_put_dec(2, (uint64_t)idx);
        hx_puts(2, ": got ");
        hx_put_hex32(2, got);
        hx_puts(2, " want ");
        hx_put_hex32(2, want);
        hx_puts(2, "\n");
    }
}

/* Report one differing packed output byte with its offset (capped at first 10 diagnostics). */
static void report_byte(const char *kind, long idx, size_t off, uint8_t got, uint8_t want) {
    n_fail++;
    if (n_fail <= 10) {
        hx_puts(2, "[FAIL] ");
        hx_puts(2, kind);
        hx_puts(2, " record ");
        hx_put_dec(2, (uint64_t)idx);
        hx_puts(2, ": first differing byte at offset ");
        hx_put_dec(2, (uint64_t)off);
        hx_puts(2, ": got ");
        hx_put_hex32(2, got);
        hx_puts(2, " want ");
        hx_put_hex32(2, want);
        hx_puts(2, "\n");
    }
}

/* Fill GUARD_BYTES trailing sentinel bytes past a packed output buffer. */
static void guard_b_fill(uint8_t *p, size_t n) {
    for (size_t i = 0; i < GUARD_BYTES; i++) p[n + i] = GUARD_FILL;
}
/* Check that all GUARD_BYTES trailing sentinel bytes remain untouched. */
static void guard_b_check(const uint8_t *p, size_t n, const char *tag, long idx) {
    for (size_t i = 0; i < GUARD_BYTES; i++) {
        if (p[n + i] != GUARD_FILL) { report(tag, idx, (uint32_t)i, GUARD_FILL); break; }
    }
}
/* Fill 16 trailing sentinel floats (64 bytes) past a float output buffer. */
static void guard_f_fill(float *p, size_t n) {
    for (size_t i = 0; i < 16u; i++) p[n + i] = ampk_bits_f32(0xA5A5A5A5u);
}
/* Check that all 16 trailing sentinel floats remain untouched. */
static void guard_f_check(const float *p, size_t n, const char *tag, long idx) {
    for (size_t i = 0; i < 16u; i++) {
        if (ampk_f32_bits(p[n + i]) != 0xA5A5A5A5u) { report(tag, idx, (uint32_t)i, 0xA5A5A5A5u); break; }
    }
}

/* Run QA8 (q256=0) or QA256 (q256=1) quantization record with trailing guard canary. */
static int run_qa(bin_cur *c, const ampk_tier *tier, long idx, size_t k, int q256) {
    size_t blk = q256 ? 256u : 32u, bsz = q256 ? AMPK_A8_256_BYTES : AMPK_A8_32_BYTES;
    const char *tag = q256 ? "QA256" : "QA8";
    uint32_t want_status = 0;
    if (k == 0u || (k % blk) != 0u || k > MAX_FLOATS) return 0;
    size_t nbytes = (k / blk) * bsz;
    if (nbytes + GUARD_BYTES > sizeof g_got) return 0;
    g_x = g_xb + (MAX_FLOATS - k);
    if (!rd_f32s(c, g_x, k) || !rd_u32(c, &want_status)) return 0;
    if (want_status == AMPK_OK && !rd_bytes(c, g_want, nbytes)) return 0;
    guard_b_fill(g_got, nbytes);
    int rc = q256 ? tier->quant_a8_256(g_x, k, g_got) : tier->quant_a8_32(g_x, k, g_got);
    guard_b_check(g_got, nbytes, q256 ? "QA256 wrote past output" : "QA8 wrote past output", idx);
    if ((uint32_t)rc != want_status) {
        report(q256 ? "QA256 status" : "QA8 status", idx, (uint32_t)rc, want_status);
    } else if (rc == AMPK_OK) {
        size_t i = first_difference(g_got, g_want, nbytes);
        if (i < nbytes) report_byte(tag, idx, i, g_got[i], g_want[i]);
    }
    return 1;
}

/* Run DQ8/DQ4/DQ4K/DQ6K dot product (and split Layout-3 check for K-quants). */
static int run_dot_qa(bin_cur *c, const ampk_tier *tier, long idx, size_t nb, int tag) {
    int is_k = (tag == KHV_DQ4K || tag == KHV_DQ6K);
    size_t max_nb = is_k ? MAX_KBLOCKS : MAX_BLOCKS;
    size_t wbsz = (tag == KHV_DQ8) ? AMPK_Q8_0_BYTES : (tag == KHV_DQ4) ? AMPK_Q4_0_BYTES
                : (tag == KHV_DQ4K) ? AMPK_Q4_K_BYTES : AMPK_Q6_K_BYTES;
    size_t absz = is_k ? AMPK_A8_256_BYTES : AMPK_A8_32_BYTES;
    if (nb == 0u || nb > max_nb) return 0;
    size_t wb = nb * wbsz, ab = nb * absz;
    if (wb > sizeof g_w_static || ab > sizeof g_a_static) return 0;
    g_w = g_wb + (sizeof g_w_static - wb);
    g_a = g_ab + (sizeof g_a_static - ab);
    uint32_t want = 0;
    if (!rd_bytes(c, g_w, wb) || !rd_bytes(c, g_a, ab) || !rd_u32(c, &want)) return 0;
    float r = (tag == KHV_DQ8) ? tier->dot_q8_0(g_w, g_a, nb)
            : (tag == KHV_DQ4) ? tier->dot_q4_0(g_w, g_a, nb)
            : (tag == KHV_DQ4K) ? tier->dot_q4_k(g_w, g_a, nb) : tier->dot_q6_k(g_w, g_a, nb);
    const char *nm = (tag == KHV_DQ8) ? "DQ8" : (tag == KHV_DQ4) ? "DQ4" : (tag == KHV_DQ4K) ? "DQ4K" : "DQ6K";
    if (ampk_f32_bits(r) != want) report(nm, idx, ampk_f32_bits(r), want);
    if (is_k) {
        int q6 = (tag == KHV_DQ6K);
        for (size_t s = 0; s < nb; s++) {
            if (q6) {
                AMPK_MEMCPY(g_wq3 + s * AMPK_Q6_K_Q_BYTES, g_w + s * AMPK_Q6_K_BYTES, AMPK_Q6_K_Q_BYTES);
                AMPK_MEMCPY(g_wh3 + s * AMPK_Q6_K_HDR_BYTES, g_w + s * AMPK_Q6_K_BYTES + AMPK_Q6_K_Q_BYTES, AMPK_Q6_K_HDR_BYTES);
            } else {
                AMPK_MEMCPY(g_wh3 + s * AMPK_Q4_K_HDR_BYTES, g_w + s * AMPK_Q4_K_BYTES, AMPK_Q4_K_HDR_BYTES);
                AMPK_MEMCPY(g_wq3 + s * AMPK_Q4_K_Q_BYTES, g_w + s * AMPK_Q4_K_BYTES + AMPK_Q4_K_HDR_BYTES, AMPK_Q4_K_Q_BYTES);
            }
        }
        float r3 = q6 ? tier->dot_q6_k_l3(g_wq3, g_wh3, g_a, nb) : tier->dot_q4_k_l3(g_wq3, g_wh3, g_a, nb);
        if (ampk_f32_bits(r3) != want) report(q6 ? "DQ6K_L3" : "DQ4K_L3", idx, ampk_f32_bits(r3), want);
    }
    return 1;
}

/* Run DL18/DL14 (Layout 1, m=0) or DL28/DL24 (Layout 2, 1 <= m <= MAX_L2_M). */
static int run_dot_l12(bin_cur *c, const ampk_tier *tier, long idx, size_t m, size_t nb, int q4, int is_l2) {
    if (nb == 0u || nb > MAX_L2_NB || (is_l2 ? (m == 0u || m > MAX_L2_M) : (m != 0u))) return 0;
    size_t qbytes = nb * (is_l2 ? (q4 ? 128u : 256u) : (q4 ? 64u : 128u));
    size_t sbytes = nb * (is_l2 ? 16u : 8u);
    size_t abytes = nb * AMPK_A8_32_BYTES;
    size_t ntok = is_l2 ? m : 1u, nout = is_l2 ? (m * 8u) : 4u;
    if (qbytes > sizeof g_w_static || sbytes > sizeof g_ws2 || ntok * abytes > sizeof g_a_static) return 0;
    g_w = g_wb + (sizeof g_w_static - qbytes);
    g_a = g_ab + (sizeof g_a_static - ntok * abytes);
    uint32_t want[MAX_L2_M * 8u];
    float out[MAX_L2_M * 8u];
    if (!rd_bytes(c, g_w, qbytes) || !rd_bytes(c, g_ws2, sbytes) ||
        !rd_bytes(c, g_a, ntok * abytes) || !rd_u32s(c, want, nout)) return 0;
    if (is_l2) {
        const uint8_t *ap[MAX_L2_M];
        for (size_t t = 0; t < m; t++) ap[t] = g_a + t * abytes;
        if (q4) tier->dot_q4_0_l2(g_w, g_ws2, ap, m, nb, out);
        else tier->dot_q8_0_l2(g_w, g_ws2, ap, m, nb, out);
    } else {
        if (q4) tier->dot_q4_0_l1(g_w, g_ws2, g_a, nb, out);
        else tier->dot_q8_0_l1(g_w, g_ws2, g_a, nb, out);
    }
    const char *nm = is_l2 ? (q4 ? "DL24" : "DL28") : (q4 ? "DL14" : "DL18");
    for (size_t i = 0; i < nout; i++) {
        if (ampk_f32_bits(out[i]) != want[i]) { report(nm, idx, ampk_f32_bits(out[i]), want[i]); break; }
    }
    return 1;
}

/* Run ROPE (out-of-place + in-place aliasing) with trailing float guard canaries. */
static int run_rope(bin_cur *c, long idx, size_t mode, size_t hd) {
    if ((mode != 1u && mode != 2u) || (hd & 1u) != 0u || hd == 0u || hd > 512u) return 0;
    size_t half = hd / 2u;
    g_x = g_xb + (MAX_FLOATS - hd);
    if (!rd_f32s(c, g_x, hd) || !rd_f32s(c, g_aux0, half) || !rd_f32s(c, g_aux1, half) ||
        c->len - c->pos < hd * 4u) return 0;
    guard_f_fill(g_out_f, hd);
    ampk_rope_head_f32(g_x, g_out_f, g_aux0, g_aux1, (uint32_t)hd, (uint32_t)mode);
    guard_f_check(g_out_f, hd, "ROPE wrote past output", idx);
    float *inpl = g_out_f + 1040u;
    AMPK_MEMCPY(inpl, g_x, hd * sizeof(float));
    guard_f_fill(inpl, hd);
    ampk_rope_head_f32(inpl, inpl, g_aux0, g_aux1, (uint32_t)hd, (uint32_t)mode);
    guard_f_check(inpl, hd, "ROPE_INPL wrote past output", idx);
    int failed = 0;
    for (size_t i = 0; i < hd; i++) {
        uint32_t want = 0;
        if (!rd_u32(c, &want)) return 0;
        if (!failed && ampk_f32_bits(g_out_f[i]) != want) {
            report("ROPE", idx, ampk_f32_bits(g_out_f[i]), want);
            failed = 1;
        }
        if (!failed && ampk_f32_bits(inpl[i]) != want) {
            report("ROPE_INPL", idx, ampk_f32_bits(inpl[i]), want);
            failed = 1;
        }
    }
    return 1;
}

/* Run SILU/SWIGLU (out-of-place, dst==gate, dst==up, plus AArch64/Wasm32 4-wide exp/SiLU checks). */
static int run_silu(bin_cur *c, long idx, size_t has_up, size_t n) {
    uint32_t want_status = 0;
    if (n > 1024u || has_up > 1u) return 0;
    g_x = g_xb + (MAX_FLOATS - n);
    g_y = g_yb + (MAX_FLOATS - n);
    if (!rd_f32s(c, g_x, n) || (has_up && !rd_f32s(c, g_y, n)) || !rd_u32(c, &want_status)) return 0;
    if (want_status == AMPK_OK && c->len - c->pos < n * 4u) return 0;
    guard_f_fill(g_out_f, n);
    int rc = ampk_silu_swiglu_row_f32(g_x, has_up ? g_y : NULL, g_out_f, (uint32_t)n);
    guard_f_check(g_out_f, n, "SILU wrote past output", idx);
    if ((uint32_t)rc != want_status) report("SILU status", idx, (uint32_t)rc, want_status);
    float *inpl = g_out_f + 1040u;
    if (n > 0u) AMPK_MEMCPY(inpl, g_x, n * sizeof(float));
    guard_f_fill(inpl, n);
    int rc_in = ampk_silu_swiglu_row_f32(inpl, has_up ? g_y : NULL, inpl, (uint32_t)n);
    guard_f_check(inpl, n, "SILU_INPL wrote past output", idx);
    if ((uint32_t)rc_in != want_status) report("SILU_INPL status", idx, (uint32_t)rc_in, want_status);
    if (want_status != AMPK_OK) return 1;
    int failed = 0;
    for (size_t i = 0; i < n; i++) {
        uint32_t want = 0;
        if (!rd_u32(c, &want)) return 0;
        if (!failed && ampk_f32_bits(g_out_f[i]) != want) {
            report(has_up ? "SWIGLU" : "SILU", idx, ampk_f32_bits(g_out_f[i]), want);
            failed = 1;
        }
        if (!failed && ampk_f32_bits(inpl[i]) != want) {
            report(has_up ? "SWIGLU_INPL" : "SILU_INPL", idx, ampk_f32_bits(inpl[i]), want);
            failed = 1;
        }
    }
    if (has_up && !failed && n > 0u) {
        AMPK_MEMCPY(inpl, g_y, n * sizeof(float));
        guard_f_fill(inpl, n);
        int rc_up = ampk_silu_swiglu_row_f32(g_x, inpl, inpl, (uint32_t)n);
        guard_f_check(inpl, n, "SWIGLU_INPL_UP wrote past output", idx);
        if (rc_up != AMPK_OK) report("SWIGLU_INPL_UP status", idx, (uint32_t)rc_up, AMPK_OK);
        for (size_t i = 0; i < n && !failed; i++) {
            if (ampk_f32_bits(inpl[i]) != ampk_f32_bits(g_out_f[i])) {
                report("SWIGLU_INPL_UP", idx, ampk_f32_bits(inpl[i]), ampk_f32_bits(g_out_f[i]));
                failed = 1;
            }
        }
    }
#if defined(__aarch64__) || defined(__wasm_simd128__)
    if (!has_up && !failed) {
        for (size_t j = 0; j + 4u <= n && !failed; j += 4u) {
            float ev[4], sv[4];
#if defined(__aarch64__)
            vst1q_f32(ev, ampk_exp_f32x4(vld1q_f32(g_x + j)));
            vst1q_f32(sv, ampk_silu_f32x4(vld1q_f32(g_x + j)));
#else
            wasm_v128_store(ev, ampk_exp_f32x4(wasm_v128_load(g_x + j)));
            wasm_v128_store(sv, ampk_silu_f32x4(wasm_v128_load(g_x + j)));
#endif
            for (size_t k = 0; k < 4u; k++) {
                uint32_t we = ampk_f32_bits(ampk_exp_f32(g_x[j + k])), ws = ampk_f32_bits(ampk_silu_f32(g_x[j + k]));
                if (ampk_f32_bits(ev[k]) != we) { report("EXP4", idx, ampk_f32_bits(ev[k]), we); failed = 1; break; }
                if (ampk_f32_bits(sv[k]) != ws) { report("SILU4", idx, ampk_f32_bits(sv[k]), ws); failed = 1; break; }
            }
        }
    }
#endif
    return 1;
}

/* Run F2H4 store at alignment offset 0..3 with trailing guard canary. */
static int run_f2h4(bin_cur *c, long idx, size_t off, size_t n) {
    uint32_t want_status = 0;
    if (n > MAX_FLOATS || off > 3u) return 0;
    size_t nbytes = 2u * n;
    if (nbytes + off + GUARD_BYTES > sizeof g_got) return 0;
    g_x = g_xb + (MAX_FLOATS - n);
    if (!rd_f32s(c, g_x, n) || !rd_u32(c, &want_status)) return 0;
    if (want_status == AMPK_OK && nbytes > 0u && !rd_bytes(c, g_want, nbytes)) return 0;
    uint8_t *dst = g_got + off;
    guard_b_fill(dst, nbytes);
    int rc = ampk_store_f16_row(g_x, dst, (uint32_t)n);
    guard_b_check(dst, nbytes, "F2H4 wrote past output", idx);
    if ((uint32_t)rc != want_status) {
        report("F2H4 status", idx, (uint32_t)rc, want_status);
    } else if (rc == AMPK_OK && nbytes > 0u) {
        size_t i = first_difference(dst, g_want, nbytes);
        if (i < nbytes) report("F2H4 byte", idx, dst[i], g_want[i]);
    }
    return 1;
}

/* Decode, validate the 8-byte header of, and dispatch one KHV1 binary record. */
static int run_record(bin_cur *c, const ampk_tier *tier, long idx) {
    if (c->len - c->pos < 8u) return 0;
    uint8_t tag = c->buf[c->pos], aux = c->buf[c->pos + 1];
    c->pos += 2u;
    uint16_t rsv = 0;
    uint32_t n32 = 0;
    if (!rd_u16(c, &rsv) || !rd_u32(c, &n32) || rsv != 0u) return 0;
    size_t n = (size_t)n32;
    uint32_t a = 0, b = 0, want = 0;
    switch (tag) {
    case KHV_H2F: {
        if (aux != 0u || n != 0u || !rd_u32(c, &a) || !rd_u32(c, &want) || a > 0xFFFFu) return 0;
        uint32_t got = ampk_f32_bits(ampk_f16_to_f32((uint16_t)a));
        if (got != want) report("H2F", idx, got, want);
        return 1;
    }
    case KHV_F2H: {
        if (aux != 0u || n != 0u || !rd_u32(c, &a) || !rd_u32(c, &want) || want > 0xFFFFu) return 0;
        uint32_t got = ampk_f32_to_f16(ampk_bits_f32(a));
        if (got != want) report("F2H", idx, got, want);
        return 1;
    }
    case KHV_QA8: return aux == 0u && run_qa(c, tier, idx, n, 0);
    case KHV_QA256: return aux == 0u && run_qa(c, tier, idx, n, 1);
    case KHV_DQ8: case KHV_DQ4: case KHV_DQ4K: case KHV_DQ6K:
        return aux == 0u && run_dot_qa(c, tier, idx, n, tag);
    case KHV_DL18: case KHV_DL14: return run_dot_l12(c, tier, idx, aux, n, tag == KHV_DL14, 0);
    case KHV_DL28: case KHV_DL24: return run_dot_l12(c, tier, idx, aux, n, tag == KHV_DL24, 1);
    case KHV_DF32: {
        if (aux != 0u || n == 0u || n > MAX_FLOATS) return 0;
        g_x = g_xb + (MAX_FLOATS - n);
        g_y = g_yb + (MAX_FLOATS - n);
        if (!rd_f32s(c, g_x, n) || !rd_f32s(c, g_y, n) || !rd_u32(c, &want)) return 0;
        uint32_t got = ampk_f32_bits(tier->dot_f32(g_x, g_y, n));
        if (got != want) report("DF32", idx, got, want);
        return 1;
    }
    case KHV_DF16: {
        if (aux > 3u || n > MAX_FLOATS || 2u * n + aux > sizeof g_w_static) return 0;
        g_w = g_wb + (sizeof g_w_static - 2u * n - aux);
        g_x = g_xb + (MAX_FLOATS - n);
        if (!rd_bytes(c, g_w, 2u * n) || !rd_f32s(c, g_x, n) || !rd_u32(c, &want)) return 0;
        uint32_t got = ampk_f32_bits(ampk_dot_f16_f32(g_w, g_x, n));
        if (got != want) report("DF16", idx, got, want);
        return 1;
    }
    case KHV_SF32: case KHV_SSQ: case KHV_SSQD: {
        if (aux != 0u || n > MAX_FLOATS) return 0;
        if (tag == KHV_SSQD && !rd_u32(c, &a)) return 0;
        g_x = g_xb + (MAX_FLOATS - n);
        if (!rd_f32s(c, g_x, n) || !rd_u32(c, &want)) return 0;
        float r = (tag == KHV_SF32) ? ampk_sum_f32(g_x, n)
                : (tag == KHV_SSQ) ? ampk_sum_sq_f32(g_x, n) : ampk_sum_sq_diff_f32(g_x, ampk_bits_f32(a), n);
        if (ampk_f32_bits(r) != want)
            report(tag == KHV_SF32 ? "SF32" : tag == KHV_SSQ ? "SSQ" : "SSQD", idx, ampk_f32_bits(r), want);
        return 1;
    }
    case KHV_ARSC: {
        if (aux != 0u || n > MAX_FLOATS || !rd_u32(c, &a) || !rd_u32(c, &b)) return 0;
        g_x = g_xb + (MAX_FLOATS - n);
        g_y = g_yb + (MAX_FLOATS - n);
        if (!rd_f32s(c, g_x, n) || !rd_f32s(c, g_y, n) || c->len - c->pos < n * 4u) return 0;
        ampk_attn_rescale_f32(g_x, g_y, ampk_bits_f32(a), ampk_bits_f32(b), (uint32_t)n);
        int failed = 0;
        for (size_t i = 0; i < n; i++) {
            if (!rd_u32(c, &want)) return 0;
            if (!failed && ampk_f32_bits(g_x[i]) != want) { report("ARSC", idx, ampk_f32_bits(g_x[i]), want); failed = 1; }
        }
        return 1;
    }
    case KHV_ROPE: return run_rope(c, idx, aux, n);
    case KHV_SILU: return run_silu(c, idx, aux, n);
    case KHV_F2H4: return run_f2h4(c, idx, aux, n);
    case KHV_MAX: case KHV_MIN: case KHV_RELU: {
        if (aux != 0u || n != 0u || !rd_u32(c, &a) || (tag != KHV_RELU && !rd_u32(c, &b)) || !rd_u32(c, &want)) return 0;
        float r = (tag == KHV_RELU) ? ampk_relu(ampk_bits_f32(a))
                : (tag == KHV_MAX) ? ampk_fmax(ampk_bits_f32(a), ampk_bits_f32(b))
                                   : ampk_fmin(ampk_bits_f32(a), ampk_bits_f32(b));
        if (ampk_f32_bits(r) != want)
            report(tag == KHV_RELU ? "RELU" : tag == KHV_MAX ? "MAX" : "MIN", idx, ampk_f32_bits(r), want);
        return 1;
    }
    default: return 0;
    }
}

typedef struct {
    bin_cur *c;
    const ampk_tier *tier;
    long n;
    int malformed;
} run_ctx;

/* Execute all KHV1 records inside ampk_fenv_call. */
static int run_records(void *ctx) {
    run_ctx *rc = ctx;
    if (rc->tier->quant_a8_32(g_x, 33, g_got) != AMPK_ERR_ARG) report("QA8 k = 33 status", 0, 0, AMPK_ERR_ARG);
    if (rc->tier->quant_a8_256(g_x, 257, g_got) != AMPK_ERR_ARG) report("QA256 k = 257 status", 0, 0, AMPK_ERR_ARG);
    while (rc->c->pos < rc->c->len) {
        rc->n++;
        if (!run_record(rc->c, rc->tier, rc->n)) { rc->malformed = 1; break; }
    }
    return 0;
}

/* Run a KHV1 binary vector file ("KHV1" + u32 count + records). Returns 0, 1 (mismatch), or 2 (format/setup). */
int harness_run(char *buf, size_t len, const char *tier_name, int hostile) {
    const ampk_tier *tier = ampk_find_tier(tier_name);
    n_fail = 0;
#if defined(__wasm__)
    (void)use_guarded_inputs();
#else
    if (!use_guarded_inputs()) {
        hx_puts(2, "[FAIL] guard pages for the vector inputs could not be set up\n");
        return 2;
    }
#endif
    g_x = g_xb;
    if (tier == 0) {
        hx_puts(2, "[FAIL] unknown or unavailable tier\n");
        return 2;
    }
    bin_cur c = {(const uint8_t *)buf, 0u, len};
    uint32_t want_count = 0;
    if (buf == 0 || len < 8u || c.buf[0] != 'K' || c.buf[1] != 'H' || c.buf[2] != 'V' || c.buf[3] != '1') {
        hx_puts(2, "[FAIL] vector file lacks a valid KHV1 header\n");
        return 2;
    }
    c.pos = 4u;
    if (!rd_u32(&c, &want_count) || want_count == 0u) {
        hx_puts(2, "[FAIL] vector file lacks a valid KHV1 header\n");
        return 2;
    }
    uint64_t c0 = 0, s0 = 0, c1 = 0, s1 = 0;
#if !defined(HX_NO_FENV)
    if (hostile) hx_fenv_set(HX_HOSTILE_CONTROL, HX_HOSTILE_STATUS);
#endif
    ampk_fenv_read(&c0, &s0);
    run_ctx rc = {&c, tier, 0, 0};
    ampk_fenv_call(run_records, &rc);
    ampk_fenv_read(&c1, &s1);
#if !defined(HX_NO_FENV)
    hx_fenv_set(HX_CONTRACT_CONTROL, 0);
#endif
    if (c1 != c0) report("caller control register after the bracket", 0, (uint32_t)c1, (uint32_t)c0);
    if (s1 != s0) report("caller status register after the bracket", 0, (uint32_t)s1, (uint32_t)s0);
    if (rc.malformed) {
        hx_puts(2, "[FAIL] malformed vector record ");
        hx_put_dec(2, (uint64_t)rc.n);
        hx_puts(2, "\n");
        return 2;
    }
    if ((size_t)rc.n != (size_t)want_count) {
        hx_puts(2, "[FAIL] record count ");
        hx_put_dec(2, (uint64_t)rc.n);
        hx_puts(2, " differs from the COUNT header\n");
        return 2;
    }
    if (n_fail != 0) {
        hx_puts(2, "[FAIL] ");
        hx_put_dec(2, (uint64_t)n_fail);
        hx_puts(2, " kernel records mismatched\n");
        return 1;
    }
    hx_puts(1, "[PASS] ");
    hx_put_dec(1, (uint64_t)rc.n);
    hx_puts(1, " kernel records bit-exact (tier ");
    hx_puts(1, tier->name);
    hx_puts(1, hostile ? ", hostile caller environment restored)\n" : ")\n");
    return 0;
}

/* Entry: VECTOR_FILE [TIER [--hostile]], tier defaulting to "scalar". */
int hx_main(int argc, char **argv) {
    int hostile = argc == 4 && hx_streq(argv[3], "--hostile");
    if (argc < 2 || argc > 4 || (argc == 4 && !hostile)) {
        hx_puts(2, "usage: kernels_harness VECTOR_FILE [TIER [--hostile]]\n");
        return 2;
    }
    char *buf = 0;
    long len = hx_read_file(argv[1], &buf);
    if (len < 0) {
        hx_puts(2, "[FAIL] cannot read the vector file\n");
        return 2;
    }
    return harness_run(buf, (size_t)len, argc >= 3 ? argv[2] : "scalar", hostile);
}
