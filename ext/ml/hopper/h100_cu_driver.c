/* Zero-CUDA-header C11 CUDA Driver API shim (dlopen("libcuda.so.1")) for Pure-Alien Hopper Batch 1 & 2.
 * Uses CUDA 12.5+ CUlibrary (once-per-process condvar-serialized load into fixed 8-slot table), full
 * entry-to-return PTHREAD_CANCEL_DISABLE (deferred POSIX cancellation only), per-(kernel, dev) >48KB
 * SMEM opt-in cache, exact CUresult propagation (Batch 1), and pinned cuMemFreeAsync cleanup. */
#ifndef _POSIX_C_SOURCE
#define _POSIX_C_SOURCE 200809L
#endif
#include <dlfcn.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <dirent.h>
#include <link.h>
#include <locale.h>
#include <sys/stat.h>
#include <sys/auxv.h>
#if defined(__x86_64__) && defined(__has_include) && defined(__GLIBC_PREREQ)   /* nested #if: __GLIBC_PREREQ(2, 33) is not a valid #if expression where the macro is undefined */
#if __GLIBC_PREREQ(2, 33) && __has_include(<sys/platform/x86.h>)   /* glibc 2.32's header has an incompatible API (no __x86_get_cpuid_feature_leaf / active_array) */
#include <sys/platform/x86.h>   /* glibc 2.33+: the ACTIVE CPU feature table ld.so itself selects glibc-hwcaps/x86-64-v2..v4 from */
#define DL_X86_LEVELS 1
#endif
#endif
/* Exact CUDA 12.9 SDK tags and typedefs for EVERY driver entry point, in all 4 build modes (-fsanitize=function hashes struct / enum tags and integer widths); no sanitizer suppression in this file. */
#define DW_SDK_ENUM(T) typedef enum T##_enum { T##_SDK_MAX = 0x7fffffff } T;
typedef enum cudaError_enum { CU_OK = 0, CU_ERR_NOT_INIT = 3, CU_ERR_CTX_DEAD = 709 } CUresult; typedef int CUdevice; typedef unsigned long long CUdeviceptr;
DW_SDK_ENUM(CUdevice_attribute) DW_SDK_ENUM(CUjit_option) DW_SDK_ENUM(CUlibraryOption) DW_SDK_ENUM(CUfunction_attribute)
DW_SDK_ENUM(CUtensorMapDataType) DW_SDK_ENUM(CUtensorMapInterleave) DW_SDK_ENUM(CUtensorMapSwizzle) DW_SDK_ENUM(CUtensorMapL2promotion) DW_SDK_ENUM(CUtensorMapFloatOOBfill)
typedef struct CUctx_st *CUcontext; typedef struct CUstream_st *CUstream; typedef struct CUevent_st *CUevent; typedef struct CUlib_st *CUlibrary;
typedef struct CUkern_st *CUkernel; typedef struct CUfunc_st *CUfunction; typedef struct CUtensorMap_st CUtensorMap; typedef struct CUDA_MEMCPY2D_st CUDA_MEMCPY2D;
enum { MIN_DRV_VER = 12050, MAX_MODS = 8, MAX_FNS = 48, MAX_ARCH = 32, MAX_SMEM_C = 64 };
#define H100_HIDDEN __attribute__((visibility("hidden")))
#define H100_EXPORT __attribute__((visibility("default")))
#ifdef ALIEN_H100_BATCH1
#define H100_TAG "alien_h100_batch1"
#elif defined(ALIEN_H100_DRV_ONLY)
#define H100_TAG "alien_gpu_drv"
#else
#define H100_TAG "alien_h100_batch2"
#endif
#if defined(ALIEN_H100_BATCH1) || defined(ALIEN_H100_DRV_ONLY)
#define H100_UNSUP_RC (-801)
static int32_t drv_err(CUresult rc) { return (int32_t)rc > 0 ? -(int32_t)rc : -999; } static int32_t drv_chk(CUresult rc) { return (int32_t)rc > 0 ? -(int32_t)rc : H100_UNSUP_RC; }
#else
#define H100_UNSUP_RC (-2)
static int32_t drv_err(CUresult rc) { (void)rc; return -10; } static int32_t drv_chk(CUresult rc) { (void)rc; return H100_UNSUP_RC; }
#endif
static pthread_mutex_t g_mu = PTHREAD_MUTEX_INITIALIZER; static pthread_cond_t g_cv = PTHREAD_COND_INITIALIZER; static void *g_lib = NULL; static CUcontext g_prim_ctx = NULL; static int g_tried = 0, g_quiet = 0, g_lib_bad = 0;
static pthread_mutex_t g_reg_mu = PTHREAD_MUTEX_INITIALIZER; static pthread_cond_t g_reg_cv = PTHREAD_COND_INITIALIZER; static _Alignas(8) unsigned char g_reg_buf[8192];
static _Thread_local CUcontext t_alloc_ctx = NULL;
static CUresult (*f_init)(unsigned), (*f_drv_ver)(int *), (*f_ctx_dev)(int *);
static CUresult (*f_ctx_get)(CUcontext *), (*f_ctx_pop)(CUcontext *), (*f_ctx_push)(CUcontext);
static CUresult (*f_ctx_id)(CUcontext, unsigned long long *), (*f_stream_ctx)(CUstream, CUcontext *);
static CUresult (*f_prim_ret)(CUcontext *, CUdevice), (*f_dev_attr)(int *, CUdevice_attribute, CUdevice);
static CUresult (*f_lib_load)(CUlibrary *, const void *, CUjit_option *, void **, unsigned, CUlibraryOption *, void **, unsigned);
static CUresult (*f_lib_get_kern)(CUkernel *, CUlibrary, const char *);
static CUresult (*f_launch)(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, CUstream, void **, void **);
static CUresult (*f_alloc_async)(CUdeviceptr *, size_t, CUstream), (*f_free_async)(CUdeviceptr, CUstream);
static CUresult (*f_memset_d8)(CUdeviceptr, unsigned char, size_t, CUstream), (*f_kern_attr)(CUfunction_attribute, int, CUkernel, CUdevice);
static CUresult (*f_tmap_2d)(CUtensorMap *, CUtensorMapDataType, uint32_t, void *, const uint64_t *, const uint64_t *, const uint32_t *, const uint32_t *,
                             CUtensorMapInterleave, CUtensorMapSwizzle, CUtensorMapL2promotion, CUtensorMapFloatOOBfill);
typedef struct { CUcontext ctx; unsigned long long cid; CUresult err; int8_t pushed; } CtxGuard;
typedef struct { CUlibrary lib; int32_t n_fns; int8_t loading; char fn_names[MAX_FNS][64]; CUkernel kerns[MAX_FNS]; } LibSlot;
typedef struct { unsigned long long cid; int32_t is_sm90a; uint64_t tick; } ArchSlot;
typedef struct { CUkernel kern; CUdevice dev; uint32_t smem; } SmemSlot;
static LibSlot g_libs[MAX_MODS]; static ArchSlot g_arch[MAX_ARCH]; static SmemSlot g_smem[MAX_SMEM_C];
static int32_t g_n_arch = 0, g_n_smem = 0; static uint64_t g_tick = 0;
static int cancel_off(void) { int o = 0; (void)pthread_setcancelstate(PTHREAD_CANCEL_DISABLE, &o); return o; }
static void cancel_on(int o) { int tmp = 0; (void)pthread_setcancelstate(o, &tmp); }
static void log_err(const char *op, int32_t rc) { if (!g_quiet) fprintf(stderr, H100_TAG ": %s failed (CUresult=%d)\n", op, rc); }
static void load_sym(void *dst, const char *a, const char *b) { void *p = dlsym(g_lib, a); if (!p && b) p = dlsym(g_lib, b); memcpy(dst, &p, sizeof(p)); }
/* Confirmed absence = glibc's exact "<so>: cannot open shared object file: No such file or directory" (read in the C locale; a missing dependency names the dependency; a malformed ELF has its own text) AND no <so>
 * candidate in any directory of ld.so's OWN search list for this object's dlopen, each tested with ONE lstat(): dlinfo(RTLD_DI_SERINFO) on an RTLD_NOLOAD handle of the object holding this code (found by address
 * under dl_iterate_phdr, opened and dlclose()d outside the callback) returns that list from ld.so itself: the DT_RPATH of the object's loader chain and of the executable (unless the object has a DT_RUNPATH), the
 * LD_LIBRARY_PATH ld.so copied at startup (no later unsetenv(), in-place overwrite of the environment or missing /proc can hide it), the object's DT_RUNPATH and the default directories, with $ORIGIN expanded from
 * the origin ld.so fixed at load time (a later chdir() changes nothing); plus the /etc/ld.so.cache entry for <so>; each directory also through its legacy tls/<AT_PLATFORM>/<hwcap> subdirectories and
 * every glibc-hwcaps/<subdir>/ but an x86-64-v2..v4 level ld.so does not search (dl_hw_off). PRESENT = lstat() succeeds (file, mode-000 file or dangling symlink: glibc reports all three as ENOENT) or fails with anything but ENOENT / ENOTDIR (an unopenable glibc-hwcaps directory
 * too), or the search list cannot be read: an installed but unloadable driver (g_lib_bad). */
int lstat(const char *, struct stat *); int dlinfo(void *, int, void *); typedef struct __locale_struct *locale_t; locale_t newlocale(int, const char *, locale_t), uselocale(locale_t); void freelocale(locale_t); /* POSIX / glibc; hidden by strict C11 when a header is force-included first (Batch builds) */
#if defined(__GLIBC__) && !defined(__USE_GNU)   /* <link.h> hides these without _GNU_SOURCE: same ABI prefix of the Linux struct */
struct dl_phdr_info { ElfW(Addr) dlpi_addr; const char *dlpi_name; const ElfW(Phdr) *dlpi_phdr; ElfW(Half) dlpi_phnum; }; extern int dl_iterate_phdr(int (*)(struct dl_phdr_info *, size_t, void *), void *);
#endif
#define DL_PATH 4352
typedef struct { size_t sz; unsigned cnt; struct { char *n; unsigned fl; } p[]; } DlSerinfo;   /* glibc's Dl_serinfo ABI (RTLD_DI_SERINFOSIZE = 5, RTLD_DI_SERINFO = 4) */
static int dl_stat(const char *p) { struct stat st; return lstat(p, &st) == 0 || (errno != ENOENT && errno != ENOTDIR); }
/* p = "<dir>[/<legacy names>]" (n bytes): lstat p/<so>, then descend into every p/<name> that exists (glibc tries the power set of tls, the platform and the hwcap names, at most 4 deep) */
static int dl_leg(char *p, size_t n, char *q, const char *const *nm, int depth, const char *so) { size_t k; int i; struct stat st;
    if (snprintf(q, DL_PATH, "%s/%s", p, so) >= DL_PATH || dl_stat(q)) return 1;
    for (i = 0; depth > 0 && nm[i]; ++i) { if (!(k = strlen(nm[i]))) continue; if (n + 1 + k >= DL_PATH) return 1; p[n] = '/'; memcpy(p + n + 1, nm[i], k + 1);
        if (lstat(p, &st) == 0 ? dl_leg(p, n + 1 + k, q, nm, depth - 1, so) : (errno != ENOENT && errno != ENOTDIR)) return 1;
        p[n] = '\0'; }
    return 0; }
/* 1 iff glibc-hwcaps/<s> is an x86-64-v2 / v3 / v4 level ld.so does NOT search: a CPU feature that level or a lower one needs is inactive in glibc's own table (GLIBC_TUNABLES glibc.cpu.hwcaps
 * applied). Only features EVERY glibc 2.33+ build requires are checked (some also need BMI1 / BMI2), so a level is never reported off while ld.so searches it. Any other name, no glibc
 * feature table, and ld.so run as a program (AT_BASE 0, where --glibc-hwcaps-prepend / --glibc-hwcaps-mask apply) count as searched: fail closed. */
static int dl_hw_off(const char *s) { int lv = !strcmp(s, "x86-64-v2") ? 7 : !strcmp(s, "x86-64-v3") ? 13 : !strcmp(s, "x86-64-v4") ? 18 : 0; if (!lv || !getauxval(AT_BASE)) return 0;
#ifdef DL_X86_LEVELS   /* the first 7 / 13 / 18 features gate v2 / v3 / v4; the active bit is read with an unsigned shift (the header's x86_cpu_active shifts a signed 1 by up to 31) */
    static const unsigned short f[18] = {x86_cpu_CMPXCHG16B, x86_cpu_LAHF64_SAHF64, x86_cpu_POPCNT, x86_cpu_SSE3, x86_cpu_SSSE3, x86_cpu_SSE4_1, x86_cpu_SSE4_2, x86_cpu_AVX, x86_cpu_AVX2, x86_cpu_F16C,
        x86_cpu_FMA, x86_cpu_LZCNT, x86_cpu_MOVBE, x86_cpu_AVX512F, x86_cpu_AVX512BW, x86_cpu_AVX512CD, x86_cpu_AVX512DQ, x86_cpu_AVX512VL};
    for (int k = 0; k < lv; ++k) if (!((__x86_get_cpuid_feature_leaf(f[k] / 128u)->active_array[f[k] % 128u / 32u] >> (f[k] % 32u)) & 1u)) return 1;
#endif
    return 0; }
static int dl_dir(const char *d, const char *so) { char p[DL_PATH], q[DL_PATH]; struct dirent *r; DIR *h = NULL; int bad = 0; const char *pl = (const char *)(uintptr_t)getauxval(AT_PLATFORM);
    const char *const nm[] = {"tls", pl ? pl : "", "haswell", "xeon_phi", "avx512_1", "x86_64", "sse2", "atomics", NULL};   /* legacy hwcap subdirectories, then glibc 2.33+'s <d>/glibc-hwcaps/<subdir>/<so> */
    if (snprintf(p, sizeof p, "%s", d) >= (int)sizeof p || dl_leg(p, strlen(p), q, nm, 4, so) || snprintf(p, sizeof p, "%s/glibc-hwcaps", d) >= (int)sizeof p || (!(h = opendir(p)) && errno != ENOENT && errno != ENOTDIR)) return 1;
    while (h && !bad && (errno = 0, r = readdir(h)) != NULL) bad = strcmp(r->d_name, ".") && strcmp(r->d_name, "..") && !dl_hw_off(r->d_name) && ((size_t)snprintf(q, sizeof q, "%s/%s/%s", p, r->d_name, so) >= sizeof q || dl_stat(q));
    bad |= h && errno != 0; if (h) (void)closedir(h); return bad; }
static int dl_cache(const char *so) { FILE *f = fopen("/etc/ld.so.cache", "rbe"); unsigned char *b; size_t c, i, k; uint32_t n, kv[2]; if (!f) return errno != ENOENT; int r = 1;   /* unparsable cache: unprovable */
    if (fseek(f, 0, SEEK_END) || (c = (size_t)ftell(f)) > ((size_t)1 << 27) || fseek(f, 0, SEEK_SET) || !(b = malloc(c + 1))) { (void)fclose(f); return 1; }
    if (fread(b, 1, c, f) == c) { b[c] = '\0'; r = c != 0;   /* entries {i32 flags; u32 key, value, osversion; u64 hwcap} follow the 48-byte "glibc-ld.so.cache1.1" header; offsets are header-relative */
        for (i = 0; i + 48 <= c; ++i) if (!memcmp(b + i, "glibc-ld.so.cache1.1", 20)) { memcpy(&n, b + i + 20, 4); r = n > (c - i - 48) / 24;   /* a truncated table: unprovable */
            for (k = 0; !r && k < n; ++k) { memcpy(kv, b + i + 52 + 24 * k, 8);   /* an out-of-range key / value offset: unprovable */
                r = kv[0] >= c - i || kv[1] >= c - i || (!strcmp((char *)b + i + kv[0], so) && dl_stat((char *)b + i + kv[1])); }
            break; } }
    free(b); (void)fclose(f); return r; }
static int dl_me(struct dl_phdr_info *i, size_t sz, void *b) { uintptr_t a = (uintptr_t)dl_me - i->dlpi_addr; ElfW(Half) k; (void)sz;   /* the loaded object whose PT_LOAD holds this code: its name */
    for (k = 0; k < i->dlpi_phnum; ++k) if (i->dlpi_phdr[k].p_type == PT_LOAD && a - i->dlpi_phdr[k].p_vaddr < i->dlpi_phdr[k].p_memsz) return snprintf(b, DL_PATH, "%s", i->dlpi_name ? i->dlpi_name : "") < DL_PATH ? 1 : 2;
    return 0; }
static int dl_srch(const char *so) { char nm[DL_PATH]; DlSerinfo s, *si = NULL; unsigned k; int bad = 1;   /* "" names the executable: dlopen(NULL); NOLOAD matches a loaded name verbatim, even a relative one after chdir() */
    void *h = dl_iterate_phdr(dl_me, nm) == 1 ? dlopen(*nm ? nm : NULL, RTLD_LAZY | RTLD_NOLOAD) : NULL;
    if (h && !dlinfo(h, 5, &s) && s.sz >= sizeof s && (si = malloc(s.sz)) != NULL && (si->sz = s.sz, si->cnt = s.cnt, !dlinfo(h, 4, si)))
        for (bad = 0, k = 0; !bad && k < si->cnt; ++k) bad = dl_dir(si->p[k].n, so);
    free(si); if (h) (void)dlclose(h); return bad; }
static int dl_absent(const char *so) { locale_t c = newlocale(1 << LC_MESSAGES, "C", (locale_t)0), o = c ? uselocale(c) : (locale_t)0; const char *e = dlerror(); size_t n = strlen(so);
    if (c) { (void)uselocale(o); freelocale(c); }   /* dlerror() translates through the thread's LC_MESSAGES: read it in "C" */
    if (!e || strncmp(e, so, n) || strcmp(e + n, ": cannot open shared object file: No such file or directory")) return 0;
    return !(dl_srch(so) || dl_cache(so)); }
static void cu_load_syms_locked(void) {
    if (g_tried) return;
    g_tried = 1; const char *q = getenv("ALIEN_H100_QUIET"); g_quiet = (q && q[0] == '1') ? 1 : 0;
    static const char *const so[] = {"libcuda.so.1", "libcuda.so"};
    for (int i = 0; i < 2 && !g_lib && !g_lib_bad; ++i) if (!(g_lib = dlopen(so[i], RTLD_LAZY | RTLD_LOCAL))) g_lib_bad = !dl_absent(so[i]);
    if (!g_lib) return;
    const struct { void *dst; const char *a, *b; } tab[] = {
        {&f_init, "cuInit", NULL}, {&f_drv_ver, "cuDriverGetVersion", NULL}, {&f_ctx_dev, "cuCtxGetDevice", NULL},
        {&f_ctx_get, "cuCtxGetCurrent", NULL}, {&f_ctx_push, "cuCtxPushCurrent_v2", "cuCtxPushCurrent"},
        {&f_ctx_pop, "cuCtxPopCurrent_v2", "cuCtxPopCurrent"}, {&f_ctx_id, "cuCtxGetId", NULL},
        {&f_stream_ctx, "cuStreamGetCtx", NULL}, {&f_prim_ret, "cuDevicePrimaryCtxRetain", NULL},
        {&f_dev_attr, "cuDeviceGetAttribute", NULL}, {&f_lib_load, "cuLibraryLoadData", NULL},
        {&f_lib_get_kern, "cuLibraryGetKernel", NULL}, {&f_launch, "cuLaunchKernel", NULL},
        {&f_alloc_async, "cuMemAllocAsync", NULL}, {&f_free_async, "cuMemFreeAsync", NULL},
        {&f_memset_d8, "cuMemsetD8Async", NULL}, {&f_kern_attr, "cuKernelSetAttribute", NULL},
        {&f_tmap_2d, "cuTensorMapEncodeTiled", NULL}};
    for (size_t i = 0; i < sizeof(tab) / sizeof(tab[0]); ++i) load_sym(tab[i].dst, tab[i].a, tab[i].b);
}
static int ctx_leave(CtxGuard *g) {
    if (!g->pushed) return 1;
    g->pushed = 0; CUcontext tmp = NULL; CUresult rc = f_ctx_pop ? f_ctx_pop(&tmp) : (CUresult)-10;
    if (rc != CU_OK) { g->err = rc; log_err("cuCtxPopCurrent", rc); return 0; }
    return 1;
}
static int ctx_bind(CUstream stream, CtxGuard *g, int need_id) {
    memset(g, 0, sizeof(*g));
    pthread_mutex_lock(&g_mu); cu_load_syms_locked(); pthread_mutex_unlock(&g_mu);
    if (!f_ctx_get) return 0;
    CUcontext cur = NULL, tgt = NULL; CUresult rc = f_ctx_get(&cur);
    if (rc == CU_ERR_NOT_INIT && f_init && (rc = f_init(0u)) == CU_OK) rc = f_ctx_get(&cur);
    if (rc != CU_OK) { g->err = rc; log_err("cuCtxGetCurrent", rc); return 0; }
    if ((uintptr_t)stream > 2u) {
        if (!f_stream_ctx || (rc = f_stream_ctx(stream, &tgt)) != CU_OK || !tgt) { g->err = rc; log_err("cuStreamGetCtx", rc ? (int32_t)rc : -10); return 0; }
    } else if (!(tgt = cur)) {
        pthread_mutex_lock(&g_mu);
        if (!g_prim_ctx && f_prim_ret) { if ((rc = f_prim_ret(&g_prim_ctx, 0)) != CU_OK) g_prim_ctx = NULL; }
        tgt = g_prim_ctx; pthread_mutex_unlock(&g_mu);
    }
    if (!tgt) { g->err = rc; log_err("cuDevicePrimaryCtxRetain", rc ? (int32_t)rc : -2); return 0; }
    if (tgt != cur) { if (!f_ctx_push || (rc = f_ctx_push(tgt)) != CU_OK) { g->err = rc; log_err("cuCtxPushCurrent", rc ? (int32_t)rc : -10); return 0; } g->pushed = 1; }
    g->ctx = tgt; if (!need_id) return 1;
    unsigned long long cid = 0;
    if (!f_ctx_id || (rc = f_ctx_id(tgt, &cid)) != CU_OK) { (void)ctx_leave(g); g->err = f_ctx_id ? rc : 0; log_err("cuCtxGetId", f_ctx_id ? (int32_t)rc : -2); return 0; }
    g->cid = cid; return 1;
}
static void purge_arch_locked(unsigned long long cid) {
    for (int32_t i = 0; i < g_n_arch; ) if (g_arch[i].cid == cid) g_arch[i] = g_arch[--g_n_arch]; else ++i;
}
static int32_t cu_check_sm90a_i(void *stream) {
    CtxGuard g = {0}; int dver = 0;
    if (!ctx_bind((CUstream)stream, &g, 1)) return drv_chk(g.err);
    CUresult vr = f_drv_ver ? f_drv_ver(&dver) : 999;
    if (vr != CU_OK) { (void)ctx_leave(&g); log_err("cuDriverGetVersion", vr); return drv_err(vr); }
    if (dver < MIN_DRV_VER) { (void)ctx_leave(&g); log_err("cuDriverGetVersion", dver); return H100_UNSUP_RC; }
    pthread_mutex_lock(&g_mu);
    for (int32_t i = 0; i < g_n_arch; ++i) if (g_arch[i].cid == g.cid) {
        g_arch[i].tick = ++g_tick; int32_t ok = g_arch[i].is_sm90a; pthread_mutex_unlock(&g_mu); return ctx_leave(&g) ? (ok ? 0 : H100_UNSUP_RC) : drv_err(g.err);
    }
    pthread_mutex_unlock(&g_mu);
    CUdevice dev = 0; int maj = 0, min_cc = 0;
    CUresult r = (f_ctx_dev && f_dev_attr) ? f_ctx_dev(&dev) : 999;
    if (r == CU_OK) r = f_dev_attr(&maj, (CUdevice_attribute)75, dev);
    if (r == CU_OK) r = f_dev_attr(&min_cc, (CUdevice_attribute)76, dev);
    if (r != CU_OK) { (void)ctx_leave(&g); log_err("cuDeviceGetAttribute", r); return drv_err(r); }
    int32_t ok = (maj == 9 && min_cc == 0) ? 1 : 0, dst = -1;
    pthread_mutex_lock(&g_mu);
    for (int32_t i = 0; i < g_n_arch; ++i) if (g_arch[i].cid == g.cid) { dst = i; break; }
    if (dst < 0) {
        dst = g_n_arch < MAX_ARCH ? g_n_arch++ : 0;
        if (dst == 0 && g_n_arch == MAX_ARCH) for (int32_t i = 1; i < MAX_ARCH; ++i) if (g_arch[i].tick < g_arch[dst].tick) dst = i;
    }
    g_arch[dst] = (ArchSlot){.cid = g.cid, .is_sm90a = ok, .tick = ++g_tick};
    pthread_mutex_unlock(&g_mu); return ctx_leave(&g) ? (ok ? 0 : H100_UNSUP_RC) : drv_err(g.err);
}
static int64_t cu_pin_mod_i(int32_t mod_id, const char *ptx, void *stream) {
    CtxGuard g = {0};
    if (mod_id <= 0 || mod_id >= MAX_MODS || !ctx_bind((CUstream)stream, &g, 1)) { (void)ctx_leave(&g); return drv_err(g.err); }
    pthread_mutex_lock(&g_mu);
    while (!g_libs[mod_id].lib && g_libs[mod_id].loading) pthread_cond_wait(&g_cv, &g_mu);
    if (g_libs[mod_id].lib) { pthread_mutex_unlock(&g_mu); return ctx_leave(&g) ? (int64_t)mod_id : drv_err(g.err); }
    if (!ptx || !ptx[0]) { pthread_mutex_unlock(&g_mu); return ctx_leave(&g) ? 0 : drv_err(g.err); }
    if (!f_lib_load) { pthread_mutex_unlock(&g_mu); (void)ctx_leave(&g); return drv_err(0); }
    g_libs[mod_id].loading = 1; pthread_mutex_unlock(&g_mu);
    char elog[2048] = {0}; CUjit_option opts[2] = {(CUjit_option)5, (CUjit_option)6}; void *vals[2] = {(void *)elog, (void *)(uintptr_t)sizeof(elog)};
    CUlibrary lib = NULL; CUresult rc = f_lib_load(&lib, ptx, opts, vals, 2u, NULL, NULL, 0u);
    pthread_mutex_lock(&g_mu);
    if (rc == CU_OK && lib) { g_libs[mod_id].lib = lib; g_libs[mod_id].n_fns = 0; }
    g_libs[mod_id].loading = 0; pthread_cond_broadcast(&g_cv); pthread_mutex_unlock(&g_mu);
    if (rc != CU_OK || !lib) {
        (void)ctx_leave(&g); log_err("cuLibraryLoadData", rc); elog[sizeof(elog) - 1] = '\0';
        if (elog[0] && !g_quiet) { (void)fwrite(elog, 1, strlen(elog), stderr); (void)fputc('\n', stderr); }
        return drv_err(rc);
    }
    return ctx_leave(&g) ? (int64_t)mod_id : drv_err(g.err);
}
static CUresult ensure_smem_optin(CUkernel kern, uint32_t smem) {
    CUdevice dev = 0; CUresult sr = (f_ctx_dev && f_kern_attr) ? f_ctx_dev(&dev) : 999;
    if (sr != CU_OK) return sr;
    pthread_mutex_lock(&g_mu);
    for (int32_t i = 0; i < g_n_smem; ++i) if (g_smem[i].kern == kern && g_smem[i].dev == dev) {
        if (g_smem[i].smem >= smem) { pthread_mutex_unlock(&g_mu); return CU_OK; }
        if ((sr = f_kern_attr((CUfunction_attribute)8, (int)smem, kern, dev)) == CU_OK) { g_smem[i].smem = smem; }
        pthread_mutex_unlock(&g_mu); return sr;
    }
    if ((sr = f_kern_attr((CUfunction_attribute)8, (int)smem, kern, dev)) == CU_OK && g_n_smem < MAX_SMEM_C)
        g_smem[g_n_smem++] = (SmemSlot){.kern = kern, .dev = dev, .smem = smem};
    pthread_mutex_unlock(&g_mu); return sr;
}
static CUkernel lookup_kern(int64_t tok, const char *fn_name, CUresult *grc) {
    CUkernel k = NULL; *grc = CU_OK; pthread_mutex_lock(&g_mu); LibSlot *s = &g_libs[tok];
    for (int32_t j = 0; s->lib && j < s->n_fns; ++j) if (!strcmp(s->fn_names[j], fn_name)) { k = s->kerns[j]; break; }
    if (s->lib && !k && s->n_fns < MAX_FNS && (*grc = f_lib_get_kern(&k, s->lib, fn_name)) == CU_OK && k) {
        strncpy(s->fn_names[s->n_fns], fn_name, 63); s->fn_names[s->n_fns][63] = '\0'; s->kerns[s->n_fns++] = k;
    }
    pthread_mutex_unlock(&g_mu); return k;
}
static int32_t cu_set_attr_i(int64_t tok, const char *fn, int32_t attr, int32_t val, void *st) {
    CtxGuard g = {0}; CUresult grc = CU_OK, sr = 999; CUdevice dev = 0;
    if (tok <= 0 || tok >= MAX_MODS || !fn || !ctx_bind((CUstream)st, &g, 1) || !f_lib_get_kern || !f_kern_attr || !f_ctx_dev) { (void)ctx_leave(&g); return drv_err(g.err); }
    CUkernel kern = lookup_kern(tok, fn, &grc); if (!kern) { (void)ctx_leave(&g); log_err("cuLibraryGetKernel", grc ? (int32_t)grc : -10); return drv_err(grc); }
    if ((sr = f_ctx_dev(&dev)) == CU_OK) sr = (attr == 8 && val > 0) ? ensure_smem_optin(kern, (uint32_t)val) : f_kern_attr((CUfunction_attribute)attr, val, kern, dev);
    int left = ctx_leave(&g); if (sr != CU_OK) { log_err("cuKernelSetAttribute", sr); return drv_err(sr); } return left ? 0 : drv_err(g.err);
}
static int32_t cu_launch_i(int64_t tok, const char *fn, uint32_t gx, uint32_t gy, uint32_t gz, uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem, void *st, void *params) {
    CtxGuard g = {0}; CUresult grc = CU_OK;
    if (tok <= 0 || tok >= MAX_MODS || !fn || !params || !ctx_bind((CUstream)st, &g, 1) || !f_launch || !f_lib_get_kern) { (void)ctx_leave(&g); return drv_err(g.err); }
    CUkernel kern = lookup_kern(tok, fn, &grc); if (!kern) { (void)ctx_leave(&g); log_err("cuLibraryGetKernel", grc ? (int32_t)grc : -10); return drv_err(grc); }
    if (smem > 49152u) { CUresult sr = ensure_smem_optin(kern, smem); if (sr != CU_OK) { (void)ctx_leave(&g); log_err("cuKernelSetAttribute", sr); return drv_err(sr); } }
    CUresult rc = f_launch((CUfunction)kern, gx, gy, gz, bx, by, bz, smem, (CUstream)st, (void **)params, NULL);
    if (rc == CU_ERR_CTX_DEAD) { pthread_mutex_lock(&g_mu); purge_arch_locked(g.cid);
        for (int32_t i = 0; i < g_n_smem; ) if (g_smem[i].kern == kern) g_smem[i] = g_smem[--g_n_smem]; else ++i;
        pthread_mutex_unlock(&g_mu); }
    int left = ctx_leave(&g); if (rc != CU_OK) { log_err("cuLaunchKernel", rc); return drv_err(rc); } return left ? 0 : drv_err(g.err);
}
static uint64_t cu_alloc_async_i(uint64_t bytes, void *stream) {
    CtxGuard g = {0}; CUdeviceptr dptr = 0;
    if (!ctx_bind((CUstream)stream, &g, 0) || !f_alloc_async || !f_free_async) { (void)ctx_leave(&g); return 0ULL; }
    CUresult rc = f_alloc_async(&dptr, (size_t)bytes, (CUstream)stream); int left = ctx_leave(&g);
    if (rc != CU_OK) { log_err("cuMemAllocAsync", rc); return 0ULL; }
    if (!left) {
        if (dptr) {
            CUcontext cur = NULL; int pushed = (!f_ctx_get || f_ctx_get(&cur) != CU_OK || cur != g.ctx) && f_ctx_push && f_ctx_push(g.ctx) == CU_OK;
            CUresult fr = f_free_async((CUdeviceptr)dptr, (CUstream)stream);
            if (pushed && f_ctx_pop) { CUcontext tmp = NULL; (void)f_ctx_pop(&tmp); }
            if (fr != CU_OK) log_err("cuMemFreeAsync(rollback)", fr);
        }
        return 0ULL;
    }
    if (dptr) t_alloc_ctx = g.ctx;
    return (uint64_t)dptr;
}
static int32_t cu_free_async_i(uint64_t dptr, void *stream) {
    CtxGuard g = {0}; CUcontext sctx = t_alloc_ctx, cur = NULL; t_alloc_ctx = NULL;
    if (!dptr) return 0;
    if (!f_free_async) return drv_err(0);
    if (sctx) {
        if (!f_ctx_get || f_ctx_get(&cur) != CU_OK || cur != sctx) { if (!f_ctx_push || f_ctx_push(sctx) != CU_OK) { log_err("cuCtxPushCurrent(free)", -10); return drv_err(0); } g.pushed = 1; }
    } else if (!ctx_bind((CUstream)stream, &g, 0)) { (void)ctx_leave(&g); return drv_err(g.err); }
    CUresult rc = f_free_async((CUdeviceptr)dptr, (CUstream)stream); int left = ctx_leave(&g);
    if (rc != CU_OK) { log_err("cuMemFreeAsync", rc); return drv_err(rc); }
    return left ? 0 : drv_err(g.err);
}
static int32_t cu_memset_d8_i(uint64_t dptr, uint32_t val, uint64_t nbytes, void *stream) {
    CtxGuard g = {0}; if (!nbytes) return 0;
    if (!ctx_bind((CUstream)stream, &g, 0) || !f_memset_d8) { (void)ctx_leave(&g); return drv_err(g.err); }
    CUresult rc = f_memset_d8((CUdeviceptr)dptr, (unsigned char)(val & 0xFFu), (size_t)nbytes, (CUstream)stream); int left = ctx_leave(&g);
    if (rc != CU_OK) { log_err("cuMemsetD8Async", rc); return drv_err(rc); }
    return left ? 0 : drv_err(g.err);
}
static int32_t cu_tma_2d_u8_i(void *tmap, uint64_t base, uint64_t rows, uint64_t cols, uint32_t br, uint32_t bc, void *st) {
    CtxGuard g = {0}; if (!tmap || !base || !ctx_bind((CUstream)st, &g, 0) || !f_tmap_2d) { (void)ctx_leave(&g); return drv_err(g.err); }
    uint64_t gd[2] = {cols, rows}, gs[1] = {cols}; uint32_t bd[2] = {bc, br}, es[2] = {1u, 1u};
    CUresult rc = f_tmap_2d((CUtensorMap *)tmap, (CUtensorMapDataType)0, 2u, (void *)(uintptr_t)base, gd, gs, bd, es, (CUtensorMapInterleave)0, (CUtensorMapSwizzle)3, (CUtensorMapL2promotion)2, (CUtensorMapFloatOOBfill)0);
    int left = ctx_leave(&g);
    if (rc != CU_OK) { log_err("cuTensorMapEncodeTiled", rc); return -1; }
    return left ? 0 : drv_err(g.err);
}
#define H100_WRAP(T, EXPR) do { int _o = cancel_off(); T _r = (EXPR); cancel_on(_o); return _r; } while (0)
H100_HIDDEN int32_t h100_cu_check_sm90a(void *st) { H100_WRAP(int32_t, cu_check_sm90a_i(st)); }
H100_HIDDEN int64_t h100_cu_pin_mod(int32_t m, const char *p, void *st) { H100_WRAP(int64_t, cu_pin_mod_i(m, p, st)); }
H100_HIDDEN int32_t h100_cu_unpin_mod(int64_t tok) { (void)tok; return 0; }
H100_HIDDEN int32_t h100_cu_launch(int64_t t, const char *fn, uint32_t gx, uint32_t gy, uint32_t gz, uint32_t bx, uint32_t by, uint32_t bz, uint32_t sm, void *st, void *pp) { H100_WRAP(int32_t, cu_launch_i(t, fn, gx, gy, gz, bx, by, bz, sm, st, pp)); }
H100_HIDDEN int32_t h100_cu_set_attr(int64_t t, const char *fn, int32_t a, int32_t v, void *st) { H100_WRAP(int32_t, cu_set_attr_i(t, fn, a, v, st)); }
H100_HIDDEN uint64_t h100_cu_alloc_async(uint64_t b, void *st) { H100_WRAP(uint64_t, cu_alloc_async_i(b, st)); }
H100_HIDDEN int32_t h100_cu_free_async(uint64_t d, void *st, int64_t tok) { (void)tok; H100_WRAP(int32_t, cu_free_async_i(d, st)); }
H100_HIDDEN int32_t h100_cu_memset_d8_async(uint64_t d, uint32_t v, uint64_t n, void *st) { H100_WRAP(int32_t, cu_memset_d8_i(d, v, n, st)); }
H100_HIDDEN int32_t h100_cu_tma_encode_2d_u8(void *tm, uint64_t b, uint64_t r, uint64_t c, uint32_t br, uint32_t bc, void *st) { H100_WRAP(int32_t, cu_tma_2d_u8_i(tm, b, r, c, br, bc, st)); }
H100_HIDDEN void *h100_cu_reg_mu(void) { return &g_reg_mu; }
H100_HIDDEN void *h100_cu_reg_cv(void) { return &g_reg_cv; }
H100_HIDDEN void *h100_cu_reg_buf(void) { return g_reg_buf; }
H100_HIDDEN int32_t h100_cu_cancel_off(void) { return (int32_t)cancel_off(); }
H100_HIDDEN void h100_cu_cancel_on(int32_t old) { cancel_on((int)old); }
#ifdef ALIEN_H100_BATCH1
extern H100_HIDDEN int32_t h100_b1_flash_decode_impl(const void *, const void *, const void *, const int32_t *, void *, float *, float *, const int32_t *, float, void *);
extern H100_HIDDEN int32_t h100_b1_qkv_rope_fwd_impl(const void *, const float *, const float *, const void *, const void *, void *, void *, void *, float *, float *, const int32_t *, void *);
extern H100_HIDDEN int32_t h100_b1_qkv_rope_bwd_impl(const uint64_t *, int64_t, const int32_t *, void *);
extern H100_HIDDEN int32_t h100_b1_kvq_decode_impl(const uint64_t *, const int32_t *, float, void *);
H100_EXPORT int alien_h100_flash_decode(const void *Q, const void *K, const void *V, const int32_t *bt, void *O, float *po, float *pl, int B, int Hq, int Hkv, int Tkv, int S, int ps, int mp, int np, float sc, int f16, int pg, void *st) { int32_t d[10] = {B, Hq, Hkv, Tkv, S, ps, mp, np, f16, pg}; return h100_b1_flash_decode_impl(Q, K, V, bt, O, po, pl, d, sc, st); }
H100_EXPORT int alien_h100_qkv_rope_fwd(const void *qkv, const float *cs, const float *sn, const void *wq, const void *wk, void *qo, void *ko, void *vo, float *qr, float *kr, int nt, int hq, int hkv, int D, int hqk, int sr, void *st) { int32_t d[6] = {nt, hq, hkv, D, hqk, sr}; return h100_b1_qkv_rope_fwd_impl(qkv, cs, sn, wq, wk, qo, ko, vo, qr, kr, d, st); }
H100_EXPORT int alien_h100_qkv_rope_bwd(const void *qkv, const float *cs, const float *sn, const void *wq, const void *wk, const float *qr, const float *kr, const void *dq, const void *dk, const void *dv, void *dqkv, void *dwq, void *dwk, float *dwp, int64_t dwpe, int nt, int hq, int hkv, int D, int hqk, void *st) { uint64_t p[14] = {(uintptr_t)qkv, (uintptr_t)cs, (uintptr_t)sn, (uintptr_t)wq, (uintptr_t)wk, (uintptr_t)qr, (uintptr_t)kr, (uintptr_t)dq, (uintptr_t)dk, (uintptr_t)dv, (uintptr_t)dqkv, (uintptr_t)dwq, (uintptr_t)dwk, (uintptr_t)dwp}; int32_t d[5] = {nt, hq, hkv, D, hqk}; return h100_b1_qkv_rope_bwd_impl(p, dwpe, d, st); }
H100_EXPORT int alien_h100_kvq_decode(const void *Q, const void *kc, const void *vc, const float *ks, const float *vs, const int32_t *bt, const int32_t *cl, void *O, float *po, float *pl, int B, int Hq, int Hkv, int mb, int np, int S, float sc, int fp8, void *st) { uint64_t p[10] = {(uintptr_t)Q, (uintptr_t)kc, (uintptr_t)vc, (uintptr_t)ks, (uintptr_t)vs, (uintptr_t)bt, (uintptr_t)cl, (uintptr_t)O, (uintptr_t)po, (uintptr_t)pl}; int32_t d[7] = {B, Hq, Hkv, mb, np, S, fp8}; return h100_b1_kvq_decode_impl(p, d, sc, st); }
#elif !defined(ALIEN_H100_DRV_ONLY)
extern H100_HIDDEN int32_t h100_b2_varlen_fa_impl(const uint16_t *, const uint16_t *, const uint16_t *, const int32_t *, uint16_t *, int32_t, int32_t, int32_t, int32_t, int32_t, int32_t, const int64_t *, float, int32_t, void *);
H100_EXPORT int32_t alien_h100_embed_varlen_fa_bf16(const uint16_t *Q, const uint16_t *K, const uint16_t *V, const int32_t *cu, uint16_t *O, int32_t B, int32_t Hq, int32_t Hkv, int32_t D, int32_t tt, int32_t msl, int64_t qs, int64_t ks, int64_t vs, float sc, int32_t c, void *st) { int64_t st3[3] = {qs, ks, vs}; return h100_b2_varlen_fa_impl(Q, K, V, cu, O, B, Hq, Hkv, D, tt, msl, st3, sc, c, st); }
#endif
#ifdef ALIEN_DW_GPU_SHIM
/* AlienDW-GPU call gate: one id-dispatched trampoline over a fixed table of CUDA Driver API entry points, each called through its exact C signature via a memcpy'd function pointer (never a 6x uint64
 * cast), so -fsanitize=function stays clean. Sentinels outside the CUresult range (0..999): confirmed absent libcuda.so.1 / installed but unloadable libcuda.so.1 / loaded driver without the entry point. */
enum { DW_CU_N = 28, DW_CU_ERR_NO_LIB = -1, DW_CU_ERR_NO_SYM = -2, DW_CU_ERR_NO_LOAD = -3 };
static const char *const g_dw_names[DW_CU_N] = {"cuInit", "cuDeviceGetCount", "cuDeviceGet", "cuDeviceGetAttribute", "cuDevicePrimaryCtxRetain", "cuDevicePrimaryCtxRelease_v2", "cuCtxPushCurrent_v2", "cuCtxPopCurrent_v2",
    "cuMemGetInfo_v2", "cuMemAlloc_v2", "cuMemFree_v2", "cuMemAllocHost_v2", "cuMemFreeHost", "cuMemsetD8Async", "cuMemcpyHtoDAsync_v2", "cuMemcpyDtoHAsync_v2", "cuMemcpy2DAsync_v2", "cuStreamCreate", "cuStreamDestroy_v2",
    "cuStreamSynchronize", "cuStreamWaitEvent", "cuEventCreate", "cuEventDestroy_v2", "cuEventRecord", "cuEventSynchronize", "cuEventElapsedTime", "cuCtxSynchronize", "cuMemsetD32Async"};
static void *g_dw_fn[DW_CU_N];
static pthread_once_t g_dw_once = PTHREAD_ONCE_INIT;
static void dw_cu_load(void) { int cs = cancel_off(); (void)pthread_mutex_lock(&g_mu); cu_load_syms_locked(); void *lib = g_lib; (void)pthread_mutex_unlock(&g_mu);   /* a cancelled initializer would leave g_mu locked forever */
  for (int i = 0; lib != NULL && i < DW_CU_N; ++i) g_dw_fn[i] = dlsym(lib, g_dw_names[i]);
  cancel_on(cs); }
#define DW_PT(T, x) ((T)(uintptr_t)(x))
#define DW_CALL(PARAMS, ...) do { CUresult (*f) PARAMS; memcpy(&f, &g_dw_fn[id], sizeof f); return (int64_t)(int)f(__VA_ARGS__); } while (0)
H100_HIDDEN int64_t dw_cu_call(int32_t id, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t a4, uint64_t a5) {
  (void)pthread_once(&g_dw_once, dw_cu_load); (void)a4; (void)a5;
  if (id < 0 || id >= DW_CU_N) return DW_CU_ERR_NO_SYM;
  if (g_dw_fn[id] == NULL) return g_lib != NULL ? DW_CU_ERR_NO_SYM : g_lib_bad ? DW_CU_ERR_NO_LOAD : DW_CU_ERR_NO_LIB;
  switch (id) {
    case 0: DW_CALL((unsigned), (unsigned)a0); case 1: DW_CALL((int *), DW_PT(int *, a0)); case 2: DW_CALL((int *, int), DW_PT(int *, a0), (int)a1);
    case 3: DW_CALL((int *, CUdevice_attribute, CUdevice), DW_PT(int *, a0), (CUdevice_attribute)a1, (CUdevice)a2); case 4: DW_CALL((CUcontext *, int), DW_PT(CUcontext *, a0), (int)a1);
    case 5: DW_CALL((int), (int)a0); case 6: DW_CALL((CUcontext), DW_PT(CUcontext, a0)); case 7: DW_CALL((CUcontext *), DW_PT(CUcontext *, a0));
    case 8: DW_CALL((size_t *, size_t *), DW_PT(size_t *, a0), DW_PT(size_t *, a1)); case 9: DW_CALL((CUdeviceptr *, size_t), DW_PT(CUdeviceptr *, a0), (size_t)a1);
    case 10: DW_CALL((CUdeviceptr), (CUdeviceptr)a0); case 11: DW_CALL((void **, size_t), DW_PT(void **, a0), (size_t)a1); case 12: DW_CALL((void *), DW_PT(void *, a0));
    case 13: DW_CALL((CUdeviceptr, unsigned char, size_t, CUstream), (CUdeviceptr)a0, (unsigned char)a1, (size_t)a2, DW_PT(CUstream, a3));
    case 14: DW_CALL((CUdeviceptr, const void *, size_t, CUstream), (CUdeviceptr)a0, DW_PT(const void *, a1), (size_t)a2, DW_PT(CUstream, a3));
    case 15: DW_CALL((void *, CUdeviceptr, size_t, CUstream), DW_PT(void *, a0), (CUdeviceptr)a1, (size_t)a2, DW_PT(CUstream, a3));
    case 16: DW_CALL((const CUDA_MEMCPY2D *, CUstream), DW_PT(const CUDA_MEMCPY2D *, a0), DW_PT(CUstream, a1)); case 17: DW_CALL((CUstream *, unsigned), DW_PT(CUstream *, a0), (unsigned)a1);
    case 18: case 19: DW_CALL((CUstream), DW_PT(CUstream, a0)); case 20: DW_CALL((CUstream, CUevent, unsigned), DW_PT(CUstream, a0), DW_PT(CUevent, a1), (unsigned)a2);
    case 21: DW_CALL((CUevent *, unsigned), DW_PT(CUevent *, a0), (unsigned)a1); case 22: case 24: DW_CALL((CUevent), DW_PT(CUevent, a0));
    case 23: DW_CALL((CUevent, CUstream), DW_PT(CUevent, a0), DW_PT(CUstream, a1)); case 25: DW_CALL((float *, CUevent, CUevent), DW_PT(float *, a0), DW_PT(CUevent, a1), DW_PT(CUevent, a2));
    case 26: { CUresult (*f)(void); memcpy(&f, &g_dw_fn[id], sizeof f); return (int64_t)(int)f(); }
    case 27: DW_CALL((CUdeviceptr, unsigned, size_t, CUstream), (CUdeviceptr)a0, (unsigned)a1, (size_t)a2, DW_PT(CUstream, a3));
    default: return DW_CU_ERR_NO_SYM;
  }
}
/* Exact C-ABI trampolines for the two 18-argument entry points (export-c is capped at 16 parameters). */
int32_t dwa_ivf_load_packed(const uint64_t *a);
int32_t dwa_graph_load_packed(const uint64_t *a);
#define DW_P(x) ((uint64_t)(uintptr_t)(x))
H100_EXPORT int dw_vec_ivfpq_load_prebuilt(void *eng, uint32_t nlist, uint32_t m_sub, uint32_t metric, uint32_t prenorm, uint32_t mode, const float *cent, uint64_t cent_len, const float *cb, uint64_t cb_len,
    const uint32_t *offs, uint64_t offs_len, const uint32_t *lens, uint64_t lens_len, const uint8_t *codes, uint64_t codes_len, const uint32_t *ids, uint64_t ids_len) {
  const uint64_t a[18] = {DW_P(eng), nlist, m_sub, metric, prenorm, mode, DW_P(cent), cent_len, DW_P(cb), cb_len,
                          DW_P(offs), offs_len, DW_P(lens), lens_len, DW_P(codes), codes_len, DW_P(ids), ids_len};
  return dwa_ivf_load_packed(a);
}
H100_EXPORT int dw_vec_graph_load(void *eng, uint32_t deg, uint32_t l_max, uint32_t n_upper, uint32_t n_edges, uint32_t entry, const uint32_t *adj, uint64_t adj_len, const uint32_t *lvl, uint64_t lvl_len,
    const uint32_t *rp, uint64_t rp_len, const uint32_t *ci, uint64_t ci_len, const uint32_t *ni, uint64_t ni_len, const uint32_t *dp, uint64_t dp_len) {
  const uint64_t a[18] = {DW_P(eng), deg, l_max, n_upper, n_edges, entry, DW_P(adj), adj_len, DW_P(lvl), lvl_len,
                          DW_P(rp), rp_len, DW_P(ci), ci_len, DW_P(ni), ni_len, DW_P(dp), dp_len};
  return dwa_graph_load_packed(a);
}
#endif
