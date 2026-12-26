/* The verbatim MSL source MSL_FILE compiled as C++. Each bridge includes this once, inside its own namespace, after
 * naming its threadgroup runtime MSL_RT. MSL_SOFT_FLOAT names a class that replaces binary32; that bridge supplies its
 * own as_type and fma. Without it, both are the hardware's. */
#ifndef MSL_FILE
#error "define MSL_FILE"
#endif
#if defined(MSL_SOFT_FLOAT)
MSL_DEFINE_COMMON_SHIM(MSL_RT, MSL_SOFT_FLOAT)
#define float MSL_SOFT_FLOAT
#else
template <typename To, typename From>
static inline To as_type(From v) {
    static_assert(sizeof(To) == sizeof(From), "as_type size mismatch");
    To out; std::memcpy(&out, &v, sizeof(To)); return out;
}
static inline float fma(float a, float b, float c) { return std::fmaf(a, b, c); }
MSL_DEFINE_COMMON_SHIM(MSL_RT, float)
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
#undef float
