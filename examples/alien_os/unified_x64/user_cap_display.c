/* AlienOS Capstone Wave-2 Ring-3 Trusted Display Server (dom_id = 14).
 * Thin syscall trampoline; full 5x7 font rendering, overlay/DL compositing, disclosure
 * formatting, picker walk, 256-bit keyboard gesture tracking, and consent ticket state
 * machine live in MIR-verified freestanding Typed Alien-S (capstone_disp_leaves.aln). */
#include "user_cap_rt.h"

extern i64 udisp_leaf_disp_step(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);

i64 user_main(u64 a0, u64 a1, u64 a2) {
    static u8 st[1536];
    return uapp_run_machine(udisp_leaf_disp_step, st, sizeof st, a0, a1, a2);
}
