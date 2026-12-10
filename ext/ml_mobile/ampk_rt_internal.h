/* Internal runtime state, 6-region slab layout, streaming XXH64 and pool interfaces shared
 * across ampk_open.c, ampk_pool.c, ampk_ops_text.c, ampk_run.c and ampk_sample.c.
 * Freestanding safe: uses zero OS headers so ampk_ops_text.c, ampk_run.c and ampk_sample.c build
 * with -nostdlibinc across AArch64 and -ffreestanding on wasm32. */
#ifndef AMPK_RT_INTERNAL_H
#define AMPK_RT_INTERNAL_H

#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_fenv.h"
#include "ampk_format.h"
#include "ampk_internal.h"
#include "ampk_kernels.h"
#include "ampk_metal.h"
#include "ampk_plan.h"
#include "ampk_validate.h"

/* Text state machine states (Section 7.2). */
enum {
    AMPK_STATE_EMPTY = 0,
    AMPK_STATE_READY = 1,
    AMPK_STATE_NO_LOGITS = 2,
    AMPK_STATE_POISONED = 3
};

/* Fixed Region 0 bounce buffer size (Section 6.3, Section 7.3 step 7). */
#define AMPK_BOUNCE_BYTES 65536u
/* Default admission margin floor: 32 MiB (Section 7.3 step 4, Section 7.4). */
#define AMPK_MARGIN_FLOOR (32ull * 1024ull * 1024ull)
/* Unknown optional section cap (Section 4.1). */
#define AMPK_UNKNOWN_OPT_CAP (16ull * 1024ull * 1024ull)
/* Minimum worker stack size (Section 7.3 step 8). */
#define AMPK_MIN_WORKER_STACK 65536u
/* Measured touch reserve on each worker stack (Section 7.3 step 8). */
#define AMPK_STACK_TOUCH_BYTES 16384u

/* Parallel task callback: executes items [begin, end) on worker thread `tid` (0..eff_threads-1).
 * Returns AMPK_OK or first error code; pool records first non-zero error deterministically by tid. */
typedef int (*ampk_par_task_fn)(void *ctx, uint32_t tid, uint32_t begin, uint32_t end);
typedef int (*ampk_par_run_fn)(void *pool, uint32_t total_items, ampk_par_task_fn fn, void *ctx);

/* Computed 6-region slab offsets and sizes (Section 6.3). */
typedef struct {
    uint64_t r0_off, r0_size;
    uint64_t r0_gpu_off;
    uint64_t r1_off, r1_size;
    uint64_t r2_off, r2_size;
    uint64_t r3_off, r3_size;
    uint64_t r4_off, r4_size;
    uint64_t r5_off, r5_size;
    uint64_t slab_size;
    uint64_t per_thread_scratch;
    uint64_t kv_row_bytes;
    uint64_t kv_head_stride;
    uint64_t kv_side_stride;
    uint64_t kv_layer_stride;
    uint64_t plan_work_off;
    uint64_t plan_work_size;
    uint64_t rank_bmp_off;
    uint64_t rank_bmp_size;
    uint64_t trie_off;
    uint64_t trie_size;
    uint64_t vocab_idx_off;
    uint64_t vocab_idx_size;
    uint64_t meta_off, tensors_off, plan_off, memplan_off, tok_off;
    uint64_t wasm_ingress_off, wasm_ingress_size;
    uint32_t eff_ctx;
    uint32_t eff_threads;
} ampk_layout;

/* Immutable 16-byte special-token trie node stored in Region 1 (Section 6.3, Section 7.8). */
typedef struct {
    uint32_t first_child;
    uint32_t child_count;
    int32_t token_id;
    uint8_t edge_byte;
    uint8_t tok_flags; /* 1 = control special (PARSE_SPECIAL only), 2 = user-defined added (always matched) */
    uint8_t pad[2];
} ampk_trie_node;

/* Token table offsets and immutable open-time lookup structures parsed from TOKENIZER (Appendix A.8). */
typedef struct {
    const uint8_t *sec;
    uint64_t sec_size;
    uint32_t family;
    uint32_t vocab;
    uint32_t merges;
    uint32_t ranges;
    uint32_t blob_bytes;
    uint32_t specials;
    uint32_t special_bytes;
    uint64_t tok_tab_off;
    uint64_t merge_off;
    uint64_t range_off;
    uint64_t blob_off;
    const ampk_trie_node *trie;
    uint32_t trie_nodes;
    uint32_t has_user_defined;
    const uint32_t *vocab_idx;
    uint32_t vocab_idx_len;
    int32_t byte_tok[256];
} ampk_tok_info;

/* Runtime model instance stored at the start of Region 0 (64 KiB aligned). */
struct ampk_model {
    uint32_t state;
    uint32_t committed_pos;
    uint32_t eff_ctx;
    uint32_t eff_threads;
    uint32_t weights_mode;
    uint32_t ledger_slot;
    uint32_t has_tok;
    uint32_t max_stack_used;
    uint8_t *slab_base;
    uint64_t slab_size;
    const uint8_t *weights_base;
    uint64_t weights_size;
    void *weights_map_base;
    uint64_t weights_map_size;
    uint64_t owned_bytes;
    uint64_t budget_b;
    uint64_t budget_b_cg;
    ampk_prefix_info pi;
    ampk_layout lay;
    ampk_tok_info tok;
    const uint8_t *meta_sec;
    const uint8_t *tensors_sec;
    const uint8_t *plan_sec;
    const uint8_t *memplan_sec;
    uint8_t *r2_static;
    uint8_t *r3_kv;
    uint8_t *r4_scratch;
    uint8_t *r0_bounce;
    uint8_t *role_ptr[14];
    uint64_t role_size[14];
    const ampk_tier *tier;
    void *pool;
    ampk_par_run_fn par_run;
    void (*record_sp)(void *pool, uint32_t tid, uintptr_t leaf_addr);
    /* Program slice for STEP (first_op, op_count), vision WASM ingress, and FFI tokenize result count. */
    uint32_t step_first_op;
    uint32_t step_op_count;
    uint8_t *wasm_ingress_ptr;
    uint32_t wasm_ingress_cap;
    uint32_t wasm_max_input;
    uint32_t wasm_ingress_valid;
    int32_t ffi_tok_count;
    /* Metal backend state (Sections 6.3, 7.3 step 9, 8.4). */
    void *metal_ctx;
    uint32_t metal_active;
    uint32_t metal_obj_created;
    ampk_metal_open_stats metal_stats;
    int (*metal_exec_step)(struct ampk_model *m, uint32_t pos, uint32_t n, int run_terminal);
    int (*metal_sample_argmax)(struct ampk_model *m, int32_t *out_token);
};

/* Streaming XXH64 (Appendix A.1). */
typedef struct {
    uint64_t v1, v2, v3, v4;
    uint64_t total;
    uint32_t memsize;
    uint8_t mem[32];
} ampk_xxh64_state;

void ampk_xxh64_init(ampk_xxh64_state *s);
void ampk_xxh64_update(ampk_xxh64_state *s, const uint8_t *data, size_t len);
uint64_t ampk_xxh64_final(const ampk_xxh64_state *s);

/* Helper to populate optional ampk_err. */
static inline int ampk_set_err(ampk_err *e, int code, const char *msg) {
    if (e) {
        e->code = code;
        e->message = msg;
    }
    return code;
}

/* Overflow-checked align_up for power-of-two a <= 65536 below 2^48. */
static inline int ampk_align_up_checked(uint64_t v, uint64_t a, uint64_t *out) {
    if (v > AMPK_VALUE_LIMIT - a) return 0;
    *out = (v + a - 1u) & ~(a - 1u);
    return *out < AMPK_VALUE_LIMIT;
}

/* Overflow-checked addition below 2^48. */
static inline int ampk_add48(uint64_t a, uint64_t b, uint64_t *out) {
    if (a >= AMPK_VALUE_LIMIT || b >= AMPK_VALUE_LIMIT) return 0;
    if (a > AMPK_VALUE_LIMIT - 1u - b) return 0;
    *out = a + b;
    return 1;
}

#if defined(__GNUC__) || defined(__clang__)
#define AMPK_INTERNAL __attribute__((visibility("hidden")))
#else
#define AMPK_INTERNAL
#endif

/* Freestanding layout & tokenizer validation & execution helpers (ampk_run.c). */
AMPK_INTERNAL int ampk_compute_layout(const ampk_prefix_info *pi, const ampk_open_opts *opts, uint64_t r0_struct_bytes,
                                      uint64_t worker_stack_bytes, ampk_layout *lay, ampk_budget_info *binfo, ampk_err *e);
AMPK_INTERNAL int ampk_validate_tokenizer(const ampk_prefix_info *pi, const uint8_t *sec, uint64_t sec_size,
                                          uint8_t *rank_bmp, uint64_t rank_bmp_size,
                                          uint8_t *trie_mem, uint64_t trie_size, ampk_tok_info *out, ampk_err *e);
static inline uint64_t ampk_tok_vocab_idx_bytes(uint32_t arch, uint32_t vocab, uint32_t merges) {
    if (arch != AMPK_ARCH_LLAMA || merges == 0u || vocab == 0u || vocab > 262144u) return 0u;
    return 4ull * (uint64_t)vocab;
}
AMPK_INTERNAL void ampk_tok_build_vocab_idx(ampk_tok_info *tok, uint8_t *buf, uint64_t buf_sz);
AMPK_INTERNAL int ampk_init_roles(ampk_model *m, ampk_err *e);
#if defined(__wasm__)
AMPK_INTERNAL int ampk_wasm_is_open_model(const ampk_model *m);
#endif
typedef int (*ampk_tok_iter_fn)(const void *ctx, uint32_t idx, int32_t *out);
AMPK_INTERNAL int ampk_prefill_iter(ampk_model *m, int32_t n, ampk_tok_iter_fn iter, const void *ctx, ampk_err *e);

/* Text STEP executor (ampk_ops_text.c). */
int ampk_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal);

/* Sampler core (ampk_sample.c), executed under ampk_fenv_call. */
AMPK_INTERNAL int ampk_validate_sampling_params(const ampk_sampling *s, uint32_t vocab);
int ampk_sample_core(const float *logits, uint32_t vocab, const uint8_t *mask,
                     const int32_t *hist, uint32_t hist_len, uint64_t philox_pos,
                     uint8_t *scratch, uint64_t scratch_size,
                     const ampk_sampling *s, int32_t *out_token, ampk_err *e);

/* POSIX thread pool (ampk_pool.c). */
size_t ampk_pool_struct_bytes(uint32_t eff_threads);
int ampk_pool_init(void *mem, uint32_t eff_threads, size_t stack_bytes, int disable_pinning, uint32_t *out_stack_used);
int ampk_pool_run(void *pool, uint32_t total_items, ampk_par_task_fn fn, void *ctx);
void ampk_pool_destroy(void *pool);
void ampk_pool_record_sp(void *pool, uint32_t tid, uintptr_t leaf_addr);
uint32_t ampk_pool_max_stack_used(const void *pool);

/* Test hooks for deterministic admission & stack-depth testing (implemented in ampk_open.c). */
typedef uint64_t (*ampk_avail_hook_fn)(void *ctx, int *valid);
void ampk_test_set_avail_hook(ampk_avail_hook_fn fn, void *ctx);
void ampk_test_set_cgroup_hook(ampk_avail_hook_fn fn, void *ctx);
uint32_t ampk_test_model_stack_bytes(const ampk_model *m);
uint64_t ampk_test_model_kv_hash(const ampk_model *m);
void ampk_test_ledger_totals(uint64_t *out_reserved, uint64_t *out_reserved_cg);

#endif /* AMPK_RT_INTERNAL_H */
