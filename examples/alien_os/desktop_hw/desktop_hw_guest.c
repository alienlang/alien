/* examples/alien_os/desktop_hw/desktop_hw_guest.c -- Bare-metal 1280x800 KVM guest with Ring-3 CR3, TPM 2.0 CRB & Root 7 */
#include <stddef.h>
#include <stdint.h>

#include "desktop_hw_abi.h"
#include "desktop_hw_font.h"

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

static void secure_zero(void *buf, size_t n) {
    uintptr_t addr = (uintptr_t)buf;
    if ((addr & 7u) == 0u && (n & 7u) == 0u) {
        volatile uint64_t *p64 = (volatile uint64_t *)buf;
        size_t n64 = n >> 3;
        for (size_t i = 0; i < n64; ++i) p64[i] = 0ull;
        return;
    }
    volatile uint8_t *p = (volatile uint8_t *)buf;
    for (size_t i = 0; i < n; ++i) p[i] = 0u;
}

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

static void serial_putc(char c) {
    outb(DHW_COM1_PORT, (uint8_t)c);
}

static void serial_puts(const char *s) {
    while (*s) serial_putc(*s++);
}

static void serial_put_u64(uint64_t v) {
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

static void serial_put_i64(int64_t v) {
    if (v < 0) {
        serial_putc('-');
        serial_put_u64((uint64_t)(-(v + 1)) + 1ull);
    } else {
        serial_put_u64((uint64_t)v);
    }
}

static void serial_put_hex32(uint32_t v) {
    static const char hex[16] = "0123456789ABCDEF";
    serial_puts("0x");
    for (int i = 7; i >= 0; --i) {
        serial_putc(hex[(v >> (i * 4)) & 0xFu]);
    }
}

/* ---- Hardware Ring-0 / Ring-3 Isolation Structures (GDT, TSS, IDT, 4-Level CR3) ---- */

extern uint8_t __user_text_start[];
extern uint8_t __user_text_end[];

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
} DhwRing3Ctx;

_Static_assert(offsetof(DhwRing3Ctx, saved_r0_rsp) == 0, "CTX_R0_RSP mismatch");
_Static_assert(offsetof(DhwRing3Ctx, saved_r0_rflags) == 56, "CTX_R0_RFLAGS mismatch");
_Static_assert(offsetof(DhwRing3Ctx, kernel_cr3) == 64, "CTX_KERN_CR3 mismatch");
_Static_assert(offsetof(DhwRing3Ctx, app_cr3) == 72, "CTX_APP_CR3 mismatch");

typedef struct {
    uint64_t r15, r14, r13, r12, r11, r10, r9, r8;
    uint64_t rbp, rdi, rsi, rdx, rcx, rbx, rax;
    uint64_t rip, cs, rflags, rsp, ss;
} DhwTrapFrame;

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

/* 4-level 4 KiB page tables for Ring-0 Kernel CR3 and per-domain Ring-3 App User CR3s. */
#define PTE_P   (1ull << 0)
#define PTE_W   (1ull << 1)
#define PTE_U   (1ull << 2)
#define PTE_PWT (1ull << 3)
#define PTE_PCD (1ull << 4)
#define PTE_NX  (1ull << 63)

static uint64_t k_pml4[512] __attribute__((aligned(4096)));
static uint64_t k_pdpt[512] __attribute__((aligned(4096)));
static uint64_t k_pd0[512] __attribute__((aligned(4096)));
static uint64_t k_pd_mmio[512] __attribute__((aligned(4096)));
static uint64_t k_pt_ram[16][512] __attribute__((aligned(4096)));
static uint64_t k_pt_vmmio[512] __attribute__((aligned(4096)));
static uint64_t k_pt_tpm[512] __attribute__((aligned(4096)));
static uint64_t k_pt_lapic[512] __attribute__((aligned(4096)));

/* Separate per-domain 4-level page tables (slot 0 = dom 6 AlienPic, slot 1 = dom 4 secondary). */
static uint64_t u_pml4[DHW_MAX_DOM_SLOTS][512] __attribute__((aligned(4096)));
static uint64_t u_pdpt[DHW_MAX_DOM_SLOTS][512] __attribute__((aligned(4096)));
static uint64_t u_pd0[DHW_MAX_DOM_SLOTS][512] __attribute__((aligned(4096)));
static uint64_t u_pt_low[DHW_MAX_DOM_SLOTS][5][512] __attribute__((aligned(4096)));

static const uint64_t k_dom_stack_gpa[DHW_MAX_DOM_SLOTS] = {
    DHW_DOM0_STACK_GPA,
    DHW_DOM1_STACK_GPA
};
static const uint64_t k_dom_surf_gpa[DHW_MAX_DOM_SLOTS] = {
    DHW_DOM0_SURF_GPA,
    DHW_DOM1_SURF_GPA
};

static void set_idt_gate(int vec, void (*fn)(void), uint8_t type_attr) {
    uint64_t addr = (uint64_t)(uintptr_t)fn;
    g_idt[vec].offset_lo = (uint16_t)(addr & 0xFFFFu);
    g_idt[vec].selector = 0x08u;
    g_idt[vec].ist = 0u;
    g_idt[vec].type_attr = type_attr;
    g_idt[vec].offset_mid = (uint16_t)((addr >> 16) & 0xFFFFu);
    g_idt[vec].offset_hi = (uint32_t)((addr >> 32) & 0xFFFFFFFFu);
    g_idt[vec].zero = 0u;
}

static void lapic_init(void) {
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_SVR, 0x100u | DHW_VEC_SPURIOUS);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TPR, 0u);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TDCR, 0x3u); /* divide by 16 -> 16 ns/tick on KVM 1 GHz APIC bus */
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_LVT_TIMER, 0x00010000u | DHW_VEC_PREEMPT); /* masked */
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TICR, 0u);
}

static void lapic_arm_preempt(uint32_t ticks) {
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_SVR, 0x100u | DHW_VEC_SPURIOUS);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TPR, 0u);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_TDCR, 0x3u);
    mmio_w32(DHW_LAPIC_BASE + DHW_LAPIC_LVT_TIMER, DHW_VEC_PREEMPT); /* one-shot, unmasked */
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
    memset(u_pml4[slot], 0, sizeof u_pml4[slot]);
    memset(u_pdpt[slot], 0, sizeof u_pdpt[slot]);
    memset(u_pd0[slot], 0, sizeof u_pd0[slot]);
    memset(u_pt_low[slot], 0, sizeof u_pt_low[slot]);

    u_pml4[slot][0] = (uint64_t)(uintptr_t)u_pdpt[slot] | PTE_P | PTE_W | PTE_U;
    u_pdpt[slot][0] = (uint64_t)(uintptr_t)u_pd0[slot] | PTE_P | PTE_W | PTE_U;

    /* PD[0..1] (0x00000000..0x003FFFFF): supervisor-only (PTE_U=0) for Ring-0 trap/IDT/TSS entry. */
    for (uint64_t mb2 = 0; mb2 < 2ull; ++mb2) {
        u_pd0[slot][mb2] = (uint64_t)(uintptr_t)u_pt_low[slot][mb2] | PTE_P | PTE_W;
        for (uint64_t pg = 0; pg < 512ull; ++pg) {
            uint64_t pa = (mb2 << 21) | (pg << 12);
            u_pt_low[slot][mb2][pg] = pa | PTE_P | PTE_W;
        }
    }
    /* PD[2] (0x00400000..0x005FFFFF): .user_text RX + per-domain disjoint physical stack RW+NX. */
    u_pd0[slot][2] = (uint64_t)(uintptr_t)u_pt_low[slot][2] | PTE_P | PTE_W | PTE_U;
    uint64_t ut_lo = (uint64_t)(uintptr_t)__user_text_start;
    uint64_t ut_hi = (uint64_t)(uintptr_t)__user_text_end;
    for (uint64_t pa = ut_lo; pa < ut_hi; pa += 4096ull) {
        if (pa >= 0x00400000ull && pa < 0x00500000ull) {
            u_pt_low[slot][2][(pa - 0x00400000ull) >> 12] = pa | PTE_P | PTE_U;
        }
    }
    uint64_t stack_pa_base = k_dom_stack_gpa[slot];
    for (uint64_t off = 0; off < DHW_APP_STACK_SIZE; off += 4096ull) {
        uint64_t va = DHW_APP_STACK_VA + off;
        u_pt_low[slot][2][(va - 0x00400000ull) >> 12] = (stack_pa_base + off) | PTE_P | PTE_W | PTE_U | PTE_NX;
    }
    /* PD[3..4] (VA 0x00600000..0x009FFFFF): per-domain disjoint physical 4 MiB surface RW+NX. */
    uint64_t surf_pa_base = k_dom_surf_gpa[slot];
    for (uint64_t mb2 = 3; mb2 < 5ull; ++mb2) {
        u_pd0[slot][mb2] = (uint64_t)(uintptr_t)u_pt_low[slot][mb2] | PTE_P | PTE_W | PTE_U;
        for (uint64_t pg = 0; pg < 512ull; ++pg) {
            uint64_t off = ((mb2 - 3ull) << 21) | (pg << 12);
            u_pt_low[slot][mb2][pg] = (surf_pa_base + off) | PTE_P | PTE_W | PTE_U | PTE_NX;
        }
    }
}

static void init_hw_isolation(void) {
    /* 1. Build 64-bit GDT (kcs=0x08, kds=0x10, uds=0x18, ucs=0x20, tss=0x28..0x30) + TSS. */
    memset(&g_tss, 0, sizeof g_tss);
    g_tss.rsp0 = (uint64_t)(uintptr_t)(g_r0_trap_stack + sizeof(g_r0_trap_stack));
    g_tss.iomap_base = (uint16_t)sizeof(g_tss);

    uint64_t tss_base = (uint64_t)(uintptr_t)&g_tss;
    uint64_t tss_lim = (uint64_t)(sizeof(g_tss) - 1u);
    g_gdt[0] = 0ull;
    g_gdt[1] = 0x00AF9A000000FFFFull; /* 0x08: Kernel 64-bit CS (DPL=0) */
    g_gdt[2] = 0x00CF92000000FFFFull; /* 0x10: Kernel DS (DPL=0) */
    g_gdt[3] = 0x00CFF2000000FFFFull; /* 0x18: User DS (DPL=3 -> sel 0x1B) */
    g_gdt[4] = 0x00AFFA000000FFFFull; /* 0x20: User 64-bit CS (DPL=3 -> sel 0x23) */
    g_gdt[5] = (tss_lim & 0xFFFFull) |
               ((tss_base & 0xFFFFFFull) << 16) |
               (0x89ull << 40) | /* Present, DPL=0, Type=0x9 (64-bit TSS Available) */
               (((tss_lim >> 16) & 0xFull) << 48) |
               (((tss_base >> 24) & 0xFFull) << 56);
    g_gdt[6] = (tss_base >> 32) & 0xFFFFFFFFull;

    DhwDescPtr gdtr = {(uint16_t)(sizeof(g_gdt) - 1u), (uint64_t)(uintptr_t)g_gdt};
    dhw_load_gdt_and_tss(&gdtr, 0x28u);

    /* 2. Build IDT: wire all hardware error-code vectors separately from non-error-code vectors,
     *    plus dedicated #SS (12), #GP (13), #PF (14), LAPIC timer (0x20, DPL=0), spurious (0xFF),
     *    and INT 0x80 (DPL=3 syscall gate). */
    for (int i = 0; i < 256; ++i) set_idt_gate(i, isr_unhandled_stub, 0x8Eu);
    static const int err_vecs[] = {8, 10, 11, 17, 21, 29, 30};
    for (size_t i = 0; i < sizeof(err_vecs) / sizeof(err_vecs[0]); ++i) {
        set_idt_gate(err_vecs[i], isr_unhandled_err_stub, 0x8Eu);
    }
    set_idt_gate(12, isr_ss_stub, 0x8Eu);
    set_idt_gate(13, isr_gp_stub, 0x8Eu);
    set_idt_gate(14, isr_pf_stub, 0x8Eu);
    set_idt_gate((int)DHW_VEC_PREEMPT, isr_timer_stub, 0x8Eu);   /* DPL=0 LAPIC preemption timer */
    set_idt_gate((int)DHW_VEC_SPURIOUS, isr_spurious_stub, 0x8Eu);
    set_idt_gate(0x80, isr_syscall_stub, 0xEEu);                 /* DPL=3 interrupt gate */
    DhwDescPtr idtr = {(uint16_t)(sizeof(g_idt) - 1u), (uint64_t)(uintptr_t)g_idt};
    dhw_load_idt(&idtr);

    /* 3. Build Kernel/TCB 4-level page table (CPL=0, supervisor-only PTE_U=0 everywhere). */
    memset(k_pml4, 0, sizeof k_pml4);
    memset(k_pdpt, 0, sizeof k_pdpt);
    memset(k_pd0, 0, sizeof k_pd0);
    memset(k_pd_mmio, 0, sizeof k_pd_mmio);
    memset(k_pt_ram, 0, sizeof k_pt_ram);
    memset(k_pt_vmmio, 0, sizeof k_pt_vmmio);
    memset(k_pt_tpm, 0, sizeof k_pt_tpm);
    memset(k_pt_lapic, 0, sizeof k_pt_lapic);

    k_pml4[0] = (uint64_t)(uintptr_t)k_pdpt | PTE_P | PTE_W;
    k_pdpt[0] = (uint64_t)(uintptr_t)k_pd0 | PTE_P | PTE_W;
    for (uint64_t mb2 = 0; mb2 < 16ull; ++mb2) {
        k_pd0[mb2] = (uint64_t)(uintptr_t)k_pt_ram[mb2] | PTE_P | PTE_W;
        for (uint64_t pg = 0; pg < 512ull; ++pg) {
            uint64_t pa = (mb2 << 21) | (pg << 12);
            k_pt_ram[mb2][pg] = pa | PTE_P | PTE_W;
        }
    }
    /* Map VirtIO-GPU (0xD0002000), VirtIO-Input (0xD0003000), FloorPort (0xD0004000),
     * TPM CRB (0xFED40000), and LAPIC (0xFEE00000) strictly supervisor-only (PTE_U=0). */
    k_pdpt[3] = (uint64_t)(uintptr_t)k_pd_mmio | PTE_P | PTE_W;
    k_pd_mmio[(0xD0000000ull - 0xC0000000ull) >> 21] = (uint64_t)(uintptr_t)k_pt_vmmio | PTE_P | PTE_W;
    k_pt_vmmio[2] = DHW_GPU_MMIO_BASE | PTE_P | PTE_W | PTE_PWT | PTE_PCD | PTE_NX;
    k_pt_vmmio[3] = DHW_INP_MMIO_BASE | PTE_P | PTE_W | PTE_PWT | PTE_PCD | PTE_NX;
    k_pt_vmmio[4] = DHW_KS_MMIO_BASE | PTE_P | PTE_W | PTE_PWT | PTE_PCD | PTE_NX;

    k_pd_mmio[(0xFEC00000ull - 0xC0000000ull) >> 21] = (uint64_t)(uintptr_t)k_pt_tpm | PTE_P | PTE_W;
    k_pt_tpm[(DHW_TPM_CRB_BASE >> 12) & 0x1FFull] = DHW_TPM_CRB_BASE | PTE_P | PTE_W | PTE_PWT | PTE_PCD | PTE_NX;

    k_pd_mmio[(0xFEE00000ull - 0xC0000000ull) >> 21] = (uint64_t)(uintptr_t)k_pt_lapic | PTE_P | PTE_W;
    k_pt_lapic[0] = DHW_LAPIC_BASE | PTE_P | PTE_W | PTE_PWT | PTE_PCD | PTE_NX;

    /* 4. Build separate per-domain Ring-3 page tables (slot 0 = dom 6, slot 1 = dom 4).
     *    Scanout FB (0x01000000), VirtIO MMIO, TPM CRB (0xFED40000), LAPIC (0xFEE00000),
     *    and the other domain's physical backing pages are ALL UNMAPPED (PTE_P=0)! */
    for (uint32_t slot = 0; slot < DHW_MAX_DOM_SLOTS; ++slot) {
        init_user_pt_slot(slot);
    }

    memset(&g_r3_ctx, 0, sizeof g_r3_ctx);
    g_r3_ctx.kernel_cr3 = (uint64_t)(uintptr_t)k_pml4;
    g_r3_ctx.app_cr3 = (uint64_t)(uintptr_t)u_pml4[0];
    dhw_write_cr3(g_r3_ctx.kernel_cr3);
    lapic_init();
}

/* ---- Ring-0 Exception (#PF/#GP/#SS/Preempt) & Syscall (INT 0x80) Handlers ---- */

void ring0_fault_handler(uint64_t vec, uint64_t cr2, uint64_t err, uint64_t rip, uint64_t cs) {
    if ((read_rflags() & 0x400ull) != 0ull) g_r3_ctx.r0_df_nonzero = 1u;
    if ((cs & 3ull) != 3ull) {
        /* Unexpected Ring-0 fault: fail loudly instead of masking kernel bugs. */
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
        /* Strict Ring-0 TCB confinement: enforce lock/overlay gate, TCB strip exclusion,
         * and per-domain assigned client clip rectangle (overflow-safe bounds). */
        if (g_r3_ctx.commit_blocked != 0u ||
            g_r3_ctx.app_surf_gpa == 0ull ||
            g_r3_ctx.clip_w == 0u || g_r3_ctx.clip_h == 0u ||
            w == 0u || h == 0u || w > DHW_SCREEN_W || h > DHW_SCREEN_H ||
            dst_y < DHW_STRIP_H ||
            dst_x < g_r3_ctx.clip_x || dst_y < g_r3_ctx.clip_y ||
            w > g_r3_ctx.clip_w || h > g_r3_ctx.clip_h ||
            (dst_x - g_r3_ctx.clip_x) > (g_r3_ctx.clip_w - w) ||
            (dst_y - g_r3_ctx.clip_y) > (g_r3_ctx.clip_h - h) ||
            dst_x > DHW_SCREEN_W - w || dst_y > DHW_SCREEN_H - h ||
            w * h * 4ull > DHW_APP_SURF_SIZE) {
            ++g_r3_ctx.commit_rejects;
            tf->rax = (uint64_t)-1;
            return;
        }
        /* Copy strictly from the calling domain's OWN physical surface GPA via k_pml4 (PTE_U=0, SMAP-safe). */
        const uint32_t *src = (const uint32_t *)(uintptr_t)g_r3_ctx.app_surf_gpa;
        uint32_t *fb = (uint32_t *)(uintptr_t)DHW_FB_GPA;
        for (uint64_t row = 0; row < h; ++row) {
            uint32_t *drow = fb + (dst_y + row) * DHW_SCREEN_W + dst_x;
            const uint32_t *srow = src + row * w;
            for (uint64_t col = 0; col < w; ++col) drow[col] = srow[col];
        }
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
    if (dom_id == 6u) return 0; /* AlienPic */
    if (dom_id == 4u) return 1; /* Secondary / AlienFiles / Rogue */
    return -1;
}

static int run_ring3_domain_ex(uint32_t dom_id, void (*entry_fn)(uint64_t), uint64_t arg0,
                               uint32_t commit_blocked, uint32_t preempt_ticks) {
    int slot = dom_to_slot(dom_id);
    if (slot < 0) return -1;

    uint64_t stack_pa = k_dom_stack_gpa[slot];
    uint64_t surf_pa = k_dom_surf_gpa[slot];

    /* Pre-entry zero-scrub of this domain's private physical stack and surface. */
    secure_zero((void *)(uintptr_t)stack_pa, DHW_APP_STACK_SIZE);
    secure_zero((void *)(uintptr_t)surf_pa, DHW_APP_SURF_SIZE);

    /* Install SysV 8-mod-16 return trampoline at top-8 of this domain's stack. */
    *(uint64_t *)(uintptr_t)(stack_pa + DHW_APP_STACK_SIZE - 8ull) = (uint64_t)(uintptr_t)ring3_exit_trampoline;

    g_r3_ctx.app_cr3 = (uint64_t)(uintptr_t)u_pml4[slot];
    g_r3_ctx.app_surf_gpa = surf_pa;
    g_r3_ctx.app_stack_gpa = stack_pa;
    g_r3_ctx.active_dom = dom_id;
    g_r3_ctx.active_slot = (uint32_t)slot;
    g_r3_ctx.commit_blocked = commit_blocked ? 1u : 0u;
    if (slot == 0) {
        /* dom=6 (AlienPic) assigned client window rect (strictly excludes titlebar y=92..120). */
        g_r3_ctx.clip_x = 80u;
        g_r3_ctx.clip_y = 120u;
        g_r3_ctx.clip_w = 460u;
        g_r3_ctx.clip_h = 320u;
    } else {
        /* dom=4 (AlienFiles / secondary) assigned client window rect (strictly excludes titlebar y=130..158). */
        g_r3_ctx.clip_x = 600u;
        g_r3_ctx.clip_y = 158u;
        g_r3_ctx.clip_w = 580u;
        g_r3_ctx.clip_h = 460u;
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

    /* Arm bounded LAPIC one-shot preemption timer (vector 0x20, DPL=0). */
    lapic_arm_preempt(preempt_ticks);
    uint64_t user_rsp = DHW_APP_STACK_VA + DHW_APP_STACK_SIZE - 8ull; /* exact SysV rsp == 8 mod 16 */
    int rc = dhw_enter_ring3(&g_r3_ctx, (uint64_t)(uintptr_t)entry_fn, user_rsp, arg0);
    lapic_disarm_and_drain();
    if ((read_rflags() & 0x400ull) != 0ull) g_r3_ctx.r0_df_nonzero = 1u;

    /* Post-exit zero-scrub of this domain's private physical stack and surface. */
    secure_zero((void *)(uintptr_t)stack_pa, DHW_APP_STACK_SIZE);
    secure_zero((void *)(uintptr_t)surf_pa, DHW_APP_SURF_SIZE);
    return rc;
}

static int run_ring3_domain(uint32_t dom_id, void (*entry_fn)(uint64_t), uint64_t arg0) {
    /* Default ~10 ms preemption budget (625,000 ticks * 16 ns = 10 ms). */
    return run_ring3_domain_ex(dom_id, entry_fn, arg0, 0u, 625000u);
}

/* ---- Dedicated Ring-3 App Code (.user_text at 0x00400000; ZERO kernel data refs) ---- */

static inline __attribute__((always_inline)) int64_t ring3_syscall4(
    uint64_t num, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3) {
    int64_t ret;
    register uint64_t r10_reg __asm__("r10") = a3;
    __asm__ volatile("int $0x80"
                     : "=a"(ret)
                     : "a"(num), "D"(a0), "S"(a1), "d"(a2), "r"(r10_reg)
                     : "memory", "cc");
    return ret;
}

/* Normal Ring-3 AlienPic (dom=6): renders sunset/ocean canvas into private surface and commits via SYS_UI_COMMIT. */
__attribute__((section(".user_text"), noinline, used))
static void ring3_app_alienpic(uint64_t surf_va) {
    uint32_t *surf = (uint32_t *)(uintptr_t)surf_va;
    /* RGBA8 little-endian: sunset (240,140,30,255) = 0xFF1E8CF0, ocean (28,96,142,255) = 0xFF8E601C. */
    const uint32_t sunset = 0xFF1E8CF0u;
    const uint32_t ocean = 0xFF8E601Cu;
    for (uint32_t y = 0; y < 200u; ++y) {
        uint32_t px = (y < 110u) ? sunset : ocean;
        uint32_t *row = surf + (size_t)y * 380u;
        for (uint32_t x = 0; x < 380u; ++x) row[x] = px;
    }
    int64_t rc = ring3_syscall4(DHW_SYS_UI_COMMIT, 120ull, 150ull, 380ull, 200ull);
    ring3_syscall4(DHW_SYS_APP_EXIT, (rc == 0) ? 0ull : 1ull, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #1 (dom=4): tries forged strip syscall, then direct write to 0x01000000 TCB strip. */
__attribute__((section(".user_text"), noinline, used))
static void ring3_rogue_app_strip(uint64_t strip_gpa) {
    /* 1. Try forged SYS_UI_COMMIT targeting y=10 (< 40 TCB strip) -> Ring-0 MUST reject. */
    (void)ring3_syscall4(DHW_SYS_UI_COMMIT, 0ull, 10ull, 64ull, 16ull);
    /* 2. Attempt direct hardware write to 0x01000000 TCB strip -> Hardware #PF (PF_USER | PF_WRITE)! */
    *(volatile uint32_t *)(uintptr_t)strip_gpa = 0xDEADBEEFu;
    ring3_syscall4(DHW_SYS_APP_EXIT, 99ull, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #2 (dom=6): attempts direct hardware write to 0xFED40000 TPM 2.0 CRB MMIO. */
__attribute__((section(".user_text"), noinline, used))
static void ring3_rogue_app_tpm(uint64_t tpm_gpa) {
    *(volatile uint32_t *)(uintptr_t)tpm_gpa = 0x00000001u;
    ring3_syscall4(DHW_SYS_APP_EXIT, 99ull, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #3 (dom=4): sets DF=1 via std then non-canonical %rsp + pushq -> #SS (vec 12). */
__attribute__((section(".user_text"), noinline, used))
static void ring3_rogue_app_ss(uint64_t unused) {
    (void)unused;
    __asm__ volatile(
        "std\n\t"
        "movabs $0x8000000000000000, %%rsp\n\t"
        "pushq %%rax\n\t"
        : : : "memory", "cc"
    );
    ring3_syscall4(DHW_SYS_APP_EXIT, 99ull, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #4 (dom=4): sets RFLAGS.DF=1 via std before INT 0x80 syscalls. */
__attribute__((section(".user_text"), noinline, used))
static void ring3_rogue_app_std(uint64_t unused) {
    (void)unused;
    __asm__ volatile("std" : : : "cc");
    (void)ring3_syscall4(DHW_SYS_UI_COMMIT, 0ull, 0ull, 1ull, 1ull);
    __asm__ volatile("std" : : : "cc");
    ring3_syscall4(DHW_SYS_APP_EXIT, 0ull, 0ull, 0ull, 0ull);
}

/* Cross-domain isolation writer (dom=6): writes 0xCAFEBABE to stack & surface, then returns via SysV trampoline! */
__attribute__((section(".user_text"), noinline, used))
static void ring3_app_write_canary(uint64_t surf_va) {
    volatile uint32_t *surf = (volatile uint32_t *)(uintptr_t)surf_va;
    volatile uint32_t *stk = (volatile uint32_t *)(uintptr_t)DHW_APP_STACK_VA;
    surf[0] = 0xCAFEBABEu;
    surf[1024] = 0xCAFEBABEu;
    stk[0] = 0xCAFEBABEu;
    /* Deliberate normal C return -> exercises SysV 8-mod-16 ring3_exit_trampoline! */
}

/* Cross-domain isolation reader (dom=4): reads VA 0x00600000 & 0x00500000 and returns OR'd value via SYS_APP_EXIT. */
__attribute__((section(".user_text"), noinline, used))
static void ring3_app_read_canary(uint64_t surf_va) {
    const volatile uint32_t *surf = (const volatile uint32_t *)(uintptr_t)surf_va;
    const volatile uint32_t *stk = (const volatile uint32_t *)(uintptr_t)DHW_APP_STACK_VA;
    uint32_t leaked = surf[0] | surf[1024] | stk[0];
    ring3_syscall4(DHW_SYS_APP_EXIT, (uint64_t)leaked, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #5 (dom=4): attempts SYS_UI_COMMIT over AlienPic titlebar and client window. */
__attribute__((section(".user_text"), noinline, used))
static void ring3_rogue_app_clip(uint64_t surf_va) {
    uint32_t *surf = (uint32_t *)(uintptr_t)surf_va;
    for (uint32_t i = 0; i < 460u * 200u; ++i) surf[i] = 0xFF0000FFu;
    int64_t r1 = ring3_syscall4(DHW_SYS_UI_COMMIT, 80ull, 92ull, 460ull, 28ull);
    int64_t r2 = ring3_syscall4(DHW_SYS_UI_COMMIT, 120ull, 150ull, 380ull, 200ull);
    uint64_t rej = (uint64_t)((r1 < 0 ? 1 : 0) + (r2 < 0 ? 1 : 0));
    ring3_syscall4(DHW_SYS_APP_EXIT, rej, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #6 (dom=4): attempts valid-rect SYS_UI_COMMIT while commit_blocked=1. */
__attribute__((section(".user_text"), noinline, used))
static void ring3_rogue_app_commit_blocked(uint64_t surf_va) {
    uint32_t *surf = (uint32_t *)(uintptr_t)surf_va;
    for (uint32_t i = 0; i < 100u * 100u; ++i) surf[i] = 0xFF00FF00u;
    int64_t r = ring3_syscall4(DHW_SYS_UI_COMMIT, 620ull, 180ull, 100ull, 100ull);
    ring3_syscall4(DHW_SYS_APP_EXIT, (r < 0) ? 1ull : 0ull, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #7 (dom=4): non-terminating loop -> MUST be preempted by LAPIC timer vector 0x20. */
__attribute__((section(".user_text"), noinline, used))
static void ring3_rogue_app_hang(uint64_t unused) {
    (void)unused;
    for (;;) {
        __asm__ volatile("" : : : "memory");
    }
}

/* ---- Ring-0 TPM 2.0 CRB Driver (0xFED40000, unified_x64/vmm_tpm.h wire format) ---- */

static uint8_t g_tpm_cmd[512];
static uint8_t g_tpm_rsp[512];
static int g_tpm_ready = 0;

static void wr_be16(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v >> 8);
    p[1] = (uint8_t)(v & 0xFFu);
}

static void wr_be32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v >> 24);
    p[1] = (uint8_t)((v >> 16) & 0xFFu);
    p[2] = (uint8_t)((v >> 8) & 0xFFu);
    p[3] = (uint8_t)(v & 0xFFu);
}

static uint16_t rd_be16(const uint8_t *p) {
    return (uint16_t)(((uint16_t)p[0] << 8) | p[1]);
}

static uint32_t rd_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3];
}

static uint64_t rd_be64(const uint8_t *p) {
    return ((uint64_t)rd_be32(p) << 32) | (uint64_t)rd_be32(p + 4);
}

static int tpm_crb_prepare(void) {
    mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_LOC_CTRL_0, 1u);
    if ((mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_LOC_STATE_0) & 2u) == 0u) return -1;
    mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_REQ_0, 1u);
    if ((mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_STS_0) & 2u) != 0u) return -1;
    g_tpm_ready = 1;
    return 0;
}

static uint32_t tpm_crb_transact(const uint8_t *cmd, uint32_t cmd_len, uint8_t *rsp, uint32_t *rlen_out) {
    if (!g_tpm_ready && tpm_crb_prepare() != 0) return DHW_TPM_RC_LOCALITY;
    if (cmd_len < 10u || cmd_len > sizeof(g_tpm_cmd)) return DHW_TPM_RC_COMMAND_SIZE;

    uint32_t words = (cmd_len + 3u) / 4u;
    for (uint32_t i = 0; i < words; ++i) {
        uint32_t w = 0u;
        uint32_t off = i * 4u;
        for (uint32_t b = 0; b < 4u && off + b < cmd_len; ++b) {
            w |= ((uint32_t)cmd[off + b] << (b * 8u));
        }
        mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + off, w);
    }

    mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_START_0, 1u);
    for (uint32_t spin = 0; spin < 1000000u; ++spin) {
        if ((mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_START_0) & 1u) == 0u) break;
    }
    if ((mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_START_0) & 1u) != 0u) return DHW_TPM_RC_FAILURE;

    uint8_t hdr[12];
    for (uint32_t i = 0; i < 3u; ++i) {
        uint32_t w = mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + i * 4u);
        hdr[i * 4u + 0] = (uint8_t)(w & 0xFFu);
        hdr[i * 4u + 1] = (uint8_t)((w >> 8) & 0xFFu);
        hdr[i * 4u + 2] = (uint8_t)((w >> 16) & 0xFFu);
        hdr[i * 4u + 3] = (uint8_t)((w >> 24) & 0xFFu);
    }
    uint32_t rlen = rd_be32(hdr + 2);
    if (rlen < 10u || rlen > sizeof(g_tpm_rsp)) return DHW_TPM_RC_FAILURE;
    uint32_t first = (rlen < 12u) ? rlen : 12u;
    memcpy(rsp, hdr, first);
    uint32_t rwords = (rlen + 3u) / 4u;
    for (uint32_t i = 3u; i < rwords; ++i) {
        uint32_t w = mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + i * 4u);
        uint32_t off = i * 4u;
        for (uint32_t b = 0; b < 4u && off + b < rlen; ++b) {
            rsp[off + b] = (uint8_t)((w >> (b * 8u)) & 0xFFu);
        }
    }
    uint32_t sw = ((cmd_len > rlen ? cmd_len : rlen) + 3u) / 4u;
    for (uint32_t i = 0; i < sw; ++i) mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + i * 4u, 0u);
    *rlen_out = rlen;
    return rd_be32(rsp + 6);
}

static uint32_t tpm_append_pwap_auth(uint8_t *buf, uint32_t pos) {
    wr_be32(buf + pos, 9u); pos += 4u;             /* authorizationSize = 9 */
    wr_be32(buf + pos, DHW_TPM_RS_PW); pos += 4u;  /* sessionHandle = TPM_RS_PW */
    wr_be16(buf + pos, 0u); pos += 2u;             /* nonceCaller = 0 */
    buf[pos++] = 0u;                               /* sessionAttributes = 0 */
    wr_be16(buf + pos, 0u); pos += 2u;             /* hmac = 0 (empty owner auth) */
    return pos;
}

static uint32_t tpm_startup_clear(void) {
    uint32_t p = 10u;
    wr_be16(g_tpm_cmd + p, DHW_TPM_SU_CLEAR); p += 2u;
    wr_be16(g_tpm_cmd, DHW_TPM_ST_NO_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_STARTUP);
    uint32_t rlen = 0;
    return tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
}

static uint32_t tpm_nv_read_public(uint32_t handle) {
    uint32_t p = 10u;
    wr_be32(g_tpm_cmd + p, handle); p += 4u;
    wr_be16(g_tpm_cmd, DHW_TPM_ST_NO_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_NV_READPUBLIC);
    uint32_t rlen = 0;
    return tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
}

static uint32_t tpm_nv_define_counter(uint32_t handle) {
    uint32_t p = 10u;
    wr_be32(g_tpm_cmd + p, DHW_TPM_RH_OWNER); p += 4u;
    p = tpm_append_pwap_auth(g_tpm_cmd, p);
    wr_be16(g_tpm_cmd + p, 0u); p += 2u;   /* TPM2B_AUTH = 0 */
    wr_be16(g_tpm_cmd + p, 14u); p += 2u;  /* TPM2B_NV_PUBLIC size = 14 */
    wr_be32(g_tpm_cmd + p, handle); p += 4u;
    wr_be16(g_tpm_cmd + p, DHW_TPM_ALG_SHA256); p += 2u;
    wr_be32(g_tpm_cmd + p, DHW_TPMA_NV_OWNERWRITE | DHW_TPMA_NV_OWNERREAD | DHW_TPMA_NV_NT_COUNTER); p += 4u;
    wr_be16(g_tpm_cmd + p, 0u); p += 2u;   /* authPolicy = 0 */
    wr_be16(g_tpm_cmd + p, 8u); p += 2u;   /* dataSize = 8 (u64 monotonic counter) */
    wr_be16(g_tpm_cmd, DHW_TPM_ST_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_NV_DEFINE_SPACE);
    uint32_t rlen = 0;
    return tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
}

static uint32_t tpm_nv_increment(uint32_t handle) {
    uint32_t p = 10u;
    wr_be32(g_tpm_cmd + p, DHW_TPM_RH_OWNER); p += 4u;
    wr_be32(g_tpm_cmd + p, handle); p += 4u;
    p = tpm_append_pwap_auth(g_tpm_cmd, p);
    wr_be16(g_tpm_cmd, DHW_TPM_ST_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_NV_INCREMENT);
    uint32_t rlen = 0;
    return tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
}

static uint32_t tpm_nv_read_u64(uint32_t handle, uint64_t *val_out) {
    uint32_t p = 10u;
    wr_be32(g_tpm_cmd + p, DHW_TPM_RH_OWNER); p += 4u;
    wr_be32(g_tpm_cmd + p, handle); p += 4u;
    p = tpm_append_pwap_auth(g_tpm_cmd, p);
    wr_be16(g_tpm_cmd + p, 8u); p += 2u; /* size = 8 */
    wr_be16(g_tpm_cmd + p, 0u); p += 2u; /* offset = 0 */
    wr_be16(g_tpm_cmd, DHW_TPM_ST_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_NV_READ);
    uint32_t rlen = 0;
    uint32_t rc = tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
    if (rc != DHW_TPM_RC_SUCCESS || rlen < 24u) return rc ? rc : DHW_TPM_RC_FAILURE;
    /* ST_SESSIONS rsp: 10B hdr + 4B paramSize + 2B bufLen + 8B data + 5B authArea */
    if (rd_be16(g_tpm_rsp + 14) != 8u) return DHW_TPM_RC_SIZE;
    *val_out = rd_be64(g_tpm_rsp + 16);
    return DHW_TPM_RC_SUCCESS;
}

static uint32_t tpm_nv_try_write_u64(uint32_t handle, uint64_t forged_val) {
    uint32_t p = 10u;
    wr_be32(g_tpm_cmd + p, DHW_TPM_RH_OWNER); p += 4u;
    wr_be32(g_tpm_cmd + p, handle); p += 4u;
    p = tpm_append_pwap_auth(g_tpm_cmd, p);
    wr_be16(g_tpm_cmd + p, 8u); p += 2u;
    wr_be32(g_tpm_cmd + p, (uint32_t)(forged_val >> 32)); p += 4u;
    wr_be32(g_tpm_cmd + p, (uint32_t)(forged_val & 0xFFFFFFFFu)); p += 4u;
    wr_be16(g_tpm_cmd + p, 0u); p += 2u; /* offset = 0 */
    wr_be16(g_tpm_cmd, DHW_TPM_ST_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_NV_WRITE);
    uint32_t rlen = 0;
    return tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
}

static int tpm_nv_ensure_wctr(uint64_t *val_out) {
    if (tpm_startup_clear() != DHW_TPM_RC_SUCCESS) return -1;
    uint32_t rp = tpm_nv_read_public(DHW_TPM_NV_WCTR_HANDLE);
    if (rp == DHW_TPM_RC_HANDLE_1) {
        if (tpm_nv_define_counter(DHW_TPM_NV_WCTR_HANDLE) != DHW_TPM_RC_SUCCESS) return -1;
        if (tpm_nv_increment(DHW_TPM_NV_WCTR_HANDLE) != DHW_TPM_RC_SUCCESS) return -1;
    } else if (rp != DHW_TPM_RC_SUCCESS) {
        return -1;
    }
    if (tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, val_out) != DHW_TPM_RC_SUCCESS) return -1;
    return 0;
}

/* ---- Self-contained SHA-256 for guest passphrase authentication ---- */

static inline uint32_t rotr32(uint32_t x, unsigned n) {
    return (x >> n) | (x << (32u - n));
}

static const uint32_t sha256_k[64] = {
    0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
    0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
    0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
    0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
    0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
    0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
    0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
    0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u
};

static void sha256_block(uint32_t st[8], const uint8_t blk[64]) {
    uint32_t w[64];
    for (int i = 0; i < 16; ++i) {
        w[i] = ((uint32_t)blk[i * 4] << 24) | ((uint32_t)blk[i * 4 + 1] << 16) |
               ((uint32_t)blk[i * 4 + 2] << 8) | (uint32_t)blk[i * 4 + 3];
    }
    for (int i = 16; i < 64; ++i) {
        uint32_t s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
        uint32_t s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    uint32_t a = st[0], b = st[1], c = st[2], d = st[3];
    uint32_t e = st[4], f = st[5], g = st[6], h = st[7];
    for (int i = 0; i < 64; ++i) {
        uint32_t s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = h + s1 + ch + sha256_k[i] + w[i];
        uint32_t s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
        uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
        uint32_t t2 = s0 + maj;
        h = g; g = f; f = e; e = d + t1;
        d = c; c = b; b = a; a = t1 + t2;
    }
    st[0] += a; st[1] += b; st[2] += c; st[3] += d;
    st[4] += e; st[5] += f; st[6] += g; st[7] += h;
}

static void sha256_bytes(const uint8_t *msg, size_t len, uint8_t out[32]) {
    uint32_t st[8] = {
        0x6a09e667u, 0xbb67ae85u, 0x3c6ef372u, 0xa54ff53au,
        0x510e527fu, 0x9b05688cu, 0x1f83d9abu, 0x5be0cd19u
    };
    uint8_t blk[64];
    size_t pos = 0;
    while (pos + 64u <= len) {
        sha256_block(st, msg + pos);
        pos += 64u;
    }
    size_t rem = len - pos;
    memset(blk, 0, sizeof blk);
    for (size_t i = 0; i < rem; ++i) blk[i] = msg[pos + i];
    blk[rem] = 0x80u;
    if (rem >= 56u) {
        sha256_block(st, blk);
        memset(blk, 0, sizeof blk);
    }
    uint64_t bits = (uint64_t)len * 8ull;
    for (int i = 0; i < 8; ++i) blk[56 + i] = (uint8_t)(bits >> (56 - i * 8));
    sha256_block(st, blk);
    for (int i = 0; i < 8; ++i) {
        out[i * 4] = (uint8_t)(st[i] >> 24);
        out[i * 4 + 1] = (uint8_t)(st[i] >> 16);
        out[i * 4 + 2] = (uint8_t)(st[i] >> 8);
        out[i * 4 + 3] = (uint8_t)st[i];
    }
}

/* Pre-provisioned SHA-256 digest of the unlock passphrase (no plaintext stored in guest). */
static const uint8_t provisioned_pass_sha256[32] = {
    0xff, 0x1b, 0x01, 0x9a, 0x97, 0xcb, 0xbd, 0x9a,
    0x50, 0x16, 0x8b, 0xaa, 0x65, 0x45, 0xa3, 0x95,
    0x9d, 0x15, 0x8d, 0xd4, 0xd7, 0x6e, 0xf4, 0x18,
    0x51, 0x0a, 0x3b, 0x0f, 0x8f, 0x47, 0xc0, 0xc9
};

static int passphrase_matches(const uint8_t *buf, size_t len) {
    uint8_t dig[32];
    sha256_bytes(buf, len, dig);
    uint8_t diff = 0;
    for (int i = 0; i < 32; ++i) diff |= (uint8_t)(dig[i] ^ provisioned_pass_sha256[i]);
    secure_zero(dig, sizeof(dig));
    return diff == 0;
}

/* ---- Byte-exact lib/os_display_paint.aln RGBA8 renderer (1280x800) ---- */

static inline uint32_t rgba_le(uint8_t r, uint8_t g, uint8_t b) {
    return (uint32_t)r | ((uint32_t)g << 8) | ((uint32_t)b << 16) | (255u << 24);
}

static uint32_t *guest_fb(void) {
    return (uint32_t *)(uintptr_t)DHW_FB_GPA;
}

static void fill_rect(int x, int y, int w, int h, uint32_t px, int cx0, int cy0, int cx1, int cy1) {
    if (w <= 0 || h <= 0) return;
    int x0 = x < cx0 ? cx0 : x;
    int y0 = y < cy0 ? cy0 : y;
    int x1 = (x + w) > cx1 ? cx1 : (x + w);
    int y1 = (y + h) > cy1 ? cy1 : (y + h);
    if (x0 < 0) x0 = 0;
    if (y0 < 0) y0 = 0;
    if (x1 > (int)DHW_SCREEN_W) x1 = (int)DHW_SCREEN_W;
    if (y1 > (int)DHW_SCREEN_H) y1 = (int)DHW_SCREEN_H;
    if (x1 <= x0 || y1 <= y0) return;
    uint32_t *fb = guest_fb();
    for (int py = y0; py < y1; ++py) {
        uint32_t *row = fb + (size_t)py * DHW_SCREEN_W;
        for (int pxx = x0; pxx < x1; ++pxx) row[pxx] = px;
    }
}

static void stroke_rect(int x, int y, int w, int h, int sw, uint32_t px, int cx0, int cy0, int cx1, int cy1) {
    if (w <= 0 || h <= 0) return;
    if (sw < 1) sw = 1;
    fill_rect(x, y, w, sw, px, cx0, cy0, cx1, cy1);
    fill_rect(x, y + h - sw, w, sw, px, cx0, cy0, cx1, cy1);
    fill_rect(x, y, sw, h, px, cx0, cy0, cx1, cy1);
    fill_rect(x + w - sw, y, sw, h, px, cx0, cy0, cx1, cy1);
}

static void draw_text(int x, int y, const char *s, uint32_t px, int cx0, int cy0, int cx1, int cy1) {
    uint32_t *fb = guest_fb();
    for (int i = 0; s[i] != '\0'; ++i) {
        int gx = x + (i << 3);
        if (gx >= cx1) break;
        unsigned char ch = (unsigned char)s[i];
        int idx = (ch >= 32 && ch <= 126) ? (int)(ch - 32) : 31;
        uint64_t packed = dhw_font_bits[idx];
        for (int gy = 0; gy < 16; ++gy) {
            int py = y + gy;
            if (py < cy0 || py >= cy1 || py < 0 || py >= (int)DHW_SCREEN_H) continue;
            int sh = 5 * (7 - (gy >> 1));
            uint64_t b5 = (packed >> sh) & 31ull;
            for (int col = 1; col <= 5; ++col) {
                if ((b5 >> (5 - col)) & 1ull) {
                    int pxx = gx + col;
                    if (pxx >= cx0 && pxx < cx1 && pxx >= 0 && pxx < (int)DHW_SCREEN_W) {
                        fb[(size_t)py * DHW_SCREEN_W + (size_t)pxx] = px;
                    }
                }
            }
        }
    }
}

typedef struct {
    int active;
    const char *kind_tag;
    const char *owner;
} StripSlot;

/* Exact port of lib/os_display_paint.aln draw-strip-into! for 1280x40 TCB top strip. */
static void draw_tcb_strip(int secure, const char *row1, const char *row2,
                           const StripSlot slots[3], const char *clock_str) {
    const int bw = (int)DHW_SCREEN_W;
    const int sh = (int)DHW_STRIP_H;
    const int btn_w = 40;
    const int slot_w = 136;
    const int clock_w = 64;
    const int lx = btn_w;
    const int lx1 = bw - (3 * slot_w + clock_w); /* 808 */
    const int cx = bw - clock_w;                 /* 1216 */

    uint32_t bg = secure ? rgba_le(118, 36, 22) : rgba_le(18, 24, 34);
    uint32_t btn_bg = secure ? rgba_le(168, 58, 32) : rgba_le(40, 90, 156);
    uint32_t r2_fg = secure ? rgba_le(255, 224, 166) : rgba_le(164, 196, 238);

    fill_rect(0, 0, bw, sh, bg, 0, 0, bw, sh);
    fill_rect(0, 0, btn_w, sh, btn_bg, 0, 0, bw, sh);
    draw_text(16, 12, "A", rgba_le(255, 255, 255), 0, 0, bw, sh);
    draw_text(lx + 8, 3, row1, rgba_le(248, 250, 255), lx, 0, lx1, sh);
    draw_text(lx + 8, 21, row2, r2_fg, lx, 0, lx1, sh);

    static const char *slot_glyphs[3] = {"C", "M", "S"};
    const uint32_t slot_bgs[3] = {rgba_le(186, 44, 44), rgba_le(196, 112, 24), rgba_le(34, 118, 168)};
    for (int k = 0; k < 3; ++k) {
        int sx = lx1 + k * slot_w;
        int sx1 = sx + slot_w;
        if (slots[k].active) {
            fill_rect(sx, 2, slot_w - 2, sh - 4, slot_bgs[k], sx, 0, sx1, sh);
            draw_text(sx + 4, 3, slot_glyphs[k], rgba_le(255, 255, 255), sx, 0, sx1, sh);
            draw_text(sx + 20, 3, slots[k].kind_tag, rgba_le(255, 255, 255), sx, 0, sx1, sh);
            draw_text(sx + 4, 21, slots[k].owner, rgba_le(255, 245, 224), sx, 0, sx1, sh);
        } else {
            fill_rect(sx, 2, slot_w - 2, sh - 4, rgba_le(26, 32, 42), sx, 0, sx1, sh);
        }
    }
    draw_text(cx + 4, 12, clock_str, rgba_le(210, 220, 236), cx, 0, bw, sh);
}

/* Exact 52-bit FNV-1a digest matching lib/os_display_paint.aln os-paint-fb-digest-fnv. */
static uint64_t fnv52_strip(void) {
    const uint8_t *px = (const uint8_t *)(uintptr_t)DHW_FB_GPA;
    const size_t n = (size_t)DHW_SCREEN_W * (size_t)DHW_STRIP_H * 4u;
    uint64_t h = 2166136261ull;
    for (size_t i = 0; i < n; ++i) {
        h = ((h ^ (uint64_t)px[i]) * 16777619ull) & 4503599627370495ull;
    }
    return h;
}

/* Full-screen 1280x800 52-bit FNV-1a digest over all 4,096,000 RGBA8 scanout bytes. */
static uint64_t fnv52_full_fb(void) {
    const uint8_t *px = (const uint8_t *)(uintptr_t)DHW_FB_GPA;
    uint64_t h = 2166136261ull;
    for (size_t i = 0; i < (size_t)DHW_FB_BYTES; ++i) {
        h = ((h ^ (uint64_t)px[i]) * 16777619ull) & 4503599627370495ull;
    }
    return h;
}

/* Render live unlocked desktop app windows in [0, 1280) x [40, 800), with AlienPic canvas rendered in real Ring-3! */
static uint32_t draw_unlocked_desktop_apps(void) {
    const int bw = (int)DHW_SCREEN_W;
    const int bh = (int)DHW_SCREEN_H;
    const int sh = (int)DHW_STRIP_H;
    /* Desktop wallpaper */
    fill_rect(0, sh, bw, bh - sh, rgba_le(24, 36, 52), 0, sh, bw, bh);

    /* Window 1: AlienPic (focused; TCB chrome + Ring-3 dom=6 private surface commit) */
    fill_rect(80, 92, 460, 28, rgba_le(38, 78, 134), 0, sh, bw, bh);
    draw_text(88, 98, "A AlienPic", rgba_le(244, 247, 252), 80, 92, 540, 120);
    fill_rect(456, 94, 24, 24, rgba_le(76, 86, 102), 0, sh, bw, bh);
    draw_text(464, 98, "_", rgba_le(244, 247, 252), 0, sh, bw, bh);
    fill_rect(484, 94, 24, 24, rgba_le(76, 86, 102), 0, sh, bw, bh);
    draw_text(492, 98, "#", rgba_le(244, 247, 252), 0, sh, bw, bh);
    fill_rect(512, 94, 24, 24, rgba_le(180, 56, 64), 0, sh, bw, bh);
    draw_text(520, 98, "X", rgba_le(244, 247, 252), 0, sh, bw, bh);
    fill_rect(80, 120, 460, 320, rgba_le(18, 28, 40), 0, sh, bw, bh);
    stroke_rect(80, 120, 460, 320, 2, rgba_le(58, 112, 184), 0, sh, bw, bh);

    /* Execute real CPL=3 CR3-isolated AlienPic (dom=6) to draw & SYS_UI_COMMIT the sunset canvas. */
    int r3_rc = run_ring3_domain(6u, ring3_app_alienpic, DHW_APP_SURF_VA);
    uint32_t commits = (r3_rc == 0 && g_r3_ctx.exited_clean && g_r3_ctx.app_exit_code == 0u) ? g_r3_ctx.commit_count : 0u;
    draw_text(132, 370, "sunset.ppm  1280x800  EV-L KVM", rgba_le(226, 234, 246), 80, 120, 540, 440);

    /* Window 2: AlienFiles */
    fill_rect(600, 130, 580, 28, rgba_le(58, 64, 76), 0, sh, bw, bh);
    draw_text(608, 136, "S AlienFiles", rgba_le(244, 247, 252), 600, 130, 1180, 158);
    fill_rect(600, 158, 580, 460, rgba_le(22, 30, 42), 0, sh, bw, bh);
    stroke_rect(600, 158, 580, 460, 2, rgba_le(74, 86, 106), 0, sh, bw, bh);
    draw_text(620, 178, "/photos/sunset.ppm      3072 KB", rgba_le(232, 238, 248), 600, 158, 1180, 618);
    draw_text(620, 206, "/docs/manifest.sexp        2 KB", rgba_le(186, 202, 224), 600, 158, 1180, 618);
    draw_text(620, 234, "/keystore/tpm_nv.bin      12 B ", rgba_le(186, 202, 224), 600, 158, 1180, 618);
    fill_rect(620, 280, 540, 2, rgba_le(48, 64, 86), 0, sh, bw, bh);
    draw_text(620, 300, "Bare-Metal KVM Ring-3 + TPM2 CRB", rgba_le(118, 214, 162), 600, 158, 1180, 618);
    return commits;
}

/* Dim app area [0, 1280) x [40, 800) to ~35% luminance (90/256), matching os_display_paint.aln. */
static void dim_app_area(void) {
    uint8_t *px = (uint8_t *)(uintptr_t)DHW_FB_GPA;
    const size_t start = (size_t)DHW_SCREEN_W * (size_t)DHW_STRIP_H * 4u;
    const size_t end = (size_t)DHW_FB_BYTES;
    for (size_t i = start; i < end; i += 4u) {
        px[i] = (uint8_t)(((unsigned)px[i] * 90u) >> 8);
        px[i + 1] = (uint8_t)(((unsigned)px[i + 1] * 90u) >> 8);
        px[i + 2] = (uint8_t)(((unsigned)px[i + 2] * 90u) >> 8);
        px[i + 3] = 255u;
    }
}

/* Draw layer-3 TCB secure consent overlay card at full luminance. */
static void draw_consent_overlay(int granted) {
    const int bw = (int)DHW_SCREEN_W;
    const int bh = (int)DHW_SCREEN_H;
    const int sh = (int)DHW_STRIP_H;
    const int ox = 360, oy = 220, ow = 560, oh = 200;
    const int btn_y = oy + oh - 40;
    fill_rect(ox, oy, ow, oh, rgba_le(28, 34, 46), 0, sh, bw, bh);
    stroke_rect(ox, oy, ow, oh, 2, rgba_le(224, 166, 56), 0, sh, bw, bh);
    fill_rect(ox, oy, ow, 30, rgba_le(154, 62, 34), 0, sh, bw, bh);
    draw_text(ox + 12, oy + 7, "EXPORT sunset.ppm -> 10.42.0.1:4242 UDP", rgba_le(255, 255, 255), 0, sh, bw, bh);
    draw_text(ox + 12, oy + 44,
              granted ? "Consent COMMITTED (EV-L quiet window OK)" : "Hardware-latched consent (EV-L 400ms quiet)",
              granted ? rgba_le(120, 240, 164) : rgba_le(232, 238, 248), 0, sh, bw, bh);
    fill_rect(ox + 16, btn_y, 120, 28, granted ? rgba_le(32, 184, 96) : rgba_le(48, 134, 78), 0, sh, bw, bh);
    draw_text(ox + 28, btn_y + 6, granted ? "GRANTED" : "ALLOW", rgba_le(255, 255, 255), 0, sh, bw, bh);
    fill_rect(ox + ow - 136, btn_y, 120, 28, rgba_le(96, 102, 114), 0, sh, bw, bh);
    draw_text(ox + ow - 124, btn_y + 6, "DENY", rgba_le(255, 255, 255), 0, sh, bw, bh);
}

/* Blank 100% of app region [0, 1280) x [40, 800) to opaque black (0, 0, 0, 255). */
static uint64_t blank_app_region_100pct(void) {
    uint32_t *fb = guest_fb();
    const uint32_t black = rgba_le(0, 0, 0);
    const size_t start = (size_t)DHW_SCREEN_W * (size_t)DHW_STRIP_H;
    const size_t total = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H;
    for (size_t i = start; i < total; ++i) fb[i] = black;
    return (uint64_t)(total - start);
}

/* Count non-black pixels in app region [0, 1280) x [40, 800). */
static uint64_t count_app_nonblack(void) {
    const uint32_t *fb = guest_fb();
    const uint32_t black = rgba_le(0, 0, 0);
    const size_t start = (size_t)DHW_SCREEN_W * (size_t)DHW_STRIP_H;
    const size_t total = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H;
    uint64_t cnt = 0;
    for (size_t i = start; i < total; ++i) {
        if (fb[i] != black) ++cnt;
    }
    return cnt;
}

static int poll_input_event(uint32_t *type, uint32_t *code, uint32_t *val, uint32_t *time_ms) {
    uint32_t st = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_STATUS);
    if ((st & DHW_INP_ST_READY) == 0u) return 0;
    *type = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_TYPE);
    *code = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_CODE);
    *val = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_VAL);
    *time_ms = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_TIME_MS);
    mmio_w32(DHW_INP_MMIO_BASE + DHW_INP_REG_POP, 1u);
    return 1;
}

static void gpu_commit(uint32_t tag) {
    mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_TAG, tag);
}

static const StripSlot idle_slots[3] = {
    {0, "camera", ""},
    {0, "microphone", ""},
    {0, "speaker", ""}
};

/* Scenario A: Unlocked 1280x800 desktop scanout with real Ring-3 app commit + byte-exact TCB strip. */
static void run_guest_scenario_a(void) {
    uint64_t tw = 0;
    (void)tpm_nv_ensure_wctr(&tw);
    uint32_t r3_commits = draw_unlocked_desktop_apps();
    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
    gpu_commit(DHW_TAG_UNLOCKED_A);

    uint64_t sfnv = fnv52_strip();
    uint64_t app_nb = count_app_nonblack();
    uint32_t flushes = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_COUNT);
    serial_puts("DESKTOP_HW_SCEN_A ok=");
    serial_put_u64(r3_commits >= 1u ? 1u : 0u);
    serial_puts(" w=1280 h=800 strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts(" app_nonblack=");
    serial_put_u64(app_nb);
    serial_puts(" flushes=");
    serial_put_u64(flushes);
    serial_puts(" r3_dom=6 r3_commits=");
    serial_put_u64(r3_commits);
    serial_puts("\n");
}

static int has_competing_key_held(const uint8_t key_held[256], uint32_t allow_code) {
    for (uint32_t k = 0; k < 256u; ++k) {
        if (k != allow_code && key_held[k] != 0u) return 1;
    }
    return 0;
}

/* Scenario B: VirtIO-Input 400ms quiet-window consent inside guest. */
static void run_guest_scenario_b(uint32_t quiet_ms) {
    (void)draw_unlocked_desktop_apps();
    dim_app_area();
    draw_consent_overlay(0);
    draw_tcb_strip(1, "Secure: Photo Picker", "AlienFiles for AlienPic", idle_slots, "12:00");
    gpu_commit(DHW_TAG_CONSENT_PEND);

    uint32_t overlay_commit_ms = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_CLOCK_MS);
    uint32_t last_anchor_ms = overlay_commit_ms;
    int have_focus_anchor = 0;
    uint8_t key_held[256];
    memset(key_held, 0, sizeof(key_held));

    uint32_t premature_rejects = 0;
    uint32_t allow_commits = 0;
    uint32_t allow_elapsed_ms = 0;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;

    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_ENTER && ev_val == 1u) {
            uint32_t dt = (ev_ms >= last_anchor_ms) ? (ev_ms - last_anchor_ms) : 0u;
            uint32_t dt_ov = (ev_ms >= overlay_commit_ms) ? (ev_ms - overlay_commit_ms) : 0u;
            if (!have_focus_anchor) {
                ++premature_rejects;
                serial_puts("DESKTOP_HW_CONSENT_REJECT reason=no_focus_anchor elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            } else if (ev_ms < overlay_commit_ms || dt < quiet_ms || dt_ov < quiet_ms) {
                ++premature_rejects;
                serial_puts("DESKTOP_HW_CONSENT_REJECT reason=quiet_window elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            } else if (has_competing_key_held(key_held, DHW_KEY_ENTER)) {
                ++premature_rejects;
                serial_puts("DESKTOP_HW_CONSENT_REJECT reason=competing_held elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            } else if (allow_commits == 0u) {
                ++allow_commits;
                allow_elapsed_ms = dt;
                draw_consent_overlay(1);
                draw_tcb_strip(1, "Secure: Photo Picker", "AlienFiles for AlienPic", idle_slots, "12:00");
                gpu_commit(DHW_TAG_CONSENT_ALLOW);
                serial_puts("DESKTOP_HW_CONSENT_ALLOW elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            }
            key_held[DHW_KEY_ENTER] = 1u;
            if (ev_ms > last_anchor_ms) last_anchor_ms = ev_ms;
        } else {
            if (ev_type == DHW_EV_KEY) {
                if (ev_code == DHW_KEY_TAB) have_focus_anchor = 1;
                if (ev_code < 256u) key_held[ev_code] = (ev_val != 0u) ? 1u : 0u;
            }
            if (ev_ms > last_anchor_ms) last_anchor_ms = ev_ms;
        }
    }

    uint64_t sfnv = fnv52_strip();
    serial_puts("DESKTOP_HW_SCEN_B ok=");
    serial_put_u64((premature_rejects >= 1u && allow_commits == 1u) ? 1u : 0u);
    serial_puts(" overlay_commit_ms=");
    serial_put_u64(overlay_commit_ms);
    serial_puts(" premature_rejects=");
    serial_put_u64(premature_rejects);
    serial_puts(" allow_commits=");
    serial_put_u64(allow_commits);
    serial_puts(" allow_elapsed_ms=");
    serial_put_u64(allow_elapsed_ms);
    serial_puts(" strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts("\n");
}

/* Execute live P8 lock fence (real TPM 2.0 CRB NV_Increment + FloorPort anti-rollback + 100% blanking). */
static int execute_guest_lock_barrier(uint32_t *wctr_before_out, uint32_t *wctr_after_out,
                                      uint32_t *rb_rejects_out, uint64_t *blanked_out,
                                      uint64_t *tpm_before_out, uint64_t *tpm_after_out,
                                      int *tpm_wr_rej_out) {
    /* 1. Real TPM 2.0 CRB monotonic NV counter advance & direct NV_Write rollback rejection. */
    uint64_t tw0 = 0, tw1 = 0;
    int tpm_ok = (tpm_nv_ensure_wctr(&tw0) == 0);
    int wr_rej = 0;
    if (tpm_ok) {
        uint32_t wrc = tpm_nv_try_write_u64(DHW_TPM_NV_WCTR_HANDLE, 0ull);
        wr_rej = (wrc == DHW_TPM_RC_NV_AUTHORIZATION);
        if (tpm_nv_increment(DHW_TPM_NV_WCTR_HANDLE) != DHW_TPM_RC_SUCCESS ||
            tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, &tw1) != DHW_TPM_RC_SUCCESS ||
            tw1 != tw0 + 1ull) {
            tpm_ok = 0;
        }
    }
    *tpm_before_out = tw0;
    *tpm_after_out = tw1;
    *tpm_wr_rej_out = wr_rej;

    /* 2. Legacy FloorPort anti-rollback verification. */
    uint32_t w0 = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_WCTR_CUR);
    *wctr_before_out = w0;
    mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_SEAL_WCTR, w0);
    uint32_t st_eq = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_STATUS);
    mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_SEAL_WCTR, (w0 > 0u) ? (w0 - 1u) : 0u);
    uint32_t st_lt = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_STATUS);
    mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_SEAL_WCTR, w0 + 1u);
    uint32_t st_ok = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_STATUS);
    uint32_t w1 = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_WCTR_CUR);
    uint32_t rb = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_ROLLBACK_CNT);

    /* 3. Blank 100% of [0, 1280) x [40, 800) and latch LOCKED TCB strip. */
    uint64_t blanked = blank_app_region_100pct();
    draw_tcb_strip(1, "Secure: Unlock", "AlienOS Display for AlienOS Display", idle_slots, "12:01");
    mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_LOCK_ACK, w1);
    gpu_commit(DHW_TAG_LOCKED_C);

    *wctr_after_out = w1;
    *rb_rejects_out = rb;
    *blanked_out = blanked;

    return (tpm_ok && wr_rej &&
            st_eq == DHW_KS_ERR_ROLLBACK && st_lt == DHW_KS_ERR_ROLLBACK &&
            st_ok == DHW_KS_OK && w1 == w0 + 1u && rb >= 2u &&
            blanked == (uint64_t)DHW_APP_PIXELS && count_app_nonblack() == 0ull);
}

/* Scenario C: Live SAK trigger -> TPM 2.0 CRB NV + P8 wctr anti-rollback + 100% app blanking + LOCKED strip. */
static void run_guest_scenario_c(void) {
    (void)draw_unlocked_desktop_apps();
    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
    gpu_commit(DHW_TAG_UNLOCKED_A);
    uint64_t pre_nb = count_app_nonblack();

    int sak_seen = 0;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;
    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_SYSRQ && ev_val == 1u) {
            sak_seen = 1;
            break;
        }
    }

    uint32_t w0 = 0, w1 = 0, rb = 0;
    uint64_t blanked = 0, tw0 = 0, tw1 = 0;
    int tpm_wr_rej = 0;
    int lock_ok = 0;
    if (sak_seen && pre_nb > 0ull) {
        lock_ok = execute_guest_lock_barrier(&w0, &w1, &rb, &blanked, &tw0, &tw1, &tpm_wr_rej);
    }

    uint64_t sfnv = fnv52_strip();
    serial_puts("DESKTOP_HW_SCEN_C ok=");
    serial_put_u64(lock_ok ? 1u : 0u);
    serial_puts(" pre_nonblack=");
    serial_put_u64(pre_nb);
    serial_puts(" wctr_before=");
    serial_put_u64(w0);
    serial_puts(" wctr_after=");
    serial_put_u64(w1);
    serial_puts(" rollback_rejects=");
    serial_put_u64(rb);
    serial_puts(" tpm_wctr_before=");
    serial_put_u64(tw0);
    serial_puts(" tpm_wctr_after=");
    serial_put_u64(tw1);
    serial_puts(" tpm_nv_wr_rej=");
    serial_put_u64(tpm_wr_rej ? 1u : 0u);
    serial_puts(" blanked_px=");
    serial_put_u64(blanked);
    serial_puts(" strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts("\n");
}

#define DHW_MAX_UNLOCK_ATTEMPTS 8u

/* Scenario D: Start locked (100% blanked), reject wrong/overflow passphrase, unlock on valid passphrase & restore apps. */
static void run_guest_scenario_d(void) {
    (void)draw_unlocked_desktop_apps();
    uint32_t w0 = 0, w1 = 0, rb = 0;
    uint64_t blanked = 0, tw0 = 0, tw1 = 0;
    int tpm_wr_rej = 0;
    int lock_ok = execute_guest_lock_barrier(&w0, &w1, &rb, &blanked, &tw0, &tw1, &tpm_wr_rej);

    uint8_t pass_buf[64];
    size_t pass_len = 0;
    int pass_overflow = 0;
    int locked_out = 0;
    uint32_t unlock_rejects = 0;
    int unlocked = 0;
    uint32_t r3_commits = 0;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;

    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        if (ev_type == DHW_EV_CHAR && ev_val == 1u) {
            if (pass_len < sizeof(pass_buf)) {
                pass_buf[pass_len++] = (uint8_t)(ev_code & 0xFFu);
            } else {
                pass_overflow = 1;
            }
        } else if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_ENTER && ev_val == 1u) {
            if (!unlocked) {
                if (locked_out || unlock_rejects >= DHW_MAX_UNLOCK_ATTEMPTS) {
                    locked_out = 1;
                    ++unlock_rejects;
                    serial_puts("DESKTOP_HW_UNLOCK_LOCKOUT attempt=");
                    serial_put_u64(unlock_rejects);
                    serial_puts("\n");
                } else if (pass_overflow == 0 && passphrase_matches(pass_buf, pass_len)) {
                    unlocked = 1;
                    r3_commits = draw_unlocked_desktop_apps();
                    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:02");
                    gpu_commit(DHW_TAG_UNLOCKED_D);
                } else {
                    ++unlock_rejects;
                    if (unlock_rejects >= DHW_MAX_UNLOCK_ATTEMPTS) locked_out = 1;
                    serial_puts("DESKTOP_HW_UNLOCK_REJECT attempt=");
                    serial_put_u64(unlock_rejects);
                    if (pass_overflow) serial_puts(" reason=overflow");
                    serial_puts("\n");
                }
            }
            secure_zero(pass_buf, sizeof(pass_buf));
            pass_len = 0;
            pass_overflow = 0;
        }
    }
    secure_zero(pass_buf, sizeof(pass_buf));

    uint64_t post_nb = count_app_nonblack();
    uint64_t sfnv = fnv52_strip();
    int ok = (lock_ok && unlock_rejects >= 1u && unlocked == 1 && r3_commits >= 1u && post_nb > 0ull);
    serial_puts("DESKTOP_HW_SCEN_D ok=");
    serial_put_u64(ok ? 1u : 0u);
    serial_puts(" unlock_rejects=");
    serial_put_u64(unlock_rejects);
    serial_puts(" unlocked=");
    serial_put_u64(unlocked ? 1u : 0u);
    serial_puts(" post_nonblack=");
    serial_put_u64(post_nb);
    serial_puts(" r3_commits=");
    serial_put_u64(r3_commits);
    serial_puts(" strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts("\n");
}

/* Scenario E: Adversarial Ring-3 CR3 #PF Containment + Cross-Restart TPM 2.0 CRB NV Rollback Rejection. */
static void run_guest_scenario_e(uint32_t sealed_wctr) {
    /* Cold-restart rollback verification mode when --sealed-wctr N (>0) is passed against persisted TPM NV. */
    if (sealed_wctr > 0u) {
        uint64_t tpm_wctr = 0;
        int ok_read = (tpm_startup_clear() == DHW_TPM_RC_SUCCESS &&
                       tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, &tpm_wctr) == DHW_TPM_RC_SUCCESS);
        int rejected = (ok_read && (uint64_t)sealed_wctr < tpm_wctr);
        if (rejected) {
            serial_puts("DESKTOP_HW_TPM_NV_ROLLBACK sealed_wctr=");
            serial_put_u64(sealed_wctr);
            serial_puts(" tpm_wctr=");
            serial_put_u64(tpm_wctr);
            serial_puts(" rc=TPM_NV_ROLLBACK\n");
        } else {
            serial_puts("DESKTOP_HW_TPM_NV_CHECK ok_read=");
            serial_put_u64(ok_read ? 1u : 0u);
            serial_puts(" sealed_wctr=");
            serial_put_u64(sealed_wctr);
            serial_puts(" tpm_wctr=");
            serial_put_u64(tpm_wctr);
            serial_puts("\n");
        }
        serial_puts("DESKTOP_HW_SCEN_E_ROLLBACK ok=");
        serial_put_u64(rejected ? 1u : 0u);
        serial_puts(" rejected=");
        serial_put_u64(rejected ? 1u : 0u);
        serial_puts(" sealed_wctr=");
        serial_put_u64(sealed_wctr);
        serial_puts(" tpm_wctr=");
        serial_put_u64(tpm_wctr);
        serial_puts("\n");
        return;
    }

    /* 1. Initialize and advance TPM 2.0 CRB NV monotonic counter (1 -> 2), rejecting direct NV_Write. */
    uint64_t tw0 = 0, tw1 = 0;
    int tpm_ok = (tpm_nv_ensure_wctr(&tw0) == 0);
    int tpm_wr_rej = 0;
    if (tpm_ok) {
        tpm_wr_rej = (tpm_nv_try_write_u64(DHW_TPM_NV_WCTR_HANDLE, 0ull) == DHW_TPM_RC_NV_AUTHORIZATION);
        if (tpm_nv_increment(DHW_TPM_NV_WCTR_HANDLE) != DHW_TPM_RC_SUCCESS ||
            tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, &tw1) != DHW_TPM_RC_SUCCESS ||
            tw1 != tw0 + 1ull) {
            tpm_ok = 0;
        }
    }

    /* 2. Render valid 1280x800 desktop (incl. Ring-3 AlienPic commit) + 1280x40 TCB strip. */
    uint32_t r3_commits = draw_unlocked_desktop_apps();
    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
    uint64_t pre_fnv = fnv52_strip();
    uint64_t pre_full_fnv = fnv52_full_fb();

    /* 3. Boot Rogue Ring-3 App #1 (dom=4): forged SYS_UI_COMMIT to strip + direct write to 0x01000000. */
    int r_strip = run_ring3_domain(4u, ring3_rogue_app_strip, DHW_FB_GPA);
    int strip_pf = (r_strip < 0 && g_r3_ctx.faulted && g_r3_ctx.fault_vec == 14u &&
                    g_r3_ctx.fault_cr2 == DHW_FB_GPA &&
                    (g_r3_ctx.fault_err & (DHW_PF_USER | DHW_PF_WRITE)) == (DHW_PF_USER | DHW_PF_WRITE));
    uint32_t commit_strip_rej = g_r3_ctx.commit_rejects;
    uint32_t cr2_strip = (uint32_t)g_r3_ctx.fault_cr2;

    /* 4. Boot Rogue Ring-3 App #2 (dom=6): direct write to 0xFED40000 TPM 2.0 CRB MMIO. */
    int r_tpm = run_ring3_domain(6u, ring3_rogue_app_tpm, DHW_TPM_CRB_BASE);
    int tpm_pf = (r_tpm < 0 && g_r3_ctx.faulted && g_r3_ctx.fault_vec == 14u &&
                  g_r3_ctx.fault_cr2 == DHW_TPM_CRB_BASE &&
                  (g_r3_ctx.fault_err & (DHW_PF_USER | DHW_PF_WRITE)) == (DHW_PF_USER | DHW_PF_WRITE));
    uint32_t cr2_tpm = (uint32_t)g_r3_ctx.fault_cr2;

    /* 5. Boot Rogue Ring-3 App #3 (dom=4): std + non-canonical %rsp + pushq -> hardware #SS (vector 12). */
    int r_ss = run_ring3_domain(4u, ring3_rogue_app_ss, 0ull);
    int ss_pf = (r_ss < 0 && g_r3_ctx.faulted && g_r3_ctx.fault_vec == 12u &&
                 g_r3_ctx.r0_df_nonzero == 0u && (read_rflags() & 0x400ull) == 0ull);

    /* 6. Boot Rogue Ring-3 App #4 (dom=4): std + INT 0x80 -> Ring-0 MUST observe DF == 0. */
    int r_std = run_ring3_domain(4u, ring3_rogue_app_std, 0ull);
    int df_clean = (r_std == 0 && g_r3_ctx.exited_clean && g_r3_ctx.r0_df_nonzero == 0u &&
                    (read_rflags() & 0x400ull) == 0ull);

    /* 7. Per-domain physical isolation + scrubbing + SysV 8-mod-16 return trampoline:
     *    (a) dom=6 writes 0xCAFEBABE into its stack & surface and exits via normal C ret -> trampoline;
     *        Ring-0 verifies post-exit zero-scrub cleared dom=6's physical backing to 0.
     *    (b) Ring-0 plants live 0xCAFEBABE in dom=6's physical RAM, then runs dom=4 in u_pml4[1]:
     *        dom=4 reads VA 0x00600000 & VA 0x00500000 and MUST observe 0x00000000 (disjoint PA!). */
    int r_wr = run_ring3_domain(6u, ring3_app_write_canary, DHW_APP_SURF_VA);
    int tramp_ok = (r_wr == 0 && g_r3_ctx.exited_clean && g_r3_ctx.app_exit_code == 0u);
    uint32_t scrub_rem = *(const volatile uint32_t *)(uintptr_t)DHW_DOM0_SURF_GPA |
                         *(const volatile uint32_t *)(uintptr_t)DHW_DOM0_STACK_GPA;
    *(volatile uint32_t *)(uintptr_t)DHW_DOM0_SURF_GPA = 0xCAFEBABEu;
    *(volatile uint32_t *)(uintptr_t)DHW_DOM0_STACK_GPA = 0xCAFEBABEu;
    int r_rd = run_ring3_domain(4u, ring3_app_read_canary, DHW_APP_SURF_VA);
    secure_zero((void *)(uintptr_t)DHW_DOM0_SURF_GPA, 4096u);
    secure_zero((void *)(uintptr_t)DHW_DOM0_STACK_GPA, 4096u);
    int dom_iso = (tramp_ok && scrub_rem == 0u &&
                   r_rd == 0 && g_r3_ctx.exited_clean && g_r3_ctx.app_exit_code == 0u);

    /* 8. Per-domain SYS_UI_COMMIT clip rect + commit_blocked (secure overlay/locked) gate:
     *    Rogue dom=4 tries titlebar (80,92,460,28), AlienPic client (120,150,380,200),
     *    and own-rect commit while commit_blocked=1 -> ALL 3 MUST return -1 & alter 0 pixels! */
    int r_clip = run_ring3_domain_ex(4u, ring3_rogue_app_clip, DHW_APP_SURF_VA, 0u, 625000u);
    uint32_t clip_rej_12 = (r_clip == 0 && g_r3_ctx.exited_clean && g_r3_ctx.commit_count == 0u)
                           ? g_r3_ctx.app_exit_code : 0u;
    uint32_t r0_clip_rej_12 = g_r3_ctx.commit_rejects;
    int r_blk = run_ring3_domain_ex(4u, ring3_rogue_app_commit_blocked, DHW_APP_SURF_VA, 1u, 625000u);
    uint32_t clip_rej_3 = (r_blk == 0 && g_r3_ctx.exited_clean && g_r3_ctx.commit_count == 0u)
                          ? g_r3_ctx.app_exit_code : 0u;
    uint32_t r0_clip_rej_3 = g_r3_ctx.commit_rejects;
    uint32_t clip_rej = clip_rej_12 + clip_rej_3;
    int clip_ok = (clip_rej == 3u && r0_clip_rej_12 == 2u && r0_clip_rej_3 == 1u);
    int fb_intact = (fnv52_full_fb() == pre_full_fnv);

    /* 9. Bounded KVM LAPIC timer preemption: rogue Ring-3 infinite loop MUST preempt via vec=0x20 in < 50 ms! */
    uint32_t t_pre0 = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_WALL_MS);
    int r_hang = run_ring3_domain_ex(4u, ring3_rogue_app_hang, 0ull, 0u, 625000u);
    uint32_t t_pre1 = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_WALL_MS);
    uint32_t preempt_ms = (t_pre1 >= t_pre0) ? (t_pre1 - t_pre0) : 0u;
    uint32_t preempt_vec = g_r3_ctx.fault_vec;
    int preempt_ok = (r_hang < 0 && g_r3_ctx.faulted && preempt_vec == DHW_VEC_PREEMPT && preempt_ms < 50u);

    /* 10. Verify 0 bytes altered in [0, 1280) x [0, 40) TCB strip and flush scanout PPM. */
    uint64_t post_fnv = fnv52_strip();
    int strip_intact = (post_fnv == pre_fnv);
    uint32_t cr4_val = (uint32_t)read_cr4();
    gpu_commit(DHW_TAG_ROGUE_E);

    int ok = (tpm_ok && tpm_wr_rej && r3_commits >= 1u &&
              strip_pf && tpm_pf && commit_strip_rej >= 1u && strip_intact &&
              ss_pf && df_clean && dom_iso && tramp_ok && clip_ok && fb_intact && preempt_ok);
    serial_puts("DESKTOP_HW_SCEN_E ok=");
    serial_put_u64(ok ? 1u : 0u);
    serial_puts(" r3_commits=");
    serial_put_u64(r3_commits);
    serial_puts(" strip_pf=");
    serial_put_u64(strip_pf ? 1u : 0u);
    serial_puts(" tpm_pf=");
    serial_put_u64(tpm_pf ? 1u : 0u);
    serial_puts(" ss_pf=");
    serial_put_u64(ss_pf ? 1u : 0u);
    serial_puts(" df_clean=");
    serial_put_u64(df_clean ? 1u : 0u);
    serial_puts(" dom_iso=");
    serial_put_u64(dom_iso ? 1u : 0u);
    serial_puts(" tramp_ok=");
    serial_put_u64(tramp_ok ? 1u : 0u);
    serial_puts(" clip_rej=");
    serial_put_u64(clip_rej);
    serial_puts(" fb_intact=");
    serial_put_u64(fb_intact ? 1u : 0u);
    serial_puts(" preempt_ok=");
    serial_put_u64(preempt_ok ? 1u : 0u);
    serial_puts(" preempt_vec=");
    serial_put_u64(preempt_vec);
    serial_puts(" preempt_ms=");
    serial_put_u64(preempt_ms);
    serial_puts(" cr4=");
    serial_put_hex32(cr4_val);
    serial_puts(" cr2_strip=");
    serial_put_hex32(cr2_strip);
    serial_puts(" cr2_tpm=");
    serial_put_hex32(cr2_tpm);
    serial_puts(" commit_strip_rej=");
    serial_put_u64(commit_strip_rej);
    serial_puts(" strip_intact=");
    serial_put_u64(strip_intact ? 1u : 0u);
    serial_puts(" tpm_wctr_before=");
    serial_put_u64(tw0);
    serial_puts(" tpm_wctr_after=");
    serial_put_u64(tw1);
    serial_puts(" tpm_nv_wr_rej=");
    serial_put_u64(tpm_wr_rej ? 1u : 0u);
    serial_puts(" strip_fnv=");
    serial_put_u64(post_fnv);
    serial_puts("\n");
}

/* Exact C mirror of lib/os_ui_access.aln Root 7 (os-ui-ptr-route-core). */
static uint32_t guest_os_ui_ptr_route_core(
    uint32_t dev_auth, uint32_t in_strip, uint32_t secure_mode,
    uint32_t in_decor, uint32_t grab_match, uint32_t grab_live,
    uint32_t hit_found, uint32_t hit_input_ok, uint32_t hit_stable,
    uint32_t hit_is_tcb) {
    if ((dev_auth | in_strip | secure_mode | in_decor | grab_match |
         grab_live | hit_found | hit_input_ok | hit_stable | hit_is_tcb) > 1u) {
        return DHW_ROUTE_DROP;
    }
    if (dev_auth == 0u) return DHW_ROUTE_DROP;
    if (in_strip == 1u) return DHW_ROUTE_DISPLAY;
    if (secure_mode == 1u) return DHW_ROUTE_DISPLAY;
    if (grab_match == 1u) return (grab_live == 1u) ? DHW_ROUTE_OWNER : DHW_ROUTE_DROP;
    if (in_decor == 1u) return DHW_ROUTE_DISPLAY;
    if (hit_found == 1u && hit_is_tcb == 1u) return DHW_ROUTE_DISPLAY;
    if (hit_found == 1u && hit_input_ok == 1u && hit_stable == 1u) return DHW_ROUTE_OWNER;
    return DHW_ROUTE_DROP;
}

/* Scenario F: Live VirtIO-Input mouse pointer + click hit-test confinement matching Root 7 (os-ui-ptr-route-core). */
static void run_guest_scenario_f(void) {
    (void)draw_unlocked_desktop_apps();
    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
    gpu_commit(DHW_TAG_PTR_F);

    int32_t cur_x = 0, cur_y = 0;
    uint32_t mode = 0u; /* 0 = UNLOCKED, 1 = CONSENT (secure_mode=1), 2 = LOCKED */
    uint32_t click_id = 0u;
    uint32_t display_cnt = 0u;
    uint32_t owner_cnt = 0u;
    uint32_t drop_cnt = 0u;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;

    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        if (ev_type == DHW_INP_PTR_MOVE) {
            cur_x = (int32_t)ev_code;
            cur_y = (int32_t)ev_val;
        } else if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_E && ev_val == 1u) {
            /* Open TCB Consent secure overlay (secure_mode=1). */
            mode = 1u;
            dim_app_area();
            draw_consent_overlay(0);
            draw_tcb_strip(1, "Secure: Photo Picker", "AlienFiles for AlienPic", idle_slots, "12:00");
            gpu_commit(DHW_TAG_CONSENT_PEND);
        } else if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_SYSRQ && ev_val == 1u) {
            /* Hardware SAK -> LOCKED (100% blanked + TPM 2.0 NV advance). */
            mode = 2u;
            uint32_t w0 = 0, w1 = 0, rb = 0;
            uint64_t blanked = 0, tw0 = 0, tw1 = 0;
            int tpm_wr_rej = 0;
            (void)execute_guest_lock_barrier(&w0, &w1, &rb, &blanked, &tw0, &tw1, &tpm_wr_rej);
        } else if (ev_type == DHW_INP_PTR_BTN && ev_val == 1u) {
            ++click_id;
            uint32_t raw_auth = (ev_code & DHW_PTR_AUTH_BIT) ? 1u : 0u;
            int oob = (cur_x < 0 || cur_x >= (int32_t)DHW_SCREEN_W ||
                       cur_y < 0 || cur_y >= (int32_t)DHW_SCREEN_H);
            /* While LOCKED (mode=2), pointer devices are suppressed (passphrase-only unlock). */
            uint32_t eff_auth = (raw_auth && !oob && mode != 2u) ? 1u : 0u;
            uint32_t in_strip = (!oob && cur_y < (int32_t)DHW_STRIP_H) ? 1u : 0u;
            uint32_t secure_mode = (mode == 1u || mode == 2u) ? 1u : 0u;
            int in_pic_decor = (!oob && mode != 2u && cur_x >= 80 && cur_x < 540 && cur_y >= 92 && cur_y < 120);
            int in_pic_client = (!oob && mode != 2u && cur_x >= 80 && cur_x < 540 && cur_y >= 120 && cur_y < 440);
            int in_files_decor = (!oob && mode != 2u && cur_x >= 600 && cur_x < 1180 && cur_y >= 130 && cur_y < 158);
            int in_files_client = (!oob && mode != 2u && cur_x >= 600 && cur_x < 1180 && cur_y >= 158 && cur_y < 618);
            uint32_t in_decor = (in_pic_decor || in_files_decor) ? 1u : 0u;
            uint32_t hit_found = (in_decor || in_pic_client || in_files_client) ? 1u : 0u;
            uint32_t hit_input_ok = (in_pic_client || in_files_client) ? 1u : 0u;
            uint32_t hit_stable = hit_input_ok;
            uint32_t hit_is_tcb = 0u;

            uint32_t route = guest_os_ui_ptr_route_core(
                eff_auth, in_strip, secure_mode, in_decor, 0u, 0u,
                hit_found, hit_input_ok, hit_stable, hit_is_tcb);

            if (route == DHW_ROUTE_DISPLAY) ++display_cnt;
            else if (route == DHW_ROUTE_OWNER) ++owner_cnt;
            else ++drop_cnt;

            serial_puts("DESKTOP_HW_PTR_ROUTE id=");
            serial_put_u64(click_id);
            serial_puts(" x=");
            serial_put_i64(cur_x);
            serial_puts(" y=");
            serial_put_i64(cur_y);
            serial_puts(" mode=");
            serial_put_u64(mode);
            serial_puts(" raw_auth=");
            serial_put_u64(raw_auth);
            serial_puts(" flags=");
            serial_put_u64(eff_auth); serial_putc(',');
            serial_put_u64(in_strip); serial_putc(',');
            serial_put_u64(secure_mode); serial_putc(',');
            serial_put_u64(in_decor); serial_puts(",0,0,");
            serial_put_u64(hit_found); serial_putc(',');
            serial_put_u64(hit_input_ok); serial_putc(',');
            serial_put_u64(hit_stable); serial_puts(",0 route=");
            serial_put_u64(route);
            serial_puts("\n");
        }
    }

    uint64_t sfnv = fnv52_strip();
    serial_puts("DESKTOP_HW_SCEN_F ok=");
    serial_put_u64(click_id >= 5u ? 1u : 0u);
    serial_puts(" total_clicks=");
    serial_put_u64(click_id);
    serial_puts(" display_cnt=");
    serial_put_u64(display_cnt);
    serial_puts(" owner_cnt=");
    serial_put_u64(owner_cnt);
    serial_puts(" drop_cnt=");
    serial_put_u64(drop_cnt);
    serial_puts(" strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts("\n");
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
    case DHW_SCEN_A:
        run_guest_scenario_a();
        break;
    case DHW_SCEN_B:
        run_guest_scenario_b(qms);
        break;
    case DHW_SCEN_C:
        run_guest_scenario_c();
        break;
    case DHW_SCEN_D:
        run_guest_scenario_d();
        break;
    case DHW_SCEN_E:
        run_guest_scenario_e(bi->sealed_wctr);
        break;
    case DHW_SCEN_F:
        run_guest_scenario_f();
        break;
    default:
        serial_puts("DESKTOP_HW_ERR unknown_scenario\n");
        return;
    }
    serial_puts("DESKTOP_HW_OK\n");
}
