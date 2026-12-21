/* examples/alien_os/desktop_hw/desktop_hw_guest_scens.c -- Razor-thin Ring-0 hardware-effect shell
 * driving the freestanding Typed Alien-S orchestrator and HAL/ISA leaves (Scenarios A..I). */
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
static uint8_t g_orch_st[2560] __attribute__((aligned(512)));
static uint8_t g_orch_scr[1552] __attribute__((aligned(8)));

static uint64_t dispatch_leaf5_eff(uint64_t kind) {
    const uint8_t *p = (const uint8_t *)g_vm.aux;
    if (kind == 0u) return (uint64_t)dhw_aln_ptr_route(p, 80);
    if (kind == 1u) return (uint64_t)dhw_aln_layer_allowed((int64_t)g_vm.aux[0], (int64_t)g_vm.aux[1], (int64_t)g_vm.aux[2], (int64_t)g_vm.aux[3]);
    if (kind == 2u) return (uint64_t)dhw_aln_burn_allowed(p, 104);
    if (kind == 3u) return (uint64_t)dhw_aln_dag_acquire_ok((int64_t)g_vm.aux[0], (int64_t)g_vm.aux[1], (int64_t)g_vm.aux[2]);
    return (kind == 4u) ? (uint64_t)dhw_aln_commit_check(p, 232) : 0ull;
}

static uint64_t dispatch_cpu_eff(uint64_t kind) {
    if (kind == 0u) return read_rflags();
    if (kind == 1u) return read_cr4();
    if (kind == 2u) { __asm__ volatile("pause" : : : "memory"); return 0; }
    if (kind == 3u) return (uint64_t)dhw_hal_dom0_canary_rw((uint8_t *)(uintptr_t)DHW_DOM0_SURF_GPA, 4, (uint8_t *)(uintptr_t)DHW_DOM0_STACK_GPA, 4);
    if (kind == 4u) return (uint64_t)dhw_hal_r3_scrub((uint8_t *)(uintptr_t)DHW_DOM0_STACK_GPA, 4096, (uint8_t *)(uintptr_t)DHW_DOM0_SURF_GPA, 4096);
    if (kind == 5u) { for (;;) __asm__ volatile("pause" : : : "memory"); }
    if (kind == 6u) return (uint64_t)dhw_hal_r3_scrub(g_orch_st, 512, g_orch_scr, 640);
    return 0;
}

void dhw_run_guest_orch(void) {
    (void)dhw_hal_init_orch_vm((uint8_t *)&g_vm, sizeof g_vm,
                               (const uint8_t *)(uintptr_t)DHW_BOOTINFO_GPA, sizeof(DhwBootInfo));
    for (;;) {
        int64_t op = dhw_aln_orch_step((uint8_t *)&g_vm, sizeof g_vm, g_orch_st, 2048, g_orch_scr, 1024);
        if (op == 0) return;
        if (op == 1) (void)dhw_isa_shutdown();
        if (op == 2 || op == 3) {
            if (!dhw_hal_mmio_page_ok((int64_t)g_vm.a0)) return;
            int64_t r = dhw_hal_mmio_op((uint8_t *)(uintptr_t)(g_vm.a0 & ~0xfffull), 4096, op, (int64_t)g_vm.a0, (int64_t)g_vm.a1);
            if (op == 2) g_vm.ret = (uint64_t)r;
        } else if (op == 4) {
            if (g_vm.a2 > sizeof(g_vm.aux) / sizeof(g_vm.aux[0])) return;
            serial_emit_fmt((int)g_vm.a0, (int64_t)g_vm.a1, g_vm.aux, (size_t)g_vm.a2);
        } else if (op == 5 && g_vm.a1 < 10u) {
            uint64_t packed = (g_vm.a1 << 40) | (g_vm.a2 & 0xFFFFFFFFFFull);
            g_vm.ret = (uint64_t)(int64_t)run_ring3_domain_ex((uint32_t)g_vm.a0, ring3_app_entry, packed, (uint32_t)g_vm.a3, 625000u);
            memcpy(g_vm.r3_ctx, &g_r3_ctx, sizeof g_r3_ctx);
        } else if (op == 6) g_vm.ret = dhw_dispatch_draw_eff(g_vm.a0, g_vm.a1);
        else if (op == 7) g_vm.ret = dispatch_leaf5_eff(g_vm.a0);
        else if (op == 8) g_vm.ret = (uint64_t)dhw_aln_tpm_crb_exec((uint8_t *)(uintptr_t)DHW_TPM_CRB_BASE, 4096, (const uint8_t *)&g_vm, sizeof g_vm, g_orch_scr, sizeof g_orch_scr);
        else if (op == 9) {
            if (g_vm.a0 <= 2u) {
                g_vm.a3 = (uint64_t)(uintptr_t)(g_orch_st + 2048u);
                g_vm.ret = (uint64_t)dhw_hal_blk_from_vm((uint8_t *)(uintptr_t)DHW_BLK_MMIO_BASE, 4096, g_orch_st, sizeof g_orch_st, (const uint8_t *)&g_vm, sizeof g_vm);
            } else {
                g_vm.ret = (uint64_t)dhw_aln_blk_st_op(g_orch_st, sizeof g_orch_st, g_orch_scr, sizeof g_orch_scr, (int64_t)g_vm.a0);
            }
        } else if (op == 10) g_vm.ret = dispatch_cpu_eff(g_vm.a0);
        else return;
    }
}
