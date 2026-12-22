/* tests/multi_target/fixtures/mobile_ml_neon_shim.c
 * Razor-thin C11 boundary shim exposing ext/ml/rt_neon_ops.h static-inline NEON/SDOT kernels,
 * pthreads row-split dispatch, optional Alien sampler lifecycle bridge (-DMOBILE_ML_WITH_ALIEN),
 * and optional Android JNI bridge (-DMOBILE_ML_JNI) to Pure-Alien mobile_ml_kernel_bench.aln. */
#if !defined(__APPLE__) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#include <pthread.h>
#include <stdbool.h>
#include <stdint.h>
#include <time.h>
#include <unistd.h>

#include "../../../ext/ml/rt_neon_ops.h"

#ifdef MOBILE_ML_JNI
#include <jni.h>
extern int32_t mobile_ml_run_parity(void);
extern double mobile_ml_bench_decode_tok_per_sec(int32_t mode, int32_t iters);
#endif

#ifdef MOBILE_ML_WITH_ALIEN
extern uint32_t alien_abi_version(void);
extern int32_t alien_lib_init(void);
extern int32_t alien_lib_thread_detach(void);
extern int32_t alien_lib_shutdown(void);
extern const char *alien_last_error(void);
extern int64_t ml_sample_argmax(void *logits, int64_t vocab_size, double temp);
extern double ml_score_checksum(void *logits, int64_t vocab_size, int64_t top_k);
extern double ml_par_reduce(void *logits, int64_t vocab_size);
int32_t ml_al_enabled(void) { return 1; }
uint32_t ml_al_abi(void) { return alien_abi_version(); }
int32_t ml_al_init(void) { return alien_lib_init(); }
int32_t ml_al_detach(void) { return alien_lib_thread_detach(); }
int32_t ml_al_shutdown(void) { return alien_lib_shutdown(); }
const char *ml_al_last_error(void) { return alien_last_error(); }
int64_t ml_al_argmax(void *p, int64_t n, double t) { return ml_sample_argmax(p, n, t); }
double ml_al_checksum(void *p, int64_t n, int64_t k) { return ml_score_checksum(p, n, k); }
double ml_al_par_reduce(void *p, int64_t n) { return ml_par_reduce(p, n); }
#else
int32_t ml_al_enabled(void) { return 0; }
uint32_t ml_al_abi(void) { return 0; }
int32_t ml_al_init(void) { return 0; }
int32_t ml_al_detach(void) { return 0; }
int32_t ml_al_shutdown(void) { return 0; }
const char *ml_al_last_error(void) { return NULL; }
int64_t ml_al_argmax(void *p, int64_t n, double t) { (void)p; (void)n; (void)t; return 0; }
double ml_al_checksum(void *p, int64_t n, int64_t k) { (void)p; (void)n; (void)k; return 0.0; }
double ml_al_par_reduce(void *p, int64_t n) { (void)p; (void)n; return 0.0; }
#endif

int32_t ml_neon_has_dotprod(void) { return rt_neon_has_dotprod() ? 1 : 0; }
int32_t ml_neon_rne_i32(double x) { return rt_neon_rne_i32((float)x); }
int32_t ml_neon_quantize_row_q8_s8(const void *x, void *q, int64_t n, void *sc) {
  return rt_neon_quantize_row_q8_s8((const float *)x, (int8_t *)q, n, (float *)sc);
}
void ml_neon_gemm_f32(const void *a, const void *b, void *c, int64_t m, int64_t n, int64_t k, int32_t ta, int32_t tb) {
  rt_neon_gemm_f32((const float *)a, (const float *)b, (float *)c, m, n, k, ta != 0, tb != 0);
}
void ml_neon_gemv_f32(const void *x, const void *w, void *y, int64_t n, int64_t k, int32_t tw) {
  rt_neon_gemv_f32((const float *)x, (const float *)w, (float *)y, n, k, tw != 0);
}
void ml_neon_q8_0_gemm_f32(const void *a, const void *w, const void *s, void *c, int64_t m, int64_t n, int64_t k) {
  rt_neon_q8_0_gemm_f32((const float *)a, (const int8_t *)w, (const float *)s, (float *)c, m, n, k);
}
void ml_neon_q8_sdot_gemm_f32(const void *aq, const void *as, const void *wq, const void *ws, void *c, int64_t m, int64_t n, int64_t k) {
  rt_neon_q8_sdot_gemm_f32((const int8_t *)aq, (const float *)as, (const int8_t *)wq, (const float *)ws, (float *)c, m, n, k);
}
void ml_neon_q8_sdot_gemv_f32(const void *aq, double a_scale, const void *wq, const void *ws, void *y, int64_t n, int64_t k) {
  rt_neon_q8_sdot_gemv_f32((const int8_t *)aq, (float)a_scale, (const int8_t *)wq, (const float *)ws, (float *)y, n, k);
}
void ml_neon_q4_g32_gemm_f32(const void *a, const void *w, const void *s, void *c, int64_t m, int64_t n, int64_t k, int64_t g) {
  rt_neon_q4_g32_gemm_f32((const float *)a, (const uint8_t *)w, (const float *)s, (float *)c, m, n, k, g);
}
void ml_neon_q4_g32_sdot_gemv_f32(const void *aq, const void *as, const void *wq, const void *ws, void *y, int64_t n, int64_t k) {
  rt_neon_q4_g32_sdot_gemv_f32((const int8_t *)aq, (const float *)as, (const uint8_t *)wq, (const float *)ws, (float *)y, n, k);
}
void ml_neon_rmsnorm_f32(const void *x, const void *w, void *y, int64_t rows, int64_t d, double eps) {
  rt_neon_rmsnorm_f32((const float *)x, (const float *)w, (float *)y, rows, d, (float)eps);
}
void ml_neon_rope_f32(const void *x, const void *c, const void *s, void *y, int64_t rows, int64_t seq, int64_t d, int32_t bwd) {
  rt_neon_rope_f32((const float *)x, (const float *)c, (const float *)s, (float *)y, rows, seq, d, bwd != 0);
}
void ml_neon_softmax_f32(const void *x, void *y, int64_t rows, int64_t d) {
  rt_neon_softmax_f32((const float *)x, (float *)y, rows, d);
}
void ml_neon_silu_mul_f32(const void *g, const void *u, void *y, int64_t n) {
  rt_neon_silu_mul_f32((const float *)g, (const float *)u, (float *)y, n);
}
void ml_neon_paged_attn_head_f32(const void *q, const void *kp, const void *vp, const void *bt,
                                 int64_t hkv, int64_t kvh, int64_t bsz, int64_t d, int64_t klim, double sc, void *out) {
  rt_neon_paged_attn_head_f32((const float *)q, (const float *)kp, (const float *)vp, (const int32_t *)bt,
                              hkv, kvh, bsz, d, klim, (float)sc, (float *)out);
}

double ml_now_sec(void) {
  struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}
int64_t ml_page_size(void) { return (int64_t)sysconf(_SC_PAGESIZE); }
int32_t ml_online_cpus(void) { long n = sysconf(_SC_NPROCESSORS_ONLN); return n < 1 ? 1 : (n > 16 ? 16 : (int32_t)n); }
int32_t ml_arch_id(void) {
#if defined(__aarch64__)
  return 2;
#elif defined(__x86_64__)
  return 1;
#else
  return 0;
#endif
}

typedef struct { int32_t kind; const void *p0, *p1, *p2, *p3; void *out; double asc; int64_t n, k, r0, r1; } MtTask;
static void *mt_row_worker(void *raw) {
  const MtTask *t = (const MtTask *)raw;
  if (t->r0 >= t->r1) return NULL;
  if (t->kind == 0) {
    rt_neon_gemm_f32_tile((const float *)t->p0, (const float *)t->p1, (float *)t->out, t->n, t->n, t->k, false, false, t->r0, t->r1, 0, t->n);
  } else if (t->kind == 1) {
    rt_neon_q8_sdot_gemv_f32((const int8_t *)t->p0, (float)t->asc, (const int8_t *)t->p2 + t->r0 * t->k,
                             (const float *)t->p3 + t->r0, (float *)t->out + t->r0, t->r1 - t->r0, t->k);
  } else {
    int64_t ng = t->k / 32;
    rt_neon_q4_g32_sdot_gemv_f32((const int8_t *)t->p0, (const float *)t->p1, (const uint8_t *)t->p2 + t->r0 * (t->k / 2),
                                 (const float *)t->p3 + t->r0 * ng, (float *)t->out + t->r0, t->r1 - t->r0, t->k);
  }
  return NULL;
}

int32_t ml_mt_row_split(int32_t kind, const void *p0, const void *p1, const void *p2, const void *p3,
                        void *out, double asc, int64_t n, int64_t k, int32_t nthreads) {
  if (nthreads < 1) nthreads = 1;
  if (nthreads > 16) nthreads = 16;
  int64_t chunks = (n + 7) / 8;
  pthread_t th[16];
  MtTask tk[16];
  for (int32_t i = 0; i < nthreads; i++) {
    int64_t r0 = ((chunks * i) / nthreads) * 8;
    int64_t r1 = (i + 1 == nthreads) ? n : ((chunks * (i + 1)) / nthreads) * 8;
    if (r0 > n) r0 = n;
    if (r1 > n) r1 = n;
    tk[i] = (MtTask){ kind, p0, p1, p2, p3, out, asc, n, k, r0, r1 };
  }
  int32_t spawned = 0;
  for (int32_t i = 1; i < nthreads; i++) {
    if (pthread_create(&th[i], NULL, mt_row_worker, &tk[i]) == 0) spawned++;
    else { mt_row_worker(&tk[i]); th[i] = 0; }
  }
  mt_row_worker(&tk[0]);
  for (int32_t i = 1; i < nthreads; i++) if (th[i]) pthread_join(th[i], NULL);
  return spawned + 1;
}

#ifdef MOBILE_ML_JNI
JNIEXPORT jint JNICALL Java_dev_alien_ml_MobileMlBridge_runParity(JNIEnv *env, jclass cls) {
  (void)env; (void)cls; return (jint)mobile_ml_run_parity();
}
JNIEXPORT jdouble JNICALL Java_dev_alien_ml_MobileMlBridge_benchDecodeTokPerSec(JNIEnv *env, jclass cls, jint m, jint it) {
  (void)env; (void)cls; return (jdouble)mobile_ml_bench_decode_tok_per_sec((int32_t)m, (int32_t)it);
}
#endif
