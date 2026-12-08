/* Standalone test and benchmark, from the repository root:
 * cc -O2 -std=c11 -Wall -Wextra -Werror ext/ml/test_rt_cuda_shampoo.c -lm -ldl -o /tmp/test_rt_cuda_shampoo
 * --bench adds timings; --require-gpu fails on skipped CUDA tests.
 * --dump-ptx writes the embedded module for optional offline assembly. */
#include "rt_cuda_shampoo.h"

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
    test_roots(NULL);
    test_diagonal(NULL, RT_SHAMPOO_ADAM); test_diagonal(NULL, RT_SHAMPOO_RMSPROP);
    test_shards(NULL);
    test_sparse(NULL);
    puts("[PASS] CPU AdamClippy, inverse roots, sharded Shampoo and sparse Adagrad");
    if (bench) benchmark(NULL, true);
    rt_cuda_shampoo_t *cu = NULL;
    rt_shampoo_status_t rc = rt_cuda_shampoo_open(&cu, 0);
    if (rc == RT_SHAMPOO_UNAVAILABLE) {
        puts("[SKIP] CUDA PTX JIT and GPU execution: compatible CUDA device/driver not found");
        return require_gpu ? EXIT_FAILURE : EXIT_SUCCESS;
    }
    OK(rc);
    test_adam(cu); test_norm(cu); test_sparse(cu);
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
