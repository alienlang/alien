/* Freestanding Ring-3 runtime for the unified kernel test programs: raw SYSCALL wrappers over unified_abi.h
 * and tiny formatting helpers (no libc, general registers only; vector code lives in user_fpu.S). */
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
#define sys4(n, a, b, c, d) sys6((n), (a), (b), (c), (d), 0)

/* IPC receive: returns the message (or a negative error) with the sender in *src and the moved page in *page. */
static inline i64 sys_recv(i64 n, u64 self, u64 *src, u64 *page) {
    register u64 r8 __asm__("r8") = 0;
    u64 rdx = 0;
    i64 ret;
    __asm__ volatile("syscall" : "=a"(ret), "+d"(rdx), "+r"(r8) : "a"(n), "D"(self) : "rcx", "r11", "rsi", "r10", "memory");
    *src = rdx;
    *page = r8;
    return ret;
}
static inline _Noreturn void sys_exit(i64 code) {
    sys1(SYS_EXIT, (u64)code);
    for (;;) __asm__ volatile("ud2");
}
static inline size_t u_strlen(const char *s) {
    size_t n = 0;
    while (s[n]) ++n;
    return n;
}
static inline void u_print(const char *s) { sys3(SYS_CONSOLE_WRITE, CAP_CONSOLE, (u64)(uintptr_t)s, u_strlen(s)); }

/* Line builder: decimal, hexadecimal and text appends into one console write. */
struct line {
    char b[240];
    size_t n;
};
static inline void l_str(struct line *l, const char *s) {
    while (*s && l->n < sizeof l->b - 1) l->b[l->n++] = *s++;
}
static inline void l_dec(struct line *l, i64 v) {
    char d[24];
    int i = 0;
    u64 x = v < 0 ? 0 - (u64)v : (u64)v;
    if (v < 0) l_str(l, "-");
    do d[i++] = (char)('0' + x % 10), x /= 10;
    while (x);
    while (i && l->n < sizeof l->b - 1) l->b[l->n++] = d[--i];
}
static inline void l_hex(struct line *l, u64 v) {
    l_str(l, "0x");
    for (int i = 60; i >= 0; i -= 4)
        if (l->n < sizeof l->b - 1) l->b[l->n++] = "0123456789abcdef"[(v >> i) & 15];
}
static inline void l_kv(struct line *l, const char *k, i64 v) {
    l_str(l, " ");
    l_str(l, k);
    l_str(l, "=");
    l_dec(l, v);
}
static inline void l_end(struct line *l) {
    l->b[l->n++] = '\n';
    sys3(SYS_CONSOLE_WRITE, CAP_CONSOLE, (u64)(uintptr_t)l->b, l->n);
    l->n = 0;
}

/* FPU state captured by user_start.S before the first user instruction touches it. */
struct entry_fpu {
    u64 xmm[16][2], ymm_hi[16][2];
    u32 mxcsr, fcw;
    u64 hw;
};
extern struct entry_fpu entry_fpu;
#endif
