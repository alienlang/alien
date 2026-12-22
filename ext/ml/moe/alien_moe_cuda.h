/* AlienMoE -- Pure-OSS standalone native CUDA Mixture-of-Experts C11 ABI.
 * Supports A100 (sm_80) and H100 (sm_90a) across BF16, FP8 E4M3 (W8A8 & W8A16),
 * and W4A16/INT4 with strictly O(B * K + E) zero-atomic deterministic dispatch.
 */
#ifndef ALIEN_MOE_CUDA_H
#define ALIEN_MOE_CUDA_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define ALIEN_MOE_ABI_VERSION 1u

#ifdef __CUDACC__
typedef cudaStream_t amoe_stream_t;
#else
struct CUstream_st;
typedef struct CUstream_st *amoe_stream_t;
#endif

/* Stable numeric status codes (future codes append only at the end). */
enum {
    AMOE_OK                   = 0,
    AMOE_ERR_INVALID_ARG      = 1,
    AMOE_ERR_OOM              = 2,
    AMOE_ERR_CUDA             = 3,
    AMOE_ERR_UNSUPPORTED_ARCH = 4,
    AMOE_ERR_MISALIGNED       = 5,
    AMOE_ERR_NOT_READY        = 6,
    AMOE_ERR_DEVICE_MISMATCH  = 7,
    AMOE_ERR_POISONED         = 8
};

/* Weight/activation dtype modes. */
enum {
    AMOE_DTYPE_BF16      = 0,
    AMOE_DTYPE_FP8_E4M3  = 1,
    AMOE_DTYPE_FP8_W8A16 = 2,
    AMOE_DTYPE_W4A16     = 3
};

/* Router modes. */
enum {
    AMOE_ROUTER_SOFTMAX       = 0,
    AMOE_ROUTER_SIGMOID_GROUP = 1
};

/* FP8 scale granularity modes (must be 0 when dtype is non-FP8). */
enum {
    AMOE_FP8_SCALE_PER_CHANNEL = 0,
    AMOE_FP8_SCALE_BLOCK_128   = 1
};

typedef struct AlienMoeEngine AlienMoeEngine;

typedef struct AlienMoeConfig {
    uint32_t struct_size;
    uint32_t abi_version;
    int32_t  device_id;
    int32_t  max_tokens;
    int32_t  num_experts;
    int32_t  top_k;
    int32_t  hidden_dim;
    int32_t  moe_inter_dim;
    int32_t  shared_inter_dim;
    int32_t  dtype;
    int32_t  router_mode;
    int32_t  fp8_scale_mode;
    int32_t  renorm;
    int32_t  n_group;
    int32_t  topk_group;
    int32_t  dispatch_only;
    float    routed_scaling_factor;
    float    norm_eps;
} AlienMoeConfig;

typedef struct AlienMoeWeights {
    uint32_t    struct_size;
    uint32_t    abi_version;
    const void *w_gate_up;
    size_t      w_gate_up_bytes;
    const void *s_gate_up;
    size_t      s_gate_up_bytes;
    const void *w_down;
    size_t      w_down_bytes;
    const void *s_down;
    size_t      s_down_bytes;
    const void *w_shared_gu;
    size_t      w_shared_gu_bytes;
    const void *s_shared_gu;
    size_t      s_shared_gu_bytes;
    const void *w_shared_down;
    size_t      w_shared_down_bytes;
    const void *s_shared_down;
    size_t      s_shared_down_bytes;
    const void *router_bias;
    size_t      router_bias_bytes;
} AlienMoeWeights;

/* Query exact 256B-aligned device workspace bytes required for cfg. */
int32_t alien_moe_workspace_bytes(
    const AlienMoeConfig *cfg,
    size_t               *out_bytes);

/* Query exact byte extents for packed W4T weights and group-major scales. */
int32_t alien_moe_w4t_bytes(
    int32_t num_experts,
    int32_t out_features,
    int32_t in_features,
    size_t *out_w_bytes,
    size_t *out_s_bytes);

/* Bitmask returned by alien_moe_last_dispatch_flags(). */
enum {
    AMOE_DISPATCH_SM90_GU       = 1u, /* Hopper TMA+WGMMA Gate+Up executed */
    AMOE_DISPATCH_SM90_DOWN     = 2u, /* Hopper TMA+WGMMA Down executed */
    AMOE_DISPATCH_SM90_DOWN_2WG = 4u  /* Hopper 2-WG BN=256 Down executed */
};

/*
 * Caller obligations for all engine entry points:
 *  - Host & stream serialization: callers must serialize all host API calls
 *    sharing one AlienMoeEngine instance (no concurrent host threads on one
 *    handle) and launch work on at most one active CUDA stream (or externally
 *    synchronize across streams) until previous work on that handle finishes.
 *  - Buffer lifetimes: external_workspace (when non-NULL), bound weights/scales/
 *    router_bias, and per-call inputs/outputs must remain live on the bound
 *    device until the launch stream (and any replaying CUDA Graph) completes.
 *  - Graph invalidation & capture discard: rebinding weights via
 *    alien_moe_set_weights() invalidates previously captured graphs. Calling
 *    alien_moe_query_fault() on a capturing stream returns AMOE_ERR_INVALID_ARG.
 *    If any call fails during stream capture, callers must discard/destroy that
 *    capture and begin a fresh capture.
 *  - Poison quarantine: if any call returns AMOE_ERR_POISONED (e.g. an
 *    unrecoverable shared-stream enqueue/join/drain fault), all subsequent
 *    calls on that engine (including alien_moe_query_fault and
 *    alien_moe_last_dispatch_flags) return AMOE_ERR_POISONED. Callers must
 *    call alien_moe_destroy() and must NOT free or reuse any referenced
 *    buffers or previously captured graphs until confirmed GPU quiescence
 *    (e.g. cudaDeviceSynchronize() / process teardown) succeeds.
 */

/* Create an engine on cfg->device_id's primary CUDA context (retained until destroy). The caller's current context is
 * restored on every path except: if restoring it (cuCtxSetCurrent) fails, create returns AMOE_ERR_CUDA
 * (AMOE_ERR_POISONED if the init drain also failed) with no engine, the primary context may stay current, and the caller
 * must re-establish its own. Engine calls (set_weights, forward, forward_routed, query_fault, gate_dispatch[_args])
 * return AMOE_ERR_DEVICE_MISMATCH unless the engine's primary context is current and owns any stream; create needs no
 * current context, last_dispatch_flags never inspects it, destroy binds its own. Init clears drain before return
 * (AMOE_ERR_CUDA if one fails; if the drain fails AMOE_ERR_POISONED: quarantine external_workspace). */
int32_t alien_moe_create(
    const AlienMoeConfig *cfg,
    void                 *external_workspace_or_null,
    size_t                workspace_bytes,
    AlienMoeEngine      **out_engine);

/* Bind caller-owned device weight/scale/bias spans (never frees caller buffers). */
int32_t alien_moe_set_weights(
    AlienMoeEngine        *eng,
    const AlienMoeWeights *weights);

/* Query bitmask of native Hopper sm_90a kernels executed by the last forward call. */
int32_t alien_moe_last_dispatch_flags(
    const AlienMoeEngine *eng,
    uint32_t             *out_flags);

/* Full fused forward: Top-K Router + Zero-Atomic Dispatch + Grouped-GEMM + Combine
 * (+ concurrent shared expert when shared_inter_dim > 0). Output y_out_bf16 must
 * not alias inputs, bound weights, or the workspace arena.
 */
int32_t alien_moe_forward(
    AlienMoeEngine *eng,
    const void     *x_bf16,
    size_t          x_bytes,
    const void     *router_logits,
    size_t          logits_bytes,
    int32_t         logits_is_bf16,
    void           *y_out_bf16,
    size_t          y_out_bytes,
    int32_t         num_tokens,
    amoe_stream_t   stream);

/* Pre-routed forward: skips router and validates topk_idx safely on device. */
int32_t alien_moe_forward_routed(
    AlienMoeEngine *eng,
    const void     *x_bf16,
    size_t          x_bytes,
    const int32_t  *topk_idx,
    size_t          topk_idx_bytes,
    const float    *topk_w,
    size_t          topk_w_bytes,
    void           *y_out_bf16,
    size_t          y_out_bytes,
    int32_t         num_tokens,
    amoe_stream_t   stream);

/* Query and clear sticky device pre-routed fault flag (rejects capturing streams). */
int32_t alien_moe_query_fault(
    AlienMoeEngine *eng,
    int32_t        *out_fault_flag,
    amoe_stream_t   stream);

/* Standalone m40 router + zero-atomic dispatch + unpadded BF16 permute + aux_loss. */
int32_t alien_moe_gate_dispatch(
    AlienMoeEngine *eng,
    const void     *x_bf16,
    size_t          x_bytes,
    const void     *router_logits,
    size_t          logits_bytes,
    int32_t         logits_is_bf16,
    int32_t         num_tokens,
    float           aux_alpha,
    int32_t        *out_topk_idx,
    size_t          out_topk_idx_bytes,
    float          *out_topk_w,
    size_t          out_topk_w_bytes,
    int32_t        *out_counts,
    size_t          out_counts_bytes,
    int32_t        *out_offsets,
    size_t          out_offsets_bytes,
    int32_t        *out_slot_map,
    size_t          out_slot_map_bytes,
    float          *out_w_perm,
    size_t          out_w_perm_bytes,
    void           *out_x_perm,
    size_t          out_x_perm_bytes,
    float          *out_aux_loss,
    size_t          out_aux_loss_bytes,
    amoe_stream_t   stream);

/* Struct-packed argument block for FFI/C11 callers of alien_moe_gate_dispatch(). */
typedef struct AlienMoeGateDispatchArgs {
    const void *x_bf16;
    size_t      x_bytes;
    const void *router_logits;
    size_t      logits_bytes;
    int32_t     logits_is_bf16;
    int32_t     num_tokens;
    float       aux_alpha;
    int32_t     _pad0;
    int32_t    *out_topk_idx;
    size_t      out_topk_idx_bytes;
    float      *out_topk_w;
    size_t      out_topk_w_bytes;
    int32_t    *out_counts;
    size_t      out_counts_bytes;
    int32_t    *out_offsets;
    size_t      out_offsets_bytes;
    int32_t    *out_slot_map;
    size_t      out_slot_map_bytes;
    float      *out_w_perm;
    size_t      out_w_perm_bytes;
    void       *out_x_perm;
    size_t      out_x_perm_bytes;
    float      *out_aux_loss;
    size_t      out_aux_loss_bytes;
} AlienMoeGateDispatchArgs;

int32_t alien_moe_gate_dispatch_args(
    AlienMoeEngine                 *eng,
    const AlienMoeGateDispatchArgs *args,
    amoe_stream_t                   stream);

/* Offline/one-time W4T weight + group-major scale repacker. */
int32_t alien_moe_pack_w4(
    const uint8_t *raw_int4_rowmajor,
    size_t         raw_int4_bytes,
    const float   *raw_scales,
    size_t         raw_scales_bytes,
    void          *out_w4t,
    size_t         out_w4t_bytes,
    float         *out_scales,
    size_t         out_scales_bytes,
    int32_t        num_experts,
    int32_t        out_features,
    int32_t        in_features,
    amoe_stream_t  stream);

/* Destroy engine; quarantines (leaks) pinned buffers/arena if shared or fault-readback quiescence fails. */
void alien_moe_destroy(AlienMoeEngine *eng);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_MOE_CUDA_H */
