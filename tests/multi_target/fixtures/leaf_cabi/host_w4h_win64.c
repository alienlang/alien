/* tests/multi_target/fixtures/leaf_cabi/host_w4h_win64.c
 * Live Win64 COFF ms_abi parity host for the Wave 4H 15-pattern borrowed-slice / read-only LUT / stack-scratch
 * leaf fixture `pc_w4h.aln` (built with `--win64-leaf-tier2`). Verifies zero TlsGetValue calls and LastError
 * preservation on all 15 promoted fast paths, real Tier-2 bailouts, and exact results on the 2 Tier-0 negative
 * controls. Usage: host_w4h_win64 <path/to/w4h_win64.obj>. Prints "W4H_WIN64_OK" on success. */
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
#define CHECK(x) do { if (!(x)) { fprintf(stderr, "W4H_WIN64_FAIL line %d: %s\n", __LINE__, #x); return __LINE__; } } while (0)

#pragma pack(push, 1)
typedef struct { uint16_t machine, nsec; uint32_t ts, symptr, nsym; uint16_t optsz, ch; } CoffHdr;
typedef struct { char name[8]; uint32_t vsize, vaddr, rawsz, rawptr, relptr, lnptr; uint16_t nrel, nln; uint32_t ch; } CoffSec;
typedef struct { union { char sname[8]; struct { uint32_t zero, off; } l; } n; uint32_t value; int16_t sec; uint16_t type; uint8_t cls, naux; } CoffSym;
typedef struct { uint32_t va, sym; uint16_t type; } CoffRel;
#pragma pack(pop)

typedef struct {
  uint8_t *file; CoffHdr *h; CoffSec *secs; CoffSym *syms; char *strtab;
  uint8_t *base; size_t map_sz; uint64_t secbase[64]; uint8_t *thunks; int nthunk;
} CoffImg;

static const char *coff_symname(const CoffImg *c, const CoffSym *s, char buf[9]) {
  if (s->n.l.zero == 0) return c->strtab + s->n.l.off;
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
  CHECK(fseek(f, 0, SEEK_END) == 0); long sz = ftell(f); CHECK(sz > 20);
  CHECK(fseek(f, 0, SEEK_SET) == 0);
  c->file = malloc((size_t)sz); CHECK(c->file != NULL);
  CHECK(fread(c->file, 1, (size_t)sz, f) == (size_t)sz); fclose(f);
  c->h = (CoffHdr *)c->file; CHECK(c->h->machine == 0x8664 && c->h->nsec < 64);
  c->secs = (CoffSec *)(c->file + sizeof(CoffHdr) + c->h->optsz);
  c->syms = (CoffSym *)(c->file + c->h->symptr);
  c->strtab = (char *)(c->syms + c->h->nsym);
  size_t off = 0;
  for (uint16_t i = 0; i < c->h->nsec; i++) {
    if (coff_skip_sec(&c->secs[i])) continue;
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
    c->secbase[i] = (uint64_t)(uintptr_t)(c->base + off);
    if (c->secs[i].rawptr && c->secs[i].rawsz) memcpy(c->base + off, c->file + c->secs[i].rawptr, c->secs[i].rawsz);
    size_t ssz = c->secs[i].rawsz ? c->secs[i].rawsz : c->secs[i].vsize;
    off += ssz ? ssz : 64;
  }
  uint64_t *saddr = calloc(c->h->nsym, sizeof(uint64_t)); CHECK(saddr != NULL);
  for (uint32_t i = 0; i < c->h->nsym; i++) {
    CoffSym *s = &c->syms[i]; char nb[9]; const char *nm = coff_symname(c, s, nb);
    if (s->sec > 0 && s->sec <= c->h->nsec) saddr[i] = c->secbase[s->sec - 1] + s->value;
    else if (s->sec == 0 && s->cls == 2) {
      const char *imp = strncmp(nm, "__imp_", 6) == 0 ? nm + 6 : nm;
      void *fn = NULL;
      for (int k = 0; g_imports[k].name; k++) if (!strcmp(imp, g_imports[k].name)) { fn = g_imports[k].fn; break; }
      if (!fn) { fprintf(stderr, "unresolved Win64 import: %s\n", nm); free(saddr); return __LINE__; }
      if (strncmp(nm, "__imp_", 6) == 0) {
        uint64_t *slot = (uint64_t *)(c->thunks + (size_t)c->nthunk * 16); c->nthunk++;
        *slot = (uint64_t)(uintptr_t)fn; saddr[i] = (uint64_t)(uintptr_t)slot;
      } else saddr[i] = coff_thunk(c, fn);
    }
    i += s->naux;
  }
  for (uint16_t i = 0; i < c->h->nsec; i++) {
    if (coff_skip_sec(&c->secs[i]) || !c->secs[i].nrel) continue;
    CoffRel *rs = (CoffRel *)(c->file + c->secs[i].relptr);
    for (uint16_t k = 0; k < c->secs[i].nrel; k++) {
      uint8_t *p = (uint8_t *)(uintptr_t)(c->secbase[i] + rs[k].va);
      uint64_t target = saddr[rs[k].sym]; CHECK(target != 0);
      if (rs[k].type == 1) { int64_t add; memcpy(&add, p, 8); uint64_t v = target + (uint64_t)add; memcpy(p, &v, 8); }
      else if (rs[k].type == 4) {
        int32_t add; memcpy(&add, p, 4);
        int64_t d = (int64_t)target + add - (int64_t)(uintptr_t)(p + 4);
        CHECK(d >= INT32_MIN && d <= INT32_MAX);
        int32_t d32 = (int32_t)d; memcpy(p, &d32, 4);
      } else { fprintf(stderr, "unsupported COFF reloc %u\n", rs[k].type); free(saddr); return __LINE__; }
    }
  }
  free(saddr); return 0;
}
static void *coff_find(const CoffImg *c, const char *name) {
  for (uint32_t i = 0; i < c->h->nsym; i++) {
    CoffSym *s = &c->syms[i]; char nb[9];
    if (s->sec > 0 && !strcmp(coff_symname(c, s, nb), name)) return (void *)(uintptr_t)(c->secbase[s->sec - 1] + s->value);
    i += s->naux;
  }
  return NULL;
}

typedef int64_t (MS *FnInit)(void);
typedef int64_t (MS *FnBloom)(void *, int64_t, uint64_t, uint64_t, int32_t);
typedef int64_t (MS *FnCrc)(void *, int64_t);
typedef int64_t (MS *FnPPN)(void *, void *, int64_t);
typedef int64_t (MS *FnPNP)(void *, int64_t, void *);
typedef int64_t (MS *FnFind)(void *, int64_t, int32_t);
typedef int64_t (MS *FnPPPN)(void *, void *, void *, int64_t);
typedef int64_t (MS *FnPath)(void *, int64_t, void *, int64_t);
typedef int64_t (MS *FnHdrS)(void *, void *, int64_t, int32_t);
typedef int64_t (MS *FnMulti)(void *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, double, double);
typedef int64_t (MS *FnNeg)(int32_t);

#define WIN_FAST(expr, expected) do { \
    t_last_err = 0x13572468u; int64_t before_ = g_tlsget_calls; \
    int64_t got_ = (expr); \
    CHECK(got_ == (expected)); CHECK(g_tlsget_calls == before_); CHECK(t_last_err == 0x13572468u); \
  } while (0)
#define WIN_BAIL(expr, expected) do { \
    int64_t before_ = g_tlsget_calls; \
    int64_t got_ = (expr); \
    CHECK(got_ == (expected)); CHECK(g_tlsget_calls > before_); \
  } while (0)

int main(int argc, char **argv) {
  CHECK(argc == 2);
  CoffImg c; CHECK(coff_load(&c, argv[1]) == 0);
  FnInit init = (FnInit)coff_find(&c, "alien_lib_init"); CHECK(init != NULL);
  CHECK(init() == 0);

  FnBloom f_bloom = (FnBloom)coff_find(&c, "w4h_bloom_probe");
  FnCrc f_crc_s = (FnCrc)coff_find(&c, "w4h_crc32c_small");
  FnCrc f_crc_d = (FnCrc)coff_find(&c, "w4h_crc32c_dyn");
  FnPPN f_lower = (FnPPN)coff_find(&c, "w4h_ascii_lower");
  FnPNP f_u16 = (FnPNP)coff_find(&c, "w4h_hdr_u16_le_be");
  FnFind f_find = (FnFind)coff_find(&c, "w4h_find_byte");
  FnPPPN f_meq = (FnPPPN)coff_find(&c, "w4h_memeq_copy");
  FnPPN f_hex = (FnPPN)coff_find(&c, "w4h_hex_encode_lut");
  FnPNP f_ip4 = (FnPNP)coff_find(&c, "w4h_ipv4_parse_lut");
  FnPNP f_b64 = (FnPNP)coff_find(&c, "w4h_b64_decode_lut");
  FnPNP f_ip6 = (FnPNP)coff_find(&c, "w4h_ipv6_parse_lut");
  FnPath f_path = (FnPath)coff_find(&c, "w4h_path_confine");
  FnHdrS f_hdrs = (FnHdrS)coff_find(&c, "w4h_hdr_scratch");
  FnPNP f_hist = (FnPNP)coff_find(&c, "w4h_nibble_hist");
  FnMulti f_multi = (FnMulti)coff_find(&c, "w4h_multiarg_compact_skip");
  FnNeg f_neg1 = (FnNeg)coff_find(&c, "w4h_neg_escape_scratch");
  FnNeg f_neg2 = (FnNeg)coff_find(&c, "w4h_neg_big_scratch");
  CHECK(f_bloom && f_crc_s && f_crc_d && f_lower && f_u16 && f_find && f_meq && f_hex && f_ip4
        && f_b64 && f_ip6 && f_path && f_hdrs && f_hist && f_multi && f_neg1 && f_neg2);

  uint8_t bloom[64], in_a[1024], out[256];
  memset(bloom, 0xff, sizeof(bloom));
  for (int i = 0; i < 1024; i++) in_a[i] = (uint8_t)((i * 37 + 19) & 255);

  WIN_FAST(f_bloom(bloom, 64, 0xdeadbeefULL, 0x9e3779b9ULL, 4), 1);
  WIN_FAST(f_crc_s((void *)"123456789", 9), (int64_t)0xe3069283u);
  WIN_FAST(f_crc_d((void *)"123456789", 9), (int64_t)0xe3069283u);
  /* > 256 B triggers real Tier-2 bailout to HW rt_crc32c_hw. */
  uint32_t ref512 = 0xffffffffu;
  for (int i = 0; i < 512; i++) { ref512 ^= in_a[i]; for (int b = 0; b < 8; b++) ref512 = (ref512 & 1u) ? ((ref512 >> 1) ^ 0x82f63b78u) : (ref512 >> 1); }
  ref512 ^= 0xffffffffu;
  WIN_BAIL(f_crc_d(in_a, 512), (int64_t)ref512);

  WIN_FAST(f_lower((void *)"Hello WORLD!", out, 12), 12);
  CHECK(memcmp(out, "hello world!", 12) == 0);
  WIN_FAST(f_u16(in_a, 16, out), ((int64_t)in_a[0] << 8 | in_a[1]) + ((int64_t)in_a[2] << 8 | in_a[3]));
  WIN_FAST(f_find((void *)"abcde/fghij", 11, '/'), 5);
  WIN_FAST(f_meq(in_a, in_a, out, 64), 64);
  CHECK(memcmp(out, in_a, 64) == 0);
  const uint8_t hx[4] = {0xde, 0xad, 0xbe, 0xef};
  WIN_FAST(f_hex((void *)hx, out, 4), 8);
  CHECK(memcmp(out, "deadbeef", 8) == 0);
  WIN_FAST(f_ip4((void *)"10.20.30.40", 11, out), 1);
  CHECK(out[3] == 10 && out[2] == 20 && out[1] == 30 && out[0] == 40);
  WIN_FAST(f_b64((void *)"SGVsbG8=", 8, out), 5);
  CHECK(memcmp(out, "Hello", 5) == 0);
  WIN_FAST(f_ip6((void *)"2001:0db8:0000:0042:0000:8a2e:0370:7334", 39, out), 1);
  CHECK(out[0] == 0x20 && out[1] == 0x01 && out[14] == 0x73 && out[15] == 0x34);
  WIN_FAST(f_path((void *)"/a/b/../c/./d", 13, out, 64), 6);
  CHECK(memcmp(out, "/a/c/d", 6) == 0);
  WIN_FAST(f_hdrs(in_a, out, 48, 0x5a), 48);
  WIN_FAST(f_hist(in_a, 64, out), 16);
  const uint8_t wire[6] = {0x00, 0x2a, 0x01, 0x96, 0x01, 0x04};
  WIN_FAST(f_multi((void *)wire, 6, 32, 10, 2, 3, 4, 5, 1.5, 2.5), 27);
  /* Overflow triggers real Tier-2 bailout. */
  WIN_BAIL(f_multi((void *)wire, 6, 32, (1LL << 59), (1LL << 59), 0, 0, 0, 1.0, 1.0), -1);

  /* Negative controls (Tier 0 general trampoline). */
  CHECK(f_neg1(0) == 0 && f_neg1(5) == 1 && f_neg2(99) == 99);

  puts("W4H_WIN64_OK");
  return 0;
}
