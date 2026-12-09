/* AlienOS Capstone Wave-3 Untrusted Negative-Probe App (dom_id = 13 = alien-ai).
 * Holds CAP_CONSOLE, CAP_SELF, CAP_EP_NETBROKER with untrusted = 1 and ZERO NetGrantSpec rows,
 * ZERO CAP_DMA/CAP_GPU/CAP_INP/CAP_BLK/CAP_NET. Publishes SYS_SVC_READY and services probe IPC. */
#include "user_cap_rt.h"

i64 user_main(u64 a0, u64 a1, u64 a2) {
    (void)a0;
    (void)a1;
    (void)a2;
    if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 1;
    struct svc_ready_obs *obs = (struct svc_ready_obs *)(uintptr_t)U_HEAP;
    u_memset(obs, 0, sizeof *obs);
    if (sys2(SYS_SVC_READY, U_HEAP, 0) <= 0) return 2;

    for (;;) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 msg = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
        if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
        if (msg < 0) continue;
    }
}
