/* Callback frame of the FP-environment bracket (Section 5.1). Typed Alien-S cannot call a function pointer, so this
 * frame stays in C. runtime/ampk_fenv_{a64,x64,wasm}_s.als own the environment on every supported target. */
#include "ampk_fenv.h"
#if !defined(__wasm__) && !defined(__aarch64__) && !defined(__x86_64__)
#error "ampk_fenv.c supports AArch64, x86-64 and WebAssembly only"
#endif
int ampk_fenv_call(int (*fn)(void *ctx), void *ctx) { ampk_fenv_saved e; ampk_fenv_enter(&e); int rc = fn(ctx); ampk_fenv_leave(&e); return rc; }
