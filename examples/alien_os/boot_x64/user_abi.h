#ifndef ALIENOS_USER_ABI_H
#define ALIENOS_USER_ABI_H

/* x86-64 ABI: RAX number/result, RDI RSI RDX R10 arguments; RCX/R11 clobbered. */
enum user_syscall {
    SYS_CONSOLE_WRITE = 1, SYS_CAP_SEND, SYS_CAP_RECV, SYS_CAP_MINT, SYS_CAP_REVOKE,
    SYS_MOVE_PAGE, SYS_FS_PUT, SYS_FS_GET, SYS_FS_LIST, SYS_YIELD, SYS_EXIT, SYS_FS_DEL
};
enum user_right {
    CAP_CONSOLE = 1, CAP_SEND = 2, CAP_RECV = 4, CAP_GRANT = 8,
    CAP_MOVE = 16, CAP_FS = 32, CAP_RUN = 64
};
enum user_role {
    DEMO_SEND = 1, DEMO_RECV, BENCH_SYS, BENCH_SEND, BENCH_RECV,
    ROGUE_KERNEL, ROGUE_SIBLING, ROGUE_RX_WRITE, ROGUE_NX, DEMO_SEND_WRITE,
    ROGUE_DIVIDE, SEGMENT_SET, SEGMENT_CHECK, KV_TEST_BUDGET, ROGUE_POINTERS,
    ROGUE_FLAGS, ROGUE_UMIP
};

#define USER_BASE 0x40000000u
#define USER_PRIVATE 0x40008000u
#define USER_MOVE 0x40010000u
#define USER_STACK 0x4001f000u
#define USER_TOP 0x40020000u
#define USER_BENCH_STEPS 256u
#define USER_SCHED_ROUNDS (USER_BENCH_STEPS + 8u)
#define USER_TOKEN UINT64_C(0x2ca5815ece9b3147)
#define USER_KEY_BYTES 32u
#define USER_VALUE_BYTES 256u

/* The root owns the local service request page. The shell queues one opcode at a time. */
struct kv_request {
    uint64_t key_len, value_len, cursor;
    int64_t result;
    char key[USER_KEY_BYTES], value[USER_VALUE_BYTES];
};
#endif
