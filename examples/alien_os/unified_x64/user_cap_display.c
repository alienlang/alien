/* AlienOS Capstone Wave-2 Ring-3 Trusted Display Server (dom_id = 14).
 * Thin Ring-3 IPC/syscall coordinator backed by MIR-verified freestanding Typed Alien-S leaves
 * in capstone_disp_leaves.aln (.text.alien_disp) for 5x7 font rendering, overlay/DL compositing,
 * disclosure formatting, picker page validation, and 256-bit keyboard gesture tracking. */
#include "user_cap_rt.h"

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
extern i64 udisp_leaf_picker_page_ok(const u8 *pg, i64 pglen, u8 *args, i64 alen);
extern i64 udisp_leaf_process_inp(u8 *st, i64 slen, const u8 *ev, i64 elen, i64 now_ms);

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

static void clear_gesture_state(void) { g_inp.gesture_ready = 0; g_inp.key_e_pressed = 0; }
static void update_focus(u32 dom, u64 gen) {
    if (g_focus_dom != dom || g_inp.focus_gen != gen) {
        g_focus_dom = dom;
        g_inp.focus_gen = gen;
        clear_gesture_state();
    }
}
static int all_keys_up(void) {
    return (g_inp.key_down[0] | g_inp.key_down[1] | g_inp.key_down[2] | g_inp.key_down[3]) == 0ull;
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
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)(SCRATCH_VA + OFF_IDENT);
    struct cap_ipc_env *env = (struct cap_ipc_env *)(uintptr_t)IPC_REP_VA;
    u_memset((void *)(uintptr_t)IPC_REP_VA, 0, 4096);
    env->magic = CAP_IPC_MAGIC_LE; env->version = 1; env->opcode = op; env->err_code = err;
    env->src_dom_id = (u32)id->dom_id; env->src_dom_gen = id->dom_gen;
    env->arg0 = outcome; env->arg3 = op_id;
    if (err == 0 && plen > 0 && pl) u_memcpy((u8 *)(uintptr_t)(IPC_REP_VA + 72), pl, plen);
    (void)cap_sys_send(0, cap_msg_rep_env(op, err, err == 0 ? plen : 0u, (u16)(op_id & 0x3fffu)), IPC_REP_VA, rtok, 0);
    (void)sys2(SYS_MEM_UNMAP, IPC_REP_VA, 1);
}

static i64 files_rpc(u16 op, const u8 *pl, u16 plen, u64 op_id, u64 *out_pva, u64 *out_sgen) {
    *out_pva = 0;
    if (out_sgen) *out_sgen = 0;
    if (sys2(SYS_MEM_ALLOC_PAGES, IPC_TX_VA, 1) != 1) return -1;
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)(SCRATCH_VA + OFF_IDENT);
    struct cap_ipc_env *env = (struct cap_ipc_env *)(uintptr_t)IPC_TX_VA;
    u_memset((void *)(uintptr_t)IPC_TX_VA, 0, 4096);
    env->magic = CAP_IPC_MAGIC_LE; env->version = 1; env->opcode = op;
    env->src_dom_id = (u32)id->dom_id; env->src_dom_gen = id->dom_gen; env->arg3 = op_id;
    if (plen > 0 && pl) u_memcpy((u8 *)(uintptr_t)(IPC_TX_VA + 72), pl, plen);
    u64 tok = 0;
    i64 sr = cap_sys_send(CAP_EP_FILES, cap_msg_req_env(op, plen, (u16)(op_id & 0x3fffu)), IPC_TX_VA, 0, &tok);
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

static u64 files_dep_gen(void) {
    const struct dom_ident_out *id = (const struct dom_ident_out *)(uintptr_t)(SCRATCH_VA + OFF_IDENT);
    for (u32 i = 0; i < id->dep_count && i < 4; ++i)
        if (id->deps[i].dep_dom_id == DOM_FILES) return id->deps[i].dep_dom_gen;
    return 0;
}

static u16 picker_walk(u64 op_id, struct picker_pick *pk) {
    u64 fg = files_dep_gen();
    for (u32 attempt = 0; attempt < 3u; ++attempt) {
        u64 after = 0, epoch = 0;
        u32 total = 0;
        u16 err = CAP_ERR_OK;
        u_memset(pk, 0, sizeof *pk);
        for (u32 page = 0; page < 8u; ++page) {
            u8 req[24];
            u_p64(req, 0, 2ull); u_p64(req, 8, after); u_p64(req, 16, epoch);
            u64 pva = 0, sgen = 0, pid = op_id + attempt * 8u + page;
            i64 rep = files_rpc(OP_FS_PICKER_LIST, req, 24u, pid, &pva, &sgen);
            err = rep >= 0 ? (u16)((rep >> 16) & 0xffffu) : CAP_ERR_DEV_TIMEOUT;
            if (rep < 0 || !pva || err != 0) {
                if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
                if (err == 0) err = CAP_ERR_STATE;
                break;
            }
            u64 pargs[7] = {fg, (u64)rep, sgen, pid, after, 0, 0};
            i64 cnt = udisp_leaf_picker_page_ok((const u8 *)(uintptr_t)pva, 4096, (u8 *)pargs, sizeof pargs);
            u64 next = pargs[6];
            const u8 *ppl = (const u8 *)(uintptr_t)(pva + 72);
            u64 ep = u_g64(ppl, 0);
            if (page == 0) epoch = ep;
            if (cnt < 0 || ep != epoch || (ep & 1ull) != 0) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                err = CAP_ERR_STALE;
                break;
            }
            if (total == 0 && cnt > 0) {
                pk->obj_id = u_g64(ppl, 24); pk->obj_ver = u_g64(ppl, 32);
                pk->meta_epoch = u_g32(ppl, 52);
                u16 ll = u_g16(ppl, 56), cl = ll < 23u ? ll : 23u;
                u_memcpy(pk->cid, ppl + 60, 32);
                u_memcpy(pk->label, ppl + 92, cl);
                pk->label[cl] = 0;
            }
            total += (u32)cnt;
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (next == 0) {
                if (total == 0) return CAP_ERR_ENOENT;
                pk->epoch = epoch; pk->count = total;
                return CAP_ERR_OK;
            }
            after = next;
        }
        if (err != CAP_ERR_STALE) return err == CAP_ERR_OK ? CAP_ERR_LIMIT : err;
    }
    return CAP_ERR_STALE;
}

static void handle_consent_req(u64 rtok, u32 src_dom, u64 sgen, const u8 *pl, u16 plen, u64 op_id) {
    if (plen != 20u) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }
    u64 gtok = u_g64(pl, 0);
    u32 sink = u_g32(pl, 8), dest_ip = u_g32(pl, 12);
    u16 dest_port = u_g16(pl, 16), proto = u_g16(pl, 18);
    u64 now_ms = (u64)sys0(SYS_CLOCK_NS) / 1000000ull;
    if (!g_inp.gesture_ready || gtok == 0ull || gtok != g_inp.gesture_tok_id || src_dom != g_focus_dom ||
        sgen != g_inp.focus_gen || g_inp.gesture_dom_gen != sgen ||
        now_ms < g_inp.gesture_tok_ms || now_ms - g_inp.gesture_tok_ms > GESTURE_TTL_MS || g_inp.overflow_cnt != 0ull) {
        clear_gesture_state();
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }
    clear_gesture_state();

    struct picker_pick pk;
    u16 perr = picker_walk(op_id + 1000ull, &pk);
    if (perr != CAP_ERR_OK) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, perr, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    struct egress_snapshot *eg = (struct egress_snapshot *)(uintptr_t)(SCRATCH_VA + OFF_EGRESS);
    if (sys3(SYS_CAP32_OP, CAP32_OP_SNAPSHOT_EGRESS, SCRATCH_VA + OFF_EGRESS, 0ull) != 0) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }
    if (eg->ev_m_gen != 0) g_ev_m_gen = eg->ev_m_gen;
    if (sink != 16u || dest_ip != eg->dest_ip || dest_port != eg->dest_port || proto != eg->proto) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    u8 disclosure[64];
    (void)udisp_leaf_format_disclosure((const u8 *)pk.label, sizeof pk.label, eg->dest_ip,
                                       ((i64)eg->proto << 16) | eg->dest_port, disclosure, sizeof disclosure);

    drain_input_nonblock();
    if (!all_keys_up() || g_inp.overflow_cnt != 0ull) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    (void)udisp_leaf_paint_overlay((u8 *)(uintptr_t)OVL_FB_VA, 40960, 0, disclosure, sizeof disclosure);
    if (sys5(SYS_GPU_COMMIT, CAP_GPU, 1ull, 0ull, 320ull | (32ull << 16), OVL_FB_VA) != 0) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    struct cap_inp_event *ev = (struct cap_inp_event *)(uintptr_t)(SCRATCH_VA + OFF_INP_EV);
    int tab_pressed = 0, tab_released = 0;
    u64 t_wait0 = (u64)sys0(SYS_CLOCK_NS);
    while (!tab_released && (u64)sys0(SYS_CLOCK_NS) - t_wait0 < 2000000000ull) {
        if (sys3(SYS_INP_RECV, CAP_INP, SCRATCH_VA + OFF_INP_EV, 1ull) != 0) continue;
        process_inp_event(ev);
        if (g_inp.overflow_cnt != 0ull || (ev->type == 1u && ev->code == KEY_ESC) ||
            (ev->type == 1u && ev->code == KEY_ENTER && ev->value == 1u)) {
            send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
            return;
        }
        if (ev->type == 1u && ev->code == KEY_TAB) {
            if (ev->value == 1u) tab_pressed = 1;
            else if (ev->value == 0u && tab_pressed && all_keys_up()) tab_released = 1;
        }
    }
    if (!tab_released || g_inp.overflow_cnt != 0ull) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }
    drain_input_nonblock();
    if (!all_keys_up() || g_inp.overflow_cnt != 0ull) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    (void)udisp_leaf_paint_overlay((u8 *)(uintptr_t)OVL_FB_VA, 40960, 1, disclosure, sizeof disclosure);
    if (sys5(SYS_GPU_COMMIT, CAP_GPU, 1ull, 0ull, 320ull | (32ull << 16), OVL_FB_VA) != 0) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }
    u64 overlay_flush_ns = (u64)sys0(SYS_CLOCK_NS);
    u64 presented_us_2 = overlay_flush_ns / 1000ull, last_nonenter_us = presented_us_2;
    u64 presented_seq_2 = g_inp.last_in_seq;

    int enter_ok = 0;
    t_wait0 = (u64)sys0(SYS_CLOCK_NS);
    while (!enter_ok && (u64)sys0(SYS_CLOCK_NS) - t_wait0 < 2000000000ull) {
        if (sys3(SYS_INP_RECV, CAP_INP, SCRATCH_VA + OFF_INP_EV, 1ull) != 0) continue;
        int was_all_up = all_keys_up();
        process_inp_event(ev);
        if (g_inp.overflow_cnt != 0ull || (ev->type == 1u && ev->code == KEY_ESC)) {
            send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
            return;
        }
        if (ev->type == 1u && ev->code == KEY_ENTER && ev->value == 1u) {
            u64 qbase = presented_us_2 > last_nonenter_us ? presented_us_2 : last_nonenter_us;
            if (!was_all_up || ev->in_seq <= presented_seq_2 || ev->t_us < qbase + 400000ull ||
                g_inp.overflow_cnt != 0ull) {
                send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                return;
            }
            enter_ok = 1;
        } else if (ev->t_us > last_nonenter_us) {
            last_nonenter_us = ev->t_us;
        }
    }
    if (!enter_ok) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    u64 confirm_ns = (u64)sys0(SYS_CLOCK_NS), expiry_ms = (confirm_ns / 1000000ull) + 4000ull;
    struct consent_ticket_req *treq = (struct consent_ticket_req *)(uintptr_t)(SCRATCH_VA + OFF_TICKET);
    u_memset(treq, 0, sizeof *treq);
    treq->req_dom_id = src_dom; treq->owner_dom_id = DOM_FILES; treq->req_dom_gen = sgen;
    treq->space_id = 2ull; treq->obj_id = pk.obj_id; treq->obj_ver = pk.obj_ver;
    treq->expiry_ms = expiry_ms; treq->presented_egress_epoch = eg->egress_epoch;
    treq->obj_meta_epoch = pk.meta_epoch; treq->sink = sink;
    treq->dest_ip = dest_ip; treq->dest_port = dest_port; treq->proto = proto;
    treq->ev_m_gen = g_ev_m_gen; treq->picker_space_epoch = pk.epoch;
    u_memcpy(treq->photo_cid, pk.cid, 32);

    i64 tid = sys3(SYS_CAP32_OP, CAP32_OP_TICKET_CREATE, SCRATCH_VA + OFF_TICKET, 0ull);
    if (tid <= 0) {
        u16 cerr = tid == AOS_EAGAIN ? CAP_ERR_STATE : (tid == AOS_ESTALE ? CAP_ERR_STALE : CAP_ERR_PERM);
        send_env_reply(rtok, OP_UI_CONSENT_REQ, cerr, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    struct cap32_mint_req nreq;
    u_memset(&nreq, 0, sizeof nreq);
    nreq.ticket_id = (u64)tid; nreq.dst_dom_id = src_dom; nreq.obj_meta_epoch = pk.meta_epoch;
    nreq.dst_dom_gen = sgen; nreq.space_id = 2ull; nreq.obj_id = pk.obj_id; nreq.obj_ver = pk.obj_ver;
    nreq.expiry_ms = expiry_ms; nreq.sink = sink; nreq.dest_ip = dest_ip;
    u_memcpy(nreq.photo_cid, pk.cid, 32);

    u64 nrep_va = 0;
    i64 nrep = files_rpc(OP_UI_CONSENT_TICKET_NOTIFY, (const u8 *)&nreq, sizeof nreq, op_id + 2000ull, &nrep_va, 0);
    if (nrep < 0 || !nrep_va || ((nrep >> 16) & 0xffffu) != 0) {
        u16 nerr = nrep >= 0 ? (u16)((nrep >> 16) & 0xffffu) : CAP_ERR_DEV_TIMEOUT;
        if (nrep_va) (void)sys2(SYS_MEM_UNMAP, nrep_va, 1);
        send_env_reply(rtok, OP_UI_CONSENT_REQ, nerr ? nerr : CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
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
    struct svc_ready_obs *obs = (struct svc_ready_obs *)(uintptr_t)(SCRATCH_VA + OFF_OBS);
    u_memset(obs, 0, sizeof *obs);
    obs->dep_count = id->dep_count;
    for (u32 i = 0; i < id->dep_count && i < 4; ++i) obs->deps[i] = id->deps[i];
    if (sys2(SYS_SVC_READY, SCRATCH_VA + OFF_OBS, 0ull) <= 0) return 6;

    for (;;) {
        drain_input_nonblock();
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 msg = cap_sys_recv(0, &rdx, &pva, &sgen, &rtok);
        if (msg == AOS_EAGAIN) { (void)sys0(SYS_YIELD); continue; }
        if (msg < 0) continue;
        u32 src_dom = (u32)(rdx >> 32);
        u16 op = (u16)(msg & 0xffffu), plen = (u16)((msg >> 32) & 0xffffu);
        if (!pva) { send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, 0, 0, 0); continue; }
        const struct cap_ipc_env *env = (const struct cap_ipc_env *)(uintptr_t)pva;
        const u8 *pl = (const u8 *)(uintptr_t)(pva + 72);
        u64 op_id = env->arg3;
        if (env->magic != CAP_IPC_MAGIC_LE || env->version != 1 || env->opcode != op || plen > 4024u) {
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
            continue;
        }
        if (op == OP_UI_SUBMIT_DL) {
            i64 cok = (src_dom == DOM_ALIEN_PIC)
                          ? udisp_leaf_composite_dl((u8 *)(uintptr_t)CLIENT_FB_VA, 215040, pl, (i64)plen)
                          : -2;
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (cok != 0) {
                send_env_reply(rtok, op, cok == -2 ? CAP_ERR_PERM : CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            update_focus(src_dom, sgen);
            if (sys5(SYS_GPU_COMMIT, CAP_GPU, 0ull, 0ull, 320ull | (168ull << 16), CLIENT_FB_VA) != 0) {
                send_env_reply(rtok, op, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u8 frep[8];
            u_p64(frep, 0, ++g_frame_seq);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_COMMITTED, op_id, 8u, frep);
            continue;
        }
        if (op == OP_UI_POLL_GESTURE) {
            u32 wflags = plen == 8u ? u_g32(pl, 0) : 2u, wres = plen == 8u ? u_g32(pl, 4) : 1u;
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (src_dom != DOM_ALIEN_PIC || plen != 8u || wres != 0u || wflags > 1u) {
                send_env_reply(rtok, op, src_dom != DOM_ALIEN_PIC ? CAP_ERR_PERM : CAP_ERR_ARG,
                               OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            if (g_inp.focus_gen == 0ull) update_focus(src_dom, sgen);
            drain_input_nonblock();
            if (!g_inp.gesture_ready && wflags == 1u) {
                struct cap_inp_event *ev = (struct cap_inp_event *)(uintptr_t)(SCRATCH_VA + OFF_INP_EV);
                u64 t0 = (u64)sys0(SYS_CLOCK_NS);
                while (!g_inp.gesture_ready && (u64)sys0(SYS_CLOCK_NS) - t0 < 500000000ull)
                    if (sys3(SYS_INP_RECV, CAP_INP, SCRATCH_VA + OFF_INP_EV, 1ull) == 0) process_inp_event(ev);
            }
            u64 gnow_ms = (u64)sys0(SYS_CLOCK_NS) / 1000000ull;
            if (g_inp.gesture_ready && g_focus_dom == src_dom && g_inp.focus_gen == sgen &&
                g_inp.gesture_dom_gen == sgen && gnow_ms >= g_inp.gesture_tok_ms &&
                gnow_ms - g_inp.gesture_tok_ms <= GESTURE_TTL_MS && g_inp.overflow_cnt == 0ull) {
                u8 grep[16];
                u_p64(grep, 0, g_inp.gesture_tok_id); u_p64(grep, 8, g_inp.gesture_tok_ms);
                send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_CLEAN_NONE, op_id, 16u, grep);
            } else {
                send_env_reply(rtok, op, wflags == 1u ? CAP_ERR_DEV_TIMEOUT : CAP_ERR_STATE,
                               OUTCOME_CLEAN_NONE, op_id, 0, 0);
            }
            continue;
        }
        if (op == OP_UI_CONSENT_REQ) {
            u8 creq_copy[20];
            if (plen == 20u) u_memcpy(creq_copy, pl, 20);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (src_dom != DOM_ALIEN_PIC) {
                send_env_reply(rtok, op, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            handle_consent_req(rtok, src_dom, sgen, creq_copy, plen, op_id);
            continue;
        }
        (void)sys2(SYS_MEM_UNMAP, pva, 1);
        send_env_reply(rtok, op, CAP_ERR_NOSYS, OUTCOME_CLEAN_NONE, op_id, 0, 0);
    }
}
