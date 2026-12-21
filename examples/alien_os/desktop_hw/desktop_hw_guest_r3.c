/* examples/alien_os/desktop_hw/desktop_hw_guest_r3.c -- Razor-thin Ring-3 .user_text trap/syscall
 * boundary & 1280x800 Alien compositor dispatch driving dual-arch Typed Alien-S leaves. */
#include "desktop_hw_guest_internal.h"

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

/* Unified Ring-3 .user_text entry: drives all 10 user apps via freestanding dhw_r3_app_step.
 * no-jump-tables guarantees GCC emits zero .rodata jump tables outside PTE_U .user_text. */
__attribute__((section(".user_text"), noinline, used, optimize("no-jump-tables")))
void ring3_app_entry(uint64_t packed_arg) {
    uint64_t out[8] = {packed_arg >> 40, 0ull, 0ull, packed_arg & 0xFFFFFFFFFFull, 0ull, 0ull, 0ull, 0ull};
    uint8_t *surf = (uint8_t *)(uintptr_t)DHW_APP_SURF_VA;
    uint8_t *stk = (uint8_t *)(uintptr_t)DHW_APP_STACK_VA;
    for (;;) {
        int64_t act = dhw_r3_app_step(surf, (int64_t)DHW_APP_SURF_SIZE, stk, (int64_t)DHW_APP_STACK_SIZE,
                                      (uint8_t *)out, (int64_t)sizeof(out));
        if (act == 0) return;
        if (act == 1) out[2] = (uint64_t)ring3_syscall4(out[2], out[3], out[4], out[5], out[6]);
        else if (act == 2) *(volatile uint32_t *)(uintptr_t)out[2] = (uint32_t)out[3];
        else if (act == 3) {
            __asm__ volatile("std\n\tmovabs $0x8000000000000000, %%rsp\n\tpushq %%rax\n\t" : : : "memory", "cc");
        } else if (act == 4) {
            __asm__ volatile("std" : : : "cc");
            out[2] = (uint64_t)ring3_syscall4(out[2], out[3], out[4], out[5], out[6]);
        } else if (act == 5) {
            for (;;) __asm__ volatile("" : : : "memory");
        }
    }
}

/* ---- Freestanding Alien Compositor & Strip Dispatch (1280x800, ZERO C11 TCB pixel loops) ---- */
static uint64_t g_dhw_font_bits[95] __attribute__((aligned(8)));
static uint8_t g_tcb_strip_state[5632] __attribute__((aligned(8)));
static uint8_t g_canon_strip_state[5632] __attribute__((aligned(8)));
static uint8_t g_draw_ops[2048] __attribute__((aligned(8)));
static uint64_t g_draw_dc[16] __attribute__((aligned(8)));

_Static_assert(sizeof(g_dhw_font_bits) == 760u && sizeof(g_tcb_strip_state) == 5632u &&
               sizeof(g_canon_strip_state) == 5632u && sizeof(g_draw_ops) == 2048u &&
               sizeof(g_draw_dc) == 128u,
               "font, strip state, draw-ops, and dc sizes must match freestanding Alien leaves");

uint64_t dhw_dispatch_draw_eff(uint64_t kind, uint64_t arg) {
    uint8_t *fb = (uint8_t *)(uintptr_t)DHW_FB_GPA;
    g_draw_dc[0] = kind;
    g_draw_dc[1] = arg;
    g_draw_dc[2] = 0ull;
    g_draw_dc[3] = 0ull;
    g_draw_dc[6] = (uint64_t)(uintptr_t)g_tcb_strip_state;
    g_draw_dc[7] = (uint64_t)(uintptr_t)g_dhw_font_bits;
    g_draw_dc[8] = (uint64_t)(uintptr_t)g_draw_ops;
    g_draw_dc[11] = 0ull;
    for (;;) {
        uint8_t *st = g_draw_dc[11] ? g_canon_strip_state : g_tcb_strip_state;
        int64_t act = dhw_aln_draw_step((uint8_t *)g_draw_dc, sizeof g_draw_dc, st, 5632, g_draw_ops, sizeof g_draw_ops);
        if (act == 0) return g_draw_dc[3];
        if (act == 13) continue;
        if (act == 1) g_draw_dc[3] = (uint64_t)dhw_aln_app_fill_rect(fb, (int64_t)g_draw_dc[13], g_draw_ops + g_draw_dc[14], (int64_t)g_draw_dc[15]);
        else if (act == 2) g_draw_dc[3] = (uint64_t)dhw_aln_draw_text_app(fb, DHW_FB_BYTES, g_draw_ops + g_draw_dc[14], 128, (const uint8_t *)g_dhw_font_bits, sizeof g_dhw_font_bits);
        else if (act == 3) g_draw_dc[3] = (uint64_t)dhw_aln_paint_strip(fb, DHW_FB_BYTES, st, 512, (const uint8_t *)g_dhw_font_bits, sizeof g_dhw_font_bits);
        else if (act == 4) g_draw_dc[3] = (uint64_t)dhw_aln_verify_strip(fb, DHW_FB_BYTES, st, (int64_t)g_draw_dc[14], (const uint8_t *)g_dhw_font_bits, sizeof g_dhw_font_bits);
        else if (act == 5) g_draw_dc[3] = (uint64_t)dhw_aln_app_dim_blank(fb, DHW_FB_BYTES, (int64_t)g_draw_dc[13]);
        else if (act == 6) {
            int rc = run_ring3_domain_ex(6u, ring3_app_entry, DHW_APP_SURF_VA, 0u, 625000u);
            g_draw_dc[3] = (rc == 0 && g_r3_ctx.exited_clean && g_r3_ctx.app_exit_code == 0u) ? g_r3_ctx.commit_count : 0ull;
        } else if (act == 7) (void)dhw_hal_fb_tamper_flip(fb, DHW_FB_BYTES, 51200);
        else if (act == 8) (void)dhw_hal_mmio_w32((uint8_t *)(uintptr_t)DHW_GPU_MMIO_BASE, 4096, DHW_GPU_REG_FLUSH_TAG, DHW_TAG_UNLOCKED_D);
        else if (act == 9) { serial_emit_fmt(3, 3, NULL, 0u); (void)dhw_isa_shutdown(); }
        else if (act == 10) g_draw_dc[3] = (uint64_t)dhw_aln_fnv52(fb, (int64_t)g_draw_dc[13]);
        else if (act == 11) g_draw_dc[3] = (uint64_t)dhw_aln_count_app_nonblack(fb, DHW_FB_BYTES);
        else if (act == 12) g_draw_dc[3] = (uint64_t)dhw_aln_init_font((uint8_t *)g_dhw_font_bits, sizeof g_dhw_font_bits);
    }
}
