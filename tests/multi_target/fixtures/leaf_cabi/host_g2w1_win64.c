/* tests/multi_target/fixtures/leaf_cabi/host_g2w1_win64.c
 * Live Win64 COFF ms_abi parity host for pc_g2w1.aln (built with --win64-leaf-tier2).
 * Proves zero TlsGetValue calls & LastError preservation on all 17 promoted fast paths,
 * independent Tier-2 cold-error bailouts with recovery, and exact results on 7 Tier-0 negative controls.
 * Usage: host_g2w1_win64 <path/to/g2w1_win64.obj>. Prints "G2W1_WIN64_OK" on success. */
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
#define CHECK(x) do { if (!(x)) { fprintf(stderr, "G2W1_WIN64_FAIL line %d: %s\n", __LINE__, #x); return __LINE__; } } while (0)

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
  int p = ((prot & 0xffu) == 0x40) ? (PROT_READ | PROT_WRITE | PROT_EXEC) : ((prot & 0xffu) == 0x01) ? PROT_NONE : (PROT_READ | PROT_WRITE);
  if (type & 0x2000u) { void *m = mmap(addr, sz, (type & 0x1000u) ? p : PROT_NONE, MAP_PRIVATE | MAP_ANONYMOUS | (addr ? MAP_FIXED_NOREPLACE : 0), -1, 0); return m == MAP_FAILED ? NULL : m; }
  if (type & 0x1000u) return mprotect(addr, sz, p) == 0 ? addr : NULL;
  return NULL;
}
static MS int shim_VirtualFree(void *addr, size_t sz, uint32_t type) { if (type & 0x4000u) { mprotect(addr, sz, PROT_NONE); madvise(addr, sz, MADV_DONTNEED); } return 1; }
static MS int shim_VirtualProtect(void *a, size_t s, uint32_t np, uint32_t *op) { int p = ((np & 0xffu) == 0x40) ? (PROT_READ | PROT_WRITE | PROT_EXEC) : (PROT_READ | PROT_WRITE); if (op) *op = 4; return mprotect(a, s, p) == 0; }
static MS void shim_ExitProcess(uint32_t c) { _exit((int)c); }
static MS uint32_t shim_GetCurrentThreadId(void) { return (uint32_t)syscall(SYS_gettid); }
static MS void shim_GetCurrentThreadStackLimits(uintptr_t *lo, uintptr_t *hi) {
  pthread_attr_t a; void *base = NULL; size_t sz = 0;
  pthread_getattr_np(pthread_self(), &a); pthread_attr_getstack(&a, &base, &sz); pthread_attr_destroy(&a);
  *lo = (uintptr_t)base; *hi = (uintptr_t)base + sz;
}
static MS int shim_GetProcessTimes(void *h, void *a, void *b, void *c, void *d) { (void)h;(void)a;(void)b;(void)c;(void)d; return 0; }
static MS int shim_GetThreadTimes(void *h, void *a, void *b, void *c, void *d) { (void)h;(void)a;(void)b;(void)c;(void)d; return 0; }
static MS void shim_GetSystemTimePreciseAsFileTime(uint64_t *ft) { struct timespec ts; clock_gettime(CLOCK_REALTIME, &ts); *ft = (uint64_t)ts.tv_sec * 10000000ULL + (uint64_t)ts.tv_nsec / 100ULL + 116444736000000000ULL; }
static MS int shim_SetFilePointerEx(void *h, int64_t d, int64_t *n, uint32_t m) { (void)h;(void)d;(void)n;(void)m; return 0; }
static MS int shim_SwitchToThread(void) { sched_yield(); return 1; }
static MS int shim_WSAGetLastError(void) { return 0; }
static MS int shim_WSAPoll(void *a, unsigned long n, int t) { (void)a;(void)n;(void)t; return -1; }
static MS int shim_closesocket(uintptr_t s) { (void)s; return 0; }
static MS int shim_sendto(uintptr_t s, const char *b, int l, int f, const void *to, int tl) { (void)s;(void)b;(void)l;(void)f;(void)to;(void)tl; return -1; }
static MS int shim_QueryPerformanceFrequency(int64_t *f) { *f = 1000000000LL; return 1; }
static MS int shim_QueryPerformanceCounter(int64_t *c) { struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts); *c = (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec; return 1; }
static MS void shim_Sleep(uint32_t ms) { usleep(ms * 1000); }
static MS void *shim_CreateThread(void *a, size_t ss, void *fn, void *p, uint32_t f, uint32_t *id) { (void)a;(void)ss;(void)fn;(void)p;(void)f;(void)id; return NULL; }
static MS uint32_t shim_WaitForSingleObject(void *h, uint32_t ms) { (void)h;(void)ms; return 0; }
static MS void shim_GetSystemInfo(uint8_t *si) { memset(si, 0, 48); uint32_t n = 4; memcpy(si + 32, &n, 4); }
static MS uint32_t shim_GetEnvironmentVariableA(const char *k, char *b, uint32_t n) { (void)k;(void)b;(void)n; return 0; }
static MS int shim_BCryptGenRandom(void *a, uint8_t *b, uint32_t n, uint32_t f) { (void)a;(void)f; for (uint32_t i = 0; i < n; i++) b[i] = (uint8_t)(i * 37 + 13); return 0; }
static MS void shim_chkstk(void) {}

static const struct { const char *name; void *fn; } g_imports[] = {
  {"GetLastError", (void *)shim_GetLastError}, {"SetLastError", (void *)shim_SetLastError},
  {"TlsAlloc", (void *)shim_TlsAlloc}, {"TlsFree", (void *)shim_TlsFree},
  {"TlsGetValue", (void *)shim_TlsGetValue}, {"TlsSetValue", (void *)shim_TlsSetValue},
  {"AcquireSRWLockExclusive", (void *)shim_AcquireSRWLockExclusive}, {"ReleaseSRWLockExclusive", (void *)shim_ReleaseSRWLockExclusive},
  {"SleepConditionVariableSRW", (void *)shim_SleepConditionVariableSRW}, {"WakeAllConditionVariable", (void *)shim_WakeAllConditionVariable},
  {"CloseHandle", (void *)shim_CloseHandle}, {"CreateFileA", (void *)shim_CreateFileA},
  {"ReadFile", (void *)shim_ReadFile}, {"WriteFile", (void *)shim_WriteFile},
  {"GetStdHandle", (void *)shim_GetStdHandle}, {"VirtualAlloc", (void *)shim_VirtualAlloc},
  {"VirtualFree", (void *)shim_VirtualFree}, {"VirtualProtect", (void *)shim_VirtualProtect},
  {"ExitProcess", (void *)shim_ExitProcess}, {"GetCurrentThreadId", (void *)shim_GetCurrentThreadId},
  {"GetCurrentThreadStackLimits", (void *)shim_GetCurrentThreadStackLimits},
  {"GetProcessTimes", (void *)shim_GetProcessTimes}, {"GetThreadTimes", (void *)shim_GetThreadTimes},
  {"GetSystemTimePreciseAsFileTime", (void *)shim_GetSystemTimePreciseAsFileTime},
  {"SetFilePointerEx", (void *)shim_SetFilePointerEx}, {"SwitchToThread", (void *)shim_SwitchToThread},
  {"WSAGetLastError", (void *)shim_WSAGetLastError}, {"WSAPoll", (void *)shim_WSAPoll},
  {"closesocket", (void *)shim_closesocket}, {"sendto", (void *)shim_sendto},
  {"QueryPerformanceFrequency", (void *)shim_QueryPerformanceFrequency}, {"QueryPerformanceCounter", (void *)shim_QueryPerformanceCounter},
  {"Sleep", (void *)shim_Sleep}, {"CreateThread", (void *)shim_CreateThread},
  {"WaitForSingleObject", (void *)shim_WaitForSingleObject}, {"GetSystemInfo", (void *)shim_GetSystemInfo},
  {"GetEnvironmentVariableA", (void *)shim_GetEnvironmentVariableA}, {"BCryptGenRandom", (void *)shim_BCryptGenRandom},
  {"__chkstk", (void *)shim_chkstk}, {NULL, NULL}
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
typedef const char *(MS *FnErr)(void);
typedef int64_t (MS *FnPI)(void *, int64_t);
typedef int64_t (MS *FnI)(int64_t);
typedef int64_t (MS *FnII)(int64_t, int64_t);
typedef int64_t (MS *FnI32)(int32_t);
typedef double  (MS *FnF64)(void *, int64_t);
typedef uint64_t (MS *FnXxhU)(void *, int64_t, uint64_t);
typedef double (MS *FnF64I)(int64_t);
typedef double (MS *FnF64I32)(int32_t);
typedef double (MS *FnF64D)(double);
typedef uint64_t (MS *FnXxhI)(void *, int64_t, int64_t);
typedef int64_t (MS *FnPII)(void *, int64_t, int64_t);
typedef int64_t (MS *FnPIIU)(void *, int64_t, int64_t, uint64_t);
typedef int64_t (MS *FnPIII)(void *, int64_t, int64_t, int64_t);
typedef int64_t (MS *FnPIIPI)(void *, int64_t, int64_t, void *, int64_t);

#define FAST0() int64_t t0_ = g_tlsget_calls; t_last_err = 0x5150BEEFu
#define FAST1() CHECK(g_tlsget_calls == t0_ && t_last_err == 0x5150BEEFu)

int main(int argc, char **argv) {
  CHECK(argc == 2);
  CoffImg img; CHECK(coff_load(&img, argv[1]) == 0);
  FnInit init = (FnInit)coff_find(&img, "alien_lib_init"); CHECK(init != NULL);
  FnErr last_err = (FnErr)coff_find(&img, "alien_last_error"); CHECK(last_err != NULL);
  CHECK(init() == 0);

  FnPI    f_err_ld   = (FnPI)coff_find(&img, "g2_err_post_load");
  FnI     f_lut_err  = (FnI)coff_find(&img, "g2_lut_then_err");
  FnII    f_scr_err  = (FnII)coff_find(&img, "g2_scratch_then_err");
  FnPI    f_scr512   = (FnPI)coff_find(&img, "g2_scratch_512_u8");
  FnI32   f_scr2048  = (FnI32)coff_find(&img, "g2_scratch_2048_i32");
  FnF64   f_scrf64   = (FnF64)coff_find(&img, "g2_scratch_f64");
  FnF64I  f_scrf64nz = (FnF64I)coff_find(&img, "g2_scratch_f64_negzero");
  FnI32   f_two1024  = (FnI32)coff_find(&img, "g2_scratch_two_1024");
  FnXxhU  f_xxhu     = (FnXxhU)coff_find(&img, "g2_xxh64_u64");
  FnXxhI  f_xxhi     = (FnXxhI)coff_find(&img, "g2_xxh64_i64");
  FnPII   f_ws       = (FnPII)coff_find(&img, "g2_skip_json_ws");
  FnPII   f_spec     = (FnPII)coff_find(&img, "g2_find_json_special");
  FnPII   f_span     = (FnPII)coff_find(&img, "g2_span_eq");
  FnPIIU  f_wleb     = (FnPIIU)coff_find(&img, "g2_write_leb128");
  FnPIIPI f_rleb     = (FnPIIPI)coff_find(&img, "g2_read_leb128");
  FnPIII  f_wzz      = (FnPIII)coff_find(&img, "g2_write_zigzag");
  FnPIIPI f_rzz      = (FnPIIPI)coff_find(&img, "g2_read_zigzag");
  FnPI    f_neg_w    = (FnPI)coff_find(&img, "g2_neg_write_then_err");
  FnI     f_neg_2    = (FnI)coff_find(&img, "g2_neg_two_1536");
  FnPIII  f_neg_leb  = (FnPIII)coff_find(&img, "g2_neg_write_leb_i64");
  FnF64I32 f_neg_inex = (FnF64I32)coff_find(&img, "g2_neg_f64_inexact_int");
  FnF64D   f_neg_fp   = (FnF64D)coff_find(&img, "g2_neg_fp_then_err");
  FnI32    f_neg_pop  = (FnI32)coff_find(&img, "g2_neg_popcnt_then_err");
  FnI32    f_neg_call = (FnI32)coff_find(&img, "g2_neg_call_then_err");
  CHECK(f_err_ld && f_lut_err && f_scr_err && f_scr512 && f_scr2048 && f_scrf64 && f_scrf64nz && f_two1024 &&
        f_xxhu && f_xxhi && f_ws && f_spec && f_span && f_wleb && f_rleb && f_wzz && f_rzz &&
        f_neg_w && f_neg_2 && f_neg_leb && f_neg_inex && f_neg_fp && f_neg_pop && f_neg_call);

  uint8_t good_hdr[8] = { 0x41, 0x4C, 0x49, 0x4E, 0, 0, 1, 0 };
  uint8_t bad_hdr[8]  = { 0xDE, 0xAD, 0xBE, 0xEF, 0, 0, 0, 1 };
  uint8_t data[256]; for (int i = 0; i < 256; i++) data[i] = (uint8_t)(i * 37 + 11);
  double dv = 4.0;
  uint8_t lbuf[16]; uint64_t uout = 0; int64_t iout = 0;

  /* All 17 promoted fast paths must execute with ZERO TlsGetValue calls and preserve LastError. */
  { FAST0(); CHECK(f_err_ld(good_hdr, 32) == 288); FAST1(); }
  { FAST0(); CHECK(f_lut_err(15) == 'f'); FAST1(); }
  { FAST0(); CHECK(f_scr_err(10, 100) == 63 * 3 + 17); FAST1(); }
  { FAST0(); CHECK(f_scr512(data, 128) > 0); FAST1(); }
  { FAST0(); CHECK(f_scr2048(42) >= 0); FAST1(); }
  { FAST0(); CHECK(f_scrf64(&dv, 5) == 4.0 + 6.0 + 1.5); FAST1(); }
  { FAST0(); double nz = f_scrf64nz(19); uint64_t nzb = 0; memcpy(&nzb, &nz, 8); CHECK(nzb == 0x8000000000000000ULL); FAST1(); }
  { FAST0(); CHECK(f_two1024(17) == (255 * 2 + 100) + (255 * 5 + 200)); FAST1(); }
  { FAST0(); CHECK(f_xxhu(data, 100, 0x9E3779B97F4A7C15ULL) == f_xxhi(data, 100, (int64_t)0x9E3779B97F4A7C15ULL)); FAST1(); }
  { FAST0(); CHECK(f_ws((void *)" \t\r\nxyz", 0, 7) == 4); FAST1(); }
  { FAST0(); CHECK(f_spec((void *)"abcdefghijk\"z", 0, 13) == 11); FAST1(); }
  { FAST0(); CHECK(f_span((void *)"xxtrue!", 2, 1) == 1); FAST1(); }
  { FAST0(); int64_t wn = f_wleb(lbuf, 0, 16, 0x0FFFFFFFFFFFFFFFULL); CHECK(wn == 9);
             CHECK(f_rleb(lbuf, 0, wn, &uout, 0) == 9 && uout == 0x0FFFFFFFFFFFFFFFULL); FAST1(); }
  { int64_t wn = f_wleb(lbuf, 0, 16, 0xFFFFFFFFFFFFFFFFULL); CHECK(wn == 10);
    FAST0(); CHECK(f_rleb(lbuf, 0, wn, &uout, 0) == 10 && uout == 0xFFFFFFFFFFFFFFFFULL); FAST1(); }
  { FAST0(); int64_t zn = f_wzz(lbuf, 0, 16, -123456789LL); CHECK(zn > 0);
             CHECK(f_rzz(lbuf, 0, zn, &iout, 0) == zn && iout == -123456789LL); FAST1(); }

  /* Real Tier-2 cold-error bailouts on Win64 (--win64-leaf-tier2): clear rt_lib_err_active and verify
   * 0-TLS fast recovery between EACH case so every clone exercises its own .Lleaf_bail_ro_ exit. */
  #define BAIL0() int64_t b0_ = g_tlsget_calls
  #define BAIL1() CHECK(g_tlsget_calls > b0_)
  { BAIL0(); CHECK(f_err_ld(bad_hdr, 32) == -77); BAIL1(); }
  CHECK(last_err() != NULL && strstr(last_err(), "bad magic") != NULL);
  CHECK(f_err_ld(good_hdr, 64) == 320); /* clears rt_lib_err_active on slow path */
  { FAST0(); CHECK(f_err_ld(good_hdr, 64) == 320); FAST1(); }

  { BAIL0(); CHECK(f_lut_err(0) == -77); BAIL1(); }
  CHECK(last_err() != NULL && strstr(last_err(), "zero nibble") != NULL);
  CHECK(f_lut_err(15) == 'f'); /* clears rt_lib_err_active on slow path */
  { FAST0(); CHECK(f_lut_err(15) == 'f'); FAST1(); }

  { BAIL0(); CHECK(f_scr_err(10, 500) == -77); BAIL1(); }
  CHECK(last_err() != NULL && strstr(last_err(), "checksum") != NULL);
  CHECK(f_scr_err(10, 100) == 63 * 3 + 17); /* clears rt_lib_err_active on slow path */
  { FAST0(); CHECK(f_scr_err(10, 100) == 63 * 3 + 17); FAST1(); }

  /* Tier-0 negative controls. */
  int32_t cell = 0;
  CHECK(f_neg_w(&cell, 9) == 9 && cell == 9);
  CHECK(f_neg_w(&cell, -3) == -77 && cell == -3);
  CHECK(f_neg_2(10) == 3);
  CHECK(f_neg_leb(lbuf, 0, 16, -1) == -77);
  CHECK(f_neg_inex(0) == 9007199254740992.0);
  CHECK(f_neg_fp(9.0) == 3.0);
  CHECK(f_neg_pop(0xFF) == 8 && f_neg_pop(0x7FFFFFFF) == -77);
  CHECK(f_neg_call(42) == 2 && f_neg_call(-1) == -77);

  puts("G2W1_WIN64_OK");
  return 0;
}
