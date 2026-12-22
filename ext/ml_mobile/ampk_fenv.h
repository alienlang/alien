/* AMPK floating-point environment bracket (Section 5.1): save/set contract FPCR/MXCSR and restore. */
#ifndef AMPK_FENV_H
#define AMPK_FENV_H
#include <stdint.h>
typedef struct { uint64_t control, status; } ampk_fenv_saved;
int ampk_fenv_call(int (*fn)(void *ctx), void *ctx);
void ampk_fenv_enter(ampk_fenv_saved *saved);
void ampk_fenv_leave(const ampk_fenv_saved *saved);
void ampk_fenv_read(uint64_t *control, uint64_t *status);
#endif /* AMPK_FENV_H */
