/* examples/alien_os/desktop_hw/desktop_hw_guest.c -- Bare-metal Ring-0 kernel, CR3/GDT/IDT/LAPIC & INT 0x80 */
#include "desktop_hw_guest_internal.h"

/* Freestanding -nostdlib memory primitives backed by Typed Alien-S HAL leaves. */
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
    if (n > 0) (void)dhw_isa_com1_write(buf, (int64_t)sizeof(buf), n);
}

/* ---- Hardware Ring-0 / Ring-3 Isolation Tables ---- */
extern uint8_t __user_text_start[];
extern uint8_t __user_text_end[];

typedef struct __attribute__((packed)) {
    uint16_t limit;
    uint64_t base;
} DhwDescPtr;

typedef struct __attribute__((packed)) {
    uint32_t reserved0;
    uint64_t rsp0;
    uint64_t rsp1;
    uint64_t rsp2;
    uint64_t reserved1;
    uint64_t ist[7];
    uint64_t reserved2;
    uint16_t reserved3;
    uint16_t iomap_base;
} DhwTss64;

typedef struct __attribute__((packed)) {
    uint16_t offset_lo;
    uint16_t selector;
    uint8_t ist;
    uint8_t type_attr;
    uint16_t offset_mid;
    uint32_t offset_hi;
    uint32_t zero;
} DhwIdtEntry;

extern void dhw_load_gdt_and_tss(const void *gdtr, uint16_t tss_sel);
extern void dhw_load_idt(const void *idtr);
extern void dhw_write_cr3(uint64_t cr3);
extern int dhw_enter_ring3(DhwRing3Ctx *ctx, uint64_t entry_rip, uint64_t user_rsp, uint64_t arg0);
extern void dhw_return_to_ring0(DhwRing3Ctx *ctx, int ret_val) __attribute__((noreturn));
extern void isr_gp_stub(void);
extern void isr_pf_stub(void);
extern void isr_ss_stub(void);
extern void isr_syscall_stub(void);
extern void isr_timer_stub(void);
extern void isr_spurious_stub(void);
extern void isr_unhandled_stub(void);
extern void isr_unhandled_err_stub(void);
extern void ring3_exit_trampoline(void);

DhwRing3Ctx g_r3_ctx;
static uint64_t g_gdt[7] __attribute__((aligned(16)));
static DhwTss64 g_tss __attribute__((aligned(16)));
static DhwIdtEntry g_idt[256] __attribute__((aligned(16)));
static uint8_t g_r0_trap_stack[16384] __attribute__((aligned(16)));

typedef struct {
    uint64_t pml4[512], pdpt[512], pd0[512], pd_mmio[512];
    uint64_t pt_ram[16][512], pt_vmmio[512], pt_tpm[512], pt_lapic[512];
} DhwKernPts;

typedef struct {
    uint64_t pml4[512], pdpt[512], pd0[512], pt_low[5][512];
} DhwUserPts;

_Static_assert(sizeof(DhwKernPts) == 94208u && offsetof(DhwKernPts, pt_vmmio) == 81920u &&
               offsetof(DhwKernPts, pt_tpm) == 86016u && offsetof(DhwKernPts, pt_lapic) == 90112u &&
               sizeof(DhwUserPts) == 32768u && offsetof(DhwUserPts, pt_low) == 12288u &&
               sizeof(DhwTss64) == 104u && offsetof(DhwTss64, rsp0) == 4u &&
               offsetof(DhwTss64, iomap_base) == 102u && sizeof(DhwIdtEntry) == 16u &&
               DHW_RAM_SIZE == 33554432u && DHW_APP_STACK_VA == 0x00500000u &&
               DHW_APP_STACK_SIZE == 0x00010000u && DHW_APP_SURF_VA == 0x00600000u &&
               DHW_APP_SURF_SIZE == 0x00400000u && DHW_MAX_DOM_SLOTS == 2u &&
               DHW_DOM0_STACK_GPA == 5242880ull && DHW_DOM0_SURF_GPA == 6291456ull &&
               DHW_DOM1_STACK_GPA == 10551296ull && DHW_DOM1_SURF_GPA == 11534336ull &&
               DHW_FB_GPA == 16777216ull && DHW_FB_BYTES == 4096000u &&
               DHW_GPU_MMIO_BASE == 0xD0002000u && DHW_INP_MMIO_BASE == 0xD0003000u &&
               DHW_KS_MMIO_BASE == 0xD0004000u && DHW_BLK_MMIO_BASE == 0xD0005000u &&
               DHW_TPM_CRB_BASE == 0xFED40000u && DHW_LAPIC_BASE == 0xFEE00000u &&
               DHW_VEC_PREEMPT == 32u && DHW_VEC_SPURIOUS == 255u &&
               DHW_SCREEN_W == 1280u && DHW_SCREEN_H == 800u && DHW_STRIP_H == 40u,
               "page-table, GDT/TSS/IDT, domain GPA, and MMIO/layout constants must match desktop_hw_guest_leaves.aln");

static DhwKernPts k_pts __attribute__((aligned(4096)));
static DhwUserPts u_pts[DHW_MAX_DOM_SLOTS] __attribute__((aligned(4096)));
static const uint64_t k_dom_stack_gpa[DHW_MAX_DOM_SLOTS] = {DHW_DOM0_STACK_GPA, DHW_DOM1_STACK_GPA};
static const uint64_t k_dom_surf_gpa[DHW_MAX_DOM_SLOTS] = {DHW_DOM0_SURF_GPA, DHW_DOM1_SURF_GPA};

static void init_hw_isolation(void) {
    uint64_t iargs[8] = {
        (uint64_t)(uintptr_t)isr_unhandled_stub, (uint64_t)(uintptr_t)isr_unhandled_err_stub,
        (uint64_t)(uintptr_t)isr_ss_stub, (uint64_t)(uintptr_t)isr_gp_stub,
        (uint64_t)(uintptr_t)isr_pf_stub, (uint64_t)(uintptr_t)isr_timer_stub,
        (uint64_t)(uintptr_t)isr_spurious_stub, (uint64_t)(uintptr_t)isr_syscall_stub
    };
    if (dhw_aln_init_gdt_tss((uint8_t *)g_gdt, sizeof g_gdt, (uint8_t *)&g_tss, sizeof g_tss,
                             (int64_t)(uintptr_t)&g_tss,
                             (int64_t)(uintptr_t)(g_r0_trap_stack + sizeof(g_r0_trap_stack))) != 0 ||
        dhw_aln_init_idt((uint8_t *)g_idt, sizeof g_idt, (const uint8_t *)iargs, sizeof iargs) != 0) {
        (void)dhw_isa_shutdown();
    }
    DhwDescPtr gdtr = {(uint16_t)(sizeof(g_gdt) - 1u), (uint64_t)(uintptr_t)g_gdt};
    dhw_load_gdt_and_tss(&gdtr, 0x28u);
    DhwDescPtr idtr = {(uint16_t)(sizeof(g_idt) - 1u), (uint64_t)(uintptr_t)g_idt};
    dhw_load_idt(&idtr);

    if (dhw_aln_init_kern_pt((uint8_t *)&k_pts, sizeof k_pts, (int64_t)(uintptr_t)&k_pts) != 0) {
        (void)dhw_isa_shutdown();
    }
    for (uint32_t slot = 0; slot < DHW_MAX_DOM_SLOTS; ++slot) {
        uint64_t args[5] = {(uint64_t)(uintptr_t)&u_pts[slot], (uint64_t)(uintptr_t)__user_text_start,
                            (uint64_t)(uintptr_t)__user_text_end, k_dom_stack_gpa[slot], k_dom_surf_gpa[slot]};
        if (dhw_aln_init_user_pt((uint8_t *)&u_pts[slot], sizeof u_pts[slot],
                                 (const uint8_t *)args, sizeof args) != 0) {
            (void)dhw_isa_shutdown();
        }
    }

    memset(&g_r3_ctx, 0, sizeof g_r3_ctx);
    g_r3_ctx.kernel_cr3 = (uint64_t)(uintptr_t)k_pts.pml4;
    g_r3_ctx.app_cr3 = (uint64_t)(uintptr_t)u_pts[0].pml4;
    dhw_write_cr3(g_r3_ctx.kernel_cr3);
    (void)dhw_hal_lapic_init((uint8_t *)(uintptr_t)DHW_LAPIC_BASE, 4096);
}

/* ---- Ring-0 Exception & Syscall (INT 0x80) Handlers ---- */
void ring0_fault_handler(uint64_t vec, uint64_t cr2, uint64_t err, uint64_t rip, uint64_t cs) {
    uint64_t fargs[6] = {vec, cr2, err, rip, cs, read_rflags()};
    uint64_t vals[5];
    int64_t kind = dhw_hal_record_fault((uint8_t *)&g_r3_ctx, sizeof g_r3_ctx,
                                        (const uint8_t *)fargs, sizeof fargs,
                                        (uint8_t *)vals, sizeof vals);
    serial_emit_fmt(0, kind, vals, (kind == 1) ? 4u : 5u);
    if (kind == 1) (void)dhw_isa_shutdown();
    dhw_return_to_ring0(&g_r3_ctx, -1);
}

void ring0_syscall_dispatch(DhwTrapFrame *tf) {
    (void)dhw_hal_check_df((uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, (int64_t)read_rflags());
    if ((tf->cs & 3ull) != 3ull) {
        tf->rax = (uint64_t)-1;
        return;
    }
    if (tf->rax == DHW_SYS_UI_COMMIT) {
        uint8_t prep[312] __attribute__((aligned(8)));
        uint64_t bargs_pa = (uint64_t)(uintptr_t)(prep + 232);
        memcpy(prep, &bargs_pa, 8u);
        int64_t ok = (dhw_aln_prep_ui_commit((const uint8_t *)&g_r3_ctx, sizeof g_r3_ctx,
                                             (const uint8_t *)tf, sizeof *tf, prep, sizeof prep) == 1 &&
                      dhw_aln_commit_check(prep, 232u) == 1 &&
                      dhw_aln_layer_allowed(0, 1, 3, (int64_t)g_r3_ctx.commit_blocked) == 1 &&
                      dhw_aln_app_blit((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                       (const uint8_t *)(uintptr_t)g_r3_ctx.app_surf_gpa, DHW_APP_SURF_SIZE,
                                       prep + 232, 72u) >= 0)
                         ? 1
                         : 0;
        uint64_t next_seq = 0;
        memcpy(&next_seq, prep + 304, 8u);
        (void)dhw_hal_commit_post((uint8_t *)&g_r3_ctx, sizeof g_r3_ctx,
                                  (uint8_t *)tf, sizeof *tf, ok, (int64_t)next_seq);
        return;
    }
    if (tf->rax == DHW_SYS_APP_EXIT) {
        g_r3_ctx.exited_clean = 1u;
        g_r3_ctx.app_exit_code = (uint32_t)tf->rdi;
        dhw_return_to_ring0(&g_r3_ctx, 0);
    }
    tf->rax = (uint64_t)-1;
}

int run_ring3_domain_ex(uint32_t dom_id, void (*entry_fn)(uint64_t), uint64_t arg0,
                        uint32_t commit_blocked, uint32_t preempt_ticks) {
    uint64_t cargs[4] = {dom_id, (uint64_t)(uintptr_t)u_pts[0].pml4,
                         (uint64_t)(uintptr_t)u_pts[1].pml4, commit_blocked};
    if (dhw_aln_init_r3_ctx((uint8_t *)&g_r3_ctx, sizeof g_r3_ctx,
                            (const uint8_t *)cargs, sizeof cargs) < 0) {
        return -1;
    }
    uint64_t stack_pa = g_r3_ctx.app_stack_gpa;
    uint64_t surf_pa = g_r3_ctx.app_surf_gpa;
    (void)dhw_hal_secure_zero((uint8_t *)(uintptr_t)stack_pa, DHW_APP_STACK_SIZE);
    (void)dhw_hal_secure_zero((uint8_t *)(uintptr_t)surf_pa, DHW_APP_SURF_SIZE);
    *(uint64_t *)(uintptr_t)(stack_pa + DHW_APP_STACK_SIZE - 8ull) = (uint64_t)(uintptr_t)ring3_exit_trampoline;

    (void)dhw_hal_lapic_arm_preempt((uint8_t *)(uintptr_t)DHW_LAPIC_BASE, 4096, (int64_t)preempt_ticks);
    int rc = dhw_enter_ring3(&g_r3_ctx, (uint64_t)(uintptr_t)entry_fn,
                             DHW_APP_STACK_VA + DHW_APP_STACK_SIZE - 8ull, arg0);
    if (dhw_hal_lapic_disarm((uint8_t *)(uintptr_t)DHW_LAPIC_BASE, 4096) != 0) {
        __asm__ volatile("sti\n\tnop\n\tcli" : : : "memory");
    }
    (void)dhw_hal_check_df((uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, (int64_t)read_rflags());
    (void)dhw_hal_secure_zero((uint8_t *)(uintptr_t)stack_pa, DHW_APP_STACK_SIZE);
    (void)dhw_hal_secure_zero((uint8_t *)(uintptr_t)surf_pa, DHW_APP_SURF_SIZE);
    return rc;
}

void guest_main(void) {
    init_hw_isolation();
    dhw_run_guest_orch();
}
