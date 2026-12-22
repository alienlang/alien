/* Thin white-box accessor shim for r2_mmap_whitebox_suite.aln (exposes static adm_core.c internals). */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include "adm_core.c"

static int64_t (*g_real_ckpt_attach)(int64_t, const void *, int64_t, int64_t, void *, int64_t);
static int64_t (*g_real_load_ext)(int64_t, const void *, int64_t, int64_t, void *, int64_t);
static int g_ckpt_calls = 0, g_load_calls = 0, g_load_fake_left = 0;
static uint8_t g_fake_frame[64];
static size_t g_fake_len = 0u;
static uint32_t g_p4_save_n = 0u;
static char g_p4_save_names[ADM_MAX_SEG_META][64];
static int64_t g_p4_save_toks[ADM_MAX_SEG_META];

static int64_t copy_fake_reply(void *dst, int64_t cap) {
    if (g_fake_len == 0u || cap < (int64_t)g_fake_len) return -1;
    memcpy(dst, g_fake_frame, g_fake_len);
    return (int64_t)g_fake_len;
}

static int64_t stub_ckpt_attach(int64_t h, const void *np, int64_t nl, int64_t tok, void *dst, int64_t cap) {
    g_ckpt_calls++;
    return (g_fake_len > 0u) ? copy_fake_reply(dst, cap) : g_real_ckpt_attach(h, np, nl, tok, dst, cap);
}

static int64_t stub_load_ext(int64_t h, const void *np, int64_t nl, int64_t tok, void *dst, int64_t cap) {
    g_load_calls++;
    if (g_fake_len > 0u && g_load_fake_left > 0) { g_load_fake_left--; return copy_fake_reply(dst, cap); }
    return g_real_load_ext(h, np, nl, tok, dst, cap);
}

int32_t r2wb_map_admr_status(uint32_t s) { return map_admr_status(s); }
int32_t r2wb_sh_use_r1_direct(const AdmShell *sh) { return (sh && sh->use_r1_direct) ? 1 : 0; }
void r2wb_sh_install_stubs(AdmShell *sh) {
    g_real_ckpt_attach = sh->r1_ckpt_attach_ext; g_real_load_ext = sh->r1_load_ext;
    sh->r1_ckpt_attach_ext = stub_ckpt_attach; sh->r1_load_ext = stub_load_ext;
}
void r2wb_set_fake_frame(const uint8_t *buf, size_t len, int32_t load_left) {
    g_fake_len = (buf != NULL && len > 0u && len <= sizeof(g_fake_frame)) ? len : 0u;
    if (g_fake_len > 0u) memcpy(g_fake_frame, buf, g_fake_len);
    g_load_fake_left = load_left;
}
void r2wb_reset_calls(void) { g_ckpt_calls = 0; g_load_calls = 0; }
int32_t r2wb_ckpt_calls(void) { return g_ckpt_calls; }
int32_t r2wb_load_calls(void) { return g_load_calls; }
void r2wb_sh_set_trapped(AdmShell *sh, int32_t v) { sh->trapped = (v != 0); }
uint32_t r2wb_max_seg_meta(void) { return ADM_MAX_SEG_META; }
uint32_t r2wb_db_mapped_count(const AdmDbHandle *db) { return db->mapped_seg_count; }

int32_t r2wb_p4_fill_table(AdmDbHandle *db) {
    g_p4_save_n = db->mapped_seg_count;
    for (uint32_t i = 0; i < g_p4_save_n; i++) {
        memcpy(g_p4_save_names[i], db->mapped_segs[i].name, 64u);
        g_p4_save_toks[i] = db->mapped_segs[i].slot_tok;
    }
    if (!db_ensure_mapped_cap(db, ADM_MAX_SEG_META)) return 0;
    for (uint32_t i = g_p4_save_n; i < ADM_MAX_SEG_META; i++) {
        snprintf(db->mapped_segs[i].name, sizeof(db->mapped_segs[i].name), "zz-wb-fake-%u.adms", i);
        db->mapped_segs[i].slot_tok = INT64_C(0x7fff000000) + (int64_t)i;
    }
    db->mapped_seg_count = ADM_MAX_SEG_META;
    return 1;
}

void r2wb_p4_restore_table(AdmDbHandle *db) {
    db->mapped_seg_count = g_p4_save_n;
    for (uint32_t i = 0; i < g_p4_save_n; i++) {
        memcpy(db->mapped_segs[i].name, g_p4_save_names[i], 64u);
        db->mapped_segs[i].slot_tok = g_p4_save_toks[i];
    }
}
