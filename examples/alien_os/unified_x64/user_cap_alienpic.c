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
    u64 msg = uapp_fill_ipc_env(tx_va, (const struct dom_ident_out *)(uintptr_t)U_HEAP, op, 0, 0, cap32_h, 0, 0, op_id, pl, plen);
    u64 tok = 0;
    i64 sr = cap_sys_send(ep_cap, msg, tx_va, 0, &tok);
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

    u64 t_start_ns = (u64)sys0(SYS_CLOCK_NS), pva = 0;
    u32 src_dom = 0;
    u8 dl[40];
    (void)uapp_leaf_build_pic_dl(dl, sizeof dl, 0);
    i64 rep = disp_rpc(OP_UI_SUBMIT_DL, dl, sizeof dl, 201ull, &pva, &src_dom);
    if (rep < 0 || !pva || ((rep >> 16) & 0xffffu) != 0) {
        if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
        return 4;
    }
    (void)sys2(SYS_MEM_UNMAP, pva, 1);

    u8 pg_req[8] = {1, 0, 0, 0, 0, 0, 0, 0};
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

    u8 creq[20];
    (void)uapp_leaf_build_pic_consent_req(creq, sizeof creq, (i64)gesture_tok_id);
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

    if (sys1(SYS_CAP_INSPECT, CAP_EP_NETBROKER) < 0) {
        u64 elapsed_ms = ((u64)sys0(SYS_CLOCK_NS) - t_start_ns) / 1000000ull;
        struct line ln = {.n = 0};
        l_str(&ln, "CAPSTONE_W2_OK handle=");
        l_hex(&ln, cap32_h);
        l_kv(&ln, "elapsed_ms", (i64)elapsed_ms);
        l_end(&ln);
        return 0;
    }

    u8 nreq[16];
    (void)uapp_leaf_build_pic_net_req(nreq, sizeof nreq, (i64)cap32_h);
    rep = cap_rpc(CAP_EP_NETBROKER, DOM_KERNEL, OP_NET_CONSENT_UDP_SEND, cap32_h, nreq, sizeof nreq, 204ull, &pva, &src_dom);
    if (rep < 0 || !pva || ((rep >> 16) & 0xffffu) != 0) {
        u32 err = rep >= 0 ? (u32)((rep >> 16) & 0xffffu) : 0xffffu;
        if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
        struct line el = {.n = 0};
        l_str(&el, "CAPSTONE_W3_NET_ERR");
        l_kv(&el, "err", (i64)err);
        l_end(&el);
        return 9;
    }
    i64 rcpt_len = uapp_leaf_check_pic_rcpt((const u8 *)(uintptr_t)pva, 4096, rep);
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
    if (rcpt_len <= 0) return 10;

    /* Export under a unique Space-3 name so repeated boots never wedge on CAP_ERR_EXIST. */
    u8 creq_fs[64];
    rep = -1;
    pva = 0;
    for (u32 seq = 1u; seq <= 16u; ++seq) {
        i64 clen = uapp_leaf_build_pic_export_req(creq_fs, sizeof creq_fs, (i64)seq);
        if (clen < 0 || clen > (i64)sizeof creq_fs) return 11;
        rep = cap_rpc(CAP_EP_FILES, DOM_FILES, OP_FS_CREATE, 0ull, creq_fs, (u16)clen, 205ull, &pva, &src_dom);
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

    (void)uapp_leaf_build_pic_dl(dl, sizeof dl, 1);
    rep = disp_rpc(OP_UI_SUBMIT_DL, dl, sizeof dl, 206ull, &pva, &src_dom);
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
    l_kv(&ln, "receipt_len", rcpt_len);
    l_kv(&ln, "space3_oid", (i64)space3_oid);
    l_end(&ln);
    return 0;
}
