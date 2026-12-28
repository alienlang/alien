/* Callback frame of the FP-environment bracket (Section 5.1). Typed Alien-S cannot call a function pointer, so this
 * frame stays in C. runtime/ampk_fenv_{a64,x64}_s.als own the registers, and Wasm has none. */
#include "ampk_fenv.h"
#if defined(__wasm__)
void ampk_fenv_enter(ampk_fenv_saved *s) { s->control = s->status = 0; }
void ampk_fenv_leave(const ampk_fenv_saved *s) { (void)s; }
void ampk_fenv_read(uint64_t *c, uint64_t *st) { *c = *st = 0; }
#elif !defined(__aarch64__) && !defined(__x86_64__)
#error "ampk_fenv.c supports AArch64, x86-64 and WebAssembly only"
#endif
int ampk_fenv_call(int (*fn)(void *ctx), void *ctx) { ampk_fenv_saved e; ampk_fenv_enter(&e); int rc = fn(ctx); ampk_fenv_leave(&e); return rc; }
