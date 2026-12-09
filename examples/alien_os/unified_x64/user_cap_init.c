/* AlienOS Capstone Wave-1 Ring-3 Init Service (dom_id = 2).
 * Spawns blk_drv (40) -> waits until ready -> spawns files (3) (+ probe_caller (9) in multi-caller) ->
 * advances FloorPort (SYS_FLOOR_OP ADVANCE) -> creates "boot.log" in Space 3 (alienpic_logs) via files ->
 * verifies OP_FS_STAT + OP_FS_READ -> prints CAPSTONE_W1_OK and exits cleanly (poweroff 0). */
#include "user_cap_rt.h"

static i64 fs_rpc(u64 page_va, uint16_t op, u16 plen, u64 op_id, u64 *out_page, u64 *out_rdx, u64 *out_rtok) {
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
    struct cap_ipc_env *env = (struct cap_ipc_env *)(uintptr_t)page_va;
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = op;
    env->err_code = 0;
    env->flags = 0;
    env->src_dom_id = (u32)id->dom_id;
    env->reserved2 = 0;
    env->src_dom_gen = id->dom_gen;
    env->cap32_handle = 0;
    env->arg0 = 0;
    env->arg1 = 0;
    env->arg2 = 0;
    env->arg3 = op_id;
    u64 tok = 0;
    i64 sr = cap_sys_send(CAP_EP_FILES, cap_msg_req_env(op, plen, (uint16_t)(op_id & 0x3fffu)), page_va, 0, &tok);
    (void)sys2(SYS_MEM_UNMAP, page_va, 1);
    if (sr != 0) return sr;
    for (;;) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
        if (rep < 0) continue;
        u32 src_dom = (u32)(rdx >> 32);
        if (rtok == tok && src_dom == DOM_KERNEL) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            return -1;
        }
        if (rtok != tok || src_dom != DOM_FILES) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            continue;
        }
        if (!pva) return -1;
        const struct cap_ipc_env *renv = (const struct cap_ipc_env *)(uintptr_t)pva;
        if (renv->magic != CAP_IPC_MAGIC_LE || renv->version != 1 || renv->opcode != op) {
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            return -1;
        }
        *out_page = pva;
        *out_rdx = rdx;
        *out_rtok = rtok;
        return rep;
    }
}

static int ident_has_dom(const struct dom_ident_out *id, u32 target_dom_id) {
    for (u32 i = 0; i < id->dep_count && i < 4; ++i)
        if (id->deps[i].dep_dom_id == target_dom_id) return 1;
    return 0;
}

i64 user_main(u64 dom_id, u64 mode, u64 aosu1_svn) {
    (void)dom_id;
    int multi_caller = (mode == 1ull);
    int wave2_mode = (mode >= 2ull);
    int wave3_mode = (mode >= 3ull);
    int neg_probe_mode = (mode == 4ull);
    if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 1;
    if (sys1(SYS_DOM_IDENT, U_HEAP) != 0) return 2;

    /* 1. Spawn blk_drv (40) (and nic_drv (46) in Wave-3 mode). */
    if (sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_BLK_DRV) < 0) return 3;
    if (wave3_mode) {
        if (sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_NIC_DRV) < 0) return 3;
    }

    /* 2. Spawn files (3) once blk_drv (40) publishes SYS_SVC_READY (AOS_ESTALE until ready). */
    u64 t0 = (u64)sys0(SYS_CLOCK_NS);
    i64 fh = AOS_ESTALE;
    while (fh == AOS_ESTALE && (u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull) {
        fh = sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_FILES);
        if (fh == AOS_ESTALE) (void)sys0(SYS_YIELD);
    }
    if (fh < 0) return 4;

    if (multi_caller) {
        i64 ph = sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_PROBE);
        if (ph < 0) return 5;
    }

    if (wave2_mode) {
        t0 = (u64)sys0(SYS_CLOCK_NS);
        i64 dh = AOS_ESTALE;
        while (dh == AOS_ESTALE && (u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull) {
            dh = sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_DISPLAY);
            if (dh == AOS_ESTALE) (void)sys0(SYS_YIELD);
        }
        if (dh < 0) return 5;
    }

    /* 3. Advance FloorPort once critical services transition g_health_state -> HEALTH_LIVE.
     * On cold reboot (aosu1_svn == cur_floor), confirm ADVANCE returns (AOS_EPERM, OUTCOME_CLEAN_NONE) with zero overshoot. */
    u64 outcome = 0;
    i64 cur_fl = cap_sys_floor(CAP_FLOOR, FLOOR_OP_READ, &outcome);
    if (cur_fl < 0 || outcome != OUTCOME_CLEAN_NONE) return 6;
    i64 fl = cur_fl;
    int is_reboot = ((u64)cur_fl == aosu1_svn);
    if (!is_reboot) {
        fl = AOS_EPERM;
        t0 = (u64)sys0(SYS_CLOCK_NS);
        while ((u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull) {
            fl = cap_sys_floor(CAP_FLOOR, FLOOR_OP_ADVANCE, &outcome);
            if (fl >= 0 && outcome == OUTCOME_COMMITTED) break;
            (void)sys0(SYS_YIELD);
        }
        if (fl < 0 || outcome != OUTCOME_COMMITTED) return 6;
    } else {
        /* Cold reboot: wait for files to finish mounting Region 3 + SYS_SVC_READY via SYS_DOM_IDENT,
         * then verify ADVANCE returns (AOS_EPERM, OUTCOME_CLEAN_NONE) and floor stays aosu1_svn. */
        struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
        t0 = (u64)sys0(SYS_CLOCK_NS);
        while ((u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull) {
            if (sys1(SYS_DOM_IDENT, U_HEAP) == 0 && id->dep_count >= 1 && id->deps[0].dep_ready_ver > 0) break;
            (void)sys0(SYS_YIELD);
        }
        if (id->dep_count < 1 || id->deps[0].dep_ready_ver == 0) return 17;
        i64 adv = cap_sys_floor(CAP_FLOOR, FLOOR_OP_ADVANCE, &outcome);
        if (adv != AOS_EPERM || outcome != OUTCOME_CLEAN_NONE) return 15;
        fl = cap_sys_floor(CAP_FLOOR, FLOOR_OP_READ, &outcome);
        if (fl != (i64)aosu1_svn || outcome != OUTCOME_CLEAN_NONE) return 16;
    }

    if (wave2_mode) {
        /* 4. Spawn alien-pic (6) (and alien-ai (13) in neg-probe mode) once files & display are ready. */
        if (neg_probe_mode) {
            if (sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_ALIEN_AI) < 0) return 19;
        }
        t0 = (u64)sys0(SYS_CLOCK_NS);
        i64 ah = AOS_ESTALE;
        while (ah == AOS_ESTALE && (u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull) {
            ah = sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_ALIEN_PIC);
            if (ah == AOS_ESTALE) (void)sys0(SYS_YIELD);
        }
        if (ah < 0) return 20;

        struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
        t0 = (u64)sys0(SYS_CLOCK_NS);
        while ((u64)sys0(SYS_CLOCK_NS) - t0 < 10000000000ull) {
            if (sys1(SYS_DOM_IDENT, U_HEAP) == 0 && !ident_has_dom(id, DOM_ALIEN_PIC))
                return (id->res == 1u) ? 0 : 22;
            (void)sys0(SYS_YIELD);
        }
        return 21;
    }

    /* 4. Check Space 3 "boot.log": create on fresh boot, MUST already exist on cold reboot (hard fail if ENOENT). */
    u64 req_va = U_HEAP + 4096ull;
    static const char path_s[] = "boot.log";
    static const char data_s[] = "capstone-w1-boot-ok\n";
    u64 rep_va = 0, rdx = 0, rtok = 0;
    u64 created_oid = 0, stat_sz = 0, space3_objs = 0;

    if (sys2(SYS_MEM_ALLOC_PAGES, req_va, 1) != 1) return 7;
    u8 *pl = (u8 *)(uintptr_t)(req_va + 72);
    u_p64(pl, 0, 3ull);
    u_p16(pl, 8, 8u);
    u_p16(pl, 10, 0u);
    u_memcpy(pl + 12, path_s, 8);
    i64 rep = fs_rpc(req_va, OP_FS_STAT, 20u, 100ull, &rep_va, &rdx, &rtok);
    if (rep < 0 || !rep_va) return 7;
    u32 stat_err = (u32)((rep >> 16) & 0xffffu);
    if (stat_err == 0) {
        const struct cap_ipc_env *senv = (const struct cap_ipc_env *)(uintptr_t)rep_va;
        space3_objs = senv->arg1;
        created_oid = u_g64((const u8 *)(uintptr_t)(rep_va + 72), 0);
        stat_sz = u_g64((const u8 *)(uintptr_t)(rep_va + 72), 8);
        (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        if (created_oid != 1ull || stat_sz != 20ull) return 11;
    } else if (stat_err == CAP_ERR_ENOENT) {
        (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        if (is_reboot) return 18; /* HARD FAILURE on cold reboot: boot.log MUST persist across reboot! */
        if (sys2(SYS_MEM_ALLOC_PAGES, req_va, 1) != 1) return 7;
        pl = (u8 *)(uintptr_t)(req_va + 72);
        u_p64(pl, 0, 3ull); /* space_id = 3 */
        u_p32(pl, 8, 1u);   /* conf_cls = 1 */
        u_p32(pl, 12, 31u); /* allowed_sinks = 31 */
        u_p16(pl, 16, 8u);  /* path_len */
        u_p16(pl, 18, 20u); /* data_len */
        u_memcpy(pl + 20, path_s, 8);
        u_memcpy(pl + 28, data_s, 20);
        rep = fs_rpc(req_va, OP_FS_CREATE, 48u, 101ull, &rep_va, &rdx, &rtok);
        if (rep < 0 || ((rep >> 16) & 0xffffu) != 0 || !rep_va) return 8;
        created_oid = u_g64((const u8 *)(uintptr_t)(rep_va + 72), 0);
        (void)sys2(SYS_MEM_UNMAP, rep_va, 1);

        /* 5. Verify OP_FS_STAT on newly created Space 3 "boot.log" and read real space3_objs count. */
        if (sys2(SYS_MEM_ALLOC_PAGES, req_va, 1) != 1) return 9;
        pl = (u8 *)(uintptr_t)(req_va + 72);
        u_p64(pl, 0, 3ull);
        u_p16(pl, 8, 8u);
        u_p16(pl, 10, 0u);
        u_memcpy(pl + 12, path_s, 8);
        rep = fs_rpc(req_va, OP_FS_STAT, 20u, 102ull, &rep_va, &rdx, &rtok);
        if (rep < 0 || ((rep >> 16) & 0xffffu) != 0 || !rep_va) return 10;
        const struct cap_ipc_env *senv = (const struct cap_ipc_env *)(uintptr_t)rep_va;
        space3_objs = senv->arg1;
        u64 stat_oid = u_g64((const u8 *)(uintptr_t)(rep_va + 72), 0);
        stat_sz = u_g64((const u8 *)(uintptr_t)(rep_va + 72), 8);
        (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        if (stat_oid != created_oid || stat_sz != 20ull) return 11;
    } else {
        (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        return 8;
    }

    /* 6. Verify OP_FS_READ on Space 3 "boot.log". */
    if (sys2(SYS_MEM_ALLOC_PAGES, req_va, 1) != 1) return 12;
    pl = (u8 *)(uintptr_t)(req_va + 72);
    u_p64(pl, 0, 3ull);
    u_p16(pl, 8, 8u);
    u_p16(pl, 10, 0u);
    u_memcpy(pl + 12, path_s, 8);
    rep = fs_rpc(req_va, OP_FS_READ, 20u, 103ull, &rep_va, &rdx, &rtok);
    if (rep < 0 || ((rep >> 16) & 0xffffu) != 0 || !rep_va) return 13;
    uint16_t dlen = u_g16((const u8 *)(uintptr_t)(rep_va + 72), 0);
    int data_ok = (dlen == 20u) && u_memeq((const u8 *)(uintptr_t)(rep_va + 76), data_s, 20);
    (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
    if (!data_ok) return 14;

    if (multi_caller) {
        u64 tw = (u64)sys0(SYS_CLOCK_NS);
        while ((u64)sys0(SYS_CLOCK_NS) - tw < 50000000ull) (void)sys0(SYS_YIELD);
    }

    struct line ln = {.n = 0};
    l_str(&ln, "CAPSTONE_W1_OK");
    l_kv(&ln, "floor", fl);
    l_kv(&ln, "space3_objs", (i64)space3_objs);
    l_kv(&ln, "oid", (i64)created_oid);
    l_kv(&ln, "bytes", (i64)stat_sz);
    l_kv(&ln, "reboot", is_reboot);
    l_end(&ln);
    return 0;
}
