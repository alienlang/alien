/* examples/alien_os/desktop_hw/desktop_hw_guest_r3.c -- 1280x800 Alien compositor dispatch
 * driving dual-arch Typed Alien-S leaves (Ring-3 .user_text lives in desktop_hw_el0_emit.aln). */
#include <stddef.h>
#include <stdint.h>

#include "desktop_hw_abi.h"
#include "desktop_hw_guest_leaves.elf.h"
#include "desktop_hw_hal_leaves.h"
#include "desktop_hw_isa_leaves.h"

extern void serial_emit_fmt(int bank, int64_t kind, const uint64_t *vals, size_t nvals);
extern uint64_t dhw_run_r3_dom6_commit(void);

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
    int64_t act = dhw_aln_draw_step((uint8_t *)g_draw_dc, sizeof g_draw_dc, st, 5632, g_draw_ops,
                                    sizeof g_draw_ops);
    if (act == 0)
      return g_draw_dc[3];
    if (act == 13)
      continue;
    if (act == 1)
      g_draw_dc[3] = (uint64_t)dhw_aln_app_fill_rect(
          fb, (int64_t)g_draw_dc[13], g_draw_ops + g_draw_dc[14], (int64_t)g_draw_dc[15]);
    else if (act == 2)
      g_draw_dc[3] = (uint64_t)dhw_aln_draw_text_app(fb, DHW_FB_BYTES, g_draw_ops + g_draw_dc[14],
                                                     128, (const uint8_t *)g_dhw_font_bits, 760);
    else if (act == 3)
      g_draw_dc[3] = (uint64_t)dhw_aln_paint_strip(fb, DHW_FB_BYTES, st, 512,
                                                   (const uint8_t *)g_dhw_font_bits, 760);
    else if (act == 4)
      g_draw_dc[3] = (uint64_t)dhw_aln_verify_strip(fb, DHW_FB_BYTES, st, (int64_t)g_draw_dc[14],
                                                    (const uint8_t *)g_dhw_font_bits, 760);
    else if (act == 5)
      g_draw_dc[3] = (uint64_t)dhw_aln_app_dim_blank(fb, DHW_FB_BYTES, (int64_t)g_draw_dc[13]);
    else if (act == 6)
      g_draw_dc[3] = dhw_run_r3_dom6_commit();
    else if (act == 7 || act == 10 || act == 11)
      g_draw_dc[3] =
          (uint64_t)dhw_aln_fb_aux(fb, DHW_FB_BYTES, (const uint8_t *)g_draw_dc, 128, act);
    else if (act == 8)
      (void)dhw_hal_mmio_w32((uint8_t *)(uintptr_t)DHW_GPU_MMIO_BASE, 4096, DHW_GPU_REG_FLUSH_TAG,
                             DHW_TAG_UNLOCKED_D);
    else if (act == 9) {
      serial_emit_fmt(3, 3, NULL, 0u);
      (void)dhw_isa_shutdown();
    } else if (act == 12)
      g_draw_dc[3] = (uint64_t)dhw_aln_init_font((uint8_t *)g_dhw_font_bits, 760);
  }
}
