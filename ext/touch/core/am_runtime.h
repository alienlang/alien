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

#include "am_arena.h"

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

typedef void *(*AmAllocFn)(size_t bytes);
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
/* Codec (am_codec.c)                                                        */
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

void am_pw_begin(AmPw *w, uint8_t *buf, uint32_t cap, bool count_only);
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
void am_pw_frame(AmPw *w, uint32_t id, int32_t x, int32_t y, int32_t wq, int32_t hq);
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
/* Kernel entrypoints (am_layout.c / am_reconcile.c)                         */
/* ========================================================================= */

typedef struct {
    int64_t base;
    int64_t min;
    int64_t max;
    int32_t grow;
    int32_t shrink;
} AmFlexItem;

/* Exact frozen integer Flexbox main-axis resolution (TOUCH 4.1). */
int am_flex_resolve(const AmFlexItem *items, uint32_t n, int64_t inner, int64_t total_gaps,
                    int64_t *sizes, uint8_t *scratch_flags, uint32_t *scratch_idx,
                    int64_t *work_budget);
/* Justify offsets: out_pos[i] = main offset of item i (relative to inner start). */
int am_flex_positions(const int64_t *sizes, uint32_t n, int64_t inner, int64_t gap,
                      uint8_t justify, int64_t *out_pos);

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

int am_lazy_compute_window(const AmLazyIn *in, AmLazyOut *out);

int  am_layout_run(AmApp *app);
uint32_t am_mcache_lookup(AmApp *app, const AmMKey *k, int32_t *w, int32_t *h);
void am_mcache_flush(AmApp *app, uint32_t env_gen);
/* Caches one host measurement. AM_ERR_OOM when the text exceeds cfg.mcache_pool_bytes, or when a
 * second capacity flush in the same turn shows the frame's measurement working set exceeds the
 * slab tier's cache (the restarted layout would only evict and re-request its own entries). */
int  am_mcache_insert(AmApp *app, const AmMKey *k, int32_t w, int32_t h);

/* LIS move planner (TOUCH 4.2). old_pos[k] = old relative index of
 * target[k]. Emits moves as (k, target_index). scratch >= AM_LIS_SCRATCH(m). */
#define AM_LIS_SCRATCH(m) (10U * (uint32_t)(m) + 8U)
uint32_t am_lis_moves(const uint32_t *old_pos, uint32_t m, uint32_t *out_k,
                      uint32_t *out_target_index, uint32_t *scratch);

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

#endif /* ALIEN_TOUCH_RUNTIME_H */
