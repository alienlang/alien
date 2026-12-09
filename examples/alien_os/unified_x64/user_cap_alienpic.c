/* AlienOS Capstone Wave-2 Ring-3 AlienPic Application (dom_id = 6).
 * Submits a client display list to display (14) via OP_UI_SUBMIT_DL (triggering Group-0 KEY_E),
 * acquires a Root-10 gesture token via OP_UI_POLL_GESTURE(block_500ms), requests consent via
 * OP_UI_CONSENT_REQ (5,000 ms TTL), receives the owner-minted one-shot Cap32 handle h via the
 * certified ReplyTicket ABI, prints CAPSTONE_W2_OK handle=<hex> elapsed_ms=<ms>, and exits 0. */
#include "user_cap_rt.h"

static i64 cap_rpc(u64 ep_cap, u32 expect_src, u16 op, u64 cap32_h, const u8 *pl, u16 plen, u64 op_id, u64 *out_pva,
                   u32 *out_src) {
    *out_pva = 0;
    if (out_src) *out_src = 0;
    u64 tx_va = U_HEAP + 4096ull;
    if (sys2(SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1) return -1;
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
    struct cap_ipc_env *env = (struct cap_ipc_env *)(uintptr_t)tx_va;
    u_memset((void *)(uintptr_t)tx_va, 0, 4096);
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = op;
    env->src_dom_id = (u32)id->dom_id;
    env->src_dom_gen = id->dom_gen;
    env->cap32_handle = cap32_h;
    env->arg3 = op_id;
    if (plen > 0 && pl) u_memcpy((u8 *)(uintptr_t)(tx_va + 72), pl, plen);
    u64 tok = 0;
    i64 sr = cap_sys_send(ep_cap, cap_msg_req_env(op, plen, (u16)(op_id & 0x3fffu)), tx_va, 0, &tok);
    (void)sys2(SYS_MEM_UNMAP, tx_va, 1);
    if (sr != 0) return -1;
    for (;;) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
        if (rep < 0) continue;
        u32 src_dom = (u32)(rdx >> 32);
        if (rtok == tok && src_dom == DOM_KERNEL && expect_src != DOM_KERNEL) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (out_src) *out_src = DOM_KERNEL;
            return rep;
        }
        if (rtok != tok || src_dom != expect_src) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            continue;
        }
        if (out_src) *out_src = src_dom;
        *out_pva = pva;
        return rep;
    }
}

static i64 disp_rpc(u16 op, const u8 *pl, u16 plen, u64 op_id, u64 *out_pva, u32 *out_src) {
    return cap_rpc(CAP_EP_DISPLAY, DOM_DISPLAY, op, 0ull, pl, plen, op_id, out_pva, out_src);
}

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
    if (sys2(SYS_SVC_READY, U_HEAP + 512, 0ull) <= 0) return 3;

    u64 t_start_ns = (u64)sys0(SYS_CLOCK_NS);

    /* 1. Submit client display list painting a distinct teal-sky scene in [0, 320) x [0, 168). */
    u8 dl[4 + 3 * 12];
    u_p16(dl, 0, 3u); /* 3 rects */
    u_p16(dl, 2, 0u);
    /* Rect 0: full teal-sky backdrop (0xff106080) */
    u_p16(dl, 4, 0u); u_p16(dl, 6, 0u); u_p16(dl, 8, 320u); u_p16(dl, 10, 168u); u_p32(dl, 12, 0xff106080u);
    /* Rect 1: warm golden sunset accent (0xffffb300) */
    u_p16(dl, 16, 40u); u_p16(dl, 18, 24u); u_p16(dl, 20, 240u); u_p16(dl, 22, 96u); u_p32(dl, 24, 0xffffb300u);
    /* Rect 2: deep ocean horizon bar (0xff004d40) */
    u_p16(dl, 28, 0u); u_p16(dl, 30, 128u); u_p16(dl, 32, 320u); u_p16(dl, 34, 40u); u_p32(dl, 36, 0xff004d40u);

    u64 pva = 0;
    u32 src_dom = 0;
    i64 rep = disp_rpc(OP_UI_SUBMIT_DL, dl, sizeof dl, 201ull, &pva, &src_dom);
    if (rep < 0 || !pva || ((rep >> 16) & 0xffffu) != 0) {
        if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
        return 4;
    }
    (void)sys2(SYS_MEM_UNMAP, pva, 1);

    /* 2. Poll Root-10 gesture token (block_500ms). */
    u8 pg_req[8];
    u_p32(pg_req, 0, 1u); /* wait_flags = 1 (block_500ms) */
    u_p32(pg_req, 4, 0u);
    rep = disp_rpc(OP_UI_POLL_GESTURE, pg_req, sizeof pg_req, 202ull, &pva, &src_dom);
    if (rep < 0 || !pva || ((rep >> 16) & 0xffffu) != 0) {
        u32 err = rep >= 0 ? (u32)((rep >> 16) & 0xffffu) : 0xffffu;
        if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
        struct line el = {.n = 0};
        l_str(&el, "CAPSTONE_W2_GESTURE_ERR");
        l_kv(&el, "src", (i64)src_dom);
        l_kv(&el, "err", (i64)err);
        l_end(&el);
        return 5;
    }
    u64 gesture_tok_id = u_g64((const u8 *)(uintptr_t)(pva + 72), 0);
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
    if (gesture_tok_id == 0ull) return 6;

    /* 3. Request user consent for LAN UDP export to 10.42.0.1:4242. */
    u8 creq[20];
    u_p64(creq, 0, gesture_tok_id);
    u_p32(creq, 8, 16u);         /* sink = SINK-NET-LAN (16) */
    u_p32(creq, 12, 0x0a2a0001u); /* 10.42.0.1 */
    u_p16(creq, 16, 4242u);
    u_p16(creq, 18, 17u);        /* UDP */
    rep = disp_rpc(OP_UI_CONSENT_REQ, creq, sizeof creq, 203ull, &pva, &src_dom);
    if (rep < 0 || !pva || ((rep >> 16) & 0xffffu) != 0) {
        u32 err = rep >= 0 ? (u32)((rep >> 16) & 0xffffu) : 0xffffu;
        if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
        struct line el = {.n = 0};
        l_str(&el, "CAPSTONE_W2_CONSENT_ERR");
        l_kv(&el, "src", (i64)src_dom);
        l_kv(&el, "err", (i64)err);
        l_end(&el);
        return 7;
    }
    u64 cap32_h = u_g64((const u8 *)(uintptr_t)(pva + 72), 0);
    u64 overlay_flush_ns = u_g64((const u8 *)(uintptr_t)(pva + 72), 8);
    u64 confirm_ns = u_g64((const u8 *)(uintptr_t)(pva + 72), 16);
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
    if (cap32_h == 0ull) return 8;

    /* Detect Wave-3 mode via CAP_EP_NETBROKER presence (SYS_CAP_INSPECT). */
    i64 nb_cap = sys1(SYS_CAP_INSPECT, CAP_EP_NETBROKER);
    if (nb_cap < 0) {
        u64 elapsed_ms = ((u64)sys0(SYS_CLOCK_NS) - t_start_ns) / 1000000ull;
        struct line ln = {.n = 0};
        l_str(&ln, "CAPSTONE_W2_OK handle=");
        l_hex(&ln, cap32_h);
        l_kv(&ln, "elapsed_ms", (i64)elapsed_ms);
        l_end(&ln);
        return 0;
    }

    /* 4. Wave-3: Send 0x0301 OP_NET_CONSENT_UDP_SEND (h, 10.42.0.1:4242) to Ring-0 NetBroker. */
    u8 nreq[16];
    u_p64(nreq, 0, cap32_h);
    u_p32(nreq, 8, 0x0a2a0001u); /* 10.42.0.1 */
    u_p16(nreq, 12, 4242u);
    u_p16(nreq, 14, 0u);
    rep = cap_rpc(CAP_EP_NETBROKER, DOM_KERNEL, OP_NET_CONSENT_UDP_SEND, cap32_h, nreq, sizeof nreq, 204ull, &pva,
                  &src_dom);
    if (rep < 0 || !pva || ((rep >> 16) & 0xffffu) != 0) {
        u32 err = rep >= 0 ? (u32)((rep >> 16) & 0xffffu) : 0xffffu;
        if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
        struct line el = {.n = 0};
        l_str(&el, "CAPSTONE_W3_NET_ERR");
        l_kv(&el, "err", (i64)err);
        l_end(&el);
        return 9;
    }
    const struct cap_ipc_env *renv = (const struct cap_ipc_env *)(uintptr_t)pva;
    u16 rep_plen = (u16)((rep >> 32) & 0xffffu);
    const u8 *rpl = (const u8 *)(uintptr_t)(pva + 72);
    u16 rcpt_len = (rep_plen >= 52u) ? u_g16(rpl, 0) : 0u;
    u64 rcpt_wire_op_id = (rep_plen >= 52u) ? u_g64(rpl + 4, 8) : 0ull;
    int rcpt_ok = (rep_plen >= 52u) && (rcpt_len == 48u) && u_memeq(rpl + 4, "AOSRCPT1", 8) &&
                  (renv->arg1 != 0ull) && (rcpt_wire_op_id == renv->arg1) && (renv->arg3 == 204ull);
    u8 sha_or = 0;
    if (rcpt_ok) {
        for (u32 i = 0; i < 32; ++i) sha_or |= rpl[4 + 16 + i];
        if (sha_or == 0) rcpt_ok = 0;
    }
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
    if (!rcpt_ok) return 10;

    /* 5. Wave-3: Persist completion record in Space 3 (alienpic_logs) via files -> blk_drv!
     *    First export writes "export.log"; subsequent exports on the same disk pick the next unused
     *    monotonic suffix ("export2.log", "export3.log", ...) so repeated boots never wedge on EXIST. */
    static const char log_body[] = "capstone-w3-export-ok\n";
    u8 creq_fs[20 + 16 + 22];
    u_p64(creq_fs, 0, 3ull); /* space_id = 3 */
    u_p32(creq_fs, 8, 1u);   /* conf_cls = 1 */
    u_p32(creq_fs, 12, 23u); /* allowed_sinks = 23 */
    u_p16(creq_fs, 18, 22u); /* data_len */
    rep = -1;
    pva = 0;
    for (u32 seq = 1u; seq <= 16u; ++seq) {
        char name[16];
        u32 nlen = 0;
        u_memcpy(name, "export", 6);
        nlen = 6;
        if (seq >= 2u) {
            if (seq >= 10u) name[nlen++] = (char)('0' + (seq / 10u));
            name[nlen++] = (char)('0' + (seq % 10u));
        }
        u_memcpy(name + nlen, ".log", 4);
        nlen += 4;
        u_p16(creq_fs, 16, (u16)nlen);
        u_memcpy(creq_fs + 20, name, nlen);
        u_memcpy(creq_fs + 20 + nlen, log_body, 22);
        rep = cap_rpc(CAP_EP_FILES, DOM_FILES, OP_FS_CREATE, 0ull, creq_fs, (u16)(20u + nlen + 22u), 205ull, &pva,
                      &src_dom);
        if (rep >= 0 && ((rep >> 16) & 0xffffu) == CAP_ERR_EXIST) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            pva = 0;
            continue;
        }
        break;
    }
    if (rep < 0 || !pva || ((rep >> 16) & 0xffffu) != 0) {
        if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
        return 11;
    }
    u64 space3_oid = u_g64((const u8 *)(uintptr_t)(pva + 72), 0);
    (void)sys2(SYS_MEM_UNMAP, pva, 1);

    /* 6. Wave-3: Submit final updated UI frame to display (bright green success bar in 0..167)! */
    u8 dl2[4 + 3 * 12];
    u_p16(dl2, 0, 3u);
    u_p16(dl2, 2, 0u);
    u_p16(dl2, 4, 0u); u_p16(dl2, 6, 0u); u_p16(dl2, 8, 320u); u_p16(dl2, 10, 168u); u_p32(dl2, 12, 0xff106080u);
    u_p16(dl2, 16, 40u); u_p16(dl2, 18, 24u); u_p16(dl2, 20, 240u); u_p16(dl2, 22, 96u); u_p32(dl2, 24, 0xffffb300u);
    u_p16(dl2, 28, 0u); u_p16(dl2, 30, 128u); u_p16(dl2, 32, 320u); u_p16(dl2, 34, 40u); u_p32(dl2, 36, 0xff00e676u);
    rep = disp_rpc(OP_UI_SUBMIT_DL, dl2, sizeof dl2, 206ull, &pva, &src_dom);
    if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
    if (rep < 0 || ((rep >> 16) & 0xffffu) != 0) return 12;

    u64 t_end_ns = (u64)sys0(SYS_CLOCK_NS);
    struct line b2 = {.n = 0};
    l_str(&b2, "CAP_B2_GUEST");
    l_kv(&b2, "start_ns", (i64)t_start_ns);
    l_kv(&b2, "overlay_ns", (i64)overlay_flush_ns);
    l_kv(&b2, "confirm_ns", (i64)confirm_ns);
    l_kv(&b2, "end_ns", (i64)t_end_ns);
    l_end(&b2);

    struct line ln = {.n = 0};
    l_str(&ln, "CAPSTONE_W3_OK handle=");
    l_hex(&ln, cap32_h);
    l_kv(&ln, "receipt_len", (i64)rcpt_len);
    l_kv(&ln, "space3_oid", (i64)space3_oid);
    l_end(&ln);
    return 0;
}
