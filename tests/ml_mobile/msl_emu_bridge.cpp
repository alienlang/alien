/* C++ ABI adapters for compiling the exact Metal shader with host toolchains. */
#ifdef MSL_COPY_CANARY
void copy_canary(uint32_t a, uint32_t b, float *out) {
    float value = as_type<float>(a);
    float copy = value;
    out[0] = copy;
    out[1] = as_type<float>(b);
}
#else
#include "msl_lane_native.h"
#include "msl_ftz_native.h"
#include <atomic>
#include <cmath>
#include <cstring>
#include <pthread.h>

extern "C" {
#include "ampk_math.h"
#include "ampk_metal_abi.h"
}

// POSIX storage is reserved by the Alien-S layout and initialized with pthread APIs.
static_assert(sizeof(pthread_mutex_t) <= group_OFF_condvar - group_OFF_mutex && alignof(pthread_mutex_t) <= 8);
static_assert(sizeof(pthread_cond_t) <= group_OFF_barriers - group_OFF_condvar && alignof(pthread_cond_t) <= 8);
static_assert(lane_OFF_group == 0 && lane_OFF_id == 8 && lane_OFF_events == 16 && lane_OFF_cfg == 24);
static_assert(sizeof(pthread_t) == 8 && lane_SIZEOF == 40 && lane_OFF_thread == 32);

// Supply ABI witnesses for host imports. Alien-S objects supply their own witnesses.
#define HOST_ABI(name, sig) extern "C" const char xa_leafsig_##name##_##sig = 0
HOST_ABI(pthread_mutex_init, 718953e6255f8ae1); HOST_ABI(pthread_mutex_destroy, 4d2ec1294ab9e941);
HOST_ABI(pthread_mutex_lock, 4d2ec1294ab9e941); HOST_ABI(pthread_mutex_unlock, 4d2ec1294ab9e941);
HOST_ABI(pthread_cond_init, 718953e6255f8ae1); HOST_ABI(pthread_cond_destroy, 4d2ec1294ab9e941);
HOST_ABI(pthread_cond_wait, 718953e6255f8ae1); HOST_ABI(pthread_cond_broadcast, 4d2ec1294ab9e941);
HOST_ABI(msl_run_shader, 2422e3e35c5cb6a1); HOST_ABI(abort, a65ee89f5846f493);
HOST_ABI(fmaf, 071a0462444bccc0); HOST_ABI(emu_f32_sqrt, 4d2ec1294ab9e941);
HOST_ABI(ampk_math_e10_sqrt_f32, 9554a077d12e0b66);
#undef HOST_ABI

static thread_local uint64_t driver[] = {0, 513, 0}; // events, policy, divergent groups
static thread_local uint64_t *lane;
static inline uint64_t *events() { return lane ? lane + lane_OFF_events / 8 : driver; }
static inline uint64_t config() { return events()[1]; }

namespace msl_ns {
using uchar = uint8_t;
using ushort = uint16_t;
using uint = uint32_t;
using ulong = uint64_t;
using atomic_uint = std::atomic<uint32_t>;
struct uint2 { uint x, y; };
enum class mem_flags { mem_none, mem_device, mem_threadgroup };
using std::memory_order_relaxed;

template <typename To, typename From> static inline To as_type(From v) {
    static_assert(sizeof(To) == sizeof(From));
    To out;
    std::memcpy(&out, &v, sizeof(out));
    return out;
}
static inline void threadgroup_barrier(mem_flags) { emu_barrier(lane, 0); }
static inline void simdgroup_barrier(mem_flags = mem_flags::mem_none) { emu_barrier(lane, 1); }
static inline int simd_shuffle_xor(int v, ushort m) { return as_type<int>(uint(emu_shuffle(lane, as_type<uint>(v), m, 0))); }
static inline float simd_shuffle_xor(float v, ushort m) { return as_type<float>(uint(emu_shuffle(lane, as_type<uint>(v), m, 1))); }
static inline float simd_sum(float v) { return emu_sum(lane, v); }

struct simdgroup_float8x8 { float v[64]; };
template <typename T, int R, int C> static inline simdgroup_float8x8 make_filled_simdgroup_matrix(T v) {
    static_assert(R == 8 && C == 8);
    simdgroup_float8x8 out;
    msl_tg_fill(out.v, v, config());
    return out;
}
static inline void simdgroup_load(simdgroup_float8x8 &d, const float *s, ulong n) { msl_tg_copy(d.v, 8, s, n, config()); }
static inline void simdgroup_store(const simdgroup_float8x8 &s, float *d, ulong n) { emu_matrix_store(lane, s.v, d, n); }
static inline void simdgroup_multiply_accumulate(simdgroup_float8x8 &d, const simdgroup_float8x8 &a,
                                                 const simdgroup_float8x8 &b, const simdgroup_float8x8 &c) {
    float scratch[64];
    msl_tg_mma(d.v, a.v, b.v, c.v, scratch, config(), events());
}
#ifdef MSL_SOFTWARE_FTZ
static inline float msl_transport(float v) { return as_type<float>(uint(msl_ftz_transport(config(), as_type<uint>(v)))); }
static inline float msl_binary(float a, float b, int op) { return as_type<float>(uint(msl_ftz_binop(config(), as_type<uint>(a), as_type<uint>(b), op, events()))); }
static inline bool msl_compare(float a, float b, int op) { return msl_ftz_compare(config(), as_type<uint>(a), as_type<uint>(b), op, events()); }
static inline float fma(float a, float b, float c) { return emu_ftz_fma(events(), a, b, c); }
#else
using std::fma;
#endif

#define device
#define constant
#define thread
#define kernel
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-parameter"
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC diagnostic ignored "-Wmisleading-indentation"
#endif
#include MSL_FILE
#pragma GCC diagnostic pop
#undef device
#undef constant
#undef thread
#undef kernel
}

extern "C" int64_t msl_run_shader(const uint64_t *call, uint64_t *record) {
    using namespace msl_ns;
    lane = record;
    const uint32_t g = call[group_OFF_x / 8], y = call[group_OFF_y / 8], tx = call[group_OFF_width / 8];
    const uint32_t t = lane[lane_OFF_id / 8], s = t >> 5, l = t & 31u;
    auto *slab = reinterpret_cast<uint8_t *>(call[group_OFF_out / 8]);
    auto *wb = reinterpret_cast<const uint8_t *>(call[group_OFF_in / 8]);
    auto *aux = reinterpret_cast<const uint8_t *>(call[group_OFF_aux / 8]);
    const auto args = call[group_OFF_args / 8], kind = call[group_OFF_kind / 8];
    if (kind == 12) {
        auto pv = *reinterpret_cast<const ampk_mtl_probe_args *>(args);
        ampk_k_probe_math(slab, reinterpret_cast<const uint32_t *>(wb),
                          reinterpret_cast<uint32_t *>(call[group_OFF_aux / 8]), pv, g, t, tx);
    } else {
        static constexpr decltype(&ampk_k_embed) scalar[] = {
            ampk_k_embed, ampk_k_quant_a8, ampk_k_norm, ampk_k_head_rmsnorm, ampk_k_elem,
            ampk_k_rope, ampk_k_kv_write, nullptr, ampk_k_argmax
        };
        auto av = *reinterpret_cast<const ampk_mtl_op_args *>(args);
        if (kind == 7) ampk_k_attn(slab, wb, aux, av, g, t, tx, s, l);
        else if (kind < 9) scalar[kind](slab, wb, aux, av, g, t, tx);
        else if (kind == 9) ampk_k_matmul_decode(slab, wb, aux, av, uint2{g, y}, t, s, l, uint2{tx, 1u});
        else if (kind == 10) ampk_k_matmul_prefill(slab, wb, aux, av, uint2{g, y}, t, s, l);
    }
    return 0;
}

extern "C" {
static void *lane_start(void *arg) { emu_lane_main(static_cast<uint64_t *>(arg)); return nullptr; }
void *(*emu_lane_entry(void))(void *) { return lane_start; }
void *emu_software_policy(void) { return driver; }
uint32_t emu_f32_div(uint32_t a, uint32_t b) { return ampk_f32_bits(msl_ns::ampk_f32_div(ampk_bits_f32(a), ampk_bits_f32(b))); }
uint32_t emu_f32_sqrt(uint32_t x) { return ampk_f32_bits(msl_ns::ampk_f32_sqrt(ampk_bits_f32(x))); }
static void *sqrt_scan(void *arg) { emu_sqrt_scan(static_cast<uint64_t *>(arg)); return nullptr; }
void *(*emu_sqrt_scan_entry(void))(void *) { return sqrt_scan; }
uint32_t msl_c_div_strict(uint32_t a, uint32_t b) { volatile float va = ampk_bits_f32(a), vb = ampk_bits_f32(b); return ampk_f32_bits(va / vb); }
uint32_t msl_c_f32_to_f16(uint32_t u) { return (uint32_t)ampk_f32_to_f16(ampk_bits_f32(u)); }
uint32_t msl_c_f16_to_f32(uint32_t h) { return ampk_f32_bits(ampk_f16_to_f32((uint16_t)h)); }
uint32_t msl_c_fmax(uint32_t a, uint32_t b) { return ampk_f32_bits(ampk_fmax(ampk_bits_f32(a), ampk_bits_f32(b))); }
uint32_t msl_c_sum_f32(const void *p, uint64_t n) { return ampk_f32_bits(ampk_sum_f32((const float *)p, (size_t)n)); }
uint32_t msl_c_sum_sq_f32(const void *p, uint64_t n) { return ampk_f32_bits(ampk_sum_sq_f32((const float *)p, (size_t)n)); }
uint32_t msl_c_dot_f16_f32(const void *k, const void *q, uint64_t n) { return ampk_f32_bits(ampk_dot_f16_f32((const uint8_t *)k, (const float *)q, (size_t)n)); }
void msl_c_q4k_sc_m(const void *p, uint32_t idx, void *out8) { int32_t *o = (int32_t *)out8; ampk_q4_k_decode_sc_m((const uint8_t *)p, idx, &o[0], &o[1]); }
}
#endif
