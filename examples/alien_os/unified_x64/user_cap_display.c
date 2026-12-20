/* AlienOS Capstone Wave-2 Ring-3 Trusted Display Server (dom_id = 14).
 * Thin Ring-3 IPC/syscall coordinator backed by MIR-verified freestanding Typed Alien-S leaves
 * in capstone_disp_leaves.aln (.text.alien_disp) for 5x7 font rendering, overlay/DL compositing,
 * disclosure formatting, picker page validation, and 256-bit keyboard gesture tracking. */
#include "user_cap_rt.h"

_Static_assert(DOM_FILES == 3u, "DOM_FILES ABI mismatch with capstone_uapp_leaves.aln");

#define SCRATCH_VA (U_HEAP + 0x0000ull)
#define IPC_TX_VA (U_HEAP + 0x1000ull)
#define IPC_REP_VA (U_HEAP + 0x2000ull)
#define CLIENT_FB_VA (U_HEAP + 0x10000ull) /* 53 pages = 217,088 B >= 320*168*4 */
#define OVL_FB_VA (U_HEAP + 0x50000ull)    /* 10 pages = 40,960 B == 320*32*4 */

#define OFF_IDENT 0u
#define OFF_OBS 256u
#define OFF_INP_EV 512u
#define OFF_EGRESS 640u
#define OFF_TICKET 768u

#define KEY_ESC 1u
#define KEY_TAB 15u
#define KEY_ENTER 28u
#define GESTURE_TTL_MS 5000ull

/* Freestanding Typed Alien-S Display leaves (capstone_disp_leaves.aln). */
extern i64 udisp_leaf_paint_overlay(u8 *ovl, i64 ovl_len, i64 allow_foc, const u8 *disc, i64 dlen);
extern i64 udisp_leaf_composite_dl(u8 *fb, i64 fblen, const u8 *dl, i64 dllen);
extern i64 udisp_leaf_format_disclosure(const u8 *lbl, i64 llen, i64 ip, i64 pp, u8 *out, i64 olen);
extern i64 udisp_leaf_process_inp(u8 *st, i64 slen, const u8 *ev, i64 elen, i64 now_ms);
extern i64 udisp_leaf_focus_ops(u8 *st, i64 slen, i64 op, i64 a0, i64 a1);
extern i64 udisp_leaf_pack_tp(const u8 *pk, i64 pklen, const u8 *eg, i64 eglen, u8 *tp, i64 tplen);
extern i64 udisp_leaf_picker_step(const u8 *pg, i64 pglen, u8 *pargs, i64 alen, u8 *pk, i64 pklen);
extern i64 udisp_leaf_check_poll_req(const u8 *pl, i64 plen, i64 req_plen, i64 src_dom);

typedef struct {
    u64 key_down[4];
    u64 overflow_cnt;
    u64 last_in_seq;
    u64 focus_gen;
    u64 gesture_tok_id;
    u64 gesture_tok_ms;
    u64 gesture_dom_gen;
    u32 gesture_ready;
    u32 key_e_pressed;
} DispInpState;
_Static_assert(sizeof(DispInpState) == 88, "DispInpState ABI mismatch with capstone_disp_leaves.aln");

static DispInpState g_inp;
static u64 g_frame_seq;
static u32 g_focus_dom = DOM_ALIEN_PIC;
static u32 g_ev_m_gen = 1u;

static void clear_gesture_state(void) { (void)udisp_leaf_focus_ops((u8 *)&g_inp, sizeof g_inp, 0, 0, 0); }
static int all_keys_up(void) { return udisp_leaf_focus_ops((u8 *)&g_inp, sizeof g_inp, 1, 0, 0) == 1; }
static void update_focus(u32 dom, u64 gen) {
    if (udisp_leaf_focus_ops((u8 *)&g_inp, sizeof g_inp, 2, g_focus_dom != dom ? 1 : 0, (i64)gen) == 1)
        g_focus_dom = dom;
}
static void process_inp_event(const struct cap_inp_event *ev) {
    u64 now_ms = (u64)sys0(SYS_CLOCK_NS) / 1000000ull;
    (void)udisp_leaf_process_inp((u8 *)&g_inp, sizeof g_inp, (const u8 *)ev, sizeof *ev, (i64)now_ms);
}
static void drain_input_nonblock(void) {
    struct cap_inp_event *ev = (struct cap_inp_event *)(uintptr_t)(SCRATCH_VA + OFF_INP_EV);
    while (sys3(SYS_INP_RECV, CAP_INP, SCRATCH_VA + OFF_INP_EV, 0ull) == 0) process_inp_event(ev);
}

static void send_env_reply(u64 rtok, u16 op, u16 err, u64 outcome, u64 op_id, u16 plen, const u8 *pl) {
    if (sys2(SYS_MEM_ALLOC_PAGES, IPC_REP_VA, 1) != 1) return;
    u64 msg = uapp_fill_ipc_env(IPC_REP_VA, (const struct dom_ident_out *)(uintptr_t)(SCRATCH_VA + OFF_IDENT),
                                op, err, 1, 0, outcome, 0, op_id, pl, plen);
    (void)cap_sys_send(0, msg, IPC_REP_VA, rtok, 0);
    (void)sys2(SYS_MEM_UNMAP, IPC_REP_VA, 1);
}
static void send_err(u64 rtok, u16 op, u16 err, u64 op_id) {
    send_env_reply(rtok, op, err, OUTCOME_CLEAN_NONE, op_id, 0, 0);
}

static i64 files_rpc(u16 op, const u8 *pl, u16 plen, u64 op_id, u64 *out_pva, u64 *out_sgen) {
    *out_pva = 0;
    if (out_sgen) *out_sgen = 0;
    if (sys2(SYS_MEM_ALLOC_PAGES, IPC_TX_VA, 1) != 1) return -1;
    u64 msg = uapp_fill_ipc_env(IPC_TX_VA, (const struct dom_ident_out *)(uintptr_t)(SCRATCH_VA + OFF_IDENT),
                                op, 0, 0, 0, 0, 0, op_id, pl, plen);
    u64 tok = 0;
    i64 sr = cap_sys_send(CAP_EP_FILES, msg, IPC_TX_VA, 0, &tok);
    (void)sys2(SYS_MEM_UNMAP, IPC_TX_VA, 1);
    if (sr != 0) return -1;
    for (;;) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
        if (rep < 0) continue;
        u32 src_dom = (u32)(rdx >> 32);
        if (rtok == tok && src_dom == DOM_KERNEL) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            return rep;
        }
        if (rtok != tok || src_dom != DOM_FILES) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            continue;
        }
        *out_pva = pva;
        if (out_sgen) *out_sgen = sgen;
        return rep;
    }
}

struct picker_pick {
    u64 epoch, obj_id, obj_ver;
    u32 meta_epoch, count;
    u8 cid[32];
    char label[24];
};
_Static_assert(sizeof(struct picker_pick) == 88, "picker_pick ABI mismatch with capstone_uapp_leaves.aln");

static u64 files_dep_gen(void) {
    return (u64)uapp_leaf_ident_check((const u8 *)(uintptr_t)(SCRATCH_VA + OFF_IDENT), sizeof(struct dom_ident_out), DOM_FILES, 2);
}

static u16 picker_walk(u64 op_id, struct picker_pick *pk) {
    u64 fg = files_dep_gen();
    for (u32 attempt = 0; attempt < 3u; ++attempt) {
        u64 pargs[8] = {fg, 0, 0, 0, 0, 0, 0, 0};
        u16 err = CAP_ERR_OK;
        u_memset(pk, 0, sizeof *pk);
        for (u32 page = 0; page < 8u; ++page) {
            u8 req[24];
            u_p64(req, 0, 2ull);
            u_p64(req, 8, pargs[4]);
            u_p64(req, 16, pargs[7]);
            u64 pva = 0, sgen = 0, pid = op_id + attempt * 8u + page;
            i64 rep = files_rpc(OP_FS_PICKER_LIST, req, 24u, pid, &pva, &sgen);
            err = rep >= 0 ? (u16)((rep >> 16) & 0xffffu) : CAP_ERR_DEV_TIMEOUT;
            if (rep < 0 || !pva || err != 0) {
                if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
                if (err == 0) err = CAP_ERR_STATE;
                break;
            }
            pargs[1] = (u64)rep; pargs[2] = sgen; pargs[3] = pid;
            i64 st = udisp_leaf_picker_step((const u8 *)(uintptr_t)pva, 4096, (u8 *)pargs, sizeof pargs,
                                            (u8 *)pk, sizeof *pk);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (st == 1) return CAP_ERR_OK;
            if (st == -2) return CAP_ERR_ENOENT;
            if (st < 0) { err = CAP_ERR_STALE; break; }
        }
        if (err != CAP_ERR_STALE) return err == CAP_ERR_OK ? CAP_ERR_LIMIT : err;
    }
    return CAP_ERR_STALE;
}

static int wait_consent_stage(u64 cst[7], int pre_keys_up) {
    struct cap_inp_event *ev = (struct cap_inp_event *)(uintptr_t)(SCRATCH_VA + OFF_INP_EV);
    u64 t0 = (u64)sys0(SYS_CLOCK_NS);
    while ((u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull) {
        if (sys3(SYS_INP_RECV, CAP_INP, SCRATCH_VA + OFF_INP_EV, 1ull) != 0) continue;
        if (pre_keys_up) cst[1] = (u64)all_keys_up();
        process_inp_event(ev);
        if (!pre_keys_up) cst[1] = (u64)all_keys_up();
        cst[6] = g_inp.overflow_cnt;
        i64 sr = uapp_leaf_disp_step_consent((const u8 *)ev, sizeof *ev, (u8 *)cst, 56);
        if (sr < 0) return 0;
        if (sr == 1) return 1;
    }
    return 0;
}

static void handle_consent_req(u64 rtok, u32 src_dom, u64 sgen, const u8 *pl, u16 plen, u64 op_id) {
    if (plen != 20u) return send_err(rtok, OP_UI_CONSENT_REQ, CAP_ERR_ARG, op_id);
    u64 gtok = u_g64(pl, 0);
    u64 now_ms = (u64)sys0(SYS_CLOCK_NS) / 1000000ull;
    u64 gp[6] = { 1, gtok, src_dom, g_focus_dom, sgen, now_ms };
    int gok = uapp_leaf_disp_gesture_valid((const u8 *)&g_inp, sizeof g_inp, (const u8 *)gp, sizeof gp) == 1;
    clear_gesture_state();
    if (!gok) return send_err(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, op_id);

    struct picker_pick pk;
    u16 perr = picker_walk(op_id + 1000ull, &pk);
    if (perr != CAP_ERR_OK) return send_err(rtok, OP_UI_CONSENT_REQ, perr, op_id);

    struct egress_snapshot *eg = (struct egress_snapshot *)(uintptr_t)(SCRATCH_VA + OFF_EGRESS);
    if (sys3(SYS_CAP32_OP, CAP32_OP_SNAPSHOT_EGRESS, SCRATCH_VA + OFF_EGRESS, 0ull) != 0)
        return send_err(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, op_id);
    if (eg->ev_m_gen != 0) g_ev_m_gen = eg->ev_m_gen;
    if (uapp_leaf_disp_check_consent(pl, plen, (const u8 *)eg, sizeof *eg) != 1)
        return send_err(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, op_id);

    u8 disclosure[64];
    (void)udisp_leaf_format_disclosure((const u8 *)pk.label, sizeof pk.label, eg->dest_ip,
                                       ((i64)eg->proto << 16) | eg->dest_port, disclosure, sizeof disclosure);

    drain_input_nonblock();
    if (!all_keys_up() || g_inp.overflow_cnt != 0ull) return send_err(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, op_id);

    (void)udisp_leaf_paint_overlay((u8 *)(uintptr_t)OVL_FB_VA, 40960, 0, disclosure, sizeof disclosure);
    if (sys5(SYS_GPU_COMMIT, CAP_GPU, 1ull, 0ull, 320ull | (32ull << 16), OVL_FB_VA) != 0)
        return send_err(rtok, OP_UI_CONSENT_REQ, CAP_ERR_DEV_FAULT, op_id);

    u64 cst[7] = {0, 0, 0, 0, 0, 0, 0};
    if (!wait_consent_stage(cst, 0) || g_inp.overflow_cnt != 0ull)
        return send_err(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, op_id);
    drain_input_nonblock();
    if (!all_keys_up() || g_inp.overflow_cnt != 0ull) return send_err(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, op_id);

    (void)udisp_leaf_paint_overlay((u8 *)(uintptr_t)OVL_FB_VA, 40960, 1, disclosure, sizeof disclosure);
    if (sys5(SYS_GPU_COMMIT, CAP_GPU, 1ull, 0ull, 320ull | (32ull << 16), OVL_FB_VA) != 0)
        return send_err(rtok, OP_UI_CONSENT_REQ, CAP_ERR_DEV_FAULT, op_id);
    u64 overlay_flush_ns = (u64)sys0(SYS_CLOCK_NS);
    u64 presented_us_2 = overlay_flush_ns / 1000ull;
    cst[0] = 1; cst[3] = presented_us_2; cst[4] = presented_us_2; cst[5] = g_inp.last_in_seq;
    if (!wait_consent_stage(cst, 1)) return send_err(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, op_id);

    u64 confirm_ns = (u64)sys0(SYS_CLOCK_NS);
    u64 expiry_ms = (confirm_ns / 1000000ull) + 4000ull;
    struct consent_ticket_req *treq = (struct consent_ticket_req *)(uintptr_t)(SCRATCH_VA + OFF_TICKET);
    struct cap32_mint_req nreq;
    u8 tp[112];
    (void)udisp_leaf_pack_tp((const u8 *)&pk, sizeof pk, (const u8 *)eg, sizeof *eg, tp, sizeof tp);
    u_p32(tp, 0, src_dom);
    u_p64(tp, 8, sgen);
    u_p64(tp, 32, expiry_ms);
    u_p32(tp, 68, g_ev_m_gen);
    if (uapp_leaf_disp_build_ticket((u8 *)treq, sizeof *treq, (u8 *)&nreq, sizeof nreq, tp, sizeof tp) != 0)
        return send_err(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, op_id);

    i64 tid = sys3(SYS_CAP32_OP, CAP32_OP_TICKET_CREATE, SCRATCH_VA + OFF_TICKET, 0ull);
    if (tid <= 0) {
        u16 cerr = tid == AOS_EAGAIN ? CAP_ERR_STATE : (tid == AOS_ESTALE ? CAP_ERR_STALE : CAP_ERR_PERM);
        return send_err(rtok, OP_UI_CONSENT_REQ, cerr, op_id);
    }
    nreq.ticket_id = (u64)tid;

    u64 nrep_va = 0;
    i64 nrep = files_rpc(OP_UI_CONSENT_TICKET_NOTIFY, (const u8 *)&nreq, sizeof nreq, op_id + 2000ull, &nrep_va, 0);
    if (nrep < 0 || !nrep_va || ((nrep >> 16) & 0xffffu) != 0) {
        u16 nerr = nrep >= 0 ? (u16)((nrep >> 16) & 0xffffu) : CAP_ERR_DEV_TIMEOUT;
        if (nrep_va) (void)sys2(SYS_MEM_UNMAP, nrep_va, 1);
        return send_err(rtok, OP_UI_CONSENT_REQ, nerr ? nerr : CAP_ERR_PERM, op_id);
    }
    u64 cap32_h = u_g64((const u8 *)(uintptr_t)(nrep_va + 72), 0);
    (void)sys2(SYS_MEM_UNMAP, nrep_va, 1);
    u8 hrep[24];
    u_p64(hrep, 0, cap32_h); u_p64(hrep, 8, overlay_flush_ns); u_p64(hrep, 16, confirm_ns);
    send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_OK, OUTCOME_COMMITTED, op_id, 24u, hrep);
}

i64 user_main(u64 a0, u64 a1, u64 a2) {
    (void)a0; (void)a1; (void)a2;
    if (sys2(SYS_MEM_ALLOC_PAGES, SCRATCH_VA, 1) != 1) return 1;
    if (sys2(SYS_MEM_ALLOC_PAGES, CLIENT_FB_VA, 32) != 32) return 2;
    if (sys2(SYS_MEM_ALLOC_PAGES, CLIENT_FB_VA + 32ull * 4096ull, 21) != 21) return 3;
    if (sys2(SYS_MEM_ALLOC_PAGES, OVL_FB_VA, 10) != 10) return 4;
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)(SCRATCH_VA + OFF_IDENT);
    if (sys1(SYS_DOM_IDENT, SCRATCH_VA + OFF_IDENT) != 0) return 5;
    (void)uapp_leaf_fill_svc_obs((u8 *)(uintptr_t)(SCRATCH_VA + OFF_OBS), sizeof(struct svc_ready_obs),
                                 (const u8 *)id, sizeof *id, (const u8 *)id, 0);
    if (sys2(SYS_SVC_READY, SCRATCH_VA + OFF_OBS, 0ull) <= 0) return 6;

    for (;;) {
        drain_input_nonblock();
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 msg = cap_sys_recv(0, &rdx, &pva, &sgen, &rtok);
        if (msg == AOS_EAGAIN) { (void)sys0(SYS_YIELD); continue; }
        if (msg < 0) continue;
        u32 src_dom = (u32)(rdx >> 32);
        u16 op = (u16)(msg & 0xffffu), plen = (u16)((msg >> 32) & 0xffffu);
        if (!pva) { send_err(rtok, op, CAP_ERR_ARG, 0); continue; }
        const struct cap_ipc_env *env = (const struct cap_ipc_env *)(uintptr_t)pva;
        const u8 *pl = (const u8 *)(uintptr_t)(pva + 72);
        u64 op_id = env->arg3;
        if (uapp_leaf_disp_check_env((const u8 *)(uintptr_t)pva, 4096, op, plen) != 1) {
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            send_err(rtok, op, CAP_ERR_ARG, op_id);
            continue;
        }
        if (op == OP_UI_SUBMIT_DL) {
            i64 cok = (src_dom == DOM_ALIEN_PIC)
                          ? udisp_leaf_composite_dl((u8 *)(uintptr_t)CLIENT_FB_VA, 215040, pl, (i64)plen)
                          : -2;
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (cok != 0) { send_err(rtok, op, cok == -2 ? CAP_ERR_PERM : CAP_ERR_ARG, op_id); continue; }
            update_focus(src_dom, sgen);
            if (sys5(SYS_GPU_COMMIT, CAP_GPU, 0ull, 0ull, 320ull | (168ull << 16), CLIENT_FB_VA) != 0) {
                send_err(rtok, op, CAP_ERR_DEV_FAULT, op_id);
                continue;
            }
            u8 frep[8];
            u_p64(frep, 0, ++g_frame_seq);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_COMMITTED, op_id, 8u, frep);
            continue;
        }
        if (op == OP_UI_POLL_GESTURE) {
            i64 wflags = udisp_leaf_check_poll_req(pl, (i64)plen, (i64)plen, (i64)src_dom);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (wflags < 0) {
                send_err(rtok, op, wflags == -1 ? CAP_ERR_PERM : CAP_ERR_ARG, op_id);
                continue;
            }
            if (g_inp.focus_gen == 0ull) update_focus(src_dom, sgen);
            drain_input_nonblock();
            if (!g_inp.gesture_ready && wflags == 1) {
                struct cap_inp_event *ev = (struct cap_inp_event *)(uintptr_t)(SCRATCH_VA + OFF_INP_EV);
                u64 t0 = (u64)sys0(SYS_CLOCK_NS);
                while (!g_inp.gesture_ready && (u64)sys0(SYS_CLOCK_NS) - t0 < 500000000ull)
                    if (sys3(SYS_INP_RECV, CAP_INP, SCRATCH_VA + OFF_INP_EV, 1ull) == 0) process_inp_event(ev);
            }
            u64 gnow_ms = (u64)sys0(SYS_CLOCK_NS) / 1000000ull;
            u64 gp[6] = { 0, 0, src_dom, g_focus_dom, sgen, gnow_ms };
            if (uapp_leaf_disp_gesture_valid((const u8 *)&g_inp, sizeof g_inp, (const u8 *)gp, sizeof gp) == 1) {
                u8 grep[16];
                u_p64(grep, 0, g_inp.gesture_tok_id); u_p64(grep, 8, g_inp.gesture_tok_ms);
                send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_CLEAN_NONE, op_id, 16u, grep);
            } else {
                send_err(rtok, op, wflags == 1 ? CAP_ERR_DEV_TIMEOUT : CAP_ERR_STATE, op_id);
            }
            continue;
        }
        if (op == OP_UI_CONSENT_REQ) {
            u8 creq_copy[20];
            if (plen == 20u) u_memcpy(creq_copy, pl, 20);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (src_dom != DOM_ALIEN_PIC) { send_err(rtok, op, CAP_ERR_PERM, op_id); continue; }
            handle_consent_req(rtok, src_dom, sgen, creq_copy, plen, op_id);
            continue;
        }
        (void)sys2(SYS_MEM_UNMAP, pva, 1);
        send_err(rtok, op, CAP_ERR_NOSYS, op_id);
    }
}
