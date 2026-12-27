/* tests/touch/test_arm64_struct_vec_parity.c -- Freestanding AArch64 kernel for the
 * Pure-Alien parity driver in c11/test_arm64_struct_vec_parity.aln (qemu-aarch64).
 * The driver holds every case and comparison. What stays in C is what Alien cannot
 * state in a freestanding link: _start and the exit syscall, the memory functions the
 * compiler expects, the static storage, the addresses of the generated vtables and of
 * the inline provenance check, and the thread entry points the Alien runtime asks for.
 * The assertions hold the touch_abi.aln rows the driver uses against the headers with
 * these freestanding flags, which the hosted touch_test_abi.c never sees. */
#include <stddef.h>
#include <stdint.h>
#include "am_runtime.h"
#include "am_aot_rt.h"

typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32; typedef uint64_t u64;
typedef int32_t i32; typedef int64_t i64;
#define S(t, n) _Static_assert(sizeof(t) == (n), "sizeof " #t);
#define M(t, m, o, ...) _Static_assert(offsetof(t, m) == (o) && _Generic(((t *)0)->m, __VA_ARGS__: 1, default: 0), #t "." #m);
#define C(e, v) _Static_assert((e) == (v), #e);
S(AmArena, 32) S(AmExecCtx, 120) S(AmAotVTable, 72) S(AmStructObj, 16) S(AmPairObj, 24)
M(AmArena, base, 0, u8 *) M(AmArena, cap, 8, size_t) M(AmArena, used, 16, size_t) M(AmArena, arena_id, 24, u8)
M(AmExecCtx, arena, 8, AmArena *) M(AmExecCtx, spaces[0], 16, const AmArena *) M(AmExecCtx, nspaces, 80, u32)
M(AmExecCtx, depth, 84, u32) M(AmExecCtx, fuel, 88, i64) M(AmExecCtx, work, 96, i64) M(AmExecCtx, trap, 108, i32)
M(AmAotVTable, fn_init, 32, i32 (*)(AmExecCtx *, u64 *)) M(AmAotVTable, fn_update, 40, i32 (*)(AmExecCtx *, u64, u64, u64 *))
M(AmStructObj, hdr.kind_tag, 0, u8) M(AmStructObj, hdr.arena_id, 1, u8) M(AmStructObj, hdr.payload_len, 4, u32)
M(AmStructObj, type_tag, 8, u32) M(AmStructObj, field_count, 12, u32) M(AmPairObj, car, 8, u64)
C(AM_OK, 0) C(AM_ERR_INVALID, -1) C(AM_ERR_OVERFLOW, -2) C(AM_ERR_SHIFT, -4) C(AM_ERR_FUEL, -5)
C(AM_ERR_STACK, -6) C(AM_NIL, 1) C(AM_TAG_STRUCT, 4) C(AM_TAG_PAIR, 6) C(sizeof(void *), 8)

extern const AmAotVTable adv_a64_vtable, adv_c11_vtable;
extern int main(int argc, char **argv, char **envp);

static uint8_t g_mem_a[65536] __attribute__((aligned(16))), g_mem_b[65536] __attribute__((aligned(16)));
static uint8_t g_s1[512] __attribute__((aligned(16))), g_s2[512] __attribute__((aligned(16)));
static uint8_t g_s3[512] __attribute__((aligned(16))), g_bad[512] __attribute__((aligned(16)));
static AmExecCtx g_ctx[2];
static AmArena g_arena[6]; /* the two working arenas, then spaces[0..3] */
static uint64_t g_words[8];

uint8_t *am_parity_mem(int32_t i) {
    static uint8_t *const k_mem[] = { g_mem_a, g_mem_b, g_s1, g_s2, g_s3, g_bad };
    return k_mem[i];
}
AmExecCtx *am_parity_ctx(int32_t i) { return &g_ctx[i]; }
AmArena *am_parity_arena(int32_t i) { return &g_arena[i]; }
uint64_t *am_parity_words(void) { return g_words; }
const AmAotVTable *am_parity_vtable(int32_t i) { return i == 0 ? &adv_a64_vtable : &adv_c11_vtable; }
void *am_parity_val_obj(const AmExecCtx *c, AmVal v, int32_t tag) { return am_val_obj(c, v, (AmValTag)tag); }

void *memcpy(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst; const uint8_t *s = (const uint8_t *)src;
    for (size_t i = 0; i < n; i++) d[i] = s[i];
    return dst;
}
void *memset(void *dst, int c, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    for (size_t i = 0; i < n; i++) d[i] = (uint8_t)c;
    return dst;
}
void *memmove(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst; const uint8_t *s = (const uint8_t *)src;
    if (d < s) { for (size_t i = 0; i < n; i++) d[i] = s[i]; }
    else if (d > s) { for (size_t i = n; i > 0; i--) d[i - 1] = s[i - 1]; }
    return dst;
}

/* One thread and no libc. ENOSYS makes the Alien runtime derive the stack limit
 * itself rather than trust an invented stack base, as the ml_mobile harness found. */
unsigned long pthread_self(void) { return 1; }
int pthread_getattr_np(unsigned long t, void *attr) { (void)t; (void)attr; return 38; }
int pthread_attr_getstack(const void *attr, void **addr, size_t *size) {
    (void)attr; return (addr == NULL || size == NULL) ? 22 : 38;
}
int pthread_attr_destroy(void *attr) { (void)attr; return 0; }

static void sys_exit(int code) {
    register long x0 __asm__("x0") = code, x8 __asm__("x8") = 94;
    __asm__ volatile("svc #0" : : "r"(x0), "r"(x8));
    __builtin_unreachable();
}

/* Initial stack: argc, argv[], NULL, envp[], NULL, auxv[]. */
__attribute__((used)) static void parity_cstart(long *sp) {
    int argc = (int)sp[0];
    char **argv = (char **)(sp + 1);
    sys_exit(main(argc, argv, argv + argc + 1));
}
__asm__(".text\n.global _start\n_start:\n  mov x0, sp\n  b parity_cstart\n");
