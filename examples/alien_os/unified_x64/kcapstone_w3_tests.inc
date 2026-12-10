/* AlienOS Capstone Wave-3 live 4-vCPU KVM adversarial test hooks (included by kcapstone.c
 * ONLY under #ifdef CAPSTONE_W1_TESTS so release unified.elf has ZERO test symbols).
 * Covers:
 *   Mode 154 (neg5c_net):   NEG-5 over 0x0301, NEG-5C (alien-ai live + wrong-gen anti-oracle), 0x0302 ERR_NOSYS
 *   Mode 161 (neg6_ssrf):   NEG-6A (169.254.169.254, 127.0.0.1, 192.168.1.50), NEG-6B (alien-ai stage=zone + witness)
 *   Mode 162 (neg6_cls2):   NEG-6C (secret.ppm conf_cls=2 pre-burn provenance merge + denial + h live + epoch mismatch)
 *   Mode 177 (neg7_net):    NEG-7A/B/C + full Wave-3 NEG-7D NetBroker contracts & races
 *   Mode 178 (neg7_silent): Silent-RX peer timeout + R14-03(b) PEER prov merge + vdev_reset refund + fresh retry
 *   Mode 179 (neg7_txhold): Withheld TX completion NB_DRAINING credit retention + post-retirement recovery
 *   Mode 184 (neg8_nic):    wave3_net_pool_contention_test + nic_drv V3 zero-DMA + K18 + slot SM + Cut-2 close
 *   Mode 191 (neg9_smp):    4-vCPU crash/kill/reclaim/respawn + blk_drv respawn/rebind + lazy-move race + persistence */

#define W3_NB_STAGE_ZONE 1u
#define W3_NB_STAGE_GRANT 2u
#define W3_NB_STAGE_OWNER 3u
#define W3_NB_STAGE_PROV 4u
#define W3_NB_STAGE_EPOCH 5u
#define W3_NB_STAGE_CAP32 6u
#define W3_NB_STAGE_LIMIT 7u

static i64 w3_rpc_env(unsigned src_s, u64 ep_cap, u32 expect_src, u16 op, u64 cap32_h, const u8 *pl, u16 plen,
                      u64 op_id, u64 *out_pva, u32 *out_err, u64 *out_outcome, u64 *out_stage, u64 timeout_ms) {
    if (out_pva) *out_pva = 0;
    if (out_err) *out_err = 0xffffu;
    if (out_outcome) *out_outcome = 0xffffu;
    if (out_stage) *out_stage = 0xffffu;

    u64 tx_va = U_HEAP + 102ull * PG;
    (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, tx_va, 1);
    if (sys_mem_cap(src_s, SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1) return -1;
    static u8 pg[4096];
    memset(pg, 0, sizeof pg);
    struct cap_ipc_env *env = (struct cap_ipc_env *)pg;
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = op;
    env->src_dom_id = doms[src_s].dom_id;
    env->src_dom_gen = doms[src_s].dom_gen;
    env->cap32_handle = cap32_h;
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

    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    while (rdtsc() - t0 < lim) {
        while (capstone_reaper_step() || (g_wave3_mode && netbroker_step())) {
        }
        u64 rdx = 0, pva = 0, rtok = 0;
        i64 rep = w1_call_recv(src_s, &rdx, &pva, &rtok);
        if (rep == AOS_EAGAIN) {
            __asm__ volatile("sti; pause; cli" ::: "memory");
            continue;
        }
        if (rep < 0) return rep;
        u32 sdom = (u32)(rdx >> 32);
        if (rtok == tok && (sdom == expect_src || sdom == DOM_KERNEL)) {
            if (out_err) *out_err = (u32)((rep >> 16) & 0xffffu);
            if (pva) {
                struct cap_ipc_env renv;
                if (dom_copy_from_user(src_s, &renv, pva, sizeof renv)) {
                    if (out_outcome) *out_outcome = renv.arg0;
                    if (out_stage) *out_stage = renv.arg1;
                }
            } else {
                if (out_outcome) *out_outcome = (rep >> 33) & 0xfu;
                if (out_stage) *out_stage = 0;
            }
            if (out_pva) *out_pva = pva;
            else if (pva) (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
            return rep;
        }
        if (pva) (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
    }
    return AOS_EAGAIN;
}

static void w3_boot_core_svcs(unsigned *out_init, int *out_blk, int *out_nic, int *out_files, unsigned *out_disp) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("w3_blk_spawn", -1);
    if (g_wave3_mode && spawn_from_snapshot(DOM_NIC_DRV, (int)init_s) < 0) test_fail("w3_nic_spawn", -1);
    test_start_smp_timer();
    int blk_s = test_wait_svc_ready(DOM_BLK_DRV, 3000);
    if (blk_s < 0) test_fail("w3_blk_rdy", -1);
    int nic_s = -1;
    if (g_wave3_mode) {
        nic_s = test_wait_svc_ready(DOM_NIC_DRV, 3000);
        if (nic_s < 0) test_fail("w3_nic_rdy", -1);
    }
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("w3_files_spawn", -1);
    int files_s = test_wait_svc_ready(DOM_FILES, 3000);
    if (files_s < 0) test_fail("w3_files_rdy", -1);
    unsigned disp_s = w1_spawn_parked(DOM_DISPLAY, (int)init_s);
    __atomic_store_n(&doms[disp_s].svc_ready, 1u, __ATOMIC_SEQ_CST);
    doms[disp_s].ready_ver = 1ull;
    if (out_init) *out_init = init_s;
    if (out_blk) *out_blk = blk_s;
    if (out_nic) *out_nic = nic_s;
    if (out_files) *out_files = files_s;
    if (out_disp) *out_disp = disp_s;
}

/* Mint a real one-shot Cap32 consent handle via display (TICKET_CREATE) -> live files (OP_UI_CONSENT_TICKET_NOTIFY)
 * for Space 2 entry at index want_idx (0 = sunset.ppm, 1 = secret.ppm in neg6c_cls2). */
static u64 w3_mint_consent_for_obj(unsigned disp_s, unsigned ap_s, u32 want_idx, u64 *out_oid, u32 *out_meta_ep) {
    u8 preq[8];
    p64(preq, 0, 2ull);
    u64 pva = 0;
    u32 err = 0;
    if (w3_rpc_env(disp_s, CAP_EP_FILES, DOM_FILES, OP_FS_PICKER_LIST, 0, preq, 8, 8001ull + want_idx, &pva, &err, 0, 0,
                   2000) < 0 ||
        err != CAP_ERR_OK || !pva)
        test_fail("w3_picker_list", (i64)err);
    static u8 pbuf[4096];
    if (!dom_copy_from_user(disp_s, pbuf, pva, sizeof pbuf)) test_fail("w3_picker_cp", -1);
    (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, pva, 1);

    const u8 *pl = pbuf + 72;
    u64 sp_ep = g64(pl, 0);
    u32 cnt = g32(pl, 8);
    if (want_idx >= cnt) test_fail("w3_picker_idx", (i64)cnt);
    u64 off = 16;
    for (u32 i = 0; i < want_idx; ++i) {
        u16 nlen = rd_u16(pl, off + 32);
        off += 68ull + nlen;
    }
    u64 oid = g64(pl, off + 0);
    u64 over = g64(pl, off + 8);
    u32 meta_ep = g32(pl, off + 28);
    u8 cid[32];
    memcpy(cid, pl + off + 36, 32);
    if (out_oid) *out_oid = oid;
    if (out_meta_ep) *out_meta_ep = meta_ep;

    u64 d_va = U_HEAP + 104ull * PG;
    (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, d_va, 1);
    if (sys_mem_cap(disp_s, SYS_MEM_ALLOC_PAGES, d_va, 1) != 1) test_fail("w3_dva", -1);
    if (sys_cap32_op(disp_s, CAP32_OP_SNAPSHOT_EGRESS, d_va, 0) != 0) test_fail("w3_snap_eg", -1);
    struct egress_snapshot eg;
    if (!dom_copy_from_user(disp_s, &eg, d_va, sizeof eg)) test_fail("w3_eg_cp", -1);

    struct consent_ticket_req treq;
    memset(&treq, 0, sizeof treq);
    treq.req_dom_id = doms[ap_s].dom_id;
    treq.owner_dom_id = DOM_FILES;
    treq.req_dom_gen = doms[ap_s].dom_gen;
    treq.space_id = 2ull;
    treq.obj_id = oid;
    treq.obj_ver = over;
    treq.expiry_ms = (clock_ns() / 1000000ull) + 4000ull;
    treq.presented_egress_epoch = eg.egress_epoch;
    treq.obj_meta_epoch = meta_ep;
    treq.sink = 16u;
    treq.dest_ip = eg.dest_ip;
    treq.dest_port = eg.dest_port;
    treq.proto = eg.proto;
    treq.ev_m_gen = g_ev_m_gen;
    treq.picker_space_epoch = sp_ep;
    memcpy(treq.photo_cid, cid, 32);
    if (!dom_copy_to_user(disp_s, d_va, &treq, sizeof treq)) test_fail("w3_treq_cp", -1);
    i64 tid = sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, d_va, 0);
    (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, d_va, 1);
    if (tid <= 0) test_fail("w3_ticket_create", tid);

    /* Notify live files (3) via OP_UI_CONSENT_TICKET_NOTIFY (96 B) -> files calls SYS_CAP32_OP(MINT). */
    u8 npl[96];
    memset(npl, 0, sizeof npl);
    p64(npl, 0, (u64)tid);
    p32(npl, 8, doms[ap_s].dom_id);
    p32(npl, 12, meta_ep);
    p64(npl, 16, doms[ap_s].dom_gen);
    p64(npl, 24, 2ull);
    p64(npl, 32, oid);
    p64(npl, 40, over);
    p64(npl, 48, treq.expiry_ms);
    p32(npl, 56, 16u);
    p32(npl, 60, eg.dest_ip);
    memcpy(npl + 64, cid, 32);
    if (w3_rpc_env(disp_s, CAP_EP_FILES, DOM_FILES, OP_UI_CONSENT_TICKET_NOTIFY, 0, npl, 96, 8010ull + want_idx, &pva,
                   &err, 0, 0, 2000) < 0 ||
        err != CAP_ERR_OK || !pva)
        test_fail("w3_notify_mint", (i64)err);
    u64 h = 0;
    if (!dom_copy_from_user(disp_s, &h, pva + 72, 8)) test_fail("w3_h_cp", -1);
    (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, pva, 1);
    if (h == 0) test_fail("w3_h_zero", 0);
    return h;
}

static i64 w3_send_0301(unsigned src_s, u64 h, u32 ip, u16 port, u64 op_id, u32 *out_err, u64 *out_out, u64 *out_st,
                        u16 *out_rlen) {
    u8 req[16];
    p64(req, 0, h);
    p32(req, 8, ip);
    w2_p16(req, 12, port);
    w2_p16(req, 14, 0u);
    u64 pva = 0;
    i64 rc = w3_rpc_env(src_s, CAP_EP_NETBROKER, DOM_KERNEL, OP_NET_CONSENT_UDP_SEND, h, req, 16, op_id, &pva, out_err,
                        out_out, out_st, 2500);
    if (out_rlen) *out_rlen = 0;
    if (pva) {
        if (out_rlen) {
            u16 rl = 0;
            if (dom_copy_from_user(src_s, &rl, pva + 72, 2)) *out_rlen = rl;
        }
        (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
    }
    return rc;
}

static i64 w3_send_0300(unsigned src_s, u32 ip, u16 port, const char *data, u16 dlen, u64 op_id, u32 *out_err,
                        u64 *out_out, u64 *out_st, u16 *out_rlen) {
    u8 req[128];
    if (8u + dlen > sizeof req) return -1;
    p32(req, 0, ip);
    w2_p16(req, 4, port);
    w2_p16(req, 6, dlen);
    memcpy(req + 8, data, dlen);
    u64 pva = 0;
    i64 rc = w3_rpc_env(src_s, CAP_EP_NETBROKER, DOM_KERNEL, OP_NET_UDP_DIAL_SEND, 0, req, (u16)(8u + dlen), op_id,
                        &pva, out_err, out_out, out_st, 2500);
    if (out_rlen) *out_rlen = 0;
    if (pva) {
        if (out_rlen) {
            u16 rl = 0;
            if (dom_copy_from_user(src_s, &rl, pva + 72, 2)) *out_rlen = rl;
        }
        (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
    }
    return rc;
}

/* ---- Mode 154: NEG-5 over 0x0301, NEG-5C (alien-ai live + wrong-gen anti-oracle), & 0x0302 OP_NET_RECV ---- */
static _Noreturn void w3_test_neg5c_net(void) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, nic_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, &nic_s, &files_s, &disp_s);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    unsigned ai_s = w1_spawn_parked(DOM_ALIEN_AI, (int)init_s);

    u64 h1 = w3_mint_consent_for_obj(disp_s, ap_s, 0, 0, 0);
    u64 h1_slot = h1 & 0xffffffffull;
    u8 cap32_orig[32];
    struct consent_bind cb_orig;
    memcpy(cap32_orig, g_cap32_tbl + h1_slot * 32ull, 32);
    cb_orig = g_consent_bind[h1_slot];

    /* 1. NEG-5C (live handle theft): alien-ai (13) submits alien-pic's live h1 -> CAP_ERR_PERM (stage=owner), h1 intact! */
    u32 err = 0;
    u64 outc = 0, stg = 0;
    u16 rlen = 0;
    u8 req_th[16];
    p64(req_th, 0, h1);
    p32(req_th, 8, 0x0a2a0001u);
    w2_p16(req_th, 12, 4242u);
    w2_p16(req_th, 14, 0u);
    u64 pva_live = 0, pva_bad = 0;
    if (w3_rpc_env(ai_s, CAP_EP_NETBROKER, DOM_KERNEL, OP_NET_CONSENT_UDP_SEND, h1, req_th, 16, 9001ull, &pva_live,
                   &err, &outc, &stg, 2500) < 0 ||
        !pva_live)
        test_fail("neg5c_live_rpc", -1);
    if (err != CAP_ERR_PERM || stg != W3_NB_STAGE_OWNER || outc != OUTCOME_CLEAN_NONE)
        test_fail("neg5c_live_err", (i64)((err << 16) | stg));
    struct cap_ipc_env env_live, env_bad;
    if (!dom_copy_from_user(ai_s, &env_live, pva_live, sizeof env_live)) test_fail("neg5c_live_cp", -1);
    (void)sys_mem_cap(ai_s, SYS_MEM_UNMAP, pva_live, 1);
    if (!mem_eq(cap32_orig, g_cap32_tbl + h1_slot * 32ull, 32) ||
        !mem_eq((const u8 *)&cb_orig, (const u8 *)&g_consent_bind[h1_slot], sizeof cb_orig))
        test_fail("neg5c_live_mut", -1);

    /* 2. NEG-5C (wrong-gen anti-oracle R15-03): alien-ai submits wrong-gen handle for alien-pic's slot ->
     *    identical reply envelope (excluding tx_gen/arg3) AND zero Cap32/ConsentBindTable mutation! */
    u64 h1_badgen = (h1 & 0xffffffffull) | (((h1 >> 32) + 7ull) << 32);
    p64(req_th, 0, h1_badgen);
    if (w3_rpc_env(ai_s, CAP_EP_NETBROKER, DOM_KERNEL, OP_NET_CONSENT_UDP_SEND, h1_badgen, req_th, 16, 9002ull,
                   &pva_bad, &err, &outc, &stg, 2500) < 0 ||
        !pva_bad)
        test_fail("neg5c_badgen_rpc", -1);
    if (err != CAP_ERR_PERM || stg != W3_NB_STAGE_OWNER || outc != OUTCOME_CLEAN_NONE)
        test_fail("neg5c_badgen_err", (i64)((err << 16) | stg));
    if (!dom_copy_from_user(ai_s, &env_bad, pva_bad, sizeof env_bad)) test_fail("neg5c_bad_cp", -1);
    (void)sys_mem_cap(ai_s, SYS_MEM_UNMAP, pva_bad, 1);
    env_live.arg3 = 0;
    env_bad.arg3 = 0;
    env_live.src_dom_gen = 0;
    env_bad.src_dom_gen = 0;
    if (!mem_eq((const u8 *)&env_live, (const u8 *)&env_bad, sizeof env_live)) test_fail("neg5c_oracle_diff", -1);
    if (!mem_eq(cap32_orig, g_cap32_tbl + h1_slot * 32ull, 32) ||
        !mem_eq((const u8 *)&cb_orig, (const u8 *)&g_consent_bind[h1_slot], sizeof cb_orig))
        test_fail("neg5c_bad_mut", -1);

    /* 3. Positive control: alien-pic's h1 MUST still succeed and return 48-byte AOSRCPT1 receipt! */
    if (w3_send_0301(ap_s, h1, 0x0a2a0001u, 4242u, 9003ull, &err, &outc, &stg, &rlen) < 0)
        test_fail("neg5c_h1_pos_rpc", -1);
    if (err != CAP_ERR_OK || rlen != 48u) test_fail("neg5c_h1_pos_err", (i64)((err << 16) | rlen));

    /* 4. NEG-5(A): replay of consumed h1 on 0x0301 -> CAP_ERR_REVOKED, zero TX frames! */
    if (w3_send_0301(ap_s, h1, 0x0a2a0001u, 4242u, 9004ull, &err, &outc, &stg, 0) < 0) test_fail("neg5a_rep_rpc", -1);
    if (err != CAP_ERR_REVOKED || outc != OUTCOME_CLEAN_NONE) test_fail("neg5a_rep_err", (i64)err);

    /* 5. NEG-5(B): remint h1b in same slot -> stale h1 fails CAP_ERR_REVOKED, h1b succeeds! */
    u64 h1b = w3_mint_consent_for_obj(disp_s, ap_s, 0, 0, 0);
    if ((h1b & 0xffffffffull) != (h1 & 0xffffffffull) || (h1b >> 32) <= (h1 >> 32)) test_fail("neg5b_remint_slot", -1);
    if (w3_send_0301(ap_s, h1, 0x0a2a0001u, 4242u, 9005ull, &err, &outc, &stg, 0) < 0) test_fail("neg5b_stale_rpc", -1);
    if (err != CAP_ERR_REVOKED || outc != OUTCOME_CLEAN_NONE) test_fail("neg5b_stale_err", (i64)err);
    if (w3_send_0301(ap_s, h1b, 0x0a2a0001u, 4242u, 9006ull, &err, &outc, &stg, &rlen) < 0)
        test_fail("neg5b_h1b_rpc", -1);
    if (err != CAP_ERR_OK || rlen != 48u) test_fail("neg5b_h1b_err", (i64)err);

    /* 6. 0x0302 OP_NET_RECV -> canonical enveloped CAP_ERR_NOSYS + OUTCOME_CLEAN_NONE! */
    if (w3_rpc_env(ap_s, CAP_EP_NETBROKER, DOM_KERNEL, OP_NET_RECV, 0, 0, 0, 9007ull, 0, &err, &outc, &stg, 2000) < 0)
        test_fail("neg5c_0302_rpc", -1);
    if (err != CAP_ERR_NOSYS || outc != OUTCOME_CLEAN_NONE) test_fail("neg5c_0302_err", (i64)err);

    test_stop_smp_timer();
    print("CAPSTONE_NEG5C_NET_OK theft_live=1 theft_badgen=1 h1_ok=1 replay_revoked=1 remint_aba=1 op0302_nosys=1\n");
    poweroff(0);
}

/* ---- Mode 161: NEG-6A (SSRF zones/hostmap) & NEG-6B (alien-ai untrusted=1 stage=zone + mutation witness) ---- */
static _Noreturn void w3_test_neg6_ssrf(void) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, nic_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, &nic_s, &files_s, &disp_s);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    unsigned ai_s = w1_spawn_parked(DOM_ALIEN_AI, (int)init_s);

    u32 err = 0;
    u64 outc = 0, stg = 0;
    /* NEG-6A(1): 169.254.169.254:80 (cloud metadata) -> CAP_ERR_DST (stage=zone). */
    if (w3_send_0300(ap_s, 0xa9fea9feU, 80u, "meta", 4, 9101ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg6a_meta_rpc", -1);
    if (err != CAP_ERR_DST || stg != W3_NB_STAGE_ZONE || outc != OUTCOME_CLEAN_NONE)
        test_fail("neg6a_meta_err", (i64)((err << 16) | stg));

    /* NEG-6A(2): 127.0.0.1:4242 (loopback) -> CAP_ERR_DST (stage=zone). */
    if (w3_send_0300(ap_s, 0x7f000001u, 4242u, "loop", 4, 9102ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg6a_loop_rpc", -1);
    if (err != CAP_ERR_DST || stg != W3_NB_STAGE_ZONE || outc != OUTCOME_CLEAN_NONE)
        test_fail("neg6a_loop_err", (i64)((err << 16) | stg));

    /* NEG-6A(3): 192.168.1.50:4242 (ungranted LAN IP) -> CAP_ERR_DST (stage=grant/hostmap). */
    if (w3_send_0300(ap_s, 0xc0a80132u, 4242u, "lan2", 4, 9103ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg6a_lan2_rpc", -1);
    if (err != CAP_ERR_DST || stg != W3_NB_STAGE_GRANT || outc != OUTCOME_CLEAN_NONE)
        test_fail("neg6a_lan2_err", (i64)((err << 16) | stg));

    /* NEG-6B: runnable 13 = alien-ai (untrusted=1) sends 0x0300 to 10.42.0.1:4242 -> CAP_ERR_DST (stage=zone)! */
    if (w3_send_0300(ai_s, 0x0a2a0001u, 4242u, "ssrf", 4, 9104ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg6b_ai_rpc", -1);
    if (err != CAP_ERR_DST || stg != W3_NB_STAGE_ZONE || outc != OUTCOME_CLEAN_NONE)
        test_fail("neg6b_ai_err", (i64)((err << 16) | stg));

    /* Isolated mutation witness: os_net_zone_ok(os_net_zone_v4(10,42,0,1), 2, untrusted=1, 0) == 0 vs untrusted=0 == 1. */
    i64 z = os_net_zone_v4(10, 42, 0, 1);
    if (z != 2 || os_net_zone_ok(z, 2, 1, 0) != 0 || os_net_zone_ok(z, 2, 0, 0) != 1)
        test_fail("neg6b_witness", z);

    test_stop_smp_timer();
    print("CAPSTONE_NEG6_SSRF_OK meta=1 loopback=1 lan_ungranted=1 alien_ai_zone=1 witness=1\n");
    poweroff(0);
}

/* ---- Mode 162: NEG-6C Class-2 provenance egress (pre-burn merge + denial + h live + epoch mismatch) ---- */
static _Noreturn void w3_test_neg6_cls2(void) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, nic_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, &nic_s, &files_s, &disp_s);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);

    /* Index 1 in neg6c_cls2 Space 2 is secret.ppm (conf_cls = 2, allowed_sinks = 15). */
    u64 h_cls2 = w3_mint_consent_for_obj(disp_s, ap_s, 1, 0, 0);
    u64 h_slot = h_cls2 & 0xffffffffull;
    u64 h_gen = h_cls2 >> 32;
    if (doms[ap_s].dom_hwm != 0) test_fail("neg6c_init_hwm", (i64)doms[ap_s].dom_hwm);

    u32 err = 0;
    u64 outc = 0, stg = 0;
    if (w3_send_0301(ap_s, h_cls2, 0x0a2a0001u, 4242u, 9201ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg6c_rpc", -1);
    if (err != CAP_ERR_PERM || stg != W3_NB_STAGE_PROV || outc != OUTCOME_CLEAN_NONE)
        test_fail("neg6c_err", (i64)((err << 16) | stg));

    /* Verify dom_hwm rose to 2 BEFORE denial AND h_cls2 was NOT burned! */
    if (doms[ap_s].dom_hwm != 2u) test_fail("neg6c_hwm_not_merged", (i64)doms[ap_s].dom_hwm);
    u16 fl = rd_u16(g_cap32_tbl, h_slot * 32ull + 26ull);
    u32 se = g32(g_cap32_tbl, h_slot * 32ull + 20ull);
    if ((fl & 3u) != 3u || (u64)se != h_gen || !g_consent_bind[h_slot].active)
        test_fail("neg6c_burned", (i64)fl);

    /* Also verify REAL SPACE_MUT_BEGIN(2)/END(2) advancing SpaceEpoch[2] denies CAP_ERR_STALE (stage=epoch) without burning handle. */
    doms[ap_s].dom_hwm = 0;
    doms[ap_s].dom_sinks_ceil = 63u;
    u64 h_ep = w3_mint_consent_for_obj(disp_s, ap_s, 0, 0, 0);
    u64 ep_slot = h_ep & 0xffffffffull;
    if (sys_cap32_op((unsigned)files_s, CAP32_OP_SPACE_MUT_BEGIN, 2ull, 0) < 0) test_fail("neg6c_mut_beg", -1);
    if (sys_cap32_op((unsigned)files_s, CAP32_OP_SPACE_MUT_END, 2ull, 0) < 0) test_fail("neg6c_mut_end", -1);
    if (w3_send_0301(ap_s, h_ep, 0x0a2a0001u, 4242u, 9202ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg6c_ep_rpc", -1);
    if (err != CAP_ERR_STALE || stg != W3_NB_STAGE_EPOCH || outc != OUTCOME_CLEAN_NONE)
        test_fail("neg6c_ep_err", (i64)((err << 16) | stg));
    if ((rd_u16(g_cap32_tbl, ep_slot * 32ull + 26ull) & 3u) != 3u) test_fail("neg6c_ep_burned", 1);

    /* Also verify explicit obj_meta_epoch mismatch against files' returned obj_meta_epoch -> CAP_ERR_STALE + W3_NB_STAGE_EPOCH! */
    u64 h_me = w3_mint_consent_for_obj(disp_s, ap_s, 0, 0, 0);
    u64 me_slot = h_me & 0xffffffffull;
    {
        u64 prf = spin_lock_irqsave(&permit_lock);
        g_consent_bind[me_slot].obj_meta_epoch += 1u;
        spin_unlock_irqrestore(&permit_lock, prf);
    }
    if (w3_send_0301(ap_s, h_me, 0x0a2a0001u, 4242u, 9203ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg6c_me_rpc", -1);
    if (err != CAP_ERR_STALE || stg != W3_NB_STAGE_EPOCH || outc != OUTCOME_CLEAN_NONE)
        test_fail("neg6c_me_err", (i64)((err << 16) | stg));
    if ((rd_u16(g_cap32_tbl, me_slot * 32ull + 26ull) & 3u) != 3u) test_fail("neg6c_me_burned", 1);

    test_stop_smp_timer();
    print("CAPSTONE_NEG6_CLS2_OK cls2_denied=1 dom_hwm=2 h_live=1 meta_epoch_stale=1\n");
    poweroff(0);
}

/* ---- Mode 177: NEG-7A/B/C + ALL Wave-3 NEG-7D NetBroker Contracts ---- */
static _Noreturn void w3_test_neg7_net(void) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, nic_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, &nic_s, &files_s, &disp_s);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);

    /* 1. NEG-7A: double SYS_IPC_SEND_MOVE on same va -> AOS_ERR_MOVED (-116)! */
    u64 mv_va = U_HEAP + 90ull * PG;
    if (sys_mem_cap(ap_s, SYS_MEM_ALLOC_PAGES, mv_va, 1) != 1) test_fail("neg7a_alloc", -1);
    static u8 pg_zero[4096];
    memset(pg_zero, 0, sizeof pg_zero);
    struct cap_ipc_env *e0 = (struct cap_ipc_env *)pg_zero;
    e0->magic = CAP_IPC_MAGIC_LE;
    e0->version = 1;
    e0->opcode = OP_UI_SUBMIT_DL;
    e0->src_dom_id = DOM_ALIEN_PIC;
    e0->src_dom_gen = doms[ap_s].dom_gen;
    if (!dom_copy_to_user(ap_s, mv_va, pg_zero, sizeof pg_zero)) test_fail("neg7a_cp", -1);
    u64 tok1 = 0, tok2 = 0;
    if (w1_call_send(ap_s, CAP_EP_DISPLAY, OP_UI_SUBMIT_DL, mv_va, 0, &tok1) != 0) test_fail("neg7a_send1", -1);
    if (w1_call_send(ap_s, CAP_EP_DISPLAY, OP_UI_SUBMIT_DL, mv_va, 0, &tok2) != AOS_ERR_MOVED)
        test_fail("neg7a_send2", -1);

    /* 2. NEG-7B: tombstone PTE verified (upt_lookup == -2) AND receiver's moved page intact! */
    if (upt_lookup(dom_pt(ap_s), PG, (i64)mv_va, 0) != -2) test_fail("neg7b_tomb", -1);
    u64 rdx = 0, r_pva = 0, rtok = 0;
    i64 rmsg = w1_call_recv(disp_s, &rdx, &r_pva, &rtok);
    if (rmsg < 0 || !r_pva) test_fail("neg7b_recv", rmsg);
    struct cap_ipc_env chk_env;
    if (!dom_copy_from_user(disp_s, &chk_env, r_pva, sizeof chk_env) || chk_env.magic != CAP_IPC_MAGIC_LE)
        test_fail("neg7b_intact", -1);
    (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, r_pva, 1);
    (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, mv_va, 1);

    /* Free tok1 by replying word-only from disp_s and draining ap_s so all 8 ticket slots are free. */
    (void)w1_call_send(disp_s, 0, IPC_MSG_IS_REPLY | (u64)OP_UI_SUBMIT_DL, 0, tok1, 0);
    (void)w1_call_recv(ap_s, 0, 0, 0);

    /* 3. NEG-7C: fill all 16 U_MOVE slots on disp_s -> 17th send fails AOS_ENOMEM BEFORE tombstoning sender's page! */
    u64 held_pvas[16];
    for (unsigned k = 0; k < 16; ++k) {
        u64 va_k = U_HEAP + (70ull + k) * PG;
        if (sys_mem_cap(ap_s, SYS_MEM_ALLOC_PAGES, va_k, 1) != 1) test_fail("neg7c_alloc", (i64)k);
        if (!dom_copy_to_user(ap_s, va_k, pg_zero, sizeof pg_zero)) test_fail("neg7c_cp", (i64)k);
        u64 tk = 0;
        if (w1_call_send(ap_s, CAP_EP_DISPLAY, OP_UI_SUBMIT_DL, va_k, 0, &tk) != 0)
            test_fail("neg7c_send", (i64)k);
        (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, va_k, 1);
        u64 d_rdx = 0, d_pva = 0, d_rtok = 0;
        if (w1_call_recv(disp_s, &d_rdx, &d_pva, &d_rtok) < 0 || !d_pva) test_fail("neg7c_recv", (i64)k);
        held_pvas[k] = d_pva;
        /* Reply word-only to free ReplyTicket while keeping d_pva mapped in disp_s's U_MOVE! */
        (void)w1_call_send(disp_s, 0, IPC_MSG_IS_REPLY | (u64)OP_UI_SUBMIT_DL, 0, tk, 0);
        (void)w1_call_recv(ap_s, 0, 0, 0);
    }
    u64 va17 = U_HEAP + 88ull * PG;
    if (sys_mem_cap(ap_s, SYS_MEM_ALLOC_PAGES, va17, 1) != 1) test_fail("neg7c_alloc17", -1);
    if (!dom_copy_to_user(ap_s, va17, pg_zero, sizeof pg_zero)) test_fail("neg7c_cp17", -1);
    u64 tk17 = 0;
    if (w1_call_send(ap_s, CAP_EP_DISPLAY, OP_UI_SUBMIT_DL, va17, 0, &tk17) != AOS_ENOMEM)
        test_fail("neg7c_enomem", -1);
    if (upt_lookup(dom_pt(ap_s), PG, (i64)va17, 0) < 0) test_fail("neg7c_not_tomb", -1);
    (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, va17, 1);
    for (unsigned k = 0; k < 16; ++k) (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, held_pvas[k], 1);

    /* 4. OBJ_SPAWN (1) vs OBJ_NETBROKER (8) revocation independence! */
    u32 err = 0;
    u64 outc = 0, stg = 0;
    u16 rlen = 0;
    u64 prf = spin_lock_irqsave(&permit_lock);
    obj_revoke_all(objs, OBJS_LEN, OBJ_SPAWN);
    spin_unlock_irqrestore(&permit_lock, prf);
    if (w3_send_0300(ap_s, 0x0a2a0001u, 4242u, "indep1", 6, 9301ull, &err, &outc, &stg, &rlen) < 0 ||
        err != CAP_ERR_OK || rlen != 48u)
        test_fail("neg7d_indep_nb", (i64)err);
    /* Restore OBJ_SPAWN and revoke OBJ_NETBROKER -> OBJ_SPAWN still valid! */
    prf = spin_lock_irqsave(&permit_lock);
    cap_mint(caps_of(init_s), CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_SPAWN | ((u64)OBJ_SPAWN << 32)), AOS_R_USE);
    obj_revoke_all(objs, OBJS_LEN, OBJ_NETBROKER);
    i64 sp_ok = cap_check(caps_of(init_s), CAPS_DOM, objs, OBJS_LEN, CAP_SPAWN, AOS_R_USE);
    cap_mint(caps_of(ap_s), CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_EP_NETBROKER | ((u64)OBJ_NETBROKER << 32)), AOS_R_SEND);
    spin_unlock_irqrestore(&permit_lock, prf);
    if (sp_ok != 1) test_fail("neg7d_indep_sp", sp_ok);

    /* 5. Positive 0x0300 OP_NET_UDP_DIAL_SEND: observe grant_live_conns(1) == 1 while in flight,
     *    refunded on completion, leaving Cap32 and ConsentBindTable byte-identical! */
    u64 h_keep = w3_mint_consent_for_obj(disp_s, ap_s, 0, 0, 0);
    u64 hk_slot = h_keep & 0xffffffffull;
    struct consent_bind cb_keep_orig = g_consent_bind[hk_slot];
    {
        u64 d_va = U_HEAP + 91ull * PG;
        if (sys_mem_cap(ap_s, SYS_MEM_ALLOC_PAGES, d_va, 1) != 1) test_fail("neg7d_0300_alloc", -1);
        static u8 dpg[4096];
        memset(dpg, 0, sizeof dpg);
        struct cap_ipc_env *denv = (struct cap_ipc_env *)dpg;
        denv->magic = CAP_IPC_MAGIC_LE;
        denv->version = 1;
        denv->opcode = OP_NET_UDP_DIAL_SEND;
        denv->src_dom_id = doms[ap_s].dom_id;
        denv->src_dom_gen = doms[ap_s].dom_gen;
        denv->arg3 = 9302ull;
        p32(dpg + 72, 0, 0x0a2a0001u);
        w2_p16(dpg + 72, 4, 4242u);
        w2_p16(dpg + 72, 6, 7u);
        memcpy(dpg + 80, "dial-ok", 7);
        if (!dom_copy_to_user(ap_s, d_va, dpg, sizeof dpg)) test_fail("neg7d_0300_cp", -1);
        u64 dtok = 0;
        if (w1_call_send(ap_s, CAP_EP_NETBROKER, cap_msg_req_env(OP_NET_UDP_DIAL_SEND, 15u, 9302u & 0x3fffu), d_va, 0,
                         &dtok) != 0)
            test_fail("neg7d_0300_send", -1);
        (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, d_va, 1);
        int saw_conn_charge = 0, got_rep = 0;
        u64 t0 = rdtsc(), lim = 2500ull * tsc_khz;
        while (rdtsc() - t0 < lim) {
            (void)netbroker_step();
            if (nb_test_grant_live_conns(1) == 1u) saw_conn_charge = 1;
            u64 rdx = 0, rpva = 0, rtok = 0;
            i64 rmsg = w1_call_recv(ap_s, &rdx, &rpva, &rtok);
            if (rmsg >= 0 && rtok == dtok) {
                err = (u32)((rmsg >> 16) & 0xffffu);
                rlen = 0;
                if (rpva) {
                    (void)dom_copy_from_user(ap_s, &rlen, rpva + 72, 2);
                    (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, rpva, 1);
                }
                got_rep = 1;
                break;
            }
            if (rpva) (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, rpva, 1);
            __asm__ volatile("sti; pause; cli" ::: "memory");
        }
        if (!got_rep || err != CAP_ERR_OK || rlen != 48u || !saw_conn_charge)
            test_fail("neg7d_0300_pos", (i64)((saw_conn_charge << 16) | err));
    }
    if (nb_test_grant_live_conns(1) != 0 || (rd_u16(g_cap32_tbl, hk_slot * 32ull + 26ull) & 3u) != 3u ||
        !mem_eq((const u8 *)&g_consent_bind[hk_slot], (const u8 *)&cb_keep_orig, sizeof cb_keep_orig))
        test_fail("neg7d_0300_sidefx", 1);

    /* 6. Bounded broker admission saturation (netbroker_in_flight == 8 -> AOS_EBUSY, zero orphaned ticket/page,
     *    and the SAME valid 0x0300 page succeeds once saturation drains!). */
    u64 pool_base = test_count_free_pool();
    u64 tkt_base = test_count_free_shared_tickets();
    nb_test_saturate_inflight(1);
    u64 sat_va = U_HEAP + 92ull * PG;
    if (sys_mem_cap(ap_s, SYS_MEM_ALLOC_PAGES, sat_va, 1) != 1) test_fail("neg7d_sat_alloc", -1);
    {
        static u8 spg[4096];
        memset(spg, 0, sizeof spg);
        struct cap_ipc_env *senv = (struct cap_ipc_env *)spg;
        senv->magic = CAP_IPC_MAGIC_LE;
        senv->version = 1;
        senv->opcode = OP_NET_UDP_DIAL_SEND;
        senv->src_dom_id = doms[ap_s].dom_id;
        senv->src_dom_gen = doms[ap_s].dom_gen;
        senv->arg3 = 9309ull;
        p32(spg + 72, 0, 0x0a2a0001u);
        w2_p16(spg + 72, 4, 4242u);
        w2_p16(spg + 72, 6, 6u);
        memcpy(spg + 80, "sat-ok", 6);
        if (!dom_copy_to_user(ap_s, sat_va, spg, sizeof spg)) test_fail("neg7d_sat_cp", -1);
    }
    u64 sat_tok = 0;
    u64 sat_msg = cap_msg_req_env(OP_NET_UDP_DIAL_SEND, 14u, 9309u & 0x3fffu);
    i64 sat_rc = w1_call_send(ap_s, CAP_EP_NETBROKER, sat_msg, sat_va, 0, &sat_tok);
    nb_test_saturate_inflight(0);
    if (sat_rc != AOS_EBUSY) test_fail("neg7d_sat_ebusy", sat_rc);
    if (nb_test_in_flight() != 0 || test_count_free_shared_tickets() != tkt_base)
        test_fail("neg7d_sat_leak", (i64)(pool_base - test_count_free_pool()));
    /* Now re-send the exact SAME sat_va after saturation clears -> MUST succeed! */
    if (w1_call_send(ap_s, CAP_EP_NETBROKER, sat_msg, sat_va, 0, &sat_tok) != 0) test_fail("neg7d_sat_retry", -1);
    (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, sat_va, 1);
    {
        int got_sat = 0;
        u64 t0 = rdtsc(), lim = 2500ull * tsc_khz;
        while (rdtsc() - t0 < lim) {
            (void)netbroker_step();
            u64 rdx = 0, rpva = 0, rtok = 0;
            i64 rmsg = w1_call_recv(ap_s, &rdx, &rpva, &rtok);
            if (rmsg >= 0 && rtok == sat_tok) {
                err = (u32)((rmsg >> 16) & 0xffffu);
                rlen = 0;
                if (rpva) {
                    (void)dom_copy_from_user(ap_s, &rlen, rpva + 72, 2);
                    (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, rpva, 1);
                }
                got_sat = 1;
                break;
            }
            if (rpva) (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, rpva, 1);
            __asm__ volatile("sti; pause; cli" ::: "memory");
        }
        if (!got_sat || err != CAP_ERR_OK || rlen != 48u) test_fail("neg7d_sat_ok", (i64)err);
    }
    if (test_count_free_pool() != pool_base) test_fail("neg7d_sat_pool", (i64)(pool_base - test_count_free_pool()));

    /* 7. Stale-gen nb_tx_release(tx, old_tx_gen) leaves replacement intact. */
    if (nb_test_stale_tx_release_check() != 1) test_fail("neg7d_stale_rel", -1);

    /* 8. Per-grant max_conns=1 concurrent refusal -> CAP_ERR_LIMIT, zero burn; releasing lets SAME h_keep succeed! */
    (void)nb_test_set_grant_conns(1, 1);
    if (w3_send_0301(ap_s, h_keep, 0x0a2a0001u, 4242u, 9303ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg7d_mconn_rpc", -1);
    (void)nb_test_set_grant_conns(1, 0);
    if (err != CAP_ERR_LIMIT || outc != OUTCOME_CLEAN_NONE || (rd_u16(g_cap32_tbl, hk_slot * 32ull + 26ull) & 3u) != 3u)
        test_fail("neg7d_mconn_err", (i64)err);

    /* 9. Pre-burn resource & Section 4.3 precedence tests using SAME unspent h_keep:
     * (a) TX-slot exhaustion -> CAP_ERR_LIMIT + OUTCOME_CLEAN_NONE, zero burn;
     * (b) wire_op_id saturation -> repeated CAP_ERR_LIMIT, zero burn, zero wrap;
     * (c) simultaneous stale SpaceEpoch[2] + full TX pool -> CAP_ERR_STALE (beats CAP_ERR_LIMIT!), zero burn;
     * (d) freeing pool lets SAME h_keep succeed on retry! */
    nb_test_saturate_pool(1);
    if (w3_send_0301(ap_s, h_keep, 0x0a2a0001u, 4242u, 9304ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg7d_txfull_rpc", -1);
    if (err != CAP_ERR_LIMIT || outc != OUTCOME_CLEAN_NONE || (rd_u16(g_cap32_tbl, hk_slot * 32ull + 26ull) & 3u) != 3u)
        test_fail("neg7d_txfull_err", (i64)err);

    /* (c) Simultaneous stale SpaceEpoch[2] + full TX pool -> CAP_ERR_STALE! */
    prf = spin_lock_irqsave(&permit_lock);
    u64 orig_sp2 = g_space_epoch[2];
    g_space_epoch[2] = orig_sp2 + 2ull;
    spin_unlock_irqrestore(&permit_lock, prf);
    if (w3_send_0301(ap_s, h_keep, 0x0a2a0001u, 4242u, 9305ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg7d_prec_rpc", -1);
    prf = spin_lock_irqsave(&permit_lock);
    g_space_epoch[2] = orig_sp2;
    spin_unlock_irqrestore(&permit_lock, prf);
    nb_test_saturate_pool(0);
    if (err != CAP_ERR_STALE || outc != OUTCOME_CLEAN_NONE || (rd_u16(g_cap32_tbl, hk_slot * 32ull + 26ull) & 3u) != 3u)
        test_fail("neg7d_prec_err", (i64)err);

    /* (b) wire_op_id saturation -> repeated CAP_ERR_LIMIT, zero burn, zero wrap! */
    u64 prev_wop = nb_test_set_wire_op_id((1ull << 52) - 1ull);
    for (int rep = 0; rep < 2; ++rep) {
        if (w3_send_0301(ap_s, h_keep, 0x0a2a0001u, 4242u, 9306ull + (u64)rep, &err, &outc, &stg, 0) < 0)
            test_fail("neg7d_wop_rpc", rep);
        if (err != CAP_ERR_LIMIT || outc != OUTCOME_CLEAN_NONE ||
            (rd_u16(g_cap32_tbl, hk_slot * 32ull + 26ull) & 3u) != 3u)
            test_fail("neg7d_wop_err", (i64)err);
    }
    u64 after_wop = nb_test_set_wire_op_id(prev_wop);
    if (after_wop != (1ull << 52) - 1ull) test_fail("neg7d_wop_wrap", 1);

    /* (c2) Forged OP_FS_BROKER_FETCH replies from files (framing mismatch, photo_cid substitution & corrupted envelope
     *      magic/version/opcode/err_code) MUST fail closed
     *      with ZERO Cap32 burn on h_keep! */
    for (int fmode = 0; fmode < 6; ++fmode) {
        u64 fva = U_HEAP + 120ull * PG; /* above the Files working heap (U_HEAP + 16 .. 111 pages) */
        (void)sys_mem_cap((unsigned)files_s, SYS_MEM_UNMAP, fva, 1);
        if (sys_mem_cap((unsigned)files_s, SYS_MEM_ALLOC_PAGES, fva, 1) != 1) test_fail("neg7d_forged_alloc", fmode);
        u64 f_otok = 0;
        int fi_rc = nb_test_forged_files_inject(ap_s, (unsigned)files_s, h_keep, fva, fmode, &f_otok);
        (void)sys_mem_cap((unsigned)files_s, SYS_MEM_UNMAP, fva, 1);
        if (fi_rc != 1) test_fail("neg7d_forged_inj", (i64)fi_rc);
        u64 frdx = 0, fpva = 0, frtok = 0;
        i64 fmsg = w1_call_recv(ap_s, &frdx, &fpva, &frtok);
        if (fpva) (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, fpva, 1);
        u32 ferr = fmsg >= 0 ? (u32)((fmsg >> 16) & 0xffffu) : 0xffffu;
        u32 want_err = (fmode == 1) ? CAP_ERR_STALE : CAP_ERR_ARG;
        if (fmsg < 0 || frtok != f_otok || ferr != want_err ||
            (rd_u16(g_cap32_tbl, hk_slot * 32ull + 26ull) & 3u) != 3u || nb_test_in_flight() != 0)
            test_fail("neg7d_forged_files", (i64)((fmode << 16) | ferr));
    }

    /* (c3) Forged RX receipt frames with wrong dst IP (10.42.0.99) or wrong dst MAC MUST fail CAP_ERR_NET_PROTO! */
    for (int bmac = 0; bmac < 2; ++bmac) {
        u64 r_otok = 0;
        if (nb_test_rx_forged_dst_inject(ap_s, bmac, &r_otok) != 1) test_fail("neg7d_rxdst_inj", bmac);
        u64 rrdx = 0, rpva = 0, rrtok = 0;
        i64 rmsg = w1_call_recv(ap_s, &rrdx, &rpva, &rrtok);
        if (rpva) (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, rpva, 1);
        u32 rerr = rmsg >= 0 ? (u32)((rmsg >> 16) & 0xffffu) : 0xffffu;
        if (rmsg < 0 || rrtok != r_otok || rerr != CAP_ERR_NET_PROTO || nb_test_in_flight() != 0)
            test_fail("neg7d_rx_forged_dst", (i64)((bmac << 16) | rerr));
    }

    /* (c4) CAP32_OP_MINT with dest_port==0 MUST fail AOS_ESTALE without leaking a live Cap32 slot! */
    {
        unsigned live_before = 0, live_after = 0;
        for (unsigned s = 0; s < 32u; ++s)
            if (rd_u16(g_cap32_tbl, (u64)s * 32ull + 26ull) & CAP32_FLAG_LIVE) live_before++;
        u64 bad_tid = 0;
        u64 m_va = U_HEAP + 107ull * PG;
        struct cap32_mint_req mreq;
        memset(&mreq, 0, sizeof mreq);
        u64 mprf = spin_lock_irqsave(&permit_lock);
        int free_ti = -1;
        for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i) {
            if (g_consent_tickets[i].state != CTICKET_ARMED) {
                free_ti = (int)i;
                break;
            }
        }
        if (free_ti >= 0) {
            struct consent_ticket *tk = &g_consent_tickets[free_ti];
            memset(tk, 0, sizeof *tk);
            tk->state = CTICKET_ARMED;
            tk->ticket_id = ++g_next_consent_tid;
            tk->boot_id = g_boot_id;
            tk->req_dom_id = doms[ap_s].dom_id;
            tk->owner_dom_id = DOM_FILES;
            tk->req_dom_gen = doms[ap_s].dom_gen;
            tk->owner_dom_gen = doms[files_s].dom_gen;
            tk->display_dom_gen = doms[disp_s].dom_gen;
            tk->space_id = 2ull;
            tk->obj_id = 1ull;
            tk->obj_ver = 1ull;
            tk->confirm_ms = clock_ns() / 1000000ull;
            tk->expiry_ms = tk->confirm_ms + 3000ull;
            tk->presented_egress_epoch = g_live_egress_epoch;
            tk->picker_space_epoch = g_space_epoch[2];
            tk->obj_meta_epoch = 1u;
            tk->sink = 16u;
            tk->dest_ip = 0x0a2a0001u;
            tk->dest_port = 0u; /* invalid zero dest_port */
            tk->proto = 17u;
            tk->ev_m_gen = g_ev_m_gen;
            bad_tid = tk->ticket_id;
            mreq.ticket_id = bad_tid;
            mreq.dst_dom_id = tk->req_dom_id;
            mreq.dst_dom_gen = tk->req_dom_gen;
            mreq.space_id = 2ull;
            mreq.obj_id = 1ull;
            mreq.obj_ver = 1ull;
            mreq.obj_meta_epoch = 1u;
            mreq.expiry_ms = tk->expiry_ms;
            mreq.sink = 16u;
            mreq.dest_ip = 0x0a2a0001u;
        }
        spin_unlock_irqrestore(&permit_lock, mprf);
        if (bad_tid == 0) test_fail("neg7d_mint_tid", -1);
        (void)sys_mem_cap((unsigned)files_s, SYS_MEM_UNMAP, m_va, 1);
        if (sys_mem_cap((unsigned)files_s, SYS_MEM_ALLOC_PAGES, m_va, 1) != 1) test_fail("neg7d_mint_alloc", -1);
        if (!dom_copy_to_user((unsigned)files_s, m_va, &mreq, sizeof mreq)) test_fail("neg7d_mint_cp", -1);
        i64 mrc = sys_cap32_op((unsigned)files_s, CAP32_OP_MINT, m_va, 0);
        (void)sys_mem_cap((unsigned)files_s, SYS_MEM_UNMAP, m_va, 1);
        mprf = spin_lock_irqsave(&permit_lock);
        for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i)
            if (g_consent_tickets[i].ticket_id == bad_tid) g_consent_tickets[i].state = CTICKET_FREE;
        spin_unlock_irqrestore(&permit_lock, mprf);
        for (unsigned s = 0; s < 32u; ++s)
            if (rd_u16(g_cap32_tbl, (u64)s * 32ull + 26ull) & CAP32_FLAG_LIVE) live_after++;
        if (mrc != AOS_ESTALE || live_after != live_before)
            test_fail("neg7d_mint_leak", (i64)(((live_after - live_before) << 8) | (-mrc & 0xff)));
    }

    /* (d) Now SAME unspent h_keep MUST succeed! */
    if (w3_send_0301(ap_s, h_keep, 0x0a2a0001u, 4242u, 9308ull, &err, &outc, &stg, &rlen) < 0 ||
        err != CAP_ERR_OK || rlen != 48u)
        test_fail("neg7d_hkeep_retry", (i64)err);

    /* 10. Teardown vs NET_OP_TX_IDX/RX_IDX races, late RX reuse, kernel ticket handoff, deferred reply expiry/reuse,
     *     8-slot kernel-reserve drain while shared slots saturated! */
    if (nb_test_teardown_vs_idx_race(doms[nic_s].dom_gen) != 1) test_fail("neg7d_td_race", -1);
    if (nb_test_late_rx_reuse_check() != 1) test_fail("neg7d_late_rx", -1);
    if (nb_test_kernel_ticket_handoff_check() != 1) test_fail("neg7d_kt_handoff", -1);
    if (nb_test_deferred_reply_expired_check(ap_s) != 1) test_fail("neg7d_def_exp", -1);
    if (nb_test_kernel_reserve_drain_check(ap_s) != 1) test_fail("neg7d_kt_drain", -1);

    /* 11. R14-03(a): files fetch commit + outer ticket expiry -> synthetic TICKET_EXPIRED_PENDING merges prov! */
    doms[ap_s].dom_hwm = 0;
    doms[ap_s].dom_sinks_ceil = 63u;
    if (nb_test_r14_fetch_expire_check(ap_s) != 1) test_fail("neg7d_r14a_set", -1);
    u64 syn_rdx = 0, syn_pva = 0, syn_tok = 0;
    i64 syn_msg = w1_call_recv(ap_s, &syn_rdx, &syn_pva, &syn_tok);
    if (syn_msg < 0 || ((syn_msg >> 16) & 0xffffu) != CAP_ERR_DEV_TIMEOUT || doms[ap_s].dom_hwm != 2u ||
        (doms[ap_s].dom_sinks_ceil & 16u) != 0)
        test_fail("neg7d_r14a_merge", (i64)doms[ap_s].dom_hwm);

    /* 12. Delayed RX arrival after alien-pic respawn (g2 > g1) -> zero reply, clean prov on g2, baseline 64 net slots! */
    u64 old_ap_gen = doms[ap_s].dom_gen;
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(ap_s, END_EXIT, 0);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    unsigned ap2_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    if (nb_test_delayed_respawn_check(old_ap_gen, ap2_s) != 1) test_fail("neg7d_respawn_rx", -1);

    test_stop_smp_timer();
    print("CAPSTONE_NEG7_NET_OK neg7abc=1 indep=1 dial0300=1 sat=1 stale_rel=1 mconn=1 preburn=1 races=1 r14a=1 respawn=1 kt_drain=1\n");
    poweroff(0);
}

/* ---- Mode 178: Silent-RX peer timeout + R14-03(b) PEER prov merge + vdev_reset refund + fresh retry ---- */
static _Noreturn void w3_test_neg7_silent(void) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, nic_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, &nic_s, &files_s, &disp_s);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);

    if (doms[ap_s].dom_hwm != 0 || doms[ap_s].dom_sinks_ceil != 63u) test_fail("neg7s_init_prov", -1);

    /* 1. First request to silent peer -> times out with CAP_ERR_NET_TIMEOUT, merges PEER prov (cls=1, sinks=23),
     *    and runs bounded vdev_reset(VNET) refunding grant_live_conns[1] -> 0! */
    u32 err = 0;
    u64 outc = 0, stg = 0;
    if (w3_send_0300(ap_s, 0x0a2a0001u, 4242u, "silent1", 7, 9401ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg7s_rpc1", -1);
    if (err != CAP_ERR_NET_TIMEOUT) test_fail("neg7s_err1", (i64)err);
    if (doms[ap_s].dom_hwm < 1u || doms[ap_s].dom_sinks_ceil != 23u)
        test_fail("neg7s_r14b_prov", (i64)((doms[ap_s].dom_hwm << 8) | doms[ap_s].dom_sinks_ceil));
    if (nb_test_grant_live_conns(1) != 0 || nb_test_in_flight() != 0 ||
        nb_test_free_pool_slots() != G_DMA_NET_POOL_FRAMES)
        test_fail("neg7s_refund1", (i64)nb_test_grant_live_conns(1));

    /* 2. Immediately issue a fresh request with NO late packet injected -> MUST NOT fail CAP_ERR_LIMIT!
     *    Gets admitted, posts a 2nd TX frame, times out cleanly, and refunds again! */
    if (w3_send_0300(ap_s, 0x0a2a0001u, 4242u, "silent2", 7, 9402ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg7s_rpc2", -1);
    if (err != CAP_ERR_NET_TIMEOUT) test_fail("neg7s_err2", (i64)err);
    if (nb_test_grant_live_conns(1) != 0 || nb_test_in_flight() != 0 ||
        nb_test_free_pool_slots() != G_DMA_NET_POOL_FRAMES)
        test_fail("neg7s_refund2", (i64)nb_test_grant_live_conns(1));

    test_stop_smp_timer();
    print("CAPSTONE_NEG7_SILENT_OK timeout1=1 r14b_peer_prov=1 refund=1 retry_admitted=1\n");
    poweroff(0);
}

/* ---- Mode 179: Withheld TX completion NB_DRAINING credit retention + post-retirement recovery ---- */
static _Noreturn void w3_test_neg7_txhold(void) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, nic_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, &nic_s, &files_s, &disp_s);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);

    /* 1. First request hits VMM --inject-net-tx-hold (700 ms > 500 ms stage deadline) -> enters NB_DRAINING
     *    retaining grant_live_conns[1] == 1 and transport_inflight_refs == 1! */
    u32 err = 0;
    u64 outc = 0, stg = 0;
    if (w3_send_0300(ap_s, 0x0a2a0001u, 4242u, "txhold1", 7, 9501ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg7h_rpc1", -1);
    if (err != CAP_ERR_NET_TIMEOUT) test_fail("neg7h_err1", (i64)err);

    u32 dcnt = 0, irefs = 0, gconns = 0;
    nb_test_tx_hold_state(&dcnt, &irefs, &gconns);
    if (dcnt == 0 || irefs == 0 || gconns != 1u) test_fail("neg7h_drain_state", (i64)((dcnt << 8) | gconns));
    /* 1b. Expired NB_DRAINING deadline MUST wake the deferred loop from the timer tick, unexpired MUST NOT. */
    int tw = nb_test_draining_timer_wake_check();
    if (tw != 1) test_fail("neg7h_timer_wake", (i64)tw);

    /* 2. While draining, a 2nd request on grant 1 MUST be refused with CAP_ERR_LIMIT! */
    if (w3_send_0300(ap_s, 0x0a2a0001u, 4242u, "txhold2", 7, 9502ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg7h_rpc2", -1);
    if (err != CAP_ERR_LIMIT || outc != OUTCOME_CLEAN_NONE) test_fail("neg7h_limit", (i64)err);

    /* 3. Retire draining descriptor cleanly via VNET reset drain -> credit refunds -> 3rd request succeeds! */
    if (nb_test_force_vnet_reset_drain() != 0) test_fail("neg7h_reset", -1);
    if (nb_test_grant_live_conns(1) != 0 || nb_test_in_flight() != 0) test_fail("neg7h_post_reset", -1);

    u16 rlen = 0;
    if (w3_send_0300(ap_s, 0x0a2a0001u, 4242u, "txhold3", 7, 9503ull, &err, &outc, &stg, &rlen) < 0)
        test_fail("neg7h_rpc3", -1);
    if (err != CAP_ERR_OK || rlen != 48u) test_fail("neg7h_recov", (i64)err);

    test_stop_smp_timer();
    print("CAPSTONE_NEG7_TXHOLD_OK draining_retained=1 second_refused=1 post_retire_ok=1\n");
    poweroff(0);
}

/* ---- Mode 184: NEG-8 nic_drv V3 zero-DMA, K18, Slot SM, Cut-2 Close & wave3_net_pool_contention_test ---- */
static _Noreturn void w3_test_neg8_nic(void) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, nic_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, &nic_s, &files_s, &disp_s);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    unsigned ai_s = w1_spawn_parked(DOM_ALIEN_AI, (int)init_s);

    /* 0. Forged 0x0403 OP_NIC_TX_RX_CTRL sent to nic_drv from non-kernel domains (alien-pic & alien-ai) ->
     *    nic_drv MUST ignore them with ZERO SYS_BLK_IO (NET_OP_TX_IDX/RX_IDX) calls! */
    u64 net_io_before = nb_test_net_idx_calls();
    for (unsigned fi = 0; fi < 2; ++fi) {
        u32 fake_src = (fi == 0) ? DOM_ALIEN_PIC : DOM_ALIEN_AI;
        u64 fake_msg = (u64)OP_NIC_TX_RX_CTRL | ((u64)IPC_FLAG_ONEWAY << 16) | (0ull << 32) | (0ull << 38) |
                       (1ull << 39);
        u8 fdesc[32];
        memset(fdesc, 0, sizeof fdesc);
        p64(fdesc, 0, fake_msg);
        p32(fdesc, 8, fake_src);
        p64(fdesc, 16, 1ull);
        u64 rf = spin_lock_irqsave(&frame_lock);
        if (ipc_ring_push32(doms[nic_s].ring32, 528, fdesc, 32) == 0)
            cap_wake_slot_under_framelock((unsigned)nic_s);
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    {
        u64 tw = rdtsc();
        while (rdtsc() - tw < 30ull * tsc_khz) __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    if (nb_test_net_idx_calls() != net_io_before || nb_test_free_pool_slots() != G_DMA_NET_POOL_FRAMES ||
        nb_test_in_flight() != 0)
        test_fail("neg8_forged_0403", (i64)(nb_test_net_idx_calls() - net_io_before));

    /* 1. wave3_net_pool_contention_test: 8 genuinely concurrent overlapping 0x0300 requests across 2 requesters
     *    (4 from alien-pic + 4 from alien-ai, all 8 in flight simultaneously via NetBroker) -> zero dropped RX
     *    completions and exact 64-slot G_DMA_NET_POOL conservation! */
    doms[ai_s].untrusted = 0;
    nb_test_set_grant_concurrency(8u, DOM_ALIEN_AI);
    u64 c_toks[8];
    unsigned c_doms[8];
    int c_done[8];
    memset(c_done, 0, sizeof c_done);
    for (unsigned k = 0; k < 8; ++k) {
        unsigned rs = (k & 1u) ? ai_s : ap_s;
        c_doms[k] = rs;
        u64 rva = U_HEAP + (96ull + k) * PG;
        if (sys_mem_cap(rs, SYS_MEM_ALLOC_PAGES, rva, 1) != 1) test_fail("neg8_conc_alloc", (i64)k);
        static u8 cpg[4096];
        memset(cpg, 0, sizeof cpg);
        struct cap_ipc_env *cenv = (struct cap_ipc_env *)cpg;
        cenv->magic = CAP_IPC_MAGIC_LE;
        cenv->version = 1;
        cenv->opcode = OP_NET_UDP_DIAL_SEND;
        cenv->src_dom_id = doms[rs].dom_id;
        cenv->src_dom_gen = doms[rs].dom_gen;
        cenv->arg3 = 9600ull + k;
        char msg[16] = "burst-rt-0";
        msg[9] = (char)('0' + k);
        p32(cpg + 72, 0, 0x0a2a0001u);
        w2_p16(cpg + 72, 4, 4242u);
        w2_p16(cpg + 72, 6, 10u);
        memcpy(cpg + 80, msg, 10);
        if (!dom_copy_to_user(rs, rva, cpg, sizeof cpg)) test_fail("neg8_conc_cp", (i64)k);
        if (w1_call_send(rs, CAP_EP_NETBROKER, cap_msg_req_env(OP_NET_UDP_DIAL_SEND, 18u, (u16)((9600u + k) & 0x3fffu)),
                         rva, 0, &c_toks[k]) != 0)
            test_fail("neg8_conc_send", (i64)k);
        (void)sys_mem_cap(rs, SYS_MEM_UNMAP, rva, 1);
    }
    if (nb_test_in_flight() != 8u) test_fail("neg8_conc_inflight", (i64)nb_test_in_flight());
    unsigned c_completed = 0;
    u64 ct0 = rdtsc(), clim = 4000ull * tsc_khz;
    while (c_completed < 8u && rdtsc() - ct0 < clim) {
        (void)netbroker_step();
        for (unsigned d_i = 0; d_i < 2; ++d_i) {
            unsigned rs = (d_i == 0) ? ap_s : ai_s;
            u64 rdx = 0, rpva = 0, rtok = 0;
            i64 rmsg = w1_call_recv(rs, &rdx, &rpva, &rtok);
            if (rmsg < 0) continue;
            u32 rerr = (u32)((rmsg >> 16) & 0xffffu);
            u16 rl = 0;
            if (rpva) {
                (void)dom_copy_from_user(rs, &rl, rpva + 72, 2);
                (void)sys_mem_cap(rs, SYS_MEM_UNMAP, rpva, 1);
            }
            for (unsigned k = 0; k < 8; ++k) {
                if (!c_done[k] && c_doms[k] == rs && c_toks[k] == rtok) {
                    if (rerr != CAP_ERR_OK || rl != 48u) test_fail("neg8_burst_rt", (i64)((k << 16) | rerr));
                    c_done[k] = 1;
                    c_completed++;
                    break;
                }
            }
        }
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    nb_test_set_grant_concurrency(0u, 0u);
    doms[ai_s].untrusted = 1;
    if (c_completed != 8u) test_fail("neg8_burst_incomplete", (i64)c_completed);
    if (nb_test_net_idx_calls() < net_io_before + 16ull)
        test_fail("neg8_net_idx_pos", (i64)(nb_test_net_idx_calls() - net_io_before));
    if (nb_test_free_pool_slots() != G_DMA_NET_POOL_FRAMES || nb_test_in_flight() != 0 ||
        nb_test_grant_live_conns(1) != 0)
        test_fail("neg8_burst_leak", (i64)nb_test_free_pool_slots());

    /* 2. V3 & K18: nic_drv (46) SYS_DMA_ALLOC_PINNED -> AOS_EPERM; alien-pic (6) SYS_DMA_ALLOC_PINNED -> AOS_EPERM! */
    if (sys_dma_cap((unsigned)nic_s, CAP_DMA, U_DMA) != AOS_EPERM) test_fail("neg8_nic_dma", -1);
    if (sys_dma_cap(ap_s, CAP_DMA, U_DMA) != AOS_EPERM) test_fail("neg8_ap_dma", -1);
    /* K18: alien-pic cannot derive CAP_DMA via cap_grant! */
    if (cap_grant(caps_of(ap_s), CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_DMA | (20ull << 32)), AOS_R_USE) >= 0)
        test_fail("neg8_ap_derive_dma", -1);

    /* 3. Slot state machine: FREE / wrong-dir / stale 23-bit slot_gen / spent / cancelled -> AOS_EPERM! */
    u64 nic_gen = doms[nic_s].dom_gen;
    if (nb_test_slot_state_machine_check(nic_gen) != 1) test_fail("neg8_slot_sm", -1);

    /* 4. Actual nic_drv (46) Cut-2 retirement -> closes nic_live=0, nic_closed_gen=max(...), bumps egress_epoch,
     *    terminal for networking on this boot! */
    u64 eg_before = g_live_egress_epoch;
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)nic_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    int n_live = 1, n_term = 0;
    u64 n_closed = 0;
    nb_test_nic_state(&n_live, &n_term, &n_closed);
    if (n_live != 0 || n_term != 1 || n_closed < nic_gen || g_live_egress_epoch <= eg_before)
        test_fail("neg8_nic_cut2", (i64)n_live);
    if (netbroker_sys_net_idx((unsigned)nic_s, nic_gen, NET_OP_TX_IDX, (1ull << 8)) != AOS_EPERM)
        test_fail("neg8_post_tx", -1);
    if (netbroker_sys_net_idx((unsigned)nic_s, nic_gen, NET_OP_RX_IDX, (1ull << 8)) != AOS_EPERM)
        test_fail("neg8_post_rx", -1);
    if (capstone_net_irq_gate((unsigned)nic_s, nic_gen, 0) != AOS_ESTALE &&
        capstone_net_irq_gate((unsigned)nic_s, nic_gen, 0) != AOS_EPERM)
        test_fail("neg8_post_irq", -1);
    /* 4b. A gated VirtIO-Net reset reached after the close MUST NOT reset or re-initialize the closed NIC. */
    int gc = nb_test_gated_reset_closed_nic_check();
    if (gc != 1) test_fail("neg8_gated_closed", (i64)gc);

    /* 5. VirtIO-Net RX used_len > PG (0x10066) MUST latch DMA quarantine instead of truncating to 16-bit 0x66! */
    if (nb_test_rx_used_len_overflow_check() != 1) test_fail("neg8_rx_used_len_ovf", -1);

    test_stop_smp_timer();
    print("CAPSTONE_NEG8_NIC_OK burst8=1 pool64=1 v3_zero_dma=1 k18=1 slot_sm=1 cut2_close=1 egress_bump=1\n");
    poweroff(0);
}

/* ---- Mode 191: NEG-9 4-vCPU Crash/Kill/Reclaim/Respawn, blk_drv Respawn/Rebind, Lazy-Move Race & Persistence ---- */
static _Noreturn void w3_test_neg9_smp(void) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, nic_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, &nic_s, &files_s, &disp_s);
    unsigned ap1_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    u64 ap1_gen = doms[ap1_s].dom_gen;

    /* 1. alien-pic (g1) persists "neg9.log" in Space 3 (files -> blk_drv OP_BLK_FLUSH -> fdatasync). */
    static const char log_name[] = "neg9.log";
    static const char log_body[] = "capstone-neg9-persisted\n";
    u8 creq[20 + 8 + 24];
    p64(creq, 0, 3ull);
    p32(creq, 8, 1u);
    p32(creq, 12, 31u);
    w2_p16(creq, 16, 8u);
    w2_p16(creq, 18, 24u);
    memcpy(creq + 20, log_name, 8);
    memcpy(creq + 28, log_body, 24);
    u32 err = 0;
    if (w3_rpc_env(ap1_s, CAP_EP_FILES, DOM_FILES, OP_FS_CREATE, 0, creq, sizeof creq, 9701ull, 0, &err, 0, 0, 3000) <
            0 ||
        err != CAP_ERR_OK)
        test_fail("neg9_create", (i64)err);

    /* 1b. Persist 15 additional Space-3 objects (obj_id 2..16 = 0x10) so both MAX_OBJS >= 18 and
     *     multi-nibble depth-14 Radix-16 Merkle trie roots (obj_id=16) are verified on disk by --verify-fs-region! */
    for (u32 idx = 2u; idx <= 16u; ++idx) {
        char sname[8] = {'s', '3', '_', (char)('0' + (idx / 10u)), (char)('0' + (idx % 10u)), '.', 'l', 'g'};
        u8 xreq[20 + 8 + 8];
        p64(xreq, 0, 3ull);
        p32(xreq, 8, 1u);
        p32(xreq, 12, 31u);
        w2_p16(xreq, 16, 8u);
        w2_p16(xreq, 18, 8u);
        memcpy(xreq + 20, sname, 8);
        memcpy(xreq + 28, "r16-ok!\n", 8);
        if (w3_rpc_env(ap1_s, CAP_EP_FILES, DOM_FILES, OP_FS_CREATE, 0, xreq, sizeof xreq, 9710ull + idx, 0, &err, 0, 0,
                       3000) < 0 ||
            err != CAP_ERR_OK)
            test_fail("neg9_create16", (i64)((idx << 16) | err));
    }

    /* Mint a Cap32 handle h_g1 bound to g1 so we can verify stale g1 fails CAP_ERR_STALE after respawn! */
    u64 h_g1 = w3_mint_consent_for_obj(disp_s, ap1_s, 0, 0, 0);

    /* 2. Crash alien-pic (g1) via fault (Cut-1 + Cut-2 quiescence reclaim on 4 vCPUs while files & display stay live). */
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(ap1_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    if (!dom_is_live_slot((unsigned)files_s) || !dom_is_live_slot(disp_s)) test_fail("neg9_svcs_alive1", -1);

    /* 3. Respawn alien-pic (g2 > g1) and verify stale g1 handle fails CAP_ERR_STALE! */
    u64 pool_before_ap2 = test_count_free_pool();
    unsigned ap2_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    u64 ap2_gen = doms[ap2_s].dom_gen;
    if (ap2_gen <= ap1_gen) test_fail("neg9_g2_gen", -1);
    u64 outc = 0, stg = 0;
    if (w3_send_0301(ap2_s, h_g1, 0x0a2a0001u, 4242u, 9702ull, &err, &outc, &stg, 0) < 0)
        test_fail("neg9_stale_g1_rpc", -1);
    if (err != CAP_ERR_STALE) test_fail("neg9_stale_g1_err", (i64)err);

    /* 4. SYS_DOMAIN_KILL equivalent on alien-pic (g2) + Cut-2 lazy-move dequeue race with EXACT == frame conservation! */
    u64 mv_va = U_HEAP + 94ull * PG;
    if (sys_mem_cap(ap2_s, SYS_MEM_ALLOC_PAGES, mv_va, 1) != 1) test_fail("neg9_mv_alloc", -1);
    u64 tk_mv = 0;
    if (w1_call_send(ap2_s, CAP_EP_DISPLAY, (u64)OP_UI_SUBMIT_DL, mv_va, 0, &tk_mv) != 0)
        test_fail("neg9_mv_send", -1);
    (void)sys_mem_cap(ap2_s, SYS_MEM_UNMAP, mv_va, 1);
    /* Kill ap2_s while its moved page is sitting in disp_s's lazy U_MOVE ring, then dequeue & unmap! */
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(ap2_s, END_KILLED, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    u64 d_rdx = 0, d_pva = 0, d_rtok = 0;
    if (w1_call_recv(disp_s, &d_rdx, &d_pva, &d_rtok) < 0 || !d_pva) test_fail("neg9_mv_deq", -1);
    (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, d_pva, 1);
    while (capstone_reaper_step()) {
    }
    if (test_count_free_pool() != pool_before_ap2)
        test_fail("neg9_mv_leak", (i64)(pool_before_ap2 - test_count_free_pool()));

    /* 4b. Unread moved-page Cut-2 retirement, dead-requester ReplyTicket reclaim invariant (Cut-2 Step 1),
     *     and atomic multi-page U_MOVE SYS_MEM_UNMAP AOS_EBUSY rollback. */
    {
        /* Existing Cut-2 Step 1 invariant pin: step 4's tk_mv (req_dom=ap2_gen, never replied) MUST be reclaimed. */
        for (unsigned ti = 0; ti < REPLY_TICKET_CAP; ++ti) {
            if (g_tickets[ti].state != TICKET_FREE && g_tickets[ti].req_dom_id == DOM_ALIEN_PIC &&
                g_tickets[ti].req_dom_gen == ap2_gen)
                test_fail("neg9_dead_req_ticket_leak", (i64)ti);
        }

        /* Spawn ap2b, send 2 moved pages to disp_s: dequeue page 0 (slot 0 -> MAPPED), leave page 1 UNREAD
         * (slot 1 -> PUBLISHED), verify multi-page U_MOVE unmap(0, 2) -> AOS_EBUSY with ZERO frame leak, then
         * kill+reap ap2b BEFORE disp_s dequeues page 1 -> Cut-2 MUST detach slot 1 (MOVE_SLOT_FREE, zero leaked
         * G_POOL frames) and reclaim its ReplyTicket. */
        u64 pool_b4 = test_count_free_pool();
        unsigned ap2b_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
        u64 ap2b_gen = doms[ap2b_s].dom_gen;
        u64 va0 = U_HEAP + 92ull * PG, va1 = U_HEAP + 93ull * PG;
        if (sys_mem_cap(ap2b_s, SYS_MEM_ALLOC_PAGES, va0, 2) != 2) test_fail("neg9_4b_alloc", -1);
        u64 tk0 = 0, tk1 = 0;
        if (w1_call_send(ap2b_s, CAP_EP_DISPLAY, (u64)OP_UI_SUBMIT_DL, va0, 0, &tk0) != 0)
            test_fail("neg9_4b_send0", -1);
        if (w1_call_send(ap2b_s, CAP_EP_DISPLAY, (u64)OP_UI_SUBMIT_DL, va1, 0, &tk1) != 0)
            test_fail("neg9_4b_send1", -1);
        (void)sys_mem_cap(ap2b_s, SYS_MEM_UNMAP, va0, 2);
        /* Dequeue message 0 -> slot 0 becomes MOVE_SLOT_MAPPED, while slot 1 stays MOVE_SLOT_PUBLISHED. */
        u64 rdx0 = 0, pva0 = 0, rtok0 = 0;
        if (w1_call_recv(disp_s, &rdx0, &pva0, &rtok0) < 0 || pva0 != U_MOVE) test_fail("neg9_4b_deq0", (i64)pva0);
        if (doms[disp_s].move_slot_state[0] != MOVE_SLOT_MAPPED ||
            doms[disp_s].move_slot_state[1] != MOVE_SLOT_PUBLISHED)
            test_fail("neg9_4b_states", -1);
        /* Multi-page unmap [U_MOVE, +2 pages) MUST fail AOS_EBUSY without unmapping or leaking slot 0. */
        if (sys_mem_cap(disp_s, SYS_MEM_UNMAP, U_MOVE, 2) != AOS_EBUSY) test_fail("neg9_4b_ebusy", -1);
        if (doms[disp_s].move_slot_state[0] != MOVE_SLOT_MAPPED || upt_lookup(dom_pt(disp_s), PG, (i64)U_MOVE, 0) < 0)
            test_fail("neg9_4b_unmap_corrupt", -1);
        /* Cleanly unmap slot 0 now. */
        if (sys_mem_cap(disp_s, SYS_MEM_UNMAP, U_MOVE, 1) != 1) test_fail("neg9_4b_unmap0", -1);
        /* Kill and Cut-2 reap ap2b while message 1 (slot 1) is STILL unread in disp_s->ring32. */
        srf = spin_lock_irqsave(&sched_lock);
        cut1_end_locked(ap2b_s, END_KILLED, -1);
        spin_unlock_irqrestore(&sched_lock, srf);
        while (capstone_reaper_step()) {
        }
        if (doms[disp_s].move_slot_state[1] != MOVE_SLOT_FREE || doms[disp_s].move_pa[1] != 0)
            test_fail("neg9_4b_slot_leak", (i64)doms[disp_s].move_slot_state[1]);
        for (unsigned ti = 0; ti < REPLY_TICKET_CAP; ++ti) {
            if (g_tickets[ti].state != TICKET_FREE && g_tickets[ti].req_dom_id == DOM_ALIEN_PIC &&
                g_tickets[ti].req_dom_gen == ap2b_gen)
                test_fail("neg9_4b_ticket_leak", (i64)ti);
        }
        /* Dequeuing disp_s must see EAGAIN (retired entry skipped cleanly) and exact G_POOL conservation. */
        u64 rdx1 = 0, pva1 = 0, rtok1 = 0;
        if (w1_call_recv(disp_s, &rdx1, &pva1, &rtok1) != AOS_EAGAIN) test_fail("neg9_4b_retired_skip", -1);
        if (test_count_free_pool() != pool_b4)
            test_fail("neg9_4b_frame_leak", (i64)(pool_b4 - test_count_free_pool()));
        ap2_gen = ap2b_gen;
    }

    /* 5. blk_drv (40) crash -> Cut-2 reclaim -> respawn (blk_g2 > blk_g1) -> genuinely respawn files (files2)
     *    and display (disp2) so files2 re-mounts Region 3 from REAL DISK through blk2 and publishes SYS_SVC_READY
     *    observing blk2's exact dom_gen, and disp2 publishes SYS_SVC_READY observing files2! */
    u64 blk_g1 = doms[blk_s].dom_gen;
    u64 files_g1 = doms[files_s].dom_gen;
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)blk_s, END_FAULT, -1);
    cut1_end_locked((unsigned)files_s, END_KILLED, -1);
    cut1_end_locked(disp_s, END_KILLED, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("neg9_blk_respawn", -1);
    int blk2_s = test_wait_svc_ready(DOM_BLK_DRV, 3000);
    if (blk2_s < 0 || doms[blk2_s].dom_gen <= blk_g1) test_fail("neg9_blk2_rdy", blk2_s);
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("neg9_files_respawn", -1);
    int files2_s = test_wait_svc_ready(DOM_FILES, 3000);
    if (files2_s < 0 || doms[files2_s].dom_gen <= files_g1 ||
        __atomic_load_n(&doms[files2_s].svc_ready, __ATOMIC_SEQ_CST) != 1u)
        test_fail("neg9_files2_rdy", files2_s);
    if (spawn_from_snapshot(DOM_DISPLAY, (int)init_s) < 0) test_fail("neg9_disp_respawn", -1);
    int disp2_s = test_wait_svc_ready(DOM_DISPLAY, 3000);
    if (disp2_s < 0 || __atomic_load_n(&doms[disp2_s].svc_ready, __ATOMIC_SEQ_CST) != 1u)
        test_fail("neg9_disp2_rdy", disp2_s);

    /* 6. Respawn alien-pic (g3 > g2) and read back "neg9.log" from REAL DISK via respawned files2 -> respawned blk2! */
    unsigned ap3_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    if (doms[ap3_s].dom_gen <= ap2_gen) test_fail("neg9_g3_gen", -1);
    u8 rreq[20];
    p64(rreq, 0, 3ull);
    w2_p16(rreq, 8, 8u);
    w2_p16(rreq, 10, 0u);
    memcpy(rreq + 12, log_name, 8);
    u64 rpva = 0;
    if (w3_rpc_env(ap3_s, CAP_EP_FILES, DOM_FILES, OP_FS_READ, 0, rreq, 20, 9703ull, &rpva, &err, 0, 0, 3000) < 0 ||
        err != CAP_ERR_OK || !rpva)
        test_fail("neg9_readback", (i64)err);
    u8 rbuf[64];
    if (!dom_copy_from_user(ap3_s, rbuf, rpva + 72, 32)) test_fail("neg9_rb_cp", -1);
    (void)sys_mem_cap(ap3_s, SYS_MEM_UNMAP, rpva, 1);
    u16 rblen = rd_u16(rbuf, 0);
    if (rblen != 24u || !mem_eq(rbuf + 4, (const u8 *)log_body, 24)) test_fail("neg9_rb_data", (i64)rblen);

    test_stop_smp_timer();
    print("CAPSTONE_NEG9_SMP_OK crash_g1=1 stale_g1=1 kill_g2=1 lazy_move_conserved=1 blk_respawn_rebind=1 readback=1\n");
    poweroff(0);
}

/* ---- Mode 192: CAP-B3 Crash-Reclaim-Respawn Recovery Latency Benchmark (4-vCPU KVM) ---- */
static _Noreturn void w3_bench_b3(void) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, nic_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, &nic_s, &files_s, &disp_s);
    unsigned ap1_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    u64 ap1_gen = doms[ap1_s].dom_gen;

    /* Warm healthy IPC between alien-pic (g1) and files (3) before fault injection. */
    static const char probe_name[] = "export.log";
    u8 sreq[22];
    p64(sreq, 0, 3ull);
    w2_p16(sreq, 8, 10u);
    w2_p16(sreq, 10, 0u);
    memcpy(sreq + 12, probe_name, 10);
    u32 err = 0;
    if (w3_rpc_env(ap1_s, CAP_EP_FILES, DOM_FILES, OP_FS_STAT, 0, sreq, sizeof sreq, 9801ull, 0, &err, 0, 0, 3000) < 0 ||
        (err != CAP_ERR_OK && err != CAP_ERR_ENOENT))
        test_fail("bench_b3_warm", (i64)err);

    /* Timed cut: REAL hardware Ring-3 #PF (vector 14 on unmapped VA 0x401f0000) on a sibling vCPU
     * -> trap_dispatch -> domain_fault -> capstone_cut1_fault (captures g_b3_pf_start_ns) -> Cut-1
     * + Cut-2 quiescence reaper (tlb_shoot/tlb_wait + as_destroy_capstone + fpu_scrub)
     * -> init respawn (g2 > g1) -> first healthy IPC reply from files (3). */
    __atomic_store_n(&g_b3_pf_start_ns, 0ull, __ATOMIC_RELEASE);
    __atomic_store_n(&g_b3_pf_watch_slot, (int)ap1_s, __ATOMIC_RELEASE);
    {
        u64 srf = spin_lock_irqsave(&sched_lock);
        u64 *ctx = (u64 *)(st + ST_DOM(ap1_s) + D_CTX);
        ctx[F_RIP] = 0x401f0000ull; /* unmapped VA in [U_SHARED+PG, U_STACK_LO) -> hardware #PF */
        __atomic_store_n((u32 *)(st + ST_DOM(ap1_s) + D_STATE), DS_RUNNABLE, __ATOMIC_SEQ_CST);
        spin_unlock_irqrestore(&sched_lock, srf);
        for (unsigned k = 1; k < ncpu; ++k) kick_cpu(k);
    }
    u64 wait_t0 = rdtsc(), wait_lim = 2000ull * tsc_khz;
    u64 t0_ns = 0;
    while (!(t0_ns = __atomic_load_n(&g_b3_pf_start_ns, __ATOMIC_ACQUIRE))) {
        (void)capstone_reaper_step();
        if (rdtsc() - wait_t0 > wait_lim) test_fail("bench_b3_pf_timeout", -1);
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    u64 pf_vec = doms[ap1_s].fvec;
    if (pf_vec != 14ull) test_fail("bench_b3_pf_vec", (i64)pf_vec);
    while (doms[ap1_s].used) {
        if (!capstone_reaper_step()) __asm__ volatile("sti; pause; cli" ::: "memory");
        if (rdtsc() - wait_t0 > wait_lim) test_fail("bench_b3_reap_timeout", -1);
    }
    __atomic_store_n(&g_b3_pf_watch_slot, -1, __ATOMIC_RELEASE);
    unsigned ap2_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    u64 ap2_gen = doms[ap2_s].dom_gen;
    if (ap2_gen <= ap1_gen) test_fail("bench_b3_gen", -1);
    err = 0;
    if (w3_rpc_env(ap2_s, CAP_EP_FILES, DOM_FILES, OP_FS_STAT, 0, sreq, sizeof sreq, 9802ull, 0, &err, 0, 0, 3000) < 0 ||
        (err != CAP_ERR_OK && err != CAP_ERR_ENOENT))
        test_fail("bench_b3_reply", (i64)err);
    u64 t1_ns = clock_ns();

    if (!dom_is_live_slot((unsigned)files_s) || !dom_is_live_slot(disp_s)) test_fail("bench_b3_svcs", -1);
    if (t1_ns <= t0_ns) test_fail("bench_b3_clock", -1);
    u64 rec_ns = t1_ns - t0_ns;
    test_stop_smp_timer();
    print("CAP_TSC_SKEW max_us=");
    num(g_max_vcpu_tsc_skew_us);
    kv("rtt_us", g_max_vcpu_tsc_rtt_us);
    print("\n");
    print("CAP_B3_GUEST pf_vec=");
    num(pf_vec);
    kv("recovery_us", rec_ns / 1000ull);
    kv("recovery_ns", rec_ns);
    kv("g1", ap1_gen);
    kv("g2", ap2_gen);
    print("\n");
    poweroff(0);
}

/* ---- Mode 2107: CAP-B4 True Ring-3 SYS_KEYSTORE_OP Round-Trip Micro-Benchmark (4-vCPU KVM) ----
 * Strictly compiled under -DCAPSTONE_W1_TESTS (0 bytes in release unified.elf).
 * Executes real Ring-3 (CPL=3) SYSCALL + pinned copyout loops for:
 *   1) KS_OP_COUNTER_READ (DOM_INIT, 8 B copyout, 3 warmup + 15 timed ops)
 *   2) KS_OP_AOSK_SEAL_BLOCK (DOM_FILES, 4056 B copyin + bitsliced CT AES-256-GCM-SIV + 4096 B copyout, 3+15 ops)
 * Bracketed in Ring 3 with serialized lfence; rdtsc; lfence and fail-closed return & payload checks on every call. */
struct r3_ks_bench_ctl {
    u64 ks_cap;     /* +0  */
    u64 op;         /* +8  */
    u64 buf_va;     /* +16 */
    u64 buf_len;    /* +24 */
    u64 warmup;     /* +32 */
    u64 iters;      /* +40 */
    u64 mode;       /* +48: 0 = COUNTER_READ, 1 = SEAL_BLOCK */
    u64 tx_token;   /* +56 */
    u64 expect_svn; /* +64 */
    u64 sum_cycles; /* +72 (out) */
    u64 fail_code;  /* +80 (out) */
    u64 iters_done; /* +88 (out) */
};

extern const u8 r3_ks_bench_start[];
extern const u8 r3_ks_bench_end[];
__asm__(
    ".section .rodata\n"
    ".balign 16\n"
    "r3_ks_bench_start:\n"
    "  movq %rdi, %rbx\n"          /* rbx = ctl */
    "  movq 16(%rbx), %rbp\n"      /* rbp = buf_va */
    "  xorl %r12d, %r12d\n"        /* r12 = i = 0 */
    "  movq 32(%rbx), %r13\n"
    "  addq 40(%rbx), %r13\n"      /* r13 = warmup + iters */
    "  xorl %r14d, %r14d\n"        /* r14 = sum_cycles */
    "1:\n"
    "  cmpq %r13, %r12\n"
    "  jae 5f\n"
    "  cmpq $0, 48(%rbx)\n"        /* mode == 0 (COUNTER_READ) ? */
    "  jne 2f\n"
    "  movq $0, 0(%rbp)\n"         /* zero dst qword before copyout */
    "  jmp 3f\n"
    "2:\n"                         /* mode == 1 (SEAL_BLOCK): populate 24 B header */
    "  movq 56(%rbx), %rax\n"
    "  movq %rax, 0(%rbp)\n"       /* +0: tx_token */
    "  movl %r12d, 8(%rbp)\n"      /* +8: block_seq = i */
    "  movl $0, 12(%rbp)\n"        /* +12: flags=0, reserved=0 */
    "  movl $4032, 16(%rbp)\n"     /* +16: payload_len = 4032 */
    "  movl $0, 20(%rbp)\n"        /* +20: reserved2 = 0 */
    "3:\n"
    "  movq 0(%rbx), %rdi\n"       /* ks_cap */
    "  movq 8(%rbx), %rsi\n"       /* op */
    "  xorl %r10d, %r10d\n"        /* arg2 = 0 */
    "  movq %rbp, %r8\n"           /* buf_va */
    "  movq 24(%rbx), %r9\n"       /* buf_len */
    "  lfence\n"
    "  rdtsc\n"
    "  shlq $32, %rdx\n"
    "  orq %rdx, %rax\n"
    "  movq %rax, %r15\n"          /* r15 = t0 */
    "  lfence\n"
    "  xorl %edx, %edx\n"          /* arg1 = 0 */
    "  movl $27, %eax\n"           /* SYS_KEYSTORE_OP */
    "  syscall\n"
    "  movq %rax, %rcx\n"          /* save rc */
    "  movq %rdx, %r11\n"          /* save outcome */
    "  lfence\n"
    "  rdtsc\n"
    "  shlq $32, %rdx\n"
    "  orq %rdx, %rax\n"
    "  lfence\n"
    "  subq %r15, %rax\n"          /* rax = delta_cycles */
    "  testq %rcx, %rcx\n"         /* fail closed on rc != 0 */
    "  jnz 6f\n"
    "  testq %r11, %r11\n"         /* fail closed on outcome != BOOT_OK (0) */
    "  jnz 7f\n"
    "  cmpq $0, 48(%rbx)\n"
    "  jne 4f\n"
    "  movq 0(%rbp), %rcx\n"
    "  cmpq 64(%rbx), %rcx\n"      /* verify copied-out effective_svn */
    "  jne 8f\n"
    "  jmp 9f\n"
    "4:\n"
    "  movabsq $0x314b4c424b534f41, %rcx\n" /* "AOSKBLK1" LE */
    "  cmpq %rcx, 0(%rbp)\n"
    "  jne 8f\n"
    "  cmpl %r12d, 32(%rbp)\n"     /* verify copied-out block_seq == i */
    "  jne 8f\n"
    "9:\n"
    "  cmpq 32(%rbx), %r12\n"      /* i >= warmup? */
    "  jb 10f\n"
    "  addq %rax, %r14\n"
    "  incq 88(%rbx)\n"
    "10:\n"
    "  incq %r12\n"
    "  jmp 1b\n"
    "5:\n"
    "  movq %r14, 72(%rbx)\n"
    "  movq $0, 80(%rbx)\n"
    "  xorl %edi, %edi\n"
    "  movl $16, %eax\n"           /* SYS_EXIT(0) */
    "  syscall\n"
    "  ud2\n"
    "6:\n"
    "  movq $1, 80(%rbx)\n"
    "  jmp 11f\n"
    "7:\n"
    "  movq $2, 80(%rbx)\n"
    "  jmp 11f\n"
    "8:\n"
    "  movq $3, 80(%rbx)\n"
    "11:\n"
    "  movq $1, %rdi\n"
    "  movl $16, %eax\n"           /* SYS_EXIT(1) */
    "  syscall\n"
    "  ud2\n"
    "r3_ks_bench_end:\n"
    ".previous\n"
);

static void w3_run_r3_ks_stub(unsigned slot, struct r3_ks_bench_ctl *ctl_inout) {
    u64 code_va = U_HEAP + 0x20000ull;
    u64 ctl_va = U_HEAP;
    u64 buf_va = U_HEAP + PG;
    u64 code_len = (u64)(r3_ks_bench_end - r3_ks_bench_start);
    if (code_len == 0 || code_len > PG) test_fail("b4_r3_codelen", (i64)code_len);
    if (dom_map_fresh(slot, code_va, 2) != 0) test_fail("b4_r3_map_code", -1); /* strict W^X RX */
    if (dom_map_fresh(slot, ctl_va, 1) != 0) test_fail("b4_r3_map_ctl", -1);
    if (dom_map_fresh(slot, buf_va, 1) != 0) test_fail("b4_r3_map_buf", -1);
    i64 pa_code = upt_lookup(dom_pt(slot), PG, (i64)code_va, 0);
    i64 pa_ctl = upt_lookup(dom_pt(slot), PG, (i64)ctl_va, 1);
    if (pa_code < 0 || pa_ctl < 0) test_fail("b4_r3_pa", -1);
    memcpy(pa_ptr((u64)pa_code), r3_ks_bench_start, (size_t)code_len);
    ctl_inout->buf_va = buf_va;
    ctl_inout->sum_cycles = 0;
    ctl_inout->fail_code = 99;
    ctl_inout->iters_done = 0;
    memcpy(pa_ptr((u64)pa_ctl), ctl_inout, sizeof *ctl_inout);

    {
        u64 srf = spin_lock_irqsave(&sched_lock);
        u64 *ctx = (u64 *)(st + ST_DOM(slot) + D_CTX);
        ctx[F_RIP] = code_va;
        ctx[F_RDI] = ctl_va;
        ctx[F_RSP] = U_STACK_TOP;
        __atomic_store_n((u32 *)(st + ST_DOM(slot) + D_STATE), DS_RUNNABLE, __ATOMIC_SEQ_CST);
        spin_unlock_irqrestore(&sched_lock, srf);
        for (unsigned k = 1; k < ncpu; ++k) kick_cpu(k);
    }

    /* Wait until Ring-3 invokes SYS_EXIT -> DS_DYING, then read ctl BEFORE reaping frees pa_ctl. */
    u64 t0 = rdtsc(), lim = 5000ull * tsc_khz;
    while (__atomic_load_n((u32 *)(st + ST_DOM(slot) + D_STATE), __ATOMIC_ACQUIRE) != DS_DYING) {
        if (rdtsc() - t0 > lim) test_fail("b4_r3_timeout", (i64)ctl_inout->mode);
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    memcpy(ctl_inout, pa_ptr((u64)pa_ctl), sizeof *ctl_inout);
    while (doms[slot].used) {
        if (!capstone_reaper_step()) __asm__ volatile("sti; pause; cli" ::: "memory");
        if (rdtsc() - t0 > lim) test_fail("b4_r3_reap_timeout", (i64)ctl_inout->mode);
    }
    if (ctl_inout->fail_code != 0 || ctl_inout->iters_done != ctl_inout->iters || ctl_inout->sum_cycles == 0)
        test_fail("b4_r3_exec", (i64)ctl_inout->fail_code);
}

static _Noreturn void w3_bench_b4_ring3(void) {
    const struct boot_info_cap *bi = (const struct boot_info_cap *)(uintptr_t)G_BOOT_INFO;
    if (!(bi->flags & G_BOOT_INFO_FLAG_TPM)) test_fail("b4_r3_no_tpm", -1);

    test_start_smp_timer();

    /* 1. Spawn parked init (dom 2), blk_drv (marked ready so files dep check passes), and files (dom 3). */
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    u64 init_gen = doms[init_s].dom_gen;
    u64 root_cap = (1ull << 32) | 0ull;

    unsigned blk_s = w1_spawn_parked(DOM_BLK_DRV, (int)init_s);
    __atomic_store_n(&doms[blk_s].svc_ready, 1u, __ATOMIC_SEQ_CST);
    doms[blk_s].ready_ver = 1ull;

    unsigned files_s = w1_spawn_parked(DOM_FILES, (int)init_s);
    u64 files_gen = doms[files_s].dom_gen;

    /* Mint files_cap + GENESIS + RESERVE(block_count=18) for DOM_FILES before init runs & exits. */
    u8 mint_buf[32];
    memset(mint_buf, 0, sizeof mint_buf);
    p32(mint_buf, 0, DOM_FILES);
    p32(mint_buf, 4, KS_OP_MASK_R3);
    p32(mint_buf, 8, 0u);
    p32(mint_buf, 12, 0u);
    memcpy(mint_buf + 16, "AOSKREGION3", 11);
    mint_buf[31] = 1u;
    u64 rdx = 0;
    if (kkeystore_syscall(ST_ND, DOM_INIT, init_gen, root_cap, KS_OP_CAP_MINT, 0, 0, (u64)mint_buf, 32, &rdx) != 0)
        test_fail("b4_r3_mint", (i64)rdx);
    u64 files_cap = g64(mint_buf, 0);

    u8 rec[56];
    memset(rec, 0, sizeof rec);
    if (kkeystore_syscall(ST_ND, DOM_FILES, files_gen, files_cap, KS_OP_AOSK_RECONCILE, 0, 0, (u64)rec, 56, &rdx) != 0)
        test_fail("b4_r3_reconcile", (i64)rdx);
    u64 cur_gen = g64(rec, 0);
    if (rec[52] == 0u) {
        u8 gen_out[48];
        if (kkeystore_syscall(ST_ND, DOM_FILES, files_gen, files_cap, KS_OP_AOSK_GENESIS, 0, 0, (u64)gen_out, 48, &rdx) != 0)
            test_fail("b4_r3_genesis", (i64)rdx);
        cur_gen = g64(gen_out, 0);
    }
    u8 res_buf[24];
    memset(res_buf, 0, sizeof res_buf);
    p64(res_buf, 0, cur_gen + 1ull);
    p32(res_buf, 8, 18u); /* 3 warmup + 15 timed KS_OP_AOSK_SEAL_BLOCK calls */
    p32(res_buf, 12, 0u);
    if (kkeystore_syscall(ST_ND, DOM_FILES, files_gen, files_cap, KS_OP_AOSK_RESERVE, 0, 0, (u64)res_buf, 24, &rdx) != 0)
        test_fail("b4_r3_reserve", (i64)rdx);
    u64 tx_tok = g64(res_buf, 0);

    /* Phase 1: Real Ring-3 SYS_KEYSTORE_OP(KS_OP_AOSK_SEAL_BLOCK) in DOM_FILES (3 warmup + 15 timed)
     * while parent DOM_INIT is still live so files_cap ancestry is valid. */
    struct r3_ks_bench_ctl ctl2;
    memset(&ctl2, 0, sizeof ctl2);
    ctl2.ks_cap = files_cap;
    ctl2.op = KS_OP_AOSK_SEAL_BLOCK;
    ctl2.buf_len = 4096u;
    ctl2.warmup = 3u;
    ctl2.iters = 15u;
    ctl2.mode = 1u;
    ctl2.tx_token = tx_tok;
    w3_run_r3_ks_stub(files_s, &ctl2);

    /* Phase 2: Real Ring-3 SYS_KEYSTORE_OP(KS_OP_COUNTER_READ) in DOM_INIT (3 warmup + 15 timed). */
    struct r3_ks_bench_ctl ctl1;
    memset(&ctl1, 0, sizeof ctl1);
    ctl1.ks_cap = root_cap;
    ctl1.op = KS_OP_COUNTER_READ;
    ctl1.buf_len = 8u;
    ctl1.warmup = 3u;
    ctl1.iters = 15u;
    ctl1.mode = 0u;
    ctl1.expect_svn = g_tpm_effective_svn;
    w3_run_r3_ks_stub(init_s, &ctl1);

    test_stop_smp_timer();
    print("CAP_TSC_SKEW max_us=");
    num(g_max_vcpu_tsc_skew_us);
    kv("rtt_us", g_max_vcpu_tsc_rtt_us);
    print("\n");
    print("CAP_B4_RING3_CYCLES ctr_read=");
    num(ctl1.sum_cycles / 15ull);
    print(" seal_4k=");
    num(ctl2.sum_cycles / 15ull);
    print("\n");
    print("CAPSTONE_V21_TEST PASS cap_b4_ring3_bench\n");
    poweroff(0);
}

static _Noreturn void capstone_run_w3_test(u64 mode) {
    if (mode == 154) w3_test_neg5c_net();
    if (mode == 161) w3_test_neg6_ssrf();
    if (mode == 162) w3_test_neg6_cls2();
    if (mode == 177) w3_test_neg7_net();
    if (mode == 178) w3_test_neg7_silent();
    if (mode == 179) w3_test_neg7_txhold();
    if (mode == 184) w3_test_neg8_nic();
    if (mode == 191) w3_test_neg9_smp();
    if (mode == 192) w3_bench_b3();
    if (mode == 2107) w3_bench_b4_ring3();
    test_fail("unknown_w3_mode", (i64)mode);
}
