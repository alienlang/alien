/* AlienOS Capstone Wave-1 Ring-3 Probe Caller (dom_id = 9, multi-caller NEG-7D(v) witness).
 * Thin syscall trampoline; DOM_IDENT, SYS_SVC_READY, OP_BLK_PING echo and OP_BLK_FLUSH deny checks
 * live in MIR-verified freestanding Typed Alien-S (capstone_usvc_leaves.aln, .text.alien_usvc). */
#include "user_cap_rt.h"

extern i64 usvc_leaf_probe_step(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);

i64 user_main(u64 a0, u64 a1, u64 a2) {
    static u8 st[64];
    return uapp_run_machine(usvc_leaf_probe_step, st, sizeof st, a0, a1, a2);
}
