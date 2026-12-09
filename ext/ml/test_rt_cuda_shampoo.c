/* Standalone test and benchmark, from the repository root:
 * cc -O2 -std=c11 -Wall -Wextra -Werror ext/ml/test_rt_cuda_shampoo.c -lm -ldl -o /tmp/test_rt_cuda_shampoo
 * --bench adds timings; --require-gpu fails on skipped CUDA tests.
 * --dump-ptx writes the embedded module for optional offline assembly. */
#include "rt_cuda_shampoo.h"

#include <float.h>
#include <stdio.h>
#include <time.h>

#define CHECK(test) do { if (!(test)) { \
    fprintf(stderr, "%s:%d: %s\n", __FILE__, __LINE__, #test); exit(EXIT_FAILURE); \
} } while (0)
#define OK(call) do { rt_shampoo_status_t code_ = (call); if (code_ != RT_SHAMPOO_OK) { \
    fprintf(stderr, "%s:%d: %s returned %d\n", __FILE__, __LINE__, #call, (int)code_); exit(EXIT_FAILURE); \
} } while (0)

static CUdeviceptr device_buffer(rt_cuda_shampoo_t *cu, const void *data, size_t bytes) {
    CUdeviceptr p = 0;
    CHECK(cu->cuMemAlloc_v2(&p, bytes) == CUDA_SUCCESS);
    if (data) CHECK(cu->cuMemcpyHtoD_v2(p, data, bytes) == CUDA_SUCCESS);
    return p;
}

static void download(rt_cuda_shampoo_t *cu, void *out, CUdeviceptr from, size_t bytes) {
    OK(rt_cuda_shampoo_sync(cu));
    CHECK(cu->cuMemcpyDtoH_v2(out, from, bytes) == CUDA_SUCCESS);
}

static void device_free(rt_cuda_shampoo_t *cu, CUdeviceptr p) {
    if (p) CHECK(cu->cuMemFree_v2(p) == CUDA_SUCCESS);
}

static void adam_reference(float *weight, float *avg, float *var, float *peak, float grad,
        const rt_adam_clippy_options_t *o) {
    float p = *weight, scale = o->lr * o->weight_decay;
    float g = grad * o->grad_scale;
    float b1 = o->beta1, b2 = o->beta2, gg = g * g;
    float u = b1 * *avg, v = b2 * *var;
    *avg = (float)fma(1.f - b1, g, u);
    *var = (float)fma(1.f - b2, gg, v);
    if (peak && *peak < *var) *peak = *var;
    float bc1 = (float)(1 - pow(b1, (double)o->step)), bc2 = (float)(1 - pow(b2, (double)o->step));
    float num = *avg / bc1, den = sqrtf((peak ? *peak : *var) / bc2) + o->eps;
    float delta = o->lr * (num / den), bound = (float)fma(o->gamma1, fabsf(p), o->gamma2);
    if (delta > bound) delta = bound;
    if (delta < -bound) delta = -bound;
    float decayed = (float)fma(-scale, p, p);
    *weight = decayed - delta;
}

static uint16_t bf16_reference(float f) {
    uint32_t u;
    memcpy(&u, &f, sizeof(u));
    uint32_t hi = u >> 16, lo = u & 65535;
    return (uint16_t)(hi + (lo > 32768 || (lo == 32768 && hi % 2)));
}

static void test_adam(rt_cuda_shampoo_t *cu) {
    enum { N = 513 };
    float w[N], m[N] = {0}, v[N] = {0}, peak[N] = {0}, grad[N];
    float rw[N], rm[N] = {0}, rv[N] = {0}, rp[N] = {0};
    uint16_t gb[N], shadow[N];
    for (unsigned i = 0; i < N; ++i) rw[i] = w[i] = ((int)(i % 15) - 7) * 0.125f;
    rt_adam_clippy_options_t o = {0.0625f, 0.75f, 0.875f, 1e-4f, 0.125f, 0.5f, 0.03125f, 0.00390625f, 1};
    CUdeviceptr dw = 0, dm = 0, dv = 0, dp = 0, dg = 0, ds = 0;
    if (cu) {
        dw = device_buffer(cu, w, sizeof(w)); dm = device_buffer(cu, m, sizeof(m));
        dv = device_buffer(cu, v, sizeof(v)); dp = device_buffer(cu, peak, sizeof(peak));
        dg = device_buffer(cu, NULL, sizeof(grad)); ds = device_buffer(cu, NULL, sizeof(shadow));
    }
    for (; o.step <= 5; ++o.step) {
        bool ams = o.step <= 4, mixed = o.step % 2 == 1;
        rt_shampoo_dtype_t dt = mixed ? RT_SHAMPOO_BF16 : RT_SHAMPOO_F32;
        const void *g = mixed ? (const void *)gb : grad;
        for (unsigned i = 0; i < N; ++i) {
            grad[i] = ((int)(i % 33) - 16) * (o.step == 1 ? 0.5f : 0.0078125f);
            gb[i] = bf16_reference(grad[i]);
            adam_reference(rw + i, rm + i, rv + i, ams ? rp + i : NULL, grad[i], &o);
        }
        if (cu) {
            CHECK(cu->cuMemcpyHtoD_v2(dg, g, mixed ? sizeof(gb) : sizeof(grad)) == CUDA_SUCCESS);
            OK(rt_cuda_adam_clippy_step(cu, dw, mixed ? ds : 0, dg, dm, dv, ams ? dp : 0, N, dt, &o));
            download(cu, w, dw, sizeof(w)); download(cu, m, dm, sizeof(m));
            download(cu, v, dv, sizeof(v)); download(cu, peak, dp, sizeof(peak));
            if (mixed) download(cu, shadow, ds, sizeof(shadow));
        } else {
            OK(rt_cpu_adam_clippy_step(w, mixed ? shadow : NULL, g, m, v, ams ? peak : NULL, N, dt, &o));
        }
        CHECK(memcmp(w, rw, sizeof(w)) == 0 && memcmp(m, rm, sizeof(m)) == 0 &&
              memcmp(v, rv, sizeof(v)) == 0 && memcmp(peak, rp, sizeof(peak)) == 0);
        if (mixed) for (unsigned i = 0; i < N; ++i) CHECK(shadow[i] == bf16_reference(rw[i]));
        if (o.step == 4) CHECK(peak[1] > v[1]);
    }
    if (cu) {
        device_free(cu, dw); device_free(cu, dm); device_free(cu, dv);
        device_free(cu, dp); device_free(cu, dg); device_free(cu, ds);
    } else {
        CHECK(rt_cpu_adam_clippy_step(w, NULL, grad, m, v, NULL, N, RT_SHAMPOO_F16, &o) == RT_SHAMPOO_INVALID);
        o.step = 0;
        CHECK(rt_cpu_adam_clippy_step(w, NULL, grad, m, v, NULL, N, RT_SHAMPOO_F32, &o) == RT_SHAMPOO_INVALID);
        /* Finite gradient overflow (Inf/Inf = NaN) and NaN gradients must propagate NaN, never fabricate +-limit. */
        float nw = 1.0f, ng = 1e38f, nm = 0.0f, nv = 0.0f, nvmax = 0.0f;
        uint16_t nsh = 0;
        rt_adam_clippy_options_t no = {0.1f, 0.9f, 0.999f, 1e-8f, 0.01f, 10.0f, 0.1f, 0.01f, 1};
        OK(rt_cpu_adam_clippy_step(&nw, &nsh, &ng, &nm, &nv, &nvmax, 1, RT_SHAMPOO_F32, &no));
        CHECK(isnan(nw) && nsh == 0x7fffu);
        nw = 1.0f; ng = NAN; nm = 0.0f; nv = 0.0f; nvmax = 0.5f; no.grad_scale = 1.0f;
        OK(rt_cpu_adam_clippy_step(&nw, &nsh, &ng, &nm, &nv, &nvmax, 1, RT_SHAMPOO_F32, &no));
        CHECK(isnan(nw) && isnan(nvmax) && nsh == 0x7fffu);
    }
}

static void adam_v3_reference(float *weights, float *avg, float *var, float *peak, const float *grad,
        uint32_t n, const rt_adam_clippy_v3_options_t *o) {
    const rt_adam_clippy_options_t *b = &o->base;
    bool cum_v = (b->beta2 == 1.0f);
    float bc1 = (float)(1.0 - pow((double)b->beta1, (double)b->step));
    float bc2 = cum_v ? 1.0f : (float)(1.0 - pow((double)b->beta2, (double)b->step));
    float c2 = cum_v ? 1.0f : (1.0f - b->beta2);
    float decay = b->lr * b->weight_decay;
    bool tw = (o->flags & RT_ADAM_CLIPPY_FLAG_TENSORWISE) != 0u;
    double max_ratio = 0.0;
    for (uint32_t i = 0; i < n; ++i) {
        float g = grad[i] * b->grad_scale;
        avg[i] = fmaf(1.0f - b->beta1, g, b->beta1 * avg[i]);
        var[i] = fmaf(c2, g * g, b->beta2 * var[i]);
        float vv = var[i];
        if (peak) vv = peak[i] = (isnan(peak[i]) || isnan(vv)) ? (peak[i] + vv) : fmaxf(peak[i], vv);
        if (tw) {
            double delta = (double)b->lr * (((double)avg[i] / (double)bc1) / (sqrt((double)vv / (double)bc2) + (double)b->eps));
            double a = fabs(delta), lim = (double)b->gamma1 * fabs((double)weights[i]) + (double)b->gamma2;
            double r = (lim == 0.0) ? ((a > 0.0) ? (double)INFINITY : a) : (a / lim);
            max_ratio = (isnan(max_ratio) || isnan(r)) ? (max_ratio + r) : fmax(max_ratio, r);
        } else {
            float bound = fmaf(b->gamma1, fabsf(weights[i]), b->gamma2);
            float delta = b->lr * ((avg[i] / bc1) / (sqrtf(vv / bc2) + b->eps));
            float clamped = (isnan(delta) || isnan(bound)) ? (delta + bound) : fmaxf(-bound, fminf(bound, delta));
            weights[i] = fmaf(-decay, weights[i], weights[i]) - clamped;
        }
    }
    if (tw) {
        double scale = (max_ratio > 1.0) ? (1.0 / max_ratio) : (isnan(max_ratio) ? max_ratio : 1.0);
        for (uint32_t i = 0; i < n; ++i) {
            float vv = peak ? peak[i] : var[i];
            double delta = (double)b->lr * (((double)avg[i] / (double)bc1) / (sqrt((double)vv / (double)bc2) + (double)b->eps));
            weights[i] = fmaf(-decay, weights[i], weights[i]) - (float)(delta * scale);
        }
    }
}

static void test_adam_v3(rt_cuda_shampoo_t *cu) {
    enum { N = 513 };
    float w[N], m[N] = {0}, v[N] = {0}, peak[N] = {0}, grad[N];
    float rw[N], rm[N] = {0}, rv[N] = {0}, rp[N] = {0};
    uint16_t gb[N], shadow[N];
    for (unsigned i = 0; i < N; ++i) rw[i] = w[i] = ((int)(i % 15) - 7) * 0.125f;
    rt_adam_clippy_v3_options_t o = {
        {0.0625f, 0.75f, 1.0f, 1e-4f, 0.125f, 0.5f, 0.03125f, 0.00390625f, 1},
        RT_ADAM_CLIPPY_FLAG_TENSORWISE, 0
    };
    CUdeviceptr dw = 0, dm = 0, dv = 0, dp = 0, dg = 0, ds = 0;
    if (cu) {
        dw = device_buffer(cu, w, sizeof(w)); dm = device_buffer(cu, m, sizeof(m));
        dv = device_buffer(cu, v, sizeof(v)); dp = device_buffer(cu, peak, sizeof(peak));
        dg = device_buffer(cu, NULL, sizeof(grad)); ds = device_buffer(cu, NULL, sizeof(shadow));
    }
    /* Steps 1..4: beta2=1.0 cumulative v (tensorwise clip, mixed BF16/F32, AMSGrad, unclipped high-gamma). */
    for (; o.base.step <= 4; ++o.base.step) {
        bool ams = o.base.step <= 2, mixed = (o.base.step % 2) == 1;
        o.base.gamma1 = (o.base.step == 4) ? 10.0f : 0.03125f;
        o.base.gamma2 = (o.base.step == 4) ? 10.0f : 0.00390625f;
        o.flags = (o.base.step == 3) ? RT_ADAM_CLIPPY_FLAG_NONE : RT_ADAM_CLIPPY_FLAG_TENSORWISE;
        rt_shampoo_dtype_t dt = mixed ? RT_SHAMPOO_BF16 : RT_SHAMPOO_F32;
        const void *g = mixed ? (const void *)gb : grad;
        for (unsigned i = 0; i < N; ++i) {
            grad[i] = ((int)(i % 33) - 16) * (o.base.step == 1 ? 0.5f : 0.015625f);
            gb[i] = bf16_reference(grad[i]);
        }
        float ref_g[N];
        for (unsigned i = 0; i < N; ++i) ref_g[i] = mixed ? rt_shampoo_read(gb, i, RT_SHAMPOO_BF16) : grad[i];
        adam_v3_reference(rw, rm, rv, ams ? rp : NULL, ref_g, N, &o);
        if (cu) {
            CHECK(cu->cuMemcpyHtoD_v2(dg, g, mixed ? sizeof(gb) : sizeof(grad)) == CUDA_SUCCESS);
            OK(rt_cuda_adam_clippy_v3_step(cu, dw, mixed ? ds : 0, dg, dm, dv, ams ? dp : 0, N, dt, &o));
            download(cu, w, dw, sizeof(w)); download(cu, m, dm, sizeof(m));
            download(cu, v, dv, sizeof(v)); download(cu, peak, dp, sizeof(peak));
            if (mixed) download(cu, shadow, ds, sizeof(shadow));
        } else {
            OK(rt_cpu_adam_clippy_v3_step(w, mixed ? shadow : NULL, g, m, v, ams ? peak : NULL, N, dt, &o));
        }
        CHECK(memcmp(w, rw, sizeof(w)) == 0 && memcmp(m, rm, sizeof(m)) == 0 &&
              memcmp(v, rv, sizeof(v)) == 0 && memcmp(peak, rp, sizeof(peak)) == 0);
        if (mixed) for (unsigned i = 0; i < N; ++i) CHECK(shadow[i] == bf16_reference(rw[i]));
        /* Cumulative v with beta2 == 1.0 must strictly accumulate g^2 (no decay). */
        if (o.base.step == 1) CHECK(v[1] == (ref_g[1] * o.base.grad_scale) * (ref_g[1] * o.base.grad_scale));
    }
    if (cu) {
        device_free(cu, dw); device_free(cu, dm); device_free(cu, dv);
        device_free(cu, dp); device_free(cu, dg); device_free(cu, ds);
        /* Grid-stride coverage: N = 262145 (> 256 * 1024) with unique max ratio at final index. */
        enum { NBig = 262145 };
        float *bw = calloc(NBig, sizeof(float)), *bg = calloc(NBig, sizeof(float));
        float *bm = calloc(NBig, sizeof(float)), *bv = calloc(NBig, sizeof(float));
        CHECK(bw && bg && bm && bv);
        bw[0] = 10.0f; bg[0] = 1.0f;
        bw[NBig - 1] = 0.0f; bg[NBig - 1] = 1.0f;
        rt_adam_clippy_v3_options_t bo = {
            {1.0f, 0.0f, 1.0f, 1e-6f, 0.0f, 1.0f, 0.1f, 0.05f, 1},
            RT_ADAM_CLIPPY_FLAG_TENSORWISE, 0
        };
        CUdeviceptr dbw = device_buffer(cu, bw, NBig * sizeof(float));
        CUdeviceptr dbg = device_buffer(cu, bg, NBig * sizeof(float));
        CUdeviceptr dbm = device_buffer(cu, bm, NBig * sizeof(float));
        CUdeviceptr dbv = device_buffer(cu, bv, NBig * sizeof(float));
        OK(rt_cuda_adam_clippy_v3_step(cu, dbw, 0, dbg, dbm, dbv, 0, NBig, RT_SHAMPOO_F32, &bo));
        download(cu, bw, dbw, NBig * sizeof(float));
        CHECK(fabsf((10.0f - bw[0]) - 0.05f) < 1e-5f && fabsf((0.0f - bw[NBig - 1]) - 0.05f) < 1e-5f);
        device_free(cu, dbw); device_free(cu, dbg); device_free(cu, dbm); device_free(cu, dbv);
        free(bw); free(bg); free(bm); free(bv);
        /* CUDA NaN propagation through FP64 warp/CTA max reduction (lane 0 NaN vs active/inactive finite lanes). */
        float nw[2] = {1.0f, 1.0f}, ng[2] = {NAN, 1.0f}, nm[2] = {0.0f, 0.0f}, nv[2] = {0.0f, 0.0f};
        rt_adam_clippy_v3_options_t no = {
            {1.0f, 0.0f, 1.0f, 1.0f, 0.0f, 1.0f, 0.0f, 1.0f, 1},
            RT_ADAM_CLIPPY_FLAG_TENSORWISE, 0
        };
        CUdeviceptr dnw = device_buffer(cu, nw, sizeof(nw)), dng = device_buffer(cu, ng, sizeof(ng));
        CUdeviceptr dnm = device_buffer(cu, nm, sizeof(nm)), dnv = device_buffer(cu, nv, sizeof(nv));
        OK(rt_cuda_adam_clippy_v3_step(cu, dnw, 0, dng, dnm, dnv, 0, 2, RT_SHAMPOO_F32, &no));
        download(cu, nw, dnw, sizeof(nw));
        CHECK(isnan(nw[0]) && isnan(nw[1]));
        device_free(cu, dnw); device_free(cu, dng); device_free(cu, dnm); device_free(cu, dnv);
    } else {
        /* Tensorwise proportional scaling invariant: worst ratio element hits bound, others scale equally. */
        float tw[2] = {10.0f, 0.0f}, tg[2] = {1.0f, 1.0f}, tm[2] = {0.0f, 0.0f}, tv[2] = {0.0f, 0.0f};
        rt_adam_clippy_v3_options_t to = {
            {1.0f, 0.0f, 1.0f, 1e-6f, 0.0f, 1.0f, 0.1f, 0.05f, 1},
            RT_ADAM_CLIPPY_FLAG_TENSORWISE, 0
        };
        /* Element 0: w=10, limit=1.05, u~=1.0 -> ratio~=0.952; Element 1: w=0, limit=0.05, u~=1.0 -> ratio~=20.
         * So tensorwise scale ~= 0.05 / u ~= 0.05, scaling BOTH elements' updates by ~0.05! */
        OK(rt_cpu_adam_clippy_v3_step(tw, NULL, tg, tm, tv, NULL, 2, RT_SHAMPOO_F32, &to));
        CHECK(fabsf((10.0f - tw[0]) - 0.05f) < 1e-5f && fabsf((0.0f - tw[1]) - 0.05f) < 1e-5f);
        /* Finite ratio overflow resistance: lr=FLT_MAX, limit=0.125 must clip to -0.125 (never 0 via f32 Inf). */
        float ow = 0.0f, og = 1.0f, om = 0.0f, ov = 0.0f;
        rt_adam_clippy_v3_options_t oo = {
            {FLT_MAX, 0.0f, 1.0f, 1.0f, 0.0f, 1.0f, 0.0f, 0.125f, 1},
            RT_ADAM_CLIPPY_FLAG_TENSORWISE, 0
        };
        OK(rt_cpu_adam_clippy_v3_step(&ow, NULL, &og, &om, &ov, NULL, 1, RT_SHAMPOO_F32, &oo));
        CHECK(fabsf(ow - (-0.125f)) < 1e-6f);
        /* FP32 unclipped-step overflow resistance: g=2^-80, lr=2^120, eps=2^-100 (step=2^140 > FLT_MAX) -> -0.125. */
        float sw = 0.0f, sg = ldexpf(1.0f, -80), sm = 0.0f, sv = 0.0f;
        rt_adam_clippy_v3_options_t so = {
            {ldexpf(1.0f, 120), 0.0f, 1.0f, ldexpf(1.0f, -100), 0.0f, 1.0f, 0.0f, 0.125f, 1},
            RT_ADAM_CLIPPY_FLAG_TENSORWISE, 0
        };
        OK(rt_cpu_adam_clippy_v3_step(&sw, NULL, &sg, &sm, &sv, NULL, 1, RT_SHAMPOO_F32, &so));
        CHECK(fabsf(sw - (-0.125f)) < 1e-6f);
        /* FP32 limit underflow resistance: gamma1 * |w0| = 2^-155 underflows f32 to 0, but FP64 limit keeps scale=1. */
        float uw[2] = {ldexpf(1.0f, -135), 1.0f}, ug[2] = {ldexpf(1.0f, -135), 1.0f};
        float um[2] = {0.0f, 0.0f}, uv[2] = {0.0f, 0.0f};
        rt_adam_clippy_v3_options_t uo = {
            {ldexpf(1.0f, -22), 0.0f, 1.0f, 1.0f, 0.0f, 1.0f, ldexpf(1.0f, -20), 0.0f, 1},
            RT_ADAM_CLIPPY_FLAG_TENSORWISE, 0
        };
        OK(rt_cpu_adam_clippy_v3_step(uw, NULL, ug, um, uv, NULL, 2, RT_SHAMPOO_F32, &uo));
        CHECK(uw[1] == (1.0f - ldexpf(1.0f, -23)));
        /* FP32 limit overflow resistance: 2.5 * 2^127 overflows f32 to +Inf, FP64 limit enforces ratio=3276.8 on hw[1]. */
        float hw[2] = {ldexpf(1.0f, 127), ldexpf(1.0f, 125)}, hg[2] = {ldexpf(1.0f, -80), 1.0f};
        float hm[2] = {0.0f, 0.0f}, hv[2] = {0.0f, 0.0f};
        rt_adam_clippy_v3_options_t ho = {
            {ldexpf(1.0f, 120), 0.0f, 1.0f, ldexpf(1.0f, -100), 0.0f, 1.0f, 2.5f, 0.0f, 1},
            RT_ADAM_CLIPPY_FLAG_TENSORWISE, 0
        };
        OK(rt_cpu_adam_clippy_v3_step(hw, NULL, hg, hm, hv, NULL, 2, RT_SHAMPOO_F32, &ho));
        CHECK(isfinite(hw[1]) && fabsf((ldexpf(1.0f, 125) - hw[1]) - (2.5f * ldexpf(1.0f, 107))) <= ldexpf(1.0f, 102));
        /* Large-N CPU check (N = 262145) with unique max ratio at final index. */
        enum { NBig = 262145 };
        float *bw = calloc(NBig, sizeof(float)), *bg = calloc(NBig, sizeof(float));
        float *bm = calloc(NBig, sizeof(float)), *bv = calloc(NBig, sizeof(float));
        CHECK(bw && bg && bm && bv);
        bw[0] = 10.0f; bg[0] = 1.0f;
        bw[NBig - 1] = 0.0f; bg[NBig - 1] = 1.0f;
        OK(rt_cpu_adam_clippy_v3_step(bw, NULL, bg, bm, bv, NULL, NBig, RT_SHAMPOO_F32, &to));
        CHECK(fabsf((10.0f - bw[0]) - 0.05f) < 1e-5f && fabsf((0.0f - bw[NBig - 1]) - 0.05f) < 1e-5f);
        free(bw); free(bg); free(bm); free(bv);
        /* Edge case: limit == 0 with u == 0 must NOT produce NaN (scale stays 1.0). */
        float zw[2] = {0.0f, 2.0f}, zg[2] = {0.0f, 0.5f}, zm[2] = {0.0f, 0.0f}, zv[2] = {0.0f, 0.0f};
        rt_adam_clippy_v3_options_t zo = {
            {0.1f, 0.0f, 1.0f, 1e-6f, 0.0f, 1.0f, 0.5f, 0.0f, 1},
            RT_ADAM_CLIPPY_FLAG_TENSORWISE, 0
        };
        OK(rt_cpu_adam_clippy_v3_step(zw, NULL, zg, zm, zv, NULL, 2, RT_SHAMPOO_F32, &zo));
        CHECK(zw[0] == 0.0f && isfinite(zw[1]) && zw[1] < 2.0f);
        /* Edge case: limit == 0 with non-zero finite u -> scale == 0 (decoupled weight decay only). */
        float z2w[2] = {0.0f, 2.0f}, z2g[2] = {1.0f, 1.0f}, z2m[2] = {0.0f, 0.0f}, z2v[2] = {0.0f, 0.0f};
        zo.base.weight_decay = 0.25f;
        OK(rt_cpu_adam_clippy_v3_step(z2w, NULL, z2g, z2m, z2v, NULL, 2, RT_SHAMPOO_F32, &zo));
        CHECK(z2w[0] == 0.0f && fabsf(z2w[1] - 1.95f) < 1e-6f);
        /* Edge case: NaN gradient propagates NaN through tensorwise reduction, never fabricates finite weight. */
        float nw[2] = {1.0f, 2.0f}, ng[2] = {NAN, 0.5f}, nm[2] = {0.0f, 0.0f}, nv[2] = {0.0f, 0.0f};
        uint16_t nsh[2] = {0, 0};
        OK(rt_cpu_adam_clippy_v3_step(nw, nsh, ng, nm, nv, NULL, 2, RT_SHAMPOO_F32, &to));
        CHECK(isnan(nw[0]) && isnan(nw[1]) && nsh[0] == 0x7fffu && nsh[1] == 0x7fffu);
        /* Negative checks: beta2 > 1, unknown flags, non-zero reserved. */
        rt_adam_clippy_v3_options_t bad = to;
        bad.base.beta2 = 1.01f;
        CHECK(rt_cpu_adam_clippy_v3_step(tw, NULL, tg, tm, tv, NULL, 2, RT_SHAMPOO_F32, &bad) == RT_SHAMPOO_INVALID);
        bad = to; bad.flags = 2u;
        CHECK(rt_cpu_adam_clippy_v3_step(tw, NULL, tg, tm, tv, NULL, 2, RT_SHAMPOO_F32, &bad) == RT_SHAMPOO_INVALID);
        bad = to; bad.reserved = 1u;
        CHECK(rt_cpu_adam_clippy_v3_step(tw, NULL, tg, tm, tv, NULL, 2, RT_SHAMPOO_F32, &bad) == RT_SHAMPOO_INVALID);
    }
}

static void test_norm(rt_cuda_shampoo_t *cu) {
    enum { N = 270011 };
    float *g = malloc(N * sizeof(*g));
    uint16_t *b = malloc(N * sizeof(*b));
    CHECK(g && b);
    double expected = 0, actual;
    for (unsigned i = 0; i < N; ++i) {
        g[i] = ((int)(i % 127) - 63) * 0.03125f;
        b[i] = bf16_reference(g[i]);
        expected += (double)g[i] * g[i];
    }
    CUdeviceptr dg = device_buffer(cu, g, N * sizeof(*g)), db = device_buffer(cu, b, N * sizeof(*b));
    CUdeviceptr out = device_buffer(cu, NULL, sizeof(actual));
    OK(rt_cuda_grad_norm_sq(cu, out, dg, N, RT_SHAMPOO_F32));
    download(cu, &actual, out, sizeof(actual));
    CHECK(actual == expected);
    OK(rt_cuda_grad_norm_sq(cu, out, db, N, RT_SHAMPOO_BF16));
    download(cu, &actual, out, sizeof(actual));
    CHECK(actual == expected);
    OK(rt_cuda_grad_norm_sq(cu, out, 0, 0, RT_SHAMPOO_F32));
    download(cu, &actual, out, sizeof(actual));
    CHECK(actual == 0);
    float nan = NAN;
    CHECK(cu->cuMemcpyHtoD_v2(dg, &nan, sizeof(nan)) == CUDA_SUCCESS);
    OK(rt_cuda_grad_norm_sq(cu, out, dg, 1, RT_SHAMPOO_F32));
    download(cu, &actual, out, sizeof(actual));
    CHECK(isnan(actual));
    device_free(cu, dg); device_free(cu, db); device_free(cu, out);
    free(g); free(b);
}

#define ROOT_N 8

static float random_signed(uint32_t *seed) {
    *seed = *seed * UINT32_C(1664525) + UINT32_C(1013904223);
    return (float)((int)(*seed >> 24) - 128) / 128;
}

static void root_case(float *a, bool difficult) {
    float g[ROOT_N * ROOT_N];
    uint32_t seed = 9;
    for (unsigned i = 0; i < ROOT_N * ROOT_N; ++i) g[i] = random_signed(&seed);
    for (unsigned i = 0; i < ROOT_N; ++i) {
        for (unsigned j = 0; j < ROOT_N; ++j) {
            double sum = 0;
            for (unsigned k = 0; k < ROOT_N; ++k) {
                if (difficult) {
                    /* A = H diag(2^-10, 2^-6, ..., 1) H^T / n. */
                    unsigned ij = (i ^ j) & k;
                    unsigned parity = (ij ^ (ij >> 1) ^ (ij >> 2)) & 1;
                    sum += (parity ? -1. : 1.) * ldexp(1, k ? (int)k - 7 : -10) / ROOT_N;
                } else sum += (double)g[i * ROOT_N + k] * g[j * ROOT_N + k];
            }
            a[i * ROOT_N + j] = (float)(sum + (!difficult && i == j ? 0.25 : 0));
        }
    }
}

static double root_residual(const float *a, const float *x, unsigned p) {
    double prod[ROOT_N * ROOT_N], tmp[ROOT_N * ROOT_N];
    for (unsigned i = 0; i < ROOT_N * ROOT_N; ++i) prod[i] = a[i];
    /* Independent residual: form X^p A from the returned FP32 entries. */
    for (unsigned iter = 0; iter < p; ++iter) {
        for (unsigned i = 0; i < ROOT_N; ++i) {
            for (unsigned j = 0; j < ROOT_N; ++j) {
                double d = 0;
                for (unsigned k = 0; k < ROOT_N; ++k) d += x[i * ROOT_N + k] * prod[k * ROOT_N + j];
                tmp[i * ROOT_N + j] = d;
            }
        }
        memcpy(prod, tmp, sizeof(prod));
    }
    double sum = 0;
    for (unsigned i = 0; i < ROOT_N * ROOT_N; ++i) {
        double d = prod[i] - (i % (ROOT_N + 1) == 0 ? 1. : 0.);
        sum += d * d;
    }
    return sqrt(sum / ROOT_N);
}

static void test_roots(rt_cuda_shampoo_t *cu) {
    for (unsigned difficult = 0; difficult < 2; ++difficult) {
        float a[ROOT_N * ROOT_N], x[ROOT_N * ROOT_N];
        root_case(a, difficult != 0);
        for (unsigned p = 2; p <= 4; p += 2) {
            unsigned iters = difficult ? 0 : 12;
            if (cu) {
                CUdeviceptr da = device_buffer(cu, a, sizeof(a)), dx = device_buffer(cu, NULL, sizeof(x));
                OK(rt_cuda_coupled_newton_schulz_inv_root(cu, dx, da, ROOT_N, p, iters));
                download(cu, x, dx, sizeof(x));
                device_free(cu, da); device_free(cu, dx);
            } else OK(rt_cpu_shampoo_inv_root_f32(x, a, ROOT_N, p, iters));
            double err = root_residual(a, x, p);
            printf("  %s p=%u %s residual %.3e\n", cu ? "GPU" : "CPU", p, difficult ? "kappa=1024" : "random SPD", err);
            CHECK(err < (p == 4 ? 1e-4 : 1e-5));
        }
    }
    if (!cu) {
        float a = -1, x = 42;
        CHECK(rt_cpu_shampoo_inv_root_f32(&x, &a, 1, 4, 8) == RT_SHAMPOO_NO_CONVERGENCE && x == 42);
        CHECK(rt_cpu_shampoo_inv_root_f32(&x, &a, 1, 3, 8) == RT_SHAMPOO_INVALID && x == 42);
        a = 81;
        OK(rt_cpu_shampoo_inv_root_f32(&x, &a, 1, 4, 1));
        CHECK(x == 1.f / 3.f);
        /* Match rt_shampoo_gpu_root initial symmetrization on slightly asymmetric inputs. */
        float asym[4] = {1.0f, 0.05f, 0.0f, 1.0f}, sym[4] = {1.0f, 0.025f, 0.025f, 1.0f};
        float out_a[4], out_s[4];
        OK(rt_cpu_shampoo_inv_root_f32(out_a, asym, 2, 2, 0));
        OK(rt_cpu_shampoo_inv_root_f32(out_s, sym, 2, 2, 0));
        for (unsigned i = 0; i < 4; ++i) CHECK(fabsf(out_a[i] - out_s[i]) < 1e-6f);
    }
}

static void reference_diagonal(float w[4], float m[2], float v[2], double factor[2],
        const float g[4], const rt_shampoo_options_t *o, unsigned step) {
    double graft[2], pre[2];
    for (unsigned i = 0; i < 2; ++i) {
        float d = g[3 * i];
        factor[i] = o->beta2 * factor[i] + (1. - o->beta2) * d * d;
        pre[i] = d / sqrt(factor[i] + o->eps);
        float beta1 = o->graft == RT_SHAMPOO_ADAM ? o->beta1 : 0;
        m[i] = beta1 * m[i] + (1.f - beta1) * d;
        v[i] = o->beta2 * v[i] + (1.f - o->beta2) * d * d;
        double vhat = o->graft == RT_SHAMPOO_ADAM ? v[i] / (1 - pow(o->beta2, step)) : v[i];
        graft[i] = m[i] / ((1 - pow(beta1, step)) * (sqrt(vhat) + o->eps));
    }
    double rate = o->lr * hypot(graft[0], graft[1]) / (hypot(pre[0], pre[1]) + o->eps);
    for (unsigned i = 0; i < 4; ++i) w[i] *= 1.f - o->lr * o->weight_decay;
    for (unsigned i = 0; i < 2; ++i) w[3 * i] -= (float)(rate * pre[i]);
}

static void step(rt_cuda_shampoo_t *cu, rt_cuda_shampoo_state_t *s, float *w, const float *g,
        unsigned n, CUdeviceptr dw, CUdeviceptr dg, const rt_shampoo_options_t *o) {
    if (cu) {
        CHECK(cu->cuMemcpyHtoD_v2(dg, g, n * sizeof(*g)) == CUDA_SUCCESS);
        OK(rt_cuda_shampoo_step(s, dw, dg, o));
        download(cu, w, dw, n * sizeof(*w));
    } else OK(rt_cpu_shampoo_step(s, w, g, o));
}

static void test_diagonal(rt_cuda_shampoo_t *cu, rt_shampoo_graft_t graft) {
    float w[] = {1, 2, 3, -4}, rw[] = {1, 2, 3, -4}, m[2] = {0}, v[2] = {0};
    double factor[2] = {0};
    rt_cuda_shampoo_state_t *s;
    OK(rt_shampoo_state_init(&s, cu, 2, 2, 0, 0, 1));
    rt_shampoo_options_t o = {0.25f, 0.75f, 0.875f, 0.03125f, 0.125f, graft, 0};
    CUdeviceptr dw = cu ? device_buffer(cu, w, sizeof(w)) : 0;
    CUdeviceptr dg = cu ? device_buffer(cu, NULL, sizeof(w)) : 0;
    for (unsigned i = 1; i <= 3; ++i) {
        float grad[] = {(float)i, 0, 0, 0.75f - i};
        reference_diagonal(rw, m, v, factor, grad, &o, i);
        step(cu, s, w, grad, 4, dw, dg, &o);
        for (unsigned j = 0; j < 4; ++j) CHECK(fabsf(w[j] - rw[j]) < 1e-6f);
    }
    device_free(cu, dw); device_free(cu, dg);
    rt_shampoo_state_destroy(s);
}

static void test_shards(rt_cuda_shampoo_t *cu) {
    enum { Rows = 5, Cols = 7, N = Rows * Cols, B = 3 };
    float w[3][N] = {{0}}, g[N], reference[N] = {0};
    rt_cuda_shampoo_state_t *s[3], *cpu;
    CUdeviceptr dw[3] = {0}, dg = cu ? device_buffer(cu, NULL, sizeof(g)) : 0;
    rt_shampoo_options_t o = {0.125f, 0.75f, 0.875f, 0.0001f, 0.0625f, RT_SHAMPOO_ADAM, 0};
    OK(rt_shampoo_state_init(&cpu, NULL, Rows, Cols, B, 0, 1));
    for (unsigned j = 0; j < 3; ++j) {
        OK(rt_shampoo_state_init(&s[j], cu, Rows, Cols, B, j < 2 ? j : 7, j < 2 ? 2 : 8));
        if (cu) dw[j] = device_buffer(cu, w[j], sizeof(w[j]));
    }
    uint32_t rng = 12345;
    for (unsigned i = 0; i < 3; ++i) {
        for (unsigned j = 0; j < N; ++j) g[j] = random_signed(&rng);
        OK(rt_cpu_shampoo_step(cpu, reference, g, &o));
        for (unsigned j = 0; j < 3; ++j) step(cu, s[j], w[j], g, N, dw[j], dg, &o);
        for (unsigned j = 0; j < N; ++j) {
            unsigned owner = (((j / Cols) / B) * ((Cols + B - 1) / B) + ((j % Cols) / B)) % 2;
            CHECK(w[1 - owner][j] == 0 && w[2][j] == 0);
            CHECK(fabsf(w[owner][j] - reference[j]) < 4e-6f);
        }
    }
    for (unsigned j = 0; j < 3; ++j) { rt_shampoo_state_destroy(s[j]); device_free(cu, dw[j]); }
    rt_shampoo_state_destroy(cpu);
    device_free(cu, dg);
    if (!cu) {
        CHECK(rt_shampoo_state_init(&cpu, NULL, Rows, Cols, 1025, 0, 1) == RT_SHAMPOO_INVALID);
        OK(rt_shampoo_state_init(&cpu, NULL, Rows, Cols, 1024, 0, 1));
        o.root_iterations = 1;
        CHECK(rt_cpu_shampoo_step(cpu, reference, g, &o) == RT_SHAMPOO_NO_CONVERGENCE);
        o.root_iterations = 0;
        CHECK(rt_cpu_shampoo_step(cpu, reference, g, &o) == RT_SHAMPOO_INVALID);
        rt_shampoo_state_destroy(cpu);
    }
}

static void test_sparse(rt_cuda_shampoo_t *cu) {
    enum { Rows = 6, Touched = 4, Cols = 259, N = Rows * Cols, G = Touched * Cols };
    uint32_t ids[Touched] = {5, 1, UINT32_MAX, 3};
    float baseline[N], grad[G], acc[Rows], w[N], ag[G];
    uint16_t wb[N], gb[G];
    float lr = 0.125f, eps = 0.00390625f, wd = 0.125f;
    for (unsigned i = 0; i < N; ++i) baseline[i] = ((int)(i % 19) - 9) * 0.0625f;
    for (unsigned i = 0; i < G; ++i) grad[i] = ((int)(i % 17) - 8) * 0.03125f;
    for (unsigned kind = RT_SHAMPOO_F32; kind <= RT_SHAMPOO_F16; ++kind) {
        rt_shampoo_dtype_t wt = (rt_shampoo_dtype_t)kind, gt = (rt_shampoo_dtype_t)((kind + 1) % 3);
        void *weights = wt == RT_SHAMPOO_F32 ? (void *)w : wb;
        const void *g = gt == RT_SHAMPOO_F32 ? (const void *)ag : gb;
        size_t wb_size = wt == RT_SHAMPOO_F32 ? sizeof(w) : sizeof(wb);
        size_t gb_size = gt == RT_SHAMPOO_F32 ? sizeof(ag) : sizeof(gb);
        for (unsigned i = 0; i < N; ++i) { w[i] = baseline[i]; wb[i] = rt_shampoo_narrow(w[i], wt); }
        for (unsigned i = 0; i < G; ++i) { ag[i] = grad[i]; gb[i] = rt_shampoo_narrow(ag[i], gt); }
        for (unsigned i = 0; i < Rows; ++i) acc[i] = 0.25f * i;
        if (cu) {
            CUdeviceptr dw = device_buffer(cu, weights, wb_size), dg = device_buffer(cu, g, gb_size);
            CUdeviceptr da = device_buffer(cu, acc, sizeof(acc)), di = device_buffer(cu, ids, sizeof(ids));
            OK(rt_cuda_rowwise_adagrad_sparse(cu, dw, da, di, dg, Rows, Cols, Touched, wt, gt, lr, eps, wd));
            download(cu, weights, dw, wb_size); download(cu, acc, da, sizeof(acc));
            device_free(cu, dw); device_free(cu, dg); device_free(cu, da); device_free(cu, di);
        } else OK(rt_cpu_rowwise_adagrad(weights, acc, ids, g, Rows, Cols, Touched, wt, gt, lr, eps, wd));
        for (unsigned row = 0; row < Rows; ++row) {
            unsigned j = 0;
            while (j < Touched && ids[j] != row) ++j;
            double squares = 0;
            if (j < Touched) for (unsigned k = 0; k < Cols; ++k) {
                double d = grad[j * Cols + k] + wd * baseline[row * Cols + k];
                squares += d * d;
            }
            float expect_acc = 0.25f * row + (float)(squares / Cols);
            CHECK(acc[row] == expect_acc);
            for (unsigned k = 0; k < Cols; ++k) {
                unsigned i = row * Cols + k;
                float x = baseline[i];
                if (j < Touched) {
                    float rate = -lr / (sqrtf(expect_acc) + eps);
                    x = (float)fma(rate, grad[j * Cols + k] + wd * x, x);
                }
                if (wt == RT_SHAMPOO_F32) CHECK(w[i] == x);
                else if (wt == RT_SHAMPOO_BF16) CHECK(wb[i] == bf16_reference(x));
                else CHECK(wb[i] == rt_shampoo_narrow(x, wt));
            }
        }
    }
    if (!cu) {
        CHECK(rt_shampoo_narrow(0x1p-24f, RT_SHAMPOO_F16) == 1);
        CHECK(rt_shampoo_narrow(0x1p-25f, RT_SHAMPOO_F16) == 0);
        CHECK(rt_shampoo_narrow(0x1.ffcp-15f, RT_SHAMPOO_F16) == 0x400);
        CHECK(rt_shampoo_narrow(65520, RT_SHAMPOO_F16) == 0x7c00);
        CHECK(signbit(rt_shampoo_read(&(uint16_t){0x8000}, 0, RT_SHAMPOO_F16)));
        /* Every NaN narrows to canonical 0x7fff on both paths, like cvt.rn.{f16,bf16}.f32. */
        const uint32_t nan_bits[] = {0xffc00000u, 0xff800001u, 0x7fc00000u, 0x7f800001u};
        for (unsigned i = 0; i < 4; ++i) {
            CHECK(rt_shampoo_narrow(rt_shampoo_bits_f32(nan_bits[i]), RT_SHAMPOO_F16) == 0x7fff);
            CHECK(rt_shampoo_narrow(rt_shampoo_bits_f32(nan_bits[i]), RT_SHAMPOO_BF16) == 0x7fff);
        }
        CHECK(rt_shampoo_narrow(-INFINITY, RT_SHAMPOO_F16) == 0xfc00);
    }
}

static double seconds(void) {
    struct timespec ts;
    CHECK(timespec_get(&ts, TIME_UTC) == TIME_UTC);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

static void benchmark(rt_cuda_shampoo_t *cu, bool gemm) {
    enum { N = 262144, Iterations = 50, B = 32, ShampooSteps = 10 };
    float *w = calloc(N, sizeof(float)), *g = malloc(N * sizeof(float));
    float *m = calloc(N, sizeof(float)), *v = calloc(N, sizeof(float));
    CHECK(w && g && m && v);
    uint32_t seed = 231;
    for (unsigned i = 0; i < N; ++i) g[i] = random_signed(&seed);
    CUdeviceptr dw = cu ? device_buffer(cu, w, N * sizeof(float)) : 0;
    CUdeviceptr dg = cu ? device_buffer(cu, g, N * sizeof(float)) : 0;
    CUdeviceptr dm = cu ? device_buffer(cu, m, N * sizeof(float)) : 0;
    CUdeviceptr dv = cu ? device_buffer(cu, v, N * sizeof(float)) : 0;
    rt_adam_clippy_options_t o = {0.001f, 0.9f, 0.999f, 1e-6f, 0.01f, 1.f, 0.02f, 0.002f, 1};
    double start = seconds();
    for (; o.step <= Iterations; ++o.step) {
        if (cu) OK(rt_cuda_adam_clippy_step(cu, dw, 0, dg, dm, dv, 0, N, RT_SHAMPOO_F32, &o));
        else OK(rt_cpu_adam_clippy_step(w, NULL, g, m, v, NULL, N, RT_SHAMPOO_F32, &o));
    }
    if (cu) OK(rt_cuda_shampoo_sync(cu));
    printf("  %s AdamClippy (%u elements): %.3f ms/step\n", cu ? "GPU" : "CPU", N,
           1e3 * (seconds() - start) / Iterations);
    if (gemm) {
        rt_cuda_shampoo_state_t *s;
        OK(rt_shampoo_state_init(&s, cu, B, B, B, 0, 1));
        rt_shampoo_options_t sh = {0.01f, 0.9f, 0.99f, 0.001f, 0, RT_SHAMPOO_ADAM, 0};
        start = seconds();
        for (unsigned i = 0; i < ShampooSteps; ++i) {
            if (cu) OK(rt_cuda_shampoo_step(s, dw, dg, &sh));
            else OK(rt_cpu_shampoo_step(s, w, g, &sh));
        }
        printf("  %s Shampoo (%ux%u tile): %.3f ms/step\n", cu ? "GPU" : "CPU", B, B,
               1e3 * (seconds() - start) / ShampooSteps);
        rt_shampoo_state_destroy(s);
    }
    device_free(cu, dw); device_free(cu, dg); device_free(cu, dm); device_free(cu, dv);
    free(w); free(g); free(m); free(v);
}

int main(int argc, char **argv) {
    bool bench = false, require_gpu = false;
    for (int i = 1; i < argc; ++i) {
        if (!strcmp(argv[i], "--dump-ptx")) return fputs(rt_shampoo_ptx, stdout) == EOF ? EXIT_FAILURE : EXIT_SUCCESS;
        if (!strcmp(argv[i], "--bench")) bench = true;
        else if (!strcmp(argv[i], "--require-gpu")) require_gpu = true;
        else { fprintf(stderr, "unknown option: %s\n", argv[i]); return EXIT_FAILURE; }
    }
    test_adam(NULL);
    test_adam_v3(NULL);
    test_roots(NULL);
    test_diagonal(NULL, RT_SHAMPOO_ADAM); test_diagonal(NULL, RT_SHAMPOO_RMSPROP);
    test_shards(NULL);
    test_sparse(NULL);
    puts("[PASS] CPU AdamClippy, AdamClippy V3, inverse roots, sharded Shampoo and sparse Adagrad");
    if (bench) benchmark(NULL, true);
    rt_cuda_shampoo_t *cu = NULL;
    rt_shampoo_status_t rc = rt_cuda_shampoo_open(&cu, 0);
    if (rc == RT_SHAMPOO_UNAVAILABLE) {
        puts("[SKIP] CUDA PTX JIT and GPU execution: compatible CUDA device/driver not found");
        return require_gpu ? EXIT_FAILURE : EXIT_SUCCESS;
    }
    OK(rc);
    test_adam(cu); test_adam_v3(cu); test_norm(cu); test_sparse(cu);
    puts("[PASS] CUDA PTX JIT, AdamClippy, norm and sparse Adagrad");
    rc = rt_shampoo_lt_open(cu);
    bool gemm = rc != RT_SHAMPOO_UNAVAILABLE;
    if (gemm) {
        OK(rc);
        test_roots(cu);
        test_diagonal(cu, RT_SHAMPOO_ADAM); test_diagonal(cu, RT_SHAMPOO_RMSPROP);
        test_shards(cu);
        puts("[PASS] CUDA inverse roots and sharded Shampoo");
    } else puts("[SKIP] CUDA inverse roots and Shampoo: compatible cuBLASLt not found");
    if (bench) benchmark(cu, gemm);
    rt_cuda_shampoo_close(cu);
    return require_gpu && !gemm ? EXIT_FAILURE : EXIT_SUCCESS;
}
