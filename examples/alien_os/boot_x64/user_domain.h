#ifndef ALIENOS_USER_DOMAIN_H
#define ALIENOS_USER_DOMAIN_H
#include <stddef.h>
#include <stdint.h>

#include "user_abi.h"

_Noreturn void os_panic(const char *s);
int os_debug_gate_ok(void);
void os_user_init(void);
void os_note_entry_flag_leak(void);
void os_note_dirty_trap(uint64_t saved_rflags);
#endif
