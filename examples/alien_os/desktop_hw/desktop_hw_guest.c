/* examples/alien_os/desktop_hw/desktop_hw_guest.c -- Bare-metal Ring-0 kernel, CR3/GDT/IDT/LAPIC & INT 0x80 */
#include "desktop_hw_guest_internal.h"

/* Minimal freestanding memory primitives for -nostdlib builds. */
void *memset(void *dst, int c, size_t n) {
    uint8_t *p = (uint8_t *)dst;
    for (size_t i = 0; i < n; ++i) p[i] = (uint8_t)c;
    return dst;
}

void *memcpy(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    const uint8_t *s = (const uint8_t *)src;
    for (size_t i = 0; i < n; ++i) d[i] = s[i];
    return dst;
}

void secure_zero(void *buf, size_t n) {
    volatile unsigned char *p = (volatile unsigned char *)buf;
    for (size_t i = 0; i < n; ++i) p[i] = 0u;
}

void serial_putc(char c) {
    outb(DHW_COM1_PORT, (uint8_t)c);
}

void serial_puts(const char *s) {
    while (*s) serial_putc(*s++);
}

void serial_put_u64(uint64_t v) {
    char buf[24];
    int n = 0;
    if (v == 0) {
        serial_putc('0');
        return;
    }
    while (v > 0 && n < 24) {
        buf[n++] = (char)('0' + (v % 10u));
        v /= 10u;
    }
    while (n > 0) serial_putc(buf[--n]);
}

void serial_put_i64(int64_t v) {
    if (v < 0) {
        serial_putc('-');
        serial_put_u64((uint64_t)(-(v + 1)) + 1ull);
    } else {
        serial_put_u64((uint64_t)v);
    }
}

void serial_put_hex32(uint32_t v) {
    static const char hex[16] = "0123456789ABCDEF";
    serial_puts("0x");
    for (int i = 7; i >= 0; --i) {
        serial_putc(hex[(v >> (i * 4)) & 0xFu]);
    }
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
               DHW_APP_SURF_SIZE == 0x00400000u && DHW_GPU_MMIO_BASE == 0xD0002000u &&
               DHW_TPM_CRB_BASE == 0xFED40000u && DHW_LAPIC_BASE == 0xFEE00000u &&
               DHW_VEC_PREEMPT == 32u && DHW_VEC_SPURIOUS == 255u &&
               DHW_SCREEN_W == 1280u && DHW_SCREEN_H == 800u && DHW_STRIP_H == 40u,
               "page-table, GDT/TSS/IDT, and MMIO/layout constants must match desktop_hw_guest_leaves.aln");

static DhwKernPts k_pts __attribute__((aligned(4096)));
static DhwUserPts u_pts[DHW_MAX_DOM_SLOTS] __attribute__((aligned(4096)));

static const uint64_t k_dom_stack_gpa[DHW_MAX_DOM_SLOTS] = {
    DHW_DOM0_STACK_GPA,
    DHW_DOM1_STACK_GPA
};
static const uint64_t k_dom_surf_gpa[DHW_MAX_DOM_SLOTS] = {
    DHW_DOM0_SURF_GPA,
    DHW_DOM1_SURF_GPA
};

static void lapic_init(void) {
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_SVR, 0x100u | DHW_VEC_SPURIOUS);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TPR, 0u);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TDCR, 0x3u);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_LVT_TIMER, 0x00010000u | DHW_VEC_PREEMPT);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TICR, 0u);
}

static void lapic_arm_preempt(uint32_t ticks) {
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_SVR, 0x100u | DHW_VEC_SPURIOUS);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TPR, 0u);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TDCR, 0x3u);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_LVT_TIMER, DHW_VEC_PREEMPT);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TICR, ticks);
}

static void lapic_disarm_and_drain(void) {
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_LVT_TIMER, 0x00010000u | DHW_VEC_PREEMPT);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TICR, 0u);
    if ((mmio_r32(DHW_LAPIC_BASE + DHW_LAPIC_IRR_VEC32) & 1u) != 0u) {
        __asm__ volatile("sti\n\tnop\n\tcli" : : : "memory");
    }
}

static void init_user_pt_slot(uint32_t slot) {
    uint64_t args[5] = {(uint64_t)(uintptr_t)&u_pts[slot], (uint64_t)(uintptr_t)__user_text_start,
                        (uint64_t)(uintptr_t)__user_text_end, k_dom_stack_gpa[slot], k_dom_surf_gpa[slot]};
    if (dhw_aln_init_user_pt((uint8_t *)&u_pts[slot], sizeof u_pts[slot],
                             (const uint8_t *)args, sizeof args) != 0) {
        outw(DHW_SHUTDOWN_PORT, DHW_SHUTDOWN_VAL);
        for (;;) __asm__ volatile("hlt");
    }
}

static void init_hw_isolation(void) {
    uint64_t iargs[8] = {
        (uint64_t)(uintptr_t)isr_unhandled_stub,
        (uint64_t)(uintptr_t)isr_unhandled_err_stub,
        (uint64_t)(uintptr_t)isr_ss_stub,
        (uint64_t)(uintptr_t)isr_gp_stub,
        (uint64_t)(uintptr_t)isr_pf_stub,
        (uint64_t)(uintptr_t)isr_timer_stub,
        (uint64_t)(uintptr_t)isr_spurious_stub,
        (uint64_t)(uintptr_t)isr_syscall_stub
    };
    if (dhw_aln_init_gdt_tss((uint8_t *)g_gdt, sizeof g_gdt, (uint8_t *)&g_tss, sizeof g_tss,
                             (int64_t)(uintptr_t)&g_tss,
                             (int64_t)(uintptr_t)(g_r0_trap_stack + sizeof(g_r0_trap_stack))) != 0 ||
        dhw_aln_init_idt((uint8_t *)g_idt, sizeof g_idt, (const uint8_t *)iargs, sizeof iargs) != 0) {
        outw(DHW_SHUTDOWN_PORT, DHW_SHUTDOWN_VAL);
        for (;;) __asm__ volatile("hlt");
    }
    DhwDescPtr gdtr = {(uint16_t)(sizeof(g_gdt) - 1u), (uint64_t)(uintptr_t)g_gdt};
    dhw_load_gdt_and_tss(&gdtr, 0x28u);
    DhwDescPtr idtr = {(uint16_t)(sizeof(g_idt) - 1u), (uint64_t)(uintptr_t)g_idt};
    dhw_load_idt(&idtr);

    if (dhw_aln_init_kern_pt((uint8_t *)&k_pts, sizeof k_pts, (int64_t)(uintptr_t)&k_pts) != 0) {
        outw(DHW_SHUTDOWN_PORT, DHW_SHUTDOWN_VAL);
        for (;;) __asm__ volatile("hlt");
    }
    for (uint32_t slot = 0; slot < DHW_MAX_DOM_SLOTS; ++slot) {
        init_user_pt_slot(slot);
    }

    memset(&g_r3_ctx, 0, sizeof g_r3_ctx);
    g_r3_ctx.kernel_cr3 = (uint64_t)(uintptr_t)k_pts.pml4;
    g_r3_ctx.app_cr3 = (uint64_t)(uintptr_t)u_pts[0].pml4;
    dhw_write_cr3(g_r3_ctx.kernel_cr3);
    lapic_init();
}

/* ---- Ring-0 Non-Aliasing & Scanout Custody Guards ---- */
int dhw_ring0_slices_disjoint(uint64_t a_ptr, uint64_t a_len, uint64_t b_ptr, uint64_t b_len) {
    return (int)dhw_aln_slices_disjoint((int64_t)a_ptr, (int64_t)a_len, (int64_t)b_ptr, (int64_t)b_len);
}

int dhw_ring0_check_fb_slice(uint64_t fb_ptr, uint64_t fb_len) {
    return (fb_ptr == DHW_FB_GPA && fb_len == (uint64_t)DHW_FB_BYTES) ? 1 : 0;
}

/* ---- Ring-0 Exception & Syscall (INT 0x80) Handlers ---- */
void ring0_fault_handler(uint64_t vec, uint64_t cr2, uint64_t err, uint64_t rip, uint64_t cs) {
    if ((read_rflags() & 0x400ull) != 0ull) g_r3_ctx.r0_df_nonzero = 1u;
    if ((cs & 3ull) != 3ull) {
        serial_puts("DESKTOP_HW_KERNEL_PANIC vec=");
        serial_put_u64(vec);
        serial_puts(" cr2=");
        serial_put_hex32((uint32_t)cr2);
        serial_puts(" err=");
        serial_put_u64(err);
        serial_puts(" rip=");
        serial_put_hex32((uint32_t)rip);
        serial_puts("\n");
        outw(DHW_SHUTDOWN_PORT, DHW_SHUTDOWN_VAL);
        for (;;) __asm__ volatile("hlt");
    }

    g_r3_ctx.faulted = 1u;
    g_r3_ctx.fault_vec = (uint32_t)vec;
    g_r3_ctx.fault_cr2 = cr2;
    g_r3_ctx.fault_err = err;
    g_r3_ctx.fault_rip = rip;

    serial_puts("DESKTOP_HW_APP_FAULT dom=");
    serial_put_u64(g_r3_ctx.active_dom);
    serial_puts(" vec=");
    serial_put_u64(vec);
    serial_puts(" cr2=");
    serial_put_hex32((uint32_t)cr2);
    serial_puts(" err=");
    serial_put_u64(err);
    serial_puts(" pf_user=");
    serial_put_u64((err & DHW_PF_USER) ? 1u : 0u);
    serial_puts(" action=quarantine_app\n");

    dhw_return_to_ring0(&g_r3_ctx, -1);
}

void ring0_syscall_dispatch(DhwTrapFrame *tf) {
    if ((read_rflags() & 0x400ull) != 0ull) g_r3_ctx.r0_df_nonzero = 1u;
    if ((tf->cs & 3ull) != 3ull) {
        tf->rax = (uint64_t)-1;
        return;
    }
    if (tf->rax == DHW_SYS_UI_COMMIT) {
        uint64_t dst_x = tf->rdi;
        uint64_t dst_y = tf->rsi;
        uint64_t w = tf->rdx;
        uint64_t h = tf->r10;
        uint64_t fbytes = (w <= DHW_SCREEN_W && h <= DHW_SCREEN_H) ? (w * h * 4ull) : 0ull;
        uint64_t next_seq = g_r3_ctx.frame_seq + 1ull;

        /* Gate every Ring-3 UI commit through the REAL compiled Alien Root 6 + Root 5 decision kernel! */
        int64_t cargs[29] = {
            1, 0, 1,                                         /* cap_active, tgt_dead, anc_alive */
            1, 1,                                            /* cap_boot, live_boot */
            (int64_t)g_r3_ctx.active_dom, (int64_t)g_r3_ctx.active_dom,
            1, 1, 1, 1, 1, 1,                                /* gen, tgt_ep, slot_ep */
            1, 1,                                            /* cap_kind=SURFACE(1), rights=COMMIT(1) */
            0, 1, 3,                                         /* kind=WINDOW(0), layer=APP(1), holder=APP(3) */
            (int64_t)next_seq, (int64_t)g_r3_ctx.frame_seq,  /* frame_seq, last_seq */
            (int64_t)fbytes, (int64_t)DHW_APP_SURF_SIZE,     /* frame_bytes, max_frame_bytes */
            2, 0, 0, 2,                                      /* cap_sinks=UI(2), hwm, fhwm, dom_sinks_ceil=2 */
            (int64_t)g_r3_ctx.commit_blocked,                /* quarantined (1 when locked/overlay) */
            1, 0                                             /* now_ms, lease_exp=0 (boot-long) */
        };
        int64_t aln_ok = dhw_aln_commit_check((const uint8_t *)cargs, sizeof(cargs));
        int64_t lay_ok = dhw_aln_layer_allowed(0, 1, 3, (int64_t)g_r3_ctx.commit_blocked);

        /* Enforce Alien Root 6/5 decision + TCB strip exclusion + per-domain clip rectangle. */
        uint64_t rargs[10] = {
            g_r3_ctx.app_surf_gpa, g_r3_ctx.clip_x, g_r3_ctx.clip_y, g_r3_ctx.clip_w, g_r3_ctx.clip_h,
            dst_x, dst_y, w, h, fbytes
        };
        if (aln_ok != 1 || lay_ok != 1 ||
            dhw_aln_check_commit_rect((const uint8_t *)rargs, sizeof rargs) != 1) {
            ++g_r3_ctx.commit_rejects;
            tf->rax = (uint64_t)-1;
            return;
        }
        int64_t bargs[9] = {
            (int64_t)dst_x, (int64_t)dst_y, (int64_t)w, (int64_t)h,
            (int64_t)(w * 4ull),
            (int64_t)g_r3_ctx.clip_x, (int64_t)g_r3_ctx.clip_y,
            (int64_t)(g_r3_ctx.clip_x + g_r3_ctx.clip_w),
            (int64_t)(g_r3_ctx.clip_y + g_r3_ctx.clip_h)
        };
        uint64_t bargs_pa = (uint64_t)(uintptr_t)bargs;
        if (!dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES) ||
            !dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, g_r3_ctx.app_surf_gpa, DHW_APP_SURF_SIZE) ||
            !dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, bargs_pa, sizeof(bargs)) ||
            !dhw_ring0_slices_disjoint(g_r3_ctx.app_surf_gpa, DHW_APP_SURF_SIZE, bargs_pa, sizeof(bargs))) {
            ++g_r3_ctx.commit_rejects;
            tf->rax = (uint64_t)-1;
            return;
        }
        int64_t blitted = dhw_aln_app_blit(
            (uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
            (const uint8_t *)(uintptr_t)g_r3_ctx.app_surf_gpa, DHW_APP_SURF_SIZE,
            (const uint8_t *)bargs, sizeof(bargs));
        if (blitted < 0) {
            ++g_r3_ctx.commit_rejects;
            tf->rax = (uint64_t)-1;
            return;
        }
        g_r3_ctx.frame_seq = next_seq;
        ++g_r3_ctx.commit_count;
        tf->rax = 0ull;
        return;
    }
    if (tf->rax == DHW_SYS_APP_EXIT) {
        g_r3_ctx.exited_clean = 1u;
        g_r3_ctx.app_exit_code = (uint32_t)tf->rdi;
        dhw_return_to_ring0(&g_r3_ctx, 0);
    }
    tf->rax = (uint64_t)-1;
}

static int dom_to_slot(uint32_t dom_id) {
    if (dom_id == 6u) return 0;
    if (dom_id == 4u) return 1;
    return -1;
}

int run_ring3_domain_ex(uint32_t dom_id, void (*entry_fn)(uint64_t), uint64_t arg0,
                        uint32_t commit_blocked, uint32_t preempt_ticks) {
    int slot = dom_to_slot(dom_id);
    if (slot < 0) return -1;

    uint64_t stack_pa = k_dom_stack_gpa[slot];
    uint64_t surf_pa = k_dom_surf_gpa[slot];
    secure_zero((void *)(uintptr_t)stack_pa, DHW_APP_STACK_SIZE);
    secure_zero((void *)(uintptr_t)surf_pa, DHW_APP_SURF_SIZE);
    *(uint64_t *)(uintptr_t)(stack_pa + DHW_APP_STACK_SIZE - 8ull) = (uint64_t)(uintptr_t)ring3_exit_trampoline;

    g_r3_ctx.app_cr3 = (uint64_t)(uintptr_t)u_pts[slot].pml4;
    g_r3_ctx.app_surf_gpa = surf_pa;
    g_r3_ctx.app_stack_gpa = stack_pa;
    g_r3_ctx.active_dom = dom_id;
    g_r3_ctx.active_slot = (uint32_t)slot;
    g_r3_ctx.commit_blocked = commit_blocked ? 1u : 0u;
    if (slot == 0) {
        g_r3_ctx.clip_x = 80u;  g_r3_ctx.clip_y = 120u;
        g_r3_ctx.clip_w = 460u; g_r3_ctx.clip_h = 320u;
    } else {
        g_r3_ctx.clip_x = 600u; g_r3_ctx.clip_y = 158u;
        g_r3_ctx.clip_w = 580u; g_r3_ctx.clip_h = 460u;
    }
    g_r3_ctx.exited_clean = 0u;
    g_r3_ctx.faulted = 0u;
    g_r3_ctx.fault_vec = 0u;
    g_r3_ctx.fault_cr2 = 0ull;
    g_r3_ctx.fault_err = 0ull;
    g_r3_ctx.fault_rip = 0ull;
    g_r3_ctx.commit_count = 0u;
    g_r3_ctx.commit_rejects = 0u;
    g_r3_ctx.app_exit_code = 0u;
    g_r3_ctx.r0_df_nonzero = 0u;

    lapic_arm_preempt(preempt_ticks);
    uint64_t user_rsp = DHW_APP_STACK_VA + DHW_APP_STACK_SIZE - 8ull;
    int rc = dhw_enter_ring3(&g_r3_ctx, (uint64_t)(uintptr_t)entry_fn, user_rsp, arg0);
    lapic_disarm_and_drain();
    if ((read_rflags() & 0x400ull) != 0ull) g_r3_ctx.r0_df_nonzero = 1u;

    secure_zero((void *)(uintptr_t)stack_pa, DHW_APP_STACK_SIZE);
    secure_zero((void *)(uintptr_t)surf_pa, DHW_APP_SURF_SIZE);
    return rc;
}

int run_ring3_domain(uint32_t dom_id, void (*entry_fn)(uint64_t), uint64_t arg0) {
    return run_ring3_domain_ex(dom_id, entry_fn, arg0, 0u, 625000u);
}

void guest_main(void) {
    init_hw_isolation();

    const DhwBootInfo *bi = (const DhwBootInfo *)(uintptr_t)DHW_BOOTINFO_GPA;
    if (bi->magic != DHW_BOOTINFO_MAGIC) {
        serial_puts("DESKTOP_HW_ERR bad_bootinfo_magic\n");
        return;
    }
    if (mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_MAGIC) != DHW_VIRTIO_MAGIC ||
        mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_DEVICE_ID) != DHW_VIRTIO_DEV_GPU ||
        mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_MAGIC) != DHW_VIRTIO_MAGIC ||
        mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_DEVICE_ID) != DHW_VIRTIO_DEV_INPUT ||
        mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_MAGIC) != DHW_VIRTIO_MAGIC ||
        mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_DEVICE_ID) != DHW_VIRTIO_DEV_BLK ||
        mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_MAGIC) != DHW_KS_MAGIC ||
        (mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_LOC_STATE_0) & 0x81u) != 0x81u) {
        serial_puts("DESKTOP_HW_ERR device_probe_failed\n");
        return;
    }

    mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FB_GPA, (uint32_t)DHW_FB_GPA);
    serial_puts("DESKTOP_HW_BOOT mode=1280x800 scenario=");
    serial_put_u64(bi->scenario);
    serial_puts("\n");

    uint32_t qms = bi->quiet_window_ms ? bi->quiet_window_ms : 400u;
    switch (bi->scenario) {
    case DHW_SCEN_A: run_guest_scenario_a(); break;
    case DHW_SCEN_B: run_guest_scenario_b(qms); break;
    case DHW_SCEN_C: run_guest_scenario_c(); break;
    case DHW_SCEN_D: run_guest_scenario_d(); break;
    case DHW_SCEN_E: run_guest_scenario_e(bi->sealed_wctr); break;
    case DHW_SCEN_F: run_guest_scenario_f(); break;
    case DHW_SCEN_G: run_guest_scenario_g(bi->sealed_wctr); break;
    case DHW_SCEN_H: run_guest_scenario_h(bi->blk_op); break;
    case DHW_SCEN_I: run_guest_scenario_i(bi->interactive_flags); break;
    default:
        serial_puts("DESKTOP_HW_ERR unknown_scenario\n");
        return;
    }
    serial_puts("DESKTOP_HW_OK\n");
}
