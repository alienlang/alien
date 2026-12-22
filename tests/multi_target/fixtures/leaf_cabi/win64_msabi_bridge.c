/* tests/multi_target/fixtures/leaf_cabi/win64_msabi_bridge.c
 * Shared minimal Win64 ms_abi boundary shim for Pure-Alien Win64 COFF tests.
 * Provides ONLY irreducible __attribute__((ms_abi)) Win32 import shims, LastError/TlsGetValue
 * counters, RWX mmap/mprotect, and generic ms_abi call trampolines. All COFF parsing, relocation,
 * test vectors, reference oracles, and assertions live in Pure .aln (win64_coff_loader.aln + host_*_win64.aln). */
#define _GNU_SOURCE
#include <pthread.h>
#include <sched.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

#define MS __attribute__((ms_abi, force_align_arg_pointer))

static __thread uint32_t t_last_err;
static volatile int64_t g_tlsget_calls;
static struct { const char *name; void *fn; } g_extra[16];
static int g_nextra;

uint32_t w64_get_last_err(void) { return t_last_err; }
void w64_set_last_err(uint32_t e) { t_last_err = e; }
int64_t w64_get_tls_calls(void) { return __atomic_load_n(&g_tlsget_calls, __ATOMIC_SEQ_CST); }
void w64_register_extra(const char *name, void *fn) {
  if (g_nextra < 16) { g_extra[g_nextra].name = name; g_extra[g_nextra].fn = fn; g_nextra++; }
}
void *w64_mmap_rwx(uint64_t sz) {
  void *p = mmap(NULL, (size_t)sz, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  return p == MAP_FAILED ? NULL : p;
}
int32_t w64_mprotect(void *p, uint64_t sz, int32_t prot) {
  int fl = (prot & 1 ? PROT_READ : 0) | (prot & 2 ? PROT_WRITE : 0) | (prot & 4 ? PROT_EXEC : 0);
  return mprotect(p, (size_t)sz, fl);
}

static int win_prot(uint32_t p) {
  uint32_t b = p & 0xffu;
  return b == 0x01 ? PROT_NONE : b == 0x02 ? PROT_READ : b == 0x10 ? PROT_EXEC :
         b == 0x20 ? (PROT_READ | PROT_EXEC) : b == 0x40 ? (PROT_READ | PROT_WRITE | PROT_EXEC) :
         (PROT_READ | PROT_WRITE);
}

static MS uint32_t s_GetLastError(void) { return t_last_err; }
static MS void s_SetLastError(uint32_t e) { t_last_err = e; }
static MS uint32_t s_TlsAlloc(void) { pthread_key_t k; return pthread_key_create(&k, NULL) == 0 ? (uint32_t)k : 0xffffffffu; }
static MS int s_TlsFree(uint32_t k) { return pthread_key_delete((pthread_key_t)k) == 0; }
static MS void *s_TlsGetValue(uint32_t k) {
  __atomic_add_fetch(&g_tlsget_calls, 1, __ATOMIC_RELAXED);
  void *v = pthread_getspecific((pthread_key_t)k);
  t_last_err = 0; /* Authentic Win32: TlsGetValue clears LastError on success. */
  return v;
}
static MS int s_TlsSetValue(uint32_t k, void *v) { return pthread_setspecific((pthread_key_t)k, v) == 0; }
static MS void s_AcquireSRW(uintptr_t *l) { while (__atomic_exchange_n(l, 1, __ATOMIC_ACQUIRE)) sched_yield(); }
static MS void s_ReleaseSRW(uintptr_t *l) { __atomic_store_n(l, 0, __ATOMIC_RELEASE); }
static MS int s_SleepCV(void *cv, uintptr_t *l, uint32_t ms, uint32_t fl) {
  (void)cv; (void)ms; (void)fl; s_ReleaseSRW(l); usleep(50); s_AcquireSRW(l); return 1;
}
static MS void s_WakeCV(void *cv) { (void)cv; }
static MS int s_CloseHandle(void *h) { (void)h; return 1; }
static MS void *s_CreateFileA(const char *n, uint32_t a, uint32_t s, void *sa, uint32_t c, uint32_t f, void *t) {
  (void)n; (void)a; (void)s; (void)sa; (void)c; (void)f; (void)t; t_last_err = 2; return (void *)(intptr_t)-1;
}
static MS int s_ReadFile(void *h, void *b, uint32_t n, uint32_t *g, void *o) { (void)h; (void)b; (void)n; (void)o; if (g) *g = 0; return 1; }
static MS int s_WriteFile(void *h, const void *b, uint32_t n, uint32_t *w, void *o) {
  (void)o; ssize_t r = write((h == (void *)2) ? 2 : 1, b, n); if (w) *w = r > 0 ? (uint32_t)r : 0; return r >= 0;
}
static MS void *s_GetStdHandle(int id) { return (void *)(intptr_t)(id == -12 ? 2 : id == -11 ? 1 : 0x100); }
static MS void *s_VirtualAlloc(void *a, size_t sz, uint32_t ty, uint32_t pr) {
  if (ty & 0x2000u) {
    void *m = mmap(a, sz, (ty & 0x1000u) ? win_prot(pr) : PROT_NONE,
                   MAP_PRIVATE | MAP_ANONYMOUS | (a ? MAP_FIXED_NOREPLACE : 0), -1, 0);
    if (m == MAP_FAILED) { t_last_err = 8; return NULL; }
    return m;
  }
  if (ty & 0x1000u) { if (mprotect(a, sz, win_prot(pr)) != 0) { t_last_err = 87; return NULL; } return a; }
  t_last_err = 87; return NULL;
}
static MS int s_VirtualFree(void *a, size_t sz, uint32_t ty) {
  if (ty & 0x4000u) { mprotect(a, sz, PROT_NONE); madvise(a, sz, MADV_DONTNEED); }
  return 1;
}
static MS int s_VirtualProtect(void *a, size_t sz, uint32_t np, uint32_t *op) { if (op) *op = 4; return mprotect(a, sz, win_prot(np)) == 0; }
static MS void s_ExitProcess(uint32_t c) { _exit((int)c); }
static MS uint32_t s_GetTid(void) { return (uint32_t)syscall(SYS_gettid); }
static MS void s_GetStackLimits(uintptr_t *lo, uintptr_t *hi) {
  pthread_attr_t a; void *b = NULL; size_t sz = 0;
  pthread_getattr_np(pthread_self(), &a); pthread_attr_getstack(&a, &b, &sz); pthread_attr_destroy(&a);
  *lo = (uintptr_t)b; *hi = (uintptr_t)b + sz;
}
static MS uint32_t s_GetEnvA(const char *n, char *b, uint32_t sz) {
  const char *v = getenv(n); if (!v) { t_last_err = 203; return 0; }
  uint32_t l = (uint32_t)strlen(v); if (l + 1 > sz) return l + 1; memcpy(b, v, l + 1); return l;
}
static MS int s_Ret0_5(void *a, void *b, void *c, void *d, void *e) { (void)a; (void)b; (void)c; (void)d; (void)e; return 0; }
static MS void s_GetFileTime(uint64_t *ft) {
  struct timespec ts; clock_gettime(CLOCK_REALTIME, &ts);
  *ft = (uint64_t)ts.tv_sec * 10000000ULL + (uint64_t)ts.tv_nsec / 100ULL + 116444736000000000ULL;
}
static MS int s_QPC(int64_t *c) { struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts); *c = (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec; return 1; }
static MS int s_QPF(int64_t *f) { *f = 1000000000LL; return 1; }
static MS int s_SetFPEx(void *h, int64_t d, int64_t *n, uint32_t m) { (void)h; (void)d; (void)n; (void)m; return 0; }
static MS void s_Sleep(uint32_t ms) { usleep(ms * 1000u); }
static MS int s_Switch(void) { sched_yield(); return 1; }
static MS int s_WSAGetErr(void) { return 0; }
static MS int s_WSAPoll(void *a, unsigned long n, int t) { (void)a; (void)n; (void)t; return -1; }
static MS int s_CloseSock(uintptr_t s) { (void)s; return 0; }
static MS int s_SendTo(uintptr_t s, const char *b, int l, int f, const void *to, int tl) { (void)s; (void)b; (void)l; (void)f; (void)to; (void)tl; return -1; }
static MS void *s_CreateThread(void *a, size_t s, void *f, void *p, uint32_t fl, uint32_t *id) { (void)a; (void)s; (void)f; (void)p; (void)fl; (void)id; return NULL; }
static MS uint32_t s_WaitSingle(void *h, uint32_t ms) { (void)h; (void)ms; return 0; }
static MS void s_GetSysInfo(uint8_t *si) { memset(si, 0, 48); uint32_t n = 4; memcpy(si + 32, &n, 4); }
static MS int s_BCryptRand(void *a, uint8_t *b, uint32_t n, uint32_t f) { (void)a; (void)f; for (uint32_t i = 0; i < n; i++) b[i] = (uint8_t)(i * 37 + 13); return 0; }
static MS void s_chkstk(void) {}

void *w64_lookup_import(const char *nm) {
  static const struct { const char *k; void *v; } tbl[] = {
    {"GetLastError", (void *)s_GetLastError}, {"SetLastError", (void *)s_SetLastError},
    {"TlsAlloc", (void *)s_TlsAlloc}, {"TlsFree", (void *)s_TlsFree},
    {"TlsGetValue", (void *)s_TlsGetValue}, {"TlsSetValue", (void *)s_TlsSetValue},
    {"AcquireSRWLockExclusive", (void *)s_AcquireSRW}, {"ReleaseSRWLockExclusive", (void *)s_ReleaseSRW},
    {"SleepConditionVariableSRW", (void *)s_SleepCV}, {"WakeAllConditionVariable", (void *)s_WakeCV},
    {"CloseHandle", (void *)s_CloseHandle}, {"CreateFileA", (void *)s_CreateFileA},
    {"ReadFile", (void *)s_ReadFile}, {"WriteFile", (void *)s_WriteFile},
    {"GetStdHandle", (void *)s_GetStdHandle}, {"VirtualAlloc", (void *)s_VirtualAlloc},
    {"VirtualFree", (void *)s_VirtualFree}, {"VirtualProtect", (void *)s_VirtualProtect},
    {"ExitProcess", (void *)s_ExitProcess}, {"GetCurrentThreadId", (void *)s_GetTid},
    {"GetCurrentThreadStackLimits", (void *)s_GetStackLimits}, {"GetEnvironmentVariableA", (void *)s_GetEnvA},
    {"GetProcessTimes", (void *)s_Ret0_5}, {"GetThreadTimes", (void *)s_Ret0_5},
    {"GetSystemTimePreciseAsFileTime", (void *)s_GetFileTime}, {"SetFilePointerEx", (void *)s_SetFPEx},
    {"SwitchToThread", (void *)s_Switch}, {"WSAGetLastError", (void *)s_WSAGetErr},
    {"WSAPoll", (void *)s_WSAPoll}, {"closesocket", (void *)s_CloseSock}, {"sendto", (void *)s_SendTo},
    {"QueryPerformanceFrequency", (void *)s_QPF}, {"QueryPerformanceCounter", (void *)s_QPC},
    {"Sleep", (void *)s_Sleep}, {"CreateThread", (void *)s_CreateThread},
    {"WaitForSingleObject", (void *)s_WaitSingle}, {"GetSystemInfo", (void *)s_GetSysInfo},
    {"BCryptGenRandom", (void *)s_BCryptRand}, {"__chkstk", (void *)s_chkstk}, {NULL, NULL}
  };
  for (int i = 0; i < g_nextra; i++) if (!strcmp(g_extra[i].name, nm)) return g_extra[i].fn;
  for (int i = 0; tbl[i].k; i++) if (!strcmp(tbl[i].k, nm)) return tbl[i].v;
  return NULL;
}

int32_t w64_call0_i32(uint64_t fn) { return ((int32_t (MS *)(void))(uintptr_t)fn)(); }
uint64_t w64_call4(uint64_t fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3) {
  return ((uint64_t (MS *)(uint64_t, uint64_t, uint64_t, uint64_t))(uintptr_t)fn)(a0, a1, a2, a3);
}
uint64_t w64_call12(uint64_t fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t a4, uint64_t a5,
                    uint64_t a6, uint64_t a7, uint64_t a8, uint64_t a9, uint64_t a10, uint64_t a11) {
  typedef uint64_t (MS *F)(uint64_t,uint64_t,uint64_t,uint64_t,uint64_t,uint64_t,uint64_t,uint64_t,uint64_t,uint64_t,uint64_t,uint64_t);
  return ((F)(uintptr_t)fn)(a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11);
}
double w64_call_d2(uint64_t fn, uint64_t a0, uint64_t a1) {
  return ((double (MS *)(uint64_t, uint64_t))(uintptr_t)fn)(a0, a1);
}
double w64_call_dd(uint64_t fn, double d0) { return ((double (MS *)(double))(uintptr_t)fn)(d0); }
uint64_t w64_call_mix(uint64_t fn, double d0, uint64_t a1, double d2, uint64_t a3) {
  return ((uint64_t (MS *)(double, uint64_t, double, uint64_t))(uintptr_t)fn)(d0, a1, d2, a3);
}
uint64_t w64_call_dp(uint64_t fn, double d0, uint64_t p1) {
  return ((uint64_t (MS *)(double, uint64_t))(uintptr_t)fn)(d0, p1);
}
uint64_t w64_call_m10(uint64_t fn, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t a4, uint64_t a5,
                      uint64_t a6, uint64_t a7, double d8, double d9) {
  typedef uint64_t (MS *F)(uint64_t,uint64_t,uint64_t,uint64_t,uint64_t,uint64_t,uint64_t,uint64_t,double,double);
  return ((F)(uintptr_t)fn)(a0, a1, a2, a3, a4, a5, a6, a7, d8, d9);
}
