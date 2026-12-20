/* Freestanding wrappers around the checked Alien-S leaves linked into each user ELF. */
#include <stddef.h>
#include <stdint.h>
#include "user_abi.h"

extern int64_t user_word(void *, size_t, uint64_t, uint64_t);
extern int64_t user_pattern(void *, size_t, uint64_t, uint64_t);
extern int64_t user_key(const char *, size_t);
extern int64_t uex_kv_req_zero(const void *, size_t);
extern int64_t uex_demo_step(uint64_t *, size_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t uex_ptr_check_step(uint64_t *, size_t, int64_t, int64_t);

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
    if (role == KV_TEST_BUDGET) {
        for (unsigned i = 0; i <= USER_SCHED_ROUNDS; ++i) call(SYS_YIELD, 0, 0, 0, 0);
        exit_user(10);
    }
    if (!uex_kv_req_zero(&request, sizeof request)) exit_user(9);
    if (call(SYS_CONSOLE_WRITE, 0, (uintptr_t)hello, sizeof(hello) - 1, 0) != sizeof(hello) - 1)
        exit_user(1);
    for (;;) {
        int64_t op = call(SYS_CAP_RECV, 0, 0, 0, 0);
        if (op < 0) exit_user(2);
        if (op != SYS_FS_LIST && (request.key_len > sizeof(request.key) ||
                                  !user_key(request.key, request.key_len))) {
            request.result = -22;
            continue;
        }
        request.result = call((uint64_t)op, 0, (uintptr_t)&request, 0, 0);
    }
}
#elif USER_KIND == 1
static int64_t word(uint64_t index, uint64_t value) {
    return user_word((void *)(uintptr_t)USER_MOVE, 4096, index, value);
}

/* Loading a valid user data selector must not be observable in a different domain. */
static _Noreturn void segments(uint64_t role) {
    uint16_t ds, es, fs, gs;
    if (role == SEGMENT_SET) {
        uint16_t sel = 0x2b;
        __asm__ volatile("mov %0,%%ds; mov %0,%%es; mov %0,%%fs; mov %0,%%gs" :: "r"(sel) : "memory");
        if (call(SYS_YIELD, 0, 0, 0, 0) != 0) exit_user(11);
    }
    __asm__ volatile("mov %%ds,%0; mov %%es,%1; mov %%fs,%2; mov %%gs,%3"
                     : "=r"(ds), "=r"(es), "=r"(fs), "=r"(gs));
    exit_user(ds || es || fs || gs ? 12 : 0);
}

/* A round schedules two domains alternately. Each arm counts 256 operations per domain. */
_Noreturn void user_main(uint64_t role) {
    if (role == SEGMENT_SET || role == SEGMENT_CHECK) segments(role);
    if (role == DEMO_SEND || role == DEMO_RECV || role == DEMO_SEND_WRITE) {
        uint64_t out[8] = {0};
        int64_t rc = 0;
        for (int64_t step = 0;; ++step) {
            uex_demo_step(out, sizeof out, step, rc, (int64_t)role, (int64_t)USER_TOKEN);
            if (out[0] == 0) rc = call(out[1], out[2], out[3], out[4], out[5]);
            else if (out[0] == 1) rc = user_pattern((void *)(uintptr_t)USER_MOVE, 4096, USER_TOKEN, out[1]);
            else if (out[0] == 2) rc = word(out[1], out[2]);
            else exit_user((unsigned)out[1]);
        }
    }
    if (role == BENCH_SEND && word(0, USER_TOKEN) != (int64_t)USER_TOKEN) exit_user(4);
    for (uint64_t i = 0; i < USER_BENCH_STEPS; ++i) {
        if (role != BENCH_SYS) {
            uint64_t step = 2 * i + (role == BENCH_RECV);
            if (word(0, 0) != (int64_t)(USER_TOKEN + step) ||
                word(0, USER_TOKEN + step + 1) != (int64_t)(USER_TOKEN + step + 1) ||
                call(SYS_MOVE_PAGE, 1, USER_MOVE, USER_MOVE, 0) != 0)
                exit_user(5);
        }
        if (call(SYS_YIELD, 0, 0, 0, 0) != 0) exit_user(6);
    }
    exit_user(0);
}
#else
static int64_t dirty_flags_syscall(int64_t num, uint64_t *rflags_out) {
    __asm__ volatile(
        "pushfq; orq $0x40400, (%%rsp); popfq; syscall; pushfq; popq %1; cld"
        : "+a"(num), "=&r"(*rflags_out) : "D"(0ULL), "S"(0ULL), "d"(0ULL) : "rcx", "r11", "cc", "memory");
    return num;
}

/* Negative protection tests use ordinary accesses and do not install any code or mappings. */
_Noreturn void user_main(uint64_t role) {
    if (role == ROGUE_POINTERS) {
        uint64_t out[4] = {0};
        int64_t rc = 0;
        for (int64_t step = 0;; ++step) {
            uex_ptr_check_step(out, sizeof out, step, rc);
            if (out[0] == 1) exit_user((unsigned)out[1]);
            rc = call(out[1], 0, out[2], out[3], 0);
        }
    }
    if (!user_key("rogue", 5) || call(SYS_FS_LIST, 0, 0, 0, 0) != -13 ||
        call(SYS_MOVE_PAGE, 1, USER_MOVE, USER_MOVE, 0) != -13 ||
        call(SYS_CONSOLE_WRITE, 0, 0, 0, 0) != -13) exit_user(7);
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
        /* Live Ring-3 AC+DF witness across fast SYSRETQ, yielding IRETQ, and Ring-3 #UD trap. */
        uint64_t rf = 0;
        if (dirty_flags_syscall(SYS_FS_LIST, &rf) != -13 || (rf & UINT64_C(0x40400)) != 0u) exit_user(16);
        if (dirty_flags_syscall(SYS_YIELD, &rf) != 0 || (rf & UINT64_C(0x40400)) != 0u) exit_user(17);
        __asm__ volatile("pushfq; orq $0x40400, (%%rsp); popfq; ud2" ::: "cc", "memory");
    } else if (role == ROGUE_UMIP) {
        uint8_t desc[10];
        __asm__ volatile("sgdt %0" : "=m"(desc) :: "memory");
        (void)desc;
    }
    exit_user(8);
}
#endif
