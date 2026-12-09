/* AlienOS Capstone Wave-2 Ring-3 AlienPic Application (dom_id = 6).
 * Submits a client display list to display (14) via OP_UI_SUBMIT_DL (triggering Group-0 KEY_E),
 * acquires a Root-10 gesture token via OP_UI_POLL_GESTURE(block_500ms), requests consent via
 * OP_UI_CONSENT_REQ (5,000 ms TTL), receives the owner-minted one-shot Cap32 handle h via the
 * certified ReplyTicket ABI, prints CAPSTONE_W2_OK handle=<hex> elapsed_ms=<ms>, and exits 0. */
#include "user_cap_rt.h"

static i64 disp_rpc(u16 op, const u8 *pl, u16 plen, u64 op_id, u64 *out_pva, u32 *out_src) {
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
    env->arg3 = op_id;
    if (plen > 0 && pl) u_memcpy((u8 *)(uintptr_t)(tx_va + 72), pl, plen);
    u64 tok = 0;
    i64 sr = cap_sys_send(CAP_EP_DISPLAY, cap_msg_req_env(op, plen, (u16)(op_id & 0x3fffu)), tx_va, 0, &tok);
    (void)sys2(SYS_MEM_UNMAP, tx_va, 1);
    if (sr != 0) return -1;
    for (;;) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
        if (rep < 0) continue;
        u32 src_dom = (u32)(rdx >> 32);
        if (rtok == tok && src_dom == DOM_KERNEL) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (out_src) *out_src = DOM_KERNEL;
            return rep;
        }
        if (rtok != tok || src_dom != DOM_DISPLAY) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            continue;
        }
        if (out_src) *out_src = src_dom;
        *out_pva = pva;
        return rep;
    }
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
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
    if (cap32_h == 0ull) return 8;

    u64 elapsed_ms = ((u64)sys0(SYS_CLOCK_NS) - t_start_ns) / 1000000ull;
    struct line ln = {.n = 0};
    l_str(&ln, "CAPSTONE_W2_OK handle=");
    l_hex(&ln, cap32_h);
    l_kv(&ln, "elapsed_ms", (i64)elapsed_ms);
    l_end(&ln);
    return 0;
}
