/* Internal freestanding core ABI: slab, object and snapshot layouts and C adapters.
 * See docs/internals/touch-internals.md (AMSD and AMST v1 wire grammar). */
#ifndef ALIEN_TOUCH_RUNTIME_H
#define ALIEN_TOUCH_RUNTIME_H

#include "am_aot_rt.h"

/* A call that costs less than another copy of the body in the Wasm size build. */
#if defined(AM_WASM_OUTLINE_HELPERS) && (defined(__GNUC__) || defined(__clang__))
#define AM_WASM_NOINLINE __attribute__((noinline))
#else
#define AM_WASM_NOINLINE
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* AMBC v1: header, constants, strings, functions, code, AMSD and SHA-256.
 * See am_vm_leaf_s.als for the instruction set and am_reload_leaf_s.als for AMDP. */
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
/* Event passed to update(state, ev): ctor = event kind, fields [target_node_id, handler_id, arg0..arg4,
 * utf8-or-nil]. Effect built by mk-effect: ctor = effect kind, one payload field. */
#define AM_EVENT_TYPE_ID        0x7D00U
#define AM_EVENT_FIELD_COUNT    8U
#define AM_EFFECT_TYPE_ID       0x7E00U
#define AM_AMST_TYPE_ID         0x7F00U

static inline uint32_t am_struct_tag(uint16_t type_id, uint16_t ctor_id) { return ((uint32_t)type_id << 16) | ctor_id; }

/* MAKE_VNODE argument positions shared with am_rt_leaf_s.als; omitted arguments are nil. */
enum { AM_VN_ARG_KIND, AM_VN_ARG_KEY, AM_VN_ARG_PROPS, AM_VN_ARG_BINDS, AM_VN_ARG_CHILDREN, AM_VN_ARG_STYLE,
       AM_VN_ARG_EXTRA, AM_VN_ARGC_MAX, AM_VN_ARGC_MIN = 2 };
#define AM_VN_STYLE_FIELDS     17U
#define AM_VN_STYLE_FIELDS_V2  18U
#define AM_VN_FLAG_HAS_JUMP    0x01U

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

uintptr_t am_current_tid(void);
typedef void (*AmFreeFn)(void *p);
size_t am_app_required_bytes(void);
AmApp *am_app_create_in_buffer(uint32_t host_policy_mask, void *buf, size_t len);

/* Opt-in slab tiers change capacities and OOM thresholds, not the AMBP/AMEF format.
 * The create/required_bytes APIs without a config use the worst-case AM_SLAB_MAX. */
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

/* Preset tiers. AM_SLAB_MAX is identical to the historical worst-case. The Typed
 * Alien-S runtime names its objects in lower case, so the declarations carry those
 * linker names; Apple objects prefix a C symbol with an underscore. */
#if defined(__APPLE__)
#define AM_SLAB_SYM(name) __asm__("_" name)
#else
#define AM_SLAB_SYM(name) __asm__(name)
#endif
extern const AmSlabConfig AM_SLAB_WIDGET AM_SLAB_SYM("am_slab_widget");
extern const AmSlabConfig AM_SLAB_COMPACT AM_SLAB_SYM("am_slab_compact");
extern const AmSlabConfig AM_SLAB_FEED AM_SLAB_SYM("am_slab_feed");
extern const AmSlabConfig AM_SLAB_MAX AM_SLAB_SYM("am_slab_max");
#undef AM_SLAB_SYM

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
AmApp *am_app_init_with_config(uint32_t host_policy_mask, void *slab, size_t slab_bytes, const AmSlabConfig *cfg);
AmApp *am_app_init_with_config_profile(uint32_t profile, uint32_t host_policy_mask, void *slab,
    size_t slab_bytes, const AmSlabConfig *cfg);
/* Allocates via the configured heap allocator and initializes with cfg. Returns NULL
 * when the allocator is absent, the config is invalid, or allocation fails. */
AmApp *am_app_create_with_config(uint32_t host_policy_mask, const AmSlabConfig *cfg);
AmApp *am_app_create_with_config_profile(uint32_t profile, uint32_t host_policy_mask, const AmSlabConfig *cfg);
uint32_t am_app_profile(const AmApp *app);

/* Codec records and entry points used by the C adapters. */
typedef struct { uint16_t flags; uint32_t view_epoch, last_applied_frame_seq, event_count; } AmEvHdr;

typedef struct {
    uint8_t        kind;
    uint16_t       str_len;
    uint32_t target_node_id, handler_id, timestamp_ms;
    int64_t        arg0;
    int32_t        arg1, arg2, arg3, arg4;
    uint32_t       arg1_u, arg3_u, arg4_u; /* raw u32 bits */
    uint32_t       aux_seq;
    const uint8_t *str;
} AmEvRec;

int am_amev_decode_profile(uint32_t profile, const uint8_t *buf, size_t len, AmEvHdr *hdr,
                           AmEvRec *recs, uint32_t max_recs);
#ifndef __wasm__
/* Encoder helpers (hosts/tests): returns bytes written or negative error. */
int am_amev_write_header(uint8_t *buf, size_t cap, uint16_t flags, uint32_t view_epoch,
                         uint32_t frame_seq, uint32_t event_count);
int am_amev_write_record(uint8_t *buf, size_t cap, const AmEvRec *rec);
#endif

typedef struct { uint8_t *buf; uint32_t cap, len, count; } AmEfWriter;

void am_amef_begin(AmEfWriter *w, uint8_t *buf, uint32_t cap);
int  am_amef_add(AmEfWriter *w, uint32_t effect_id, uint8_t kind, const uint8_t *payload, uint32_t payload_len);
void am_amef_finish(AmEfWriter *w, uint32_t code_epoch);

int am_ammr_parse_header(const uint8_t *buf, size_t len, uint16_t *round, uint64_t *token,
                         uint32_t *measure_env_gen, uint32_t *res_count);
#ifndef __wasm__
int am_ammr_write_header(uint8_t *buf, size_t cap, uint16_t round, uint64_t token,
                         uint32_t measure_env_gen, uint32_t res_count);
#endif

/* AMSD schema validation for runtime state. */
int  am_schema_check(const uint8_t *desc, uint32_t len);
uint64_t am_schema_hash(const uint8_t *desc, uint32_t len);
int  am_state_conforms(AmExecCtx *ctx, AmVal v, const uint8_t *desc, uint32_t desc_len);

/* Flat self-contained tree snapshot (zero pointers). */
#define AM_TREE_MAGIC   0x53544D41U /* "AMTS" */

typedef struct { int32_t safe_left, safe_right, keyboard_bot; uint32_t reserved; } AmWave3EnvBlock;

_Static_assert(sizeof(AmWave3EnvBlock) == 16, "AmWave3EnvBlock must be 16 bytes");

typedef struct {
    uint32_t magic, node_count, next_node_id;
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
    uint32_t first_child, child_count;
    uint32_t extra_off;       /* absolute offset of props then binds */
    uint16_t prop_count, bind_count;
    uint8_t kind, flags;
    uint16_t depth;
    uint32_t field_id, list_id;
    int32_t  x, y, w, h;
    uint32_t text_rev, last_host_rev, total_items;
    int32_t  item_h;
    uint16_t base_ov, max_ov;
    uint32_t first_idx, end_idx, scroll_gen, last_sample_seq, jump_seq;
    int32_t  velocity;
    int64_t  eff_scroll;      /* LAZY_LIST effective / SCROLL_VIEW committed offset */
    int64_t max_scroll, content_h, req_jump_target;
    uint32_t req_jump_seq;
    uint32_t match;           /* staged only: old node index + 1 */
} AmTNode;

_Static_assert(sizeof(AmTNode) == 144, "AmTNode must be 144 bytes");

typedef struct {
    uint16_t prop_id;
    uint8_t is_str, _pad;
    int32_t  i32;
    uint32_t str_off;         /* absolute offset (is_str) */
    uint32_t str_len;
} AmTProp;

typedef struct { uint8_t ev_kind, _pad[3]; uint32_t handler_id; } AmTBind;

typedef struct {
    uint32_t screen_id;
    uint32_t root;            /* node index + 1 */
    uint8_t pres_kind, _pad;
    uint16_t title_len;
    uint32_t title_off;
} AmTPresent;

_Static_assert(sizeof(AmTProp) == 16, "AmTProp must be 16 bytes");
_Static_assert(sizeof(AmTBind) == 8, "AmTBind must be 8 bytes");
_Static_assert(sizeof(AmTPresent) == 16, "AmTPresent must be 16 bytes");

static inline AmTreeHdr *am_tree_hdr(uint8_t *buf) { return (AmTreeHdr *)(void *)buf; }
static inline AmTNode *am_tree_nodes(uint8_t *buf) { return (AmTNode *)(void *)(buf + 64); }
static inline AmTProp *am_tree_props(uint8_t *buf, const AmTNode *n) { return (AmTProp *)(void *)(buf + n->extra_off); }
static inline AmTBind *am_tree_binds(uint8_t *buf, const AmTNode *n) {
    return (AmTBind *)(void *)(buf + n->extra_off + 16U * (uint32_t)n->prop_count);
}
static inline uint32_t am_tree_bytes(const AmTreeHdr *h) {
    return 64U + h->node_count * (uint32_t)sizeof(AmTNode) + h->back_bytes;
}

/* A slot of the measurement cache. C only reserves and clears the slots, so it needs their size and
 * alignment and nothing else; am_layout_leaf_s.als alone reads and fills the 40 bytes, in its own way. */
typedef struct { uint64_t words[5]; } AmMEntry;

typedef struct {
    uint32_t req_id;
    uint16_t font_id, font_weight;
    int32_t font_size_q4, max_w_q4;
    uint16_t max_lines, text_len;
    uint32_t text_off;        /* offset into mmq_buf */
    uint64_t hash;
    uint32_t answered;
} AmMReq;

/* Code slots (VM bytecode or AOT vtable). */
typedef struct {
    bool loaded, is_aot;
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
    const uint8_t *fn_table, *code;
    AmVal             *consts;       /* const_count materialized AmVal */
    AmVal             *strs;         /* str_count headered code-arena strings */
    AmArena            str_arena;    /* AM_ARENA_CODE */
} AmCodeSlot;

/* Parsed (but not yet materialized) view of a verified AMBC module. */
typedef struct AmBcView {
    AmBcHeader     hdr;
    const uint8_t *consts;
    uint32_t       str_pool_bytes;
    const uint8_t *str_entries, *str_bytes, *fn_table, *code, *desc;
    uint32_t       desc_len;
} AmBcView;

/* Load-time verifier (TOUCH 3.3). scratch_bytes bounds the string-pool
 * overlap bitmap; am_bc_verify() assumes scratch >= AM_BC_VERIFY_SCRATCH. */
int am_bc_verify_sized(const uint8_t *buf, size_t len, uint32_t host_policy_mask,
                       uint8_t *scratch, size_t scratch_bytes, AmBcView *out);
int am_bc_verify_sized_profile(uint32_t profile, const uint8_t *buf, size_t len, uint32_t host_policy_mask,
    uint8_t *scratch, size_t scratch_bytes, AmBcView *out);
int am_bc_verify(const uint8_t *buf, size_t len, uint32_t host_policy_mask, uint8_t *scratch, AmBcView *out);
int am_bc_verify_profile(uint32_t profile, const uint8_t *buf, size_t len,
                         uint32_t host_policy_mask, uint8_t *scratch, AmBcView *out);
/* Copies, verifies and materializes a module into slot. */
int am_vm_load_slot(AmApp *app, AmCodeSlot *slot, const uint8_t *buf, size_t len);
/* Invokes fn_idx with argc args (exact arity) under ctx metering. */
int am_vm_invoke(AmApp *app, AmCodeSlot *slot, AmExecCtx *ctx, uint16_t fn_idx,
                 const AmVal *args, uint32_t argc, AmVal *out);

typedef enum { AM_TURN_IDLE = 0, AM_TURN_MEASURE = 1, AM_TURN_PATCH = 2 } AmTurnState;
typedef enum { AM_TK_STEP = 0, AM_TK_RELOAD = 1, AM_TK_RECOVERY = 2, AM_TK_QUARANTINE = 3 } AmTurnKind;

typedef struct { uint32_t list_id; int64_t scroll_y; int32_t velocity; uint32_t sample_seq, origin_gen; } AmStagedScroll;

typedef struct { uint32_t old_node_id; int64_t scroll_y; } AmStagedSv;

typedef struct {
    uint32_t field_id, old_node_id, rev;
    AmVal    text;            /* frame-arena string */
} AmStagedEdit;

typedef struct { uint8_t kind, _pad[3]; uint32_t id; } AmAsyncSlot;

typedef struct { int32_t w, h, safe_top, safe_bot, scale, safe_left, safe_right, keyboard_bot; } AmViewport;

typedef struct {
    AmTurnKind kind;
    uint64_t   token;
    bool       is_full_reset;      /* decided FULL_RESET */
    bool       want_full_reset;    /* requested before layout */
    bool state_changed, compacted, tree_changed, has_old_tree;
    uint32_t staged_view_epoch, staged_frame_seq, staged_code_epoch, staged_code_slot;
    uint32_t   measure_env_gen;    /* turn_measure_env_gen */
    AmViewport vp;
    AmVal      staged_state;
    AmVal      view_root;          /* frame-arena view() result */
    size_t     frame_mark;         /* frame arena mark after view() */
    int64_t    fuel_mark, work_mark;
    size_t     old_watermark;
    uint32_t staged_next_effect_id, pending_async_count;
    AmAsyncSlot pending_async[AM_PENDING_ASYNC_MAX];
    uint32_t consumed_count, text_rev_count, scroll_ack_count, staged_scroll_count, staged_sv_count;
    uint32_t staged_edit_count, effect_count, measure_round;
    uint32_t   measure_misses;     /* total misses this frame */
    uint32_t next_req_id, mismatch_epoch, mismatch_seq;
    bool record_mismatch, is_reload;
    bool       mcache_evicted;     /* a capacity flush already ran this turn */
    uint8_t    fast_scroll_state;  /* 0=eligible, 1=blocked, 2=staged in-place */
    AmEfWriter ef;
} AmTurn;

struct AmApp {
    uint32_t magic, host_policy_mask;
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
    AmArena frame, nursery[2], old_gen[2];
    AmArena         scratch;                 /* layout/reconcile scratch */
    uint8_t *patch_buf, *effect_buf, *tree_buf[2], *mmq_buf;
    uint32_t       *fwd_frame;               /* 2 words per frame 8B slot */
    uint32_t       *fwd_nursery;             /* 2 words per nursery 8B slot */
    uint32_t       *fwd_old;                 /* 1 word per old-gen 8B slot */
    uint32_t       *fwd_code[2];             /* 2 words per code-arena 8B slot */
    uint8_t        *verify_scratch;
    uint8_t        *reload_buf;              /* AMST scratch (dev builds) */
    AmMEntry       *mcache;
    uint8_t        *mcache_pool;
    uint32_t mcache_pool_used, mcache_count, mcache_env_gen;
    uint32_t        mcache_seed;             /* random number of the browser, for the text hash */
    AmMReq          mreqs[AM_MAX_MEASURE_BATCH];
    uint32_t mreq_count, mmq_len;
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
    uint32_t code_active, state_active, old_active, tree_active;
    bool has_tree, force_full_reset, unacked_effects;
    uint8_t         profile;                 /* protocol profile (occupies existing 1B pad) */
    uint32_t committed_view_epoch, next_view_epoch, committed_code_epoch, committed_frame_seq;
    uint32_t committed_measure_env_gen;
    AmViewport      committed_vp;
    AmVal           committed_state;
    uint32_t next_effect_id, pending_async_count;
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

int  am_layout_run(AmApp *app);

/* Reconcile in am_reconcile_leaf_s.als (TOUCH 3.1, 4.2, 4.3). Both return the patch length or an error. */
int am_reconcile_emit(AmApp *app);
int am_reconcile_recovery(AmApp *app);

/* Runtime internals (am_runtime_impl_s.als / am_reload_s.als). */
void am_ctx_setup(AmApp *app, AmExecCtx *ctx, AmCodeSlot *slot);
int  am_engine_init(AmApp *app, AmCodeSlot *slot, AmVal *out);
int  am_engine_update(AmApp *app, AmCodeSlot *slot, AmVal state, AmVal ev, AmVal *out);
int  am_engine_view(AmApp *app, AmCodeSlot *slot, AmVal state, AmVal *out);
int  am_engine_render_row(AmApp *app, AmCodeSlot *slot, AmVal state, uint32_t list_id, uint32_t idx, AmVal *out);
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
    uint8_t key[AM_RELOAD_KEY_BYTES], nonce_h[AM_RELOAD_NONCE_BYTES];
    uint64_t last_reload_seq;
    bool     challenge_open;
} AmReloadAuth;

#ifndef __wasm__
void am_reload_auth_init(AmReloadAuth *auth, const uint8_t key[AM_RELOAD_KEY_BYTES]);
void am_reload_challenge(AmReloadAuth *auth, const uint8_t nonce_h[AM_RELOAD_NONCE_BYTES]);
void am_reload_client_mac(const uint8_t key[AM_RELOAD_KEY_BYTES], const uint8_t nonce_h[16],
    const uint8_t nonce_c[16], uint64_t reload_seq, const uint8_t *ambc, uint32_t ambc_len, uint8_t out_mac[32]);
void am_reload_host_mac(const uint8_t key[AM_RELOAD_KEY_BYTES], const uint8_t nonce_h[16],
    const uint8_t nonce_c[16], uint64_t reload_seq, int32_t status, uint8_t out_mac[32]);
/* Validates the pre-body header against the 4 MiB cap (before reading body). */
int am_reload_check_prebody(const uint8_t *hdr, size_t hdr_len, uint32_t *out_ambc_len);
int am_reload_verify_request(AmReloadAuth *auth, const uint8_t *req, size_t req_len, const uint8_t **out_ambc,
    uint32_t *out_len, uint64_t *out_seq, uint8_t out_nonce_c[16]);
int am_app_hot_reload_authenticated(AmApp *app, AmReloadAuth *auth, const uint8_t *req, size_t req_len,
    const uint8_t *opt_viewport_amev, size_t opt_vp_len, AmPatchEnvelope *out_patch,
    AmMeasureEnvelope *out_measure, uint8_t out_host_mac[32]);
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

/* Dev reload. The optional report is zeroed on failure, which preserves the app's State. */
int am_app_hot_reload_live(AmApp *app, const uint8_t *ambc, size_t len, const uint8_t *opt_viewport_amev,
    size_t opt_vp_len, uint32_t flags, AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure,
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
    uint32_t ev_off[AM_DEV_TAPE_MAX_TURNS], ev_len[AM_DEV_TAPE_MAX_TURNS], turn_count, ev_used;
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
int  am_dev_tape_replay_reload(AmApp *app, const AmDevTape *tape, const uint8_t *ambc, size_t len, uint32_t flags,
    AmPatchEnvelope *out_patch, AmMeasureEnvelope *out_measure, AmTapeReplayReport *out_report);
#endif

#ifndef AM_CORE_LEAF_HIDDEN
#if defined(__GNUC__) || defined(__clang__)
#define AM_CORE_LEAF_HIDDEN __attribute__((visibility("hidden")))
#else
#define AM_CORE_LEAF_HIDDEN
#endif
#endif

/* Bump arenas and checked objects, which am_rt_leaf_s.als owns. The prototypes spell the plain pointers of the
 * header that the compiler emits for that leaf, so the two can be read together; an arena is an AmArena, a context
 * an AmExecCtx, and a checked header an AmObjHdr. am_rt_s_val_obj takes the first space that holds the header, so
 * spaces[0] still comes first, and am_rt_s_payload lends a string or a vector by tag, and a
 * refusal leaves the length alone. */
AM_CORE_LEAF_HIDDEN void am_rt_s_arena_reset(void *a);
AM_CORE_LEAF_HIDDEN void *am_rt_s_arena_alloc_raw(void *a, size_t n);
AM_CORE_LEAF_HIDDEN int32_t am_rt_s_ctx_fail(void *c, int32_t err);
AM_CORE_LEAF_HIDDEN void *am_rt_s_val_obj(void *c, uint64_t v, int32_t tag);
AM_CORE_LEAF_HIDDEN void *am_rt_s_payload(void *c, uint64_t v, int32_t tag, void *n);
AM_CORE_LEAF_HIDDEN void *am_rt_s_struct_fields(void *s);

#ifndef ALIEN_TOUCH_RELEASE
AM_CORE_LEAF_HIDDEN int am_bc_rebuild_delta(const uint8_t *base, size_t len, const uint8_t *patch,
                                           size_t patch_len, uint8_t *out, size_t cap, size_t *out_len, bool check_target);
#endif

#ifndef __wasm__
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_core_leaf_s requires a little-endian target"
#endif
AM_CORE_LEAF_HIDDEN int64_t am_core_s_i59_op(int64_t op_id, int64_t av, int64_t bv, int64_t cv, int64_t *out_val);
#endif

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_RUNTIME_H */
