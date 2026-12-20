/* AlienOS Capstone Wave-1 Ring-3 VirtIO-Blk Driver (dom_id = 40).
 * Thin syscall trampoline; full bring-up, IRQ read probe, and Region-3 IPC state machine
 * live in MIR-verified freestanding Typed Alien-S (capstone_usvc_leaves.aln, .text.alien_usvc). */
#include "user_cap_rt.h"

extern i64 usvc_leaf_blk_step(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);

i64 user_main(u64 a0, u64 a1, u64 a2) {
    static u8 st[64];
    return uapp_run_machine(usvc_leaf_blk_step, st, sizeof st, a0, a1, a2);
}
