/* Freestanding wrappers around the checked Alien-S leaves linked into each user ELF. */
#include <stddef.h>
#include <stdint.h>
#include "user_abi.h"

extern int64_t user_word(void *, size_t, uint64_t, uint64_t);
extern int64_t user_pattern(void *, size_t, uint64_t, uint64_t);
extern int64_t user_key(const char *, size_t);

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
    if (request.key_len || request.value_len || request.cursor || request.result || request.value[USER_VALUE_BYTES - 1])
        exit_user(9);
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
static int64_t move(void) { return call(SYS_MOVE_PAGE, 1, USER_MOVE, USER_MOVE, 0); }
static int64_t yield(void) { return call(SYS_YIELD, 0, 0, 0, 0); }

/* Test derived cap lineage and handle staleness before sending a real message. */
static int check_caps(void) {
    int64_t parent = call(SYS_CAP_MINT, 1, CAP_GRANT | CAP_SEND, 0, 0);
    int64_t child = call(SYS_CAP_MINT, (uint64_t)parent, CAP_SEND, 0, 0);
    if (parent < 0 || child < 0 || call(SYS_CAP_MINT, 1, CAP_FS, 0, 0) != -13) return 0;
    if (call(SYS_CAP_REVOKE, 1, (uint64_t)parent, 0, 0) != 0 ||
        call(SYS_CAP_SEND, (uint64_t)child, 3, 0, 0) != -13) return 0;
    return 1;
}

static _Noreturn void demo(uint64_t role) {
    if (role == DEMO_SEND || role == DEMO_SEND_WRITE) {
        if (!check_caps() || !user_pattern((void *)(uintptr_t)USER_MOVE, 4096, USER_TOKEN, 1) ||
            call(SYS_MOVE_PAGE, 1, USER_STACK, USER_MOVE, 0) != -22 ||
            call(SYS_MOVE_PAGE, 1, USER_MOVE, USER_STACK, 0) != -22 ||
            call(SYS_MOVE_PAGE, 0, USER_MOVE, USER_MOVE, 0) != -13 ||
            move() != 0 ||
            move() != -116 ||
            call(SYS_CAP_SEND, 1, USER_TOKEN, 0, 0) != 0 ||
            call(SYS_CAP_RECV, 0, 0, 0, 0) != (int64_t)USER_TOKEN) exit_user(1);
        /* Both ordinary loads and stores must fault, even with a hot sender TLB entry. */
        if (role == DEMO_SEND_WRITE) (void)word(511, USER_TOKEN);
        else (void)word(0, 0);
        exit_user(2);
    }
    if (call(SYS_CAP_RECV, 0, 0, 0, 0) != (int64_t)USER_TOKEN ||
        !user_pattern((void *)(uintptr_t)USER_MOVE, 4096, USER_TOKEN, 0) ||
        call(SYS_CAP_SEND, 1, USER_TOKEN, 0, 0) != 0 || yield() != 0) exit_user(3);
    /* The sender has now faulted and been retired. It must not reclaim our frame. */
    if (!user_pattern((void *)(uintptr_t)USER_MOVE, 4096, USER_TOKEN, 0)) exit_user(3);
    exit_user(0);
}

/* Loading a valid user data selector must not be observable in a different domain. */
static _Noreturn void segments(uint64_t role) {
    uint16_t ds, es, fs, gs;
    if (role == SEGMENT_SET) {
        uint16_t sel = 0x2b;
        __asm__ volatile("mov %0,%%ds; mov %0,%%es; mov %0,%%fs; mov %0,%%gs" :: "r"(sel) : "memory");
        if (yield() != 0) exit_user(11);
    }
    __asm__ volatile("mov %%ds,%0; mov %%es,%1; mov %%fs,%2; mov %%gs,%3"
                     : "=r"(ds), "=r"(es), "=r"(fs), "=r"(gs));
    exit_user(ds || es || fs || gs ? 12 : 0);
}

/* A round schedules two domains alternately. Each arm counts 256 operations per domain. */
_Noreturn void user_main(uint64_t role) {
    if (role == SEGMENT_SET || role == SEGMENT_CHECK) segments(role);
    if (role == DEMO_SEND || role == DEMO_RECV || role == DEMO_SEND_WRITE) demo(role);
    if (role == BENCH_SEND && word(0, USER_TOKEN) != (int64_t)USER_TOKEN) exit_user(4);
    for (uint64_t i = 0; i < USER_BENCH_STEPS; ++i) {
        if (role != BENCH_SYS) {
            uint64_t step = 2 * i + (role == BENCH_RECV);
            if (word(0, 0) != (int64_t)(USER_TOKEN + step) ||
                word(0, USER_TOKEN + step + 1) != (int64_t)(USER_TOKEN + step + 1) || move() != 0)
                exit_user(5);
        }
        if (yield() != 0) exit_user(6);
    }
    exit_user(0);
}
#else
/* These typed boundary cases pass opaque integer addresses, never dereference them. */
static _Noreturn void syscall_pointer_checks(void) {
    static const struct { uint64_t addr, len; } bad[] = {
        {0x100000, 1},                          /* Supervisor-only. */
        {UINT64_C(0x800000000000), 1},          /* Noncanonical. */
        {UINT64_C(0x7ffffffff000), 0x2000},     /* Span crosses the canonical boundary. */
        {UINT64_C(0xfffffffffffff000), 1},      /* High canonical supervisor address. */
        {UINT64_MAX - 15, 32},                  /* Unsigned span would wrap. */
        {USER_BASE - 1, 2},                     /* Straddles below user window. */
        {USER_BASE + 4095, 2},                  /* Straddles end of mapped code page. */
        {USER_PRIVATE, 1},                      /* Mapped in a sibling, not here. */
        {USER_MOVE, 1},                         /* Unmapped in this process. */
        {USER_TOP - 1, 2},                      /* Begins in a local page, ends outside it. */
        {USER_STACK, USER_VALUE_BYTES + 1},     /* Exceeds max console write length. */
    };
    static const uint64_t bad_fs[] = {
        USER_BASE,                              /* Read-only RX page lacks WRITE right. */
        USER_TOP - sizeof(struct kv_request) + 1, /* Valid start, straddles past USER_TOP. */
    };
    static const unsigned fs_ops[] = {SYS_FS_PUT, SYS_FS_GET, SYS_FS_LIST, SYS_FS_DEL};
    for (size_t i = 0; i < sizeof(bad) / sizeof(bad[0]); ++i) {
        if (call(SYS_CONSOLE_WRITE, 0, bad[i].addr, bad[i].len, 0) != -14) exit_user(13);
        if (bad[i].addr == USER_STACK) continue;
        for (size_t j = 0; j < sizeof(fs_ops) / sizeof(fs_ops[0]); ++j)
            if (call(fs_ops[j], 0, bad[i].addr, 0, 0) != -14) exit_user(14);
    }
    for (size_t i = 0; i < sizeof(bad_fs) / sizeof(bad_fs[0]); ++i) {
        for (size_t j = 0; j < sizeof(fs_ops) / sizeof(fs_ops[0]); ++j)
            if (call(fs_ops[j], 0, bad_fs[i], 0, 0) != -14) exit_user(15);
    }
    exit_user(0);
}

/* Negative protection tests use ordinary accesses and do not install any code or mappings. */
_Noreturn void user_main(uint64_t role) {
    if (role == ROGUE_POINTERS) syscall_pointer_checks();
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
        /* Live Ring-3 AC+DF witness: set both DF (bit 10) and AC (bit 18) before a
         * fast-path SYSRETQ syscall, verify return scrubs both, repeat across a
         * yielding IRETQ syscall, then set both again right before a Ring-3 #UD trap. */
        uint64_t rflags_after = 0;
        int64_t rc1 = SYS_FS_LIST;
        __asm__ volatile(
            "pushfq\n\t"
            "orq $0x40400, (%%rsp)\n\t"
            "popfq\n\t"
            "syscall\n\t"
            "pushfq\n\t"
            "popq %1\n\t"
            "cld\n\t"
            : "+a"(rc1), "=&r"(rflags_after)
            : "D"(0ULL), "S"(0ULL), "d"(0ULL)
            : "rcx", "r11", "cc", "memory");
        if (rc1 != -13 || (rflags_after & UINT64_C(0x40400)) != 0u) exit_user(16);
        int64_t rc2 = SYS_YIELD;
        __asm__ volatile(
            "pushfq\n\t"
            "orq $0x40400, (%%rsp)\n\t"
            "popfq\n\t"
            "syscall\n\t"
            "pushfq\n\t"
            "popq %1\n\t"
            "cld\n\t"
            : "+a"(rc2), "=&r"(rflags_after)
            : "D"(0ULL)
            : "rcx", "r11", "cc", "memory");
        if (rc2 != 0 || (rflags_after & UINT64_C(0x40400)) != 0u) exit_user(17);
        __asm__ volatile(
            "pushfq\n\t"
            "orq $0x40400, (%%rsp)\n\t"
            "popfq\n\t"
            "ud2\n\t"
            ::: "cc", "memory");
    } else if (role == ROGUE_UMIP) {
        uint8_t desc[10];
        __asm__ volatile("sgdt %0" : "=m"(desc) :: "memory");
        (void)desc;
    }
    exit_user(8);
}
#endif
