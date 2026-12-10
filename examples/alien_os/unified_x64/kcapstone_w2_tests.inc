/* AlienOS Capstone Wave-2 live 4-vCPU KVM adversarial test hooks (included by kcapstone.c
 * ONLY under #ifdef CAPSTONE_W1_TESTS so release unified.elf has ZERO test symbols).
 * Exercises NEG-3(c) Wave-2 SchedLock transitive-closure spawn cut, NEG-4 trusted overlay
 * isolation & emergency takeover (+ stalled GPUQ quarantine), and NEG-5 Cap32 one-shot/ABA,
 * owner-only mint, egress/Space-2 epochs, odd-epoch crash reconciliation, table-full, and
 * Root 10/12 missing-gesture denial. */

static void w2_p16(u8 *b, u64 off, u16 v) {
    b[off] = (u8)(v & 0xffu);
    b[off + 1] = (u8)((v >> 8) & 0xffu);
}

static i64 w2_rpc_to_live(unsigned src_s, u64 ep_cap, u32 dst_dom, u16 op, const u8 *pl, u16 plen, u64 op_id,
                          u64 *out_pva, u32 *out_err) {
    if (out_pva) *out_pva = 0;
    if (out_err) *out_err = 0xffffu;
    u64 tx_va = U_HEAP + 100ull * PG;
    if (sys_mem_cap(src_s, SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1) return -1;
    static u8 pg[4096];
    memset(pg, 0, sizeof pg);
    struct cap_ipc_env *env = (struct cap_ipc_env *)pg;
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = op;
    env->src_dom_id = doms[src_s].dom_id;
    env->src_dom_gen = doms[src_s].dom_gen;
    env->arg3 = op_id;
    if (plen > 0 && pl) memcpy(pg + 72, pl, plen);
    if (!dom_copy_to_user(src_s, tx_va, pg, sizeof pg)) {
        (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, tx_va, 1);
        return -2;
    }
    u64 msg = ((u64)op) | ((u64)plen << 32) | ((u64)(op_id & 0x3fffu) << 48);
    u64 tok = 0;
    i64 sr = w1_call_send(src_s, ep_cap, msg, tx_va, 0, &tok);
    (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, tx_va, 1);
    if (sr != 0) return sr;
    u64 t0 = rdtsc(), lim = 2000ull * tsc_khz;
    while (rdtsc() - t0 < lim) {
        u64 rdx = 0, pva = 0, rtok = 0;
        i64 rep = w1_call_recv(src_s, &rdx, &pva, &rtok);
        if (rep == AOS_EAGAIN) {
            __asm__ volatile("sti; pause; cli" ::: "memory");
            continue;
        }
        if (rep < 0) return rep;
        u32 sdom = (u32)(rdx >> 32);
        if (rtok == tok && sdom == dst_dom) {
            if (out_err) *out_err = (u32)((rep >> 16) & 0xffffu);
            if (out_pva) *out_pva = pva;
            else if (pva) (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
            return rep;
        }
        if (pva) (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
    }
    return AOS_EAGAIN;
}

/* ---- Mode 134: NEG-3(c) Wave-2 Extension (SchedLock transitive-closure spawn cut vs Cut 1) ---- */
static _Noreturn void w2_test_neg3c_w2(void) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("neg3c_w2_blk", -1);
    test_start_smp_timer();

    int blk_s = test_wait_svc_ready(DOM_BLK_DRV, 3000);
    if (blk_s < 0) test_fail("neg3c_w2_blk_ready", -1);
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("neg3c_w2_files", -1);
    int files_s = test_wait_svc_ready(DOM_FILES, 3000);
    if (files_s < 0) test_fail("neg3c_w2_files_ready", -1);

    test_stop_smp_timer();
    u64 pool_before = test_count_free_pool();

    /* (i) Pause Cut 1 under SchedLock after marking ancestor blk_drv DS_DYING and BEFORE clearing
     * intermediate files->svc_ready, while spawn_from_snapshot(display) reaches the SchedLock
     * publication check: verify display is NOT published, returns AOS_ESTALE, and leaks 0 frames/caps. */
    g_test_spawn_saw_dying_before_inval = 0;
    g_test_spawn_cut1_kill_slot = blk_s;
    i64 rc1 = spawn_from_snapshot(DOM_DISPLAY, (int)init_s);
    g_test_spawn_cut1_kill_slot = -1;
    if (rc1 != AOS_ESTALE) test_fail("neg3c_w2_rc1", rc1);
    if (!g_test_spawn_saw_dying_before_inval) test_fail("neg3c_w2_pre_inval", 0);
    if (find_live_slot_by_dom_id(DOM_DISPLAY) >= 0) test_fail("neg3c_w2_pub1", 1);
    if (__atomic_load_n(&doms[files_s].svc_ready, __ATOMIC_SEQ_CST) != 0) test_fail("neg3c_w2_files_clr", 1);
    if (test_count_free_pool() != pool_before) test_fail("neg3c_w2_leak1", (i64)(pool_before - test_count_free_pool()));
    if (g64(caps_of(init_s), (u64)CAP_EP_DISPLAY * 32ull) != 0ull) test_fail("neg3c_w2_cap_leak", 1);

    /* (ii) Separate post-invalidation spawn attempt -> AOS_ESTALE with zero leaked frames/caps. */
    i64 rc2 = spawn_from_snapshot(DOM_DISPLAY, (int)init_s);
    if (rc2 != AOS_ESTALE) test_fail("neg3c_w2_rc2", rc2);
    if (find_live_slot_by_dom_id(DOM_DISPLAY) >= 0) test_fail("neg3c_w2_pub2", 1);
    if (test_count_free_pool() != pool_before) test_fail("neg3c_w2_leak2", (i64)(pool_before - test_count_free_pool()));

    while (capstone_reaper_step()) {
    }
    print("CAPSTONE_NEG3C_W2_OK cut1_race=1 saw_pre_inval=1 no_leak=1 post_inval=1\n");
    poweroff(0);
}

/* ---- Mode 141: NEG-4 Trusted Overlay Isolation & Normal Display Crash Emergency Takeover ---- */
static _Noreturn void w2_test_neg4_gpu(void) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("neg4_blk", -1);
    test_start_smp_timer();
    if (test_wait_svc_ready(DOM_BLK_DRV, 3000) < 0) test_fail("neg4_blk_rdy", -1);
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("neg4_files", -1);
    int files_s = test_wait_svc_ready(DOM_FILES, 3000);
    if (files_s < 0) test_fail("neg4_files_rdy", -1);
    if (spawn_from_snapshot(DOM_DISPLAY, (int)init_s) < 0) test_fail("neg4_disp", -1);
    int disp_s = test_wait_svc_ready(DOM_DISPLAY, 3000);
    if (disp_s < 0) test_fail("neg4_disp_rdy", -1);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);

    /* Sub-case B (live IPC): alien-pic submits OP_UI_SUBMIT_DL with overlapping rect (0,160,320,32) -> CAP_ERR_ARG. */
    u8 bad_dl[16];
    w2_p16(bad_dl, 0, 1u);
    w2_p16(bad_dl, 2, 0u);
    w2_p16(bad_dl, 4, 0u);
    w2_p16(bad_dl, 6, 160u);
    w2_p16(bad_dl, 8, 320u);
    w2_p16(bad_dl, 10, 32u);
    p32(bad_dl, 12, 0xffff0000u);

    /* Pre-fill G_DMA_GPU_OVL with a known canary pattern to verify client DLs do NOT touch rows 168..199. */
    u8 *ovl = (u8 *)(uintptr_t)G_DMA_GPU_OVL;
    for (u32 i = 0; i < VGPU_W * VGPU_OVL_H; ++i) p32(ovl, (u64)i * 4ull, 0xff00897bu);

    /* Sub-case B(i): ACCEPTED OP_UI_SUBMIT_DL touching y=167 (rows 160..167) -> CAP_ERR_OK, overlay 168..199 intact. */
    u8 ok_dl[16];
    w2_p16(ok_dl, 0, 1u);
    w2_p16(ok_dl, 2, 0u);
    w2_p16(ok_dl, 4, 0u);
    w2_p16(ok_dl, 6, 160u);
    w2_p16(ok_dl, 8, 320u);
    w2_p16(ok_dl, 10, 8u);
    p32(ok_dl, 12, 0xff106080u);
    u32 ok_dl_err = 0;
    if (w2_rpc_to_live(ap_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_SUBMIT_DL, ok_dl, sizeof ok_dl, 400ull, 0, &ok_dl_err) < 0)
        test_fail("neg4_ok_dl_rpc", -1);
    if (ok_dl_err != CAP_ERR_OK) test_fail("neg4_ok_dl_err", (i64)ok_dl_err);
    for (u32 i = 0; i < VGPU_W * VGPU_OVL_H; ++i)
        if (g32(ovl, (u64)i * 4ull) != 0xff00897bu) test_fail("neg4_ovl_clobber_ok", (i64)i);

    /* Sub-case B(ii): REJECTED OP_UI_SUBMIT_DL overlapping overlay (0,160,320,32) -> CAP_ERR_ARG, overlay intact. */
    u32 dl_err = 0;
    if (w2_rpc_to_live(ap_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_SUBMIT_DL, bad_dl, sizeof bad_dl, 401ull, 0, &dl_err) < 0)
        test_fail("neg4_dl_rpc", -1);
    if (dl_err != CAP_ERR_ARG) test_fail("neg4_dl_err", (i64)dl_err);
    for (u32 i = 0; i < VGPU_W * VGPU_OVL_H; ++i)
        if (g32(ovl, (u64)i * 4ull) != 0xff00897bu) test_fail("neg4_ovl_clobber", (i64)i);

    /* Stop APs so BSP has exclusive access to display/files/alien-pic slots for direct syscall & crash takeover tests. */
    test_stop_smp_timer();

    /* Sub-case A: alien-pic (6) calling SYS_GPU_COMMIT directly -> AOS_EPERM (both bands). */
    u64 ap_buf = U_HEAP + 100ull * PG;
    if (sys_mem_cap(ap_s, SYS_MEM_ALLOC_PAGES, ap_buf, 1) != 1) test_fail("neg4_ap_buf", -1);
    if (sys_gpu_commit(ap_s, CAP_GPU, 0, 0, 16ull | (16ull << 16), ap_buf) != AOS_EPERM) test_fail("neg4_sub_a0", -1);
    if (sys_gpu_commit(ap_s, CAP_GPU, 1, 0, 16ull | (16ull << 16), ap_buf) != AOS_EPERM) test_fail("neg4_sub_a1", -1);

    /* Sub-case B (kernel SYS_GPU_COMMIT): overlapping rect (0,160,320,32) AND non-zero upper-32-bit rect_xy -> AOS_EINVAL. */
    u64 disp_buf = U_HEAP + 100ull * PG;
    if (sys_mem_cap((unsigned)disp_s, SYS_MEM_ALLOC_PAGES, disp_buf, 10) != 10) test_fail("neg4_dbuf", -1);
    if (sys_gpu_commit((unsigned)disp_s, CAP_GPU, 0, 160ull << 16, 320ull | (32ull << 16), disp_buf) != AOS_EINVAL)
        test_fail("neg4_kern_ovl", -1);
    if (sys_gpu_commit((unsigned)disp_s, CAP_GPU, 0, (1ull << 32), 16ull | (16ull << 16), disp_buf) != AOS_EINVAL)
        test_fail("neg4_kern_hi32", -1);

    /* Sub-case C(i): Arm a consent ticket, then crash display (14) -> emergency takeover blanks 0..167,
     * paints red-amber banner into 168..199, bumps g_ev_m_gen, and cancels ARMED ticket (AOS_EREVOKED). */
    u64 d_va = U_HEAP + 112ull * PG;
    if (sys_mem_cap((unsigned)disp_s, SYS_MEM_ALLOC_PAGES, d_va, 1) != 1) test_fail("neg4_dva", -1);
    if (sys_cap32_op((unsigned)disp_s, CAP32_OP_SNAPSHOT_EGRESS, d_va, 0) != 0) test_fail("neg4_snap_eg", -1);
    struct egress_snapshot eg;
    if (!dom_copy_from_user((unsigned)disp_s, &eg, d_va, sizeof eg)) test_fail("neg4_eg_cp", -1);

    struct consent_ticket_req treq;
    memset(&treq, 0, sizeof treq);
    treq.req_dom_id = DOM_ALIEN_PIC;
    treq.owner_dom_id = DOM_FILES;
    treq.req_dom_gen = doms[ap_s].dom_gen;
    treq.space_id = 2ull;
    treq.obj_id = 1ull;
    treq.obj_ver = 1ull;
    treq.expiry_ms = (clock_ns() / 1000000ull) + 4000ull;
    treq.presented_egress_epoch = eg.egress_epoch;
    treq.obj_meta_epoch = 1u;
    treq.sink = 16u;
    treq.dest_ip = eg.dest_ip;
    treq.dest_port = eg.dest_port;
    treq.proto = eg.proto;
    treq.ev_m_gen = g_ev_m_gen;
    treq.picker_space_epoch = g_space_epoch[2];
    treq.photo_cid[0] = 0x5au;
    if (!dom_copy_to_user((unsigned)disp_s, d_va, &treq, sizeof treq)) test_fail("neg4_treq_cp", -1);
    i64 tid = sys_cap32_op((unsigned)disp_s, CAP32_OP_TICKET_CREATE, d_va, 0);
    if (tid <= 0) test_fail("neg4_ticket", tid);

    u32 ev_gen_before = g_ev_m_gen;
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)disp_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }

    if (g_ev_m_gen <= ev_gen_before) test_fail("neg4_evgen", (i64)g_ev_m_gen);
    if (capstone_display_quarantined()) test_fail("neg4_quar", 1);

    /* Verify pre-crash ARMED ticket is now cancelled -> files MINT fails AOS_EREVOKED. */
    u64 f_va = U_HEAP + 120ull * PG; /* above the Files working heap (U_HEAP + 16 .. 111 pages) */
    if (sys_mem_cap((unsigned)files_s, SYS_MEM_ALLOC_PAGES, f_va, 1) != 1) test_fail("neg4_fva", -1);
    struct cap32_mint_req mreq;
    memset(&mreq, 0, sizeof mreq);
    mreq.ticket_id = (u64)tid;
    mreq.dst_dom_id = DOM_ALIEN_PIC;
    mreq.obj_meta_epoch = 1u;
    mreq.dst_dom_gen = doms[ap_s].dom_gen;
    mreq.space_id = 2ull;
    mreq.obj_id = 1ull;
    mreq.obj_ver = 1ull;
    mreq.expiry_ms = treq.expiry_ms;
    mreq.sink = 16u;
    mreq.dest_ip = eg.dest_ip;
    mreq.photo_cid[0] = 0x5au;
    if (!dom_copy_to_user((unsigned)files_s, f_va, &mreq, sizeof mreq)) test_fail("neg4_mreq_cp", -1);
    i64 mrc = sys_cap32_op((unsigned)files_s, CAP32_OP_MINT, f_va, 0);
    if (mrc != AOS_EREVOKED) test_fail("neg4_mint_revoked", mrc);

    /* Verify in-guest scanout buffers: rows 0..167 black (0xff000000), rows 168..199 interior red-amber (0xffd32f2f). */
    const u8 *fb = (const u8 *)(uintptr_t)G_DMA_GPU_FB;
    for (u32 i = 0; i < VGPU_W * VGPU_CLIENT_H; ++i)
        if (g32(fb, (u64)i * 4ull) != 0xff000000u) test_fail("neg4_fb_blank", (i64)i);
    if (g32(ovl, (16ull * VGPU_W + 160ull) * 4ull) != 0xffd32f2fu) test_fail("neg4_ovl_banner", -1);

    print("CAPSTONE_NEG4_GPU_OK sub_a=1 sub_b_kern=1 sub_b_ipc=1 ovl_intact=1 emerg_takeover=1 ev_gen_bump=1 ticket_revoked=1\n");
    poweroff(0);
}

/* ---- Mode 142: NEG-4 Sub-case C(ii) Stalled GPUQ -> Bounded <= 500 ms Timeout + Terminal DISPLAY_QUARANTINED ---- */
static _Noreturn void w2_test_neg4_gpu_stall(void) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("neg4s_blk", -1);
    test_start_smp_timer();
    if (test_wait_svc_ready(DOM_BLK_DRV, 3000) < 0) test_fail("neg4s_blk_rdy", -1);
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("neg4s_files", -1);
    if (test_wait_svc_ready(DOM_FILES, 3000) < 0) test_fail("neg4s_files_rdy", -1);
    test_stop_smp_timer();

    unsigned disp_s = w1_spawn_parked(DOM_DISPLAY, (int)init_s);
    u64 t0 = clock_ns();
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(disp_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    u64 elapsed_ms = (clock_ns() - t0) / 1000000ull;

    if (!capstone_display_quarantined()) test_fail("neg4s_not_quar", 0);
    if (elapsed_ms < 450 || elapsed_ms > 550) test_fail("neg4s_elapsed", (i64)elapsed_ms);

    /* Subsequent GPU commits and emergency takeovers MUST fail closed with AOS_EIO. */
    unsigned disp2_s = w1_spawn_parked(DOM_DISPLAY, (int)init_s);
    u64 dbuf = U_HEAP + 100ull * PG;
    if (sys_mem_cap(disp2_s, SYS_MEM_ALLOC_PAGES, dbuf, 1) != 1) test_fail("neg4s_dbuf", -1);
    if (sys_gpu_commit(disp2_s, CAP_GPU, 0, 0, 16ull | (16ull << 16), dbuf) != AOS_EIO) test_fail("neg4s_post_commit", -1);
    if (capstone_gpu_emergency_takeover(500) != AOS_EIO) test_fail("neg4s_post_emerg", -1);

    test_spin_ms(250); /* allow stalled host VMM flush timer to drain cleanly before VM exit */
    print("CAPSTONE_NEG4_GPU_STALL_OK quarantined=1 post_eio=1 elapsed_ms=");
    num(elapsed_ms);
    print("\n");
    poweroff(0);
}

/* ---- Mode 151: NEG-5 Sub-case A & B (Cap32 one-shot consume, replay, live-slot refusal, ABA) ---- */
static _Noreturn void w2_test_neg5_cap32(void) {
    static u8 tbl[CAP32_LEN];
    memset(tbl, 0, sizeof tbl);
    i64 rf_oneshot = (i64)((u64)AOS_R_USE | ((u64)(CAP32_FLAG_LIVE | CAP32_FLAG_ONESHOT) << 32));
    i64 so0 = (i64)(0ull | ((u64)OBJ_CONSENT << 32));

    i64 h1 = cap32_mint(tbl, CAP32_LEN, objs, OBJS_LEN, so0, rf_oneshot);
    if (h1 < 0) test_fail("neg5a_mint1", h1);
    /* cap32_mint MUST refuse to overwrite live slot 0. */
    if (cap32_mint(tbl, CAP32_LEN, objs, OBJS_LEN, so0, rf_oneshot) != -1) test_fail("neg5a_live_overwrite", 1);
    /* First consume succeeds (1), replay fails (0). */
    if (cap32_check_consume(tbl, CAP32_LEN, objs, OBJS_LEN, h1, AOS_R_USE) != 1) test_fail("neg5a_consume1", 0);
    if (cap32_check_consume(tbl, CAP32_LEN, objs, OBJS_LEN, h1, AOS_R_USE) != 0) test_fail("neg5a_replay1", 1);
    /* Remint h1b in same slot 0 -> stale h1 replay fails (0), fresh h1b succeeds (1). */
    i64 h1b = cap32_mint(tbl, CAP32_LEN, objs, OBJS_LEN, so0, rf_oneshot);
    if (h1b < 0 || h1b == h1) test_fail("neg5b_remint", h1b);
    if (cap32_check_consume(tbl, CAP32_LEN, objs, OBJS_LEN, h1, AOS_R_USE) != 0) test_fail("neg5b_aba", 1);
    if (cap32_check_consume(tbl, CAP32_LEN, objs, OBJS_LEN, h1b, AOS_R_USE) != 1) test_fail("neg5b_consume2", 0);
    if (cap32_check_consume(tbl, CAP32_LEN, objs, OBJS_LEN, h1b, AOS_R_USE) != 0) test_fail("neg5b_replay2", 1);

    print("CAPSTONE_NEG5_CAP32_OK live_guard=1 oneshot=1 replay=1 aba=1 remint_ok=1\n");
    poweroff(0);
}

/* ---- Mode 152: NEG-5 Sub-case D (Owner-only mint, epochs, Space-2 mutation & crash reconcile, table-full) ---- */
static _Noreturn void w2_test_neg5_consent(void) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("neg5d_blk", -1);
    test_start_smp_timer();
    if (test_wait_svc_ready(DOM_BLK_DRV, 3000) < 0) test_fail("neg5d_blk_rdy", -1);
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("neg5d_files", -1);
    int files_s = test_wait_svc_ready(DOM_FILES, 3000);
    if (files_s < 0) test_fail("neg5d_files_rdy", -1);

    unsigned disp_s = w1_spawn_parked(DOM_DISPLAY, (int)init_s);
    /* Temporarily mark display ready so alien-pic can spawn parked too. */
    __atomic_store_n(&doms[disp_s].svc_ready, 1, __ATOMIC_SEQ_CST);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);

    /* 1. display positive OP_FS_PICKER_LIST on Space 2 returns even space_epoch + photo metadata. */
    u8 sid2[8];
    p64(sid2, 0, 2ull);
    u64 pva = 0;
    u32 perr = 0;
    if (w2_rpc_to_live(disp_s, CAP_EP_FILES, DOM_FILES, OP_FS_PICKER_LIST, sid2, 8, 501ull, &pva, &perr) < 0 ||
        perr != 0 || !pva)
        test_fail("neg5d_picker", (i64)perr);
    static u8 ppl[256];
    if (!dom_copy_from_user(disp_s, ppl, pva + 72, sizeof ppl)) test_fail("neg5d_picker_cp", -1);
    (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, pva, 1);
    u64 picker_ep = g64(ppl, 0);
    u32 pcnt = g32(ppl, 8);
    u64 obj_id = g64(ppl, 16);
    u64 obj_ver = g64(ppl, 24);
    u32 obj_meta_ep = g32(ppl, 44);
    u8 photo_cid[32];
    memcpy(photo_cid, ppl + 52, 32);
    if ((picker_ep & 1ull) != 0 || pcnt == 0 || obj_id == 0) test_fail("neg5d_picker_data", (i64)picker_ep);

    /* 2. display direct OP_FS_READ / OP_FS_LIST on Space 2 -> CAP_ERR_RIGHTS (3). */
    u8 rd_pl[22];
    p64(rd_pl, 0, 2ull);
    w2_p16(rd_pl, 8, 10u);
    w2_p16(rd_pl, 10, 0u);
    memcpy(rd_pl + 12, "sunset.ppm", 10);
    if (w2_rpc_to_live(disp_s, CAP_EP_FILES, DOM_FILES, OP_FS_READ, rd_pl, sizeof rd_pl, 502ull, 0, &perr) < 0 ||
        perr != CAP_ERR_RIGHTS)
        test_fail("neg5d_disp_read", (i64)perr);
    if (w2_rpc_to_live(disp_s, CAP_EP_FILES, DOM_FILES, OP_FS_LIST, sid2, 8, 503ull, 0, &perr) < 0 ||
        perr != CAP_ERR_RIGHTS)
        test_fail("neg5d_disp_list", (i64)perr);

    /* 3. alien-pic direct OP_FS_READ / OP_FS_LIST / OP_FS_STAT on Space 2 -> CAP_ERR_RIGHTS (3). */
    if (w2_rpc_to_live(ap_s, CAP_EP_FILES, DOM_FILES, OP_FS_READ, rd_pl, sizeof rd_pl, 504ull, 0, &perr) < 0 ||
        perr != CAP_ERR_RIGHTS)
        test_fail("neg5d_ap_read", (i64)perr);
    if (w2_rpc_to_live(ap_s, CAP_EP_FILES, DOM_FILES, OP_FS_LIST, sid2, 8, 505ull, 0, &perr) < 0 ||
        perr != CAP_ERR_RIGHTS)
        test_fail("neg5d_ap_list", (i64)perr);
    if (w2_rpc_to_live(ap_s, CAP_EP_FILES, DOM_FILES, OP_FS_STAT, rd_pl, sizeof rd_pl, 5051ull, 0, &perr) < 0 ||
        perr != CAP_ERR_RIGHTS)
        test_fail("neg5d_ap_stat", (i64)perr);

    /* 3b. Non-display/non-alien-pic caller (init, dom_id=2) direct OP_FS_READ on Space 2 -> CAP_ERR_RIGHTS (3). */
    if (w2_rpc_to_live(init_s, CAP_EP_FILES, DOM_FILES, OP_FS_READ, rd_pl, sizeof rd_pl, 5052ull, 0, &perr) < 0 ||
        perr != CAP_ERR_RIGHTS)
        test_fail("neg5d_init_read", (i64)perr);

    /* 4. While files holds SPACE_MUT_BEGIN(2) (odd): OP_FS_PICKER_LIST via live files fails CAP_ERR_STATE (7). */
    if (sys_cap32_op((unsigned)files_s, CAP32_OP_SPACE_MUT_BEGIN, 2ull, 0) < 0) test_fail("neg5d_mut_b0", -1);
    if (w2_rpc_to_live(disp_s, CAP_EP_FILES, DOM_FILES, OP_FS_PICKER_LIST, sid2, 8, 506ull, 0, &perr) < 0 ||
        perr != CAP_ERR_STATE)
        test_fail("neg5d_picker_odd", (i64)perr);

    /* Stop APs so BSP exclusively drives all kernel CAP32/SpaceEpoch/Cut-2 transitions below. */
    test_stop_smp_timer();

    u64 d_va = U_HEAP + 112ull * PG;
    u64 f_va = U_HEAP + 112ull * PG;
    if (sys_mem_cap(disp_s, SYS_MEM_ALLOC_PAGES, d_va, 1) != 1) test_fail("neg5d_dva", -1);
    if (sys_mem_cap((unsigned)files_s, SYS_MEM_ALLOC_PAGES, f_va, 1) != 1) test_fail("neg5d_fva", -1);

    /* End the odd mutation started in step 4 -> SpaceEpoch[2] advances from picker_ep to ep2 = picker_ep + 2. */
    i64 ep2 = sys_cap32_op((unsigned)files_s, CAP32_OP_SPACE_MUT_END, 2ull, 0);
    if (ep2 != (i64)(picker_ep + 2ull)) test_fail("neg5d_mut_e0", ep2);

    /* 5. Snapshot egress, verify TICKET_CREATE rejects expiry > confirm_ms + 5000, bump egress -> AOS_ESTALE. */
    if (sys_cap32_op(disp_s, CAP32_OP_SNAPSHOT_EGRESS, d_va, 0) != 0) test_fail("neg5d_snap_eg", -1);
    struct egress_snapshot eg;
    if (!dom_copy_from_user(disp_s, &eg, d_va, sizeof eg)) test_fail("neg5d_eg_cp", -1);

    struct consent_ticket_req treq;
    memset(&treq, 0, sizeof treq);
    treq.req_dom_id = DOM_ALIEN_PIC;
    treq.owner_dom_id = DOM_FILES;
    treq.req_dom_gen = doms[ap_s].dom_gen;
    treq.space_id = 2ull;
    treq.obj_id = obj_id;
    treq.obj_ver = obj_ver;
    treq.expiry_ms = (clock_ns() / 1000000ull) + 6000ull; /* > confirm_ms + 5000 -> AOS_EINVAL */
    treq.presented_egress_epoch = eg.egress_epoch;
    treq.obj_meta_epoch = obj_meta_ep;
    treq.sink = 16u;
    treq.dest_ip = eg.dest_ip;
    treq.dest_port = eg.dest_port;
    treq.proto = eg.proto;
    treq.ev_m_gen = g_ev_m_gen;
    treq.picker_space_epoch = (u64)ep2;
    memcpy(treq.photo_cid, photo_cid, 32);

    if (!dom_copy_to_user(disp_s, d_va, &treq, sizeof treq)) test_fail("neg5d_tc_exp", -1);
    if (sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0) != AOS_EINVAL) test_fail("neg5d_exp_einval", -1);
    treq.expiry_ms = (clock_ns() / 1000000ull) + 4000ull;

    g_live_egress_epoch++;
    if (!dom_copy_to_user(disp_s, d_va, &treq, sizeof treq)) test_fail("neg5d_tc_eg", -1);
    if (sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0) != AOS_ESTALE) test_fail("neg5d_eg_stale", -1);
    treq.presented_egress_epoch = g_live_egress_epoch;

    /* 7. Completed Space-2 mutation between OP_FS_PICKER_LIST (picker_ep) and TICKET_CREATE -> AOS_ESTALE. */
    treq.picker_space_epoch = picker_ep;
    if (!dom_copy_to_user(disp_s, d_va, &treq, sizeof treq)) test_fail("neg5d_tc_sp", -1);
    if (sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0) != AOS_ESTALE) test_fail("neg5d_mut_stale", -1);
    treq.picker_space_epoch = (u64)ep2;

    /* 8. Arm valid ticket tid_hold: pass VALID mreq from display -> AOS_EPERM, then mint SAME tid_hold from files!
     * Also verify CAP32_OP_REVOKE rejects display, rejects wrong gen (AOS_EREVOKED), and accepts exact (slot, gen). */
    if (!dom_copy_to_user(disp_s, d_va, &treq, sizeof treq)) test_fail("neg5d_tc_ok0", -1);
    i64 tid_hold = sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0);
    if (tid_hold <= 0) test_fail("neg5d_tid_hold", tid_hold);

    struct cap32_mint_req mreq;
    memset(&mreq, 0, sizeof mreq);
    mreq.ticket_id = (u64)tid_hold;
    mreq.dst_dom_id = DOM_ALIEN_PIC;
    mreq.obj_meta_epoch = obj_meta_ep;
    mreq.dst_dom_gen = doms[ap_s].dom_gen;
    mreq.space_id = 2ull;
    mreq.obj_id = obj_id;
    mreq.obj_ver = obj_ver;
    mreq.expiry_ms = treq.expiry_ms;
    mreq.sink = 16u;
    mreq.dest_ip = eg.dest_ip;
    memcpy(mreq.photo_cid, photo_cid, 32);

    if (!dom_copy_to_user(disp_s, d_va, &mreq, sizeof mreq)) test_fail("neg5d_dm_cp", -1);
    if (sys_cap32_op(disp_s, CAP32_OP_MINT, d_va, 0) != AOS_EPERM) test_fail("neg5d_disp_mint", -1);

    if (!dom_copy_to_user((unsigned)files_s, f_va, &mreq, sizeof mreq)) test_fail("neg5d_fm_cp", -1);
    i64 h_hold = sys_cap32_op((unsigned)files_s, CAP32_OP_MINT, f_va, 0);
    if (h_hold < 0) test_fail("neg5d_files_mint_hold", h_hold);
    if (sys_cap32_op(disp_s, CAP32_OP_REVOKE, (u64)h_hold, 0) != AOS_EPERM) test_fail("neg5d_rev_disp", -1);
    if (sys_cap32_op((unsigned)files_s, CAP32_OP_REVOKE, (u64)h_hold + (1ull << 32), 0) != AOS_EREVOKED)
        test_fail("neg5d_rev_badgen", -1);
    if (sys_cap32_op((unsigned)files_s, CAP32_OP_REVOKE, (u64)h_hold, 0) != 0) test_fail("neg5d_rev_ok", -1);

    /* Arm tid_hold2, then SPACE_MUT_BEGIN(2) -> TICKET_CREATE & MINT both fail AOS_EAGAIN. */
    if (!dom_copy_to_user(disp_s, d_va, &treq, sizeof treq)) test_fail("neg5d_tc_ok1", -1);
    i64 tid_hold2 = sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0);
    if (tid_hold2 <= 0) test_fail("neg5d_tid_hold2", tid_hold2);
    if (sys_cap32_op((unsigned)files_s, CAP32_OP_SPACE_MUT_BEGIN, 2ull, 0) != ep2 + 1) test_fail("neg5d_mut_b1", -1);
    if (sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0) != AOS_EAGAIN) test_fail("neg5d_tc_odd", -1);

    mreq.ticket_id = (u64)tid_hold2;
    if (!dom_copy_to_user((unsigned)files_s, f_va, &mreq, sizeof mreq)) test_fail("neg5d_mr_odd", -1);
    if (sys_cap32_op((unsigned)files_s, CAP32_OP_MINT, f_va, 0) != AOS_EAGAIN) test_fail("neg5d_mint_odd", -1);

    /* 9. files dies while SpaceEpoch[2] is odd -> Cut 2 leaves SpaceEpoch[2] odd + g_space_needs_reconcile[2] = 1. */
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)files_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    if ((g_space_epoch[2] & 1ull) == 0 || !g_space_needs_reconcile[2]) test_fail("neg5d_crash_odd", (i64)g_space_epoch[2]);
    if (sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0) != AOS_EAGAIN) test_fail("neg5d_tc_rec", -1);

    /* Files death latched the kernel store fence over all three Spaces. A parked replacement that never becomes ready
     * cannot END (not the owner) and cannot even stage RECOVER before its recovery flush settles the device frontier;
     * only the live replacement's verified recovery flush, replay and SYS_SVC_READY reopen every Space at a fresh even
     * epoch. */
    unsigned files_p = w1_spawn_parked(DOM_FILES, (int)init_s);
    if (sys_cap32_op(files_p, CAP32_OP_SPACE_MUT_END, 2ull, 0) != AOS_EPERM) test_fail("neg5d_end_eperm", -1);
    if (sys_cap32_op(files_p, CAP32_OP_SPACE_MUT_RECOVER, CAP32_SPACES_ALL, 0) != AOS_EAGAIN)
        test_fail("neg5d_recover_unsettled", -1);
    if ((g_space_epoch[2] & 1ull) == 0 || !g_space_needs_reconcile[2] || !g_afs_fence) test_fail("neg5d_partial_open", -1);
    if (sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0) != AOS_EAGAIN) test_fail("neg5d_tc_staged", -1);
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(files_p, END_KILLED, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    test_start_smp_timer();
    while (capstone_reaper_step()) {
    }
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("neg5d_files2", -1);
    int files2_live = test_wait_svc_ready(DOM_FILES, 5000);
    test_stop_smp_timer();
    if (files2_live < 0) test_fail("neg5d_files2_rdy", -1);
    unsigned files2_s = (unsigned)files2_live;
    u64 f2_va = U_HEAP + 112ull * PG;
    if (sys_mem_cap(files2_s, SYS_MEM_ALLOC_PAGES, f2_va, 1) != 1) test_fail("neg5d_f2va", -1);
    i64 ep_rec = (i64)g_space_epoch[2];
    if (ep_rec <= ep2 || (ep_rec & 1) != 0 || g_space_needs_reconcile[2] || g_afs_fence) test_fail("neg5d_recover", ep_rec);
    if (sys_cap32_op(files2_s, CAP32_OP_SPACE_MUT_END, 2ull, 0) != AOS_EINVAL) test_fail("neg5d_end_even", -1);

    /* Pre-crash picker_space_epoch (ep2) fails AOS_ESTALE; fresh ep_rec succeeds! */
    treq.picker_space_epoch = (u64)ep2;
    if (!dom_copy_to_user(disp_s, d_va, &treq, sizeof treq)) test_fail("neg5d_tc_pre", -1);
    if (sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0) != AOS_ESTALE) test_fail("neg5d_pre_stale", -1);

    treq.expiry_ms = (clock_ns() / 1000000ull) + 4000ull;
    treq.picker_space_epoch = (u64)ep_rec;
    if (!dom_copy_to_user(disp_s, d_va, &treq, sizeof treq)) test_fail("neg5d_tc_rec2", -1);
    i64 tid_ok = sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0);
    if (tid_ok <= 0) test_fail("neg5d_tid_ok", tid_ok);

    /* 10. Mismatched mint_req fields (photo_cid, obj_ver, obj_meta_epoch, dst_dom_gen) & owner_dom_id != caller. */
    mreq.ticket_id = (u64)tid_ok;
    mreq.expiry_ms = treq.expiry_ms;
    /* Verify CAP32_OP_MINT rejects a ticket whose owner_dom_id != caller (DOM_FILES). */
    for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i) {
        if (g_consent_tickets[i].state == CTICKET_ARMED && g_consent_tickets[i].ticket_id == (u64)tid_ok) {
            g_consent_tickets[i].owner_dom_id = DOM_DISPLAY;
            if (!dom_copy_to_user(files2_s, f2_va, &mreq, sizeof mreq)) test_fail("neg5d_bm0", -1);
            if (sys_cap32_op(files2_s, CAP32_OP_MINT, f2_va, 0) != AOS_EPERM) test_fail("neg5d_bad_owner", -1);
            g_consent_tickets[i].owner_dom_id = DOM_FILES;
            break;
        }
    }
    struct cap32_mint_req bad = mreq;
    bad.photo_cid[0] ^= 0xffu;
    if (!dom_copy_to_user(files2_s, f2_va, &bad, sizeof bad)) test_fail("neg5d_bm1", -1);
    i64 r1 = sys_cap32_op(files2_s, CAP32_OP_MINT, f2_va, 0);
    if (r1 != AOS_EPERM && r1 != AOS_ESTALE) test_fail("neg5d_bad_cid", r1);

    bad = mreq;
    bad.obj_ver = obj_ver + 1;
    if (!dom_copy_to_user(files2_s, f2_va, &bad, sizeof bad)) test_fail("neg5d_bm2", -1);
    i64 r2 = sys_cap32_op(files2_s, CAP32_OP_MINT, f2_va, 0);
    if (r2 != AOS_EPERM && r2 != AOS_ESTALE) test_fail("neg5d_bad_ver", r2);

    bad = mreq;
    bad.obj_meta_epoch = obj_meta_ep + 1;
    if (!dom_copy_to_user(files2_s, f2_va, &bad, sizeof bad)) test_fail("neg5d_bm3", -1);
    if (sys_cap32_op(files2_s, CAP32_OP_MINT, f2_va, 0) != AOS_ESTALE) test_fail("neg5d_bad_mep", -1);

    bad = mreq;
    bad.dst_dom_gen = doms[ap_s].dom_gen + 77;
    if (!dom_copy_to_user(files2_s, f2_va, &bad, sizeof bad)) test_fail("neg5d_bm4", -1);
    i64 r4 = sys_cap32_op(files2_s, CAP32_OP_MINT, f2_va, 0);
    if (r4 != AOS_EPERM && r4 != AOS_ESTALE) test_fail("neg5d_bad_dgen", r4);

    /* 11. Full + generation-saturated Cap32 table -> MINT fails AOS_ENOMEM leaving ticket ARMED;
     * freeing one slot then lets MINT succeed on the SAME ticket! */
    memset(g_cap32_tbl, 0, sizeof g_cap32_tbl);
    i64 rf_live = (i64)((u64)AOS_R_USE | ((u64)(CAP32_FLAG_LIVE | CAP32_FLAG_ONESHOT) << 32));
    for (unsigned s = 0; s < 31; ++s) {
        if (cap32_mint(g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN, (i64)((u64)s | ((u64)OBJ_CONSENT << 32)), rf_live) < 0)
            test_fail("neg5d_fill", (i64)s);
    }
    /* Slot 31: not live, but generation-saturated (2147483647) -> must be skipped! */
    p32(g_cap32_tbl, 31ull * 32ull + 20ull, 2147483647u);

    if (!dom_copy_to_user(files2_s, f2_va, &mreq, sizeof mreq)) test_fail("neg5d_full_cp", -1);
    if (sys_cap32_op(files2_s, CAP32_OP_MINT, f2_va, 0) != AOS_ENOMEM) test_fail("neg5d_full_enomem", -1);

    /* Free slot 0 and retry MINT on the SAME tid_ok -> must succeed! */
    (void)cap32_revoke_slot(g_cap32_tbl, CAP32_LEN, 0);
    i64 h_ok = sys_cap32_op(files2_s, CAP32_OP_MINT, f2_va, 0);
    if (h_ok < 0 || (h_ok & 0xffffffffll) != 0) test_fail("neg5d_retry_ok", h_ok);

    /* 12. Kill display mid-SYS_INP_RECV wait (with expired stale deadline), respawn display, trigger real
     * VMM input delivery via client GPU commit, and verify fresh blocking SYS_INP_RECV returns 0 (not EIO). */
    struct cap_inp_event dummy_ev;
    u64 arm_srf = 0;
    if (capstone_inp_arm_wait(disp_s, &dummy_ev, &arm_srf) == 0) spin_unlock_irqrestore(&sched_lock, arm_srf);
    doms[disp_s].inp_restarted = 1;
    __atomic_store_n(&doms[disp_s].inp_deadline_ns, clock_ns() - 1000ull, __ATOMIC_RELEASE);
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(disp_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    __atomic_store_n(&doms[files2_s].svc_ready, 1, __ATOMIC_SEQ_CST);
    unsigned disp2_s = w1_spawn_parked(DOM_DISPLAY, (int)init_s);
    if (doms[disp2_s].inp_wait != 0 || doms[disp2_s].inp_deadline_ns != 0 || doms[disp2_s].inp_restarted != 0)
        test_fail("neg5d_inp_dirty", 1);
    u64 d2_va = U_HEAP + 112ull * PG;
    if (sys_mem_cap(disp2_s, SYS_MEM_ALLOC_PAGES, d2_va, 1) != 1) test_fail("neg5d_d2va", -1);
    if (sys_gpu_commit(disp2_s, CAP_GPU, 0, 0, 16ull | (16ull << 16), d2_va) != 0) test_fail("neg5d_d2gpu", -1);
    u64 tw0 = rdtsc();
    int inp_ok = 0;
    while (rdtsc() - tw0 < 500ull * tsc_khz) {
        __asm__ volatile("sti; pause; cli" ::: "memory");
        u64 fake_f[24];
        memset(fake_f, 0, sizeof fake_f);
        fake_f[F_RDI] = CAP_INP;
        fake_f[F_RSI] = d2_va;
        fake_f[F_RDX] = 1ull; /* blocking SYS_INP_RECV */
        int sw = sys_inp_recv(disp2_s, 0, fake_f);
        if (sw == 0 && (i64)fake_f[F_RAX] == 0) {
            struct cap_inp_event got_ev;
            if (dom_copy_from_user(disp2_s, &got_ev, d2_va, sizeof got_ev) && got_ev.type == 1u && got_ev.code == 18u) {
                inp_ok = 1;
                break;
            }
        }
        if (sw == 0 && (i64)fake_f[F_RAX] == AOS_EIO) test_fail("neg5d_inp_stale_eio", AOS_EIO);
    }
    if (!inp_ok) test_fail("neg5d_inp_recv", 0);

    /* 13. W23A Regression (e): Respawned display queries fresh g_ev_m_gen via SNAPSHOT_EGRESS & mints consent. */
    if (sys_cap32_op(disp2_s, CAP32_OP_SNAPSHOT_EGRESS, d2_va, 0) != 0) test_fail("w23a_eg_snap", -1);
    struct egress_snapshot eg_snap;
    if (!dom_copy_from_user(disp2_s, &eg_snap, d2_va, sizeof eg_snap)) test_fail("w23a_eg_copy", -1);
    if (eg_snap.ev_m_gen != g_ev_m_gen || eg_snap.ev_m_gen < 2u) test_fail("w23a_ev_m_gen", (i64)eg_snap.ev_m_gen);

    /* 14. W23A Regression (b): dest_port==0 rejected + expired ConsentTicket & Cap32 handle pool reclamation. */
    struct consent_ticket_req treq_b;
    memset(&treq_b, 0, sizeof treq_b);
    treq_b.req_dom_id = DOM_ALIEN_PIC;
    treq_b.owner_dom_id = DOM_FILES;
    treq_b.req_dom_gen = doms[ap_s].dom_gen;
    treq_b.space_id = 2u;
    treq_b.obj_id = 1u;
    treq_b.obj_ver = 1u;
    treq_b.obj_meta_epoch = 1u;
    treq_b.expiry_ms = clock_ns() / 1000000ull + 2000ull;
    treq_b.presented_egress_epoch = eg_snap.egress_epoch;
    treq_b.picker_space_epoch = g_space_epoch[2];
    treq_b.sink = 16u;
    treq_b.dest_ip = eg_snap.dest_ip;
    treq_b.dest_port = 0u; /* invalid */
    treq_b.proto = 17u;
    treq_b.ev_m_gen = eg_snap.ev_m_gen;
    if (!dom_copy_to_user(disp2_s, d2_va, &treq_b, sizeof treq_b)) test_fail("w23a_treq0_cp", -1);
    if (sys_cap32_op(disp2_s, CAP32_OP_TICKET_CREATE, d2_va, 0) != AOS_EINVAL) test_fail("w23a_dport0", -1);

    /* Fill all CONSENT_TICKET_CAP slots with expired armed tickets -> sweep must reclaim one! */
    u64 prf_b = spin_lock_irqsave(&permit_lock);
    for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i) {
        g_consent_tickets[i].state = CTICKET_ARMED;
        g_consent_tickets[i].expiry_ms = 1ull;
    }
    spin_unlock_irqrestore(&permit_lock, prf_b);
    treq_b.dest_port = eg_snap.dest_port;
    if (!dom_copy_to_user(disp2_s, d2_va, &treq_b, sizeof treq_b)) test_fail("w23a_treq1_cp", -1);
    i64 tid_b = sys_cap32_op(disp2_s, CAP32_OP_TICKET_CREATE, d2_va, 0);
    if (tid_b <= 0) test_fail("w23a_tk_sweep", tid_b);

    /* Fill all 32 Cap32 slots with expired live handles -> MINT sweep must reclaim one! */
    prf_b = spin_lock_irqsave(&permit_lock);
    for (unsigned s = 0; s < 32; ++s) {
        if ((rd_u16(g_cap32_tbl, (u64)s * 32ull + 26ull) & CAP32_FLAG_LIVE) == 0) {
            (void)cap32_mint(g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN,
                             (i64)((u64)s | ((u64)OBJ_CONSENT << 32)),
                             (i64)((u64)AOS_R_USE | ((u64)(CAP32_FLAG_LIVE | CAP32_FLAG_ONESHOT) << 32)));
        }
        g_consent_bind[s].active = 1;
        g_consent_bind[s].expiry_ms = 1ull;
    }
    spin_unlock_irqrestore(&permit_lock, prf_b);
    struct cap32_mint_req mreq_b;
    memset(&mreq_b, 0, sizeof mreq_b);
    mreq_b.ticket_id = (u64)tid_b;
    mreq_b.dst_dom_id = DOM_ALIEN_PIC;
    mreq_b.dst_dom_gen = doms[ap_s].dom_gen;
    mreq_b.space_id = 2u;
    mreq_b.obj_id = 1u;
    mreq_b.obj_ver = 1u;
    mreq_b.obj_meta_epoch = 1u;
    mreq_b.expiry_ms = treq_b.expiry_ms;
    mreq_b.sink = 16u;
    mreq_b.dest_ip = eg_snap.dest_ip;
    if (!dom_copy_to_user(files2_s, f2_va, &mreq_b, sizeof mreq_b)) test_fail("w23a_mreq_cp", -1);
    i64 h_b = sys_cap32_op(files2_s, CAP32_OP_MINT, f2_va, 0);
    if (h_b < 0) test_fail("w23a_cap32_sweep", h_b);

    print("CAPSTONE_NEG5_CONSENT_OK picker=1 rights=1 owner_mint=1 egress_stale=1 mut_stale=1 odd_block=1 crash_reconcile=1 mismatch=1 table_full=1 inp_respawn=1\n");
    poweroff(0);
}

/* ---- Mode 153: NEG-5 Sub-case F (Missing/replayed/wrong-gen/stale-TTL Root 10 gesture -> Root 12 denial) ---- */
static _Noreturn void w2_test_neg5_nogesture(void) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("neg5f_blk", -1);
    test_start_smp_timer();
    if (test_wait_svc_ready(DOM_BLK_DRV, 3000) < 0) test_fail("neg5f_blk_rdy", -1);
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("neg5f_files", -1);
    if (test_wait_svc_ready(DOM_FILES, 3000) < 0) test_fail("neg5f_files_rdy", -1);
    if (spawn_from_snapshot(DOM_DISPLAY, (int)init_s) < 0) test_fail("neg5f_disp", -1);
    if (test_wait_svc_ready(DOM_DISPLAY, 3000) < 0) test_fail("neg5f_disp_rdy", -1);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);

    /* Explicit initial-zero overlay check BEFORE any RPC. */
    const u8 *ovl = (const u8 *)(uintptr_t)G_DMA_GPU_OVL;
    for (u32 i = 0; i < VGPU_W * VGPU_OVL_H; ++i)
        if (g32(ovl, (u64)i * 4ull) != 0u) test_fail("neg5f_init_ovl", (i64)i);

    u8 creq[20];
    memset(creq, 0, sizeof creq);
    p32(creq, 8, 16u);
    p32(creq, 12, 0x0a2a0001u);
    w2_p16(creq, 16, 4242u);
    w2_p16(creq, 18, 17u);

    /* (1) Zero gesture_tok_id -> CAP_ERR_PERM. */
    u32 err0 = 0;
    if (w2_rpc_to_live(ap_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_CONSENT_REQ, creq, sizeof creq, 551ull, 0, &err0) < 0 ||
        err0 != CAP_ERR_PERM)
        test_fail("neg5f_zero_tok", (i64)err0);

    /* (2) Forged non-zero gesture_tok_id -> CAP_ERR_PERM. */
    p64(creq, 0, 0xdeadbeefull);
    u32 err1 = 0;
    if (w2_rpc_to_live(ap_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_CONSENT_REQ, creq, sizeof creq, 552ull, 0, &err1) < 0 ||
        err1 != CAP_ERR_PERM)
        test_fail("neg5f_forged_tok", (i64)err1);

    /* Helper payloads for client DL and blocking OP_UI_POLL_GESTURE. */
    u8 dl_ok[16];
    w2_p16(dl_ok, 0, 1u);
    w2_p16(dl_ok, 2, 0u);
    w2_p16(dl_ok, 4, 0u);
    w2_p16(dl_ok, 6, 0u);
    w2_p16(dl_ok, 8, 16u);
    w2_p16(dl_ok, 10, 16u);
    p32(dl_ok, 12, 0xff106080u);
    u8 poll_pl[8];
    p32(poll_pl, 0, 1u);
    p32(poll_pl, 4, 0u);

    /* (3) Real KEY_E gesture token #1 -> replay twice (1st bad-sink consumes token, 2nd replay denied). */
    u32 derr = 0;
    if (w2_rpc_to_live(ap_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_SUBMIT_DL, dl_ok, sizeof dl_ok, 553ull, 0, &derr) < 0 ||
        derr != CAP_ERR_OK)
        test_fail("neg5f_dl1", (i64)derr);
    u64 gpva = 0;
    u32 gerr = 0;
    if (w2_rpc_to_live(ap_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_POLL_GESTURE, poll_pl, 8, 554ull, &gpva, &gerr) < 0 ||
        gerr != CAP_ERR_OK || !gpva)
        test_fail("neg5f_poll1", (i64)gerr);
    u8 gbuf[16];
    if (!dom_copy_from_user(ap_s, gbuf, gpva + 72, 16)) test_fail("neg5f_gcp1", -1);
    (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, gpva, 1);
    u64 gtok1 = g64(gbuf, 0);
    if (gtok1 == 0) test_fail("neg5f_gtok1", 0);

    p64(creq, 0, gtok1);
    p32(creq, 8, 99u);
    if (w2_rpc_to_live(ap_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_CONSENT_REQ, creq, sizeof creq, 555ull, 0, &err1) < 0 ||
        err1 != CAP_ERR_PERM)
        test_fail("neg5f_rep1", (i64)err1);
    p32(creq, 8, 16u);
    if (w2_rpc_to_live(ap_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_CONSENT_REQ, creq, sizeof creq, 556ull, 0, &err1) < 0 ||
        err1 != CAP_ERR_PERM)
        test_fail("neg5f_rep2", (i64)err1);

    /* (4) Real KEY_E gesture token #2 -> kill ap_s & respawn ap2_s (new dom_gen) -> ap2_s SUBMIT_DL moves focus
     *     to ap2_s's new generation (Group 2 is harmless KEY_A, so no new gesture token is minted), then ap2_s tries
     *     to redeem gtok2 minted for gen N -> denied strictly by Finding-1's generation/focus-change guard! */
    if (w2_rpc_to_live(ap_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_SUBMIT_DL, dl_ok, sizeof dl_ok, 557ull, 0, &derr) < 0 ||
        derr != CAP_ERR_OK)
        test_fail("neg5f_dl2", (i64)derr);
    gpva = 0;
    if (w2_rpc_to_live(ap_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_POLL_GESTURE, poll_pl, 8, 558ull, &gpva, &gerr) < 0 ||
        gerr != CAP_ERR_OK || !gpva)
        test_fail("neg5f_poll2", (i64)gerr);
    if (!dom_copy_from_user(ap_s, gbuf, gpva + 72, 16)) test_fail("neg5f_gcp2", -1);
    (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, gpva, 1);
    u64 gtok2 = g64(gbuf, 0);
    if (gtok2 <= gtok1) test_fail("neg5f_gtok2", (i64)gtok2);

    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(ap_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    unsigned ap2_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    if (w2_rpc_to_live(ap2_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_SUBMIT_DL, dl_ok, sizeof dl_ok, 559ull, 0, &derr) < 0 ||
        derr != CAP_ERR_OK)
        test_fail("neg5f_dl2_refocus", (i64)derr);
    p64(creq, 0, gtok2);
    if (w2_rpc_to_live(ap2_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_CONSENT_REQ, creq, sizeof creq, 560ull, 0, &err1) < 0 ||
        err1 != CAP_ERR_PERM)
        test_fail("neg5f_wrong_gen", (i64)err1);

    /* (5) Real KEY_E gesture token #3 -> wait > GESTURE_TTL_MS (5000 ms) -> stale TTL denied! */
    if (w2_rpc_to_live(ap2_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_SUBMIT_DL, dl_ok, sizeof dl_ok, 561ull, 0, &derr) < 0 ||
        derr != CAP_ERR_OK)
        test_fail("neg5f_dl3", (i64)derr);
    gpva = 0;
    if (w2_rpc_to_live(ap2_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_POLL_GESTURE, poll_pl, 8, 562ull, &gpva, &gerr) < 0 ||
        gerr != CAP_ERR_OK || !gpva)
        test_fail("neg5f_poll3", (i64)gerr);
    if (!dom_copy_from_user(ap2_s, gbuf, gpva + 72, 16)) test_fail("neg5f_gcp3", -1);
    (void)sys_mem_cap(ap2_s, SYS_MEM_UNMAP, gpva, 1);
    u64 gtok3 = g64(gbuf, 0);
    if (gtok3 <= gtok2) test_fail("neg5f_gtok3", (i64)gtok3);

    test_spin_ms(5100);
    p64(creq, 0, gtok3);
    if (w2_rpc_to_live(ap2_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_CONSENT_REQ, creq, sizeof creq, 563ull, 0, &err1) < 0 ||
        err1 != CAP_ERR_PERM)
        test_fail("neg5f_stale_ttl", (i64)err1);

    /* (6) Real KEY_E gesture token #4 -> inject kernel input ring overflow -> redemption denied! */
    if (w2_rpc_to_live(ap2_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_SUBMIT_DL, dl_ok, sizeof dl_ok, 564ull, 0, &derr) < 0 ||
        derr != CAP_ERR_OK)
        test_fail("neg5f_dl4", (i64)derr);
    gpva = 0;
    if (w2_rpc_to_live(ap2_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_POLL_GESTURE, poll_pl, 8, 565ull, &gpva, &gerr) < 0 ||
        gerr != CAP_ERR_OK || !gpva)
        test_fail("neg5f_poll4", (i64)gerr);
    if (!dom_copy_from_user(ap2_s, gbuf, gpva + 72, 16)) test_fail("neg5f_gcp4", -1);
    (void)sys_mem_cap(ap2_s, SYS_MEM_UNMAP, gpva, 1);
    u64 gtok4 = g64(gbuf, 0);
    if (gtok4 <= gtok3) test_fail("neg5f_gtok4", (i64)gtok4);

    capstone_inp_test_inject_overflow();
    p64(creq, 0, gtok4);
    if (w2_rpc_to_live(ap2_s, CAP_EP_DISPLAY, DOM_DISPLAY, OP_UI_CONSENT_REQ, creq, sizeof creq, 566ull, 0, &err1) < 0 ||
        err1 != CAP_ERR_PERM)
        test_fail("neg5f_overflow", (i64)err1);

    test_stop_smp_timer();
    /* Verify zero overlay pixels were painted into G_DMA_GPU_OVL across all denied attempts. */
    for (u32 i = 0; i < VGPU_W * VGPU_OVL_H; ++i)
        if (g32(ovl, (u64)i * 4ull) != 0u) test_fail("neg5f_ovl_nonzero", (i64)i);

    print("CAPSTONE_NEG5_NOGESTURE_OK init_zero=1 zero_tok=1 forged_tok=1 replay=1 wrong_gen=1 stale_ttl=1 overflow=1 zero_ovl=1\n");
    poweroff(0);
}

static _Noreturn void capstone_run_w2_test(u64 mode) {
    if (mode == 134) w2_test_neg3c_w2();
    if (mode == 141) w2_test_neg4_gpu();
    if (mode == 142) w2_test_neg4_gpu_stall();
    if (mode == 151) w2_test_neg5_cap32();
    if (mode == 152) w2_test_neg5_consent();
    if (mode == 153) w2_test_neg5_nogesture();
    test_fail("unknown_w2_mode", (i64)mode);
}
