#ifndef ALIENOS_USER_DOMAIN_H
#define ALIENOS_USER_DOMAIN_H
#include <stddef.h>
#include <stdint.h>
#include "user_abi.h"

/* C entrypoints must never start with user direction or access-override state. */
static inline int os_supervisor_flags_ok(void) {
    uintptr_t flags;
    __asm__ volatile("pushfq; pop %0" : "=r"(flags) :: "memory");
    return (flags & ((1u << 10) | (1u << 18))) == 0u;
}

/* Bootstrap must additionally clear TF, IF, IOPL, and NT before running kernel_main. */
static inline int os_bootstrap_flags_ok(void) {
    uintptr_t flags;
    __asm__ volatile("pushfq; pop %0" : "=r"(flags) :: "memory");
    return (flags & ((1u << 8) | (1u << 9) | (1u << 10) | (3u << 12) | (1u << 14) | (1u << 18))) == 0u;
}

/* Platform adapters. The exception stack is reset after every scheduling turn. */
void os_print(const char *s);
size_t os_strlen(const char *s);
void os_write(const char *s, size_t n);
_Noreturn void os_panic(const char *s);
void os_rsp0(uintptr_t sp);
void os_rsp0_reset(void);
int os_debug_gate_ok(void);
int os_fs_ensure(void);
void os_user_init(void);
void os_note_entry_flag_leak(void);
void os_note_dirty_trap(uint64_t saved_rflags);
int os_user_fault(uint64_t vector, uint64_t error, uintptr_t addr, uint64_t cs);
int os_user_debug_entry_fault(void);
int os_user_command(const char *cmd, char *args);
int os_kv_start(void);
int os_kv_call(unsigned op, struct kv_request *req);
#endif
