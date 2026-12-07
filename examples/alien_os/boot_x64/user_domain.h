#ifndef ALIENOS_USER_DOMAIN_H
#define ALIENOS_USER_DOMAIN_H
#include <stddef.h>
#include <stdint.h>
#include "user_abi.h"

/* Platform adapters. The exception stack is reset after every scheduling turn. */
void os_print(const char *s);
void os_write(const char *s, size_t n);
void os_number(uint64_t n);
_Noreturn void os_panic(const char *s);
void os_rsp0(uintptr_t sp);
void os_rsp0_reset(void);
int os_debug_gate_ok(void);
int os_fs_ensure(void);
void os_user_init(void);
int os_user_fault(uint64_t vector, uint64_t error, uintptr_t addr, uint64_t cs);
int os_user_debug_entry_fault(void);
int os_user_command(const char *cmd, char *args);
int os_kv_start(void);
int os_kv_call(unsigned op, struct kv_request *req);
#endif
