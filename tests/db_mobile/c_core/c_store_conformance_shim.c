/* Thin C11 mock-engine foreign-thread pump and mt4 pthread runner for c_store_conformance_suite.aln. */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include "adm_core.h"
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

#define CONF_MOCK_SLOTS 24
typedef struct MockResp { uint8_t *data; size_t len; } MockResp;
static MockResp g_op_resp[CONF_MOCK_SLOTS]; /* 0..6:ops 1..6/67/68 7:default 8..15:op70 gens 16..20:tag-31..34,5A */
static size_t g_op70_idx = 0u;
static AdmDbHandle *g_cancel_on_mpub_db = NULL;
static bool g_mock_trap_next = false;
static const char *g_mock_err = NULL;
static bool g_mock_read_ovr = false;
static int64_t g_mock_read_ovr_rc = 0;

void conf_set_mock_resp(int idx, const uint8_t *buf, size_t len) {
    if (idx < 0 || idx >= CONF_MOCK_SLOTS) return;
    free(g_op_resp[idx].data); g_op_resp[idx].data = NULL; g_op_resp[idx].len = 0u;
    if (buf && len > 0u) {
        g_op_resp[idx].data = (uint8_t *)malloc(len);
        if (g_op_resp[idx].data) { memcpy(g_op_resp[idx].data, buf, len); g_op_resp[idx].len = len; }
    }
}
void conf_reset_mock_resps(void) {
    for (int i = 0; i < CONF_MOCK_SLOTS; i++) { free(g_op_resp[i].data); g_op_resp[i].data = NULL; g_op_resp[i].len = 0u; }
    g_op70_idx = 0u; g_cancel_on_mpub_db = NULL; g_mock_trap_next = false; g_mock_read_ovr = false;
}
void conf_set_cancel_db(AdmDbHandle *db) { g_cancel_on_mpub_db = db; }
int conf_cancel_db_cleared(void) { return g_cancel_on_mpub_db == NULL ? 1 : 0; }
void conf_set_trap_next(int v) { g_mock_trap_next = (v != 0); }
void conf_set_read_override(int64_t rc) { g_mock_read_ovr_rc = rc; g_mock_read_ovr = true; }

static int32_t mock_init(void) { g_mock_err = NULL; return 0; }
static int32_t mock_detach(void) { return 0; }
static int32_t mock_shutdown(void) { return 0; }
static const char *mock_last_error(void) { return g_mock_err; }
static int64_t mock_profile(void) { return 1; }

typedef struct MSlot { bool used, pend; uint8_t *buf; size_t len, cap; } MSlot;
static int slot_copy(MSlot *s, const uint8_t *src, size_t n) {
    if (!src || n == 0u) return 0;
    if (n > s->cap) { uint8_t *nb = (uint8_t *)realloc(s->buf, n); if (!nb) return 0; s->buf = nb; s->cap = n; }
    memcpy(s->buf, src, n); s->len = n; return 1;
}
static int64_t mock_serve_loop(void *ctx) {
    uint8_t cmd[24]; MSlot sl[16]; memset(sl, 0, sizeof(sl)); int64_t nh = 1;
    while (adm_host_wait_cmd(ctx, cmd) != 0) {
        int64_t op = (int64_t)adm_get_le64(cmd), h = (int64_t)adm_get_le64(cmd + 8), n = (int64_t)adm_get_le64(cmd + 16);
        size_t i = (size_t)((uint64_t)h % 16u);
        if (op == ADM_CMD_OPEN) { int64_t id = nh++; sl[id % 16].used = true; sl[id % 16].pend = false; adm_host_post_reply(ctx, id); }
        else if (op == ADM_CMD_EXEC) {
            if (g_mock_trap_next) { g_mock_err = "simulated alien trap"; break; }
            if (sl[i].pend) { adm_host_post_reply(ctx, ADM_ABI_ERR_RESP_PENDING); continue; }
            const uint8_t *req = (const uint8_t *)adm_host_cmd_ptr(ctx);
            uint32_t rop = (req && n >= 16) ? adm_get_le32(req + 12) : 0u;
            int idx = -1;
            if (rop >= 1u && rop <= 4u) idx = (int)(rop - 1u);
            else if (rop == 5u || rop == 67u) idx = 4;
            else if (rop == 6u) idx = 5;
            else if (rop == 68u) {
                if (g_cancel_on_mpub_db) { AdmDbHandle *c = g_cancel_on_mpub_db; g_cancel_on_mpub_db = NULL; adm_db_request_ckpt_cancel(c); }
                idx = 6;
            } else if (rop == 70u) { idx = 8 + (int)(g_op70_idx % 8u); g_op70_idx++; }
            else {
                uint8_t fill = (req && n >= 17) ? req[16] : 0u;
                if (fill >= 0x31u && fill <= 0x34u) idx = 16 + (int)(fill - 0x31u);
                else if (fill == 0x5Au) idx = 20;
                else idx = 7;
            }
            if (!slot_copy(&sl[i], g_op_resp[idx].data, g_op_resp[idx].len)) { g_mock_err = "mock resp missing"; break; }
            sl[i].pend = true; adm_host_post_reply(ctx, (int64_t)sl[i].len);
        } else if (op == ADM_CMD_READ) {
            if (g_mock_read_ovr) { int64_t r = g_mock_read_ovr_rc; g_mock_read_ovr = false; adm_host_post_reply(ctx, r); continue; }
            if (!sl[i].pend) { adm_host_post_reply(ctx, ADM_ABI_ERR_NO_RESP); continue; }
            if (n < (int64_t)sl[i].len) { adm_host_post_reply(ctx, -(int64_t)sl[i].len); continue; }
            uint8_t *dst = (uint8_t *)adm_host_cmd_ptr(ctx);
            if (dst && sl[i].len > 0u) memcpy(dst, sl[i].buf, sl[i].len);
            sl[i].pend = false; adm_host_post_reply(ctx, (int64_t)sl[i].len);
        } else if (op == ADM_CMD_CLOSE) { sl[i].used = false; sl[i].pend = false; adm_host_post_reply(ctx, 0); }
        else if (op == ADM_CMD_SHUTDOWN) { adm_host_post_reply(ctx, 0); break; }
    }
    for (size_t i = 0; i < 16; i++) free(sl[i].buf);
    return 0;
}

static AdmEngineOps g_mock_ops = {mock_init, mock_detach, mock_shutdown, mock_last_error, mock_profile, mock_serve_loop};
const AdmEngineOps *conf_mock_ops(void) { return &g_mock_ops; }

typedef struct MtArg { AdmDbHandle *db; const uint8_t *req; size_t rlen; uint8_t tag; int ok; } MtArg;
static void *mt_worker(void *v) {
    MtArg *a = (MtArg *)v; a->ok = 1; uint8_t resp[256];
    for (int i = 0; i < 32; i++) {
        size_t rl = 0u;
        if (adm_db_exec_raw(a->db, a->req, a->rlen, resp, sizeof(resp), &rl) != ADM_OK ||
            rl < ADM_ADMP_MIN_BYTES || rl > sizeof(resp) || rl < 69u ||
            memcmp(resp, "ADMR", 4u) != 0 || adm_get_le32(resp + 4) != ADM_ADMP_VERSION ||
            adm_get_le32(resp + 8) != (uint32_t)rl || adm_get_le32(resp + 12) != 0u ||
            adm_get_le32(resp + rl - 4u) != adm_crc32c(resp, rl - 4u) ||
            resp[21] != a->tag) { a->ok = 0; return NULL; }
    }
    return NULL;
}
int conf_run_mt4(AdmDbHandle *d0, const uint8_t *r0, AdmDbHandle *d1, const uint8_t *r1,
                 AdmDbHandle *d2, const uint8_t *r2, AdmDbHandle *d3, const uint8_t *r3, size_t rlen) {
    pthread_t th[4];
    MtArg a[4] = {{d0, r0, rlen, 0x31u, 0}, {d1, r1, rlen, 0x32u, 0}, {d2, r2, rlen, 0x33u, 0}, {d3, r3, rlen, 0x34u, 0}};
    int started = 0;
    for (int i = 0; i < 4; i++) {
        if (pthread_create(&th[i], NULL, mt_worker, &a[i]) != 0) break;
        started++;
    }
    int ok = (started == 4) ? 1 : 0;
    for (int i = 0; i < started; i++) { pthread_join(th[i], NULL); if (!a[i].ok) ok = 0; }
    return ok;
}
static void dur_lost_cb(void *ctx, uint64_t f, uint64_t t) { uint64_t *r = (uint64_t *)ctx; r[0]++; r[1] = f; r[2] = t; }
int32_t conf_set_dur_lost_cb(AdmDbHandle *db, uint64_t *rec3) { return adm_db_set_durability_lost_cb(db, dur_lost_cb, rec3); }
