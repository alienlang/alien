/* Minimal abort stub for Rust #![no_std] bounds-check panic symbols when linking rs_ref.o. */
#include <stdint.h>

void __attribute__((noreturn)) alien_rs_panic_abort(void) {
  __builtin_trap();
}

#ifdef RS_PANIC_ALIAS_HEADER
#include RS_PANIC_ALIAS_HEADER
#endif
