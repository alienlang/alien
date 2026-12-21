/* AlienOS Capstone Wave-3 Untrusted Negative-Probe App (dom_id = 13 = alien-ai).
 * Thin syscall trampoline; SYS_SVC_READY and probe IPC drain state machine live in MIR-verified
 * freestanding Typed Alien-S (capstone_usvc_leaves.aln, .text.alien_usvc). */
#include "user_cap_rt.h"

extern i64 usvc_leaf_alienai_step(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);

i64 user_main(u64 a0, u64 a1, u64 a2) {
    static u8 st[64];
    return uapp_run_machine(usvc_leaf_alienai_step, st, sizeof st, a0, a1, a2);
}
