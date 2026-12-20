#ifndef ALIEN_ML_RT_CUDA_KERNELS_H
#define ALIEN_ML_RT_CUDA_KERNELS_H

#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
#include <cpuid.h>
#endif
#if defined(__linux__)
#include <link.h>
#include <sys/auxv.h>
#endif
#if defined(__GLIBC__)
#include <gnu/libc-version.h>
#endif
#if defined(__x86_64__) && defined(__GLIBC__) && (__GLIBC__ > 2 || (__GLIBC__ == 2 && __GLIBC_MINOR__ >= 33))
#define RT_CUDA_HAVE_GLIBC_X86_PLATFORM 1
#include <sys/platform/x86.h>
#else
#define RT_CUDA_HAVE_GLIBC_X86_PLATFORM 0
#endif
#include "rt_ptx_entry.h"

/* Per-DSO reference table for loaded CUDA driver handles so closing DSO A clears A's optional
 * symbols immediately without disturbing another live session holding DSO B. */
typedef struct {
    void *dl_handle;
    int refs;
} RtCuDlRef;

static RtCuDlRef g_cu_dl_refs[64];

static void rt_cu_dl_ref_inc(void *h) {
    if (!h) return;
    int free_idx = -1;
    for (int i = 0; i < 64; ++i) {
        if (g_cu_dl_refs[i].dl_handle == h) {
            g_cu_dl_refs[i].refs++;
            return;
        }
        if (free_idx < 0 && g_cu_dl_refs[i].refs == 0) free_idx = i;
    }
    if (free_idx >= 0) {
        g_cu_dl_refs[free_idx].dl_handle = h;
        g_cu_dl_refs[free_idx].refs = 1;
    }
}

static int rt_cu_dl_ref_dec(void *h) {
    if (!h) return 0;
    for (int i = 0; i < 64; ++i) {
        if (g_cu_dl_refs[i].dl_handle == h && g_cu_dl_refs[i].refs > 0) {
            g_cu_dl_refs[i].refs--;
            int rem = g_cu_dl_refs[i].refs;
            if (rem == 0) g_cu_dl_refs[i].dl_handle = NULL;
            return rem;
        }
    }
    return 0;
}

static inline size_t rt_cuda_align_alloc(size_t nbytes) {
    if (nbytes < 256u) return 256u;
    if (nbytes <= (1u << 20)) {
        size_t p = 256u;
        while (p < nbytes) p <<= 1;
        return p;
    }
    if (nbytes > SIZE_MAX - 255u) return nbytes;
    return (nbytes + 255u) & ~(size_t)255u;
}

static bool rt_cuda_load_sym(void *h, const char *name, void *dst,
                             char *errbuf, size_t errsz) {
    void *sym = dlsym(h, name);
    if (!sym) {
        if (errbuf && errsz > 0) {
            const char *detail = dlerror();
            snprintf(errbuf, errsz, "dlsym(%s) failed: %s", name, detail ? detail : "unknown");
        }
        return false;
    }
    memcpy(dst, &sym, sizeof(sym));
    return true;
}

static void rt_cuda_load_opt_sym(void *h, const char *name, void *dst) {
    void *sym = dlsym(h, name);
    if (sym) {
        memcpy(dst, &sym, sizeof(sym));
    }
}

static void rt_cuda_sanitize_name(char *dst, size_t dst_sz, const char *src) {
    if (!dst || dst_sz == 0) return;
    if (!src || src[0] == '\0') {
        snprintf(dst, dst_sz, "cuda_device");
        return;
    }
    size_t i = 0;
    for (; src[i] != '\0' && i + 1 < dst_sz; ++i) {
        unsigned char c = (unsigned char)src[i];
        if (isspace(c) || c == '=' || !isprint(c)) {
            dst[i] = '_';
        } else {
            dst[i] = (char)c;
        }
    }
    dst[i] = '\0';
    if (i == 0) {
        snprintf(dst, dst_sz, "cuda_device");
    }
}

static bool rt_cuda_cast_ensure(RtState *st); /* rt_cuda_cast.h (CR9-W1) */

static void rt_cu_pool_cap_from_env(RtState *st); /* CR11-W5 */
static bool rt_cu_pool_join_hook(void *st); /* CR11-W5 */

typedef enum {
    RT_CUDA_INIT_OK = 0,
    RT_CUDA_INIT_FAIL = -1,
    RT_CUDA_INIT_UNAVAILABLE = -2,
} RtCudaInitStatus;

/* True only when dlerror() matches an exact full-string absence diagnostic for libcuda.so.1 itself
 * (never malformed ELF, unresolved symbol, missing transitive DT_NEEDED such as libaudit_libcuda.so.1,
 * or permission error). */
static bool rt_cuda_dlopen_is_absent(const char *derr) {
    if (!derr || !derr[0]) return false;
    return strcmp(derr, "libcuda.so.1: cannot open shared object file: No such file or directory") == 0 ||
           strcmp(derr, "Error loading shared library libcuda.so.1: No such file or directory") == 0;
}

static bool rt_cuda_probe_path(const char *path, char *found_path, size_t found_cap) {
    struct stat st;
    errno = 0;
    if (lstat(path, &st) == 0 || (errno != ENOENT && errno != ENOTDIR)) {
        if (found_path && found_cap > 0) snprintf(found_path, found_cap, "%s", path);
        return true;
    }
    return false;
}

static bool rt_cuda_join_path(char *out, size_t out_cap, const char *dir, size_t dir_len,
                              const char *rel) {
    int n;
    if (dir_len == 0) {
        n = snprintf(out, out_cap, "./%s", rel);
    } else {
        while (dir_len > 1 && dir[dir_len - 1] == '/') dir_len--;
        if (dir_len == 1 && dir[0] == '/')
            n = snprintf(out, out_cap, "/%s", rel);
        else
            n = snprintf(out, out_cap, "%.*s/%s", (int)dir_len, dir, rel);
    }
    return n > 0 && (size_t)n < out_cap;
}

typedef struct {
    unsigned hw_mask;
    bool legacy_hwcaps;
    bool legacy_avx512_1;
    bool legacy_hwcap_x86_64;
    bool inhibit_cache;
    bool has_mask;
    unsigned mask_bits;
    const char *at_platform;
    char prepend_list[4096];
    size_t prepend_len;
    bool prepend_overflow;
} RtCudaHwcapsCtx;

#if defined(__GLIBC__)
/* Returns true iff glibc runtime version ver still probes legacy hwcap subdirectories
 * (glibc < 2.37; glibc 2.37 removed legacy tls/platform/hwcap subdir probing completely).
 * Fails safe (true) on NULL, empty, overflowing, or unexpected version strings. */
static bool rt_cuda_parse_glibc_legacy_hwcaps(const char *ver) {
    if (!ver || !ver[0]) return true;
    const char *p = ver;
    unsigned long maj = 0, min = 0;
    if (*p < '0' || *p > '9') return true;
    while (*p >= '0' && *p <= '9') {
        if (maj > 10000UL) return true;
        maj = maj * 10UL + (unsigned long)(*p - '0');
        p++;
    }
    if (*p != '.') return true;
    p++;
    if (*p < '0' || *p > '9') return true;
    while (*p >= '0' && *p <= '9') {
        if (min > 10000UL) return true;
        min = min * 10UL + (unsigned long)(*p - '0');
        p++;
    }
    if (*p != '\0' && *p != '.') return true;
    return (maj < 2UL) || (maj == 2UL && min < 37UL);
}
#endif

#if defined(__x86_64__)
/* Resolves glibc < 2.37 GLRO(dl_platform) on x86-64 (sysdeps/x86/cpu-features.c:752-757):
 * GenuineIntel overrides AT_PLATFORM to "xeon_phi" (usable AVX512CD + AVX512ER + AVX512PF + ZMM,
 * without requiring active AVX512F) or "haswell" (AVX2 + FMA + BMI1 + BMI2 + LZCNT + MOVBE +
 * POPCNT + YMM); non-Intel keeps AT_PLATFORM. */
static const char *rt_cuda_resolve_legacy_platform_x86(
    bool is_intel, bool has_xeon_phi, bool has_zmm,
    bool has_haswell, bool has_ymm, const char *at_platform) {
    if (is_intel) {
        if (has_xeon_phi && has_zmm) return "xeon_phi";
        if (has_haswell && has_ymm) return "haswell";
    }
    return at_platform;
}
#endif

#if defined(__linux__)
static void rt_cuda_apply_hwcap_mask_tok(const char *tok, size_t len, unsigned *mask_bits) {
    if (len == 9 && memcmp(tok, "x86-64-v2", 9) == 0) *mask_bits |= 1u;
    else if (len == 9 && memcmp(tok, "x86-64-v3", 9) == 0) *mask_bits |= 2u;
    else if (len == 9 && memcmp(tok, "x86-64-v4", 9) == 0) *mask_bits |= 4u;
}

/* Streams /proc/self/cmdline up to the program argument (or "--") when launched via ld.so
 * (getauxval(AT_BASE) == 0) to record the final --glibc-hwcaps-prepend, --glibc-hwcaps-mask
 * (last-wins), and --inhibit-cache options with zero heap allocation. An oversized superseded
 * --glibc-hwcaps-prepend is cleared when a later --glibc-hwcaps-prepend overrides it; only an
 * oversized winning prepend fails closed. */
static bool rt_cuda_parse_cmdline_hwcaps(RtCudaHwcapsCtx *ctx, char *err_path, size_t err_cap) {
    errno = 0;
    int fd = open("/proc/self/cmdline", O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
        if (err_path && err_cap > 0) snprintf(err_path, err_cap, "/proc/self/cmdline");
        return false;
    }
    enum {
        ARG_OPT = 0,
        ARG_SKIP = 1,
        ARG_PREPEND = 2,
        ARG_MASK = 3,
        ARG_DONE = 4
    };
    int mode = ARG_SKIP; /* skip argv[0] */
    char buf[4096];
    char opt[64];
    size_t opt_len = 0;
    bool opt_overflow = false;
    char mtok[16];
    size_t mtok_len = 0;
    bool mtok_overflow = false;
    size_t p_len = 0;
    for (;;) {
        errno = 0;
        ssize_t r = read(fd, buf, sizeof(buf));
        if (r < 0) {
            if (errno == EINTR) continue;
            close(fd);
            if (err_path && err_cap > 0) snprintf(err_path, err_cap, "/proc/self/cmdline");
            return false;
        }
        if (r == 0) break;
        for (ssize_t i = 0; i < r && mode != ARG_DONE; ++i) {
            char ch = buf[i];
            if (ch == '\0') {
                if (mode == ARG_SKIP) {
                    mode = ARG_OPT;
                } else if (mode == ARG_PREPEND) {
                    ctx->prepend_list[p_len] = '\0';
                    ctx->prepend_len = p_len;
                    mode = ARG_OPT;
                } else if (mode == ARG_MASK) {
                    if (mtok_len > 0 && !mtok_overflow) {
                        rt_cuda_apply_hwcap_mask_tok(mtok, mtok_len, &ctx->mask_bits);
                    }
                    mtok_len = 0;
                    mtok_overflow = false;
                    mode = ARG_OPT;
                } else if (mode == ARG_OPT) {
                    opt[opt_len] = '\0';
                    if (opt_overflow || opt_len == 0 || opt[0] != '-' ||
                        (opt_len == 2 && opt[0] == '-' && opt[1] == '-')) {
                        mode = ARG_DONE;
                    } else if (strcmp(opt, "--glibc-hwcaps-prepend") == 0) {
                        p_len = 0;
                        ctx->prepend_len = 0;
                        ctx->prepend_list[0] = '\0';
                        ctx->prepend_overflow = false;
                        mode = ARG_PREPEND;
                    } else if (strcmp(opt, "--glibc-hwcaps-mask") == 0) {
                        ctx->has_mask = true;
                        ctx->mask_bits = 0;
                        mtok_len = 0;
                        mtok_overflow = false;
                        mode = ARG_MASK;
                    } else if (strcmp(opt, "--inhibit-cache") == 0) {
                        ctx->inhibit_cache = true;
                        mode = ARG_OPT;
                    } else if (strcmp(opt, "--library-path") == 0 ||
                               strcmp(opt, "--inhibit-rpath") == 0 ||
                               strcmp(opt, "--audit") == 0 ||
                               strcmp(opt, "--preload") == 0 ||
                               strcmp(opt, "--argv0") == 0) {
                        mode = ARG_SKIP;
                    } else if (strcmp(opt, "--list") == 0 ||
                               strcmp(opt, "--verify") == 0 ||
                               strcmp(opt, "--list-tunables") == 0 ||
                               strcmp(opt, "--list-diagnostics") == 0 ||
                               strcmp(opt, "--help") == 0 ||
                               strcmp(opt, "--version") == 0) {
                        mode = ARG_OPT;
                    } else {
                        mode = ARG_DONE;
                    }
                    opt_len = 0;
                    opt_overflow = false;
                }
                continue;
            }
            if (mode == ARG_OPT) {
                if (opt_len + 1 < sizeof(opt)) opt[opt_len++] = ch;
                else opt_overflow = true;
            } else if (mode == ARG_PREPEND) {
                if (!ctx->prepend_overflow) {
                    if (p_len + 1 < sizeof(ctx->prepend_list)) {
                        ctx->prepend_list[p_len++] = ch;
                    } else {
                        ctx->prepend_overflow = true;
                    }
                }
            } else if (mode == ARG_MASK) {
                if (ch == ':') {
                    if (mtok_len > 0 && !mtok_overflow) {
                        rt_cuda_apply_hwcap_mask_tok(mtok, mtok_len, &ctx->mask_bits);
                    }
                    mtok_len = 0;
                    mtok_overflow = false;
                } else if (mtok_len + 1 < sizeof(mtok)) {
                    mtok[mtok_len++] = ch;
                } else {
                    mtok_overflow = true;
                }
            }
        }
        if (mode == ARG_DONE) break;
    }
    if (mode == ARG_PREPEND) {
        ctx->prepend_list[p_len] = '\0';
        ctx->prepend_len = p_len;
    } else if (mode == ARG_MASK && mtok_len > 0 && !mtok_overflow) {
        rt_cuda_apply_hwcap_mask_tok(mtok, mtok_len, &ctx->mask_bits);
    }
    close(fd);
    if (ctx->prepend_overflow) {
        if (err_path && err_cap > 0) snprintf(err_path, err_cap, "<hwcaps-prepend-too-long>");
        return false;
    }
    return true;
}
#endif

/* Computes active glibc-hwcaps bitmask, legacy subdirs, and ld.so cmdline options once per scan.
 * On glibc >= 2.33 x86-64, reads glibc's own post-tunables active CPU feature bitmap directly via
 * <sys/platform/x86.h> CPU_FEATURE_ACTIVE(...) so GLIBC_TUNABLES overrides (including duplicate
 * execve entries and post-startup setenv/unsetenv) match the dynamic loader identically. */
static bool rt_cuda_init_hwcaps_ctx(RtCudaHwcapsCtx *ctx, char *err_path, size_t err_cap) {
    memset(ctx, 0, sizeof(*ctx));
#if defined(__linux__)
    ctx->at_platform = (const char *)getauxval(AT_PLATFORM);
    /* AT_BASE is 0 iff the process was invoked explicitly through ld.so (not direct exec). */
    if (getauxval(AT_BASE) == 0) {
        if (!rt_cuda_parse_cmdline_hwcaps(ctx, err_path, err_cap)) {
            return false;
        }
    }
#else
    (void)err_path;
    (void)err_cap;
#endif
#if defined(__GLIBC__)
    ctx->legacy_hwcaps = rt_cuda_parse_glibc_legacy_hwcaps(gnu_get_libc_version());
#else
    ctx->legacy_hwcaps = true;
#endif
#if defined(__x86_64__)
    unsigned hw = 0;
    bool is_intel = false;
    bool has_xeon_phi = false;
    bool has_zmm = false;
    bool has_haswell = false;
    bool has_ymm = false;
    bool v4_feat = false;
#if defined(__GNUC__) || defined(__clang__)
    unsigned a0 = 0, b0 = 0, c0 = 0, d0 = 0;
    __get_cpuid(0, &a0, &b0, &c0, &d0);
    is_intel = (b0 == 0x756e6547u && d0 == 0x49656e69u && c0 == 0x6c65746eu);
#endif
#if RT_CUDA_HAVE_GLIBC_X86_PLATFORM
    bool v2 = CPU_FEATURE_ACTIVE(CMOV) && CPU_FEATURE_ACTIVE(CX8) &&
              CPU_FEATURE_ACTIVE(SSE2) && CPU_FEATURE_ACTIVE(SSE3) &&
              CPU_FEATURE_ACTIVE(SSSE3) && CPU_FEATURE_ACTIVE(SSE4_1) &&
              CPU_FEATURE_ACTIVE(SSE4_2) && CPU_FEATURE_ACTIVE(POPCNT) &&
              CPU_FEATURE_ACTIVE(CMPXCHG16B) && CPU_FEATURE_ACTIVE(LAHF64_SAHF64);
    bool v3 = v2 && CPU_FEATURE_ACTIVE(AVX) && CPU_FEATURE_ACTIVE(AVX2) &&
              CPU_FEATURE_ACTIVE(BMI1) && CPU_FEATURE_ACTIVE(BMI2) &&
              CPU_FEATURE_ACTIVE(F16C) && CPU_FEATURE_ACTIVE(FMA) &&
              CPU_FEATURE_ACTIVE(LZCNT) && CPU_FEATURE_ACTIVE(MOVBE) &&
              CPU_FEATURE_ACTIVE(OSXSAVE);
    bool v4 = v3 && CPU_FEATURE_ACTIVE(AVX512F) && CPU_FEATURE_ACTIVE(AVX512BW) &&
              CPU_FEATURE_ACTIVE(AVX512CD) && CPU_FEATURE_ACTIVE(AVX512DQ) &&
              CPU_FEATURE_ACTIVE(AVX512VL);
    if (v2) hw |= 1u;
    if (v3) hw |= 2u;
    if (v4) hw |= 4u;
    v4_feat = v4;
    has_xeon_phi = CPU_FEATURE_ACTIVE(AVX512CD) &&
                   CPU_FEATURE_ACTIVE(AVX512ER) &&
                   CPU_FEATURE_ACTIVE(AVX512PF);
    has_zmm = true; /* CPU_FEATURE_ACTIVE(AVX512CD/ER/PF) already requires ZMM usability */
    has_haswell = CPU_FEATURE_ACTIVE(AVX2) && CPU_FEATURE_ACTIVE(FMA) &&
                  CPU_FEATURE_ACTIVE(BMI1) && CPU_FEATURE_ACTIVE(BMI2) &&
                  CPU_FEATURE_ACTIVE(LZCNT) && CPU_FEATURE_ACTIVE(MOVBE) &&
                  CPU_FEATURE_ACTIVE(POPCNT);
    has_ymm = CPU_FEATURE_ACTIVE(OSXSAVE);
#elif defined(__GNUC__) || defined(__clang__)
    unsigned max_leaf = __get_cpuid_max(0, NULL);
    unsigned max_ext = __get_cpuid_max(0x80000000u, NULL);
    unsigned a1 = 0, b1 = 0, c1 = 0, d1 = 0;
    unsigned a7 = 0, b7 = 0, c7 = 0, d7 = 0;
    unsigned ax = 0, bx = 0, cx = 0, dx = 0;
    if (max_leaf >= 1) __get_cpuid(1, &a1, &b1, &c1, &d1);
    if (max_leaf >= 7) __get_cpuid_count(7, 0, &a7, &b7, &c7, &d7);
    if (max_ext >= 0x80000001u) __get_cpuid(0x80000001u, &ax, &bx, &cx, &dx);
    bool v2 = ((d1 & (1u << 8)) != 0) && ((d1 & (1u << 15)) != 0) &&
              ((d1 & (1u << 26)) != 0) && ((c1 & (1u << 0)) != 0) &&
              ((c1 & (1u << 9)) != 0) && ((c1 & (1u << 19)) != 0) &&
              ((c1 & (1u << 20)) != 0) && ((c1 & (1u << 23)) != 0) &&
              ((c1 & (1u << 13)) != 0) && ((cx & (1u << 0)) != 0);
    unsigned xcr0_lo = 0, xcr0_hi = 0;
    bool osxsave = (c1 & (1u << 27)) != 0;
    if (osxsave) {
        __asm__ volatile("xgetbv" : "=a"(xcr0_lo), "=d"(xcr0_hi) : "c"(0));
        (void)xcr0_hi;
    }
    has_ymm = osxsave && ((xcr0_lo & 0x6u) == 0x6u);
    has_zmm = osxsave && ((xcr0_lo & 0xE6u) == 0xE6u);
    has_haswell = ((b7 & (1u << 5)) != 0) && ((c1 & (1u << 12)) != 0) &&
                  ((b7 & (1u << 3)) != 0) && ((b7 & (1u << 8)) != 0) &&
                  ((cx & (1u << 5)) != 0) && ((c1 & (1u << 22)) != 0) &&
                  ((c1 & (1u << 23)) != 0);
    has_xeon_phi = ((b7 & (1u << 28)) != 0) &&
                   ((b7 & (1u << 27)) != 0) &&
                   ((b7 & (1u << 26)) != 0);
    bool v3 = v2 && has_ymm && ((c1 & (1u << 28)) != 0) && has_haswell &&
              ((c1 & (1u << 29)) != 0);
    bool v4 = v3 && has_zmm && ((b7 & (1u << 16)) != 0) && ((b7 & (1u << 30)) != 0) &&
              ((b7 & (1u << 28)) != 0) && ((b7 & (1u << 17)) != 0) &&
              ((b7 & (1u << 31)) != 0);
    if (v2) hw |= 1u;
    if (v3) hw |= 2u;
    if (v4) hw |= 4u;
    v4_feat = v4;
#else
    hw = 1u | 2u | 4u;
#endif
    ctx->at_platform = rt_cuda_resolve_legacy_platform_x86(
        is_intel, has_xeon_phi, has_zmm, has_haswell, has_ymm, ctx->at_platform);
#if defined(__linux__)
    {
        /* Use unmasked getauxval(AT_HWCAP) directly as a strictly fail-closed superset:
         * narrowing via getenv("LD_HWCAP_MASK") would fail open when GLIBC_TUNABLES=
         * glibc.cpu.hwcap_mask=... overrides LD_HWCAP_MASK at startup or after post-startup
         * setenv("LD_HWCAP_MASK", ...), whereas unmasked AT_HWCAP has zero false failures
         * on clean CPU-only hosts and never misses a loader-reachable legacy libcuda.so.1. */
        unsigned long hwcap = getauxval(AT_HWCAP);
        ctx->legacy_hwcap_x86_64 = (hwcap & 0x2UL) != 0;
        ctx->legacy_avx512_1 = (hwcap & 0x4UL) != 0;
        (void)v4_feat;
    }
#else
    ctx->legacy_hwcap_x86_64 = true;
    ctx->legacy_avx512_1 = is_intel && v4_feat;
#endif
    if (ctx->has_mask) hw &= ctx->mask_bits;
    ctx->hw_mask = hw;
#endif
    return true;
}

/* Probes every non-empty ':'-separated component of the final --glibc-hwcaps-prepend list
 * literally under <dir>/glibc-hwcaps/<name>/libcuda.so.1 (matching glibc 2.34 dl-hwcaps.c,
 * including names containing '/', '.', or '..'; fails closed on path truncation). */
static bool rt_cuda_probe_hwcaps_prepend_list(const RtCudaHwcapsCtx *ctx,
                                              const char *dir, size_t dir_len,
                                              char *found_path, size_t found_cap) {
    size_t i = 0;
    while (i < ctx->prepend_len) {
        size_t start = i;
        while (i < ctx->prepend_len && ctx->prepend_list[i] != ':') ++i;
        size_t nlen = i - start;
        if (i < ctx->prepend_len && ctx->prepend_list[i] == ':') ++i;
        if (nlen == 0) continue;
        char rel[4096];
        int rn = snprintf(rel, sizeof(rel), "glibc-hwcaps/%.*s/libcuda.so.1",
                          (int)nlen, ctx->prepend_list + start);
        if (rn <= 0 || (size_t)rn >= sizeof(rel)) {
            if (found_path && found_cap > 0) snprintf(found_path, found_cap, "<hwcaps-prepend-too-long>");
            return true;
        }
        char cand[4096];
        if (!rt_cuda_join_path(cand, sizeof(cand), dir, dir_len, rel)) {
            if (found_path && found_cap > 0) snprintf(found_path, found_cap, "<hwcaps-prepend-path-too-long>");
            return true;
        }
        if (rt_cuda_probe_path(cand, found_path, found_cap)) return true;
    }
    return false;
}

/* Checks whether a single intermediate legacy directory exists (or fails closed on non-ENOENT). */
static int rt_cuda_probe_dir_exists(const char *sub, char *found_path, size_t found_cap) {
    struct stat st;
    errno = 0;
    if (lstat(sub, &st) != 0) {
        if (errno != ENOENT && errno != ENOTDIR) {
            if (found_path && found_cap > 0) snprintf(found_path, found_cap, "%s", sub);
            return -1;
        }
        return 0;
    }
    if (S_ISDIR(st.st_mode)) return 1;
    if (S_ISLNK(st.st_mode)) {
        struct stat st2;
        errno = 0;
        if (stat(sub, &st2) == 0) return S_ISDIR(st2.st_mode) ? 1 : 0;
        if (errno != ENOENT && errno != ENOTDIR) {
            if (found_path && found_cap > 0) snprintf(found_path, found_cap, "%s", sub);
            return -1;
        }
    }
    return 0;
}

/* Probes one search directory matching glibc's exact order: base dir, --glibc-hwcaps-prepend,
 * active glibc-hwcaps/x86-64-v{4,3,2}, and (on glibc < 2.37 only) the exact _dl_important_hwcaps()
 * legacy subset power-set (never deduping AT_PLATFORM against HWCAP_X86_64, so glibc 2.34's
 * tls/x86_64/x86_64 and x86_64/x86_64 are probed while non-glibc tls/tls and x86_64/tls are not;
 * glibc >= 2.37 removed legacy hwcap subdirectories completely). */
static bool rt_cuda_check_dir_for_libcuda(const RtCudaHwcapsCtx *ctx,
                                          const char *dir, size_t dir_len,
                                          char *found_path, size_t found_cap) {
    char cand[4096];
    if (rt_cuda_join_path(cand, sizeof(cand), dir, dir_len, "libcuda.so.1") &&
        rt_cuda_probe_path(cand, found_path, found_cap)) {
        return true;
    }
    if (ctx->prepend_len > 0 &&
        rt_cuda_probe_hwcaps_prepend_list(ctx, dir, dir_len, found_path, found_cap)) {
        return true;
    }
#if defined(__x86_64__)
    static const struct {
        unsigned bit;
        const char *rel;
    } k_hwcaps[] = {
        {4u, "glibc-hwcaps/x86-64-v4/libcuda.so.1"},
        {2u, "glibc-hwcaps/x86-64-v3/libcuda.so.1"},
        {1u, "glibc-hwcaps/x86-64-v2/libcuda.so.1"},
    };
    for (size_t i = 0; i < sizeof(k_hwcaps) / sizeof(k_hwcaps[0]); ++i) {
        if ((ctx->hw_mask & k_hwcaps[i].bit) == 0) continue;
        if (rt_cuda_join_path(cand, sizeof(cand), dir, dir_len, k_hwcaps[i].rel) &&
            rt_cuda_probe_path(cand, found_path, found_cap)) {
            return true;
        }
    }
#endif
    if (!ctx->legacy_hwcaps) return false;
    /* Build ordered legacy hwcaps tokens matching glibc < 2.37 _dl_important_hwcaps():
     * ["tls", GLRO(dl_platform) (if != "tls"), ("avx512_1" if AT_HWCAP & 0x4), ("x86_64" if AT_HWCAP & 0x2)].
     * Note: AT_PLATFORM ("x86_64" on AMD, "haswell"/"xeon_phi" on Intel) and HWCAP_X86_64 ("x86_64")
     * are intentionally separate tokens gated by unmasked AT_HWCAP (strictly fail-closed superset
     * over startup glibc.cpu.hwcap_mask / LD_HWCAP_MASK and immune to post-startup setenv). */
    const char *tokens[6];
    size_t n_tok = 0;
#if defined(__x86_64__)
    tokens[n_tok++] = "tls";
    if (ctx->at_platform && ctx->at_platform[0] != '\0' && strcmp(ctx->at_platform, "tls") != 0) {
        tokens[n_tok++] = ctx->at_platform;
    }
    if (ctx->legacy_avx512_1) {
        tokens[n_tok++] = "avx512_1";
    }
    if (ctx->legacy_hwcap_x86_64) {
        tokens[n_tok++] = "x86_64";
    }
#elif defined(__aarch64__)
    tokens[n_tok++] = "tls";
    tokens[n_tok++] = "aarch64";
    tokens[n_tok++] = "v8";
    tokens[n_tok++] = "neon";
#else
    tokens[n_tok++] = "tls";
    if (ctx->at_platform && ctx->at_platform[0] != '\0' && strcmp(ctx->at_platform, "tls") != 0) {
        tokens[n_tok++] = ctx->at_platform;
    }
#endif
    unsigned max_mask = (1u << n_tok);
    for (unsigned mask = max_mask - 1u; mask >= 1u; --mask) {
        char cur[4096];
        size_t cur_len = 0;
        if (dir_len == 0) {
            cur[0] = '.';
            cur[1] = '\0';
            cur_len = 1;
        } else {
            size_t dl = dir_len;
            while (dl > 1 && dir[dl - 1] == '/') dl--;
            if (dl >= sizeof(cur)) continue;
            memcpy(cur, dir, dl);
            cur[dl] = '\0';
            cur_len = dl;
        }
        bool ok = true;
        for (size_t bit = 0; bit < n_tok; ++bit) {
            if ((mask & (1u << bit)) == 0) continue;
            char next[4096];
            if (!rt_cuda_join_path(next, sizeof(next), cur, cur_len, tokens[bit])) {
                ok = false;
                break;
            }
            int st = rt_cuda_probe_dir_exists(next, found_path, found_cap);
            if (st < 0) return true;
            if (st == 0) {
                ok = false;
                break;
            }
            cur_len = strlen(next);
            memcpy(cur, next, cur_len + 1);
        }
        if (ok && rt_cuda_join_path(cand, sizeof(cand), cur, cur_len, "libcuda.so.1") &&
            rt_cuda_probe_path(cand, found_path, found_cap)) {
            return true;
        }
    }
    return false;
}

static bool rt_cuda_check_ld_so_cache(char *found_path, size_t found_cap) {
    enum { RT_LD_CACHE_MAX = 8 * 1024 * 1024 };
    errno = 0;
    int fd = open("/etc/ld.so.cache", O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
        if (errno != ENOENT && errno != ENOTDIR) {
            if (found_path && found_cap > 0) snprintf(found_path, found_cap, "/etc/ld.so.cache");
            return true;
        }
        return false;
    }
    struct stat st;
    errno = 0;
    if (fstat(fd, &st) != 0) {
        close(fd);
        if (found_path && found_cap > 0) snprintf(found_path, found_cap, "/etc/ld.so.cache");
        return true;
    }
    if (!S_ISREG(st.st_mode) || st.st_size <= 0) {
        close(fd);
        return false;
    }
    size_t cap = (size_t)st.st_size;
    if (cap > RT_LD_CACHE_MAX) cap = RT_LD_CACHE_MAX;
    char *buf = (char *)malloc(cap + 1);
    if (!buf) {
        close(fd);
        if (found_path && found_cap > 0) snprintf(found_path, found_cap, "<ld-so-cache-oom>");
        return true;
    }
    size_t nread = 0;
    while (nread < cap) {
        ssize_t r = read(fd, buf + nread, cap - nread);
        if (r < 0) {
            if (errno == EINTR) continue;
            free(buf);
            close(fd);
            if (found_path && found_cap > 0) snprintf(found_path, found_cap, "<ld-so-cache-read-error>");
            return true;
        }
        if (r == 0) break;
        nread += (size_t)r;
    }
    close(fd);
    buf[nread] = '\0';

    bool hit = false;
    size_t pos = 0;
    while (pos < nread) {
        while (pos < nread && buf[pos] == '\0') pos++;
        if (pos >= nread) break;
        const char *s = buf + pos;
        size_t slen = strlen(s);
        if (s[0] == '/' && slen >= 13 && strcmp(s + slen - 13, "/libcuda.so.1") == 0) {
            if (rt_cuda_probe_path(s, found_path, found_cap)) {
                hit = true;
                break;
            }
        } else if (strcmp(s, "libcuda.so.1") == 0) {
            size_t nxt = pos + slen + 1;
            size_t pad = 0;
            while (nxt < nread && buf[nxt] == '\0' && pad < 16) {
                nxt++;
                pad++;
            }
            if (nxt < nread && buf[nxt] == '/' &&
                rt_cuda_probe_path(buf + nxt, found_path, found_cap)) {
                hit = true;
                break;
            }
        }
        pos += slen + 1;
    }
    free(buf);
    return hit;
}

static bool rt_cuda_nvidia_driver_present(char *found_path, size_t found_cap) {
    static const char *const k_drv_nodes[] = {
        "/proc/driver/nvidia/version",
        "/dev/nvidiactl",
    };
    for (size_t i = 0; i < sizeof(k_drv_nodes) / sizeof(k_drv_nodes[0]); ++i) {
        if (rt_cuda_probe_path(k_drv_nodes[i], found_path, found_cap)) return true;
    }
    return false;
}

#if defined(__linux__) && defined(__GLIBC__) && (__GLIBC__ > 2 || (__GLIBC__ == 2 && __GLIBC_MINOR__ >= 4))
/* Detect unreadable (mode 000 file/dir) libcuda.so.1 entries or dangling symlinks on the exact
 * glibc loader search path for this runtime object (self_lmap).
 * Queries ONLY self_lmap via dladdr1(..., RTLD_DL_LINKMAP) + dlinfo(self_lmap, RTLD_DI_SERINFO):
 *   - zero foreign-DSO dl_iterate_phdr / dlopen(RTLD_NOLOAD) / dlclose() (immune to UAF and
 *     destructor self-deadlock under concurrent dlopen/dlclose),
 *   - exact match to glibc's startup LD_LIBRARY_PATH, ld.so --library-path, DT_RPATH / DT_RUNPATH
 *     along the runtime's real l_loader chain, DST expansion ($ORIGIN/$LIB/$PLATFORM), symlinks,
 *     renamed directories, and default system dirs,
 *   - fails closed (returns true) on any loader-query failure or OOM so unknown loader state is
 *     never misclassified as ERR_NO_CUDA UNAVAILABLE. */
static bool rt_cuda_libcuda_exists_on_search_path(char *found_path, size_t found_cap) {
    Dl_info dli;
    void *self_lmap = NULL;
    if (!dladdr1((const void *)&rt_cuda_libcuda_exists_on_search_path, &dli, &self_lmap,
                 RTLD_DL_LINKMAP) ||
        !self_lmap) {
        if (found_path && found_cap > 0) snprintf(found_path, found_cap, "<loader-linkmap-unavailable>");
        return true;
    }
    Dl_serinfo ssz;
    memset(&ssz, 0, sizeof(ssz));
    if (dlinfo(self_lmap, RTLD_DI_SERINFOSIZE, &ssz) != 0 || ssz.dls_size < sizeof(Dl_serinfo)) {
        if (found_path && found_cap > 0) snprintf(found_path, found_cap, "<loader-serinfosize-failed>");
        return true;
    }
    Dl_serinfo *si = (Dl_serinfo *)malloc(ssz.dls_size);
    if (!si) {
        if (found_path && found_cap > 0) snprintf(found_path, found_cap, "<loader-serinfo-oom>");
        return true;
    }
    memset(si, 0, ssz.dls_size);
    si->dls_size = ssz.dls_size;
    si->dls_cnt = ssz.dls_cnt;
    if (dlinfo(self_lmap, RTLD_DI_SERINFO, si) != 0) {
        free(si);
        if (found_path && found_cap > 0) snprintf(found_path, found_cap, "<loader-serinfo-failed>");
        return true;
    }
    RtCudaHwcapsCtx hwctx;
    if (!rt_cuda_init_hwcaps_ctx(&hwctx, found_path, found_cap)) {
        free(si);
        return true;
    }
    bool hit = false;
    for (unsigned int j = 0; j < si->dls_cnt; ++j) {
        const char *d = si->dls_serpath[j].dls_name;
        if (!d || d[0] == '\0') continue;
        size_t dlen = strlen(d);
        while (dlen > 2 && d[dlen - 2] == '/' && d[dlen - 1] == '.') dlen -= 2;
        while (dlen > 1 && d[dlen - 1] == '/') --dlen;
        if (rt_cuda_check_dir_for_libcuda(&hwctx, d, dlen, found_path, found_cap)) {
            hit = true;
            break;
        }
    }
    free(si);
    if (hit) return true;
    if (hwctx.inhibit_cache) return false;
    return rt_cuda_check_ld_so_cache(found_path, found_cap);
}
#else
static void rt_cuda_get_origin_dir(char *out, size_t out_cap) {
#if defined(__linux__)
    ssize_t n = readlink("/proc/self/exe", out, out_cap - 1);
    if (n > 0 && (size_t)n < out_cap) {
        out[n] = '\0';
        char *slash = strrchr(out, '/');
        if (!slash) {
            snprintf(out, out_cap, ".");
        } else if (slash == out) {
            out[1] = '\0';
        } else {
            *slash = '\0';
        }
        return;
    }
#endif
    snprintf(out, out_cap, ".");
}

static bool rt_cuda_match_dst(const char *s, size_t rem, const char *name, size_t *consumed) {
    size_t nlen = strlen(name);
    if (rem >= nlen + 3 && s[0] == '$' && s[1] == '{' &&
        memcmp(s + 2, name, nlen) == 0 && s[2 + nlen] == '}') {
        *consumed = nlen + 3;
        return true;
    }
    if (rem >= nlen + 1 && s[0] == '$' && memcmp(s + 1, name, nlen) == 0) {
        if (rem == nlen + 1 ||
            (!isalnum((unsigned char)s[1 + nlen]) && s[1 + nlen] != '_')) {
            *consumed = nlen + 1;
            return true;
        }
    }
    return false;
}

static bool rt_cuda_expand_dst_once(const char *entry, size_t entry_len,
                                    const char *origin, const char *lib_val, const char *plat_val,
                                    char *out, size_t out_cap, size_t *out_len) {
    size_t j = 0;
    for (size_t i = 0; i < entry_len; ) {
        size_t adv = 0;
        const char *rep = NULL;
        if (entry[i] == '$') {
            size_t rem = entry_len - i;
            if (rt_cuda_match_dst(entry + i, rem, "ORIGIN", &adv)) rep = origin;
            else if (rt_cuda_match_dst(entry + i, rem, "LIB", &adv)) rep = lib_val;
            else if (rt_cuda_match_dst(entry + i, rem, "PLATFORM", &adv)) rep = plat_val;
        }
        if (rep) {
            size_t rlen = strlen(rep);
            if (j + rlen >= out_cap) return false;
            memcpy(out + j, rep, rlen);
            j += rlen;
            i += adv;
        } else {
            if (j + 1 >= out_cap) return false;
            out[j++] = entry[i++];
        }
    }
    out[j] = '\0';
    *out_len = j;
    return true;
}

static bool rt_cuda_check_ld_entry(const RtCudaHwcapsCtx *hwctx,
                                   const char *entry, size_t entry_len, const char *origin,
                                   char *found_path, size_t found_cap) {
    if (!memchr(entry, '$', entry_len)) {
        return rt_cuda_check_dir_for_libcuda(hwctx, entry, entry_len, found_path, found_cap);
    }
#if defined(__aarch64__)
    static const char *const k_plat_vals[] = { "aarch64" };
#else
    static const char *const k_plat_vals[] = { "x86_64", "haswell" };
#endif
    static const char *const k_lib_vals[] = {
        "lib64",
        "lib",
        "lib/x86_64-linux-gnu",
        "lib/aarch64-linux-gnu",
    };
    char expanded[4096];
    for (size_t pi = 0; pi < sizeof(k_plat_vals) / sizeof(k_plat_vals[0]); ++pi) {
        for (size_t i = 0; i < sizeof(k_lib_vals) / sizeof(k_lib_vals[0]); ++i) {
            size_t elen = 0;
            if (rt_cuda_expand_dst_once(entry, entry_len, origin, k_lib_vals[i], k_plat_vals[pi],
                                        expanded, sizeof(expanded), &elen) &&
                rt_cuda_check_dir_for_libcuda(hwctx, expanded, elen, found_path, found_cap)) {
                return true;
            }
        }
    }
    return false;
}

static bool rt_cuda_check_path_list(const RtCudaHwcapsCtx *hwctx,
                                    const char *plist, const char *origin,
                                    bool split_semicolon,
                                    char *found_path, size_t found_cap) {
    if (!plist || plist[0] == '\0') return false;
    for (const char *p = plist; ; ) {
        const char *c = split_semicolon ? strpbrk(p, ":;") : strchr(p, ':');
        size_t len = c ? (size_t)(c - p) : strlen(p);
        if (rt_cuda_check_ld_entry(hwctx, p, len, origin, found_path, found_cap)) return true;
        if (!c) break;
        p = c + 1;
    }
    return false;
}

#if defined(__linux__)
typedef struct {
    bool is_main;
    char *name;
    char *rpath;
    char *runpath;
    uintptr_t load_addr;
} RtCudaPhdrEntry;

typedef struct {
    RtCudaPhdrEntry inline_entries[64];
    RtCudaPhdrEntry *entries;
    size_t count;
    size_t cap;
    bool oom;
} RtCudaPhdrCtx;

static void rt_cuda_dirname_copy(const char *path, char *out, size_t out_cap) {
    if (!path || path[0] == '\0') {
        snprintf(out, out_cap, ".");
        return;
    }
    const char *slash = strrchr(path, '/');
    if (!slash) {
        snprintf(out, out_cap, ".");
    } else if (slash == path) {
        snprintf(out, out_cap, "/");
    } else {
        size_t n = (size_t)(slash - path);
        if (n >= out_cap) n = out_cap - 1;
        memcpy(out, path, n);
        out[n] = '\0';
    }
}

static bool rt_cuda_origin_from_proc_maps(uintptr_t addr, char *out, size_t out_cap) {
    FILE *fp = fopen("/proc/self/maps", "r");
    if (!fp) return false;
    char line[4608];
    bool ok = false;
    while (fgets(line, sizeof(line), fp) != NULL) {
        char *p = line;
        unsigned long long start = strtoull(p, &p, 16);
        if (*p != '-') continue;
        ++p;
        unsigned long long end = strtoull(p, &p, 16);
        if ((unsigned long long)addr < start || (unsigned long long)addr >= end) continue;
        for (int col = 0; col < 4; ++col) {
            while (*p == ' ' || *p == '\t') ++p;
            while (*p && *p != ' ' && *p != '\t' && *p != '\n' && *p != '\r') ++p;
        }
        while (*p == ' ' || *p == '\t') ++p;
        size_t len = strlen(p);
        while (len > 0 && (p[len - 1] == '\n' || p[len - 1] == '\r')) {
            p[--len] = '\0';
        }
        if (p[0] != '/') break;
        if (len > 10 && strcmp(p + len - 10, " (deleted)") == 0) {
            p[len - 10] = '\0';
        }
        rt_cuda_dirname_copy(p, out, out_cap);
        ok = true;
        break;
    }
    fclose(fp);
    return ok;
}

static int rt_cuda_phdr_cb(struct dl_phdr_info *info, size_t size, void *data) {
    (void)size;
    RtCudaPhdrCtx *ctx = (RtCudaPhdrCtx *)data;
    if (!info || !ctx) return 1;
    if (!info->dlpi_phdr || info->dlpi_phnum == 0) return 0;
    bool is_main = (!info->dlpi_name || info->dlpi_name[0] == '\0');
    /* Skip vDSO/gate pseudo-objects only when basename-only (no '/'). */
    if (!is_main && strchr(info->dlpi_name, '/') == NULL &&
        (strncmp(info->dlpi_name, "linux-vdso", 10) == 0 ||
         strncmp(info->dlpi_name, "linux-gate", 10) == 0)) {
        return 0;
    }

    const ElfW(Dyn) *dyn = NULL;
    uintptr_t load_addr = 0;
    bool has_load = false;
    for (ElfW(Half) i = 0; i < info->dlpi_phnum; ++i) {
        if (!dyn && info->dlpi_phdr[i].p_type == PT_DYNAMIC) {
            dyn = (const ElfW(Dyn) *)(uintptr_t)(info->dlpi_addr + info->dlpi_phdr[i].p_vaddr);
        }
        if (!has_load && info->dlpi_phdr[i].p_type == PT_LOAD && info->dlpi_phdr[i].p_memsz > 0) {
            load_addr = (uintptr_t)(info->dlpi_addr + info->dlpi_phdr[i].p_vaddr);
            has_load = true;
        }
    }
    if (!dyn) return 0;

    ElfW(Addr) strtab_raw = 0;
    size_t strsz = 0;
    bool has_rpath = false, has_runpath = false;
    size_t rpath_off = 0, runpath_off = 0;
    for (const ElfW(Dyn) *d = dyn; d->d_tag != DT_NULL; ++d) {
        if (d->d_tag == DT_STRTAB) strtab_raw = d->d_un.d_ptr;
        else if (d->d_tag == DT_STRSZ) strsz = (size_t)d->d_un.d_val;
        else if (d->d_tag == DT_RPATH) { has_rpath = true; rpath_off = (size_t)d->d_un.d_val; }
        else if (d->d_tag == DT_RUNPATH) { has_runpath = true; runpath_off = (size_t)d->d_un.d_val; }
    }
    if (!strtab_raw || (!has_rpath && !has_runpath)) return 0;

    const char *strtab = (info->dlpi_addr && strtab_raw < info->dlpi_addr)
                             ? (const char *)(uintptr_t)(info->dlpi_addr + strtab_raw)
                             : (const char *)(uintptr_t)strtab_raw;
    const char *rpath = (has_rpath && (strsz == 0 || rpath_off < strsz)) ? (strtab + rpath_off) : NULL;
    const char *runpath = (has_runpath && (strsz == 0 || runpath_off < strsz)) ? (strtab + runpath_off) : NULL;
    if (!rpath && !runpath) return 0;

    if (ctx->count == ctx->cap) {
        if (ctx->cap >= ((size_t)1 << 20)) {
            ctx->oom = true;
            return 1;
        }
        size_t new_cap = ctx->cap * 2;
        RtCudaPhdrEntry *grown = NULL;
        if (ctx->entries == ctx->inline_entries) {
            grown = (RtCudaPhdrEntry *)malloc(new_cap * sizeof(RtCudaPhdrEntry));
            if (grown) memcpy(grown, ctx->inline_entries, ctx->count * sizeof(RtCudaPhdrEntry));
        } else {
            grown = (RtCudaPhdrEntry *)realloc(ctx->entries, new_cap * sizeof(RtCudaPhdrEntry));
        }
        if (!grown) {
            ctx->oom = true;
            return 1;
        }
        ctx->entries = grown;
        ctx->cap = new_cap;
    }

    char *name_cp = strdup(is_main ? "" : info->dlpi_name);
    char *rp_cp = rpath ? strdup(rpath) : NULL;
    char *runp_cp = runpath ? strdup(runpath) : NULL;
    if (!name_cp || (rpath && !rp_cp) || (runpath && !runp_cp)) {
        free(name_cp);
        free(rp_cp);
        free(runp_cp);
        ctx->oom = true;
        return 1;
    }

    RtCudaPhdrEntry *e = &ctx->entries[ctx->count++];
    e->is_main = is_main;
    e->name = name_cp;
    e->rpath = rp_cp;
    e->runpath = runp_cp;
    e->load_addr = has_load ? load_addr : 0;
    return 0;
}

static bool rt_cuda_check_elf_rpath_runpath(const RtCudaHwcapsCtx *hwctx,
                                            const char *exe_origin,
                                            char *found_path, size_t found_cap) {
    RtCudaPhdrCtx ctx;
    ctx.entries = ctx.inline_entries;
    ctx.count = 0;
    ctx.cap = sizeof(ctx.inline_entries) / sizeof(ctx.inline_entries[0]);
    ctx.oom = false;
    dl_iterate_phdr(rt_cuda_phdr_cb, &ctx);

    bool hit = false;
    if (ctx.oom) {
        if (found_path && found_cap > 0) snprintf(found_path, found_cap, "<loader-phdr-oom>");
        hit = true;
    }
    for (size_t i = 0; i < ctx.count && !hit; ++i) {
        const RtCudaPhdrEntry *e = &ctx.entries[i];
        char obj_origin[4096];
        if (e->is_main) {
            snprintf(obj_origin, sizeof(obj_origin), "%s", exe_origin);
        } else if (e->load_addr != 0 &&
                   rt_cuda_origin_from_proc_maps(e->load_addr, obj_origin, sizeof(obj_origin))) {
            /* resolved from /proc/self/maps */
        } else if (e->name && strchr(e->name, '/') != NULL) {
            rt_cuda_dirname_copy(e->name, obj_origin, sizeof(obj_origin));
        } else {
            snprintf(obj_origin, sizeof(obj_origin), ".");
        }
        if (e->rpath && rt_cuda_check_path_list(hwctx, e->rpath, obj_origin, false, found_path, found_cap)) {
            hit = true;
            break;
        }
        if (e->runpath && rt_cuda_check_path_list(hwctx, e->runpath, obj_origin, false, found_path, found_cap)) {
            hit = true;
            break;
        }
    }
    for (size_t i = 0; i < ctx.count; ++i) {
        free(ctx.entries[i].name);
        free(ctx.entries[i].rpath);
        free(ctx.entries[i].runpath);
    }
    if (ctx.entries != ctx.inline_entries) free(ctx.entries);
    return hit;
}
#else
static bool rt_cuda_check_elf_rpath_runpath(const RtCudaHwcapsCtx *hwctx,
                                            const char *exe_origin,
                                            char *found_path, size_t found_cap) {
    (void)hwctx;
    (void)exe_origin;
    (void)found_path;
    (void)found_cap;
    return false;
}
#endif

static bool rt_cuda_libcuda_exists_on_search_path(char *found_path, size_t found_cap) {
    RtCudaHwcapsCtx hwctx;
    if (!rt_cuda_init_hwcaps_ctx(&hwctx, found_path, found_cap)) return true;
    char origin[4096];
    rt_cuda_get_origin_dir(origin, sizeof(origin));
    if (rt_cuda_check_elf_rpath_runpath(&hwctx, origin, found_path, found_cap)) return true;
    const char *ldp = getenv("LD_LIBRARY_PATH");
    if (rt_cuda_check_path_list(&hwctx, ldp, origin, true, found_path, found_cap)) return true;
    static const char *const k_sys_dirs[] = {
        "/lib64",
        "/usr/lib64",
        "/lib/x86_64-linux-gnu",
        "/usr/lib/x86_64-linux-gnu",
        "/lib",
        "/usr/lib",
        "/usr/local/cuda/lib64",
        "/usr/local/cuda/targets/x86_64-linux/lib",
        "/usr/local/nvidia/lib64",
    };
    for (size_t i = 0; i < sizeof(k_sys_dirs) / sizeof(k_sys_dirs[0]); ++i) {
        if (rt_cuda_check_dir_for_libcuda(&hwctx, k_sys_dirs[i], strlen(k_sys_dirs[i]), found_path, found_cap))
            return true;
    }
    return rt_cuda_check_ld_so_cache(found_path, found_cap);
}
#endif

/* Initialize CUDA driver state with explicit status classification.
 * Contract: RT_CUDA_INIT_UNAVAILABLE is returned ONLY when:
 *   (a) non-mock dlopen("libcuda.so.1") fails with an exact absence dlerror, AND libcuda.so.1
 *       is not present or unreadable (lstat == 0 || EACCES) across host/caller DT_RPATH/DT_RUNPATH,
 *       LD_LIBRARY_PATH (with ':'/';' splitting, DST expansion, glibc-hwcaps/<subarch>, and
 *       nested legacy capability subdirs up to depth 4), standard system dirs, or /etc/ld.so.cache,
 *       AND neither /proc/driver/nvidia/version nor /dev/nvidiactl is present, OR
 *   (b) cuInit returns CUDA_ERROR_NO_DEVICE (100), OR
 *   (c) cuDeviceGetCount returns (CUDA_SUCCESS, count == 0) or CUDA_ERROR_NO_DEVICE (100).
 * Every driver/stub/version (including 34 and 35), missing-symbol, loader, permission,
 * invalid-ordinal, context, or stream fault returns RT_CUDA_INIT_FAIL. */
static RtCudaInitStatus rt_cuda_init_ex(RtState *st, bool require_cuda, int device_id,
                                        char *errbuf, size_t errsz) {
    rt_cu_pool_cap_from_env(st); /* CR11-W5 */
    st->cu_pool_join_fn = rt_cu_pool_join_hook;
    if (device_id < 0) {
        st->is_cuda = false;
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "invalid CUDA device_id: %d", device_id);
        }
        return require_cuda ? RT_CUDA_INIT_FAIL : RT_CUDA_INIT_OK;
    }

    const char *allow_mock = getenv("ALIEN_ML_ALLOW_MOCK");
    const char *mock_lib = getenv("ALIEN_ML_CUDA_LIB");
    const char *lib_path = "libcuda.so.1";
    bool is_mock = false;

    if (allow_mock && strcmp(allow_mock, "1") == 0 && mock_lib && mock_lib[0] != '\0') {
        fprintf(stderr, "[alien-ml-rt] WARNING: loading test mock CUDA lib: %s\n", mock_lib);
        lib_path = mock_lib;
        is_mock = true;
    }

    void *h = dlopen(lib_path, RTLD_NOW);
    if (!h) {
        /* Copy dlerror() immediately: subsequent dlopen(RTLD_NOLOAD)/dlinfo calls overwrite TLS dlerror(). */
        const char *raw_detail = dlerror();
        char detail[512];
        snprintf(detail, sizeof(detail), "%s", raw_detail ? raw_detail : "unknown");
        st->is_cuda = false;
        if (!require_cuda) return RT_CUDA_INIT_OK;
        if (!is_mock && rt_cuda_dlopen_is_absent(detail)) {
            char found[4096];
            if (rt_cuda_libcuda_exists_on_search_path(found, sizeof(found))) {
                if (errbuf && errsz > 0) {
                    snprintf(errbuf, errsz,
                             "libcuda.so.1 exists or is unreadable at %.120s (%.80s)",
                             found, detail);
                }
                return RT_CUDA_INIT_FAIL;
            }
            if (rt_cuda_nvidia_driver_present(found, sizeof(found))) {
                if (errbuf && errsz > 0) {
                    snprintf(errbuf, errsz,
                             "NVIDIA driver present (%.100s) but libcuda.so.1 failed to load (%.80s)",
                             found, detail);
                }
                return RT_CUDA_INIT_FAIL;
            }
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "dlopen(%.64s) failed: %.160s", lib_path, detail);
            }
            return RT_CUDA_INIT_UNAVAILABLE;
        }
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "dlopen(%.64s) failed: %.160s", lib_path, detail);
        }
        return RT_CUDA_INIT_FAIL;
    }

    CudaApi cu;
    memset(&cu, 0, sizeof(cu));
    cu.dl_handle = h;
    cu.is_mock = is_mock;

    bool ok = true;
    ok = ok && rt_cuda_load_sym(h, "cuInit", &cu.cuInit, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuDeviceGet", &cu.cuDeviceGet, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuDevicePrimaryCtxRetain", &cu.cuDevicePrimaryCtxRetain, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuCtxSetCurrent", &cu.cuCtxSetCurrent, errbuf, errsz);
    rt_cuda_load_opt_sym(h, "cuDevicePrimaryCtxRelease_v2", &cu.cuDevicePrimaryCtxRelease);
    if (!cu.cuDevicePrimaryCtxRelease) {
        ok = ok && rt_cuda_load_sym(h, "cuDevicePrimaryCtxRelease", &cu.cuDevicePrimaryCtxRelease, errbuf, errsz);
    }
    ok = ok && rt_cuda_load_sym(h, "cuMemAlloc_v2", &cu.cuMemAlloc_v2, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuMemFree_v2", &cu.cuMemFree_v2, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuMemcpyHtoD_v2", &cu.cuMemcpyHtoD_v2, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuMemcpyDtoH_v2", &cu.cuMemcpyDtoH_v2, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuMemsetD8Async", &cu.cuMemsetD8Async, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuMemsetD32Async", &cu.cuMemsetD32Async, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuModuleLoadDataEx", &cu.cuModuleLoadDataEx, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuModuleGetFunction", &cu.cuModuleGetFunction, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuModuleUnload", &cu.cuModuleUnload, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuLaunchKernel", &cu.cuLaunchKernel, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuStreamCreate", &cu.cuStreamCreate, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuStreamSynchronize", &cu.cuStreamSynchronize, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuStreamDestroy_v2", &cu.cuStreamDestroy_v2, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuEventCreate", &cu.cuEventCreate, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuEventRecord", &cu.cuEventRecord, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuEventSynchronize", &cu.cuEventSynchronize, errbuf, errsz);
    ok = ok && rt_cuda_load_sym(h, "cuEventDestroy_v2", &cu.cuEventDestroy_v2, errbuf, errsz);

    /* Optional symbols (non-fatal if absent in older mocks or drivers) */
    rt_cuda_load_opt_sym(h, "cuDeviceGetCount", &cu.cuDeviceGetCount);
    rt_cuda_load_opt_sym(h, "cuDeviceGetName", &cu.cuDeviceGetName);
    rt_cuda_load_opt_sym(h, "cuDeviceGetAttribute", &cu.cuDeviceGetAttribute);
    rt_cuda_load_opt_sym(h, "cuFuncGetAttribute", &cu.cuFuncGetAttribute);
    rt_cuda_load_opt_sym(h, "cuFuncSetAttribute", &cu.cuFuncSetAttribute);
    rt_cuda_load_opt_sym(h, "cuEventElapsedTime", &cu.cuEventElapsedTime);
    rt_cuda_load_opt_sym(h, "cuMemsetD16Async", &cu.cuMemsetD16Async);
    rt_cuda_load_opt_sym(h, "cuMemsetD16_v2", &cu.cuMemsetD16_v2);
    rt_cuda_load_opt_sym(h, "cuMemcpyDtoD_v2", &cu.cuMemcpyDtoD_v2);
    rt_cuda_load_opt_sym(h, "cuMemcpyHtoDAsync_v2", &cu.cuMemcpyHtoDAsync_v2);
    rt_cuda_load_opt_sym(h, "cuMemcpyDtoHAsync_v2", &cu.cuMemcpyDtoHAsync_v2);
    rt_cuda_load_opt_sym(h, "cuMemcpyDtoDAsync_v2", &cu.cuMemcpyDtoDAsync_v2);
    rt_cuda_load_opt_sym(h, "cuStreamBeginCapture_v2", &cu.cuStreamBeginCapture_v2);
    rt_cuda_load_opt_sym(h, "cuStreamEndCapture", &cu.cuStreamEndCapture);
    rt_cuda_load_opt_sym(h, "cuStreamIsCapturing", &cu.cuStreamIsCapturing);
    rt_cuda_load_opt_sym(h, "cuStreamGetCaptureInfo_v2", &cu.cuStreamGetCaptureInfo_v2);
    rt_cuda_load_opt_sym(h, "cuGraphInstantiateWithFlags", &cu.cuGraphInstantiateWithFlags);
    rt_cuda_load_opt_sym(h, "cuGraphLaunch", &cu.cuGraphLaunch);
    rt_cuda_load_opt_sym(h, "cuGraphExecDestroy", &cu.cuGraphExecDestroy);
    rt_cuda_load_opt_sym(h, "cuGraphDestroy", &cu.cuGraphDestroy);
    rt_cuda_load_opt_sym(h, "cuThreadExchangeStreamCaptureMode", &cu.cuThreadExchangeStreamCaptureMode);
    rt_cuda_load_opt_sym(h, "cuMemGetInfo_v2", &cu.cuMemGetInfo_v2);
    rt_cuda_load_opt_sym(h, "cuStreamWaitEvent", &cu.cuStreamWaitEvent);
    rt_cuda_load_opt_sym(h, "cuCtxGetCurrent", &cu.cuCtxGetCurrent);

    if (!ok) {
        dlclose(h);
        st->is_cuda = false;
        return require_cuda ? RT_CUDA_INIT_FAIL : RT_CUDA_INIT_OK;
    }

    CUresult r = cu.cuInit(0);
    if (r != CUDA_SUCCESS) {
        /* Only CUDA_ERROR_NO_DEVICE (100) indicates host CUDA absence; stub (34) and
         * insufficient-driver (35) are driver installation faults and fail closed. */
        bool unavail = (r == (CUresult)100);
        dlclose(h);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuInit failed: %d", r);
        st->is_cuda = false;
        if (!require_cuda) return RT_CUDA_INIT_OK;
        return unavail ? RT_CUDA_INIT_UNAVAILABLE : RT_CUDA_INIT_FAIL;
    }

    int dev_count = 1;
    if (cu.cuDeviceGetCount) {
        r = cu.cuDeviceGetCount(&dev_count);
        if (r != CUDA_SUCCESS || dev_count <= 0) {
            bool unavail = ((r == CUDA_SUCCESS && dev_count == 0) || r == (CUresult)100);
            dlclose(h);
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuDeviceGetCount failed: r=%d count=%d", r, dev_count);
            st->is_cuda = false;
            if (!require_cuda) return RT_CUDA_INIT_OK;
            return unavail ? RT_CUDA_INIT_UNAVAILABLE : RT_CUDA_INIT_FAIL;
        }
        if (device_id >= dev_count) {
            dlclose(h);
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "CUDA device_id %d out of range (device_count=%d)",
                         device_id, dev_count);
            }
            st->is_cuda = false;
            return require_cuda ? RT_CUDA_INIT_FAIL : RT_CUDA_INIT_OK;
        }
    }

    r = cu.cuDeviceGet(&cu.dev, device_id);
    if (r != CUDA_SUCCESS) {
        dlclose(h);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuDeviceGet(%d) failed: %d", device_id, r);
        st->is_cuda = false;
        return require_cuda ? RT_CUDA_INIT_FAIL : RT_CUDA_INIT_OK;
    }

    char raw_name[128];
    snprintf(raw_name, sizeof(raw_name), "cuda_device_%d", device_id);
    if (cu.cuDeviceGetName) {
        char queried[128];
        memset(queried, 0, sizeof(queried));
        if (cu.cuDeviceGetName(queried, (int)sizeof(queried) - 1, cu.dev) == CUDA_SUCCESS && queried[0] != '\0') {
            queried[sizeof(queried) - 1] = '\0';
            snprintf(raw_name, sizeof(raw_name), "%s", queried);
        }
    }

    char sm_arch[16];
    snprintf(sm_arch, sizeof(sm_arch), "sm_80");
    cu.max_smem_per_block = 49152;
    cu.max_smem_per_block_optin = 49152;
    if (cu.cuDeviceGetAttribute) {
        int cc_major = 0, cc_minor = 0;
        if (cu.cuDeviceGetAttribute(&cc_major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR, cu.dev) == CUDA_SUCCESS &&
            cu.cuDeviceGetAttribute(&cc_minor, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MINOR, cu.dev) == CUDA_SUCCESS &&
            cc_major > 0 && cc_major < 100 && cc_minor >= 0 && cc_minor < 10) {
            snprintf(sm_arch, sizeof(sm_arch), "sm_%d%d", cc_major, cc_minor);
        }
        int smem_std = 0, smem_opt = 0;
        if (cu.cuDeviceGetAttribute(&smem_std, CU_DEVICE_ATTRIBUTE_MAX_SHARED_MEMORY_PER_BLOCK, cu.dev) == CUDA_SUCCESS &&
            smem_std > 0) {
            cu.max_smem_per_block = smem_std;
            cu.max_smem_per_block_optin = smem_std;
        }
        if (cu.cuDeviceGetAttribute(&smem_opt, CU_DEVICE_ATTRIBUTE_MAX_SHARED_MEMORY_PER_BLOCK_OPTIN, cu.dev) == CUDA_SUCCESS &&
            smem_opt > cu.max_smem_per_block_optin) {
            cu.max_smem_per_block_optin = smem_opt;
        }
    }

    r = cu.cuDevicePrimaryCtxRetain(&cu.ctx, cu.dev);
    if (r != CUDA_SUCCESS) {
        dlclose(h);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuDevicePrimaryCtxRetain failed: %d", r);
        st->is_cuda = false;
        return require_cuda ? RT_CUDA_INIT_FAIL : RT_CUDA_INIT_OK;
    }

    cu.caller_ctx_known = cu.cuCtxGetCurrent && cu.cuCtxGetCurrent(&cu.caller_ctx) == CUDA_SUCCESS;
    if (!cu.caller_ctx_known) cu.caller_ctx = NULL;
    r = cu.cuCtxSetCurrent(cu.ctx);
    if (r != CUDA_SUCCESS) {
        cu.cuDevicePrimaryCtxRelease(cu.dev);
        dlclose(h);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuCtxSetCurrent failed: %d", r);
        st->is_cuda = false;
        return require_cuda ? RT_CUDA_INIT_FAIL : RT_CUDA_INIT_OK;
    }

    /* Keep this a blocking stream: pageable HtoD uploads/fallback fills use
     * the legacy default stream, which orders with this stream in both directions. */
    r = cu.cuStreamCreate(&cu.stream, 0);
    if (r != CUDA_SUCCESS) {
        (void)cu.cuCtxSetCurrent(cu.caller_ctx); /* this thread's own binding (NULL when unknown) */
        cu.cuDevicePrimaryCtxRelease(cu.dev);
        dlclose(h);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuStreamCreate failed: %d", r);
        st->is_cuda = false;
        return require_cuda ? RT_CUDA_INIT_FAIL : RT_CUDA_INIT_OK;
    }

    /* Pre-create reusable batch timing events once per session (destroyed in rt_cuda_shutdown). */
    if (cu.cuEventCreate && cu.cuEventRecord && cu.cuEventDestroy_v2) {
        if (cu.cuEventCreate(&cu.ev_start, 0) == CUDA_SUCCESS &&
            cu.cuEventCreate(&cu.ev_stop, 0) == CUDA_SUCCESS) {
            cu.has_batch_events = true;
        } else {
            if (cu.ev_start) { cu.cuEventDestroy_v2(cu.ev_start); cu.ev_start = NULL; }
            if (cu.ev_stop) { cu.cuEventDestroy_v2(cu.ev_stop); cu.ev_stop = NULL; }
        }
    }

    cu.loaded = true;
    st->cu = cu;
    st->is_cuda = true;
    rt_cu_dl_ref_inc(st->cu.dl_handle);
    st->device_id = device_id;
    st->device_count = dev_count;
    rt_cuda_sanitize_name(st->device_name, sizeof(st->device_name), raw_name);
    snprintf(st->sm_arch, sizeof(st->sm_arch), "%s", sm_arch);

    /* Non-fatal: cuBLAS fast path is optional */
    (void)rt_cublas_init(st);
    /* CR9-W1: load the CAST kernels now; a CUDA Graph capture cannot load a module later. */
    (void)rt_cuda_cast_ensure(st);
    return RT_CUDA_INIT_OK;
}

/* Backwards-compatible boolean wrapper for in-process callers expecting true on success. */
static inline bool rt_cuda_init(RtState *st, bool require_cuda, int device_id,
                                char *errbuf, size_t errsz) {
    return rt_cuda_init_ex(st, require_cuda, device_id, errbuf, errsz) == RT_CUDA_INIT_OK;
}

static void rt_cuda_paged_attn_teardown(RtState *st); /* rt_cuda_paged_attn.h */
static void rt_cuda_colred_teardown(RtState *st); /* rt_cuda_colred.h (CR5-W1) */

static void rt_cgraph_shutdown_all(RtState *st); /* rt_cuda_graph.h */
static void rt_cgraph_shutdown_all_prepare(RtState *st); /* rt_cuda_graph.h */
static void rt_tbe_fast_unbind(const RtState *st); /* rt_cuda_tbe_fast.h */
static void rt_hstu_fast_unbind(const RtState *st); /* rt_cuda_hstu_fast.h (CR6-W2) */
static void rt_topk_fast_unbind(const RtState *st); /* rt_cuda_topk_fast.h (CR7-W2) */
static void rt_cuda_cast_unbind(RtState *st); /* rt_cuda_cast.h (CR9-W1) */

static void rt_nccl_p2p_on_cuda_dlclose(void *dl_handle); /* rt_nccl_p2p.h */
static void rt_cu_aux_force_join(RtState *st); /* rt_cuda_graph.h */
#if defined(__linux__)
/* CUDA 12/13 libcublasLt.so / libcublas.so register lazy C++/driver teardown hooks on first
 * matmul that run during cuDevicePrimaryCtxRelease() and exit(). Pin already-loaded physical
 * CUDA/cuBLAS DSOs with RTLD_NOLOAD | RTLD_NODELETE so dlclose() cannot unmap them before
 * those hooks execute (eliminating SIGSEGV 139 / compute-sanitizer exit errors in both daemon
 * and shared-library builds without preventing libalien_ml_rt.so itself from unloading). */
static void rt_pin_cuda_dso_nodelete(void *sym) {
    if (!sym) return;
    Dl_info dli;
    memset(&dli, 0, sizeof(dli));
    if (dladdr(sym, &dli) && dli.dli_fname && dli.dli_fname[0]) {
        void *h = dlopen(dli.dli_fname, RTLD_LAZY | RTLD_NOLOAD | RTLD_NODELETE);
        if (h) dlclose(h);
    }
}
static void rt_pin_cublas_libs_nodelete(const RtState *st) {
    if (!st || st->cu.is_mock) return;
    if (st->cublas.dl_handle && st->cublas.cublasDestroy_v2)
        rt_pin_cuda_dso_nodelete((void *)(uintptr_t)st->cublas.cublasDestroy_v2);
    if (st->cublaslt) {
        static const char *const k_lt[] = {
            "libcublasLt.so.13", "libcublasLt.so.12", "libcublasLt.so"
        };
        for (int i = 0; i < 3; ++i) {
            void *h = dlopen(k_lt[i], RTLD_LAZY | RTLD_NOLOAD | RTLD_NODELETE);
            if (h) { dlclose(h); break; }
        }
    }
    if (st->cu.dl_handle && st->cu.cuCtxSetCurrent && (st->cublaslt || st->cublas.dl_handle))
        rt_pin_cuda_dso_nodelete((void *)(uintptr_t)st->cu.cuCtxSetCurrent);
}
#else
static void rt_pin_cublas_libs_nodelete(const RtState *st) { (void)st; }
#endif

static void rt_kernel_ht_rehash(RtState *st);
static void rt_kernel_free_rebuild(RtState *st);

/* Unloads a CUmodule unless CUDA Graph capture exit is unconfirmed (is_capturing || capture_stuck);
 * when blocked, quarantines the handle in the process-lifetime deferred owner so cuModuleUnload
 * never implicitly synchronizes behind a stuck capture while keeping mock allocations rooted. */
static inline void rt_cuda_unload_mod_safe(RtState *st, CUmodule *pmod) {
    if (!pmod || !*pmod) return;
    CUmodule mod = *pmod;
    *pmod = NULL;
    if (st && st->cu.loaded && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuModuleUnload) {
        (void)st->cu.cuModuleUnload(mod);
    } else if (st && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)mod);
    }
}

/* Destroys a CUevent unless CUDA Graph capture exit is unconfirmed (is_capturing || capture_stuck);
 * when blocked, defers ownership so teardown never calls cuEventDestroy_v2 behind a stuck capture
 * while keeping mock allocations rooted. */
static inline void rt_cuda_destroy_event_safe(RtState *st, CUevent *pev) {
    if (!pev || !*pev) return;
    CUevent ev = *pev;
    *pev = NULL;
    if (st && st->cu.loaded && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuEventDestroy_v2) {
        (void)st->cu.cuEventDestroy_v2(ev);
    } else if (st && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)ev);
    }
}

/* Destroys a CUstream unless CUDA Graph capture exit is unconfirmed (is_capturing || capture_stuck);
 * when blocked, defers ownership so teardown never destroys a still-capturing stream while keeping
 * mock allocations rooted. */
static inline void rt_cuda_destroy_stream_safe(RtState *st, CUstream *pstream) {
    if (!pstream || !*pstream) return;
    CUstream s = *pstream;
    *pstream = NULL;
    if (st && st->cu.loaded && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuStreamDestroy_v2) {
        (void)st->cu.cuStreamDestroy_v2(s);
    } else if (st && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)s);
    }
}

static void rt_cuda_shutdown(RtState *st) {
    if (!st) return;
    if (!st->cu.loaded && !st->cu.dl_handle) return;

    if (st->cu.loaded) {
        rt_pin_cublas_libs_nodelete(st);
        rt_cgraph_shutdown_all_prepare(st);
        if (!st->cu.is_capturing && !st->cu.capture_stuck) {
            rt_cu_aux_force_join(st);
            if (!st->poisoned && st->cu.aux_stream && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(st->cu.aux_stream);
            if (!st->poisoned && st->cu.stream) (void)rt_cuda_sync(st);
        }
        /* 1. Destroy every CUDA Graph (and release its pinned/deferred blocks) BEFORE unloading
         *    any PTX module, cuBLAS/cuBLASLt state or side stream that its nodes reference. */
        rt_cgraph_shutdown_all(st);
        /* 2. Side streams (S11 streams_state): drain, restore the default stream. */
        rt_cuda_streams_shutdown(st);
        if (!st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.stream) (void)rt_cuda_sync(st);
        /* 3. Libraries: release engine cuBLASLt caches BEFORE tearing down cuBLAS/cuBLASLt. */
        if (st->cu.w8a8_teardown) st->cu.w8a8_teardown(st);
        if (st->cu.qm_teardown) st->cu.qm_teardown(st);
        if (st->cu.fp8_lt_teardown) st->cu.fp8_lt_teardown(st);
        if (st->fp4_lt_teardown) st->fp4_lt_teardown(st);
        if (st->flash_b128_teardown) st->flash_b128_teardown(st);
        rt_cublas_shutdown(st);
        rt_cublaslt_shutdown(st);
        /* 4. Built-in PTX modules and engine state. */
        rt_cuda_cast_unbind(st); /* CR9-W1 */
        rt_cuda_unload_mod_safe(st, &st->cu.half_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.vec_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.recsys_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.plan_ops_mod);
        if (st->cu.fp8_mod) {
            rt_cuda_unload_mod_safe(st, &st->cu.fp8_mod);
            st->cu.fn_fp8_qgemm = st->cu.fn_fp8_lt_pack = NULL;
        }
        rt_tbe_fast_unbind(st); /* CR5-W3: drop the session's fast TBE functions before their module */
        rt_hstu_fast_unbind(st); /* CR6-W2: same for the fast HSTU functions */
        rt_topk_fast_unbind(st); /* CR7-W2: same for the fast 2-pass TOPK functions */
        rt_cuda_unload_mod_safe(st, &st->cu.hsoc_rms_mod);
        st->cu.hsoc_rms_d8192 = NULL;
        st->cu.hsoc_rms_gen = NULL;
        st->cu.hsoc_rms_state = 0;
        rt_cuda_unload_mod_safe(st, &st->cu.plan_recsys_mod);
        st->cu.fn_pr_topk = NULL;
        st->cu.fn_pr_bcopy = NULL;
        st->cu.bcopy_probe_state = 0;
        rt_cuda_unload_mod_safe(st, &st->cu.recsys_v2_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.xform_mod);
        memset(st->cu.xform_hot_fn, 0, sizeof(st->cu.xform_hot_fn));
        if (st->cu.xform_det_mod) {
            rt_cuda_unload_mod_safe(st, &st->cu.xform_det_mod);
            st->cu.xform_det_fn = NULL;
        }
        if (st->cu.flash.det_mod) {
            rt_cuda_unload_mod_safe(st, &st->cu.flash.det_mod);
            memset(st->cu.flash.det_fn, 0, sizeof(st->cu.flash.det_fn));
        }
        rt_cuda_unload_mod_safe(st, &st->cu.flash.mod);
        if (st->cu.flash.bwd_v2_mod) {
            rt_cuda_unload_mod_safe(st, &st->cu.flash.bwd_v2_mod);
            st->cu.flash.bwd_v2_fn[0] = NULL;
            st->cu.flash.bwd_v2_fn[1] = NULL;
        }
        if (st->cu.sm90a_wgmma && st->cu.sm90a_wgmma_free) {
            st->cu.sm90a_wgmma_free(st, st->cu.sm90a_wgmma);
        }
        st->cu.sm90a_wgmma = NULL;
        st->cu.sm90a_wgmma_free = NULL;
        st->cu.sm90a_tried = false;
        /* Split-K GQA decode scratch + module (rt_cuda_flash_attn.h). */
        bool dev_free_ok = !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuMemFree_v2 != NULL;
        if (dev_free_ok) {
            if (st->cu.splitk.scratch_O) st->cu.cuMemFree_v2(st->cu.splitk.scratch_O);
            if (st->cu.splitk.scratch_M) st->cu.cuMemFree_v2(st->cu.splitk.scratch_M);
            if (st->cu.splitk.scratch_S) st->cu.cuMemFree_v2(st->cu.splitk.scratch_S);
        }
        rt_cuda_unload_mod_safe(st, &st->cu.splitk.mod);
        rt_cuda_unload_mod_safe(st, &st->cu.splitk.gqa8_mod);
        memset(&st->cu.splitk, 0, sizeof(st->cu.splitk));
        rt_cuda_unload_mod_safe(st, &st->cu.optim_mod);
        if (st->cu.optim_ctx && st->cu.optim_ctx_free) st->cu.optim_ctx_free(st->cu.optim_ctx);
        st->cu.optim_ctx = NULL;
        rt_cuda_unload_mod_safe(st, &st->cu.quant_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.w4t_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.w4t_v2_mod);
        if (st->cu.dma_rmsnorm_mod) {
            rt_cuda_unload_mod_safe(st, &st->cu.dma_rmsnorm_mod);
            st->cu.dma_rmsnorm_fn = NULL;
        }
        st->cu.dma_rmsnorm_failed = false;
        rt_cuda_unload_mod_safe(st, &st->cu.q3_mod);
        st->cu.q3_wide_ok = false;
        rt_cuda_unload_mod_safe(st, &st->cu.q3_bf16_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.l3am_mod);
        st->cu.l3am_tried = false;
        {
            CUdeviceptr awq_ptrs[4] = {
                st->cu.awq_qw_buf, st->cu.awq_qz_buf, st->cu.awq_sc_buf, st->cu.awq_xperm_buf
            };
            bool awq_cap = st->cu.is_capturing || st->cu.capture_stuck;
            for (int ai = 0; ai < 4; ++ai) {
                if (!awq_ptrs[ai]) continue;
                if (dev_free_ok && !st->poisoned) (void)st->cu.cuMemFree_v2(awq_ptrs[ai]);
                else if (awq_cap) (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)awq_ptrs[ai]);
            }
            st->cu.awq_qw_buf = st->cu.awq_qz_buf = st->cu.awq_sc_buf = st->cu.awq_xperm_buf = 0;
            st->cu.awq_qw_alloc = st->cu.awq_qz_alloc = st->cu.awq_sc_alloc = st->cu.awq_xperm_alloc = 0;
            st->cu.awq_pbuf = 0;
        }
        rt_cuda_unload_mod_safe(st, &st->cu.awq_mod);
        if (!st->cu.is_capturing && !st->cu.capture_stuck &&
            st->cu.nvfp4_aux_stream && st->cu.cuStreamSynchronize) {
            (void)st->cu.cuStreamSynchronize(st->cu.nvfp4_aux_stream);
        }
        rt_cuda_unload_mod_safe(st, &st->cu.nvfp4_mod);
        for (int ni = 0; ni < 2; ++ni) {
            rt_cuda_destroy_event_safe(st, &st->cu.nvfp4_deq_done[ni]);
            rt_cuda_destroy_event_safe(st, &st->cu.nvfp4_gemm_done[ni]);
            rt_cuda_destroy_event_safe(st, &st->cu.nvfp4_main_ready[ni]);
            st->cu.nvfp4_deq_rec[ni] = false;
            st->cu.nvfp4_gemm_rec[ni] = false;
        }
        rt_cuda_destroy_stream_safe(st, &st->cu.nvfp4_aux_stream);
        rt_cuda_unload_mod_safe(st, &st->cu.grammar_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.ann_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.vitf_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.hstup_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.dn_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.m2_mod);
        if (st->cu.vlm_flash_d80_mod) {
            rt_cuda_unload_mod_safe(st, &st->cu.vlm_flash_d80_mod);
            st->cu.vlm_flash_d80_fn = NULL;
            st->cu.vlm_flash_d80_bm128_fn = NULL;
        }
        rt_cuda_unload_mod_safe(st, &st->cu.vlm_mod);
        rt_cuda_unload_mod_safe(st, &st->cu.c1d_mod);
        if (st->cu.flux_teardown) st->cu.flux_teardown(st);
        if (st->cu.vdit_teardown) st->cu.vdit_teardown(st);
        if (st->cu.sparse24_teardown) st->cu.sparse24_teardown(st);
        if (st->cu.qs_teardown) st->cu.qs_teardown(st);
        if (st->cu.rq_teardown) st->cu.rq_teardown(st);
        if (st->cu.jagged_teardown) st->cu.jagged_teardown(st);
        if (st->cu.pretrain_teardown) st->cu.pretrain_teardown(st);
        if (st->cu.dcn_prod_teardown) st->cu.dcn_prod_teardown(st);
        if (st->cu.interact_bmm_teardown) st->cu.interact_bmm_teardown(st);
        if (st->cu.rl_teardown) st->cu.rl_teardown(st);
        rt_cuda_colred_teardown(st); /* CR5-W1 */
        rt_cuda_paged_attn_teardown(st);
        if (st->cu.sampling_teardown) st->cu.sampling_teardown(st);
        rt_cuda_destroy_event_safe(st, &st->cu.ev_start);
        rt_cuda_destroy_event_safe(st, &st->cu.ev_stop);
        rt_cuda_destroy_event_safe(st, &st->cu.cap_rejoin_ev);
        st->cu.has_batch_events = false;
        rt_cuda_destroy_event_safe(st, &st->cu.aux_ev_fork);
        rt_cuda_destroy_event_safe(st, &st->cu.aux_ev_join);
        if (st->cu.aux_stream) {
            if (!st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuStreamSynchronize)
                (void)st->cu.cuStreamSynchronize(st->cu.aux_stream);
            rt_cuda_destroy_stream_safe(st, &st->cu.aux_stream);
        }
        st->cu.aux_saved_stream = NULL;
        st->cu.aux_forked = false;

        for (int i = 1; i < RT_MAX_KERNELS; ++i) {
            if (st->kernels[i].in_use && st->kernels[i].is_ptx && st->kernels[i].cu_mod) {
                rt_cuda_unload_mod_safe(st, &st->kernels[i].cu_mod);
                st->kernels[i].cu_fn = NULL;
                st->kernels[i].in_use = false;
            }
        }
        /* Rebuild kernel dedup hash table and O(1) free-ID stack to drop unloaded PTX entries cleanly (retaining any CPU entries). */
        rt_kernel_ht_rehash(st);
        rt_kernel_free_rebuild(st);
        if (!st->cu.is_capturing && !st->cu.capture_stuck) {
            (void)rt_dlpack_pool_sync(st);
        }
        rt_cuda_destroy_event_safe(st, &st->dlpack_pool_ev);
        st->dlpack_pool_ev_pending = false;
        dev_free_ok = !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuMemFree_v2 != NULL;
        if (dev_free_ok) {
            for (int i = 0; i < st->cu_pool_len; ++i) {
                if (st->cu_pool[i].dev_ptr) {
                    st->cu.cuMemFree_v2(st->cu_pool[i].dev_ptr);
                }
            }
        }
        st->cu_pool_len = 0;
        st->cu_pool_bytes = 0;
        {
            RtDeferredWsChunk *dch = st->cu.deferred_private_ws_head;
            st->cu.deferred_private_ws_head = NULL;
            st->cu.deferred_private_ws_tail = NULL;
            while (dch) {
                RtDeferredWsChunk *next = dch->next;
                if (dev_free_ok) {
                    for (int i = 0; i < dch->count; ++i) {
                        if (dch->ptrs[i]) (void)st->cu.cuMemFree_v2(dch->ptrs[i]);
                    }
                }
                free(dch);
                dch = next;
            }
            free(st->cu.restore_quarantine_slot);
            st->cu.restore_quarantine_slot = NULL;
        }

        rt_cuda_destroy_stream_safe(st, &st->cu.stream);
        if (st->cu.ctx) {
            (void)st->cu.cuCtxSetCurrent(NULL);
            st->cu.cuDevicePrimaryCtxRelease(st->cu.dev);
            st->cu.ctx = NULL;
        }
    } else {
        rt_cublas_shutdown(st);
        st->cu.hsoc_rms_mod = NULL;
        st->cu.hsoc_rms_d8192 = NULL;
        st->cu.hsoc_rms_gen = NULL;
        st->cu.hsoc_rms_state = 0;
        if (st->cu.sm90a_wgmma && st->cu.sm90a_wgmma_free) {
            st->cu.sm90a_wgmma_free(st, st->cu.sm90a_wgmma);
        }
        st->cu.sm90a_wgmma = NULL;
        st->cu.sm90a_wgmma_free = NULL;
        st->cu.sm90a_tried = false;
        RtDeferredWsChunk *dch = st->cu.deferred_private_ws_head;
        st->cu.deferred_private_ws_head = NULL;
        st->cu.deferred_private_ws_tail = NULL;
        while (dch) {
            RtDeferredWsChunk *next = dch->next;
            free(dch);
            dch = next;
        }
        free(st->cu.restore_quarantine_slot);
        st->cu.restore_quarantine_slot = NULL;
    }

    if (st->cu.dl_handle) {
        if (st->cu.is_capturing || st->cu.capture_stuck) {
            /* Keep the CUDA driver DSO mapped while an abandoned capture holds live driver objects. */
            (void)rt_cublas_defer_stuck_handle(st->cu.dl_handle);
        } else {
            if (rt_cu_dl_ref_dec(st->cu.dl_handle) == 0) rt_nccl_p2p_on_cuda_dlclose(st->cu.dl_handle);
            dlclose(st->cu.dl_handle);
        }
        st->cu.dl_handle = NULL;
    }
    st->cu.loaded = false;
    st->is_cuda = false;
}

/* CUDA Graph capture hooks for the device pool (defined in rt_cuda_graph.h). */
static bool rt_cgraph_reserve_owned(RtState *st);
static void rt_cgraph_note_alloc(RtState *st, CUdeviceptr p);
static bool rt_cgraph_park_free(RtState *st, CUdeviceptr p, size_t alloc_bytes);
static CUresult rt_cuda_mem_alloc_cap_safe(RtState *st, CUdeviceptr *p, size_t bytes);
static bool rt_streams_drain_all(RtState *st, bool teardown); /* rt_cuda_streams.h */
static void rt_streams_release_dev(RtState *st, CUdeviceptr p); /* rt_cuda_streams.h */
static bool rt_streams_wait_comm(RtState *st, bool teardown); /* rt_cuda_streams.h */
static bool rt_streams_sync_local(RtState *st); /* rt_cuda_streams.h */
static void rt_streams_free_parked(RtState *st); /* rt_cuda_streams.h */
static bool rt_streams_has_parked(const RtState *st); /* rt_cuda_streams.h */
static bool rt_plan_join_async_all(RtState *st); /* rt_plan.h (CR11-W5) */

/* CR11-W5: records a block handed out during a plan's own CUDA Graph capture (rt_cuda_cg_patch.h
 * proves single ownership from it). A failed growth marks the log incomplete: patching then
 * treats every captured output as shared and keeps it staged. */
static void rt_cg_alloc_log_note(RtState *st, CUdeviceptr p, size_t bytes) {
    RtCgAllocLog *lg = &st->cg_alloc_log;
    if (!lg->active || lg->overflow) return;
    if (lg->n == lg->cap) {
        if (lg->cap < 0 || lg->cap >= (1 << 24)) { lg->overflow = true; return; }
        int cap = lg->cap ? lg->cap * 2 : 256;
        CUdeviceptr *np = (CUdeviceptr *)realloc(lg->ptrs, (size_t)cap * sizeof(*np));
        if (np) lg->ptrs = np;
        size_t *nb = np ? (size_t *)realloc(lg->bytes, (size_t)cap * sizeof(*nb)) : NULL;
        if (nb) lg->bytes = nb;
        if (!np || !nb) { lg->overflow = true; return; }
        lg->cap = cap;
    }
    lg->ptrs[lg->n] = p;
    lg->bytes[lg->n] = bytes;
    lg->n++;
}

/* CR11-W5: opens (or with on == false closes and frees) the capture allocation log. */
static void rt_cg_alloc_log_set(RtState *st, bool on) {
    RtCgAllocLog *lg = &st->cg_alloc_log;
    free(lg->ptrs);
    free(lg->bytes);
    memset(lg, 0, sizeof(*lg));
    lg->active = on;
}

/* CR11-W5: proves no queued work can still touch an idle pooled block before it goes back to the
 * driver: joins every unjoined PLAN_RUN ASYNC / DLPack async replay on the stream it ran on, the comm
 * streams, the selected stream (possibly an adopted caller stream the stream table does not track)
 * and the session's known streams, and only then frees the parked pool-full blocks (as
 * rt_streams_drain_all, with the selected stream joined first). False when a join failed or timed out. */
static bool rt_cu_pool_join(RtState *st) {
    if (st->poisoned || !st->cu.cuStreamSynchronize || !rt_dlpack_pool_sync(st) ||
        !rt_plan_join_async_all(st)) {
        return false;
    }
    if (!rt_streams_wait_comm(st, false)) return false;
    if (st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS) {
        st->poisoned = true;
        return false;
    }
    if (st->cu.nvfp4_aux_stream) {
        if (st->cu.cuStreamSynchronize(st->cu.nvfp4_aux_stream) != CUDA_SUCCESS) {
            st->poisoned = true;
            return false;
        }
        st->cu.nvfp4_deq_rec[0] = false;
        st->cu.nvfp4_deq_rec[1] = false;
    }
    if (!rt_streams_sync_local(st)) return false;
    rt_streams_free_parked(st);
    return true;
}

/* rt_cu_pool_join behind the RtState hook rt_common.h's rt_cuda_retry_oom calls. */
static bool rt_cu_pool_join_hook(void *st) {
    return rt_cu_pool_join((RtState *)st);
}

static bool rt_cuda_alloc_dev(RtState *st, size_t nbytes, CUdeviceptr *out_ptr, size_t *out_alloc) {
    size_t alloc = rt_cuda_align_alloc(nbytes);
    if (!rt_cgraph_reserve_owned(st)) return false;
    if (!st->cu.is_capturing && st->dlpack_pool_ev_pending &&
        !(st->dlpack_eager_active && st->dlpack_eager_stream == st->cu.stream)) {
        if (!rt_dlpack_pool_wait_stream(st, st->cu.stream)) return false;
    }
    for (int i = 0; i < st->cu_pool_len; ++i) {
        if (st->cu_pool[i].alloc_bytes == alloc) {
            CUdeviceptr p = st->cu_pool[i].dev_ptr;
            st->last_alloc_free_epoch = st->cu_pool[i].free_epoch;
            st->cu_pool[i] = st->cu_pool[st->cu_pool_len - 1];
            st->cu_pool_len--;
            st->cu_pool_bytes -= alloc;
            st->cuda_reuses++;
            rt_cgraph_note_alloc(st, p);
            rt_cg_alloc_log_note(st, p, alloc); /* CR11-W5 */
            *out_ptr = p;
            *out_alloc = alloc;
            return true;
        }
    }
    CUdeviceptr p = 0;
    if (rt_cuda_mem_alloc_cap_safe(st, &p, alloc) != CUDA_SUCCESS) {
        /* Never drain the pool mid-capture: its blocks may back captured work. */
        /* Parked pool-full frees (rt_cuda_streams.h) are reclaimable VRAM too. */
        if ((st->cu_pool_len > 0 || rt_streams_has_parked(st)) && !st->cu.is_capturing) {
            /* A pooled block may last have been used on any stream (STREAM_SET, comm stream),
             * not just the selected one: drain all of them before cuMemFree (CR11-W5: and join any
             * pending async replay and the selected caller stream). */
            if (!rt_cu_pool_join(st)) return false;
            for (int i = 0; i < st->cu_pool_len; ++i) {
                if (st->cu_pool[i].dev_ptr) {
                    st->cu.cuMemFree_v2(st->cu_pool[i].dev_ptr);
                }
            }
            st->cu_pool_oom_flushes++; /* CR11-W5 */
            st->cu_pool_trimmed_bytes += st->cu_pool_bytes;
            st->cu_pool_evictions += (uint64_t)st->cu_pool_len;
            st->cu_pool_len = 0;
            st->cu_pool_bytes = 0;
            if (st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS) return false;
        } else {
            return false;
        }
    }
    st->last_alloc_free_epoch = 0;
    st->cuda_allocs++;
    rt_cgraph_note_alloc(st, p);
    rt_cg_alloc_log_note(st, p, alloc); /* CR11-W5 */
    *out_ptr = p;
    *out_alloc = alloc;
    return true;
}

/* CR11-W5: true while idle cu_pool blocks may be returned to the driver: never inside a capture
 * (pool blocks may back captured work), during PLAN_RUN's pre-capture warm-up reservation, or once
 * the session is poisoned (in-flight work may still touch them; the context release reclaims). */
static bool rt_cu_pool_reclaimable(const RtState *st) {
    return st->is_cuda && st->cu.loaded && st->cu.cuMemFree_v2 && !st->cu.is_capturing && !st->poisoned &&
           st->plan_pool_limit == 0;
}

/* CR11-W5: frees idle cu_pool blocks, oldest free first, until at most target_bytes stay cached.
 * rt_cu_pool_join runs once first (a parked block may last have been used on any stream), so no
 * kernel can still read a freed block. Returns the bytes released; *ok (optional) is false when
 * the join failed (nothing was freed, the pool stays above target). */
static size_t rt_cu_pool_trim_bytes(RtState *st, size_t target_bytes, bool *ok) {
    if (ok) *ok = true;
    if (!rt_cu_pool_reclaimable(st) || st->cu_pool_bytes <= target_bytes || st->cu_pool_len == 0) return 0;
    if (!rt_cu_pool_join(st)) {
        if (ok) *ok = false;
        return 0;
    }
    size_t freed = 0;
    while (st->cu_pool_len > 0 && st->cu_pool_bytes > target_bytes) {
        int v = 0;
        if (target_bytes > 0) {
            for (int i = 1; i < st->cu_pool_len; ++i)
                if (st->cu_pool[i].free_epoch < st->cu_pool[v].free_epoch) v = i;
        } else {
            v = st->cu_pool_len - 1;
        }
        CudaPoolEntry e = st->cu_pool[v];
        st->cu_pool[v] = st->cu_pool[st->cu_pool_len - 1];
        st->cu_pool_len--;
        st->cu_pool_bytes = st->cu_pool_bytes >= e.alloc_bytes ? st->cu_pool_bytes - e.alloc_bytes : 0;
        if (e.dev_ptr) (void)st->cu.cuMemFree_v2(e.dev_ptr);
        freed += e.alloc_bytes;
        st->cu_pool_evictions++;
    }
    if (st->cu_pool_len == 0) st->cu_pool_bytes = 0;
    st->cu_pool_trims++;
    st->cu_pool_trimmed_bytes += freed;
    return freed;
}

/* CR11-W5: brings idle cu_pool bytes back under the cap, with hysteresis (down to 3/4 of it) so a
 * steady stream of frees just above the cap does not drain the streams on every free. */
static void rt_cu_pool_enforce_cap(RtState *st) {
    size_t cap = st->cu_pool_cap_bytes;
    if (cap == 0 || st->cu_pool_bytes <= cap) return;
    if (st->cu_pool_cap_backoff > 0) { /* a busy comm stream: do not pay its bounded wait on every free */
        st->cu_pool_cap_backoff--;
        return;
    }
    bool ok = true;
    (void)rt_cu_pool_trim_bytes(st, cap - cap / 4u, &ok);
    if (!ok) st->cu_pool_cap_backoff = 64;
}

/* CR11-W5: strict decimal MiB count for ALIEN_ML_CU_POOL_MAX_MB / CU_POOL_CAP / CU_POOL_TRIM
 * (no sign, no suffix, at most RT_CU_POOL_MAX_MB). False on anything else. */
#define RT_CU_POOL_MAX_MB (UINT64_C(1) << 24)
static bool rt_cu_pool_parse_mb(const char *s, uint64_t *out_mb) {
    if (!s || !*s || strlen(s) > 9) return false;
    uint64_t v = 0;
    for (const char *c = s; *c; ++c) {
        if (*c < '0' || *c > '9') return false;
        v = v * 10u + (uint64_t)(*c - '0');
    }
    if (v > RT_CU_POOL_MAX_MB) return false;
    *out_mb = v;
    return true;
}

/* CR11-W5 C API: sets the idle-pool cap in MiB (0 = unbounded) and trims down to it right away.
 * False when the trim's stream join failed (the cap is set, the pool may still exceed it). */
static bool rt_ctx_set_pool_cap_mb(RtState *st, uint64_t mb) {
    bool ok = true;
    if (mb > RT_CU_POOL_MAX_MB) mb = RT_CU_POOL_MAX_MB;
    st->cu_pool_cap_bytes = (size_t)(mb << 20);
    st->cu_pool_cap_backoff = 0;
    if (st->cu_pool_cap_bytes && st->cu_pool_bytes > st->cu_pool_cap_bytes)
        (void)rt_cu_pool_trim_bytes(st, st->cu_pool_cap_bytes, &ok);
    return ok;
}

/* CR11-W5 C API: frees idle pooled blocks until at most target_bytes stay cached; returns the bytes
 * freed, *ok false when the stream join failed. */
static size_t rt_ctx_trim_pool(RtState *st, size_t target_bytes, bool *ok) {
    st->cu_pool_cap_backoff = 0;
    return rt_cu_pool_trim_bytes(st, target_bytes, ok);
}

/* CR11-W5: pool telemetry snapshot shared by INFO, CU_POOL_STATS and the in-process C ABI. */
typedef struct {
    uint64_t pool_bytes, cap_bytes, entries, trims, trimmed_bytes, evictions, oom_flushes;
} RtCtxPoolStats;

/* CR11-W5 C API: fills *out from the session's pool counters. */
static void rt_ctx_pool_stats(const RtState *st, RtCtxPoolStats *out) {
    out->pool_bytes = st->cu_pool_bytes;
    out->cap_bytes = st->cu_pool_cap_bytes;
    out->entries = (uint64_t)st->cu_pool_len;
    out->trims = st->cu_pool_trims;
    out->trimmed_bytes = st->cu_pool_trimmed_bytes;
    out->evictions = st->cu_pool_evictions;
    out->oom_flushes = st->cu_pool_oom_flushes;
}

/* CR11-W5: reads ALIEN_ML_CU_POOL_MAX_MB once per session (malformed values are ignored, unbounded). */
static void rt_cu_pool_cap_from_env(RtState *st) {
    const char *e = getenv("ALIEN_ML_CU_POOL_MAX_MB");
    uint64_t mb = 0;
    if (!e || !*e) return;
    if (!rt_cu_pool_parse_mb(e, &mb)) {
        fprintf(stderr, "[alien-ml-rt] ignoring malformed ALIEN_ML_CU_POOL_MAX_MB=%s\n", e);
        return;
    }
    st->cu_pool_cap_bytes = (size_t)(mb << 20);
}

static void rt_cuda_free_dev(RtState *st, CUdeviceptr ptr, size_t alloc_bytes) {
    if (ptr == 0 || !st || st->cu.capture_stuck) return;
    if (!st->cu.is_capturing && st->cu.nvfp4_aux_stream &&
        (st->cu.nvfp4_deq_rec[0] || st->cu.nvfp4_deq_rec[1])) {
        if (st->cu.cuStreamSynchronize &&
            st->cu.cuStreamSynchronize(st->cu.nvfp4_aux_stream) == CUDA_SUCCESS) {
            st->cu.nvfp4_deq_rec[0] = false;
            st->cu.nvfp4_deq_rec[1] = false;
        } else {
            st->poisoned = true;
        }
    }
    if (rt_cgraph_park_free(st, ptr, alloc_bytes)) return;
    /* CR11-W5: a block larger than the whole idle cap is never parked. It goes back to the driver only
     * once rt_cu_pool_join proved no async replay or adopted caller stream can still touch it; a failed
     * join frees nothing here and falls back to the regular pool-or-park path below. */
    if (st->cu_pool_cap_bytes && alloc_bytes > st->cu_pool_cap_bytes && rt_cu_pool_reclaimable(st)) {
        if (rt_cu_pool_join(st)) {
            (void)st->cu.cuMemFree_v2(ptr);
            st->cu_pool_evictions++;
            st->cu_pool_trimmed_bytes += alloc_bytes;
            return;
        }
    }
    if (st->cu_pool_len < rt_cu_pool_limit(st)) { /* CR5-W1 */
        st->cu_pool[st->cu_pool_len].alloc_bytes = alloc_bytes;
        st->cu_pool[st->cu_pool_len].dev_ptr = ptr;
        st->cu_pool[st->cu_pool_len].free_epoch = st->comp_epoch ? st->comp_epoch : 1u;
        st->cu_pool_len++;
        st->cu_pool_bytes += alloc_bytes;
        if (st->cu_pool_cap_bytes && st->cu_pool_bytes > st->cu_pool_cap_bytes) rt_cu_pool_enforce_cap(st);
    } else {
        /* The block may still be in use on any stream, not only the selected one. */
        rt_streams_release_dev(st, ptr);
    }
}

#include "rt_cuda_colred.h" /* CR5-W1: block-tiled column reduction (needs the pool above). */

static bool rt_setup_cache_dir(RtState *st, char *errbuf, size_t errsz) {
    char path[PATH_MAX];
    const char *xdg = getenv("XDG_CACHE_HOME");
    int n;

    if (xdg && xdg[0] == '/') {
        if (mkdir(xdg, 0700) != 0 && errno != EEXIST) {
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "mkdir(%s) failed: %s", xdg, strerror(errno));
            }
            return false;
        }
        n = snprintf(path, sizeof(path), "%s/alien-ml", xdg);
    } else {
        n = snprintf(path, sizeof(path), "/tmp/alien-ml-cache-%lu", (unsigned long)getuid());
    }

    if (n < 0 || (size_t)n >= sizeof(path)) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cache dir path too long");
        return false;
    }

    if (mkdir(path, 0700) != 0 && errno != EEXIST) {
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "mkdir(%.128s) failed: %.64s", path, strerror(errno));
        }
        return false;
    }

    struct stat sb;
    if (lstat(path, &sb) != 0) {
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "lstat(%.128s) failed: %.64s", path, strerror(errno));
        }
        return false;
    }

    if (!S_ISDIR(sb.st_mode) || sb.st_uid != getuid() || (sb.st_mode & 077) != 0) {
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "unsafe cache dir %.128s (mode=%o uid=%lu)",
                     path, (unsigned)(sb.st_mode & 0777), (unsigned long)sb.st_uid);
        }
        return false;
    }

    memcpy(st->cache_dir, path, (size_t)n + 1);
    return true;
}

static bool rt_sha256_file(const char *path, char out_hex[65]) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return false;
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode)) {
        close(fd);
        return false;
    }
    RtSha256 ctx;
    rt_sha256_init(&ctx);
    uint8_t buf[8192];
    for (;;) {
        ssize_t r = read(fd, buf, sizeof(buf));
        if (r < 0) {
            if (errno == EINTR) continue;
            close(fd);
            return false;
        }
        if (r == 0) break;
        rt_sha256_update(&ctx, buf, (size_t)r);
    }
    close(fd);
    rt_sha256_hex(&ctx, out_hex);
    return true;
}

static bool rt_verify_cached_so(const char *so_path, const char *sha_path) {
    int fd = open(sha_path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return false;
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode)) {
        close(fd);
        return false;
    }
    char expected[66];
    size_t got = 0;
    while (got < 65) {
        ssize_t r = read(fd, expected + got, 65 - got);
        if (r < 0) {
            if (errno == EINTR) continue;
            close(fd);
            return false;
        }
        if (r == 0) break;
        got += (size_t)r;
    }
    close(fd);
    if (got < 64) return false;
    expected[64] = '\0';

    char actual[65];
    if (!rt_sha256_file(so_path, actual)) return false;
    return memcmp(expected, actual, 64) == 0;
}

/* Counts .param declarations for the requested entry before launch. Returns -1
 * for a missing entry or an unterminated parameter list. */
static int rt_ptx_entry_param_count(const char *ptx, const char *name) {
    const char *s = rt_ptx_find_entry(ptx, name);
    if (!s) return -1;
    if (*s != '(') return 0;
    int count = 0;
    for (s++;;) {
        s = rt_ptx_skip_ws(s);
        if (!s || !*s) return -1;
        if (*s == ')') return count;
        if (strncmp(s, ".param", 6) == 0 && !rt_ptx_ident_char(s[6])) {
            count++;
            s += 6;
        } else {
            s++;
        }
    }
}

/* Raw host ISA words that decide what `gcc -march=native` may emit for a C11 kernel. */
typedef struct {
    uint32_t words[32];
    int nwords;
} RtIsaFingerprint;

/* Appends one 32-bit word to fp (bounded by the fixed word array). */
static inline void rt_isa_push(RtIsaFingerprint *fp, uint32_t w) {
    if (fp->nwords < (int)(sizeof(fp->words) / sizeof(fp->words[0]))) fp->words[fp->nwords++] = w;
}

/* Fingerprints the host from raw CPUID feature leaves plus the OS-enabled XSAVE state (XCR0),
 * the same inputs gcc's -march=native detection reads: vendor and max leaf, leaf 1 signature,
 * ECX and EDX (EBX is skipped: it carries the per-core APIC id), leaf 7 subleaves 0 and 1, leaf
 * 0xD subleaf 1, leaf 0x24 (AVX10), and extended leaves 0x80000001 and 0x80000008. Two hosts
 * share compiled kernels only when every word matches, so an object built with, e.g., the
 * AVX512-VBMI/VBMI2/BITALG/VPOPCNTDQ/GFNI/VAES/VPCLMULQDQ of an Ice Lake can never be dlopen'ed
 * on a Cascade Lake (and SIGILL) through a shared XDG cache directory. */
static void rt_isa_fingerprint(RtIsaFingerprint *fp) {
    memset(fp, 0, sizeof(*fp));
#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
    unsigned int a = 0, b = 0, c = 0, d = 0;
    unsigned int max_leaf = __get_cpuid_max(0, NULL);
    rt_isa_push(fp, 0x86u);
    if (max_leaf == 0) return;
    __cpuid(0, a, b, c, d);
    rt_isa_push(fp, a); rt_isa_push(fp, b); rt_isa_push(fp, c); rt_isa_push(fp, d);
    __cpuid(1, a, b, c, d);
    rt_isa_push(fp, a); rt_isa_push(fp, c); rt_isa_push(fp, d);
    if ((c & (1u << 27)) != 0) {
        uint32_t xlo = 0, xhi = 0;
        __asm__ __volatile__("xgetbv" : "=a"(xlo), "=d"(xhi) : "c"(0u));
        rt_isa_push(fp, xlo); rt_isa_push(fp, xhi);
    } else {
        rt_isa_push(fp, 0u); rt_isa_push(fp, 0u);
    }
    if (max_leaf >= 7u) {
        __cpuid_count(7, 0, a, b, c, d);
        unsigned int max_sub7 = a;
        rt_isa_push(fp, a); rt_isa_push(fp, b); rt_isa_push(fp, c); rt_isa_push(fp, d);
        if (max_sub7 >= 1u) {
            __cpuid_count(7, 1, a, b, c, d);
            rt_isa_push(fp, a); rt_isa_push(fp, b); rt_isa_push(fp, c); rt_isa_push(fp, d);
        }
    }
    if (max_leaf >= 0xDu) {
        __cpuid_count(0xD, 1, a, b, c, d);
        rt_isa_push(fp, a);
    }
    if (max_leaf >= 0x24u) {
        __cpuid_count(0x24, 0, a, b, c, d);
        rt_isa_push(fp, a); rt_isa_push(fp, b);
    }
    unsigned int max_ext = __get_cpuid_max(0x80000000u, NULL);
    rt_isa_push(fp, max_ext);
    if (max_ext >= 0x80000001u) {
        __cpuid(0x80000001u, a, b, c, d);
        rt_isa_push(fp, c); rt_isa_push(fp, d);
    }
    if (max_ext >= 0x80000008u) {
        __cpuid(0x80000008u, a, b, c, d);
        rt_isa_push(fp, b);
    }
#elif defined(__aarch64__) && defined(__linux__)
    /* Preserve Batch B's Linux AArch64 feature split, including upper HWCAP bits. */
    uint64_t hwcap = getauxval(AT_HWCAP);
    uint64_t hwcap2 = getauxval(AT_HWCAP2);
    rt_isa_push(fp, 0xa64u);
    rt_isa_push(fp, (uint32_t)hwcap);
    rt_isa_push(fp, (uint32_t)(hwcap >> 32));
    rt_isa_push(fp, (uint32_t)hwcap2);
    rt_isa_push(fp, (uint32_t)(hwcap2 >> 32));
#elif defined(__aarch64__)
    rt_isa_push(fp, 0xa64u);
#else
    rt_isa_push(fp, 0u);
#endif
}

/* Content-addressed C11 kernel cache key: sha256(compile-flag tag | host ISA words | prologue |
 * source). The tag records the -mfma choice, the ISA words keep -march=native objects
 * per-CPU-feature-set, and the shared prologue compiled ahead of every kernel is hashed too. */
static void rt_c11_cache_key(const RtIsaFingerprint *fp, bool use_fma,
                             const uint8_t *code, size_t code_len, char out_hex[65]) {
    static const char KEY_PREFIX[] = "c11-v14|-O3 -march=native -ffp-contract=off -fno-fast-math -fno-math-errno -fno-trapping-math|";
    static const char KEY_FMA[] = "c11-v14|-O3 -march=native -ffp-contract=off -fno-fast-math -fno-math-errno -fno-trapping-math -mfma|";
    RtSha256 ctx;
    rt_sha256_init(&ctx);
    if (use_fma) rt_sha256_update(&ctx, KEY_FMA, sizeof(KEY_FMA) - 1);
    else rt_sha256_update(&ctx, KEY_PREFIX, sizeof(KEY_PREFIX) - 1);
    uint8_t isa[4 + sizeof(fp->words)];
    size_t nw = (fp->nwords > 0) ? (size_t)fp->nwords : 0u;
    if (nw > sizeof(fp->words) / sizeof(fp->words[0])) nw = sizeof(fp->words) / sizeof(fp->words[0]);
    isa[0] = (uint8_t)nw; isa[1] = 'i'; isa[2] = 's'; isa[3] = 'a';
    for (size_t i = 0; i < nw; ++i) {
        uint32_t w = fp->words[i];
        isa[4 + 4 * i + 0] = (uint8_t)(w & 0xffu);
        isa[4 + 4 * i + 1] = (uint8_t)((w >> 8) & 0xffu);
        isa[4 + 4 * i + 2] = (uint8_t)((w >> 16) & 0xffu);
        isa[4 + 4 * i + 3] = (uint8_t)((w >> 24) & 0xffu);
    }
    rt_sha256_update(&ctx, isa, 4 + 4 * nw);
    rt_sha256_update(&ctx, "|", 1);
    rt_sha256_update(&ctx, ALIEN_KERNEL_PROLOGUE, sizeof(ALIEN_KERNEL_PROLOGUE) - 1);
    if (code_len > 0 && code) rt_sha256_update(&ctx, code, code_len);
    rt_sha256_hex(&ctx, out_hex);
}

static bool rt_cuda_kernel_prepare_smem(RtState *st, RtKernel *k, uint32_t smem_bytes,
                                        char *errcode, char *errbuf, size_t errsz);

static inline uint64_t rt_fnv1a_bytes(uint64_t h, const void *data, size_t len) {
    const uint8_t *p = (const uint8_t *)data;
    for (size_t i = 0; i < len; ++i) {
        h ^= (uint64_t)p[i];
        h *= 1099511628211ULL;
    }
    return h;
}

/* Identity hash for kernel dedup (omits dyn_smem_bytes so reloads with higher dyn_smem upgrade in place). */
static uint64_t rt_kernel_identity_hash(bool is_ptx, const char *name,
                                        uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
                                        int naliases, const RtAlias *aliases, const char code_sha[65]) {
    uint64_t h = 14695981039346656037ULL;
    uint8_t ptx_b = is_ptx ? 1u : 0u;
    h = rt_fnv1a_bytes(h, &ptx_b, sizeof(ptx_b));
    h = rt_fnv1a_bytes(h, name, strlen(name) + 1u);
    h = rt_fnv1a_bytes(h, &bx, sizeof(bx));
    h = rt_fnv1a_bytes(h, &by, sizeof(by));
    h = rt_fnv1a_bytes(h, &bz, sizeof(bz));
    h = rt_fnv1a_bytes(h, &smem_bytes, sizeof(smem_bytes));
    h = rt_fnv1a_bytes(h, &naliases, sizeof(naliases));
    if (naliases > 0 && aliases) {
        h = rt_fnv1a_bytes(h, aliases, (size_t)naliases * sizeof(RtAlias));
    }
    h = rt_fnv1a_bytes(h, code_sha, 64u);
    return h;
}

static bool rt_kernel_identity_eq(const RtKernel *ek, bool is_ptx, const char *name,
                                  uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
                                  int naliases, const RtAlias *aliases, const char code_sha[65]) {
    if (!ek->in_use || ek->is_ptx != is_ptx ||
        ek->bx != bx || ek->by != by || ek->bz != bz ||
        ek->smem_bytes != smem_bytes || ek->naliases != naliases ||
        strcmp(ek->name, name) != 0 || strcmp(ek->code_sha, code_sha) != 0) {
        return false;
    }
    for (int a = 0; a < naliases; ++a) {
        if (!aliases ||
            ek->aliases[a].ro_idx != aliases[a].ro_idx ||
            ek->aliases[a].mut_idx != aliases[a].mut_idx) {
            return false;
        }
    }
    return true;
}

static void rt_kernel_ht_rehash(RtState *st) {
    memset(st->kernel_ht, 0, sizeof(st->kernel_ht));
    st->kernel_ht_used = 0;
    for (int i = 1; i < RT_MAX_KERNELS; ++i) {
        st->kernels[i].ht_pos_plus1 = 0;
    }
    for (int i = 1; i < RT_MAX_KERNELS; ++i) {
        RtKernel *ek = &st->kernels[i];
        if (!ek->in_use) continue;
        uint64_t h = rt_kernel_identity_hash(ek->is_ptx, ek->name, ek->bx, ek->by, ek->bz,
                                             ek->smem_bytes, ek->naliases, ek->aliases, ek->code_sha);
        uint32_t pos = (uint32_t)h & RT_KERNEL_HASH_MASK;
        for (uint32_t step = 0; step < RT_KERNEL_HASH_SIZE; ++step) {
            if (st->kernel_ht[pos] == RT_KERNEL_HT_EMPTY) {
                st->kernel_ht[pos] = (int16_t)i;
                ek->ht_pos_plus1 = (uint16_t)(pos + 1u);
                st->kernel_ht_used++;
                break;
            }
            pos = (pos + 1u) & RT_KERNEL_HASH_MASK;
        }
    }
}

/* Rebuilds the O(1) LIFO free-ID stack and live kernel count after bulk teardown. */
static void rt_kernel_free_rebuild(RtState *st) {
    st->kernel_free_top = 0;
    st->kernel_count = 0;
    int max_used = 0;
    for (int i = 1; i < RT_MAX_KERNELS; ++i) {
        if (st->kernels[i].in_use) {
            st->kernel_count++;
            max_used = i;
        }
    }
    st->kernel_bump = max_used;
    for (int i = max_used; i >= 1; --i) {
        if (!st->kernels[i].in_use) {
            st->kernel_free_stack[st->kernel_free_top++] = (uint16_t)i;
        }
    }
}

static int rt_kernel_ht_find(RtState *st, uint64_t h, bool is_ptx, const char *name,
                             uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
                             int naliases, const RtAlias *aliases, const char code_sha[65]) {
    uint32_t pos = (uint32_t)h & RT_KERNEL_HASH_MASK;
    for (uint32_t step = 0; step < RT_KERNEL_HASH_SIZE; ++step) {
        int16_t s = st->kernel_ht[pos];
        if (s == RT_KERNEL_HT_EMPTY) return 0;
        if (s > 0 && s < RT_MAX_KERNELS &&
            rt_kernel_identity_eq(&st->kernels[s], is_ptx, name, bx, by, bz, smem_bytes,
                                  naliases, aliases, code_sha)) {
            return (int)s;
        }
        pos = (pos + 1u) & RT_KERNEL_HASH_MASK;
    }
    return 0;
}

static void rt_kernel_ht_insert(RtState *st, int slot) {
    if (slot <= 0 || slot >= RT_MAX_KERNELS) return;
    if (st->kernel_ht_used >= (RT_KERNEL_HASH_SIZE * 3) / 4) {
        rt_kernel_ht_rehash(st);
    }
    RtKernel *k = &st->kernels[slot];
    uint64_t h = rt_kernel_identity_hash(k->is_ptx, k->name, k->bx, k->by, k->bz,
                                         k->smem_bytes, k->naliases, k->aliases, k->code_sha);
    uint32_t pos = (uint32_t)h & RT_KERNEL_HASH_MASK;
    int32_t first_tomb = -1;
    for (uint32_t step = 0; step < RT_KERNEL_HASH_SIZE; ++step) {
        int16_t s = st->kernel_ht[pos];
        if (s == (int16_t)slot) {
            k->ht_pos_plus1 = (uint16_t)(pos + 1u);
            return;
        }
        if (s == RT_KERNEL_HT_TOMB && first_tomb < 0) {
            first_tomb = (int32_t)pos;
        } else if (s == RT_KERNEL_HT_EMPTY) {
            if (first_tomb >= 0) {
                st->kernel_ht[first_tomb] = (int16_t)slot;
                k->ht_pos_plus1 = (uint16_t)((uint32_t)first_tomb + 1u);
            } else {
                st->kernel_ht[pos] = (int16_t)slot;
                k->ht_pos_plus1 = (uint16_t)(pos + 1u);
                st->kernel_ht_used++;
            }
            return;
        }
        pos = (pos + 1u) & RT_KERNEL_HASH_MASK;
    }
    if (first_tomb >= 0) {
        st->kernel_ht[first_tomb] = (int16_t)slot;
        k->ht_pos_plus1 = (uint16_t)((uint32_t)first_tomb + 1u);
    }
}

static void rt_kernel_ht_remove(RtState *st, int slot) {
    if (slot <= 0 || slot >= RT_MAX_KERNELS) return;
    RtKernel *k = &st->kernels[slot];
    uint16_t p1 = k->ht_pos_plus1;
    k->ht_pos_plus1 = 0;
    if (p1 == 0u) return;
    uint32_t pos = (uint32_t)(p1 - 1u);
    if (pos < RT_KERNEL_HASH_SIZE && st->kernel_ht[pos] == (int16_t)slot) {
        st->kernel_ht[pos] = RT_KERNEL_HT_TOMB;
    }
}

/* Frees one kernel slot in O(1), releasing its CUDA module or dlopen handle, tombstoning
 * its dedup entry, and pushing its slot ID onto the O(1) LIFO free-ID stack. */
static inline bool rt_kernel_free_slot(RtState *st, int slot) {
    if (!st || slot <= 0 || slot >= RT_MAX_KERNELS || !st->kernels[slot].in_use) return false;
    RtKernel *k = &st->kernels[slot];
    rt_kernel_ht_remove(st, slot);
    if (k->is_ptx && k->cu_mod) {
        rt_cuda_unload_mod_safe(st, &k->cu_mod);
    } else if (!k->is_ptx && k->dl_handle) {
        dlclose(k->dl_handle);
    }
    memset(k, 0, sizeof(*k));
    if (st->kernel_count > 0) st->kernel_count--;
    if (st->kernel_free_top < RT_MAX_KERNELS) {
        st->kernel_free_stack[st->kernel_free_top++] = (uint16_t)slot;
    }
    return true;
}

static int rt_kernel_load(RtState *st, bool is_ptx, const char *name,
                          uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
                          uint32_t dyn_smem_bytes,
                          int naliases, const RtAlias *aliases,
                          const uint8_t *code, size_t code_len,
                          char *errcode, char *errbuf, size_t errsz) {
    if (!name || !name[0] || strlen(name) >= sizeof(st->kernels[0].name) ||
        bx == 0 || by == 0 || bz == 0 ||
        naliases < 0 || naliases > RT_MAX_ALIASES) {
        if (errcode) strcpy(errcode, "ERR_INVALID");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "invalid kernel_load args");
        return -1;
    }
    if (!is_ptx && dyn_smem_bytes > 0u) {
        if (errcode) strcpy(errcode, "ERR_UNSUPPORTED");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "DYN_SMEM opt-in requires a PTX kernel");
        return -1;
    }
    if (is_ptx && st->cu.is_capturing) {
        if (errcode) strcpy(errcode, "ERR_CAPTURE");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cannot load PTX during capture");
        return -1;
    }

    RtSha256 code_ctx;
    rt_sha256_init(&code_ctx);
    if (code_len > 0 && code) {
        rt_sha256_update(&code_ctx, code, code_len);
    }
    char code_sha[65];
    rt_sha256_hex(&code_ctx, code_sha);

    /* O(1) amortized dedup lookup via per-session open-addressed hash table */
    uint64_t kh = rt_kernel_identity_hash(is_ptx, name, bx, by, bz, smem_bytes, naliases, aliases, code_sha);
    int hit = rt_kernel_ht_find(st, kh, is_ptx, name, bx, by, bz, smem_bytes, naliases, aliases, code_sha);
    if (hit > 0) {
        if (is_ptx && dyn_smem_bytes > 0u) {
            if (!rt_cuda_kernel_prepare_smem(st, &st->kernels[hit], dyn_smem_bytes, errcode, errbuf, errsz)) {
                return -1;
            }
        }
        return hit;
    }

    /* Strict O(1) slot allocation via live-count cap + LIFO free-ID stack + high-water bump.
     * Slot state is committed only after compilation/module load succeeds, so failed loads
     * never leak slot IDs. */
    if (st->kernel_count >= RT_MAX_KERNELS - 1) {
        if (errcode) strcpy(errcode, "ERR_LIMIT");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "kernel table full");
        return -1;
    }
    bool from_stack = (st->kernel_free_top > 0);
    int slot = from_stack ? (int)st->kernel_free_stack[st->kernel_free_top - 1]
                          : (st->kernel_bump + 1);
    if (slot <= 0 || slot >= RT_MAX_KERNELS || st->kernels[slot].in_use) {
        /* Defensive self-heal if caller mutated st->kernels[] directly; never happens in normal flow. */
        rt_kernel_free_rebuild(st);
        if (st->kernel_count >= RT_MAX_KERNELS - 1) {
            if (errcode) strcpy(errcode, "ERR_LIMIT");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "kernel table full");
            return -1;
        }
        from_stack = (st->kernel_free_top > 0);
        slot = from_stack ? (int)st->kernel_free_stack[st->kernel_free_top - 1]
                          : (st->kernel_bump + 1);
    }

    RtKernel *k = &st->kernels[slot];
    memset(k, 0, sizeof(*k));

    if (is_ptx) {
        if (!st->is_cuda || !st->cu.loaded) {
            if (errcode) strcpy(errcode, "ERR_NO_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "PTX kernel requires CUDA");
            return -1;
        }
        char *ptx_cstr = (char *)malloc(code_len + 1);
        if (!ptx_cstr) {
            if (errcode) strcpy(errcode, "ERR_OOM");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "OOM copying PTX");
            return -1;
        }
        if (code_len > 0) memcpy(ptx_cstr, code, code_len);
        ptx_cstr[code_len] = '\0';
        int ptx_nparams = rt_ptx_entry_param_count(ptx_cstr, name);
        if (ptx_nparams < 0) {
            /* Fail closed: without a parameter count every launch would go unchecked
             * and cuLaunchKernel could read past the supplied argument array. */
            free(ptx_cstr);
            if (errcode) strcpy(errcode, "ERR_COMPILE");
            if (errbuf && errsz > 0)
                snprintf(errbuf, errsz, "PTX has no parseable .entry %.128s parameter list", name);
            return -1;
        }

        CUmodule mod = NULL;
        CUresult r = st->cu.cuModuleLoadDataEx(&mod, ptx_cstr, 0, NULL, NULL);
        free(ptx_cstr);
        if (r != CUDA_SUCCESS) {
            if (errcode) strcpy(errcode, "ERR_COMPILE");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx failed: %d", r);
            return -1;
        }

        CUfunction fn = NULL;
        r = st->cu.cuModuleGetFunction(&fn, mod, name);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            if (errcode) strcpy(errcode, "ERR_COMPILE");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", name, r);
            return -1;
        }

        k->cu_mod = mod;
        k->cu_fn = fn;
        k->ptx_nparams = ptx_nparams;
        k->cpu_nargs = -1;
        k->static_smem_bytes = 0u;
        k->static_smem_known = false;
        k->configured_max_dyn_smem = 0u;
        if (st->cu.cuFuncGetAttribute) {
            int st_smem = 0;
            if (st->cu.cuFuncGetAttribute(&st_smem, CU_FUNC_ATTRIBUTE_SHARED_SIZE_BYTES, fn) == CUDA_SUCCESS &&
                st_smem >= 0) {
                k->static_smem_bytes = (uint32_t)st_smem;
                k->static_smem_known = true;
            }
        }
        /* Kernels with >= RT_CU_CARVEOUT_MIN_SMEM_BYTES (48,640 B, e.g. 2-CTA/SM Tensor Core
         * FlashAttention/Conv3x3) need the 100% SMEM carveout hint so SM80+ allocates >= 100 KiB
         * SMEM per SM instead of capping occupancy at 1 CTA/SM; smaller kernels keep the default split. */
#define RT_CU_CARVEOUT_MIN_SMEM_BYTES 48640u
        if (k->static_smem_known && k->static_smem_bytes >= RT_CU_CARVEOUT_MIN_SMEM_BYTES &&
            st->cu.cuFuncSetAttribute) {
            (void)st->cu.cuFuncSetAttribute(fn, CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
        }
        /* Validate combined static+dynamic SMEM against opt-in ceiling and pre-configure dynamic opt-in
         * at PTX load time (before CUDA Graph capture) only when caller explicitly requests dyn_smem_bytes > 0.
         * Legacy smem_bytes remains a static GIR hint with zero dynamic opt-in. */
        k->is_ptx = true;
        if (dyn_smem_bytes > 0u) {
            if (!rt_cuda_kernel_prepare_smem(st, k, dyn_smem_bytes, errcode, errbuf, errsz)) {
                st->cu.cuModuleUnload(mod);
                k->cu_mod = NULL;
                k->cu_fn = NULL;
                k->is_ptx = false;
                return -1;
            }
        }
        /* CR5-W1: only a byte-exact generated axis sum reroutes to the tiled kernel, which is
         * loaded now (never mid-capture). A user kernel sharing the name runs as loaded. */
        k->colred = rt_colred_kernel_tag(code, code_len, name, ptx_nparams, bx, by, bz, naliases);
        if (k->colred && !rt_cuda_ensure_colred_mod(st)) k->colred = RT_COLRED_NONE;
    } else {
        if (code_len > 0 &&
            (memmem(code, code_len, "#include", 8) != NULL ||
             memmem(code, code_len, "%:", 2) != NULL ||   /* digraph for '#' */
             memmem(code, code_len, "?\?=", 3) != NULL || /* trigraph for '#' under -std=c11 */
             memmem(code, code_len, "__asm", 5) != NULL ||
             memmem(code, code_len, "asm(", 4) != NULL)) {
            if (errcode) strcpy(errcode, "ERR_COMPILE");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "forbidden token in C11 kernel source");
            return -1;
        }

        /* FMA is only for explicit fma/fmaf calls. Never contract ordinary
         * multiply/add expressions. Keep the two ISA classes in separate cache entries,
         * and key every entry on the host ISA fingerprint (see rt_isa_fingerprint). */
        bool use_fma = false;
#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
        use_fma = __builtin_cpu_supports("avx") && __builtin_cpu_supports("fma");
#endif
        RtIsaFingerprint isa_fp;
        rt_isa_fingerprint(&isa_fp);
        char hex[65];
        rt_c11_cache_key(&isa_fp, use_fma, code, code_len, hex);

        char final_so[PATH_MAX];
        char final_sha[PATH_MAX];
        char lock_path[PATH_MAX];
        int n1 = snprintf(final_so, sizeof(final_so), "%s/k_%s.so", st->cache_dir, hex);
        int n2 = snprintf(final_sha, sizeof(final_sha), "%s/k_%s.sha", st->cache_dir, hex);
        int n3 = snprintf(lock_path, sizeof(lock_path), "%s/.compile.lock", st->cache_dir);
        if (n1 < 0 || (size_t)n1 >= sizeof(final_so) ||
            n2 < 0 || (size_t)n2 >= sizeof(final_sha) ||
            n3 < 0 || (size_t)n3 >= sizeof(lock_path)) {
            if (errcode) strcpy(errcode, "ERR_COMPILE");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cache path too long");
            return -1;
        }

        int lock_fd = open(lock_path, O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK, 0600);
        struct stat lsb;
        int lock_rc = -1;
        if (lock_fd >= 0 && fstat(lock_fd, &lsb) == 0 && S_ISREG(lsb.st_mode)) {
            do {
                lock_rc = flock(lock_fd, LOCK_EX);
            } while (lock_rc < 0 && errno == EINTR);
        }
        if (lock_fd < 0 || lock_rc != 0) {
            if (lock_fd >= 0) close(lock_fd);
            if (errcode) strcpy(errcode, "ERR_COMPILE");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "failed to lock kernel cache");
            return -1;
        }

        if (!rt_verify_cached_so(final_so, final_sha)) {
            int seq = ++st->next_kernel_id;
            pid_t pid = getpid();
            char tmp_c[PATH_MAX + 64], tmp_so[PATH_MAX + 64], tmp_sha[PATH_MAX + 64];
            int tc_n = snprintf(tmp_c, sizeof(tmp_c), "%s/.tmp_%ld_%d.c", st->cache_dir, (long)pid, seq);
            int ts_n = snprintf(tmp_so, sizeof(tmp_so), "%s/.tmp_%ld_%d.so", st->cache_dir, (long)pid, seq);
            int th_n = snprintf(tmp_sha, sizeof(tmp_sha), "%s/.tmp_%ld_%d.sha", st->cache_dir, (long)pid, seq);
            if (tc_n < 0 || (size_t)tc_n >= sizeof(tmp_c) ||
                ts_n < 0 || (size_t)ts_n >= sizeof(tmp_so) ||
                th_n < 0 || (size_t)th_n >= sizeof(tmp_sha)) {
                close(lock_fd);
                if (errcode) strcpy(errcode, "ERR_COMPILE");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "temp cache path too long");
                return -1;
            }

            int fd = open(tmp_c, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
            if (fd < 0) {
                close(lock_fd);
                if (errcode) strcpy(errcode, "ERR_COMPILE");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "open(%.128s) failed: %.64s", tmp_c, strerror(errno));
                return -1;
            }
            bool w_ok = rt_write_file_all(fd, ALIEN_KERNEL_PROLOGUE, sizeof(ALIEN_KERNEL_PROLOGUE) - 1) &&
                        (code_len == 0 || rt_write_file_all(fd, code, code_len));
            close(fd);
            if (!w_ok) {
                unlink(tmp_c);
                close(lock_fd);
                if (errcode) strcpy(errcode, "ERR_COMPILE");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "write temp kernel C failed");
                return -1;
            }

            pid_t child = fork();
            if (child < 0) {
                unlink(tmp_c);
                close(lock_fd);
                if (errcode) strcpy(errcode, "ERR_COMPILE");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "fork failed: %s", strerror(errno));
                return -1;
            }
            if (child == 0) {
                char *const argv_gcc[] = {
                    "gcc", "-std=c11", "-O3", "-march=native",
#if defined(__x86_64__)
                    "-mprefer-vector-width=512",
#endif
                    "-ffp-contract=off", "-fno-fast-math", "-fno-math-errno", "-fno-trapping-math",
                    "-fPIC", "-shared", "-Wall", "-Wextra", "-o", tmp_so, tmp_c, "-lm",
                    use_fma ? "-mfma" : NULL, NULL
                };
                execvp("gcc", argv_gcc);
                char *const argv_cc[] = {
                    "cc", "-std=c11", "-O3", "-march=native",
                    "-ffp-contract=off", "-fno-fast-math", "-fno-math-errno", "-fno-trapping-math",
                    "-fPIC", "-shared", "-Wall", "-Wextra", "-o", tmp_so, tmp_c, "-lm",
                    use_fma ? "-mfma" : NULL, NULL
                };
                execvp("cc", argv_cc);
                _exit(127);
            }

            int status = 0;
            while (waitpid(child, &status, 0) < 0) {
                if (errno != EINTR) break;
            }
            unlink(tmp_c);

            if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) {
                unlink(tmp_so);
                close(lock_fd);
                if (errcode) strcpy(errcode, "ERR_COMPILE");
                if (errbuf && errsz > 0) {
                    snprintf(errbuf, errsz, "C11 kernel compile failed (status=%d)", status);
                }
                return -1;
            }

            char so_hex[65];
            if (!rt_sha256_file(tmp_so, so_hex)) {
                unlink(tmp_so);
                close(lock_fd);
                if (errcode) strcpy(errcode, "ERR_COMPILE");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sha256 of compiled .so failed");
                return -1;
            }

            int sfd = open(tmp_sha, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
            if (sfd < 0) {
                unlink(tmp_so);
                close(lock_fd);
                if (errcode) strcpy(errcode, "ERR_COMPILE");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "open(%.128s) failed", tmp_sha);
                return -1;
            }
            bool sw_ok = rt_write_file_all(sfd, so_hex, 64) && rt_write_file_all(sfd, "\n", 1);
            close(sfd);
            if (!sw_ok || rename(tmp_so, final_so) != 0 || rename(tmp_sha, final_sha) != 0) {
                unlink(tmp_so);
                unlink(tmp_sha);
                close(lock_fd);
                if (errcode) strcpy(errcode, "ERR_COMPILE");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "failed to commit compiled kernel to cache");
                return -1;
            }
        }

        void *h = dlopen(final_so, RTLD_NOW | RTLD_LOCAL);
        close(lock_fd);
        if (!h) {
            if (errcode) strcpy(errcode, "ERR_COMPILE");
            if (errbuf && errsz > 0) {
                const char *dlerr = dlerror();
                snprintf(errbuf, errsz, "dlopen(%.110s) failed: %.110s",
                         final_so, dlerr ? dlerr : "unknown");
            }
            return -1;
        }
        AlienKernelFn fn = NULL;
        void *sym = dlsym(h, "alien_kernel_block");
        if (!sym) {
            dlclose(h);
            if (errcode) strcpy(errcode, "ERR_COMPILE");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "dlsym(alien_kernel_block) failed");
            return -1;
        }
        memcpy(&fn, &sym, sizeof(fn));
        k->dl_handle = h;
        k->cpu_fn = fn;
        k->cpu_nargs = -1;
        k->ptx_nparams = -1;
        void *nsym = dlsym(h, "alien_kernel_nparams");
        if (nsym) {
            int32_t np = 0;
            memcpy(&np, nsym, sizeof(np));
            if (np >= 0 && np <= RT_MAX_KERNEL_ARGS) k->cpu_nargs = np;
        }
        k->cpu_grid_fn = NULL;
        void *gsym = dlsym(h, "alien_kernel_grid");
        if (gsym) {
            AlienKernelGridFn gfn = NULL;
            memcpy(&gfn, &gsym, sizeof(gfn));
            k->cpu_grid_fn = gfn;
        }
    }

    k->in_use = true;
    k->id = slot;
    k->is_ptx = is_ptx;
    if (from_stack) {
        st->kernel_free_top--;
    } else {
        st->kernel_bump = slot;
    }
    st->kernel_count++;
    snprintf(k->name, sizeof(k->name), "%s", name);
    memcpy(k->code_sha, code_sha, sizeof(k->code_sha));
    k->bx = bx;
    k->by = by;
    k->bz = bz;
    k->smem_bytes = smem_bytes;
    k->naliases = naliases;
    if (naliases > 0 && aliases) {
        memcpy(k->aliases, aliases, (size_t)naliases * sizeof(RtAlias));
    }
    rt_kernel_ht_insert(st, slot);
    return slot;
}

typedef struct {
    AlienKernelFn fn;
    AlienKernelGridFn grid_fn;
    uint32_t gx, gy, gz;
    uint64_t gxy;
    uint64_t total;
    const AlienArg *args;
    int32_t nargs;
    _Atomic uint32_t *err_flag;
} RtCpuLaunchPoolCtx;

static void rt_cpu_launch_pool_task(void *ctx, int tid, int nthreads) {
    RtCpuLaunchPoolCtx *c = (RtCpuLaunchPoolCtx *)ctx;
    uint64_t base = c->total / (uint64_t)nthreads;
    uint64_t rem = c->total % (uint64_t)nthreads;
    uint64_t start = (uint64_t)tid * base + ((uint64_t)tid < rem ? (uint64_t)tid : rem);
    uint64_t count = base + ((uint64_t)tid < rem ? 1u : 0u);
    uint64_t end = start + count;
    if (c->gy == 1u && c->gz == 1u && c->grid_fn) {
        if (start < end) {
            c->grid_fn((uint32_t)start, (uint32_t)end, c->gx, 1u, 1u, c->args, c->nargs, c->err_flag);
        }
        return;
    }
    uint64_t gxy = c->gxy;
    uint32_t gx = c->gx, gy = c->gy, gz = c->gz;
    for (uint64_t idx = start; idx < end; ++idx) {
        uint32_t bz_i = (uint32_t)(idx / gxy);
        uint64_t r = idx % gxy;
        uint32_t by_i = (uint32_t)(r / (uint64_t)gx);
        uint32_t bx_i = (uint32_t)(r % (uint64_t)gx);
        c->fn(bx_i, by_i, bz_i, gx, gy, gz, c->args, c->nargs, c->err_flag);
    }
}

/* Resolves handle-derived slot indices (0 = scalar or no slot) to slot pointers for
 * rt_kernel_launch; an out-of-range index maps to NULL, which the launch rejects. */
static void rt_kernel_slot_ptrs(RtState *st, int nargs, const int *slots, RtSlot **out) {
    for (int i = 0; i < nargs; ++i)
        out[i] = (slots[i] > 0 && slots[i] < RT_MAX_SLOTS) ? &st->slots[slots[i]] : NULL;
}

/* Parses an optional trailing "smem=<u32>" token for KERNEL_LAUNCH. */
static bool rt_parse_smem_opt(const char *tok, uint32_t *out_smem) {
    if (!tok || !out_smem || strncmp(tok, "smem=", 5) != 0 || tok[5] == '\0') return false;
    uint64_t v = 0;
    if (!rt_parse_u64(tok + 5, &v) || v > (uint64_t)UINT32_MAX) return false;
    *out_smem = (uint32_t)v;
    return true;
}

/* Pure validation of dynamic shared memory against device opt-in limits and capture state
 * without mutating driver attributes (so failed PLAN_CREATE calls leave zero side effects). */
static bool rt_cuda_kernel_validate_smem(const RtState *st, const RtKernel *k, uint32_t smem_bytes,
                                         bool *out_needs_optin, char *errcode, char *errbuf, size_t errsz) {
    if (out_needs_optin) *out_needs_optin = false;
    if (smem_bytes == 0u) return true;
    if (!k || !k->is_ptx) {
        if (errcode) strcpy(errcode, "ERR_UNSUPPORTED");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "dynamic smem=%u requires PTX kernel", smem_bytes);
        return false;
    }
    if (!st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return false;
    }
    if (!k->static_smem_known) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "cannot verify static shared memory size for dynamic SMEM opt-in");
        }
        return false;
    }
    uint32_t base_max = st->cu.max_smem_per_block > 0 ? (uint32_t)st->cu.max_smem_per_block : 49152u;
    uint32_t optin_max = st->cu.max_smem_per_block_optin > 0 ? (uint32_t)st->cu.max_smem_per_block_optin : base_max;
    if (optin_max < base_max) optin_max = base_max;
    uint64_t total_smem = (uint64_t)smem_bytes + (uint64_t)k->static_smem_bytes;
    if (total_smem > (uint64_t)optin_max || smem_bytes > (uint32_t)INT_MAX) {
        if (errcode) strcpy(errcode, "ERR_BAD_ARG");
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "dynamic smem=%u + static=%u exceeds device max optin=%u",
                     smem_bytes, k->static_smem_bytes, optin_max);
        }
        return false;
    }
    if (total_smem > (uint64_t)base_max && smem_bytes > k->configured_max_dyn_smem) {
        if (!st->cu.cuFuncSetAttribute) {
            if (errcode) strcpy(errcode, "ERR_UNSUPPORTED");
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "dynamic smem=%u exceeds %u and cuFuncSetAttribute unavailable",
                         smem_bytes, base_max);
            }
            return false;
        }
        if (st->cu.is_capturing) {
            if (errcode) strcpy(errcode, "ERR_CAPTURE");
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "dynamic smem=%u must be configured before CUDA Graph capture", smem_bytes);
            }
            return false;
        }
        if (out_needs_optin) *out_needs_optin = true;
    }
    return true;
}

/* Validates dynamic shared memory against device opt-in limits and configures cuFuncSetAttribute
 * before CUDA Graph capture when total smem exceeds the 48 KiB default limit. */
static bool rt_cuda_kernel_prepare_smem(RtState *st, RtKernel *k, uint32_t smem_bytes,
                                        char *errcode, char *errbuf, size_t errsz) {
    bool needs_optin = false;
    if (!rt_cuda_kernel_validate_smem(st, k, smem_bytes, &needs_optin, errcode, errbuf, errsz)) {
        return false;
    }
    if (needs_optin) {
        CUresult r = st->cu.cuFuncSetAttribute(k->cu_fn, CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES,
                                               (int)smem_bytes);
        if (r != CUDA_SUCCESS) {
            if (errcode) strcpy(errcode, "ERR_UNSUPPORTED");
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "cuFuncSetAttribute(MAX_DYNAMIC_SHARED_SIZE_BYTES=%u) failed: %d",
                         smem_bytes, r);
            }
            return false;
        }
        (void)st->cu.cuFuncSetAttribute(k->cu_fn, CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
        k->configured_max_dyn_smem = smem_bytes;
    }
    return true;
}

static bool rt_kernel_launch(RtState *st, int kid,
                             uint32_t gx, uint32_t gy, uint32_t gz,
                             uint32_t bx, uint32_t by, uint32_t bz,
                             uint32_t dyn_smem_bytes,
                             bool checked, bool sync_after, bool plan_launch, int nargs,
                             const AlienArg *args, RtSlot *const *arg_slot_ptrs,
                             uint32_t *out_err_flag, bool *submitted,
                             char *errcode, char *errbuf, size_t errsz) {
    if (out_err_flag) *out_err_flag = 0;
    if (submitted) *submitted = false;

    if (kid <= 0 || kid >= RT_MAX_KERNELS || !st->kernels[kid].in_use) {
        if (errcode) strcpy(errcode, "ERR_INVALID");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "invalid kernel id %d", kid);
        return false;
    }

    RtKernel *k = &st->kernels[kid];
    if (gx == 0 || gy == 0 || gz == 0 || bx != k->bx || by != k->by || bz != k->bz) {
        if (errcode) strcpy(errcode, "ERR_INVALID");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "invalid grid/block dimensions");
        return false;
    }

    if (nargs < 0 || nargs > RT_MAX_KERNEL_ARGS || (nargs > 0 && !args)) {
        if (errcode) strcpy(errcode, "ERR_INVALID");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "invalid nargs");
        return false;
    }

    /* The kernel reads exactly its declared parameters: a C11 kernel one
     * AlienArg each, PTX one .param per scalar, two per slice, plus the error
     * flag in checked mode. Supplying fewer would make it (or the driver) read
     * arguments that were never provided. */
    if (!k->is_ptx && k->cpu_nargs >= 0 && nargs != k->cpu_nargs) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "kernel %s takes %d args, launch supplied %d", k->name, k->cpu_nargs, nargs);
        }
        return false;
    }
    if (k->is_ptx && k->ptx_nparams >= 0) {
        int supplied = checked ? 1 : 0;
        for (int i = 0; i < nargs; ++i) supplied += (args[i].kind == 1 || args[i].kind == 2) ? 2 : 1;
        if (supplied != k->ptx_nparams) {
            if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "kernel %s declares %d PTX params, launch supplied %d%s",
                         k->name, k->ptx_nparams, supplied, checked ? " (checked)" : " (unchecked)");
            }
            return false;
        }
    }

    /* Enforce backend match between kernel (c11 vs ptx) and slice args. arg_slot_ptrs[i] is the
     * resolved slot of slice arg i: a live entry of st->slots or, during a plan's own CUDA Graph
     * auto-capture, the synthetic slot standing for a plan input's persistent capture buffer, so
     * it is checked by pointer and never converted to a st->slots index. */
    if (arg_slot_ptrs) {
        for (int i = 0; i < nargs; ++i) {
            if (args[i].kind == 1 || args[i].kind == 2) {
                const RtSlot *sp = arg_slot_ptrs[i];
                if (!sp || !sp->in_use) {
                    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "invalid slice slot for arg %d", i);
                    return false;
                }
                if (sp->is_cuda != k->is_ptx) {
                    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "backend mismatch between kernel and arg %d", i);
                    return false;
                }
                if (args[i].kind == 2 && rt_slot_is_readonly(sp)) {
                    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                    if (errbuf && errsz > 0) {
                        snprintf(errbuf, errsz, "cannot pass read-only mmap slot as writable slice (arg %d)", i);
                    }
                    return false;
                }
            }
        }
    }

    /* Strict non-overlap alias check: two slice args alias when they resolve to the same slot or
     * to the same non-empty buffer (distinct synthetic capture slots can share a base address). */
    if (arg_slot_ptrs) {
        for (int i = 0; i < nargs; ++i) {
            const RtSlot *si = (args[i].kind == 1 || args[i].kind == 2) ? arg_slot_ptrs[i] : NULL;
            if (!si) continue;
            for (int j = i + 1; j < nargs; ++j) {
                const RtSlot *sj = (args[j].kind == 1 || args[j].kind == 2) ? arg_slot_ptrs[j] : NULL;
                if (!sj) continue;
                bool same = si == sj;
                if (!same && si->is_cuda == sj->is_cuda && si->nbytes > 0 && sj->nbytes > 0)
                    same = si->is_cuda ? (si->dev_ptr != 0 && si->dev_ptr == sj->dev_ptr)
                                       : (si->host_ptr != NULL && si->host_ptr == sj->host_ptr);
                if (!same) continue;
                if (args[i].kind != 2 && args[j].kind != 2) continue;
                bool allowed = false;
                for (int a = 0; a < k->naliases; ++a) {
                    if ((k->aliases[a].ro_idx == i && k->aliases[a].mut_idx == j &&
                         args[i].kind == 1 && args[j].kind == 2) ||
                        (k->aliases[a].ro_idx == j && k->aliases[a].mut_idx == i &&
                         args[j].kind == 1 && args[i].kind == 2)) {
                        allowed = true;
                        break;
                    }
                }
                if (!allowed) {
                    if (errcode) strcpy(errcode, "ERR_ALIAS_VIOLATION");
                    if (errbuf && errsz > 0) {
                        snprintf(errbuf, errsz, "aliasing violation between args %d and %d", i, j);
                    }
                    return false;
                }
            }
        }
    }

    if (k->is_ptx) {
        if (!st->is_cuda || !st->cu.loaded) {
            if (errcode) strcpy(errcode, "ERR_NO_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
            return false;
        }
        if (dyn_smem_bytes > 0u &&
            !rt_cuda_kernel_prepare_smem(st, k, dyn_smem_bytes, errcode, errbuf, errsz)) {
            return false;
        }

        /* The driver copies argument values during cuLaunchKernel, even though
         * execution is deferred. The protocol already bounds nargs. */
        void *params[RT_MAX_KERNEL_ARGS * 2 + 1] = {0};
        CUdeviceptr dev_ptrs[RT_MAX_KERNEL_ARGS];
        int64_t lens[RT_MAX_KERNEL_ARGS];

        size_t p_idx = 0;
        for (int i = 0; i < nargs; ++i) {
            if (args[i].kind == 1 || args[i].kind == 2) {
                dev_ptrs[i] = (arg_slot_ptrs && arg_slot_ptrs[i])
                                  ? arg_slot_ptrs[i]->dev_ptr
                                  : (CUdeviceptr)(uintptr_t)args[i].ptr;
                lens[i] = args[i].len;
                params[p_idx++] = &dev_ptrs[i];
                params[p_idx++] = &lens[i];
            } else {
                params[p_idx++] = (void *)&args[i].val;
            }
        }

        CUdeviceptr err_dev = 0;
        size_t err_alloc = 0;
        if (checked && st->cu.is_capturing) {
            /* A checked launch synchronizes and reads back its error flag. */
            if (errcode) strcpy(errcode, "ERR_CAPTURE");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "checked kernel launches cannot be CUDA-Graph captured");
            return false;
        }
        /* CR5-W1: a generated axis sum whose launch is proven equivalent runs block-tiled. */
        bool colred_ok = false;
        if (dyn_smem_bytes == 0u &&
            rt_colred_kernel_hook(st, k, gx, gy, gz, checked, sync_after, nargs, args, arg_slot_ptrs,
                                  submitted, &colred_ok, errcode, errbuf, errsz))
            return colred_ok;
        if (checked) {
            if (!rt_cuda_alloc_dev(st, sizeof(uint32_t), &err_dev, &err_alloc) ||
                st->cu.cuMemsetD32Async(err_dev, 0, 1, st->cu.stream) != CUDA_SUCCESS) {
                if (err_dev) rt_cuda_free_dev(st, err_dev, err_alloc);
                if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "failed to alloc/zero CUDA err_flag");
                return false;
            }
            params[p_idx++] = &err_dev;
        }

        /* ptx_emit.aln declares :smem arrays as static .shared (dyn_smem_bytes == 0);
         * explicit smem=<bytes> passes dynamic shared memory (up to device opt-in). */
        CUresult r = st->cu.cuLaunchKernel(k->cu_fn, gx, gy, gz, bx, by, bz,
                                           dyn_smem_bytes, st->cu.stream, params, NULL);
        if (r == CUDA_SUCCESS) {
            if (submitted) *submitted = true;
            st->cuda_launches++;
            if (checked || sync_after) r = rt_cuda_sync(st);
        }

        uint32_t err_val = 0;
        if (checked) {
            if (r == CUDA_SUCCESS) {
                r = st->cu.cuMemcpyDtoH_v2(&err_val, err_dev, sizeof(uint32_t));
            }
            rt_cuda_free_dev(st, err_dev, err_alloc);
        }

        if (r != CUDA_SUCCESS || st->poisoned) {
            if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA launch/sync failed: %d", r);
            return false;
        }
        if (out_err_flag) *out_err_flag = err_val;
        return true;
    }

    if (dyn_smem_bytes > 0u) {
        if (errcode) strcpy(errcode, "ERR_UNSUPPORTED");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "dynamic smem=%u requires PTX kernel", dyn_smem_bytes);
        return false;
    }

    _Atomic uint32_t err_flag = 0;
    uint64_t gxy = 0, total = 0;
    if (__builtin_mul_overflow((uint64_t)gx, (uint64_t)gy, &gxy) ||
        __builtin_mul_overflow(gxy, (uint64_t)gz, &total) ||
        total == 0 || total > (1ULL << 28)) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "grid block count overflow or exceeds limit");
        return false;
    }

    uint64_t bdim = (uint64_t)bx * (uint64_t)by * (uint64_t)bz;
    uint64_t work = total * (bdim > 0 ? bdim : 1ULL);
    /* A medium checked plan can amortize a four-thread launch, but leave
     * headroom for the waiting client and for other runnable work. */
    bool small_plan_grid = plan_launch && checked && gy == 1u && gz == 1u &&
                           total >= 16 && work >= 8192 && rt_pool_cpu_budget(&st->pool) >= 8;
    if (total < 4 || (work <= 131072ULL && !small_plan_grid)) {
        if (gy == 1u && gz == 1u && k->cpu_grid_fn) {
            k->cpu_grid_fn(0u, gx, gx, 1u, 1u, args, (int32_t)nargs, &err_flag);
        } else if (gy == 1u && gz == 1u) {
            for (uint32_t bx_i = 0u; bx_i < gx; ++bx_i) {
                k->cpu_fn(bx_i, 0u, 0u, gx, 1u, 1u, args, (int32_t)nargs, &err_flag);
            }
        } else {
            for (uint64_t idx = 0; idx < total; ++idx) {
                uint32_t bz_i = (uint32_t)(idx / gxy);
                uint64_t r = idx % gxy;
                uint32_t by_i = (uint32_t)(r / (uint64_t)gx);
                uint32_t bx_i = (uint32_t)(r % (uint64_t)gx);
                k->cpu_fn(bx_i, by_i, bz_i, gx, gy, gz, args, (int32_t)nargs, &err_flag);
            }
        }
    } else {
        RtCpuLaunchPoolCtx lctx;
        lctx.fn = k->cpu_fn;
        lctx.grid_fn = k->cpu_grid_fn;
        lctx.gx = gx;
        lctx.gy = gy;
        lctx.gz = gz;
        lctx.gxy = gxy;
        lctx.total = total;
        lctx.args = args;
        lctx.nargs = (int32_t)nargs;
        lctx.err_flag = &err_flag;
        int cap = (work >= 262144ULL) ? RT_POOL_MAX_THREADS : (small_plan_grid ? 4 : 2);
        int max_t = total < (uint64_t)cap ? (int)total : cap;
        rt_pool_run(&st->pool, max_t, rt_cpu_launch_pool_task, &lctx);
    }

    if (submitted) *submitted = true;
    if (out_err_flag) *out_err_flag = atomic_load(&err_flag);
    return true;
}

static void rt_kernels_cleanup(RtState *st) {
    bool removed = false;
    bool any_live = false;
    for (int i = 1; i < RT_MAX_KERNELS; ++i) {
        if (!st->kernels[i].in_use) continue;
        if (!st->kernels[i].is_ptx && st->kernels[i].dl_handle) {
            rt_kernel_ht_remove(st, i); /* strict O(1) via ht_pos_plus1, 0 hash probes */
            dlclose(st->kernels[i].dl_handle);
            st->kernels[i].dl_handle = NULL;
            st->kernels[i].cpu_fn = NULL;
            st->kernels[i].cpu_grid_fn = NULL;
            st->kernels[i].in_use = false;
            removed = true;
        } else {
            any_live = true;
        }
    }
    if (removed) {
        if (!any_live) {
            /* Zero live entries remain: O(table_size) direct clear without any hash probing. */
            memset(st->kernel_ht, 0, sizeof(st->kernel_ht));
            st->kernel_ht_used = 0;
        }
        /* When PTX entries survive, keep O(1) tombstones and defer compaction until
         * rt_kernel_ht_insert hits its load-factor threshold (avoids O(k^2) rehash on
         * same-bucket PTX collisions during CPU-only bulk cleanup). */
        rt_kernel_free_rebuild(st);
    }
}

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Half-Precision (bf16/f16) Vectorized 64-bit Cast & Copy
 * ------------------------------------------------------------------------- */

/* Round up without overflowing, then clamp to the CUDA X grid limit. */
static inline unsigned int rt_cuda_grid_1d(uint64_t work_items, unsigned int bx) {
    uint64_t blocks = work_items ? 1 + (work_items - 1) / bx : 1;
    return (unsigned int)(blocks > INT32_MAX ? INT32_MAX : blocks);
}

/* Grid-stride kernels can cap residency well below the hardware limit. */
static inline unsigned int rt_cuda_grid_1d_capped(uint64_t work_items, unsigned int bx) {
    unsigned int blocks = rt_cuda_grid_1d(work_items, bx);
    return blocks > 131072u ? 131072u : blocks;
}

/* f64 narrowing rounds once, like rt_f64_to_f16/rt_f64_to_bf16: f16 converts directly, and
 * bf16 (sm_80 has no f64 source form) first rounds to f32 by round-to-odd. */
static const char RT_CUDA_HALF_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    ".visible .entry alien_f32_to_bf16(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .b32 %b<4>; .reg .u64 %rd<14>; .reg .f32 %f<9>; .reg .b16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "  shr.b64 %rd9, %rd2, 3; or.b64 %rd11, %rd0, %rd1; and.b64 %rd11, %rd11, 15;\n"
    "  setp.ne.u64 %p0, %rd11, 0; @%p0 mov.u64 %rd9, 0; mov.u64 %rd10, %rd7;\n"
    "L_VEC:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9; @%p0 bra L_TAIL;\n"
    "  shl.b64 %rd11, %rd10, 5; add.u64 %rd12, %rd0, %rd11;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd12];\n"
    "  ld.global.v4.f32 {%f4, %f5, %f6, %f7}, [%rd12 + 16];\n"
    "  cvt.rn.bf16x2.f32 %b0, %f1, %f0; cvt.rn.bf16x2.f32 %b1, %f3, %f2;\n"
    "  cvt.rn.bf16x2.f32 %b2, %f5, %f4; cvt.rn.bf16x2.f32 %b3, %f7, %f6;\n"
    "  shl.b64 %rd11, %rd10, 4; add.u64 %rd13, %rd1, %rd11;\n"
    "  st.global.v4.b32 [%rd13], {%b0, %b1, %b2, %b3};\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_VEC;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd11, %rd9, 3; add.u64 %rd10, %rd11, %rd7;\n"
    "L_TAIL_L:\n"
    "  setp.ge.u64 %p1, %rd10, %rd2; @%p1 bra L_END;\n"
    "  shl.b64 %rd11, %rd10, 2; add.u64 %rd12, %rd0, %rd11; ld.global.f32 %f8, [%rd12];\n"
    "  cvt.rn.bf16.f32 %h0, %f8;\n"
    "  shl.b64 %rd11, %rd10, 1; add.u64 %rd13, %rd1, %rd11; st.global.u16 [%rd13], %h0;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_TAIL_L;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_bf16_to_f32(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<16>; .reg .u64 %rd<14>; .reg .u16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "  shr.b64 %rd9, %rd2, 3; or.b64 %rd11, %rd0, %rd1; and.b64 %rd11, %rd11, 15;\n"
    "  setp.ne.u64 %p0, %rd11, 0; @%p0 mov.u64 %rd9, 0; mov.u64 %rd10, %rd7;\n"
    "L_VEC:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9; @%p0 bra L_TAIL;\n"
    "  shl.b64 %rd11, %rd10, 4; add.u64 %rd12, %rd0, %rd11;\n"
    "  ld.global.v4.u32 {%r4, %r5, %r6, %r7}, [%rd12];\n"
    "  shl.b32 %r8, %r4, 16; and.b32 %r9, %r4, 0xffff0000;\n"
    "  shl.b32 %r10, %r5, 16; and.b32 %r11, %r5, 0xffff0000;\n"
    "  shl.b32 %r12, %r6, 16; and.b32 %r13, %r6, 0xffff0000;\n"
    "  shl.b32 %r14, %r7, 16; and.b32 %r15, %r7, 0xffff0000;\n"
    "  shl.b64 %rd11, %rd10, 5; add.u64 %rd13, %rd1, %rd11;\n"
    "  st.global.v4.u32 [%rd13], {%r8, %r9, %r10, %r11};\n"
    "  st.global.v4.u32 [%rd13 + 16], {%r12, %r13, %r14, %r15};\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_VEC;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd11, %rd9, 3; add.u64 %rd10, %rd11, %rd7;\n"
    "L_TAIL_L:\n"
    "  setp.ge.u64 %p1, %rd10, %rd2; @%p1 bra L_END;\n"
    "  shl.b64 %rd11, %rd10, 1; add.u64 %rd12, %rd0, %rd11; ld.global.u16 %h0, [%rd12];\n"
    "  cvt.u32.u16 %r4, %h0; shl.b32 %r5, %r4, 16;\n"
    "  shl.b64 %rd11, %rd10, 2; add.u64 %rd13, %rd1, %rd11; st.global.u32 [%rd13], %r5;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_TAIL_L;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_f32_to_f16(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .b32 %b<4>; .reg .u64 %rd<14>; .reg .f32 %f<9>; .reg .b16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "  shr.b64 %rd9, %rd2, 3; or.b64 %rd11, %rd0, %rd1; and.b64 %rd11, %rd11, 15;\n"
    "  setp.ne.u64 %p0, %rd11, 0; @%p0 mov.u64 %rd9, 0; mov.u64 %rd10, %rd7;\n"
    "L_VEC:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9; @%p0 bra L_TAIL;\n"
    "  shl.b64 %rd11, %rd10, 5; add.u64 %rd12, %rd0, %rd11;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd12];\n"
    "  ld.global.v4.f32 {%f4, %f5, %f6, %f7}, [%rd12 + 16];\n"
    "  cvt.rn.f16x2.f32 %b0, %f1, %f0; cvt.rn.f16x2.f32 %b1, %f3, %f2;\n"
    "  cvt.rn.f16x2.f32 %b2, %f5, %f4; cvt.rn.f16x2.f32 %b3, %f7, %f6;\n"
    "  shl.b64 %rd11, %rd10, 4; add.u64 %rd13, %rd1, %rd11;\n"
    "  st.global.v4.b32 [%rd13], {%b0, %b1, %b2, %b3};\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_VEC;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd11, %rd9, 3; add.u64 %rd10, %rd11, %rd7;\n"
    "L_TAIL_L:\n"
    "  setp.ge.u64 %p1, %rd10, %rd2; @%p1 bra L_END;\n"
    "  shl.b64 %rd11, %rd10, 2; add.u64 %rd12, %rd0, %rd11; ld.global.f32 %f8, [%rd12];\n"
    "  cvt.rn.f16.f32 %h0, %f8;\n"
    "  shl.b64 %rd11, %rd10, 1; add.u64 %rd13, %rd1, %rd11; st.global.u16 [%rd13], %h0;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_TAIL_L;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_f16_to_f32(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .b32 %b<4>; .reg .u64 %rd<14>; .reg .f32 %f<9>; .reg .b16 %h<9>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "  shr.b64 %rd9, %rd2, 3; or.b64 %rd11, %rd0, %rd1; and.b64 %rd11, %rd11, 15;\n"
    "  setp.ne.u64 %p0, %rd11, 0; @%p0 mov.u64 %rd9, 0; mov.u64 %rd10, %rd7;\n"
    "L_VEC:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9; @%p0 bra L_TAIL;\n"
    "  shl.b64 %rd11, %rd10, 4; add.u64 %rd12, %rd0, %rd11;\n"
    "  ld.global.v4.b32 {%b0, %b1, %b2, %b3}, [%rd12];\n"
    "  mov.b32 {%h0, %h1}, %b0; cvt.f32.f16 %f0, %h0; cvt.f32.f16 %f1, %h1;\n"
    "  mov.b32 {%h2, %h3}, %b1; cvt.f32.f16 %f2, %h2; cvt.f32.f16 %f3, %h3;\n"
    "  mov.b32 {%h4, %h5}, %b2; cvt.f32.f16 %f4, %h4; cvt.f32.f16 %f5, %h5;\n"
    "  mov.b32 {%h6, %h7}, %b3; cvt.f32.f16 %f6, %h6; cvt.f32.f16 %f7, %h7;\n"
    "  shl.b64 %rd11, %rd10, 5; add.u64 %rd13, %rd1, %rd11;\n"
    "  st.global.v4.f32 [%rd13], {%f0, %f1, %f2, %f3};\n"
    "  st.global.v4.f32 [%rd13 + 16], {%f4, %f5, %f6, %f7};\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_VEC;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd11, %rd9, 3; add.u64 %rd10, %rd11, %rd7;\n"
    "L_TAIL_L:\n"
    "  setp.ge.u64 %p1, %rd10, %rd2; @%p1 bra L_END;\n"
    "  shl.b64 %rd11, %rd10, 1; add.u64 %rd12, %rd0, %rd11; ld.global.u16 %h8, [%rd12];\n"
    "  cvt.f32.f16 %f8, %h8;\n"
    "  shl.b64 %rd11, %rd10, 2; add.u64 %rd13, %rd1, %rd11; st.global.f32 [%rd13], %f8;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_TAIL_L;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_f64_to_bf16(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<2>; .reg .u32 %r<5>; .reg .u64 %rd<13>; .reg .f64 %fd<2>; .reg .f32 %f<2>; .reg .b16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "L_L:\n"
    "  setp.ge.u64 %p0, %rd7, %rd2; @%p0 bra L_END;\n"
    "  shl.b64 %rd9, %rd7, 3; add.u64 %rd10, %rd0, %rd9; ld.global.f64 %fd0, [%rd10];\n"
    "  cvt.rz.f32.f64 %f0, %fd0; cvt.f64.f32 %fd1, %f0; setp.neu.f64 %p1, %fd1, %fd0;\n"
    "  mov.b32 %r4, %f0; @%p1 or.b32 %r4, %r4, 1; mov.b32 %f0, %r4; cvt.rn.bf16.f32 %h0, %f0;\n"
    "  shl.b64 %rd11, %rd7, 1; add.u64 %rd12, %rd1, %rd11; st.global.u16 [%rd12], %h0;\n"
    "  add.u64 %rd7, %rd7, %rd8; bra L_L;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_bf16_to_f64(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<2>; .reg .u32 %r<6>; .reg .u64 %rd<13>; .reg .f32 %f<2>; .reg .f64 %fd<2>; .reg .u16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "L_L:\n"
    "  setp.ge.u64 %p0, %rd7, %rd2; @%p0 bra L_END;\n"
    "  shl.b64 %rd9, %rd7, 1; add.u64 %rd10, %rd0, %rd9; ld.global.u16 %h0, [%rd10];\n"
    "  cvt.u32.u16 %r4, %h0; shl.b32 %r5, %r4, 16; mov.b32 %f0, %r5; cvt.f64.f32 %fd0, %f0;\n"
    "  shl.b64 %rd11, %rd7, 3; add.u64 %rd12, %rd1, %rd11; st.global.f64 [%rd12], %fd0;\n"
    "  add.u64 %rd7, %rd7, %rd8; bra L_L;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_f64_to_f16(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<2>; .reg .u32 %r<4>; .reg .u64 %rd<13>; .reg .f64 %fd<2>; .reg .f32 %f<2>; .reg .b16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "L_L:\n"
    "  setp.ge.u64 %p0, %rd7, %rd2; @%p0 bra L_END;\n"
    "  shl.b64 %rd9, %rd7, 3; add.u64 %rd10, %rd0, %rd9; ld.global.f64 %fd0, [%rd10];\n"
    "  cvt.rn.f16.f64 %h0, %fd0;\n"
    "  shl.b64 %rd11, %rd7, 1; add.u64 %rd12, %rd1, %rd11; st.global.u16 [%rd12], %h0;\n"
    "  add.u64 %rd7, %rd7, %rd8; bra L_L;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_f16_to_f64(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<2>; .reg .u32 %r<4>; .reg .u64 %rd<13>; .reg .f32 %f<2>; .reg .f64 %fd<2>; .reg .b16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "L_L:\n"
    "  setp.ge.u64 %p0, %rd7, %rd2; @%p0 bra L_END;\n"
    "  shl.b64 %rd9, %rd7, 1; add.u64 %rd10, %rd0, %rd9; ld.global.u16 %h0, [%rd10];\n"
    "  cvt.f32.f16 %f0, %h0; cvt.f64.f32 %fd0, %f0;\n"
    "  shl.b64 %rd11, %rd7, 3; add.u64 %rd12, %rd1, %rd11; st.global.f64 [%rd12], %fd0;\n"
    "  add.u64 %rd7, %rd7, %rd8; bra L_L;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_bf16_to_f16(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<6>; .reg .b32 %b<4>; .reg .u64 %rd<14>; .reg .f32 %f<3>; .reg .u16 %h<2>; .reg .b16 %hb<2>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "  shr.b64 %rd9, %rd2, 3; or.b64 %rd11, %rd0, %rd1; and.b64 %rd11, %rd11, 15;\n"
    "  setp.ne.u64 %p0, %rd11, 0; @%p0 mov.u64 %rd9, 0; mov.u64 %rd10, %rd7;\n"
    "L_VEC:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9; @%p0 bra L_TAIL;\n"
    "  shl.b64 %rd11, %rd10, 4; add.u64 %rd12, %rd0, %rd11;\n"
    "  ld.global.v4.b32 {%b0, %b1, %b2, %b3}, [%rd12];\n"
    "  shl.b32 %r4, %b0, 16; mov.b32 %f0, %r4; and.b32 %r5, %b0, 0xffff0000; mov.b32 %f1, %r5; cvt.rn.f16x2.f32 %b0, %f1, %f0;\n"
    "  shl.b32 %r4, %b1, 16; mov.b32 %f0, %r4; and.b32 %r5, %b1, 0xffff0000; mov.b32 %f1, %r5; cvt.rn.f16x2.f32 %b1, %f1, %f0;\n"
    "  shl.b32 %r4, %b2, 16; mov.b32 %f0, %r4; and.b32 %r5, %b2, 0xffff0000; mov.b32 %f1, %r5; cvt.rn.f16x2.f32 %b2, %f1, %f0;\n"
    "  shl.b32 %r4, %b3, 16; mov.b32 %f0, %r4; and.b32 %r5, %b3, 0xffff0000; mov.b32 %f1, %r5; cvt.rn.f16x2.f32 %b3, %f1, %f0;\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.v4.b32 [%rd13], {%b0, %b1, %b2, %b3};\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_VEC;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd11, %rd9, 3; add.u64 %rd10, %rd11, %rd7;\n"
    "L_TAIL_L:\n"
    "  setp.ge.u64 %p1, %rd10, %rd2; @%p1 bra L_END;\n"
    "  shl.b64 %rd11, %rd10, 1; add.u64 %rd12, %rd0, %rd11; ld.global.u16 %h0, [%rd12];\n"
    "  cvt.u32.u16 %r4, %h0; shl.b32 %r5, %r4, 16; mov.b32 %f0, %r5; cvt.rn.f16.f32 %hb0, %f0;\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.u16 [%rd13], %hb0;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_TAIL_L;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_f16_to_bf16(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .b32 %b<4>; .reg .u64 %rd<14>; .reg .f32 %f<3>; .reg .b16 %h<3>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "  shr.b64 %rd9, %rd2, 3; or.b64 %rd11, %rd0, %rd1; and.b64 %rd11, %rd11, 15;\n"
    "  setp.ne.u64 %p0, %rd11, 0; @%p0 mov.u64 %rd9, 0; mov.u64 %rd10, %rd7;\n"
    "L_VEC:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9; @%p0 bra L_TAIL;\n"
    "  shl.b64 %rd11, %rd10, 4; add.u64 %rd12, %rd0, %rd11;\n"
    "  ld.global.v4.b32 {%b0, %b1, %b2, %b3}, [%rd12];\n"
    "  mov.b32 {%h0, %h1}, %b0; cvt.f32.f16 %f0, %h0; cvt.f32.f16 %f1, %h1; cvt.rn.bf16x2.f32 %b0, %f1, %f0;\n"
    "  mov.b32 {%h0, %h1}, %b1; cvt.f32.f16 %f0, %h0; cvt.f32.f16 %f1, %h1; cvt.rn.bf16x2.f32 %b1, %f1, %f0;\n"
    "  mov.b32 {%h0, %h1}, %b2; cvt.f32.f16 %f0, %h0; cvt.f32.f16 %f1, %h1; cvt.rn.bf16x2.f32 %b2, %f1, %f0;\n"
    "  mov.b32 {%h0, %h1}, %b3; cvt.f32.f16 %f0, %h0; cvt.f32.f16 %f1, %h1; cvt.rn.bf16x2.f32 %b3, %f1, %f0;\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.v4.b32 [%rd13], {%b0, %b1, %b2, %b3};\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_VEC;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd11, %rd9, 3; add.u64 %rd10, %rd11, %rd7;\n"
    "L_TAIL_L:\n"
    "  setp.ge.u64 %p1, %rd10, %rd2; @%p1 bra L_END;\n"
    "  shl.b64 %rd11, %rd10, 1; add.u64 %rd12, %rd0, %rd11; ld.global.u16 %h0, [%rd12];\n"
    "  cvt.f32.f16 %f0, %h0; cvt.rn.bf16.f32 %h2, %f0;\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.u16 [%rd13], %h2;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_TAIL_L;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_copy_u16(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .b32 %b<4>; .reg .u64 %rd<14>; .reg .u16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "  shr.b64 %rd9, %rd2, 3; or.b64 %rd11, %rd0, %rd1; and.b64 %rd11, %rd11, 15;\n"
    "  setp.ne.u64 %p0, %rd11, 0; @%p0 mov.u64 %rd9, 0; mov.u64 %rd10, %rd7;\n"
    "L_VEC:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9; @%p0 bra L_TAIL;\n"
    "  shl.b64 %rd11, %rd10, 4;\n"
    "  add.u64 %rd12, %rd0, %rd11; ld.global.v4.b32 {%b0, %b1, %b2, %b3}, [%rd12];\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.v4.b32 [%rd13], {%b0, %b1, %b2, %b3};\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_VEC;\n"
    "L_TAIL:\n"
    "  shl.b64 %rd11, %rd9, 3; add.u64 %rd10, %rd11, %rd7;\n"
    "L_TAIL_L:\n"
    "  setp.ge.u64 %p1, %rd10, %rd2; @%p1 bra L_END;\n"
    "  shl.b64 %rd11, %rd10, 1;\n"
    "  add.u64 %rd12, %rd0, %rd11; ld.global.u16 %h0, [%rd12];\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.u16 [%rd13], %h0;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_TAIL_L;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_copy_strided_u16(\n"
    "  .param .u64 p_in, .param .u64 p_out, .param .u64 p_n,\n"
    "  .param .s64 p_in_off, .param .s64 p_out_off, .param .s32 p_rank,\n"
    "  .param .align 8 .b8 p_dims[64], .param .align 8 .b8 p_ist[64], .param .align 8 .b8 p_ost[64]\n"
    ") {\n"
    "  .reg .pred %p<4>; .reg .u32 %r<4>; .reg .b32 %b<4>; .reg .s32 %rs<4>; .reg .s64 %sd<12>; .reg .u64 %rd<15>; .reg .u16 %h<2>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  ld.param.s64 %sd0, [p_in_off]; ld.param.s64 %sd1, [p_out_off]; ld.param.s32 %rs0, [p_rank];\n"
    "  setp.lt.s32 %p2, %rs0, 0; @%p2 neg.s32 %rs0, %rs0;\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "L_OUTER:\n"
    "  setp.ge.u64 %p0, %rd7, %rd2; @%p0 bra L_END;\n"
    "  mov.s64 %sd2, %rd7; mov.s64 %sd3, %sd0; mov.s64 %sd4, %sd1; sub.s32 %rs1, %rs0, 1;\n"
    "L_LOOP:\n"
    "  setp.lt.s32 %p1, %rs1, 0; @%p1 bra L_DONE;\n"
    "  cvt.s64.s32 %sd5, %rs1; shl.b64 %rd9, %sd5, 3;\n"
    "  mov.u64 %rd10, p_dims; add.u64 %rd10, %rd10, %rd9; ld.param.s64 %sd6, [%rd10];\n"
    "  mov.u64 %rd10, p_ist;  add.u64 %rd10, %rd10, %rd9; ld.param.s64 %sd7, [%rd10];\n"
    "  mov.u64 %rd10, p_ost;  add.u64 %rd10, %rd10, %rd9; ld.param.s64 %sd8, [%rd10];\n"
    "  rem.s64 %sd9, %sd2, %sd6; div.s64 %sd2, %sd2, %sd6;\n"
    "  mad.lo.s64 %sd3, %sd9, %sd7, %sd3; mad.lo.s64 %sd4, %sd9, %sd8, %sd4;\n"
    "  sub.s32 %rs1, %rs1, 1; bra L_LOOP;\n"
    "L_DONE:\n"
    "  @%p2 bra L_VEC8;\n"
    "  shl.b64 %rd11, %sd3, 1; add.u64 %rd12, %rd0, %rd11; ld.global.u16 %h0, [%rd12];\n"
    "  shl.b64 %rd13, %sd4, 1; add.u64 %rd14, %rd1, %rd13; st.global.u16 [%rd14], %h0;\n"
    "  add.u64 %rd7, %rd7, %rd8; bra L_OUTER;\n"
    "L_VEC8:\n"
    "  shl.b64 %rd11, %sd3, 4; add.u64 %rd12, %rd0, %rd11; ld.global.v4.b32 {%b0, %b1, %b2, %b3}, [%rd12];\n"
    "  shl.b64 %rd13, %sd4, 4; add.u64 %rd14, %rd1, %rd13; st.global.v4.b32 [%rd14], {%b0, %b1, %b2, %b3};\n"
    "  add.u64 %rd7, %rd7, %rd8; bra L_OUTER;\n"
    "L_END: ret;\n"
    "}\n"
    "\n"
    ".visible .entry alien_fill_rand_f32(.param .u64 p_out, .param .u64 p_n, .param .u32 p_seed, .param .f32 p_scale) {\n"
    "  .reg .pred %p0; .reg .s32 %rs0; .reg .u32 %r<8>; .reg .u64 %rd<10>; .reg .f32 %f<3>;\n"
    "  ld.param.u64 %rd0, [p_out]; ld.param.u64 %rd1, [p_n]; ld.param.u32 %r4, [p_seed]; ld.param.f32 %f1, [p_scale];\n"
    "  mul.f32 %f1, %f1, 0f30000000;\n"
    "  mul.lo.u32 %r7, %r4, 0x9E3779B9; mul.lo.u32 %r4, %r4, 0xC2B2AE35;\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd2, %r0; cvt.u64.u32 %rd3, %r1; cvt.u64.u32 %rd4, %r2; cvt.u64.u32 %rd5, %r3;\n"
    "  mad.lo.u64 %rd6, %rd2, %rd3, %rd4; mul.lo.u64 %rd7, %rd5, %rd3;\n"
    "L_FRF:\n"
    "  setp.ge.u64 %p0, %rd6, %rd1; @%p0 bra L_FRF_E;\n"
    "  cvt.u32.u64 %r5, %rd6; add.u32 %r5, %r5, %r7; mul.lo.u32 %r5, %r5, 0x9E3779B1;\n"
    "  shr.u32 %r6, %r5, 16; xor.b32 %r5, %r5, %r6; mul.lo.u32 %r5, %r5, 0x85EBCA6B;\n"
    "  shr.u32 %r6, %r5, 13; xor.b32 %r5, %r5, %r6; xor.b32 %r5, %r5, %r4; mul.lo.u32 %r5, %r5, 0xC2B2AE35;\n"
    "  shr.u32 %r6, %r5, 16; xor.b32 %r5, %r5, %r6;\n"
    "  mov.b32 %rs0, %r5; cvt.rn.f32.s32 %f0, %rs0; mul.f32 %f0, %f0, %f1;\n"
    "  shl.b64 %rd8, %rd6, 2; add.u64 %rd9, %rd0, %rd8; st.global.f32 [%rd9], %f0;\n"
    "  add.u64 %rd6, %rd6, %rd7; bra L_FRF;\n"
    "L_FRF_E: ret;\n"
    "}\n"
    "\n"
    ".visible .entry alien_fill_rand_bf16(.param .u64 p_out, .param .u64 p_n, .param .u32 p_seed, .param .f32 p_scale) {\n"
    "  .reg .pred %p0; .reg .b16 %h0; .reg .s32 %rs0; .reg .u32 %r<8>; .reg .u64 %rd<10>; .reg .f32 %f<3>;\n"
    "  ld.param.u64 %rd0, [p_out]; ld.param.u64 %rd1, [p_n]; ld.param.u32 %r4, [p_seed]; ld.param.f32 %f1, [p_scale];\n"
    "  mul.f32 %f1, %f1, 0f30000000;\n"
    "  mul.lo.u32 %r7, %r4, 0x9E3779B9; mul.lo.u32 %r4, %r4, 0xC2B2AE35;\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd2, %r0; cvt.u64.u32 %rd3, %r1; cvt.u64.u32 %rd4, %r2; cvt.u64.u32 %rd5, %r3;\n"
    "  mad.lo.u64 %rd6, %rd2, %rd3, %rd4; mul.lo.u64 %rd7, %rd5, %rd3;\n"
    "L_FRB:\n"
    "  setp.ge.u64 %p0, %rd6, %rd1; @%p0 bra L_FRB_E;\n"
    "  cvt.u32.u64 %r5, %rd6; add.u32 %r5, %r5, %r7; mul.lo.u32 %r5, %r5, 0x9E3779B1;\n"
    "  shr.u32 %r6, %r5, 16; xor.b32 %r5, %r5, %r6; mul.lo.u32 %r5, %r5, 0x85EBCA6B;\n"
    "  shr.u32 %r6, %r5, 13; xor.b32 %r5, %r5, %r6; xor.b32 %r5, %r5, %r4; mul.lo.u32 %r5, %r5, 0xC2B2AE35;\n"
    "  shr.u32 %r6, %r5, 16; xor.b32 %r5, %r5, %r6;\n"
    "  mov.b32 %rs0, %r5; cvt.rn.f32.s32 %f0, %rs0; mul.f32 %f0, %f0, %f1; cvt.rn.bf16.f32 %h0, %f0;\n"
    "  shl.b64 %rd8, %rd6, 1; add.u64 %rd9, %rd0, %rd8; st.global.b16 [%rd9], %h0;\n"
    "  add.u64 %rd6, %rd6, %rd7; bra L_FRB;\n"
    "L_FRB_E: ret;\n"
    "}\n"
    "\n"
    ".visible .entry alien_fill_rand_u32(.param .u64 p_out, .param .u64 p_n, .param .u32 p_seed, .param .f32 p_scale) {\n"
    "  .reg .pred %p0; .reg .u32 %r<8>; .reg .u64 %rd<10>;\n"
    "  ld.param.u64 %rd0, [p_out]; ld.param.u64 %rd1, [p_n]; ld.param.u32 %r4, [p_seed];\n"
    "  mul.lo.u32 %r7, %r4, 0x9E3779B9; mul.lo.u32 %r4, %r4, 0xC2B2AE35;\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd2, %r0; cvt.u64.u32 %rd3, %r1; cvt.u64.u32 %rd4, %r2; cvt.u64.u32 %rd5, %r3;\n"
    "  mad.lo.u64 %rd6, %rd2, %rd3, %rd4; mul.lo.u64 %rd7, %rd5, %rd3;\n"
    "L_FRU:\n"
    "  setp.ge.u64 %p0, %rd6, %rd1; @%p0 bra L_FRU_E;\n"
    "  cvt.u32.u64 %r5, %rd6; add.u32 %r5, %r5, %r7; mul.lo.u32 %r5, %r5, 0x9E3779B1;\n"
    "  shr.u32 %r6, %r5, 16; xor.b32 %r5, %r5, %r6; mul.lo.u32 %r5, %r5, 0x85EBCA6B;\n"
    "  shr.u32 %r6, %r5, 13; xor.b32 %r5, %r5, %r6; xor.b32 %r5, %r5, %r4; mul.lo.u32 %r5, %r5, 0xC2B2AE35;\n"
    "  shr.u32 %r6, %r5, 16; xor.b32 %r5, %r5, %r6;\n"
    "  shl.b64 %rd8, %rd6, 2; add.u64 %rd9, %rd0, %rd8; st.global.u32 [%rd9], %r5;\n"
    "  add.u64 %rd6, %rd6, %rd7; bra L_FRU;\n"
    "L_FRU_E: ret;\n"
    "}\n";

static bool rt_cuda_ensure_half_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.half_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return false;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_HALF_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(half_ops) failed: %d", r);
        return false;
    }
    bool ok = true;
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_f32_to_bf16, mod, "alien_f32_to_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_bf16_to_f32, mod, "alien_bf16_to_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_f32_to_f16,  mod, "alien_f32_to_f16")  == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_f16_to_f32,  mod, "alien_f16_to_f32")  == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_f64_to_bf16, mod, "alien_f64_to_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_bf16_to_f64, mod, "alien_bf16_to_f64") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_f64_to_f16,  mod, "alien_f64_to_f16")  == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_f16_to_f64,  mod, "alien_f16_to_f64")  == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_bf16_to_f16, mod, "alien_bf16_to_f16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_f16_to_bf16, mod, "alien_f16_to_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_copy_u16,     mod, "alien_copy_u16")     == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_copy_strided_u16, mod, "alien_copy_strided_u16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_fill_rand_f32,  mod, "alien_fill_rand_f32")  == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_fill_rand_bf16, mod, "alien_fill_rand_bf16") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_fill_rand_u32,  mod, "alien_fill_rand_u32")  == CUDA_SUCCESS);
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(half_ops) failed");
        return false;
    }
    st->cu.half_mod = mod;
    return true;
}

#include "rt_cuda_cast.h" /* CR9-W1: bit-exact vectorized f32 / bf16 / f16 CAST kernels. */

/* The legacy half-module kernel of a (src, dst) pair and its vector shift; false for an unsupported pair. */
static bool rt_cuda_half_legacy_fn(const RtState *st, RtDtype src, RtDtype dst, CUfunction *fn, unsigned int *vec_shift) {
    *fn = NULL;
    *vec_shift = 0u;
    if (src == DT_F32 && dst == DT_BF16)       { *fn = st->cu.fn_f32_to_bf16; *vec_shift = 3u; }
    else if (src == DT_BF16 && dst == DT_F32)  { *fn = st->cu.fn_bf16_to_f32; *vec_shift = 3u; }
    else if (src == DT_F32 && dst == DT_F16)   { *fn = st->cu.fn_f32_to_f16;  *vec_shift = 3u; }
    else if (src == DT_F16 && dst == DT_F32)   { *fn = st->cu.fn_f16_to_f32;  *vec_shift = 3u; }
    else if (src == DT_F64 && dst == DT_BF16)  *fn = st->cu.fn_f64_to_bf16;
    else if (src == DT_BF16 && dst == DT_F64)  *fn = st->cu.fn_bf16_to_f64;
    else if (src == DT_F64 && dst == DT_F16)   *fn = st->cu.fn_f64_to_f16;
    else if (src == DT_F16 && dst == DT_F64)   *fn = st->cu.fn_f16_to_f64;
    else if (src == DT_BF16 && dst == DT_F16)  { *fn = st->cu.fn_bf16_to_f16; *vec_shift = 3u; }
    else if (src == DT_F16 && dst == DT_BF16)  { *fn = st->cu.fn_f16_to_bf16; *vec_shift = 3u; }
    else if ((src == DT_BF16 && dst == DT_BF16) ||
             (src == DT_F16  && dst == DT_F16)) { *fn = st->cu.fn_copy_u16; *vec_shift = 3u; }
    else return false;
    return true;
}

/* Launches the legacy half-module kernel casting n elements of in_p into out_p (16-byte aligned device
 * buffers): loads the module on demand, false with errcode / errbuf set on an unsupported pair or failure. */
static bool rt_cuda_half_legacy_launch(RtState *st, RtDtype sdt, RtDtype ddt, CUdeviceptr in_p, CUdeviceptr out_p,
                                       uint64_t n, char *errcode, char *errbuf, size_t errsz) {
    CUfunction fn = NULL;
    unsigned int vec_shift = 0u;
    if (!rt_cuda_ensure_half_mod(st, errcode, errbuf, errsz)) return false;
    if (!rt_cuda_half_legacy_fn(st, sdt, ddt, &fn, &vec_shift) || !fn) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "unsupported CUDA half cast dtypes");
        return false;
    }
    void *params[3] = { &in_p, &out_p, &n };
    unsigned int bx = 256u;
    bool aligned16 = ((in_p | out_p) & (CUdeviceptr)15) == 0;
    uint64_t work = (vec_shift > 0u && aligned16) ? ((n >> vec_shift) > 0 ? (n >> vec_shift) : 1ULL) : n;
    unsigned int gx = rt_cuda_grid_1d_capped(work, bx);
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA half cast launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_cuda_half_cast(RtState *st, RtDtype dst_dt, const RtSlot *src,
                              uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!src || !src->is_cuda) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA half cast requires CUDA slot");
        return false;
    }
    CUfunction fn = NULL;
    unsigned int vec_shift = 0u;
    if (!rt_cuda_half_legacy_fn(st, src->dtype, dst_dt, &fn, &vec_shift)) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "unsupported CUDA half cast dtypes");
        return false;
    }
    int out_slot = rt_alloc_slot(st, dst_dt, src->numel, out_h, errbuf, errsz);
    if (out_slot < 0) {
        if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    uint64_t n = (uint64_t)src->numel;
    CUdeviceptr in_p = src->dev_ptr;
    CUdeviceptr out_p = st->slots[out_slot].dev_ptr;
    /* CR9-W1: f32 / bf16 / f16 pairs run the CPU-bit-exact kernels of the module preloaded at rt_cuda_init,
     * BEFORE any half-module load: a first CAST inside CGRAPH_BEGIN ... CGRAPH_END must not load a module. */
    int cast_rc = rt_cuda_cast_launch(st, src->dtype, dst_dt, in_p, out_p, n, errcode, errbuf, errsz);
    if (cast_rc > 0) return true;
    if (cast_rc < 0) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        return false;
    }
    if (n == 0) return true;
    /* Legacy fallback (ALIEN_ML_CUDA_CAST=0, f64 pairs, same-dtype 16-bit copies): the half module. */
    if (!rt_cuda_half_legacy_launch(st, src->dtype, dst_dt, in_p, out_p, n, errcode, errbuf, errsz)) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        return false;
    }
    return true;
}

/* True when the strided output positions are exactly [0, out_numel): extent>1 dims sorted by
 * output stride form the dense chain 1, d0, d0*d1, ... starting at offset 0. An empty copy
 * covers an empty output without the walk: it can carry huge dims next to a 0, e.g. shape
 * (0, 2^62, 2^62), and with iter_n > 0 every partial product is bounded by iter_n. */
static bool rt_strided_dense_cover(int rank, const int64_t *dims, const int64_t *ost,
                                   int64_t out_off, int64_t out_numel, int64_t iter_n) {
    if (out_off != 0 || iter_n != out_numel) return false;
    if (iter_n == 0) return true;
    int idx[8];
    int n = 0;
    for (int d = 0; d < rank; ++d) {
        if (dims[d] <= 1) continue;
        int k = n++;
        while (k > 0 && ost[idx[k - 1]] > ost[d]) { idx[k] = idx[k - 1]; --k; }
        idx[k] = d;
    }
    int64_t expect = 1;
    for (int k = 0; k < n; ++k) {
        if (ost[idx[k]] != expect) return false;
        expect *= dims[idx[k]];
    }
    return expect == out_numel;
}

static bool rt_cuda_half_copy_strided(RtState *st, RtSlot *src, int rank, int64_t in_off,
                                      const int64_t *shape, const int64_t *in_st,
                                      int64_t out_numel, int64_t out_off, const int64_t *out_st,
                                      uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!src || !src->is_cuda || (src->dtype != DT_BF16 && src->dtype != DT_F16)) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA half copy_strided requires bf16/f16 CUDA slot");
        return false;
    }
    if (rank < 1 || rank > 8 || out_numel < 0) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "bad CUDA half copy_strided rank/numel");
        return false;
    }
    int64_t iter_n = 1;
    int64_t dims[8] = {0}, ist[8] = {0}, ost[8] = {0};
    for (int d = 0; d < rank; ++d) {
        if (shape[d] < 0) {
            if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "negative dim in copy_strided");
            return false;
        }
        dims[d] = shape[d];
        ist[d] = in_st[d];
        ost[d] = out_st[d];
        if (__builtin_mul_overflow(iter_n, shape[d], &iter_n)) {
            if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "copy_strided numel overflow");
            return false;
        }
    }
    if (iter_n > out_numel) {
        if (errcode) strcpy(errcode, "ERR_BOUNDS");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "copy_strided shape exceeds out_numel");
        return false;
    }
    /* Validate min/max index bounds against src->numel and out_numel before launching. */
    if (iter_n > 0) {
        int64_t in_min = in_off, in_max = in_off, out_min = out_off, out_max = out_off;
        for (int d = 0; d < rank; ++d) {
            int64_t span = dims[d] - 1;
            if (span > 0) {
                int64_t di = 0, do_ = 0;
                if (__builtin_mul_overflow(span, ist[d], &di) ||
                    __builtin_mul_overflow(span, ost[d], &do_) ||
                    (di < 0 ? __builtin_add_overflow(in_min, di, &in_min)
                            : __builtin_add_overflow(in_max, di, &in_max)) ||
                    (do_ < 0 ? __builtin_add_overflow(out_min, do_, &out_min)
                             : __builtin_add_overflow(out_max, do_, &out_max))) {

                    if (errcode) strcpy(errcode, "ERR_BOUNDS");
                    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "copy_strided stride overflow");
                    return false;
                }
            }
        }
        if (in_min < 0 || in_max >= src->numel || out_min < 0 || out_max >= out_numel) {

            if (errcode) strcpy(errcode, "ERR_BOUNDS");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "copy_strided index out of bounds");
            return false;
        }
    }
    if (!rt_cuda_ensure_half_mod(st, errcode, errbuf, errsz)) return false;
    int out_slot = rt_alloc_slot(st, src->dtype, out_numel, out_h, errbuf, errsz);
    if (out_slot < 0) {
        if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    /* Device slots are not zeroed and the kernel writes only the strided positions: clear any
     * gaps (as the CPU path does) so recycled cu_pool blocks never leak a freed tensor. */
    if (st->slots[out_slot].nbytes > 0 && !rt_strided_dense_cover(rank, dims, ost, out_off, out_numel, iter_n)) {
        CUresult zr = st->cu.cuMemsetD8Async(st->slots[out_slot].dev_ptr, 0, st->slots[out_slot].nbytes, st->cu.stream);
        if (zr != CUDA_SUCCESS) {
            rt_free_slot_idx(st, out_slot);
            *out_h = 0;
            if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "zeroing copy_strided output failed: %d", zr);
            return false;
        }
    }
    if (iter_n == 0) return true;
    uint64_t n = (uint64_t)iter_n;
    CUdeviceptr in_p = src->dev_ptr;
    CUdeviceptr out_p = st->slots[out_slot].dev_ptr;
    unsigned int bx = 256u;
    CUresult r;
    if (rank == 1 && ist[0] == 1 && ost[0] == 1 && in_off == 0 && out_off == 0 &&
        ((in_p | out_p) & 15ULL) == 0ULL) {
        void *cparams[3] = { &in_p, &out_p, &n };
        uint64_t work = (n >> 3) > 0 ? (n >> 3) : 1ULL;
        unsigned int gx = rt_cuda_grid_1d_capped(work, bx);
        r = st->cu.cuLaunchKernel(st->cu.fn_copy_u16, gx, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, cparams, NULL);
    } else {
        bool vec8_ok = (rank >= 1 && ist[rank - 1] == 1 && ost[rank - 1] == 1 &&
                        (dims[rank - 1] % 8) == 0 && in_off >= 0 && out_off >= 0 &&
                        (in_off % 8) == 0 && (out_off % 8) == 0 &&
                        ((in_p | out_p) & 15ULL) == 0ULL);
        for (int d = 0; vec8_ok && d < rank - 1; ++d) {
            if ((ist[d] % 8) != 0 || (ost[d] % 8) != 0) vec8_ok = false;
        }
        int32_t rk32 = (int32_t)rank;
        int64_t eff_in_off = in_off, eff_out_off = out_off;
        if (vec8_ok) {
            rk32 = -rk32;
            n /= 8ULL;
            dims[rank - 1] /= 8;
            eff_in_off /= 8;
            eff_out_off /= 8;
            for (int d = 0; d < rank - 1; ++d) {
                ist[d] /= 8;
                ost[d] /= 8;
            }
        }
        void *params[9] = { &in_p, &out_p, &n, &eff_in_off, &eff_out_off, &rk32, dims, ist, ost };
        unsigned int gx = rt_cuda_grid_1d_capped(n, bx);
        r = st->cu.cuLaunchKernel(st->cu.fn_copy_strided_u16, gx, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    }
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA half copy_strided launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Vectorized 64-bit f32 Elementwise, Broadcast & Mask Kernels
 * ------------------------------------------------------------------------- */

static const char RT_CUDA_VEC_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    ".visible .entry alien_vec_add_f32(.param .u64 p_a, .param .u64 p_b, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .u64 %rd<16>; .reg .f32 %fa<5>; .reg .f32 %fb<5>; .reg .f32 %fc<5>;\n"
    "  ld.param.u64 %rd0, [p_a]; ld.param.u64 %rd1, [p_b]; ld.param.u64 %rd2, [p_out]; ld.param.u64 %rd3, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd4, %r0; cvt.u64.u32 %rd5, %r1; cvt.u64.u32 %rd6, %r2; cvt.u64.u32 %rd7, %r3;\n"
    "  mad.lo.u64 %rd8, %rd4, %rd5, %rd6; mul.lo.u64 %rd9, %rd7, %rd5;\n"
    "  shr.b64 %rd10, %rd3, 2; or.b64 %rd12, %rd0, %rd1; or.b64 %rd12, %rd12, %rd2;\n"
    "  and.b64 %rd12, %rd12, 15; setp.ne.u64 %p0, %rd12, 0; @%p0 mov.u64 %rd10, 0; mov.u64 %rd11, %rd8;\n"
    "L_V:\n"
    "  setp.ge.u64 %p0, %rd11, %rd10; @%p0 bra L_T;\n"
    "  shl.b64 %rd12, %rd11, 4;\n"
    "  add.u64 %rd13, %rd0, %rd12; ld.global.v4.f32 {%fa0, %fa1, %fa2, %fa3}, [%rd13];\n"
    "  add.u64 %rd14, %rd1, %rd12; ld.global.v4.f32 {%fb0, %fb1, %fb2, %fb3}, [%rd14];\n"
    "  add.rn.f32 %fc0, %fa0, %fb0; add.rn.f32 %fc1, %fa1, %fb1;\n"
    "  add.rn.f32 %fc2, %fa2, %fb2; add.rn.f32 %fc3, %fa3, %fb3;\n"
    "  add.u64 %rd15, %rd2, %rd12; st.global.v4.f32 [%rd15], {%fc0, %fc1, %fc2, %fc3};\n"
    "  add.u64 %rd11, %rd11, %rd9; bra L_V;\n"
    "L_T:\n"
    "  shl.b64 %rd12, %rd10, 2; add.u64 %rd11, %rd12, %rd8;\n"
    "L_T_L:\n"
    "  setp.ge.u64 %p1, %rd11, %rd3; @%p1 bra L_E;\n"
    "  shl.b64 %rd12, %rd11, 2;\n"
    "  add.u64 %rd13, %rd0, %rd12; ld.global.f32 %fa4, [%rd13];\n"
    "  add.u64 %rd14, %rd1, %rd12; ld.global.f32 %fb4, [%rd14];\n"
    "  add.rn.f32 %fc4, %fa4, %fb4;\n"
    "  add.u64 %rd15, %rd2, %rd12; st.global.f32 [%rd15], %fc4;\n"
    "  add.u64 %rd11, %rd11, %rd9; bra L_T_L;\n"
    "L_E: ret;\n"
    "}\n"
    ".visible .entry alien_vec_sub_f32(.param .u64 p_a, .param .u64 p_b, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .u64 %rd<16>; .reg .f32 %fa<5>; .reg .f32 %fb<5>; .reg .f32 %fc<5>;\n"
    "  ld.param.u64 %rd0, [p_a]; ld.param.u64 %rd1, [p_b]; ld.param.u64 %rd2, [p_out]; ld.param.u64 %rd3, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd4, %r0; cvt.u64.u32 %rd5, %r1; cvt.u64.u32 %rd6, %r2; cvt.u64.u32 %rd7, %r3;\n"
    "  mad.lo.u64 %rd8, %rd4, %rd5, %rd6; mul.lo.u64 %rd9, %rd7, %rd5;\n"
    "  shr.b64 %rd10, %rd3, 2; or.b64 %rd12, %rd0, %rd1; or.b64 %rd12, %rd12, %rd2;\n"
    "  and.b64 %rd12, %rd12, 15; setp.ne.u64 %p0, %rd12, 0; @%p0 mov.u64 %rd10, 0; mov.u64 %rd11, %rd8;\n"
    "L_V:\n"
    "  setp.ge.u64 %p0, %rd11, %rd10; @%p0 bra L_T;\n"
    "  shl.b64 %rd12, %rd11, 4;\n"
    "  add.u64 %rd13, %rd0, %rd12; ld.global.v4.f32 {%fa0, %fa1, %fa2, %fa3}, [%rd13];\n"
    "  add.u64 %rd14, %rd1, %rd12; ld.global.v4.f32 {%fb0, %fb1, %fb2, %fb3}, [%rd14];\n"
    "  sub.rn.f32 %fc0, %fa0, %fb0; sub.rn.f32 %fc1, %fa1, %fb1;\n"
    "  sub.rn.f32 %fc2, %fa2, %fb2; sub.rn.f32 %fc3, %fa3, %fb3;\n"
    "  add.u64 %rd15, %rd2, %rd12; st.global.v4.f32 [%rd15], {%fc0, %fc1, %fc2, %fc3};\n"
    "  add.u64 %rd11, %rd11, %rd9; bra L_V;\n"
    "L_T:\n"
    "  shl.b64 %rd12, %rd10, 2; add.u64 %rd11, %rd12, %rd8;\n"
    "L_T_L:\n"
    "  setp.ge.u64 %p1, %rd11, %rd3; @%p1 bra L_E;\n"
    "  shl.b64 %rd12, %rd11, 2;\n"
    "  add.u64 %rd13, %rd0, %rd12; ld.global.f32 %fa4, [%rd13];\n"
    "  add.u64 %rd14, %rd1, %rd12; ld.global.f32 %fb4, [%rd14];\n"
    "  sub.rn.f32 %fc4, %fa4, %fb4;\n"
    "  add.u64 %rd15, %rd2, %rd12; st.global.f32 [%rd15], %fc4;\n"
    "  add.u64 %rd11, %rd11, %rd9; bra L_T_L;\n"
    "L_E: ret;\n"
    "}\n"
    ".visible .entry alien_vec_mul_f32(.param .u64 p_a, .param .u64 p_b, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .u64 %rd<16>; .reg .f32 %fa<5>; .reg .f32 %fb<5>; .reg .f32 %fc<5>;\n"
    "  ld.param.u64 %rd0, [p_a]; ld.param.u64 %rd1, [p_b]; ld.param.u64 %rd2, [p_out]; ld.param.u64 %rd3, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd4, %r0; cvt.u64.u32 %rd5, %r1; cvt.u64.u32 %rd6, %r2; cvt.u64.u32 %rd7, %r3;\n"
    "  mad.lo.u64 %rd8, %rd4, %rd5, %rd6; mul.lo.u64 %rd9, %rd7, %rd5;\n"
    "  shr.b64 %rd10, %rd3, 2; or.b64 %rd12, %rd0, %rd1; or.b64 %rd12, %rd12, %rd2;\n"
    "  and.b64 %rd12, %rd12, 15; setp.ne.u64 %p0, %rd12, 0; @%p0 mov.u64 %rd10, 0; mov.u64 %rd11, %rd8;\n"
    "L_V:\n"
    "  setp.ge.u64 %p0, %rd11, %rd10; @%p0 bra L_T;\n"
    "  shl.b64 %rd12, %rd11, 4;\n"
    "  add.u64 %rd13, %rd0, %rd12; ld.global.v4.f32 {%fa0, %fa1, %fa2, %fa3}, [%rd13];\n"
    "  add.u64 %rd14, %rd1, %rd12; ld.global.v4.f32 {%fb0, %fb1, %fb2, %fb3}, [%rd14];\n"
    "  mul.rn.f32 %fc0, %fa0, %fb0; mul.rn.f32 %fc1, %fa1, %fb1;\n"
    "  mul.rn.f32 %fc2, %fa2, %fb2; mul.rn.f32 %fc3, %fa3, %fb3;\n"
    "  add.u64 %rd15, %rd2, %rd12; st.global.v4.f32 [%rd15], {%fc0, %fc1, %fc2, %fc3};\n"
    "  add.u64 %rd11, %rd11, %rd9; bra L_V;\n"
    "L_T:\n"
    "  shl.b64 %rd12, %rd10, 2; add.u64 %rd11, %rd12, %rd8;\n"
    "L_T_L:\n"
    "  setp.ge.u64 %p1, %rd11, %rd3; @%p1 bra L_E;\n"
    "  shl.b64 %rd12, %rd11, 2;\n"
    "  add.u64 %rd13, %rd0, %rd12; ld.global.f32 %fa4, [%rd13];\n"
    "  add.u64 %rd14, %rd1, %rd12; ld.global.f32 %fb4, [%rd14];\n"
    "  mul.rn.f32 %fc4, %fa4, %fb4;\n"
    "  add.u64 %rd15, %rd2, %rd12; st.global.f32 [%rd15], %fc4;\n"
    "  add.u64 %rd11, %rd11, %rd9; bra L_T_L;\n"
    "L_E: ret;\n"
    "}\n"
    ".visible .entry alien_vec_div_f32(.param .u64 p_a, .param .u64 p_b, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .u64 %rd<16>; .reg .f32 %fa<5>; .reg .f32 %fb<5>; .reg .f32 %fc<5>;\n"
    "  ld.param.u64 %rd0, [p_a]; ld.param.u64 %rd1, [p_b]; ld.param.u64 %rd2, [p_out]; ld.param.u64 %rd3, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd4, %r0; cvt.u64.u32 %rd5, %r1; cvt.u64.u32 %rd6, %r2; cvt.u64.u32 %rd7, %r3;\n"
    "  mad.lo.u64 %rd8, %rd4, %rd5, %rd6; mul.lo.u64 %rd9, %rd7, %rd5;\n"
    "  shr.b64 %rd10, %rd3, 2; or.b64 %rd12, %rd0, %rd1; or.b64 %rd12, %rd12, %rd2;\n"
    "  and.b64 %rd12, %rd12, 15; setp.ne.u64 %p0, %rd12, 0; @%p0 mov.u64 %rd10, 0; mov.u64 %rd11, %rd8;\n"
    "L_V:\n"
    "  setp.ge.u64 %p0, %rd11, %rd10; @%p0 bra L_T;\n"
    "  shl.b64 %rd12, %rd11, 4;\n"
    "  add.u64 %rd13, %rd0, %rd12; ld.global.v4.f32 {%fa0, %fa1, %fa2, %fa3}, [%rd13];\n"
    "  add.u64 %rd14, %rd1, %rd12; ld.global.v4.f32 {%fb0, %fb1, %fb2, %fb3}, [%rd14];\n"
    "  div.rn.f32 %fc0, %fa0, %fb0; div.rn.f32 %fc1, %fa1, %fb1;\n"
    "  div.rn.f32 %fc2, %fa2, %fb2; div.rn.f32 %fc3, %fa3, %fb3;\n"
    "  add.u64 %rd15, %rd2, %rd12; st.global.v4.f32 [%rd15], {%fc0, %fc1, %fc2, %fc3};\n"
    "  add.u64 %rd11, %rd11, %rd9; bra L_V;\n"
    "L_T:\n"
    "  shl.b64 %rd12, %rd10, 2; add.u64 %rd11, %rd12, %rd8;\n"
    "L_T_L:\n"
    "  setp.ge.u64 %p1, %rd11, %rd3; @%p1 bra L_E;\n"
    "  shl.b64 %rd12, %rd11, 2;\n"
    "  add.u64 %rd13, %rd0, %rd12; ld.global.f32 %fa4, [%rd13];\n"
    "  add.u64 %rd14, %rd1, %rd12; ld.global.f32 %fb4, [%rd14];\n"
    "  div.rn.f32 %fc4, %fa4, %fb4;\n"
    "  add.u64 %rd15, %rd2, %rd12; st.global.f32 [%rd15], %fc4;\n"
    "  add.u64 %rd11, %rd11, %rd9; bra L_T_L;\n"
    "L_E: ret;\n"
    "}\n"
    ".visible .entry alien_vec_max_f32(.param .u64 p_a, .param .u64 p_b, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .u64 %rd<16>; .reg .f32 %fa<5>; .reg .f32 %fb<5>; .reg .f32 %fc<5>;\n"
    "  ld.param.u64 %rd0, [p_a]; ld.param.u64 %rd1, [p_b]; ld.param.u64 %rd2, [p_out]; ld.param.u64 %rd3, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd4, %r0; cvt.u64.u32 %rd5, %r1; cvt.u64.u32 %rd6, %r2; cvt.u64.u32 %rd7, %r3;\n"
    "  mad.lo.u64 %rd8, %rd4, %rd5, %rd6; mul.lo.u64 %rd9, %rd7, %rd5;\n"
    "  shr.b64 %rd10, %rd3, 2; or.b64 %rd12, %rd0, %rd1; or.b64 %rd12, %rd12, %rd2;\n"
    "  and.b64 %rd12, %rd12, 15; setp.ne.u64 %p0, %rd12, 0; @%p0 mov.u64 %rd10, 0; mov.u64 %rd11, %rd8;\n"
    "L_V:\n"
    "  setp.ge.u64 %p0, %rd11, %rd10; @%p0 bra L_T;\n"
    "  shl.b64 %rd12, %rd11, 4;\n"
    "  add.u64 %rd13, %rd0, %rd12; ld.global.v4.f32 {%fa0, %fa1, %fa2, %fa3}, [%rd13];\n"
    "  add.u64 %rd14, %rd1, %rd12; ld.global.v4.f32 {%fb0, %fb1, %fb2, %fb3}, [%rd14];\n"
    "  max.NaN.f32 %fc0, %fa0, %fb0; max.NaN.f32 %fc1, %fa1, %fb1;\n"
    "  max.NaN.f32 %fc2, %fa2, %fb2; max.NaN.f32 %fc3, %fa3, %fb3;\n"
    "  add.u64 %rd15, %rd2, %rd12; st.global.v4.f32 [%rd15], {%fc0, %fc1, %fc2, %fc3};\n"
    "  add.u64 %rd11, %rd11, %rd9; bra L_V;\n"
    "L_T:\n"
    "  shl.b64 %rd12, %rd10, 2; add.u64 %rd11, %rd12, %rd8;\n"
    "L_T_L:\n"
    "  setp.ge.u64 %p1, %rd11, %rd3; @%p1 bra L_E;\n"
    "  shl.b64 %rd12, %rd11, 2;\n"
    "  add.u64 %rd13, %rd0, %rd12; ld.global.f32 %fa4, [%rd13];\n"
    "  add.u64 %rd14, %rd1, %rd12; ld.global.f32 %fb4, [%rd14];\n"
    "  max.NaN.f32 %fc4, %fa4, %fb4;\n"
    "  add.u64 %rd15, %rd2, %rd12; st.global.f32 [%rd15], %fc4;\n"
    "  add.u64 %rd11, %rd11, %rd9; bra L_T_L;\n"
    "L_E: ret;\n"
    "}\n"
    ".visible .entry alien_vec_bcast_f32(\n"
    "  .param .u64 p_a, .param .u64 p_b, .param .u64 p_out,\n"
    "  .param .u64 p_rows, .param .u64 p_cols,\n"
    "  .param .s32 p_mode, .param .s32 p_op, .param .s32 p_swap\n"
    ") {\n"
    "  .reg .pred %p<10>; .reg .u32 %r<8>; .reg .s32 %rs<4>; .reg .u64 %rd<22>;\n"
    "  .reg .f32 %fa<4>; .reg .f32 %fb<4>; .reg .f32 %fc<4>; .reg .f32 %fs0;\n"
    "  ld.param.u64 %rd0, [p_a]; ld.param.u64 %rd1, [p_b]; ld.param.u64 %rd2, [p_out];\n"
    "  ld.param.u64 %rd3, [p_rows]; ld.param.u64 %rd4, [p_cols];\n"
    "  ld.param.s32 %rs0, [p_mode]; ld.param.s32 %rs1, [p_op]; ld.param.s32 %rs2, [p_swap];\n"
    "  mov.u32 %r0, %ctaid.y; mov.u32 %r1, %nctaid.y;\n"
    "  mov.u32 %r2, %ctaid.x; mov.u32 %r3, %ntid.x; mov.u32 %r4, %tid.x; mov.u32 %r5, %nctaid.x;\n"
    "  cvt.u64.u32 %rd5, %r0; cvt.u64.u32 %rd6, %r1;\n"
    "  cvt.u64.u32 %rd7, %r2; cvt.u64.u32 %rd8, %r3; cvt.u64.u32 %rd9, %r4; cvt.u64.u32 %rd10, %r5;\n"
    "  mad.lo.u64 %rd11, %rd7, %rd8, %rd9; mul.lo.u64 %rd12, %rd10, %rd8;\n"
    "  setp.eq.s32 %p6, %rs0, 0; setp.eq.s32 %p7, %rs0, 1; setp.ne.s32 %p8, %rs2, 0;\n"
    "  mov.f32 %fs0, 0f00000000; @%p6 ld.global.f32 %fs0, [%rd1];\n"
    "  and.b64 %rd13, %rd4, 3; or.b64 %rd14, %rd0, %rd2;\n"
    "  setp.eq.s32 %p2, %rs0, 2; @%p2 or.b64 %rd14, %rd14, %rd1;\n"
    "  and.b64 %rd14, %rd14, 15; or.b64 %rd13, %rd13, %rd14;\n"
    "  setp.eq.u64 %p9, %rd13, 0; @!%p9 bra L_SCAL_ROW;\n"
    "  shr.b64 %rd14, %rd4, 2;\n"
    "L_VROW:\n"
    "  setp.ge.u64 %p0, %rd5, %rd3; @%p0 bra L_END;\n"
    "  @%p7 shl.b64 %rd15, %rd5, 2; @%p7 add.u64 %rd15, %rd1, %rd15; @%p7 ld.global.f32 %fs0, [%rd15];\n"
    "  mul.lo.u64 %rd16, %rd5, %rd4; shl.b64 %rd16, %rd16, 2;\n"
    "  add.u64 %rd17, %rd0, %rd16; add.u64 %rd18, %rd2, %rd16; mov.u64 %rd19, %rd11;\n"
    "L_VCOL:\n"
    "  setp.ge.u64 %p1, %rd19, %rd14; @%p1 bra L_VNEXT_ROW;\n"
    "  shl.b64 %rd20, %rd19, 4; add.u64 %rd21, %rd17, %rd20;\n"
    "  ld.global.v4.f32 {%fa0, %fa1, %fa2, %fa3}, [%rd21];\n"
    "  setp.eq.s32 %p2, %rs0, 2; @%p2 bra L_VLOAD_SUF;\n"
    "  mov.f32 %fb0, %fs0; mov.f32 %fb1, %fs0; mov.f32 %fb2, %fs0; mov.f32 %fb3, %fs0; bra L_VCOMPUTE;\n"
    "L_VLOAD_SUF:\n"
    "  add.u64 %rd21, %rd1, %rd20; ld.global.v4.f32 {%fb0, %fb1, %fb2, %fb3}, [%rd21];\n"
    "L_VCOMPUTE:\n"
    "  @!%p8 bra L_VOP;\n"
    "  mov.f32 %fc0, %fa0; mov.f32 %fa0, %fb0; mov.f32 %fb0, %fc0;\n"
    "  mov.f32 %fc1, %fa1; mov.f32 %fa1, %fb1; mov.f32 %fb1, %fc1;\n"
    "  mov.f32 %fc2, %fa2; mov.f32 %fa2, %fb2; mov.f32 %fb2, %fc2;\n"
    "  mov.f32 %fc3, %fa3; mov.f32 %fa3, %fb3; mov.f32 %fb3, %fc3;\n"
    "L_VOP:\n"
    "  setp.eq.s32 %p3, %rs1, 0; @%p3 bra L_VADD;\n"
    "  setp.eq.s32 %p3, %rs1, 1; @%p3 bra L_VSUB;\n"
    "  setp.eq.s32 %p3, %rs1, 2; @%p3 bra L_VMUL;\n"
    "  div.rn.f32 %fc0, %fa0, %fb0; div.rn.f32 %fc1, %fa1, %fb1;\n"
    "  div.rn.f32 %fc2, %fa2, %fb2; div.rn.f32 %fc3, %fa3, %fb3; bra L_VSTORE;\n"
    "L_VADD:\n"
    "  add.rn.f32 %fc0, %fa0, %fb0; add.rn.f32 %fc1, %fa1, %fb1;\n"
    "  add.rn.f32 %fc2, %fa2, %fb2; add.rn.f32 %fc3, %fa3, %fb3; bra L_VSTORE;\n"
    "L_VSUB:\n"
    "  sub.rn.f32 %fc0, %fa0, %fb0; sub.rn.f32 %fc1, %fa1, %fb1;\n"
    "  sub.rn.f32 %fc2, %fa2, %fb2; sub.rn.f32 %fc3, %fa3, %fb3; bra L_VSTORE;\n"
    "L_VMUL:\n"
    "  mul.rn.f32 %fc0, %fa0, %fb0; mul.rn.f32 %fc1, %fa1, %fb1;\n"
    "  mul.rn.f32 %fc2, %fa2, %fb2; mul.rn.f32 %fc3, %fa3, %fb3;\n"
    "L_VSTORE:\n"
    "  add.u64 %rd21, %rd18, %rd20; st.global.v4.f32 [%rd21], {%fc0, %fc1, %fc2, %fc3};\n"
    "  add.u64 %rd19, %rd19, %rd12; bra L_VCOL;\n"
    "L_VNEXT_ROW:\n"
    "  add.u64 %rd5, %rd5, %rd6; bra L_VROW;\n"
    "L_SCAL_ROW:\n"
    "  setp.ge.u64 %p0, %rd5, %rd3; @%p0 bra L_END;\n"
    "  @%p7 shl.b64 %rd15, %rd5, 2; @%p7 add.u64 %rd15, %rd1, %rd15; @%p7 ld.global.f32 %fs0, [%rd15];\n"
    "  mul.lo.u64 %rd16, %rd5, %rd4; shl.b64 %rd16, %rd16, 2;\n"
    "  add.u64 %rd17, %rd0, %rd16; add.u64 %rd18, %rd2, %rd16; mov.u64 %rd19, %rd11;\n"
    "L_SCOL:\n"
    "  setp.ge.u64 %p1, %rd19, %rd4; @%p1 bra L_SNEXT_ROW;\n"
    "  shl.b64 %rd20, %rd19, 2; add.u64 %rd21, %rd17, %rd20; ld.global.f32 %fa0, [%rd21];\n"
    "  setp.eq.s32 %p2, %rs0, 2; @%p2 bra L_SLOAD_SUF;\n"
    "  mov.f32 %fb0, %fs0; bra L_SCOMP;\n"
    "L_SLOAD_SUF:\n"
    "  add.u64 %rd21, %rd1, %rd20; ld.global.f32 %fb0, [%rd21];\n"
    "L_SCOMP:\n"
    "  @!%p8 bra L_SOP;\n"
    "  mov.f32 %fc0, %fa0; mov.f32 %fa0, %fb0; mov.f32 %fb0, %fc0;\n"
    "L_SOP:\n"
    "  setp.eq.s32 %p3, %rs1, 0; @%p3 bra L_SADD;\n"
    "  setp.eq.s32 %p3, %rs1, 1; @%p3 bra L_SSUB;\n"
    "  setp.eq.s32 %p3, %rs1, 2; @%p3 bra L_SMUL;\n"
    "  div.rn.f32 %fc0, %fa0, %fb0; bra L_SSTORE;\n"
    "L_SADD: add.rn.f32 %fc0, %fa0, %fb0; bra L_SSTORE;\n"
    "L_SSUB: sub.rn.f32 %fc0, %fa0, %fb0; bra L_SSTORE;\n"
    "L_SMUL: mul.rn.f32 %fc0, %fa0, %fb0;\n"
    "L_SSTORE:\n"
    "  add.u64 %rd21, %rd18, %rd20; st.global.f32 [%rd21], %fc0;\n"
    "  add.u64 %rd19, %rd19, %rd12; bra L_SCOL;\n"
    "L_SNEXT_ROW:\n"
    "  add.u64 %rd5, %rd5, %rd6; bra L_SCAL_ROW;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_vec_exp_f32(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .u64 %rd<15>; .reg .f32 %f<10>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "  shr.b64 %rd9, %rd2, 2; or.b64 %rd11, %rd0, %rd1; and.b64 %rd11, %rd11, 15;\n"
    "  setp.ne.u64 %p0, %rd11, 0; @%p0 mov.u64 %rd9, 0; mov.u64 %rd10, %rd7; mov.f32 %f9, 0f3fb8aa3b;\n"
    "L_V:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9; @%p0 bra L_T;\n"
    "  shl.b64 %rd11, %rd10, 4; add.u64 %rd12, %rd0, %rd11;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd12];\n"
    "  mul.rn.f32 %f4, %f0, %f9; ex2.approx.f32 %f4, %f4;\n"
    "  mul.rn.f32 %f5, %f1, %f9; ex2.approx.f32 %f5, %f5;\n"
    "  mul.rn.f32 %f6, %f2, %f9; ex2.approx.f32 %f6, %f6;\n"
    "  mul.rn.f32 %f7, %f3, %f9; ex2.approx.f32 %f7, %f7;\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.v4.f32 [%rd13], {%f4, %f5, %f6, %f7};\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_V;\n"
    "L_T:\n"
    "  shl.b64 %rd11, %rd9, 2; add.u64 %rd10, %rd11, %rd7;\n"
    "L_T_L:\n"
    "  setp.ge.u64 %p1, %rd10, %rd2; @%p1 bra L_E;\n"
    "  shl.b64 %rd11, %rd10, 2; add.u64 %rd12, %rd0, %rd11; ld.global.f32 %f8, [%rd12];\n"
    "  mul.rn.f32 %f8, %f8, %f9; ex2.approx.f32 %f8, %f8;\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.f32 [%rd13], %f8;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_T_L;\n"
    "L_E: ret;\n"
    "}\n"
    ".visible .entry alien_vec_rsqrt_f32(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<3>; .reg .u32 %r<4>; .reg .u64 %rd<15>; .reg .f32 %f<10>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "  shr.b64 %rd9, %rd2, 2; or.b64 %rd11, %rd0, %rd1; and.b64 %rd11, %rd11, 15;\n"
    "  setp.ne.u64 %p0, %rd11, 0; @%p0 mov.u64 %rd9, 0; mov.u64 %rd10, %rd7; mov.f32 %f9, 0f3f800000;\n"
    "L_V:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9; @%p0 bra L_T;\n"
    "  shl.b64 %rd11, %rd10, 4; add.u64 %rd12, %rd0, %rd11;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd12];\n"
    "  sqrt.rn.f32 %f4, %f0; div.rn.f32 %f4, %f9, %f4;\n"
    "  sqrt.rn.f32 %f5, %f1; div.rn.f32 %f5, %f9, %f5;\n"
    "  sqrt.rn.f32 %f6, %f2; div.rn.f32 %f6, %f9, %f6;\n"
    "  sqrt.rn.f32 %f7, %f3; div.rn.f32 %f7, %f9, %f7;\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.v4.f32 [%rd13], {%f4, %f5, %f6, %f7};\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_V;\n"
    "L_T:\n"
    "  shl.b64 %rd11, %rd9, 2; add.u64 %rd10, %rd11, %rd7;\n"
    "L_T_L:\n"
    "  setp.ge.u64 %p1, %rd10, %rd2; @%p1 bra L_E;\n"
    "  shl.b64 %rd11, %rd10, 2; add.u64 %rd12, %rd0, %rd11; ld.global.f32 %f8, [%rd12];\n"
    "  sqrt.rn.f32 %f8, %f8; div.rn.f32 %f8, %f9, %f8;\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.f32 [%rd13], %f8;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_T_L;\n"
    "L_E: ret;\n"
    "}\n"
    /* silu(-Inf) is +0 (matching rt_silu_libm_f32), not -Inf * 0 = NaN: every lane selects 0 for an exact -Inf input. */
    ".visible .entry alien_vec_silu_f32(.param .u64 p_in, .param .u64 p_out, .param .u64 p_n) {\n"
    "  .reg .pred %p<6>; .reg .u32 %r<4>; .reg .u64 %rd<15>; .reg .f32 %f<16>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_n];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.x; mov.u32 %r2, %tid.x; mov.u32 %r3, %nctaid.x;\n"
    "  cvt.u64.u32 %rd3, %r0; cvt.u64.u32 %rd4, %r1; cvt.u64.u32 %rd5, %r2; cvt.u64.u32 %rd6, %r3;\n"
    "  mad.lo.u64 %rd7, %rd3, %rd4, %rd5; mul.lo.u64 %rd8, %rd6, %rd4;\n"
    "  shr.b64 %rd9, %rd2, 2; or.b64 %rd11, %rd0, %rd1; and.b64 %rd11, %rd11, 15;\n"
    "  setp.ne.u64 %p0, %rd11, 0; @%p0 mov.u64 %rd9, 0; mov.u64 %rd10, %rd7; mov.f32 %f14, 0f3fb8aa3b; mov.f32 %f15, 0f3f800000;\n"
    "L_V:\n"
    "  setp.ge.u64 %p0, %rd10, %rd9; @%p0 bra L_T;\n"
    "  shl.b64 %rd11, %rd10, 4; add.u64 %rd12, %rd0, %rd11;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd12];\n"
    "  abs.f32 %f8, %f0; neg.f32 %f8, %f8; mul.rn.f32 %f8, %f8, %f14; ex2.approx.f32 %f8, %f8;\n"
    "  add.rn.f32 %f9, %f15, %f8; setp.ge.f32 %p2, %f0, 0f00000000; selp.f32 %f10, %f15, %f8, %p2;\n"
    "  div.rn.f32 %f10, %f10, %f9; mul.rn.f32 %f4, %f0, %f10;\n"
    "  setp.eq.f32 %p3, %f0, 0fFF800000; selp.f32 %f4, 0f00000000, %f4, %p3;\n"
    "  abs.f32 %f8, %f1; neg.f32 %f8, %f8; mul.rn.f32 %f8, %f8, %f14; ex2.approx.f32 %f8, %f8;\n"
    "  add.rn.f32 %f9, %f15, %f8; setp.ge.f32 %p2, %f1, 0f00000000; selp.f32 %f10, %f15, %f8, %p2;\n"
    "  div.rn.f32 %f10, %f10, %f9; mul.rn.f32 %f5, %f1, %f10;\n"
    "  setp.eq.f32 %p3, %f1, 0fFF800000; selp.f32 %f5, 0f00000000, %f5, %p3;\n"
    "  abs.f32 %f8, %f2; neg.f32 %f8, %f8; mul.rn.f32 %f8, %f8, %f14; ex2.approx.f32 %f8, %f8;\n"
    "  add.rn.f32 %f9, %f15, %f8; setp.ge.f32 %p2, %f2, 0f00000000; selp.f32 %f10, %f15, %f8, %p2;\n"
    "  div.rn.f32 %f10, %f10, %f9; mul.rn.f32 %f6, %f2, %f10;\n"
    "  setp.eq.f32 %p3, %f2, 0fFF800000; selp.f32 %f6, 0f00000000, %f6, %p3;\n"
    "  abs.f32 %f8, %f3; neg.f32 %f8, %f8; mul.rn.f32 %f8, %f8, %f14; ex2.approx.f32 %f8, %f8;\n"
    "  add.rn.f32 %f9, %f15, %f8; setp.ge.f32 %p2, %f3, 0f00000000; selp.f32 %f10, %f15, %f8, %p2;\n"
    "  div.rn.f32 %f10, %f10, %f9; mul.rn.f32 %f7, %f3, %f10;\n"
    "  setp.eq.f32 %p3, %f3, 0fFF800000; selp.f32 %f7, 0f00000000, %f7, %p3;\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.v4.f32 [%rd13], {%f4, %f5, %f6, %f7};\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_V;\n"
    "L_T:\n"
    "  shl.b64 %rd11, %rd9, 2; add.u64 %rd10, %rd11, %rd7;\n"
    "L_T_L:\n"
    "  setp.ge.u64 %p1, %rd10, %rd2; @%p1 bra L_E;\n"
    "  shl.b64 %rd11, %rd10, 2; add.u64 %rd12, %rd0, %rd11; ld.global.f32 %f0, [%rd12];\n"
    "  abs.f32 %f8, %f0; neg.f32 %f8, %f8; mul.rn.f32 %f8, %f8, %f14; ex2.approx.f32 %f8, %f8;\n"
    "  add.rn.f32 %f9, %f15, %f8; setp.ge.f32 %p2, %f0, 0f00000000; selp.f32 %f10, %f15, %f8, %p2;\n"
    "  div.rn.f32 %f10, %f10, %f9; mul.rn.f32 %f4, %f0, %f10;\n"
    "  setp.eq.f32 %p3, %f0, 0fFF800000; selp.f32 %f4, 0f00000000, %f4, %p3;\n"
    "  add.u64 %rd13, %rd1, %rd11; st.global.f32 [%rd13], %f4;\n"
    "  add.u64 %rd10, %rd10, %rd8; bra L_T_L;\n"
    "L_E: ret;\n"
    "}\n"
    ".visible .entry alien_vec_tril_mask_f32(.param .u64 p_out, .param .u64 p_s) {\n"
    "  .reg .pred %p<4>; .reg .u32 %r<6>; .reg .u64 %rd<14>; .reg .f32 %f<3>;\n"
    "  ld.param.u64 %rd0, [p_out]; ld.param.u64 %rd1, [p_s];\n"
    "  mov.u32 %r0, %ctaid.y; mov.u32 %r1, %nctaid.y;\n"
    "  mov.u32 %r2, %ctaid.x; mov.u32 %r3, %ntid.x; mov.u32 %r4, %tid.x; mov.u32 %r5, %nctaid.x;\n"
    "  cvt.u64.u32 %rd2, %r0; cvt.u64.u32 %rd3, %r1;\n"
    "  cvt.u64.u32 %rd4, %r2; cvt.u64.u32 %rd5, %r3; cvt.u64.u32 %rd6, %r4; cvt.u64.u32 %rd7, %r5;\n"
    "  mad.lo.u64 %rd8, %rd4, %rd5, %rd6; mul.lo.u64 %rd9, %rd7, %rd5;\n"
    "  mov.f32 %f0, 0f00000000; mov.f32 %f1, 0fff800000;\n"
    "L_R:\n"
    "  setp.ge.u64 %p0, %rd2, %rd1; @%p0 bra L_E;\n"
    "  mul.lo.u64 %rd10, %rd2, %rd1; mov.u64 %rd11, %rd8;\n"
    "L_C:\n"
    "  setp.ge.u64 %p1, %rd11, %rd1; @%p1 bra L_NR;\n"
    "  setp.gt.u64 %p2, %rd11, %rd2; selp.f32 %f2, %f1, %f0, %p2;\n"
    "  add.u64 %rd12, %rd10, %rd11; shl.b64 %rd12, %rd12, 2;\n"
    "  add.u64 %rd13, %rd0, %rd12; st.global.f32 [%rd13], %f2;\n"
    "  add.u64 %rd11, %rd11, %rd9; bra L_C;\n"
    "L_NR:\n"
    "  add.u64 %rd2, %rd2, %rd3; bra L_R;\n"
    "L_E: ret;\n"
    "}\n"
    ".visible .entry alien_vec_copy_row_strided_f32(\n"
    "  .param .u64 p_in, .param .u64 p_out,\n"
    "  .param .u64 p_outer_rows, .param .u64 p_inner,\n"
    "  .param .s64 p_in_off, .param .s64 p_out_off, .param .s32 p_rank_out,\n"
    "  .param .align 8 .b8 p_dims[64], .param .align 8 .b8 p_ist[64], .param .align 8 .b8 p_ost[64]\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .u32 %r<6>; .reg .s32 %rs<4>; .reg .s64 %sd<12>; .reg .u64 %rd<22>; .reg .f32 %f<5>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out];\n"
    "  ld.param.u64 %rd2, [p_outer_rows]; ld.param.u64 %rd3, [p_inner];\n"
    "  ld.param.s64 %sd0, [p_in_off]; ld.param.s64 %sd1, [p_out_off]; ld.param.s32 %rs0, [p_rank_out];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.y; mov.u32 %r2, %tid.y; mov.u32 %r3, %nctaid.x; mov.u32 %r4, %tid.x;\n"
    "  cvt.u64.u32 %rd4, %r0; cvt.u64.u32 %rd5, %r1; cvt.u64.u32 %rd6, %r2; cvt.u64.u32 %rd7, %r3; cvt.u64.u32 %rd8, %r4;\n"
    "  mad.lo.u64 %rd9, %rd4, %rd5, %rd6; mul.lo.u64 %rd10, %rd7, %rd5;\n"
    "  and.b64 %rd11, %rd3, 3; setp.eq.u64 %p4, %rd11, 0; setp.ge.u64 %p5, %rd3, 128; and.pred %p4, %p4, %p5;\n"
    "  shr.b64 %rd12, %rd3, 2;\n"
    "L_ROW:\n"
    "  setp.ge.u64 %p0, %rd9, %rd2; @%p0 bra L_END;\n"
    "  mov.s64 %sd2, %rd9; mov.s64 %sd3, %sd0; mov.s64 %sd4, %sd1; sub.s32 %rs1, %rs0, 1;\n"
    "L_DEC:\n"
    "  setp.lt.s32 %p1, %rs1, 0; @%p1 bra L_COPY;\n"
    "  cvt.s64.s32 %sd5, %rs1; shl.b64 %rd13, %sd5, 3;\n"
    "  mov.u64 %rd14, p_dims; add.u64 %rd14, %rd14, %rd13; ld.param.s64 %sd6, [%rd14];\n"
    "  mov.u64 %rd14, p_ist;  add.u64 %rd14, %rd14, %rd13; ld.param.s64 %sd7, [%rd14];\n"
    "  mov.u64 %rd14, p_ost;  add.u64 %rd14, %rd14, %rd13; ld.param.s64 %sd8, [%rd14];\n"
    "  rem.s64 %sd9, %sd2, %sd6; div.s64 %sd2, %sd2, %sd6;\n"
    "  mad.lo.s64 %sd3, %sd9, %sd7, %sd3; mad.lo.s64 %sd4, %sd9, %sd8, %sd4;\n"
    "  sub.s32 %rs1, %rs1, 1; bra L_DEC;\n"
    "L_COPY:\n"
    "  shl.b64 %rd15, %sd3, 2; add.u64 %rd16, %rd0, %rd15;\n"
    "  shl.b64 %rd15, %sd4, 2; add.u64 %rd17, %rd1, %rd15;\n"
    "  @!%p4 bra L_SCAL;\n"
    "  or.b64 %rd18, %rd16, %rd17; and.b64 %rd18, %rd18, 15; setp.ne.u64 %p2, %rd18, 0; @%p2 bra L_SCAL;\n"
    "  mov.u64 %rd19, %rd8;\n"
    "L_V4:\n"
    "  setp.ge.u64 %p3, %rd19, %rd12; @%p3 bra L_NEXT;\n"
    "  shl.b64 %rd20, %rd19, 4;\n"
    "  add.u64 %rd21, %rd16, %rd20; ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd21];\n"
    "  add.u64 %rd21, %rd17, %rd20; st.global.v4.f32 [%rd21], {%f0, %f1, %f2, %f3};\n"
    "  add.u64 %rd19, %rd19, 32; bra L_V4;\n"
    "L_SCAL:\n"
    "  mov.u64 %rd19, %rd8;\n"
    "L_S1:\n"
    "  setp.ge.u64 %p3, %rd19, %rd3; @%p3 bra L_NEXT;\n"
    "  shl.b64 %rd20, %rd19, 2;\n"
    "  add.u64 %rd21, %rd16, %rd20; ld.global.f32 %f4, [%rd21];\n"
    "  add.u64 %rd21, %rd17, %rd20; st.global.f32 [%rd21], %f4;\n"
    "  add.u64 %rd19, %rd19, 32; bra L_S1;\n"
    "L_NEXT:\n"
    "  add.u64 %rd9, %rd9, %rd10; bra L_ROW;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_vec_reduce_row_f32(\n"
    "  .param .u64 p_in, .param .u64 p_out,\n"
    "  .param .u64 p_rows, .param .u64 p_cols, .param .s32 p_is_max\n"
    ") {\n"
    "  .shared .align 4 .f32 smem[4];\n"
    "  .reg .pred %p<6>; .reg .u32 %r<8>; .reg .s32 %rs<2>; .reg .u64 %rd<16>; .reg .f32 %f<10>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out];\n"
    "  ld.param.u64 %rd2, [p_rows]; ld.param.u64 %rd3, [p_cols]; ld.param.s32 %rs0, [p_is_max];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %nctaid.x; mov.u32 %r2, %tid.x;\n"
    "  cvt.u64.u32 %rd4, %r0; cvt.u64.u32 %rd5, %r1; cvt.u64.u32 %rd6, %r2;\n"
    "  setp.ne.s32 %p4, %rs0, 0;\n"
    "  and.b64 %rd7, %rd3, 3; setp.eq.u64 %p5, %rd7, 0;\n"
    "  shr.b64 %rd8, %rd3, 2; setp.ge.u64 %p3, %rd8, 128; and.pred %p5, %p5, %p3;\n"
    "L_ROW:\n"
    "  setp.ge.u64 %p0, %rd4, %rd2; @%p0 bra L_END;\n"
    "  mul.lo.u64 %rd9, %rd4, %rd3; shl.b64 %rd9, %rd9, 2; add.u64 %rd10, %rd0, %rd9;\n"
    "  @!%p5 bra L_SCAL_INIT;\n"
    "  and.b64 %rd11, %rd10, 15; setp.ne.u64 %p1, %rd11, 0; @%p1 bra L_SCAL_INIT;\n"
    "  shl.b64 %rd12, %rd6, 4; add.u64 %rd13, %rd10, %rd12;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd13];\n"
    "  @%p4 bra L_V4_MAX0;\n"
    "  add.rn.f32 %f0, %f0, %f1; add.rn.f32 %f2, %f2, %f3; add.rn.f32 %f4, %f0, %f2;\n"
    "  add.u64 %rd14, %rd6, 128;\n"
    "L_V4_SUM:\n"
    "  setp.ge.u64 %p2, %rd14, %rd8; @%p2 bra L_REDUCE;\n"
    "  shl.b64 %rd12, %rd14, 4; add.u64 %rd13, %rd10, %rd12;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd13];\n"
    "  add.rn.f32 %f0, %f0, %f1; add.rn.f32 %f2, %f2, %f3; add.rn.f32 %f0, %f0, %f2;\n"
    "  add.rn.f32 %f4, %f4, %f0; add.u64 %rd14, %rd14, 128; bra L_V4_SUM;\n"
    "L_V4_MAX0:\n"
    "  max.NaN.f32 %f0, %f0, %f1; max.NaN.f32 %f2, %f2, %f3; max.NaN.f32 %f4, %f0, %f2;\n"
    "  add.u64 %rd14, %rd6, 128;\n"
    "L_V4_MAX:\n"
    "  setp.ge.u64 %p2, %rd14, %rd8; @%p2 bra L_REDUCE;\n"
    "  shl.b64 %rd12, %rd14, 4; add.u64 %rd13, %rd10, %rd12;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd13];\n"
    "  max.NaN.f32 %f0, %f0, %f1; max.NaN.f32 %f2, %f2, %f3; max.NaN.f32 %f0, %f0, %f2;\n"
    "  max.NaN.f32 %f4, %f4, %f0; add.u64 %rd14, %rd14, 128; bra L_V4_MAX;\n"
    "L_SCAL_INIT:\n"
    "  shl.b64 %rd12, %rd6, 2; add.u64 %rd13, %rd10, %rd12; ld.global.f32 %f4, [%rd13];\n"
    "  add.u64 %rd14, %rd6, 128; @%p4 bra L_S_MAX;\n"
    "L_S_SUM:\n"
    "  setp.ge.u64 %p2, %rd14, %rd3; @%p2 bra L_REDUCE;\n"
    "  shl.b64 %rd12, %rd14, 2; add.u64 %rd13, %rd10, %rd12;\n"
    "  ld.global.f32 %f0, [%rd13]; add.rn.f32 %f4, %f4, %f0; add.u64 %rd14, %rd14, 128; bra L_S_SUM;\n"
    "L_S_MAX:\n"
    "  setp.ge.u64 %p2, %rd14, %rd3; @%p2 bra L_REDUCE;\n"
    "  shl.b64 %rd12, %rd14, 2; add.u64 %rd13, %rd10, %rd12;\n"
    "  ld.global.f32 %f0, [%rd13]; max.NaN.f32 %f4, %f4, %f0; add.u64 %rd14, %rd14, 128; bra L_S_MAX;\n"
    "L_REDUCE:\n"
    "  shfl.sync.down.b32 %f5, %f4, 16, 31, 0xffffffff;\n"
    "  @!%p4 add.rn.f32 %f4, %f4, %f5; @%p4 max.NaN.f32 %f4, %f4, %f5;\n"
    "  shfl.sync.down.b32 %f5, %f4, 8, 31, 0xffffffff;\n"
    "  @!%p4 add.rn.f32 %f4, %f4, %f5; @%p4 max.NaN.f32 %f4, %f4, %f5;\n"
    "  shfl.sync.down.b32 %f5, %f4, 4, 31, 0xffffffff;\n"
    "  @!%p4 add.rn.f32 %f4, %f4, %f5; @%p4 max.NaN.f32 %f4, %f4, %f5;\n"
    "  shfl.sync.down.b32 %f5, %f4, 2, 31, 0xffffffff;\n"
    "  @!%p4 add.rn.f32 %f4, %f4, %f5; @%p4 max.NaN.f32 %f4, %f4, %f5;\n"
    "  shfl.sync.down.b32 %f5, %f4, 1, 31, 0xffffffff;\n"
    "  @!%p4 add.rn.f32 %f4, %f4, %f5; @%p4 max.NaN.f32 %f4, %f4, %f5;\n"
    "  and.b32 %r3, %r2, 31; setp.eq.u32 %p1, %r3, 0;\n"
    "  shr.b32 %r4, %r2, 5; shl.b32 %r5, %r4, 2;\n"
    "  mov.u64 %rd15, smem; cvt.u64.u32 %rd14, %r5; add.u64 %rd15, %rd15, %rd14;\n"
    "  @%p1 st.shared.f32 [%rd15], %f4;\n"
    "  bar.sync 0;\n"
    "  setp.eq.u32 %p2, %r2, 0; @!%p2 bra L_NEXT_ROW;\n"
    "  ld.shared.f32 %f6, [smem]; ld.shared.f32 %f7, [smem + 4];\n"
    "  ld.shared.f32 %f8, [smem + 8]; ld.shared.f32 %f9, [smem + 12];\n"
    "  @%p4 bra L_FIN_MAX;\n"
    "  add.rn.f32 %f6, %f6, %f7; add.rn.f32 %f8, %f8, %f9; add.rn.f32 %f6, %f6, %f8; bra L_STORE_OUT;\n"
    "L_FIN_MAX:\n"
    "  max.NaN.f32 %f6, %f6, %f7; max.NaN.f32 %f8, %f8, %f9; max.NaN.f32 %f6, %f6, %f8;\n"
    "L_STORE_OUT:\n"
    "  shl.b64 %rd15, %rd4, 2; add.u64 %rd15, %rd1, %rd15; st.global.f32 [%rd15], %f6;\n"
    "L_NEXT_ROW:\n"
    "  bar.sync 0; add.u64 %rd4, %rd4, %rd5; bra L_ROW;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_vec_copy_row_strided_u32_f32(\n"
    "  .param .u64 p_in, .param .u64 p_out,\n"
    "  .param .u32 p_outer_rows, .param .u64 p_inner,\n"
    "  .param .s64 p_in_off, .param .s64 p_out_off, .param .s32 p_rank_out,\n"
    "  .param .align 4 .b8 p_dims[32], .param .align 4 .b8 p_mult[32], .param .align 4 .b8 p_sh2[32],\n"
    "  .param .align 8 .b8 p_ist[64], .param .align 8 .b8 p_ost[64]\n"
    ") {\n"
    "  .reg .pred %p<6>; .reg .u32 %r<16>; .reg .s32 %rs<4>; .reg .s64 %sd<8>; .reg .u64 %rd<22>; .reg .f32 %f<5>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out];\n"
    "  ld.param.u32 %r5, [p_outer_rows]; ld.param.u64 %rd3, [p_inner];\n"
    "  ld.param.s64 %sd0, [p_in_off]; ld.param.s64 %sd1, [p_out_off]; ld.param.s32 %rs0, [p_rank_out];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %ntid.y; mov.u32 %r2, %tid.y; mov.u32 %r3, %nctaid.x; mov.u32 %r4, %tid.x;\n"
    "  mad.lo.u32 %r6, %r0, %r1, %r2; mul.lo.u32 %r7, %r3, %r1; cvt.u64.u32 %rd8, %r4;\n"
    "  and.b64 %rd11, %rd3, 3; setp.eq.u64 %p4, %rd11, 0; setp.ge.u64 %p5, %rd3, 64; and.pred %p4, %p4, %p5;\n"
    "  shr.b64 %rd12, %rd3, 2;\n"
    "L_ROW:\n"
    "  setp.ge.u32 %p0, %r6, %r5; @%p0 bra L_END;\n"
    "  mov.u32 %r8, %r6; mov.s64 %sd3, %sd0; mov.s64 %sd4, %sd1; sub.s32 %rs1, %rs0, 1;\n"
    "L_DEC:\n"
    "  setp.lt.s32 %p1, %rs1, 0; @%p1 bra L_COPY;\n"
    "  cvt.u64.s32 %rd13, %rs1; shl.b64 %rd14, %rd13, 2; shl.b64 %rd15, %rd13, 3;\n"
    "  mov.u64 %rd16, p_dims; add.u64 %rd16, %rd16, %rd14; ld.param.u32 %r9,  [%rd16];\n"
    "  mov.u64 %rd16, p_mult; add.u64 %rd16, %rd16, %rd14; ld.param.u32 %r10, [%rd16];\n"
    "  mov.u64 %rd16, p_sh2;  add.u64 %rd16, %rd16, %rd14; ld.param.u32 %r11, [%rd16];\n"
    "  mov.u64 %rd16, p_ist;  add.u64 %rd16, %rd16, %rd15; ld.param.s64 %sd5, [%rd16];\n"
    "  mov.u64 %rd16, p_ost;  add.u64 %rd16, %rd16, %rd15; ld.param.s64 %sd6, [%rd16];\n"
    "  mul.hi.u32 %r12, %r8, %r10; sub.u32 %r13, %r8, %r12; shr.b32 %r13, %r13, 1;\n"
    "  add.u32 %r13, %r13, %r12; shr.b32 %r14, %r13, %r11;\n"
    "  mul.lo.u32 %r15, %r14, %r9; sub.u32 %r15, %r8, %r15; mov.u32 %r8, %r14;\n"
    "  cvt.s64.u32 %sd7, %r15; mad.lo.s64 %sd3, %sd7, %sd5, %sd3; mad.lo.s64 %sd4, %sd7, %sd6, %sd4;\n"
    "  sub.s32 %rs1, %rs1, 1; bra L_DEC;\n"
    "L_COPY:\n"
    "  shl.b64 %rd15, %sd3, 2; add.u64 %rd16, %rd0, %rd15;\n"
    "  shl.b64 %rd15, %sd4, 2; add.u64 %rd17, %rd1, %rd15;\n"
    "  @!%p4 bra L_SCAL;\n"
    "  or.b64 %rd18, %rd16, %rd17; and.b64 %rd18, %rd18, 15; setp.ne.u64 %p2, %rd18, 0; @%p2 bra L_SCAL;\n"
    "  mov.u64 %rd19, %rd8;\n"
    "L_V4:\n"
    "  setp.ge.u64 %p3, %rd19, %rd12; @%p3 bra L_NEXT;\n"
    "  shl.b64 %rd20, %rd19, 4;\n"
    "  add.u64 %rd21, %rd16, %rd20; ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd21];\n"
    "  add.u64 %rd21, %rd17, %rd20; st.global.v4.f32 [%rd21], {%f0, %f1, %f2, %f3};\n"
    "  add.u64 %rd19, %rd19, 32; bra L_V4;\n"
    "L_SCAL:\n"
    "  mov.u64 %rd19, %rd8;\n"
    "L_S1:\n"
    "  setp.ge.u64 %p3, %rd19, %rd3; @%p3 bra L_NEXT;\n"
    "  shl.b64 %rd20, %rd19, 2;\n"
    "  add.u64 %rd21, %rd16, %rd20; ld.global.f32 %f4, [%rd21];\n"
    "  add.u64 %rd21, %rd17, %rd20; st.global.f32 [%rd21], %f4;\n"
    "  add.u64 %rd19, %rd19, 32; bra L_S1;\n"
    "L_NEXT:\n"
    "  add.u32 %r6, %r6, %r7; setp.lt.u32 %p0, %r6, %r7; @%p0 bra L_END; bra L_ROW;\n"
    "L_END: ret;\n"
    "}\n"
    ".visible .entry alien_vec_softmax_row_f32(\n"
    "  .param .u64 p_in, .param .u64 p_out, .param .u64 p_rows, .param .u64 p_cols\n"
    ") {\n"
    "  .shared .align 4 .f32 smem_m[4]; .shared .align 4 .f32 smem_d[4];\n"
    "  .reg .pred %p<8>; .reg .u32 %r<8>; .reg .u64 %rd<18>; .reg .f32 %f<20>;\n"
    "  ld.param.u64 %rd0, [p_in]; ld.param.u64 %rd1, [p_out];\n"
    "  ld.param.u64 %rd2, [p_rows]; ld.param.u64 %rd3, [p_cols];\n"
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %nctaid.x; mov.u32 %r2, %tid.x;\n"
    "  cvt.u64.u32 %rd4, %r0; cvt.u64.u32 %rd5, %r1; cvt.u64.u32 %rd6, %r2;\n"
    "  mov.f32 %f18, 0f3fb8aa3b; mov.f32 %f19, 0fff800000;\n"
    "  and.b64 %rd7, %rd3, 3; setp.eq.u64 %p5, %rd7, 0; shr.b64 %rd8, %rd3, 2;\n"
    "  setp.eq.u64 %p6, %rd3, 512; setp.ge.u64 %p7, %rd8, 128; and.pred %p5, %p5, %p7;\n"
    "L_ROW:\n"
    "  setp.ge.u64 %p0, %rd4, %rd2; @%p0 bra L_END;\n"
    "  mul.lo.u64 %rd9, %rd4, %rd3; shl.b64 %rd9, %rd9, 2;\n"
    "  add.u64 %rd10, %rd0, %rd9; add.u64 %rd11, %rd1, %rd9;\n"
    "  @!%p6 bra L_CHECK_V4;\n"
    "  or.b64 %rd12, %rd10, %rd11; and.b64 %rd12, %rd12, 15; setp.ne.u64 %p1, %rd12, 0; @%p1 bra L_SCAL;\n"
    "  shl.b64 %rd13, %rd6, 4; add.u64 %rd14, %rd10, %rd13;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd14];\n"
    "  max.NaN.f32 %f4, %f0, %f1; max.NaN.f32 %f5, %f2, %f3; max.NaN.f32 %f6, %f4, %f5;\n"
    "  shfl.sync.down.b32 %f7, %f6, 16, 31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 8,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 4,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 2,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 1,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  and.b32 %r3, %r2, 31; setp.eq.u32 %p1, %r3, 0; shr.b32 %r4, %r2, 5; shl.b32 %r5, %r4, 2;\n"
    "  mov.u64 %rd15, smem_m; cvt.u64.u32 %rd16, %r5; add.u64 %rd15, %rd15, %rd16;\n"
    "  @%p1 st.shared.f32 [%rd15], %f6; bar.sync 0;\n"
    "  ld.shared.f32 %f8, [smem_m]; ld.shared.f32 %f9, [smem_m + 4];\n"
    "  ld.shared.f32 %f10, [smem_m + 8]; ld.shared.f32 %f11, [smem_m + 12];\n"
    "  max.NaN.f32 %f8, %f8, %f9; max.NaN.f32 %f10, %f10, %f11; max.NaN.f32 %f12, %f8, %f10;\n"
    "  sub.rn.f32 %f0, %f0, %f12; mul.rn.f32 %f0, %f0, %f18; ex2.approx.f32 %f0, %f0;\n"
    "  sub.rn.f32 %f1, %f1, %f12; mul.rn.f32 %f1, %f1, %f18; ex2.approx.f32 %f1, %f1;\n"
    "  sub.rn.f32 %f2, %f2, %f12; mul.rn.f32 %f2, %f2, %f18; ex2.approx.f32 %f2, %f2;\n"
    "  sub.rn.f32 %f3, %f3, %f12; mul.rn.f32 %f3, %f3, %f18; ex2.approx.f32 %f3, %f3;\n"
    "  add.rn.f32 %f4, %f0, %f1; add.rn.f32 %f5, %f2, %f3; add.rn.f32 %f6, %f4, %f5;\n"
    "  shfl.sync.down.b32 %f7, %f6, 16, 31, 0xffffffff; add.rn.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 8,  31, 0xffffffff; add.rn.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 4,  31, 0xffffffff; add.rn.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 2,  31, 0xffffffff; add.rn.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 1,  31, 0xffffffff; add.rn.f32 %f6, %f6, %f7;\n"
    "  mov.u64 %rd15, smem_d; add.u64 %rd15, %rd15, %rd16;\n"
    "  @%p1 st.shared.f32 [%rd15], %f6; bar.sync 0;\n"
    "  ld.shared.f32 %f8, [smem_d]; ld.shared.f32 %f9, [smem_d + 4];\n"
    "  ld.shared.f32 %f10, [smem_d + 8]; ld.shared.f32 %f11, [smem_d + 12];\n"
    "  add.rn.f32 %f8, %f8, %f9; add.rn.f32 %f10, %f10, %f11; add.rn.f32 %f13, %f8, %f10;\n"
    "  div.rn.f32 %f0, %f0, %f13; div.rn.f32 %f1, %f1, %f13;\n"
    "  div.rn.f32 %f2, %f2, %f13; div.rn.f32 %f3, %f3, %f13;\n"
    "  add.u64 %rd14, %rd11, %rd13; st.global.v4.f32 [%rd14], {%f0, %f1, %f2, %f3};\n"
    "  bar.sync 0; add.u64 %rd4, %rd4, %rd5; bra L_ROW;\n"
    "L_CHECK_V4:\n"
    "  @!%p5 bra L_SCAL;\n"
    "  or.b64 %rd12, %rd10, %rd11; and.b64 %rd12, %rd12, 15; setp.ne.u64 %p1, %rd12, 0; @%p1 bra L_SCAL;\n"
    "  mov.f32 %f6, %f19; mov.f32 %f14, 0f00000000; mov.u64 %rd13, %rd6;\n"
    "L_V4_P1:\n"
    "  setp.ge.u64 %p2, %rd13, %rd8; @%p2 bra L_V4_REDUCE;\n"
    "  shl.b64 %rd14, %rd13, 4; add.u64 %rd15, %rd10, %rd14;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd15];\n"
    "  max.NaN.f32 %f4, %f0, %f1; max.NaN.f32 %f5, %f2, %f3; max.NaN.f32 %f4, %f4, %f5;\n"
    "  max.NaN.f32 %f5, %f6, %f4;\n"
    "  setp.eq.f32 %p3, %f5, %f19; @%p3 bra L_V4_P1_NEXT;\n"
    "  setp.eq.f32 %p3, %f6, %f5;\n"
    "  sub.rn.f32 %f7, %f6, %f5; mul.rn.f32 %f7, %f7, %f18; ex2.approx.f32 %f7, %f7;\n"
    "  selp.f32 %f7, 0f3f800000, %f7, %p3; mul.rn.f32 %f14, %f14, %f7; mov.f32 %f6, %f5;\n"
    "  sub.rn.f32 %f0, %f0, %f6; mul.rn.f32 %f0, %f0, %f18; ex2.approx.f32 %f0, %f0;\n"
    "  sub.rn.f32 %f1, %f1, %f6; mul.rn.f32 %f1, %f1, %f18; ex2.approx.f32 %f1, %f1;\n"
    "  sub.rn.f32 %f2, %f2, %f6; mul.rn.f32 %f2, %f2, %f18; ex2.approx.f32 %f2, %f2;\n"
    "  sub.rn.f32 %f3, %f3, %f6; mul.rn.f32 %f3, %f3, %f18; ex2.approx.f32 %f3, %f3;\n"
    "  add.rn.f32 %f0, %f0, %f1; add.rn.f32 %f2, %f2, %f3; add.rn.f32 %f0, %f0, %f2;\n"
    "  add.rn.f32 %f14, %f14, %f0;\n"
    "L_V4_P1_NEXT:\n"
    "  add.u64 %rd13, %rd13, 128; bra L_V4_P1;\n"
    "L_V4_REDUCE:\n"
    "  mov.f32 %f15, %f6;\n"
    "  shfl.sync.down.b32 %f7, %f6, 16, 31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 8,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 4,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 2,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 1,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  and.b32 %r3, %r2, 31; setp.eq.u32 %p1, %r3, 0; shr.b32 %r4, %r2, 5; shl.b32 %r5, %r4, 2;\n"
    "  mov.u64 %rd15, smem_m; cvt.u64.u32 %rd16, %r5; add.u64 %rd15, %rd15, %rd16;\n"
    "  @%p1 st.shared.f32 [%rd15], %f6; bar.sync 0;\n"
    "  ld.shared.f32 %f8, [smem_m]; ld.shared.f32 %f9, [smem_m + 4];\n"
    "  ld.shared.f32 %f10, [smem_m + 8]; ld.shared.f32 %f11, [smem_m + 12];\n"
    "  max.NaN.f32 %f8, %f8, %f9; max.NaN.f32 %f10, %f10, %f11; max.NaN.f32 %f12, %f8, %f10;\n"
    "  setp.eq.f32 %p3, %f15, %f12;\n"
    "  sub.rn.f32 %f7, %f15, %f12; mul.rn.f32 %f7, %f7, %f18; ex2.approx.f32 %f7, %f7;\n"
    "  selp.f32 %f7, 0f3f800000, %f7, %p3; mul.rn.f32 %f14, %f14, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f14, 16, 31, 0xffffffff; add.rn.f32 %f14, %f14, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f14, 8,  31, 0xffffffff; add.rn.f32 %f14, %f14, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f14, 4,  31, 0xffffffff; add.rn.f32 %f14, %f14, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f14, 2,  31, 0xffffffff; add.rn.f32 %f14, %f14, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f14, 1,  31, 0xffffffff; add.rn.f32 %f14, %f14, %f7;\n"
    "  mov.u64 %rd15, smem_d; add.u64 %rd15, %rd15, %rd16;\n"
    "  @%p1 st.shared.f32 [%rd15], %f14; bar.sync 0;\n"
    "  ld.shared.f32 %f8, [smem_d]; ld.shared.f32 %f9, [smem_d + 4];\n"
    "  ld.shared.f32 %f10, [smem_d + 8]; ld.shared.f32 %f11, [smem_d + 12];\n"
    "  add.rn.f32 %f8, %f8, %f9; add.rn.f32 %f10, %f10, %f11; add.rn.f32 %f13, %f8, %f10;\n"
    "  div.rn.f32 %f16, 0f3f800000, %f13; mov.u64 %rd13, %rd6;\n"
    "L_V4_P2:\n"
    "  setp.ge.u64 %p2, %rd13, %rd8; @%p2 bra L_V4_DONE;\n"
    "  shl.b64 %rd14, %rd13, 4; add.u64 %rd15, %rd10, %rd14;\n"
    "  ld.global.v4.f32 {%f0, %f1, %f2, %f3}, [%rd15];\n"
    "  sub.rn.f32 %f0, %f0, %f12; mul.rn.f32 %f0, %f0, %f18; ex2.approx.f32 %f0, %f0; mul.rn.f32 %f0, %f0, %f16;\n"
    "  sub.rn.f32 %f1, %f1, %f12; mul.rn.f32 %f1, %f1, %f18; ex2.approx.f32 %f1, %f1; mul.rn.f32 %f1, %f1, %f16;\n"
    "  sub.rn.f32 %f2, %f2, %f12; mul.rn.f32 %f2, %f2, %f18; ex2.approx.f32 %f2, %f2; mul.rn.f32 %f2, %f2, %f16;\n"
    "  sub.rn.f32 %f3, %f3, %f12; mul.rn.f32 %f3, %f3, %f18; ex2.approx.f32 %f3, %f3; mul.rn.f32 %f3, %f3, %f16;\n"
    "  add.u64 %rd17, %rd11, %rd14; st.global.v4.f32 [%rd17], {%f0, %f1, %f2, %f3};\n"
    "  add.u64 %rd13, %rd13, 128; bra L_V4_P2;\n"
    "L_V4_DONE:\n"
    "  bar.sync 0; add.u64 %rd4, %rd4, %rd5; bra L_ROW;\n"
    "L_SCAL:\n"
    "  mov.f32 %f6, %f19; mov.f32 %f14, 0f00000000; mov.u64 %rd13, %rd6;\n"
    "L_S_P1:\n"
    "  setp.ge.u64 %p2, %rd13, %rd3; @%p2 bra L_S_REDUCE;\n"
    "  shl.b64 %rd14, %rd13, 2; add.u64 %rd15, %rd10, %rd14; ld.global.f32 %f0, [%rd15];\n"
    "  max.NaN.f32 %f5, %f6, %f0;\n"
    "  setp.eq.f32 %p3, %f5, %f19; @%p3 bra L_S_P1_NEXT;\n"
    "  setp.eq.f32 %p3, %f6, %f5;\n"
    "  sub.rn.f32 %f7, %f6, %f5; mul.rn.f32 %f7, %f7, %f18; ex2.approx.f32 %f7, %f7;\n"
    "  selp.f32 %f7, 0f3f800000, %f7, %p3; mul.rn.f32 %f14, %f14, %f7; mov.f32 %f6, %f5;\n"
    "  sub.rn.f32 %f0, %f0, %f6; mul.rn.f32 %f0, %f0, %f18; ex2.approx.f32 %f0, %f0;\n"
    "  add.rn.f32 %f14, %f14, %f0;\n"
    "L_S_P1_NEXT:\n"
    "  add.u64 %rd13, %rd13, 128; bra L_S_P1;\n"
    "L_S_REDUCE:\n"
    "  mov.f32 %f15, %f6;\n"
    "  shfl.sync.down.b32 %f7, %f6, 16, 31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 8,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 4,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 2,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f6, 1,  31, 0xffffffff; max.NaN.f32 %f6, %f6, %f7;\n"
    "  and.b32 %r3, %r2, 31; setp.eq.u32 %p1, %r3, 0; shr.b32 %r4, %r2, 5; shl.b32 %r5, %r4, 2;\n"
    "  mov.u64 %rd15, smem_m; cvt.u64.u32 %rd16, %r5; add.u64 %rd15, %rd15, %rd16;\n"
    "  @%p1 st.shared.f32 [%rd15], %f6; bar.sync 0;\n"
    "  ld.shared.f32 %f8, [smem_m]; ld.shared.f32 %f9, [smem_m + 4];\n"
    "  ld.shared.f32 %f10, [smem_m + 8]; ld.shared.f32 %f11, [smem_m + 12];\n"
    "  max.NaN.f32 %f8, %f8, %f9; max.NaN.f32 %f10, %f10, %f11; max.NaN.f32 %f12, %f8, %f10;\n"
    "  setp.eq.f32 %p3, %f15, %f12;\n"
    "  sub.rn.f32 %f7, %f15, %f12; mul.rn.f32 %f7, %f7, %f18; ex2.approx.f32 %f7, %f7;\n"
    "  selp.f32 %f7, 0f3f800000, %f7, %p3; mul.rn.f32 %f14, %f14, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f14, 16, 31, 0xffffffff; add.rn.f32 %f14, %f14, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f14, 8,  31, 0xffffffff; add.rn.f32 %f14, %f14, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f14, 4,  31, 0xffffffff; add.rn.f32 %f14, %f14, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f14, 2,  31, 0xffffffff; add.rn.f32 %f14, %f14, %f7;\n"
    "  shfl.sync.down.b32 %f7, %f14, 1,  31, 0xffffffff; add.rn.f32 %f14, %f14, %f7;\n"
    "  mov.u64 %rd15, smem_d; add.u64 %rd15, %rd15, %rd16;\n"
    "  @%p1 st.shared.f32 [%rd15], %f14; bar.sync 0;\n"
    "  ld.shared.f32 %f8, [smem_d]; ld.shared.f32 %f9, [smem_d + 4];\n"
    "  ld.shared.f32 %f10, [smem_d + 8]; ld.shared.f32 %f11, [smem_d + 12];\n"
    "  add.rn.f32 %f8, %f8, %f9; add.rn.f32 %f10, %f10, %f11; add.rn.f32 %f13, %f8, %f10;\n"
    "  mov.u64 %rd13, %rd6;\n"
    "L_S_P2:\n"
    "  setp.ge.u64 %p2, %rd13, %rd3; @%p2 bra L_S_DONE;\n"
    "  shl.b64 %rd14, %rd13, 2; add.u64 %rd15, %rd10, %rd14; ld.global.f32 %f0, [%rd15];\n"
    "  sub.rn.f32 %f0, %f0, %f12; mul.rn.f32 %f0, %f0, %f18; ex2.approx.f32 %f0, %f0;\n"
    "  div.rn.f32 %f0, %f0, %f13;\n"
    "  add.u64 %rd17, %rd11, %rd14; st.global.f32 [%rd17], %f0;\n"
    "  add.u64 %rd13, %rd13, 128; bra L_S_P2;\n"
    "L_S_DONE:\n"
    "  bar.sync 0; add.u64 %rd4, %rd4, %rd5; bra L_ROW;\n"
    "L_END: ret;\n"
    "}\n";

static bool rt_cuda_ensure_vec_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.vec_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return false;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_VEC_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(vec_ops) failed: %d", r);
        return false;
    }
    bool ok = true;
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_add_f32,       mod, "alien_vec_add_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_sub_f32,       mod, "alien_vec_sub_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_mul_f32,       mod, "alien_vec_mul_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_div_f32,       mod, "alien_vec_div_f32") == CUDA_SUCCESS);
    /* CR3-W2 begin: exact NaN-propagating f32 max (row-max tournaments of legalized serving plans). */
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_max_f32,       mod, "alien_vec_max_f32") == CUDA_SUCCESS);
    /* CR3-W2 end */
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_bcast_f32,     mod, "alien_vec_bcast_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_exp_f32,       mod, "alien_vec_exp_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_silu_f32,      mod, "alien_vec_silu_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_rsqrt_f32,     mod, "alien_vec_rsqrt_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_tril_mask_f32, mod, "alien_vec_tril_mask_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_copy_row_strided_f32, mod, "alien_vec_copy_row_strided_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_copy_row_strided_u32_f32, mod, "alien_vec_copy_row_strided_u32_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_reduce_row_f32, mod, "alien_vec_reduce_row_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_vec_softmax_row_f32, mod, "alien_vec_softmax_row_f32") == CUDA_SUCCESS);
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(vec_ops) failed");
        return false;
    }
    st->cu.vec_mod = mod;
    return true;
}

static bool rt_cuda_vec_bin(RtState *st, const char *op, RtSlot *a, RtSlot *b,
                            uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !a || !b || !a->is_cuda || !b->is_cuda ||
        a->dtype != DT_F32 || b->dtype != DT_F32 || a->numel != b->numel) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_VEC_BIN requires matching f32 CUDA slots");
        return false;
    }
    if (!rt_cuda_ensure_vec_mod(st, errcode, errbuf, errsz)) return false;
    CUfunction fn = NULL;
    if (strcmp(op, "add") == 0) fn = st->cu.fn_vec_add_f32;
    else if (strcmp(op, "sub") == 0) fn = st->cu.fn_vec_sub_f32;
    else if (strcmp(op, "mul") == 0) fn = st->cu.fn_vec_mul_f32;
    else if (strcmp(op, "div") == 0) fn = st->cu.fn_vec_div_f32;
    /* CR3-W2 begin */
    else if (strcmp(op, "max") == 0) fn = st->cu.fn_vec_max_f32;
    /* CR3-W2 end */
    else {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "unsupported CUDA_VEC_BIN op");
        return false;
    }
    int out_slot = rt_alloc_slot_ex(st, DT_F32, a->numel, false, out_h, errbuf, errsz);
    if (out_slot < 0) {
        if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    if (a->numel == 0) return true;
    uint64_t n = (uint64_t)a->numel;
    CUdeviceptr pa = a->dev_ptr, pb = b->dev_ptr, po = st->slots[out_slot].dev_ptr;
    void *params[4] = { &pa, &pb, &po, &n };
    unsigned int bx = 256u;
    bool aligned16 = ((pa | pb | po) & (CUdeviceptr)15) == 0;
    uint64_t work = aligned16 ? ((n >> 2) > 0 ? (n >> 2) : 1ULL) : n;
    unsigned int gx = rt_cuda_grid_1d_capped(work, bx);
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_VEC_BIN launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_cuda_vec_bcast(RtState *st, const char *op, int32_t mode, int32_t swap,
                              int64_t rows, int64_t cols, RtSlot *a, RtSlot *b,
                              uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !a || !b || !a->is_cuda || !b->is_cuda ||
        a->dtype != DT_F32 || b->dtype != DT_F32 ||
        mode < 0 || mode > 2 || (swap != 0 && swap != 1) || rows < 0 || cols < 0) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "bad CUDA_VEC_BCAST args");
        return false;
    }
    int32_t op_code = -1;
    if (strcmp(op, "add") == 0) op_code = 0;
    else if (strcmp(op, "sub") == 0) op_code = 1;
    else if (strcmp(op, "mul") == 0) op_code = 2;
    else if (strcmp(op, "div") == 0) op_code = 3;
    else {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "unsupported CUDA_VEC_BCAST op");
        return false;
    }
    int64_t total = 0;
    if (__builtin_mul_overflow(rows, cols, &total) || a->numel != total ||
        (mode == 0 && b->numel != 1) ||
        (mode == 1 && b->numel != rows) ||
        (mode == 2 && b->numel != cols)) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_VEC_BCAST shape mismatch");
        return false;
    }
    if (!rt_cuda_ensure_vec_mod(st, errcode, errbuf, errsz)) return false;
    int out_slot = rt_alloc_slot_ex(st, DT_F32, total, false, out_h, errbuf, errsz);
    if (out_slot < 0) {
        if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    if (total == 0) return true;
    uint64_t ur = (uint64_t)rows, uc = (uint64_t)cols;
    CUdeviceptr pa = a->dev_ptr, pb = b->dev_ptr, po = st->slots[out_slot].dev_ptr;
    void *params[8] = { &pa, &pb, &po, &ur, &uc, &mode, &op_code, &swap };
    unsigned int bx = 256u;
    bool aligned16 = ((pa | po | (mode == 2 ? pb : (CUdeviceptr)0)) & (CUdeviceptr)15) == 0;
    uint64_t col_work = (aligned16 && (uc & 3ULL) == 0) ? (uc >> 2) : uc;
    unsigned int gx = rt_cuda_grid_1d_capped(col_work, bx);
    if (gx > 4096u) gx = 4096u;
    unsigned int gy = (ur > 65535ULL) ? 65535u : (unsigned int)ur;
    if (gy == 0u) gy = 1u;
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_vec_bcast_f32, gx, gy, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_VEC_BCAST launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_cuda_vec_unary(RtState *st, const char *op, RtSlot *in,
                              uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !in || !in->is_cuda || in->dtype != DT_F32) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_VEC_UNARY requires f32 CUDA slot");
        return false;
    }
    if (!rt_cuda_ensure_vec_mod(st, errcode, errbuf, errsz)) return false;
    CUfunction fn = NULL;
    if (strcmp(op, "exp") == 0) fn = st->cu.fn_vec_exp_f32;
    else if (strcmp(op, "silu") == 0) fn = st->cu.fn_vec_silu_f32;
    else if (strcmp(op, "rsqrt") == 0) fn = st->cu.fn_vec_rsqrt_f32;
    else {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "unsupported CUDA_VEC_UNARY op");
        return false;
    }
    int out_slot = rt_alloc_slot_ex(st, DT_F32, in->numel, false, out_h, errbuf, errsz);
    if (out_slot < 0) {
        if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    if (in->numel == 0) return true;
    uint64_t n = (uint64_t)in->numel;
    CUdeviceptr pi = in->dev_ptr, po = st->slots[out_slot].dev_ptr;
    void *params[3] = { &pi, &po, &n };
    unsigned int bx = 256u;
    bool aligned16 = ((pi | po) & (CUdeviceptr)15) == 0;
    uint64_t work = aligned16 ? ((n >> 2) > 0 ? (n >> 2) : 1ULL) : n;
    unsigned int gx = rt_cuda_grid_1d_capped(work, bx);
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_VEC_UNARY launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_cuda_vec_tril_mask(RtState *st, int64_t s,
                                  uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || s < 0) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "bad CUDA_TRIL_MASK args");
        return false;
    }
    int64_t n2 = 0;
    if (__builtin_mul_overflow(s, s, &n2)) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_TRIL_MASK overflow");
        return false;
    }
    if (!rt_cuda_ensure_vec_mod(st, errcode, errbuf, errsz)) return false;
    int out_slot = rt_alloc_slot_ex(st, DT_F32, n2, false, out_h, errbuf, errsz);
    if (out_slot < 0) {
        if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    if (n2 == 0) return true;
    uint64_t us = (uint64_t)s;
    CUdeviceptr po = st->slots[out_slot].dev_ptr;
    void *params[2] = { &po, &us };
    unsigned int bx = 256u;
    unsigned int gx = rt_cuda_grid_1d_capped(us, bx);
    if (gx > 1024u) gx = 1024u;
    unsigned int gy = (us > 65535ULL) ? 65535u : (unsigned int)us;
    if (gy == 0u) gy = 1u;
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_vec_tril_mask_f32, gx, gy, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_TRIL_MASK launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_cuda_vec_copy_row_strided_into(RtState *st, RtSlot *src, RtSlot *dst,
                                              int rank, int64_t in_off,
                                              const int64_t *shape, const int64_t *in_st,
                                              int64_t out_off, const int64_t *out_st,
                                              char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !src || !dst || !src->is_cuda || !dst->is_cuda ||
        dst->is_mmap || rt_slot_is_readonly(dst) ||
        src->dtype != DT_F32 || dst->dtype != DT_F32 ||
        rank < 1 || rank > 8 || in_st[rank - 1] != 1 || out_st[rank - 1] != 1) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "bad CUDA_COPY_STRIDED_F32 args");
        return false;
    }
    int64_t iter_n = 1;
    int64_t dims[8] = {0}, ist[8] = {0}, ost[8] = {0};
    for (int d = 0; d < rank; ++d) {
        if (shape[d] < 0) {
            if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "negative dim in CUDA_COPY_STRIDED_F32");
            return false;
        }
        dims[d] = shape[d];
        ist[d] = in_st[d];
        ost[d] = out_st[d];
        if (__builtin_mul_overflow(iter_n, shape[d], &iter_n)) {
            if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_COPY_STRIDED_F32 overflow");
            return false;
        }
    }
    if (iter_n == 0) return true;
    int64_t in_min = in_off, in_max = in_off, out_min = out_off, out_max = out_off;
    for (int d = 0; d < rank; ++d) {
        int64_t span = dims[d] - 1;
        if (span > 0) {
            int64_t di = 0, do_ = 0;
            /* The extent sums must be overflow-checked too: a wrapped in_max/out_max would
             * pass the bounds test below and launch the copy with wild device offsets. */
            if (__builtin_mul_overflow(span, ist[d], &di) ||
                __builtin_mul_overflow(span, ost[d], &do_) ||
                (di < 0 ? __builtin_add_overflow(in_min, di, &in_min) : __builtin_add_overflow(in_max, di, &in_max)) ||
                (do_ < 0 ? __builtin_add_overflow(out_min, do_, &out_min) : __builtin_add_overflow(out_max, do_, &out_max))) {
                if (errcode) strcpy(errcode, "ERR_BOUNDS");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_COPY_STRIDED_F32 stride overflow");
                return false;
            }
        }
    }
    if (in_min < 0 || in_max >= src->numel || out_min < 0 || out_max >= dst->numel) {
        if (errcode) strcpy(errcode, "ERR_BOUNDS");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_COPY_STRIDED_F32 index out of bounds");
        return false;
    }

    int64_t inner = dims[rank - 1];
    int64_t outer_rows = iter_n / inner;
    int r_out = rank - 1;
    while (r_out > 0 && ist[r_out - 1] == inner && ost[r_out - 1] == inner) {
        int64_t next_outer = outer_rows / dims[r_out - 1];
        if (next_outer == 1 && r_out == 1) {
            /* Fully contiguous D2D copy! */
            inner *= dims[0];
            outer_rows = 1;
            r_out = 0;
            break;
        }
        if (next_outer < 512) break;
        inner *= dims[r_out - 1];
        outer_rows = next_outer;
        r_out--;
    }

    if (r_out == 0 && st->cu.cuMemcpyDtoDAsync_v2) {
        CUresult cr = st->cu.cuMemcpyDtoDAsync_v2(
            dst->dev_ptr + (CUdeviceptr)((size_t)out_off * 4u),
            src->dev_ptr + (CUdeviceptr)((size_t)in_off * 4u),
            (size_t)inner * 4u, st->cu.stream);
        if (cr != CUDA_SUCCESS) {
            if (errcode) strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_COPY_STRIDED_F32 D2D failed: %d", cr);
            return false;
        }
        return true;
    }

    if (!rt_cuda_ensure_vec_mod(st, errcode, errbuf, errsz)) return false;
    /* Strip unit outer dims (dim == 1 contributes 0 * stride) and check u32 magic-div eligibility */
    int r_clean = 0;
    int64_t c_dims[8] = {0}, c_ist[8] = {0}, c_ost[8] = {0};
    bool can_u32 = (outer_rows <= (int64_t)UINT32_MAX);
    for (int d = 0; d < r_out; ++d) {
        if (dims[d] == 1) continue;
        c_dims[r_clean] = dims[d];
        c_ist[r_clean] = ist[d];
        c_ost[r_clean] = ost[d];
        if (dims[d] < 2 || dims[d] > (int64_t)(1ULL << 31)) can_u32 = false;
        r_clean++;
    }
    uint64_t u_outer = (uint64_t)outer_rows;
    uint64_t u_inner = (uint64_t)inner;
    int32_t rk32 = (int32_t)r_clean;
    CUdeviceptr in_p = src->dev_ptr;
    CUdeviceptr out_p = dst->dev_ptr;
    unsigned int gx = rt_cuda_grid_1d_capped(u_outer, 8u);
    CUresult r;
    if (can_u32) {
        uint32_t u_outer32 = (uint32_t)outer_rows;
        uint32_t d32[8] = {0}, mult32[8] = {0}, sh2_32[8] = {0};
        for (int d = 0; d < r_clean; ++d) {
            uint32_t dv = (uint32_t)c_dims[d];
            unsigned int l = 32u - (unsigned int)__builtin_clz(dv - 1u);
            uint64_t num = ((UINT64_C(1) << l) - (uint64_t)dv) << 32;
            d32[d] = dv;
            mult32[d] = (uint32_t)(num / (uint64_t)dv + 1ULL);
            sh2_32[d] = l - 1u;
        }
        void *params[12] = { &in_p, &out_p, &u_outer32, &u_inner, &in_off, &out_off, &rk32,
                             d32, mult32, sh2_32, c_ist, c_ost };
        r = st->cu.cuLaunchKernel(st->cu.fn_vec_copy_row_strided_u32_f32, gx, 1u, 1u,
                                  32u, 8u, 1u, 0, st->cu.stream, params, NULL);
    } else {
        void *params[10] = { &in_p, &out_p, &u_outer, &u_inner, &in_off, &out_off, &rk32,
                             c_dims, c_ist, c_ost };
        r = st->cu.cuLaunchKernel(st->cu.fn_vec_copy_row_strided_f32, gx, 1u, 1u,
                                  32u, 8u, 1u, 0, st->cu.stream, params, NULL);
    }
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_COPY_STRIDED_F32 launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_cuda_vec_softmax_row(RtState *st, RtSlot *in, int64_t rows, int64_t cols,
                                    uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !in || !in->is_cuda || in->dtype != DT_F32 || rows < 0 || cols <= 0) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "bad CUDA_SOFTMAX_ROW_F32 args");
        return false;
    }
    int64_t total = 0;
    if (__builtin_mul_overflow(rows, cols, &total) || in->numel != total) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_SOFTMAX_ROW_F32 shape mismatch");
        return false;
    }
    if (!rt_cuda_ensure_vec_mod(st, errcode, errbuf, errsz)) return false;
    int out_slot = rt_alloc_slot_ex(st, DT_F32, total, false, out_h, errbuf, errsz);
    if (out_slot < 0) {
        if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    if (total == 0) return true;
    uint64_t ur = (uint64_t)rows, uc = (uint64_t)cols;
    CUdeviceptr pi = in->dev_ptr, po = st->slots[out_slot].dev_ptr;
    void *params[4] = { &pi, &po, &ur, &uc };
    unsigned int gx = (ur > 131072ULL) ? 131072u : (unsigned int)ur;
    if (gx == 0u) gx = 1u;
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_vec_softmax_row_f32, gx, 1u, 1u,
                                       128u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_SOFTMAX_ROW_F32 launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_cuda_vec_reduce_row(RtState *st, const char *op, RtSlot *in,
                                   int64_t rows, int64_t cols,
                                   uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !in || !in->is_cuda || in->dtype != DT_F32 || rows < 0 || cols < 128) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "bad CUDA_REDUCE_ROW_F32 args");
        return false;
    }
    int32_t is_max = -1;
    if (strcmp(op, "sum") == 0) is_max = 0;
    else if (strcmp(op, "max") == 0) is_max = 1;
    else {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_REDUCE_ROW_F32 expects sum or max");
        return false;
    }
    int64_t total = 0;
    if (__builtin_mul_overflow(rows, cols, &total) || in->numel < total) {
        if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_REDUCE_ROW_F32 shape mismatch");
        return false;
    }
    if (!rt_cuda_ensure_vec_mod(st, errcode, errbuf, errsz)) return false;
    int out_slot = rt_alloc_slot_ex(st, DT_F32, rows, false, out_h, errbuf, errsz);
    if (out_slot < 0) {
        if (errcode) strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    if (rows == 0) return true;
    uint64_t ur = (uint64_t)rows, uc = (uint64_t)cols;
    CUdeviceptr pi = in->dev_ptr, po = st->slots[out_slot].dev_ptr;
    void *params[5] = { &pi, &po, &ur, &uc, &is_max };
    unsigned int gx = (ur > 131072ULL) ? 131072u : (unsigned int)ur;
    if (gx == 0u) gx = 1u;
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_vec_reduce_row_f32, gx, 1u, 1u,
                                       128u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_free_slot_idx(st, out_slot);
        *out_h = 0;
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA_REDUCE_ROW_F32 launch failed: %d", r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

#endif /* ALIEN_ML_RT_CUDA_KERNELS_H */
