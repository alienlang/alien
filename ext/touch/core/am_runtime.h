/*
 * ext/touch/core/am_runtime.h -- Internal shared contract of the AlienTouch
 * C11 core engine (touch, TOUCH.md 3, 4): AmApp layout, flat
 * tree_snapshot format, measurement cache, code slots, AMSD schema grammar,
 * codec/layout/reconcile/VM/GC cross-module prototypes.
 *
 * Freestanding: no libc headers. Only am_app_create/am_app_destroy allocate
 * (through the pluggable allocator hook or hosted calloc/free); every other
 * buffer is carved from one fixed slab (see am_app_create_in_buffer).
 *
 * ---------------------------------------------------------------------------
 * AMSD v1: canonical State schema descriptor (AMBC section 5, AMST header)
 * ---------------------------------------------------------------------------
 *   desc   := type_count:u16  named{type_count}  root:texpr
 *   named  := 6 name                       field_count:u16 {name texpr}*   (STRUCT)
 *           | 7 name  ctor_count:u16(>=1)  {name field_count:u16 texpr*}*  (ADT)
 *   name   := len:u16 (1..255) utf8[len]
 *   texpr  := 0 NIL | 1 BOOL | 2 I59 | 3 UTF8 | 4 texpr LIST | 5 texpr VEC
 *           | 8 idx:u16 REF (idx < type_count)
 *   type_count <= 0x7000, nesting depth <= 64, field/ctor counts <= 255,
 *   total <= 64 KiB, exact consumption. Runtime representation: STRUCT and
 *   ADT values are AmStructObj with type_tag = ((idx + 1) << 16) | ctor
 *   (ctor = 0 for STRUCT); LIST is a nil-terminated pair chain; VEC a vec.
 *   schema_hash = first 8 bytes (LE) of SHA-256(desc).
 *
 * AMST v1 value tree (after 16-byte header and desc_len:u32 + desc bytes):
 *   0 NIL | 1 b:u8(0/1) BOOL | 2 i64 I59 | 3 len:u32 utf8 UTF8
 *   | 4 count:u32 val* LIST | 5 count:u32 val* VEC
 *   | 6 name field_count:u16 {name val}* STRUCT
 *   | 7 name name(ctor) field_count:u16 val* ADT
 *
 * snapshot_bytes(tree) = 64 (header) + 144 * node_count
 *   + sum_nodes align8(16 * prop_count + 8 * bind_count)
 *   + sum_str_props align8(byte_len) + 16 * present_count
 *   + sum_present align8(title_len)
 */
#ifndef ALIEN_TOUCH_RUNTIME_H
#define ALIEN_TOUCH_RUNTIME_H

#ifdef AM_VM_PINS /* The leaf's header has its own prototypes of am_rt_*, with whole registers. */
#undef AM_WASM_OUTLINE_HELPERS
#undef AM_NATIVE_OUTLINE_HELPERS
#pragma clang attribute push(__attribute__((overloadable)), apply_to = function)
#endif
#include "am_arena.h"
#ifdef AM_VM_PINS
#pragma clang attribute pop
#endif

/* A call that costs less than another copy of the body in the Wasm size build. */
#if defined(AM_WASM_OUTLINE_HELPERS) && (defined(__GNUC__) || defined(__clang__))
#define AM_WASM_NOINLINE __attribute__((noinline))
#else
#define AM_WASM_NOINLINE
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* ========================================================================= */
/* AMBC v1 modules and AMDP v1 patches                                       */
/*                                                                           */
/* am_vm_leaf_s.als specifies the instruction set, am_reload_leaf_s.als the  */
/* patch layout. A module is this header, then constants (kind:u32, i64),    */
/* strings (off:u32, len:u32), functions (start:u32, end:u32, arity:u16,     */
/* locals:u16), code words, the AMSD descriptor and a SHA-256 trailer.       */
/* ========================================================================= */

#define AM_BC_MAX_CONSTS        65536U
#define AM_BC_MAX_STRS          65536U
#define AM_BC_MAX_STR_POOL      (2U * 1024U * 1024U)
#define AM_BC_MAX_FNS           4096U
#define AM_BC_MAX_CODE_WORDS    524288U
#define AM_BC_MAX_LOCALS        64U
#define AM_BC_MAX_ARITY         16U
#define AM_BC_ENTRY_ABSENT      0xFFFFU
#define AM_BC_SHA256_BYTES      32U
#define AM_BC_CONST_WIRE_SIZE   12U
#define AM_BC_STR_ENT_WIRE_SIZE 8U
#define AM_BC_FN_ENT_WIRE_SIZE  12U
#define AM_AMDP_MAGIC           0x50444D41U
#define AM_AMDP_VERSION         1U
#define AM_AMDP_HDR_SIZE        84U

typedef struct {
    uint32_t magic;            /* 0..3:   "AMBC" */
    uint16_t version;          /* 4..5:   1 */
    uint16_t flags;            /* 6..7:   0 */
    uint32_t total_bytes;      /* 8..11:  <= 4 MiB, includes trailing 32B SHA-256 */
    uint32_t cap_mask;         /* 12..15: subset of host_policy_mask */
    uint64_t schema_hash;      /* 16..23: 8-byte aligned fast discriminator */
    uint32_t const_count;      /* 24..27: <= 65536 */
    uint32_t str_count;        /* 28..31: <= 65536 */
    uint16_t fn_count;         /* 32..33: 1..4096 */
    uint16_t entry_init;       /* 34..35: arity 0 */
    uint16_t entry_update;     /* 36..37: arity 2 */
    uint16_t entry_view;       /* 38..39: arity 1 */
    uint16_t entry_migrate;    /* 40..41: arity 2 or 0xFFFF */
    uint16_t entry_render_row; /* 42..43: arity 3 or 0xFFFF */
    uint32_t code_words;       /* 44..47: <= 524288 */
} AmBcHeader;

/* Constant kinds, and the payloads of an immediate. */
enum { AM_CONST_I59 = 1, AM_CONST_STR, AM_CONST_IMM };
enum { AM_BC_IMM_NIL, AM_BC_IMM_FALSE, AM_BC_IMM_TRUE };

/* Reserved struct types: type_tag = (type_id << 16) | ctor_id. User schema types use type_id = named_type_index + 1. */
#define AM_USER_TYPE_ID_MAX     0x7000U
/* Event passed to update(state, ev): ctor = AmEventKind, fields [target_node_id, handler_id, arg0..arg4,
 * utf8-or-nil]. Effect built by mk-effect: ctor = AmEffectKind, one payload field. */
#define AM_EVENT_TYPE_ID        0x7D00U
#define AM_EVENT_FIELD_COUNT    8U
#define AM_EFFECT_TYPE_ID       0x7E00U
/* AmstVal ADT: Nil, Bool b, I59 n, Utf8 s, List vec, Vec vec, Struct name fields, Adt name ctor vals. */
#define AM_AMST_TYPE_ID         0x7F00U
#define AM_AMST_CTOR_NIL        0U
#define AM_AMST_CTOR_BOOL       1U
#define AM_AMST_CTOR_I59        2U
#define AM_AMST_CTOR_UTF8       3U
#define AM_AMST_CTOR_LIST       4U
#define AM_AMST_CTOR_VEC        5U
#define AM_AMST_CTOR_STRUCT     6U
#define AM_AMST_CTOR_ADT        7U

static inline uint32_t am_struct_tag(uint16_t type_id, uint16_t ctor_id) {
    return ((uint32_t)type_id << 16) | (uint32_t)ctor_id;
}

/* MAKE_VNODE / am_rt_mk_vnode argument convention (argc 2..7, missing=nil)  */
/*   [0] kind:i59 (AmViewKind 0..11)                                         */
/*   [1] key:i59                                                             */
/*   [2] props:   nil | vec of pairs (prop_id:i59 . i59-or-str)              */
/*   [3] binds:   nil | vec of pairs (ev_kind:i59 . handler_id:i59)          */
/*   [4] children:nil | vec of vnodes (containers only)                      */
/*   [5] style:   nil | vec of 17 (legacy) or 18 (v2 layout_flags) i59      */
/*                in AmLayoutStyle field order                              */
/*   [6] extra:   nil | vec: LAZY_LIST [list_id, total_items, item_h_q4,     */
/*                base_overscan, max_overscan, jump_target_y_q4, jump_seq];  */
/*                SCROLL_VIEW [jump_target_y_q4, jump_seq]                   */
/* view(state) returns a vnode (main root) or a vec                          */
/*   [main_root_vnode, screen...] with screen = vec                          */
/*   [screen_id:i59, pres_kind:i59 (1..3), title:str, root:vnode].           */
/* update(state, ev) returns pair (new_state . effects) where effects is     */
/*   nil, a proper list, or a vec of effect structs.                         */

enum { AM_VN_ARG_KIND, AM_VN_ARG_KEY, AM_VN_ARG_PROPS, AM_VN_ARG_BINDS, AM_VN_ARG_CHILDREN, AM_VN_ARG_STYLE,
       AM_VN_ARG_EXTRA, AM_VN_ARGC_MAX, AM_VN_ARGC_MIN = 2 };
#define AM_VN_STYLE_FIELDS     17U
#define AM_VN_STYLE_FIELDS_V2  18U
#define AM_VN_FLAG_HAS_JUMP    0x01U

/* ========================================================================= */
/* Sizing constants                                                          */
/* ========================================================================= */

#define AM_LAYOUT_SCRATCH_BYTES   (8U * 1024U * 1024U)
#define AM_MMQ_BUF_BYTES          (1024U * 1024U)
#define AM_MCACHE_SLOTS           16384U
#define AM_MCACHE_MAX_ENTRIES     8192U
#define AM_MCACHE_POOL_BYTES      (2U * 1024U * 1024U)
#define AM_CODE_STR_ARENA_BYTES   (AM_BC_MAX_STR_POOL + AM_BC_MAX_STRS * 16U)
#define AM_VM_REG_WORDS           (AM_MAX_CALL_DEPTH * AM_BC_MAX_LOCALS + 64U)
#define AM_PENDING_ASYNC_MAX      256U
#define AM_BC_VERIFY_SCRATCH      (AM_BC_MAX_STR_POOL / 8U)
#define AM_RELOAD_AMST_BYTES      AM_AMST_MAX_BYTES
#define AM_SCHEMA_MAX_BYTES       65536U
#define AM_TOGGLE_W_Q4            816
#define AM_TOGGLE_H_Q4            496

/* ========================================================================= */
/* Thread identity & allocator hooks                                         */
/* ========================================================================= */

uintptr_t am_current_tid(void);

typedef void  (*AmFreeFn)(void *p);

size_t am_app_required_bytes(void);
AmApp *am_app_create_in_buffer(uint32_t host_policy_mask, void *buf, size_t len);

/* ========================================================================= */
/* Slab footprint tiers (feat-compact-slab)                                  */
/*                                                                           */
/* am_app_required_bytes() / am_app_create() / am_app_create_in_buffer()     */
/* keep the historical worst-case slab (~114 MiB) for 100% backward          */
/* compatibility. Hosts that know their app is a simple control surface or   */
/* a virtualized feed can size the slab explicitly via AmSlabConfig:         */
/*                                                                           */
/*   AM_SLAB_WIDGET   <1 MiB   widgets, App Clips, and wasm32 embeds         */
/*   AM_SLAB_COMPACT  <4 MiB   simple apps (counter, forms, small dialogs)   */
/*   AM_SLAB_FEED     <8 MiB   virtualized feeds up to 16,777,216 rows       */
/*   AM_SLAB_MAX     ~114 MiB  worst-case (identical to am_app_required_bytes) */
/*                                                                           */
/* All compiled apps emit byte-identical AMBP/AMEF wire output regardless    */
/* of the tier; only buffer capacities (and so OOM thresholds) change.       */
/* ========================================================================= */

typedef struct {
    uint32_t frame_arena_bytes;        /* per-turn allocations for view() */
    uint32_t state_nursery_bytes;      /* per-space; two spaces allocated */
    uint32_t old_gen_bytes;            /* per-space; two spaces allocated */
    uint32_t layout_scratch_bytes;     /* layout and reconcile scratch */
    uint32_t patch_buf_bytes;          /* AMBP emission buffer */
    uint32_t effect_buf_bytes;         /* AMEF emission buffer */
    uint32_t tree_snapshot_bytes;      /* per-space; 8-byte aligned; two allocated */
    uint32_t mmq_buf_bytes;            /* AMMQ emission buffer (>= hdr + 20) */
    uint32_t mcache_slots;             /* MUST be a power of two */
    uint32_t mcache_max_entries;       /* must be < mcache_slots */
    uint32_t mcache_pool_bytes;        /* text pool backing mcache entries */
    uint32_t reload_amst_bytes;        /* ALIEN_TOUCH_RELEASE: ignored */
    uint32_t bc_max_bytes;             /* per code slot; two slots allocated */
    uint32_t bc_max_consts;            /* per code slot */
    uint32_t bc_max_strs;              /* per code slot */
    uint32_t code_str_arena_bytes;     /* per code slot */
    uint32_t bc_verify_scratch_bytes;  /* verifier scratch */
} AmSlabConfig;

/* Preset tiers. AM_SLAB_MAX is identical to the historical worst-case. */
extern const AmSlabConfig AM_SLAB_WIDGET;
extern const AmSlabConfig AM_SLAB_COMPACT;
extern const AmSlabConfig AM_SLAB_FEED;
extern const AmSlabConfig AM_SLAB_MAX;

/* True iff cfg has valid buffer sizes within protocol worst-case ceilings,
 * tree_snapshot_bytes is 8-byte aligned, mmq_buf_bytes fits at least one
 * header + request record, mcache_slots is a power of two with
 * mcache_max_entries < mcache_slots, and (in non-release builds)
 * reload_amst_bytes is in range. */
bool   am_slab_config_valid(const AmSlabConfig *cfg);
/* Required slab size (in bytes) for a given config, or 0 when cfg is invalid.
 * Safe to call with a static pointer; never allocates. */
size_t am_app_required_bytes_for(const AmSlabConfig *cfg);
/* Initializes an app inside caller-owned memory using a non-worst-case tier.
 * `slab` MUST be 16-byte aligned, `slab_bytes` >= am_app_required_bytes_for(cfg),
 * and `cfg` MUST be a validated AmSlabConfig (see am_slab_config_valid).
 * am_app_destroy never frees such a buffer. Returns NULL on any argument
 * failure (never crashes), matching am_app_create_in_buffer semantics. */
AmApp *am_app_init_with_config(uint32_t host_policy_mask, void *slab, size_t slab_bytes,
                               const AmSlabConfig *cfg);
AmApp *am_app_init_with_config_profile(uint32_t profile, uint32_t host_policy_mask,
                                       void *slab, size_t slab_bytes,
                                       const AmSlabConfig *cfg);
/* Allocates via the configured heap allocator and initializes with cfg. Returns NULL
 * when the allocator is absent, the config is invalid, or allocation fails. */
AmApp *am_app_create_with_config(uint32_t host_policy_mask, const AmSlabConfig *cfg);
AmApp *am_app_create_with_config_profile(uint32_t profile, uint32_t host_policy_mask,
                                         const AmSlabConfig *cfg);
uint32_t am_app_profile(const AmApp *app);

/* ========================================================================= */
/* Codec (am_codec_leaf_s.als)                                               */
/* ========================================================================= */

typedef struct {
    uint16_t flags;
    uint32_t view_epoch;
    uint32_t last_applied_frame_seq;
    uint32_t event_count;
} AmEvHdr;

typedef struct {
    uint8_t        kind;
    uint16_t       str_len;
    uint32_t       target_node_id;
    uint32_t       handler_id;
    uint32_t       timestamp_ms;
    int64_t        arg0;
    int32_t        arg1, arg2, arg3, arg4;
    uint32_t       arg1_u, arg3_u, arg4_u; /* raw u32 bits */
    uint32_t       aux_seq;
    const uint8_t *str;
} AmEvRec;

#ifndef __wasm__
int am_amev_decode(const uint8_t *buf, size_t len, AmEvHdr *hdr,
                   AmEvRec *recs, uint32_t max_recs);
#endif
int am_amev_decode_profile(uint32_t profile, const uint8_t *buf, size_t len, AmEvHdr *hdr,
                           AmEvRec *recs, uint32_t max_recs);
#ifndef __wasm__
/* Encoder helpers (hosts/tests): returns bytes written or negative error. */
int am_amev_write_header(uint8_t *buf, size_t cap, uint16_t flags, uint32_t view_epoch,
                         uint32_t frame_seq, uint32_t event_count);
int am_amev_write_record(uint8_t *buf, size_t cap, const AmEvRec *rec);
#endif

/* Independent validation helpers for AM_VIEW_NATIVE and AM_EFF_NATIVE. */
bool am_ascii_id_valid(const uint8_t *s, uint32_t len, uint32_t max_len);
bool am_bytes_have_nul(const uint8_t *s, uint32_t len);
int  am_eff_native_validate_payload(const uint8_t *s, uint32_t len);
/* Wave 3 DEEP_LINK canonical route grammar (`/` or `/` + `[A-Za-z0-9_-]+`
 * segments, no dots, escapes, query, fragment, ports; sec. A.5.4). */
bool am_deep_link_route_valid(const uint8_t *s, uint32_t len);

typedef struct {
    uint8_t *buf;
    uint32_t cap;
    uint32_t len;
    uint32_t count;
} AmEfWriter;

void am_amef_begin(AmEfWriter *w, uint8_t *buf, uint32_t cap);
int  am_amef_add(AmEfWriter *w, uint32_t effect_id, uint8_t kind,
                 const uint8_t *payload, uint32_t payload_len);
void am_amef_finish(AmEfWriter *w, uint32_t code_epoch);
#ifndef __wasm__
int  am_amef_parse_header(const uint8_t *buf, size_t len, uint32_t *code_epoch, uint32_t *count);
#endif

int am_ammq_write_header(uint8_t *buf, uint16_t round, uint64_t token,
                         uint32_t measure_env_gen, uint32_t req_count);
int am_ammr_parse_header(const uint8_t *buf, size_t len, uint16_t *round, uint64_t *token,
                         uint32_t *measure_env_gen, uint32_t *res_count);
#ifndef __wasm__
int am_ammr_write_header(uint8_t *buf, size_t cap, uint16_t round, uint64_t token,
                         uint32_t measure_env_gen, uint32_t res_count);
#endif

/* AMBP writer (count_only mode measures reset_ops / reset_bytes). */
typedef struct {
    uint8_t *buf;
    uint32_t cap;
    uint32_t len;
    uint32_t ops;
    bool     count_only;
    bool     overflow;
} AmPw;

AM_WASM_NOINLINE void am_pw_begin(AmPw *w, uint8_t *buf, uint32_t cap, bool count_only);
void am_pw_finish(AmPw *w, uint16_t flags, uint32_t view_epoch, uint32_t frame_seq);
void am_pw_create(AmPw *w, uint32_t id, uint8_t kind);
void am_pw_set_root(AmPw *w, uint32_t id);
void am_pw_present_begin(AmPw *w, uint8_t depth, uint32_t total_title_bytes);
void am_pw_present_entry(AmPw *w, uint32_t screen_id, uint32_t root_id, uint8_t pres_kind,
                         const uint8_t *title, uint16_t title_len);
void am_pw_remove_child(AmPw *w, uint32_t parent, uint32_t child);
void am_pw_destroy(AmPw *w, uint32_t id);
void am_pw_move_child(AmPw *w, uint32_t parent, uint32_t child, uint32_t idx);
void am_pw_insert_child(AmPw *w, uint32_t parent, uint32_t child, uint32_t idx);
void am_pw_set_i32(AmPw *w, uint32_t id, uint16_t prop, int32_t v);
void am_pw_set_str(AmPw *w, uint32_t id, uint16_t prop, const uint8_t *s, uint16_t len);
void am_pw_unset(AmPw *w, uint32_t id, uint16_t prop);
void am_pw_bind(AmPw *w, uint32_t id, uint8_t ev_kind, uint32_t handler);
AM_WASM_NOINLINE void am_pw_frame(AmPw *w, uint32_t id, int32_t x, int32_t y, int32_t wq, int32_t hq);
void am_pw_list_window(AmPw *w, uint32_t id, uint32_t list_id, uint32_t total, uint32_t first,
                       uint32_t end, int32_t item_h, int64_t content_h, int64_t origin,
                       int64_t restore, uint32_t scroll_gen, uint32_t jump_seq);
void am_pw_scroll_to(AmPw *w, uint32_t id, int64_t target, uint32_t jump_seq);
void am_pw_scroll_restore(AmPw *w, uint32_t id, int64_t restore, uint32_t jump_seq);

/* AMBP reader (hosts/tests): strict structural decode of one op. */
typedef struct {
    uint8_t        op;
    uint32_t       node_id;
    uint32_t       a, b, c;       /* parent/child/index, kind, handler ... */
    uint16_t       prop_id;
    int32_t        i32;
    int32_t        x, y, w, h;
    const uint8_t *str;
    uint32_t       str_len;
    uint32_t       list_id, total, first, end, scroll_gen, jump_seq;
    int32_t        item_h;
    int64_t        content_h, origin, restore, target;
    const uint8_t *payload;       /* raw op payload */
    uint32_t       payload_len;
} AmBpOp;

int am_ambp_parse_header(const uint8_t *buf, size_t len, uint16_t *flags,
                         uint32_t *view_epoch, uint32_t *frame_seq, uint32_t *op_count);
#ifndef __wasm__
int am_ambp_next_op(const uint8_t *buf, size_t len, size_t *pos, AmBpOp *op);
int am_ambp_next_op_profile(uint32_t profile, const uint8_t *buf, size_t len,
                            size_t *pos, AmBpOp *op);
#endif

/* AMSD schema + AMST state serialization */
int  am_schema_check(const uint8_t *desc, uint32_t len);
#ifndef ALIEN_TOUCH_RELEASE
int  am_sd_index(AmExecCtx *ctx, const uint8_t *desc, uint32_t desc_len,
                 uint32_t **out_types, uint32_t *out_type_count);
#endif
uint64_t am_schema_hash(const uint8_t *desc, uint32_t len);
int  am_state_conforms(AmExecCtx *ctx, AmVal v, const uint8_t *desc, uint32_t desc_len);
/* out may not overlap desc: that is AM_ERR_INVALID, and nothing is written. */
int  am_amst_encode(AmExecCtx *ctx, AmVal state, const uint8_t *desc, uint32_t desc_len,
                    uint8_t *out, uint32_t cap, uint32_t *out_len);
/* Parses the AMST header + embedded descriptor without decoding values. */
int  am_amst_header(const uint8_t *buf, uint32_t len, uint64_t *schema_hash,
                    const uint8_t **desc, uint32_t *desc_len, uint32_t *values_off);
/* Decodes values directly against desc (must equal the embedded desc). */
int  am_amst_decode_direct(AmExecCtx *ctx, const uint8_t *buf, uint32_t len,
                           const uint8_t *desc, uint32_t desc_len, AmVal *out);
/* Decodes the value tree into the generic AmstVal ADT (type 0x7F00). */
int  am_amst_decode_amstval(AmExecCtx *ctx, const uint8_t *buf, uint32_t len, AmVal *out);

/* ========================================================================= */
/* Flat self-contained tree snapshot (zero pointers)                         */
/* ========================================================================= */

#define AM_TREE_MAGIC   0x53544D41U /* "AMTS" */

typedef struct {
    int32_t  safe_left;
    int32_t  safe_right;
    int32_t  keyboard_bot;
    uint32_t reserved;
} AmWave3EnvBlock;

_Static_assert(sizeof(AmWave3EnvBlock) == 16, "AmWave3EnvBlock must be 16 bytes");

typedef struct {
    uint32_t magic;
    uint32_t node_count;
    uint32_t next_node_id;
    uint32_t main_root;       /* node index + 1, 0 = none */
    uint32_t present_count;
    uint32_t present_off;     /* absolute offset of AmTPresent[present_count] */
    uint32_t back_bytes;      /* bytes used at the top of the buffer */
    uint32_t cap;             /* buffer capacity (app->cfg.tree_snapshot_bytes) */
    uint32_t measure_env_gen;
    int32_t  vp_w, vp_h, vp_safe_top, vp_safe_bot, display_scale;
    uint32_t env_off;         /* Wave 3/UI: 8-aligned offset to AmWave3EnvBlock (0 in legacy) */
    uint32_t _pad;
} AmTreeHdr;

_Static_assert(sizeof(AmTreeHdr) == 64, "AmTreeHdr must be 64 bytes");

#define AM_TN_EMIT_TEXT   0x01U  /* TEXT_FIELD: emit (TEXT, TEXT_REV) pair */
#define AM_TN_GEN_BUMP    0x02U  /* LAZY_LIST: scroll_gen bump requested by layout */
#define AM_TN_NEW_JUMP    0x04U  /* LAZY_LIST / SCROLL_VIEW: new committed jump */
#define AM_TN_ROW         0x08U  /* LAZY_LIST row root */
#define AM_TN_HAS_STAGED  0x10U  /* LAZY_LIST: staged scroll sample present */

typedef struct {
    int64_t  key;
    uint32_t node_id;
    uint32_t parent;          /* index + 1, 0 = root */
    uint32_t first_child;
    uint32_t child_count;
    uint32_t extra_off;       /* absolute offset of props then binds */
    uint16_t prop_count;
    uint16_t bind_count;
    uint8_t  kind;
    uint8_t  flags;
    uint16_t depth;
    uint32_t field_id;
    uint32_t list_id;
    int32_t  x, y, w, h;
    uint32_t text_rev;
    uint32_t last_host_rev;
    uint32_t total_items;
    int32_t  item_h;
    uint16_t base_ov;
    uint16_t max_ov;
    uint32_t first_idx;
    uint32_t end_idx;
    uint32_t scroll_gen;
    uint32_t last_sample_seq;
    uint32_t jump_seq;
    int32_t  velocity;
    int64_t  eff_scroll;      /* LAZY_LIST effective / SCROLL_VIEW committed offset */
    int64_t  max_scroll;
    int64_t  content_h;
    int64_t  req_jump_target;
    uint32_t req_jump_seq;
    uint32_t match;           /* staged only: old node index + 1 */
} AmTNode;

_Static_assert(sizeof(AmTNode) == 144, "AmTNode must be 144 bytes");

typedef struct {
    uint16_t prop_id;
    uint8_t  is_str;
    uint8_t  _pad;
    int32_t  i32;
    uint32_t str_off;         /* absolute offset (is_str) */
    uint32_t str_len;
} AmTProp;

typedef struct {
    uint8_t  ev_kind;
    uint8_t  _pad[3];
    uint32_t handler_id;
} AmTBind;

typedef struct {
    uint32_t screen_id;
    uint32_t root;            /* node index + 1 */
    uint8_t  pres_kind;
    uint8_t  _pad;
    uint16_t title_len;
    uint32_t title_off;
} AmTPresent;

_Static_assert(sizeof(AmTProp) == 16, "AmTProp must be 16 bytes");
_Static_assert(sizeof(AmTBind) == 8, "AmTBind must be 8 bytes");
_Static_assert(sizeof(AmTPresent) == 16, "AmTPresent must be 16 bytes");

static inline AmTreeHdr *am_tree_hdr(uint8_t *buf) { return (AmTreeHdr *)(void *)buf; }
static inline AmTNode *am_tree_nodes(uint8_t *buf) { return (AmTNode *)(void *)(buf + 64); }
static inline AmTProp *am_tree_props(uint8_t *buf, const AmTNode *n) {
    return (AmTProp *)(void *)(buf + n->extra_off);
}
static inline AmTBind *am_tree_binds(uint8_t *buf, const AmTNode *n) {
    return (AmTBind *)(void *)(buf + n->extra_off + 16U * (uint32_t)n->prop_count);
}
static inline uint32_t am_tree_bytes(const AmTreeHdr *h) {
    return 64U + h->node_count * (uint32_t)sizeof(AmTNode) + h->back_bytes;
}
static inline AmTProp *am_tree_find_prop(uint8_t *buf, const AmTNode *n, uint16_t id) {
    AmTProp *p = am_tree_props(buf, n);
    for (uint32_t i = 0; i < n->prop_count; ++i) {
        if (p[i].prop_id == id) return &p[i];
    }
    return NULL;
}

/* ========================================================================= */
/* Measurement cache and suspended measurement batch                         */
/* ========================================================================= */

/* A slot of the measurement cache. C only reserves and clears the slots. am_layout_leaf_s.als alone reads and fills their
 * 40 bytes, and it lays them out in its own way, like an AmMReq, not by these fields. */
typedef struct {
    uint64_t hash;
    uint32_t str_off;
    uint16_t str_len;
    uint16_t font_id;
    uint16_t font_weight;
    uint16_t max_lines;
    int32_t  font_size_q4;
    int32_t  max_w_q4;
    int32_t  w_q4;
    int32_t  h_q4;
    uint32_t used;
} AmMEntry;

typedef struct {
    uint32_t req_id;
    uint16_t font_id;
    uint16_t font_weight;
    int32_t  font_size_q4;
    int32_t  max_w_q4;
    uint16_t max_lines;
    uint16_t text_len;
    uint32_t text_off;        /* offset into mmq_buf */
    uint64_t hash;
    uint32_t answered;
} AmMReq;

typedef struct {
    uint16_t font_id, font_weight, max_lines;
    int32_t  font_size_q4, max_w_q4;
    const uint8_t *text;
    uint16_t text_len;
} AmMKey;

/* ========================================================================= */
/* Code slots (VM bytecode or AOT vtable)                                    */
/* ========================================================================= */

typedef struct {
    bool               loaded;
    bool               is_aot;
    bool               aot_has_render_row; /* used under AM_WASM_AOT_ONLY; fits in existing padding */
    const AmAotVTable *aot;
    uint32_t           cap_mask;
    uint64_t           schema_hash;
    const uint8_t     *desc;
    uint32_t           desc_len;
    /* VM module */
    uint8_t           *bc;           /* owned copy (app->cfg.bc_max_bytes) */
    uint32_t           bc_len;
    AmBcHeader         hdr;
    const uint8_t     *fn_table;
    const uint8_t     *code;
    AmVal             *consts;       /* const_count materialized AmVal */
    AmVal             *strs;         /* str_count headered code-arena strings */
    AmArena            str_arena;    /* AM_ARENA_CODE */
} AmCodeSlot;

/* Parsed (but not yet materialized) view of a verified AMBC module. */
typedef struct {
    AmBcHeader     hdr;
    const uint8_t *consts;
    uint32_t       str_pool_bytes;
    const uint8_t *str_entries;
    const uint8_t *str_bytes;
    const uint8_t *fn_table;
    const uint8_t *code;
    const uint8_t *desc;
    uint32_t       desc_len;
} AmBcView;

/* Load-time verifier (TOUCH 3.3). scratch_bytes bounds the string-pool
 * overlap bitmap; am_bc_verify() assumes scratch >= AM_BC_VERIFY_SCRATCH. */
int am_bc_verify_sized(const uint8_t *buf, size_t len, uint32_t host_policy_mask,
                       uint8_t *scratch, size_t scratch_bytes, AmBcView *out);
int am_bc_verify_sized_profile(uint32_t profile, const uint8_t *buf, size_t len,
                               uint32_t host_policy_mask, uint8_t *scratch,
                               size_t scratch_bytes, AmBcView *out);
int am_bc_verify(const uint8_t *buf, size_t len, uint32_t host_policy_mask,
                 uint8_t *scratch, AmBcView *out);
int am_bc_verify_profile(uint32_t profile, const uint8_t *buf, size_t len,
                         uint32_t host_policy_mask, uint8_t *scratch, AmBcView *out);
/* Copies, verifies and materializes a module into slot. */
int am_vm_load_slot(AmApp *app, AmCodeSlot *slot, const uint8_t *buf, size_t len);
/* Invokes fn_idx with argc args (exact arity) under ctx metering. */
int am_vm_invoke(AmApp *app, AmCodeSlot *slot, AmExecCtx *ctx, uint16_t fn_idx,
                 const AmVal *args, uint32_t argc, AmVal *out);

/* ========================================================================= */
/* Turn context and AmApp                                                    */
/* ========================================================================= */

typedef enum {
    AM_TURN_IDLE    = 0,
    AM_TURN_MEASURE = 1,
    AM_TURN_PATCH   = 2
} AmTurnState;

typedef enum {
    AM_TK_STEP       = 0,
    AM_TK_RELOAD     = 1,
    AM_TK_RECOVERY   = 2,
    AM_TK_QUARANTINE = 3
} AmTurnKind;

typedef struct {
    uint32_t list_id;
    int64_t  scroll_y;
    int32_t  velocity;
    uint32_t sample_seq;
    uint32_t origin_gen;
} AmStagedScroll;

typedef struct {
    uint32_t old_node_id;
    int64_t  scroll_y;
} AmStagedSv;

typedef struct {
    uint32_t field_id;
    uint32_t old_node_id;
    uint32_t rev;
    AmVal    text;            /* frame-arena string */
} AmStagedEdit;

typedef struct {
    uint8_t  kind;
    uint8_t  _pad[3];
    uint32_t id;
} AmAsyncSlot;

typedef struct {
    int32_t w, h, safe_top, safe_bot, scale;
    int32_t safe_left, safe_right, keyboard_bot;
} AmViewport;

typedef struct {
    AmTurnKind kind;
    uint64_t   token;
    bool       is_full_reset;      /* decided FULL_RESET */
    bool       want_full_reset;    /* requested before layout */
    bool       state_changed;
    bool       compacted;
    bool       tree_changed;
    bool       has_old_tree;
    uint32_t   staged_view_epoch;
    uint32_t   staged_frame_seq;
    uint32_t   staged_code_epoch;
    uint32_t   staged_code_slot;
    uint32_t   measure_env_gen;    /* turn_measure_env_gen */
    AmViewport vp;
    AmVal      staged_state;
    AmVal      view_root;          /* frame-arena view() result */
    size_t     frame_mark;         /* frame arena mark after view() */
    int64_t    fuel_mark, work_mark;
    size_t     old_watermark;
    uint32_t   staged_next_effect_id;
    uint32_t   pending_async_count;
    AmAsyncSlot pending_async[AM_PENDING_ASYNC_MAX];
    uint32_t   consumed_count;
    uint32_t   text_rev_count;
    uint32_t   scroll_ack_count;
    uint32_t   staged_scroll_count;
    uint32_t   staged_sv_count;
    uint32_t   staged_edit_count;
    uint32_t   effect_count;
    uint32_t   measure_round;
    uint32_t   measure_misses;     /* total misses this frame */
    uint32_t   next_req_id;
    uint32_t   mismatch_epoch, mismatch_seq;
    bool       record_mismatch;
    bool       is_reload;
    bool       mcache_evicted;     /* a capacity flush already ran this turn */
    uint8_t    fast_scroll_state;  /* 0=eligible, 1=blocked, 2=staged in-place */
    AmEfWriter ef;
} AmTurn;

struct AmApp {
    uint32_t        magic;
    uint32_t        host_policy_mask;
    uintptr_t       owner_tid;
    _Atomic uint32_t busy;
    bool            owns_slab;
    uint8_t        *slab;
    AmFreeFn        slab_free;               /* allocator paired with slab */
    uint32_t        gc_runs;                 /* minor + major evacuations */
    uint32_t        gc_compactions;          /* committed + speculative majors */

    /* Runtime slab tier (feat-compact-slab). cfg stays constant for the app's
     * lifetime; mcache_mask == cfg.mcache_slots - 1 is pre-derived for the
     * mcache open-addressing hot path. slab_bytes is the exact byte count
     * carved by slab_plan() at init so hosts can report tier usage. */
    AmSlabConfig    cfg;
    uint32_t        mcache_mask;
    size_t          slab_bytes;

    /* arenas & buffers */
    AmArena         frame;
    AmArena         nursery[2];
    AmArena         old_gen[2];
    AmArena         scratch;                 /* layout/reconcile scratch */
    uint8_t        *patch_buf;
    uint8_t        *effect_buf;
    uint8_t        *tree_buf[2];
    uint8_t        *mmq_buf;
    uint32_t       *fwd_frame;               /* 2 words per frame 8B slot */
    uint32_t       *fwd_nursery;             /* 2 words per nursery 8B slot */
    uint32_t       *fwd_old;                 /* 1 word per old-gen 8B slot */
    uint32_t       *fwd_code[2];             /* 2 words per code-arena 8B slot */
    uint8_t        *verify_scratch;
    uint8_t        *reload_buf;              /* AMST scratch (dev builds) */
    AmMEntry       *mcache;
    uint8_t        *mcache_pool;
    uint32_t        mcache_pool_used;
    uint32_t        mcache_count;
    uint32_t        mcache_env_gen;
    uint32_t        mcache_seed;             /* random number of the browser, for the text hash */
    AmMReq          mreqs[AM_MAX_MEASURE_BATCH];
    uint32_t        mreq_count;
    uint32_t        mmq_len;
    AmVal          *vm_regs;
    int64_t         vm_state[4U + 2U * (AM_MAX_CALL_DEPTH - 1U)]; /* am_vm_s_run: its state, then saved frames */
    AmEvRec         ev_recs[AM_MAX_EVENTS_PER_BATCH];
    AmAsyncReceipt  consumed[AM_MAX_EVENTS_PER_BATCH];
    AmTextRevReceipt text_revs[AM_MAX_EVENTS_PER_BATCH];
    AmScrollAckReceipt scroll_acks[AM_MAX_EVENTS_PER_BATCH];
    AmStagedScroll  staged_scroll[AM_MAX_EVENTS_PER_BATCH];
    AmStagedSv      staged_sv[AM_MAX_EVENTS_PER_BATCH];
    AmStagedEdit    staged_edit[AM_MAX_EVENTS_PER_BATCH];
    AmCodeSlot      code[2];

    /* committed state */
    uint32_t        code_active;
    uint32_t        state_active;
    uint32_t        old_active;
    uint32_t        tree_active;
    bool            has_tree;
    bool            force_full_reset;
    bool            unacked_effects;
    uint8_t         profile;                 /* AmProfile (occupies existing 1B pad) */
    uint32_t        committed_view_epoch;
    uint32_t        next_view_epoch;
    uint32_t        committed_code_epoch;
    uint32_t        committed_frame_seq;
    uint32_t        committed_measure_env_gen;
    AmViewport      committed_vp;
    AmVal           committed_state;
    uint32_t        next_effect_id;
    uint32_t        pending_async_count;
    AmAsyncSlot     pending_async[AM_PENDING_ASYNC_MAX];
    uint32_t        last_mismatch_epoch, last_mismatch_seq;
    bool            has_mismatch;
    uint32_t        effect_len;              /* committed AMEF length */
    uint32_t        staged_effect_len;
    uint64_t        next_token;

    /* turn */
    AmTurnState     turn_state;
    AmTurn          turn;
    AmExecCtx       ctx;
    AmAppStats      stats;
};

#define AM_APP_MAGIC 0x50414D41U /* "AMAP" */

/* ========================================================================= */
/* Kernel entrypoints (layout driver and reconcile in am_runtime.c)          */
/* ========================================================================= */

typedef struct {
    int64_t base;
    int64_t min;
    int64_t max;
    int32_t grow;
    int32_t shrink;
} AmFlexItem;

typedef struct {
    uint32_t total;
    int32_t  item_h;
    int32_t  viewport_h;
    int32_t  display_scale;
    uint16_t base_ov, max_ov;
    int32_t  velocity;
    int64_t  committed_eff;
    int64_t  committed_max_scroll;
    uint32_t committed_jump_seq;
    uint32_t req_jump_seq;
    int64_t  req_jump_target;
} AmLazyIn;

typedef struct {
    int64_t  max_scroll;
    int64_t  clamped_scroll;
    uint32_t staged_jump_seq;
    bool     gen_bumped;
    bool     new_jump;
    uint32_t vis_first, vis_end;
    uint32_t first_idx, end_idx;
    int64_t  content_h;
    int64_t  window_origin;
} AmLazyOut;

int  am_layout_run(AmApp *app);

/* Reconcile in am_reconcile_leaf_s.als (TOUCH 3.1, 4.2, 4.3). Both return the patch length or an error. */
int am_reconcile_emit(AmApp *app);
int am_reconcile_recovery(AmApp *app);

/* ========================================================================= */
/* Runtime internals (am_runtime.c / am_reload.c)                            */
/* ========================================================================= */

void am_ctx_setup(AmApp *app, AmExecCtx *ctx, AmCodeSlot *slot);
int  am_engine_init(AmApp *app, AmCodeSlot *slot, AmVal *out);
int  am_engine_update(AmApp *app, AmCodeSlot *slot, AmVal state, AmVal ev, AmVal *out);
int  am_engine_view(AmApp *app, AmCodeSlot *slot, AmVal state, AmVal *out);
int  am_engine_render_row(AmApp *app, AmCodeSlot *slot, AmVal state, uint32_t list_id,
                          uint32_t idx, AmVal *out);
int  am_engine_migrate(AmApp *app, AmCodeSlot *slot, AmVal amst, AmVal hex, AmVal *out);
bool am_engine_has_render_row(const AmCodeSlot *slot);
int  am_gc_stage_state(AmApp *app, AmVal root, AmVal *out_root);
int  am_turn_begin(AmApp *app, AmTurnKind kind);
int  am_turn_view_and_pipeline(AmApp *app, AmVal new_state, bool state_changed,
                               AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure);
void am_turn_rollback(AmApp *app);
int  am_app_guard_turn(AmApp *app);
int  am_app_enter(AmApp *app);
void am_app_leave(AmApp *app);
int  am_viewport_admit(AmApp *app, const AmEvRec *r);
int  am_insets_admit(AmApp *app, const AmEvRec *vp_rec, const AmEvRec *in_rec);
int  am_ev_to_val(AmExecCtx *ctx, const AmEvRec *r, AmVal *out);
uint32_t *am_alloc_ht32(AmArena *s, uint32_t n, uint32_t *out_cap);
int       am_index_old_lists(AmApp *app, uint8_t *ob, uint32_t **ht, uint32_t *cap);
uint32_t  am_old_list(uint8_t *ob, const uint32_t *ht, uint32_t cap, uint32_t list_id);
uint32_t *am_staged_ht_slot(AmApp *app, uint32_t **htp, uint32_t cap, int kind, uint32_t key);
int       am_staged_ht_build(AmApp *app, int kind, uint32_t **out_ht, uint32_t *out_cap);
uint32_t  am_staged_ht_find(const AmApp *app, const uint32_t *ht, uint32_t cap, int kind, uint32_t key);

#ifndef ALIEN_TOUCH_RELEASE
/* Mutual HMAC-SHA256 reload handshake (TOUCH 5.3). */
#define AM_RELOAD_NONCE_BYTES 16U
#define AM_RELOAD_KEY_BYTES   32U
#define AM_RELOAD_REQ_HDR     (16U + 8U + 4U + 32U)

typedef struct {
    uint8_t  key[AM_RELOAD_KEY_BYTES];
    uint8_t  nonce_h[AM_RELOAD_NONCE_BYTES];
    uint64_t last_reload_seq;
    bool     challenge_open;
} AmReloadAuth;

#ifndef __wasm__
void am_reload_auth_init(AmReloadAuth *auth, const uint8_t key[AM_RELOAD_KEY_BYTES]);
void am_reload_challenge(AmReloadAuth *auth, const uint8_t nonce_h[AM_RELOAD_NONCE_BYTES]);
void am_reload_client_mac(const uint8_t key[AM_RELOAD_KEY_BYTES],
                          const uint8_t nonce_h[16], const uint8_t nonce_c[16],
                          uint64_t reload_seq, const uint8_t *ambc, uint32_t ambc_len,
                          uint8_t out_mac[32]);
void am_reload_host_mac(const uint8_t key[AM_RELOAD_KEY_BYTES],
                        const uint8_t nonce_h[16], const uint8_t nonce_c[16],
                        uint64_t reload_seq, int32_t status, uint8_t out_mac[32]);
/* Validates the pre-body header against the 4 MiB cap (before reading body). */
int am_reload_check_prebody(const uint8_t *hdr, size_t hdr_len, uint32_t *out_ambc_len);
int am_reload_verify_request(AmReloadAuth *auth, const uint8_t *req, size_t req_len,
                             const uint8_t **out_ambc, uint32_t *out_len,
                             uint64_t *out_seq, uint8_t out_nonce_c[16]);
int am_app_hot_reload_authenticated(AmApp *app, AmReloadAuth *auth,
                                    const uint8_t *req, size_t req_len,
                                    const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                                    AmPatchEnvelope *out_patch,
                                    AmMeasureEnvelope *out_measure,
                                    uint8_t out_host_mac[32]);
#endif

/* Development-only AMDP, state migration and gesture tape APIs.
 * Reload reports and tapes are caller-owned. Release builds omit these symbols. */

/* Applies an AMDP v1 patch and checks both digests. Inputs must be stable and disjoint from output. */
int am_bc_apply_delta(const uint8_t *base, size_t len, const uint8_t *patch, size_t patch_len,
                      uint8_t *out, size_t cap, size_t *out_len);
/* Rebuilds an unverified target. Load it before any other use or verify with am_bc_verify_profile.
 * Replace the saved base only after the reload has committed. The same input rules apply. */
int am_bc_apply_delta_unverified(const uint8_t *base, size_t len, const uint8_t *patch, size_t patch_len,
                                 uint8_t *out, size_t cap, size_t *out_len);

#define AM_RELOAD_FLAG_DIFF         (1U << 0)
#define AM_RELOAD_FLAG_AUTO_MIGRATE (1U << 1)
#define AM_RELOAD_FLAG_FORCE_RESET  (1U << 2)

#define AM_RELOAD_MODE_SAME_SCHEMA      0U
#define AM_RELOAD_MODE_AUTO_MIGRATED    1U
#define AM_RELOAD_MODE_EXPLICIT_MIGRATE 2U
#define AM_RELOAD_MODE_RESET            3U

typedef struct AmLiveReloadReport {
    uint32_t mode;             /* one of AM_RELOAD_MODE_* */
    uint32_t fields_preserved; /* leaf-value matches during structural migrate */
    uint32_t fields_defaulted; /* fields taken from init()'s default */
    uint32_t was_full_reset;   /* 1 iff the emitted patch had AMBP_FLAG_FULL_RESET */
} AmLiveReloadReport;

/* Flagged hot reload dispatch used by the dev live-reload server. flags is
 * a bitmask of AM_RELOAD_FLAG_*; out_report is optional (may be NULL), all 0
 * if this call fails. Only AM_RELOAD_FLAG_FORCE_RESET drops the State: a
 * migration short of memory, work or levels returns AM_ERR_OOM, AM_ERR_FUEL
 * or AM_ERR_STATE_TOO_LARGE and leaves the app as it was. */
int am_app_hot_reload_live(AmApp *app, const uint8_t *ambc, size_t len,
                           const uint8_t *opt_viewport_amev, size_t opt_vp_len,
                           uint32_t flags,
                           AmPatchEnvelope *out_patch,
                           AmMeasureEnvelope *out_measure,
                           AmLiveReloadReport *out_report);

#define AM_DEV_TAPE_MAX_TURNS 64U
#define AM_DEV_TAPE_BUF_BYTES 65536U

/* Caller-owned gesture tape. Holds one checkpoint (encoded AMST + descriptor)
 * and a ring of recorded AMEV turns so the dev server can replay historical
 * gestures against an edited update(). Never embedded in AmApp (zero slab
 * bloat). */
typedef struct AmDevTape {
    uint8_t  ckpt_amst[65536];
    uint32_t ckpt_len;
    uint64_t ckpt_schema_hash;
    uint8_t  ckpt_desc[AM_SCHEMA_MAX_BYTES];
    uint32_t ckpt_desc_len;
    bool     has_ckpt;
    uint8_t  ev_buf[AM_DEV_TAPE_BUF_BYTES];
    uint32_t ev_off[AM_DEV_TAPE_MAX_TURNS];
    uint32_t ev_len[AM_DEV_TAPE_MAX_TURNS];
    uint32_t turn_count;
    uint32_t ev_used;
} AmDevTape;

typedef struct AmTapeReplayReport {
    uint32_t turns_replayed;
    int32_t  failed_turn_idx; /* -1 if no recorded turn failed */
    AmLiveReloadReport reload; /* all 0 if the call fails */
} AmTapeReplayReport;

void am_dev_tape_init(AmDevTape *tape);
int  am_dev_tape_checkpoint(AmDevTape *tape, AmApp *app);
int  am_dev_tape_record(AmDevTape *tape, const uint8_t *amev, size_t len);
/* Replays `tape` against `ambc`: starts from the checkpoint AMST (auto-
 * migrating when AM_RELOAD_FLAG_AUTO_MIGRATE is set), runs every recorded
 * AMEV turn through the NEW update() (each turn with a fresh per-turn fuel
 * and work budget, as it ran live), and emits the final differential AMBP
 * patch (or MEASURE_PENDING). On any trap the app is restored to its exact
 * prior committed state / code / tree and out_report->failed_turn_idx names
 * the offending turn. */
int  am_dev_tape_replay_reload(AmApp *app, const AmDevTape *tape,
                               const uint8_t *ambc, size_t len,
                               uint32_t flags,
                               AmPatchEnvelope *out_patch,
                               AmMeasureEnvelope *out_measure,
                               AmTapeReplayReport *out_report);
#endif

#ifndef AM_CORE_LEAF_HIDDEN
#if defined(__GNUC__) || defined(__clang__)
#define AM_CORE_LEAF_HIDDEN __attribute__((visibility("hidden")))
#else
#define AM_CORE_LEAF_HIDDEN
#endif
#endif

/* Private dev ABI. test_reload_leaf_s checks leaf prototypes and the C plan size and cursor. */
#ifndef ALIEN_TOUCH_RELEASE
enum { AM_RELOAD_PLAN_WORDS = 18, AM_RELOAD_PLAN_POS = 14 };
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_base(const uint8_t *blob, int64_t len, uint32_t *layout);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_finish(const uint8_t *patch, int64_t patch_len, const uint8_t *base,
                                              int64_t base_len, uint32_t *plan, int64_t cap);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_schema_hex(uint8_t *out, int64_t hash);
AM_CORE_LEAF_HIDDEN int am_bc_rebuild_delta(const uint8_t *base, size_t len, const uint8_t *patch,
                                           size_t patch_len, uint8_t *out, size_t cap, size_t *out_len, bool check_target);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_next(const uint8_t *p, int64_t len, uint32_t *plan);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_emit(uint8_t *out, int64_t out_len, const uint8_t *base, int64_t base_len,
                                             const uint8_t *p, int64_t len, const uint32_t *plan);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_hash(const uint8_t *s, int64_t len);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_skip_name(const uint8_t *d, int64_t len, int64_t pos);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_skip_texpr(const uint8_t *d, int64_t len, int64_t pos);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_name_eq(const uint8_t *d, int64_t len, int64_t pos,
                                                const uint8_t *nm, int64_t nm_len);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_ctor(const uint8_t *d, int64_t len, int64_t pos, const uint8_t *nm,
                                             int64_t nm_len, const uint8_t *hs, int64_t types);
AM_CORE_LEAF_HIDDEN int64_t am_reload_s_heights(const uint8_t *d, int64_t len, const uint32_t *types_off,
                                                uint8_t *hs, int64_t types, const uint8_t *nm, int64_t nm_len);
#endif

#ifndef __wasm__
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_core_leaf_s requires a little-endian target"
#endif
AM_CORE_LEAF_HIDDEN int64_t am_core_s_rd_le(const uint8_t *b, int64_t off, int64_t w);
AM_CORE_LEAF_HIDDEN int64_t am_core_s_wr_le(uint8_t *b, int64_t off, int64_t val, int64_t w);
AM_CORE_LEAF_HIDDEN int64_t am_core_s_utf8_at(const uint8_t *s, int64_t off, int64_t slen);
AM_CORE_LEAF_HIDDEN int64_t am_core_s_prop_i32_valid(int64_t prop_id, int64_t val);
AM_CORE_LEAF_HIDDEN int64_t am_core_s_ambp_present(const uint8_t *buf, int64_t poff, int64_t rem, uint32_t *op_out, int64_t *out_need);
AM_CORE_LEAF_HIDDEN int64_t am_core_s_ambp_list_win(const uint8_t *buf, int64_t poff, uint32_t *op_out);
AM_CORE_LEAF_HIDDEN int64_t am_core_s_ambp_next_op(const uint8_t *buf, int64_t blen, int64_t profile, int64_t *pos_io, uint32_t *op_out);
AM_CORE_LEAF_HIDDEN int64_t am_core_s_wire_op(uint8_t *buf, int64_t cap, int64_t mode, int64_t *meta, const uint8_t *str_p, int64_t str_len);
AM_CORE_LEAF_HIDDEN int64_t am_core_s_i59_op(int64_t op_id, int64_t av, int64_t bv, int64_t cv, int64_t *out_val);
#endif

#ifdef __cplusplus
}
#endif

/* Pins am_rt_leaf_s.als structs and shared leaf constants to C for the target, field by field (offset, width and size).
 * AM_VM_FIELDS is the offset count emitted by `alien --alien-s --emit-header <path> --emit-struct-defs`
 * for am_rt_leaf_s.als, so no field of the leaf can lack its pin.
 * -O1..-O3 is required so the optimizer eliminates non-matching am_vm_pin_mismatch calls:
 *   clang -ffreestanding -std=c11 -O2 -Wno-unused-function -DAM_VM_PINS -DAM_VM_FIELDS=<n> \
 *     -include <path> -Iext/touch/core -S -o /dev/null -x c ext/touch/core/am_runtime.h */
#ifdef AM_VM_PINS
enum { AM_FIRST_PIN = __COUNTER__ };
#define PIN(T, f, G, g) _Static_assert(offsetof(T, f) == G##_OFF_##g && sizeof(((T *)0)->f) == sizeof(((G *)0)->g) && \
                                       __COUNTER__ > AM_FIRST_PIN, #T "." #f);
#define SIZE(T, G) _Static_assert(sizeof(T) == G##_SIZEOF && sizeof(T) == sizeof(G), #T);
SIZE(size_t, amword) _Static_assert(amword_OFF_at == 0 && sizeof(void *) == amword_SIZEOF, "AmWord");
#define F(f) PIN(AmExecCtx, f, amexecctx, f)
SIZE(AmExecCtx, amexecctx) F(app) F(arena) F(spaces) F(nspaces) F(depth) F(fuel) F(work) F(cap_mask) F(trap) F(code_slot)
#undef F
#define F(f) PIN(AmArena, f, amarena, f)
SIZE(AmArena, amarena) F(base) F(cap) F(used) F(arena_id)
#undef F
#define F(f) PIN(AmSlabConfig, f, amslabconfig, f)
SIZE(AmSlabConfig, amslabconfig) F(frame_arena_bytes) F(state_nursery_bytes) F(old_gen_bytes) F(layout_scratch_bytes)
F(patch_buf_bytes) F(effect_buf_bytes) F(tree_snapshot_bytes) F(mmq_buf_bytes) F(mcache_slots) F(mcache_max_entries)
F(mcache_pool_bytes) F(reload_amst_bytes) F(bc_max_bytes) F(bc_max_consts) F(bc_max_strs) F(code_str_arena_bytes)
F(bc_verify_scratch_bytes)
#undef F
#define F(f) PIN(AmCodeSlot, f, amcodeslot, f)
SIZE(AmCodeSlot, amcodeslot) F(loaded) F(is_aot) F(aot_has_render_row) F(aot) F(cap_mask) F(schema_hash) F(desc) F(desc_len)
F(bc) F(bc_len) F(hdr) F(fn_table) F(code) F(consts) F(strs) F(str_arena)
#undef F
#define F(f) PIN(AmApp, f, amapp, f)
F(magic) F(host_policy_mask) F(owner_tid) F(busy) F(owns_slab) F(slab) F(slab_free) F(gc_runs) F(gc_compactions) F(cfg)
F(mcache_mask) F(slab_bytes) F(frame) F(nursery) F(old_gen) F(scratch) F(patch_buf) F(effect_buf) F(tree_buf) F(mmq_buf)
F(fwd_frame) F(fwd_nursery) F(fwd_old) F(fwd_code) F(verify_scratch) F(reload_buf) F(mcache) F(mcache_pool)
F(mcache_pool_used) F(mcache_count) F(mcache_env_gen) F(mreqs) F(mreq_count) F(mmq_len) F(vm_regs) F(vm_state) F(ev_recs)
F(consumed) F(text_revs) F(scroll_acks) F(staged_scroll) F(staged_sv) F(staged_edit) F(code) F(code_active) F(state_active)
F(old_active) F(tree_active) F(has_tree) F(force_full_reset) F(unacked_effects) F(profile)
#undef F
#define F(f) PIN(AmVNodeObj, f, amvnodeobj, f)
SIZE(AmVNodeObj, amvnodeobj) F(hdr) F(kind) F(prop_count) F(bind_count) F(flags) F(child_count) F(key) F(field_id) F(list_id)
F(lazy_total_items) F(lazy_item_h_q4) F(lazy_base_overscan) F(lazy_max_overscan) F(scroll_target_y_q4) F(scroll_jump_seq)
PIN(AmVNodeObj, _pad1, amvnodeobj, pad1) F(style) F(props) F(binds) F(children)
#undef F
#undef SIZE
#undef PIN
_Static_assert(__COUNTER__ - AM_FIRST_PIN == AM_VM_FIELDS, "a field of the leaf has no pin");

/* Records without pointers, which the leaves read and write as words, and the AMBC header. */
#define AT(T, f, o, W) (offsetof(T, f) == (o) && _Generic(((T *)0)->f, W: 1, default: 0))
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && sizeof(bool) == 1U && sizeof(AmObjHdr) == 8U && AT(AmObjHdr, kind_tag, 0, uint8_t) &&
    AT(AmObjHdr, arena_id, 1, uint8_t) && AT(AmObjHdr, flags, 2, uint16_t) && AT(AmObjHdr, payload_len, 4, uint32_t) &&
    sizeof(AmPairObj) == 24U && AT(AmPairObj, car, 8, AmVal) && AT(AmPairObj, cdr, 16, AmVal) && sizeof(AmStructObj) == 16U &&
    AT(AmStructObj, type_tag, 8, uint32_t) && AT(AmStructObj, field_count, 12, uint32_t) && sizeof(AmPropEntry) == 16U &&
    AT(AmPropEntry, prop_id, 0, uint16_t) && AT(AmPropEntry, is_str, 2, uint8_t) && AT(AmPropEntry, i32_val, 4, int32_t) &&
    AT(AmPropEntry, str_val, 8, AmVal) && sizeof(AmBindEntry) == 8U && AT(AmBindEntry, ev_kind, 0, uint8_t) &&
    AT(AmBindEntry, handler_id, 4, uint32_t), "objects and node records");
#define I(f, o) AT(AmLayoutStyle, f, o, int32_t)
#define B(f, o) AT(AmLayoutStyle, f, o, uint8_t)
_Static_assert(sizeof(AmLayoutStyle) == 60U && I(w_q4, 0) && I(h_q4, 4) && I(min_w_q4, 8) && I(max_w_q4, 12) && I(min_h_q4, 16) &&
    I(max_h_q4, 20) && I(pad_top_q4, 24) && I(pad_right_q4, 28) && I(pad_bot_q4, 32) && I(pad_left_q4, 36) && I(gap_q4, 40) &&
    I(flex_grow, 44) && I(flex_shrink, 48) && I(flex_basis_q4, 52) && B(align_items, 56) && B(justify, 57) && B(align_self, 58) &&
    B(layout_flags, 59), "AmLayoutStyle");
#undef B
#undef I
#define H(f, o, W) AT(AmBcHeader, f, o, W)
_Static_assert(sizeof(AmBcHeader) == 48U && H(magic, 0, uint32_t) && H(version, 4, uint16_t) && H(flags, 6, uint16_t) &&
    H(total_bytes, 8, uint32_t) && H(cap_mask, 12, uint32_t) && H(schema_hash, 16, uint64_t) && H(const_count, 24, uint32_t) &&
    H(str_count, 28, uint32_t) && H(fn_count, 32, uint16_t) && H(entry_init, 34, uint16_t) && H(entry_update, 36, uint16_t) &&
    H(entry_view, 38, uint16_t) && H(entry_migrate, 40, uint16_t) && H(entry_render_row, 42, uint16_t) &&
    H(code_words, 44, uint32_t), "AMBC header");
#undef H
#undef AT
_Static_assert(AM_MAGIC_AMBC == 0x43424d41U && AM_PROTO_VERSION == 1 && AM_BC_ENTRY_ABSENT == 65535 && AM_BC_MAX_ARITY == 16 &&
    AM_BC_MAX_LOCALS == 64 && AM_BC_MAX_BYTES == 4194304 && AM_BC_MAX_CONSTS == 65536 && AM_BC_MAX_STRS == 65536 &&
    AM_BC_MAX_STR_POOL == 2097152 && AM_BC_VERIFY_SCRATCH == 262144 && AM_BC_MAX_FNS == 4096 && AM_BC_MAX_CODE_WORDS == 524288 &&
    AM_AMBC_HDR_SIZE == 48 && AM_BC_CONST_WIRE_SIZE == 12 && AM_BC_STR_ENT_WIRE_SIZE == 8 && AM_BC_FN_ENT_WIRE_SIZE == 12 &&
    AM_BC_SHA256_BYTES == 32 && AM_AMBC_HDR_SIZE + AM_BC_SHA256_BYTES == 80 && AM_BC_MAX_CONSTS * AM_BC_CONST_WIRE_SIZE == 786432 &&
    AM_CONST_I59 == 1 && AM_CONST_STR == 2 && AM_CONST_IMM == 3 && AM_BC_IMM_NIL == 0 && AM_BC_IMM_FALSE == 1 &&
    AM_BC_IMM_TRUE == 2 && AM_I_MOB_MIN == -(INT64_C(1) << 58) && AM_I_MOB_MAX == (INT64_C(1) << 58) - 1 &&
    AM_VM_REG_WORDS >= AM_MAX_CALL_DEPTH * AM_BC_MAX_LOCALS + 2U, "AMBC limits");
_Static_assert(offsetof(AmArena, base) == 0 && offsetof(AmArena, cap) == sizeof(size_t) &&
    offsetof(AmArena, used) == 2U * sizeof(size_t) && offsetof(AmArena, arena_id) == 3U * sizeof(size_t) &&
    offsetof(AmCodeSlot, loaded) == 0 && offsetof(AmCodeSlot, is_aot) == 1 && (offsetof(AmCodeSlot, strs) % sizeof(size_t)) == 0 &&
    ((offsetof(AmApp, cfg) + offsetof(AmSlabConfig, bc_max_strs)) & 3U) == 0 &&
    ((offsetof(AmApp, cfg) + offsetof(AmSlabConfig, code_str_arena_bytes)) & 3U) == 0 && (offsetof(AmApp, profile) & 3U) == 3U &&
    offsetof(AmVNodeObj, kind) == 8 && offsetof(AmVNodeObj, key) == 16 && offsetof(AmVNodeObj, field_id) == 24 &&
    offsetof(AmVNodeObj, list_id) == 28 && offsetof(AmVNodeObj, lazy_total_items) == 32 && offsetof(AmVNodeObj, lazy_item_h_q4) == 36 &&
    offsetof(AmVNodeObj, lazy_base_overscan) == 40 && offsetof(AmVNodeObj, lazy_max_overscan) == 42 &&
    offsetof(AmVNodeObj, scroll_target_y_q4) == 48 && offsetof(AmVNodeObj, scroll_jump_seq) == 56 && offsetof(AmVNodeObj, style) == 64 &&
    offsetof(AmVNodeObj, props) == (sizeof(void *) == 4 ? 124U : 128U) &&
    offsetof(AmVNodeObj, binds) == offsetof(AmVNodeObj, props) + sizeof(void *) &&
    offsetof(AmVNodeObj, children) == offsetof(AmVNodeObj, props) + 2U * sizeof(void *), "word-indexed field slots");
_Static_assert(AM_TAG_MASK == 7 && AM_TAG_FIXNUM == 0 && AM_TAG_IMM == 1 && AM_TAG_STR == 2 && AM_TAG_VEC == 3 && AM_TAG_STRUCT == 4 &&
    AM_TAG_VNODE == 5 && AM_TAG_PAIR == 6 && AM_NIL == 1 && AM_FALSE == 9 && AM_TRUE == 17 && AM_OBJ_FLAG_FROZEN == 1 &&
    AM_ARENA_FRAME == 0 && AM_ARENA_STATE_0 == 1 &&
    AM_ARENA_STATE_1 == 2 && AM_ARENA_OLD_0 == 3 && AM_ARENA_OLD_1 == 4 && AM_ARENA_CODE == 5 && AM_ARENA_COUNT == 6 &&
    AM_CTX_MAX_SPACES == 8 && AM_MAX_CALL_DEPTH == 256 && AM_STR_MAX_BYTES == 65535 && AM_USER_TYPE_ID_MAX == 0x7000 &&
    AM_EVENT_TYPE_ID == 0x7D00 && AM_EVENT_FIELD_COUNT == 8 && AM_EFFECT_TYPE_ID == 0x7E00 && AM_AMST_TYPE_ID == 0x7F00 &&
    AM_OK == 0 && AM_ERR_INVALID == -1 && AM_ERR_OVERFLOW == -2 && AM_ERR_DIV_ZERO == -3 && AM_ERR_SHIFT == -4 && AM_ERR_FUEL == -5 &&
    AM_ERR_STACK == -6 && AM_ERR_OOM == -7 && AM_ERR_VERIFY == -22 && AM_ERR_CAP_DENIED == -23 && AM_ERR_UTF8 == -24 &&
    AM_CAP_NONE == 0 && AM_CAP_TIMER == 1 && AM_CAP_LOG == 2 && AM_CAP_HAPTIC == 4 && AM_CAP_NET == 8 && AM_CAP_STORAGE == 16 &&
    AM_CAP_NATIVE == 32 && AM_EFF_TIMER == 1 && AM_EFF_LOG == 2 && AM_EFF_HAPTIC == 3 && AM_EFF_HTTP == 4 && AM_EFF_STORAGE == 5 &&
    AM_EFF_NATIVE == 6 && AM_NATIVE_EFF_SVC_MAX == 64 && AM_NATIVE_EFF_BODY_MAX == 8192, "values, statuses and effects");
_Static_assert(AM_PROFILE_LEGACY_V1 == 0 && AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2 && AM_PROFILE_MAX == 2 &&
    AM_VIEW_BOX == 0 && AM_VIEW_VSTACK == 1 && AM_VIEW_HSTACK == 2 && AM_VIEW_ZSTACK == 3 && AM_VIEW_TEXT == 4 && AM_VIEW_BUTTON == 5 &&
    AM_VIEW_TEXT_FIELD == 6 && AM_VIEW_IMAGE == 7 && AM_VIEW_SCROLL_VIEW == 8 && AM_VIEW_LAZY_LIST == 9 && AM_VIEW_TOGGLE == 10 &&
    AM_VIEW_SPACER == 11 && AM_VIEW_KIND_COUNT == 12 && AM_VIEW_NATIVE == 12 && AM_VIEW_KIND_COUNT_UI == 13 &&
    AM_EV_VIEWPORT == 1 && AM_EV_TAP == 2 && AM_EV_LONG_PRESS == 3 && AM_EV_TEXT_CHANGE == 4 && AM_EV_TOGGLE == 5 &&
    AM_EV_SCROLL == 6 && AM_EV_NAV_POP == 7 && AM_EV_TIMER == 8 && AM_EV_EFFECT_RESULT == 9 && AM_EV_KIND_MAX == 9 &&
    AM_EV_SWIPE == 11 && AM_EV_REFRESH == 12 && AM_EV_INSETS == 13 && AM_EV_DEEP_LINK == 14 && AM_EV_KIND_MAX_WAVE3 == 14 &&
    AM_EV_PINCH == 15 && AM_EV_PAN == 16 && AM_EV_DOUBLE_TAP == 17 && AM_EV_NATIVE_EVENT == 18 && AM_EV_KIND_MAX_UI == 18 &&
    AM_EV_LIFECYCLE == 19 && (((1U << AM_EV_TAP) | (1U << AM_EV_LONG_PRESS) | (1U << AM_EV_TEXT_CHANGE) | (1U << AM_EV_TOGGLE) |
    (1U << AM_EV_SCROLL)) == 0x7CU) && ((0x7CU | (1U << AM_EV_SWIPE) | (1U << AM_EV_REFRESH)) == 0x187CU) &&
    ((0x187CU | (1U << AM_EV_PINCH) | (1U << AM_EV_PAN) | (1U << AM_EV_DOUBLE_TAP)) == 0x3987CU) &&
    ((0x3987CU | (1U << AM_EV_NATIVE_EVENT)) == 0x7987CU), "profiles, views and events");
_Static_assert(AM_PROP_BG_RGBA == 1 && AM_PROP_FG_RGBA == 2 && AM_PROP_FONT_SIZE_Q4 == 3 && AM_PROP_FONT_WEIGHT == 4 &&
    AM_PROP_RADIUS_Q4 == 5 && AM_PROP_BORDER_W_Q4 == 6 && AM_PROP_BORDER_RGBA == 7 && AM_PROP_OPACITY_Q8 == 8 && AM_PROP_Z_INDEX == 9 &&
    AM_PROP_CHECKED == 10 && AM_PROP_ENABLED == 11 && AM_PROP_CLIP == 12 && AM_PROP_TEXT_REV == 13 && AM_PROP_MAX_LINES == 14 &&
    AM_PROP_TEXT_ALIGN == 15 && AM_PROP_FIELD_ID == 16 && AM_PROP_SCROLL_CONTENT_H == 17 && AM_PROP_IMAGE_FIT == 18 &&
    AM_PROP_IMAGE_ASPECT_Q4 == 19 && AM_PROP_REFRESHING == 20 && AM_PROP_NAV_TRANSITION == 21 && AM_PROP_A11Y_TRAITS == 22 &&
    AM_PROP_SCALE_Q8 == 23 && AM_PROP_TRANSLATE_X_Q4 == 24 && AM_PROP_TRANSLATE_Y_Q4 == 25 && AM_PROP_ROTATE_Q4 == 26 &&
    AM_PROP_ANIM_DURATION_MS == 27 && AM_PROP_ANIM_CURVE == 28 && AM_PROP_SHEET_DETENT == 29 && AM_PROP_INPUT_TYPE == 30 &&
    AM_PROP_RETURN_KEY == 31 && AM_PROP_FOCUSED == 32 && AM_PROP_TEXT == 100 && AM_PROP_PLACEHOLDER == 101 && AM_PROP_ASSET_ID == 102 &&
    AM_PROP_A11Y_LABEL == 103 && AM_PROP_A11Y_ROLE == 104 && AM_PROP_TEST_ID == 105 && AM_PROP_IMAGE_URI == 106 &&
    AM_PROP_IMAGE_PLACEHOLDER == 107 && AM_PROP_NATIVE_KIND == 108 && AM_PROP_NATIVE_CONFIG == 109 && AM_NATIVE_KIND_MAX_BYTES == 64 &&
    AM_NATIVE_CONFIG_MAX_BYTES == 8192 && AM_ANIM_CURVE_LINEAR == 0 && AM_ANIM_CURVE_EASE_IN_OUT == 1 &&
    AM_ANIM_CURVE_SPRING_SNAPPY == 2 && AM_ANIM_CURVE_SPRING_BOUNCY == 3 && AM_SHEET_DETENT_LARGE == 0 && AM_SHEET_DETENT_MEDIUM == 1 &&
    AM_SHEET_DETENT_MEDIUM_AND_LARGE == 2 && AM_INPUT_TEXT == 0 && AM_INPUT_EMAIL == 1 && AM_INPUT_NUMBER == 2 &&
    AM_INPUT_SEARCH == 3 && AM_INPUT_PASSWORD == 4 && AM_RETURN_DEFAULT == 0 && AM_RETURN_DONE == 1 && AM_RETURN_NEXT == 2 &&
    AM_RETURN_SEARCH == 3 && AM_RETURN_SEND == 4 && ((((UINT64_C(1) << (AM_PROP_SCROLL_CONTENT_H + 1)) - 2U) &
    ~((UINT64_C(1) << AM_PROP_TEXT_REV) | (UINT64_C(1) << AM_PROP_SCROLL_CONTENT_H))) |
    (((UINT64_C(1) << (AM_PROP_TEST_ID - AM_PROP_TEXT + 1)) - 1U) << 40)) == UINT64_C(0x3f000001dffe) &&
    ((((UINT64_C(1) << (AM_PROP_A11Y_TRAITS + 1)) - 2U) & ~((UINT64_C(1) << AM_PROP_TEXT_REV) |
    (UINT64_C(1) << AM_PROP_SCROLL_CONTENT_H))) | (((UINT64_C(1) << (AM_PROP_IMAGE_PLACEHOLDER - AM_PROP_TEXT + 1)) - 1U) << 40)) ==
    UINT64_C(0xff00007ddffe) && ((((UINT64_C(1) << (AM_PROP_FOCUSED + 1)) - 2U) & ~((UINT64_C(1) << AM_PROP_TEXT_REV) |
    (UINT64_C(1) << AM_PROP_SCROLL_CONTENT_H))) | (((UINT64_C(1) << (AM_PROP_NATIVE_CONFIG - AM_PROP_TEXT + 1)) - 1U) << 40)) ==
    UINT64_C(0x3ff01fffddffe), "property ids and enums");
_Static_assert(AM_VN_ARG_KIND == 0 && AM_VN_ARG_KEY == 1 && AM_VN_ARG_PROPS == 2 && AM_VN_ARG_BINDS == 3 && AM_VN_ARG_CHILDREN == 4 &&
    AM_VN_ARG_STYLE == 5 && AM_VN_ARG_EXTRA == 6 && AM_VN_ARGC_MIN == 2 && AM_VN_ARGC_MAX == 7 && AM_VN_STYLE_FIELDS == 17 &&
    AM_VN_STYLE_FIELDS_V2 == 18 && AM_VN_FLAG_HAS_JUMP == 1 && AM_MAX_CHILDREN == 65536 && AM_MAX_LAZY_TOTAL == 16777216 &&
    AM_LAZY_ITEM_H_MIN == 16 && AM_LAZY_ITEM_H_MAX == 65536 && AM_LAZY_OVERSCAN_MAX == 64 && AM_Q4_UNIT == 16 &&
    AM_Q4_COORD_MIN == -536870912 && AM_Q4_COORD_MAX == 536870911 && AM_FLEX_WEIGHT_MAX == 4096 && AM_ALIGN_START == 0 &&
    AM_ALIGN_CENTER == 1 && AM_ALIGN_END == 2 && AM_ALIGN_STRETCH == 3 && AM_JUSTIFY_START == 0 && AM_JUSTIFY_CENTER == 1 &&
    AM_JUSTIFY_END == 2 && AM_JUSTIFY_BETWEEN == 3 && AM_JUSTIFY_AROUND == 4 && AM_JUSTIFY_EVENLY == 5, "node and style limits");
#define AM_SH4(id, b) (((id) >= (b) && (id) < (b) + 16) ? (((id) - (b)) * 4) : 0)
#define AM_LF_LO(id) ((((UINT64_C(0x10286) >> (id)) & 1U) != 0U || (id) == 13) ? INT32_MIN : ((id) == 3 || (id) == 23) ? 16 : \
    ((id) == 4) ? 100 : ((id) == 26) ? -5760 : (((id) | 1) == 25) ? -536870912 : 0)
#define AM_LF_HI(id) ((((UINT64_C(0x10286) >> (id)) & 1U) != 0U || (id) == 13) ? INT32_MAX : ((id) == 3 || (id) == 23) ? 4096 : \
    ((id) == 4) ? 900 : ((id) == 26) ? 5760 : (((id) | 1) == 25 || (id) == 5 || (id) == 6 || (id) == 17) ? 536870911 : \
    ((id) == 8) ? 255 : ((id) == 14) ? 65535 : ((id) == 19) ? 256 : ((id) == 27) ? 10000 : \
    ((id) < 28) ? (int32_t)((UINT64_C(0x7210200200111) >> AM_SH4(id, 10)) & 15U) : (int32_t)((0x14423U >> AM_SH4(id, 28)) & 15U))
__attribute__((error("static assertion failed: am_protocol.h predicate or range drifted from am_rt_leaf_s.als")))
void am_vm_pin_mismatch(void);
void am_vm_check_predicates(void);
void am_vm_check_predicates(void) {
    if (am_prop_i32_valid(0, 0) || am_prop_i32_valid(33, 0)) am_vm_pin_mismatch();
    #pragma clang loop unroll(full)
    for (uint16_t id = 1; id <= 32; ++id) {
        int32_t lo = AM_LF_LO(id), hi = AM_LF_HI(id);
        if (!am_prop_i32_valid(id, lo) || !am_prop_i32_valid(id, hi) ||
            (lo != INT32_MIN && am_prop_i32_valid(id, lo - 1)) ||
            (hi != INT32_MAX && am_prop_i32_valid(id, hi + 1))) am_vm_pin_mismatch();
    }
    #pragma clang loop unroll(full)
    for (uint32_t p = 0; p <= 3; ++p) {
        uint64_t ids = p == 2 ? UINT64_C(0x3ff01fffddffe) : p == 1 ? UINT64_C(0xff00007ddffe) : UINT64_C(0x3f000001dffe);
        if (am_profile_valid(p) != (p <= 2) || am_profile_cap_mask(p) != (p <= 1 ? 0x1FU : p == 2 ? 0x3FU : 0U) ||
            am_profile_view_count(p) != (p <= 1 ? 12U : p == 2 ? 13U : 0U)) am_vm_pin_mismatch();
        #pragma clang loop unroll(full)
        for (uint32_t k = 0; k <= 14; ++k) {
            bool vok = p <= 2 && k < (p == 2 ? 13U : 12U);
            if (am_profile_view_admitted(p, k) != vok) am_vm_pin_mismatch();
            uint32_t evs = p == 0 ? 0x7CU : p == 1 ? 0x187CU : k == 12 ? 0x7987CU : 0x3987CU;
            #pragma clang loop unroll(full)
            for (uint32_t ev = 0; ev <= 20; ++ev)
                if (am_profile_event_bindable(p, k, ev) != (vok && ((evs >> ev) & 1U) != 0U)) am_vm_pin_mismatch();
        }
        #pragma clang loop unroll(full)
        for (uint32_t eff = 0; eff <= 7; ++eff)
            if (am_profile_effect_admitted(p, eff) != (p <= 2 && eff >= 1U && eff <= (p == 2 ? 6U : 5U))) am_vm_pin_mismatch();
        #pragma clang loop unroll(full)
        for (uint16_t id = 0; id <= 34; ++id)
            if (am_profile_prop_i32_admitted(p, id) !=
                (p <= 2 && ((id <= 32 && ((ids >> id) & 1U) != 0U) || id == 13 || id == 17))) am_vm_pin_mismatch();
        #pragma clang loop unroll(full)
        for (uint16_t id = 98; id <= 112; ++id)
            if (am_profile_prop_str_admitted(p, id) !=
                (p <= 2 && id >= 100 && id <= 109 && ((ids >> (id - 60)) & 1U) != 0U)) am_vm_pin_mismatch();
    }
}
#undef AM_LF_HI
#undef AM_LF_LO
#undef AM_SH4
#endif /* AM_VM_PINS */

#endif /* ALIEN_TOUCH_RUNTIME_H */
