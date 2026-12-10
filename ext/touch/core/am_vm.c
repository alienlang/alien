/*
 * ext/touch/core/am_vm.c -- AMBC v1 load-time verifier, fixed-frame register
 * VM (36 opcodes), and the am_rt_* AOT runtime helper ABI for AlienTouch.
 *
 * Branch convention: JMP / JMP_IF_FALSE target = (pc of the instruction) + 1
 * + s16 and must lie inside the owning function span. TAIL_CALL, RET, TRAP
 * and JMP are terminators. Every frame activation (entrypoint, CALL,
 * TAIL_CALL) zeroes r[arity .. local_count - 1] to AM_NIL; TAIL_CALL stages
 * arguments through a 16-word scratch buffer before reinitializing the frame.
 */
#include "am_runtime.h"

/* ========================================================================= */
/* Metering                                                                  */
/* ========================================================================= */

int am_rt_enter_fn(AmExecCtx *ctx) {
    if (--ctx->fuel <= 0) {
        ctx->fuel = 0;
        return am_ctx_fail(ctx, AM_ERR_FUEL);
    }
    if (++ctx->depth > AM_MAX_CALL_DEPTH) {
        ctx->depth -= 1U;
        return am_ctx_fail(ctx, AM_ERR_STACK);
    }
    return AM_OK;
}

void am_rt_leave_fn(AmExecCtx *ctx) {
    if (ctx->depth > 0U) ctx->depth -= 1U;
}

int am_rt_charge_fuel(AmExecCtx *ctx, int64_t units) {
    if (units < 0) units = 0;
    if (ctx->fuel <= units) {
        ctx->fuel = 0;
        return am_ctx_fail(ctx, AM_ERR_FUEL);
    }
    ctx->fuel -= units;
    return AM_OK;
}

static AmVal rt_err(AmExecCtx *ctx, int *err, int code) {
    if (err != NULL) *err = code;
    am_ctx_fail(ctx, code);
    return AM_NIL;
}

static void rt_ok(int *err) {
    if (err != NULL) *err = 0;
}

static AmObjHdr *rt_alloc(AmExecCtx *ctx, uint8_t kind, uint64_t payload, int *err) {
    if (payload > 0xFFFFFFF0ULL) {
        rt_err(ctx, err, AM_ERR_OOM);
        return NULL;
    }
    AmObjHdr *h = am_arena_alloc_obj(ctx->arena, kind, (uint32_t)payload);
    if (h == NULL) rt_err(ctx, err, AM_ERR_OOM);
    return h;
}

static AmObjHdr *rt_alloc_uninit(AmExecCtx *ctx, uint8_t kind, uint64_t payload, int *err) {
    if (payload > 0xFFFFFFF0ULL) {
        rt_err(ctx, err, AM_ERR_OOM);
        return NULL;
    }
    AmObjHdr *h = am_arena_alloc_obj_uninit(ctx->arena, kind, (uint32_t)payload);
    if (h == NULL) rt_err(ctx, err, AM_ERR_OOM);
    return h;
}

/* ========================================================================= */
/* Strings                                                                   */
/* ========================================================================= */

AmVal am_rt_mk_str(AmExecCtx *ctx, const uint8_t *utf8, uint32_t byte_len, int *err) {
    if (am_ctx_charge_work(ctx, 1 + (int64_t)(byte_len / 16U)) != AM_OK) return rt_err(ctx, err, AM_ERR_FUEL);
    if (byte_len != 0U && utf8 == NULL) return rt_err(ctx, err, AM_ERR_INVALID);
    if (!am_utf8_valid(utf8, byte_len)) return rt_err(ctx, err, AM_ERR_UTF8);
    AmObjHdr *h = rt_alloc_uninit(ctx, AM_TAG_STR, byte_len, err);
    if (h == NULL) return AM_NIL;
    if (byte_len != 0U) am_memcpy((uint8_t *)h + 8, utf8, byte_len);
    rt_ok(err);
    return am_val_make_ptr(h, AM_TAG_STR);
}

/* Interns an immutable AOT string literal once per loaded code slot inside
 * slot->str_arena (AM_OBJ_FLAG_FROZEN), matching VM AM_OP_LOAD_CONST's
 * zero-frame-allocation and zero-work-charge constant load semantics.
 * Fails closed with AM_ERR_OOM if str_idx exceeds cfg.bc_max_strs on an AOT
 * app (no silent per-iteration fallback); falls back to am_rt_mk_str only for
 * standalone unit tests where ctx->app == NULL. */
AmVal am_rt_const_str(AmExecCtx *ctx, uint32_t str_idx,
                      const uint8_t *utf8, uint32_t byte_len, int *err) {
    AmApp *app;
    if (ctx != NULL && (app = ctx->app) != NULL) {
        AmCodeSlot *slot = NULL;
        /* O(1) fast path for standard turns set up via am_ctx_setup / ctx_use_staged
         * (frame + nursery + old + active code str_arena => nspaces == 4). */
        if (ctx->code_slot != NULL && ctx->nspaces == 4U &&
            ctx->spaces[3] == &((AmCodeSlot *)ctx->code_slot)->str_arena) {
            slot = (AmCodeSlot *)ctx->code_slot;
        } else {
            const AmArena *sa0 = &app->code[0].str_arena;
            const AmArena *sa1 = &app->code[1].str_arena;
            uint32_t matches = 0U;
            for (uint32_t i = 0; i < ctx->nspaces; ++i) {
                const AmArena *sa = ctx->spaces[i];
                if (sa == sa0) {
                    slot = &app->code[0];
                    matches += 1U;
                } else if (sa == sa1) {
                    slot = &app->code[1];
                    matches += 1U;
                }
            }
            if (matches > 1U) return rt_err(ctx, err, AM_ERR_INVALID);
        }
        if (slot != NULL && slot->loaded && slot->is_aot) {
            if (str_idx >= app->cfg.bc_max_strs) return rt_err(ctx, err, AM_ERR_OOM);
            AmVal cached = slot->strs[str_idx];
            if (cached != 0U) {
                if (err != NULL) *err = 0;
                return cached;
            }
            if (byte_len > AM_STR_MAX_BYTES) return rt_err(ctx, err, AM_ERR_INVALID);
            if (byte_len != 0U && utf8 == NULL) return rt_err(ctx, err, AM_ERR_INVALID);
            if (!am_utf8_valid(utf8, byte_len)) return rt_err(ctx, err, AM_ERR_UTF8);
            AmObjHdr *h = am_arena_alloc_obj(&slot->str_arena, AM_TAG_STR, byte_len);
            if (h == NULL) return rt_err(ctx, err, AM_ERR_OOM);
            if (byte_len != 0U) am_memcpy((uint8_t *)h + 8, utf8, byte_len);
            h->flags = AM_OBJ_FLAG_FROZEN;
            AmVal v = am_val_make_ptr(h, AM_TAG_STR);
            slot->strs[str_idx] = v;
            rt_ok(err);
            return v;
        }
    }
    return am_rt_mk_str(ctx, utf8, byte_len, err);
}

/* Reserves an AOT module's interned literal pool before its init runs (the generated fn_init wrapper calls it,
 * so am_app_register_aot sees the verdict) with am_vm_load_slot's verdicts, in its order, for a VM string table
 * of the same literals: more than cfg.bc_max_strs literals is AM_ERR_VERIFY, then an arena footprint
 * str_arena_bytes (the sum of 8 + align8(len) over the literals, as am_arena_alloc_obj charges each one) past
 * cfg.code_str_arena_bytes is AM_ERR_OOM, instead of an AM_ERR_OOM trap in whichever later turn first interns a
 * literal past either budget. The byte total is 64-bit because 65,536 literals of 65,535 B need 4,295,491,584 B,
 * past UINT32_MAX; it is only compared, never summed here. A context without an app accepts any pool. */
int am_rt_const_str_reserve(AmExecCtx *ctx, uint32_t str_count, uint64_t str_arena_bytes) {
    if (ctx == NULL || ctx->app == NULL) return AM_OK;
    int err = AM_OK;
    if (str_count > ctx->app->cfg.bc_max_strs) {
        (void)rt_err(ctx, &err, AM_ERR_VERIFY);
    } else if (str_arena_bytes > (uint64_t)ctx->app->cfg.code_str_arena_bytes) {
        (void)rt_err(ctx, &err, AM_ERR_OOM);
    }
    return err;
}

AmVal am_rt_str_cat(AmExecCtx *ctx, AmVal a, AmVal b, int *err) {
    const uint8_t *pa, *pb;
    uint32_t la, lb;
    if (!am_val_get_str(ctx, a, &pa, &la) || !am_val_get_str(ctx, b, &pb, &lb)) {
        return rt_err(ctx, err, AM_ERR_INVALID);
    }
    uint64_t total = (uint64_t)la + lb;
    if (am_ctx_charge_work(ctx, 1 + (int64_t)(total / 16U)) != AM_OK) return rt_err(ctx, err, AM_ERR_FUEL);
    AmObjHdr *h = rt_alloc_uninit(ctx, AM_TAG_STR, total, err);
    if (h == NULL) return AM_NIL;
    /* re-resolve after allocation (arena never moves, pointers stay valid) */
    am_memcpy((uint8_t *)h + 8, pa, la);
    am_memcpy((uint8_t *)h + 8 + la, pb, lb);
    rt_ok(err);
    return am_val_make_ptr(h, AM_TAG_STR);
}

static bool utf8_boundary(const uint8_t *s, uint32_t len, uint32_t i) {
    return i == 0U || i == len || (s[i] & 0xC0U) != 0x80U;
}

AmVal am_rt_str_slice(AmExecCtx *ctx, AmVal s, int64_t start, int64_t end, int *err) {
    const uint8_t *p;
    uint32_t l;
    if (!am_val_get_str(ctx, s, &p, &l)) return rt_err(ctx, err, AM_ERR_INVALID);
    if (start < 0 || end < start || end > (int64_t)l) return rt_err(ctx, err, AM_ERR_INVALID);
    uint32_t a = (uint32_t)start, b = (uint32_t)end;
    if (!utf8_boundary(p, l, a) || !utf8_boundary(p, l, b)) return rt_err(ctx, err, AM_ERR_UTF8);
    return am_rt_mk_str(ctx, p + a, b - a, err);
}

AmVal am_rt_str_from_int(AmExecCtx *ctx, int64_t n, int *err) {
    if (!am_i_mob_in_range(n)) return rt_err(ctx, err, AM_ERR_OVERFLOW);
    uint8_t tmp[24];
    uint32_t len = 0;
    uint64_t mag = am_abs_u64(n);
    do {
        tmp[sizeof(tmp) - 1U - len] = (uint8_t)('0' + (int)(mag % 10U));
        mag /= 10U;
        len += 1U;
    } while (mag != 0U);
    if (n < 0) {
        tmp[sizeof(tmp) - 1U - len] = '-';
        len += 1U;
    }
    /* Pure ASCII [0-9-] (len <= 20): charge identical work and skip UTF-8 validation. */
    if (am_ctx_charge_work(ctx, 1 + (int64_t)(len / 16U)) != AM_OK) return rt_err(ctx, err, AM_ERR_FUEL);
    AmObjHdr *h = rt_alloc_uninit(ctx, AM_TAG_STR, len, err);
    if (h == NULL) return AM_NIL;
    am_memcpy((uint8_t *)h + 8, tmp + sizeof(tmp) - len, len);
    rt_ok(err);
    return am_val_make_ptr(h, AM_TAG_STR);
}

int64_t am_rt_str_byte_len(AmExecCtx *ctx, AmVal s, int *err) {
    const uint8_t *p;
    uint32_t l;
    if (!am_val_get_str(ctx, s, &p, &l)) {
        rt_err(ctx, err, AM_ERR_INVALID);
        return 0;
    }
    rt_ok(err);
    return (int64_t)l;
}

int64_t am_rt_str_codepoints(AmExecCtx *ctx, AmVal s, int *err) {
    const uint8_t *p;
    uint32_t l;
    if (!am_val_get_str(ctx, s, &p, &l)) {
        rt_err(ctx, err, AM_ERR_INVALID);
        return 0;
    }
    if (am_ctx_charge_work(ctx, 1 + (int64_t)(l / 16U)) != AM_OK) {
        rt_err(ctx, err, AM_ERR_FUEL);
        return 0;
    }
    rt_ok(err);
    return (int64_t)am_utf8_codepoints(p, l);
}

bool am_rt_str_eq(AmExecCtx *ctx, AmVal a, AmVal b, int *err) {
    const uint8_t *pa, *pb;
    uint32_t la, lb;
    if (!am_val_get_str(ctx, a, &pa, &la) || !am_val_get_str(ctx, b, &pb, &lb)) {
        rt_err(ctx, err, AM_ERR_INVALID);
        return false;
    }
    if (am_ctx_charge_work(ctx, 1 + (int64_t)(la / 16U)) != AM_OK) {
        rt_err(ctx, err, AM_ERR_FUEL);
        return false;
    }
    rt_ok(err);
    return la == lb && am_memcmp(pa, pb, la) == 0;
}

/* ========================================================================= */
/* Pairs, vectors, structs                                                   */
/* ========================================================================= */

AmVal am_rt_mk_pair(AmExecCtx *ctx, AmVal car, AmVal cdr, int *err) {
    if (am_ctx_charge_work(ctx, 1) != AM_OK) return rt_err(ctx, err, AM_ERR_FUEL);
    AmObjHdr *h = rt_alloc_uninit(ctx, AM_TAG_PAIR, 16U, err);
    if (h == NULL) return AM_NIL;
    AmPairObj *p = (AmPairObj *)h;
    p->car = car;
    p->cdr = cdr;
    rt_ok(err);
    return am_val_make_ptr(h, AM_TAG_PAIR);
}

AmVal am_rt_car(AmExecCtx *ctx, AmVal p, int *err) {
    AmPairObj *o = (AmPairObj *)am_val_obj(ctx, p, AM_TAG_PAIR);
    if (o == NULL) return rt_err(ctx, err, AM_ERR_INVALID);
    rt_ok(err);
    return o->car;
}

AmVal am_rt_cdr(AmExecCtx *ctx, AmVal p, int *err) {
    AmPairObj *o = (AmPairObj *)am_val_obj(ctx, p, AM_TAG_PAIR);
    if (o == NULL) return rt_err(ctx, err, AM_ERR_INVALID);
    rt_ok(err);
    return o->cdr;
}

AmVal am_rt_mk_vec(AmExecCtx *ctx, const AmVal *elems, uint32_t count, int *err) {
    if (am_ctx_charge_work(ctx, 1 + (int64_t)count) != AM_OK) return rt_err(ctx, err, AM_ERR_FUEL);
    if (count != 0U && elems == NULL) return rt_err(ctx, err, AM_ERR_INVALID);
    AmObjHdr *h = rt_alloc_uninit(ctx, AM_TAG_VEC, 8ULL * count, err);
    if (h == NULL) return AM_NIL;
    AmVal *dst = am_vec_elems(h);
    for (uint32_t i = 0; i < count; ++i) dst[i] = elems[i];
    rt_ok(err);
    return am_val_make_ptr(h, AM_TAG_VEC);
}

AmVal am_rt_vec_get(AmExecCtx *ctx, AmVal v, int64_t idx, int *err) {
    AmVal *el;
    uint32_t n;
    if (!am_val_get_vec(ctx, v, &el, &n)) return rt_err(ctx, err, AM_ERR_INVALID);
    if (idx < 0 || idx >= (int64_t)n) return rt_err(ctx, err, AM_ERR_INVALID);
    rt_ok(err);
    return el[idx];
}

int64_t am_rt_vec_len(AmExecCtx *ctx, AmVal v, int *err) {
    AmVal *el;
    uint32_t n;
    if (!am_val_get_vec(ctx, v, &el, &n)) {
        rt_err(ctx, err, AM_ERR_INVALID);
        return 0;
    }
    rt_ok(err);
    return (int64_t)n;
}

static AmVal vec_copy_range(AmExecCtx *ctx, AmVal v, uint32_t start, uint32_t end,
                            uint32_t extra, int *err) {
    AmVal *el;
    uint32_t n;
    if (!am_val_get_vec(ctx, v, &el, &n)) return rt_err(ctx, err, AM_ERR_INVALID);
    uint32_t count = end - start;
    uint64_t total = (uint64_t)count + extra;
    if (am_ctx_charge_work(ctx, 1 + (int64_t)total) != AM_OK) return rt_err(ctx, err, AM_ERR_FUEL);
    AmObjHdr *h = rt_alloc_uninit(ctx, AM_TAG_VEC, 8ULL * total, err);
    if (h == NULL) return AM_NIL;
    AmVal *dst = am_vec_elems(h);
    for (uint32_t i = 0; i < count; ++i) dst[i] = el[start + i];
    for (uint32_t i = 0; i < extra; ++i) dst[count + i] = AM_NIL;
    rt_ok(err);
    return am_val_make_ptr(h, AM_TAG_VEC);
}

AmVal am_rt_vec_set(AmExecCtx *ctx, AmVal v, int64_t idx, AmVal val, int *err) {
    AmVal *el;
    uint32_t n;
    if (!am_val_get_vec(ctx, v, &el, &n)) return rt_err(ctx, err, AM_ERR_INVALID);
    if (idx < 0 || idx >= (int64_t)n) return rt_err(ctx, err, AM_ERR_INVALID);
    AmVal r = vec_copy_range(ctx, v, 0, n, 0, err);
    if (r == AM_NIL) return AM_NIL;
    am_vec_elems((AmObjHdr *)am_val_raw_ptr(r))[idx] = val;
    return r;
}

AmVal am_rt_vec_push(AmExecCtx *ctx, AmVal v, AmVal val, int *err) {
    AmVal *el;
    uint32_t n;
    if (!am_val_get_vec(ctx, v, &el, &n)) return rt_err(ctx, err, AM_ERR_INVALID);
    AmVal r = vec_copy_range(ctx, v, 0, n, 1, err);
    if (r == AM_NIL) return AM_NIL;
    am_vec_elems((AmObjHdr *)am_val_raw_ptr(r))[n] = val;
    return r;
}

AmVal am_rt_vec_slice(AmExecCtx *ctx, AmVal v, int64_t start, int64_t end, int *err) {
    AmVal *el;
    uint32_t n;
    if (!am_val_get_vec(ctx, v, &el, &n)) return rt_err(ctx, err, AM_ERR_INVALID);
    if (start < 0 || end < start || end > (int64_t)n) return rt_err(ctx, err, AM_ERR_INVALID);
    return vec_copy_range(ctx, v, (uint32_t)start, (uint32_t)end, 0, err);
}

AmVal am_rt_mk_struct(AmExecCtx *ctx, uint32_t type_tag, const AmVal *fields,
                      uint32_t count, int *err) {
    if (count > 65535U) return rt_err(ctx, err, AM_ERR_INVALID);
    if (count != 0U && fields == NULL) return rt_err(ctx, err, AM_ERR_INVALID);
    if (am_ctx_charge_work(ctx, 1 + (int64_t)count) != AM_OK) return rt_err(ctx, err, AM_ERR_FUEL);
    AmObjHdr *h = rt_alloc_uninit(ctx, AM_TAG_STRUCT, 8ULL + 8ULL * count, err);
    if (h == NULL) return AM_NIL;
    AmStructObj *s = (AmStructObj *)h;
    s->type_tag = type_tag;
    s->field_count = count;
    AmVal *f = am_struct_fields(s);
    for (uint32_t i = 0; i < count; ++i) f[i] = fields[i];
    rt_ok(err);
    return am_val_make_ptr(h, AM_TAG_STRUCT);
}

AmVal am_rt_struct_get(AmExecCtx *ctx, AmVal s, uint32_t idx, int *err) {
    AmStructObj *o = (AmStructObj *)am_val_obj(ctx, s, AM_TAG_STRUCT);
    if (o == NULL || idx >= o->field_count) return rt_err(ctx, err, AM_ERR_INVALID);
    rt_ok(err);
    return am_struct_fields(o)[idx];
}

uint32_t am_rt_struct_tag_of(AmExecCtx *ctx, AmVal s, int *err) {
    AmStructObj *o = (AmStructObj *)am_val_obj(ctx, s, AM_TAG_STRUCT);
    if (o == NULL) {
        rt_err(ctx, err, AM_ERR_INVALID);
        return 0;
    }
    rt_ok(err);
    return o->type_tag;
}

/* ========================================================================= */
/* VNodes                                                                    */
/* ========================================================================= */

static bool vn_is_container(uint8_t k) {
    return k == AM_VIEW_BOX || k == AM_VIEW_VSTACK || k == AM_VIEW_HSTACK ||
           k == AM_VIEW_ZSTACK || k == AM_VIEW_SCROLL_VIEW;
}

static bool vn_prop_raw_u32(uint16_t id) {
    const uint32_t mask = (1U << AM_PROP_BG_RGBA) | (1U << AM_PROP_FG_RGBA) |
                          (1U << AM_PROP_BORDER_RGBA) | (1U << AM_PROP_FIELD_ID);
    return id < 32U && ((mask >> id) & 1U) != 0U;
}

static void vn_default_style(AmLayoutStyle *s) {
    am_memset(s, 0, sizeof(*s));
    s->w_q4 = -1;
    s->h_q4 = -1;
    s->max_w_q4 = AM_Q4_COORD_MAX;
    s->max_h_q4 = AM_Q4_COORD_MAX;
    s->flex_shrink = 1;
    s->flex_basis_q4 = -1;
    s->align_items = AM_ALIGN_STRETCH;
    s->justify = AM_JUSTIFY_START;
    s->align_self = 255U;
}

#if !defined(__wasm__) && defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
#define AM_NATIVE_LE_FAST 1
_Static_assert(sizeof(AmObjHdr) == 8U &&
               offsetof(AmObjHdr, kind_tag) == 0U &&
               offsetof(AmObjHdr, arena_id) == 1U &&
               offsetof(AmObjHdr, payload_len) == 4U,
               "AmObjHdr layout must match am_hdr_word fast path");
/* Single-word AmObjHdr read (strict-aliasing & alignment safe). */
static inline uint64_t am_hdr_word(const void *p) {
    uint64_t w;
    am_memcpy(&w, p, 8U);
    return w;
}
#else
#define AM_NATIVE_LE_FAST 0
#endif

static inline int vn_parse_style(AmExecCtx *ctx, uintptr_t s0_base, size_t s0_used,
                                 uint8_t s0_aid, AmVal sv, AmLayoutStyle *s) {
    if (sv == AM_NIL) {
        vn_default_style(s);
        return AM_OK;
    }
    AmVal *el = NULL;
    uint32_t n = 0;
#if AM_NATIVE_LE_FAST
    if (am_val_tag(sv) == AM_TAG_VEC && s0_used >= 144U) {
        uintptr_t p = (uintptr_t)am_val_raw_ptr(sv);
        if (p >= s0_base && (size_t)(p - s0_base) <= s0_used - 144U) {
            size_t off = (size_t)(p - s0_base);
            uint64_t hw = am_hdr_word((const void *)p);
            uint32_t plen = (uint32_t)(hw >> 32);
            if ((uint16_t)hw == ((uint16_t)AM_TAG_VEC | ((uint16_t)s0_aid << 8)) &&
                (plen == AM_VN_STYLE_FIELDS * 8U || plen == AM_VN_STYLE_FIELDS_V2 * 8U) &&
                (size_t)plen <= (s0_used - off) - 8U) {
                el = (AmVal *)(void *)(p + 8U);
                n = plen >> 3;
            }
        }
    }
#else
    (void)s0_base; (void)s0_used; (void)s0_aid;
#endif
    if (el == NULL && (!am_val_get_vec(ctx, sv, &el, &n) ||
        (n != AM_VN_STYLE_FIELDS && n != AM_VN_STYLE_FIELDS_V2))) return AM_ERR_INVALID;
    /* AM_Q4_COORD_MAX == (1 << 29) - 1, so valid non-negative coord fixnums
     * occupy exactly bits [31:3] with tag [2:0] == 0 and upper bits [63:32] == 0.
     * -1 (auto) encodes as 0xFFFFFFFFFFFFFFF8ULL. */
    const uint64_t coord_bad = ~UINT64_C(0xFFFFFFF8);
    const uint64_t auto_val  = UINT64_C(0xFFFFFFFFFFFFFFF8);
    /* Validate all 9 non-negative coordinate fields in one branch. */
    if (((el[2] | el[3] | el[4] | el[5] | el[6] | el[7] | el[8] | el[9] | el[10]) & coord_bad) != 0U) {
        return AM_ERR_INVALID;
    }
    AmVal v0 = el[0], v1 = el[1], v13 = el[13];
    if (v0 == auto_val) s->w_q4 = -1;
    else if ((v0 & coord_bad) == 0U) s->w_q4 = (int32_t)(v0 >> 3);
    else return AM_ERR_INVALID;
    if (v1 == auto_val) s->h_q4 = -1;
    else if ((v1 & coord_bad) == 0U) s->h_q4 = (int32_t)(v1 >> 3);
    else return AM_ERR_INVALID;
    s->min_w_q4     = (int32_t)(el[2]  >> 3);
    s->max_w_q4     = (int32_t)(el[3]  >> 3);
    s->min_h_q4     = (int32_t)(el[4]  >> 3);
    s->max_h_q4     = (int32_t)(el[5]  >> 3);
    s->pad_top_q4   = (int32_t)(el[6]  >> 3);
    s->pad_right_q4 = (int32_t)(el[7]  >> 3);
    s->pad_bot_q4   = (int32_t)(el[8]  >> 3);
    s->pad_left_q4  = (int32_t)(el[9]  >> 3);
    s->gap_q4       = (int32_t)(el[10] >> 3);
    AmVal v11 = el[11], v12 = el[12];
    if (((v11 | v12) & AM_TAG_MASK) != 0U ||
        v11 > ((uint64_t)AM_FLEX_WEIGHT_MAX << 3) ||
        v12 > ((uint64_t)AM_FLEX_WEIGHT_MAX << 3)) return AM_ERR_INVALID;
    s->flex_grow = (int32_t)(v11 >> 3);
    s->flex_shrink = (int32_t)(v12 >> 3);
    if (v13 == auto_val) s->flex_basis_q4 = -1;
    else if ((v13 & coord_bad) == 0U) s->flex_basis_q4 = (int32_t)(v13 >> 3);
    else return AM_ERR_INVALID;
    AmVal v14 = el[14], v15 = el[15], v16 = el[16];
    if (((v14 | v15 | v16) & AM_TAG_MASK) != 0U ||
        v14 > ((uint64_t)AM_ALIGN_STRETCH << 3) ||
        v15 > ((uint64_t)AM_JUSTIFY_EVENLY << 3) ||
        (v16 != (UINT64_C(255) << 3) && v16 > ((uint64_t)AM_ALIGN_STRETCH << 3))) {
        return AM_ERR_INVALID;
    }
    s->align_items = (uint8_t)(v14 >> 3);
    s->justify = (uint8_t)(v15 >> 3);
    s->align_self = (uint8_t)(v16 >> 3);
    if (n == AM_VN_STYLE_FIELDS_V2) {
        AmVal v17 = el[17];
        if ((v17 & AM_TAG_MASK) != 0U || v17 > (UINT64_C(63) << 3)) return AM_ERR_INVALID;
        uint32_t f = (uint32_t)(v17 >> 3);
        if ((f & 0x03U) > 2U || ((f >> 2U) & 0x07U) > 5U) return AM_ERR_INVALID;
        s->layout_flags = (uint8_t)f;
    } else {
        s->layout_flags = 0U;
    }
    if (s->max_w_q4 < s->min_w_q4) s->max_w_q4 = s->min_w_q4;
    if (s->max_h_q4 < s->min_h_q4) s->max_h_q4 = s->min_h_q4;
    return AM_OK;
}

static uint32_t ctx_profile(const AmExecCtx *ctx) {
    return (ctx != NULL && ctx->app != NULL)
        ? (uint32_t)ctx->app->profile
        : (uint32_t)AM_PROFILE_LEGACY_V1;
}

typedef struct {
    uint32_t np;
    uint32_t nb;
    uint32_t field_id;
    uint32_t list_id;
    uint32_t total;
    int32_t  item_h;
    uint16_t bov;
    uint16_t mov;
    int64_t  jtarget;
    uint32_t jseq;
    uint8_t  vflags;
} VnParsedMeta;

_Static_assert(offsetof(AmCodeSlot, loaded) == 0U && offsetof(AmCodeSlot, is_aot) == 1U &&
               sizeof(bool) == 1U, "AmCodeSlot header layout must match aot_arm64_stubs ldrh");

/* Scalar-hoisted spaces[0] (nursery) provenance fast path for hot VNode loops.
 * Passing scalars by value keeps (base, used, aid) in registers across prop/bind/
 * child loops despite stores into props[]/binds[] inside the new VNode; any miss
 * falls back to am_val_obj() with identical provenance semantics. */
static inline bool vn_get_vec_fast(const AmExecCtx *ctx, uintptr_t s0_base,
                                   size_t s0_used, uint16_t vec_hdr16, AmVal v,
                                   AmVal **out_elems, uint32_t *out_len) {
#if AM_NATIVE_LE_FAST
    if (am_val_tag(v) != AM_TAG_VEC) return false;
    uintptr_t p = (uintptr_t)am_val_raw_ptr(v);
    if (s0_used >= 8U && p >= s0_base && (size_t)(p - s0_base) <= (s0_used - 8U)) {
        uint64_t hw = am_hdr_word((const void *)p);
        uint32_t plen = (uint32_t)(hw >> 32);
        if ((uint16_t)hw == vec_hdr16 && (plen & 7U) == 0U &&
            (size_t)plen <= (s0_used - (size_t)(p - s0_base)) - 8U) {
            *out_elems = (AmVal *)(void *)((uint8_t *)p + 8U);
            *out_len = plen >> 3;
            return true;
        }
    }
#else
    (void)s0_base; (void)s0_used; (void)vec_hdr16;
#endif
    return am_val_get_vec(ctx, v, out_elems, out_len);
}

static inline bool vn_get_str_fast(const AmExecCtx *ctx, uintptr_t s0_base,
                                   size_t s0_used, uint16_t str_hdr16,
                                   uintptr_t s3_base, size_t s3_used, uint16_t s3_str_hdr16,
                                   AmVal v, const uint8_t **out_ptr, uint32_t *out_len) {
#if AM_NATIVE_LE_FAST
    if (am_val_tag(v) != AM_TAG_STR) return false;
    uintptr_t p = (uintptr_t)am_val_raw_ptr(v);
    /* Fast check for spaces[3] (interned code-arena constant strings, >90% of VNode string props). */
    if (s3_used >= 8U && p >= s3_base && (size_t)(p - s3_base) <= (s3_used - 8U)) {
        uint64_t hw = am_hdr_word((const void *)p);
        uint32_t plen = (uint32_t)(hw >> 32);
        if ((uint16_t)hw == s3_str_hdr16 &&
            (size_t)plen <= (s3_used - (size_t)(p - s3_base)) - 8U) {
            *out_ptr = (const uint8_t *)p + 8U;
            *out_len = plen;
            return true;
        }
    }
    /* Fast check for spaces[0] (current frame nursery dynamic strings). */
    if (s0_used >= 8U && p >= s0_base && (size_t)(p - s0_base) <= (s0_used - 8U)) {
        uint64_t hw = am_hdr_word((const void *)p);
        uint32_t plen = (uint32_t)(hw >> 32);
        if ((uint16_t)hw == str_hdr16 &&
            (size_t)plen <= (s0_used - (size_t)(p - s0_base)) - 8U) {
            *out_ptr = (const uint8_t *)p + 8U;
            *out_len = plen;
            return true;
        }
    }
#else
    (void)s0_base; (void)s0_used; (void)str_hdr16;
    (void)s3_base; (void)s3_used; (void)s3_str_hdr16;
#endif
    return am_val_get_str(ctx, v, out_ptr, out_len);
}

static inline AmPairObj *vn_get_pair_fast(const AmExecCtx *ctx, uintptr_t s0_base,
                                          size_t s0_used, uint64_t pair_hdr_expect, AmVal v) {
#if AM_NATIVE_LE_FAST
    if (am_val_tag(v) != AM_TAG_PAIR) return NULL;
    uintptr_t p = (uintptr_t)am_val_raw_ptr(v);
    if (s0_used >= 24U && p >= s0_base && (size_t)(p - s0_base) <= (s0_used - 24U)) {
        if ((am_hdr_word((const void *)p) & UINT64_C(0xFFFFFFFF0000FFFF)) == pair_hdr_expect) {
            return (AmPairObj *)(void *)p;
        }
    }
#else
    (void)s0_base; (void)s0_used; (void)pair_hdr_expect;
#endif
    return (AmPairObj *)am_val_obj(ctx, v, AM_TAG_PAIR);
}

static inline AmObjHdr *vn_get_vnode_fast(const AmExecCtx *ctx, uintptr_t s0_base,
                                          size_t s0_used, uint16_t vn_hdr16, AmVal v) {
#if AM_NATIVE_LE_FAST
    if (am_val_tag(v) != AM_TAG_VNODE) return NULL;
    uintptr_t p = (uintptr_t)am_val_raw_ptr(v);
    if (s0_used >= sizeof(AmVNodeObj) && p >= s0_base &&
        (size_t)(p - s0_base) <= (s0_used - sizeof(AmVNodeObj))) {
        uint64_t hw = am_hdr_word((const void *)p);
        uint32_t plen = (uint32_t)(hw >> 32);
        if ((uint16_t)hw == vn_hdr16 &&
            plen >= sizeof(AmVNodeObj) - 8U &&
            (size_t)plen <= (s0_used - (size_t)(p - s0_base)) - 8U) {
            return (AmObjHdr *)(void *)p;
        }
    }
#else
    (void)s0_base; (void)s0_used; (void)vn_hdr16;
#endif
    return am_val_obj(ctx, v, AM_TAG_VNODE);
}

#if defined(__wasm__) && (defined(__clang__) || defined(__GNUC__))
__attribute__((noinline)) static int
#else
static inline int
#endif
vn_fill_body(AmExecCtx *ctx, uintptr_t s0_base, size_t s0_used, uint8_t s0_aid,
                               uint32_t profile, uint8_t k,
                               const AmVal *pv, uint32_t pn,
                               const AmVal *bv, uint32_t bn,
                               AmVal arg_style, AmVal arg_extra,
                               AmPropEntry *props, AmBindEntry *binds,
                               AmLayoutStyle *style_dst, VnParsedMeta *m) {
    uint16_t max_i32_pid = (profile == AM_PROFILE_UI_V1) ? (uint16_t)AM_PROP_SHEET_DETENT
                         : (profile == AM_PROFILE_WAVE3_V1) ? (uint16_t)AM_PROP_A11Y_TRAITS
                         : (uint16_t)AM_PROP_SCROLL_CONTENT_H;
    uint16_t max_str_pid = (profile == AM_PROFILE_UI_V1) ? (uint16_t)AM_PROP_NATIVE_CONFIG
                         : (profile == AM_PROFILE_WAVE3_V1) ? (uint16_t)AM_PROP_IMAGE_PLACEHOLDER
                         : (uint16_t)AM_PROP_TEST_ID;
    uint64_t pair_hdr_expect = (uint64_t)AM_TAG_PAIR | ((uint64_t)s0_aid << 8) | (UINT64_C(16) << 32);
    uint16_t str_hdr16 = (uint16_t)AM_TAG_STR | ((uint16_t)s0_aid << 8);
    uintptr_t s3_base = 0U;
    size_t s3_used = 0U;
    uint16_t s3_str_hdr16 = 0U;
#if AM_NATIVE_LE_FAST
    if (ctx->nspaces > 3U && ctx->spaces[3] != NULL && ctx->spaces[3]->base != NULL) {
        s3_base = (uintptr_t)ctx->spaces[3]->base;
        s3_used = ctx->spaces[3]->used;
        s3_str_hdr16 = (uint16_t)AM_TAG_STR | ((uint16_t)ctx->spaces[3]->arena_id << 8);
    }
#endif

    uint32_t np = 0;
    uint32_t field_id = 0;
    bool has_native_kind = false;
    for (uint32_t i = 0; i < pn; ++i) {
        AmPairObj *pr = vn_get_pair_fast(ctx, s0_base, s0_used, pair_hdr_expect, pv[i]);
        if (pr == NULL) return AM_ERR_INVALID;
        AmVal car = pr->car;
        if ((car & ~UINT64_C(0x7FFF8)) != 0U) return AM_ERR_INVALID;
        uint16_t pid = (uint16_t)(car >> 3);
        uint8_t is_str;
        int32_t i32_val;
        AmVal str_val;
        if (pid >= AM_PROP_BG_RGBA && pid <= max_i32_pid) {
            if (pid == AM_PROP_TEXT_REV || pid == AM_PROP_SCROLL_CONTENT_H) return AM_ERR_INVALID;
            int64_t x;
            AmVal cdr = pr->cdr;
            if ((cdr & AM_TAG_MASK) == 0U) {
                /* Tighter 32-bit/u32 bounds below strictly imply am_i_mob_in_range(x). */
                x = am_val_to_i59(cdr);
            } else if (cdr == AM_TRUE) {
                x = 1;
            } else if (cdr == AM_FALSE) {
                x = 0;
            } else {
                return AM_ERR_INVALID;
            }
            int32_t v32;
            if (vn_prop_raw_u32(pid)) {
                if (x < INT64_C(-2147483648) || x > INT64_C(4294967295)) return AM_ERR_INVALID;
                v32 = am_u32_to_i32(am_i64_to_u32_bits(x));
            } else {
                if (x < INT64_C(-2147483648) || x > INT64_C(2147483647)) return AM_ERR_INVALID;
                v32 = (int32_t)x;
            }
            if (!am_prop_i32_valid(pid, v32)) return AM_ERR_INVALID;
            if (pid == AM_PROP_FIELD_ID) {
                if (k != AM_VIEW_TEXT_FIELD || v32 == 0) return AM_ERR_INVALID;
                field_id = (uint32_t)am_i64_to_u32_bits(x);
            }
            is_str = 0;
            i32_val = v32;
            str_val = AM_NIL;
        } else if (pid >= AM_PROP_TEXT && pid <= max_str_pid) {
            const uint8_t *s;
            uint32_t l;
            if (!vn_get_str_fast(ctx, s0_base, s0_used, str_hdr16, s3_base, s3_used, s3_str_hdr16,
                                 pr->cdr, &s, &l) || l > AM_STR_MAX_BYTES) return AM_ERR_INVALID;
            if (pid == AM_PROP_NATIVE_KIND) {
                if (k != AM_VIEW_NATIVE || !am_ascii_id_valid(s, l, AM_NATIVE_KIND_MAX_BYTES)) {
                    return AM_ERR_INVALID;
                }
                has_native_kind = true;
            } else if (pid == AM_PROP_NATIVE_CONFIG) {
                if (k != AM_VIEW_NATIVE || l > AM_NATIVE_CONFIG_MAX_BYTES || am_bytes_have_nul(s, l)) {
                    return AM_ERR_INVALID;
                }
                if (!am_utf8_valid(s, l)) return AM_ERR_UTF8;
            }
            is_str = 1;
            i32_val = 0;
            str_val = pr->cdr;
        } else {
            return AM_ERR_INVALID;
        }
        if (np == 0U || props[np - 1U].prop_id < pid) {
            AmPropEntry *dst = &props[np++];
            dst->prop_id = pid;
            dst->is_str = is_str;
            dst->_pad = 0;
            dst->i32_val = i32_val;
            dst->str_val = str_val;
        } else {
            uint32_t j = np;
            while (j > 0U && props[j - 1U].prop_id > pid) {
                props[j] = props[j - 1U];
                j -= 1U;
            }
            if (j > 0U && props[j - 1U].prop_id == pid) return AM_ERR_INVALID;
            AmPropEntry *dst = &props[j];
            dst->prop_id = pid;
            dst->is_str = is_str;
            dst->_pad = 0;
            dst->i32_val = i32_val;
            dst->str_val = str_val;
            np += 1U;
        }
    }
    if (k == AM_VIEW_TEXT_FIELD && field_id == 0U) return AM_ERR_INVALID;
    if (k == AM_VIEW_NATIVE && !has_native_kind) return AM_ERR_INVALID;

    uint32_t nb = 0;
    for (uint32_t i = 0; i < bn; ++i) {
        AmPairObj *pr = vn_get_pair_fast(ctx, s0_base, s0_used, pair_hdr_expect, bv[i]);
        if (pr == NULL || ((pr->car | pr->cdr) & AM_TAG_MASK) != 0U) return AM_ERR_INVALID;
        int64_t ek = am_val_to_i59(pr->car);
        int64_t hid = am_val_to_i59(pr->cdr);
        if (ek < 0 || ek > 255 || !am_profile_event_bindable(profile, (uint32_t)k, (uint32_t)ek) ||
            hid < 0 || hid > INT64_C(0xFFFFFFFF)) {
            return AM_ERR_INVALID;
        }
        if (hid == 0) continue;
        uint8_t evk = (uint8_t)ek;
        if (nb == 0U || binds[nb - 1U].ev_kind < evk) {
            AmBindEntry *dst = &binds[nb++];
            dst->ev_kind = evk;
            dst->_pad[0] = 0; dst->_pad[1] = 0; dst->_pad[2] = 0;
            dst->handler_id = (uint32_t)hid;
        } else {
            uint32_t j = nb;
            while (j > 0U && binds[j - 1U].ev_kind > evk) {
                binds[j] = binds[j - 1U];
                j -= 1U;
            }
            if (j > 0U && binds[j - 1U].ev_kind == evk) return AM_ERR_INVALID;
            AmBindEntry *dst = &binds[j];
            dst->ev_kind = evk;
            dst->_pad[0] = 0; dst->_pad[1] = 0; dst->_pad[2] = 0;
            dst->handler_id = (uint32_t)hid;
            nb += 1U;
        }
    }

    if (vn_parse_style(ctx, s0_base, s0_used, s0_aid, arg_style, style_dst) != AM_OK) return AM_ERR_INVALID;

    uint32_t list_id = 0, total = 0;
    int32_t item_h = 0;
    uint16_t bov = 0, mov = 0;
    int64_t jtarget = 0;
    uint32_t jseq = 0;
    uint8_t vflags = 0;
    if (k == AM_VIEW_LAZY_LIST) {
        AmVal *ev;
        uint32_t en;
        if (!am_val_get_vec(ctx, arg_extra, &ev, &en) || en != 7U) return AM_ERR_INVALID;
        int64_t x[7];
        for (uint32_t i = 0; i < 7U; ++i) {
            if (!am_val_get_i64(ev[i], &x[i])) return AM_ERR_INVALID;
        }
        if (x[0] <= 0 || x[0] > INT64_C(0xFFFFFFFF)) return AM_ERR_INVALID;
        if (x[1] < 0 || x[1] > (int64_t)AM_MAX_LAZY_TOTAL) return AM_ERR_INVALID;
        if (x[2] < AM_LAZY_ITEM_H_MIN || x[2] > AM_LAZY_ITEM_H_MAX) return AM_ERR_INVALID;
        if (x[3] < 0 || x[4] < 0 || x[3] + x[4] > (int64_t)AM_LAZY_OVERSCAN_MAX) return AM_ERR_INVALID;
        if (x[5] < 0 || x[6] < 0 || x[6] > INT64_C(0xFFFFFFFF)) return AM_ERR_INVALID;
        list_id = (uint32_t)x[0];
        total = (uint32_t)x[1];
        item_h = (int32_t)x[2];
        bov = (uint16_t)x[3];
        mov = (uint16_t)x[4];
        jtarget = x[5];
        jseq = (uint32_t)x[6];
    } else if (k == AM_VIEW_SCROLL_VIEW && arg_extra != AM_NIL) {
        AmVal *ev;
        uint32_t en;
        int64_t t, sq;
        if (!am_val_get_vec(ctx, arg_extra, &ev, &en) || en != 2U) return AM_ERR_INVALID;
        if (!am_val_get_i64(ev[0], &t) || !am_val_get_i64(ev[1], &sq)) return AM_ERR_INVALID;
        if (t < 0 || sq < 0 || sq > INT64_C(0xFFFFFFFF)) return AM_ERR_INVALID;
        jtarget = t;
        jseq = (uint32_t)sq;
        vflags |= AM_VN_FLAG_HAS_JUMP;
    } else if (arg_extra != AM_NIL) {
        return AM_ERR_INVALID;
    }

    m->np = np; m->nb = nb; m->field_id = field_id;
    m->list_id = list_id; m->total = total; m->item_h = item_h;
    m->bov = bov; m->mov = mov; m->jtarget = jtarget;
    m->jseq = jseq; m->vflags = vflags;
    return AM_OK;
}

/* Zero implicit AmVNodeObj struct padding bytes so arena memory stays deterministic. */
static inline void vn_zero_padding(AmVNodeObj *vn) {
    size_t pad0_off = offsetof(AmVNodeObj, lazy_max_overscan) + sizeof(vn->lazy_max_overscan);
    if (offsetof(AmVNodeObj, scroll_target_y_q4) > pad0_off) {
        am_memset((uint8_t *)vn + pad0_off, 0, offsetof(AmVNodeObj, scroll_target_y_q4) - pad0_off);
    }
    size_t pad2_off = offsetof(AmVNodeObj, style) + sizeof(vn->style);
    if (offsetof(AmVNodeObj, props) > pad2_off) {
        am_memset((uint8_t *)vn + pad2_off, 0, offsetof(AmVNodeObj, props) - pad2_off);
    }
}

/* Cold path for a NULL or full arena, kept out-of-line so hot am_rt_mk_vnode avoids a 1.5 KiB stack
 * frame. It validates into stack scratch first (INVALID > OOM precedence) and never clears a prior
 * sticky ctx->trap: OOM is raised only once the node is known not to fit. */
#if defined(__clang__) || defined(__GNUC__)
__attribute__((noinline))
#endif
static AmVal mk_vnode_oom_slow(AmExecCtx *ctx, AmArena *fa, uintptr_t s0_base, size_t s0_used,
                               uint8_t s0_aid, uint32_t profile, uint8_t k, int64_t key,
                               const AmVal *pv, uint32_t pn, const AmVal *bv, uint32_t bn,
                               const AmVal *cv, uint32_t cn, AmVal arg_style, AmVal arg_extra,
                               size_t base, size_t props_al, int *err) {
    AmPropEntry oom_props[64];
    AmBindEntry oom_binds[16];
    AmLayoutStyle oom_style;
    VnParsedMeta m;
    int frc = vn_fill_body(ctx, s0_base, s0_used, s0_aid, profile, k, pv, pn, bv, bn, arg_style, arg_extra,
                           oom_props, oom_binds, &oom_style, &m);
    if (frc != AM_OK) return rt_err(ctx, err, frc);
    size_t exact_binds = am_align8((size_t)m.nb * sizeof(AmBindEntry));
    if (m.nb >= bn || fa == NULL) return rt_err(ctx, err, AM_ERR_OOM);
    AmObjHdr *h = rt_alloc_uninit(ctx, AM_TAG_VNODE, base + props_al + exact_binds + 8U * (size_t)cn, err);
    if (h == NULL) return AM_NIL;
    AmVNodeObj *vn = (AmVNodeObj *)h;
    vn->style = oom_style;
    AmPropEntry *props = (AmPropEntry *)(void *)((uint8_t *)h + 8U + base);
    AmBindEntry *binds = (AmBindEntry *)(void *)((uint8_t *)h + 8U + base + props_al);
    for (uint32_t i = 0; i < m.np; ++i) props[i] = oom_props[i];
    for (uint32_t i = 0; i < m.nb; ++i) binds[i] = oom_binds[i];
    vn->kind = k;
    vn->prop_count = (uint8_t)m.np;
    vn->bind_count = (uint8_t)m.nb;
    vn->flags = m.vflags;
    vn->child_count = cn;
    vn->key = key;
    vn->field_id = m.field_id;
    vn->list_id = m.list_id;
    vn->lazy_total_items = m.total;
    vn->lazy_item_h_q4 = m.item_h;
    vn->lazy_base_overscan = m.bov;
    vn->lazy_max_overscan = m.mov;
    vn->scroll_target_y_q4 = m.jtarget;
    vn->scroll_jump_seq = m.jseq;
    vn->_pad1 = 0;
    vn_zero_padding(vn);
    vn->props = props;
    vn->binds = binds;
    vn->children = (AmVal *)(void *)((uint8_t *)h + 8U + base + props_al + exact_binds);
    for (uint32_t i = 0; i < cn; ++i) vn->children[i] = cv[i];
    rt_ok(err);
    return am_val_make_ptr(h, AM_TAG_VNODE);
}

AmVal am_rt_mk_vnode(AmExecCtx *ctx, const AmVal *args, uint32_t argc, int *err) {
    if (argc < AM_VN_ARGC_MIN || argc > AM_VN_ARGC_MAX || args == NULL) return rt_err(ctx, err, AM_ERR_INVALID);
    uint32_t profile = ctx_profile(ctx);
    AmVal arg_props = (argc > AM_VN_ARG_PROPS) ? args[AM_VN_ARG_PROPS] : AM_NIL;
    AmVal arg_binds = (argc > AM_VN_ARG_BINDS) ? args[AM_VN_ARG_BINDS] : AM_NIL;
    AmVal arg_children = (argc > AM_VN_ARG_CHILDREN) ? args[AM_VN_ARG_CHILDREN] : AM_NIL;
    AmVal arg_style = (argc > AM_VN_ARG_STYLE) ? args[AM_VN_ARG_STYLE] : AM_NIL;
    AmVal arg_extra = (argc > AM_VN_ARG_EXTRA) ? args[AM_VN_ARG_EXTRA] : AM_NIL;
    int64_t kind, key;
    if (!am_val_get_i64(args[AM_VN_ARG_KIND], &kind) || kind < 0 || kind > 255 ||
        !am_profile_view_admitted(profile, (uint32_t)kind)) {
        return rt_err(ctx, err, AM_ERR_INVALID);
    }
    if (!am_val_get_i64(args[AM_VN_ARG_KEY], &key)) return rt_err(ctx, err, AM_ERR_INVALID);
    uint8_t k = (uint8_t)kind;

    uintptr_t s0_base = 0U;
    size_t s0_used = 0U;
    uint8_t s0_aid = 0U;
    if (ctx->nspaces != 0U && ctx->spaces[0] != NULL && ctx->spaces[0]->base != NULL) {
        s0_base = (uintptr_t)ctx->spaces[0]->base;
        s0_used = ctx->spaces[0]->used;
        s0_aid = ctx->spaces[0]->arena_id;
    }
    uint16_t vec_hdr16 = (uint16_t)AM_TAG_VEC | ((uint16_t)s0_aid << 8);

    AmVal *pv = NULL, *bv = NULL, *cv = NULL;
    uint32_t pn = 0, bn = 0, cn = 0;
    if (arg_props != AM_NIL && !vn_get_vec_fast(ctx, s0_base, s0_used, vec_hdr16, arg_props, &pv, &pn)) {
        return rt_err(ctx, err, AM_ERR_INVALID);
    }
    if (arg_binds != AM_NIL && !vn_get_vec_fast(ctx, s0_base, s0_used, vec_hdr16, arg_binds, &bv, &bn)) {
        return rt_err(ctx, err, AM_ERR_INVALID);
    }
    if (arg_children != AM_NIL) {
        if (!vn_get_vec_fast(ctx, s0_base, s0_used, vec_hdr16, arg_children, &cv, &cn)) return rt_err(ctx, err, AM_ERR_INVALID);
        if (cn != 0U && !vn_is_container(k)) return rt_err(ctx, err, AM_ERR_INVALID);
    }
    if (pn > 64U || bn > 16U || cn > AM_MAX_CHILDREN) return rt_err(ctx, err, AM_ERR_INVALID);
    if (am_ctx_charge_work(ctx, 1 + (int64_t)pn + (int64_t)bn + (int64_t)cn) != AM_OK) {
        return rt_err(ctx, err, AM_ERR_FUEL);
    }
    uint16_t vn_hdr16 = (uint16_t)AM_TAG_VNODE | ((uint16_t)s0_aid << 8);
    for (uint32_t i = 0; i < cn; ++i) {
        if (vn_get_vnode_fast(ctx, s0_base, s0_used, vn_hdr16, cv[i]) == NULL) {
            return rt_err(ctx, err, AM_ERR_INVALID);
        }
    }

    size_t base = am_align8(sizeof(AmVNodeObj) - 8U);
    size_t props_raw = (size_t)pn * sizeof(AmPropEntry);
    size_t props_al = am_align8(props_raw);
    size_t binds_raw = (size_t)bn * sizeof(AmBindEntry);
    size_t binds_al = am_align8(binds_raw);
    size_t payload = base + props_al + binds_al + 8U * (size_t)cn;
    /* Peek at the slot without bumping arena->used: the region stays outside [base, base + used) while the
     * inputs are validated, so no forged AmVal can pass am_arena_contains into it. A NULL or full arena takes
     * the stack-scratch path, keeping INVALID > OOM precedence; the OOM trap is raised only once that path
     * knows the node cannot fit, so a prior sticky trap is never touched. */
    AmArena *fa = ctx->arena;
    size_t saved_used = (fa != NULL) ? fa->used : 0U;
    AmObjHdr *h = (fa != NULL && 8U + payload <= fa->cap - saved_used)
                      ? (AmObjHdr *)(void *)(fa->base + saved_used) : NULL;
    if (h == NULL) {
        return mk_vnode_oom_slow(ctx, fa, s0_base, s0_used, s0_aid, profile, k, key, pv, pn, bv, bn, cv, cn,
                                 arg_style, arg_extra, base, props_al, err);
    }
    AmVNodeObj *vn = (AmVNodeObj *)h;
    AmPropEntry *props = (AmPropEntry *)(void *)((uint8_t *)h + 8U + base);
    AmBindEntry *binds = (AmBindEntry *)(void *)((uint8_t *)h + 8U + base + props_al);
    VnParsedMeta m;
    int frc = vn_fill_body(ctx, s0_base, s0_used, s0_aid, profile, k, pv, pn, bv, bn, arg_style, arg_extra,
                           props, binds, &vn->style, &m);
    if (frc != AM_OK) return rt_err(ctx, err, frc);
    size_t exact_binds = (bn != 0U) ? am_align8((size_t)m.nb * sizeof(AmBindEntry)) : 0U;
    size_t exact_payload = base + props_al + exact_binds + 8U * (size_t)cn;
    h->kind_tag = AM_TAG_VNODE;
    h->arena_id = fa->arena_id;
    h->flags = 0;
    h->payload_len = (uint32_t)exact_payload;
    fa->used = saved_used + 8U + exact_payload;
    vn->kind = k;
    vn->prop_count = (uint8_t)m.np;
    vn->bind_count = (uint8_t)m.nb;
    vn->flags = m.vflags;
    vn->child_count = cn;
    vn->key = key;
    vn->field_id = m.field_id;
    vn->list_id = m.list_id;
    vn->lazy_total_items = m.total;
    vn->lazy_item_h_q4 = m.item_h;
    vn->lazy_base_overscan = m.bov;
    vn->lazy_max_overscan = m.mov;
    vn->scroll_target_y_q4 = m.jtarget;
    vn->scroll_jump_seq = m.jseq;
    vn->_pad1 = 0;
    vn_zero_padding(vn);
    vn->props = props;
    vn->binds = binds;
    vn->children = (AmVal *)(void *)((uint8_t *)h + 8U + base + props_al + exact_binds);
    if (cn != 0U) am_memcpy(vn->children, cv, 8U * (size_t)cn);
    rt_ok(err);
    return am_val_make_ptr(h, AM_TAG_VNODE);
}

/* ========================================================================= */
/* Effects, equality, freeze                                                 */
/* ========================================================================= */

static uint32_t effect_cap(int64_t kind) {
    switch (kind) {
        case AM_EFF_TIMER:   return AM_CAP_TIMER;
        case AM_EFF_LOG:     return AM_CAP_LOG;
        case AM_EFF_HAPTIC:  return AM_CAP_HAPTIC;
        case AM_EFF_HTTP:    return AM_CAP_NET;
        case AM_EFF_STORAGE: return AM_CAP_STORAGE;
        case AM_EFF_NATIVE:  return AM_CAP_NATIVE;
        default:             return 0;
    }
}

AmVal am_rt_mk_effect(AmExecCtx *ctx, int64_t kind, AmVal payload_str, int *err) {
    uint32_t profile = ctx_profile(ctx);
    if (kind < 0 || kind > 255 || !am_profile_effect_admitted(profile, (uint32_t)kind)) {
        return rt_err(ctx, err, AM_ERR_INVALID);
    }
    uint32_t cap = effect_cap(kind);
    if (cap == 0U) return rt_err(ctx, err, AM_ERR_INVALID);
    if ((ctx->cap_mask & cap) == 0U) return rt_err(ctx, err, AM_ERR_CAP_DENIED);
    const uint8_t *s;
    uint32_t l;
    if (!am_val_get_str(ctx, payload_str, &s, &l) || l > AM_STR_MAX_BYTES) return rt_err(ctx, err, AM_ERR_INVALID);
    if (kind == AM_EFF_NATIVE) {
        int frc = am_eff_native_validate_payload(s, l);
        if (frc != AM_OK) return rt_err(ctx, err, frc);
    }
    AmVal f[1] = { payload_str };
    return am_rt_mk_struct(ctx, am_struct_tag(AM_EFFECT_TYPE_ID, (uint16_t)kind), f, 1, err);
}

static int val_eq_rec(AmExecCtx *ctx, AmVal a, AmVal b, uint32_t depth, bool *out) {
    for (;;) {
        if (am_ctx_charge_work(ctx, 1) != AM_OK) return AM_ERR_FUEL;
        if (a == b) {
            *out = true;
            return AM_OK;
        }
        AmValTag ta = am_val_tag(a);
        if (ta != am_val_tag(b) || ta == AM_TAG_FIXNUM || ta == AM_TAG_IMM || ta == AM_TAG_VNODE) {
            *out = false;
            return AM_OK;
        }
        if (depth > AM_MAX_CALL_DEPTH) return AM_ERR_STACK;
        switch (ta) {
            case AM_TAG_STR: {
                int e = 0;
                *out = am_rt_str_eq(ctx, a, b, &e);
                return e;
            }
            case AM_TAG_PAIR: {
                AmPairObj *pa = (AmPairObj *)am_val_obj(ctx, a, AM_TAG_PAIR);
                AmPairObj *pb = (AmPairObj *)am_val_obj(ctx, b, AM_TAG_PAIR);
                if (pa == NULL || pb == NULL) return AM_ERR_INVALID;
                int rc = val_eq_rec(ctx, pa->car, pb->car, depth + 1U, out);
                if (rc != AM_OK || !*out) return rc;
                a = pa->cdr;
                b = pb->cdr;
                continue;
            }
            case AM_TAG_VEC:
            case AM_TAG_STRUCT: {
                AmVal *ea, *eb;
                uint32_t na, nb;
                if (ta == AM_TAG_VEC) {
                    if (!am_val_get_vec(ctx, a, &ea, &na) || !am_val_get_vec(ctx, b, &eb, &nb)) return AM_ERR_INVALID;
                } else {
                    AmStructObj *sa = (AmStructObj *)am_val_obj(ctx, a, AM_TAG_STRUCT);
                    AmStructObj *sb = (AmStructObj *)am_val_obj(ctx, b, AM_TAG_STRUCT);
                    if (sa == NULL || sb == NULL) return AM_ERR_INVALID;
                    if (sa->type_tag != sb->type_tag) {
                        *out = false;
                        return AM_OK;
                    }
                    ea = am_struct_fields(sa);
                    eb = am_struct_fields(sb);
                    na = sa->field_count;
                    nb = sb->field_count;
                }
                if (na != nb) {
                    *out = false;
                    return AM_OK;
                }
                if (na == 0U) {
                    *out = true;
                    return AM_OK;
                }
                for (uint32_t i = 0; i + 1U < na; ++i) {
                    int rc = val_eq_rec(ctx, ea[i], eb[i], depth + 1U, out);
                    if (rc != AM_OK || !*out) return rc;
                }
                a = ea[na - 1U];
                b = eb[na - 1U];
                depth += 1U;
                continue;
            }
            default:
                *out = false;
                return AM_OK;
        }
    }
}

bool am_rt_val_eq(AmExecCtx *ctx, AmVal a, AmVal b, int *err) {
    /* O(1) immediate fast path: preserve exact 1-unit work charge matching val_eq_rec. */
    if (!am_val_is_ptr(a) && !am_val_is_ptr(b)) {
        if (am_ctx_charge_work(ctx, 1) != AM_OK) {
            rt_err(ctx, err, AM_ERR_FUEL);
            return false;
        }
        rt_ok(err);
        return a == b;
    }
    bool r = false;
    int rc = val_eq_rec(ctx, a, b, 0, &r);
    if (rc != AM_OK) {
        rt_err(ctx, err, rc);
        return false;
    }
    rt_ok(err);
    return r;
}

AmVal am_rt_freeze(AmExecCtx *ctx, AmVal v, int *err) {
    rt_ok(err);
    if (!am_val_is_ptr(v) || am_val_tag(v) == AM_TAG_VNODE) return v;
    void *p = am_val_raw_ptr(v);
    const AmArena *s = am_ctx_space_of(ctx, p);
    if (s == NULL || !am_ptr_valid(s, p, (uint8_t)am_val_tag(v))) return rt_err(ctx, err, AM_ERR_INVALID);
    AmObjHdr *h = (AmObjHdr *)p;
    if (s == ctx->arena) {
        h->flags = (uint16_t)(h->flags | AM_OBJ_FLAG_FROZEN);
        return v;
    }
    if (s->arena_id == AM_ARENA_STATE_0 || s->arena_id == AM_ARENA_STATE_1) {
        /* committed nursery is read-only: shallow-copy into the frame arena */
        if (am_ctx_charge_work(ctx, 1 + (int64_t)(h->payload_len / 8U)) != AM_OK) return rt_err(ctx, err, AM_ERR_FUEL);
        AmObjHdr *c = rt_alloc(ctx, h->kind_tag, h->payload_len, err);
        if (c == NULL) return AM_NIL;
        am_memcpy((uint8_t *)c + 8, (const uint8_t *)h + 8, h->payload_len);
        c->flags = (uint16_t)(c->flags | AM_OBJ_FLAG_FROZEN);
        return am_val_make_ptr(c, am_val_tag(v));
    }
    return v;
}

/* ========================================================================= */
/* AMBC v1 verifier & interpreter (omitted under ALIEN_TOUCH_AOT_ONLY)       */
/* ========================================================================= */
#if !defined(ALIEN_TOUCH_AOT_ONLY) && !defined(AM_WASM_AOT_ONLY)

typedef struct {
    uint32_t pc_start, pc_end;
    uint16_t arity, locals;
} BcFn;

static BcFn bc_fn(const uint8_t *fn_table, uint32_t i) {
    BcFn f;
    const uint8_t *p = fn_table + 12U * i;
    f.pc_start = am_rd_u32(p);
    f.pc_end = am_rd_u32(p + 4);
    f.arity = am_rd_u16(p + 8);
    f.locals = am_rd_u16(p + 10);
    return f;
}

static int bc_entry_ok(const uint8_t *fn_table, uint16_t fn_count, uint16_t idx,
                       uint16_t arity, bool optional) {
    if (optional && idx == AM_BC_ENTRY_ABSENT) return AM_OK;
    if (idx >= fn_count) return AM_ERR_VERIFY;
    return bc_fn(fn_table, idx).arity == arity ? AM_OK : AM_ERR_VERIFY;
}

static int bc_verify_code(const AmBcView *v) {
    const AmBcHeader *h = &v->hdr;
    for (uint32_t fi = 0; fi < h->fn_count; ++fi) {
        BcFn f = bc_fn(v->fn_table, fi);
        uint32_t L = f.locals;
        for (uint32_t pc = f.pc_start; pc < f.pc_end; ++pc) {
            uint32_t w = am_rd_u32(v->code + 4U * pc);
            uint8_t op = am_bc_op(w), a = am_bc_a(w), b = am_bc_b(w), c = am_bc_c(w);
            if (op >= AM_OP_COUNT) return AM_ERR_VERIFY;
            switch (op) {
                case AM_OP_NOP:
                    break;
                case AM_OP_MOV:
                case AM_OP_NOT:
                case AM_OP_VEC_LEN:
                    if (a >= L || b >= L) return AM_ERR_VERIFY;
                    break;
                case AM_OP_LOAD_CONST:
                    if (a >= L || am_bc_u16(w) >= h->const_count) return AM_ERR_VERIFY;
                    break;
                case AM_OP_LOAD_IMM:
                case AM_OP_LOAD_NIL:
                case AM_OP_LOAD_BOOL:
                case AM_OP_RET:
                    if (a >= L) return AM_ERR_VERIFY;
                    break;
                case AM_OP_ADD: case AM_OP_SUB: case AM_OP_MUL: case AM_OP_DIV:
                case AM_OP_MOD: case AM_OP_SHL: case AM_OP_SHR_A: case AM_OP_SHR_L:
                case AM_OP_BIT_AND: case AM_OP_BIT_OR: case AM_OP_BIT_XOR:
                case AM_OP_CMP_EQ: case AM_OP_CMP_LT: case AM_OP_CMP_LE:
                case AM_OP_VEC_GET:
                    if (a >= L || b >= L || c >= L) return AM_ERR_VERIFY;
                    break;
                case AM_OP_JMP:
                case AM_OP_JMP_IF_FALSE: {
                    if (op == AM_OP_JMP_IF_FALSE && a >= L) return AM_ERR_VERIFY;
                    int64_t t = (int64_t)pc + 1 + (int64_t)am_bc_s16(w);
                    if (t < (int64_t)f.pc_start || t >= (int64_t)f.pc_end) return AM_ERR_VERIFY;
                    break;
                }
                case AM_OP_CALL:
                case AM_OP_TAIL_CALL: {
                    uint32_t dst = am_bc_call_dst(w), base = am_bc_call_base(w), callee = am_bc_call_fn(w);
                    if (callee >= h->fn_count) return AM_ERR_VERIFY;
                    BcFn cf = bc_fn(v->fn_table, callee);
                    if (dst >= L || base + (uint32_t)cf.arity > L) return AM_ERR_VERIFY;
                    break;
                }
                case AM_OP_TRAP:
                    if (am_bc_s16(w) >= 0) return AM_ERR_VERIFY;
                    break;
                case AM_OP_STR_OP: {
                    uint8_t n = am_bc_str_arity(c);
                    if (c >= AM_STR_OP_COUNT || n == 0U) return AM_ERR_VERIFY;
                    if (a >= L || (uint32_t)b + n > L) return AM_ERR_VERIFY;
                    break;
                }
                case AM_OP_MAKE_VEC:
                    if (a >= L || (uint32_t)b + c > L) return AM_ERR_VERIFY;
                    break;
                case AM_OP_VEC_SET:
                    if (a >= L || b >= L || (uint32_t)c + 1U >= L) return AM_ERR_VERIFY;
                    break;
                case AM_OP_MAKE_STRUCT:
                    if (a >= L || (uint32_t)b + 1U + c > L) return AM_ERR_VERIFY;
                    break;
                case AM_OP_STRUCT_GET:
                    if (a >= L || b >= L) return AM_ERR_VERIFY;
                    break;
                case AM_OP_MAKE_VNODE:
                    if (a >= L || c < AM_VN_ARGC_MIN || c > AM_VN_ARGC_MAX || (uint32_t)b + c > L) return AM_ERR_VERIFY;
                    break;
                case AM_OP_PRIM: {
                    uint8_t n = am_bc_prim_arity(c);
                    if (c >= AM_PRIM_COUNT || n == 0U) return AM_ERR_VERIFY;
                    if (a >= L || (uint32_t)b + n > L) return AM_ERR_VERIFY;
                    break;
                }
                default:
                    return AM_ERR_VERIFY;
            }
        }
        uint8_t last = am_bc_op(am_rd_u32(v->code + 4U * (f.pc_end - 1U)));
        if (last != AM_OP_RET && last != AM_OP_TRAP && last != AM_OP_JMP && last != AM_OP_TAIL_CALL) {
            return AM_ERR_VERIFY;
        }
    }
    return AM_OK;
}

int am_bc_verify_sized_profile(uint32_t profile, const uint8_t *buf, size_t len,
                               uint32_t host_policy_mask, uint8_t *scratch,
                               size_t scratch_bytes, AmBcView *out) {
    if (!am_profile_valid(profile)) return AM_ERR_INVALID;
    if (buf == NULL || out == NULL || scratch == NULL) return AM_ERR_VERIFY;
    if (len < (size_t)AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES || len > AM_BC_MAX_BYTES) return AM_ERR_VERIFY;
    AmBcHeader *h = &out->hdr;
    h->magic = am_rd_u32(buf);
    h->version = am_rd_u16(buf + 4);
    h->flags = am_rd_u16(buf + 6);
    h->total_bytes = am_rd_u32(buf + 8);
    h->cap_mask = am_rd_u32(buf + 12);
    h->schema_hash = am_rd_u64(buf + 16);
    h->const_count = am_rd_u32(buf + 24);
    h->str_count = am_rd_u32(buf + 28);
    h->fn_count = am_rd_u16(buf + 32);
    h->entry_init = am_rd_u16(buf + 34);
    h->entry_update = am_rd_u16(buf + 36);
    h->entry_view = am_rd_u16(buf + 38);
    h->entry_migrate = am_rd_u16(buf + 40);
    h->entry_render_row = am_rd_u16(buf + 42);
    h->code_words = am_rd_u32(buf + 44);
    if (h->magic != AM_MAGIC_AMBC || h->version != AM_PROTO_VERSION || h->flags != 0U) return AM_ERR_VERIFY;
    if ((size_t)h->total_bytes != len) return AM_ERR_VERIFY;
    uint8_t digest[32];
    am_sha256(buf, len - AM_BC_SHA256_BYTES, digest);
    if (!am_ct_memeq(digest, buf + len - AM_BC_SHA256_BYTES, AM_BC_SHA256_BYTES)) return AM_ERR_VERIFY;
    if ((h->cap_mask & ~am_profile_cap_mask(profile)) != 0U) return AM_ERR_VERIFY;
    if ((h->cap_mask & ~host_policy_mask) != 0U) return AM_ERR_CAP_DENIED;
    if (h->const_count > AM_BC_MAX_CONSTS || h->str_count > AM_BC_MAX_STRS) return AM_ERR_VERIFY;
    if (h->fn_count < 1U || h->fn_count > AM_BC_MAX_FNS) return AM_ERR_VERIFY;
    if (h->code_words < 1U || h->code_words > AM_BC_MAX_CODE_WORDS) return AM_ERR_VERIFY;

    uint64_t end = len - AM_BC_SHA256_BYTES;
    uint64_t pos = AM_AMBC_HDR_SIZE;
    /* 1. constant pool */
    uint64_t cbytes = (uint64_t)h->const_count * AM_BC_CONST_WIRE_SIZE;
    if (end - pos < cbytes) return AM_ERR_VERIFY;
    out->consts = buf + pos;
    pos += cbytes;
    /* 2. string section */
    if (end - pos < 4U) return AM_ERR_VERIFY;
    out->str_pool_bytes = am_rd_u32(buf + pos);
    pos += 4U;
    if (out->str_pool_bytes > AM_BC_MAX_STR_POOL) return AM_ERR_VERIFY;
    uint64_t ebytes = (uint64_t)h->str_count * AM_BC_STR_ENT_WIRE_SIZE;
    if (end - pos < ebytes) return AM_ERR_VERIFY;
    out->str_entries = buf + pos;
    pos += ebytes;
    uint64_t padded = ((uint64_t)out->str_pool_bytes + 3U) & ~(uint64_t)3U;
    if (end - pos < padded) return AM_ERR_VERIFY;
    out->str_bytes = buf + pos;
    for (uint64_t i = out->str_pool_bytes; i < padded; ++i) {
        if (out->str_bytes[i] != 0U) return AM_ERR_VERIFY;
    }
    pos += padded;
    /* 3. function table */
    uint64_t fbytes = (uint64_t)h->fn_count * AM_BC_FN_ENT_WIRE_SIZE;
    if (end - pos < fbytes) return AM_ERR_VERIFY;
    out->fn_table = buf + pos;
    pos += fbytes;
    /* 4. code */
    uint64_t code_bytes = (uint64_t)h->code_words * 4U;
    if (end - pos < code_bytes) return AM_ERR_VERIFY;
    out->code = buf + pos;
    pos += code_bytes;
    /* 5. schema descriptor */
    if (end - pos < 4U) return AM_ERR_VERIFY;
    out->desc_len = am_rd_u32(buf + pos);
    pos += 4U;
    if (end - pos != out->desc_len) return AM_ERR_VERIFY;
    out->desc = buf + pos;
    if (am_schema_check(out->desc, out->desc_len) != AM_OK) return AM_ERR_VERIFY;
    if (am_schema_hash(out->desc, out->desc_len) != h->schema_hash) return AM_ERR_VERIFY;

    /* constants */
    for (uint32_t i = 0; i < h->const_count; ++i) {
        const uint8_t *c = out->consts + 12U * i;
        if (c[1] != 0U || c[2] != 0U || c[3] != 0U) return AM_ERR_VERIFY;
        int64_t pl = am_rd_i64(c + 4);
        switch (c[0]) {
            case AM_CONST_I59:
                if (!am_i_mob_in_range(pl)) return AM_ERR_VERIFY;
                break;
            case AM_CONST_STR:
                if (pl < 0 || pl >= (int64_t)h->str_count) return AM_ERR_VERIFY;
                break;
            case AM_CONST_IMM:
                if (pl < AM_BC_IMM_NIL || pl > AM_BC_IMM_TRUE) return AM_ERR_VERIFY;
                break;
            default:
                return AM_ERR_VERIFY;
        }
    }
    /* string entries: in-bounds, non-overlapping (byte bitmap), valid UTF-8 */
    uint32_t bitmap_bytes = (out->str_pool_bytes + 7U) / 8U;
    if ((size_t)bitmap_bytes > scratch_bytes) return AM_ERR_VERIFY;
    am_memset(scratch, 0, bitmap_bytes);
    for (uint32_t i = 0; i < h->str_count; ++i) {
        uint32_t off = am_rd_u32(out->str_entries + 8U * i);
        uint32_t bl = am_rd_u32(out->str_entries + 8U * i + 4U);
        if (off > out->str_pool_bytes || bl > out->str_pool_bytes - off) return AM_ERR_VERIFY;
        for (uint32_t b = off; b < off + bl; ++b) {
            uint8_t mask = (uint8_t)(1U << (b & 7U));
            if ((scratch[b >> 3] & mask) != 0U) return AM_ERR_VERIFY;
            scratch[b >> 3] = (uint8_t)(scratch[b >> 3] | mask);
        }
        if (!am_utf8_valid(out->str_bytes + off, bl)) return AM_ERR_VERIFY;
    }
    /* functions partition [0, code_words) */
    uint32_t expect = 0;
    for (uint32_t i = 0; i < h->fn_count; ++i) {
        BcFn f = bc_fn(out->fn_table, i);
        if (f.pc_start != expect || f.pc_start >= f.pc_end || f.pc_end > h->code_words) return AM_ERR_VERIFY;
        if (f.arity > AM_BC_MAX_ARITY || f.arity > f.locals || f.locals > AM_BC_MAX_LOCALS) return AM_ERR_VERIFY;
        expect = f.pc_end;
    }
    if (expect != h->code_words) return AM_ERR_VERIFY;
    /* entrypoints */
    if (bc_entry_ok(out->fn_table, h->fn_count, h->entry_init, 0, false) != AM_OK ||
        bc_entry_ok(out->fn_table, h->fn_count, h->entry_update, 2, false) != AM_OK ||
        bc_entry_ok(out->fn_table, h->fn_count, h->entry_view, 1, false) != AM_OK ||
        bc_entry_ok(out->fn_table, h->fn_count, h->entry_migrate, 2, true) != AM_OK ||
        bc_entry_ok(out->fn_table, h->fn_count, h->entry_render_row, 3, true) != AM_OK) {
        return AM_ERR_VERIFY;
    }
    return bc_verify_code(out);
}

int am_bc_verify_sized(const uint8_t *buf, size_t len, uint32_t host_policy_mask,
                       uint8_t *scratch, size_t scratch_bytes, AmBcView *out) {
    return am_bc_verify_sized_profile(AM_PROFILE_LEGACY_V1, buf, len, host_policy_mask,
                                      scratch, scratch_bytes, out);
}

int am_bc_verify(const uint8_t *buf, size_t len, uint32_t host_policy_mask,
                 uint8_t *scratch, AmBcView *out) {
    return am_bc_verify_sized_profile(AM_PROFILE_LEGACY_V1, buf, len, host_policy_mask,
                                      scratch, AM_BC_VERIFY_SCRATCH, out);
}

int am_bc_verify_profile(uint32_t profile, const uint8_t *buf, size_t len,
                         uint32_t host_policy_mask, uint8_t *scratch, AmBcView *out) {
    return am_bc_verify_sized_profile(profile, buf, len, host_policy_mask,
                                      scratch, AM_BC_VERIFY_SCRATCH, out);
}

int am_vm_load_slot(AmApp *app, AmCodeSlot *slot, const uint8_t *buf, size_t len) {
    /* feat-compact-slab: runtime-sized bc / consts / strs / verify_scratch
     * guard the underlying slab buffers before any memcpy or arena allocation. */
    if (slot->bc == NULL || slot->consts == NULL || slot->strs == NULL ||
        app->verify_scratch == NULL) return AM_ERR_CAP_DENIED;
    if (buf == NULL || len < AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES ||
        len > app->cfg.bc_max_bytes) return AM_ERR_VERIFY;
    /* Invalidate any prior resident code before overwriting slot->bc or str_arena. */
    slot->loaded = false;
    slot->is_aot = false;
    slot->aot = NULL;
    am_memcpy(slot->bc, buf, len);
    AmBcView v;
    int rc = am_bc_verify_sized_profile((uint32_t)app->profile, slot->bc, len,
                                        app->host_policy_mask, app->verify_scratch,
                                        app->cfg.bc_verify_scratch_bytes, &v);
    if (rc != AM_OK) return rc;
    /* Only tier-admitted counts can size the slab writes below. */
    if (v.hdr.const_count > app->cfg.bc_max_consts ||
        v.hdr.str_count > app->cfg.bc_max_strs) return AM_ERR_VERIFY;
    am_arena_reset(&slot->str_arena);
    for (uint32_t i = 0; i < v.hdr.str_count; ++i) {
        uint32_t off = am_rd_u32(v.str_entries + 8U * i);
        uint32_t bl = am_rd_u32(v.str_entries + 8U * i + 4U);
        AmObjHdr *h = am_arena_alloc_obj(&slot->str_arena, AM_TAG_STR, bl);
        if (h == NULL) return AM_ERR_OOM;
        if (bl != 0U) am_memcpy((uint8_t *)h + 8, v.str_bytes + off, bl);
        h->flags = AM_OBJ_FLAG_FROZEN;
        slot->strs[i] = am_val_make_ptr(h, AM_TAG_STR);
    }
    for (uint32_t i = 0; i < v.hdr.const_count; ++i) {
        const uint8_t *c = v.consts + 12U * i;
        int64_t pl = am_rd_i64(c + 4);
        if (c[0] == AM_CONST_I59) slot->consts[i] = am_val_from_i59(pl);
        else if (c[0] == AM_CONST_STR) slot->consts[i] = slot->strs[pl];
        else slot->consts[i] = (pl == AM_BC_IMM_NIL) ? AM_NIL : (pl == AM_BC_IMM_FALSE ? AM_FALSE : AM_TRUE);
    }
    slot->hdr = v.hdr;
    slot->fn_table = v.fn_table;
    slot->code = v.code;
    slot->desc = v.desc;
    slot->desc_len = v.desc_len;
    slot->cap_mask = v.hdr.cap_mask;
    slot->schema_hash = v.hdr.schema_hash;
    slot->bc_len = (uint32_t)len;
    slot->is_aot = false;
    slot->aot = NULL;
    slot->loaded = true;
    return AM_OK;
}

/* ========================================================================= */
/* Interpreter                                                               */
/* ========================================================================= */

static int vm_fix2(AmVal x, AmVal y, int64_t *a, int64_t *b) {
    if (!am_val_get_i64(x, a) || !am_val_get_i64(y, b)) return AM_ERR_INVALID;
    return AM_OK;
}

static int vm_arith(uint8_t op, AmVal x, AmVal y, AmVal *out) {
    int64_t a, b, r = 0;
    if (vm_fix2(x, y, &a, &b) != AM_OK) return AM_ERR_INVALID;
    int rc = 0;
    switch (op) {
        case AM_OP_ADD: rc = am_mob_add(a, b, &r) ? 0 : AM_ERR_OVERFLOW; break;
        case AM_OP_SUB: rc = am_mob_sub(a, b, &r) ? 0 : AM_ERR_OVERFLOW; break;
        case AM_OP_MUL: rc = am_mob_mul(a, b, &r) ? 0 : AM_ERR_OVERFLOW; break;
        case AM_OP_DIV: rc = am_mob_div_trunc(a, b, &r); break;
        case AM_OP_MOD: rc = am_mob_mod_trunc(a, b, &r); break;
        case AM_OP_SHL: rc = am_mob_shl(a, b, &r); break;
        case AM_OP_SHR_A: rc = am_mob_shr_arith(a, b, &r); break;
        case AM_OP_SHR_L: rc = am_mob_shr_log(a, b, &r); break;
        case AM_OP_BIT_AND: r = am_u64_to_i64(am_i64_to_u64(a) & am_i64_to_u64(b)); break;
        case AM_OP_BIT_OR:  r = am_u64_to_i64(am_i64_to_u64(a) | am_i64_to_u64(b)); break;
        case AM_OP_BIT_XOR: r = am_u64_to_i64(am_i64_to_u64(a) ^ am_i64_to_u64(b)); break;
        case AM_OP_CMP_LT: *out = am_val_from_bool(a < b); return AM_OK;
        case AM_OP_CMP_LE: *out = am_val_from_bool(a <= b); return AM_OK;
        default: return AM_ERR_INVALID;
    }
    if (rc != 0) return rc;
    if (!am_i_mob_in_range(r)) return AM_ERR_OVERFLOW;
    *out = am_val_from_i59(r);
    return AM_OK;
}

static int vm_str_op(AmExecCtx *ctx, uint8_t sub, const AmVal *w, AmVal *out) {
    int err = 0;
    int64_t x, y;
    switch (sub) {
        case AM_STR_BYTE_LEN: {
            int64_t n = am_rt_str_byte_len(ctx, w[0], &err);
            if (err == 0) *out = am_val_from_i59(n);
            return err;
        }
        case AM_STR_CODEPOINTS: {
            int64_t n = am_rt_str_codepoints(ctx, w[0], &err);
            if (err == 0) *out = am_val_from_i59(n);
            return err;
        }
        case AM_STR_EQ: {
            bool e = am_rt_str_eq(ctx, w[0], w[1], &err);
            if (err == 0) *out = am_val_from_bool(e);
            return err;
        }
        case AM_STR_CAT:
            *out = am_rt_str_cat(ctx, w[0], w[1], &err);
            return err;
        case AM_STR_SLICE:
            if (vm_fix2(w[1], w[2], &x, &y) != AM_OK) return AM_ERR_INVALID;
            *out = am_rt_str_slice(ctx, w[0], x, y, &err);
            return err;
        case AM_STR_FROM_INT:
            if (!am_val_get_i64(w[0], &x)) return AM_ERR_INVALID;
            *out = am_rt_str_from_int(ctx, x, &err);
            return err;
        default:
            return AM_ERR_INVALID;
    }
}

static int vm_prim(AmExecCtx *ctx, uint8_t pid, const AmVal *w, AmVal *out) {
    int err = 0;
    int64_t x, y, z;
    switch (pid) {
        case AM_PRIM_CONS: *out = am_rt_mk_pair(ctx, w[0], w[1], &err); return err;
        case AM_PRIM_CAR: *out = am_rt_car(ctx, w[0], &err); return err;
        case AM_PRIM_CDR: *out = am_rt_cdr(ctx, w[0], &err); return err;
        case AM_PRIM_IS_NIL: *out = am_val_from_bool(w[0] == AM_NIL); return AM_OK;
        case AM_PRIM_VEC_PUSH: *out = am_rt_vec_push(ctx, w[0], w[1], &err); return err;
        case AM_PRIM_VEC_SLICE:
            if (vm_fix2(w[1], w[2], &x, &y) != AM_OK) return AM_ERR_INVALID;
            *out = am_rt_vec_slice(ctx, w[0], x, y, &err);
            return err;
        case AM_PRIM_MAKE_EFFECT:
            if (!am_val_get_i64(w[0], &x)) return AM_ERR_INVALID;
            *out = am_rt_mk_effect(ctx, x, w[1], &err);
            return err;
        case AM_PRIM_MOB_CLAMP:
            if (vm_fix2(w[0], w[1], &x, &y) != AM_OK || !am_val_get_i64(w[2], &z)) return AM_ERR_INVALID;
            if (y > z) return AM_ERR_INVALID;
            *out = am_val_from_i59(am_clamp_i64(x, y, z));
            return AM_OK;
        case AM_PRIM_MOB_MIN:
        case AM_PRIM_MOB_MAX:
            if (vm_fix2(w[0], w[1], &x, &y) != AM_OK) return AM_ERR_INVALID;
            *out = am_val_from_i59(pid == AM_PRIM_MOB_MIN ? (x < y ? x : y) : (x > y ? x : y));
            return AM_OK;
        case AM_PRIM_MOB_ABS:
            if (!am_val_get_i64(w[0], &x)) return AM_ERR_INVALID;
            if (x == AM_I_MOB_MIN) return AM_ERR_OVERFLOW;
            *out = am_val_from_i59(x < 0 ? -x : x);
            return AM_OK;
        case AM_PRIM_FREEZE: *out = am_rt_freeze(ctx, w[0], &err); return err;
        case AM_PRIM_IS_PAIR: *out = am_val_from_bool(am_val_tag(w[0]) == AM_TAG_PAIR); return AM_OK;
        case AM_PRIM_IS_VEC: *out = am_val_from_bool(am_val_tag(w[0]) == AM_TAG_VEC); return AM_OK;
        case AM_PRIM_IS_STR: *out = am_val_from_bool(am_val_tag(w[0]) == AM_TAG_STR); return AM_OK;
        case AM_PRIM_IS_INT: *out = am_val_from_bool(am_val_is_fixnum(w[0])); return AM_OK;
        case AM_PRIM_IS_STRUCT: *out = am_val_from_bool(am_val_tag(w[0]) == AM_TAG_STRUCT); return AM_OK;
        default: return AM_ERR_INVALID;
    }
}

static void vm_init_frame(AmVal *r, const AmVal *args, uint32_t arity, uint32_t locals) {
    for (uint32_t i = 0; i < arity; ++i) r[i] = args[i];
    for (uint32_t i = arity; i < locals; ++i) r[i] = AM_NIL;
}

int am_vm_invoke(AmApp *app, AmCodeSlot *slot, AmExecCtx *ctx, uint16_t fn_idx,
                 const AmVal *args, uint32_t argc, AmVal *out) {
    if (!slot->loaded || slot->is_aot || fn_idx >= slot->hdr.fn_count) return AM_ERR_INVALID;
    BcFn f0 = bc_fn(slot->fn_table, fn_idx);
    if (argc != f0.arity) return AM_ERR_INVALID;
    int rc = am_rt_enter_fn(ctx);
    if (rc != AM_OK) return rc;
    uint32_t entry_depth = ctx->depth;
    AmVal *regs = app->vm_regs;
    AmVmFrame *frames = app->vm_frames;
    AmVal scratch[AM_BC_MAX_ARITY];
    uint32_t d = 0;
    frames[0].fn = fn_idx;
    frames[0].pc = f0.pc_start;
    frames[0].base = 0;
    frames[0].ret_dst = 0;
    vm_init_frame(regs, args, f0.arity, f0.locals);
    uint32_t cur_locals = f0.locals;

    for (;;) {
        if (ctx->fuel <= 0) {
            ctx->depth = entry_depth - 1U;
            return am_ctx_fail(ctx, AM_ERR_FUEL);
        }
        ctx->fuel -= 1;
        AmVmFrame *fr = &frames[d];
        AmVal *r = regs + fr->base;
        uint32_t w = am_rd_u32(slot->code + 4U * fr->pc);
        uint8_t op = am_bc_op(w), a = am_bc_a(w), b = am_bc_b(w), c = am_bc_c(w);
        uint32_t next = fr->pc + 1U;
        int err = 0;
        switch (op) {
            case AM_OP_NOP: break;
            case AM_OP_MOV: r[a] = r[b]; break;
            case AM_OP_LOAD_CONST: r[a] = slot->consts[am_bc_u16(w)]; break;
            case AM_OP_LOAD_IMM: r[a] = am_val_from_i59((int64_t)am_bc_s16(w)); break;
            case AM_OP_LOAD_NIL: r[a] = AM_NIL; break;
            case AM_OP_LOAD_BOOL: r[a] = am_val_from_bool(b != 0U); break;
            case AM_OP_ADD: case AM_OP_SUB: case AM_OP_MUL: case AM_OP_DIV:
            case AM_OP_MOD: case AM_OP_SHL: case AM_OP_SHR_A: case AM_OP_SHR_L:
            case AM_OP_BIT_AND: case AM_OP_BIT_OR: case AM_OP_BIT_XOR:
            case AM_OP_CMP_LT: case AM_OP_CMP_LE: {
                AmVal res;
                err = vm_arith(op, r[b], r[c], &res);
                if (err == 0) r[a] = res;
                break;
            }
            case AM_OP_CMP_EQ: {
                bool e = am_rt_val_eq(ctx, r[b], r[c], &err);
                if (err == 0) r[a] = am_val_from_bool(e);
                break;
            }
            case AM_OP_NOT: r[a] = am_val_from_bool(!am_val_truthy(r[b])); break;
            case AM_OP_JMP:
                next = (uint32_t)((int64_t)fr->pc + 1 + (int64_t)am_bc_s16(w));
                break;
            case AM_OP_JMP_IF_FALSE:
                if (!am_val_truthy(r[a])) next = (uint32_t)((int64_t)fr->pc + 1 + (int64_t)am_bc_s16(w));
                break;
            case AM_OP_CALL: {
                uint16_t callee = am_bc_call_fn(w);
                BcFn cf = bc_fn(slot->fn_table, callee);
                uint32_t base = am_bc_call_base(w);
                if (d + 1U > AM_MAX_CALL_DEPTH) {
                    err = AM_ERR_STACK;
                    break;
                }
                err = am_rt_enter_fn(ctx);
                if (err != 0) break;
                fr->pc = next;
                uint32_t nb = fr->base + cur_locals;
                frames[d + 1U].fn = callee;
                frames[d + 1U].pc = cf.pc_start;
                frames[d + 1U].base = nb;
                frames[d + 1U].ret_dst = am_bc_call_dst(w);
                for (uint32_t i = 0; i < cf.arity; ++i) scratch[i] = r[base + i];
                vm_init_frame(regs + nb, scratch, cf.arity, cf.locals);
                d += 1U;
                cur_locals = cf.locals;
                continue;
            }
            case AM_OP_TAIL_CALL: {
                uint16_t callee = am_bc_call_fn(w);
                BcFn cf = bc_fn(slot->fn_table, callee);
                uint32_t base = am_bc_call_base(w);
                for (uint32_t i = 0; i < cf.arity; ++i) scratch[i] = r[base + i];
                fr->fn = callee;
                fr->pc = cf.pc_start;
                vm_init_frame(r, scratch, cf.arity, cf.locals);
                cur_locals = cf.locals;
                continue;
            }
            case AM_OP_RET: {
                AmVal v = r[a];
                am_rt_leave_fn(ctx);
                if (d == 0U) {
                    *out = v;
                    return AM_OK;
                }
                uint32_t dst = fr->ret_dst;
                d -= 1U;
                cur_locals = bc_fn(slot->fn_table, (uint16_t)frames[d].fn).locals;
                regs[frames[d].base + dst] = v;
                continue;
            }
            case AM_OP_TRAP:
                err = (int)am_bc_s16(w);
                break;
            case AM_OP_STR_OP: {
                AmVal res = AM_NIL;
                err = vm_str_op(ctx, c, r + b, &res);
                if (err == 0) r[a] = res;
                break;
            }
            case AM_OP_MAKE_VEC: {
                AmVal res = am_rt_mk_vec(ctx, c != 0U ? r + b : NULL, c, &err);
                if (err == 0) r[a] = res;
                break;
            }
            case AM_OP_VEC_GET: {
                int64_t idx;
                if (!am_val_get_i64(r[c], &idx)) {
                    err = AM_ERR_INVALID;
                    break;
                }
                AmVal res = am_rt_vec_get(ctx, r[b], idx, &err);
                if (err == 0) r[a] = res;
                break;
            }
            case AM_OP_VEC_LEN: {
                int64_t n = am_rt_vec_len(ctx, r[b], &err);
                if (err == 0) r[a] = am_val_from_i59(n);
                break;
            }
            case AM_OP_VEC_SET: {
                int64_t idx;
                if (!am_val_get_i64(r[c], &idx)) {
                    err = AM_ERR_INVALID;
                    break;
                }
                AmVal res = am_rt_vec_set(ctx, r[b], idx, r[c + 1U], &err);
                if (err == 0) r[a] = res;
                break;
            }
            case AM_OP_MAKE_STRUCT: {
                int64_t tag;
                if (!am_val_get_i64(r[b], &tag) || tag < 0 || tag > INT64_C(0xFFFFFFFF)) {
                    err = AM_ERR_INVALID;
                    break;
                }
                uint32_t tid = (uint32_t)tag >> 16;
                if (tid == AM_EVENT_TYPE_ID || tid == AM_EFFECT_TYPE_ID) {
                    err = AM_ERR_INVALID;
                    break;
                }
                AmVal res = am_rt_mk_struct(ctx, (uint32_t)tag, c != 0U ? r + b + 1 : NULL, c, &err);
                if (err == 0) r[a] = res;
                break;
            }
            case AM_OP_STRUCT_GET: {
                AmVal res;
                if (c == 255U) {
                    uint32_t t = am_rt_struct_tag_of(ctx, r[b], &err);
                    res = am_val_from_i59((int64_t)t);
                } else {
                    res = am_rt_struct_get(ctx, r[b], c, &err);
                }
                if (err == 0) r[a] = res;
                break;
            }
            case AM_OP_MAKE_VNODE: {
                AmVal res = am_rt_mk_vnode(ctx, r + b, c, &err);
                if (err == 0) r[a] = res;
                break;
            }
            case AM_OP_PRIM: {
                AmVal res = AM_NIL;
                err = vm_prim(ctx, c, r + b, &res);
                if (err == 0) r[a] = res;
                break;
            }
            default:
                err = AM_ERR_INVALID;
                break;
        }
        if (err != 0) {
            ctx->depth = entry_depth - 1U;
            return am_ctx_fail(ctx, err);
        }
        fr->pc = next;
    }
}

#endif /* !ALIEN_TOUCH_AOT_ONLY && !AM_WASM_AOT_ONLY */
