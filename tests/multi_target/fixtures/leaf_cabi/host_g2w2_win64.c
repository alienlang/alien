/* tests/multi_target/fixtures/leaf_cabi/host_g2w2_win64.c
 * Live Win64 COFF ms_abi parity host for pc_g2w2.aln (built with --win64-leaf-tier2).
 * Proves zero TlsGetValue calls & LastError preservation on all 12 promoted fast paths,
 * independent Tier-2 R8ncro bailouts with recovery, and exact results on 5 Tier-0 negative controls.
 * Usage: host_g2w2_win64 <path/to/g2w2_win64.obj>. Prints "G2W2_WIN64_OK" on success. */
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
#define CHECK(x) do { if (!(x)) { fprintf(stderr, "G2W2_WIN64_FAIL line %d: %s\n", __LINE__, #x); return __LINE__; } } while (0)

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
static MS void *shim_GetCommandLineA(void) { return (void *)"host_g2w2_win64"; }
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
  c->base = mmap(NULL, c->map_sz, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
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
  free(saddr); return 0;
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

typedef int64_t (MS *FnInit)(void);
typedef int64_t (MS *FnPI)(void *, int64_t);
typedef int64_t (MS *FnI)(int64_t);
typedef uint64_t (MS *FnUI)(int64_t);
typedef int64_t (MS *FnPIPI)(void *, int64_t, void *, int64_t);
typedef int64_t (MS *FnPPUU)(void *, void *, uint64_t, uint64_t);
typedef int64_t (MS *FnP)(void *);
typedef int64_t (MS *FnPUP)(void *, uint64_t, void *);
typedef int64_t (MS *FnI32)(int32_t);

#define FAST0() int64_t t0_ = g_tlsget_calls; t_last_err = 0x5150BEEFu
#define FAST1() CHECK(g_tlsget_calls == t0_ && t_last_err == 0x5150BEEFu)
#define BAIL0() int64_t b0_ = g_tlsget_calls
#define BAIL1() CHECK(g_tlsget_calls > b0_)

static uint16_t rd16_le(const uint8_t *p) { uint16_t v; memcpy(&v, p, 2); return v; }
static uint32_t rd32_le(const uint8_t *p) { uint32_t v; memcpy(&v, p, 4); return v; }
static uint64_t rd64_le(const uint8_t *p) { uint64_t v; memcpy(&v, p, 8); return v; }
static uint64_t rotl64(uint64_t x, int r) { return (x << r) | (x >> (64 - r)); }

static int64_t ref_loop2(const uint8_t *p, int64_t n) {
  const uint64_t P1 = 11400714785074694791ULL, P2 = 14029467366897019727ULL;
  uint64_t v1 = 19, v2 = 37;
  for (int64_t i = 0; i + 16 <= n; i += 16) {
    v1 = rotl64(v1 + rd64_le(p + i) * P2, 31) * P1;
    v2 = rotl64(v2 + rd64_le(p + i + 8) * P2, 31) * P1;
  }
  return (int64_t)((v1 ^ v2) & 0xFFFFFFFFULL);
}
static int64_t ref_loop4(const uint8_t *p, int64_t n) {
  const uint64_t P1 = 11400714785074694791ULL, P2 = 14029467366897019727ULL;
  uint64_t v1 = 19, v2 = 37, v3 = 53, v4 = 71;
  for (int64_t i = 0; i + 32 <= n; i += 32) {
    v1 = rotl64(v1 + rd64_le(p + i) * P2, 31) * P1;
    v2 = rotl64(v2 + rd64_le(p + i + 8) * P2, 31) * P1;
    v3 = rotl64(v3 + rd64_le(p + i + 16) * P2, 31) * P1;
    v4 = rotl64(v4 + rd64_le(p + i + 24) * P2, 31) * P1;
  }
  return (int64_t)(((v1 ^ v2) ^ (v3 ^ v4)) & 0xFFFFFFFFULL);
}
static int64_t ref_u8_u32(const uint8_t *buf, int64_t idx) {
  uint8_t tmp[64];
  for (int i = 0; i < 16; i++) {
    uint32_t w = rd32_le(buf + i * 4) ^ (uint32_t)(i + 17);
    tmp[i * 4 + 0] = (uint8_t)w; tmp[i * 4 + 1] = (uint8_t)(w >> 8);
    tmp[i * 4 + 2] = (uint8_t)(w >> 16); tmp[i * 4 + 3] = (uint8_t)(w >> 24);
  }
  tmp[idx] = 0xAA; tmp[idx + 1] = 0xAA; tmp[idx + 2] = 0xAA; tmp[idx + 3] = 0xAA;
  tmp[4] = 0xAA; tmp[5] = 0xAA;
  int64_t ref = (int64_t)rd16_le(tmp + idx);
  for (int i = 0; i < 16; i++) ref += (int64_t)rd32_le(tmp + i * 4);
  return ref;
}
static int64_t ref_fnv(const uint8_t *p, int64_t n) {
  uint64_t acc = 14695981039346656037ULL;
  for (int64_t i = 0; i < n; i++) acc = (acc ^ p[i]) * 1099511628211ULL;
  return (int64_t)(acc & 0xFFFFFFFFULL);
}

int main(int argc, char **argv) {
  CHECK(argc == 2);
  CoffImg img; CHECK(coff_load(&img, argv[1]) == 0);
  FnInit init = (FnInit)coff_find(&img, "alien_lib_init"); CHECK(init != NULL);
  CHECK(init() == 0);

  FnPI f_dyn   = (FnPI)coff_find(&img, "g2w2_r3_dyn_off");
  FnPI f_l2    = (FnPI)coff_find(&img, "g2w2_r3_loop2");
  FnPI f_l4    = (FnPI)coff_find(&img, "g2w2_r3_loop4");
  FnPI f_u32   = (FnPI)coff_find(&img, "g2w2_r5a_u8_u32");
  FnPI f_ro16  = (FnPI)coff_find(&img, "g2w2_ro_u16_u32");
  FnI  f_ro64  = (FnI)coff_find(&img, "g2w2_ro_u64_off");
  FnPI f_fnv   = (FnPI)coff_find(&img, "g2w2_u64_lit_seed");
  FnUI f_uret  = (FnUI)coff_find(&img, "g2w2_u64_lit_ret");
  FnPIPI f_dup = (FnPIPI)coff_find(&img, "g2w2_dup_loop");
  FnPPUU f_mp  = (FnPPUU)coff_find(&img, "g2w2_multi_ptr_u64");
  FnPI f_hdr   = (FnPI)coff_find(&img, "g2w2_r8ncro_hdr");
  FnPI f_pl    = (FnPI)coff_find(&img, "g2w2_r8ncro_post_loop");
  FnP  f_n1    = (FnP)coff_find(&img, "g2w2_neg_scalar_ffi_fb");
  FnPUP f_n2   = (FnPUP)coff_find(&img, "g2w2_neg_dead_load_bail");
  FnPI f_n3    = (FnPI)coff_find(&img, "g2w2_neg_write_then_bail");
  FnI32 f_n4   = (FnI32)coff_find(&img, "g2w2_neg_r5a_u32_oob");
  FnP  f_n5    = (FnP)coff_find(&img, "g2w2_neg_hdr_dom_ffi");
  CHECK(f_dyn && f_l2 && f_l4 && f_u32 && f_ro16 && f_ro64 && f_fnv && f_uret &&
        f_dup && f_mp && f_hdr && f_pl && f_n1 && f_n2 && f_n3 && f_n4 && f_n5);

  uint8_t buf[320]; for (int i = 0; i < 320; i++) buf[i] = (uint8_t)(i * 73 + 29);
  uint8_t wbuf[16] = { 0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88, 0xEF, 0xCD, 0xAB, 0x89, 0x67, 0x45, 0x23, 0xFE };
  uint8_t fast_hdr[8] = { 24, 1, 2, 3, 4, 5, 6, 7 };
  uint8_t slow_hdr[8] = { 99, 1, 2, 3, 4, 5, 6, 7 };
  uint8_t zbuf[16]; memset(zbuf, 10, 16);
  uint8_t tbuf[8] = { 200, 200, 200, 177, 0, 0, 0, 0 };
  const uint8_t *hex = (const uint8_t *)"0123456789abcdef0123456789abcdef";
  const uint8_t *tbl_hi = (const uint8_t *)"zyxwvutsrqponmlkjihgfedcba987654ZYXWVUTSRQPONMLKJIHGFEDCBA3210#$";
  int64_t exp_ro16 = (int64_t)(rd32_le(hex + ((buf[0] & 7) << 2)) ^ rd16_le(hex + ((buf[0] & 15) << 1)));
  uint64_t u_hi = rd64_le(tbl_hi + 16 + 2 * 8);
  int64_t exp_ro64 = (int64_t)(((u_hi ^ (u_hi >> 32)) ^ (uint64_t)rd32_le(tbl_hi + 8 + 2 * 4)) & 0xFFFFFFFFULL);

  /* All 12 promoted fast paths must match exact C reference with ZERO TlsGetValue calls and preserve LastError. */
  { FAST0(); CHECK(f_dyn(wbuf, 16) == (int64_t)0x89ABCDEFULL); FAST1(); }
  { FAST0(); CHECK(f_l2(buf, 256) == ref_loop2(buf, 256)); FAST1(); }
  { FAST0(); CHECK(f_l4(buf, 320) == ref_loop4(buf, 320)); FAST1(); }
  { FAST0(); CHECK(f_u32(buf, 12) == ref_u8_u32(buf, 12)); FAST1(); }
  { FAST0(); CHECK(f_ro16(buf, 1) == exp_ro16); FAST1(); }
  { FAST0(); CHECK(f_ro64(2) == exp_ro64); FAST1(); }
  { FAST0(); CHECK(f_fnv(buf, 64) == ref_fnv(buf, 64)); FAST1(); }
  { FAST0(); CHECK(f_uret(0) == 14695981039346656037ULL && f_uret(1) == 11400714785074694791ULL); FAST1(); }
  { FAST0(); CHECK(f_dup(zbuf, 16, zbuf, 8) == 240); FAST1(); }
  { FAST0(); CHECK(f_mp(zbuf, zbuf + 1, 100, 200) == 320); FAST1(); }
  { FAST0(); CHECK(f_hdr(fast_hdr, 8) == 100 + 0x18010203); FAST1(); }
  { FAST0(); CHECK(f_pl(zbuf, 16) == 160); FAST1(); }

  /* Coalesced multi-u64 (>>60) and multi-ptr56 (>>56) high-byte entry guards must bail cleanly to slow path. */
  { BAIL0(); CHECK(f_mp(zbuf, zbuf + 1, (1ULL << 60), 1) == -1); BAIL1(); }
  { BAIL0(); CHECK(f_mp(zbuf, zbuf + 1, 1, (1ULL << 60)) == -1); BAIL1(); }
  const uint8_t *hi_p = (const uint8_t *)((uintptr_t)zbuf | (1ULL << 56));
  { BAIL0(); CHECK(f_mp(hi_p, zbuf + 1, 1, 2) == -1); BAIL1(); }
  { BAIL0(); CHECK(f_mp(zbuf, hi_p, 1, 2) == -1); BAIL1(); }
  { FAST0(); CHECK(f_mp(zbuf, zbuf + 1, 100, 200) == 320); FAST1(); }

  /* Independent Tier-2 R8ncro bailouts + 0-TLS fast recovery on BOTH exports. */
  { BAIL0(); CHECK(f_hdr(slow_hdr, 8) == 1008); BAIL1(); }
  { FAST0(); CHECK(f_hdr(fast_hdr, 8) == 100 + 0x18010203); FAST1(); }
  { BAIL0(); CHECK(f_pl(tbuf, 8) == 1008); BAIL1(); }
  { FAST0(); CHECK(f_pl(zbuf, 16) == 160); FAST1(); }

  /* Tier-0 negative controls. */
  int64_t cin = 42, cout = 0;
  CHECK(f_n1(&cin) == 42);
  CHECK(f_n2(zbuf, 100, &cout) == 0 && cout == 110);
  int32_t wcell = 0;
  CHECK(f_n3(&wcell, 7) == 7 && wcell == 7);
  uint8_t wbuf42[48]; memset(wbuf42, 0, sizeof(wbuf42));
  CHECK(f_n3(wbuf42, 42) == 1042 && rd32_le(wbuf42) == 42);
  CHECK(f_n4(5) == -77);
  uint8_t hdom[16] = { 1, 0, 0, 0, 0, 0, 0, 0, 99, 0, 0, 0, 0, 0, 0, 0 };
  CHECK(f_n5(hdom) == 99);
  hdom[0] = 0;
  CHECK(f_n5(hdom) == -1);

  puts("G2W2_WIN64_OK");
  return 0;
}
