/* tests/multi_target/fixtures/leaf_cabi/host_g2w3_win64.c
 * Live Win64 COFF ms_abi parity host for pc_g2w3.aln (built with --win64-leaf-tier2).
 * Proves zero TlsGetValue calls & LastError preservation on all 11 promoted fast paths
 * (R18cse ptr4, Rule (g) guarded two-ptr loops, l.cvt.i64.f64 & >2^53 rounding, 9-arg dead/mixed/live9
 * Tier-2, 6-arg / 4-arg / mixed-FP coalesced signed 61-bit i64 guards), real Tier-2 bailouts, exact
 * 61-bit boundary sweeps, and 2 Tier-0 negative controls. */
#define _GNU_SOURCE
#include <pthread.h>
#include <sched.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

#define MS __attribute__((ms_abi, force_align_arg_pointer))
#define CHECK(x) do { if (!(x)) { fprintf(stderr, "G2W3_WIN64_FAIL line %d: %s\n", __LINE__, #x); return __LINE__; } } while (0)

#pragma pack(push, 1)
typedef struct { uint16_t machine, nsec; uint32_t ts, symptr, nsym; uint16_t optsz, ch; } CoffHdr;
typedef struct { char name[8]; uint32_t vsize, vaddr, rawsz, rawptr, relptr, lnptr; uint16_t nrel, nln; uint32_t ch; } CoffSec;
typedef struct { union { char sname[8]; struct { uint32_t zero, off; } l; } n; uint32_t value; int16_t sec; uint16_t type; uint8_t cls, naux; } CoffSym;
typedef struct { uint32_t va, sym; uint16_t type; } CoffRel;
#pragma pack(pop)

typedef struct {
  uint8_t *file; CoffHdr *h; CoffSec *secs; CoffSym *syms; char *strtab; size_t strtab_sz;
  uint8_t *base; size_t map_sz; uint64_t secbase[64]; size_t secsz[64]; uint8_t *thunks; int nthunk;
} CoffImg;

static const char *coff_symname(const CoffImg *c, const CoffSym *s, char buf[9]) {
  if (s->n.l.zero == 0) {
    if (s->n.l.off < 4 || (size_t)s->n.l.off >= c->strtab_sz) return "";
    return c->strtab + s->n.l.off;
  }
  memcpy(buf, s->n.sname, 8); buf[8] = '\0'; return buf;
}
static int coff_skip_sec(const CoffSec *s) {
  return !strncmp(s->name, ".pdata", 8) || !strncmp(s->name, ".xdata", 8) ||
         !strncmp(s->name, ".alienlf", 8) || !strncmp(s->name, ".debug", 6);
}

static __thread uint32_t t_last_err;
static volatile int64_t g_tlsget_calls;
static MS uint32_t shim_GetLastError(void) { return t_last_err; }
static MS void shim_SetLastError(uint32_t e) { t_last_err = e; }
static MS uint32_t shim_TlsAlloc(void) { pthread_key_t k; return pthread_key_create(&k, NULL) == 0 ? (uint32_t)k : 0xffffffffu; }
static MS int shim_TlsFree(uint32_t k) { return pthread_key_delete((pthread_key_t)k) == 0; }
static MS void *shim_TlsGetValue(uint32_t k) { __atomic_add_fetch(&g_tlsget_calls, 1, __ATOMIC_RELAXED); void *v = pthread_getspecific((pthread_key_t)k); t_last_err = 0; return v; }
static MS int shim_TlsSetValue(uint32_t k, void *v) { return pthread_setspecific((pthread_key_t)k, v) == 0; }
static MS void shim_AcquireSRWLockExclusive(uintptr_t *l) { while (__atomic_exchange_n(l, 1, __ATOMIC_ACQUIRE)) sched_yield(); }
static MS void shim_ReleaseSRWLockExclusive(uintptr_t *l) { __atomic_store_n(l, 0, __ATOMIC_RELEASE); }
static MS int shim_SleepConditionVariableSRW(void *cv, uintptr_t *l, uint32_t ms, uint32_t fl) { (void)cv;(void)ms;(void)fl; shim_ReleaseSRWLockExclusive(l); usleep(50); shim_AcquireSRWLockExclusive(l); return 1; }
static MS void shim_WakeAllConditionVariable(void *cv) { (void)cv; }
static MS int shim_CloseHandle(void *h) { (void)h; return 1; }
static MS void *shim_CreateFileA(const char *n, uint32_t a, uint32_t s, void *sa, uint32_t c, uint32_t f, void *t) { (void)n;(void)a;(void)s;(void)sa;(void)c;(void)f;(void)t; t_last_err = 2; return (void *)(intptr_t)-1; }
static MS int shim_ReadFile(void *h, void *b, uint32_t n, uint32_t *got, void *ov) { (void)h;(void)b;(void)n;(void)ov; if (got) *got = 0; return 1; }
static MS int shim_WriteFile(void *h, const void *b, uint32_t n, uint32_t *put, void *ov) { (void)ov; int fd = (h == (void *)2) ? 2 : 1; ssize_t r = write(fd, b, n); if (put) *put = r > 0 ? (uint32_t)r : 0; return r >= 0; }
static MS void *shim_GetStdHandle(uint32_t id) { return (id == (uint32_t)-12) ? (void *)2 : (void *)1; }
static MS void *shim_VirtualAlloc(void *addr, size_t sz, uint32_t type, uint32_t prot) {
  (void)addr; (void)type; (void)prot;
  void *p = mmap(NULL, sz, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  return p == MAP_FAILED ? NULL : p;
}
static MS int shim_VirtualFree(void *addr, size_t sz, uint32_t type) { (void)type; return sz ? munmap(addr, sz) == 0 : 1; }
static MS void shim_ExitProcess(uint32_t code) { exit((int)code); }
static MS int shim_QueryPerformanceCounter(int64_t *out) { struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts); *out = (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec; return 1; }
static MS int shim_QueryPerformanceFrequency(int64_t *out) { *out = 1000000000LL; return 1; }
static MS void shim_GetSystemTimeAsFileTime(uint64_t *out) { struct timespec ts; clock_gettime(CLOCK_REALTIME, &ts); *out = ((uint64_t)ts.tv_sec + 11644473600ULL) * 10000000ULL + (uint64_t)ts.tv_nsec / 100ULL; }
static MS uint32_t shim_GetCurrentProcessId(void) { return (uint32_t)getpid(); }
static MS uint32_t shim_GetCurrentThreadId(void) { return (uint32_t)syscall(SYS_gettid); }
static MS void shim_Sleep(uint32_t ms) { usleep((useconds_t)ms * 1000u); }
static MS int shim_SwitchToThread(void) { sched_yield(); return 1; }
static MS uint32_t shim_GetFileAttributesA(const char *p) { (void)p; return 0xffffffffu; }
static MS int shim_CreateDirectoryA(const char *p, void *sa) { (void)p;(void)sa; return 0; }
static MS int shim_DeleteFileA(const char *p) { (void)p; return 0; }
static MS int shim_RemoveDirectoryA(const char *p) { (void)p; return 0; }
static MS uint32_t shim_GetEnvironmentVariableA(const char *n, char *b, uint32_t sz) { (void)n;(void)b;(void)sz; return 0; }
static MS int shim_GetFileSizeEx(void *h, int64_t *sz) { (void)h; if (sz) *sz = 0; return 0; }
static MS int shim_SetFilePointerEx(void *h, int64_t d, int64_t *n, uint32_t m) { (void)h;(void)d;(void)n;(void)m; return 0; }
static MS uint32_t shim_GetTempPathA(uint32_t n, char *b) { if (n > 5) { memcpy(b, "/tmp/", 6); return 5; } return 0; }
static MS void *shim_CreateThread(void *sa, size_t ss, void *fn, void *arg, uint32_t fl, uint32_t *tid) { (void)sa;(void)ss;(void)fn;(void)arg;(void)fl;(void)tid; return NULL; }
static MS uint32_t shim_WaitForSingleObject(void *h, uint32_t ms) { (void)h;(void)ms; return 0; }
static MS int shim_FlushFileBuffers(void *h) { (void)h; return 1; }
static MS int shim_CreatePipe(void **r, void **w, void *sa, uint32_t sz) { (void)r;(void)w;(void)sa;(void)sz; return 0; }
static MS int shim_CreateProcessA(void *a,void *b,void *c,void *d,int e,uint32_t f,void *g,void *h,void *i,void *j) { (void)a;(void)b;(void)c;(void)d;(void)e;(void)f;(void)g;(void)h;(void)i;(void)j; return 0; }
static MS int shim_GetExitCodeProcess(void *h, uint32_t *c) { (void)h; if (c) *c = 0; return 1; }
static MS int shim_SetHandleInformation(void *h, uint32_t m, uint32_t f) { (void)h;(void)m;(void)f; return 1; }
static MS void *shim_GetCommandLineA(void) { return (void *)"host_g2w3_win64"; }
static MS void *shim_LoadLibraryA(const char *n) { (void)n; return NULL; }
static MS void *shim_GetProcAddress(void *m, const char *n) { (void)m;(void)n; return NULL; }
static MS int shim_FreeLibrary(void *m) { (void)m; return 1; }
static MS void shim_chkstk(void) {}
static MS int shim_closesocket(uintptr_t s) { (void)s; return 0; }
static MS void shim_GetCurrentThreadStackLimits(uintptr_t *lo, uintptr_t *hi) { uintptr_t sp = (uintptr_t)&lo; *lo = sp - (1u << 20); *hi = sp + 65536u; }
static MS int shim_WSAPoll(void *f, unsigned long n, int t) { (void)f;(void)n;(void)t; return 0; }
static MS int shim_WSAGetLastError(void) { return 0; }
static MS int shim_sendto(uintptr_t s, const void *b, int l, int fl, const void *to, int tl) { (void)s;(void)b;(void)l;(void)fl;(void)to;(void)tl; return -1; }

typedef struct { const char *name; void *fn; } Imp;
static const Imp g_imports[] = {
  {"GetLastError", shim_GetLastError}, {"SetLastError", shim_SetLastError},
  {"TlsAlloc", shim_TlsAlloc}, {"TlsFree", shim_TlsFree}, {"TlsGetValue", shim_TlsGetValue}, {"TlsSetValue", shim_TlsSetValue},
  {"AcquireSRWLockExclusive", shim_AcquireSRWLockExclusive}, {"ReleaseSRWLockExclusive", shim_ReleaseSRWLockExclusive},
  {"SleepConditionVariableSRW", shim_SleepConditionVariableSRW}, {"WakeAllConditionVariable", shim_WakeAllConditionVariable},
  {"CloseHandle", shim_CloseHandle}, {"CreateFileA", shim_CreateFileA}, {"ReadFile", shim_ReadFile}, {"WriteFile", shim_WriteFile},
  {"GetStdHandle", shim_GetStdHandle}, {"VirtualAlloc", shim_VirtualAlloc}, {"VirtualFree", shim_VirtualFree},
  {"ExitProcess", shim_ExitProcess}, {"QueryPerformanceCounter", shim_QueryPerformanceCounter},
  {"QueryPerformanceFrequency", shim_QueryPerformanceFrequency}, {"GetSystemTimeAsFileTime", shim_GetSystemTimeAsFileTime},
  {"GetCurrentProcessId", shim_GetCurrentProcessId}, {"GetCurrentThreadId", shim_GetCurrentThreadId},
  {"Sleep", shim_Sleep}, {"SwitchToThread", shim_SwitchToThread}, {"GetFileAttributesA", shim_GetFileAttributesA},
  {"CreateDirectoryA", shim_CreateDirectoryA}, {"DeleteFileA", shim_DeleteFileA}, {"RemoveDirectoryA", shim_RemoveDirectoryA},
  {"GetEnvironmentVariableA", shim_GetEnvironmentVariableA}, {"GetFileSizeEx", shim_GetFileSizeEx},
  {"SetFilePointerEx", shim_SetFilePointerEx}, {"GetTempPathA", shim_GetTempPathA},
  {"CreateThread", shim_CreateThread}, {"WaitForSingleObject", shim_WaitForSingleObject},
  {"FlushFileBuffers", shim_FlushFileBuffers}, {"CreatePipe", shim_CreatePipe}, {"CreateProcessA", shim_CreateProcessA},
  {"GetExitCodeProcess", shim_GetExitCodeProcess}, {"SetHandleInformation", shim_SetHandleInformation},
  {"GetCommandLineA", shim_GetCommandLineA}, {"LoadLibraryA", shim_LoadLibraryA},
  {"GetProcAddress", shim_GetProcAddress}, {"FreeLibrary", shim_FreeLibrary},
  {"__chkstk", shim_chkstk}, {"closesocket", shim_closesocket},
  {"GetCurrentThreadStackLimits", shim_GetCurrentThreadStackLimits},
  {"WSAPoll", shim_WSAPoll}, {"WSAGetLastError", shim_WSAGetLastError}, {"sendto", shim_sendto}, {NULL, NULL}
};

static uint64_t coff_thunk(CoffImg *c, void *fn) {
  uint8_t *t = c->thunks + (size_t)c->nthunk * 16; c->nthunk++;
  uint64_t addr = (uint64_t)(uintptr_t)fn;
  t[0] = 0x49; t[1] = 0xbb; memcpy(t + 2, &addr, 8); t[10] = 0x41; t[11] = 0xff; t[12] = 0xe3;
  return (uint64_t)(uintptr_t)t;
}
static int coff_load(CoffImg *c, const char *path) {
  memset(c, 0, sizeof(*c));
  FILE *f = fopen(path, "rb"); CHECK(f != NULL);
  CHECK(fseek(f, 0, SEEK_END) == 0); long sz = ftell(f); CHECK(sz > (long)sizeof(CoffHdr));
  size_t fsz = (size_t)sz;
  CHECK(fseek(f, 0, SEEK_SET) == 0);
  c->file = malloc(fsz); CHECK(c->file != NULL);
  CHECK(fread(c->file, 1, fsz, f) == fsz); fclose(f);
  c->h = (CoffHdr *)c->file; CHECK(c->h->machine == 0x8664 && c->h->nsec < 64);
  size_t sec_off = sizeof(CoffHdr) + (size_t)c->h->optsz;
  CHECK(sec_off <= fsz && (size_t)c->h->nsec * sizeof(CoffSec) <= fsz - sec_off);
  CHECK((size_t)c->h->symptr <= fsz && (size_t)c->h->nsym * sizeof(CoffSym) <= fsz - (size_t)c->h->symptr);
  c->secs = (CoffSec *)(c->file + sec_off);
  c->syms = (CoffSym *)(c->file + c->h->symptr);
  size_t str_off = (size_t)c->h->symptr + (size_t)c->h->nsym * sizeof(CoffSym);
  CHECK(str_off + 4 <= fsz);
  uint32_t stlen = 0; memcpy(&stlen, c->file + str_off, 4);
  CHECK(stlen >= 4 && (size_t)stlen <= fsz - str_off);
  c->strtab = (char *)(c->file + str_off);
  c->strtab_sz = (size_t)stlen;
  CHECK(c->strtab_sz == 4 || c->strtab[c->strtab_sz - 1] == '\0');
  size_t off = 0;
  for (uint16_t i = 0; i < c->h->nsec; i++) {
    if (coff_skip_sec(&c->secs[i])) continue;
    if (c->secs[i].rawptr && c->secs[i].rawsz)
      CHECK((size_t)c->secs[i].rawptr <= fsz && (size_t)c->secs[i].rawsz <= fsz - (size_t)c->secs[i].rawptr);
    if (c->secs[i].nrel)
      CHECK((size_t)c->secs[i].relptr <= fsz && (size_t)c->secs[i].nrel * sizeof(CoffRel) <= fsz - (size_t)c->secs[i].relptr);
    off = (off + 4095) & ~4095UL;
    size_t ssz = c->secs[i].rawsz ? c->secs[i].rawsz : c->secs[i].vsize;
    off += ssz ? ssz : 64;
  }
  off = (off + 4095) & ~4095UL; size_t thunk_off = off; off += 4096;
  c->map_sz = off;
  c->base = mmap(NULL, c->map_sz, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  CHECK(c->base != MAP_FAILED);
  c->thunks = c->base + thunk_off;
  off = 0;
  for (uint16_t i = 0; i < c->h->nsec; i++) {
    if (coff_skip_sec(&c->secs[i])) continue;
    off = (off + 4095) & ~4095UL;
    size_t ssz = c->secs[i].rawsz ? c->secs[i].rawsz : c->secs[i].vsize;
    size_t msz = ssz ? ssz : 64;
    c->secbase[i] = (uint64_t)(uintptr_t)(c->base + off);
    c->secsz[i] = msz;
    if (c->secs[i].rawptr && c->secs[i].rawsz) memcpy(c->base + off, c->file + c->secs[i].rawptr, c->secs[i].rawsz);
    off += msz;
  }
  uint64_t *saddr = calloc(c->h->nsym, sizeof(uint64_t)); CHECK(saddr != NULL);
  for (uint32_t i = 0; i < c->h->nsym; i++) {
    CoffSym *s = &c->syms[i]; char nb[9]; const char *nm = coff_symname(c, s, nb);
    if (s->sec > 0 && s->sec <= c->h->nsec) {
      if (c->secbase[s->sec - 1]) {
        CHECK((size_t)s->value <= c->secsz[s->sec - 1]);
        saddr[i] = c->secbase[s->sec - 1] + s->value;
      }
    } else if (s->sec == 0 && s->cls == 2) {
      const char *imp = strncmp(nm, "__imp_", 6) == 0 ? nm + 6 : nm;
      void *fn = NULL;
      for (int k = 0; g_imports[k].name; k++) if (!strcmp(imp, g_imports[k].name)) { fn = g_imports[k].fn; break; }
      if (!fn) { fprintf(stderr, "unresolved Win64 import: %s\n", nm); free(saddr); return __LINE__; }
      CHECK((size_t)c->nthunk * 16 + 16 <= 4096);
      if (strncmp(nm, "__imp_", 6) == 0) {
        uint64_t *slot = (uint64_t *)(c->thunks + (size_t)c->nthunk * 16); c->nthunk++;
        *slot = (uint64_t)(uintptr_t)fn; saddr[i] = (uint64_t)(uintptr_t)slot;
      } else saddr[i] = coff_thunk(c, fn);
    }
    CHECK((size_t)s->naux < c->h->nsym - i);
    i += s->naux;
  }
  for (uint16_t i = 0; i < c->h->nsec; i++) {
    if (coff_skip_sec(&c->secs[i]) || !c->secs[i].nrel) continue;
    CoffRel *rs = (CoffRel *)(c->file + c->secs[i].relptr);
    for (uint16_t k = 0; k < c->secs[i].nrel; k++) {
      CHECK(rs[k].sym < c->h->nsym);
      size_t pw = (rs[k].type == 1) ? 8 : (rs[k].type == 4) ? 4 : 0;
      CHECK(pw != 0 && (size_t)rs[k].va <= c->secsz[i] && pw <= c->secsz[i] - (size_t)rs[k].va);
      uint8_t *p = (uint8_t *)(uintptr_t)(c->secbase[i] + rs[k].va);
      uint64_t target = saddr[rs[k].sym]; CHECK(target != 0);
      if (rs[k].type == 1) { int64_t add; memcpy(&add, p, 8); uint64_t v = target + (uint64_t)add; memcpy(p, &v, 8); }
      else {
        int32_t add; memcpy(&add, p, 4);
        int64_t d = (int64_t)target + add - (int64_t)(uintptr_t)(p + 4);
        CHECK(d >= INT32_MIN && d <= INT32_MAX);
        int32_t d32 = (int32_t)d; memcpy(p, &d32, 4);
      }
    }
  }
  free(saddr);
  for (uint16_t i = 0; i < c->h->nsec; i++) {
    if (!c->secbase[i]) continue;
    size_t psz = (c->secsz[i] + 4095) & ~4095UL;
    int prot = (c->secs[i].ch & 0x20000000u) ? (PROT_READ | PROT_EXEC)
             : (c->secs[i].ch & 0x80000000u) ? (PROT_READ | PROT_WRITE) : PROT_READ;
    CHECK(mprotect((void *)(uintptr_t)c->secbase[i], psz, prot) == 0);
  }
  CHECK(mprotect(c->thunks, 4096, PROT_READ | PROT_EXEC) == 0);
  return 0;
}
static void *coff_find(const CoffImg *c, const char *name) {
  for (uint32_t i = 0; i < c->h->nsym; i++) {
    CoffSym *s = &c->syms[i]; char nb[9];
    if (s->sec > 0 && s->sec <= c->h->nsec && c->secbase[s->sec - 1]) {
      const CoffSec *sc = &c->secs[s->sec - 1];
      if ((sc->ch & 0x20000000u) && sc->rawptr && sc->rawsz &&
          (size_t)s->value < (size_t)sc->rawsz && !strcmp(coff_symname(c, s, nb), name))
        return (void *)(uintptr_t)(c->secbase[s->sec - 1] + s->value);
    }
    if ((size_t)s->naux >= c->h->nsym - i) break;
    i += s->naux;
  }
  return NULL;
}

typedef int32_t (MS *FnInit)(void);
typedef int64_t (MS *FnPI)(const void *, int64_t);
typedef int64_t (MS *FnI)(int64_t);
typedef int64_t (MS *FnII)(int64_t, int64_t);
typedef int64_t (MS *Fn9A)(const void *, int64_t, const void *, int64_t, int64_t, int64_t, const void *, int64_t, const void *);
typedef int64_t (MS *Fn9B)(const void *, int64_t, const void *, int64_t, int64_t, int64_t, int64_t, int64_t, const void *);
typedef int64_t (MS *Fn9C)(const void *, int64_t, const void *, int64_t, int64_t, int64_t, const void *, int64_t, int64_t);
typedef int64_t (MS *Fn6I)(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
typedef int64_t (MS *Fn4I)(int64_t, int64_t, int64_t, int64_t);
typedef int64_t (MS *FnMix)(double, int64_t, double, int64_t);
typedef int64_t (MS *FnDP)(double, const void *);

static int64_t ref_ptr_sum(const int64_t *arr, int64_t n) {
  int64_t n4 = n & ~3LL; uint64_t acc = 0;
  for (int64_t i = 0; i < n4; i += 4) acc += (uint64_t)arr[i] + (uint64_t)arr[i+1] + (uint64_t)arr[i+2] + (uint64_t)arr[i+3];
  return (int64_t)(acc & 0x0FFFFFFFFFFFFFFFULL);
}

int main(int argc, char **argv) {
  CHECK(argc == 2);
  CoffImg img; CHECK(coff_load(&img, argv[1]) == 0);
  FnInit init = (FnInit)coff_find(&img, "alien_lib_init");
  FnInit detach = (FnInit)coff_find(&img, "alien_lib_thread_detach");
  FnInit shut = (FnInit)coff_find(&img, "alien_lib_shutdown");
  FnPI f_ptr4 = (FnPI)coff_find(&img, "g2w3_ptr4_sum");
  FnPI f_two  = (FnPI)coff_find(&img, "g2w3_two_ptr_sum");
  FnPI f_r0   = (FnPI)coff_find(&img, "g2w3_two_ptr_r0");
  FnII f_cvt  = (FnII)coff_find(&img, "g2w3_f64_to_i64");
  FnI  f_p53  = (FnI)coff_find(&img,  "g2w3_f64_near_p53");
  Fn9A f_9a   = (Fn9A)coff_find(&img, "g2w3_nine_arg_t2");
  Fn9B f_9b   = (Fn9B)coff_find(&img, "g2w3_nine_arg_used_t2");
  Fn9C f_9c   = (Fn9C)coff_find(&img, "g2w3_nine_arg_live9_t2");
  Fn6I f_6i   = (Fn6I)coff_find(&img, "g2w3_six_i64_coal");
  Fn4I f_4i   = (Fn4I)coff_find(&img, "g2w3_four_i64_w64");
  FnMix f_mix = (FnMix)coff_find(&img, "g2w3_mixed_fp_i64");
  FnDP f_neg1 = (FnDP)coff_find(&img, "g2w3_neg_fp_then_bail");
  FnPI f_neg2 = (FnPI)coff_find(&img, "g2w3_neg_unbounded_ptr");
  CHECK(init && detach && shut && f_ptr4 && f_two && f_r0 && f_cvt && f_p53 && f_9a && f_9b && f_9c && f_6i && f_4i && f_mix && f_neg1 && f_neg2);
  CHECK(init() == 0);

  int64_t arr[64]; for (int i = 0; i < 64; i++) arr[i] = (int64_t)((i + 1) * 10007LL);
  uint8_t ubuf[64]; for (int i = 0; i < 64; i++) ubuf[i] = (uint8_t)(i * 19 + 5);
  int64_t exp64 = ref_ptr_sum(arr, 64);

  #define FAST0() t_last_err = 0x5150BEEFu; int64_t t0_ = g_tlsget_calls
  #define FAST1() CHECK(g_tlsget_calls == t0_ && t_last_err == 0x5150BEEFu)
  #define BAIL0() int64_t b0_ = g_tlsget_calls
  #define BAIL1() CHECK(g_tlsget_calls > b0_)

  { FAST0(); CHECK(f_ptr4(arr, 64) == exp64); FAST1(); }
  { FAST0(); CHECK(f_two(arr, 64) == exp64); FAST1(); }
  { FAST0(); CHECK(f_r0(ubuf, 32) == (int64_t)ubuf[0] + (int64_t)ubuf[16] * 3 + (int64_t)ubuf[8] + (int64_t)ubuf[24] * 3); FAST1(); }
  {
    int64_t q = (int64_t)(4503599627370496.0 / 19.0);
    int64_t s = (int64_t)(19.0 * 2.5 + 0.25);
    FAST0(); CHECK(f_cvt(19, 17) == (q & 1048575) + s + 17); FAST1();
  }
  { FAST0(); CHECK(f_p53(9007199254740995LL) == 9007199254740996LL); FAST1(); }
  { FAST0(); CHECK(f_p53(576460752303423487LL) == 576460752303423489LL); FAST1(); }
  { FAST0(); CHECK(f_9a(ubuf, 4, ubuf + 1, 1, 2, 3, ubuf + 2, 77, ubuf + 3) == (int64_t)ubuf[0] + 4); FAST1(); }
  { FAST0(); CHECK(f_9b(ubuf, 8, ubuf + 1, 1, 2, 3, 100, -15, ubuf + 3) == (int64_t)ubuf[0] + 55); FAST1(); }
  { FAST0(); CHECK(f_9c(ubuf, 6, ubuf + 1, 1, 2, 3, ubuf + 2, 77, -1234) == (int64_t)ubuf[0] + (-1234) * 5); FAST1(); }
  const int64_t lo61 = -(1LL << 60), hi61 = (1LL << 60) - 1;
  { FAST0(); CHECK(f_6i(lo61, hi61, 0, -1, 123, -456) == (0 + 65535 + 0 + 65535 + 123 + (65536 - 456))); FAST1(); }
  { FAST0(); CHECK(f_4i(lo61, hi61, -42, 99) == (0 + 65535 + (65536 - 42) + 99)); FAST1(); }
  { FAST0(); CHECK(f_mix(1.5, lo61, -0.25, hi61) == 7 + 0 + 65535); FAST1(); }
  { FAST0(); CHECK(f_mix(-2.0, 123, 0.5, -456) == 3 + 123 + (65536 - 456)); FAST1(); }

  /* Real Tier-2 bailouts on all three 9-arg dead/mixed/live9-stack leaves */
  { BAIL0(); CHECK(f_9a(ubuf, 32, ubuf + 1, 1, 2, 3, ubuf + 2, 77, ubuf + 3) == 32); BAIL1(); }
  { BAIL0(); CHECK(f_9b(ubuf, 24, ubuf + 1, 1, 2, 3, 10, 20, ubuf + 3) == 24); BAIL1(); }
  { BAIL0(); CHECK(f_9c(ubuf, 28, ubuf + 1, 1, 2, 3, ubuf + 2, 20, -99) == 28); BAIL1(); }

  /* Full 61-bit out-of-range sweeps (`lo61-1`, `hi61+1`, `INT64_MIN`, `INT64_MAX`) on 4-arg and mixed-FP Win64 leaves */
  int64_t oob[] = { lo61 - 1, hi61 + 1, INT64_MIN, INT64_MAX };
  for (size_t e = 0; e < sizeof(oob) / sizeof(oob[0]); e++) {
    int64_t v = oob[e];
    for (int pos = 0; pos < 4; pos++) {
      int64_t xs[4] = { 1, 2, 3, 4 };
      xs[pos] = v;
      { BAIL0(); CHECK(f_4i(xs[0], xs[1], xs[2], xs[3]) == -88); BAIL1(); }
    }
    { BAIL0(); CHECK(f_mix(1.5, v, -0.25, 17) == -66); BAIL1(); }
    { BAIL0(); CHECK(f_mix(1.5, 17, -0.25, v) == -66); BAIL1(); }
  }

  /* Tier-0 negative controls execute through general trampoline */
  { BAIL0(); CHECK(f_neg1(10.0, ubuf) >= 0); BAIL1(); }
  { BAIL0(); CHECK(f_neg2(ubuf, 1) == (int64_t)ubuf[0] * 2); BAIL1(); }

  CHECK(detach() == 0);
  CHECK(shut() == 0);
  printf("G2W3_WIN64_OK\n");
  return 0;
}
