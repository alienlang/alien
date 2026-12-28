/* Win64 ms_abi bridge for Pure-Alien COFF tests. */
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
typedef uint64_t U64;
typedef uint32_t U32;
typedef uintptr_t UP;
static __thread U32 t_err;
static volatile int64_t g_tls;
static struct { const char *n; void *f; } g_ex[48];
static int g_nex;
U32 w64_get_last_err(void) { return t_err; }
void w64_set_last_err(U32 e) { t_err = e; }
int64_t w64_get_tls_calls(void) { return __atomic_load_n(&g_tls, __ATOMIC_SEQ_CST); }
void w64_register_extra(const char *n, void *f) { if (g_nex < 48) { g_ex[g_nex].n = n; g_ex[g_nex].f = f; g_nex++; } }
void *w64_mmap_rwx(U64 s) { void *p = mmap(NULL, (size_t)s, 7, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0); return p == MAP_FAILED ? NULL : p; }
int32_t w64_mprotect(void *p, U64 s, int32_t pr) { return mprotect(p, (size_t)s, (pr & 1 ? 1 : 0) | (pr & 2 ? 2 : 0) | (pr & 4 ? 4 : 0)); }
static int wprot(U32 p) { U32 b = p & 255u; return b == 1 ? 0 : b == 2 ? 1 : b == 16 ? 4 : b == 32 ? 5 : b == 64 ? 7 : 3; }
static MS U32 s_GLE(void) { return t_err; }
static MS void s_SLE(U32 e) { t_err = e; }
static MS U32 s_TA(void) { pthread_key_t k; return pthread_key_create(&k, NULL) == 0 ? (U32)k : ~0u; }
static MS int s_TF(U32 k) { return pthread_key_delete(k) == 0; }
static MS void *s_TGV(U32 k) { __atomic_add_fetch(&g_tls, 1, __ATOMIC_RELAXED); void *v = pthread_getspecific(k); t_err = 0; return v; }
static MS int s_TSV(U32 k, void *v) { return pthread_setspecific(k, v) == 0; }
static MS void s_ASRW(UP *l) { while (__atomic_exchange_n(l, 1, __ATOMIC_ACQUIRE)) sched_yield(); }
static MS void s_RSRW(UP *l) { __atomic_store_n(l, 0, __ATOMIC_RELEASE); }
static MS int s_SCV(void *c, UP *l, U32 m, U32 f) { (void)c; (void)m; (void)f; s_RSRW(l); usleep(50); s_ASRW(l); return 1; }
static MS void s_WCV(void) {}
static MS int s_CH(void *h) { (void)h; return 1; }
static MS intptr_t s_CFW(void) { t_err = 2; return -1; }
static MS int s_RF(void *h, void *b, U32 n, U32 *g, void *o) { (void)b; (void)n; (void)o; if (h != (void*)256) { t_err = 6; return 0; } if (g) *g = 0; return 1; }
static MS int s_WF(void *h, const void *b, U32 n, U32 *w, void *o) { (void)o; if (h != (void*)1 && h != (void*)2) { t_err = 6; return 0; } ssize_t r = write(h == (void*)2 ? 2 : 1, b, n); if (w) *w = r > 0 ? (U32)r : 0; return r >= 0; }
static void *g_std[3] = {(void*)256, (void*)1, (void*)2};
static MS void *s_GSH(int i) { return i < -12 || i > -10 ? (t_err = 87, (void*)-1) : __atomic_load_n(&g_std[-10 - i], __ATOMIC_ACQUIRE); }
static MS int s_SSH(int i, void *h) { if (i < -12 || i > -10) { t_err = 87; return 0; } __atomic_store_n(&g_std[-10 - i], h, __ATOMIC_RELEASE); return 1; }
static MS void *s_VA(void *a, size_t s, U32 t, U32 pr) {
  if (t & 0x2000u) { void *m = mmap(a, s, (t & 0x1000u) ? wprot(pr) : 0, MAP_PRIVATE | MAP_ANONYMOUS | (a ? MAP_FIXED_NOREPLACE : 0), -1, 0); if (m == MAP_FAILED) { t_err = 8; return NULL; } return m; }
  if (t & 0x1000u) { if (mprotect(a, s, wprot(pr)) != 0) { t_err = 87; return NULL; } return a; }
  t_err = 87; return NULL;
}
static MS int s_VF(void *a, size_t s, U32 t) { if (t & 0x4000u) { mprotect(a, s, 0); madvise(a, s, MADV_DONTNEED); } return 1; }
static MS int s_VP(void *a, size_t s, U32 np, U32 *op) { if (op) *op = 4; return mprotect(a, s, wprot(np)) == 0; }
static MS void s_EP(U32 c) { _exit((int)c); }
static MS U32 s_GT(void) { return (U32)syscall(SYS_gettid); }
static MS void s_SL(UP *lo, UP *hi) { pthread_attr_t a; void *b = NULL; size_t s = 0; pthread_getattr_np(pthread_self(), &a); pthread_attr_getstack(&a, &b, &s); pthread_attr_destroy(&a); *lo = (UP)b; *hi = (UP)b + s; }
static MS U32 s_EA(const char *n, char *b, U32 s) { const char *v = getenv(n); if (!v) { t_err = 203; return 0; } U32 l = (U32)strlen(v); if (l + 1 > s) return l + 1; memcpy(b, v, l + 1); return l; }
static MS int s_R0(void *a, void *b, void *c, void *d, void *e) { (void)a; (void)b; (void)c; (void)d; (void)e; t_err = 6; return 0; }
static MS void s_FT(U64 *f) { struct timespec ts; clock_gettime(CLOCK_REALTIME, &ts); *f = (U64)ts.tv_sec * 10000000ULL + (U64)ts.tv_nsec / 100ULL + 116444736000000000ULL; }
static MS int s_QPC(int64_t *c) { struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts); *c = (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec; return 1; }
static MS int s_QPF(int64_t *f) { *f = 1000000000LL; return 1; }
static MS void s_Slp(U32 m) { usleep(m * 1000u); }
static MS int s_Sw(void) { sched_yield(); return 1; }
static MS int s_ST(UP s, const char *b, int l, int f, const void *to, int tl) { (void)s; (void)b; (void)l; (void)f; (void)to; (void)tl; t_err = 6; return -1; }
static MS void *s_ROF(void *h, U32 a, U32 s, U32 f) { (void)h; (void)a; (void)s; (void)f; t_err = 6; return (void*)(intptr_t)-1; }
static MS void *s_FFF(const void *p, void *d) { (void)p; (void)d; t_err = 6; return (void*)(intptr_t)-1; }
static MS void s_GSI(uint8_t *si) { memset(si, 0, 48); U32 n = 4; memcpy(si + 32, &n, 4); }
static MS int s_BCR(void *a, uint8_t *b, U32 n, U32 f) { (void)a; (void)f; for (U32 i = 0; i < n; i++) b[i] = (uint8_t)(i * 37 + 13); return 0; }
static MS U32 s_GFT(void *h) { if (h == (void*)1 || h == (void*)2 || h == (void*)256) return 2; if (!h || h == (void*)-1) { t_err = 6; return 0; } return 1; }
static void *w64_def_imp(const char *nm) {
  static const struct { const char *k; void *v; } tbl[] = {
    {"GetLastError",(void*)s_GLE},{"SetLastError",(void*)s_SLE},{"TlsAlloc",(void*)s_TA},{"TlsFree",(void*)s_TF},
    {"TlsGetValue",(void*)s_TGV},{"TlsSetValue",(void*)s_TSV},{"AcquireSRWLockExclusive",(void*)s_ASRW},
    {"ReleaseSRWLockExclusive",(void*)s_RSRW},{"SleepConditionVariableSRW",(void*)s_SCV},{"WakeAllConditionVariable",(void*)s_WCV},
    {"CloseHandle",(void*)s_CH},{"CreateFileW",(void*)s_CFW},{"ReadFile",(void*)s_RF},{"WriteFile",(void*)s_WF},
    {"GetStdHandle",(void*)s_GSH},{"SetStdHandle",(void*)s_SSH},{"VirtualAlloc",(void*)s_VA},{"VirtualFree",(void*)s_VF},
    {"VirtualProtect",(void*)s_VP},{"ExitProcess",(void*)s_EP},{"GetCurrentThreadId",(void*)s_GT},
    {"GetCurrentThreadStackLimits",(void*)s_SL},{"GetEnvironmentVariableA",(void*)s_EA},{"GetProcessTimes",(void*)s_R0},
    {"GetThreadTimes",(void*)s_R0},{"MultiByteToWideChar",(void*)s_R0},{"GetSystemTimePreciseAsFileTime",(void*)s_FT},
    {"SetFilePointerEx",(void*)s_R0},{"GetFileType",(void*)s_GFT},{"ReOpenFile",(void*)s_ROF},{"FindFirstFileW",(void*)s_FFF},
    {"GetFileInformationByHandle",(void*)s_R0},{"SetFileInformationByHandle",(void*)s_R0},
    {"GetFileInformationByHandleEx",(void*)s_R0},{"GetFullPathNameW",(void*)s_R0},{"WaitNamedPipeW",(void*)s_R0},
    {"GetFinalPathNameByHandleW",(void*)s_R0},{"CompareStringOrdinal",(void*)s_R0},{"FindClose",(void*)s_R0},
    {"SwitchToThread",(void*)s_Sw},{"WSAGetLastError",(void*)s_R0},{"VirtualQuery",(void*)s_R0},{"WSAPoll",(void*)s_ST},
    {"closesocket",(void*)s_R0},{"sendto",(void*)s_ST},{"recvfrom",(void*)s_ST},{"QueryPerformanceFrequency",(void*)s_QPF},
    {"QueryPerformanceCounter",(void*)s_QPC},{"Sleep",(void*)s_Slp},{"CreateThread",(void*)s_R0},
    {"WaitForSingleObject",(void*)s_R0},{"GetSystemInfo",(void*)s_GSI},{"BCryptGenRandom",(void*)s_BCR},
    {"__chkstk",(void*)s_WCV},{NULL,NULL}
  };
  for (int i = 0; tbl[i].k; i++) if (!strcmp(tbl[i].k, nm)) return tbl[i].v;
  return NULL;
}
void *w64_lookup_import(const char *nm) {
  for (int i = 0; i < g_nex; i++) if (!strcmp(g_ex[i].n, nm)) return g_ex[i].f;
  return w64_def_imp(nm);
}
int32_t w64_call0_i32(U64 fn) { return ((int32_t (MS *)(void))(UP)fn)(); }
U64 w64_call4(U64 fn, U64 a0, U64 a1, U64 a2, U64 a3) { return ((U64 (MS *)(U64,U64,U64,U64))(UP)fn)(a0,a1,a2,a3); }
U64 w64_call12(U64 fn, U64 a0, U64 a1, U64 a2, U64 a3, U64 a4, U64 a5, U64 a6, U64 a7, U64 a8, U64 a9, U64 a10, U64 a11) {
  typedef U64 (MS *F)(U64,U64,U64,U64,U64,U64,U64,U64,U64,U64,U64,U64);
  return ((F)(UP)fn)(a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,a10,a11);
}
double w64_call_d2(U64 fn, U64 a0, U64 a1) { return ((double (MS *)(U64,U64))(UP)fn)(a0,a1); }
double w64_call_dd(U64 fn, double d0) { return ((double (MS *)(double))(UP)fn)(d0); }
U64 w64_call_mix(U64 fn, double d0, U64 a1, double d2, U64 a3) { return ((U64 (MS *)(double,U64,double,U64))(UP)fn)(d0,a1,d2,a3); }
U64 w64_call_dp(U64 fn, double d0, U64 p1) { return ((U64 (MS *)(double,U64))(UP)fn)(d0,p1); }
U64 w64_call_m10(U64 fn, U64 a0, U64 a1, U64 a2, U64 a3, U64 a4, U64 a5, U64 a6, U64 a7, double d8, double d9) {
  typedef U64 (MS *F)(U64,U64,U64,U64,U64,U64,U64,U64,double,double);
  return ((F)(UP)fn)(a0,a1,a2,a3,a4,a5,a6,a7,d8,d9);
}
typedef void *(MS *w64_reopen_fn)(void *, U32, U32, U32);
typedef void *(MS *w64_findfirst_fn)(const void *, void *);
int32_t w64_check_invalid_handles(void) {
  w64_reopen_fn r = (w64_reopen_fn)w64_def_imp("ReOpenFile");
  w64_findfirst_fn f = (w64_findfirst_fn)w64_def_imp("FindFirstFileW");
  if (!r || !f) return 0;
  return ((U64)(UP)r(NULL, 0, 0, 0) == ~0ULL && (U64)(UP)f(NULL, NULL) == ~0ULL) ? 1 : 0;
}
