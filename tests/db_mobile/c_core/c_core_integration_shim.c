/* Thin C11 pthread/barrier/weak-symbol/fork shim for c_core_integration_suite.aln. */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include "adm_core.h"
#include <errno.h>
#include <pthread.h>
#include <signal.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

extern int32_t alien_lib_init(void);
extern int32_t alien_lib_thread_detach(void);
extern int32_t alien_lib_shutdown(void);
extern const char *alien_last_error(void);
extern int64_t adm_profile_level(void);
extern int64_t adm_serve_loop(void *ctx);
extern int64_t alien_ext_bytes_register(const void *base, size_t len, uint64_t owner_tag, uint32_t unmap_mode, uint64_t res_id);
extern int32_t alien_ext_bytes_unpin(int64_t slot_tok);
extern int32_t alien_ext_bytes_revoke(int64_t slot_tok);
extern int32_t alien_ext_bytes_set_va_cap(uint64_t cap_bytes);
__attribute__((weak)) int64_t adm_vec_bind_incarnation_r1(int64_t h, int64_t inc_id);
__attribute__((weak)) int64_t adm_vec_reopen_ext_r1(int64_t h, const void *m, int64_t ml, int64_t tok, void *dst, int64_t cap);

int64_t int_ext_reg(const void *b, size_t n, uint64_t tag, uint32_t um, uint64_t rid) { return alien_ext_bytes_register(b, n, tag, um, rid); }
int32_t int_ext_unpin(int64_t tok) { return alien_ext_bytes_unpin(tok); }
int32_t int_ext_revoke(int64_t tok) { return alien_ext_bytes_revoke(tok); }
int32_t int_ext_set_va_cap(uint64_t cap) { return alien_ext_bytes_set_va_cap(cap); }

int int_has_seal(void) {
#ifdef ADM_HAS_SEAL
    return 1;
#else
    return 0;
#endif
}
int int_has_p2vec_r1(void) { return (adm_vec_reopen_ext_r1 != NULL && adm_vec_bind_incarnation_r1 != NULL) ? 1 : 0; }
int64_t int_vec_bind_r1(int64_t h, int64_t inc_id) { return adm_vec_bind_incarnation_r1 ? adm_vec_bind_incarnation_r1(h, inc_id) : -99; }
int64_t int_vec_reopen_r1(int64_t h, const void *m, int64_t ml, int64_t tok, void *dst, int64_t cap) {
    return adm_vec_reopen_ext_r1 ? adm_vec_reopen_ext_r1(h, m, ml, tok, dst, cap) : -99;
}
static AdmEngineOps g_srv_ops = { alien_lib_init, alien_lib_thread_detach, alien_lib_shutdown, alien_last_error, adm_profile_level, adm_serve_loop };
const AdmEngineOps *int_serve_loop_ops(void) { return &g_srv_ops; }

static int cond_init_mono(pthread_cond_t *cv) {
    pthread_condattr_t attr;
    if (pthread_condattr_init(&attr) != 0) return -1;
#if !defined(__APPLE__)
    if (pthread_condattr_setclock(&attr, CLOCK_MONOTONIC) != 0) {
        pthread_condattr_destroy(&attr);
        return -1;
    }
#endif
    int rc = pthread_cond_init(cv, &attr);
    pthread_condattr_destroy(&attr);
    return rc;
}

static int make_mono_deadline(struct timespec *out, int ms) {
#if !defined(__APPLE__)
    clockid_t clk = CLOCK_MONOTONIC;
#else
    clockid_t clk = CLOCK_REALTIME;
#endif
    if (clock_gettime(clk, out) != 0) return -1;
    out->tv_sec += ms / 1000;
    out->tv_nsec += (long)(ms % 1000) * 1000000L;
    if (out->tv_nsec >= 1000000000L) { out->tv_sec += 1; out->tv_nsec -= 1000000000L; }
    return 0;
}

static int valid_admr_ok(const uint8_t *rb, size_t rl, size_t rcap) {
    return (rb != NULL && rl >= ADM_ADMP_MIN_BYTES && rl <= rcap &&
            memcmp(rb, "ADMR", 4u) == 0 && adm_get_le32(rb + 4) == ADM_ADMP_VERSION &&
            adm_get_le32(rb + 8) == (uint32_t)rl && adm_get_le32(rb + 12) == 0u &&
            adm_get_le32(rb + rl - 4u) == adm_crc32c(rb, rl - 4u)) ? 1 : 0;
}

/* 1. Concurrent durability-lost callback quiescence fence test (monotonic single deadline + partial-start cleanup). */
typedef struct DurFenceCtx {
    pthread_mutex_t mu; pthread_cond_t cv; bool entered, release, early, aborted, timed_out;
    uint64_t *magic; uint64_t obs; AdmDbHandle *db;
} DurFenceCtx;
static void dur_fence_cb(void *u, uint64_t f, uint64_t t) {
    (void)f; (void)t; DurFenceCtx *c = (DurFenceCtx *)u;
    struct timespec dl; int dl_ok = (make_mono_deadline(&dl, 5000) == 0);
    pthread_mutex_lock(&c->mu); c->entered = true; pthread_cond_broadcast(&c->cv);
    if (!dl_ok) { c->timed_out = true; }
    else {
        while (!c->release && !c->aborted) {
            if (pthread_cond_timedwait(&c->cv, &c->mu, &dl) != 0) { c->timed_out = true; break; }
        }
    }
    bool ok = !c->aborted && !c->timed_out && c->magic != NULL;
    uint64_t v = ok ? *(c->magic) : 0u;
    pthread_mutex_unlock(&c->mu);
    c->obs = v;
}
static void *dur_unreg_fn(void *u) {
    DurFenceCtx *c = (DurFenceCtx *)u;
    struct timespec dl; int dl_ok = (make_mono_deadline(&dl, 5000) == 0);
    pthread_mutex_lock(&c->mu);
    if (!dl_ok) { c->timed_out = true; }
    else {
        while (!c->entered && !c->aborted) {
            if (pthread_cond_timedwait(&c->cv, &c->mu, &dl) != 0) { c->timed_out = true; break; }
        }
    }
    bool go = c->entered && !c->aborted && !c->timed_out;
    pthread_mutex_unlock(&c->mu);
    if (!go) return NULL;
    (void)adm_db_set_durability_lost_cb(c->db, NULL, NULL);
    pthread_mutex_lock(&c->mu); if (!c->release) c->early = true;
    if (c->magic != NULL) { *(c->magic) = UINT64_C(0xDEADDEADDEADDEAD); free(c->magic); c->magic = NULL; }
    pthread_mutex_unlock(&c->mu);
    return NULL;
}
static void *dur_rel_fn(void *u) {
    DurFenceCtx *c = (DurFenceCtx *)u;
    struct timespec dl; int dl_ok = (make_mono_deadline(&dl, 5000) == 0);
    pthread_mutex_lock(&c->mu);
    if (!dl_ok) { c->timed_out = true; }
    else {
        while (!c->entered && !c->aborted) {
            if (pthread_cond_timedwait(&c->cv, &c->mu, &dl) != 0) { c->timed_out = true; break; }
        }
    }
    bool go = c->entered && !c->aborted && !c->timed_out;
    pthread_mutex_unlock(&c->mu);
    if (!go) return NULL;
    struct timespec ts = { 0, 25000000L }; nanosleep(&ts, NULL);
    pthread_mutex_lock(&c->mu); c->release = true; pthread_cond_broadcast(&c->cv); pthread_mutex_unlock(&c->mu);
    return NULL;
}
int int_run_dur_fence(AdmShell *sh, AdmDbHandle *pdb, int32_t *out_flush_rc) {
    DurFenceCtx fc; memset(&fc, 0, sizeof(fc));
    if (pthread_mutex_init(&fc.mu, NULL) != 0) return 0;
    if (cond_init_mono(&fc.cv) != 0) { pthread_mutex_destroy(&fc.mu); return 0; }
    fc.magic = (uint64_t *)malloc(sizeof(uint64_t)); fc.db = pdb;
    if (!fc.magic) { pthread_cond_destroy(&fc.cv); pthread_mutex_destroy(&fc.mu); return 0; }
    *(fc.magic) = UINT64_C(0xCAFEBABE12345678);
    int cb_set = (adm_db_set_durability_lost_cb(pdb, dur_fence_cb, &fc) == ADM_OK);
    pthread_t tu, tr; int tu_ok = 0, tr_ok = 0;
    if (cb_set) {
        tu_ok = (pthread_create(&tu, NULL, dur_unreg_fn, &fc) == 0);
        if (tu_ok) tr_ok = (pthread_create(&tr, NULL, dur_rel_fn, &fc) == 0);
    }
    if (!cb_set || !tu_ok || !tr_ok) {
        pthread_mutex_lock(&fc.mu); fc.aborted = true; fc.entered = true; fc.release = true;
        pthread_cond_broadcast(&fc.cv); pthread_mutex_unlock(&fc.mu);
        if (tr_ok) pthread_join(tr, NULL);
        if (tu_ok) pthread_join(tu, NULL);
        if (cb_set) (void)adm_db_set_durability_lost_cb(pdb, NULL, NULL);
        free(fc.magic); pthread_cond_destroy(&fc.cv); pthread_mutex_destroy(&fc.mu);
        return 0;
    }
    AdmStore *st = adm_shell_store(sh);
    st->faults.fail_op = ADM_FAULT_FILE_FLUSH; st->faults.fail_errno = EIO; st->faults.fail_countdown = 0; st->faults.fail_once = true;
    uint64_t fl = 0u; *out_flush_rc = adm_db_flush(pdb, &fl);
    st->faults.fail_op = ADM_FAULT_NONE; st->faults.fail_once = false;
    pthread_mutex_lock(&fc.mu); if (!fc.entered) { fc.aborted = true; fc.release = true; pthread_cond_broadcast(&fc.cv); }
    pthread_mutex_unlock(&fc.mu);
    pthread_join(tr, NULL); pthread_join(tu, NULL);
    (void)adm_db_set_durability_lost_cb(pdb, NULL, NULL);
    int ok = (fc.entered && !fc.early && !fc.aborted && !fc.timed_out && fc.obs == UINT64_C(0xCAFEBABE12345678) && fc.magic == NULL) ? 1 : 0;
    free(fc.magic); pthread_cond_destroy(&fc.cv); pthread_mutex_destroy(&fc.mu);
    return ok;
}

/* 2. Wrong-thread direct shell rejection + self-close durability-loss callback. */
typedef struct WthCtx { AdmShell *sh; AdmDbHandle *db; int32_t rc[3]; } WthCtx;
static void *wth_fn(void *a) {
    WthCtx *c = (WthCtx *)a; uint8_t b[64]; size_t n = 0u;
    c->rc[0] = adm_db_get_pk(c->db, 1, 42, b, sizeof(b), &n);
    c->rc[1] = adm_db_close(c->db); c->rc[2] = adm_shell_destroy(c->sh); return NULL;
}
int int_run_wrong_thread_direct(AdmShell *sh, AdmDbHandle *db, int32_t *out3) {
    WthCtx c = { sh, db, {0, 0, 0} }; pthread_t t;
    if (pthread_create(&t, NULL, wth_fn, &c) != 0) return 0;
    pthread_join(t, NULL); memcpy(out3, c.rc, sizeof(c.rc)); return 1;
}
typedef struct ScCtx { AdmDbHandle *db; int32_t close_rc; int32_t calls; } ScCtx;
static ScCtx g_sc;
static void sc_cb(void *v, uint64_t f, uint64_t t) { (void)f; (void)t; ScCtx *c = (ScCtx *)v; c->calls++; c->close_rc = adm_db_close(c->db); }
int32_t int_set_self_close_cb(AdmDbHandle *db) { g_sc = (ScCtx){ db, 0, 0 }; return adm_db_set_durability_lost_cb(db, sc_cb, &g_sc); }
void int_get_self_close_res(int32_t *out2) { out2[0] = g_sc.calls; out2[1] = g_sc.close_rc; }

/* 3. Concurrent per-handle reader threads using Alien-built ADMQ frame + full ADMR validation. */
typedef struct CrArg { AdmDbHandle *db; const uint8_t *req; size_t rlen; int iters; int errs; } CrArg;
static void *cr_fn(void *v) {
    CrArg *a = (CrArg *)v; uint8_t *rb = (uint8_t *)malloc(65536u);
    if (!rb) { a->errs++; return NULL; }
    for (int i = 0; i < a->iters; i++) {
        size_t rl = 0u;
        if (adm_db_exec_raw(a->db, a->req, a->rlen, rb, 65536u, &rl) != ADM_OK || !valid_admr_ok(rb, rl, 65536u)) a->errs++;
        if ((i % 4) == 0 && adm_db_flush(a->db, NULL) != ADM_OK) a->errs++;
    }
    free(rb); return NULL;
}
int int_run_concurrent_readers(AdmDbHandle *db, const uint8_t *req, size_t rlen, int iters) {
    CrArg a1 = { db, req, rlen, iters, 0 }, a2 = { db, req, rlen, iters, 0 };
    pthread_t t1, t2; int ok1 = (pthread_create(&t1, NULL, cr_fn, &a1) == 0);
    int ok2 = ok1 ? (pthread_create(&t2, NULL, cr_fn, &a2) == 0) : 0;
    if (!ok1 || !ok2) { if (ok1) pthread_join(t1, NULL); return -1; }
    pthread_join(t1, NULL); pthread_join(t2, NULL); return a1.errs + a2.errs;
}

/* 4. Sealed cross-thread write/get/sync/close worker (returns live OP-GET response for Alien oracle). */
typedef struct SxArg {
    AdmDbHandle *db; const uint8_t *wreq; size_t wlen; const uint8_t *greq; size_t glen;
    const uint8_t *admc; size_t admc_len; uint8_t *out_get; size_t out_cap; size_t *out_len; int ok;
} SxArg;
static void *sx_fn(void *v) {
    SxArg *c = (SxArg *)v; uint8_t *rp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES); size_t rl = 0u;
    int ok = (rp != NULL && adm_db_write_raw(c->db, c->wreq, c->wlen, 1, rp, ADM_ADMR_MAX_BYTES, &rl) == ADM_OK &&
              valid_admr_ok(rp, rl, ADM_ADMR_MAX_BYTES) &&
              adm_db_exec_raw(c->db, c->greq, c->glen, rp, ADM_ADMR_MAX_BYTES, &rl) == ADM_OK &&
              valid_admr_ok(rp, rl, ADM_ADMR_MAX_BYTES) && rl <= c->out_cap);
    if (ok) {
        memcpy(c->out_get, rp, rl); *c->out_len = rl;
        uint8_t env[256], pt[128]; size_t en = 0u, pn = 0u;
        ok = (adm_db_sync_seal(c->db, 1, c->admc, c->admc_len, env, sizeof(env), &en) == ADM_OK &&
              adm_db_sync_open(c->db, 1, env, en, pt, sizeof(pt), &pn) == ADM_OK &&
              pn == c->admc_len && memcmp(pt, c->admc, c->admc_len) == 0 && adm_db_close(c->db) == ADM_OK);
    }
    free(rp); c->ok = ok; return NULL;
}
int int_run_seal_xthread(AdmDbHandle *db, const uint8_t *wreq, size_t wlen, const uint8_t *greq, size_t glen,
                         const uint8_t *admc, size_t admc_len, uint8_t *out_get, size_t out_cap, size_t *out_len) {
    if (!out_get || !out_len) return 0;
    *out_len = 0u;
    SxArg a = { db, wreq, wlen, greq, glen, admc, admc_len, out_get, out_cap, out_len, 0 }; pthread_t t;
    if (pthread_create(&t, NULL, sx_fn, &a) != 0) return 0;
    pthread_join(t, NULL); return a.ok;
}

/* 5. Barrier-synchronized p2vec reopen vs raw act=27 short-buffer race (bounded wait + safe abort). */
typedef struct VrCtx {
    AdmDbHandle *db; const char *path; const uint8_t *r27; size_t r27n;
    pthread_mutex_t mu; pthread_cond_t cv; int ready, go, abort; int32_t rc_ro, rc_raw;
} VrCtx;
static void *vr_ro_fn(void *a) {
    VrCtx *c = (VrCtx *)a; struct timespec dl; int dl_ok = (make_mono_deadline(&dl, 5000) == 0);
    pthread_mutex_lock(&c->mu); c->ready++; pthread_cond_broadcast(&c->cv);
    if (!dl_ok) { c->abort = 1; }
    else {
        while (!c->go && !c->abort) { if (pthread_cond_timedwait(&c->cv, &c->mu, &dl) != 0) { c->abort = 1; break; } }
    }
    int go = c->go && !c->abort; pthread_mutex_unlock(&c->mu);
    if (!go) return NULL;
    int64_t l = 0, s = 0; c->rc_ro = adm_db_vec_reopen_file(c->db, 12, 1, c->path, 4194304u, 1u, &l, &s); return NULL;
}
static void *vr_r27_fn(void *a) {
    VrCtx *c = (VrCtx *)a; struct timespec dl; int dl_ok = (make_mono_deadline(&dl, 5000) == 0);
    pthread_mutex_lock(&c->mu); c->ready++; pthread_cond_broadcast(&c->cv);
    if (!dl_ok) { c->abort = 1; }
    else {
        while (!c->go && !c->abort) { if (pthread_cond_timedwait(&c->cv, &c->mu, &dl) != 0) { c->abort = 1; break; } }
    }
    int go = c->go && !c->abort; pthread_mutex_unlock(&c->mu);
    if (!go) return NULL;
    uint8_t ty[8]; size_t on = 0u; c->rc_raw = adm_db_exec_raw(c->db, c->r27, c->r27n, ty, 8u, &on); return NULL;
}
int int_run_p2vec_race(AdmDbHandle *db, const char *path, const uint8_t *r27, size_t r27n, int32_t *out2) {
    VrCtx c = { .db = db, .path = path, .r27 = r27, .r27n = r27n };
    if (pthread_mutex_init(&c.mu, NULL) != 0) return 0;
    if (cond_init_mono(&c.cv) != 0) { pthread_mutex_destroy(&c.mu); return 0; }
    pthread_t ta, tb; int oka = (pthread_create(&ta, NULL, vr_ro_fn, &c) == 0);
    int okb = oka ? (pthread_create(&tb, NULL, vr_r27_fn, &c) == 0) : 0;
    if (!oka || !okb) {
        pthread_mutex_lock(&c.mu); c.abort = 1; c.go = 1; pthread_cond_broadcast(&c.cv); pthread_mutex_unlock(&c.mu);
        if (oka) pthread_join(ta, NULL);
        pthread_cond_destroy(&c.cv); pthread_mutex_destroy(&c.mu); return 0;
    }
    struct timespec dl; int dl_ok = (make_mono_deadline(&dl, 5000) == 0);
    pthread_mutex_lock(&c.mu);
    if (!dl_ok) { c.abort = 1; }
    else {
        while (c.ready < 2 && !c.abort) { if (pthread_cond_timedwait(&c.cv, &c.mu, &dl) != 0) { c.abort = 1; break; } }
    }
    if (!c.abort) c.go = 1;
    pthread_cond_broadcast(&c.cv); pthread_mutex_unlock(&c.mu);
    pthread_join(ta, NULL); pthread_join(tb, NULL);
    pthread_cond_destroy(&c.cv); pthread_mutex_destroy(&c.mu);
    out2[0] = c.rc_ro; out2[1] = c.rc_raw; return c.abort ? 0 : 1;
}

/* 6. Post-flush checkpoint callback bridge (Alien callback for mutations; monotonic barrier for busy race). */
typedef void (*IntTamperCb)(int32_t ed_fd, const char *seg_name, void *user);
typedef struct Tctx { int mode; IntTamperCb cb; void *user; pthread_mutex_t mu; pthread_cond_t cv; bool entered, release, timed_out; } Tctx;
static Tctx g_tctx;
static void tamper_hook(AdmDbHandle *h, const char *sn, void *vc) {
    Tctx *c = (Tctx *)vc; if (!c || !h || !sn) return;
    if (c->mode == 4) {
        struct timespec dl; int dl_ok = (make_mono_deadline(&dl, 5000) == 0);
        pthread_mutex_lock(&c->mu); c->entered = true; pthread_cond_signal(&c->cv);
        if (!dl_ok) { c->timed_out = true; }
        else {
            while (!c->release) { if (pthread_cond_timedwait(&c->cv, &c->mu, &dl) != 0) { c->timed_out = true; break; } }
        }
        pthread_mutex_unlock(&c->mu); return;
    }
    if (c->cb) { AdmStoreHandle *s = adm_db_store_handle(h); c->cb((s && s->ed_fd >= 0) ? s->ed_fd : -1, sn, c->user); }
}
void int_set_tamper_cb(IntTamperCb cb, void *user) {
    memset(&g_tctx, 0, sizeof(g_tctx)); g_tctx.mode = 0; g_tctx.cb = cb; g_tctx.user = user;
    adm_test_set_ckpt_post_flush_hook(cb ? tamper_hook : NULL, cb ? &g_tctx : NULL);
}
void *int_get_tamper_user(void) { return g_tctx.user; }
void int_clear_tamper_hook(void) { g_tctx.cb = NULL; adm_test_set_ckpt_post_flush_hook(NULL, NULL); }

typedef struct BusyArg { AdmDbHandle *db; int32_t rc; } BusyArg;
static void *busy_ckpt_fn(void *v) {
    BusyArg *a = (BusyArg *)v; uint8_t *rb = (uint8_t *)malloc(262144u); size_t rl = 0u;
    a->rc = rb ? adm_db_maintain_checkpoint(a->db, rb, 262144u, &rl) : ADM_ERR_IO;
    free(rb); return NULL;
}
int int_run_busy_ckpt_race(AdmDbHandle *db, int32_t *out2) {
    memset(&g_tctx, 0, sizeof(g_tctx)); g_tctx.mode = 4;
    if (pthread_mutex_init(&g_tctx.mu, NULL) != 0) return 0;
    if (cond_init_mono(&g_tctx.cv) != 0) { pthread_mutex_destroy(&g_tctx.mu); return 0; }
    adm_test_set_ckpt_post_flush_hook(tamper_hook, &g_tctx);
    BusyArg ta = { db, -999 }; pthread_t ct;
    if (pthread_create(&ct, NULL, busy_ckpt_fn, &ta) != 0) {
        adm_test_set_ckpt_post_flush_hook(NULL, NULL);
        pthread_cond_destroy(&g_tctx.cv); pthread_mutex_destroy(&g_tctx.mu); return 0;
    }
    struct timespec dl; int dl_ok = (make_mono_deadline(&dl, 5000) == 0);
    pthread_mutex_lock(&g_tctx.mu);
    if (!dl_ok) { g_tctx.timed_out = true; }
    else {
        while (!g_tctx.entered) { if (pthread_cond_timedwait(&g_tctx.cv, &g_tctx.mu, &dl) != 0) { g_tctx.timed_out = true; break; } }
    }
    int entered = g_tctx.entered ? 1 : 0;
    pthread_mutex_unlock(&g_tctx.mu);
    out2[0] = entered ? adm_db_set_seg_format(db, 1) : -999;
    pthread_mutex_lock(&g_tctx.mu); g_tctx.release = true; pthread_cond_signal(&g_tctx.cv); pthread_mutex_unlock(&g_tctx.mu);
    pthread_join(ct, NULL); adm_test_set_ckpt_post_flush_hook(NULL, NULL);
    int ok = (entered && !g_tctx.timed_out) ? 1 : 0;
    pthread_cond_destroy(&g_tctx.cv); pthread_mutex_destroy(&g_tctx.mu);
    out2[1] = ta.rc; return ok;
}

/* 7. Fork child holding cross-process flock until SIGKILL (interceptable non-positive PID guard + handshake reap). */
typedef int (*IntKillFn)(pid_t pid, int sig);
typedef pid_t (*IntWaitpidFn)(pid_t pid, int *ws);
static pid_t waitpid_eintr_local(pid_t pid, int *ws) {
    pid_t r; do { r = waitpid(pid, ws, 0); } while (r < 0 && errno == EINTR);
    return r;
}
static int g_mock_kill_calls = 0, g_mock_wait_calls = 0;
static int mock_kill_trap(pid_t pid, int sig) { (void)pid; (void)sig; g_mock_kill_calls++; return -1; }
static pid_t mock_wait_trap(pid_t pid, int *ws) { (void)pid; if (ws) *ws = 0; g_mock_wait_calls++; return -1; }
static int int_kill_and_wait_with(int32_t pid, IntKillFn kfn, IntWaitpidFn wfn) {
    if (pid <= 0 || !kfn || !wfn) return -1;
    if (kfn((pid_t)pid, SIGKILL) != 0) return -1;
    int ws = 0;
    return (wfn((pid_t)pid, &ws) == (pid_t)pid && WIFSIGNALED(ws) && WTERMSIG(ws) == SIGKILL) ? 0 : -1;
}
int int_fork_flock_holder(const char *root, const char *tmpdir, const char *db_name, int32_t *out_pid) {
    if (!out_pid) return 0;
    *out_pid = -1;
    int pfd[2]; if (pipe(pfd) != 0) return 0;
    pid_t pid = fork();
    if (pid == 0) {
        close(pfd[0]); AdmStore st; if (adm_store_init(&st, root, tmpdir) != ADM_OK) _exit(2);
        st.faults.override_class = ADM_DUR_CLASS_POWER; AdmStoreHandle h; AdmStoreOpenOpts oo = {true, false};
        if (adm_store_open_edition(&st, db_name, &oo, &h) != ADM_OK) _exit(3);
        char r = 'R'; ssize_t wn = write(pfd[1], &r, 1u); (void)wn; close(pfd[1]); for (;;) pause();
    }
    close(pfd[1]); if (pid < 0) { close(pfd[0]); return 0; }
    char r = 0; ssize_t rn;
    do { rn = read(pfd[0], &r, 1u); } while (rn < 0 && errno == EINTR);
    close(pfd[0]);
    if (rn != 1 || r != 'R') {
        int ws = 0; (void)kill(pid, SIGKILL); (void)waitpid_eintr_local(pid, &ws);
        return 0;
    }
    *out_pid = (int32_t)pid; return 1;
}
int int_kill_and_wait_sigkill(int32_t pid) {
    return (int_kill_and_wait_with(pid, kill, waitpid_eintr_local) == 0) ? 1 : 0;
}
int int_kill_and_wait_selftest(int32_t pid, int32_t *out_kcalls, int32_t *out_wcalls) {
    g_mock_kill_calls = 0; g_mock_wait_calls = 0;
    int rc = int_kill_and_wait_with(pid, mock_kill_trap, mock_wait_trap);
    if (out_kcalls) *out_kcalls = g_mock_kill_calls;
    if (out_wcalls) *out_wcalls = g_mock_wait_calls;
    return rc;
}
