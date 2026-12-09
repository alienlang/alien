/* AlienOS Capstone Wave-1 Ring-3 Probe Caller (dom_id = 9, multi-caller NEG-7D(v) witness).
 * Verifies authorized OP_BLK_PING with exact echo (0x2a5a5a5a) and denied OP_BLK_FLUSH (ERR_PERM). */
#include "user_cap_rt.h"

i64 user_main(u64 a0, u64 a1, u64 a2) {
    (void)a0;
    (void)a1;
    (void)a2;
    if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 1;
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
    if (sys1(SYS_DOM_IDENT, U_HEAP) != 0) return 2;

    struct svc_ready_obs *obs = (struct svc_ready_obs *)(uintptr_t)(U_HEAP + 512);
    u_memset(obs, 0, sizeof *obs);
    obs->dep_count = id->dep_count;
    for (u32 i = 0; i < id->dep_count && i < 4; ++i) obs->deps[i] = id->deps[i];
    if (sys2(SYS_SVC_READY, U_HEAP + 512, 0) <= 0) return 3;

    /* 1. Authorized OP_BLK_PING with 0x2a5a5a5a. */
    u64 tok = 0;
    if (cap_sys_send(CAP_EP_BLK_DRV, cap_msg_blk_ping_req(0x2a5a5a5au), 0, 0, &tok) != 0) return 4;
    u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
    i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
    if (rep < 0 || rtok != tok || (u32)(rdx >> 32) != DOM_BLK_DRV) return 5;
    if (((rep >> 16) & 0xffffu) != 0 || ((rep >> 32) & 0x3fffffffu) != 0x2a5a5a5au) return 6;

    /* 2. Denied OP_BLK_FLUSH -> ERR_PERM. */
    if (cap_sys_send(CAP_EP_BLK_DRV, (u64)OP_BLK_FLUSH, 0, 0, &tok) != 0) return 7;
    rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
    if (rep < 0 || rtok != tok || ((rep >> 16) & 0xffffu) != CAP_ERR_PERM) return 8;

    u_print("CAPSTONE_PROBE_OK ping=0x2a5a5a5a flush_denied=ERR_PERM\n");
    return 0;
}
