/* Callback, pthread entry and native indirect-call ABI for the Alien-S pool and open. */
#include "ampk_rt_internal.h"
#if !defined(__wasm__) && __STDC_HOSTED__
#if defined(__APPLE__)
extern int *__error(void);
#define POOL_ASM_PREFIX "_"
#define POOL_ERRNO (*__error())
#elif defined(__ANDROID__)
extern int *__errno(void);
#define POOL_ASM_PREFIX ""
#define POOL_ERRNO (*__errno())
#else
extern int *__errno_location(void);
#define POOL_ASM_PREFIX ""
#define POOL_ERRNO (*__errno_location())
#endif
typedef struct { void *pool; int64_t tid; } worker_arg;
_Static_assert(sizeof(worker_arg) == 16 && offsetof(worker_arg, tid) == 8, "pool argument ABI");
_Static_assert(sizeof(ampk_par_task_fn) == 8 && sizeof(int) == 4, "pool callback ABI");
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_MEMORY == 3, "pool status ABI");

AMPK_INTERNAL int64_t ampk_pool_worker_s(void *, int64_t, int64_t, uintptr_t, ampk_fenv_saved *);
AMPK_INTERNAL void *ampk_pool_thread(void *arg) {
    worker_arg *w = arg;
    ampk_fenv_saved env;
    ampk_pool_worker_s(w->pool, 5568, w->tid, (uintptr_t)w->pool, &env);
    return NULL;
}
AMPK_INTERNAL int64_t ampk_pool_task(ampk_par_task_fn fn, void *ctx, uint64_t tid, uint64_t range) {
    return fn(ctx, tid, (uint32_t)range, range >> 32);
}

/* Preserve the native open's ten-word interpreter and its six-word extern-leaf ABI. */
typedef int64_t call_fn(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
AMPK_INTERNAL int64_t ampk_open_step(int64_t *, int64_t, int64_t, int64_t);
AMPK_INTERNAL __attribute__((no_sanitize("undefined"))) int64_t ampk_open_run(int64_t a, int64_t b, int64_t c, int64_t d, int64_t kind, int64_t first) {
    int64_t s[2948] = {kind, first, a, b, c, d}, rc = 0;
    while (ampk_open_step(s, sizeof(s), rc, POOL_ERRNO))
        rc = ((call_fn *)(uintptr_t)s[0])(s[2], s[3], s[4], s[5], s[6], s[7], s[8], s[9], s[10], s[11]);
    return s[0];
}
#if defined(__APPLE__) || defined(AMPK_METAL_CALLS)
/* The same loop for ampk_metal_host_s.als. Only Metal apps link that module, so it passes the address of its step function. ampk_mtl_qual_next takes
 * all 15 words. */
__attribute__((visibility("hidden"))) const char ampk_metal_calls_abi
    __asm__(POOL_ASM_PREFIX "xa_leafsig_ampk_metal_calls_9fd382f40bb27037") = 0;
typedef int64_t metal_fn(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
AMPK_INTERNAL int64_t ampk_metal_calls(int64_t *, int64_t, int64_t (*)(int64_t *, int64_t, int64_t));
AMPK_INTERNAL __attribute__((no_sanitize("undefined"))) int64_t ampk_metal_calls(int64_t *s, int64_t n, int64_t (*step)(int64_t *, int64_t, int64_t)) {
    for (int64_t rc = 0; step(s, n, rc);)
        rc = ((metal_fn *)(uintptr_t)s[0])(s[1], s[2], s[3], s[4], s[5], s[6], s[7], s[8], s[9], s[10], s[11], s[12], s[13], s[14], s[15]);
    return s[0];
}
#endif

/* Temporary boundary: Typed Alien-S lacks indirect C function-pointer tail/callback dispatch
 * without --allow-extern-c indirect calls. Retire these thunks when that capability is supported.
 * call: seven integer-class words then the target; SysV variadic callees get zero vector args.
 * call_buf: scratch pointer/length precede the target; negative b puts scratch in argument 2,
 * otherwise replace argument 8 with the pool base. BTI c is HINT #34 on baseline ARMv8-A.
 * Tail BR uses x16 (IP0), retaining LR and call-compatible BTYPE for guarded BTI c callees. */
#if defined(__APPLE__)
#define POOL_SYM(name) ".globl _" #name "\n.private_extern _" #name "\n_" #name ":\n"
#define POOL_END(name) ""
#define POOL_WITNESS(name) ".globl _" #name "\n.private_extern _" #name "\n_" #name ":\n.byte 0\n"
#define POOL_BSS ".section __DATA,__data\n"
#else
#define POOL_SYM(name) ".globl " #name "\n.hidden " #name "\n.type " #name ", %function\n" #name ":\n"
#define POOL_END(name) ".size " #name ", .-" #name "\n"
#define POOL_WITNESS(name) ".globl " #name "\n.hidden " #name "\n.type " #name ", %notype\n" #name ":\n.size " #name ", 0\n"
#define POOL_BSS ".bss\n"
#endif
#if defined(__x86_64__)
__asm__(".text\n" POOL_SYM(ampk_pool_call)
    "endbr64\n"
    "xor %eax,%eax\n"
    "jmp *16(%rsp)\n" POOL_END(ampk_pool_call)
    POOL_SYM(ampk_pool_call_buf)
    "endbr64\n"
    "test %rsi,%rsi\n"
    "js 1f\n"
    "mov %rdi,16(%rsp)\n"
    "jmp *24(%rsp)\n"
    "1:\n"
    "mov 8(%rsp),%rsi\n"
    "jmp *24(%rsp)\n" POOL_END(ampk_pool_call_buf));
#elif defined(__aarch64__)
__asm__(".text\n" POOL_SYM(ampk_pool_call)
    "hint #34\n"
    "mov x16,x7\n"
    "br x16\n" POOL_END(ampk_pool_call)
    POOL_SYM(ampk_pool_call_buf)
    "hint #34\n"
    "ldr x16,[sp]\n"
    "tbnz x1,#63,1f\n"
    "mov x7,x0\n"
    "br x16\n"
    "1:\n"
    "mov x1,x6\n"
    "br x16\n" POOL_END(ampk_pool_call_buf)
    POOL_SYM(ampk_pool_yield)
    "hint #34\n"
    "yield\n"
    "ret\n" POOL_END(ampk_pool_yield));
#endif
/* Data witnesses never alias a C function: zero-size ELF symbols, one-byte Mach-O atoms. */
__asm__(POOL_BSS
    POOL_WITNESS(xa_leafsig_ampk_pool_call_ed7b9ff70cba5a21)
    POOL_WITNESS(xa_leafsig_ampk_pool_call_buf_0fa1fafc1280040d)
    POOL_WITNESS(xa_leafsig_ampk_pool_task_aeaab8f9a13e30e6)
    POOL_WITNESS(xa_leafsig_ampk_open_run_975a923d94cd522e)
    ".text\n");
#else
size_t ampk_pool_struct_bytes(uint32_t n) { (void)n; return 0; }
int ampk_pool_init(void *p, uint32_t n, size_t s, int d, uint32_t *u) { (void)p; (void)n; (void)s; (void)d; if (u) *u = 0; return AMPK_OK; }
int ampk_pool_run(void *p, uint32_t n, ampk_par_task_fn f, void *c) { (void)p; return f ? f(c, 0, 0, n) : AMPK_ERR_ARG; }
int ampk_pool_run_dyn(void *p, uint32_t n, ampk_par_task_fn f, void *c) { return ampk_pool_run(p, n, f, c); }
void ampk_pool_destroy(void *p) { (void)p; }
void ampk_pool_record_sp(void *p, uint32_t t, uintptr_t a) { (void)p; (void)t; (void)a; }
#endif
