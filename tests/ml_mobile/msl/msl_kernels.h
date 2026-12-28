#ifdef MSL_COPY_CANARY
void copy_canary(uint32_t a, uint32_t b, float *out) {
    float value = as_type<float>(a);
    float copy = value;
    out[0] = copy;
    out[1] = as_type<float>(b);
}
#else
/* Host intrinsics used by the exact shader and by the instrumented FTZ build. */
#ifndef MSL_FILE
#error "define MSL_FILE"
#endif
template <typename To, typename From>
static inline To as_type(From v) {
    static_assert(sizeof(To) == sizeof(From), "as_type size mismatch");
    To out;
    std::memcpy(&out, &v, sizeof(To));
    return out;
}

static inline float fma(float a, float b, float c) {
#ifdef MSL_SOFTWARE_FTZ
    const auto x = as_type<uint>(a), y = as_type<uint>(b), z = as_type<uint>(c);
    const auto result = std::fmaf(msl_ftz_fma_input(msl_policy.cfg, x), msl_ftz_fma_input(msl_policy.cfg, y), msl_ftz_fma_input(msl_policy.cfg, z));
    return as_type<float>(uint(msl_ftz_fma_result(msl_policy.cfg, x, y, z, as_type<uint>(result), &msl_events)));
#else
    return std::fmaf(a, b, c);
#endif
}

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
#endif
