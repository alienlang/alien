/* AlienOS Capstone Wave-2/3 Ring-3 AlienPic Application (dom_id = 6).
 * Thin syscall trampoline; full display-list, gesture, consent, NetBroker UDP receipt,
 * and Space-3 export state machine live in MIR-verified freestanding Typed Alien-S
 * (capstone_usvc_leaves.aln, .text.alien_usvc). */
#include "user_cap_rt.h"

extern i64 usvc_leaf_pic_step(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);

i64 user_main(u64 a0, u64 a1, u64 a2) {
    static u8 st[384];
    return uapp_run_machine(usvc_leaf_pic_step, st, sizeof st, a0, a1, a2);
}
