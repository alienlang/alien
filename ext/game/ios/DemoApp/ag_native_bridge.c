/* ext/game/ios/DemoApp/ag_native_bridge.c -- Dedicated-thread native serve-loop bridge for iOS/macOS/Android. */
#include <stdint.h>
#include <string.h>
#include <pthread.h>

extern int32_t alien_lib_init(void);
extern void alien_lib_thread_detach(void);
extern int64_t ag_native_serve_loop(void *ctx);

typedef struct {
  pthread_mutex_t mu;
  pthread_cond_t cv_req, cv_rep;
  int has_req, has_rep, stop;
  uint32_t hdr[4];
  const uint8_t *in_ptr;
  int32_t in_len;
  uint8_t *out_ptr;
  int32_t out_cap;
  int32_t rc;
  uint8_t scratch[16];
  pthread_t th;
  int started;
} AgNativeCtx;

static AgNativeCtx g_ctx;
static pthread_mutex_t g_init_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t g_call_mu = PTHREAD_MUTEX_INITIALIZER;

int32_t ag_host_wait_cmd(void *vctx, void *out16) {
  AgNativeCtx *c = (AgNativeCtx *)vctx;
  pthread_mutex_lock(&c->mu);
  while (!c->has_req && !c->stop) pthread_cond_wait(&c->cv_req, &c->mu);
  if (c->stop && !c->has_req) { pthread_mutex_unlock(&c->mu); return 0; }
  memcpy(out16, c->hdr, 16);
  c->has_req = 0;
  pthread_mutex_unlock(&c->mu);
  return 1;
}
void *ag_host_in_ptr(void *vctx) { return (void *)((AgNativeCtx *)vctx)->in_ptr; }
int32_t ag_host_in_len(void *vctx) { return ((AgNativeCtx *)vctx)->in_len; }
void *ag_host_out_ptr(void *vctx) { return (void *)((AgNativeCtx *)vctx)->out_ptr; }
int32_t ag_host_out_cap(void *vctx) { return ((AgNativeCtx *)vctx)->out_cap; }
void *ag_host_hdr_scratch(void *vctx) { return ((AgNativeCtx *)vctx)->scratch; }
int32_t ag_host_post_reply(void *vctx, int32_t rc) {
  AgNativeCtx *c = (AgNativeCtx *)vctx;
  pthread_mutex_lock(&c->mu);
  c->rc = rc;
  c->has_rep = 1;
  pthread_cond_signal(&c->cv_rep);
  pthread_mutex_unlock(&c->mu);
  return 0;
}

static void *game_thread(void *arg) {
  ag_native_serve_loop(arg);
  alien_lib_thread_detach();
  return NULL;
}

static int32_t call_ag(uint32_t op, uint32_t a0, uint32_t a1, uint32_t a2,
                       const uint8_t *in_p, int32_t in_l, uint8_t *out_p, int32_t out_c) {
  pthread_mutex_lock(&g_init_mu);
  int started = g_ctx.started;
  pthread_mutex_unlock(&g_init_mu);
  if (!started) return -3;
  /* Serialize callers so g_ctx request fields & caller stack buffers cannot be overwritten mid-request. */
  pthread_mutex_lock(&g_call_mu);
  pthread_mutex_lock(&g_ctx.mu);
  g_ctx.hdr[0] = op; g_ctx.hdr[1] = a0; g_ctx.hdr[2] = a1; g_ctx.hdr[3] = a2;
  g_ctx.in_ptr = in_p; g_ctx.in_len = in_l; g_ctx.out_ptr = out_p; g_ctx.out_cap = out_c;
  g_ctx.has_rep = 0; g_ctx.has_req = 1;
  pthread_cond_signal(&g_ctx.cv_req);
  while (!g_ctx.has_rep) pthread_cond_wait(&g_ctx.cv_rep, &g_ctx.mu);
  int32_t rc = g_ctx.rc;
  pthread_mutex_unlock(&g_ctx.mu);
  pthread_mutex_unlock(&g_call_mu);
  return rc;
}

int32_t ag_bridge_init(int32_t seed, int32_t vw, int32_t vh) {
  pthread_mutex_lock(&g_init_mu);
  if (!g_ctx.started) {
    if (alien_lib_init() != 0) {
      pthread_mutex_unlock(&g_init_mu);
      return -1;
    }
    memset(&g_ctx, 0, sizeof(g_ctx));
    if (pthread_mutex_init(&g_ctx.mu, NULL) != 0) {
      pthread_mutex_unlock(&g_init_mu);
      return -1;
    }
    if (pthread_cond_init(&g_ctx.cv_req, NULL) != 0) {
      pthread_mutex_destroy(&g_ctx.mu);
      pthread_mutex_unlock(&g_init_mu);
      return -1;
    }
    if (pthread_cond_init(&g_ctx.cv_rep, NULL) != 0) {
      pthread_cond_destroy(&g_ctx.cv_req);
      pthread_mutex_destroy(&g_ctx.mu);
      pthread_mutex_unlock(&g_init_mu);
      return -1;
    }
    if (pthread_create(&g_ctx.th, NULL, game_thread, &g_ctx) != 0) {
      pthread_cond_destroy(&g_ctx.cv_rep);
      pthread_cond_destroy(&g_ctx.cv_req);
      pthread_mutex_destroy(&g_ctx.mu);
      pthread_mutex_unlock(&g_init_mu);
      return -1;
    }
    g_ctx.started = 1;
  }
  pthread_mutex_unlock(&g_init_mu);
  return call_ag(1, (uint32_t)seed, (uint32_t)vw, (uint32_t)vh, NULL, 0, NULL, 0);
}

int32_t ag_bridge_step(const uint8_t *in_ptr, int32_t in_len, int32_t dt_us) {
  if (in_len < 0 || in_len > 128 || (in_len > 0 && !in_ptr)) return -2;
  return call_ag(2, (uint32_t)dt_us, 0, 0, in_ptr, in_len, NULL, 0);
}

int32_t ag_bridge_step_ovr(const uint8_t *in_ptr, int32_t in_len,
                           const uint8_t *ovr_ptr, int32_t ovr_len, int32_t dt_us) {
  if (!in_ptr || in_len < 64 || in_len > 128) {
    return -2;
  }
  if (!ovr_ptr || ovr_len <= 0 || ovr_len > 2320) {
    return ag_bridge_step(in_ptr, in_len, dt_us);
  }
  uint8_t combined[2448];
  memcpy(combined, in_ptr, (size_t)in_len);
  memcpy(combined + in_len, ovr_ptr, (size_t)ovr_len);
  return call_ag(2, (uint32_t)dt_us, (uint32_t)ovr_len, 0, combined, in_len + ovr_len, NULL, 0);
}

int32_t ag_bridge_render(uint8_t *out_ptr, int32_t out_cap) {
  if (out_cap < 0 || (out_cap > 0 && !out_ptr)) return -2;
  return call_ag(3, 0, 0, 0, NULL, 0, out_ptr, out_cap);
}
