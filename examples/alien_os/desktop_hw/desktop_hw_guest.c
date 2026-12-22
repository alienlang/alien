/* examples/alien_os/desktop_hw/desktop_hw_guest.c -- Compile-time ABI layout lock and commit-blit
 * boundary for Ring-0 desktop_hw_r0_core.o (emitted in Pure Alien by desktop_hw_r0_emit.aln) and
 * freestanding Typed Alien-S leaves. */
#include <stddef.h>
#include <stdint.h>

#include "desktop_hw_abi.h"
#include "desktop_hw_guest_leaves.elf.h"

typedef struct {
  uint64_t saved_r0_rsp, saved_r0_rbp, saved_r0_rbx, saved_r0_r12;
  uint64_t saved_r0_r13, saved_r0_r14, saved_r0_r15, saved_r0_rflags;
  uint64_t kernel_cr3, app_cr3, app_surf_gpa, app_stack_gpa;
  uint32_t clip_x, clip_y, clip_w, clip_h, commit_blocked, active_dom, active_slot, exited_clean;
  uint32_t faulted, fault_vec;
  uint64_t fault_cr2, fault_err, fault_rip;
  uint32_t commit_count, commit_rejects, app_exit_code, r0_df_nonzero;
  uint64_t frame_seq;
} DhwRing3Ctx;

typedef struct {
  uint64_t r15, r14, r13, r12, r11, r10, r9, r8, rbp, rdi, rsi, rdx, rcx, rbx, rax;
  uint64_t rip, cs, rflags, rsp, ss;
} DhwTrapFrame;

typedef struct __attribute__((packed)) {
  uint16_t limit;
  uint64_t base;
} DhwDescPtr;

typedef struct __attribute__((packed)) {
  uint32_t reserved0;
  uint64_t rsp0, rsp1, rsp2, reserved1, ist[7], reserved2;
  uint16_t reserved3, iomap_base;
} DhwTss64;

typedef struct __attribute__((packed)) {
  uint16_t offset_lo, selector;
  uint8_t ist, type_attr;
  uint16_t offset_mid;
  uint32_t offset_hi, zero;
} DhwIdtEntry;

typedef struct {
  uint64_t pml4[512], pdpt[512], pd0[512], pd_mmio[512];
  uint64_t pt_ram[16][512], pt_vmmio[512], pt_tpm[512], pt_lapic[512];
} DhwKernPts;

typedef struct {
  uint64_t pml4[512], pdpt[512], pd0[512], pt_low[5][512];
} DhwUserPts;

typedef struct {
  uint64_t pc, sub, sub_pc, a0, a1, a2, a3, ret;
  uint64_t scen, quiet_ms, sealed_wctr, blk_op, iflags, r0, r1, r2;
  uint64_t reg[32];
  uint8_t r3_ctx[192];
  uint64_t aux[32], sreg[16], ev[8];
} DhwOrchVm;

_Static_assert(
    offsetof(DhwRing3Ctx, saved_r0_rsp) == 0 && offsetof(DhwRing3Ctx, saved_r0_rflags) == 56 &&
        offsetof(DhwRing3Ctx, kernel_cr3) == 64 && offsetof(DhwRing3Ctx, app_cr3) == 72 &&
        offsetof(DhwRing3Ctx, app_surf_gpa) == 80 && offsetof(DhwRing3Ctx, app_stack_gpa) == 88 &&
        offsetof(DhwRing3Ctx, clip_x) == 96 && offsetof(DhwRing3Ctx, clip_h) == 108 &&
        offsetof(DhwRing3Ctx, commit_blocked) == 112 && offsetof(DhwRing3Ctx, active_dom) == 116 &&
        offsetof(DhwRing3Ctx, active_slot) == 120 && offsetof(DhwRing3Ctx, exited_clean) == 124 &&
        offsetof(DhwRing3Ctx, faulted) == 128 && offsetof(DhwRing3Ctx, fault_vec) == 132 &&
        offsetof(DhwRing3Ctx, fault_cr2) == 136 && offsetof(DhwRing3Ctx, fault_err) == 144 &&
        offsetof(DhwRing3Ctx, commit_count) == 160 &&
        offsetof(DhwRing3Ctx, commit_rejects) == 164 &&
        offsetof(DhwRing3Ctx, app_exit_code) == 168 &&
        offsetof(DhwRing3Ctx, r0_df_nonzero) == 172 && offsetof(DhwRing3Ctx, frame_seq) == 176 &&
        sizeof(DhwRing3Ctx) == 184u && sizeof(DhwTrapFrame) == 160u &&
        offsetof(DhwTrapFrame, r10) == 40u && offsetof(DhwTrapFrame, rdi) == 72u &&
        offsetof(DhwTrapFrame, rsi) == 80u && offsetof(DhwTrapFrame, rdx) == 88u &&
        offsetof(DhwTrapFrame, rax) == 112u && offsetof(DhwTrapFrame, cs) == 128u &&
        sizeof(DhwKernPts) == 94208u && offsetof(DhwKernPts, pt_vmmio) == 81920u &&
        offsetof(DhwKernPts, pt_tpm) == 86016u && offsetof(DhwKernPts, pt_lapic) == 90112u &&
        sizeof(DhwUserPts) == 32768u && offsetof(DhwUserPts, pt_low) == 12288u &&
        sizeof(DhwTss64) == 104u && offsetof(DhwTss64, rsp0) == 4u &&
        offsetof(DhwTss64, iomap_base) == 102u && sizeof(DhwIdtEntry) == 16u &&
        sizeof(DhwOrchVm) == 1024u && offsetof(DhwOrchVm, pc) == 0u &&
        offsetof(DhwOrchVm, sub) == 8u && offsetof(DhwOrchVm, sub_pc) == 16u &&
        offsetof(DhwOrchVm, a0) == 24u && offsetof(DhwOrchVm, ret) == 56u &&
        offsetof(DhwOrchVm, scen) == 64u && offsetof(DhwOrchVm, r0) == 104u &&
        offsetof(DhwOrchVm, reg) == 128u && offsetof(DhwOrchVm, r3_ctx) == 384u &&
        offsetof(DhwOrchVm, aux) == 576u && offsetof(DhwOrchVm, sreg) == 832u &&
        offsetof(DhwOrchVm, ev) == 960u && DHW_RAM_SIZE == 33554432u &&
        DHW_APP_STACK_VA == 0x00500000u && DHW_APP_STACK_SIZE == 0x00010000u &&
        DHW_APP_SURF_VA == 0x00600000u && DHW_APP_SURF_SIZE == 0x00400000u &&
        DHW_MAX_DOM_SLOTS == 2u && DHW_DOM0_STACK_GPA == 5242880ull &&
        DHW_DOM0_SURF_GPA == 6291456ull && DHW_DOM1_STACK_GPA == 10551296ull &&
        DHW_DOM1_SURF_GPA == 11534336ull && DHW_FB_GPA == 16777216ull && DHW_FB_BYTES == 4096000u &&
        DHW_GPU_MMIO_BASE == 0xD0002000u && DHW_INP_MMIO_BASE == 0xD0003000u &&
        DHW_KS_MMIO_BASE == 0xD0004000u && DHW_BLK_MMIO_BASE == 0xD0005000u &&
        DHW_TPM_CRB_BASE == 0xFED40000u && DHW_LAPIC_BASE == 0xFEE00000u &&
        DHW_VEC_PREEMPT == 32u && DHW_VEC_SPURIOUS == 255u && DHW_SCREEN_W == 1280u &&
        DHW_SCREEN_H == 800u && DHW_STRIP_H == 40u,
    "Ring-0/Ring-3/OrchVm/MMIO ABI constants must match desktop_hw_*_leaves.aln");

int64_t dhw_r0_commit_blit(uint64_t app_surf_gpa, const uint8_t *bargs) {
  return dhw_aln_app_blit((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                          (const uint8_t *)(uintptr_t)app_surf_gpa, DHW_APP_SURF_SIZE, bargs, 72);
}
