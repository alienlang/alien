/* Freestanding Ring-3 raw SYSCALL wrappers over unified_abi.h (general registers only). */
#ifndef ALIENOS_USER_RT_H
#define ALIENOS_USER_RT_H
#include <stddef.h>
#include <stdint.h>

#include "unified_abi.h"

typedef int64_t i64;
typedef uint64_t u64;
typedef uint32_t u32;
typedef uint8_t u8;

static inline i64 sys6(i64 n, u64 a, u64 b, u64 c, u64 d, u64 e) {
    register u64 r10 __asm__("r10") = d;
    register u64 r8 __asm__("r8") = e;
    i64 ret;
    __asm__ volatile("syscall" : "=a"(ret) : "a"(n), "D"(a), "S"(b), "d"(c), "r"(r10), "r"(r8) : "rcx", "r11", "memory");
    return ret;
}
#define sys0(n) sys6((n), 0, 0, 0, 0, 0)
#define sys1(n, a) sys6((n), (a), 0, 0, 0, 0)
#define sys2(n, a, b) sys6((n), (a), (b), 0, 0, 0)
#define sys3(n, a, b, c) sys6((n), (a), (b), (c), 0, 0)

_Static_assert(U_LO == 0x40000000ULL && U_CTRL == 0x40080000ULL && U_HEAP == 0x40100000ULL &&
                   U_MOVE == 0x40180000ULL && U_DMA == 0x40190000ULL && U_SHARED == 0x401a0000ULL &&
                   AOS_EPERM == -1 && AOS_EAGAIN == -11 && AOS_ERR_MOVED == -116,
               "Ring-3 user VA window / errno mismatch with x64_el0_emit.aln");
#endif
