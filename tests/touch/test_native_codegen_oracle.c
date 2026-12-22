/*
 * tests/touch/test_native_codegen_oracle.c -- Multi-engine C11 oracle for
 * AlienTouch native Swift 6 + Kotlin codegen semantic parity (ATOB v2).
 */
#include "am_runtime.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define REQUIRE(c) do { if (!(c)) { fprintf(stderr, "FATAL %s:%d: %s\n", __FILE__, __LINE__, #c); exit(2); } } while (0)

static uint8_t *am_test_slurp(const char *path, size_t max_bytes, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return NULL; }
    long n = ftell(f);
    if (n < 0 || (uint64_t)n > (uint64_t)max_bytes || fseek(f, 0, SEEK_SET) != 0) { fclose(f); return NULL; }
    uint8_t *b = (uint8_t *)malloc((size_t)n + 1U);
    if (!b) { fclose(f); return NULL; }
    if (n > 0 && fread(b, 1, (size_t)n, f) != (size_t)n) { free(b); fclose(f); return NULL; }
    int extra = fgetc(f), rc = fclose(f);
    if (extra != EOF || rc != 0) { free(b); return NULL; }
    b[n] = 0;
    if (out_len) *out_len = (size_t)n;
    return b;
}

#ifdef AM_ORACLE_MODE_AOT
extern const AmAotVTable app_vtable;
#endif

typedef struct { uint8_t *data; size_t len, cap; } Buf;

static void buf_put(Buf *b, const void *src, size_t n) {
    if (!n) return;
    if (b->len + n > b->cap) {
        size_t nc = b->cap ? b->cap * 2U : 4096U;
        while (nc < b->len + n) nc *= 2U;
        uint8_t *p = (uint8_t *)realloc(b->data, nc);
        REQUIRE(p != NULL);
        b->data = p; b->cap = nc;
    }
    memcpy(b->data + b->len, src, n);
    b->len += n;
}
static void buf_u8(Buf *b, uint8_t v) { buf_put(b, &v, 1); }
static void buf_u16(Buf *b, uint16_t v) { uint8_t t[2]; am_wr_u16(t, v); buf_put(b, t, 2); }
static void buf_u32(Buf *b, uint32_t v) { uint8_t t[4]; am_wr_u32(t, v); buf_put(b, t, 4); }
static void buf_i32(Buf *b, int32_t v) { buf_u32(b, (uint32_t)v); }
static void buf_u64(Buf *b, uint64_t v) { uint8_t t[8]; am_wr_u64(t, v); buf_put(b, t, 8); }
static void buf_i64(Buf *b, int64_t v) { uint8_t t[8]; am_wr_i64(t, v); buf_put(b, t, 8); }

static void print_constants(void) {
    static const struct { const char *k; int64_t v; } k_c[] = {
        { "AM_EFFECT_BUF_BYTES", AM_EFFECT_BUF_BYTES }, { "AM_TREE_SNAPSHOT_BYTES", AM_TREE_SNAPSHOT_BYTES },
        { "AM_PATCH_BUF_BYTES", AM_PATCH_BUF_BYTES }, { "AM_STR_MAX_BYTES", AM_STR_MAX_BYTES },
        { "AM_MAX_FUEL_INSTR", AM_MAX_FUEL_INSTR }, { "AM_MAX_WORK_UNITS", AM_MAX_WORK_UNITS },
        { "AM_AMST_MAX_DEPTH", AM_AMST_MAX_DEPTH }, { "AM_AMST_MAX_NODES", AM_AMST_MAX_NODES },
        { "AM_AMST_MAX_BYTES", AM_AMST_MAX_BYTES }, { "AM_PENDING_ASYNC_MAX", AM_PENDING_ASYNC_MAX },
        { "AM_EVENT_TYPE_ID", AM_EVENT_TYPE_ID }, { "AM_EVENT_FIELD_COUNT", AM_EVENT_FIELD_COUNT },
        { "AM_EFFECT_TYPE_ID", AM_EFFECT_TYPE_ID }, { "AM_USER_TYPE_ID_MAX", AM_USER_TYPE_ID_MAX },
        { "AM_AMST_TYPE_ID", AM_AMST_TYPE_ID }, { "AM_BC_MAX_CONSTS", AM_BC_MAX_CONSTS },
        { "AM_BC_MAX_STRS", AM_BC_MAX_STRS }, { "AM_BC_MAX_STR_POOL", AM_BC_MAX_STR_POOL },
        { "AM_BC_MAX_FNS", AM_BC_MAX_FNS }, { "AM_BC_MAX_CODE_WORDS", AM_BC_MAX_CODE_WORDS },
        { "AM_BC_MAX_LOCALS", AM_BC_MAX_LOCALS }, { "AM_BC_MAX_ARITY", AM_BC_MAX_ARITY },
        { "AM_ROLLOVER_LIMIT", AM_ROLLOVER_LIMIT }, { "AM_MAX_PATCH_OPS", AM_MAX_PATCH_OPS },
    };
    for (size_t i = 0; i < sizeof(k_c) / sizeof(k_c[0]); ++i) printf("%s=%lld\n", k_c[i].k, (long long)k_c[i].v);
}

static int answer_measures(AmApp *app, AmMeasureEnvelope *m, AmPatchEnvelope *p) {
    uint8_t ammr[65536];
    int rc = AM_STATUS_MEASURE_PENDING;
    while (rc == AM_STATUS_MEASURE_PENDING) {
        if (!m->ammq_bytes || m->ammq_len < AM_AMMQ_HDR_SIZE) return AM_ERR_INVALID;
        uint16_t round = am_rd_u16(m->ammq_bytes + 6);
        uint64_t tok = am_rd_u64(m->ammq_bytes + 8);
        uint32_t gen = am_rd_u32(m->ammq_bytes + 16), cnt = am_rd_u32(m->ammq_bytes + 20);
        int hlen = am_ammr_write_header(ammr, sizeof(ammr), round, tok, gen, cnt);
        if (hlen < 0) return hlen;
        size_t rp = AM_AMMQ_HDR_SIZE, wp = (size_t)hlen;
        for (uint32_t i = 0; i < cnt; ++i) {
            if (rp + 20U > m->ammq_len) return AM_ERR_INVALID;
            uint32_t rid = am_rd_u32(m->ammq_bytes + rp);
            int32_t fsz = am_rd_i32(m->ammq_bytes + rp + 8), mw = am_rd_i32(m->ammq_bytes + rp + 12);
            uint16_t tl = am_rd_u16(m->ammq_bytes + rp + 18);
            rp += 20U + (size_t)tl;
            int32_t wq = (int32_t)((int64_t)tl * (int64_t)fsz * 6 / 10);
            if (wq < 16) wq = 16;
            if (mw > 0 && wq > mw) wq = mw;
            if (wp + 12U > sizeof(ammr)) return AM_ERR_OOM;
            am_wr_u32(ammr + wp, rid); am_wr_i32(ammr + wp + 4, wq);
            am_wr_i32(ammr + wp + 8, fsz > 0 ? (fsz * 12 / 10) : 224);
            wp += 12U;
        }
        memset(p, 0, sizeof(*p)); memset(m, 0, sizeof(*m));
        rc = am_app_provide_measures(app, tok, ammr, wp, p, m);
    }
    return rc;
}

static void emit_vnode(Buf *out, const AmExecCtx *ctx, const AmVNodeObj *vn, uint8_t *tbuf, uint32_t idx1) {
    const AmTNode *tn = (tbuf && idx1 > 0U && idx1 <= am_tree_hdr(tbuf)->node_count)
                        ? &am_tree_nodes(tbuf)[idx1 - 1U] : NULL;
    buf_u32(out, tn ? tn->node_id : 0U); buf_u8(out, vn->kind); buf_i64(out, vn->key);
    const int32_t s32[14] = {
        vn->style.w_q4, vn->style.h_q4, vn->style.min_w_q4, vn->style.max_w_q4, vn->style.min_h_q4,
        vn->style.max_h_q4, vn->style.pad_top_q4, vn->style.pad_right_q4, vn->style.pad_bot_q4,
        vn->style.pad_left_q4, vn->style.gap_q4, vn->style.flex_grow, vn->style.flex_shrink, vn->style.flex_basis_q4
    };
    for (int i = 0; i < 14; ++i) buf_i32(out, s32[i]);
    buf_u8(out, vn->style.align_items); buf_u8(out, vn->style.justify);
    buf_u8(out, vn->style.align_self); buf_u8(out, vn->style.layout_flags);
    buf_u32(out, vn->field_id); buf_u32(out, vn->list_id); buf_u32(out, vn->lazy_total_items);
    buf_i32(out, vn->lazy_item_h_q4); buf_u16(out, vn->lazy_base_overscan); buf_u16(out, vn->lazy_max_overscan);
    buf_u8(out, (vn->flags & AM_VN_FLAG_HAS_JUMP) ? 1U : 0U);
    buf_i64(out, vn->scroll_target_y_q4); buf_u32(out, vn->scroll_jump_seq);
    bool sc = tn && (vn->kind == AM_VIEW_SCROLL_VIEW || vn->kind == AM_VIEW_LAZY_LIST);
    buf_i64(out, sc ? tn->eff_scroll : 0); buf_i64(out, sc ? tn->max_scroll : 0); buf_u32(out, sc ? tn->jump_seq : 0U);

    buf_u32(out, vn->prop_count);
    for (uint32_t i = 0; i < vn->prop_count; ++i) {
        const AmPropEntry *pe = &vn->props[i];
        buf_u16(out, pe->prop_id); buf_u8(out, pe->is_str);
        if (!pe->is_str) buf_i32(out, pe->i32_val);
        else {
            const uint8_t *sb = NULL; uint32_t sl = 0;
            if (am_val_get_str(ctx, pe->str_val, &sb, &sl)) { buf_u32(out, sl); buf_put(out, sb, sl); }
            else buf_u32(out, 0);
        }
    }
    buf_u32(out, vn->bind_count);
    for (uint32_t i = 0; i < vn->bind_count; ++i) { buf_u8(out, vn->binds[i].ev_kind); buf_u32(out, vn->binds[i].handler_id); }
    buf_u32(out, vn->child_count);
    uint32_t cur = 0, tf = tn ? tn->first_child : 0, tc = tn ? tn->child_count : 0;
    for (uint32_t i = 0; i < vn->child_count; ++i) {
        const AmVNodeObj *cv = (const AmVNodeObj *)am_val_obj(ctx, vn->children[i], AM_TAG_VNODE);
        uint32_t ci = 0;
        if (tbuf && tn) {
            AmTNode *nodes = am_tree_nodes(tbuf);
            while (cur < tc && (nodes[tf + cur].flags & AM_TN_ROW) != 0U) cur++;
            if (cur < tc) ci = tf + (cur++) + 1U;
        }
        emit_vnode(out, ctx, cv, tbuf, ci);
    }
}

static void emit_turn_view(Buf *payload, AmApp *app, AmCodeSlot *slot) {
    am_arena_reset(&app->frame); am_ctx_setup(app, &app->ctx, slot);
    AmVal vroot = AM_NIL, *sarr = NULL;
    uint32_t scnt = 0;
    const AmVNodeObj *main_vn = NULL;
    uint8_t *tbuf = app->tree_buf[app->tree_active];
    AmTreeHdr *th = am_tree_hdr(tbuf);
    if (am_engine_view(app, slot, app->committed_state, &vroot) == AM_OK) {
        if (am_val_tag(vroot) == AM_TAG_VNODE) main_vn = (const AmVNodeObj *)am_val_obj(&app->ctx, vroot, AM_TAG_VNODE);
        else {
            AmVal *el = NULL; uint32_t n = 0;
            if (am_val_get_vec(&app->ctx, vroot, &el, &n) && n >= 1U) {
                if (el[0] != AM_NIL) main_vn = (const AmVNodeObj *)am_val_obj(&app->ctx, el[0], AM_TAG_VNODE);
                if (n > 1U) { sarr = el + 1; scnt = n - 1U; }
            }
        }
    }
    buf_u8(payload, main_vn ? 1 : 0);
    if (main_vn) emit_vnode(payload, &app->ctx, main_vn, tbuf, th->main_root);
    buf_u32(payload, scnt);
    AmTPresent *tpres = th->present_count ? (AmTPresent *)(void *)(tbuf + th->present_off) : NULL;
    for (uint32_t i = 0; i < scnt; ++i) {
        AmVal *se = NULL; uint32_t sn = 0, tl = 0; int64_t sid = 0, pk = 0; const uint8_t *tb = NULL;
        if (!am_val_get_vec(&app->ctx, sarr[i], &se, &sn) || sn != 4U) continue;
        am_val_get_i64(se[0], &sid); am_val_get_i64(se[1], &pk); am_val_get_str(&app->ctx, se[2], &tb, &tl);
        const AmVNodeObj *rv = (const AmVNodeObj *)am_val_obj(&app->ctx, se[3], AM_TAG_VNODE);
        buf_u32(payload, (uint32_t)sid); buf_u8(payload, (uint8_t)pk); buf_u32(payload, tl); buf_put(payload, tb, tl);
        emit_vnode(payload, &app->ctx, rv, tbuf, (tpres && i < th->present_count) ? tpres[i].root : 0U);
    }
}

static void emit_turn_samples(Buf *payload, AmApp *app, AmCodeSlot *slot, const uint8_t *sb, size_t slen) {
    uint32_t lcnt = am_rd_u32(sb); if (lcnt > 16U) lcnt = 16U;
    size_t sp = 4U;
    buf_u32(payload, lcnt);
    for (uint32_t li = 0; li < lcnt && sp + 8U <= slen; ++li) {
        uint32_t lid = am_rd_u32(sb + sp), raw_rcnt = am_rd_u32(sb + sp + 4);
        sp += 8U;
        uint32_t rcnt = raw_rcnt > 64U ? 64U : raw_rcnt;
        buf_u32(payload, lid); buf_u32(payload, rcnt);
        for (uint32_t ri = 0; ri < rcnt && sp + 4U <= slen; ++ri) {
            uint32_t ridx = am_rd_u32(sb + sp); sp += 4U;
            buf_u32(payload, ridx);
            if (!am_engine_has_render_row(slot)) { buf_i32(payload, AM_ERR_NO_ROW_RENDERER); buf_u8(payload, 0); }
            else {
                am_arena_reset(&app->frame); am_ctx_setup(app, &app->ctx, slot);
                AmVal rv = AM_NIL;
                int rrc = am_engine_render_row(app, slot, app->committed_state, lid, ridx, &rv);
                const AmVNodeObj *rvn = (rrc == AM_OK) ? (const AmVNodeObj *)am_val_obj(&app->ctx, rv, AM_TAG_VNODE) : NULL;
                if (rrc == AM_OK && rvn) { buf_i32(payload, AM_OK); buf_u8(payload, 1); emit_vnode(payload, &app->ctx, rvn, NULL, 0); }
                else { buf_i32(payload, rrc != AM_OK ? rrc : AM_ERR_INVALID); buf_u8(payload, 0); }
            }
        }
        if (raw_rcnt > rcnt) {
            size_t skip = (size_t)(raw_rcnt - rcnt);
            sp = skip > (slen - sp) / 4U ? slen : sp + skip * 4U;
        }
    }
}

static void record_turn(Buf *payload, AmApp *app, uint32_t turn_idx, int32_t status,
                        const uint8_t *amef, uint32_t amef_len, const uint8_t *sb, size_t slen) {
    buf_u32(payload, turn_idx); buf_i32(payload, status);
    buf_u32(payload, app->committed_view_epoch); buf_u32(payload, app->committed_code_epoch);
    AmCodeSlot *slot = &app->code[app->code_active];
    uint32_t amst_len = 0;
    if (status == AM_OK && app->has_tree) {
        static uint8_t amst_tmp[AM_AMST_MAX_BYTES];
        am_arena_reset(&app->frame); am_ctx_setup(app, &app->ctx, slot);
        if (am_amst_encode(&app->ctx, app->committed_state, slot->desc, slot->desc_len,
                           amst_tmp, sizeof(amst_tmp), &amst_len) == AM_OK) {
            buf_u32(payload, amst_len); buf_put(payload, amst_tmp, amst_len);
        } else buf_u32(payload, 0);
    } else buf_u32(payload, 0);

    uint32_t ce = 0, ecnt = 0;
    if (status == AM_OK && amef && amef_len >= AM_AMEF_HDR_SIZE &&
        am_amef_parse_header(amef, amef_len, &ce, &ecnt) == AM_OK) {
        buf_u32(payload, ecnt);
        for (size_t pos = AM_AMEF_HDR_SIZE, i = 0; i < ecnt && pos + 8U <= amef_len; ++i) {
            uint32_t eid = am_rd_u32(amef + pos); uint8_t ek = amef[pos + 4];
            uint16_t plen = am_rd_u16(amef + pos + 6); pos += 8U;
            if (pos + plen > amef_len) break;
            buf_u32(payload, eid); buf_u8(payload, ek); buf_u32(payload, plen); buf_put(payload, amef + pos, plen);
            pos += plen;
        }
    } else buf_u32(payload, 0);

    if (status == AM_OK && app->has_tree) emit_turn_view(payload, app, slot);
    else { buf_u8(payload, 0); buf_u32(payload, 0); }
    if (status == AM_OK && app->has_tree && sb && slen >= 4U) emit_turn_samples(payload, app, slot, sb, slen);
    else buf_u32(payload, 0);
}

static int scan_sample_lists(const uint8_t *buf, size_t len, size_t pos, size_t *out_bytes) {
    size_t start = pos;
    if (len - pos < 4U) return -1;
    uint32_t lcnt = am_rd_u32(buf + pos); pos += 4U;
    for (uint32_t i = 0; i < lcnt; ++i) {
        if (len - pos < 8U) return -1;
        uint32_t rcnt = am_rd_u32(buf + pos + 4); pos += 8U;
        if (rcnt > (len - pos) / 4U) return -1;
        pos += (size_t)rcnt * 4U;
    }
    *out_bytes = pos - start;
    return 0;
}

static int run_migrate_amst(AmApp *app, const uint8_t *amst, uint32_t amst_len) {
    if (app->committed_code_epoch >= AM_ROLLOVER_LIMIT || app->next_view_epoch >= AM_ROLLOVER_LIMIT)
        return AM_ERR_EPOCH_EXHAUSTED;
    if (!app->has_tree) return AM_ERR_INVALID;
    AmCodeSlot *slot = &app->code[app->code_active];
    uint64_t old_hash = 0; const uint8_t *old_desc = NULL; uint32_t old_desc_len = 0, voff = 0;
    int rc = am_amst_header(amst, amst_len, &old_hash, &old_desc, &old_desc_len, &voff);
    if (rc != AM_OK || (rc = am_turn_begin(app, AM_TK_RELOAD)) != AM_OK) return rc;
    AmTurn *t = &app->turn;
    t->staged_code_slot = app->code_active; t->staged_code_epoch = app->committed_code_epoch + 1U;
    t->want_full_reset = t->is_reload = true; t->pending_async_count = 0; t->staged_next_effect_id = 1;
    am_ctx_setup(app, &app->ctx, slot);

    bool same = old_desc_len == slot->desc_len && memcmp(old_desc, slot->desc, old_desc_len) == 0;
    bool has_mig = (slot->is_aot && slot->aot->fn_migrate) || (!slot->is_aot && slot->hdr.entry_migrate != AM_BC_ENTRY_ABSENT);
    AmVal st = AM_NIL;
    if (same) rc = am_amst_decode_direct(&app->ctx, amst, amst_len, slot->desc, slot->desc_len, &st);
    else if (has_mig) {
        AmVal av = AM_NIL;
        rc = am_amst_decode_amstval(&app->ctx, amst, amst_len, &av);
        if (rc == AM_OK) {
            static const char hex[] = "0123456789abcdef";
            uint8_t ho[16]; int err = 0;
            for (uint32_t i = 0; i < 16U; ++i) ho[i] = (uint8_t)hex[(old_hash >> (60U - 4U * i)) & 0xFU];
            AmVal hv = am_rt_mk_str(&app->ctx, ho, 16U, &err);
            rc = err == AM_OK ? am_engine_migrate(app, slot, av, hv, &st) : err;
        }
    } else rc = AM_ERR_SCHEMA_MISMATCH;
    if (rc == AM_OK) rc = am_state_conforms(&app->ctx, st, slot->desc, slot->desc_len);
    if (rc != AM_OK) { am_turn_rollback(app); app->ctx.trap = 0; am_ctx_setup(app, &app->ctx, slot); return rc; }
    AmPatchEnvelope pe = {0}; AmMeasureEnvelope me = {0};
    rc = am_turn_view_and_pipeline(app, st, true, &pe, &me);
    if (rc == AM_STATUS_MEASURE_PENDING) rc = answer_measures(app, &me, &pe);
    if (rc == AM_STATUS_PATCH_PENDING) rc = am_app_commit(app, pe.pending_token);
    if (rc < 0) { app->ctx.trap = 0; am_ctx_setup(app, &app->ctx, slot); }
    return rc;
}

int main(int argc, char **argv) {
    uint32_t profile = AM_PROFILE_UI_V1, policy_mask = 0x3FU;
#ifdef AM_ORACLE_MODE_AOT
    uint8_t engine_id = 2;
#else
    uint8_t engine_id = 1;
#endif
    const char *ambc_path = NULL, *in_path = NULL, *out_path = NULL;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--print-constants") == 0) { print_constants(); return 0; }
        else if (strcmp(argv[i], "--profile") == 0 && i + 1 < argc) profile = (uint32_t)strtoul(argv[++i], NULL, 10);
        else if (strcmp(argv[i], "--policy-mask") == 0 && i + 1 < argc) policy_mask = (uint32_t)strtoul(argv[++i], NULL, 10);
        else if (strcmp(argv[i], "--engine-id") == 0 && i + 1 < argc) engine_id = (uint8_t)strtoul(argv[++i], NULL, 10);
        else if (strcmp(argv[i], "--ambc") == 0 && i + 1 < argc) ambc_path = argv[++i];
        else if (strcmp(argv[i], "--in") == 0 && i + 1 < argc) in_path = argv[++i];
        else if (strcmp(argv[i], "--out") == 0 && i + 1 < argc) out_path = argv[++i];
    }
    if (!in_path || !out_path) { fprintf(stderr, "usage: oracle [--print-constants] | --in SCRIPT.atsc --out TRACE.atob\n"); return 2; }
#ifndef AM_ORACLE_MODE_AOT
    if (!ambc_path) { fprintf(stderr, "--ambc required in AMBC mode\n"); return 2; }
#endif
    size_t sc_len = 0;
    uint8_t *sc = am_test_slurp(in_path, 64U * 1024U * 1024U, &sc_len);
    if (!sc || sc_len < 8U || memcmp(sc, "ATSC", 4) != 0) { free(sc); return 1; }
    AmApp *app = am_app_create_with_config_profile(profile, policy_mask, &AM_SLAB_MAX);
    if (!app) { free(sc); return 1; }
#ifdef AM_ORACLE_MODE_AOT
    (void)ambc_path;
    int load_rc = am_app_register_aot(app, &app_vtable);
#else
    size_t bc_len = 0;
    uint8_t *bc = am_test_slurp(ambc_path, AM_BC_MAX_BYTES, &bc_len);
    int load_rc = bc ? am_app_load_bytecode(app, bc, bc_len) : AM_ERR_INVALID;
    free(bc);
#endif
    if (load_rc != AM_OK) { am_app_destroy(app); free(sc); return 1; }

    uint32_t cmd_count = am_rd_u32(sc + 4);
    size_t pos = 8U;
    Buf payload = {0};
    for (uint32_t t = 0; t < cmd_count; ++t) {
        size_t slen = 0;
        if (pos + 5U > sc_len) { free(payload.data); am_app_destroy(app); free(sc); return 1; }
        uint8_t op = sc[pos]; uint32_t blen = am_rd_u32(sc + pos + 1); pos += 5U;
        if (blen > sc_len - pos || scan_sample_lists(sc, sc_len, pos + blen, &slen) != 0) {
            free(payload.data); am_app_destroy(app); free(sc); return 1;
        }
        const uint8_t *body = sc + pos, *sbuf = sc + pos + blen;
        pos += blen + slen;
        if (op == 1U) {
            AmPatchEnvelope pe = {0}; AmMeasureEnvelope me = {0};
            int rc = am_app_step(app, body, blen, &pe, &me);
            if (rc == AM_STATUS_MEASURE_PENDING) rc = answer_measures(app, &me, &pe);
            if (rc == AM_STATUS_PATCH_PENDING) rc = am_app_commit(app, pe.pending_token);
            const uint8_t *ef_buf = NULL; uint32_t ef_len = 0; uint8_t ef_copy[AM_EFFECT_BUF_BYTES];
            if (rc == AM_OK && am_app_read_effects(app, &ef_buf, &ef_len) == AM_OK && ef_len > 0) {
                if (ef_len <= sizeof(ef_copy)) memcpy(ef_copy, ef_buf, ef_len);
                (void)am_app_ack_effects(app);
                record_turn(&payload, app, t, rc, ef_copy, ef_len, sbuf, slen);
            } else record_turn(&payload, app, t, rc, NULL, 0, sbuf, slen);
        } else if (op == 2U) record_turn(&payload, app, t, run_migrate_amst(app, body, blen), NULL, 0, sbuf, slen);
        else record_turn(&payload, app, t, AM_ERR_INVALID, NULL, 0, sbuf, slen);
    }

    Buf fin = {0};
    buf_put(&fin, "ATOB", 4); buf_u16(&fin, 2); buf_u8(&fin, engine_id);
    buf_u32(&fin, cmd_count); buf_u64(&fin, (uint64_t)payload.len); buf_put(&fin, payload.data, payload.len);
    FILE *f = fopen(out_path, "wb");
    int ok = f && (!fin.len || fwrite(fin.data, 1, fin.len, f) == fin.len);
    if (f && fclose(f) != 0) ok = 0;
    free(fin.data); free(payload.data); am_app_destroy(app); free(sc);
    return ok ? 0 : 1;
}
