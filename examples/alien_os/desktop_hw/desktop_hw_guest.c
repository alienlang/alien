/* examples/alien_os/desktop_hw/desktop_hw_guest.c -- Bare-metal Ring-0 kernel, CR3/GDT/IDT/LAPIC,
 * INT 0x80 syscall handler, and freestanding Alien-S scenario orchestrator boundary. */
#include <stddef.h>
#include <stdint.h>

#include "desktop_hw_abi.h"
#include "desktop_hw_guest_leaves.elf.h"
#include "desktop_hw_hal_leaves.h"
#include "desktop_hw_isa_leaves.h"

extern int64_t dhw_aln_leaf5_dispatch(const uint8_t *aux, int64_t alen, int64_t kind);
extern int64_t dhw_aln_commit_admit(const uint8_t *prep, int64_t plen, int64_t blocked);
extern uint64_t dhw_dispatch_draw_eff(uint64_t kind, uint64_t arg);
extern void ring3_app_entry(uint64_t packed_arg);
extern uint8_t __user_text_start[], __user_text_end[];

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

extern void dhw_load_gdt_and_tss(const void *gdtr, uint16_t tss_sel);
extern void dhw_load_idt(const void *idtr);
extern void dhw_write_cr3(uint64_t cr3);
extern int dhw_enter_ring3(DhwRing3Ctx *ctx, uint64_t entry_rip, uint64_t user_rsp, uint64_t arg0);
extern void dhw_return_to_ring0(DhwRing3Ctx *ctx, int ret_val) __attribute__((noreturn));
extern void isr_gp_stub(void), isr_pf_stub(void), isr_ss_stub(void), isr_syscall_stub(void);
extern void isr_timer_stub(void), isr_spurious_stub(void), isr_unhandled_stub(void);
extern void isr_unhandled_err_stub(void), ring3_exit_trampoline(void);

DhwRing3Ctx g_r3_ctx;
static uint64_t g_gdt[7] __attribute__((aligned(16)));
static DhwTss64 g_tss __attribute__((aligned(16)));
static DhwIdtEntry g_idt[256] __attribute__((aligned(16)));
static uint8_t g_r0_trap_stack[16384] __attribute__((aligned(16)));
static DhwKernPts k_pts __attribute__((aligned(4096)));
static DhwUserPts u_pts[DHW_MAX_DOM_SLOTS] __attribute__((aligned(4096)));
static DhwOrchVm g_vm __attribute__((aligned(8)));
static uint8_t g_orch_st[2560] __attribute__((aligned(512)));
static uint8_t g_orch_scr[1552] __attribute__((aligned(8)));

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

void *memset(void *dst, int c, size_t n) {
  (void)dhw_hal_memset((uint8_t *)dst, (int64_t)n, (int64_t)c);
  return dst;
}
void *memcpy(void *dst, const void *src, size_t n) {
  (void)dhw_hal_memcpy((uint8_t *)dst, (int64_t)n, (const uint8_t *)src, (int64_t)n);
  return dst;
}

void serial_emit_fmt(int bank, int64_t kind, const uint64_t *vals, size_t nvals) {
  uint8_t buf[768];
  int64_t n = dhw_aln_fmt_msg(buf, sizeof buf, (const uint8_t *)vals, (uint64_t)nvals * 8ull,
                              ((int64_t)bank << 8) | (kind & 255));
  if (n > 0)
    (void)dhw_isa_com1_write(buf, (int64_t)sizeof(buf), n);
}

void ring0_fault_handler(uint64_t vec, uint64_t cr2, uint64_t err, uint64_t rip, uint64_t cs) {
  uint64_t fargs[6] = {vec, cr2, err, rip, cs, read_rflags()}, vals[5];
  int64_t kind = dhw_hal_record_fault((uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, (const uint8_t *)fargs,
                                      sizeof fargs, (uint8_t *)vals, sizeof vals);
  serial_emit_fmt(0, kind, vals, (kind == 1) ? 4u : 5u);
  if (kind == 1)
    (void)dhw_isa_shutdown();
  dhw_return_to_ring0(&g_r3_ctx, -1);
}

void ring0_syscall_dispatch(DhwTrapFrame *tf) {
  int64_t act = dhw_hal_syscall_prep((uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, (uint8_t *)tf,
                                     sizeof *tf, (int64_t)read_rflags());
  if (act == 2)
    dhw_return_to_ring0(&g_r3_ctx, 0);
  if (act != 1)
    return;
  uint8_t prep[312] __attribute__((aligned(8)));
  uint64_t bargs_pa = (uint64_t)(uintptr_t)(prep + 232), next_seq = 0;
  memcpy(prep, &bargs_pa, 8u);
  int64_t ok = (dhw_aln_prep_ui_commit((const uint8_t *)&g_r3_ctx, sizeof g_r3_ctx,
                                       (const uint8_t *)tf, sizeof *tf, prep, sizeof prep) == 1 &&
                dhw_aln_commit_admit(prep, 232, (int64_t)g_r3_ctx.commit_blocked) == 1 &&
                dhw_aln_app_blit((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                 (const uint8_t *)(uintptr_t)g_r3_ctx.app_surf_gpa,
                                 DHW_APP_SURF_SIZE, prep + 232, 72) >= 0);
  memcpy(&next_seq, prep + 304, 8u);
  (void)dhw_hal_commit_post((uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, (uint8_t *)tf, sizeof *tf, ok,
                            (int64_t)next_seq);
}

static int run_ring3_domain_ex(uint32_t dom_id, uint64_t arg0, uint32_t commit_blocked,
                               uint32_t preempt_ticks) {
  uint64_t cargs[4] = {dom_id, (uint64_t)(uintptr_t)u_pts[0].pml4,
                       (uint64_t)(uintptr_t)u_pts[1].pml4, commit_blocked};
  if (dhw_aln_init_r3_ctx((uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, (const uint8_t *)cargs,
                          sizeof cargs) < 0)
    return -1;
  uint8_t *stk = (uint8_t *)(uintptr_t)g_r3_ctx.app_stack_gpa;
  uint8_t *surf = (uint8_t *)(uintptr_t)g_r3_ctx.app_surf_gpa;
  (void)dhw_hal_r3_prep_stack(stk, DHW_APP_STACK_SIZE, surf, DHW_APP_SURF_SIZE,
                              (int64_t)(uintptr_t)ring3_exit_trampoline);
  (void)dhw_hal_lapic_arm_preempt((uint8_t *)(uintptr_t)DHW_LAPIC_BASE, 4096,
                                  (int64_t)preempt_ticks);
  int rc = dhw_enter_ring3(&g_r3_ctx, (uint64_t)(uintptr_t)ring3_app_entry,
                           DHW_APP_STACK_VA + DHW_APP_STACK_SIZE - 8ull, arg0);
  if (dhw_hal_lapic_disarm((uint8_t *)(uintptr_t)DHW_LAPIC_BASE, 4096) != 0)
    __asm__ volatile("sti\n\tnop\n\tcli" : : : "memory");
  (void)dhw_hal_check_df((uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, (int64_t)read_rflags());
  (void)dhw_hal_r3_scrub(stk, DHW_APP_STACK_SIZE, surf, DHW_APP_SURF_SIZE);
  return rc;
}

uint64_t dhw_run_r3_dom6_commit(void) {
  int rc = run_ring3_domain_ex(6u, DHW_APP_SURF_VA, 0u, 625000u);
  return (rc == 0 && g_r3_ctx.exited_clean && g_r3_ctx.app_exit_code == 0u) ? g_r3_ctx.commit_count
                                                                            : 0ull;
}

void guest_main(void) {
  uint64_t iargs[8] = {
      (uint64_t)(uintptr_t)isr_unhandled_stub, (uint64_t)(uintptr_t)isr_unhandled_err_stub,
      (uint64_t)(uintptr_t)isr_ss_stub,        (uint64_t)(uintptr_t)isr_gp_stub,
      (uint64_t)(uintptr_t)isr_pf_stub,        (uint64_t)(uintptr_t)isr_timer_stub,
      (uint64_t)(uintptr_t)isr_spurious_stub,  (uint64_t)(uintptr_t)isr_syscall_stub};
  if (dhw_aln_init_gdt_tss((uint8_t *)g_gdt, sizeof g_gdt, (uint8_t *)&g_tss, sizeof g_tss,
                           (int64_t)(uintptr_t)&g_tss,
                           (int64_t)(uintptr_t)(g_r0_trap_stack + sizeof(g_r0_trap_stack))) != 0 ||
      dhw_aln_init_idt((uint8_t *)g_idt, sizeof g_idt, (const uint8_t *)iargs, sizeof iargs) != 0)
    (void)dhw_isa_shutdown();
  DhwDescPtr gdtr = {(uint16_t)(sizeof(g_gdt) - 1u), (uint64_t)(uintptr_t)g_gdt};
  DhwDescPtr idtr = {(uint16_t)(sizeof(g_idt) - 1u), (uint64_t)(uintptr_t)g_idt};
  dhw_load_gdt_and_tss(&gdtr, 0x28u);
  dhw_load_idt(&idtr);
  g_r3_ctx.saved_r0_rsp = (uint64_t)(uintptr_t)&k_pts;
  g_r3_ctx.saved_r0_rbp = (uint64_t)(uintptr_t)u_pts;
  g_r3_ctx.saved_r0_rbx = (uint64_t)(uintptr_t)__user_text_start;
  g_r3_ctx.saved_r0_r12 = (uint64_t)(uintptr_t)__user_text_end;
  if (dhw_aln_init_all_pts((uint8_t *)&k_pts, sizeof k_pts, (uint8_t *)u_pts, sizeof u_pts,
                           (uint8_t *)&g_r3_ctx, sizeof g_r3_ctx) != 0)
    (void)dhw_isa_shutdown();
  dhw_write_cr3(g_r3_ctx.kernel_cr3);
  (void)dhw_hal_lapic_init((uint8_t *)(uintptr_t)DHW_LAPIC_BASE, 4096);
  (void)dhw_hal_init_orch_vm((uint8_t *)&g_vm, sizeof g_vm,
                             (const uint8_t *)(uintptr_t)DHW_BOOTINFO_GPA, sizeof(DhwBootInfo));
  for (;;) {
    int64_t op = dhw_aln_orch_step((uint8_t *)&g_vm, sizeof g_vm, g_orch_st, sizeof g_orch_st,
                                   g_orch_scr, sizeof g_orch_scr);
    if (op == 0)
      return;
    if (op == 1)
      (void)dhw_isa_shutdown();
    if (op == 2 || op == 3) {
      if (!dhw_hal_mmio_page_ok((int64_t)g_vm.a0))
        return;
      int64_t r = dhw_hal_mmio_op((uint8_t *)(uintptr_t)(g_vm.a0 & ~0xfffull), 4096, op,
                                  (int64_t)g_vm.a0, (int64_t)g_vm.a1);
      if (op == 2)
        g_vm.ret = (uint64_t)r;
    } else if (op == 4) {
      if (g_vm.a2 > sizeof(g_vm.aux) / sizeof(g_vm.aux[0]))
        return;
      serial_emit_fmt((int)g_vm.a0, (int64_t)g_vm.a1, g_vm.aux, (size_t)g_vm.a2);
    } else if (op == 5 && g_vm.a1 < 10u) {
      g_vm.ret = (uint64_t)(int64_t)run_ring3_domain_ex(
          (uint32_t)g_vm.a0, (g_vm.a1 << 40) | (g_vm.a2 & 0xFFFFFFFFFFull), (uint32_t)g_vm.a3,
          625000u);
      memcpy(g_vm.r3_ctx, &g_r3_ctx, sizeof g_r3_ctx);
    } else if (op == 6)
      g_vm.ret = dhw_dispatch_draw_eff(g_vm.a0, g_vm.a1);
    else if (op == 7)
      g_vm.ret = (uint64_t)dhw_aln_leaf5_dispatch((const uint8_t *)g_vm.aux, sizeof g_vm.aux,
                                                  (int64_t)g_vm.a0);
    else if (op == 8)
      g_vm.ret = (uint64_t)dhw_aln_tpm_crb_exec((uint8_t *)(uintptr_t)DHW_TPM_CRB_BASE, 4096,
                                                (const uint8_t *)&g_vm, sizeof g_vm, g_orch_scr,
                                                sizeof g_orch_scr);
    else if (op == 9 && g_vm.a0 <= 2u) {
      g_vm.a3 = (uint64_t)(uintptr_t)(g_orch_st + 2048u);
      g_vm.ret =
          (uint64_t)dhw_hal_blk_from_vm((uint8_t *)(uintptr_t)DHW_BLK_MMIO_BASE, 4096, g_orch_st,
                                        sizeof g_orch_st, (const uint8_t *)&g_vm, sizeof g_vm);
    } else if (op == 10) {
      if (g_vm.a0 == 0u)
        g_vm.ret = read_rflags();
      else if (g_vm.a0 == 1u)
        g_vm.ret = read_cr4();
      else if (g_vm.a0 == 2u) {
        __asm__ volatile("pause" : : : "memory");
        g_vm.ret = 0;
      } else if (g_vm.a0 == 3u || g_vm.a0 == 4u)
        g_vm.ret = (uint64_t)dhw_hal_dom0_op(
            (uint8_t *)(uintptr_t)DHW_DOM0_STACK_GPA, (g_vm.a0 == 3u) ? 4 : 4096,
            (uint8_t *)(uintptr_t)DHW_DOM0_SURF_GPA, (g_vm.a0 == 3u) ? 4 : 4096, (int64_t)g_vm.a0);
      else if (g_vm.a0 == 5u)
        for (;;)
          __asm__ volatile("pause" : : : "memory");
      else
        g_vm.ret = 0;
    } else
      return;
  }
}
