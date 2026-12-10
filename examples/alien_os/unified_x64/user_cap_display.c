/* AlienOS Capstone Wave-2 Ring-3 Trusted Display Server (dom_id = 14).
 * Owns CAP_GPU (11) and CAP_INP (12), composites client display lists in [0, 320) x [0, 168),
 * tracks 256-bit key_down_bitmap + overflow_cnt, enforces Root 10 (KEY_E gesture token),
 * Root 12 (OP_FS_PICKER_LIST + SNAPSHOT_EGRESS + immutable overlay #1), and Root 11
 * (KEY_TAB release -> overlay #2 -> >= 400 ms quiet interval -> KEY_ENTER -> TICKET_CREATE ->
 * OP_UI_CONSENT_TICKET_NOTIFY to files -> ReplyTicket handoff of minted Cap32 handle to alien-pic). */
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
#define KEY_E 18u
#define KEY_ENTER 28u
#define GESTURE_TTL_MS 5000ull

static u64 g_key_down[4];
static u64 g_overflow_cnt;
static u64 g_last_in_seq;
static u64 g_frame_seq;
static u32 g_focus_dom = DOM_ALIEN_PIC;
static u64 g_focus_gen;
static u64 g_gesture_tok_id;
static u64 g_gesture_tok_ms;
static u64 g_gesture_dom_gen;
static int g_gesture_ready;
static int g_key_e_pressed;
static u32 g_ev_m_gen = 1u;

static void clear_gesture_state(void) {
    g_gesture_ready = 0;
    g_key_e_pressed = 0;
}

static void update_focus(u32 dom, u64 gen) {
    if (g_focus_dom != dom || g_focus_gen != gen) {
        g_focus_dom = dom;
        g_focus_gen = gen;
        clear_gesture_state();
    }
}

static int all_keys_up(void) {
    return (g_key_down[0] | g_key_down[1] | g_key_down[2] | g_key_down[3]) == 0ull;
}

static void process_inp_event(const struct cap_inp_event *ev) {
    g_last_in_seq = ev->in_seq;
    if (ev->overflow_cnt > g_overflow_cnt) g_overflow_cnt = ev->overflow_cnt;
    if (g_overflow_cnt != 0ull) clear_gesture_state();
    if (ev->type == 1u && ev->code < 256u) {
        u32 word = ev->code >> 6;
        u32 bit = ev->code & 63u;
        if (ev->value == 1u) {
            g_key_down[word] |= (1ull << bit);
            if (ev->code == KEY_E && g_overflow_cnt == 0ull) g_key_e_pressed = 1;
        } else if (ev->value == 0u) {
            g_key_down[word] &= ~(1ull << bit);
            if (ev->code == KEY_E && g_key_e_pressed && all_keys_up() && g_overflow_cnt == 0ull) {
                g_key_e_pressed = 0;
                g_gesture_tok_id++;
                g_gesture_tok_ms = (u64)sys0(SYS_CLOCK_NS) / 1000000ull;
                g_gesture_dom_gen = g_focus_gen;
                g_gesture_ready = 1;
            }
        }
    }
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
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = op;
    env->err_code = err;
    env->src_dom_id = (u32)id->dom_id;
    env->src_dom_gen = id->dom_gen;
    env->arg0 = outcome;
    env->arg3 = op_id;
    if (err == 0 && plen > 0 && pl) u_memcpy((u8 *)(uintptr_t)(IPC_REP_VA + 72), pl, plen);
    u64 msg = cap_msg_rep_env(op, err, err == 0 ? plen : 0u, (u16)(op_id & 0x3fffu));
    (void)cap_sys_send(0, msg, IPC_REP_VA, rtok, 0);
    (void)sys2(SYS_MEM_UNMAP, IPC_REP_VA, 1);
}

/* One Files RPC: returns the reply word with its page and sender generation, the kernel's page-less synthetic
 * completion word (stale delivery, timeout) as is, or -1 when the send failed. */
static i64 files_rpc(u16 op, const u8 *pl, u16 plen, u64 op_id, u64 *out_pva, u64 *out_sgen) {
    *out_pva = 0;
    if (out_sgen) *out_sgen = 0;
    if (sys2(SYS_MEM_ALLOC_PAGES, IPC_TX_VA, 1) != 1) return -1;
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)(SCRATCH_VA + OFF_IDENT);
    struct cap_ipc_env *env = (struct cap_ipc_env *)(uintptr_t)IPC_TX_VA;
    u_memset((void *)(uintptr_t)IPC_TX_VA, 0, 4096);
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = op;
    env->src_dom_id = (u32)id->dom_id;
    env->src_dom_gen = id->dom_gen;
    env->arg3 = op_id;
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

/* The entry Display presents for consent, taken only from a complete, single-epoch picker view. */
struct picker_pick {
    u64 epoch, obj_id, obj_ver;
    u32 meta_epoch, count;
    u8 cid[32];
    char label[24];
};

/* Files generation Display pinned at start (its SYS_DOM_IDENT dependency); 0 if Files is not a dependency. */
static u64 files_dep_gen(void) {
    const struct dom_ident_out *id = (const struct dom_ident_out *)(uintptr_t)(SCRATCH_VA + OFF_IDENT);
    for (u32 i = 0; i < id->dep_count && i < 4; ++i)
        if (id->deps[i].dep_dom_id == DOM_FILES) return id->deps[i].dep_dom_gen;
    return 0;
}

/* Opaque label grammar Files enforces (os-fs-valid-label-p over 1..63 B): printable ASCII without `\`, no leading or
 * trailing `/`, and no empty, `.` or `..` segment. Display discloses only labels that pass it. */
static int picker_label_ok(const u8 *l, u32 n) {
    if (n < 1 || n > 63 || l[0] == '/' || l[n - 1] == '/') return 0;
    u32 seg = 0;
    for (u32 i = 0; i <= n; ++i) {
        if (i == n || l[i] == '/') {
            u32 sl = i - seg;
            if (sl == 0 || (sl == 1 && l[seg] == '.') || (sl == 2 && l[seg] == '.' && l[seg + 1] == '.')) return 0;
            seg = i + 1;
        } else if (l[i] < 32 || l[i] > 126 || l[i] == '\\') {
            return 0;
        }
    }
    return 1;
}

/* Validates one 24 B picker page in full before any entry is used, against the Files generation Display pinned as
 * its dependency (a missing pin refuses every page): reply word (reply bit, opcode, echoed tag), Files envelope
 * (magic, version, opcode, no error, zero flags / reserved / handle words, clean outcome, zero diagnostic words, the
 * echoed `op_id`, sender and pinned generation), exact payload length with an all-zero page tail, zero reserved
 * word, entries strictly ascending above `after` with zero reserved fields, class <= 3 and valid 1..63 B labels, and
 * a cursor that equals the last emitted ID (and advances) when more pages remain. Returns the entry count or -1. */
static i64 picker_page_ok(i64 rep, u64 pva, u64 sgen, u64 op_id, u64 after, u64 *next) {
    u32 plen = (u32)(((u64)rep >> 32) & 0xffffu);
    const struct cap_ipc_env *env = (const struct cap_ipc_env *)(uintptr_t)pva;
    u64 fg = files_dep_gen();
    if (fg == 0 || ((u64)rep & IPC_MSG_IS_REPLY) == 0 || (u16)(rep & 0xffff) != OP_FS_PICKER_LIST ||
        (((u64)rep >> 48) & 0x3fffull) != (op_id & 0x3fffull) || plen < 24u || plen > 4024u ||
        env->magic != CAP_IPC_MAGIC_LE || env->version != 1 || env->opcode != OP_FS_PICKER_LIST || env->err_code != 0 ||
        env->flags != 0 || env->reserved2 != 0 || env->cap32_handle != 0 || env->arg0 != OUTCOME_CLEAN_NONE ||
        env->arg1 != 0 || env->arg2 != 0 || env->arg3 != op_id || env->src_dom_id != DOM_FILES ||
        env->src_dom_gen != fg || sgen != fg)
        return -1;
    const u8 *pg = (const u8 *)(uintptr_t)pva;
    for (u32 k = 72u + plen; k < 4096u; ++k)
        if (pg[k] != 0) return -1; /* nothing beyond the declared payload */
    const u8 *pl = pg + 72;
    u32 cnt = u_g32(pl, 16);
    *next = u_g64(pl, 8);
    if (u_g32(pl, 20) != 0) return -1;
    u64 last = after;
    u32 off = 24;
    for (u32 i = 0; i < cnt; ++i) {
        if (off + 68u > plen) return -1;
        u64 oid = u_g64(pl, off);
        u16 ll = u_g16(pl, off + 32);
        if (oid <= last || u_g32(pl, off + 24) > 3u || u_g16(pl, off + 34) != 0 || ll < 1 || ll > 63 ||
            off + 68u + ll > plen || !picker_label_ok(pl + off + 68u, ll))
            return -1;
        last = oid;
        off += 68u + ll;
    }
    if (off != plen || (*next != 0 && (cnt == 0 || *next != last || *next <= after))) return -1;
    return (i64)cnt;
}

/* Walks every 24 B OP_FS_PICKER_LIST page under one stable even Space-2 epoch. A malformed page, a stale page or an
 * epoch change discards the whole partial view and restarts (bounded); consent is authorized only from a complete,
 * fully validated view. Returns CAP_ERR_OK with the first (lowest obj_id) entry, or the refusal code. */
static u16 picker_walk(u64 op_id, struct picker_pick *pk) {
    for (u32 attempt = 0; attempt < 3u; ++attempt) {
        u64 after = 0, epoch = 0;
        u32 total = 0;
        u16 err = CAP_ERR_OK;
        u_memset(pk, 0, sizeof *pk);
        for (u32 page = 0; page < 8u; ++page) {
            u8 req[24];
            u_p64(req, 0, 2ull);
            u_p64(req, 8, after);
            u_p64(req, 16, epoch);
            u64 pva = 0, sgen = 0, next = 0;
            u64 pid = op_id + attempt * 8u + page;
            i64 rep = files_rpc(OP_FS_PICKER_LIST, req, 24u, pid, &pva, &sgen);
            err = rep >= 0 ? (u16)((rep >> 16) & 0xffffu) : CAP_ERR_DEV_TIMEOUT;
            if (rep < 0 || !pva || err != 0) {
                if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
                if (err == 0) err = CAP_ERR_STATE;
                break;
            }
            i64 cnt = picker_page_ok(rep, pva, sgen, pid, after, &next);
            const u8 *ppl = (const u8 *)(uintptr_t)(pva + 72);
            u64 ep = u_g64(ppl, 0);
            if (page == 0) epoch = ep;
            if (cnt < 0 || ep != epoch || (ep & 1ull) != 0) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                err = CAP_ERR_STALE;
                break;
            }
            if (total == 0 && cnt > 0) {
                pk->obj_id = u_g64(ppl, 24);
                pk->obj_ver = u_g64(ppl, 32);
                pk->meta_epoch = u_g32(ppl, 52);
                u16 ll = u_g16(ppl, 56);
                u_memcpy(pk->cid, ppl + 60, 32);
                u16 cl = ll < 23u ? ll : 23u;
                u_memcpy(pk->label, ppl + 92, cl);
                pk->label[cl] = 0;
            }
            total += (u32)cnt;
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (next == 0) {
                if (total == 0) return CAP_ERR_ENOENT;
                pk->epoch = epoch;
                pk->count = total;
                return CAP_ERR_OK;
            }
            after = next;
        }
        if (err != CAP_ERR_STALE) return err == CAP_ERR_OK ? CAP_ERR_LIMIT : err;
    }
    return CAP_ERR_STALE;
}

/* Compact embedded 5x7 ASCII bitmap font (row-major 5-bit rows) for frozen overlay disclosure. */
static const u8 FONT5X7_AZ[26][7] = {
    {0x0e, 0x11, 0x11, 0x1f, 0x11, 0x11, 0x11}, /* A */
    {0x1e, 0x11, 0x11, 0x1e, 0x11, 0x11, 0x1e}, /* B */
    {0x0e, 0x11, 0x10, 0x10, 0x10, 0x11, 0x0e}, /* C */
    {0x1c, 0x12, 0x11, 0x11, 0x11, 0x12, 0x1c}, /* D */
    {0x1f, 0x10, 0x10, 0x1e, 0x10, 0x10, 0x1f}, /* E */
    {0x1f, 0x10, 0x10, 0x1e, 0x10, 0x10, 0x10}, /* F */
    {0x0e, 0x11, 0x10, 0x17, 0x11, 0x11, 0x0e}, /* G */
    {0x11, 0x11, 0x11, 0x1f, 0x11, 0x11, 0x11}, /* H */
    {0x0e, 0x04, 0x04, 0x04, 0x04, 0x04, 0x0e}, /* I */
    {0x07, 0x02, 0x02, 0x02, 0x12, 0x12, 0x0c}, /* J */
    {0x11, 0x12, 0x14, 0x18, 0x14, 0x12, 0x11}, /* K */
    {0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x1f}, /* L */
    {0x11, 0x1b, 0x15, 0x11, 0x11, 0x11, 0x11}, /* M */
    {0x11, 0x19, 0x15, 0x13, 0x11, 0x11, 0x11}, /* N */
    {0x0e, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0e}, /* O */
    {0x1e, 0x11, 0x11, 0x1e, 0x10, 0x10, 0x10}, /* P */
    {0x0e, 0x11, 0x11, 0x11, 0x15, 0x12, 0x0d}, /* Q */
    {0x1e, 0x11, 0x11, 0x1e, 0x14, 0x12, 0x11}, /* R */
    {0x0f, 0x10, 0x10, 0x0e, 0x01, 0x01, 0x1e}, /* S */
    {0x1f, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04}, /* T */
    {0x11, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0e}, /* U */
    {0x11, 0x11, 0x11, 0x11, 0x11, 0x0a, 0x04}, /* V */
    {0x11, 0x11, 0x11, 0x11, 0x15, 0x1b, 0x11}, /* W */
    {0x11, 0x11, 0x0a, 0x04, 0x0a, 0x11, 0x11}, /* X */
    {0x11, 0x11, 0x0a, 0x04, 0x04, 0x04, 0x04}, /* Y */
    {0x1f, 0x01, 0x02, 0x04, 0x08, 0x10, 0x1f}, /* Z */
};
static const u8 FONT5X7_09[10][7] = {
    {0x0e, 0x11, 0x13, 0x15, 0x19, 0x11, 0x0e}, /* 0 */
    {0x04, 0x0c, 0x04, 0x04, 0x04, 0x04, 0x0e}, /* 1 */
    {0x0e, 0x11, 0x01, 0x06, 0x08, 0x10, 0x1f}, /* 2 */
    {0x1e, 0x01, 0x01, 0x0e, 0x01, 0x01, 0x1e}, /* 3 */
    {0x02, 0x06, 0x0a, 0x12, 0x1f, 0x02, 0x02}, /* 4 */
    {0x1f, 0x10, 0x1e, 0x01, 0x01, 0x11, 0x0e}, /* 5 */
    {0x0e, 0x10, 0x10, 0x1e, 0x11, 0x11, 0x0e}, /* 6 */
    {0x1f, 0x01, 0x02, 0x04, 0x08, 0x08, 0x08}, /* 7 */
    {0x0e, 0x11, 0x11, 0x0e, 0x11, 0x11, 0x0e}, /* 8 */
    {0x0e, 0x11, 0x11, 0x0f, 0x01, 0x01, 0x0e}, /* 9 */
};
static const u8 FONT5X7_PUNCT[5][7] = {
    {0x00, 0x00, 0x00, 0x00, 0x00, 0x0c, 0x0c}, /* . */
    {0x00, 0x0c, 0x0c, 0x00, 0x0c, 0x0c, 0x00}, /* : */
    {0x00, 0x00, 0x00, 0x1f, 0x00, 0x00, 0x00}, /* - */
    {0x10, 0x08, 0x04, 0x02, 0x04, 0x08, 0x10}, /* > */
    {0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00}, /* space */
};

static const u8 *glyph_rows(char c) {
    if (c >= 'a' && c <= 'z') c = (char)(c - 'a' + 'A');
    if (c >= 'A' && c <= 'Z') return FONT5X7_AZ[c - 'A'];
    if (c >= '0' && c <= '9') return FONT5X7_09[c - '0'];
    if (c == '.') return FONT5X7_PUNCT[0];
    if (c == ':') return FONT5X7_PUNCT[1];
    if (c == '-') return FONT5X7_PUNCT[2];
    if (c == '>') return FONT5X7_PUNCT[3];
    return FONT5X7_PUNCT[4];
}

static void ovl_draw_text(u32 *ovl, u32 x0, u32 y0, const char *s, u32 fg) {
    for (u32 i = 0; s[i] && x0 + i * 6u + 5u <= 318u; ++i) {
        const u8 *g = glyph_rows(s[i]);
        for (u32 r = 0; r < 7u && y0 + r < 30u; ++r) {
            u8 bits = g[r];
            for (u32 c = 0; c < 5u; ++c)
                if (bits & (1u << (4u - c))) ovl[(y0 + r) * 320u + x0 + i * 6u + c] = fg;
        }
    }
}

static size_t append_str(char *dst, size_t pos, size_t cap, const char *s) {
    while (*s && pos + 1 < cap) dst[pos++] = *s++;
    dst[pos] = 0;
    return pos;
}

static size_t append_u32(char *dst, size_t pos, size_t cap, u32 v) {
    char tmp[12];
    size_t n = 0;
    do {
        tmp[n++] = (char)('0' + (v % 10u));
        v /= 10u;
    } while (v && n < sizeof tmp);
    while (n > 0 && pos + 1 < cap) dst[pos++] = tmp[--n];
    dst[pos] = 0;
    return pos;
}

static void format_disclosure(char *out, size_t cap, const char *label, u32 ip, u16 port, u16 proto) {
    size_t p = 0;
    p = append_str(out, p, cap, "EXPORT ");
    p = append_str(out, p, cap, label[0] ? label : "photo");
    p = append_str(out, p, cap, " -> ");
    p = append_u32(out, p, cap, (ip >> 24) & 0xffu);
    p = append_str(out, p, cap, ".");
    p = append_u32(out, p, cap, (ip >> 16) & 0xffu);
    p = append_str(out, p, cap, ".");
    p = append_u32(out, p, cap, (ip >> 8) & 0xffu);
    p = append_str(out, p, cap, ".");
    p = append_u32(out, p, cap, ip & 0xffu);
    p = append_str(out, p, cap, ":");
    p = append_u32(out, p, cap, port);
    p = append_str(out, p, cap, proto == 17u ? " UDP" : " IP");
}

static void paint_overlay(int allow_focused, const char *disclosure) {
    u32 *ovl = (u32 *)(uintptr_t)OVL_FB_VA;
    u32 bg = allow_focused ? 0xff00897bu : 0xff1e3a5fu;
    u32 border = allow_focused ? 0xffffffffu : 0xff90caf9u;
    u32 deny_c = allow_focused ? 0xff37474fu : 0xffef5350u;
    u32 allow_c = allow_focused ? 0xff69f0aeu : 0xff37474fu;
    for (u32 y = 0; y < 32u; ++y) {
        for (u32 x = 0; x < 320u; ++x) {
            u32 px = bg;
            if (y < 2u || y >= 30u || x < 2u || x >= 318u) px = border;
            else if (y >= 14u && y < 28u && x >= 12u && x < 100u) px = deny_c;
            else if (y >= 14u && y < 28u && x >= 220u && x < 308u) px = allow_c;
            ovl[y * 320u + x] = px;
        }
    }
    ovl_draw_text(ovl, 8u, 4u, disclosure, 0xffffffffu);
    ovl_draw_text(ovl, 44u, 18u, "DENY", allow_focused ? 0xffcfd8dcu : 0xffffffffu);
    ovl_draw_text(ovl, 249u, 18u, "ALLOW", allow_focused ? 0xff00251au : 0xffcfd8dcu);
}

static void handle_consent_req(u64 rtok, u32 src_dom, u64 sgen, const u8 *pl, u16 plen, u64 op_id) {
    if (plen != 20u) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }
    u64 gtok = u_g64(pl, 0);
    u32 sink = u_g32(pl, 8);
    u32 dest_ip = u_g32(pl, 12);
    u16 dest_port = u_g16(pl, 16);
    u16 proto = u_g16(pl, 18);

    /* Root 10/12 admission: require fresh, non-expired gesture token bound to focused caller generation + zero overflow. */
    u64 now_ms = (u64)sys0(SYS_CLOCK_NS) / 1000000ull;
    if (!g_gesture_ready || gtok == 0ull || gtok != g_gesture_tok_id || src_dom != g_focus_dom ||
        sgen != g_focus_gen || g_gesture_dom_gen != sgen || g_gesture_dom_gen != g_focus_gen ||
        now_ms < g_gesture_tok_ms || now_ms - g_gesture_tok_ms > GESTURE_TTL_MS || g_overflow_cnt != 0ull) {
        clear_gesture_state();
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }
    clear_gesture_state();

    /* 1. Walk the complete Space-2 metadata view via the 24 B paginated OP_FS_PICKER_LIST (zero photo bytes). */
    struct picker_pick pk;
    u16 perr = picker_walk(op_id + 1000ull, &pk);
    if (perr != CAP_ERR_OK) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, perr, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }
    u64 picker_space_epoch = pk.epoch;
    u64 obj_id = pk.obj_id;
    u64 obj_ver = pk.obj_ver;
    u32 obj_meta_epoch = pk.meta_epoch;
    u8 photo_cid[32];
    u_memcpy(photo_cid, pk.cid, 32);
    char label[24];
    u_memcpy(label, pk.label, sizeof label);

    /* 2. Snapshot live egress policy under PermitLock. */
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

    char disclosure[64];
    format_disclosure(disclosure, sizeof disclosure, label, eg->dest_ip, eg->dest_port, eg->proto);

    drain_input_nonblock();
    if (!all_keys_up() || g_overflow_cnt != 0ull) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    /* 3. Overlay flush #1 (Deny focused): arms VMM Group 1 KEY_TAB after input_delay_ms. */
    paint_overlay(0, disclosure);
    if (sys5(SYS_GPU_COMMIT, CAP_GPU, 1ull, 0ull, 320ull | (32ull << 16), OVL_FB_VA) != 0) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    /* 4. Wait for KEY_TAB press + release restoring all_keys_up() == 1. */
    struct cap_inp_event *ev = (struct cap_inp_event *)(uintptr_t)(SCRATCH_VA + OFF_INP_EV);
    int tab_pressed = 0, tab_released = 0;
    u64 t_wait0 = (u64)sys0(SYS_CLOCK_NS);
    while (!tab_released && (u64)sys0(SYS_CLOCK_NS) - t_wait0 < 2000000000ull) {
        i64 ir = sys3(SYS_INP_RECV, CAP_INP, SCRATCH_VA + OFF_INP_EV, 1ull);
        if (ir != 0) continue;
        process_inp_event(ev);
        if (g_overflow_cnt != 0ull || (ev->type == 1u && ev->code == KEY_ESC) ||
            (ev->type == 1u && ev->code == KEY_ENTER && ev->value == 1u)) {
            send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
            return;
        }
        if (ev->type == 1u && ev->code == KEY_TAB) {
            if (ev->value == 1u) tab_pressed = 1;
            else if (ev->value == 0u && tab_pressed && all_keys_up()) tab_released = 1;
        }
    }
    if (!tab_released || g_overflow_cnt != 0ull) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    /* Drain any queued input immediately BEFORE overlay flush #2; abort on held key or overflow. */
    drain_input_nonblock();
    if (!all_keys_up() || g_overflow_cnt != 0ull) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    /* 5. Overlay flush #2 (Allow focused): arms VMM Group 2 KEY_ENTER after input_delay_ms. */
    paint_overlay(1, disclosure);
    if (sys5(SYS_GPU_COMMIT, CAP_GPU, 1ull, 0ull, 320ull | (32ull << 16), OVL_FB_VA) != 0) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }
    u64 overlay_flush_ns = (u64)sys0(SYS_CLOCK_NS);
    u64 presented_us_2 = overlay_flush_ns / 1000ull;
    u64 last_nonenter_us = presented_us_2;
    u64 presented_seq_2 = g_last_in_seq;

    /* 6. Wait for KEY_ENTER press verifying Root 11 true quiet interval (>= 400 ms after max(presented_us_2, last_nonenter_us)). */
    int enter_ok = 0;
    t_wait0 = (u64)sys0(SYS_CLOCK_NS);
    while (!enter_ok && (u64)sys0(SYS_CLOCK_NS) - t_wait0 < 2000000000ull) {
        i64 ir = sys3(SYS_INP_RECV, CAP_INP, SCRATCH_VA + OFF_INP_EV, 1ull);
        if (ir != 0) continue;
        int was_all_up = all_keys_up();
        process_inp_event(ev);
        if (g_overflow_cnt != 0ull || (ev->type == 1u && ev->code == KEY_ESC)) {
            send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
            return;
        }
        if (ev->type == 1u && ev->code == KEY_ENTER && ev->value == 1u) {
            u64 quiet_base = presented_us_2 > last_nonenter_us ? presented_us_2 : last_nonenter_us;
            if (!was_all_up || ev->in_seq <= presented_seq_2 || ev->t_us < quiet_base + 400000ull ||
                g_overflow_cnt != 0ull) {
                send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                return;
            }
            enter_ok = 1;
        } else {
            if (ev->t_us > last_nonenter_us) last_nonenter_us = ev->t_us;
        }
    }
    if (!enter_ok) {
        send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    /* 7. Create kernel-held ARMED ConsentTicket via SYS_CAP32_OP(TICKET_CREATE). */
    u64 confirm_ns = (u64)sys0(SYS_CLOCK_NS);
    u64 expiry_ms = (confirm_ns / 1000000ull) + 4000ull;
    struct consent_ticket_req *treq = (struct consent_ticket_req *)(uintptr_t)(SCRATCH_VA + OFF_TICKET);
    u_memset(treq, 0, sizeof *treq);
    treq->req_dom_id = src_dom;
    treq->owner_dom_id = DOM_FILES;
    treq->req_dom_gen = sgen;
    treq->space_id = 2ull;
    treq->obj_id = obj_id;
    treq->obj_ver = obj_ver;
    treq->expiry_ms = expiry_ms;
    treq->presented_egress_epoch = eg->egress_epoch;
    treq->obj_meta_epoch = obj_meta_epoch;
    treq->sink = sink;
    treq->dest_ip = dest_ip;
    treq->dest_port = dest_port;
    treq->proto = proto;
    treq->ev_m_gen = g_ev_m_gen;
    treq->reserved = 0u;
    treq->picker_space_epoch = picker_space_epoch;
    u_memcpy(treq->photo_cid, photo_cid, 32);

    i64 tid = sys3(SYS_CAP32_OP, CAP32_OP_TICKET_CREATE, SCRATCH_VA + OFF_TICKET, 0ull);
    if (tid <= 0) {
        u16 cerr = CAP_ERR_PERM;
        if (tid == AOS_EAGAIN) cerr = CAP_ERR_STATE;
        else if (tid == AOS_ESTALE) cerr = CAP_ERR_STALE;
        send_env_reply(rtok, OP_UI_CONSENT_REQ, cerr, OUTCOME_CLEAN_NONE, op_id, 0, 0);
        return;
    }

    /* 8. Notify files (3) via OP_UI_CONSENT_TICKET_NOTIFY to mint Cap32 handle. */
    struct cap32_mint_req nreq;
    u_memset(&nreq, 0, sizeof nreq);
    nreq.ticket_id = (u64)tid;
    nreq.dst_dom_id = src_dom;
    nreq.obj_meta_epoch = obj_meta_epoch;
    nreq.dst_dom_gen = sgen;
    nreq.space_id = 2ull;
    nreq.obj_id = obj_id;
    nreq.obj_ver = obj_ver;
    nreq.expiry_ms = expiry_ms;
    nreq.sink = sink;
    nreq.dest_ip = dest_ip;
    u_memcpy(nreq.photo_cid, photo_cid, 32);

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
    u_p64(hrep, 0, cap32_h);
    u_p64(hrep, 8, overlay_flush_ns);
    u_p64(hrep, 16, confirm_ns);
    send_env_reply(rtok, OP_UI_CONSENT_REQ, CAP_ERR_OK, OUTCOME_COMMITTED, op_id, 24u, hrep);
}

i64 user_main(u64 a0, u64 a1, u64 a2) {
    (void)a0;
    (void)a1;
    (void)a2;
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
        if (msg == AOS_EAGAIN) {
            (void)sys0(SYS_YIELD);
            continue;
        }
        if (msg < 0) continue;
        u32 src_dom = (u32)(rdx >> 32);
        u16 op = (u16)(msg & 0xffffu);
        u16 plen = (u16)((msg >> 32) & 0xffffu);
        if (!pva) {
            send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, 0, 0, 0);
            continue;
        }
        const struct cap_ipc_env *env = (const struct cap_ipc_env *)(uintptr_t)pva;
        const u8 *pl = (const u8 *)(uintptr_t)(pva + 72);
        u64 op_id = env->arg3;
        if (env->magic != CAP_IPC_MAGIC_LE || env->version != 1 || env->opcode != op || plen > 4024u) {
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
            continue;
        }

        if (op == OP_UI_SUBMIT_DL) {
            if (src_dom != DOM_ALIEN_PIC || plen < 4u) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, src_dom != DOM_ALIEN_PIC ? CAP_ERR_PERM : CAP_ERR_ARG,
                               OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u16 rcnt = u_g16(pl, 0);
            u16 rres = u_g16(pl, 2);
            if (rres != 0u || (u32)4u + (u32)rcnt * 12u != (u32)plen) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            int rects_ok = 1;
            for (u16 i = 0; i < rcnt; ++i) {
                size_t ro = 4u + (size_t)i * 12u;
                u32 x = u_g16(pl, ro + 0), y = u_g16(pl, ro + 2), w = u_g16(pl, ro + 4), h = u_g16(pl, ro + 6);
                if (w == 0u || h == 0u || x + w > 320u || y + h > 168u) {
                    rects_ok = 0;
                    break;
                }
            }
            if (!rects_ok) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            update_focus(src_dom, sgen);
            u32 *fb = (u32 *)(uintptr_t)CLIENT_FB_VA;
            for (u32 i = 0; i < 320u * 168u; ++i) fb[i] = 0xff000000u;
            for (u16 i = 0; i < rcnt; ++i) {
                size_t ro = 4u + (size_t)i * 12u;
                u32 x = u_g16(pl, ro + 0), y = u_g16(pl, ro + 2), w = u_g16(pl, ro + 4), h = u_g16(pl, ro + 6);
                u32 bgra = u_g32(pl, ro + 8);
                for (u32 yy = y; yy < y + h; ++yy)
                    for (u32 xx = x; xx < x + w; ++xx) fb[yy * 320u + xx] = bgra;
            }
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (sys5(SYS_GPU_COMMIT, CAP_GPU, 0ull, 0ull, 320ull | (168ull << 16), CLIENT_FB_VA) != 0) {
                send_env_reply(rtok, op, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            g_frame_seq++;
            u8 frep[8];
            u_p64(frep, 0, g_frame_seq);
            send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_COMMITTED, op_id, 8u, frep);
            continue;
        }

        if (op == OP_UI_POLL_GESTURE) {
            if (src_dom != DOM_ALIEN_PIC || plen != 8u) {
                (void)sys2(SYS_MEM_UNMAP, pva, 1);
                send_env_reply(rtok, op, src_dom != DOM_ALIEN_PIC ? CAP_ERR_PERM : CAP_ERR_ARG,
                               OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            u32 wflags = u_g32(pl, 0);
            u32 wres = u_g32(pl, 4);
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (wres != 0u || wflags > 1u) {
                send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0);
                continue;
            }
            if (g_focus_gen == 0ull) update_focus(src_dom, sgen);
            drain_input_nonblock();
            if (!g_gesture_ready && wflags == 1u) {
                struct cap_inp_event *ev = (struct cap_inp_event *)(uintptr_t)(SCRATCH_VA + OFF_INP_EV);
                u64 t0 = (u64)sys0(SYS_CLOCK_NS);
                while (!g_gesture_ready && (u64)sys0(SYS_CLOCK_NS) - t0 < 500000000ull) {
                    if (sys3(SYS_INP_RECV, CAP_INP, SCRATCH_VA + OFF_INP_EV, 1ull) == 0) process_inp_event(ev);
                }
            }
            u64 gnow_ms = (u64)sys0(SYS_CLOCK_NS) / 1000000ull;
            if (g_gesture_ready && g_focus_dom == src_dom && g_focus_gen == sgen &&
                g_gesture_dom_gen == sgen && gnow_ms >= g_gesture_tok_ms &&
                gnow_ms - g_gesture_tok_ms <= GESTURE_TTL_MS && g_overflow_cnt == 0ull) {
                u8 grep[16];
                u_p64(grep, 0, g_gesture_tok_id);
                u_p64(grep, 8, g_gesture_tok_ms);
                send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_CLEAN_NONE, op_id, 16u, grep);
            } else {
                send_env_reply(rtok, op, wflags == 1u ? CAP_ERR_DEV_TIMEOUT : CAP_ERR_STATE, OUTCOME_CLEAN_NONE,
                               op_id, 0, 0);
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
