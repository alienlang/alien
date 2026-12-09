/* AlienOS Capstone Wave-3 Ring-3 Zero-DMA VirtIO-Net Driver (dom_id = 46).
 * Holds CAP_NET, CAP_IRQ_NET, CAP_CONSOLE, CAP_SELF, CAP_EP_NETBROKER, and ZERO CAP_DMA (V3).
 * Binds CAP_IRQ_NET, publishes SYS_SVC_READY, and forwards kernel-originated one-way
 * 0x0403 OP_NIC_TX_RX_CTRL (slot_idx, dir, slot_gen) commands to SYS_BLK_IO(NET_OP_TX_IDX/RX_IDX). */
#include "user_cap_rt.h"

i64 user_main(u64 a0, u64 a1, u64 a2) {
    (void)a0;
    (void)a1;
    (void)a2;
    if (sys1(SYS_IRQ_REGISTER, CAP_IRQ_NET) != 0) return 10;
    if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 11;
    struct svc_ready_obs *obs = (struct svc_ready_obs *)(uintptr_t)U_HEAP;
    u_memset(obs, 0, sizeof *obs);
    if (sys2(SYS_SVC_READY, U_HEAP, 0) <= 0) return 12;

    u64 refused_io = 0, posted_io = 0;
    for (;;) {
        u64 rdx = 0, page_va = 0, src_gen = 0, rtok = 0;
        i64 msg = cap_sys_recv(1, &rdx, &page_va, &src_gen, &rtok);
        if (page_va) (void)sys2(SYS_MEM_UNMAP, page_va, 1);
        if (msg < 0) continue;
        u32 src_dom = (u32)(rdx >> 32);
        u16 op = (u16)(msg & 0xffffu);
        if (src_dom != DOM_KERNEL || op != OP_NIC_TX_RX_CTRL) continue;

        u32 slot_idx = (u32)((msg >> 32) & 63u);
        u32 dir = (u32)((msg >> 38) & 1u);
        u32 slot_gen = (u32)((msg >> 39) & 0x7fffffu);
        u64 arg = ((u64)slot_gen << 8) | (u64)slot_idx;

        i64 rc = sys4(SYS_BLK_IO, CAP_NET, dir == 0 ? NET_OP_TX_IDX : NET_OP_RX_IDX, arg, 0);
        if (rc < 0) refused_io++;
        else posted_io++;
        (void)refused_io;
        (void)posted_io;
    }
}
