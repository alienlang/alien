/* ext/game/ios/DemoApp/ag_native_bridge.c -- Dedicated-thread native serve-loop bridge for iOS/macOS/Android.
 * Request logic lives in ext/game/native/ag_bridge_s.aln, which has the command that builds its object and header. */
#include <stdint.h>
#include <string.h>
#include <pthread.h>
#include <ag_bridge_s.h>

extern int32_t alien_lib_init(void);
extern void alien_lib_thread_detach(void);
extern int64_t ag_native_serve_loop(void *ctx);

typedef struct {
  pthread_mutex_t mu;
  pthread_cond_t cv_req, cv_rep;
  ag_bridge_req req; /* guarded by mu, except the caller buffers, which stay fixed until the reply */
  uint8_t scratch[16];
  pthread_t th;
  int started;
} AgNativeCtx;

_Static_assert(sizeof(void *) == 8, "ag_bridge_s.aln stores 64-bit caller pointers");
#define REQ(c) ((AgNativeCtx *)(c))->req
#define REQ_BYTES(c) (uint8_t *)&REQ(c), (int64_t)sizeof(ag_bridge_req)

static AgNativeCtx g_ctx;
static pthread_mutex_t g_init_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t g_call_mu = PTHREAD_MUTEX_INITIALIZER;

int32_t ag_host_wait_cmd(void *vctx, void *out16) {
  AgNativeCtx *c = (AgNativeCtx *)vctx;
  int64_t got;
  pthread_mutex_lock(&c->mu);
  while ((got = ag_bridge_take(REQ_BYTES(c), (uint8_t *)out16, 16)) < 0) pthread_cond_wait(&c->cv_req, &c->mu);
  pthread_mutex_unlock(&c->mu);
  return (int32_t)got;
}
void *ag_host_in_ptr(void *vctx) { return (void *)(uintptr_t)REQ(vctx).in_ptr; }
int32_t ag_host_in_len(void *vctx) { return REQ(vctx).in_len; }
void *ag_host_out_ptr(void *vctx) { return (void *)(uintptr_t)REQ(vctx).out_ptr; }
int32_t ag_host_out_cap(void *vctx) { return REQ(vctx).out_cap; }
void *ag_host_hdr_scratch(void *vctx) { return ((AgNativeCtx *)vctx)->scratch; }
int32_t ag_host_post_reply(void *vctx, int32_t rc) {
  AgNativeCtx *c = (AgNativeCtx *)vctx;
  pthread_mutex_lock(&c->mu);
  c->req.rc = rc;
  c->req.has_rep = 1;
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
  /* Serialize callers so the request record & caller stack buffers cannot be overwritten mid-request. */
  pthread_mutex_lock(&g_call_mu);
  pthread_mutex_lock(&g_ctx.mu);
  ag_bridge_publish(REQ_BYTES(&g_ctx), op, a0, a1, a2, (int64_t)(uintptr_t)in_p, in_l, (int64_t)(uintptr_t)out_p, out_c);
  pthread_cond_signal(&g_ctx.cv_req);
  while (!g_ctx.req.has_rep) pthread_cond_wait(&g_ctx.cv_rep, &g_ctx.mu);
  int32_t rc = g_ctx.req.rc;
  pthread_mutex_unlock(&g_ctx.mu);
  pthread_mutex_unlock(&g_call_mu);
  return rc;
}

/* Start the game thread once. A failed step releases what the earlier steps created. */
static int32_t start_locked(void) {
  if (g_ctx.started) return 0;
  if (alien_lib_init() != 0) return -1;
  memset(&g_ctx, 0, sizeof(g_ctx));
  if (pthread_mutex_init(&g_ctx.mu, NULL) != 0) return -1;
  if (pthread_cond_init(&g_ctx.cv_req, NULL) != 0) goto free_mu;
  if (pthread_cond_init(&g_ctx.cv_rep, NULL) != 0) goto free_req;
  if (pthread_create(&g_ctx.th, NULL, game_thread, &g_ctx) != 0) goto free_rep;
  g_ctx.started = 1;
  return 0;
free_rep: pthread_cond_destroy(&g_ctx.cv_rep);
free_req: pthread_cond_destroy(&g_ctx.cv_req);
free_mu: pthread_mutex_destroy(&g_ctx.mu);
  return -1;
}

int32_t ag_bridge_init(int32_t seed, int32_t vw, int32_t vh) {
  pthread_mutex_lock(&g_init_mu);
  int32_t rc = start_locked();
  pthread_mutex_unlock(&g_init_mu);
  return rc != 0 ? rc : call_ag(1, (uint32_t)seed, (uint32_t)vw, (uint32_t)vh, NULL, 0, NULL, 0);
}

int32_t ag_bridge_step(const uint8_t *in_ptr, int32_t in_len, int32_t dt_us) {
  int32_t bad = (int32_t)ag_bridge_buf_ok(in_ptr, in_len, 128);
  return bad ? bad : call_ag(2, (uint32_t)dt_us, 0, 0, in_ptr, in_len, NULL, 0);
}

int32_t ag_bridge_step_ovr(const uint8_t *in_ptr, int32_t in_len,
                           const uint8_t *ovr_ptr, int32_t ovr_len, int32_t dt_us) {
  uint8_t combined[2448];
  int32_t n = (int32_t)ag_bridge_pack_ovr(in_ptr, in_len, ovr_ptr, ovr_len, combined, (int64_t)sizeof(combined));
  if (n < 0) return n;
  if (n == 0) return ag_bridge_step(in_ptr, in_len, dt_us);
  return call_ag(2, (uint32_t)dt_us, (uint32_t)ovr_len, 0, combined, n, NULL, 0);
}

int32_t ag_bridge_render(uint8_t *out_ptr, int32_t out_cap) {
  int32_t bad = (int32_t)ag_bridge_buf_ok(out_ptr, out_cap, INT32_MAX);
  return bad ? bad : call_ag(3, 0, 0, 0, NULL, 0, out_ptr, out_cap);
}
