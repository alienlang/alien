/* Thin freestanding Ring-3 syscall/fault wrappers driving dual-arch Typed Alien-S user leaves. */
#include <stddef.h>
#include <stdint.h>
#include "user_abi.h"

extern int64_t user_word(void *, size_t, uint64_t, uint64_t);
extern int64_t user_pattern(void *, size_t, uint64_t, uint64_t);
extern int64_t user_key(const char *, size_t);
extern int64_t uex_kv_step(void *, size_t, uint64_t *, size_t, int64_t);
extern int64_t uex_mover_step(void *, size_t, uint64_t *, size_t, int64_t, int64_t);
extern int64_t uex_rogue_step(uint64_t *, size_t, int64_t, int64_t, int64_t);

static inline int64_t call(uint64_t id, uint64_t a, uint64_t b, uint64_t c, uint64_t d) {
    register uint64_t r10 __asm__("r10") = d;
    __asm__ volatile("syscall" : "+a"(id) : "D"(a), "S"(b), "d"(c), "r"(r10)
                     : "rcx", "r11", "cc", "memory");
    return (int64_t)id;
}

static _Noreturn void exit_user(unsigned status) {
    call(SYS_EXIT, 0, status, 0, 0);
    __asm__ volatile("ud2");
    __builtin_unreachable();
}

#if USER_KIND == 0
/* Fixed-layout request/response page is only mapped into the service address space. */
static struct kv_request request __attribute__((section(".bss.request"), used));

_Noreturn void user_main(uint64_t role) {
    static const char hello[] = "kv-svc: ready\n";
    uint64_t out[6] = {0, 0, 0, 0, role, 0};
    int64_t rc = 0;
    for (;;) {
        uex_kv_step(&request, sizeof request, out, sizeof out, rc);
        if (out[0] == 0) rc = call(out[1], 0, 0, 0, 0);
        else if (out[0] == 1) rc = call(SYS_CONSOLE_WRITE, 0, (uintptr_t)hello, sizeof(hello) - 1, 0);
        else if (out[0] == 2) rc = user_key(request.key, out[1]);
        else if (out[0] == 3) rc = call(out[1], 0, (uintptr_t)&request, 0, 0);
        else exit_user((unsigned)out[1]);
    }
}
#elif USER_KIND == 1
/* A round schedules two domains alternately. Each arm counts 256 operations per domain. */
_Noreturn void user_main(uint64_t role) {
    void *mpage = (void *)(uintptr_t)USER_MOVE;
    uint64_t out[10] = {[9] = USER_TOKEN};
    int64_t rc = 0;
    for (;;) {
        uex_mover_step(mpage, 4096, out, sizeof out, rc, (int64_t)role);
        if (out[0] == 0) rc = call(out[1], out[2], out[3], out[4], out[5]);
        else if (out[0] == 1) rc = user_pattern(mpage, 4096, USER_TOKEN, out[1]);
        else if (out[0] == 2) rc = user_word(mpage, 4096, out[1], out[2]);
        else if (out[0] == 4) {
            /* Loading a valid user data selector must not be observable in a different domain. */
            uint16_t sel = 0x2b;
            __asm__ volatile("mov %0,%%ds; mov %0,%%es; mov %0,%%fs; mov %0,%%gs" :: "r"(sel) : "memory");
        } else if (out[0] == 5) {
            uint16_t ds, es, fs, gs;
            __asm__ volatile("mov %%ds,%0; mov %%es,%1; mov %%fs,%2; mov %%gs,%3"
                             : "=r"(ds), "=r"(es), "=r"(fs), "=r"(gs));
            rc = ds || es || fs || gs;
        } else exit_user((unsigned)out[1]);
    }
}
#else
/* Negative protection tests use ordinary accesses and do not install any code or mappings. */
_Noreturn void user_main(uint64_t role) {
    uint64_t out[5] = {0};
    int64_t rc = 0;
    for (int64_t step = 0;; ++step) {
        uex_rogue_step(out, sizeof out, step, rc, (int64_t)role);
        if (out[0] == 1) exit_user((unsigned)out[1]);
        if (out[0] == 2) break;
        if (out[0] == 3) rc = user_key("rogue", 5);
        else if (out[0] == 4) {
            /* Live Ring-3 AC+DF witness across fast SYSRETQ, yielding IRETQ, and Ring-3 #UD trap. */
            int64_t num = (int64_t)out[1];
            __asm__ volatile("pushfq; orq $0x40400, (%%rsp); popfq; syscall; pushfq; popq %1; cld"
                             : "+a"(num), "=&r"(out[4]) : "D"(0ULL), "S"(0ULL), "d"(0ULL)
                             : "rcx", "r11", "cc", "memory");
            rc = num;
        } else rc = call(out[1], out[2], out[3], out[4], 0);
    }
    if (role == ROGUE_KERNEL) (void)*(volatile uint64_t *)(uintptr_t)0x100000;
    else if (role == ROGUE_SIBLING) (void)*(volatile uint64_t *)(uintptr_t)USER_PRIVATE;
    else if (role == ROGUE_RX_WRITE) *(volatile uint8_t *)(uintptr_t)USER_BASE = 0;
    else if (role == ROGUE_NX) {
        volatile uint8_t *p = (volatile uint8_t *)(uintptr_t)USER_STACK;
        *p = 0xc3; /* RET would be harmless if execution were incorrectly allowed. */
        __asm__ volatile("call *%0" :: "r"(p) : "memory");
    } else if (role == ROGUE_DIVIDE) {
        __asm__ volatile("xor %%eax,%%eax; xor %%edx,%%edx; xor %%ecx,%%ecx; divq %%rcx"
                         ::: "rax", "rdx", "rcx", "cc");
    } else if (role == ROGUE_FLAGS) {
        __asm__ volatile("pushfq; orq $0x40400, (%%rsp); popfq; ud2" ::: "cc", "memory");
    } else if (role == ROGUE_UMIP) {
        uint8_t desc[10];
        __asm__ volatile("sgdt %0" : "=m"(desc) :: "memory");
        (void)desc;
    }
    exit_user(8);
}
#endif
