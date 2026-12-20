/* examples/alien_os/desktop_hw/desktop_hw_guest_internal.h -- Internal Ring-0/Ring-3 guest declarations */
#ifndef DESKTOP_HW_GUEST_INTERNAL_H
#define DESKTOP_HW_GUEST_INTERNAL_H

#include <stddef.h>
#include <stdint.h>

#include "desktop_hw_abi.h"

/* ---- Freestanding Alien-compiled Ring-0 decision, compositor & strip kernels (desktop_hw_leaves.o) ---- */
extern int64_t dhw_aln_ptr_route(const uint8_t *args, uint64_t args_len);
extern int64_t dhw_aln_layer_allowed(int64_t kind, int64_t layer, int64_t holder, int64_t quarantined);
extern int64_t dhw_aln_burn_allowed(const uint8_t *args, uint64_t args_len);
extern int64_t dhw_aln_dag_acquire_ok(int64_t held_max_rank, int64_t hal_held, int64_t next_lock);
extern int64_t dhw_aln_commit_check(const uint8_t *args, uint64_t args_len);
extern int64_t dhw_aln_app_fill_rect(uint8_t *fb, uint64_t fb_len, const uint8_t *args, uint64_t args_len);
extern int64_t dhw_aln_app_blit(uint8_t *fb, uint64_t fb_len, const uint8_t *src, uint64_t src_len,
                                const uint8_t *args, uint64_t args_len);
extern int64_t dhw_aln_app_dim_blank(uint8_t *fb, uint64_t fb_len, int64_t mode);
extern int64_t dhw_aln_draw_text_app(uint8_t *fb, uint64_t fb_len, const uint8_t *targs, uint64_t targs_len,
                                     const uint8_t *font, uint64_t font_len);
extern int64_t dhw_aln_paint_strip(uint8_t *fb, uint64_t fb_len, const uint8_t *state, uint64_t state_len,
                                   const uint8_t *font, uint64_t font_len);
extern int64_t dhw_aln_verify_strip(const uint8_t *fb, uint64_t fb_len, uint8_t *state, uint64_t state_len,
                                    const uint8_t *font, uint64_t font_len);

/* ---- Freestanding Alien-compiled Ring-0 SHA-256, FNV-52, TPM/Blk & Scenario leaves ---- */
extern int64_t dhw_aln_fnv52(const uint8_t *px, uint64_t px_len);
extern int64_t dhw_aln_count_app_nonblack(const uint8_t *fb, uint64_t fb_len);
extern int64_t dhw_aln_ct_memeq(const uint8_t *a, uint64_t a_len, const uint8_t *b, uint64_t b_len);
extern int64_t dhw_aln_fill_still(uint8_t *buf, uint64_t buf_len);
extern int64_t dhw_aln_tpm_build_cmd(uint8_t *cmd, uint64_t cmd_len, const uint8_t *data, uint64_t data_len,
                                     int64_t kind_meta, int64_t handle);
extern int64_t dhw_aln_tpm_parse_read(const uint8_t *rsp, uint64_t rsp_len, uint8_t *out, uint64_t out_len,
                                      int64_t rlen, int64_t want_len);
extern int64_t dhw_aln_blk_build_man(uint8_t *sec, uint64_t sec_len, const uint8_t *still, uint64_t still_len,
                                     uint8_t *scr, uint64_t scr_len);
extern int64_t dhw_aln_blk_verify_man(const uint8_t *sec, uint64_t sec_len, const uint8_t *tpm_dig,
                                      uint64_t tpm_dig_len, uint8_t *scr, uint64_t scr_len);
extern int64_t dhw_aln_init_user_pt(uint8_t *slab, uint64_t slab_len, const uint8_t *args, uint64_t args_len);
extern int64_t dhw_aln_init_kern_pt(uint8_t *slab, uint64_t slab_len, int64_t slab_pa);
extern int64_t dhw_aln_slices_disjoint(int64_t a_ptr, int64_t a_len, int64_t b_ptr, int64_t b_len);
extern int64_t dhw_aln_init_gdt_tss(uint8_t *gdt, uint64_t gn, uint8_t *tss, uint64_t tn,
                                    int64_t tss_pa, int64_t rsp0);
extern int64_t dhw_aln_init_idt(uint8_t *idt, uint64_t in_len, const uint8_t *args, uint64_t an);
extern int64_t dhw_aln_init_font(uint8_t *font, uint64_t font_len);
extern int64_t dhw_aln_pack_strip_preset(uint8_t *state, uint64_t state_len, int64_t preset);
extern int64_t dhw_aln_emit_desktop_ops(uint8_t *ops, uint64_t ops_len, int64_t part);
extern int64_t dhw_aln_emit_consent_ops(uint8_t *ops, uint64_t ops_len, int64_t granted);
extern int64_t dhw_aln_test_custody_disjoint(int64_t st_pa);
extern int64_t dhw_aln_tpm_rsp_hdr(const uint8_t *hdr, uint64_t hdr_len, uint8_t *info, uint64_t info_len);
extern int64_t dhw_aln_tpm_parse_read_u64(const uint8_t *rsp, uint64_t rsp_len, uint8_t *out_val,
                                          uint64_t out_len, int64_t rlen);
extern int64_t dhw_aln_blk_verify_payload(const uint8_t *read_buf, uint64_t rb_len,
                                          const uint8_t *man_pay_sha, uint64_t sha_len,
                                          uint8_t *scr, uint64_t scr_len);
extern int64_t dhw_aln_lock_barrier_eval(const uint8_t *args, uint64_t args_len,
                                         uint8_t *bargs, uint64_t bargs_len);
extern int64_t dhw_aln_init_r3_ctx(uint8_t *ctx, uint64_t ctx_len, const uint8_t *args, uint64_t args_len);
extern int64_t dhw_aln_prep_ui_commit(const uint8_t *ctx, uint64_t ctx_len,
                                      const uint8_t *tf, uint64_t tf_len,
                                      uint8_t *out, uint64_t out_len);
extern int64_t dhw_aln_check_dev_probe(const uint8_t *probe, uint64_t probe_len);
extern int64_t dhw_aln_fmt_core(uint8_t *buf, uint64_t buf_len, const uint8_t *vals, uint64_t vals_len, int64_t kind);
extern int64_t dhw_aln_fmt_ef(uint8_t *buf, uint64_t buf_len, const uint8_t *vals, uint64_t vals_len, int64_t kind);
extern int64_t dhw_aln_fmt_gh(uint8_t *buf, uint64_t buf_len, const uint8_t *vals, uint64_t vals_len, int64_t kind);
extern int64_t dhw_aln_scen_b_step(uint8_t *st, uint64_t st_len, const uint8_t *ev, uint64_t ev_len);
extern int64_t dhw_aln_scen_d_step(uint8_t *st, uint64_t st_len, const uint8_t *ev, uint64_t ev_len,
                                   uint8_t *scr, uint64_t scr_len);
extern int64_t dhw_aln_scen_e_check_run(const uint8_t *ctx, uint64_t ctx_len,
                                        int64_t rc, int64_t kind, int64_t extra);
extern int64_t dhw_aln_scen_e_eval(const uint8_t *in, uint64_t in_len, uint8_t *out, uint64_t out_len);
extern int64_t dhw_aln_scen_f_step(uint8_t *st, uint64_t st_len, const uint8_t *ev, uint64_t ev_len,
                                   uint8_t *pargs, uint64_t pargs_len);
extern int64_t dhw_aln_scen_g_vec(uint8_t *out, uint64_t out_len, int64_t group, int64_t idx);
extern int64_t dhw_aln_scen_i_lock(uint8_t *st, uint64_t st_len, int64_t new_sak);
extern int64_t dhw_aln_scen_i_step(uint8_t *st, uint64_t st_len, const uint8_t *ev, uint64_t ev_len,
                                   uint8_t *scr, uint64_t scr_len);

/* ---- Hardware Ring-0 / Ring-3 Isolation Structures ---- */
typedef struct {
    uint64_t saved_r0_rsp;
    uint64_t saved_r0_rbp;
    uint64_t saved_r0_rbx;
    uint64_t saved_r0_r12;
    uint64_t saved_r0_r13;
    uint64_t saved_r0_r14;
    uint64_t saved_r0_r15;
    uint64_t saved_r0_rflags;
    uint64_t kernel_cr3;
    uint64_t app_cr3;
    uint64_t app_surf_gpa;
    uint64_t app_stack_gpa;
    uint32_t clip_x;
    uint32_t clip_y;
    uint32_t clip_w;
    uint32_t clip_h;
    uint32_t commit_blocked;
    uint32_t active_dom;
    uint32_t active_slot;
    uint32_t exited_clean;
    uint32_t faulted;
    uint32_t fault_vec;
    uint64_t fault_cr2;
    uint64_t fault_err;
    uint64_t fault_rip;
    uint32_t commit_count;
    uint32_t commit_rejects;
    uint32_t app_exit_code;
    uint32_t r0_df_nonzero;
    uint64_t frame_seq;
} DhwRing3Ctx;

_Static_assert(offsetof(DhwRing3Ctx, saved_r0_rsp) == 0 &&
               offsetof(DhwRing3Ctx, saved_r0_rflags) == 56 &&
               offsetof(DhwRing3Ctx, kernel_cr3) == 64 &&
               offsetof(DhwRing3Ctx, app_cr3) == 72 &&
               offsetof(DhwRing3Ctx, app_surf_gpa) == 80 &&
               offsetof(DhwRing3Ctx, app_stack_gpa) == 88 &&
               offsetof(DhwRing3Ctx, clip_x) == 96 &&
               offsetof(DhwRing3Ctx, clip_h) == 108 &&
               offsetof(DhwRing3Ctx, commit_blocked) == 112 &&
               offsetof(DhwRing3Ctx, active_dom) == 116 &&
               offsetof(DhwRing3Ctx, active_slot) == 120 &&
               offsetof(DhwRing3Ctx, exited_clean) == 124 &&
               offsetof(DhwRing3Ctx, faulted) == 128 &&
               offsetof(DhwRing3Ctx, fault_vec) == 132 &&
               offsetof(DhwRing3Ctx, fault_cr2) == 136 &&
               offsetof(DhwRing3Ctx, fault_err) == 144 &&
               offsetof(DhwRing3Ctx, commit_count) == 160 &&
               offsetof(DhwRing3Ctx, app_exit_code) == 168 &&
               offsetof(DhwRing3Ctx, r0_df_nonzero) == 172 &&
               offsetof(DhwRing3Ctx, frame_seq) == 176 &&
               sizeof(DhwRing3Ctx) == 184u,
               "DhwRing3Ctx layout must match entry.S and desktop_hw_guest_leaves.aln");

_Static_assert(DHW_DOM0_STACK_GPA == 5242880ull &&
               DHW_DOM0_SURF_GPA == 6291456ull &&
               DHW_DOM1_STACK_GPA == 10551296ull &&
               DHW_DOM1_SURF_GPA == 11534336ull &&
               DHW_FB_GPA == 16777216ull &&
               DHW_FB_BYTES == 4096000u &&
               DHW_APP_SURF_SIZE == 4194304ull,
               "DHW_DOM0_*/DHW_DOM1_* GPAs and DHW_FB_GPA must match dhw_aln_init_r3_ctx and dhw_aln_prep_ui_commit");

typedef struct {
    uint64_t r15, r14, r13, r12, r11, r10, r9, r8;
    uint64_t rbp, rdi, rsi, rdx, rcx, rbx, rax;
    uint64_t rip, cs, rflags, rsp, ss;
} DhwTrapFrame;

_Static_assert(sizeof(DhwTrapFrame) == 160u &&
               offsetof(DhwTrapFrame, r10) == 40u &&
               offsetof(DhwTrapFrame, rdi) == 72u &&
               offsetof(DhwTrapFrame, rsi) == 80u &&
               offsetof(DhwTrapFrame, rdx) == 88u &&
               offsetof(DhwTrapFrame, rax) == 112u &&
               offsetof(DhwTrapFrame, cs) == 128u,
               "DhwTrapFrame layout must match dhw_aln_prep_ui_commit");

/* TCB strip preset IDs matching dhw_aln_pack_strip_preset in desktop_hw_guest_leaves.aln. */
#define DHW_STRIP_PIC_APP_1200      0
#define DHW_STRIP_PIC_APP_1202      1
#define DHW_STRIP_FILES_APP_1200    2
#define DHW_STRIP_FILES_APP_1202    3
#define DHW_STRIP_LAUNCHER_1200     4
#define DHW_STRIP_PIC_LNCH_1202     5
#define DHW_STRIP_FILES_LNCH_1202   6
#define DHW_STRIP_CONSENT_1200      7
#define DHW_STRIP_LOCKED_1201       8
#define DHW_STRIP_CANON_V2          9
#define DHW_STRIP_THREE_SLOT        10

/* Persistent VirtIO-Blk A/B manifest slots (Slot 0: sectors 0..7, Slot 1: sectors 8..15)
 * cryptographically bound to BOTH TPM 2.0 CRB NV epoch (0x01A1B00E) and digest (0x01400002). */
#define DHW_BLK_MANIFEST_MAGIC   0x414F424Bu /* "AOBK" */
#define DHW_BLK_MANIFEST_VER     1u
#define DHW_BLK_SLOT_SECTORS     8u
#define DHW_BLK_STILL_SECTOR     1u
#define DHW_BLK_STILL_BYTES      1024u

typedef struct {
    uint32_t magic;
    uint32_t version;
    uint64_t nv_epoch;
    uint32_t payload_len;
    uint32_t payload_sector;
    uint8_t obj_name[32];
    uint8_t payload_sha256[32];
    uint8_t manifest_sha256[32];
} DhwBlkManifest;

_Static_assert(sizeof(DhwBlkManifest) == 120u &&
               offsetof(DhwBlkManifest, nv_epoch) == 8u &&
               offsetof(DhwBlkManifest, payload_sha256) == 56u &&
               offsetof(DhwBlkManifest, manifest_sha256) == 88u,
               "DhwBlkManifest layout must match dhw_aln_blk_{build,verify}_man");

/* Blk verification result codes. */
#define DHW_BLK_VFY_OK              0
#define DHW_BLK_VFY_IO_ERR          1
#define DHW_BLK_VFY_TAMPER          2
#define DHW_BLK_VFY_ROLLBACK        3
#define DHW_BLK_VFY_DIGEST_MISMATCH 4

/* ---- Inline low-level primitives ---- */
static inline uint64_t read_rflags(void) {
    uint64_t rf;
    __asm__ volatile("pushfq\n\tpopq %0" : "=r"(rf));
    return rf;
}

static inline uint64_t read_cr4(void) {
    uint64_t v;
    __asm__ volatile("movq %%cr4, %0" : "=r"(v));
    return v;
}

static inline void outb(uint16_t port, uint8_t val) {
    __asm__ volatile("outb %0, %1" : : "a"(val), "Nd"(port));
}

static inline void outw(uint16_t port, uint16_t val) {
    __asm__ volatile("outw %0, %1" : : "a"(val), "Nd"(port));
}

static inline uint32_t mmio_r32(uint64_t addr) {
    return *(volatile uint32_t *)(uintptr_t)addr;
}

static inline void mmio_w32(uint64_t addr, uint32_t val) {
    *(volatile uint32_t *)(uintptr_t)addr = val;
}

/* ---- Global Ring-3 context & core primitives (desktop_hw_guest.c) ---- */
extern DhwRing3Ctx g_r3_ctx;

void *memset(void *dst, int c, size_t n);
void *memcpy(void *dst, const void *src, size_t n);
void secure_zero(void *buf, size_t n);
void serial_putc(char c);
void serial_puts(const char *s);
void serial_emit_fmt(int bank, int64_t kind, const uint64_t *vals, size_t nvals);
int dhw_ring0_slices_disjoint(uint64_t a_ptr, uint64_t a_len, uint64_t b_ptr, uint64_t b_len);
int dhw_ring0_check_fb_slice(uint64_t fb_ptr, uint64_t fb_len);
int dhw_ring0_verify_live_strip(void);
int dhw_ring0_test_slice_custody(int emit_canon_flush);

int run_ring3_domain_ex(uint32_t dom_id, void (*entry_fn)(uint64_t), uint64_t arg0,
                        uint32_t commit_blocked, uint32_t preempt_ticks);
int run_ring3_domain(uint32_t dom_id, void (*entry_fn)(uint64_t), uint64_t arg0);

/* ---- Ring-3 apps, SHA-256 & 1280x800 rendering (desktop_hw_guest_r3.c) ---- */
void ring3_app_alienpic(uint64_t surf_va);
void ring3_rogue_app_strip(uint64_t strip_gpa);
void ring3_rogue_app_tpm(uint64_t tpm_gpa);
void ring3_rogue_app_ss(uint64_t unused);
void ring3_rogue_app_std(uint64_t unused);
void ring3_app_write_canary(uint64_t surf_va);
void ring3_app_read_canary(uint64_t surf_va);
void ring3_rogue_app_clip(uint64_t surf_va);
void ring3_rogue_app_commit_blocked(uint64_t surf_va);
void ring3_rogue_app_hang(uint64_t unused);

void draw_tcb_strip_preset(int preset);
uint64_t fnv52_strip(void);
uint64_t fnv52_full_fb(void);
uint32_t draw_unlocked_desktop_apps_kind(int ev_kind);
uint32_t draw_unlocked_desktop_apps(void);
void dim_app_area(void);
void draw_consent_overlay(int granted);
uint64_t blank_app_region_100pct(void);
uint64_t count_app_nonblack(void);

/* ---- TPM 2.0 CRB, VirtIO-GPU/Input/Blk & Lock Barrier (desktop_hw_guest_virtio.c) ---- */
uint32_t tpm_startup_clear(void);
uint32_t tpm_nv_increment(uint32_t handle);
uint32_t tpm_nv_read_u64(uint32_t handle, uint64_t *val_out);
uint32_t tpm_nv_try_write_u64(uint32_t handle, uint64_t forged_val);
int tpm_nv_ensure_wctr(uint64_t *val_out);

int poll_input_event(uint32_t *type, uint32_t *code, uint32_t *val, uint32_t *time_ms);
void gpu_commit(uint32_t tag);
int execute_guest_lock_barrier(uint32_t *wctr_before_out, uint32_t *wctr_after_out,
                               uint32_t *rb_rejects_out, uint64_t *blanked_out,
                               uint64_t *tpm_before_out, uint64_t *tpm_after_out,
                               int *tpm_wr_rej_out);

int blk_write_persisted_still(uint64_t *nv_epoch_out, uint32_t *writes_out, uint32_t *flushes_out);
int blk_verify_persisted_still(uint64_t *nv_epoch_out, uint64_t *tpm_epoch_out, uint32_t *payload_len_out);

/* ---- Scenarios A..H (desktop_hw_guest_scens.c) ---- */
void run_guest_scenario_a(void);
void run_guest_scenario_b(uint32_t quiet_ms);
void run_guest_scenario_c(void);
void run_guest_scenario_d(void);
void run_guest_scenario_e(uint32_t sealed_wctr);
void run_guest_scenario_f(void);
void run_guest_scenario_g(uint32_t emit_canon_flush);
void run_guest_scenario_h(uint32_t blk_op);
void run_guest_scenario_i(uint32_t interactive_flags);

#endif /* DESKTOP_HW_GUEST_INTERNAL_H */
