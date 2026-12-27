/* adm_core.c with access to its static functions and private structs for r2_mmap_whitebox_suite.aln. The two engine stubs run on
 * the engine's thread, which is foreign to the suite's Alien runtime. */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include "adm_core.c"

typedef int64_t (*AttachFn)(int64_t, const void *, int64_t, int64_t, void *, int64_t);
static AttachFn g_real_ckpt_attach, g_real_load_ext;

/* 0, 1 calls of the checkpoint attach and of the load; 2, 3 address and length of a fake reply (0: none); 4 loads that get it. */
static int64_t g_w[5];
int64_t *r2wb_words(void) { return g_w; }

static int64_t fake_reply(void *dst, int64_t cap) {
    if (cap < g_w[3]) return -1;
    memcpy(dst, (const void *)(intptr_t)g_w[2], (size_t)g_w[3]);
    return g_w[3];
}
static int64_t stub_ckpt_attach(int64_t h, const void *np, int64_t nl, int64_t tok, void *dst, int64_t cap) {
    g_w[0]++;
    return g_w[3] > 0 ? fake_reply(dst, cap) : g_real_ckpt_attach(h, np, nl, tok, dst, cap);
}
static int64_t stub_load_ext(int64_t h, const void *np, int64_t nl, int64_t tok, void *dst, int64_t cap) {
    g_w[1]++;
    if (g_w[3] > 0 && g_w[4] > 0) { g_w[4]--; return fake_reply(dst, cap); }
    return g_real_load_ext(h, np, nl, tok, dst, cap);
}

int32_t r2wb_map_admr_status(uint32_t s) { return map_admr_status(s); }
bool r2wb_sh_use_r1_direct(const AdmShell *sh) { return sh->use_r1_direct; }
void r2wb_sh_set_trapped(AdmShell *sh, bool v) { sh->trapped = v; }
void r2wb_sh_install_stubs(AdmShell *sh) {
    g_real_ckpt_attach = sh->r1_ckpt_attach_ext; g_real_load_ext = sh->r1_load_ext;
    sh->r1_ckpt_attach_ext = stub_ckpt_attach; sh->r1_load_ext = stub_load_ext;
}

/* Fills the table of mapped segments with fake entries; returns its capacity. The restore brings the real
 * ones back; it must not follow a failed fill, which returns 0. */
static AdmMappedSegEntry g_saved[ADM_MAX_SEG_META];
static uint32_t g_saved_n;
uint32_t r2wb_fill_table(AdmDbHandle *db) {
    uint32_t n = db->mapped_seg_count;
    if (n > ADM_MAX_SEG_META) return 0;
    for (uint32_t i = 0; i < n; i++) g_saved[i] = db->mapped_segs[i];
    g_saved_n = n;
    if (!db_ensure_mapped_cap(db, ADM_MAX_SEG_META)) return 0;
    for (uint32_t i = n; i < ADM_MAX_SEG_META; i++) {
        snprintf(db->mapped_segs[i].name, sizeof(db->mapped_segs[i].name), "zz-wb-fake-%u.adms", i);
        db->mapped_segs[i].slot_tok = INT64_C(0x7fff000000) + (int64_t)i;
    }
    db->mapped_seg_count = ADM_MAX_SEG_META;
    return ADM_MAX_SEG_META;
}
void r2wb_restore_table(AdmDbHandle *db) {
    db->mapped_seg_count = g_saved_n;
    for (uint32_t i = 0; i < g_saved_n; i++) db->mapped_segs[i] = g_saved[i];
}
