/* examples/alien_os/desktop_hw/desktop_hw_guest_r3.c -- 1280x800 Alien compositor pixel-leaf
 * boundary (dhw_dispatch_draw_eff lives in desktop_hw_r0_emit.aln; Ring-3 .user_text lives in
 * desktop_hw_el0_emit.aln). */
#include <stddef.h>
#include <stdint.h>

#include "desktop_hw_abi.h"
#include "desktop_hw_guest_leaves.elf.h"

/* ---- Freestanding Alien Compositor & Strip Dispatch (1280x800, ZERO C11 TCB pixel loops) ---- */
uint64_t g_dhw_font_bits[95] __attribute__((aligned(8)));
uint8_t g_tcb_strip_state[5632] __attribute__((aligned(8)));
uint8_t g_canon_strip_state[5632] __attribute__((aligned(8)));
uint8_t g_draw_ops[2048] __attribute__((aligned(8)));
uint64_t g_draw_dc[16] __attribute__((aligned(8)));

_Static_assert(sizeof(g_dhw_font_bits) == 760u && sizeof(g_tcb_strip_state) == 5632u &&
                   sizeof(g_canon_strip_state) == 5632u && sizeof(g_draw_ops) == 2048u &&
                   sizeof(g_draw_dc) == 128u,
               "font, strip state, draw-ops, and dc sizes must match freestanding Alien leaves");

int64_t dhw_r3_draw_pixel_act(int64_t act, uint8_t *st) {
  uint8_t *fb = (uint8_t *)(uintptr_t)DHW_FB_GPA;
  if (act == 1)
    return dhw_aln_app_fill_rect(fb, (int64_t)g_draw_dc[13], g_draw_ops + g_draw_dc[14],
                                 (int64_t)g_draw_dc[15]);
  if (act == 2)
    return dhw_aln_draw_text_app(fb, DHW_FB_BYTES, g_draw_ops + g_draw_dc[14], 128,
                                 (const uint8_t *)g_dhw_font_bits, 760);
  if (act == 3)
    return dhw_aln_paint_strip(fb, DHW_FB_BYTES, st, 512, (const uint8_t *)g_dhw_font_bits, 760);
  if (act == 4)
    return dhw_aln_verify_strip(fb, DHW_FB_BYTES, st, (int64_t)g_draw_dc[14],
                                (const uint8_t *)g_dhw_font_bits, 760);
  return dhw_aln_app_dim_blank(fb, DHW_FB_BYTES, (int64_t)g_draw_dc[13]);
}
