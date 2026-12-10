/* AlienOS Capstone Wave-1 Ring-3 VirtIO-Blk Driver (dom_id = 40).
 * Brings up VirtIO-Blk via BLK_OP_INIT -> SYS_IRQ_REGISTER(CAP_IRQ_BLK) -> SYS_DMA_ALLOC_PINNED ->
 * positive IRQ-driven Region-3 read (sector 8208) -> SYS_SVC_READY, then serves OP_BLK_PING (files &
 * probe_caller) and OP_BLK_READ_4K / OP_BLK_WRITE_4K / OP_BLK_FLUSH (files ONLY, Region-3 LBA >= 1026).
 * The readiness probe is the successful device read itself, never a test of the bytes read: mirror 0 may be blank,
 * zeroed or torn by a D1 cut, and only Files decides (from both mirrors) whether the store is recoverable. */
#include "user_cap_rt.h"

#define REGION3_MIN_LBA 1026u /* sector 8208 = 1026 * 8 */

/* Submits one device operation on behalf of the Files request `rtok` (0 for the driver's own readiness read): the
 * kernel binds the submission to that exact request and attributes its used-ring completion to it. */
static i64 do_blk_op(u64 op, u64 sector, u64 dma_va, u64 rtok) {
    i64 rc = sys5(SYS_BLK_IO, CAP_BLK, op, sector, dma_va, rtok);
    if (rc != 0) return rc;
    for (;;) {
        i64 st = sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_STATUS, 0, 0);
        if (st == 1) {
            (void)sys1(SYS_IRQ_ACK, CAP_IRQ_BLK);
            return 0;
        }
        if (st != AOS_EAGAIN) {
            (void)sys1(SYS_IRQ_ACK, CAP_IRQ_BLK);
            return st;
        }
        (void)sys1(SYS_IRQ_WAIT, CAP_IRQ_BLK);
        (void)sys1(SYS_IRQ_ACK, CAP_IRQ_BLK);
    }
}

i64 user_main(u64 a0, u64 a1, u64 a2) {
    (void)a0;
    (void)a1;
    (void)a2;
    /* 1. Post-reset VirtIO-Blk bring-up + VIRTIO_BLK_F_FLUSH BEFORE IRQ register. */
    if (sys4(SYS_BLK_IO, CAP_BLK, BLK_OP_INIT, 0, 0) != 0) return 10;
    if (sys1(SYS_IRQ_REGISTER, CAP_IRQ_BLK) != 0) return 11;
    if (sys2(SYS_DMA_ALLOC_PINNED, CAP_DMA, U_DMA) != 0) return 12;

    /* 2. Positive IRQ-driven Region-3 read (sector 8208, first mirror block) before SYS_SVC_READY. */
    if (do_blk_op(BLK_OP_READ, (u64)REGION3_MIN_LBA * 8ull, U_DMA, 0) != 0) return 13;

    /* 3. Publish readiness (zero dependencies, store_gen = 0). */
    if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 15;
    struct svc_ready_obs *obs = (struct svc_ready_obs *)(uintptr_t)U_HEAP;
    u_memset(obs, 0, sizeof *obs);
    if (sys2(SYS_SVC_READY, U_HEAP, 0) <= 0) return 16;

    /* 4. Authenticated IPC service loop. */
    u64 reply_va = U_HEAP + 4096ull;
    for (;;) {
        u64 rdx = 0, page_va = 0, src_gen = 0, rtok = 0;
        i64 msg = cap_sys_recv(1, &rdx, &page_va, &src_gen, &rtok);
        if (msg < 0) continue;
        u32 src_dom = (u32)(rdx >> 32);
        uint16_t op = (uint16_t)(msg & 0xffffu);

        if (op == OP_BLK_PING) {
            if (page_va) (void)sys2(SYS_MEM_UNMAP, page_va, 1);
            if (src_dom != DOM_FILES && src_dom != DOM_PROBE) {
                (void)cap_sys_send(0, cap_msg_blk_rep(op, CAP_ERR_PERM, 0, OUTCOME_CLEAN_NONE), 0, rtok, 0);
                continue;
            }
            u32 pw = (u32)((msg >> 32) & 0x3fffffffu);
            (void)cap_sys_send(0, cap_msg_blk_ping_rep(pw), 0, rtok, 0);
            continue;
        }

        /* All block I/O and flush opcodes require src_dom_id == 3 (files)! */
        if (src_dom != DOM_FILES) {
            if (page_va) (void)sys2(SYS_MEM_UNMAP, page_va, 1);
            (void)cap_sys_send(0, cap_msg_blk_rep(op, CAP_ERR_PERM, 0, OUTCOME_CLEAN_NONE), 0, rtok, 0);
            continue;
        }

        if (op == OP_BLK_FLUSH) {
            if (page_va) (void)sys2(SYS_MEM_UNMAP, page_va, 1);
            i64 rc = do_blk_op(BLK_OP_FLUSH, 0, 0, rtok);
            u64 rep = rc == 0 ? cap_msg_blk_rep(op, CAP_ERR_OK, 0, OUTCOME_COMMITTED)
                              : cap_msg_blk_rep(op, CAP_ERR_DEV_FAULT, 0, OUTCOME_ISSUED_INDETERMINATE);
            (void)cap_sys_send(0, rep, 0, rtok, 0);
            continue;
        }

        if (op == OP_BLK_READ_4K || op == OP_BLK_WRITE_4K) {
            u32 lba = (u32)((msg >> 32) & 0x3fffffffu);
            if (lba < REGION3_MIN_LBA || lba >= 2048u) {
                if (page_va) (void)sys2(SYS_MEM_UNMAP, page_va, 1);
                (void)cap_sys_send(0, cap_msg_blk_rep(op, CAP_ERR_RO, 0, OUTCOME_CLEAN_NONE), 0, rtok, 0);
                continue;
            }
            if (op == OP_BLK_READ_4K) {
                if (page_va) (void)sys2(SYS_MEM_UNMAP, page_va, 1);
                i64 rc = do_blk_op(BLK_OP_READ, (u64)lba * 8ull, U_DMA, rtok);
                if (rc != 0) {
                    (void)cap_sys_send(0, cap_msg_blk_rep(op, CAP_ERR_DEV_FAULT, 0, OUTCOME_CLEAN_NONE), 0, rtok, 0);
                    continue;
                }
                if (sys2(SYS_MEM_ALLOC_PAGES, reply_va, 1) != 1) {
                    (void)cap_sys_send(0, cap_msg_blk_rep(op, CAP_ERR_LIMIT, 0, OUTCOME_CLEAN_NONE), 0, rtok, 0);
                    continue;
                }
                u_memcpy((void *)(uintptr_t)reply_va, (const void *)(uintptr_t)U_DMA, 4096);
                i64 sr = cap_sys_send(0, cap_msg_blk_rep(op, CAP_ERR_OK, 1, OUTCOME_COMMITTED), reply_va, rtok, 0);
                (void)sys2(SYS_MEM_UNMAP, reply_va, 1);
                (void)sr;
            } else {
                if (!page_va) {
                    (void)cap_sys_send(0, cap_msg_blk_rep(op, CAP_ERR_ARG, 0, OUTCOME_CLEAN_NONE), 0, rtok, 0);
                    continue;
                }
                u_memcpy((void *)(uintptr_t)U_DMA, (const void *)(uintptr_t)page_va, 4096);
                (void)sys2(SYS_MEM_UNMAP, page_va, 1);
                i64 rc = do_blk_op(BLK_OP_WRITE, (u64)lba * 8ull, U_DMA, rtok);
                u64 rep = rc == 0 ? cap_msg_blk_rep(op, CAP_ERR_OK, 0, OUTCOME_COMMITTED)
                                  : cap_msg_blk_rep(op, CAP_ERR_DEV_FAULT, 0, OUTCOME_ISSUED_INDETERMINATE);
                (void)cap_sys_send(0, rep, 0, rtok, 0);
            }
            continue;
        }

        if (page_va) (void)sys2(SYS_MEM_UNMAP, page_va, 1);
        (void)cap_sys_send(0, cap_msg_blk_rep(op, CAP_ERR_NOSYS, 0, OUTCOME_CLEAN_NONE), 0, rtok, 0);
    }
}
