#ifndef ALIEN_ML_RT_CUDA_KERNELS_H
#define ALIEN_ML_RT_CUDA_KERNELS_H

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

static bool rt_cuda_init(RtState *st, bool require_cuda, int device_id,
                         char *errbuf, size_t errsz) {
    if (device_id < 0) {
        st->is_cuda = false;
        if (errbuf && errsz > 0) {
            snprintf(errbuf, errsz, "invalid CUDA device_id: %d", device_id);
        }
        return !require_cuda;
    }

    const char *allow_mock = getenv("ALIEN_ML_ALLOW_MOCK");
    const char *mock_lib = getenv("ALIEN_ML_CUDA_LIB");
    const char *lib_path = "libcuda.so.1";

    if (allow_mock && strcmp(allow_mock, "1") == 0 && mock_lib && mock_lib[0] != '\0') {
        fprintf(stderr, "[alien-ml-rt] WARNING: loading test mock CUDA lib: %s\n", mock_lib);
        lib_path = mock_lib;
    }

    void *h = dlopen(lib_path, RTLD_NOW);
    if (!h) {
        st->is_cuda = false;
        if (!require_cuda) return true;
        if (errbuf && errsz > 0) {
            const char *detail = dlerror();
            snprintf(errbuf, errsz, "dlopen(%s) failed: %s", lib_path, detail ? detail : "unknown");
        }
        return false;
    }

    CudaApi cu;
    memset(&cu, 0, sizeof(cu));
    cu.dl_handle = h;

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
    rt_cuda_load_opt_sym(h, "cuEventElapsedTime", &cu.cuEventElapsedTime);
    rt_cuda_load_opt_sym(h, "cuMemsetD16Async", &cu.cuMemsetD16Async);
    rt_cuda_load_opt_sym(h, "cuMemsetD16_v2", &cu.cuMemsetD16_v2);
    rt_cuda_load_opt_sym(h, "cuMemcpyDtoD_v2", &cu.cuMemcpyDtoD_v2);
    rt_cuda_load_opt_sym(h, "cuMemcpyHtoDAsync_v2", &cu.cuMemcpyHtoDAsync_v2);
    rt_cuda_load_opt_sym(h, "cuMemcpyDtoHAsync_v2", &cu.cuMemcpyDtoHAsync_v2);

    if (!ok) {
        dlclose(h);
        st->is_cuda = false;
        return !require_cuda;
    }

    CUresult r = cu.cuInit(0);
    if (r != CUDA_SUCCESS) {
        dlclose(h);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuInit failed: %d", r);
        st->is_cuda = false;
        return !require_cuda;
    }

    int dev_count = 1;
    if (cu.cuDeviceGetCount) {
        r = cu.cuDeviceGetCount(&dev_count);
        if (r != CUDA_SUCCESS || dev_count <= 0) {
            dlclose(h);
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuDeviceGetCount failed: r=%d count=%d", r, dev_count);
            st->is_cuda = false;
            return !require_cuda;
        }
        if (device_id >= dev_count) {
            dlclose(h);
            if (errbuf && errsz > 0) {
                snprintf(errbuf, errsz, "CUDA device_id %d out of range (device_count=%d)",
                         device_id, dev_count);
            }
            st->is_cuda = false;
            return !require_cuda;
        }
    }

    r = cu.cuDeviceGet(&cu.dev, device_id);
    if (r != CUDA_SUCCESS) {
        dlclose(h);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuDeviceGet(%d) failed: %d", device_id, r);
        st->is_cuda = false;
        return !require_cuda;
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
    if (cu.cuDeviceGetAttribute) {
        int cc_major = 0, cc_minor = 0;
        if (cu.cuDeviceGetAttribute(&cc_major, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR, cu.dev) == CUDA_SUCCESS &&
            cu.cuDeviceGetAttribute(&cc_minor, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MINOR, cu.dev) == CUDA_SUCCESS &&
            cc_major > 0 && cc_major < 100 && cc_minor >= 0 && cc_minor < 10) {
            snprintf(sm_arch, sizeof(sm_arch), "sm_%d%d", cc_major, cc_minor);
        }
    }

    r = cu.cuDevicePrimaryCtxRetain(&cu.ctx, cu.dev);
    if (r != CUDA_SUCCESS) {
        dlclose(h);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuDevicePrimaryCtxRetain failed: %d", r);
        st->is_cuda = false;
        return !require_cuda;
    }

    r = cu.cuCtxSetCurrent(cu.ctx);
    if (r != CUDA_SUCCESS) {
        cu.cuDevicePrimaryCtxRelease(cu.dev);
        dlclose(h);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuCtxSetCurrent failed: %d", r);
        st->is_cuda = false;
        return !require_cuda;
    }

    /* Keep this a blocking stream: pageable HtoD uploads/fallback fills use
     * the legacy default stream, which orders with this stream in both directions. */
    r = cu.cuStreamCreate(&cu.stream, 0);
    if (r != CUDA_SUCCESS) {
        (void)cu.cuCtxSetCurrent(NULL);
        cu.cuDevicePrimaryCtxRelease(cu.dev);
        dlclose(h);
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuStreamCreate failed: %d", r);
        st->is_cuda = false;
        return !require_cuda;
    }

    cu.loaded = true;
    st->cu = cu;
    st->is_cuda = true;
    st->device_id = device_id;
    st->device_count = dev_count;
    rt_cuda_sanitize_name(st->device_name, sizeof(st->device_name), raw_name);
    snprintf(st->sm_arch, sizeof(st->sm_arch), "%s", sm_arch);

    /* Non-fatal: cuBLAS fast path is optional */
    (void)rt_cublas_init(st);
    return true;
}

static void rt_cuda_shutdown(RtState *st) {
    if (!st->cu.loaded && !st->cu.dl_handle) return;

    if (st->cu.loaded) {
        if (st->cu.stream) (void)rt_cuda_sync(st);
        rt_cublas_shutdown(st);

        for (int i = 1; i < RT_MAX_KERNELS; ++i) {
            if (st->kernels[i].in_use && st->kernels[i].is_ptx && st->kernels[i].cu_mod) {
                st->cu.cuModuleUnload(st->kernels[i].cu_mod);
                st->kernels[i].cu_mod = NULL;
                st->kernels[i].cu_fn = NULL;
                st->kernels[i].in_use = false;
            }
        }
        for (int i = 0; i < st->cu_pool_len; ++i) {
            if (st->cu_pool[i].dev_ptr) {
                st->cu.cuMemFree_v2(st->cu_pool[i].dev_ptr);
            }
        }
        st->cu_pool_len = 0;
        st->cu_pool_bytes = 0;

        if (st->cu.stream) {
            st->cu.cuStreamDestroy_v2(st->cu.stream);
            st->cu.stream = NULL;
        }
        if (st->cu.ctx) {
            (void)st->cu.cuCtxSetCurrent(NULL);
            st->cu.cuDevicePrimaryCtxRelease(st->cu.dev);
            st->cu.ctx = NULL;
        }
    } else {
        rt_cublas_shutdown(st);
    }

    if (st->cu.dl_handle) {
        dlclose(st->cu.dl_handle);
        st->cu.dl_handle = NULL;
    }
    st->cu.loaded = false;
    st->is_cuda = false;
}

static bool rt_cuda_alloc_dev(RtState *st, size_t nbytes, CUdeviceptr *out_ptr, size_t *out_alloc) {
    size_t alloc = rt_cuda_align_alloc(nbytes);
    for (int i = 0; i < st->cu_pool_len; ++i) {
        if (st->cu_pool[i].alloc_bytes == alloc) {
            CUdeviceptr p = st->cu_pool[i].dev_ptr;
            st->cu_pool[i] = st->cu_pool[st->cu_pool_len - 1];
            st->cu_pool_len--;
            st->cu_pool_bytes -= alloc;
            st->cuda_reuses++;
            *out_ptr = p;
            *out_alloc = alloc;
            return true;
        }
    }
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS) {
        if (st->cu_pool_len > 0) {
            if (rt_cuda_sync(st) != CUDA_SUCCESS) return false;
            for (int i = 0; i < st->cu_pool_len; ++i) {
                if (st->cu_pool[i].dev_ptr) {
                    st->cu.cuMemFree_v2(st->cu_pool[i].dev_ptr);
                }
            }
            st->cu_pool_len = 0;
            st->cu_pool_bytes = 0;
            if (st->cu.cuMemAlloc_v2(&p, alloc) != CUDA_SUCCESS) return false;
        } else {
            return false;
        }
    }
    st->cuda_allocs++;
    *out_ptr = p;
    *out_alloc = alloc;
    return true;
}

static void rt_cuda_free_dev(RtState *st, CUdeviceptr ptr, size_t alloc_bytes) {
    if (ptr == 0) return;
    if (st->cu_pool_len < RT_MAX_POOL) {
        st->cu_pool[st->cu_pool_len].alloc_bytes = alloc_bytes;
        st->cu_pool[st->cu_pool_len].dev_ptr = ptr;
        st->cu_pool_len++;
        st->cu_pool_bytes += alloc_bytes;
    } else {
        /* A poisoned session already failed its sync; retrying cannot help. */
        if (st->cu.stream && !st->poisoned) (void)rt_cuda_sync(st);
        st->cu.cuMemFree_v2(ptr);
    }
}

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
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return false;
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
    int fd = open(sha_path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return false;
    char expected[66];
    ssize_t r = read(fd, expected, 65);
    close(fd);
    if (r < 64) return false;
    expected[64] = '\0';

    char actual[65];
    if (!rt_sha256_file(so_path, actual)) return false;
    return memcmp(expected, actual, 64) == 0;
}

/* Returns true when c may continue a PTX identifier. */
static bool rt_ptx_ident_char(char c) {
    return isalnum((unsigned char)c) || c == '_' || c == '$';
}

/* Returns the first byte after the PTX comment starting at p, p itself when no
 * comment starts there, or NULL for an unterminated block comment. */
static const char *rt_ptx_skip_comment(const char *p) {
    if (p[0] == '/' && p[1] == '/') {
        while (*p && *p != '\n') p++;
        return p;
    }
    if (p[0] == '/' && p[1] == '*') {
        const char *end = strstr(p + 2, "*/");
        return end ? end + 2 : NULL;
    }
    return p;
}

/* Skips whitespace and comments; NULL on an unterminated block comment. */
static const char *rt_ptx_skip_ws(const char *p) {
    for (;;) {
        while (isspace((unsigned char)*p)) p++;
        const char *q = rt_ptx_skip_comment(p);
        if (!q || q == p) return q;
        p = q;
    }
}

/* Counts the .param declarations of `.entry <name>` in a PTX module so a launch
 * can be checked against the kernel's parameter list before cuLaunchKernel
 * reads it. Comments and quoted strings are skipped; returns -1 when the entry
 * cannot be found. */
static int rt_ptx_entry_param_count(const char *ptx, const char *name) {
    size_t nlen = strlen(name);
    const char *p = ptx;
    while (*p) {
        const char *q = rt_ptx_skip_comment(p);
        if (!q) return -1;
        if (q != p) {
            p = q;
            continue;
        }
        if (*p == '"') {
            for (p++; *p && *p != '"' && *p != '\n'; p++) {}
            if (*p == '"') p++;
            continue;
        }
        if (strncmp(p, ".entry", 6) != 0 || (p > ptx && rt_ptx_ident_char(p[-1])) ||
            !isspace((unsigned char)p[6])) {
            p++;
            continue;
        }
        const char *n = rt_ptx_skip_ws(p + 6);
        if (!n) return -1;
        if (strncmp(n, name, nlen) != 0 || rt_ptx_ident_char(n[nlen])) {
            p += 6;
            continue;
        }
        const char *s = rt_ptx_skip_ws(n + nlen);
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
    return -1;
}

static int rt_kernel_load(RtState *st, bool is_ptx, const char *name,
                          uint32_t bx, uint32_t by, uint32_t bz, uint32_t smem_bytes,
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

    RtSha256 code_ctx;
    rt_sha256_init(&code_ctx);
    if (code_len > 0 && code) {
        rt_sha256_update(&code_ctx, code, code_len);
    }
    char code_sha[65];
    rt_sha256_hex(&code_ctx, code_sha);

    /* Deduplicate identical kernels before allocating a slot or compiling */
    for (int i = 1; i < RT_MAX_KERNELS; ++i) {
        const RtKernel *ek = &st->kernels[i];
        if (!ek->in_use) continue;
        if (ek->is_ptx != is_ptx ||
            ek->bx != bx || ek->by != by || ek->bz != bz ||
            ek->smem_bytes != smem_bytes ||
            ek->naliases != naliases ||
            strcmp(ek->name, name) != 0 ||
            strcmp(ek->code_sha, code_sha) != 0) {
            continue;
        }
        bool aliases_match = true;
        for (int a = 0; a < naliases; ++a) {
            if (!aliases ||
                ek->aliases[a].ro_idx != aliases[a].ro_idx ||
                ek->aliases[a].mut_idx != aliases[a].mut_idx) {
                aliases_match = false;
                break;
            }
        }
        if (aliases_match) {
            return i;
        }
    }

    int slot = -1;
    for (int i = 1; i < RT_MAX_KERNELS; ++i) {
        if (!st->kernels[i].in_use) {
            slot = i;
            break;
        }
    }
    if (slot < 0) {
        if (errcode) strcpy(errcode, "ERR_LIMIT");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "kernel table full");
        return -1;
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
    } else {
        if (code_len > 0 &&
            (memmem(code, code_len, "#include", 8) != NULL ||
             memmem(code, code_len, "__asm__", 7) != NULL ||
             memmem(code, code_len, "asm(", 4) != NULL)) {
            if (errcode) strcpy(errcode, "ERR_COMPILE");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "forbidden token in C11 kernel source");
            return -1;
        }

        /* FMA is only for explicit fma/fmaf calls. Never contract ordinary
         * multiply/add expressions. Keep the two ISA classes in separate cache entries. */
        bool use_fma = false;
#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
        use_fma = __builtin_cpu_supports("avx") && __builtin_cpu_supports("fma");
#endif
        static const char KEY_PREFIX[] = "c11-v12|-O3 -march=native -ffp-contract=off -fno-fast-math -fno-math-errno -fno-trapping-math|";
        static const char KEY_FMA[] = "c11-v12|-O3 -march=native -ffp-contract=off -fno-fast-math -fno-math-errno -fno-trapping-math -mfma|";
        RtSha256 ctx;
        rt_sha256_init(&ctx);
        if (use_fma) rt_sha256_update(&ctx, KEY_FMA, sizeof(KEY_FMA) - 1);
        else rt_sha256_update(&ctx, KEY_PREFIX, sizeof(KEY_PREFIX) - 1);
        if (code_len > 0) rt_sha256_update(&ctx, code, code_len);
        char hex[65];
        rt_sha256_hex(&ctx, hex);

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

        int lock_fd = open(lock_path, O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0600);
        if (lock_fd < 0 || flock(lock_fd, LOCK_EX) != 0) {
            if (lock_fd >= 0) close(lock_fd);
            if (errcode) strcpy(errcode, "ERR_COMPILE");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "failed to lock kernel cache");
            return -1;
        }

        if (!rt_verify_cached_so(final_so, final_sha)) {
            int seq = ++st->next_kernel_id;
            pid_t pid = getpid();
            char tmp_c[PATH_MAX + 64], tmp_so[PATH_MAX + 64], tmp_sha[PATH_MAX + 64];
            snprintf(tmp_c, sizeof(tmp_c), "%s/.tmp_%ld_%d.c", st->cache_dir, (long)pid, seq);
            snprintf(tmp_so, sizeof(tmp_so), "%s/.tmp_%ld_%d.so", st->cache_dir, (long)pid, seq);
            snprintf(tmp_sha, sizeof(tmp_sha), "%s/.tmp_%ld_%d.sha", st->cache_dir, (long)pid, seq);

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

static bool rt_kernel_launch(RtState *st, int kid,
                             uint32_t gx, uint32_t gy, uint32_t gz,
                             uint32_t bx, uint32_t by, uint32_t bz,
                             bool checked, bool sync_after, int nargs,
                             const AlienArg *args, const int *arg_slots,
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

    /* Enforce backend match between kernel (c11 vs ptx) and slice args */
    if (arg_slots) {
        for (int i = 0; i < nargs; ++i) {
            if (args[i].kind == 1 || args[i].kind == 2) {
                if (arg_slots[i] <= 0 || arg_slots[i] >= RT_MAX_SLOTS || !st->slots[arg_slots[i]].in_use) {
                    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "invalid slice slot for arg %d", i);
                    return false;
                }
                if (st->slots[arg_slots[i]].is_cuda != k->is_ptx) {
                    if (errcode) strcpy(errcode, "ERR_INVALID_ARG");
                    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "backend mismatch between kernel and arg %d", i);
                    return false;
                }
            }
        }
    }

    /* Strict non-overlap alias check */
    if (arg_slots) {
        for (int i = 0; i < nargs; ++i) {
            if (arg_slots[i] <= 0) continue;
            for (int j = i + 1; j < nargs; ++j) {
                if (arg_slots[j] <= 0 || arg_slots[i] != arg_slots[j]) continue;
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
                        snprintf(errbuf, errsz, "aliasing violation between args %d and %d (slot %d)",
                                 i, j, arg_slots[i]);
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

        /* The driver copies argument values during cuLaunchKernel, even though
         * execution is deferred. The protocol already bounds nargs. */
        void *params[RT_MAX_KERNEL_ARGS * 2 + 1] = {0};
        CUdeviceptr dev_ptrs[RT_MAX_KERNEL_ARGS];
        int64_t lens[RT_MAX_KERNEL_ARGS];

        size_t p_idx = 0;
        for (int i = 0; i < nargs; ++i) {
            if (args[i].kind == 1 || args[i].kind == 2) {
                dev_ptrs[i] = (arg_slots && arg_slots[i] > 0)
                                  ? st->slots[arg_slots[i]].dev_ptr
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

        /* ptx_emit.aln declares all :smem arrays as static .shared, so pass 0
         * for dynamic sharedMemBytes to avoid doubling per-block smem allocation. */
        CUresult r = st->cu.cuLaunchKernel(k->cu_fn, gx, gy, gz, bx, by, bz,
                                           0, st->cu.stream, params, NULL);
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
    if (total < 4 || work <= 131072ULL) {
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
        int cap = (work >= 262144ULL) ? RT_POOL_MAX_THREADS : 2;
        int max_t = total < (uint64_t)cap ? (int)total : cap;
        rt_pool_run(&st->pool, max_t, rt_cpu_launch_pool_task, &lctx);
    }

    if (submitted) *submitted = true;
    if (out_err_flag) *out_err_flag = atomic_load(&err_flag);
    return true;
}

static void rt_kernels_cleanup(RtState *st) {
    for (int i = 1; i < RT_MAX_KERNELS; ++i) {
        if (st->kernels[i].in_use && !st->kernels[i].is_ptx && st->kernels[i].dl_handle) {
            dlclose(st->kernels[i].dl_handle);
            st->kernels[i].dl_handle = NULL;
            st->kernels[i].cpu_fn = NULL;
            st->kernels[i].cpu_grid_fn = NULL;
            st->kernels[i].in_use = false;
        }
    }
}

#endif /* ALIEN_ML_RT_CUDA_KERNELS_H */
