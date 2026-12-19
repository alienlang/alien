#include "alien_train_cuda.h"
#include "at_arena_manifest.h"
#include "at_train_guards.h"
#include "at_flash_attn.cuh"
#include "at_kernels.cuh"
#include "at_engine_gemm.cuh"
#include "at_engine_step.cuh"

#include <cerrno>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <vector>

namespace {

struct BusyGuard {
    std::atomic<int> &flag;
    bool acquired;
    explicit BusyGuard(std::atomic<int> &f) : flag(f), acquired(false) {
        int expected = 0;
        acquired = flag.compare_exchange_strong(expected, 1);
    }
    ~BusyGuard() {
        if (acquired) flag.store(0);
    }
};

struct DeviceGuard {
    int prev_dev = -1;
    bool switched = false;
    bool ok = true;
    explicit DeviceGuard(int target_dev) {
        if (cudaGetDevice(&prev_dev) != cudaSuccess) {
            prev_dev = -1;
        }
        if (prev_dev != target_dev) {
            if (cudaSetDevice(target_dev) != cudaSuccess) {
                ok = false;
            } else {
                switched = true;
            }
        }
    }
    ~DeviceGuard() {
        if (switched && prev_dev >= 0) {
            cudaSetDevice(prev_dev);
        }
    }
};

static inline void set_last_metrics(AtEngine *eng, const AtStepMetrics &met) {
    std::lock_guard<std::mutex> lk(eng->state_mu);
    eng->last_metrics = met;
}

static inline double now_ms() {
    using clk = std::chrono::steady_clock;
    return std::chrono::duration<double, std::milli>(clk::now().time_since_epoch()).count();
}

static inline void poison_and_drain(AtEngine *eng) {
    eng->poisoned.store(1);
    if (eng->s_h2d) cudaStreamSynchronize(eng->s_h2d);
    if (eng->s_compute) cudaStreamSynchronize(eng->s_compute);
}

static inline int32_t reset_train_state_zero(AtEngine *eng) {
    cudaError_t e = cudaSuccess;
    if (eng->plan.sz_grad > 0) {
        e = cudaMemsetAsync(eng->grad_f32(), 0, eng->plan.sz_grad, eng->s_compute);
        if (e != cudaSuccess) return AT_ERR_CUDA;
    }
    if (eng->plan.sz_adam_m > 0) {
        e = cudaMemsetAsync(eng->adam_m_f32(), 0, eng->plan.sz_adam_m, eng->s_compute);
        if (e != cudaSuccess) return AT_ERR_CUDA;
    }
    if (eng->plan.sz_adam_v > 0) {
        e = cudaMemsetAsync(eng->adam_v_f32(), 0, eng->plan.sz_adam_v, eng->s_compute);
        if (e != cudaSuccess) return AT_ERR_CUDA;
    }
    e = cudaMemsetAsync(eng->persist_ptr<double>(eng->pl.off_window_accum), 0, 8 * sizeof(double), eng->s_compute);
    if (e != cudaSuccess) return AT_ERR_CUDA;
    e = cudaMemsetAsync(eng->out_slot_ptr(0), 0, sizeof(at_kern::AtDeviceOutputSlot), eng->s_compute);
    if (e != cudaSuccess) return AT_ERR_CUDA;
    e = cudaMemsetAsync(eng->out_slot_ptr(1), 0, sizeof(at_kern::AtDeviceOutputSlot), eng->s_compute);
    if (e != cudaSuccess) return AT_ERR_CUDA;
    std::memset(eng->pinned_out[0], 0, sizeof(at_kern::AtDeviceOutputSlot));
    std::memset(eng->pinned_out[1], 0, sizeof(at_kern::AtDeviceOutputSlot));
    at_kern::k_init_optim_state<<<1, 32, 0, eng->s_compute>>>(eng->optim_state_ptr());
    e = cudaStreamSynchronize(eng->s_compute);
    return (e == cudaSuccess) ? AT_OK : AT_ERR_CUDA;
}

static inline void destroy_graphs(AtEngine *eng) {
    for (int s = 0; s < 2; ++s) {
        if (eng->g_step[s]) { cudaGraphExecDestroy(eng->g_step[s]); eng->g_step[s] = nullptr; }
        if (eng->g_micro_first[s]) { cudaGraphExecDestroy(eng->g_micro_first[s]); eng->g_micro_first[s] = nullptr; }
        if (eng->g_micro_next[s]) { cudaGraphExecDestroy(eng->g_micro_next[s]); eng->g_micro_next[s] = nullptr; }
        if (eng->g_optim[s]) { cudaGraphExecDestroy(eng->g_optim[s]); eng->g_optim[s] = nullptr; }
    }
    eng->graphs_captured = 0;
}

static inline int32_t capture_graph_into(cudaStream_t stream, cudaGraphExec_t *out_exec,
                                         const std::function<cublasStatus_t()> &fn) {
    cudaGraph_t graph = nullptr;
    if (cudaStreamBeginCapture(stream, cudaStreamCaptureModeThreadLocal) != cudaSuccess) {
        return AT_ERR_CUDA;
    }
    cublasStatus_t st = fn();
    cudaError_t launch_e = cudaGetLastError();
    cudaError_t end_e = cudaStreamEndCapture(stream, &graph);
    if (st != CUBLAS_STATUS_SUCCESS || launch_e != cudaSuccess || end_e != cudaSuccess || !graph) {
        if (graph) cudaGraphDestroy(graph);
        return (st != CUBLAS_STATUS_SUCCESS) ? AT_ERR_CUBLAS : AT_ERR_CUDA;
    }
    cudaError_t inst_e = cudaGraphInstantiate(out_exec, graph, 0);
    cudaGraphDestroy(graph);
    if (inst_e != cudaSuccess) return AT_ERR_CUDA;
    if (cudaGraphUpload(*out_exec, stream) != cudaSuccess) {
        cudaGraphExecDestroy(*out_exec);
        *out_exec = nullptr;
        return AT_ERR_CUDA;
    }
    return AT_OK;
}

static inline int32_t validate_lr(const AtConfig &c, float lr) {
    if (!std::isfinite(lr) || lr < 0.0f) return AT_ERR_INVALID_ARG;
    if (lr * c.weight_decay > 1.0f) return AT_ERR_INVALID_ARG;
    return AT_OK;
}

static inline int32_t validate_window_inputs(
    const AtEngine *eng,
    const int32_t *input_ids,
    const int32_t *targets,
    const float *lp_old,
    const float *advantages,
    size_t num_tokens,
    uint64_t *out_valid_tokens
) {
    const AtConfig &c = eng->cfg;
    const size_t expected = (size_t)c.grad_accum_steps * (size_t)eng->mo.M;
    if (num_tokens != expected) return AT_ERR_BOUNDS;
    if (!input_ids || !targets) return AT_ERR_INVALID_ARG;
    if (c.mode == AT_MODE_GRPO && (!lp_old || !advantages)) return AT_ERR_INVALID_ARG;

    const int32_t V = c.vocab_size;
    const int32_t ign = c.ignore_index;
    uint64_t valid = 0;
    for (size_t i = 0; i < num_tokens; ++i) {
        int32_t id = input_ids[i];
        int32_t tg = targets[i];
        if (id < 0 || id >= V) return AT_ERR_BOUNDS;
        if (tg != ign) {
            if (tg < 0 || tg >= V) return AT_ERR_BOUNDS;
            if (c.mode == AT_MODE_GRPO) {
                if (!std::isfinite(lp_old[i]) || !std::isfinite(advantages[i])) {
                    return AT_ERR_INVALID_ARG;
                }
            }
            ++valid;
        }
    }
    *out_valid_tokens = valid;
    return AT_OK;
}

static inline void stage_microbatch_host(
    AtEngine *eng,
    int slot,
    const int32_t *ids_mb,
    const int32_t *tgts_mb,
    const float *lpo_mb,
    const float *adv_mb,
    float lr,
    uint64_t window_id,
    uint64_t valid_tokens_total,
    int reset_window
) {
    const int M = (int)eng->mo.M;
    uint8_t *pin = eng->pinned_in[slot];
    std::memcpy(pin + eng->il.off_input_ids, ids_mb, (size_t)M * sizeof(int32_t));
    std::memcpy(pin + eng->il.off_targets, tgts_mb, (size_t)M * sizeof(int32_t));
    if (eng->cfg.mode == AT_MODE_GRPO) {
        std::memcpy(pin + eng->il.off_lp_old, lpo_mb, (size_t)M * sizeof(float));
        std::memcpy(pin + eng->il.off_adv, adv_mb, (size_t)M * sizeof(float));
    }
    if (eng->cfg.mode == AT_MODE_PRETRAIN && eng->cfg.deterministic) {
        at_build_embed_runs(eng, ids_mb, M, reinterpret_cast<int32_t *>(pin + eng->il.off_embed_runs));
    }
    at_kern::AtInputScalars *sc = reinterpret_cast<at_kern::AtInputScalars *>(pin + eng->il.off_scalars);
    sc->lr = lr;
    sc->inv_window_valid = (valid_tokens_total > 0ULL) ? (float)(1.0 / (double)valid_tokens_total) : 0.0f;
    sc->window_id = window_id;
    sc->valid_tokens_total = valid_tokens_total;
    sc->reset_window = (uint32_t)reset_window;
    sc->_pad = 0u;
}

static inline int32_t run_step_common(
    AtEngine *eng,
    int expected_mode,
    const int32_t *input_ids,
    const int32_t *targets,
    const float *lp_old,
    const float *advantages,
    size_t num_tokens,
    float lr,
    int32_t sync_after,
    AtStepMetrics *out_metrics
) {
    if (!eng) return AT_ERR_INVALID_ARG;
    if (eng->cfg.mode != expected_mode) return AT_ERR_INVALID_ARG;

    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    if (eng->pending_probe_window.load()) return AT_ERR_INVALID_ARG;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    int32_t rc = validate_lr(eng->cfg, lr);
    if (rc != AT_OK) return rc;

    uint64_t total_valid = 0;
    rc = validate_window_inputs(eng, input_ids, targets, lp_old, advantages, num_tokens, &total_valid);
    if (rc != AT_OK) return rc;

    const double t_wall0 = now_ms();
    const uint64_t w = eng->window_counter;
    const int os = (int)(w & 1ULL);
    const int K = eng->cfg.grad_accum_steps;
    const size_t M = (size_t)eng->mo.M;

    /* Host-only empty-window skip: drain S_compute and read exact committed step */
    if (total_valid == 0ULL) {
        if (cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
        at_kern::AtOptimStepState st_host{};
        if (cudaMemcpy(&st_host, eng->optim_state_ptr(), sizeof(st_host), cudaMemcpyDeviceToHost) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
        at_kern::AtDeviceOutputSlot *po = eng->pinned_out[os];
        std::memset(po, 0, sizeof(*po));
        po->window_id = w;
        po->optim_step = st_host.step;
        po->valid_tokens = 0ULL;
        po->found_nonfinite = 0u;
        po->step_skipped = 1u;
        po->metrics_valid = 1u;

        AtStepMetrics met{};
        at_populate_metrics_from_slot(po, &met);
        met.step_wall_ms = now_ms() - t_wall0;
        met.gpu_event_ms = 0.0;
        met.host_submit_us = met.step_wall_ms * 1000.0;
        set_last_metrics(eng, met);
        eng->window_counter = w + 1ULL;
        if (out_metrics) *out_metrics = met;
        return AT_OK;
    }

    if (K == 1) {
        const int s = os;
        if (cudaEventSynchronize(eng->ev_slot_free[s]) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
        const double t_sub0 = now_ms();
        AtStepMetrics prev_met{};
        if (w >= 2ULL && !sync_after) {
            at_populate_metrics_from_slot(eng->pinned_out[s], &prev_met);
        }

        stage_microbatch_host(eng, s, input_ids, targets, lp_old, advantages, lr, w, total_valid, 1);
        eng->pinned_opt_sc[s]->lr = lr;
        eng->pinned_opt_sc[s]->_pad0 = 0.0f;
        eng->pinned_opt_sc[s]->window_id = w;
        eng->pinned_opt_sc[s]->valid_tokens_total = total_valid;

        if (sync_after && cudaEventRecord(eng->ev_step_start, eng->s_compute) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }

        if (cudaMemcpyAsync(eng->in_slot_base(s), eng->pinned_in[s], eng->il.total_bytes, cudaMemcpyHostToDevice, eng->s_h2d) != cudaSuccess ||
            cudaMemcpyAsync(eng->opt_sc_ptr(s), eng->pinned_opt_sc[s], sizeof(at_kern::AtOptimScalars), cudaMemcpyHostToDevice, eng->s_h2d) != cudaSuccess ||
            cudaEventRecord(eng->ev_h2d_done[s], eng->s_h2d) != cudaSuccess ||
            cudaStreamWaitEvent(eng->s_compute, eng->ev_h2d_done[s], 0) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }

        if (eng->graphs_captured && eng->g_step[s]) {
            if (cudaGraphLaunch(eng->g_step[s], eng->s_compute) != cudaSuccess) {
                poison_and_drain(eng);
                return AT_ERR_CUDA;
            }
        } else {
            if (at_emit_microbatch(eng, s, 1, 0, eng->s_compute) != CUBLAS_STATUS_SUCCESS) {
                poison_and_drain(eng);
                return AT_ERR_CUBLAS;
            }
            if (cudaGetLastError() != cudaSuccess ||
                at_emit_optimizer(eng, s, eng->opt_sc_ptr(s), eng->s_compute) != cudaSuccess ||
                cudaGetLastError() != cudaSuccess) {
                poison_and_drain(eng);
                return AT_ERR_CUDA;
            }
        }

        if (sync_after && cudaEventRecord(eng->ev_step_end, eng->s_compute) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
        if (cudaEventRecord(eng->ev_slot_free[s], eng->s_compute) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }

        const double submit_us = (now_ms() - t_sub0) * 1000.0;
        eng->window_counter = w + 1ULL;

        if (sync_after) {
            if (cudaEventSynchronize(eng->ev_slot_free[s]) != cudaSuccess) {
                poison_and_drain(eng);
                return AT_ERR_CUDA;
            }
            float gpu_ms = 0.0f;
            cudaEventElapsedTime(&gpu_ms, eng->ev_step_start, eng->ev_step_end);
            AtStepMetrics met{};
            at_populate_metrics_from_slot(eng->pinned_out[s], &met);
            met.step_wall_ms = now_ms() - t_wall0;
            met.gpu_event_ms = (double)gpu_ms;
            met.host_submit_us = submit_us;
            set_last_metrics(eng, met);
            if (out_metrics) *out_metrics = met;
        } else {
            prev_met.step_wall_ms = now_ms() - t_wall0;
            prev_met.gpu_event_ms = 0.0;
            prev_met.host_submit_us = submit_us;
            if (w < 2ULL) prev_met.metrics_valid = 0u;
            set_last_metrics(eng, prev_met);
            if (out_metrics) *out_metrics = prev_met;
        }
    } else {
        /* K > 1 pipeline */
        if (cudaEventSynchronize(eng->ev_optim_done[os]) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
        const double t_sub0 = now_ms();
        AtStepMetrics prev_met{};
        if (w >= 2ULL && !sync_after) {
            at_populate_metrics_from_slot(eng->pinned_out[os], &prev_met);
        }

        if (sync_after && cudaEventRecord(eng->ev_step_start, eng->s_compute) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }

        for (int m = 0; m < K; ++m) {
            const int s = m & 1;
            if (cudaEventSynchronize(eng->ev_slot_free[s]) != cudaSuccess) {
                poison_and_drain(eng);
                return AT_ERR_CUDA;
            }
            stage_microbatch_host(
                eng, s,
                input_ids + (size_t)m * M,
                targets + (size_t)m * M,
                lp_old ? (lp_old + (size_t)m * M) : nullptr,
                advantages ? (advantages + (size_t)m * M) : nullptr,
                lr, w, total_valid, (m == 0) ? 1 : 0);

            if (cudaMemcpyAsync(eng->in_slot_base(s), eng->pinned_in[s], eng->il.total_bytes, cudaMemcpyHostToDevice, eng->s_h2d) != cudaSuccess ||
                cudaEventRecord(eng->ev_h2d_done[s], eng->s_h2d) != cudaSuccess ||
                cudaStreamWaitEvent(eng->s_compute, eng->ev_h2d_done[s], 0) != cudaSuccess) {
                poison_and_drain(eng);
                return AT_ERR_CUDA;
            }

            if (eng->graphs_captured) {
                cudaGraphExec_t gx = (m == 0) ? eng->g_micro_first[s] : eng->g_micro_next[s];
                if (cudaGraphLaunch(gx, eng->s_compute) != cudaSuccess) {
                    poison_and_drain(eng);
                    return AT_ERR_CUDA;
                }
            } else {
                if (at_emit_microbatch(eng, s, (m == 0) ? 1 : 0, 0, eng->s_compute) != CUBLAS_STATUS_SUCCESS) {
                    poison_and_drain(eng);
                    return AT_ERR_CUBLAS;
                }
                if (cudaGetLastError() != cudaSuccess) {
                    poison_and_drain(eng);
                    return AT_ERR_CUDA;
                }
            }

            /* Unconditionally record ev_slot_free[s] after each microbatch */
            if (cudaEventRecord(eng->ev_slot_free[s], eng->s_compute) != cudaSuccess) {
                poison_and_drain(eng);
                return AT_ERR_CUDA;
            }
        }

        eng->pinned_opt_sc[os]->lr = lr;
        eng->pinned_opt_sc[os]->_pad0 = 0.0f;
        eng->pinned_opt_sc[os]->window_id = w;
        eng->pinned_opt_sc[os]->valid_tokens_total = total_valid;
        if (cudaMemcpyAsync(eng->opt_sc_ptr(os), eng->pinned_opt_sc[os], sizeof(at_kern::AtOptimScalars),
                            cudaMemcpyHostToDevice, eng->s_compute) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
        if (eng->graphs_captured && eng->g_optim[os]) {
            if (cudaGraphLaunch(eng->g_optim[os], eng->s_compute) != cudaSuccess) {
                poison_and_drain(eng);
                return AT_ERR_CUDA;
            }
        } else {
            if (at_emit_optimizer(eng, os, eng->opt_sc_ptr(os), eng->s_compute) != cudaSuccess ||
                cudaGetLastError() != cudaSuccess) {
                poison_and_drain(eng);
                return AT_ERR_CUDA;
            }
        }
        if (sync_after && cudaEventRecord(eng->ev_step_end, eng->s_compute) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
        if (cudaEventRecord(eng->ev_optim_done[os], eng->s_compute) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }

        const double submit_us = (now_ms() - t_sub0) * 1000.0;
        eng->window_counter = w + 1ULL;

        if (sync_after) {
            if (cudaEventSynchronize(eng->ev_optim_done[os]) != cudaSuccess) {
                poison_and_drain(eng);
                return AT_ERR_CUDA;
            }
            float gpu_ms = 0.0f;
            cudaEventElapsedTime(&gpu_ms, eng->ev_step_start, eng->ev_step_end);
            AtStepMetrics met{};
            at_populate_metrics_from_slot(eng->pinned_out[os], &met);
            met.step_wall_ms = now_ms() - t_wall0;
            met.gpu_event_ms = (double)gpu_ms;
            met.host_submit_us = submit_us;
            set_last_metrics(eng, met);
            if (out_metrics) *out_metrics = met;
        } else {
            prev_met.step_wall_ms = now_ms() - t_wall0;
            prev_met.gpu_event_ms = 0.0;
            prev_met.host_submit_us = submit_us;
            if (w < 2ULL) prev_met.metrics_valid = 0u;
            set_last_metrics(eng, prev_met);
            if (out_metrics) *out_metrics = prev_met;
        }
    }

    return AT_OK;
}

/* Pack strictly logical unpadded f32 host buffer into 128-element padded device slab */
static inline int32_t load_packed_f32_to_device(
    AtEngine *eng,
    const std::vector<AtTensorEntry> &table,
    uint64_t logical_elems,
    uint64_t padded_elems,
    const float *src,
    size_t num_elems,
    float *dst_f32,
    __nv_bfloat16 *dst_bf16
) {
    if (!src) return AT_ERR_INVALID_ARG;
    if (num_elems != (size_t)logical_elems) return AT_ERR_BOUNDS;

    /* Pre-upload finiteness and BF16 range check BEFORE mutating live device state */
    for (size_t i = 0; i < num_elems; ++i) {
        if (!std::isfinite(src[i]) || std::fabs(src[i]) > at_kern::AT_BF16_MAX) {
            return AT_ERR_NONFINITE;
        }
    }

    std::vector<float> h_padded;
    try {
        h_padded.assign((size_t)padded_elems, 0.0f);
    } catch (const std::bad_alloc &) {
        return AT_ERR_OOM_HOST;
    }
    size_t pos = 0;
    for (const auto &e : table) {
        std::memcpy(h_padded.data() + e.padded_elem_off, src + pos, (size_t)e.numel * sizeof(float));
        pos += (size_t)e.numel;
    }

    if (cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    if (cudaMemcpyAsync(dst_f32, h_padded.data(), (size_t)padded_elems * sizeof(float), cudaMemcpyHostToDevice, eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    if (dst_bf16) {
        const uint64_t g = std::min<uint64_t>((padded_elems + 255ULL) / 256ULL, 4096ULL);
        at_kern::k_cast_f32_to_bf16<<<(unsigned int)g, 256, 0, eng->s_compute>>>(dst_f32, dst_bf16, padded_elems);
    }
    at_kern::k_invalidate_optim_bounds<<<1, 32, 0, eng->s_compute>>>(eng->optim_state_ptr());
    if (cudaGetLastError() != cudaSuccess || cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    return AT_OK;
}

static inline int32_t dump_packed_f32_from_device(
    AtEngine *eng,
    const std::vector<AtTensorEntry> &table,
    uint64_t logical_elems,
    uint64_t padded_elems,
    const float *src_f32,
    float *dst,
    size_t num_elems
) {
    if (!dst) return AT_ERR_INVALID_ARG;
    if (num_elems != (size_t)logical_elems) return AT_ERR_BOUNDS;

    if (cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    std::vector<float> h_padded;
    try {
        h_padded.resize((size_t)padded_elems);
    } catch (const std::bad_alloc &) {
        return AT_ERR_OOM_HOST;
    }
    if (cudaMemcpy(h_padded.data(), src_f32, (size_t)padded_elems * sizeof(float), cudaMemcpyDeviceToHost) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    size_t pos = 0;
    for (const auto &e : table) {
        std::memcpy(dst + pos, h_padded.data() + e.padded_elem_off, (size_t)e.numel * sizeof(float));
        pos += (size_t)e.numel;
    }
    return AT_OK;
}

} /* anonymous namespace */

extern "C" {

int32_t at_compute_plan(const AtConfig *cfg, AtArenaPlan *out_plan) {
    return at_compute_plan_impl(cfg, out_plan);
}

int32_t at_engine_create(const AtConfig *cfg, const AtArenaPlan *plan, AtEngine **out_eng) {
    if (!cfg || !plan || !out_eng) return AT_ERR_INVALID_ARG;
    *out_eng = nullptr;

    const double t0 = now_ms();
    AtArenaPlan canonical{};
    int32_t rc = at_compute_plan_impl(cfg, &canonical);
    if (rc != AT_OK) return rc;

    /* Explicit ABI version + struct size validation before full-struct comparison */
    if (plan->abi_version != AT_ABI_VERSION || plan->struct_size != (uint32_t)sizeof(AtArenaPlan)) {
        return AT_ERR_ABI_MISMATCH;
    }
    /* Exact byte-for-byte canonical plan verification */
    if (std::memcmp(plan, &canonical, sizeof(AtArenaPlan)) != 0) {
        return AT_ERR_PLAN_INVALID;
    }

    struct EngineGuard {
        AtEngine *p = nullptr;
        ~EngineGuard() { if (p) at_engine_destroy(p); }
        AtEngine *release() { AtEngine *r = p; p = nullptr; return r; }
    };

    AtEngine *eng = new (std::nothrow) AtEngine();
    if (!eng) return AT_ERR_OOM_HOST;
    EngineGuard eg{eng};
    try {
    eng->cfg = *cfg;
    eng->plan = canonical;

    uint64_t n_dec = 0, n_nd = 0, n_tr = 0, n_bs = 0;
    rc = at_compute_sublayouts(cfg, &eng->mo, &eng->pl, &eng->cl, &eng->il, &n_dec, &n_nd, &n_tr, &n_bs);
    if (rc != AT_OK) return rc;

    rc = at_verify_arena_spans(eng);
    if (rc != AT_OK) return rc;

    at_build_tensor_tables(eng);

    if (cfg->mode == AT_MODE_PRETRAIN && cfg->deterministic) {
        eng->radix_a.resize((size_t)eng->mo.M);
        eng->radix_b.resize((size_t)eng->mo.M);
        eng->radix_cnt.resize(65536u);
    }

    DeviceGuard dg(cfg->device_id);
    if (!dg.ok) return AT_ERR_CUDA;
    cudaDeviceProp prop{};
    if (cudaGetDeviceProperties(&prop, cfg->device_id) != cudaSuccess) return AT_ERR_CUDA;
    eng->sm_arch = prop.major * 10 + prop.minor;
    eng->sm_count = prop.multiProcessorCount;
    eng->use_sm90_fa3 = 0;
    if (cfg->use_fp8 && eng->sm_arch != 90) {
        return AT_ERR_UNSUPPORTED;
    }
    size_t free_before = 0, total_dev = 0;
    if (cudaMemGetInfo(&free_before, &total_dev) != cudaSuccess) return AT_ERR_CUDA;

    const uint64_t admission = eng->plan.total_slab_bytes + AT_CUBLASLT_WORKSPACE_BYTES;
    if (cfg->vram_budget_bytes > 0ULL) {
        if (admission > cfg->vram_budget_bytes) return AT_ERR_VRAM_EXCEEDED;
    } else {
        if (admission > (uint64_t)free_before * 95ULL / 100ULL) return AT_ERR_VRAM_EXCEEDED;
    }

    if (cudaMalloc(reinterpret_cast<void **>(&eng->slab), eng->plan.total_slab_bytes) != cudaSuccess) {
        return AT_ERR_VRAM_EXCEEDED;
    }
    if (cudaMemset(eng->slab, 0, eng->plan.total_slab_bytes) != cudaSuccess) {
        return AT_ERR_CUDA;
    }

    if (eng->lt.init(AT_CUBLASLT_WORKSPACE_BYTES, cfg->deterministic) != 0) {
        return AT_ERR_CUBLAS;
    }

    if (cudaStreamCreateWithFlags(&eng->s_h2d, cudaStreamNonBlocking) != cudaSuccess ||
        cudaStreamCreateWithFlags(&eng->s_compute, cudaStreamNonBlocking) != cudaSuccess ||
        cudaEventCreate(&eng->ev_step_start) != cudaSuccess ||
        cudaEventCreate(&eng->ev_step_end) != cudaSuccess) {
        return AT_ERR_CUDA;
    }

    /* Hopper (sm_90a) FA3 WGMMA bitmask: bit 0 = forward, bit 1 = backward.
     * Verified live against the selected cubin image via k_fa3_sm90a_probe. */
    const int sm90_capable = (eng->sm_arch == 90 &&
        at_fa::at_fa3_sm90_image_ready(eng->s_compute, reinterpret_cast<int *>(eng->slab))) ? 1 : 0;
    eng->use_sm90_fa3 = sm90_capable ? 3 : 0;
    if (const char *fa3_env = std::getenv("ALIEN_TRAIN_SM90_FA3")) {
        if (sm90_capable && fa3_env[0] != '\0') {
            errno = 0;
            char *endp = nullptr;
            long v = std::strtol(fa3_env, &endp, 10);
            if (errno == 0 && endp != fa3_env && *endp == '\0' && v >= 0L && v <= 3L) {
                eng->use_sm90_fa3 = (int)v;
            }
        }
    }
    if (cudaMemsetAsync(eng->slab, 0, 256u, eng->s_compute) != cudaSuccess) {
        return AT_ERR_CUDA;
    }
    if (at_fa::at_fa2_init_smem_attrs(eng->use_sm90_fa3) != 0) {
        return AT_ERR_CUDA;
    }

    size_t pinned_total = 0;
    for (int s = 0; s < 2; ++s) {
        if (cudaEventCreateWithFlags(&eng->ev_h2d_done[s], cudaEventDisableTiming) != cudaSuccess ||
            cudaEventCreateWithFlags(&eng->ev_slot_free[s], cudaEventDisableTiming) != cudaSuccess ||
            cudaEventCreateWithFlags(&eng->ev_optim_done[s], cudaEventDisableTiming) != cudaSuccess ||
            cudaHostAlloc(reinterpret_cast<void **>(&eng->pinned_in[s]), eng->il.total_bytes, cudaHostAllocDefault) != cudaSuccess ||
            cudaHostAlloc(reinterpret_cast<void **>(&eng->pinned_out[s]), 256u, cudaHostAllocDefault) != cudaSuccess ||
            cudaHostAlloc(reinterpret_cast<void **>(&eng->pinned_opt_sc[s]), 256u, cudaHostAllocDefault) != cudaSuccess) {
            return AT_ERR_CUDA;
        }
        std::memset(eng->pinned_in[s], 0, eng->il.total_bytes);
        std::memset(eng->pinned_out[s], 0, 256u);
        std::memset(eng->pinned_opt_sc[s], 0, 256u);
        pinned_total += eng->il.total_bytes + 512u;

        /* Record initial events on idle streams so all start signaled */
        if (cudaEventRecord(eng->ev_h2d_done[s], eng->s_h2d) != cudaSuccess ||
            cudaEventRecord(eng->ev_slot_free[s], eng->s_compute) != cudaSuccess ||
            cudaEventRecord(eng->ev_optim_done[s], eng->s_compute) != cudaSuccess) {
            return AT_ERR_CUDA;
        }
    }

    if (at_init_rope_tables(eng) != AT_OK) {
        return AT_ERR_CUDA;
    }
    if (reset_train_state_zero(eng) != AT_OK) {
        return AT_ERR_CUDA;
    }
    if (cfg->use_fp8) {
        at_refresh_fp8_weights(eng, eng->s_compute);
        if (cudaGetLastError() != cudaSuccess || cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
            return AT_ERR_CUDA;
        }
    }

    /* Warmup & cuBLASLt plan setup (before weights are loaded) */
    const double t_tune0 = now_ms();
    {
        std::vector<int32_t> dummy_ids((size_t)eng->mo.M, 0);
        std::vector<int32_t> dummy_tgts((size_t)eng->mo.M, 0);
        std::vector<float> dummy_f((size_t)eng->mo.M, 0.0f);
        stage_microbatch_host(eng, 0, dummy_ids.data(), dummy_tgts.data(), dummy_f.data(), dummy_f.data(),
                              0.0f, 0ULL, eng->mo.M, 1);
        eng->pinned_opt_sc[0]->lr = 0.0f;
        eng->pinned_opt_sc[0]->window_id = 0ULL;
        eng->pinned_opt_sc[0]->valid_tokens_total = eng->mo.M;
        if (cudaMemcpyAsync(eng->in_slot_base(0), eng->pinned_in[0], eng->il.total_bytes, cudaMemcpyHostToDevice, eng->s_compute) != cudaSuccess ||
            cudaMemcpyAsync(eng->opt_sc_ptr(0), eng->pinned_opt_sc[0], sizeof(at_kern::AtOptimScalars), cudaMemcpyHostToDevice, eng->s_compute) != cudaSuccess) {
            return AT_ERR_CUDA;
        }

        if (at_emit_microbatch(eng, 0, 1, 0, eng->s_compute) != CUBLAS_STATUS_SUCCESS) {
            return AT_ERR_CUBLAS;
        }
        if (cfg->grad_accum_steps > 1) {
            if (at_emit_microbatch(eng, 0, 0, 0, eng->s_compute) != CUBLAS_STATUS_SUCCESS) {
                return AT_ERR_CUBLAS;
            }
        }
        if (at_emit_optimizer(eng, 0, eng->opt_sc_ptr(0), eng->s_compute) != cudaSuccess ||
            cudaGetLastError() != cudaSuccess ||
            cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
            return AT_ERR_CUDA;
        }
        if (reset_train_state_zero(eng) != AT_OK) {
            return AT_ERR_CUDA;
        }
    }
    const double tune_ms = now_ms() - t_tune0;

    /* Optional 2-slot CUDA Graph capture */
    const double t_cap0 = now_ms();
    if (cfg->use_cuda_graph) {
        int32_t grc = AT_OK;
        if (cfg->grad_accum_steps == 1) {
            for (int s = 0; s < 2 && grc == AT_OK; ++s) {
                grc = capture_graph_into(eng->s_compute, &eng->g_step[s], [&]() -> cublasStatus_t {
                    cublasStatus_t st = at_emit_microbatch(eng, s, 1, 0, eng->s_compute);
                    if (st != CUBLAS_STATUS_SUCCESS) return st;
                    return (at_emit_optimizer(eng, s, eng->opt_sc_ptr(s), eng->s_compute) == cudaSuccess)
                        ? CUBLAS_STATUS_SUCCESS : CUBLAS_STATUS_EXECUTION_FAILED;
                });
            }
        } else {
            for (int s = 0; s < 2 && grc == AT_OK; ++s) {
                grc = capture_graph_into(eng->s_compute, &eng->g_micro_first[s], [&]() -> cublasStatus_t {
                    return at_emit_microbatch(eng, s, 1, 0, eng->s_compute);
                });
                if (grc == AT_OK) {
                    grc = capture_graph_into(eng->s_compute, &eng->g_micro_next[s], [&]() -> cublasStatus_t {
                        return at_emit_microbatch(eng, s, 0, 0, eng->s_compute);
                    });
                }
                if (grc == AT_OK) {
                    grc = capture_graph_into(eng->s_compute, &eng->g_optim[s], [&]() -> cublasStatus_t {
                        return (at_emit_optimizer(eng, s, eng->opt_sc_ptr(s), eng->s_compute) == cudaSuccess)
                            ? CUBLAS_STATUS_SUCCESS : CUBLAS_STATUS_EXECUTION_FAILED;
                    });
                }
            }
        }
        if (grc != AT_OK) {
            return grc;
        }
        eng->graphs_captured = 1;
        if (reset_train_state_zero(eng) != AT_OK) {
            return AT_ERR_CUDA;
        }
    }
    const double cap_ms = now_ms() - t_cap0;

    size_t free_after = 0, total_after = 0;
    cudaMemGetInfo(&free_after, &total_after);

    eng->vram_stats.static_slab_bytes = eng->plan.total_slab_bytes;
    eng->vram_stats.cublaslt_workspace_bytes = AT_CUBLASLT_WORKSPACE_BYTES;
    eng->vram_stats.pinned_host_bytes = (uint64_t)pinned_total;
    eng->vram_stats.device_total_bytes = (uint64_t)total_dev;
    eng->vram_stats.device_free_before_create = (uint64_t)free_before;
    eng->vram_stats.device_free_after_create = (uint64_t)free_after;
    eng->vram_stats.driver_delta_bytes = (free_before > free_after) ? (uint64_t)(free_before - free_after) : 0ULL;
    eng->vram_stats.autotune_ms = tune_ms;
    eng->vram_stats.graph_capture_ms = cap_ms;
    eng->vram_stats.init_total_ms = now_ms() - t0;

    *out_eng = eg.release();
    return AT_OK;
    } catch (const std::bad_alloc &) {
        return AT_ERR_OOM_HOST;
    }
}

int32_t at_engine_destroy(AtEngine *eng) {
    if (!eng) return AT_ERR_INVALID_ARG;
    {
        DeviceGuard dg(eng->cfg.device_id);
        const int was_poisoned = (eng->poisoned.load() != 0) ? 1 : 0;
        const int h2d_ok = (!dg.ok) ? 0 : ((!eng->s_h2d || cudaStreamSynchronize(eng->s_h2d) == cudaSuccess) ? 1 : 0);
        const int comp_ok = (!dg.ok) ? 0 : ((!eng->s_compute || cudaStreamSynchronize(eng->s_compute) == cudaSuccess) ? 1 : 0);
        if (at_engine_destroy_sync_ok(dg.ok ? 1 : 0, was_poisoned, h2d_ok, comp_ok)) {
            destroy_graphs(eng);
            for (int s = 0; s < 2; ++s) {
                if (eng->ev_h2d_done[s]) cudaEventDestroy(eng->ev_h2d_done[s]);
                if (eng->ev_slot_free[s]) cudaEventDestroy(eng->ev_slot_free[s]);
                if (eng->ev_optim_done[s]) cudaEventDestroy(eng->ev_optim_done[s]);
                if (eng->pinned_in[s]) cudaFreeHost(eng->pinned_in[s]);
                if (eng->pinned_out[s]) cudaFreeHost(eng->pinned_out[s]);
                if (eng->pinned_opt_sc[s]) cudaFreeHost(eng->pinned_opt_sc[s]);
            }
            if (eng->ev_step_start) cudaEventDestroy(eng->ev_step_start);
            if (eng->ev_step_end) cudaEventDestroy(eng->ev_step_end);
            if (eng->s_h2d) cudaStreamDestroy(eng->s_h2d);
            if (eng->s_compute) cudaStreamDestroy(eng->s_compute);
            eng->lt.destroy();
            if (eng->slab) cudaFree(eng->slab);
        } else {
            /* Quarantine pinned host staging, device slab, workspace, and streams when either
             * stream sync fails or the engine is poisoned to prevent async GPU DMA UAF. */
            eng->poisoned.store(1);
        }
    }
    delete eng;
    return AT_OK;
}

int32_t at_engine_sync(AtEngine *eng) {
    if (!eng) return AT_ERR_INVALID_ARG;
    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    if (cudaStreamSynchronize(eng->s_h2d) != cudaSuccess ||
        cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    if (eng->window_counter > 0ULL) {
        int last_os = (int)((eng->window_counter - 1ULL) & 1ULL);
        std::lock_guard<std::mutex> lk(eng->state_mu);
        at_populate_metrics_from_slot(eng->pinned_out[last_os], &eng->last_metrics);
    }
    return AT_OK;
}

int32_t at_engine_get_vram_stats(const AtEngine *eng, AtVramStats *out_stats) {
    if (!eng || !out_stats) return AT_ERR_INVALID_ARG;
    *out_stats = eng->vram_stats;
    return AT_OK;
}

int32_t at_engine_get_last_metrics(const AtEngine *eng, AtStepMetrics *out_metrics) {
    if (!eng || !out_metrics) return AT_ERR_INVALID_ARG;
    std::lock_guard<std::mutex> lk(eng->state_mu);
    *out_metrics = eng->last_metrics;
    return AT_OK;
}

int32_t at_engine_init_weights(AtEngine *eng, uint64_t seed) {
    if (!eng) return AT_ERR_INVALID_ARG;
    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    if (eng->pending_probe_window.load()) return AT_ERR_INVALID_ARG;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    if (cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }

    /* Fast deterministic per-index GPU weight initialization (zero host allocation/CPU loop) */
    const AtConfig &c = eng->cfg;
    if (c.mode == AT_MODE_PRETRAIN) {
        if (cudaMemsetAsync(eng->w_master_f32(), 0, eng->plan.sz_w_master, eng->s_compute) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
        uint64_t t_idx = 0;
        for (const auto &e : eng->base_tensors) {
            const int is_norm = (e.padded_elem_off >= eng->mo.nodecay_base) ? 1 : 0;
            const uint64_t g = std::min<uint64_t>((e.numel + 255ULL) / 256ULL, 4096ULL);
            at_kern::k_init_slice_f32<<<(unsigned int)g, 256, 0, eng->s_compute>>>(
                eng->w_master_f32() + e.padded_elem_off, e.numel,
                seed ^ ((t_idx + 1ULL) * 0x9e3779b97f4a7c15ULL), 0.02f, is_norm);
            ++t_idx;
        }
        const uint64_t g = std::min<uint64_t>((eng->plan.n_train_elems + 255ULL) / 256ULL, 4096ULL);
        at_kern::k_cast_f32_to_bf16<<<(unsigned int)g, 256, 0, eng->s_compute>>>(
            eng->w_master_f32(), eng->w_train_bf16(), eng->plan.n_train_elems);
    } else {
        if (cudaMemsetAsync(eng->w_model_bf16(), 0, eng->plan.sz_w_base, eng->s_compute) != cudaSuccess ||
            cudaMemsetAsync(eng->w_master_f32(), 0, eng->plan.sz_w_master, eng->s_compute) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
        uint64_t t_idx = 0;
        for (const auto &e : eng->base_tensors) {
            const int is_norm = (e.padded_elem_off >= eng->mo.nodecay_base) ? 1 : 0;
            const uint64_t g = std::min<uint64_t>((e.numel + 255ULL) / 256ULL, 4096ULL);
            at_kern::k_init_slice_bf16<<<(unsigned int)g, 256, 0, eng->s_compute>>>(
                eng->w_model_bf16() + e.padded_elem_off, e.numel,
                seed ^ ((t_idx + 1ULL) * 0x9e3779b97f4a7c15ULL), 0.02f, is_norm);
            ++t_idx;
        }
        for (size_t idx = 0; idx < eng->lora_tensors.size(); ++idx) {
            const auto &e = eng->lora_tensors[idx];
            const size_t slot_in_l = idx % 11;
            const bool is_A = (slot_in_l == 0 || slot_in_l == 4 || slot_in_l == 6 || slot_in_l == 9);
            if (is_A) {
                const uint64_t g = std::min<uint64_t>((e.numel + 255ULL) / 256ULL, 4096ULL);
                at_kern::k_init_slice_f32<<<(unsigned int)g, 256, 0, eng->s_compute>>>(
                    eng->w_master_f32() + e.padded_elem_off, e.numel,
                    seed ^ ((uint64_t)(idx + 10001u) * 0xbf58476d1ce4e5b9ULL), 0.02f, 0);
            }
        }
        const uint64_t g = std::min<uint64_t>((eng->plan.n_train_elems + 255ULL) / 256ULL, 4096ULL);
        at_kern::k_cast_f32_to_bf16<<<(unsigned int)g, 256, 0, eng->s_compute>>>(
            eng->w_master_f32(), eng->w_train_bf16(), eng->plan.n_train_elems);
    }

    if (c.use_fp8) {
        at_refresh_fp8_weights(eng, eng->s_compute);
        if (cudaGetLastError() != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
    }
    if (reset_train_state_zero(eng) != AT_OK) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    eng->window_counter = 0ULL;
    {
        AtStepMetrics zmet{};
        set_last_metrics(eng, zmet);
    }
    return AT_OK;
}

int32_t at_engine_load_weights_f32(AtEngine *eng, const float *flat_params, size_t num_elems) {
    if (!eng) return AT_ERR_INVALID_ARG;
    if (eng->cfg.mode != AT_MODE_PRETRAIN) return AT_ERR_INVALID_ARG;
    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    if (eng->pending_probe_window.load()) return AT_ERR_INVALID_ARG;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    int32_t rc = load_packed_f32_to_device(
        eng, eng->base_tensors, eng->logical_base_elems, eng->plan.n_train_elems,
        flat_params, num_elems, eng->w_master_f32(), eng->w_train_bf16());
    if (rc != AT_OK) return rc;
    if (eng->cfg.use_fp8) {
        at_refresh_fp8_weights(eng, eng->s_compute);
        if (cudaGetLastError() != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
    }
    if (reset_train_state_zero(eng) != AT_OK) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    return AT_OK;
}

int32_t at_engine_dump_weights_f32(AtEngine *eng, float *flat_params, size_t num_elems) {
    if (!eng) return AT_ERR_INVALID_ARG;
    if (eng->cfg.mode != AT_MODE_PRETRAIN) return AT_ERR_INVALID_ARG;
    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    return dump_packed_f32_from_device(
        eng, eng->base_tensors, eng->logical_base_elems, eng->plan.n_train_elems,
        eng->w_master_f32(), flat_params, num_elems);
}

int32_t at_engine_load_base_bf16(AtEngine *eng, const uint16_t *base_bf16, size_t num_elems) {
    if (!eng || !base_bf16) return AT_ERR_INVALID_ARG;
    if (eng->cfg.mode == AT_MODE_PRETRAIN) return AT_ERR_INVALID_ARG;
    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    if (eng->pending_probe_window.load()) return AT_ERR_INVALID_ARG;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    if (num_elems != (size_t)eng->logical_base_elems) return AT_ERR_BOUNDS;

    /* Pre-upload finiteness check */
    for (size_t i = 0; i < num_elems; ++i) {
        if ((base_bf16[i] & 0x7f80u) == 0x7f80u) return AT_ERR_NONFINITE;
    }

    std::vector<uint16_t> h_pad;
    try {
        h_pad.assign((size_t)eng->plan.n_base_elems, 0u);
    } catch (const std::bad_alloc &) {
        return AT_ERR_OOM_HOST;
    }
    size_t pos = 0;
    for (const auto &e : eng->base_tensors) {
        std::memcpy(h_pad.data() + e.padded_elem_off, base_bf16 + pos, (size_t)e.numel * sizeof(uint16_t));
        pos += (size_t)e.numel;
    }

    if (cudaStreamSynchronize(eng->s_compute) != cudaSuccess ||
        cudaMemcpyAsync(eng->w_model_bf16(), h_pad.data(), h_pad.size() * sizeof(uint16_t), cudaMemcpyHostToDevice, eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    if (eng->cfg.use_fp8) {
        at_refresh_fp8_weights(eng, eng->s_compute);
    }
    if (cudaGetLastError() != cudaSuccess || cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    return AT_OK;
}

int32_t at_engine_load_lora_f32(AtEngine *eng, const float *lora_params, size_t num_elems) {
    if (!eng) return AT_ERR_INVALID_ARG;
    if (eng->cfg.mode == AT_MODE_PRETRAIN) return AT_ERR_INVALID_ARG;
    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    if (eng->pending_probe_window.load()) return AT_ERR_INVALID_ARG;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    int32_t rc = load_packed_f32_to_device(
        eng, eng->lora_tensors, eng->logical_lora_elems, eng->plan.n_train_elems,
        lora_params, num_elems, eng->w_master_f32(), eng->w_train_bf16());
    if (rc != AT_OK) return rc;
    if (reset_train_state_zero(eng) != AT_OK) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    return AT_OK;
}

int32_t at_engine_dump_lora_f32(AtEngine *eng, float *lora_params, size_t num_elems) {
    if (!eng) return AT_ERR_INVALID_ARG;
    if (eng->cfg.mode == AT_MODE_PRETRAIN) return AT_ERR_INVALID_ARG;
    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    return dump_packed_f32_from_device(
        eng, eng->lora_tensors, eng->logical_lora_elems, eng->plan.n_train_elems,
        eng->w_master_f32(), lora_params, num_elems);
}

int32_t at_engine_dump_grads_f32(AtEngine *eng, float *flat_grads, size_t num_elems) {
    if (!eng) return AT_ERR_INVALID_ARG;
    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    if (eng->cfg.mode == AT_MODE_PRETRAIN) {
        return dump_packed_f32_from_device(
            eng, eng->base_tensors, eng->logical_base_elems, eng->plan.n_train_elems,
            eng->grad_f32(), flat_grads, num_elems);
    }
    return dump_packed_f32_from_device(
        eng, eng->lora_tensors, eng->logical_lora_elems, eng->plan.n_train_elems,
        eng->grad_f32(), flat_grads, num_elems);
}

int32_t at_engine_step_pretrain(
    AtEngine *eng, const int32_t *input_ids, const int32_t *targets,
    size_t num_tokens, float lr, int32_t sync_after, AtStepMetrics *out_metrics
) {
    return run_step_common(eng, AT_MODE_PRETRAIN, input_ids, targets, nullptr, nullptr, num_tokens, lr, sync_after, out_metrics);
}

int32_t at_engine_step_lora_sft(
    AtEngine *eng, const int32_t *input_ids, const int32_t *targets,
    size_t num_tokens, float lr, int32_t sync_after, AtStepMetrics *out_metrics
) {
    return run_step_common(eng, AT_MODE_LORA_SFT, input_ids, targets, nullptr, nullptr, num_tokens, lr, sync_after, out_metrics);
}

int32_t at_engine_step_grpo(
    AtEngine *eng, const int32_t *input_ids, const int32_t *targets,
    const float *lp_old, const float *advantages,
    size_t num_tokens, float lr, int32_t sync_after, AtStepMetrics *out_metrics
) {
    return run_step_common(eng, AT_MODE_GRPO, input_ids, targets, lp_old, advantages, num_tokens, lr, sync_after, out_metrics);
}

int32_t at_engine_step_fwd_bwd_only(
    AtEngine *eng, const int32_t *input_ids, const int32_t *targets,
    const float *lp_old, const float *advantages,
    size_t num_tokens, AtStepMetrics *out_metrics
) {
    if (!eng) return AT_ERR_INVALID_ARG;
    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    if (eng->pending_probe_window.load()) return AT_ERR_INVALID_ARG;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    uint64_t total_valid = 0;
    int32_t rc = validate_window_inputs(eng, input_ids, targets, lp_old, advantages, num_tokens, &total_valid);
    if (rc != AT_OK) return rc;

    if (cudaStreamSynchronize(eng->s_h2d) != cudaSuccess ||
        cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }

    at_kern::AtOptimStepState st_host{};
    if (cudaMemcpy(&st_host, eng->optim_state_ptr(), sizeof(st_host), cudaMemcpyDeviceToHost) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }

    const uint64_t w = eng->window_counter;
    if (total_valid == 0ULL) {
        AtStepMetrics met{};
        met.window_id = w;
        met.optim_step = st_host.step;
        met.valid_tokens = 0ULL;
        met.step_skipped = 1u;
        met.metrics_valid = 1u;
        set_last_metrics(eng, met);
        if (out_metrics) *out_metrics = met;
        /* Do NOT arm pending_probe_window on empty window */
        return AT_OK;
    }

    if (cudaMemsetAsync(eng->grad_f32(), 0, eng->plan.sz_grad, eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }

    const int K = eng->cfg.grad_accum_steps;
    const size_t M = (size_t)eng->mo.M;
    for (int m = 0; m < K; ++m) {
        if (m > 0 && cudaEventSynchronize(eng->ev_h2d_done[0]) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
        stage_microbatch_host(
            eng, 0,
            input_ids + (size_t)m * M,
            targets + (size_t)m * M,
            lp_old ? (lp_old + (size_t)m * M) : nullptr,
            advantages ? (advantages + (size_t)m * M) : nullptr,
            0.0f, w, total_valid, (m == 0) ? 1 : 0);
        if (cudaMemcpyAsync(eng->in_slot_base(0), eng->pinned_in[0], eng->il.total_bytes,
                            cudaMemcpyHostToDevice, eng->s_compute) != cudaSuccess ||
            cudaEventRecord(eng->ev_h2d_done[0], eng->s_compute) != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
        if (at_emit_microbatch(eng, 0, (m == 0) ? 1 : 0, 0, eng->s_compute) != CUBLAS_STATUS_SUCCESS) {
            poison_and_drain(eng);
            return AT_ERR_CUBLAS;
        }
        if (cudaGetLastError() != cudaSuccess) {
            poison_and_drain(eng);
            return AT_ERR_CUDA;
        }
    }
    if (cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }

    double h_accum[4] = {0.0, 0.0, 0.0, 0.0};
    if (cudaMemcpy(h_accum, eng->persist_ptr<double>(eng->pl.off_window_accum), sizeof(h_accum), cudaMemcpyDeviceToHost) != cudaSuccess ||
        cudaMemcpy(&st_host, eng->optim_state_ptr(), sizeof(st_host), cudaMemcpyDeviceToHost) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }

    AtStepMetrics met{};
    const double inv_vt = 1.0 / (double)total_valid;
    if (eng->cfg.mode == AT_MODE_GRPO) {
        met.loss = h_accum[0] * inv_vt;
        met.kl_mean = h_accum[1] * inv_vt;
        met.clip_frac = h_accum[2] * inv_vt;
    } else {
        met.loss = (h_accum[0] + h_accum[1]) * inv_vt;
        met.z_loss = h_accum[1] * inv_vt;
    }
    met.window_id = w;
    met.optim_step = st_host.step;
    met.valid_tokens = total_valid;
    met.found_nonfinite = st_host.found_nonfinite;
    met.step_skipped = 0u;
    met.metrics_valid = 1u;

    eng->pending_probe_window.store(1);
    eng->probe_slot = (int)(w & 1ULL);
    eng->probe_valid_tokens = total_valid;
    set_last_metrics(eng, met);
    if (out_metrics) *out_metrics = met;
    return AT_OK;
}

int32_t at_engine_apply_optim_only(AtEngine *eng, float lr, AtStepMetrics *out_metrics) {
    if (!eng) return AT_ERR_INVALID_ARG;
    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    if (!eng->pending_probe_window.load()) return AT_ERR_INVALID_ARG;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    int32_t rc = validate_lr(eng->cfg, lr);
    if (rc != AT_OK) return rc;

    const uint64_t w = eng->window_counter;
    const int os = eng->probe_slot;
    eng->pinned_opt_sc[os]->lr = lr;
    eng->pinned_opt_sc[os]->_pad0 = 0.0f;
    eng->pinned_opt_sc[os]->window_id = w;
    eng->pinned_opt_sc[os]->valid_tokens_total = eng->probe_valid_tokens;

    if (cudaMemcpyAsync(eng->opt_sc_ptr(os), eng->pinned_opt_sc[os], sizeof(at_kern::AtOptimScalars),
                        cudaMemcpyHostToDevice, eng->s_compute) != cudaSuccess ||
        at_emit_optimizer(eng, os, eng->opt_sc_ptr(os), eng->s_compute) != cudaSuccess ||
        cudaGetLastError() != cudaSuccess ||
        cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }

    AtStepMetrics met{};
    at_populate_metrics_from_slot(eng->pinned_out[os], &met);
    eng->pending_probe_window.store(0);
    eng->window_counter = w + 1ULL;
    set_last_metrics(eng, met);
    if (out_metrics) *out_metrics = met;
    return AT_OK;
}

int32_t at_engine_discard_grads(AtEngine *eng) {
    if (!eng) return AT_ERR_INVALID_ARG;
    BusyGuard bg(eng->busy);
    if (!bg.acquired) return AT_ERR_INVALID_ARG;
    if (eng->poisoned.load()) return AT_ERR_POISONED;
    if (!eng->pending_probe_window.load()) return AT_ERR_INVALID_ARG;
    DeviceGuard dg(eng->cfg.device_id);
    if (!dg.ok) return AT_ERR_CUDA;

    if (cudaMemsetAsync(eng->grad_f32(), 0, eng->plan.sz_grad, eng->s_compute) != cudaSuccess ||
        cudaStreamSynchronize(eng->s_compute) != cudaSuccess) {
        poison_and_drain(eng);
        return AT_ERR_CUDA;
    }
    eng->pending_probe_window.store(0);
    return AT_OK;
}

} /* extern "C" */

#include "at_engine_ffi.cuh"
