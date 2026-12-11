/*
 * ext/touch/desktop/am_desktop_host.c -- Freestanding C11 AMBP v1 Native Desktop Host
 */
#include "am_desktop_host.h"
#include "../core/am_mem.h"

/* ------------------------------------------------------------------------- */
/* Internal Node Table & Shadow Tree Validation (Phase 1)                    */
/* ------------------------------------------------------------------------- */

static AmDesktopNode *tree_find_mut(AmDesktopTree *t, uint32_t id) {
    if (id == 0U) return NULL;
    for (uint32_t i = 0U; i < AM_DESKTOP_MAX_NODES; ++i) {
        if (t->nodes[i].used && t->nodes[i].id == id) return &t->nodes[i];
    }
    return NULL;
}

const AmDesktopNode *am_desktop_find_node(const AmDesktopTree *tree, uint32_t id) {
    if (tree == NULL || id == 0U) return NULL;
    for (uint32_t i = 0U; i < AM_DESKTOP_MAX_NODES; ++i) {
        if (tree->nodes[i].used && tree->nodes[i].id == id) return &tree->nodes[i];
    }
    return NULL;
}

static AmDesktopNode *tree_alloc(AmDesktopTree *t, uint32_t id, uint8_t kind) {
    if (id == 0U || tree_find_mut(t, id) != NULL) return NULL;
    for (uint32_t i = 0U; i < AM_DESKTOP_MAX_NODES; ++i) {
        if (!t->nodes[i].used) {
            am_memset(&t->nodes[i], 0, sizeof(AmDesktopNode));
            t->nodes[i].used = true;
            t->nodes[i].id = id;
            t->nodes[i].kind = kind;
            t->nodes[i].fg_rgba = 0xFFFFFFFFU;
            t->nodes[i].font_size_q4 = 224;
            return &t->nodes[i];
        }
    }
    return NULL;
}

static void tree_clear(AmDesktopTree *t) {
    am_memset(t, 0, sizeof(AmDesktopTree));
}

static bool tree_check_acyclic_dfs(const AmDesktopTree *t, uint32_t id, uint32_t depth,
                                   uint8_t *marks) {
    if (depth > AM_MAX_TREE_DEPTH) return false;
    uint32_t slot = AM_DESKTOP_MAX_NODES;
    for (uint32_t i = 0U; i < AM_DESKTOP_MAX_NODES; ++i) {
        if (t->nodes[i].used && t->nodes[i].id == id) {
            slot = i;
            break;
        }
    }
    if (slot == AM_DESKTOP_MAX_NODES) return false;
    if (marks[slot] != 0U) return false; /* cycle or shared node (strict tree required) */
    marks[slot] = 1U;
    const AmDesktopNode *n = &t->nodes[slot];
    if (n->kind == AM_VIEW_NATIVE) {
        if (n->child_count != 0U || n->native_kind_len == 0U) return false;
    }
    for (uint32_t c = 0U; c < n->child_count; ++c) {
        if (!tree_check_acyclic_dfs(t, n->children[c], depth + 1U, marks)) return false;
    }
    marks[slot] = 2U;
    return true;
}

static int phase1_decode_and_validate(AmDesktopHost *h, const AmPatchEnvelope *env,
                                      uint16_t *out_flags) {
    if (env == NULL || env->patch_bytes == NULL || env->patch_len < AM_AMBP_HDR_SIZE)
        return AM_ERR_INVALID;
    uint16_t flags = 0U;
    uint32_t view_epoch = 0U, frame_seq = 0U, op_count = 0U;
    int rc = am_ambp_parse_header(env->patch_bytes, env->patch_len,
                                  &flags, &view_epoch, &frame_seq, &op_count);
    if (rc != AM_OK) return rc;
    if (out_flags != NULL) *out_flags = flags;

    if ((flags & AMBP_FLAG_FULL_RESET) != 0U) {
        tree_clear(&h->shadow);
    } else {
        am_memcpy(&h->shadow, &h->committed, sizeof(AmDesktopTree));
    }

    size_t pos = AM_AMBP_HDR_SIZE;
    for (uint32_t i = 0U; i < op_count; ++i) {
        AmBpOp op;
        am_memset(&op, 0, sizeof(op));
        rc = am_ambp_next_op_profile(h->profile, env->patch_bytes, env->patch_len, &pos, &op);
        if (rc != AM_OK) return rc;

        switch (op.op) {
        case AM_BP_CREATE: {
            if (!am_profile_view_admitted(h->profile, (uint8_t)op.a)) return AM_ERR_INVALID;
            if (tree_alloc(&h->shadow, op.node_id, (uint8_t)op.a) == NULL) return AM_ERR_OOM;
            break;
        }
        case AM_BP_SET_ROOT: {
            if (op.node_id != 0U) {
                AmDesktopNode *rn = tree_find_mut(&h->shadow, op.node_id);
                if (rn == NULL || rn->parent_id != 0U) return AM_ERR_INVALID;
            }
            h->shadow.root_id = op.node_id;
            break;
        }
        case AM_BP_INSERT_CHILD: {
            AmDesktopNode *par = tree_find_mut(&h->shadow, op.a);
            AmDesktopNode *ch  = tree_find_mut(&h->shadow, op.b);
            if (par == NULL || ch == NULL || par->kind == AM_VIEW_NATIVE ||
                ch->id == par->id || ch->id == h->shadow.root_id ||
                ch->parent_id != 0U || op.c > par->child_count)
                return AM_ERR_INVALID;
            if (par->child_count >= AM_DESKTOP_MAX_CHILDREN)
                return AM_ERR_OOM;
            for (uint32_t k = par->child_count; k > op.c; --k)
                par->children[k] = par->children[k - 1U];
            par->children[op.c] = op.b;
            par->child_count++;
            ch->parent_id = op.a;
            break;
        }
        case AM_BP_REMOVE_CHILD: {
            AmDesktopNode *par = tree_find_mut(&h->shadow, op.a);
            AmDesktopNode *ch  = tree_find_mut(&h->shadow, op.b);
            if (par == NULL || ch == NULL) return AM_ERR_INVALID;
            uint32_t found = AM_DESKTOP_MAX_CHILDREN;
            for (uint32_t k = 0U; k < par->child_count; ++k) {
                if (par->children[k] == op.b) { found = k; break; }
            }
            if (found == AM_DESKTOP_MAX_CHILDREN) return AM_ERR_INVALID;
            for (uint32_t k = found; k + 1U < par->child_count; ++k)
                par->children[k] = par->children[k + 1U];
            par->child_count--;
            ch->parent_id = 0U;
            break;
        }
        case AM_BP_MOVE_CHILD: {
            AmDesktopNode *par = tree_find_mut(&h->shadow, op.a);
            if (par == NULL || op.c >= par->child_count) return AM_ERR_INVALID;
            uint32_t found = AM_DESKTOP_MAX_CHILDREN;
            for (uint32_t k = 0U; k < par->child_count; ++k) {
                if (par->children[k] == op.b) { found = k; break; }
            }
            if (found == AM_DESKTOP_MAX_CHILDREN) return AM_ERR_INVALID;
            for (uint32_t k = found; k + 1U < par->child_count; ++k)
                par->children[k] = par->children[k + 1U];
            for (uint32_t k = par->child_count - 1U; k > op.c; --k)
                par->children[k] = par->children[k - 1U];
            par->children[op.c] = op.b;
            break;
        }
        case AM_BP_DESTROY: {
            AmDesktopNode *n = tree_find_mut(&h->shadow, op.node_id);
            if (n == NULL) return AM_ERR_INVALID;
            if (n->parent_id != 0U) {
                AmDesktopNode *par = tree_find_mut(&h->shadow, n->parent_id);
                if (par != NULL) {
                    for (uint32_t k = 0U; k < par->child_count; ++k) {
                        if (par->children[k] == n->id) {
                            for (uint32_t j = k; j + 1U < par->child_count; ++j)
                                par->children[j] = par->children[j + 1U];
                            par->child_count--;
                            break;
                        }
                    }
                }
            }
            for (uint32_t k = 0U; k < n->child_count; ++k) {
                AmDesktopNode *ch = tree_find_mut(&h->shadow, n->children[k]);
                if (ch != NULL) ch->parent_id = 0U;
            }
            if (h->shadow.root_id == n->id) h->shadow.root_id = 0U;
            am_memset(n, 0, sizeof(AmDesktopNode));
            break;
        }
        case AM_BP_SET_PROP_I32: {
            if (!am_profile_prop_i32_admitted(h->profile, op.prop_id)) return AM_ERR_INVALID;
            AmDesktopNode *n = tree_find_mut(&h->shadow, op.node_id);
            if (n == NULL) return AM_ERR_INVALID;
            if (op.prop_id == AM_PROP_BG_RGBA) n->bg_rgba = (uint32_t)op.i32;
            else if (op.prop_id == AM_PROP_FG_RGBA) n->fg_rgba = (uint32_t)op.i32;
            else if (op.prop_id == AM_PROP_FONT_SIZE_Q4) n->font_size_q4 = op.i32;
            else if (op.prop_id == AM_PROP_BORDER_W_Q4) n->border_w_q4 = op.i32;
            else if (op.prop_id == AM_PROP_BORDER_RGBA) n->border_rgba = (uint32_t)op.i32;
            else if (op.prop_id == AM_PROP_CLIP) n->clip = op.i32;
            break;
        }
        case AM_BP_SET_PROP_STR: {
            if (!am_profile_prop_str_admitted(h->profile, op.prop_id)) return AM_ERR_INVALID;
            AmDesktopNode *n = tree_find_mut(&h->shadow, op.node_id);
            if (n == NULL) return AM_ERR_INVALID;
            if (op.prop_id == AM_PROP_TEXT) {
                uint16_t ncpy = (op.str_len < AM_DESKTOP_MAX_TEXT - 1U)
                                    ? (uint16_t)op.str_len
                                    : (uint16_t)(AM_DESKTOP_MAX_TEXT - 1U);
                if (ncpy < op.str_len) {
                    while (ncpy > 0U && (op.str[ncpy] & 0xC0U) == 0x80U) ncpy--;
                }
                if (ncpy > 0U) am_memcpy(n->text, op.str, ncpy);
                n->text[ncpy] = '\0';
                n->text_len = ncpy;
            } else if (op.prop_id == AM_PROP_NATIVE_KIND) {
                if (n->kind != AM_VIEW_NATIVE ||
                    !am_ascii_id_valid(op.str, op.str_len, AM_DESKTOP_MAX_NATIVE_KIND - 1U))
                    return AM_ERR_INVALID;
                if (n->native_kind_len != 0U &&
                    (n->native_kind_len != op.str_len ||
                     am_memcmp(n->native_kind, op.str, op.str_len) != 0))
                    return AM_ERR_INVALID;
                am_memcpy(n->native_kind, op.str, op.str_len);
                n->native_kind[op.str_len] = '\0';
                n->native_kind_len = (uint16_t)op.str_len;
            }
            break;
        }
        case AM_BP_UNSET_PROP: {
            if (!am_profile_prop_i32_admitted(h->profile, op.prop_id) &&
                !am_profile_prop_str_admitted(h->profile, op.prop_id))
                return AM_ERR_INVALID;
            if (op.prop_id == AM_PROP_NATIVE_KIND) return AM_ERR_INVALID;
            AmDesktopNode *n = tree_find_mut(&h->shadow, op.node_id);
            if (n == NULL) return AM_ERR_INVALID;
            if (op.prop_id == AM_PROP_TEXT) { n->text[0] = '\0'; n->text_len = 0U; }
            else if (op.prop_id == AM_PROP_BG_RGBA) n->bg_rgba = 0U;
            else if (op.prop_id == AM_PROP_FG_RGBA) n->fg_rgba = 0xFFFFFFFFU;
            else if (op.prop_id == AM_PROP_FONT_SIZE_Q4) n->font_size_q4 = 224;
            else if (op.prop_id == AM_PROP_BORDER_W_Q4) n->border_w_q4 = 0;
            else if (op.prop_id == AM_PROP_BORDER_RGBA) n->border_rgba = 0U;
            else if (op.prop_id == AM_PROP_CLIP) n->clip = 0;
            break;
        }
        case AM_BP_BIND_EVENT: {
            AmDesktopNode *n = tree_find_mut(&h->shadow, op.node_id);
            if (n == NULL || !am_profile_event_bindable(h->profile, n->kind, op.a)) return AM_ERR_INVALID;
            if ((uint8_t)op.a == AM_EV_TAP) {
                n->tap_handler = op.b;
                n->tap_epoch = view_epoch;
            }
            break;
        }
        case AM_BP_SET_FRAME: {
            AmDesktopNode *n = tree_find_mut(&h->shadow, op.node_id);
            if (n == NULL) return AM_ERR_INVALID;
            n->x_q4 = op.x;
            n->y_q4 = op.y;
            n->w_q4 = op.w;
            n->h_q4 = op.h;
            break;
        }
        default:
            break;
        }
    }
    if (pos != env->patch_len) return AM_ERR_INVALID;

    if (h->shadow.root_id != 0U) {
        uint8_t marks[AM_DESKTOP_MAX_NODES];
        am_memset(marks, 0, sizeof(marks));
        if (!tree_check_acyclic_dfs(&h->shadow, h->shadow.root_id, 0U, marks))
            return AM_ERR_INVALID;
    }
    h->shadow.has_tree = (h->shadow.root_id != 0U);
    h->shadow.view_epoch = view_epoch;
    h->shadow.frame_seq = frame_seq;
    return AM_OK;
}

int am_desktop_validate_patch(AmDesktopHost *h, const uint8_t *patch_bytes, uint32_t patch_len,
                              uint16_t *out_flags) {
    if (h == NULL) return AM_ERR_INVALID;
    AmPatchEnvelope env;
    am_memset(&env, 0, sizeof(env));
    env.patch_bytes = patch_bytes;
    env.patch_len = patch_len;
    return phase1_decode_and_validate(h, &env, out_flags);
}

/* ------------------------------------------------------------------------- */
/* Phase 2 Effect Intake (Pre-Reserved FIFO) & Phase 4 Dispatch              */
/* ------------------------------------------------------------------------- */

static void enter_faulted(AmDesktopHost *h) {
    h->health = AM_DESKTOP_FAULTED;
    h->input_quarantined = true;
    h->effect_fifo_staged = false;
    h->effect_fifo_len = 0U;
    tree_clear(&h->committed);
    tree_clear(&h->shadow);
}

static int phase2_intake_effects(AmDesktopHost *h, bool is_recovery) {
    /* Recovery turns MUST emit zero new effects and MUST NOT overwrite preserved staged FIFO. */
    if (is_recovery) {
        const uint8_t *rbuf = NULL;
        uint32_t rlen = 0U;
        if (am_app_read_effects(h->app, &rbuf, &rlen) != AM_OK || rlen != 0U)
            return AM_ERR_EFFECTS_PENDING;
        return AM_OK;
    }
    const uint8_t *ef_buf = NULL;
    uint32_t ef_len = 0U;
    int rc = am_app_read_effects(h->app, &ef_buf, &ef_len);
    if (rc != AM_OK) return AM_ERR_INVALID;
    if (ef_len == 0U) return AM_OK;
    if (ef_buf == NULL) return AM_ERR_INVALID;
    if (ef_len > AM_DESKTOP_EFFECT_BUF_CAP) return AM_ERR_OOM;

    am_memcpy(h->effect_fifo, ef_buf, ef_len);
    h->effect_fifo_len = ef_len;
    h->effect_fifo_staged = true;

    /* Initial ACK + up to 2 retries verified by am_app_read_effects probe. */
    for (int attempt = 0; attempt < 3; ++attempt) {
        int arc = am_app_ack_effects(h->app);
        if (arc == AM_OK) return AM_OK;
        const uint8_t *pbuf = NULL;
        uint32_t plen = 0U;
        if (am_app_read_effects(h->app, &pbuf, &plen) == AM_OK && plen == 0U)
            return AM_OK;
    }
    const uint8_t *fbuf = NULL;
    uint32_t flen = 0U;
    if (am_app_read_effects(h->app, &fbuf, &flen) == AM_OK && flen == 0U)
        return AM_OK;
    return AM_ERR_EFFECTS_PENDING;
}

static void phase4_dispatch_effects(AmDesktopHost *h) {
    if (!h->effect_fifo_staged || h->effect_fifo_len == 0U) return;
    uint32_t len = h->effect_fifo_len;
    h->effect_fifo_staged = false;
    h->effect_fifo_len = 0U;

    uint32_t code_epoch = 0U, count = 0U;
    if (am_amef_parse_header(h->effect_fifo, len, &code_epoch, &count) != AM_OK) return;
    (void)code_epoch;
    size_t pos = AM_AMEF_HDR_SIZE;
    for (uint32_t i = 0U; i < count && pos + 8U <= len; ++i) {
        if (h->health != AM_DESKTOP_OK) break;
        uint32_t eff_id = am_rd_u32(h->effect_fifo + pos);
        uint8_t  kind   = h->effect_fifo[pos + 4U];
        uint16_t plen   = am_rd_u16(h->effect_fifo + pos + 6U);
        pos += 8U;
        if (pos + plen > len) break;
        h->effects_dispatched++;
        if (h->cb.handle_effect != NULL)
            h->cb.handle_effect(h->cb_ctx, eff_id, kind, h->effect_fifo + pos, plen);
        pos += plen;
    }
}

/* ------------------------------------------------------------------------- */
/* Bounded Recovery & 4-Phase Turn Pipeline                                  */
/* ------------------------------------------------------------------------- */

static int run_4phase_commit(AmDesktopHost *h, const AmPatchEnvelope *patch,
                             bool is_recovery, int recovery_depth);

static int run_recovery(AmDesktopHost *h, int recovery_depth) {
    if (!h->has_committed_frame || recovery_depth >= 2) {
        enter_faulted(h);
        return AM_ERR_INVALID;
    }
    AmPatchEnvelope rec_patch;
    am_memset(&rec_patch, 0, sizeof(rec_patch));
    int rc = am_app_emit_recovery_reset(h->app, &rec_patch);
    if (rc != AM_STATUS_PATCH_PENDING) {
        enter_faulted(h);
        return rc < 0 ? rc : AM_ERR_INVALID;
    }
    h->recovery_resets++;
    return run_4phase_commit(h, &rec_patch, true, recovery_depth + 1);
}

static int run_4phase_commit(AmDesktopHost *h, const AmPatchEnvelope *patch,
                             bool is_recovery, int recovery_depth) {
    /* Phase 1: Shadow decode & validation BEFORE commit. */
    uint16_t flags = 0U;
    int rc = phase1_decode_and_validate(h, patch, &flags);
    (void)flags;
    if (rc != AM_OK) {
        (void)am_app_abort(h->app, patch->pending_token, AM_ABORT_VALIDATION);
        return run_recovery(h, recovery_depth);
    }

    /* Phase 2: Commit + Pre-Reserved Effect Intake. */
    int crc = AM_OK;
    if (!is_recovery && h->fault_inject == AM_DESKTOP_INJECT_COMMIT_UNCOMMITTED) {
        h->fault_inject = AM_DESKTOP_INJECT_NONE;
        crc = AM_ERR_BUSY; /* Simulate uncommitted failure while core is still in PATCH */
        if (h->app->turn_state == AM_TURN_PATCH) {
            (void)am_app_abort(h->app, patch->pending_token, AM_ABORT_HOST_RESET);
            return run_recovery(h, recovery_depth);
        }
        enter_faulted(h);
        return crc;
    } else if (!is_recovery && h->fault_inject == AM_DESKTOP_INJECT_COMMIT_UNCERTAIN) {
        h->fault_inject = AM_DESKTOP_INJECT_NONE;
        /* Core already committed (turn_state != PATCH), host saw uncertain bridge error -> FAULTED. */
        (void)am_app_commit(h->app, patch->pending_token);
        enter_faulted(h);
        return AM_ERR_INVALID;
    } else {
        crc = am_app_commit(h->app, patch->pending_token);
    }

    if (crc != AM_OK) {
        if (h->app->turn_state == AM_TURN_PATCH) {
            (void)am_app_abort(h->app, patch->pending_token, AM_ABORT_HOST_RESET);
            return run_recovery(h, recovery_depth);
        }
        enter_faulted(h);
        return crc;
    }

    int irc = phase2_intake_effects(h, is_recovery);
    if (irc != AM_OK) {
        /* Unproven post-commit intake -> terminal FAULTED (NEVER call am_app_abort post-commit!). */
        enter_faulted(h);
        return irc;
    }

    /* Phase 3: Hold input quarantine gate BEFORE swap through present_frame! */
    h->input_quarantined = true;
    h->has_committed_frame = true;
    am_memcpy(&h->committed, &h->shadow, sizeof(AmDesktopTree));

    int prc = AM_OK;
    h->present_calls++;
    if (h->fault_inject == AM_DESKTOP_INJECT_PRESENT_FAIL_ONCE) {
        h->fault_inject = AM_DESKTOP_INJECT_NONE;
        prc = AM_ERR_DISPATCH_FAILED;
    } else if (h->fault_inject == AM_DESKTOP_INJECT_PRESENT_FAIL_ALWAYS) {
        prc = AM_ERR_DISPATCH_FAILED;
    } else if (h->cb.present_frame != NULL) {
        prc = h->cb.present_frame(h->cb_ctx, h, &h->committed);
    }

    if (prc != AM_OK) {
        /* Keep input quarantined; do NOT call am_app_abort; preserve already-ACKed FIFO! */
        return run_recovery(h, recovery_depth);
    }

    h->input_quarantined = false;

    /* Phase 4: Drain & dispatch staged FIFO at most once ONLY after clean publication! */
    phase4_dispatch_effects(h);
    return AM_OK;
}

int am_desktop_answer_ammq(AmDesktopHost *h, uint64_t pending_token,
                           const uint8_t *ammq_bytes, uint32_t ammq_len,
                           size_t *out_ammr_len) {
    if (h == NULL || ammq_bytes == NULL || ammq_len < AM_AMMQ_HDR_SIZE)
        return AM_ERR_INVALID;
    const uint8_t *q = ammq_bytes;
    uint16_t qver   = am_rd_u16(q + 4U);
    uint16_t qround = am_rd_u16(q + 6U);
    uint64_t qtok   = am_rd_u64(q + 8U);
    uint32_t qgen   = am_rd_u32(q + 16U);
    uint32_t qcount = am_rd_u32(q + 20U);
    if (am_rd_u32(q) != AM_MAGIC_AMMQ || qver != AM_PROTO_VERSION ||
        qtok != pending_token || qgen != h->measure_env_gen ||
        qcount > AM_MAX_MEASURE_BATCH) {
        return AM_ERR_INVALID;
    }
    size_t rlen = AM_AMMR_HDR_SIZE + (size_t)qcount * 12U;
    am_ammr_write_header(h->ammr_buf, sizeof(h->ammr_buf),
                         qround, pending_token, h->measure_env_gen, qcount);
    size_t qp = AM_AMMQ_HDR_SIZE;
    for (uint32_t i = 0U; i < qcount; ++i) {
        if (ammq_len - qp < 20U) return AM_ERR_INVALID;
        /* Canonical AMMQ record (am_layout.c): req_id:u32, font_id:u16, font_weight:u16,
         * font_size_q4:i32, max_w_q4:i32, max_lines:u16, text_len:u16. */
        uint32_t req_id  = am_rd_u32(q + qp);
        uint16_t font_id = am_rd_u16(q + qp + 4U);
        uint16_t weight  = am_rd_u16(q + qp + 6U);
        int32_t  fs_i32  = am_rd_i32(q + qp + 8U);
        int32_t  max_w   = am_rd_i32(q + qp + 12U);
        uint16_t max_l   = am_rd_u16(q + qp + 16U);
        uint16_t slen    = am_rd_u16(q + qp + 18U);
        if (fs_i32 < 0 || fs_i32 > 65535 || max_w < 0 || max_w > AM_Q4_COORD_MAX ||
            ammq_len - qp - 20U < slen) {
            return AM_ERR_INVALID;
        }
        uint16_t fs_q4 = (uint16_t)fs_i32;
        int64_t cw = (fs_q4 > 0U) ? (int64_t)(fs_q4 / 2U) : 112;
        int64_t raw_w = (int64_t)slen * cw;
        if (raw_w > AM_Q4_COORD_MAX) raw_w = AM_Q4_COORD_MAX;
        int64_t raw_h = (fs_q4 > 0U) ? ((int64_t)fs_q4 + (int64_t)(fs_q4 / 4U)) : 280;
        if (raw_h > AM_Q4_COORD_MAX) raw_h = AM_Q4_COORD_MAX;
        int32_t out_w = (int32_t)raw_w;
        int32_t out_h = (int32_t)raw_h;
        if (h->cb.measure_text != NULL) {
            int mrc = h->cb.measure_text(h->cb_ctx, fs_q4, weight, max_w, (int32_t)max_l, font_id,
                                         q + qp + 20U, slen, &out_w, &out_h);
            if (mrc != AM_OK) return mrc;
        }
        if (out_w < 0) out_w = 0;
        if (out_h < 0) out_h = 0;
        if (max_w > 0 && out_w > max_w) out_w = max_w;
        if (out_w > AM_Q4_COORD_MAX) out_w = AM_Q4_COORD_MAX;
        if (out_h > AM_Q4_COORD_MAX) out_h = AM_Q4_COORD_MAX;
        uint8_t *dst = h->ammr_buf + AM_AMMR_HDR_SIZE + (size_t)i * 12U;
        am_wr_u32(dst, req_id);
        am_wr_i32(dst + 4U, out_w);
        am_wr_i32(dst + 8U, out_h);
        qp += 20U + (size_t)slen;
    }
    if (qp != ammq_len) return AM_ERR_INVALID;
    if (out_ammr_len != NULL) *out_ammr_len = rlen;
    return AM_OK;
}

static int run_measure_and_commit(AmDesktopHost *h, int rc,
                                  AmPatchEnvelope *patch, AmMeasureEnvelope *meas) {
    uint32_t rounds = 0U;
    while (rc == AM_STATUS_MEASURE_PENDING) {
        if (++rounds > 16U || meas->ammq_bytes == NULL || meas->ammq_len < AM_AMMQ_HDR_SIZE) {
            (void)am_app_abort(h->app, meas->pending_token, AM_ABORT_VALIDATION);
            return AM_ERR_MEASURE_LIMIT;
        }
        size_t rlen = 0U;
        int arc = am_desktop_answer_ammq(h, meas->pending_token, meas->ammq_bytes, meas->ammq_len, &rlen);
        if (arc != AM_OK) {
            (void)am_app_abort(h->app, meas->pending_token, AM_ABORT_VALIDATION);
            return arc;
        }
        uint64_t tok = meas->pending_token;
        rc = am_app_provide_measures(h->app, tok, h->ammr_buf, rlen, patch, meas);
    }
    if (rc == AM_OK) return AM_OK;
    if (rc != AM_STATUS_PATCH_PENDING) return rc;
    return run_4phase_commit(h, patch, false, 0);
}

/* ------------------------------------------------------------------------- */
/* Public Host Lifecycle & Event Ingress                                     */
/* ------------------------------------------------------------------------- */

int am_desktop_host_init(AmDesktopHost *h, uint32_t host_policy_mask,
                         void *slab, size_t slab_bytes, const AmSlabConfig *cfg,
                         const AmDesktopCallbacks *cb, void *cb_ctx) {
    if (h == NULL || slab == NULL || cfg == NULL) return AM_ERR_INVALID;
    am_memset(h, 0, sizeof(AmDesktopHost));
    h->profile = AM_PROFILE_UI_V1;
    h->host_policy_mask = host_policy_mask;
    h->measure_env_gen = 1U;
    h->health = AM_DESKTOP_OK;
    if (cb != NULL) h->cb = *cb;
    h->cb_ctx = cb_ctx;
    h->app = am_app_init_with_config_profile(AM_PROFILE_UI_V1, host_policy_mask,
                                             slab, slab_bytes, cfg);
    if (h->app == NULL) {
        enter_faulted(h);
        return AM_ERR_INVALID;
    }
    return AM_OK;
}

void am_desktop_host_destroy(AmDesktopHost *h) {
    if (h == NULL) return;
    if (h->app != NULL) {
        am_app_destroy(h->app);
        h->app = NULL;
    }
    h->has_committed_frame = false;
    enter_faulted(h);
}

int am_desktop_host_load_bytecode(AmDesktopHost *h, const uint8_t *ambc, size_t len) {
    if (h == NULL || h->app == NULL || h->health != AM_DESKTOP_OK) return AM_ERR_INVALID;
    if (h->input_quarantined || h->in_turn) return AM_ERR_BUSY;
    return am_app_load_bytecode(h->app, ambc, len);
}

static int dispatch_single_event(AmDesktopHost *h, const AmEvRec *rec, uint32_t epoch) {
    if (h == NULL || h->app == NULL || h->health != AM_DESKTOP_OK) return AM_ERR_INVALID;
    if (h->input_quarantined || h->in_turn) return AM_ERR_BUSY;
    uint8_t ev_buf[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE];
    int hlen = am_amev_write_header(ev_buf, sizeof(ev_buf), 0U, epoch,
                                    am_app_committed_frame_seq(h->app), 1U);
    if (hlen < 0) return hlen;
    int rlen = am_amev_write_record(ev_buf + (size_t)hlen, sizeof(ev_buf) - (size_t)hlen, rec);
    if (rlen < 0) return rlen;

    AmPatchEnvelope patch;
    AmMeasureEnvelope meas;
    am_memset(&patch, 0, sizeof(patch));
    am_memset(&meas, 0, sizeof(meas));

    h->in_turn = true;
    int rc = am_app_step(h->app, ev_buf, (size_t)hlen + (size_t)rlen, &patch, &meas);
    rc = run_measure_and_commit(h, rc, &patch, &meas);
    h->in_turn = false;
    return rc;
}

int am_desktop_host_send_viewport(AmDesktopHost *h, int32_t w_q4, int32_t h_q4, uint32_t scale_q4) {
    if (h == NULL || h->app == NULL || h->health != AM_DESKTOP_OK) return AM_ERR_INVALID;
    if (w_q4 <= 0 || w_q4 > AM_Q4_COORD_MAX || h_q4 <= 0 || h_q4 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
    AmEvRec rec;
    am_memset(&rec, 0, sizeof(rec));
    rec.kind = AM_EV_VIEWPORT;
    rec.arg0 = (int64_t)((scale_q4 == 0U) ? 16U : scale_q4);
    rec.arg1 = w_q4;
    rec.arg1_u = (uint32_t)w_q4;
    rec.arg2 = h_q4;
    rec.arg3 = 0;
    rec.arg3_u = 0U;
    rec.arg4 = 0;
    rec.arg4_u = 0U;
    rec.aux_seq = h->measure_env_gen;
    return dispatch_single_event(h, &rec, am_app_committed_view_epoch(h->app));
}

int am_desktop_host_send_tap(AmDesktopHost *h, uint32_t node_id, uint32_t handler_id,
                             uint32_t view_epoch, uint32_t ts_ms) {
    if (h == NULL || h->app == NULL || h->health != AM_DESKTOP_OK) return AM_ERR_INVALID;
    if (h->input_quarantined || h->in_turn) return AM_ERR_BUSY;
    const AmDesktopNode *n = am_desktop_find_node(&h->committed, node_id);
    if (n == NULL || !h->committed.has_tree || view_epoch != h->committed.view_epoch ||
        n->tap_handler == 0U || n->tap_handler != handler_id)
        return AM_ERR_INVALID;
    AmEvRec rec;
    am_memset(&rec, 0, sizeof(rec));
    rec.kind = AM_EV_TAP;
    rec.target_node_id = node_id;
    rec.handler_id = handler_id;
    rec.timestamp_ms = ts_ms;
    rec.arg3 = am_u32_to_i32(view_epoch);
    rec.arg3_u = view_epoch;
    return dispatch_single_event(h, &rec, view_epoch);
}

/* ------------------------------------------------------------------------- */
/* Deterministic Software RGBA Rasterizer for Headless Desktop Fixture       */
/* ------------------------------------------------------------------------- */

static void fill_rect_rgba(uint8_t *buf, uint32_t w_px, uint32_t h_px,
                           int64_t x0, int64_t y0, int64_t x1, int64_t y1, uint32_t rgba) {
    uint8_t a = (uint8_t)(rgba & 0xFFU);
    if (a == 0U) return;
    uint8_t r = (uint8_t)((rgba >> 24U) & 0xFFU);
    uint8_t g = (uint8_t)((rgba >> 16U) & 0xFFU);
    uint8_t b = (uint8_t)((rgba >> 8U) & 0xFFU);
    if (x0 < 0) x0 = 0;
    if (y0 < 0) y0 = 0;
    if (x1 > (int64_t)w_px) x1 = (int64_t)w_px;
    if (y1 > (int64_t)h_px) y1 = (int64_t)h_px;
    if (x0 >= x1 || y0 >= y1) return;
    for (int64_t y = y0; y < y1; ++y) {
        uint8_t *row = buf + ((size_t)y * (size_t)w_px + (size_t)x0) * 4U;
        for (int64_t x = x0; x < x1; ++x) {
            row[0] = r; row[1] = g; row[2] = b; row[3] = a;
            row += 4;
        }
    }
}

static void render_node_rgba(const AmDesktopTree *t, uint32_t id, int64_t ox_q4, int64_t oy_q4,
                             uint32_t w_px, uint32_t h_px, uint8_t *buf, uint32_t depth) {
    if (depth > AM_MAX_TREE_DEPTH) return;
    const AmDesktopNode *n = am_desktop_find_node(t, id);
    if (n == NULL) return;
    int64_t rx = ox_q4 + (int64_t)n->x_q4;
    int64_t ry = oy_q4 + (int64_t)n->y_q4;
    int64_t x0 = rx / 16, y0 = ry / 16;
    int64_t x1 = (rx + (int64_t)n->w_q4) / 16, y1 = (ry + (int64_t)n->h_q4) / 16;
    fill_rect_rgba(buf, w_px, h_px, x0, y0, x1, y1, n->bg_rgba);
    if (n->text_len > 0U) {
        int64_t tw = (int64_t)n->text_len * 6;
        if (x0 + 4 + tw > x1) tw = x1 - x0 - 4;
        if (tw > 0) fill_rect_rgba(buf, w_px, h_px, x0 + 4, y0 + 4, x0 + 4 + tw, y0 + 14, n->fg_rgba);
    }
    for (uint32_t i = 0U; i < n->child_count; ++i)
        render_node_rgba(t, n->children[i], rx, ry, w_px, h_px, buf, depth + 1U);
}

int am_desktop_render_rgba(const AmDesktopTree *tree, uint32_t w_px, uint32_t h_px,
                           uint32_t clear_rgba, uint8_t *out_rgba, size_t out_cap) {
    if (tree == NULL || out_rgba == NULL || w_px == 0U || h_px == 0U ||
        w_px > (uint32_t)INT32_MAX || h_px > (uint32_t)INT32_MAX)
        return AM_ERR_INVALID;
    if ((size_t)w_px > (SIZE_MAX / 4U) / (size_t)h_px) return AM_ERR_OOM;
    size_t need = (size_t)w_px * (size_t)h_px * 4U;
    if (out_cap < need) return AM_ERR_OOM;
    if (clear_rgba == 0U) {
        am_memset(out_rgba, 0, need);
    } else {
        uint8_t cr = (uint8_t)((clear_rgba >> 24U) & 0xFFU);
        uint8_t cg = (uint8_t)((clear_rgba >> 16U) & 0xFFU);
        uint8_t cb = (uint8_t)((clear_rgba >> 8U) & 0xFFU);
        uint8_t ca = (uint8_t)(clear_rgba & 0xFFU);
        size_t npix = (size_t)w_px * (size_t)h_px;
        for (size_t i = 0U; i < npix; ++i) {
            out_rgba[i * 4U + 0U] = cr;
            out_rgba[i * 4U + 1U] = cg;
            out_rgba[i * 4U + 2U] = cb;
            out_rgba[i * 4U + 3U] = ca;
        }
    }
    if (tree->has_tree && tree->root_id != 0U)
        render_node_rgba(tree, tree->root_id, 0, 0, w_px, h_px, out_rgba, 0U);
    return AM_OK;
}
