/* Verbatim CPU coroutine emulator for ext/ml/serve/as_kernels.cuh::k_sample_rows.
 * Compiles warp_reduce_sum, philox_uniform, bf16_to_ord, and k_sample_rows verbatim
 * from ext/ml/serve/as_kernels.cuh and executes all 512 cooperative threads with real
 * __syncthreads() block barriers and __shfl_xor_sync() warp shuffles. */
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>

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

static inline float __bfloat162float(__nv_bfloat16 a) {
    uint32_t u = (uint32_t)a.raw << 16;
    float f = 0.0f;
    std::memcpy(&f, &u, sizeof(f));
    return f;
}
static inline __nv_bfloat16 f32_to_bf16(float f) {
    uint32_t u = 0;
    std::memcpy(&u, &f, sizeof(u));
    __nv_bfloat16 r;
    if ((u & 0x7FFFFFFFu) > 0x7F800000u) {
        r.raw = (uint16_t)((u >> 16) | 0x0040u);
        return r;
    }
    uint32_t lsb = (u >> 16) & 1u;
    r.raw = (uint16_t)((u + 0x7FFFu + lsb) >> 16);
    return r;
}

struct Dim3 { int x, y, z; };
static Dim3 threadIdx{0, 0, 0};
static Dim3 blockIdx{0, 0, 0};
static Dim3 blockDim{kBlockDim, 1, 1};

enum YieldKind { Y_NONE = 0, Y_BARRIER = 1, Y_SHFL = 2, Y_DONE = 3 };

struct CoroState {
    int cur = -1;
    int active_threads = kBlockDim;
    YieldKind ykind[kBlockDim];
    uint32_t shfl_val[kBlockDim];
    int shfl_off[kBlockDim];
    bool done[kBlockDim];
    bool diverged = false;

    int32_t* arg_out = nullptr;
    const int32_t* arg_sampled = nullptr;
    const __nv_bfloat16* arg_logits = nullptr;
    const AsStepDesc* arg_desc = nullptr;
    int32_t arg_V = 0;
    bool run_spec = false;

#if defined(__x86_64__)
    void* main_rsp = nullptr;
    void* thr_rsp[kBlockDim];
#else
    ucontext_t main_uc{};
    ucontext_t thr_uc[kBlockDim];
#endif
    alignas(16) uint8_t stacks[kBlockDim][kStackBytes];
};

static CoroState g_co;

#if defined(__x86_64__)
extern "C" void as_emul_ctx_switch(void** from_rsp, void* to_rsp);
__asm__(
    ".text\n"
    ".globl as_emul_ctx_switch\n"
    "as_emul_ctx_switch:\n"
    "  pushq %rbp\n"
    "  pushq %rbx\n"
    "  pushq %r12\n"
    "  pushq %r13\n"
    "  pushq %r14\n"
    "  pushq %r15\n"
    "  movq %rsp, (%rdi)\n"
    "  movq %rsi, %rsp\n"
    "  popq %r15\n"
    "  popq %r14\n"
    "  popq %r13\n"
    "  popq %r12\n"
    "  popq %rbx\n"
    "  popq %rbp\n"
    "  ret\n"
);
#endif

static void yield_to_main(YieldKind k) {
    int t = g_co.cur;
    g_co.ykind[t] = k;
#if defined(__x86_64__)
#ifdef AS_EMUL_ASAN
    void* fs = nullptr;
    __sanitizer_start_switch_fiber(&fs, nullptr, 0);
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
    g_co.cur = t;
    threadIdx.x = t;
#if defined(__x86_64__)
#ifdef AS_EMUL_ASAN
    void* fs = nullptr;
    __sanitizer_start_switch_fiber(&fs, g_co.stacks[t], kStackBytes);
#endif
    as_emul_ctx_switch(&g_co.main_rsp, g_co.thr_rsp[t]);
#ifdef AS_EMUL_ASAN
    __sanitizer_finish_switch_fiber(fs, nullptr, nullptr);
#endif
#else
    swapcontext(&g_co.main_uc, &g_co.thr_uc[t]);
#endif
}

static void __syncthreads() {
    yield_to_main(Y_BARRIER);
}

static uint32_t shfl_xor_raw(uint32_t bits, int lane_mask) {
    int t = g_co.cur;
    g_co.shfl_val[t] = bits;
    g_co.shfl_off[t] = lane_mask;
    yield_to_main(Y_SHFL);
    int peer = t ^ lane_mask;
    return g_co.shfl_val[peer];
}

static float __shfl_xor_sync(uint32_t mask, float v, int lane_mask) {
    (void)mask;
    uint32_t bits = 0;
    std::memcpy(&bits, &v, 4);
    uint32_t r = shfl_xor_raw(bits, lane_mask);
    float out = 0.0f;
    std::memcpy(&out, &r, 4);
    return out;
}

static int32_t __shfl_xor_sync(uint32_t mask, int32_t v, int lane_mask) {
    (void)mask;
    return (int32_t)shfl_xor_raw((uint32_t)v, lane_mask);
}

using std::isfinite;
using ::expf;
using ::fmaxf;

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
    if (g_co.run_spec) {
        k_spec_verify_accept(g_co.arg_out, g_co.arg_sampled, g_co.arg_logits, g_co.arg_desc, g_co.arg_V);
    } else {
        k_sample_rows(g_co.arg_out, g_co.arg_logits, g_co.arg_desc, g_co.arg_V);
    }
    int t = g_co.cur;
    g_co.done[t] = true;
    g_co.ykind[t] = Y_DONE;
#if defined(__x86_64__)
#ifdef AS_EMUL_ASAN
    __sanitizer_start_switch_fiber(nullptr, nullptr, 0);
#endif
    as_emul_ctx_switch(&g_co.thr_rsp[t], g_co.main_rsp);
#else
    setcontext(&g_co.main_uc);
#endif
}

static void run_co_block(int nthreads, bool reverse_warps = false) {
    g_co.active_threads = nthreads;
    blockDim = {nthreads, 1, 1};
    g_co.diverged = false;

    for (int i = 0; i < nthreads; ++i) {
        g_co.done[i] = false;
        g_co.ykind[i] = Y_NONE;
        g_co.shfl_val[i] = 0;
        g_co.shfl_off[i] = 0;
#if defined(__x86_64__)
        uintptr_t top = (uintptr_t)(g_co.stacks[i] + kStackBytes);
        top &= ~(uintptr_t)15;
        uint64_t* sp = (uint64_t*)top;
        *(--sp) = 0;
        *(--sp) = (uint64_t)(uintptr_t)&thr_entry;
        for (int r = 0; r < 6; ++r) *(--sp) = 0;
        g_co.thr_rsp[i] = sp;
#else
        getcontext(&g_co.thr_uc[i]);
        g_co.thr_uc[i].uc_stack.ss_sp = g_co.stacks[i];
        g_co.thr_uc[i].uc_stack.ss_size = kStackBytes;
        g_co.thr_uc[i].uc_link = &g_co.main_uc;
        makecontext(&g_co.thr_uc[i], thr_entry, 0);
#endif
    }

    int remaining = nthreads;
    int nwarps = nthreads / 32;
    while (remaining > 0) {
        /* Step warps through any warp-level shuffles until all active threads reach Y_BARRIER or Y_DONE */
        for (int wi = 0; wi < nwarps; ++wi) {
            int w = (reverse_warps ? (nwarps - 1 - wi) : wi) * 32;
            bool warp_waiting = true;
            while (warp_waiting) {
                warp_waiting = false;
                for (int lane = 0; lane < 32; ++lane) {
                    int t = w + lane;
                    if (!g_co.done[t] && g_co.ykind[t] != Y_BARRIER) {
                        resume_thr(t);
                        if (g_co.ykind[t] == Y_SHFL) warp_waiting = true;
                        if (g_co.done[t]) --remaining;
                    }
                }
            }
        }
        int n_bar = 0, n_done = 0;
        for (int i = 0; i < nthreads; ++i) {
            if (g_co.done[i]) ++n_done;
            else if (g_co.ykind[i] == Y_BARRIER) { ++n_bar; g_co.ykind[i] = Y_NONE; }
        }
        if (n_bar > 0 && n_done > 0) {
            g_co.diverged = true;
            break;
        }
    }
}

static int32_t run_k_sample_row(
    const std::vector<__nv_bfloat16>& row,
    float temp, float top_p, int32_t top_k, uint64_t seed, int32_t abs_pos,
    bool* out_diverged = nullptr)
{
    AsStepDesc desc{};
    desc.num_logits_rows = 1;
    desc.sample_temp[0] = temp;
    desc.sample_top_p[0] = top_p;
    desc.sample_top_k[0] = top_k;
    desc.sample_seed[0] = seed;
    desc.sample_abs_pos[0] = abs_pos;
    int32_t sampled = -999;

    blockIdx = {0, 0, 0};
    g_co.run_spec = false;
    g_co.arg_out = &sampled;
    g_co.arg_sampled = nullptr;
    g_co.arg_logits = row.data();
    g_co.arg_desc = &desc;
    g_co.arg_V = (int32_t)row.size();
    run_co_block(kBlockDim);
    if (out_diverged) *out_diverged = g_co.diverged;
    return sampled;
}

static void run_k_spec_verify(
    int32_t* spec_out,
    const int32_t* sampled_rows,
    const std::vector<__nv_bfloat16>& logits,
    const AsStepDesc& desc,
    int32_t V,
    bool* out_diverged = nullptr,
    bool reverse_warps = false)
{
    blockIdx = {0, 0, 0};
    g_co.run_spec = true;
    g_co.arg_out = spec_out;
    g_co.arg_sampled = sampled_rows;
    g_co.arg_logits = logits.data();
    g_co.arg_desc = &desc;
    g_co.arg_V = V;
    run_co_block(256, reverse_warps);
    if (out_diverged) *out_diverged = g_co.diverged;
}

} /* namespace as_sample_emul */

#define ECHECK(cond, msg) do { \
    if (!(cond)) { \
        fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg)); \
        return 1; \
    } \
} while (0)

extern "C" int as_test_verbatim_k_sample_rows(void) {
    using namespace as_sample_emul;

    /* 1. Exhaustive bf16_to_ord over all 65,536 BF16 bit patterns */
    {
        uint32_t ord_ninf = bf16_to_ord(__nv_bfloat16{0xFF80u});
        uint32_t ord_pinf = bf16_to_ord(__nv_bfloat16{0x7F80u});
        uint32_t ord_nzero = bf16_to_ord(__nv_bfloat16{0x8000u});
        uint32_t ord_pzero = bf16_to_ord(__nv_bfloat16{0x0000u});
        ECHECK(ord_ninf == 127u, "-inf must map to ord 127");
        ECHECK(ord_pinf == 0xFF80u, "+inf must map to ord 0xFF80");
        ECHECK(ord_nzero < ord_pzero, "-0 must order directly below +0");
        for (uint32_t raw = 0; raw < 65536u; ++raw) {
            __nv_bfloat16 b{(uint16_t)raw};
            uint32_t o = bf16_to_ord(b);
            bool is_nan = ((raw & 0x7FFFu) > 0x7F80u);
            if (is_nan) {
                ECHECK(o == 0u, "every BF16 NaN pattern must map to ord 0");
            } else {
                ECHECK(o >= 127u && o <= 0xFF80u, "every non-NaN BF16 must map into [127, 0xFF80]");
            }
        }
        /* Monotonicity on finite values */
        ECHECK(bf16_to_ord(f32_to_bf16(-100.0f)) < bf16_to_ord(f32_to_bf16(-1.0f)), "-100 < -1");
        ECHECK(bf16_to_ord(f32_to_bf16(-1.0f)) < bf16_to_ord(f32_to_bf16(0.0f)), "-1 < 0");
        ECHECK(bf16_to_ord(f32_to_bf16(0.0f)) < bf16_to_ord(f32_to_bf16(1.0f)), "0 < 1");
        ECHECK(bf16_to_ord(f32_to_bf16(1.0f)) < ord_pinf, "1 < +inf");
    }

    /* 2. Verify exact Philox open-interval (0, 1) min (2^-24) and max (1-2^-24) boundary seeds */
    const uint64_t kSeedU0 = 3043740ULL;
    const uint64_t kSeedUMax = 952512ULL;
    const int32_t kAbsPos = 7;
    ECHECK(philox_uniform(kSeedU0, kAbsPos) == (1.0f / 16777216.0f), "Philox u==min seed must produce exact 2^-24");
    ECHECK(philox_uniform(kSeedUMax, kAbsPos) == (1.0f - 1.0f / 16777216.0f), "Philox u==max seed must produce 1-2^-24");

    /* 3. NaN must NOT steal top_k=2 slots or poison softmax Z */
    {
        __nv_bfloat16 pnan{0x7FC0u}, nnan{0xFFC0u};
        std::vector<__nv_bfloat16> row(1024, f32_to_bf16(-10.0f));
        for (int i = 0; i < 64; ++i) row[i] = (i & 1) ? pnan : nnan;
        row[500] = f32_to_bf16(5.0f);
        row[600] = f32_to_bf16(4.9f);
        bool div = false;
        int32_t tok_lo = run_k_sample_row(row, 1.0f, 1.0f, 2, kSeedU0, kAbsPos, &div);
        ECHECK(!div && tok_lo == 500, "verbatim k_sample_rows: NaN sea + top_k=2 + u=0 must pick 500");
        int32_t tok_hi = run_k_sample_row(row, 1.0f, 1.0f, 2, kSeedUMax, kAbsPos, &div);
        ECHECK(!div && tok_hi == 600, "verbatim k_sample_rows: NaN sea + top_k=2 + u=max must pick 600");
    }

    /* 4. u==0.0 empty leading chunks (top-k excluded, NaN, -inf) must NOT select chunk 0 */
    {
        __nv_bfloat16 ninf{0xFF80u}, pnan{0x7FC0u};
        std::vector<__nv_bfloat16> row(1024, ninf);
        for (int i = 0; i < 400; ++i) row[i] = (i % 3 == 0) ? pnan : f32_to_bf16(-20.0f);
        row[700] = f32_to_bf16(4.5f);
        row[800] = f32_to_bf16(5.0f);
        bool div = false;
        int32_t tok = run_k_sample_row(row, 1.0f, 1.0f, 2, kSeedU0, kAbsPos, &div);
        ECHECK(!div && tok == 700, "verbatim k_sample_rows: u==0 must skip empty leading chunks and pick 700");
    }

    /* 5. Zero-probability token inside chosen chunk with u==0.0 must be skipped.
     * V=1024, blockDim=512 => chunk=2. Chunk 0 holds indices [0, 1].
     * Index 0 has logit -1000.0 => expf((-1000 - 5)/1) == 0.0f (underflow to exact 0.0f!).
     * Index 1 has logit 5.0 => expf(0) == 1.0f > 0.0f.
     * With top_k=0 (keep all) and u==0.0, chunk 0 has sm_chunk[0] == 1.0 > 0, so chosen_t == 0.
     * Inside chunk 0: i=0 has p==0.0, cum==0.0 >= u(0.0). Without `p > 0.0f`, i=0 is wrongly picked! */
    {
        std::vector<__nv_bfloat16> row(1024, f32_to_bf16(-1000.0f));
        row[0] = f32_to_bf16(-1000.0f);
        row[1] = f32_to_bf16(5.0f);
        row[500] = f32_to_bf16(4.0f);
        bool div = false;
        int32_t tok = run_k_sample_row(row, 1.0f, 1.0f, 0, kSeedU0, kAbsPos, &div);
        ECHECK(!div && tok == 1, "verbatim k_sample_rows: u==0 must skip p==0.0 token 0 and pick token 1");
    }

    /* 6. Non-finite max_l (+inf, -inf, all-NaN) must fall back to best_idx */
    {
        __nv_bfloat16 pinf{0x7F80u}, ninf{0xFF80u}, pnan{0x7FC0u};
        bool div = false;
        std::vector<__nv_bfloat16> r_pinf(1024, f32_to_bf16(1.0f));
        r_pinf[333] = pinf;
        int32_t t1 = run_k_sample_row(r_pinf, 1.0f, 0.9f, 4, kSeedU0, kAbsPos, &div);
        ECHECK(!div && t1 == 333, "verbatim k_sample_rows: +inf max_l must return best_idx 333");

        std::vector<__nv_bfloat16> r_ninf(1024, ninf);
        int32_t t2 = run_k_sample_row(r_ninf, 1.0f, 0.9f, 4, kSeedU0, kAbsPos, &div);
        ECHECK(!div && t2 == 0, "verbatim k_sample_rows: all -inf must return best_idx 0");

        std::vector<__nv_bfloat16> r_nan(1024, pnan);
        int32_t t3 = run_k_sample_row(r_nan, 1.0f, 0.9f, 4, kSeedU0, kAbsPos, &div);
        ECHECK(!div && t3 == 0, "verbatim k_sample_rows: all NaN must return best_idx 0");
    }

    /* 7. top_p bisection with NaN and finite mixed logits selects only finite mass */
    {
        __nv_bfloat16 pnan{0x7FC0u};
        std::vector<__nv_bfloat16> row(1024, pnan);
        row[100] = f32_to_bf16(4.0f);
        row[200] = f32_to_bf16(4.0f);
        row[300] = f32_to_bf16(-10.0f);
        bool div = false;
        int32_t t_lo = run_k_sample_row(row, 1.0f, 0.9f, 0, kSeedU0, kAbsPos, &div);
        int32_t t_hi = run_k_sample_row(row, 1.0f, 0.9f, 0, kSeedUMax, kAbsPos, &div);
        ECHECK(!div && t_lo == 100 && t_hi == 200, "verbatim k_sample_rows: top_p with NaN sea selects {100, 200}");
    }

    /* 8. Tie-budget across multiple chunks at topk_ord boundary */
    {
        std::vector<__nv_bfloat16> row(1024, f32_to_bf16(-5.0f));
        row[10] = f32_to_bf16(2.0f);
        row[300] = f32_to_bf16(2.0f);
        row[700] = f32_to_bf16(2.0f);
        row[900] = f32_to_bf16(3.0f);
        bool div = false;
        /* top_k=3 keeps {900, 10, 300} (tie budget = 2 => 700 excluded!) */
        int32_t t_lo = run_k_sample_row(row, 1.0f, 1.0f, 3, kSeedU0, kAbsPos, &div);
        int32_t t_hi = run_k_sample_row(row, 1.0f, 1.0f, 3, kSeedUMax, kAbsPos, &div);
        ECHECK(!div && t_lo == 10 && t_hi == 900, "verbatim k_sample_rows: exact top_k tie budget across chunks");
    }

    /* 8b. Exact boundary pins for top_k + top_p bisection (sum_exp, mass, v>=mid),
     * intra-chunk tie budget, and tight 0.5 + 2^-24 midpoint selection (open-interval philox_uniform). */
    {
        const uint64_t kSeedHalf = 15053063ULL;
        ECHECK(philox_uniform(kSeedHalf, 0) == (0.5f + 1.0f / 16777216.0f), "Philox 0.5+2^-24 midpoint seed");
        bool div = false;

        /* Tight boundary across chunks: two chunks of mass 1.0, kept_z=2.0:
         * u=2^-23 selects chunk 0 (tok 0); u=1.0+2^-23 crosses chunk 0 and selects chunk 1 (tok 10). */
        {
            std::vector<__nv_bfloat16> row(512, __nv_bfloat16{0xFF80u});
            row[0] = f32_to_bf16(0.0f);
            row[10] = f32_to_bf16(0.0f);
            int32_t tok_lo = run_k_sample_row(row, 1.0f, 1.0f, 0, kSeedU0, kAbsPos, &div);
            ECHECK(!div && tok_lo == 0, "u<sm_chunk[0] must select chunk 0");
            int32_t tok_hi = run_k_sample_row(row, 1.0f, 1.0f, 0, kSeedHalf, 0, &div);
            ECHECK(!div && tok_hi == 10, "u=1.0+2^-23 must cross chunk 0 and select chunk 1");
        }
        /* Tight boundary inside same chunk (chunk=2: indices 0,1 both mass 1.0, kept_z=2.0):
         * u=2^-23 selects tok 0; u=1.0+2^-23 crosses tok 0 and selects tok 1. */
        {
            std::vector<__nv_bfloat16> row(1024, __nv_bfloat16{0xFF80u});
            row[0] = f32_to_bf16(0.0f);
            row[1] = f32_to_bf16(0.0f);
            int32_t tok_lo = run_k_sample_row(row, 1.0f, 1.0f, 0, kSeedU0, kAbsPos, &div);
            ECHECK(!div && tok_lo == 0, "u<cum inside chunk must select tok 0");
            int32_t tok_hi = run_k_sample_row(row, 1.0f, 1.0f, 0, kSeedHalf, 0, &div);
            ECHECK(!div && tok_hi == 1, "u=1.0+2^-23 inside chunk must cross tok 0 and select tok 1");
        }
        /* Intra-chunk tie budget in final loop: V=1536 (chunk=3), chunk 0 holds [0,1,2].
         * row[0]=2.0, row[1]=2.0, row[2]=4.0; top_k=2 => topk_ord=ord(2.0), tie_budget=1 => keep {0, 2}, EXCLUDE 1!
         * With u near max of kept_z = exp(-2) + 1.0, must select tok 2 (if tok 1 wrongly kept, cum crosses u at tok 1 or shifts). */
        {
            std::vector<__nv_bfloat16> row(1536, f32_to_bf16(-20.0f));
            row[0] = f32_to_bf16(2.0f);
            row[1] = f32_to_bf16(2.0f);
            row[2] = f32_to_bf16(2.5f);
            /* kept_z = exp(-0.5) + 1.0 = 1.6065; u = 0.5 * 1.6065 = 0.803 > exp(-0.5) = 0.6065.
             * With tok 1 excluded: tok 0 gives cum=0.6065 < 0.803, tok 2 gives cum=1.6065 >= 0.803 => tok 2!
             * If tok 1 is wrongly included: tok 0 + tok 1 gives cum=1.213 >= 0.803 => wrongly picks tok 1! */
            int32_t tok = run_k_sample_row(row, 1.0f, 1.0f, 2, kSeedHalf, 0, &div);
            ECHECK(!div && tok == 2, "intra-chunk tie budget excludes tok 1 and picks tok 2");
        }
        /* top_k=2 + top_p=0.55 with large excluded tail: pins sum_exp & bisection top_k<=1 vs <=2 and in_k guards */
        {
            std::vector<__nv_bfloat16> row(1024, f32_to_bf16(2.0f));
            row[100] = f32_to_bf16(4.0f);
            row[200] = f32_to_bf16(3.5f);
            /* In top_k=2: {100 (exp(0)=1), 200 (exp(-0.5)=0.6065)}, total_z=1.6065, target=0.55*1.6065=0.8836 <= 1.0.
             * Bisection pushes thresh > 3.5 so ONLY tok 100 survives!
             * If excluded tail (1022 tokens at 2.0, mass ~138) leaks into sum_exp or bisection mass, thresh drops to ~2.0 and tok 200 survives (picked at u=max)! */
            int32_t tok = run_k_sample_row(row, 1.0f, 0.55f, 2, kSeedUMax, kAbsPos, &div);
            ECHECK(!div && tok == 100, "top_k=2 + top_p=0.55 isolates tok 100 despite large excluded tail");
        }
        /* top_k=3 with ties at topk_ord + top_p=0.62: pins bisection tie-budget & o==topk_ord */
        {
            std::vector<__nv_bfloat16> row(1024, f32_to_bf16(-10.0f));
            row[10] = f32_to_bf16(5.0f);
            for (int i = 20; i < 60; ++i) row[i] = f32_to_bf16(4.5f);
            /* top_k=3 keeps {10 (1.0), 20 (0.6065), 21 (0.6065)}; total_z=2.213, target=0.62*2.213=1.372 > 1.0.
             * With tie_budget=2 in bisection, mass at mid=4.5 is 2.213 >= 1.372, at mid>4.5 is 1.0 < 1.372 => thresh<=4.5 => {10,20,21}.
             * If bisection breaks tie_budget (e.g. drops o==topk_ord or excludes ties), mass at mid=4.5 is 1.0 < 1.372 or with extra ties shifts thresh! */
            int32_t tok_hi = run_k_sample_row(row, 1.0f, 0.62f, 3, kSeedUMax, kAbsPos, &div);
            ECHECK(!div && tok_hi == 21, "top_k=3 ties + top_p=0.62 keeps tok 21");
            /* top_k=3 keeps {10 (5.0), 20 (4.0), 21 (3.0)}; top_p=0.92 includes tie tok 21 while top_p=0.90 excludes it. */
            std::vector<__nv_bfloat16> row2(1024, f32_to_bf16(-10.0f));
            row2[10] = f32_to_bf16(5.0f);
            row2[20] = f32_to_bf16(4.0f);
            for (int i = 21; i < 60; ++i) row2[i] = f32_to_bf16(3.0f);
            int32_t t_inc = run_k_sample_row(row2, 1.0f, 0.92f, 3, kSeedUMax, kAbsPos, &div);
            ECHECK(!div && t_inc == 21, "top_k=3 + top_p=0.92 includes tie tok 21");
            int32_t t_exc = run_k_sample_row(row2, 1.0f, 0.90f, 3, kSeedUMax, kAbsPos, &div);
            ECHECK(!div && t_exc == 20, "top_k=3 + top_p=0.90 excludes tie tok 21");
            /* Four-way tie at 3.5 with top_k=3 and top_p=0.90 pins bisection tie-budget retention of tok 21. */
            std::vector<__nv_bfloat16> row3(1024, f32_to_bf16(-10.0f));
            row3[10] = f32_to_bf16(5.0f);
            row3[20] = f32_to_bf16(3.5f);
            row3[21] = f32_to_bf16(3.5f);
            row3[22] = f32_to_bf16(3.5f);
            row3[23] = f32_to_bf16(3.5f);
            row3[30] = f32_to_bf16(2.5f);
            int32_t t_r3 = run_k_sample_row(row3, 1.0f, 0.90f, 3, kSeedUMax, kAbsPos, &div);
            ECHECK(!div && t_r3 == 21, "top_k=3 + top_p=0.90 row3");
        }
        /* Exact v >= mid vs v > mid in top_p bisection at iter-0 mid=0.0f (14-iter step 20/16384 = 0.00122f):
         * under v >= mid, lo reaches 0.0f and excludes row[900] (-0.00061035f), picking 519;
         * under v > mid, lo stops at -0.00122f and includes row[900], picking 900. */
        {
            std::vector<__nv_bfloat16> row(1024, f32_to_bf16(-50.0f));
            row[10] = f32_to_bf16(10.0f);
            for (int i = 20; i < 520; ++i) row[i] = f32_to_bf16(0.0f);
            row[900] = f32_to_bf16(-0.00061035f); /* strictly between -0.00122 and 0.0 */
            int32_t tok = run_k_sample_row(row, 1.0f, 0.99f, 0, kSeedUMax, kAbsPos, &div);
            ECHECK(!div && tok == 519, "exact v >= mid at mid=0.0f excludes -0.00061f token 900");
        }
    }

    /* 9. Seeded differential against an independent CPU reference sampler across
     * diverse vocab sizes, NaN/-NaN/+-inf/subnormals/ties/underflow, top_k, top_p, temp, and Philox boundary seeds. */
    {
        auto ref_sample = [](const std::vector<__nv_bfloat16>& row, float temp, float top_p,
                             int32_t top_k, uint64_t seed, int32_t abs_pos) -> int32_t {
            int32_t V = (int32_t)row.size();
            float best_val = -INFINITY;
            int32_t best_idx = 0;
            for (int32_t i = 0; i < V; ++i) {
                float v = __bfloat162float(row[i]);
                if (v > best_val || (v == best_val && i < best_idx)) {
                    best_val = v;
                    best_idx = i;
                }
            }
            if (temp <= 1e-5f || top_k == 1 || !std::isfinite(best_val)) return best_idx;

            float max_l = best_val;
            float inv_t = 1.0f / temp;
            bool use_top_p = (top_p > 0.0f && top_p < 0.9999f);

            auto ref_ord = [](__nv_bfloat16 x) -> uint32_t {
                uint16_t u = x.raw;
                if ((u & 0x7FFFu) > 0x7F80u) return 0u;
                return (u & 0x8000u) ? (uint32_t)(~u & 0xFFFFu) : ((uint32_t)u | 0x8000u);
            };

            std::vector<uint8_t> in_k(V, 0);
            if (top_k <= 1 || top_k >= V) {
                for (int32_t i = 0; i < V; ++i) {
                    if (ref_ord(row[i]) > 0u) in_k[i] = 1;
                }
            } else {
                std::vector<uint32_t> ords(V);
                for (int32_t i = 0; i < V; ++i) ords[i] = ref_ord(row[i]);
                std::vector<uint32_t> sorted = ords;
                /* Exact k-th largest order key */
                std::nth_element(sorted.begin(), sorted.begin() + (top_k - 1), sorted.end(),
                                 [](uint32_t a, uint32_t b) { return a > b; });
                uint32_t kth = sorted[top_k - 1];
                int32_t strictly = 0;
                for (int32_t i = 0; i < V; ++i) if (ords[i] > kth) ++strictly;
                int32_t budget = top_k - strictly;
                if (budget < 0) budget = 0;
                int32_t seen = 0;
                for (int32_t i = 0; i < V; ++i) {
                    if (ords[i] == 0u) continue;
                    if (ords[i] > kth) {
                        in_k[i] = 1;
                    } else if (ords[i] == kth && seen++ < budget) {
                        in_k[i] = 1;
                    }
                }
            }

            /* Match warp/block reduction tree order for bit-exact float summation */
            int chunk = (V + kBlockDim - 1) / kBlockDim;
            auto reduce_tree = [&](const std::vector<float>& per_t) -> float {
                float wsum[16];
                for (int w = 0; w < 16; ++w) {
                    float lane_v[32];
                    for (int l = 0; l < 32; ++l) lane_v[l] = per_t[w * 32 + l];
                    for (int off = 16; off > 0; off >>= 1) {
                        float tmp[32];
                        for (int l = 0; l < 32; ++l) tmp[l] = lane_v[l] + lane_v[l ^ off];
                        for (int l = 0; l < 32; ++l) lane_v[l] = tmp[l];
                    }
                    wsum[w] = lane_v[0];
                }
                float lane_v[32];
                for (int l = 0; l < 32; ++l) lane_v[l] = (l < 16) ? wsum[l] : 0.0f;
                for (int off = 16; off > 0; off >>= 1) {
                    float tmp[32];
                    for (int l = 0; l < 32; ++l) tmp[l] = lane_v[l] + lane_v[l ^ off];
                    for (int l = 0; l < 32; ++l) lane_v[l] = tmp[l];
                }
                return lane_v[0];
            };

            std::vector<float> per_t(kBlockDim, 0.0f);
            for (int t = 0; t < kBlockDim; ++t) {
                int s0 = t * chunk;
                int s1 = s0 + chunk;
                if (s1 > V) s1 = V;
                float s = 0.0f;
                for (int i = s0; i < s1; ++i) {
                    if (in_k[i]) {
                        float v = __bfloat162float(row[i]);
                        if (std::isfinite(v)) s += expf((v - max_l) * inv_t);
                    }
                }
                per_t[t] = s;
            }
            float total_z = reduce_tree(per_t);

            float thresh = -INFINITY;
            if (use_top_p) {
                float lo = max_l - 20.0f * temp, hi = max_l;
                float target = top_p * total_z;
                for (int it = 0; it < 14; ++it) {
                    float mid = 0.5f * (lo + hi);
                    for (int t = 0; t < kBlockDim; ++t) {
                        int s0 = t * chunk;
                        int s1 = s0 + chunk;
                        if (s1 > V) s1 = V;
                        float s = 0.0f;
                        for (int i = s0; i < s1; ++i) {
                            if (in_k[i]) {
                                float v = __bfloat162float(row[i]);
                                if (std::isfinite(v) && v >= mid) s += expf((v - max_l) * inv_t);
                            }
                        }
                        per_t[t] = s;
                    }
                    float m = reduce_tree(per_t);
                    if (m >= target) lo = mid; else hi = mid;
                }
                thresh = lo;
            }

            std::vector<float> sm_chunk(kBlockDim, 0.0f);
            for (int t = 0; t < kBlockDim; ++t) {
                int s0 = t * chunk;
                int s1 = s0 + chunk;
                if (s1 > V) s1 = V;
                float s = 0.0f;
                for (int i = s0; i < s1; ++i) {
                    if (in_k[i]) {
                        float v = __bfloat162float(row[i]);
                        if (std::isfinite(v) && (!use_top_p || v >= thresh)) s += expf((v - max_l) * inv_t);
                    }
                }
                sm_chunk[t] = s;
            }
            float kept_z = 0.0f;
            for (int b = 0; b < kBlockDim; ++b) kept_z += sm_chunk[b];
            if (kept_z <= 0.0f || !std::isfinite(kept_z)) return best_idx;

            float u = philox_uniform(seed, abs_pos) * kept_z;
            float cum = 0.0f;
            int chosen_t = kBlockDim - 1;
            for (int b = 0; b < kBlockDim; ++b) {
                if (sm_chunk[b] > 0.0f && cum + sm_chunk[b] >= u) { chosen_t = b; break; }
                cum += sm_chunk[b];
            }
            int cs0 = chosen_t * chunk;
            int cs1 = cs0 + chunk;
            if (cs1 > V) cs1 = V;
            for (int i = cs0; i < cs1; ++i) {
                if (in_k[i]) {
                    float v = __bfloat162float(row[i]);
                    if (std::isfinite(v) && (!use_top_p || v >= thresh)) {
                        float p = expf((v - max_l) * inv_t);
                        cum += p;
                        if (p > 0.0f && cum >= u) return i;
                    }
                }
            }
            return best_idx;
        };

        uint64_t rng = 0x9E3779B97F4A7C15ULL;
        auto next_u64 = [&]() -> uint64_t {
            rng ^= rng >> 12;
            rng ^= rng << 25;
            rng ^= rng >> 27;
            return rng * 0x2545F4914F6CDD1DULL;
        };

        const int32_t vs[] = {512, 777, 1024, 1537};
        const float temps[] = {0.0f, 1e-6f, 1e-5f, 1.05e-5f, 0.05f, 0.3f, 1.0f, 2.5f, 10.0f, 200.0f};
        const float top_ps[] = {1e-5f, 0.05f, 0.25f, 0.5f, 0.75f, 0.9f, 0.99f, 1.0f};
        const __nv_bfloat16 kSpecials[] = {
            __nv_bfloat16{0x7FC0u}, __nv_bfloat16{0xFFC0u}, __nv_bfloat16{0x7F81u},
            __nv_bfloat16{0xFF81u}, __nv_bfloat16{0xFF80u}, __nv_bfloat16{0x7F80u},
            __nv_bfloat16{0x0000u}, __nv_bfloat16{0x8000u}, __nv_bfloat16{0x0001u},
            __nv_bfloat16{0x8001u}, f32_to_bf16(-3e38f), f32_to_bf16(3e38f)
        };

        for (int tc = 0; tc < 480; ++tc) {
            int32_t V = vs[tc % 4];
            std::vector<__nv_bfloat16> row(V);
            int pattern = tc % 8;
            for (int32_t i = 0; i < V; ++i) {
                uint64_t r = next_u64();
                if (pattern == 0) {
                    /* Dense finite + frequent NaN / -inf */
                    if ((r & 7u) == 0u) row[i] = kSpecials[r % 5u];
                    else row[i] = f32_to_bf16(-8.0f + (float)((r >> 8) % 160u) * 0.1f);
                } else if (pattern == 1) {
                    /* Heavy ties across chunks + NaN sea */
                    if ((r & 3u) == 0u) row[i] = kSpecials[r % 4u];
                    else row[i] = f32_to_bf16((float)(int)((r >> 8) % 5u) - 1.0f);
                } else if (pattern == 2) {
                    /* Sparse peaks in -1000 underflow sea (exercises p==0 skip and empty chunks) */
                    if ((r % 37u) == 0u) row[i] = f32_to_bf16(1.0f + (float)((r >> 8) % 40u) * 0.1f);
                    else if ((r % 19u) == 0u) row[i] = kSpecials[r % 5u];
                    else row[i] = f32_to_bf16(-1000.0f);
                } else if (pattern == 3) {
                    /* Mixed specials: subnormals, +-0, +-inf, +-3e38, NaNs */
                    if ((r % 29u) == 0u) row[i] = kSpecials[r % 12u];
                    else row[i] = f32_to_bf16(-20.0f + (float)((r >> 8) % 400u) * 0.1f);
                } else if (pattern == 4) {
                    /* Narrow cluster around max_l (exercises top_p bisection mid) */
                    if ((r % 11u) == 0u) row[i] = kSpecials[r % 5u];
                    else row[i] = f32_to_bf16(10.0f - (float)((r >> 8) % 30u) * 0.05f);
                } else if (pattern == 5) {
                    /* Exact multi-way ties at top with mixed NaNs and -inf in same chunk */
                    int m = i % 6;
                    if (m == 0) row[i] = __nv_bfloat16{0x7FC0u};
                    else if (m == 1) row[i] = __nv_bfloat16{0xFF80u};
                    else if (m == 2) row[i] = f32_to_bf16(3.5f);
                    else if (m == 3) row[i] = f32_to_bf16(3.5f);
                    else if (m == 4) row[i] = f32_to_bf16(2.0f);
                    else row[i] = f32_to_bf16(-50.0f);
                } else if (pattern == 6) {
                    /* Leading half NaN/-inf, trailing half finite (exercises empty chunks + top_k/top_p) */
                    if (i < V / 2) row[i] = (i & 1) ? __nv_bfloat16{0xFFC0u} : __nv_bfloat16{0xFF80u};
                    else row[i] = f32_to_bf16(-4.0f + (float)((r >> 8) % 100u) * 0.08f);
                } else {
                    /* Extreme wide dynamic range with occasional +inf */
                    if ((r % 1021u) == 0u) row[i] = __nv_bfloat16{0x7F80u};
                    else if ((r & 15u) == 0u) row[i] = __nv_bfloat16{0xFF80u};
                    else row[i] = f32_to_bf16(-60.0f + (float)((r >> 8) % 120u));
                }
            }

            float temp = temps[tc % 10];
            float top_p = top_ps[(tc / 10) % 8];
            int32_t tk_opts[] = {-1, 0, 1, 2, 3, 5, 16, V - 1, V, V + 1};
            int32_t top_k = tk_opts[(tc / 3) % 10];
            uint64_t seed = (tc % 7 == 0) ? kSeedU0 : ((tc % 7 == 1) ? kSeedUMax : next_u64());
            int32_t abs_pos = (tc % 7 <= 1) ? kAbsPos : (int32_t)(next_u64() & 0x7FFFu);

            bool div = false;
            int32_t got = run_k_sample_row(row, temp, top_p, top_k, seed, abs_pos, &div);
            int32_t exp = ref_sample(row, temp, top_p, top_k, seed, abs_pos);
            if (div || got != exp) {
                fprintf(stderr, "[FAIL] k_sample_rows differential mismatch tc=%d V=%d temp=%g top_p=%g top_k=%d got=%d exp=%d div=%d\n",
                        tc, V, temp, top_p, top_k, got, exp, (int)div);
                return 1;
            }
        }
    }

    return 0;
}

extern "C" int as_test_verbatim_k_spec_verify(void) {
    using namespace as_sample_emul;
    const int32_t V = 16;

    auto sample_all = [&](const std::vector<__nv_bfloat16>& logits, const AsStepDesc& d, int32_t* samp) -> bool {
        for (int r = 0; r < d.num_logits_rows; ++r) {
            std::vector<__nv_bfloat16> row(logits.begin() + (size_t)r * V, logits.begin() + (size_t)(r + 1) * V);
            bool div = false;
            samp[r] = run_k_sample_row(row, d.sample_temp[r], d.sample_top_p[r], d.sample_top_k[r],
                                       d.sample_seed[r], d.sample_abs_pos[r], &div);
            if (div) return false;
        }
        return true;
    };

    /* 1. Temperature threshold parity with k_sample_rows (1e-5f):
     *    - temp = 5e-6f with tied max logits (0 & 1): BOTH kernels must take greedy argmax (tok 0) 50/50.
     *    - temp = 2e-5f with tied max logits (0 & 1): enters stochastic path and rejects draft 0 on some seeds. */
    {
        std::vector<__nv_bfloat16> logits(2 * V, f32_to_bf16(-10.0f));
        logits[0] = f32_to_bf16(5.0f); logits[1] = f32_to_bf16(5.0f);
        logits[V + 0] = f32_to_bf16(5.0f); logits[V + 1] = f32_to_bf16(5.0f);
        AsStepDesc d{};
        d.spec_k = 1; d.num_logits_rows = 2;
        d.spec_draft_tokens[0] = 0; d.spec_draft_probs[0] = 1.0f;
        d.sample_top_p[0] = 1.0f; d.sample_top_p[1] = 1.0f;

        d.sample_temp[0] = 5e-6f; d.sample_temp[1] = 5e-6f;
        for (int s = 0; s < 50; ++s) {
            d.sample_seed[0] = (uint64_t)(s + 1); d.sample_seed[1] = (uint64_t)(s + 1);
            int32_t samp[2] = {-1, -1}, sout[3] = {-1, -1, -1};
            ECHECK(sample_all(logits, d, samp), "temp=5e-6f sample diverged");
            ECHECK(samp[0] == 0 && samp[1] == 0, "k_sample_rows at 5e-6f must be greedy 0");
            bool div = false;
            run_k_spec_verify(sout, samp, logits, d, V, &div);
            ECHECK(!div && sout[0] == 2 && sout[1] == 0 && sout[2] == 0,
                   "k_spec_verify_accept at 5e-6f must match k_sample_rows greedy threshold (<= 1e-5f)");
        }

        /* Exact greedy boundary temp == 1e-5f: MUST take greedy branch (50/50 accept, matching k_sample_rows) */
        d.sample_temp[0] = 1e-5f; d.sample_temp[1] = 1e-5f;
        for (int s = 0; s < 50; ++s) {
            d.sample_seed[0] = (uint64_t)(s + 1); d.sample_seed[1] = (uint64_t)(s + 1);
            int32_t samp[2] = {-1, -1}, sout[3] = {-1, -1, -1};
            ECHECK(sample_all(logits, d, samp), "temp=1e-5f sample diverged");
            ECHECK(samp[0] == 0 && samp[1] == 0, "k_sample_rows at exact 1e-5f must be greedy 0");
            for (int rev = 0; rev < 2; ++rev) {
                bool div = false;
                run_k_spec_verify(sout, samp, logits, d, V, &div, rev != 0);
                ECHECK(!div && sout[0] == 2 && sout[1] == 0 && sout[2] == 0,
                       "k_spec_verify_accept at exact 1e-5f must take greedy branch (<= 1e-5f)");
            }
        }

        d.sample_temp[0] = 2e-5f; d.sample_temp[1] = 2e-5f;
        int rej = 0, acc = 0;
        for (int s = 0; s < 50; ++s) {
            d.sample_seed[0] = (uint64_t)(s + 1); d.sample_seed[1] = (uint64_t)(s + 1);
            /* Fix sampled_rows[0] == d_tok == 0 so any regression routing temp=2e-5f to the greedy branch
             * would accept 50/50 instead of running Leviathan/Chen stochastic rejection (~50% reject)! */
            int32_t samp[2] = {0, 0}, sout[3] = {-1, -1, -1};
            bool div = false;
            run_k_spec_verify(sout, samp, logits, d, V, &div);
            ECHECK(!div, "k_spec_verify_accept at 2e-5f diverged");
            if (sout[0] == 1 && sout[1] == 1) rej++;
            else if (sout[0] == 2 && sout[1] == 0) acc++;
            else ECHECK(false, "k_spec_verify_accept at 2e-5f emitted invalid token");
        }
        ECHECK(rej > 5 && acc > 5, "k_spec_verify_accept at 2e-5f must run stochastic rejection sampling");
    }

    /* 2. Single NaN in unrelated logit MUST NOT poison sum_exp/rem_sum or reject near-certain draft 0 */
    {
        std::vector<__nv_bfloat16> logits(2 * V, f32_to_bf16(0.0f));
        logits[0] = f32_to_bf16(10.0f);
        logits[15] = __nv_bfloat16{0x7FC0u};
        logits[V + 2] = f32_to_bf16(10.0f);
        AsStepDesc d{};
        d.spec_k = 1; d.num_logits_rows = 2;
        d.spec_draft_tokens[0] = 0; d.spec_draft_probs[0] = 1.0f;
        d.sample_temp[0] = 1.0f; d.sample_temp[1] = 1.0f;
        d.sample_top_p[0] = 1.0f; d.sample_top_p[1] = 1.0f;
        d.sample_seed[0] = 42; d.sample_seed[1] = 42;
        int32_t samp[2] = {-1, -1}, sout[3] = {-1, -1, -1};
        ECHECK(sample_all(logits, d, samp), "NaN unrelated sample diverged");
        bool div = false;
        run_k_spec_verify(sout, samp, logits, d, V, &div);
        ECHECK(!div && sout[0] == 2 && sout[1] == 0,
               "single NaN logit must not poison k_spec_verify_accept and reject p~0.9993 draft");
    }

    /* 3. NaN at draft token AND NaN inside residual chunk: must reject draft and sample ONLY finite valid tokens */
    {
        const int32_t V2 = 512; /* chunk = 2 -> indices {2, 3} share chunk 1! */
        std::vector<__nv_bfloat16> logits(2 * V2, __nv_bfloat16{0xFF80u});
        logits[0] = __nv_bfloat16{0x7FC0u}; /* draft 0 is NaN -> p_d == 0! */
        logits[2] = __nv_bfloat16{0x7FC0u}; /* NaN in same chunk as valid token 3! */
        logits[3] = f32_to_bf16(4.0f);      /* unique valid token! */
        logits[V2 + 5] = f32_to_bf16(4.0f);
        AsStepDesc d{};
        d.spec_k = 1; d.num_logits_rows = 2;
        d.spec_draft_tokens[0] = 0; d.spec_draft_probs[0] = 1.0f;
        d.sample_temp[0] = 1.0f; d.sample_temp[1] = 1.0f;
        d.sample_top_p[0] = 1.0f; d.sample_top_p[1] = 1.0f;
        d.sample_seed[0] = 7; d.sample_seed[1] = 7;
        int32_t samp[2] = {3, 5}, sout[3] = {-1, -1, -1};
        bool div = false;
        run_k_spec_verify(sout, samp, logits, d, V2, &div);
        ECHECK(!div && sout[0] == 1 && sout[1] == 3,
               "NaN at draft + NaN in residual chunk must cleanly emit unique finite token 3");
    }

    /* 4. Non-finite max_l (+Inf at draft, +Inf at non-draft, all -Inf): exact parity with k_sample_rows */
    {
        /* 4a. +Inf at draft 0 -> accept draft 0 */
        std::vector<__nv_bfloat16> logits(2 * V, f32_to_bf16(0.0f));
        logits[0] = __nv_bfloat16{0x7F80u};
        logits[V + 4] = f32_to_bf16(10.0f);
        AsStepDesc d{};
        d.spec_k = 1; d.num_logits_rows = 2;
        d.spec_draft_tokens[0] = 0; d.spec_draft_probs[0] = 1.0f;
        d.sample_temp[0] = 1.0f; d.sample_temp[1] = 1.0f;
        d.sample_top_p[0] = 1.0f; d.sample_top_p[1] = 1.0f;
        d.sample_seed[0] = 42; d.sample_seed[1] = 42;
        int32_t samp[2] = {-1, -1}, sout[3] = {-1, -1, -1};
        ECHECK(sample_all(logits, d, samp), "+Inf draft sample diverged");
        bool div = false;
        run_k_spec_verify(sout, samp, logits, d, V, &div);
        ECHECK(!div && sout[0] == 2 && sout[1] == 0 && sout[2] == samp[1],
               "+Inf at draft 0 must accept draft 0 and emit bonus token");

        /* 4b. +Inf at non-draft token 6 -> reject draft 0 and emit 6 */
        logits[0] = f32_to_bf16(5.0f);
        logits[6] = __nv_bfloat16{0x7F80u};
        ECHECK(sample_all(logits, d, samp), "+Inf non-draft sample diverged");
        ECHECK(samp[0] == 6, "k_sample_rows must pick +Inf token 6");
        run_k_spec_verify(sout, samp, logits, d, V, &div);
        ECHECK(!div && sout[0] == 1 && sout[1] == 6,
               "+Inf at non-draft 6 must reject draft 0 and emit 6");

        /* 4c. All -Inf logits -> match k_sample_rows (0) for both draft==0 and draft==3 */
        std::fill(logits.begin(), logits.end(), __nv_bfloat16{0xFF80u});
        ECHECK(sample_all(logits, d, samp), "all -Inf sample diverged");
        ECHECK(samp[0] == 0, "k_sample_rows on all -Inf must pick 0");
        run_k_spec_verify(sout, samp, logits, d, V, &div);
        ECHECK(!div && sout[0] == 2 && sout[1] == 0 && sout[2] == 0,
               "all -Inf with draft=0 must match k_sample_rows and accept 0");
        d.spec_draft_tokens[0] = 3;
        run_k_spec_verify(sout, samp, logits, d, V, &div);
        ECHECK(!div && sout[0] == 1 && sout[1] == 0,
               "all -Inf with draft=3 must reject and emit 0");
    }

    /* 5. Multi-step K=3: reject at j=1 vs accept all 3 + bonus token */
    {
        std::vector<__nv_bfloat16> logits(4 * V, f32_to_bf16(-20.0f));
        logits[0 * V + 2] = f32_to_bf16(10.0f);
        logits[1 * V + 5] = f32_to_bf16(10.0f);
        logits[2 * V + 7] = f32_to_bf16(10.0f);
        logits[3 * V + 9] = f32_to_bf16(10.0f);
        AsStepDesc d{};
        d.spec_k = 3; d.num_logits_rows = 4;
        d.spec_draft_tokens[0] = 2; d.spec_draft_tokens[1] = 5; d.spec_draft_tokens[2] = 7;
        for (int i = 0; i < 3; ++i) d.spec_draft_probs[i] = 1.0f;
        for (int i = 0; i < 4; ++i) {
            d.sample_temp[i] = 1.0f; d.sample_top_p[i] = 1.0f;
            d.sample_seed[i] = 123; d.sample_abs_pos[i] = i;
        }
        int32_t samp[4] = {}, sout[5] = {};
        ECHECK(sample_all(logits, d, samp), "K=3 accept-all sample diverged");
        bool div = false;
        run_k_spec_verify(sout, samp, logits, d, V, &div);
        ECHECK(!div && sout[0] == 4 && sout[1] == 2 && sout[2] == 5 && sout[3] == 7 && sout[4] == 9,
               "K=3 certain drafts must emit all 3 + bonus token 9");

        d.spec_draft_tokens[1] = 4; /* wrong draft at j=1 (zero mass) */
        run_k_spec_verify(sout, samp, logits, d, V, &div);
        ECHECK(!div && sout[0] == 2 && sout[1] == 2 && sout[2] == 5,
               "K=3 reject at j=1 must emit [2, 5] with cnt=2");
    }

    /* 6. Multi-step K>=2 non-finite reject at j < K-1 in BOTH forward and reverse warp order:
     *    pins block barrier synchronization around sm_done so missing __syncthreads() diverges deterministically. */
    {
        /* 6a. K=2: row 0 has +Inf at non-draft token 6 (rejects draft 0 at j=0), row 1 is finite */
        std::vector<__nv_bfloat16> logits(3 * V, f32_to_bf16(-10.0f));
        logits[0 * V + 6] = __nv_bfloat16{0x7F80u};
        logits[1 * V + 2] = f32_to_bf16(10.0f);
        logits[2 * V + 4] = f32_to_bf16(10.0f);
        AsStepDesc d{};
        d.spec_k = 2; d.num_logits_rows = 3;
        d.spec_draft_tokens[0] = 0; d.spec_draft_tokens[1] = 2;
        d.spec_draft_probs[0] = 1.0f; d.spec_draft_probs[1] = 1.0f;
        for (int i = 0; i < 3; ++i) {
            d.sample_temp[i] = 1.0f; d.sample_top_p[i] = 1.0f;
            d.sample_seed[i] = 42; d.sample_abs_pos[i] = i;
        }
        int32_t samp[3] = {-1, -1, -1};
        ECHECK(sample_all(logits, d, samp), "K=2 +Inf reject sample diverged");
        ECHECK(samp[0] == 6, "K=2 +Inf row 0 sampled token must be 6");
        for (int rev = 0; rev < 2; ++rev) {
            int32_t sout[4] = {-1, -1, -1, -1};
            bool div = false;
            run_k_spec_verify(sout, samp, logits, d, V, &div, rev != 0);
            ECHECK(!div && sout[0] == 1 && sout[1] == 6,
                   "K=2 non-finite +Inf reject at j=0 must not diverge in forward or reverse warp order");
        }

        /* 6b. K=2: row 0 is all -Inf (rejects draft 3 at j=0 -> emits 0), row 1 is finite */
        for (int t = 0; t < V; ++t) logits[0 * V + t] = __nv_bfloat16{0xFF80u};
        d.spec_draft_tokens[0] = 3;
        ECHECK(sample_all(logits, d, samp), "K=2 all -Inf reject sample diverged");
        ECHECK(samp[0] == 0, "K=2 all -Inf row 0 sampled token must be 0");
        for (int rev = 0; rev < 2; ++rev) {
            int32_t sout[4] = {-1, -1, -1, -1};
            bool div = false;
            run_k_spec_verify(sout, samp, logits, d, V, &div, rev != 0);
            ECHECK(!div && sout[0] == 1 && sout[1] == 0,
                   "K=2 all -Inf reject at j=0 must not diverge in forward or reverse warp order");
        }

        /* 6c. K=3: row 0 +Inf accepts draft 0 at j=0, row 1 +Inf rejects draft 2 at j=1 -> emits [0, 5] */
        std::vector<__nv_bfloat16> logits3(4 * V, f32_to_bf16(-10.0f));
        logits3[0 * V + 0] = __nv_bfloat16{0x7F80u};
        logits3[1 * V + 5] = __nv_bfloat16{0x7F80u};
        logits3[2 * V + 7] = f32_to_bf16(10.0f);
        logits3[3 * V + 9] = f32_to_bf16(10.0f);
        AsStepDesc d3{};
        d3.spec_k = 3; d3.num_logits_rows = 4;
        d3.spec_draft_tokens[0] = 0; d3.spec_draft_tokens[1] = 2; d3.spec_draft_tokens[2] = 7;
        for (int i = 0; i < 3; ++i) d3.spec_draft_probs[i] = 1.0f;
        for (int i = 0; i < 4; ++i) {
            d3.sample_temp[i] = 1.0f; d3.sample_top_p[i] = 1.0f;
            d3.sample_seed[i] = 99; d3.sample_abs_pos[i] = i;
        }
        int32_t samp3[4] = {-1, -1, -1, -1};
        ECHECK(sample_all(logits3, d3, samp3), "K=3 +Inf accept+reject sample diverged");
        for (int rev = 0; rev < 2; ++rev) {
            int32_t sout3[5] = {-1, -1, -1, -1, -1};
            bool div = false;
            run_k_spec_verify(sout3, samp3, logits3, d3, V, &div, rev != 0);
            ECHECK(!div && sout3[0] == 2 && sout3[1] == 0 && sout3[2] == 5,
                   "K=3 +Inf accept at j=0 then reject at j=1 must not diverge in forward or reverse warp order");
        }

        /* 6d. Mixed-temperature K=2: row 0 at T=1.0 has +Inf at draft 0 (accepts via non-finite branch),
         *     row 1 at T=0.0 is greedy and rejects draft 2 (samples 5) -> emits [0, 5] with cnt=2.
         *     Pins the second __syncthreads() in the non-finite branch in both warp orders. */
        std::vector<__nv_bfloat16> logits_m(3 * V, f32_to_bf16(-10.0f));
        logits_m[0 * V + 0] = __nv_bfloat16{0x7F80u};
        logits_m[1 * V + 5] = f32_to_bf16(10.0f);
        logits_m[2 * V + 4] = f32_to_bf16(10.0f);
        AsStepDesc dm{};
        dm.spec_k = 2; dm.num_logits_rows = 3;
        dm.spec_draft_tokens[0] = 0; dm.spec_draft_tokens[1] = 2;
        dm.spec_draft_probs[0] = 1.0f; dm.spec_draft_probs[1] = 1.0f;
        dm.sample_temp[0] = 1.0f; dm.sample_temp[1] = 0.0f; dm.sample_temp[2] = 0.0f;
        for (int i = 0; i < 3; ++i) {
            dm.sample_top_p[i] = 1.0f;
            dm.sample_seed[i] = 42; dm.sample_abs_pos[i] = i;
        }
        int32_t samp_m[3] = {-1, -1, -1};
        ECHECK(sample_all(logits_m, dm, samp_m), "mixed-temp K=2 sample diverged");
        ECHECK(samp_m[0] == 0 && samp_m[1] == 5, "mixed-temp K=2 sampled tokens must be [0, 5]");
        for (int rev = 0; rev < 2; ++rev) {
            int32_t sout_m[4] = {-1, -1, -1, -1};
            bool div = false;
            run_k_spec_verify(sout_m, samp_m, logits_m, dm, V, &div, rev != 0);
            ECHECK(!div && sout_m[0] == 2 && sout_m[1] == 0 && sout_m[2] == 5,
                   "mixed-temp K=2 non-finite accept at j=0 then greedy reject at j=1 must not diverge");
        }
    }

    return 0;
}
