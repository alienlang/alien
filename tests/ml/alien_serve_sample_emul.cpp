/* tests/ml/alien_serve_sample_emul.cpp -- Verbatim CPU coroutine engine for as_kernels.cuh.
 * Executes k_sample_rows and k_spec_verify_accept verbatim with 512 cooperative threads;
 * all test cases, oracles, and 480-case differential sampler live in alien_serve_sample_emul.aln. */
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include "alien_serve_cuda.h"

#if defined(__has_feature)
#if __has_feature(address_sanitizer)
#define AS_EMUL_ASAN 1
#endif
#endif
#if defined(__SANITIZE_ADDRESS__)
#define AS_EMUL_ASAN 1
#endif
#ifdef AS_EMUL_ASAN
extern "C" {
void __sanitizer_start_switch_fiber(void** fake_stack_save, const void* bottom, size_t size);
void __sanitizer_finish_switch_fiber(void* fake_stack_save, const void** bottom_old, size_t* size_old);
}
#endif
#if !defined(__x86_64__)
#include <ucontext.h>
#endif

namespace as_sample_emul {
static constexpr int kBlockDim = 512;
static constexpr size_t kStackBytes = 32768;
struct __nv_bfloat16 { uint16_t raw; };
static inline float __bfloat162float(__nv_bfloat16 a) { uint32_t u = (uint32_t)a.raw << 16; float f = 0.0f; std::memcpy(&f, &u, 4); return f; }
struct Dim3 { int x, y, z; };
static Dim3 threadIdx{0, 0, 0}, blockIdx{0, 0, 0}, blockDim{kBlockDim, 1, 1};
enum YieldKind { Y_NONE = 0, Y_BARRIER = 1, Y_SHFL = 2, Y_DONE = 3 };

struct CoroState {
    int cur = -1, active_threads = kBlockDim;
    YieldKind ykind[kBlockDim];
    uint32_t shfl_val[kBlockDim];
    int shfl_off[kBlockDim];
    bool done[kBlockDim], diverged = false, run_spec = false;
    int32_t* arg_out = nullptr;
    const int32_t* arg_sampled = nullptr;
    const __nv_bfloat16* arg_logits = nullptr;
    const AsStepDesc* arg_desc = nullptr;
    int32_t arg_V = 0;
#if defined(__x86_64__)
    void* main_rsp = nullptr;
    void* thr_rsp[kBlockDim];
#else
    ucontext_t main_uc{}, thr_uc[kBlockDim];
#endif
    alignas(16) uint8_t stacks[kBlockDim][kStackBytes];
};
static CoroState g_co;

#if defined(__x86_64__)
extern "C" void as_emul_ctx_switch(void** from_rsp, void* to_rsp);
__asm__(
    ".text\n.globl as_emul_ctx_switch\nas_emul_ctx_switch:\n"
    "  pushq %rbp\n  pushq %rbx\n  pushq %r12\n  pushq %r13\n  pushq %r14\n  pushq %r15\n"
    "  movq %rsp, (%rdi)\n  movq %rsi, %rsp\n"
    "  popq %r15\n  popq %r14\n  popq %r13\n  popq %r12\n  popq %rbx\n  popq %rbp\n  ret\n");
#endif

static void yield_to_main(YieldKind k) {
    int t = g_co.cur; g_co.ykind[t] = k;
#if defined(__x86_64__)
#ifdef AS_EMUL_ASAN
    void* fs = nullptr; __sanitizer_start_switch_fiber(&fs, nullptr, 0);
#endif
    as_emul_ctx_switch(&g_co.thr_rsp[t], g_co.main_rsp);
#ifdef AS_EMUL_ASAN
    __sanitizer_finish_switch_fiber(fs, nullptr, nullptr);
#endif
#else
    swapcontext(&g_co.thr_uc[t], &g_co.main_uc);
#endif
}

static void resume_thr(int t) {
    g_co.cur = t; threadIdx.x = t;
#if defined(__x86_64__)
#ifdef AS_EMUL_ASAN
    void* fs = nullptr; __sanitizer_start_switch_fiber(&fs, g_co.stacks[t], kStackBytes);
#endif
    as_emul_ctx_switch(&g_co.main_rsp, g_co.thr_rsp[t]);
#ifdef AS_EMUL_ASAN
    __sanitizer_finish_switch_fiber(fs, nullptr, nullptr);
#endif
#else
    swapcontext(&g_co.main_uc, &g_co.thr_uc[t]);
#endif
}

static void __syncthreads() { yield_to_main(Y_BARRIER); }
static uint32_t shfl_xor_raw(uint32_t bits, int lane_mask) {
    int t = g_co.cur; g_co.shfl_val[t] = bits; g_co.shfl_off[t] = lane_mask;
    yield_to_main(Y_SHFL); return g_co.shfl_val[t ^ lane_mask];
}
static float __shfl_xor_sync(uint32_t mask, float v, int lm) { (void)mask; uint32_t b = 0; std::memcpy(&b, &v, 4); uint32_t r = shfl_xor_raw(b, lm); float o = 0.0f; std::memcpy(&o, &r, 4); return o; }
static int32_t __shfl_xor_sync(uint32_t mask, int32_t v, int lm) { (void)mask; return (int32_t)shfl_xor_raw((uint32_t)v, lm); }

using std::isfinite; using ::expf; using ::fmaxf;
#define __global__
#define __device__
#define __forceinline__ inline
#define __shared__ static
#define AS_HOST_SAMPLE_EMUL_ONLY 1
#include "as_kernels.cuh"
#undef AS_HOST_SAMPLE_EMUL_ONLY
#undef __shared__
#undef __forceinline__
#undef __device__
#undef __global__

static void thr_entry() {
#if defined(__x86_64__) && defined(AS_EMUL_ASAN)
    __sanitizer_finish_switch_fiber(nullptr, nullptr, nullptr);
#endif
    if (g_co.run_spec) k_spec_verify_accept(g_co.arg_out, g_co.arg_sampled, g_co.arg_logits, g_co.arg_desc, g_co.arg_V);
    else k_sample_rows(g_co.arg_out, g_co.arg_logits, g_co.arg_desc, g_co.arg_V);
    int t = g_co.cur; g_co.done[t] = true; g_co.ykind[t] = Y_DONE;
#if defined(__x86_64__)
#ifdef AS_EMUL_ASAN
    __sanitizer_start_switch_fiber(nullptr, nullptr, 0);
#endif
    as_emul_ctx_switch(&g_co.thr_rsp[t], g_co.main_rsp);
#else
    setcontext(&g_co.main_uc);
#endif
}

static void run_co_block(int nthreads, bool reverse_warps) {
    g_co.active_threads = nthreads; blockDim = {nthreads, 1, 1}; g_co.diverged = false;
    for (int i = 0; i < nthreads; ++i) {
        g_co.done[i] = false; g_co.ykind[i] = Y_NONE; g_co.shfl_val[i] = 0; g_co.shfl_off[i] = 0;
#if defined(__x86_64__)
        uint64_t* sp = (uint64_t*)(((uintptr_t)(g_co.stacks[i] + kStackBytes)) & ~(uintptr_t)15);
        *(--sp) = 0; *(--sp) = (uint64_t)(uintptr_t)&thr_entry;
        for (int r = 0; r < 6; ++r) *(--sp) = 0;
        g_co.thr_rsp[i] = sp;
#else
        getcontext(&g_co.thr_uc[i]); g_co.thr_uc[i].uc_stack.ss_sp = g_co.stacks[i];
        g_co.thr_uc[i].uc_stack.ss_size = kStackBytes; g_co.thr_uc[i].uc_link = &g_co.main_uc;
        makecontext(&g_co.thr_uc[i], thr_entry, 0);
#endif
    }
    int rem = nthreads, nw = nthreads / 32;
    while (rem > 0) {
        for (int wi = 0; wi < nw; ++wi) {
            int w = (reverse_warps ? (nw - 1 - wi) : wi) * 32;
            bool wait = true;
            while (wait) {
                wait = false;
                for (int lane = 0; lane < 32; ++lane) {
                    int t = w + lane;
                    if (!g_co.done[t] && g_co.ykind[t] != Y_BARRIER) {
                        resume_thr(t);
                        if (g_co.ykind[t] == Y_SHFL) wait = true;
                        if (g_co.done[t]) --rem;
                    }
                }
            }
        }
        int nb = 0, nd = 0;
        for (int i = 0; i < nthreads; ++i) {
            if (g_co.done[i]) ++nd; else if (g_co.ykind[i] == Y_BARRIER) { ++nb; g_co.ykind[i] = Y_NONE; }
        }
        if (nb > 0 && nd > 0) { g_co.diverged = true; break; }
    }
}
} /* namespace as_sample_emul */

extern "C" {
uint32_t as_emul_bf16_to_ord(uint32_t raw) { return as_sample_emul::bf16_to_ord(as_sample_emul::__nv_bfloat16{(uint16_t)raw}); }
float as_emul_philox(uint64_t seed, int32_t abs_pos) { return as_sample_emul::philox_uniform(seed, abs_pos); }
int32_t as_emul_run_sample_row(const uint16_t* row, int32_t V, float temp, float top_p, int32_t top_k,
                               uint64_t seed, int32_t abs_pos, int* out_div) {
    AsStepDesc d{}; d.num_logits_rows = 1; d.sample_temp[0] = temp; d.sample_top_p[0] = top_p;
    d.sample_top_k[0] = top_k; d.sample_seed[0] = seed; d.sample_abs_pos[0] = abs_pos;
    int32_t samp = -999; as_sample_emul::blockIdx = {0, 0, 0}; as_sample_emul::g_co.run_spec = false;
    as_sample_emul::g_co.arg_out = &samp; as_sample_emul::g_co.arg_sampled = nullptr;
    as_sample_emul::g_co.arg_logits = reinterpret_cast<const as_sample_emul::__nv_bfloat16*>(row);
    as_sample_emul::g_co.arg_desc = &d; as_sample_emul::g_co.arg_V = V;
    as_sample_emul::run_co_block(as_sample_emul::kBlockDim, false);
    if (out_div) *out_div = as_sample_emul::g_co.diverged ? 1 : 0;
    return samp;
}
void as_emul_run_spec_verify(int32_t* sout, const int32_t* samp, const uint16_t* logits, int32_t V,
                             int spec_k, int nrows, const int32_t* dtoks, const float* dprobs,
                             const float* temps, const float* topps, const int32_t* topks,
                             const uint64_t* seeds, const int32_t* pos, int* out_div, int rev) {
    AsStepDesc d{}; d.spec_k = spec_k; d.num_logits_rows = nrows;
    for (int i = 0; i < spec_k; ++i) { d.spec_draft_tokens[i] = dtoks[i]; d.spec_draft_probs[i] = dprobs[i]; }
    for (int i = 0; i < nrows; ++i) {
        d.sample_temp[i] = temps[i]; d.sample_top_p[i] = topps[i]; d.sample_top_k[i] = topks[i];
        d.sample_seed[i] = seeds[i]; d.sample_abs_pos[i] = pos[i];
    }
    as_sample_emul::blockIdx = {0, 0, 0}; as_sample_emul::g_co.run_spec = true;
    as_sample_emul::g_co.arg_out = sout; as_sample_emul::g_co.arg_sampled = samp;
    as_sample_emul::g_co.arg_logits = reinterpret_cast<const as_sample_emul::__nv_bfloat16*>(logits);
    as_sample_emul::g_co.arg_desc = &d; as_sample_emul::g_co.arg_V = V;
    as_sample_emul::run_co_block(256, rev != 0);
    if (out_div) *out_div = as_sample_emul::g_co.diverged ? 1 : 0;
}
}
