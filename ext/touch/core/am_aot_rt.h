/*
 * ext/touch/core/am_aot_rt.h -- Phase 0 Frozen Uniform AmVal, Arena, VNode,
 * AmPatchEnvelope, AmAotVTable, and Public Runtime C ABI for AlienTouch.
 *
 * Shared verbatim by am_vm.c, generated freestanding AOT C11 modules
 * (aot_c11.aln), iOS host (am_ios_reconciler.c), and Android JNI bridge
 * (am_jni_bridge.c). Zero libc stdio/stdlib dependency.
 */
#ifndef ALIEN_TOUCH_AOT_RT_H
#define ALIEN_TOUCH_AOT_RT_H

#include "am_bc_spec.h"

#ifdef __cplusplus
extern "C" {
#endif

/* ========================================================================= */
/* Uniform 64-Bit AmVal Representation (TOUCH §2.2)                     */
/* ========================================================================= */

typedef uint64_t AmVal;

typedef enum {
    AM_TAG_FIXNUM = 0,
    AM_TAG_IMM    = 1,
    AM_TAG_STR    = 2,
    AM_TAG_VEC    = 3,
    AM_TAG_STRUCT = 4,
    AM_TAG_VNODE  = 5,
    AM_TAG_PAIR   = 6
} AmValTag;

#define AM_TAG_MASK     UINT64_C(7)
#define AM_NIL          UINT64_C(1)   /* (0 << 3) | 1 */
#define AM_FALSE        UINT64_C(9)   /* (1 << 3) | 1 */
#define AM_TRUE         UINT64_C(17)  /* (2 << 3) | 1 */

static inline AmValTag am_val_tag(AmVal v) {
    return (AmValTag)(v & AM_TAG_MASK);
}

static inline bool am_val_is_fixnum(AmVal v) { return am_val_tag(v) == AM_TAG_FIXNUM; }
static inline bool am_val_is_imm(AmVal v)    { return am_val_tag(v) == AM_TAG_IMM; }
static inline bool am_val_is_ptr(AmVal v)    { return am_val_tag(v) >= AM_TAG_STR && am_val_tag(v) <= AM_TAG_PAIR; }
static inline bool am_val_is_nil(AmVal v)    { return v == AM_NIL; }
static inline bool am_val_is_bool(AmVal v)   { return v == AM_FALSE || v == AM_TRUE; }
static inline bool am_val_truthy(AmVal v)    { return v != AM_NIL && v != AM_FALSE; }

/* ISO C11 portable 61-bit two's-complement fixnum encode/decode (zero UB). */
static inline AmVal am_val_from_i59(int64_t x) {
    uint64_t u = (x >= 0)
        ? (uint64_t)x
        : ((UINT64_C(1) << 61) - (uint64_t)(-(x + 1)) - UINT64_C(1));
    return u << 3;
}

static inline int64_t am_val_to_i59(AmVal v) {
    uint64_t u = (v >> 3) & ((UINT64_C(1) << 61) - UINT64_C(1));
    if (u < (UINT64_C(1) << 60)) {
        return (int64_t)u;
    }
    uint64_t mag = (UINT64_C(1) << 61) - u;
    return -(int64_t)(mag - UINT64_C(1)) - 1;
}

static inline AmVal am_val_from_bool(bool b) {
    return b ? AM_TRUE : AM_FALSE;
}

static inline AmVal am_val_make_ptr(const void *p, AmValTag tag) {
    return ((uint64_t)(uintptr_t)p) | (uint64_t)tag;
}

static inline void *am_val_raw_ptr(AmVal v) {
    return (void *)(uintptr_t)(v & ~AM_TAG_MASK);
}

/* ========================================================================= */
/* 8-Byte Aligned Arena Objects and Arena Provenance                         */
/* ========================================================================= */

typedef enum {
    AM_ARENA_FRAME   = 0,
    AM_ARENA_STATE_0 = 1,
    AM_ARENA_STATE_1 = 2,
    AM_ARENA_OLD_0   = 3,
    AM_ARENA_OLD_1   = 4,
    AM_ARENA_CODE    = 5,
    AM_ARENA_COUNT   = 6
} AmArenaId;

#define AM_OBJ_FLAG_FROZEN 0x0001U

typedef struct {
    uint8_t  kind_tag;    /* AmValTag (2..6) */
    uint8_t  arena_id;    /* AmArenaId */
    uint16_t flags;       /* survival age / AM_OBJ_FLAG_FROZEN */
    uint32_t payload_len; /* byte length of payload following this 8-byte hdr */
} AmObjHdr;

_Static_assert(sizeof(AmObjHdr) == 8, "AmObjHdr must be 8 bytes");

typedef struct {
    AmObjHdr hdr;
    /* Followed by payload_len UTF-8 bytes (supports embedded U+0000). */
} AmStrObj;

typedef struct {
    AmObjHdr hdr;
    /* payload_len = count * sizeof(AmVal); elements immediately follow. */
} AmVecObj;

typedef struct {
    AmObjHdr hdr;
    uint32_t type_tag;    /* (type_id << 16) | ctor_id */
    uint32_t field_count;
    /* Followed by field_count AmVal fields. */
} AmStructObj;

typedef struct {
    AmObjHdr hdr;
    AmVal    car;
    AmVal    cdr;
} AmPairObj;

typedef struct {
    uint8_t *base;
    size_t   cap;
    size_t   used;
    uint8_t  arena_id;
} AmArena;

/* ========================================================================= */
/* Layout & VNode Structures (Shared by layout.c, reconcile.c, vm.c, AOT)    */
/* ========================================================================= */

typedef struct {
    int32_t w_q4;          /* -1 = auto */
    int32_t h_q4;          /* -1 = auto */
    int32_t min_w_q4;      /* >= 0 */
    int32_t max_w_q4;      /* AM_Q4_COORD_MAX = unbounded */
    int32_t min_h_q4;      /* >= 0 */
    int32_t max_h_q4;      /* AM_Q4_COORD_MAX = unbounded */
    int32_t pad_top_q4;
    int32_t pad_right_q4;
    int32_t pad_bot_q4;
    int32_t pad_left_q4;
    int32_t gap_q4;
    int32_t flex_grow;     /* 0..4096 */
    int32_t flex_shrink;   /* 0..4096 */
    int32_t flex_basis_q4; /* -1 = auto */
    uint8_t align_items;   /* AmAlign */
    uint8_t justify;       /* AmJustify */
    uint8_t align_self;    /* 255 = auto, else AmAlign */
    uint8_t layout_flags;  /* bits[1:0]=wrap(0..2), [4:2]=align_content(0..5), [5]=rtl(0..1), [7:6]=0 */
} AmLayoutStyle;

_Static_assert(sizeof(AmLayoutStyle) == 60, "AmLayoutStyle must be 60 bytes");

static inline bool am_layout_flags_valid_i64(int64_t v) {
    if (v < 0 || v > 63) return false;
    uint32_t f = (uint32_t)v;
    return (f & 0x03U) <= 2U && ((f >> 2U) & 0x07U) <= 5U;
}

static inline uint8_t am_layout_flags_wrap(uint8_t f) { return (uint8_t)(f & 0x03U); }
static inline uint8_t am_layout_flags_align_content(uint8_t f) { return (uint8_t)((f >> 2U) & 0x07U); }
static inline uint8_t am_layout_flags_rtl(uint8_t f) { return (uint8_t)((f >> 5U) & 0x01U); }
static inline uint8_t am_layout_flags_pack(uint8_t wrap, uint8_t ac, uint8_t rtl) {
    return (uint8_t)((wrap & 0x03U) | ((ac & 0x07U) << 2U) | ((rtl & 0x01U) << 5U));
}

typedef struct {
    uint16_t prop_id;
    uint8_t  is_str;       /* 0 = i32, 1 = str AmVal */
    uint8_t  _pad;
    int32_t  i32_val;
    AmVal    str_val;      /* valid iff is_str == 1 */
} AmPropEntry;

typedef struct {
    uint8_t  ev_kind;
    uint8_t  _pad[3];
    uint32_t handler_id;
} AmBindEntry;

typedef struct {
    AmObjHdr      hdr;
    uint8_t       kind;              /* AmViewKind 0..11 */
    uint8_t       prop_count;
    uint8_t       bind_count;
    uint8_t       flags;             /* bit 0 = has_scroll_to */
    uint32_t      child_count;
    int64_t       key;               /* I_MOB key */
    uint32_t      field_id;          /* TEXT_FIELD unique id (!= 0) */
    uint32_t      list_id;           /* LAZY_LIST unique id (!= 0) */
    uint32_t      lazy_total_items;
    int32_t       lazy_item_h_q4;
    uint16_t      lazy_base_overscan;
    uint16_t      lazy_max_overscan;
    int64_t       scroll_target_y_q4;
    uint32_t      scroll_jump_seq;
    uint32_t      _pad1;
    AmLayoutStyle style;
    AmPropEntry  *props;
    AmBindEntry  *binds;
    AmVal        *children;          /* array of child AmVal (AM_TAG_VNODE) */
} AmVNodeObj;

/* ========================================================================= */
/* Execution Context, Patch Envelope & AOT VTable                            */
/* ========================================================================= */

typedef struct AmApp AmApp;
typedef struct AmExecCtx AmExecCtx;

typedef struct {
    uint8_t  kind;       /* AM_EV_TIMER or AM_EV_EFFECT_RESULT */
    uint8_t  _pad[3];
    uint32_t id;
} AmAsyncReceipt;

typedef struct {
    uint32_t field_id;
    uint32_t rev;
} AmTextRevReceipt;

typedef struct {
    uint32_t list_id;
    uint32_t origin_scroll_gen;
    uint32_t sample_seq;
} AmScrollAckReceipt;

typedef struct {
    uint64_t                  pending_token;
    uint32_t                  code_epoch;
    uint32_t                  measure_env_gen;
    const uint8_t            *patch_bytes;
    uint32_t                  patch_len;
    uint32_t                  consumed_count;
    const AmAsyncReceipt     *consumed_async;
    uint32_t                  committed_text_rev_count;
    const AmTextRevReceipt   *committed_text_revs;
    uint32_t                  committed_scroll_ack_count;
    const AmScrollAckReceipt *committed_scroll_acks;
} AmPatchEnvelope;

typedef struct {
    uint64_t       pending_token;
    uint32_t       measure_env_gen;
    uint16_t       round;
    uint16_t       _pad;
    const uint8_t *ammq_bytes;
    uint32_t       ammq_len;
} AmMeasureEnvelope;

typedef struct {
    uint32_t state_bytes_copied;
    uint32_t tree_bytes_copied;
    uint32_t frame_arena_peak;
    uint32_t last_patch_bytes;
    uint32_t last_patch_ops;
    uint32_t old_gen_used;
    uint32_t measure_cache_hits;
    uint32_t measure_cache_misses;
} AmAppStats;

/* Freestanding AOT module vtable produced by lib/touch/aot_c11.aln. */
typedef struct {
    uint32_t       abi_version;    /* 1 */
    uint32_t       cap_mask;
    uint64_t       schema_hash;
    const uint8_t *schema_desc;
    uint32_t       schema_desc_len;
    uint32_t       _pad;
    int (*fn_init)(AmExecCtx *ctx, AmVal *out_state);
    int (*fn_update)(AmExecCtx *ctx, AmVal state, AmVal ev, AmVal *out_pair);
    int (*fn_view)(AmExecCtx *ctx, AmVal state, AmVal *out_vnode);
    /* Pure and deterministic. May run in am_app_step or am_app_provide_measures.
     * A measurement cache eviction can rerender a row within the same turn. */
    int (*fn_render_row)(AmExecCtx *ctx, AmVal state, int64_t list_id,
                         int64_t row_idx, AmVal *out_vnode); /* NULL if no LazyList */
    int (*fn_migrate)(AmExecCtx *ctx, AmVal old_amst, AmVal old_schema_hex,
                      AmVal *out_state); /* NULL if absent */
} AmAotVTable;

/* ========================================================================= */
/* AOT Runtime Helper ABI (called by generated freestanding C11 code)        */
/* ========================================================================= */

int   am_rt_enter_fn(AmExecCtx *ctx);
void  am_rt_leave_fn(AmExecCtx *ctx);
int   am_rt_charge_fuel(AmExecCtx *ctx, int64_t units);

AmVal am_rt_mk_str(AmExecCtx *ctx, const uint8_t *utf8, uint32_t byte_len, int *err);
AmVal am_rt_const_str(AmExecCtx *ctx, uint32_t str_idx,
                      const uint8_t *utf8, uint32_t byte_len, int *err);
int   am_rt_const_str_reserve(AmExecCtx *ctx, uint32_t str_count, uint64_t str_arena_bytes);
AmVal am_rt_str_cat(AmExecCtx *ctx, AmVal a, AmVal b, int *err);
AmVal am_rt_str_slice(AmExecCtx *ctx, AmVal s, int64_t start, int64_t end, int *err);
AmVal am_rt_str_from_int(AmExecCtx *ctx, int64_t n, int *err);
int64_t am_rt_str_byte_len(AmExecCtx *ctx, AmVal s, int *err);
int64_t am_rt_str_codepoints(AmExecCtx *ctx, AmVal s, int *err);
bool  am_rt_str_eq(AmExecCtx *ctx, AmVal a, AmVal b, int *err);

AmVal am_rt_mk_pair(AmExecCtx *ctx, AmVal car, AmVal cdr, int *err);
AmVal am_rt_car(AmExecCtx *ctx, AmVal p, int *err);
AmVal am_rt_cdr(AmExecCtx *ctx, AmVal p, int *err);

AmVal am_rt_mk_vec(AmExecCtx *ctx, const AmVal *elems, uint32_t count, int *err);
AmVal am_rt_vec_get(AmExecCtx *ctx, AmVal v, int64_t idx, int *err);
int64_t am_rt_vec_len(AmExecCtx *ctx, AmVal v, int *err);
AmVal am_rt_vec_set(AmExecCtx *ctx, AmVal v, int64_t idx, AmVal val, int *err);
AmVal am_rt_vec_push(AmExecCtx *ctx, AmVal v, AmVal val, int *err);
AmVal am_rt_vec_slice(AmExecCtx *ctx, AmVal v, int64_t start, int64_t end, int *err);

AmVal am_rt_mk_struct(AmExecCtx *ctx, uint32_t type_tag, const AmVal *fields,
                      uint32_t count, int *err);
AmVal am_rt_struct_get(AmExecCtx *ctx, AmVal s, uint32_t idx, int *err);
uint32_t am_rt_struct_tag_of(AmExecCtx *ctx, AmVal s, int *err);

AmVal am_rt_mk_vnode(AmExecCtx *ctx, const AmVal *args, uint32_t argc, int *err);
AmVal am_rt_mk_effect(AmExecCtx *ctx, int64_t kind, AmVal payload_str, int *err);
bool  am_rt_val_eq(AmExecCtx *ctx, AmVal a, AmVal b, int *err);
AmVal am_rt_freeze(AmExecCtx *ctx, AmVal v, int *err);
#ifndef __wasm__
AmVal am_rt_i59_op(AmExecCtx *ctx, uint32_t op_id, AmVal a, AmVal b, int *err);
AmVal am_rt_i59_clamp(AmExecCtx *ctx, AmVal x, AmVal lo, AmVal hi, int *err);
#endif
AmVal am_rt_struct_pred(AmExecCtx *ctx, AmVal obj, uint32_t expected_tag, int *err);

/* ========================================================================= */
/* Public Core Runtime C API (am_runtime.c)                                  */
/* ========================================================================= */

AmApp *am_app_create(uint32_t host_policy_mask);
void   am_app_destroy(AmApp *app);

int    am_app_load_bytecode(AmApp *app, const uint8_t *ambc, size_t len);
int    am_app_register_aot(AmApp *app, const AmAotVTable *vtable);

#ifndef ALIEN_TOUCH_RELEASE
int    am_app_hot_reload(AmApp *app,
                         const uint8_t *ambc, size_t len,
                         const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                         AmPatchEnvelope *out_patch,
                         AmMeasureEnvelope *out_measure);
int    am_app_hot_reload_diff(AmApp *app,
                              const uint8_t *ambc, size_t len,
                              const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                              AmPatchEnvelope *out_patch,
                              AmMeasureEnvelope *out_measure);
#endif

int    am_app_step(AmApp *app,
                   const uint8_t *amev, size_t amev_len,
                   AmPatchEnvelope *out_patch,
                   AmMeasureEnvelope *out_measure);

int    am_app_provide_measures(AmApp *app,
                               uint64_t token,
                               const uint8_t *ammr, size_t ammr_len,
                               AmPatchEnvelope *out_patch,
                               AmMeasureEnvelope *out_measure);

int    am_app_emit_recovery_reset(AmApp *app, AmPatchEnvelope *out_patch);

int    am_app_commit(AmApp *app, uint64_t token);
int    am_app_abort(AmApp *app, uint64_t token, AmAbortReason reason);

int    am_app_read_effects(AmApp *app, const uint8_t **out_buf, uint32_t *out_len);
int    am_app_ack_effects(AmApp *app);
void   am_app_get_stats(const AmApp *app, AmAppStats *out_stats);
uint32_t am_app_committed_view_epoch(const AmApp *app);
uint32_t am_app_committed_code_epoch(const AmApp *app);
uint32_t am_app_committed_frame_seq(const AmApp *app);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_AOT_RT_H */
