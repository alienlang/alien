#ifndef ALIENOS_USER_DOMAIN_H
#define ALIENOS_USER_DOMAIN_H
#include <stddef.h>
#include <stdint.h>

#include "user_abi.h"

/* C entrypoints must never start with user direction or access-override state. */
static inline int os_supervisor_flags_ok(void) {
  uintptr_t flags;
  __asm__ volatile("pushfq; pop %0" : "=r"(flags)::"memory");
  return (flags & ((1u << 10) | (1u << 18))) == 0u;
}

_Noreturn void os_panic(const char *s);
int os_debug_gate_ok(void);
void os_user_init(void);
void os_note_entry_flag_leak(void);
void os_note_dirty_trap(uint64_t saved_rflags);
#endif
