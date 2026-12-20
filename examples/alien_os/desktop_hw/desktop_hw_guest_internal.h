/* examples/alien_os/desktop_hw/desktop_hw_guest_internal.h -- Internal Ring-0/Ring-3 guest declarations */
#ifndef DESKTOP_HW_GUEST_INTERNAL_H
#define DESKTOP_HW_GUEST_INTERNAL_H

#include <stddef.h>
#include <stdint.h>

#include "desktop_hw_abi.h"
#include "desktop_hw_guest_leaves.elf.h"
#include "desktop_hw_hal_leaves.h"
#include "desktop_hw_isa_leaves.h"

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

/* ---- Hardware Ring-0 / Ring-3 Isolation Structures ---- */
typedef struct {
    uint64_t saved_r0_rsp, saved_r0_rbp, saved_r0_rbx, saved_r0_r12;
    uint64_t saved_r0_r13, saved_r0_r14, saved_r0_r15, saved_r0_rflags;
    uint64_t kernel_cr3, app_cr3, app_surf_gpa, app_stack_gpa;
    uint32_t clip_x, clip_y, clip_w, clip_h;
    uint32_t commit_blocked, active_dom, active_slot, exited_clean;
    uint32_t faulted, fault_vec;
    uint64_t fault_cr2, fault_err, fault_rip;
    uint32_t commit_count, commit_rejects, app_exit_code, r0_df_nonzero;
    uint64_t frame_seq;
} DhwRing3Ctx;

_Static_assert(offsetof(DhwRing3Ctx, saved_r0_rsp) == 0 && offsetof(DhwRing3Ctx, saved_r0_rflags) == 56 &&
               offsetof(DhwRing3Ctx, kernel_cr3) == 64 && offsetof(DhwRing3Ctx, app_cr3) == 72 &&
               offsetof(DhwRing3Ctx, app_surf_gpa) == 80 && offsetof(DhwRing3Ctx, app_stack_gpa) == 88 &&
               offsetof(DhwRing3Ctx, clip_x) == 96 && offsetof(DhwRing3Ctx, clip_h) == 108 &&
               offsetof(DhwRing3Ctx, commit_blocked) == 112 && offsetof(DhwRing3Ctx, active_dom) == 116 &&
               offsetof(DhwRing3Ctx, active_slot) == 120 && offsetof(DhwRing3Ctx, exited_clean) == 124 &&
               offsetof(DhwRing3Ctx, faulted) == 128 && offsetof(DhwRing3Ctx, fault_vec) == 132 &&
               offsetof(DhwRing3Ctx, fault_cr2) == 136 && offsetof(DhwRing3Ctx, fault_err) == 144 &&
               offsetof(DhwRing3Ctx, commit_count) == 160 && offsetof(DhwRing3Ctx, commit_rejects) == 164 &&
               offsetof(DhwRing3Ctx, app_exit_code) == 168 && offsetof(DhwRing3Ctx, r0_df_nonzero) == 172 &&
               offsetof(DhwRing3Ctx, frame_seq) == 176 && sizeof(DhwRing3Ctx) == 184u,
               "DhwRing3Ctx layout must match entry.S and freestanding Alien-S leaves");

typedef struct {
    uint64_t r15, r14, r13, r12, r11, r10, r9, r8;
    uint64_t rbp, rdi, rsi, rdx, rcx, rbx, rax;
    uint64_t rip, cs, rflags, rsp, ss;
} DhwTrapFrame;

_Static_assert(sizeof(DhwTrapFrame) == 160u && offsetof(DhwTrapFrame, r10) == 40u &&
               offsetof(DhwTrapFrame, rdi) == 72u && offsetof(DhwTrapFrame, rsi) == 80u &&
               offsetof(DhwTrapFrame, rdx) == 88u && offsetof(DhwTrapFrame, rax) == 112u &&
               offsetof(DhwTrapFrame, cs) == 128u,
               "DhwTrapFrame layout must match dhw_aln_prep_ui_commit");

/* ---- Inline CPU register reads (not yet exposed by Typed Alien-S) ---- */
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

/* ---- Core Ring-0 primitives (desktop_hw_guest.c) ---- */
extern DhwRing3Ctx g_r3_ctx;
void *memset(void *dst, int c, size_t n);
void *memcpy(void *dst, const void *src, size_t n);
void serial_emit_fmt(int bank, int64_t kind, const uint64_t *vals, size_t nvals);
int run_ring3_domain_ex(uint32_t dom_id, void (*entry_fn)(uint64_t), uint64_t arg0,
                        uint32_t commit_blocked, uint32_t preempt_ticks);

/* ---- Ring-3 apps & 1280x800 Alien compositor dispatch (desktop_hw_guest_r3.c) ---- */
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
uint64_t dhw_dispatch_draw_eff(uint64_t kind, uint64_t arg);

/* ---- Freestanding Alien-S guest orchestrator loop (desktop_hw_guest_scens.c) ---- */
void dhw_run_guest_orch(void);

#endif /* DESKTOP_HW_GUEST_INTERNAL_H */
