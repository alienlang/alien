/* examples/alien_os/desktop_hw/desktop_hw_guest_scens.c -- Razor-thin Ring-0 hardware-effect shell
 * driving the freestanding Typed Alien-S orchestrator (Scenarios A..I, TPM/Blk/P8 live in Alien-S). */
#include "desktop_hw_guest_internal.h"

typedef struct {
    uint64_t pc, sub, sub_pc, a0, a1, a2, a3, ret;
    uint64_t scen, quiet_ms, sealed_wctr, blk_op, iflags, r0, r1, r2;
    uint64_t reg[32];
    uint8_t r3_ctx[192];
    uint64_t aux[32];
    uint64_t sreg[16];
    uint64_t ev[8];
} DhwOrchVm;

_Static_assert(sizeof(DhwOrchVm) == 1024u &&
               offsetof(DhwOrchVm, pc) == 0u && offsetof(DhwOrchVm, sub) == 8u &&
               offsetof(DhwOrchVm, sub_pc) == 16u && offsetof(DhwOrchVm, a0) == 24u &&
               offsetof(DhwOrchVm, ret) == 56u && offsetof(DhwOrchVm, scen) == 64u &&
               offsetof(DhwOrchVm, r0) == 104u && offsetof(DhwOrchVm, reg) == 128u &&
               offsetof(DhwOrchVm, r3_ctx) == 384u && offsetof(DhwOrchVm, aux) == 576u &&
               offsetof(DhwOrchVm, sreg) == 832u && offsetof(DhwOrchVm, ev) == 960u &&
               DHW_FB_GPA == 16777216ull && DHW_APP_SURF_VA == 6291456ull &&
               DHW_GPU_MMIO_BASE == 3489669120ull && DHW_INP_MMIO_BASE == 3489673216ull &&
               DHW_KS_MMIO_BASE == 3489677312ull && DHW_BLK_MMIO_BASE == 3489681408ull &&
               DHW_TPM_CRB_BASE == 4275306496ull,
               "DhwOrchVm layout and MMIO bases must match desktop_hw_guest_orch_leaves.aln");

static DhwOrchVm g_vm __attribute__((aligned(8)));
static uint8_t g_orch_st[2048] __attribute__((aligned(8)));
static uint8_t g_orch_scr[1024] __attribute__((aligned(8)));

static void (*const k_r3_apps[10])(uint64_t) = {
    ring3_app_alienpic, ring3_rogue_app_strip, ring3_rogue_app_tpm, ring3_rogue_app_ss,
    ring3_rogue_app_std, ring3_app_write_canary, ring3_app_read_canary, ring3_rogue_app_clip,
    ring3_rogue_app_commit_blocked, ring3_rogue_app_hang
};

static const char *const k_raw_msgs[5] = {
    "DESKTOP_HW_ERR bad_bootinfo_magic\n",
    "DESKTOP_HW_ERR device_probe_failed\n",
    "DESKTOP_HW_ERR unknown_scenario\n",
    "DESKTOP_HW_ERR strip_verify_failed_pre_flush\n",
    "DESKTOP_HW_OK\n"
};

static uint64_t dispatch_draw_eff(uint64_t kind, uint64_t arg) {
    switch (kind) {
    case 0: draw_tcb_strip_preset((int)arg); return 0;
    case 1: return draw_unlocked_desktop_apps_kind((int)arg);
    case 2: draw_consent_overlay((int)arg); return 0;
    case 3: dim_app_area(); return 0;
    case 4: return blank_app_region_100pct();
    case 5: return (uint64_t)dhw_ring0_verify_live_strip();
    case 6: return (uint64_t)dhw_ring0_test_slice_custody((int)arg);
    case 7: return (uint64_t)dhw_aln_fnv52((const uint8_t *)(uintptr_t)DHW_FB_GPA, (uint64_t)DHW_SCREEN_W * DHW_STRIP_H * 4ull);
    case 8: return (uint64_t)dhw_aln_fnv52((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES);
    case 9: {
        int64_t n = dhw_aln_count_app_nonblack((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES);
        return (n < 0) ? UINT64_MAX : (uint64_t)n;
    }
    default: return 0;
    }
}

static uint64_t dispatch_leaf5_eff(uint64_t kind) {
    const uint8_t *p = (const uint8_t *)g_vm.aux;
    switch (kind) {
    case 0: return (uint64_t)dhw_aln_ptr_route(p, 80u);
    case 1: return (uint64_t)dhw_aln_layer_allowed((int64_t)g_vm.aux[0], (int64_t)g_vm.aux[1], (int64_t)g_vm.aux[2], (int64_t)g_vm.aux[3]);
    case 2: return (uint64_t)dhw_aln_burn_allowed(p, 104u);
    case 3: return (uint64_t)dhw_aln_dag_acquire_ok((int64_t)g_vm.aux[0], (int64_t)g_vm.aux[1], (int64_t)g_vm.aux[2]);
    case 4: return (uint64_t)dhw_aln_commit_check(p, 232u);
    default: return 0;
    }
}

static uint64_t dispatch_blk_eff(uint64_t kind, uint64_t sec, uint64_t off) {
    if (kind == 2u) return (uint64_t)(int64_t)dhw_blk_io(2, 0u, NULL);
    if (kind < 2u && off <= sizeof(g_orch_st) - 512u) return (uint64_t)(int64_t)dhw_blk_io((int)kind, (uint32_t)sec, g_orch_st + off);
    if (kind == 3u) return (uint64_t)dhw_aln_fill_still(g_orch_st + 1024u, 1024u);
    if (kind == 4u) return (uint64_t)dhw_aln_blk_build_man(g_orch_st + 512u, 512u, g_orch_st + 1024u, 1024u, g_orch_scr, 640u);
    if (kind == 5u) return (uint64_t)dhw_aln_blk_verify_man(g_orch_st + 512u, 512u, g_orch_scr + 640u, 48u, g_orch_scr, 640u);
    if (kind == 6u) return (uint64_t)dhw_aln_blk_verify_payload(g_orch_st + 1024u, 1024u, g_orch_st + 568u, 32u, g_orch_scr, 640u);
    return (uint64_t)-1;
}

static uint64_t dispatch_cpu_eff(uint64_t kind) {
    if (kind == 0u) return read_rflags();
    if (kind == 1u) return read_cr4();
    if (kind == 2u) { __asm__ volatile("pause" : : : "memory"); return 0; }
    if (kind == 3u) {
        uint32_t rem = *(const volatile uint32_t *)(uintptr_t)DHW_DOM0_SURF_GPA |
                       *(const volatile uint32_t *)(uintptr_t)DHW_DOM0_STACK_GPA;
        *(volatile uint32_t *)(uintptr_t)DHW_DOM0_SURF_GPA = 0xCAFEBABEu;
        *(volatile uint32_t *)(uintptr_t)DHW_DOM0_STACK_GPA = 0xCAFEBABEu;
        return rem;
    }
    if (kind == 4u) {
        secure_zero((void *)(uintptr_t)DHW_DOM0_SURF_GPA, 4096u);
        secure_zero((void *)(uintptr_t)DHW_DOM0_STACK_GPA, 4096u);
        return 0;
    }
    if (kind == 5u) { for (;;) __asm__ volatile("pause" : : : "memory"); }
    if (kind == 6u) { secure_zero(g_orch_st, 512u); secure_zero(g_orch_scr, 640u); }
    return 0;
}

static int dhw_mmio_addr_ok(uint64_t a) {
    if ((a & 3ull) != 0ull) return 0;
    uint64_t pg = a & ~0xfffull;
    return pg == DHW_GPU_MMIO_BASE || pg == DHW_INP_MMIO_BASE ||
           pg == DHW_KS_MMIO_BASE || pg == DHW_BLK_MMIO_BASE ||
           pg == DHW_TPM_CRB_BASE || pg == DHW_LAPIC_BASE;
}

void dhw_run_guest_orch(void) {
    const DhwBootInfo *bi = (const DhwBootInfo *)(uintptr_t)DHW_BOOTINFO_GPA;
    memset(&g_vm, 0, sizeof g_vm);
    g_vm.r0 = bi->magic;
    g_vm.scen = bi->scenario;
    g_vm.quiet_ms = bi->quiet_window_ms ? bi->quiet_window_ms : 400u;
    g_vm.sealed_wctr = bi->sealed_wctr;
    g_vm.blk_op = bi->blk_op;
    g_vm.iflags = bi->interactive_flags;

    for (;;) {
        int64_t op = dhw_aln_orch_step((uint8_t *)&g_vm, sizeof g_vm, g_orch_st, sizeof g_orch_st,
                                       g_orch_scr, sizeof g_orch_scr);
        if (op == 0) return;
        if (op == 1) { outw(DHW_SHUTDOWN_PORT, DHW_SHUTDOWN_VAL); for (;;) __asm__ volatile("hlt"); }
        if (op == 2) {
            if (!dhw_mmio_addr_ok(g_vm.a0)) return;
            g_vm.ret = mmio_r32(g_vm.a0);
        } else if (op == 3) {
            if (!dhw_mmio_addr_ok(g_vm.a0)) return;
            mmio_w32(g_vm.a0, (uint32_t)g_vm.a1);
        } else if (op == 4) {
            if (g_vm.a0 == 3u && g_vm.a1 < 5u) serial_puts(k_raw_msgs[g_vm.a1]);
            else if (g_vm.a2 <= sizeof(g_vm.aux) / sizeof(g_vm.aux[0]))
                serial_emit_fmt((int)g_vm.a0, (int64_t)g_vm.a1, g_vm.aux, (size_t)g_vm.a2);
            else return;
        } else if (op == 5 && g_vm.a1 < 10u) {
            g_vm.ret = (uint64_t)(int64_t)run_ring3_domain_ex((uint32_t)g_vm.a0, k_r3_apps[g_vm.a1],
                                                              g_vm.a2, (uint32_t)g_vm.a3, 625000u);
            memcpy(g_vm.r3_ctx, &g_r3_ctx, sizeof g_r3_ctx);
        } else if (op == 6) g_vm.ret = dispatch_draw_eff(g_vm.a0, g_vm.a1);
        else if (op == 7) g_vm.ret = dispatch_leaf5_eff(g_vm.a0);
        else if (op == 8) {
            if (g_vm.a2 > sizeof(g_vm.aux) || g_vm.a2 > sizeof(g_orch_scr) - 640u) return;
            g_vm.ret = dhw_tpm_exec((int64_t)g_vm.a0, (uint32_t)g_vm.a1,
                                    (const uint8_t *)g_vm.aux, (size_t)g_vm.a2,
                                    (int)g_vm.a3, g_orch_scr + 640u);
        } else if (op == 9) g_vm.ret = dispatch_blk_eff(g_vm.a0, g_vm.a1, g_vm.a2);
        else if (op == 10) g_vm.ret = dispatch_cpu_eff(g_vm.a0);
        else return;
    }
}
