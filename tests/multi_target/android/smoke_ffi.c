/* tests/multi_target/android/smoke_ffi.c -- C side of smoke.aln: a 16-argument extern-c target (10 on the stack
 * on both AArch64 and x86-64) and a C function that invokes an Alien ffi-callback thunk. */
#include <stdint.h>

int64_t and_c_sum16(int64_t a, int64_t b, int64_t c, int64_t d, int64_t e, int64_t f, int64_t g, int64_t h,
                    int64_t i, int64_t j, int64_t k, int64_t l, int64_t m, int64_t n, int64_t o, int64_t p) {
  return a + b + c + d + e + f + g + h + i + j + k + l + m + n + o + p;
}

int64_t and_c_apply2(int64_t (*fn)(int64_t, int64_t), int64_t x, int64_t y) { return fn(x, y); }
