#ifndef AS_TP_ENGINE_CUH
#define AS_TP_ENGINE_CUH

#include "alien_serve_cuda.h"
#include "as_tp_helpers.cuh"
#include "as_kernels.cuh"
#include "as_tp_kernels.cuh"
#include "as_fsm.h"

#include <cublasLt.h>
#include <cuda_runtime.h>
#include <cuda_bf16.h>
#include <cuda_fp16.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <string>
#include <thread>
#include <unordered_map>
#include <vector>
#include <unistd.h>

/* ============================================================================
 * Linear Weight Representation & Per-Rank / Multi-GPU Engine State
 * ============================================================================ */
struct AwqMatrix {
    uint32_t* qw = nullptr;            /* [N, K/8] row-major */
    uint4*    qw_marlin = nullptr;     /* [K/32, N] 128-bit coalesced pre-interleaved */
    float*    scales = nullptr;        /* [N, K/128] exact FP32 scales widened from F16 */
    uint8_t*  zeros = nullptr;         /* [N, K/128] exact 4-bit zero-points */
    uint32_t* sz_col = nullptr;        /* [K/128, N] packed __half2(-(1024+z), scale) */
    uint32_t* sz_row = nullptr;        /* [N, K/128] packed __half2(-(1024+z), scale) */
    int32_t N = 0, K = 0;
};

struct LayerWeights {
    __nv_bfloat16* input_ln = nullptr;
    __nv_bfloat16* post_attn_ln = nullptr;
    __nv_bfloat16* q_norm = nullptr;   /* Qwen3 only */
    __nv_bfloat16* k_norm = nullptr;   /* Qwen3 only */

    /* BF16 sharded weights */
    __nv_bfloat16* w_qkv = nullptr;     /* [(Q_local + 2*KV_local)*128, H] */
    __nv_bfloat16* w_o = nullptr;       /* [H, Q_local*128] */
    __nv_bfloat16* w_gate_up = nullptr; /* [2*FFN_local, H] */
    __nv_bfloat16* w_down = nullptr;    /* [H, FFN_local] */

    /* AWQ W4A16 sharded weights */
    AwqMatrix awq_qkv;
    AwqMatrix awq_o;
    AwqMatrix awq_gate_up;
    AwqMatrix awq_down;
};

struct LtPlan {
    cublasLtMatmulDesc_t op_desc = nullptr;
    cublasLtMatrixLayout_t a_desc = nullptr;
    cublasLtMatrixLayout_t b_desc = nullptr;
    cublasLtMatrixLayout_t c_desc = nullptr;
    cublasLtMatmulAlgo_t algo{};
    bool has_algo = false;
};

struct LtPlanKey {
    int32_t M = 0;
    int32_t N = 0;
    int32_t K = 0;
    bool operator==(const LtPlanKey& o) const {
        return M == o.M && N == o.N && K == o.K;
    }
};

struct LtPlanKeyHash {
    size_t operator()(const LtPlanKey& k) const {
        uint64_t h = (uint64_t)(uint32_t)k.M * 0x9E3779B97F4A7C15ULL;
        h ^= (uint64_t)(uint32_t)k.N * 0xBF58476D1CE4E5B9ULL + 0x9E3779B97F4A7C15ULL + (h << 6) + (h >> 2);
        h ^= (uint64_t)(uint32_t)k.K * 0x94D049BB133111EBULL + 0x9E3779B97F4A7C15ULL + (h << 6) + (h >> 2);
        return (size_t)h;
    }
};

static const int32_t kTpGraphBuckets[] = {1, 2, 4, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256};
static const int32_t kNumTpGraphBuckets = (int32_t)(sizeof(kTpGraphBuckets) / sizeof(kTpGraphBuckets[0]));

/* mb=2 (two-microbatch PeerDMA overlap) bucket eligibility, one bit per kTpGraphBuckets index.
 * Structural precondition (every mode): even captured decode bucket B >= 32.
 *   enable_mb_overlap == 1  -> every structurally eligible bucket (explicit opt-in, Gate A mb=2 cells).
 *   enable_mb_overlap == -1 -> calibrated AUTO policy keyed on quantization mode (Wave 2A/2B,
 *                              gate_a_logs/ar_cutoff_calibration.json, us/step mb=2 vs PeerDMA single):
 *       BF16: never. Each half-batch re-streams the full ~32 GB/rank weight set, so mb=2 loses at
 *             every B >= 32 (B=32 51.1 vs 35.8 ms, B=64 60.7 vs 41.6 ms, B=256 108.1 vs 103.7 ms).
 *       AWQ : only where it measurably wins: B=96 (52.7 vs 58.9 ms), B=128 (65.3 vs 67.4 ms),
 *             B=256 (111.2 vs 119.5 ms); it loses at B=32..64 and B=192.
 *   enable_mb_overlap == 0  -> none. */
static inline int32_t as_graph_bucket_index(int32_t B) {
    for (int32_t i = 0; i < kNumTpGraphBuckets; ++i) {
        if (kTpGraphBuckets[i] == B) return i;
    }
    return -1;
}

static inline uint32_t as_mb2_structural_mask() {
    uint32_t m = 0u;
    for (int32_t i = 0; i < kNumTpGraphBuckets; ++i) {
        if (kTpGraphBuckets[i] >= 32 && (kTpGraphBuckets[i] % 2) == 0) m |= (1u << i);
    }
    return m;
}

static inline uint32_t as_mb2_bucket_mask(int32_t enable_mb_overlap, int32_t quant_mode) {
    if (enable_mb_overlap == 0) return 0u;
    const uint32_t structural = as_mb2_structural_mask();
    if (enable_mb_overlap == 1) return structural;
    if (quant_mode != AS_QUANT_AWQ_INT4) return 0u;
    uint32_t m = 0u;
    static const int32_t kAwqMb2Buckets[] = {96, 128, 256};
    for (int32_t b : kAwqMb2Buckets) {
        const int32_t i = as_graph_bucket_index(b);
        if (i >= 0) m |= (1u << i);
    }
    return m & structural;
}

static inline int32_t as_cublaslt_m_eff(int32_t M) {
    if (M <= 0) return 0;
    if (M <= 32) return M;
    static const int32_t kBuckets[] = {
        48, 64, 96, 128, 160, 192, 256, 320, 384, 448, 512, 544, 576, 640, 768, 896,
        1024, 1088, 1152, 1280, 1536, 1792, 2048, 2112, 2304, 2560, 3072, 3584, 4096
    };
    for (int32_t b : kBuckets) {
        if (M <= b) return b;
    }
    return ((M + 63) / 64) * 64;
}

struct AsRankState {
    int32_t dev_id = 0;
    int32_t sm_count = 0;
    int32_t v_off = 0;
    int32_t v_local = 0;

    cudaStream_t     compute_stream = nullptr;
    cudaStream_t     comm_stream = nullptr;
    cublasLtHandle_t lt_handle = nullptr;
    void*            lt_workspace = nullptr;
    size_t           lt_workspace_bytes = 32ULL * 1024 * 1024;
    std::unordered_map<AsLtKey, LtPlan, AsLtKeyHash> lt_cache;

    /* Model weights (replicated + sharded) */
    __nv_bfloat16* d_embed = nullptr;      /* [V, H] */
    __nv_bfloat16* d_norm = nullptr;       /* [H] */
    __nv_bfloat16* d_lm_head = nullptr;    /* [v_local, H] */
    float*         d_inv_freq = nullptr;   /* [64] */
    std::vector<LayerWeights> layers;

    /* Sharded KV cache & replicated block table */
    __nv_bfloat16* d_kv_cache = nullptr;
    int32_t*       d_block_table = nullptr;

    /* Activation & scratch buffers (sized to max_m_eff) */
    __nv_bfloat16* d_hidden = nullptr;
    __nv_bfloat16* d_norm_buf = nullptr;
    __nv_bfloat16* d_qkv = nullptr;
    __nv_bfloat16* d_q = nullptr;
    __nv_bfloat16* d_attn_out = nullptr;
    __nv_bfloat16* d_proj_out = nullptr;   /* Used for TP=1 */
    __nv_bfloat16* d_gate_up = nullptr;
    __nv_bfloat16* d_mlp_act = nullptr;
    __nv_bfloat16* d_logits_hidden = nullptr;
    __nv_bfloat16* d_logits_local = nullptr; /* [AS_MAX_BATCH, v_local] */
    __nv_bfloat16* d_logits_full = nullptr;  /* Rank 0 only when tp_size > 1: [AS_MAX_BATCH, V] */
    __nv_bfloat16* d_awq_dequant = nullptr;
    __half*        d_x_f16 = nullptr;

    float*         d_gemv_partial = nullptr;
    float*         d_dec_o = nullptr;
    float*         d_dec_m = nullptr;
    float*         d_dec_l = nullptr;
    int32_t*       d_shared_blks = nullptr;

    /* Double-buffered step descriptors / metadata / outputs */
    AsStepDesc*    d_desc[AS_PIPELINE_SLOTS]{};
    AsTpStepMeta*  d_tp_meta[AS_PIPELINE_SLOTS]{};
    int32_t*       d_sampled[AS_PIPELINE_SLOTS]{};
    cudaEvent_t    ev_done[AS_PIPELINE_SLOTS]{};

    /* TP collective slab & device-side epoch/abort counters */
    uint8_t*       d_comm_slab = nullptr;
    __nv_bfloat16* p2p_stage = nullptr;
    __nv_bfloat16* d_proj_o = nullptr;
    __nv_bfloat16* d_proj_d = nullptr;
    __nv_bfloat16* dma_recv_o = nullptr;
    __nv_bfloat16* dma_recv_d = nullptr;
    AsTpPaddedU32* d_fused_flags = nullptr;
    AsTpPaddedU32* d_dma_flags = nullptr;

    uint32_t*      d_local_abort = nullptr;
    uint32_t*      d_fused_epoch = nullptr; /* [AS_TP_MAX_FUSED_ROWS] */
    uint32_t*      d_dma_sig_ep = nullptr;  /* [4]: 0=O(A), 1=O(B), 2=D(A), 3=D(B) */
    uint32_t*      d_dma_wait_ep = nullptr; /* [4] */

    /* Device-mapped aliases of portable pinned host control buffers */
    uint32_t*       h_abort_dev = nullptr;
    __nv_bfloat16*  h_host_stage_dev = nullptr;
    AsTpPaddedU32*  h_host_flags_dev = nullptr;
    AsTpArgmaxCand* h_argmax_buf_dev = nullptr;
    AsTpPaddedU64*  h_argmax_flags_dev = nullptr;
    int32_t*        h_sampled_shared_dev = nullptr;
    AsTpPaddedU64*  h_sampled_flag_dev = nullptr;

    /* Per-rank synchronization events */
    cudaEvent_t    ev_ready[4]{};
    cudaEvent_t    ev_src_done[4]{};
    cudaEvent_t    ev_comm_join = nullptr;
    cudaEvent_t    ev_d2h[2]{};
    cudaEvent_t    ev_h2d[2]{};
    cudaEvent_t    ev_logits_rdy = nullptr;
    cudaEvent_t    ev_logits_d2h = nullptr;
    cudaEvent_t    ev_drain_compute = nullptr;
    cudaEvent_t    ev_drain_comm = nullptr;

    /* Per-rank captured CUDA Graphs */
    cudaGraphExec_t decode_graphs[16][AS_PIPELINE_SLOTS]{};
    cudaGraphExec_t decode_graphs_cascade[16][AS_PIPELINE_SLOTS]{};

    int32_t last_err = 0;
    int64_t weight_bytes = 0;
    int64_t kv_cache_bytes = 0;
    int64_t scratch_bytes = 0;
};

struct AsEngine {
    AsModelInfo      info{};
    AsTpConfig       tp_cfg{};
    AsVocabShardPlan vocab_plan{};
    AsCommSlabPlan   slab_plan{};
    AsRankState      ranks[AS_TP_MAX_RANKS];

    int32_t tp_size = 1;
    int32_t Q_local = 0;
    int32_t KV_local = 0;
    int32_t FFN_local = 0;
    int32_t max_m_eff = AS_MAX_TOKENS;
    int32_t max_fused_rows = 0;
    int32_t ar_cutoff_bytes = AS_TP_DEFAULT_AR_CUTOFF;
    int32_t timeout_ms = AS_TP_DEFAULT_TIMEOUT_MS;
    int32_t host_deadline_ms = AS_TP_DEFAULT_HOST_FLOOR_MS;

    bool    p2p_all_pairs = false;
    bool    peer_dma_qualified = false;
    bool    u64_atomic_ok = false;      /* Startup u64 single-copy atomicity self-test result */
    bool    mb_overlap_enabled = false;  /* true iff mb2_bucket_mask != 0 (and PeerDMA qualified) */
    uint32_t mb2_bucket_mask = 0u;       /* per-kGraphBuckets-index mb=2 eligibility (as_mb2_bucket_mask) */
    bool    graphs_enabled = false;
    bool    startup_tuning = false;
    int32_t active_small_transport = AS_TP_TRANSPORT_AUTO;
    int32_t tp_graph_mode = AS_TP_GRAPH_NONE;
    int32_t decode_graph_mode[16]{};

    /* Lock-free atomic status fields */
    std::atomic<bool>    poisoned{false};
    std::atomic<bool>    drain_claimed{false};
    std::atomic<int32_t> active_drain_ms{0};
    std::atomic<int32_t> last_step_transport{AS_TP_TRANSPORT_AUTO};
    std::atomic<int32_t> last_step_schedule{AS_TP_SCHED_NONE};
    std::atomic<int32_t> last_step_used_graph{0};

    /* Strict lock hierarchy: launch_mu -> drain_mu -> state_mu (NEVER hold state_mu while polling GPU) */
    std::timed_mutex launch_mu;
    std::mutex drain_mu;
    std::mutex state_mu;

    /* Single-owner drain completion notification (leaf lock; never acquires launch_mu/drain_mu/state_mu) */
    std::mutex drain_done_mu;
    std::condition_variable drain_done_cv;
    bool drain_done = false;

    /* Host block-table overlay validator & completion tracking (under state_mu) */
    AsHostBlockValidator validator;
    uint64_t slot_deadline_ns[AS_PIPELINE_SLOTS]{};
    int32_t  slot_tokens[AS_PIPELINE_SLOTS]{};
    uint64_t last_completed_launch_seq = 0ULL;
    int32_t  last_completed_tokens = 0;
    int32_t  last_completed_logits_rows = 0;
    int32_t  last_completed_slot = 0;

    /* Pinned host descriptors & results */
    AsStepDesc*   h_desc[AS_PIPELINE_SLOTS]{};
    AsTpStepMeta* h_tp_meta[AS_PIPELINE_SLOTS]{};
    AsStepResult* h_res[AS_PIPELINE_SLOTS]{};

    /* Portable mapped host control buffers (64B cacheline aligned) */
    AsTpPaddedU32*  h_abort_host = nullptr;
    volatile uint32_t* h_abort = nullptr;
    __nv_bfloat16*  h_host_stage = nullptr;
    AsTpPaddedU32*  h_host_flags = nullptr;
    __nv_bfloat16*  h_dma_host_stage = nullptr;
    AsTpArgmaxCand* h_argmax_buf = nullptr;
    AsTpPaddedU64*  h_argmax_flags = nullptr;
    int32_t*        h_sampled_shared = nullptr;
    AsTpPaddedU64*  h_sampled_flag = nullptr;
    __nv_bfloat16*  h_logits_stage = nullptr;

    /* Gate A test hooks (parsed once at creation) */
    int32_t  test_min_bucket = 0;
    int32_t  test_jitter_us = 0;
    int32_t  test_stall_rank1_ms = 0;
    int32_t  test_hang_ms = 0;
    uint64_t test_seed_logits_gen = 0ULL;
    bool     test_force_no_p2p = false;       /* Simulate !p2p_all_pairs (skip peer enable) */
    bool     test_force_no_dma_qual = false;  /* Simulate PeerDMA self-test FAIL with p2p_all_pairs */
    bool     test_threaded_graph_launch = false; /* Per-rank host threads for decode graph launches */

    /* Peer-access pairs (rank r -> rank p) acquired from the process-wide refcounted registry */
    bool     peer_acquired[AS_TP_MAX_RANKS][AS_TP_MAX_RANKS]{};

    /* Single-GPU (origin/main Wave 3 + AWQ Outer-128 / Hopper WGMMA / AlienFSM / SpecDecode) state */
    bool use_tp_engine = false;
    bool tp_strict_mode = false;
    cudaStream_t stream = nullptr;
    cublasLtHandle_t lt_handle = nullptr;
    void* lt_workspace = nullptr;
    size_t lt_workspace_bytes = 64 * 1024 * 1024;
    std::unordered_map<LtPlanKey, LtPlan, LtPlanKeyHash> lt_cache;

    __nv_bfloat16* d_embed = nullptr;
    __nv_bfloat16* d_norm = nullptr;
    __nv_bfloat16* d_lm_head = nullptr;
    float*         d_inv_freq = nullptr;
    std::vector<LayerWeights> layers;

    __nv_bfloat16* d_kv_cache = nullptr;
    int32_t*       d_block_table = nullptr;

    __nv_bfloat16* d_hidden = nullptr;
    __nv_bfloat16* d_norm_buf = nullptr;
    __nv_bfloat16* d_qkv = nullptr;
    __nv_bfloat16* d_q = nullptr;
    __nv_bfloat16* d_attn_out = nullptr;
    __nv_bfloat16* d_proj_out = nullptr;
    __nv_bfloat16* d_gate_up = nullptr;
    __nv_bfloat16* d_mlp_act = nullptr;
    __nv_bfloat16* d_logits_hidden = nullptr;
    __nv_bfloat16* d_logits = nullptr;
    __nv_bfloat16* d_awq_dequant = nullptr;
    __half*        d_x_f16 = nullptr;

    float* d_gemv_partial = nullptr;
    float* d_dec_o = nullptr;
    float* d_dec_m = nullptr;
    float* d_dec_l = nullptr;
    int32_t* d_shared_blks = nullptr;

    as_fsm::FsmManager fsm;
    int32_t* d_fsm_schema_id = nullptr;
    int32_t* d_fsm_state = nullptr;
    uint8_t  h_fsm_bound[AS_MAX_BATCH]{};
    int32_t  h_fsm_bind_pos[AS_PIPELINE_SLOTS][AS_MAX_BATCH]{};
    int32_t  fsm_bound_count = 0;

    AsStepDesc*   d_desc[AS_PIPELINE_SLOTS]{};
    int32_t*      d_sampled[AS_PIPELINE_SLOTS]{};
    int32_t*      d_spec_out[AS_PIPELINE_SLOTS]{};
    cudaEvent_t   ev_done[AS_PIPELINE_SLOTS]{};
    bool          slot_bad[AS_PIPELINE_SLOTS]{};

    int32_t cuda_arch = 800;
    int32_t last_err = 0;
    cudaGraphExec_t decode_graphs[20][AS_PIPELINE_SLOTS]{};
    cudaGraphExec_t decode_graphs_cascade[20][AS_PIPELINE_SLOTS]{};
    cudaGraphExec_t spec_verify_graphs[AS_SPEC_MAX_K][AS_PIPELINE_SLOTS]{};
};

/* Startup self-test spin timeout: 2 s floor, extended to the resolved collective timeout_ms so that
 * slow-but-correct execution (e.g. under compute-sanitizer instrumentation with a raised
 * ALIEN_SERVE_TP_TIMEOUT_MS) is not misclassified as a failed PeerDMA / u64-atomicity qualification. */
static inline uint64_t as_selftest_timeout_ns(const AsEngine* eng) {
    const int64_t ms = std::max<int64_t>(2000, (int64_t)eng->timeout_ms);
    return (uint64_t)ms * 1000000ULL;
}

/* ============================================================================
 * Poison Latch & Serialized Bounded Drain Escalation
 * ============================================================================ */
static inline int32_t as_compute_drain_budget_locked(const AsEngine* eng) {
    int64_t sum_inflight_tokens = 0;
    for (int32_t s = 0; s < AS_PIPELINE_SLOTS; ++s) {
        if (eng->validator.is_slot_busy(s)) {
            sum_inflight_tokens += (int64_t)eng->slot_tokens[s];
        }
    }
    return (sum_inflight_tokens > 256)
        ? std::max<int32_t>(500, eng->host_deadline_ms)
        : 500;
}

static inline int32_t as_publish_active_drain_ms(AsEngine* eng, int32_t local_budget) {
    int32_t cur = eng->active_drain_ms.load(std::memory_order_acquire);
    while (cur < local_budget &&
           !eng->active_drain_ms.compare_exchange_weak(
               cur, local_budget, std::memory_order_acq_rel, std::memory_order_acquire)) {
    }
    return std::max(cur, local_budget);
}

static int32_t as_trigger_poison_and_drain(AsEngine* eng, int32_t err_code, bool caller_holds_launch_mu = false) {
    if (!eng) return err_code;
    /* Step 1: Lock-free poison latch + GPU abort flag (interrupts spinning GPU collectives immediately) */
    eng->poisoned.store(true, std::memory_order_release);
    if (eng->h_abort) {
        as_abort_store_release(eng->h_abort, 1u);
    }

    /* Step 2: Single-owner drain election. Only the first caller to claim `drain_claimed` runs
     * the bounded `launch_mu` wait + GPU stream fence drain (and escalates to `_exit(1)` on error
     * or timeout). Any second concurrent caller never independently times out or calls `_exit(1)`:
     * - If `caller_holds_launch_mu`, return `err_code` immediately so the launcher releases
     *   `launch_mu` and unblocks the sole drain owner (zero deadlock).
     * - Otherwise wait on `drain_done_cv` until the sole drain owner finishes cleanly. */
    if (eng->drain_claimed.exchange(true, std::memory_order_acq_rel)) {
        if (caller_holds_launch_mu) {
            return err_code;
        }
        std::unique_lock<std::mutex> lk_done(eng->drain_done_mu);
        eng->drain_done_cv.wait(lk_done, [&]() { return eng->drain_done; });
        return err_code;
    }

    /* Sole drain owner: compute and publish monotonic active_drain_ms BEFORE waiting on launch_mu */
    int32_t local_budget = 500;
    {
        std::lock_guard<std::mutex> lk(eng->state_mu);
        local_budget = as_compute_drain_budget_locked(eng);
    }
    const int32_t wait_ms = as_publish_active_drain_ms(eng, local_budget);

    /* Serialize against any paused launcher (launch_mu -> drain_mu -> state_mu) so no
     * launcher can enqueue CUDA work after drain records its fence events. Bound the wait so a
     * wedged launcher escalates cleanly to _exit(1). */
    std::unique_lock<std::timed_mutex> lk_launch(eng->launch_mu, std::defer_lock);
    if (!caller_holds_launch_mu) {
        if (!lk_launch.try_lock_for(std::chrono::milliseconds(wait_ms))) {
            fprintf(stderr,
                    "[AlienServe FATAL] Timed out waiting %d ms for launcher to release launch_mu during poison drain (rc=%d); terminating via _exit(1)\n",
                    wait_ms, err_code);
            fflush(stderr);
            _exit(1);
        }
    }

    std::lock_guard<std::mutex> lk_drain(eng->drain_mu);
    int32_t drain_ms = 500;
    {
        std::lock_guard<std::mutex> lk(eng->state_mu);
        const int32_t cur_budget = as_compute_drain_budget_locked(eng);
        /* Publish active_drain_ms atomically BEFORE marking slots AS_SLOT_ABORTED */
        drain_ms = as_publish_active_drain_ms(eng, cur_budget);
        eng->validator.abort_all_slots();
    }

    cudaEvent_t evs[AS_TP_MAX_RANKS * 2]{};
    int32_t     devs[AS_TP_MAX_RANKS * 2]{};
    int32_t     cnt = 0;
    for (int32_t r = 0; r < eng->tp_size; ++r) {
        AsRankState& rk = eng->ranks[r];
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) {
            fprintf(stderr,
                    "[AlienServe FATAL] cudaSetDevice(%d) failed during poison drain (rc=%d); terminating via _exit(1)\n",
                    rk.dev_id, err_code);
            fflush(stderr);
            _exit(1);
        }
        if (rk.compute_stream) {
            if (!rk.ev_drain_compute ||
                cudaEventRecord(rk.ev_drain_compute, rk.compute_stream) != cudaSuccess) {
                fprintf(stderr,
                        "[AlienServe FATAL] cudaEventRecord(ev_drain_compute) failed on rank %d during poison drain (rc=%d); terminating via _exit(1)\n",
                        r, err_code);
                fflush(stderr);
                _exit(1);
            }
            evs[cnt]  = rk.ev_drain_compute;
            devs[cnt] = rk.dev_id;
            ++cnt;
        }
        if (rk.comm_stream) {
            if (!rk.ev_drain_comm ||
                cudaEventRecord(rk.ev_drain_comm, rk.comm_stream) != cudaSuccess) {
                fprintf(stderr,
                        "[AlienServe FATAL] cudaEventRecord(ev_drain_comm) failed on rank %d during poison drain (rc=%d); terminating via _exit(1)\n",
                        r, err_code);
                fflush(stderr);
                _exit(1);
            }
            evs[cnt]  = rk.ev_drain_comm;
            devs[cnt] = rk.dev_id;
            ++cnt;
        }
    }

    const uint64_t drain_deadline = as_deadline_from_now_ms(drain_ms);
    /* Pass nullptr for poisoned/h_abort so poller waits purely for drain completion, CUDA error, or deadline */
    int32_t drain_rc = as_poll_events_with_deadline(evs, devs, cnt, drain_deadline, nullptr, nullptr);
    if (drain_rc != 0) {
        if (drain_rc == -300) {
            fprintf(stderr,
                    "[AlienServe FATAL] GPU drain exceeded %d ms after poison (rc=%d); terminating via _exit(1)\n",
                    drain_ms, err_code);
        } else {
            fprintf(stderr,
                    "[AlienServe FATAL] GPU drain CUDA error (drain_rc=%d, rc=%d); terminating via _exit(1)\n",
                    drain_rc, err_code);
        }
        fflush(stderr);
        _exit(1);
    }
    {
        std::lock_guard<std::mutex> lk_done(eng->drain_done_mu);
        eng->drain_done = true;
    }
    eng->drain_done_cv.notify_all();
    return err_code;
}

/* ============================================================================
 * Per-Rank cuBLASLt Wrapper (Collision-Free AsLtKey) & Linear Dispatch
 * ============================================================================ */
static void run_cublaslt_bf16_rank(
    AsEngine* eng,
    AsRankState& rk,
    __nv_bfloat16* C,
    const __nv_bfloat16* A,
    const __nv_bfloat16* W,
    int32_t M, int32_t N, int32_t K
) {
    if (M <= 0 || rk.last_err != 0) return;
    int32_t M_eff = as_cublaslt_m_eff(M);
    AsLtKey key{M_eff, N, K};
    auto it = rk.lt_cache.find(key);
    LtPlan* plan = nullptr;
    if (it == rk.lt_cache.end()) {
        LtPlan p{};
        cublasOperation_t trans_t = CUBLAS_OP_T;
        cublasOperation_t trans_n = CUBLAS_OP_N;
        if (cublasLtMatmulDescCreate(&p.op_desc, CUBLAS_COMPUTE_32F, CUDA_R_32F) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulDescSetAttribute(p.op_desc, CUBLASLT_MATMUL_DESC_TRANSA, &trans_t, sizeof(trans_t)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatmulDescSetAttribute(p.op_desc, CUBLASLT_MATMUL_DESC_TRANSB, &trans_n, sizeof(trans_n)) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatrixLayoutCreate(&p.a_desc, CUDA_R_16BF, K, N, K) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatrixLayoutCreate(&p.b_desc, CUDA_R_16BF, K, M_eff, K) != CUBLAS_STATUS_SUCCESS ||
            cublasLtMatrixLayoutCreate(&p.c_desc, CUDA_R_16BF, N, M_eff, N) != CUBLAS_STATUS_SUCCESS) {
            if (p.op_desc) cublasLtMatmulDescDestroy(p.op_desc);
            if (p.a_desc) cublasLtMatrixLayoutDestroy(p.a_desc);
            if (p.b_desc) cublasLtMatrixLayoutDestroy(p.b_desc);
            if (p.c_desc) cublasLtMatrixLayoutDestroy(p.c_desc);
            rk.last_err = -201;
            return;
        }

        cublasLtMatmulPreference_t pref = nullptr;
        cublasLtMatmulPreferenceCreate(&pref);
        cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MAX_WORKSPACE_BYTES,
                                             &rk.lt_workspace_bytes, sizeof(rk.lt_workspace_bytes));
#ifndef AS_MOCK_CUDA_RUNTIME_H
        uint32_t red_mask = CUBLASLT_REDUCTION_SCHEME_NONE |
                            CUBLASLT_REDUCTION_SCHEME_COMPUTE_TYPE |
                            CUBLASLT_REDUCTION_SCHEME_OUTPUT_TYPE;
        cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_REDUCTION_SCHEME_MASK,
                                             &red_mask, sizeof(red_mask));
#endif
        cublasLtMatmulHeuristicResult_t heur[12]{};
        int returned = 0;
        cublasStatus_t heur_rc = cublasLtMatmulAlgoGetHeuristic(
            rk.lt_handle, p.op_desc, p.a_desc, p.b_desc, p.c_desc, p.c_desc,
            pref, 12, heur, &returned);
        cublasLtMatmulPreferenceDestroy(pref);
        if (heur_rc != CUBLAS_STATUS_SUCCESS || returned <= 0) {
            cublasLtMatmulDescDestroy(p.op_desc);
            cublasLtMatrixLayoutDestroy(p.a_desc);
            cublasLtMatrixLayoutDestroy(p.b_desc);
            cublasLtMatrixLayoutDestroy(p.c_desc);
            rk.last_err = -201;
            return;
        }

        int best_idx = -1;
        int32_t min_sk = 1000000;
        int32_t cand_sk[12];
        bool    cand_ok[12];
        for (int i = 0; i < returned; ++i) {
            int32_t sk_val = 0;
            size_t sz_out = 0;
            cand_ok[i] = (heur[i].state == CUBLAS_STATUS_SUCCESS &&
                          cublasLtMatmulAlgoConfigGetAttribute(&heur[i].algo, CUBLASLT_ALGO_CONFIG_SPLITK_NUM,
                                                               &sk_val, sizeof(sk_val), &sz_out) == CUBLAS_STATUS_SUCCESS &&
                          sz_out == sizeof(sk_val));
            cand_sk[i] = sk_val;
            if (cand_ok[i] && sk_val < min_sk) min_sk = sk_val;
        }
        int32_t sk_cap = (min_sk <= 2) ? 2 : min_sk;
        for (int i = 0; i < returned; ++i) {
            if (cand_ok[i] && cand_sk[i] <= sk_cap) { best_idx = i; break; }
        }
        if (best_idx < 0) {
            cublasLtMatmulDescDestroy(p.op_desc);
            cublasLtMatrixLayoutDestroy(p.a_desc);
            cublasLtMatrixLayoutDestroy(p.b_desc);
            cublasLtMatrixLayoutDestroy(p.c_desc);
            rk.last_err = -200;
            return;
        }

        cudaStreamCaptureStatus cap_st = cudaStreamCaptureStatusNone;
        cudaStreamIsCapturing(rk.compute_stream, &cap_st);
        if (returned > 1 && cap_st == cudaStreamCaptureStatusNone && M_eff >= 32 && eng->startup_tuning) {
            float alpha_t = 1.0f, beta_t = 0.0f;
            float best_ms = 1e9f;
            bool have_best = false;
            cudaEvent_t e0 = nullptr, e1 = nullptr;
            if (cudaEventCreate(&e0) == cudaSuccess && cudaEventCreate(&e1) == cudaSuccess) {
                for (int i = 0; i < returned; ++i) {
                    if (!cand_ok[i] || cand_sk[i] > sk_cap) continue;
                    if (cublasLtMatmul(rk.lt_handle, p.op_desc, &alpha_t, W, p.a_desc, A, p.b_desc,
                                       &beta_t, C, p.c_desc, C, p.c_desc, &heur[i].algo,
                                       rk.lt_workspace, rk.lt_workspace_bytes, rk.compute_stream) != CUBLAS_STATUS_SUCCESS)
                        continue;
                    if (cudaEventRecord(e0, rk.compute_stream) != cudaSuccess) continue;
                    bool ok = true;
                    for (int iter = 0; iter < 3; ++iter) {
                        if (cublasLtMatmul(rk.lt_handle, p.op_desc, &alpha_t, W, p.a_desc, A, p.b_desc,
                                           &beta_t, C, p.c_desc, C, p.c_desc, &heur[i].algo,
                                           rk.lt_workspace, rk.lt_workspace_bytes, rk.compute_stream) != CUBLAS_STATUS_SUCCESS) {
                            ok = false; break;
                        }
                    }
                    if (!ok || cudaEventRecord(e1, rk.compute_stream) != cudaSuccess ||
                        cudaEventSynchronize(e1) != cudaSuccess)
                        continue;
                    float ms = 1e9f;
                    if (cudaEventElapsedTime(&ms, e0, e1) != cudaSuccess) continue;
                    if (!have_best || ms < best_ms * 0.95f) {
                        best_ms = ms;
                        best_idx = i;
                        have_best = true;
                    }
                }
            }
            if (e0) cudaEventDestroy(e0);
            if (e1) cudaEventDestroy(e1);
        }
        p.algo = heur[best_idx].algo;
        p.has_algo = true;
        auto res = rk.lt_cache.emplace(key, p);
        plan = &res.first->second;
    } else {
        plan = &it->second;
    }

    float alpha = 1.0f, beta = 0.0f;
    cublasStatus_t st = cublasLtMatmul(
        rk.lt_handle, plan->op_desc, &alpha, W, plan->a_desc, A, plan->b_desc,
        &beta, C, plan->c_desc, C, plan->c_desc,
        plan->has_algo ? &plan->algo : nullptr,
        rk.lt_workspace, rk.lt_workspace_bytes, rk.compute_stream);
    if (st != CUBLAS_STATUS_SUCCESS) rk.last_err = -100 - (int32_t)st;
}

static void run_linear_rank(
    AsEngine* eng,
    AsRankState& rk,
    __nv_bfloat16* Y,
    const __nv_bfloat16* X,
    const __nv_bfloat16* W_bf16,
    const AwqMatrix* W_awq,
    const AsStepDesc* d_desc,
    int32_t M_bucket,
    int32_t M_override,
    int32_t N, int32_t K
) {
    if (M_bucket <= 0 || rk.last_err != 0) return;
    cudaStream_t st = rk.compute_stream;
    if (W_awq != nullptr && W_awq->qw != nullptr) {
        if (M_bucket == 1) {
            dim3 grd((N + 7) / 8);
            k_awq_gemv_m1_lop3<2><<<grd, 128, 0, st>>>(Y, X, W_awq->qw, W_awq->sz_row, N, K);
        } else if (M_bucket <= 384) {
            k_bf16_to_f16_vec<<<(((M_bucket * K) / 8) + 255) / 256, 256, 0, st>>>(rk.d_x_f16, X, M_bucket * K);
            int32_t max_g = K >> 7;
            int32_t sk = 1;
            if (M_bucket <= 16) {
                sk = (K >= 8192 && N <= 6144) ? 16 : ((N <= 6144) ? 8 : 3);
                if (sk > max_g) sk = max_g;
                dim3 g((N + 127) / 128, 1, sk);
                k_awq_marlin_v4<1><<<g, 128, 0, st>>>(Y, rk.d_gemv_partial, rk.d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
            } else if (M_bucket <= 32) {
                sk = (K >= 8192 && N <= 6144) ? 16 : ((N <= 4096) ? 6 : ((N <= 6144) ? 4 : 2));
                if (sk > max_g) sk = max_g;
                dim3 g((N + 127) / 128, 1, sk);
                k_awq_marlin_v4<2><<<g, 128, 0, st>>>(Y, rk.d_gemv_partial, rk.d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
            } else if (M_bucket <= 48) {
                sk = (K >= 8192 && N <= 6144) ? 8 : ((N <= 4096) ? 6 : ((N <= 6144) ? 4 : 3));
                if (sk > max_g) sk = max_g;
                dim3 g((N + 127) / 128, 1, sk);
                k_awq_marlin_v4<3><<<g, 128, 0, st>>>(Y, rk.d_gemv_partial, rk.d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
            } else {
                int32_t gy = (M_bucket + 63) / 64;
                if (M_bucket <= 64)       sk = (K >= 8192 && N <= 6144) ? 8 : ((N <= 4096) ? 6 : ((N <= 6144) ? 4 : 1));
                else if (M_bucket <= 128) sk = (K >= 8192 && N <= 6144) ? 4 : ((N <= 6144) ? 3 : 1);
                else                      sk = (K >= 8192 && N <= 6144 && M_bucket <= 256) ? 2 : 1;
                if (sk > max_g) sk = max_g;
                dim3 g((N + 127) / 128, gy, sk);
                k_awq_marlin_v4<4><<<g, 128, 0, st>>>(Y, rk.d_gemv_partial, rk.d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
            }
            if (sk > 1) {
                dim3 rg(((N / 4) + 255) / 256, M_bucket);
                k_marlin_splitk_reduce<<<rg, 256, 0, st>>>(Y, rk.d_gemv_partial, d_desc, M_bucket, N, sk);
            }
        } else {
            dim3 dgrd(N, ((K / 8) + 255) / 256);
            k_awq_dequant_to_bf16<<<dgrd, 256, 0, st>>>(rk.d_awq_dequant, W_awq->qw, W_awq->sz_row, N, K);
            run_cublaslt_bf16_rank(eng, rk, Y, X, rk.d_awq_dequant, M_bucket, N, K);
        }
    } else {
        const bool tc_ok = ((K & 255) == 0) && (K >= 256);
        if (M_bucket == 1 && M_override == 0) {
            if (N >= 12288) {
                dim3 grd((N + 15) / 16);
                k_bf16_gemv_m1_2row<<<grd, 128, 0, st>>>(Y, X, W_bf16, N, K);
            } else if ((K & 7) == 0) {
                dim3 grd((N + 3) / 4);
                k_bf16_gemv_m1_fp32<4, 8><<<grd, 256, 0, st>>>(Y, X, W_bf16, N, K);
            } else {
                int32_t split_k = (K >= 8192) ? 8 : 4;
                dim3 grd((N + 3) / 4, split_k);
                k_bf16_gemv_m1_splitk<<<grd, 128, 0, st>>>(rk.d_gemv_partial, X, W_bf16, N, K, split_k);
                k_splitk_reduce_m1<<<(N + 255) / 256, 256, 0, st>>>(Y, rk.d_gemv_partial, N, split_k);
            }
        } else if (M_bucket <= 4 && tc_ok) {
            dim3 grd((N + 15) / 16);
            if (N >= 16384) {
                k_bf16_gemv_tc<1, 4><<<grd, AS_TCGEMV_WARPS * 32, 0, st>>>(Y, X, W_bf16, d_desc, M_override, M_bucket, N, K);
            } else {
                k_bf16_gemv_tc<1, 2><<<grd, AS_TCGEMV_WARPS * 32, 0, st>>>(Y, X, W_bf16, d_desc, M_override, M_bucket, N, K);
            }
        } else if (M_bucket == 8 || M_bucket == 12 || M_bucket == 16) {
            if (tc_ok) {
                dim3 grd((N + 15) / 16);
                if (M_bucket <= 8 && N >= 16384) {
                    k_bf16_gemv_tc<1, 4><<<grd, AS_TCGEMV_WARPS * 32, 0, st>>>(Y, X, W_bf16, d_desc, M_override, M_bucket, N, K);
                } else if (M_bucket <= 8) {
                    k_bf16_gemv_tc<1, 2><<<grd, AS_TCGEMV_WARPS * 32, 0, st>>>(Y, X, W_bf16, d_desc, M_override, M_bucket, N, K);
                } else {
                    k_bf16_gemv_tc<2, 2><<<grd, AS_TCGEMV_WARPS * 32, 0, st>>>(Y, X, W_bf16, d_desc, M_override, M_bucket, N, K);
                }
            } else {
                run_cublaslt_bf16_rank(eng, rk, Y, X, W_bf16, M_bucket, N, K);
            }
        } else if (M_bucket <= 4 && M_override == 0) {
            dim3 grd((N + 3) / 4);
            k_bf16_gemv_direct<4><<<grd, 128, 0, st>>>(Y, X, W_bf16, d_desc, M_override, N, K);
        } else {
            run_cublaslt_bf16_rank(eng, rk, Y, X, W_bf16, M_bucket, N, K);
        }
    }
}

static void run_lm_head_rank(
    AsEngine* eng,
    AsRankState& rk,
    int32_t B_logits_bucket,
    const AsStepDesc* d_desc
) {
    if (B_logits_bucket <= 0 || rk.last_err != 0) return;
    cudaStream_t st = rk.compute_stream;
    int32_t V_loc = rk.v_local;
    int32_t H = eng->info.hidden_size;
    const bool tc_ok = ((H & 255) == 0) && (H >= 256);
    if (B_logits_bucket == 1) {
        dim3 grd((V_loc + 15) / 16);
        k_bf16_gemv_m1_2row<<<grd, 128, 0, st>>>(rk.d_logits_local, rk.d_logits_hidden, rk.d_lm_head, V_loc, H);
    } else if (B_logits_bucket <= 8 && tc_ok) {
        /* Always pass M_override = B_logits_bucket so duplicate logits_tok_idx (num_logits_rows > num_tokens) works! */
        dim3 grd((V_loc + 15) / 16);
        k_bf16_gemv_tc<1, 4><<<grd, AS_TCGEMV_WARPS * 32, 0, st>>>(rk.d_logits_local, rk.d_logits_hidden, rk.d_lm_head, d_desc, B_logits_bucket, B_logits_bucket, V_loc, H);
    } else if (B_logits_bucket <= 16 && tc_ok) {
        dim3 grd((V_loc + 15) / 16);
        k_bf16_gemv_tc<2, 2><<<grd, AS_TCGEMV_WARPS * 32, 0, st>>>(rk.d_logits_local, rk.d_logits_hidden, rk.d_lm_head, d_desc, B_logits_bucket, B_logits_bucket, V_loc, H);
    } else if (B_logits_bucket <= 4) {
        dim3 grd((V_loc + 3) / 4);
        k_bf16_gemv_direct<4><<<grd, 128, 0, st>>>(rk.d_logits_local, rk.d_logits_hidden, rk.d_lm_head, d_desc, B_logits_bucket, V_loc, H);
    } else {
        run_cublaslt_bf16_rank(eng, rk, rk.d_logits_local, rk.d_logits_hidden, rk.d_lm_head, B_logits_bucket, V_loc, H);
    }
}

/* ============================================================================
 * Startup Self-Tests:
 * 1) Always-on u64 single-copy atomicity check across 0x00000000FFFFFFFF -> 0x0000000100000000
 * 2) Method 1 PeerDMA 16-layer B=32 rank-distinct bit-exact check (<20 ms budget).
 *    The receive lane is double-buffered by layer parity (L & 1), mirroring the O/D
 *    alternation of the production schedule: a peer can only publish layer L+2 after
 *    observing our layer-(L+1) flag, which our compute stream raises strictly after
 *    consuming layer L, so the probe itself is free of WAR races on the receive lane.
 * ============================================================================ */
static bool run_startup_u64_atomicity_selftest(AsEngine* eng) {
    if (eng->tp_size < 2) return true;

    AsTpPaddedU64* h_flag = nullptr;
    AsTpPaddedU32* h_done = nullptr;
    uint32_t* d_torn = nullptr;
    uint64_t* d_obs = nullptr;

    auto cleanup = [&]() {
        if (d_torn) { cudaSetDevice(eng->ranks[1].dev_id); cudaFree(d_torn); }
        if (d_obs)  { cudaSetDevice(eng->ranks[1].dev_id); cudaFree(d_obs); }
        if (h_flag) cudaFreeHost(h_flag);
        if (h_done) cudaFreeHost(h_done);
    };

    if (cudaHostAlloc(&h_flag, sizeof(AsTpPaddedU64), cudaHostAllocMapped | cudaHostAllocPortable) != cudaSuccess ||
        cudaHostAlloc(&h_done, sizeof(AsTpPaddedU32), cudaHostAllocMapped | cudaHostAllocPortable) != cudaSuccess) {
        cleanup();
        return false;
    }
    h_flag->v = 0x00000000FFFFFFFFULL;
    h_done->v = 0u;

    uint64_t* d_flag_0 = nullptr;
    uint32_t* d_done_0 = nullptr;
    uint64_t* d_flag_1 = nullptr;
    uint32_t* d_done_1 = nullptr;

    if (cudaSetDevice(eng->ranks[0].dev_id) != cudaSuccess ||
        cudaHostGetDevicePointer(&d_flag_0, &h_flag->v, 0) != cudaSuccess ||
        cudaHostGetDevicePointer(&d_done_0, &h_done->v, 0) != cudaSuccess) {
        cleanup();
        return false;
    }
    if (cudaSetDevice(eng->ranks[1].dev_id) != cudaSuccess ||
        cudaHostGetDevicePointer(&d_flag_1, &h_flag->v, 0) != cudaSuccess ||
        cudaHostGetDevicePointer(&d_done_1, &h_done->v, 0) != cudaSuccess ||
        cudaMalloc(&d_torn, sizeof(uint32_t)) != cudaSuccess ||
        cudaMalloc(&d_obs, sizeof(uint64_t)) != cudaSuccess) {
        cleanup();
        return false;
    }

    /* Launch reader on rank 1 and writer on rank 0 concurrently */
    if (cudaSetDevice(eng->ranks[1].dev_id) != cudaSuccess) { cleanup(); return false; }
    k_selftest_u64_reader<<<1, 1, 0, eng->ranks[1].compute_stream>>>(
        d_flag_1, d_done_1, d_torn, d_obs, as_selftest_timeout_ns(eng));
    if (cudaSetDevice(eng->ranks[0].dev_id) != cudaSuccess) { cleanup(); return false; }
    k_selftest_u64_writer<<<1, 1, 0, eng->ranks[0].compute_stream>>>(
        d_flag_0, d_done_0, 20000);

    bool ok = true;
    for (int r = 0; r < 2; ++r) {
        if (cudaSetDevice(eng->ranks[r].dev_id) != cudaSuccess ||
            cudaStreamSynchronize(eng->ranks[r].compute_stream) != cudaSuccess) {
            ok = false;
        }
    }
    uint32_t torn = 1u;
    uint64_t last_obs = 0ULL;
    if (ok) {
        if (cudaSetDevice(eng->ranks[1].dev_id) != cudaSuccess ||
            cudaMemcpy(&torn, d_torn, sizeof(uint32_t), cudaMemcpyDeviceToHost) != cudaSuccess ||
            cudaMemcpy(&last_obs, d_obs, sizeof(uint64_t), cudaMemcpyDeviceToHost) != cudaSuccess) {
            ok = false;
        }
    }
    cleanup();
    if (!ok || torn != 0u || last_obs != 0x0000000100000000ULL) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] u64 single-copy atomicity self-test FAILED (ok=%d torn=%u obs=0x%llx)\n",
                (int)ok, torn, (unsigned long long)last_obs);
        return false;
    }
    return true;
}

static bool run_startup_peerdma_selftest(AsEngine* eng) {
    if (eng->tp_size != 2 || !eng->p2p_all_pairs) return false;
    constexpr int32_t kB = 32;
    constexpr int32_t kLayers = 16;
    const int32_t H = eng->info.hidden_size;
    const size_t elems = (size_t)kB * (size_t)H;
    const size_t bytes = elems * sizeof(__nv_bfloat16);

    __nv_bfloat16* d_hid[2]{};
    __nv_bfloat16* d_src[2]{};
    __nv_bfloat16* d_recv[2]{};
    AsTpPaddedU32* d_flag[2]{};
    uint32_t* d_sig[2]{};
    uint32_t* d_wait[2]{};
    uint32_t* d_lab[2]{};
    cudaEvent_t ev_rdy[2]{};
    cudaEvent_t ev_sd[2]{};
    cudaEvent_t ev_join[2]{};
    AsTpPaddedU32* h_ab = nullptr;
    uint32_t* d_ab[2]{};

    auto cleanup = [&]() {
        for (int r = 0; r < 2; ++r) {
            cudaSetDevice(eng->ranks[r].dev_id);
            if (ev_rdy[r])  cudaEventDestroy(ev_rdy[r]);
            if (ev_sd[r])   cudaEventDestroy(ev_sd[r]);
            if (ev_join[r]) cudaEventDestroy(ev_join[r]);
            if (d_hid[r])   cudaFree(d_hid[r]);
            if (d_src[r])   cudaFree(d_src[r]);
            if (d_recv[r])  cudaFree(d_recv[r]);
            if (d_flag[r])  cudaFree(d_flag[r]);
            if (d_sig[r])   cudaFree(d_sig[r]);
            if (d_wait[r])  cudaFree(d_wait[r]);
            if (d_lab[r])   cudaFree(d_lab[r]);
        }
        if (h_ab) cudaFreeHost(h_ab);
    };

    if (cudaHostAlloc(&h_ab, sizeof(AsTpPaddedU32), cudaHostAllocMapped | cudaHostAllocPortable) != cudaSuccess) {
        cleanup(); return false;
    }
    h_ab->v = 0u;

    for (int r = 0; r < 2; ++r) {
        if (cudaSetDevice(eng->ranks[r].dev_id) != cudaSuccess ||
            cudaHostGetDevicePointer(&d_ab[r], &h_ab->v, 0) != cudaSuccess ||
            cudaMalloc(&d_hid[r], bytes) != cudaSuccess ||
            cudaMalloc(&d_src[r], bytes) != cudaSuccess ||
            cudaMalloc(&d_recv[r], 2 * bytes) != cudaSuccess ||
            cudaMalloc(&d_flag[r], sizeof(AsTpPaddedU32)) != cudaSuccess ||
            cudaMalloc(&d_sig[r], sizeof(uint32_t)) != cudaSuccess ||
            cudaMalloc(&d_wait[r], sizeof(uint32_t)) != cudaSuccess ||
            cudaMalloc(&d_lab[r], sizeof(uint32_t)) != cudaSuccess ||
            cudaMemsetAsync(d_hid[r], 0, bytes, eng->ranks[r].compute_stream) != cudaSuccess ||
            cudaMemsetAsync(d_src[r], 0, bytes, eng->ranks[r].compute_stream) != cudaSuccess ||
            cudaMemsetAsync(d_recv[r], 0, 2 * bytes, eng->ranks[r].compute_stream) != cudaSuccess ||
            cudaMemsetAsync(d_flag[r], 0, sizeof(AsTpPaddedU32), eng->ranks[r].compute_stream) != cudaSuccess ||
            cudaMemsetAsync(d_sig[r], 0, sizeof(uint32_t), eng->ranks[r].compute_stream) != cudaSuccess ||
            cudaMemsetAsync(d_wait[r], 0, sizeof(uint32_t), eng->ranks[r].compute_stream) != cudaSuccess ||
            cudaMemsetAsync(d_lab[r], 0, sizeof(uint32_t), eng->ranks[r].compute_stream) != cudaSuccess ||
            cudaEventCreateWithFlags(&ev_rdy[r], cudaEventDisableTiming) != cudaSuccess ||
            cudaEventCreateWithFlags(&ev_sd[r], cudaEventDisableTiming) != cudaSuccess ||
            cudaEventCreateWithFlags(&ev_join[r], cudaEventDisableTiming) != cudaSuccess) {
            cleanup(); return false;
        }
    }
    for (int r = 0; r < 2; ++r) {
        cudaSetDevice(eng->ranks[r].dev_id);
        if (cudaStreamSynchronize(eng->ranks[r].compute_stream) != cudaSuccess) {
            cleanup(); return false;
        }
    }

    const uint64_t to_ns = as_selftest_timeout_ns(eng);
    for (int r = 0; r < 2; ++r) {
        int p = 1 - r;
        cudaStream_t cs = eng->ranks[r].compute_stream;
        cudaStream_t dm = eng->ranks[r].comm_stream;
        if (cudaSetDevice(eng->ranks[r].dev_id) != cudaSuccess) { cleanup(); return false; }
        for (int L = 0; L < kLayers; ++L) {
            if (L > 0) {
                if (cudaStreamWaitEvent(cs, ev_sd[r], 0) != cudaSuccess) { cleanup(); return false; }
            }
            k_selftest_dma_gen<<<kB, 256, 0, cs>>>(d_src[r], (uint32_t)L, (uint32_t)r, kB, H);
            k_inc_u32<<<1, 1, 0, cs>>>(d_sig[r]);
            if (cudaEventRecord(ev_rdy[r], cs) != cudaSuccess ||
                cudaStreamWaitEvent(dm, ev_rdy[r], 0) != cudaSuccess ||
                cudaMemcpyAsync(d_recv[p] + (size_t)(L & 1) * elems, d_src[r], bytes, cudaMemcpyDeviceToDevice, dm) != cudaSuccess ||
                cudaMemcpyAsync(&d_flag[p]->v, d_sig[r], sizeof(uint32_t), cudaMemcpyDeviceToDevice, dm) != cudaSuccess ||
                cudaEventRecord(ev_sd[r], dm) != cudaSuccess) {
                cleanup(); return false;
            }
            k_wait_dma_flag<<<1, 1, 0, cs>>>(d_flag[r], d_wait[r], d_ab[r], d_lab[r], 1, to_ns);
            k_add_multi_only<<<kB, 256, 0, cs>>>(
                d_hid[r], d_src[r], d_recv[r] + (size_t)(L & 1) * elems, nullptr, 0, kB, kB, kB, kB, H, r, 2, d_lab[r]);
        }
        if (cudaEventRecord(ev_join[r], dm) != cudaSuccess ||
            cudaStreamWaitEvent(cs, ev_join[r], 0) != cudaSuccess) {
            cleanup(); return false;
        }
    }

    for (int r = 0; r < 2; ++r) {
        cudaSetDevice(eng->ranks[r].dev_id);
        if (cudaStreamSynchronize(eng->ranks[r].compute_stream) != cudaSuccess) {
            cleanup(); return false;
        }
    }
    if (as_abort_load_acquire(&h_ab->v) != 0u) {
        cleanup(); return false;
    }

    std::vector<uint16_t> h_out0(elems), h_out1(elems);
    if (cudaSetDevice(eng->ranks[0].dev_id) != cudaSuccess ||
        cudaMemcpy(h_out0.data(), d_hid[0], bytes, cudaMemcpyDeviceToHost) != cudaSuccess ||
        cudaSetDevice(eng->ranks[1].dev_id) != cudaSuccess ||
        cudaMemcpy(h_out1.data(), d_hid[1], bytes, cudaMemcpyDeviceToHost) != cudaSuccess) {
        cleanup(); return false;
    }
    cleanup();

    auto bf16_to_f32_host = [](uint16_t bits) -> float {
        uint32_t u = (uint32_t)bits << 16;
        float f;
        std::memcpy(&f, &u, sizeof(float));
        return f;
    };
    auto f32_to_bf16_rn_host = [](float f) -> uint16_t {
        __nv_bfloat16 b = __float2bfloat16_rn(f);
        uint16_t u;
        std::memcpy(&u, &b, sizeof(uint16_t));
        return u;
    };

    /* Independent host FP32->BF16 reference oracle (exact ascending rank order k=0, 1) */
    for (int32_t row = 0; row < kB; ++row) {
        for (int32_t col = 0; col < H; ++col) {
            uint16_t ref_bits = 0u;
            for (uint32_t L = 0; L < (uint32_t)kLayers; ++L) {
                float p0 = bf16_to_f32_host(as_selftest_bf16_bits(L, 0u, (uint32_t)row, (uint32_t)col));
                float p1 = bf16_to_f32_host(as_selftest_bf16_bits(L, 1u, (uint32_t)row, (uint32_t)col));
                float acc = p0 + p1;
                float h_old = bf16_to_f32_host(ref_bits);
                ref_bits = f32_to_bf16_rn_host(h_old + acc);
            }
            size_t idx = (size_t)row * (size_t)H + (size_t)col;
            if (h_out0[idx] != ref_bits || h_out1[idx] != ref_bits) {
                fprintf(stderr, "[AlienServe WARN] PeerDMA self-test bit mismatch at (%d,%d): r0=0x%04x r1=0x%04x ref=0x%04x\n",
                        row, col, h_out0[idx], h_out1[idx], ref_bits);
                return false;
            }
        }
    }
    return true;
}

/* ============================================================================
 * Deterministic Test-Jitter Helper (used only when ALIEN_SERVE_TEST_JITTER_US > 0)
 * ============================================================================ */
static inline void maybe_emit_test_jitter(
    AsEngine* eng,
    AsRankState& rk,
    int32_t r,
    int32_t layer,
    int32_t site
) {
    if (eng->test_jitter_us <= 0 || eng->tp_size < 2) return;
    if ((layer & 3) != 0) return; /* Perturb every 4th layer to stay well within timeout */
    uint32_t h = as_selftest_mix32((uint32_t)layer * 0x9E3779B9u ^ (uint32_t)r * 0x85EBCA6Bu ^ (uint32_t)site * 0xC2B2AE35u);
    uint64_t delay_us = (uint64_t)(h % (uint32_t)(eng->test_jitter_us + 1));
    if (delay_us > 0) {
        k_spin_delay_ns<<<1, 1, 0, rk.compute_stream>>>(delay_us * 1000ULL, rk.h_abort_dev);
    }
}

/* ============================================================================
 * Helper: Build AsTpFusedPtrs for P2PFused (receiver HBM) or HostFused (mapped host)
 * ============================================================================ */
static inline AsTpFusedPtrs make_fused_ptrs(AsEngine* eng, int32_t rank, bool use_host) {
    AsTpFusedPtrs ptrs{};
    const size_t flag_slice_elems = (size_t)2 * (size_t)eng->tp_size * (size_t)eng->max_fused_rows;
    for (int32_t p = 0; p < eng->tp_size; ++p) {
        if (use_host) {
            ptrs.stage[p] = eng->ranks[rank].h_host_stage_dev;
            ptrs.flags[p] = eng->ranks[rank].h_host_flags_dev + (size_t)p * flag_slice_elems;
        } else {
            ptrs.stage[p] = eng->ranks[p].p2p_stage;
            ptrs.flags[p] = eng->ranks[p].d_fused_flags;
        }
    }
    return ptrs;
}

/* ============================================================================
 * TP=1 Legacy Single-GPU Forward Pass (preserved + GQA-8 + M_eff zero-padding)
 * ============================================================================ */
static void execute_forward_pass_tp1(
    AsEngine* eng,
    int32_t slot,
    int32_t T_bucket,
    int32_t B_decode_bucket,
    int32_t num_prefill_seqs,
    int32_t max_prefill_len,
    int32_t B_logits_bucket,
    bool    use_cascade = false
) {
    AsRankState& rk = eng->ranks[0];
    cudaStream_t st = rk.compute_stream;
    const AsModelInfo& inf = eng->info;
    const AsStepDesc* d_desc = rk.d_desc[slot];
    const int32_t* d_prev_sampled = rk.d_sampled[slot ^ 1];
    int32_t H = inf.hidden_size;
    int32_t FFN = inf.intermediate_size;
    int32_t Q = inf.num_attention_heads;
    int32_t KV = inf.num_kv_heads;
    int32_t Q_dim = Q * AS_HEAD_DIM;
    int32_t QKV_N = (Q + 2 * KV) * AS_HEAD_DIM;
    int32_t M_eff = as_cublaslt_m_eff(T_bucket);
    int32_t M_logits_eff = as_cublaslt_m_eff(B_logits_bucket);
    float sm_scale = 1.0f / sqrtf((float)AS_HEAD_DIM);
    bool is_awq = (inf.quant_mode == AS_QUANT_AWQ_INT4);

    k_apply_block_deltas<<<4, 256, 0, st>>>(rk.d_block_table, d_desc);
    if (use_cascade && B_decode_bucket >= 16) {
        k_detect_shared_prefix<<<1, 128, 0, st>>>(rk.d_shared_blks, rk.d_block_table, d_desc);
    }

    k_embed_tokens<<<M_eff, 256, 0, st>>>(rk.d_hidden, rk.d_embed, d_desc, d_prev_sampled, H, inf.vocab_size, 0, M_eff);
    k_rmsnorm<<<M_eff, 256, 0, st>>>(rk.d_norm_buf, nullptr, rk.d_hidden, rk.layers[0].input_ln, d_desc, H, inf.rms_norm_eps, 0, M_eff);

    size_t kv_layer_elems = (size_t)inf.num_kv_blocks * 2 * KV * AS_BLOCK_SIZE * AS_HEAD_DIM;
    for (int32_t L = 0; L < inf.num_hidden_layers; ++L) {
        const LayerWeights& lw = rk.layers[L];
        __nv_bfloat16* kv_layer = rk.d_kv_cache + (size_t)L * kv_layer_elems;

        run_linear_rank(eng, rk, rk.d_qkv, rk.d_norm_buf,
                        lw.w_qkv, is_awq ? &lw.awq_qkv : nullptr,
                        d_desc, T_bucket, 0, QKV_N, H);

        dim3 qk_grd(T_bucket, Q + KV);
        k_qknorm_rope_kv_scatter<<<qk_grd, 64, 0, st>>>(
            rk.d_q, kv_layer, rk.d_qkv,
            lw.q_norm, lw.k_norm, rk.d_inv_freq, rk.d_block_table,
            d_desc, Q, KV, inf.rms_norm_eps, 0);

        if (B_decode_bucket > 0) {
            bool do_cascade = (use_cascade && B_decode_bucket >= 16);
            int32_t dec_splits = do_cascade
                ? ((B_decode_bucket <= 64) ? 8 : 4)
                : ((B_decode_bucket <= 8) ? 16 : ((B_decode_bucket <= 32) ? 8 : 4));
            const int32_t* sb_ptr = do_cascade ? rk.d_shared_blks : nullptr;
            if (sb_ptr != nullptr) {
                dim3 c_grd(KV, (B_decode_bucket + 7) / 8, dec_splits);
                k_gqa_flash_decode_cascade<<<c_grd, 256, 0, st>>>(
                    rk.d_dec_o, rk.d_dec_m, rk.d_dec_l,
                    rk.d_q, kv_layer, rk.d_block_table, rk.d_shared_blks,
                    d_desc, Q, KV, dec_splits, sm_scale, 0, B_decode_bucket);
            }
            dim3 d_grd(KV, B_decode_bucket, dec_splits);
            k_gqa_flash_decode_splitk<<<d_grd, 32, 0, st>>>(
                rk.d_dec_o, rk.d_dec_m, rk.d_dec_l,
                rk.d_q, kv_layer, rk.d_block_table, sb_ptr,
                d_desc, Q, KV, dec_splits, sm_scale, 0, B_decode_bucket);
            dim3 r_grd(Q, (num_prefill_seqs == 0) ? M_eff : B_decode_bucket);
            k_gqa_flash_decode_reduce<<<r_grd, AS_HEAD_DIM, 0, st>>>(
                rk.d_attn_out, nullptr, rk.d_dec_o, rk.d_dec_m, rk.d_dec_l, sb_ptr, d_desc, Q, dec_splits,
                0, (num_prefill_seqs == 0) ? M_eff : 0);
        }

        if (num_prefill_seqs > 0 && max_prefill_len > 0) {
            if (Q == KV * 8) {
                int32_t max_q_blks = (max_prefill_len + 7) / 8;
                dim3 p_grd(num_prefill_seqs, max_q_blks, KV);
                k_paged_flash_prefill_gqa8<<<p_grd, 128, 0, st>>>(
                    rk.d_attn_out, rk.d_q, kv_layer, rk.d_block_table,
                    d_desc, Q, KV, sm_scale);
            } else if (Q == KV * 4) {
                int32_t max_q_blks = (max_prefill_len + 15) / 16;
                dim3 p_grd(num_prefill_seqs, max_q_blks, KV);
                k_paged_flash_prefill_gqa4<<<p_grd, 128, 0, st>>>(
                    rk.d_attn_out, rk.d_q, kv_layer, rk.d_block_table,
                    d_desc, Q, KV, sm_scale);
            } else {
                int32_t max_q_blks = (max_prefill_len + 63) / 64;
                dim3 p_grd(Q, max_q_blks, num_prefill_seqs);
                k_paged_flash_prefill_mma<<<p_grd, 128, 0, st>>>(
                    rk.d_attn_out, rk.d_q, kv_layer, rk.d_block_table,
                    d_desc, Q, KV, sm_scale);
            }
            if (M_eff > T_bucket) {
                k_zero_bf16_rows<<<M_eff - T_bucket, 256, 0, st>>>(rk.d_attn_out, d_desc, T_bucket, M_eff, Q_dim);
            }
        }

        run_linear_rank(eng, rk, rk.d_proj_out, rk.d_attn_out,
                        lw.w_o, is_awq ? &lw.awq_o : nullptr,
                        d_desc, T_bucket, 0, H, Q_dim);

        k_add_rmsnorm<<<T_bucket, 256, 0, st>>>(
            rk.d_norm_buf, nullptr, rk.d_hidden, rk.d_proj_out, lw.post_attn_ln, d_desc, H, inf.rms_norm_eps);
        if (M_eff > T_bucket) {
            k_zero_bf16_rows<<<M_eff - T_bucket, 256, 0, st>>>(rk.d_norm_buf, d_desc, T_bucket, M_eff, H);
        }

        run_linear_rank(eng, rk, rk.d_gate_up, rk.d_norm_buf,
                        lw.w_gate_up, is_awq ? &lw.awq_gate_up : nullptr,
                        d_desc, T_bucket, 0, 2 * FFN, H);

        dim3 s_grd(((FFN / 8) + 255) / 256, M_eff);
        k_silu_mul<<<s_grd, 256, 0, st>>>(rk.d_mlp_act, nullptr, rk.d_gate_up, d_desc, FFN, 0, M_eff);

        run_linear_rank(eng, rk, rk.d_proj_out, rk.d_mlp_act,
                        lw.w_down, is_awq ? &lw.awq_down : nullptr,
                        d_desc, T_bucket, 0, H, FFN);

        if (L + 1 < inf.num_hidden_layers) {
            k_add_rmsnorm<<<T_bucket, 256, 0, st>>>(
                rk.d_norm_buf, nullptr, rk.d_hidden, rk.d_proj_out,
                rk.layers[L + 1].input_ln, d_desc, H, inf.rms_norm_eps);
            if (M_eff > T_bucket) {
                k_zero_bf16_rows<<<M_eff - T_bucket, 256, 0, st>>>(rk.d_norm_buf, d_desc, T_bucket, M_eff, H);
            }
        } else {
            k_add_multi_only<<<M_eff, 256, 0, st>>>(
                rk.d_hidden, rk.d_proj_out, nullptr, d_desc, 0, M_eff, 0, M_eff, eng->max_m_eff, H, 0, 1, nullptr);
            if (B_logits_bucket > 0) {
                k_gather_final_rmsnorm_ro<<<M_logits_eff, 256, 0, st>>>(
                    rk.d_logits_hidden, rk.d_hidden, rk.d_norm, d_desc, M_logits_eff, H, inf.rms_norm_eps, nullptr);
            }
        }
    }

    if (B_logits_bucket > 0) {
        run_lm_head_rank(eng, rk, B_logits_bucket, d_desc);
        k_sample_rows_tp_finite<<<B_logits_bucket, 512, 0, st>>>(
            rk.d_sampled[slot], rk.d_logits_local, d_desc, inf.vocab_size);
    }
}

/* ============================================================================
 * TP=2 Per-Rank Forward Pass: Fused (P2PFused / HostFused) & PeerDMA Single-Batch
 * Works for BOTH captured decode graphs AND eager prefill/decode/mixed!
 * ============================================================================ */
static void execute_tp_forward_single_rank(
    AsEngine* eng,
    int32_t r,
    int32_t slot,
    int32_t T_bucket,
    int32_t B_decode_bucket,
    int32_t num_prefill_seqs,
    int32_t max_prefill_len,
    int32_t B_logits_bucket,
    int32_t sched,           /* AS_TP_SCHED_FUSED or AS_TP_SCHED_DMA_SINGLE */
    bool    use_host_fused,
    bool    do_greedy_tail   /* true for captured/eager greedy; false for stochastic tail handled outside */
) {
    AsRankState& rk = eng->ranks[r];
    cudaStream_t cs = rk.compute_stream;
    cudaStream_t dm = rk.comm_stream;
    const AsModelInfo& inf = eng->info;
    const AsStepDesc* d_desc = rk.d_desc[slot];
    const AsTpStepMeta* d_meta = rk.d_tp_meta[slot];

    const int32_t tp = eng->tp_size;
    const int32_t H = inf.hidden_size;
    const int32_t Q_loc = eng->Q_local;
    const int32_t KV_loc = eng->KV_local;
    const int32_t FFN_loc = eng->FFN_local;
    const int32_t Q_dim_loc = Q_loc * AS_HEAD_DIM;
    const int32_t QKV_N_loc = (Q_loc + 2 * KV_loc) * AS_HEAD_DIM;
    const int32_t M_eff = as_cublaslt_m_eff(T_bucket);
    const int32_t M_logits_eff = as_cublaslt_m_eff(B_logits_bucket);
    const float sm_scale = 1.0f / sqrtf((float)AS_HEAD_DIM);
    const bool is_awq = (inf.quant_mode == AS_QUANT_AWQ_INT4);
    const uint64_t timeout_ns = (uint64_t)eng->timeout_ms * 1000000ULL;
    const size_t dma_bytes = (size_t)T_bucket * (size_t)H * sizeof(__nv_bfloat16);
    const AsTpFusedPtrs fptrs = (sched == AS_TP_SCHED_FUSED) ? make_fused_ptrs(eng, r, use_host_fused) : AsTpFusedPtrs{};
    const uint32_t* local_ab = (sched == AS_TP_SCHED_DMA_SINGLE) ? rk.d_local_abort : nullptr;

    /* 1. Block-table deltas */
    k_apply_block_deltas<<<4, 256, 0, cs>>>(rk.d_block_table, d_desc);

    /* 2. TP Embedding lookup with 64-bit monotonic prev_out wait & M_eff zero-padding */
    const volatile uint64_t* prev_flag = &rk.h_sampled_flag_dev[slot ^ 1].v;
    const int32_t* prev_samp = rk.h_sampled_shared_dev + (size_t)(slot ^ 1) * AS_MAX_BATCH;
    k_tp_embed_tokens<<<M_eff, 256, 0, cs>>>(
        rk.d_hidden, rk.d_embed, d_desc, d_meta, prev_flag, prev_samp,
        rk.h_abort_dev, H, inf.vocab_size, timeout_ns, 0, M_eff);

    /* 3. Layer 0 Input RMSNorm with M_eff zero-padding */
    k_rmsnorm<<<M_eff, 256, 0, cs>>>(
        rk.d_norm_buf, nullptr, rk.d_hidden, rk.layers[0].input_ln, d_desc, H, inf.rms_norm_eps, 0, M_eff);

    size_t kv_layer_elems = (size_t)inf.num_kv_blocks * 2 * (size_t)KV_loc * AS_BLOCK_SIZE * AS_HEAD_DIM;
    for (int32_t L = 0; L < inf.num_hidden_layers; ++L) {
        const LayerWeights& lw = rk.layers[L];
        __nv_bfloat16* kv_layer = rk.d_kv_cache + (size_t)L * kv_layer_elems;

        /* 4a. Sharded Column-Parallel QKV */
        run_linear_rank(eng, rk, rk.d_qkv, rk.d_norm_buf,
                        lw.w_qkv, is_awq ? &lw.awq_qkv : nullptr,
                        d_desc, T_bucket, 0, QKV_N_loc, H);

        /* 4b. QK-Norm + RoPE + Paged KV Scatter */
        dim3 qk_grd(T_bucket, Q_loc + KV_loc);
        k_qknorm_rope_kv_scatter<<<qk_grd, 64, 0, cs>>>(
            rk.d_q, kv_layer, rk.d_qkv,
            lw.q_norm, lw.k_norm, rk.d_inv_freq, rk.d_block_table,
            d_desc, Q_loc, KV_loc, inf.rms_norm_eps, 0);

        /* 4c. Decode Attention */
        if (B_decode_bucket > 0) {
            int32_t dec_splits = (B_decode_bucket <= 8) ? 16 : ((B_decode_bucket <= 32) ? 8 : 4);
            dim3 d_grd(KV_loc, B_decode_bucket, dec_splits);
            k_gqa_flash_decode_splitk<<<d_grd, 32, 0, cs>>>(
                rk.d_dec_o, rk.d_dec_m, rk.d_dec_l,
                rk.d_q, kv_layer, rk.d_block_table, nullptr,
                d_desc, Q_loc, KV_loc, dec_splits, sm_scale, 0, B_decode_bucket);
            dim3 r_grd(Q_loc, (num_prefill_seqs == 0) ? M_eff : B_decode_bucket);
            k_gqa_flash_decode_reduce<<<r_grd, AS_HEAD_DIM, 0, cs>>>(
                rk.d_attn_out, nullptr, rk.d_dec_o, rk.d_dec_m, rk.d_dec_l, nullptr,
                d_desc, Q_loc, dec_splits, 0, (num_prefill_seqs == 0) ? M_eff : 0);
        }

        /* 4d. Prefill Attention (GQA-8 -> GQA-4 -> MMA) */
        if (num_prefill_seqs > 0 && max_prefill_len > 0) {
            if (Q_loc == KV_loc * 8) {
                int32_t max_q_blks = (max_prefill_len + 7) / 8;
                dim3 p_grd(num_prefill_seqs, max_q_blks, KV_loc);
                k_paged_flash_prefill_gqa8<<<p_grd, 128, 0, cs>>>(
                    rk.d_attn_out, rk.d_q, kv_layer, rk.d_block_table,
                    d_desc, Q_loc, KV_loc, sm_scale);
            } else if (Q_loc == KV_loc * 4) {
                int32_t max_q_blks = (max_prefill_len + 15) / 16;
                dim3 p_grd(num_prefill_seqs, max_q_blks, KV_loc);
                k_paged_flash_prefill_gqa4<<<p_grd, 128, 0, cs>>>(
                    rk.d_attn_out, rk.d_q, kv_layer, rk.d_block_table,
                    d_desc, Q_loc, KV_loc, sm_scale);
            } else {
                int32_t max_q_blks = (max_prefill_len + 63) / 64;
                dim3 p_grd(Q_loc, max_q_blks, num_prefill_seqs);
                k_paged_flash_prefill_mma<<<p_grd, 128, 0, cs>>>(
                    rk.d_attn_out, rk.d_q, kv_layer, rk.d_block_table,
                    d_desc, Q_loc, KV_loc, sm_scale);
            }
            if (M_eff > T_bucket) {
                k_zero_bf16_rows<<<M_eff - T_bucket, 256, 0, cs>>>(rk.d_attn_out, d_desc, T_bucket, M_eff, Q_dim_loc);
            }
        }

        /* 4e. Row-Parallel O Projection -> d_proj_o */
        if (sched == AS_TP_SCHED_DMA_SINGLE && L > 0) {
            if (cudaStreamWaitEvent(cs, rk.ev_src_done[0], 0) != cudaSuccess) { rk.last_err = -22; return; }
        }
        run_linear_rank(eng, rk, rk.d_proj_o, rk.d_attn_out,
                        lw.w_o, is_awq ? &lw.awq_o : nullptr,
                        d_desc, T_bucket, 0, H, Q_dim_loc);

        maybe_emit_test_jitter(eng, rk, r, L, 0);

        /* 4f. O-Site AllReduce + ResidualAdd + Post-Attn RMSNorm */
        if (sched == AS_TP_SCHED_FUSED) {
            k_tp_ar_add_rmsnorm<<<M_eff, 256, 0, cs>>>(
                rk.d_norm_buf, rk.d_hidden, rk.d_proj_o, lw.post_attn_ln,
                fptrs, rk.d_fused_epoch, rk.h_abort_dev, d_desc,
                0, T_bucket, M_eff, eng->max_fused_rows, H, r, tp, inf.rms_norm_eps, timeout_ns);
        } else {
            /* Method 1 PeerDMA Single-Batch (slot 0 = O) */
            k_inc_u32<<<1, 1, 0, cs>>>(&rk.d_dma_sig_ep[0]);
            if (cudaEventRecord(rk.ev_ready[0], cs) != cudaSuccess ||
                cudaStreamWaitEvent(dm, rk.ev_ready[0], 0) != cudaSuccess) {
                rk.last_err = -22; return;
            }
            for (int32_t p = 0; p < tp; ++p) {
                if (p == r) continue;
                int32_t p_lane = (r < p) ? r : (r - 1);
                __nv_bfloat16* dst_recv = eng->ranks[p].dma_recv_o + (size_t)p_lane * (size_t)eng->max_m_eff * (size_t)H;
                AsTpPaddedU32* dst_flag = &eng->ranks[p].d_dma_flags[0 * (tp - 1) + p_lane];
                if (cudaMemcpyAsync(dst_recv, rk.d_proj_o, dma_bytes, cudaMemcpyDeviceToDevice, dm) != cudaSuccess ||
                    cudaMemcpyAsync(&dst_flag->v, &rk.d_dma_sig_ep[0], sizeof(uint32_t), cudaMemcpyDeviceToDevice, dm) != cudaSuccess) {
                    rk.last_err = -23; return;
                }
            }
            if (cudaEventRecord(rk.ev_src_done[0], dm) != cudaSuccess) { rk.last_err = -22; return; }
            k_wait_dma_flag<<<1, 1, 0, cs>>>(
                &rk.d_dma_flags[0 * (tp - 1)], &rk.d_dma_wait_ep[0],
                rk.h_abort_dev, rk.d_local_abort, tp - 1, timeout_ns);
            k_add_multi_rmsnorm<<<M_eff, 256, 0, cs>>>(
                rk.d_norm_buf, rk.d_hidden, rk.d_proj_o, rk.dma_recv_o, lw.post_attn_ln,
                d_desc, 0, M_eff, 0, M_eff, eng->max_m_eff, H, r, tp, inf.rms_norm_eps, rk.d_local_abort);
        }

        /* 4g. Column-Parallel Gate+Up */
        run_linear_rank(eng, rk, rk.d_gate_up, rk.d_norm_buf,
                        lw.w_gate_up, is_awq ? &lw.awq_gate_up : nullptr,
                        d_desc, T_bucket, 0, 2 * FFN_loc, H);

        /* 4h. Fused SwiGLU with M_eff zero-padding */
        dim3 s_grd(((FFN_loc / 8) + 255) / 256, M_eff);
        k_silu_mul<<<s_grd, 256, 0, cs>>>(rk.d_mlp_act, nullptr, rk.d_gate_up, d_desc, FFN_loc, 0, M_eff);

        /* 4i. Row-Parallel Down Projection -> d_proj_d */
        if (sched == AS_TP_SCHED_DMA_SINGLE && L > 0) {
            if (cudaStreamWaitEvent(cs, rk.ev_src_done[2], 0) != cudaSuccess) { rk.last_err = -22; return; }
        }
        run_linear_rank(eng, rk, rk.d_proj_d, rk.d_mlp_act,
                        lw.w_down, is_awq ? &lw.awq_down : nullptr,
                        d_desc, T_bucket, 0, H, FFN_loc);

        maybe_emit_test_jitter(eng, rk, r, L, 1);

        /* 4j. D-Site AllReduce + ResidualAdd (+ Next Layer Input RMSNorm if not last layer) */
        const bool is_last = (L + 1 == inf.num_hidden_layers);
        if (sched == AS_TP_SCHED_FUSED) {
            k_tp_ar_add_rmsnorm<<<M_eff, 256, 0, cs>>>(
                is_last ? nullptr : rk.d_norm_buf,
                rk.d_hidden, rk.d_proj_d,
                is_last ? nullptr : rk.layers[L + 1].input_ln,
                fptrs, rk.d_fused_epoch, rk.h_abort_dev, d_desc,
                0, T_bucket, M_eff, eng->max_fused_rows, H, r, tp, inf.rms_norm_eps, timeout_ns);
        } else {
            /* Method 1 PeerDMA Single-Batch (slot 2 = D) */
            k_inc_u32<<<1, 1, 0, cs>>>(&rk.d_dma_sig_ep[2]);
            if (cudaEventRecord(rk.ev_ready[2], cs) != cudaSuccess ||
                cudaStreamWaitEvent(dm, rk.ev_ready[2], 0) != cudaSuccess) {
                rk.last_err = -22; return;
            }
            for (int32_t p = 0; p < tp; ++p) {
                if (p == r) continue;
                int32_t p_lane = (r < p) ? r : (r - 1);
                __nv_bfloat16* dst_recv = eng->ranks[p].dma_recv_d + (size_t)p_lane * (size_t)eng->max_m_eff * (size_t)H;
                AsTpPaddedU32* dst_flag = &eng->ranks[p].d_dma_flags[2 * (tp - 1) + p_lane];
                if (cudaMemcpyAsync(dst_recv, rk.d_proj_d, dma_bytes, cudaMemcpyDeviceToDevice, dm) != cudaSuccess ||
                    cudaMemcpyAsync(&dst_flag->v, &rk.d_dma_sig_ep[2], sizeof(uint32_t), cudaMemcpyDeviceToDevice, dm) != cudaSuccess) {
                    rk.last_err = -23; return;
                }
            }
            if (cudaEventRecord(rk.ev_src_done[2], dm) != cudaSuccess) { rk.last_err = -22; return; }
            k_wait_dma_flag<<<1, 1, 0, cs>>>(
                &rk.d_dma_flags[2 * (tp - 1)], &rk.d_dma_wait_ep[2],
                rk.h_abort_dev, rk.d_local_abort, tp - 1, timeout_ns);
            if (!is_last) {
                k_add_multi_rmsnorm<<<M_eff, 256, 0, cs>>>(
                    rk.d_norm_buf, rk.d_hidden, rk.d_proj_d, rk.dma_recv_d, rk.layers[L + 1].input_ln,
                    d_desc, 0, M_eff, 0, M_eff, eng->max_m_eff, H, r, tp, inf.rms_norm_eps, rk.d_local_abort);
            } else {
                k_add_multi_only<<<M_eff, 256, 0, cs>>>(
                    rk.d_hidden, rk.d_proj_d, rk.dma_recv_d,
                    d_desc, 0, M_eff, 0, M_eff, eng->max_m_eff, H, r, tp, rk.d_local_abort);
            }
        }
    }

    /* 5. Non-aliasing read-only final gather + sharded LM head + optional greedy tail */
    if (B_logits_bucket > 0) {
        k_gather_final_rmsnorm_ro<<<M_logits_eff, 256, 0, cs>>>(
            rk.d_logits_hidden, rk.d_hidden, rk.d_norm, d_desc, M_logits_eff, H, inf.rms_norm_eps, local_ab);
        run_lm_head_rank(eng, rk, B_logits_bucket, d_desc);
        if (do_greedy_tail) {
            AsTpArgmaxCand* abuf_r = rk.h_argmax_buf_dev + ((size_t)slot * tp + r) * AS_MAX_BATCH;
            AsTpPaddedU64*  aflg_r = rk.h_argmax_flags_dev + ((size_t)slot * tp + r) * AS_MAX_BATCH;
            k_local_argmax_row<<<B_logits_bucket, 512, 0, cs>>>(
                abuf_r, aflg_r, rk.d_logits_local, d_desc, d_meta, rk.v_off, rk.v_local, local_ab);
            if (r == 0) {
                k_reduce_global_argmax<<<1, 256, 0, cs>>>(
                    rk.h_sampled_shared_dev + (size_t)slot * AS_MAX_BATCH,
                    rk.d_sampled[slot],
                    &rk.h_sampled_flag_dev[slot],
                    rk.h_argmax_buf_dev + (size_t)slot * tp * AS_MAX_BATCH,
                    rk.h_argmax_flags_dev + (size_t)slot * tp * AS_MAX_BATCH,
                    d_desc, d_meta, rk.h_abort_dev, tp, timeout_ns);
            }
        }
    }

    /* 6. Join comm_stream back to compute_stream before graph end / ev_done */
    if (sched == AS_TP_SCHED_DMA_SINGLE) {
        if (cudaEventRecord(rk.ev_comm_join, dm) != cudaSuccess ||
            cudaStreamWaitEvent(cs, rk.ev_comm_join, 0) != cudaSuccess) {
            rk.last_err = -22;
        }
    }
}

/* ============================================================================
 * TP=2 Per-Rank Forward Pass: 9-Step Forked mb=2 PeerDMA Decode Graph
 * Even buckets B in {32, 48, 64, 96, 128, 192, 256}, half = B / 2.
 * Self-contained L == 0; joins comm_stream -> compute_stream before EndCapture.
 * ============================================================================ */
static void execute_tp_forward_mb2_rank(
    AsEngine* eng,
    int32_t r,
    int32_t slot,
    int32_t B,
    bool    do_greedy_tail = true
) {
    AsRankState& rk = eng->ranks[r];
    cudaStream_t cs = rk.compute_stream;
    cudaStream_t dm = rk.comm_stream;
    const AsModelInfo& inf = eng->info;
    const AsStepDesc* d_desc = rk.d_desc[slot];
    const AsTpStepMeta* d_meta = rk.d_tp_meta[slot];

    const int32_t tp = eng->tp_size;
    const int32_t H = inf.hidden_size;
    const int32_t Q_loc = eng->Q_local;
    const int32_t KV_loc = eng->KV_local;
    const int32_t FFN_loc = eng->FFN_local;
    const int32_t Q_dim_loc = Q_loc * AS_HEAD_DIM;
    const int32_t QKV_N_loc = (Q_loc + 2 * KV_loc) * AS_HEAD_DIM;
    const int32_t half = B / 2;
    const size_t  bytes_half = (size_t)half * (size_t)H * sizeof(__nv_bfloat16);
    const float   sm_scale = 1.0f / sqrtf((float)AS_HEAD_DIM);
    const bool    is_awq = (inf.quant_mode == AS_QUANT_AWQ_INT4);
    const uint64_t timeout_ns = (uint64_t)eng->timeout_ms * 1000000ULL;
    const int32_t dec_splits = (B <= 32) ? 8 : 4;

    k_apply_block_deltas<<<4, 256, 0, cs>>>(rk.d_block_table, d_desc);

    const volatile uint64_t* prev_flag = &rk.h_sampled_flag_dev[slot ^ 1].v;
    const int32_t* prev_samp = rk.h_sampled_shared_dev + (size_t)(slot ^ 1) * AS_MAX_BATCH;
    k_tp_embed_tokens<<<B, 256, 0, cs>>>(
        rk.d_hidden, rk.d_embed, d_desc, d_meta, prev_flag, prev_samp,
        rk.h_abort_dev, H, inf.vocab_size, timeout_ns, 0, B);
    k_rmsnorm<<<B, 256, 0, cs>>>(
        rk.d_norm_buf, nullptr, rk.d_hidden, rk.layers[0].input_ln, d_desc, H, inf.rms_norm_eps, 0, B);

    size_t kv_layer_elems = (size_t)inf.num_kv_blocks * 2 * (size_t)KV_loc * AS_BLOCK_SIZE * AS_HEAD_DIM;

    auto emit_attn_o_half = [&](const LayerWeights& lw, __nv_bfloat16* kv_layer, int32_t row_off) {
        run_linear_rank(eng, rk,
                        rk.d_qkv + (size_t)row_off * QKV_N_loc,
                        rk.d_norm_buf + (size_t)row_off * H,
                        lw.w_qkv, is_awq ? &lw.awq_qkv : nullptr,
                        d_desc, half, 0, QKV_N_loc, H);
        dim3 qk_grd(half, Q_loc + KV_loc);
        k_qknorm_rope_kv_scatter<<<qk_grd, 64, 0, cs>>>(
            rk.d_q, kv_layer, rk.d_qkv,
            lw.q_norm, lw.k_norm, rk.d_inv_freq, rk.d_block_table,
            d_desc, Q_loc, KV_loc, inf.rms_norm_eps, row_off);
        dim3 d_grd(KV_loc, half, dec_splits);
        k_gqa_flash_decode_splitk<<<d_grd, 32, 0, cs>>>(
            rk.d_dec_o, rk.d_dec_m, rk.d_dec_l,
            rk.d_q, kv_layer, rk.d_block_table, nullptr,
            d_desc, Q_loc, KV_loc, dec_splits, sm_scale, row_off, half);
        dim3 r_grd(Q_loc, half);
        k_gqa_flash_decode_reduce<<<r_grd, AS_HEAD_DIM, 0, cs>>>(
            rk.d_attn_out, nullptr, rk.d_dec_o, rk.d_dec_m, rk.d_dec_l, nullptr,
            d_desc, Q_loc, dec_splits, row_off, B);
        run_linear_rank(eng, rk,
                        rk.d_proj_o + (size_t)row_off * H,
                        rk.d_attn_out + (size_t)row_off * Q_dim_loc,
                        lw.w_o, is_awq ? &lw.awq_o : nullptr,
                        d_desc, half, 0, H, Q_dim_loc);
    };

    auto emit_mlp_down_half = [&](const LayerWeights& lw, int32_t row_off, int32_t src_done_idx, int32_t L) {
        run_linear_rank(eng, rk,
                        rk.d_gate_up + (size_t)row_off * (2 * FFN_loc),
                        rk.d_norm_buf + (size_t)row_off * H,
                        lw.w_gate_up, is_awq ? &lw.awq_gate_up : nullptr,
                        d_desc, half, 0, 2 * FFN_loc, H);
        dim3 s_grd(((FFN_loc / 8) + 255) / 256, half);
        k_silu_mul<<<s_grd, 256, 0, cs>>>(rk.d_mlp_act, nullptr, rk.d_gate_up, d_desc, FFN_loc, row_off, B);
        if (L > 0) {
            if (cudaStreamWaitEvent(cs, rk.ev_src_done[src_done_idx], 0) != cudaSuccess) {
                rk.last_err = -22; return;
            }
        }
        run_linear_rank(eng, rk,
                        rk.d_proj_d + (size_t)row_off * H,
                        rk.d_mlp_act + (size_t)row_off * FFN_loc,
                        lw.w_down, is_awq ? &lw.awq_down : nullptr,
                        d_desc, half, 0, H, FFN_loc);
    };

    auto emit_dma_half = [&](int32_t slot_idx, bool is_d, int32_t row_off) -> bool {
        if (cudaEventRecord(rk.ev_ready[slot_idx], cs) != cudaSuccess ||
            cudaStreamWaitEvent(dm, rk.ev_ready[slot_idx], 0) != cudaSuccess) {
            rk.last_err = -22; return false;
        }
        const __nv_bfloat16* src_ptr = (is_d ? rk.d_proj_d : rk.d_proj_o) + (size_t)row_off * H;
        for (int32_t p = 0; p < tp; ++p) {
            if (p == r) continue;
            int32_t p_lane = (r < p) ? r : (r - 1);
            __nv_bfloat16* peer_base = is_d ? eng->ranks[p].dma_recv_d : eng->ranks[p].dma_recv_o;
            __nv_bfloat16* dst_ptr = peer_base + (size_t)p_lane * (size_t)eng->max_m_eff * (size_t)H + (size_t)row_off * H;
            AsTpPaddedU32* dst_flag = &eng->ranks[p].d_dma_flags[slot_idx * (tp - 1) + p_lane];
            if (cudaMemcpyAsync(dst_ptr, src_ptr, bytes_half, cudaMemcpyDeviceToDevice, dm) != cudaSuccess ||
                cudaMemcpyAsync(&dst_flag->v, &rk.d_dma_sig_ep[slot_idx], sizeof(uint32_t), cudaMemcpyDeviceToDevice, dm) != cudaSuccess) {
                rk.last_err = -23; return false;
            }
        }
        if (cudaEventRecord(rk.ev_src_done[slot_idx], dm) != cudaSuccess) {
            rk.last_err = -22; return false;
        }
        return true;
    };

    for (int32_t L = 0; L < inf.num_hidden_layers; ++L) {
        const LayerWeights& lw = rk.layers[L];
        __nv_bfloat16* kv_layer = rk.d_kv_cache + (size_t)L * kv_layer_elems;

        /* Step 1: compute[r] O(A) -> k_inc_u32(0) -> ev_ready[0] */
        if (L > 0) {
            if (cudaStreamWaitEvent(cs, rk.ev_src_done[0], 0) != cudaSuccess) { rk.last_err = -22; return; }
        }
        emit_attn_o_half(lw, kv_layer, 0);
        maybe_emit_test_jitter(eng, rk, r, L, 0);
        k_inc_u32<<<1, 1, 0, cs>>>(&rk.d_dma_sig_ep[0]);
        /* Step 2: comm[r] DMA O(A) + flag[0] -> ev_src_done[0] */
        if (!emit_dma_half(0, false, 0)) return;

        /* Step 3: compute[r] O(B) -> k_inc_u32(1) -> ev_ready[1] */
        if (L > 0) {
            if (cudaStreamWaitEvent(cs, rk.ev_src_done[1], 0) != cudaSuccess) { rk.last_err = -22; return; }
        }
        emit_attn_o_half(lw, kv_layer, half);
        k_inc_u32<<<1, 1, 0, cs>>>(&rk.d_dma_sig_ep[1]);
        /* Step 4: comm[r] DMA O(B) + flag[1] -> ev_src_done[1] */
        if (!emit_dma_half(1, false, half)) return;

        /* Step 5: compute[r] Wait O(A) -> add_rmsnorm(A) -> MLP+Down(A) -> k_inc_u32(2) -> ev_ready[2] */
        k_wait_dma_flag<<<1, 1, 0, cs>>>(
            &rk.d_dma_flags[0 * (tp - 1)], &rk.d_dma_wait_ep[0],
            rk.h_abort_dev, rk.d_local_abort, tp - 1, timeout_ns);
        k_add_multi_rmsnorm<<<half, 256, 0, cs>>>(
            rk.d_norm_buf, rk.d_hidden, rk.d_proj_o, rk.dma_recv_o, lw.post_attn_ln,
            d_desc, 0, half, 0, B, eng->max_m_eff, H, r, tp, inf.rms_norm_eps, rk.d_local_abort);
        emit_mlp_down_half(lw, 0, 2, L);
        maybe_emit_test_jitter(eng, rk, r, L, 1);
        k_inc_u32<<<1, 1, 0, cs>>>(&rk.d_dma_sig_ep[2]);
        /* Step 6: comm[r] DMA D(A) + flag[2] -> ev_src_done[2] */
        if (!emit_dma_half(2, true, 0)) return;

        /* Step 7: compute[r] Wait O(B) -> add_rmsnorm(B) -> MLP+Down(B) -> k_inc_u32(3) -> ev_ready[3] */
        k_wait_dma_flag<<<1, 1, 0, cs>>>(
            &rk.d_dma_flags[1 * (tp - 1)], &rk.d_dma_wait_ep[1],
            rk.h_abort_dev, rk.d_local_abort, tp - 1, timeout_ns);
        k_add_multi_rmsnorm<<<half, 256, 0, cs>>>(
            rk.d_norm_buf, rk.d_hidden, rk.d_proj_o, rk.dma_recv_o, lw.post_attn_ln,
            d_desc, half, half, 0, B, eng->max_m_eff, H, r, tp, inf.rms_norm_eps, rk.d_local_abort);
        emit_mlp_down_half(lw, half, 3, L);
        k_inc_u32<<<1, 1, 0, cs>>>(&rk.d_dma_sig_ep[3]);
        /* Step 8: comm[r] DMA D(B) + flag[3] -> ev_src_done[3] */
        if (!emit_dma_half(3, true, half)) return;

        /* Step 9: compute[r] Wait D(A) -> add(A), Wait D(B) -> add(B) */
        const bool is_last = (L + 1 == inf.num_hidden_layers);
        k_wait_dma_flag<<<1, 1, 0, cs>>>(
            &rk.d_dma_flags[2 * (tp - 1)], &rk.d_dma_wait_ep[2],
            rk.h_abort_dev, rk.d_local_abort, tp - 1, timeout_ns);
        if (!is_last) {
            k_add_multi_rmsnorm<<<half, 256, 0, cs>>>(
                rk.d_norm_buf, rk.d_hidden, rk.d_proj_d, rk.dma_recv_d, rk.layers[L + 1].input_ln,
                d_desc, 0, half, 0, B, eng->max_m_eff, H, r, tp, inf.rms_norm_eps, rk.d_local_abort);
        } else {
            k_add_multi_only<<<half, 256, 0, cs>>>(
                rk.d_hidden, rk.d_proj_d, rk.dma_recv_d,
                d_desc, 0, half, 0, B, eng->max_m_eff, H, r, tp, rk.d_local_abort);
        }
        k_wait_dma_flag<<<1, 1, 0, cs>>>(
            &rk.d_dma_flags[3 * (tp - 1)], &rk.d_dma_wait_ep[3],
            rk.h_abort_dev, rk.d_local_abort, tp - 1, timeout_ns);
        if (!is_last) {
            k_add_multi_rmsnorm<<<half, 256, 0, cs>>>(
                rk.d_norm_buf, rk.d_hidden, rk.d_proj_d, rk.dma_recv_d, rk.layers[L + 1].input_ln,
                d_desc, half, half, 0, B, eng->max_m_eff, H, r, tp, inf.rms_norm_eps, rk.d_local_abort);
        } else {
            k_add_multi_only<<<half, 256, 0, cs>>>(
                rk.d_hidden, rk.d_proj_d, rk.dma_recv_d,
                d_desc, half, half, 0, B, eng->max_m_eff, H, r, tp, rk.d_local_abort);
        }
    }

    /* Non-aliasing read-only final gather + sharded LM head + optional greedy argmax */
    k_gather_final_rmsnorm_ro<<<B, 256, 0, cs>>>(
        rk.d_logits_hidden, rk.d_hidden, rk.d_norm, d_desc, B, H, inf.rms_norm_eps, rk.d_local_abort);
    run_lm_head_rank(eng, rk, B, d_desc);

    if (do_greedy_tail) {
        AsTpArgmaxCand* abuf_r = rk.h_argmax_buf_dev + ((size_t)slot * tp + r) * AS_MAX_BATCH;
        AsTpPaddedU64*  aflg_r = rk.h_argmax_flags_dev + ((size_t)slot * tp + r) * AS_MAX_BATCH;
        k_local_argmax_row<<<B, 512, 0, cs>>>(
            abuf_r, aflg_r, rk.d_logits_local, d_desc, d_meta, rk.v_off, rk.v_local, rk.d_local_abort);
        if (r == 0) {
            k_reduce_global_argmax<<<1, 256, 0, cs>>>(
                rk.h_sampled_shared_dev + (size_t)slot * AS_MAX_BATCH,
                rk.d_sampled[slot],
                &rk.h_sampled_flag_dev[slot],
                rk.h_argmax_buf_dev + (size_t)slot * tp * AS_MAX_BATCH,
                rk.h_argmax_flags_dev + (size_t)slot * tp * AS_MAX_BATCH,
                d_desc, d_meta, rk.h_abort_dev, tp, timeout_ns);
        }
    }

    /* Join comm_stream back to compute_stream before EndCapture */
    if (cudaEventRecord(rk.ev_comm_join, dm) != cudaSuccess ||
        cudaStreamWaitEvent(cs, rk.ev_comm_join, 0) != cudaSuccess) {
        rk.last_err = -22;
    }
}

/* ============================================================================
 * TP=2 Eager StagedHostDMA Forward Pass (All Ranks Interleaved, Bounded Polling)
 * Zero unbounded cudaEventSynchronize; ev_ready from compute[r] before D2H on comm[r].
 * ============================================================================ */
static int32_t execute_tp_forward_staged_host_dma(
    AsEngine* eng,
    int32_t slot,
    int32_t T_bucket,
    int32_t B_decode_bucket,
    int32_t num_prefill_seqs,
    int32_t max_prefill_len,
    int32_t B_logits_bucket,
    bool    do_greedy_tail,
    uint64_t step_deadline_ns
) {
    const AsModelInfo& inf = eng->info;
    const int32_t tp = eng->tp_size;
    const int32_t H = inf.hidden_size;
    const int32_t Q_loc = eng->Q_local;
    const int32_t KV_loc = eng->KV_local;
    const int32_t FFN_loc = eng->FFN_local;
    const int32_t Q_dim_loc = Q_loc * AS_HEAD_DIM;
    const int32_t QKV_N_loc = (Q_loc + 2 * KV_loc) * AS_HEAD_DIM;
    const int32_t M_eff = as_cublaslt_m_eff(T_bucket);
    const int32_t M_logits_eff = as_cublaslt_m_eff(B_logits_bucket);
    const float   sm_scale = 1.0f / sqrtf((float)AS_HEAD_DIM);
    const bool    is_awq = (inf.quant_mode == AS_QUANT_AWQ_INT4);
    const uint64_t timeout_ns = (uint64_t)eng->timeout_ms * 1000000ULL;
    const size_t  xfer_bytes = (size_t)T_bucket * (size_t)H * sizeof(__nv_bfloat16);
    const size_t  kv_layer_elems = (size_t)inf.num_kv_blocks * 2 * (size_t)KV_loc * AS_BLOCK_SIZE * AS_HEAD_DIM;

    int32_t dev_list[AS_TP_MAX_RANKS];
    for (int32_t r = 0; r < tp; ++r) dev_list[r] = eng->ranks[r].dev_id;

    /* Preamble on all ranks */
    for (int32_t r = 0; r < tp; ++r) {
        AsRankState& rk = eng->ranks[r];
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -21;
        cudaStream_t cs = rk.compute_stream;
        const AsStepDesc* d_desc = rk.d_desc[slot];
        const AsTpStepMeta* d_meta = rk.d_tp_meta[slot];
        k_apply_block_deltas<<<4, 256, 0, cs>>>(rk.d_block_table, d_desc);
        const volatile uint64_t* prev_flag = &rk.h_sampled_flag_dev[slot ^ 1].v;
        const int32_t* prev_samp = rk.h_sampled_shared_dev + (size_t)(slot ^ 1) * AS_MAX_BATCH;
        k_tp_embed_tokens<<<M_eff, 256, 0, cs>>>(
            rk.d_hidden, rk.d_embed, d_desc, d_meta, prev_flag, prev_samp,
            rk.h_abort_dev, H, inf.vocab_size, timeout_ns, 0, M_eff);
        k_rmsnorm<<<M_eff, 256, 0, cs>>>(
            rk.d_norm_buf, nullptr, rk.d_hidden, rk.layers[0].input_ln, d_desc, H, inf.rms_norm_eps, 0, M_eff);
    }

    auto host_stage_exchange = [&](int32_t site) -> int32_t {
        cudaEvent_t evs[AS_TP_MAX_RANKS];
        for (int32_t r = 0; r < tp; ++r) {
            AsRankState& rk = eng->ranks[r];
            if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -21;
            const __nv_bfloat16* src = (site == 0) ? rk.d_proj_o : rk.d_proj_d;
            __nv_bfloat16* h_dst = eng->h_dma_host_stage + ((size_t)site * tp + r) * (size_t)AS_MAX_TOKENS * (size_t)H;
            /* ev_ready on compute[r] strictly before D2H on comm[r] (v6 R5-S01) */
            if (cudaEventRecord(rk.ev_ready[site], rk.compute_stream) != cudaSuccess ||
                cudaStreamWaitEvent(rk.comm_stream, rk.ev_ready[site], 0) != cudaSuccess ||
                cudaMemcpyAsync(h_dst, src, xfer_bytes, cudaMemcpyDeviceToHost, rk.comm_stream) != cudaSuccess ||
                cudaEventRecord(rk.ev_d2h[site], rk.comm_stream) != cudaSuccess) {
                return -23;
            }
            evs[r] = rk.ev_d2h[site];
        }
        int32_t prc = as_poll_events_with_deadline(evs, dev_list, tp, step_deadline_ns, &eng->poisoned, eng->h_abort);
        if (prc != 0) return prc;

        for (int32_t r = 0; r < tp; ++r) {
            AsRankState& rk = eng->ranks[r];
            if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -21;
            __nv_bfloat16* recv_base = (site == 0) ? rk.dma_recv_o : rk.dma_recv_d;
            for (int32_t p = 0; p < tp; ++p) {
                if (p == r) continue;
                int32_t p_lane = (p < r) ? p : (p - 1);
                __nv_bfloat16* d_dst = recv_base + (size_t)p_lane * (size_t)eng->max_m_eff * (size_t)H;
                const __nv_bfloat16* h_src = eng->h_dma_host_stage + ((size_t)site * tp + p) * (size_t)AS_MAX_TOKENS * (size_t)H;
                if (cudaMemcpyAsync(d_dst, h_src, xfer_bytes, cudaMemcpyHostToDevice, rk.comm_stream) != cudaSuccess) {
                    return -23;
                }
            }
            if (cudaEventRecord(rk.ev_h2d[site], rk.comm_stream) != cudaSuccess ||
                cudaStreamWaitEvent(rk.compute_stream, rk.ev_h2d[site], 0) != cudaSuccess) {
                return -22;
            }
        }
        return 0;
    };

    for (int32_t L = 0; L < inf.num_hidden_layers; ++L) {
        /* Attention + O projection on all ranks */
        for (int32_t r = 0; r < tp; ++r) {
            AsRankState& rk = eng->ranks[r];
            if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -21;
            cudaStream_t cs = rk.compute_stream;
            const AsStepDesc* d_desc = rk.d_desc[slot];
            const LayerWeights& lw = rk.layers[L];
            __nv_bfloat16* kv_layer = rk.d_kv_cache + (size_t)L * kv_layer_elems;

            run_linear_rank(eng, rk, rk.d_qkv, rk.d_norm_buf,
                            lw.w_qkv, is_awq ? &lw.awq_qkv : nullptr,
                            d_desc, T_bucket, 0, QKV_N_loc, H);
            dim3 qk_grd(T_bucket, Q_loc + KV_loc);
            k_qknorm_rope_kv_scatter<<<qk_grd, 64, 0, cs>>>(
                rk.d_q, kv_layer, rk.d_qkv,
                lw.q_norm, lw.k_norm, rk.d_inv_freq, rk.d_block_table,
                d_desc, Q_loc, KV_loc, inf.rms_norm_eps, 0);
            if (B_decode_bucket > 0) {
                int32_t dec_splits = (B_decode_bucket <= 8) ? 16 : ((B_decode_bucket <= 32) ? 8 : 4);
                dim3 d_grd(KV_loc, B_decode_bucket, dec_splits);
                k_gqa_flash_decode_splitk<<<d_grd, 32, 0, cs>>>(
                    rk.d_dec_o, rk.d_dec_m, rk.d_dec_l,
                    rk.d_q, kv_layer, rk.d_block_table, nullptr,
                    d_desc, Q_loc, KV_loc, dec_splits, sm_scale, 0, B_decode_bucket);
                dim3 r_grd(Q_loc, (num_prefill_seqs == 0) ? M_eff : B_decode_bucket);
                k_gqa_flash_decode_reduce<<<r_grd, AS_HEAD_DIM, 0, cs>>>(
                    rk.d_attn_out, nullptr, rk.d_dec_o, rk.d_dec_m, rk.d_dec_l, nullptr,
                    d_desc, Q_loc, dec_splits, 0, (num_prefill_seqs == 0) ? M_eff : 0);
            }
            if (num_prefill_seqs > 0 && max_prefill_len > 0) {
                if (Q_loc == KV_loc * 8) {
                    int32_t max_q_blks = (max_prefill_len + 7) / 8;
                    dim3 p_grd(num_prefill_seqs, max_q_blks, KV_loc);
                    k_paged_flash_prefill_gqa8<<<p_grd, 128, 0, cs>>>(
                        rk.d_attn_out, rk.d_q, kv_layer, rk.d_block_table, d_desc, Q_loc, KV_loc, sm_scale);
                } else if (Q_loc == KV_loc * 4) {
                    int32_t max_q_blks = (max_prefill_len + 15) / 16;
                    dim3 p_grd(num_prefill_seqs, max_q_blks, KV_loc);
                    k_paged_flash_prefill_gqa4<<<p_grd, 128, 0, cs>>>(
                        rk.d_attn_out, rk.d_q, kv_layer, rk.d_block_table, d_desc, Q_loc, KV_loc, sm_scale);
                } else {
                    int32_t max_q_blks = (max_prefill_len + 63) / 64;
                    dim3 p_grd(Q_loc, max_q_blks, num_prefill_seqs);
                    k_paged_flash_prefill_mma<<<p_grd, 128, 0, cs>>>(
                        rk.d_attn_out, rk.d_q, kv_layer, rk.d_block_table, d_desc, Q_loc, KV_loc, sm_scale);
                }
                if (M_eff > T_bucket) {
                    k_zero_bf16_rows<<<M_eff - T_bucket, 256, 0, cs>>>(rk.d_attn_out, d_desc, T_bucket, M_eff, Q_dim_loc);
                }
            }
            run_linear_rank(eng, rk, rk.d_proj_o, rk.d_attn_out,
                            lw.w_o, is_awq ? &lw.awq_o : nullptr,
                            d_desc, T_bucket, 0, H, Q_dim_loc);
            if (rk.last_err != 0) return rk.last_err;
            maybe_emit_test_jitter(eng, rk, r, L, 0);
        }

        /* O-Site Host-Staged DMA Exchange */
        int32_t xrc = host_stage_exchange(0);
        if (xrc != 0) return xrc;

        /* Post-Attn Add+RMSNorm + MLP + Down Projection on all ranks */
        for (int32_t r = 0; r < tp; ++r) {
            AsRankState& rk = eng->ranks[r];
            if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -21;
            cudaStream_t cs = rk.compute_stream;
            const AsStepDesc* d_desc = rk.d_desc[slot];
            const LayerWeights& lw = rk.layers[L];

            k_add_multi_rmsnorm<<<M_eff, 256, 0, cs>>>(
                rk.d_norm_buf, rk.d_hidden, rk.d_proj_o, rk.dma_recv_o, lw.post_attn_ln,
                d_desc, 0, M_eff, 0, M_eff, eng->max_m_eff, H, r, tp, inf.rms_norm_eps, nullptr);
            run_linear_rank(eng, rk, rk.d_gate_up, rk.d_norm_buf,
                            lw.w_gate_up, is_awq ? &lw.awq_gate_up : nullptr,
                            d_desc, T_bucket, 0, 2 * FFN_loc, H);
            dim3 s_grd(((FFN_loc / 8) + 255) / 256, M_eff);
            k_silu_mul<<<s_grd, 256, 0, cs>>>(rk.d_mlp_act, nullptr, rk.d_gate_up, d_desc, FFN_loc, 0, M_eff);
            run_linear_rank(eng, rk, rk.d_proj_d, rk.d_mlp_act,
                            lw.w_down, is_awq ? &lw.awq_down : nullptr,
                            d_desc, T_bucket, 0, H, FFN_loc);
            if (rk.last_err != 0) return rk.last_err;
            maybe_emit_test_jitter(eng, rk, r, L, 1);
        }

        /* D-Site Host-Staged DMA Exchange */
        xrc = host_stage_exchange(1);
        if (xrc != 0) return xrc;

        const bool is_last = (L + 1 == inf.num_hidden_layers);
        for (int32_t r = 0; r < tp; ++r) {
            AsRankState& rk = eng->ranks[r];
            if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -21;
            cudaStream_t cs = rk.compute_stream;
            const AsStepDesc* d_desc = rk.d_desc[slot];
            if (!is_last) {
                k_add_multi_rmsnorm<<<M_eff, 256, 0, cs>>>(
                    rk.d_norm_buf, rk.d_hidden, rk.d_proj_d, rk.dma_recv_d, rk.layers[L + 1].input_ln,
                    d_desc, 0, M_eff, 0, M_eff, eng->max_m_eff, H, r, tp, inf.rms_norm_eps, nullptr);
            } else {
                k_add_multi_only<<<M_eff, 256, 0, cs>>>(
                    rk.d_hidden, rk.d_proj_d, rk.dma_recv_d,
                    d_desc, 0, M_eff, 0, M_eff, eng->max_m_eff, H, r, tp, nullptr);
            }
        }
    }

    /* Final read-only gather + LM head + optional greedy tail */
    for (int32_t r = 0; r < tp; ++r) {
        AsRankState& rk = eng->ranks[r];
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -21;
        cudaStream_t cs = rk.compute_stream;
        const AsStepDesc* d_desc = rk.d_desc[slot];
        const AsTpStepMeta* d_meta = rk.d_tp_meta[slot];
        if (B_logits_bucket > 0) {
            k_gather_final_rmsnorm_ro<<<M_logits_eff, 256, 0, cs>>>(
                rk.d_logits_hidden, rk.d_hidden, rk.d_norm, d_desc, M_logits_eff, H, inf.rms_norm_eps, nullptr);
            run_lm_head_rank(eng, rk, B_logits_bucket, d_desc);
            if (rk.last_err != 0) return rk.last_err;
            if (do_greedy_tail) {
                AsTpArgmaxCand* abuf_r = rk.h_argmax_buf_dev + ((size_t)slot * tp + r) * AS_MAX_BATCH;
                AsTpPaddedU64*  aflg_r = rk.h_argmax_flags_dev + ((size_t)slot * tp + r) * AS_MAX_BATCH;
                k_local_argmax_row<<<B_logits_bucket, 512, 0, cs>>>(
                    abuf_r, aflg_r, rk.d_logits_local, d_desc, d_meta, rk.v_off, rk.v_local, nullptr);
                if (r == 0) {
                    k_reduce_global_argmax<<<1, 256, 0, cs>>>(
                        rk.h_sampled_shared_dev + (size_t)slot * AS_MAX_BATCH,
                        rk.d_sampled[slot],
                        &rk.h_sampled_flag_dev[slot],
                        rk.h_argmax_buf_dev + (size_t)slot * tp * AS_MAX_BATCH,
                        rk.h_argmax_flags_dev + (size_t)slot * tp * AS_MAX_BATCH,
                        d_desc, d_meta, rk.h_abort_dev, tp, timeout_ns);
                }
            }
        }
        if (cudaEventRecord(rk.ev_comm_join, rk.comm_stream) != cudaSuccess ||
            cudaStreamWaitEvent(cs, rk.ev_comm_join, 0) != cudaSuccess) {
            return -22;
        }
    }
    return 0;
}

/* ============================================================================
 * TP=2 All-Ranks 2D Stochastic Logits Gather -> Unified Finite k_sample_rows
 * ============================================================================ */
static int32_t execute_tp_stochastic_tail(
    AsEngine* eng,
    int32_t slot,
    int32_t num_logits_rows,
    uint64_t step_deadline_ns
) {
    if (num_logits_rows <= 0) return 0;
    const int32_t tp = eng->tp_size;
    const int32_t V  = eng->info.vocab_size;

    if (eng->p2p_all_pairs) {
        /* ALL ranks r = 0..tp-1 (INCLUDING rank 0!) copy into rank 0's full-pitch d_logits_full */
        for (int32_t r = 0; r < tp; ++r) {
            AsRankState& rk = eng->ranks[r];
            if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -21;
            if (cudaMemcpy2DAsync(
                    eng->ranks[0].d_logits_full + rk.v_off, (size_t)V * 2,
                    rk.d_logits_local, (size_t)rk.v_local * 2,
                    (size_t)rk.v_local * 2, (size_t)num_logits_rows,
                    cudaMemcpyDeviceToDevice, rk.compute_stream) != cudaSuccess) {
                return -23;
            }
            if (r > 0) {
                if (cudaEventRecord(rk.ev_logits_rdy, rk.compute_stream) != cudaSuccess) return -22;
            }
        }
        if (cudaSetDevice(eng->ranks[0].dev_id) != cudaSuccess) return -21;
        for (int32_t r = 1; r < tp; ++r) {
            if (cudaStreamWaitEvent(eng->ranks[0].compute_stream, eng->ranks[r].ev_logits_rdy, 0) != cudaSuccess) {
                return -22;
            }
        }
    } else {
        /* Non-P2P: ALL ranks 2D D2H into h_logits_stage[slot] -> bounded poll -> H2D onto rank 0 */
        cudaEvent_t evs[AS_TP_MAX_RANKS];
        int32_t     devs[AS_TP_MAX_RANKS];
        __nv_bfloat16* h_stage = eng->h_logits_stage + (size_t)slot * AS_MAX_BATCH * (size_t)V;
        for (int32_t r = 0; r < tp; ++r) {
            AsRankState& rk = eng->ranks[r];
            if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -21;
            if (cudaMemcpy2DAsync(
                    h_stage + rk.v_off, (size_t)V * 2,
                    rk.d_logits_local, (size_t)rk.v_local * 2,
                    (size_t)rk.v_local * 2, (size_t)num_logits_rows,
                    cudaMemcpyDeviceToHost, rk.compute_stream) != cudaSuccess ||
                cudaEventRecord(rk.ev_logits_d2h, rk.compute_stream) != cudaSuccess) {
                return -23;
            }
            evs[r]  = rk.ev_logits_d2h;
            devs[r] = rk.dev_id;
        }
        int32_t prc = as_poll_events_with_deadline(evs, devs, tp, step_deadline_ns, &eng->poisoned, eng->h_abort);
        if (prc != 0) return prc;

        if (cudaSetDevice(eng->ranks[0].dev_id) != cudaSuccess) return -21;
        if (cudaMemcpyAsync(eng->ranks[0].d_logits_full, h_stage,
                            (size_t)num_logits_rows * (size_t)V * 2,
                            cudaMemcpyHostToDevice, eng->ranks[0].compute_stream) != cudaSuccess) {
            return -23;
        }
    }

    /* Rank 0 runs unified finite-only k_sample_rows_tp_finite -> copies to h_sampled_shared -> publishes u64 flag */
    AsRankState& r0 = eng->ranks[0];
    if (cudaSetDevice(r0.dev_id) != cudaSuccess) return -21;
    k_sample_rows_tp_finite<<<num_logits_rows, 512, 0, r0.compute_stream>>>(
        r0.d_sampled[slot], r0.d_logits_full, r0.d_desc[slot], V);
    if (cudaMemcpyAsync(eng->h_sampled_shared + (size_t)slot * AS_MAX_BATCH,
                        r0.d_sampled[slot],
                        (size_t)num_logits_rows * sizeof(int32_t),
                        cudaMemcpyDeviceToHost, r0.compute_stream) != cudaSuccess) {
        return -23;
    }
    k_publish_u64_flag<<<1, 1, 0, r0.compute_stream>>>(&r0.h_sampled_flag_dev[slot].v, r0.d_tp_meta[slot]);
    return 0;
}

/* ============================================================================
 * Quiescent Post-Capture Reset (all ranks: block tables -> -1, flags/epochs/KV -> 0)
 * ============================================================================ */
static bool as_quiescent_reset_all_ranks(AsEngine* eng) {
    const size_t bt_bytes = (size_t)AS_MAX_BATCH * (size_t)AS_MAX_BLOCKS_PER_SEQ * sizeof(int32_t);
    const size_t kv_bytes = (size_t)eng->info.num_kv_blocks * (size_t)eng->info.num_hidden_layers *
                            2ULL * (size_t)eng->KV_local * AS_BLOCK_SIZE * AS_HEAD_DIM * 2ULL;
    const size_t hid_bytes = (size_t)eng->max_m_eff * (size_t)eng->info.hidden_size * 2ULL;
    const size_t lh_bytes  = (size_t)AS_MAX_BATCH * (size_t)eng->info.hidden_size * 2ULL;

    for (int32_t r = 0; r < eng->tp_size; ++r) {
        AsRankState& rk = eng->ranks[r];
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) return false;
        cudaStream_t cs = rk.compute_stream;
        if (cudaMemsetAsync(rk.d_block_table, 0xFF, bt_bytes, cs) != cudaSuccess ||
            cudaMemsetAsync(rk.d_kv_cache, 0, kv_bytes, cs) != cudaSuccess ||
            cudaMemsetAsync(rk.d_hidden, 0, hid_bytes, cs) != cudaSuccess ||
            cudaMemsetAsync(rk.d_norm_buf, 0, hid_bytes, cs) != cudaSuccess ||
            cudaMemsetAsync(rk.d_logits_hidden, 0, lh_bytes, cs) != cudaSuccess) {
            return false;
        }
        if (eng->tp_size > 1) {
            if (cudaMemsetAsync(rk.d_comm_slab, 0, (size_t)eng->slab_plan.total_bytes, cs) != cudaSuccess ||
                cudaMemsetAsync(rk.d_local_abort, 0, sizeof(uint32_t), cs) != cudaSuccess ||
                cudaMemsetAsync(rk.d_fused_epoch, 0, AS_TP_MAX_FUSED_ROWS * sizeof(uint32_t), cs) != cudaSuccess ||
                cudaMemsetAsync(rk.d_dma_sig_ep, 0, 4 * sizeof(uint32_t), cs) != cudaSuccess ||
                cudaMemsetAsync(rk.d_dma_wait_ep, 0, 4 * sizeof(uint32_t), cs) != cudaSuccess) {
                return false;
            }
        }
    }
    for (int32_t r = 0; r < eng->tp_size; ++r) {
        if (cudaSetDevice(eng->ranks[r].dev_id) != cudaSuccess ||
            cudaStreamSynchronize(eng->ranks[r].compute_stream) != cudaSuccess ||
            cudaStreamSynchronize(eng->ranks[r].comm_stream) != cudaSuccess) {
            return false;
        }
    }

    if (eng->h_abort_host) eng->h_abort_host->v = 0u;
    if (eng->h_host_stage) {
        const size_t sz = (size_t)2 * (size_t)eng->tp_size * (size_t)eng->max_fused_rows * (size_t)eng->info.hidden_size * 2ULL;
        std::memset(eng->h_host_stage, 0, sz);
    }
    if (eng->h_host_flags) {
        const size_t sz = (size_t)2 * (size_t)eng->tp_size * (size_t)eng->tp_size * (size_t)eng->max_fused_rows * sizeof(AsTpPaddedU32);
        std::memset(eng->h_host_flags, 0, sz);
    }
    if (eng->h_argmax_buf) {
        std::memset(eng->h_argmax_buf, 0, (size_t)AS_PIPELINE_SLOTS * (size_t)eng->tp_size * AS_MAX_BATCH * sizeof(AsTpArgmaxCand));
    }
    if (eng->h_argmax_flags) {
        std::memset(eng->h_argmax_flags, 0, (size_t)AS_PIPELINE_SLOTS * (size_t)eng->tp_size * AS_MAX_BATCH * sizeof(AsTpPaddedU64));
    }
    if (eng->h_sampled_shared) {
        std::memset(eng->h_sampled_shared, 0, (size_t)AS_PIPELINE_SLOTS * AS_MAX_BATCH * sizeof(int32_t));
    }
    if (eng->h_sampled_flag) {
        std::memset(eng->h_sampled_flag, 0, (size_t)AS_PIPELINE_SLOTS * sizeof(AsTpPaddedU64));
    }

    eng->validator.reset();
    if (eng->test_seed_logits_gen != 0ULL) {
        eng->validator.next_logits_gen = eng->test_seed_logits_gen;
    }
    eng->last_completed_launch_seq = 0ULL;
    eng->last_completed_tokens = 0;
    eng->last_completed_logits_rows = 0;
    eng->last_completed_slot = 0;
    return true;
}

/* ============================================================================
 * Section 4.2 Ordered Non-Circular Dispatch Helper (used by Capture & Launch)
 * ============================================================================ */
struct AsStepRoute {
    int32_t transport;    /* AS_TP_TRANSPORT_* */
    int32_t schedule;     /* AS_TP_SCHED_* */
    int32_t graph_mode;   /* AS_TP_GRAPH_* (if captured) */
    int32_t bucket_idx;   /* [0..kNumTpGraphBuckets-1] or -1 */
    int32_t B_bucket;     /* bucket size if graph, else num_tokens */
    bool    use_graph;
    bool    use_host_fused;
};

static AsStepRoute as_resolve_step_route(
    const AsEngine* eng,
    int32_t num_tokens,
    int32_t num_logits_rows,
    bool    all_decode,
    bool    all_greedy
) {
    AsStepRoute rt{};
    rt.transport      = AS_TP_TRANSPORT_AUTO;
    rt.schedule       = AS_TP_SCHED_NONE;
    rt.graph_mode     = AS_TP_GRAPH_NONE;
    rt.bucket_idx     = -1;
    rt.B_bucket       = num_tokens;
    rt.use_graph      = false;
    rt.use_host_fused = false;

    if (eng->tp_size == 1) {
        return rt;
    }

    const int32_t req = eng->tp_cfg.transport_mode;
    const bool p2p_dma_ok = eng->p2p_all_pairs && eng->peer_dma_qualified;
    /* Captured decode graphs stop right after run_lm_head_rank (+ ev_comm_join), so both greedy
     * and stochastic pure-decode steps reuse the exact same captured body graph! */
    (void)all_greedy;
    const bool is_decode_graph = eng->graphs_enabled && all_decode &&
                                 (num_tokens <= 256) && (num_logits_rows <= 256);

    int32_t bi = -1;
    int32_t B_bkt = num_tokens;
    if (is_decode_graph) {
        int32_t need = std::max(num_tokens, num_logits_rows);
        if (eng->test_min_bucket > need && eng->test_min_bucket <= 256) {
            need = eng->test_min_bucket;
        }
        for (int32_t i = 0; i < kNumTpGraphBuckets; ++i) {
            if (kTpGraphBuckets[i] >= need) {
                bi = i;
                B_bkt = kTpGraphBuckets[i];
                break;
            }
        }
    }

    const bool graph_cand = is_decode_graph && (bi >= 0);
    const int32_t M_exec = graph_cand ? B_bkt : num_tokens;
    const int64_t bytes_exec = (int64_t)M_exec * (int64_t)eng->info.hidden_size * 2LL;
    const bool fused_ok = (M_exec <= eng->max_fused_rows) && (bytes_exec <= (int64_t)eng->ar_cutoff_bytes);
    const bool mb2_ok = graph_cand && eng->mb_overlap_enabled && B_bkt >= 32 && (B_bkt % 2 == 0) &&
                        ((eng->mb2_bucket_mask >> bi) & 1u) != 0u;

    if (req == AS_TP_TRANSPORT_HOST || !eng->p2p_all_pairs) {
        rt.transport = AS_TP_TRANSPORT_HOST;
        if (fused_ok) {
            rt.schedule       = AS_TP_SCHED_FUSED;
            rt.use_host_fused = true;
            if (graph_cand) {
                rt.use_graph  = true;
                rt.bucket_idx = bi;
                rt.B_bucket   = B_bkt;
                rt.graph_mode = AS_TP_GRAPH_FUSED_PER_RANK;
            }
        } else {
            rt.schedule = AS_TP_SCHED_HOST_DMA;
            rt.B_bucket = num_tokens; /* Always eager */
        }
        return rt;
    }

    if (req == AS_TP_TRANSPORT_DMA) {
        rt.transport = AS_TP_TRANSPORT_DMA;
        if (graph_cand && mb2_ok) {
            rt.schedule   = AS_TP_SCHED_DMA_MB2;
            rt.use_graph  = true;
            rt.bucket_idx = bi;
            rt.B_bucket   = B_bkt;
            rt.graph_mode = AS_TP_GRAPH_MB2_PER_RANK;
        } else if (graph_cand) {
            rt.schedule   = AS_TP_SCHED_DMA_SINGLE;
            rt.use_graph  = true;
            rt.bucket_idx = bi;
            rt.B_bucket   = B_bkt;
            rt.graph_mode = AS_TP_GRAPH_DMA_SINGLE_PER_RANK;
        } else {
            rt.schedule   = AS_TP_SCHED_DMA_SINGLE;
            rt.B_bucket   = num_tokens;
        }
        return rt;
    }

    /* Requested AUTO or P2P with p2p_all_pairs == 1 */
    if (fused_ok) {
        rt.transport      = AS_TP_TRANSPORT_P2P;
        rt.schedule       = AS_TP_SCHED_FUSED;
        rt.use_host_fused = false;
        if (graph_cand) {
            rt.use_graph  = true;
            rt.bucket_idx = bi;
            rt.B_bucket   = B_bkt;
            rt.graph_mode = AS_TP_GRAPH_FUSED_PER_RANK;
        }
    } else if (!p2p_dma_ok) {
        rt.transport = AS_TP_TRANSPORT_HOST;
        rt.schedule  = AS_TP_SCHED_HOST_DMA;
        rt.B_bucket  = num_tokens;
    } else if (graph_cand && mb2_ok) {
        rt.transport  = AS_TP_TRANSPORT_DMA;
        rt.schedule   = AS_TP_SCHED_DMA_MB2;
        rt.use_graph  = true;
        rt.bucket_idx = bi;
        rt.B_bucket   = B_bkt;
        rt.graph_mode = AS_TP_GRAPH_MB2_PER_RANK;
    } else if (graph_cand) {
        rt.transport  = AS_TP_TRANSPORT_DMA;
        rt.schedule   = AS_TP_SCHED_DMA_SINGLE;
        rt.use_graph  = true;
        rt.bucket_idx = bi;
        rt.B_bucket   = B_bkt;
        rt.graph_mode = AS_TP_GRAPH_DMA_SINGLE_PER_RANK;
    } else {
        rt.transport  = AS_TP_TRANSPORT_DMA;
        rt.schedule   = AS_TP_SCHED_DMA_SINGLE;
        rt.B_bucket   = num_tokens;
    }
    return rt;
}

#endif /* AS_TP_ENGINE_CUH */
