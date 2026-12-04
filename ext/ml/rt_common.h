#ifndef ALIEN_ML_RT_COMMON_H
#define ALIEN_ML_RT_COMMON_H

#define _GNU_SOURCE
#include <ctype.h>
#include <dirent.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <limits.h>
#include <math.h>
#include <pthread.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/prctl.h>
#include <sys/random.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/types.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define RT_HANDLE_SLOT_BITS 13
#define RT_MAX_SLOTS (1 << RT_HANDLE_SLOT_BITS)
/* Keep opaque handles positive and within Alien's signed 61-bit integer. */
#define RT_HANDLE_GEN_MASK ((UINT64_C(1) << (60 - RT_HANDLE_SLOT_BITS)) - 1)
#define RT_MAX_KERNEL_ARGS 64
#define RT_MAX_BLOBS 2048
#define RT_MAX_KERNELS 512
#define RT_MAX_POOL 2048
#define RT_MAX_ALIASES 32
#define RT_MAX_LINE_BYTES (4 * 1024 * 1024)
#define RT_MAX_BLOB_READ_BYTES (256ULL * 1024ULL * 1024ULL)

/* Dtype codes matching AlienArg */
typedef enum {
    DT_F32 = 0,
    DT_F64 = 1,
    DT_I32 = 2,
    DT_U32 = 3,
    DT_I64 = 4,
    DT_U64 = 5,
    DT_BOOL = 6,
    DT_F16 = 7,
    DT_BF16 = 8,
    DT_U8 = 9
} RtDtype;

typedef struct {
    int32_t kind;     /* 0=scalar, 1=slice_ro, 2=slice_mut */
    int32_t dtype;    /* 0=f32, 1=f64, 2=i32, 3=u32, 4=i64, 5=u64, 6=bool */
    void *ptr;        /* for slices */
    int64_t len;      /* element count for slices */
    union {
        float f32;
        double f64;
        int32_t i32;
        uint32_t u32;
        int64_t i64;
        uint64_t u64;
        uint8_t b;
    } val;
} AlienArg;

typedef void (*AlienKernelFn)(uint32_t bid_x, uint32_t bid_y, uint32_t bid_z,
                              uint32_t gdim_x, uint32_t gdim_y, uint32_t gdim_z,
                              const AlienArg *args, int32_t nargs,
                              _Atomic uint32_t *err_flag);

/* Minimal CUDA Driver API typedefs (zero CUDA SDK header dependency) */
typedef int CUresult;
typedef int CUdevice;
typedef uint64_t CUdeviceptr;
typedef void *CUcontext;
typedef void *CUmodule;
typedef void *CUfunction;
typedef void *CUstream;
typedef void *CUevent;
typedef int CUjit_option;

#define CUDA_SUCCESS 0
#define CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR 75
#define CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MINOR 76

typedef struct {
    void *dl_handle;
    bool loaded;
    CUdevice dev;
    CUcontext ctx;
    CUstream stream;
    CUresult (*cuInit)(unsigned int);
    CUresult (*cuDeviceGet)(CUdevice *, int);
    CUresult (*cuDevicePrimaryCtxRetain)(CUcontext *, CUdevice);
    CUresult (*cuCtxSetCurrent)(CUcontext);
    CUresult (*cuDevicePrimaryCtxRelease)(CUdevice);
    CUresult (*cuMemAlloc_v2)(CUdeviceptr *, size_t);
    CUresult (*cuMemFree_v2)(CUdeviceptr);
    CUresult (*cuMemcpyHtoD_v2)(CUdeviceptr, const void *, size_t);
    CUresult (*cuMemcpyDtoH_v2)(void *, CUdeviceptr, size_t);
    CUresult (*cuModuleLoadDataEx)(CUmodule *, const void *, unsigned int, CUjit_option *, void **);
    CUresult (*cuModuleGetFunction)(CUfunction *, CUmodule, const char *);
    CUresult (*cuModuleUnload)(CUmodule);
    CUresult (*cuLaunchKernel)(CUfunction, unsigned int, unsigned int, unsigned int,
                               unsigned int, unsigned int, unsigned int,
                               unsigned int, CUstream, void **, void **);
    CUresult (*cuStreamCreate)(CUstream *, unsigned int);
    CUresult (*cuStreamSynchronize)(CUstream);
    CUresult (*cuStreamDestroy_v2)(CUstream);
    CUresult (*cuEventCreate)(CUevent *, unsigned int);
    CUresult (*cuEventRecord)(CUevent, CUstream);
    CUresult (*cuEventSynchronize)(CUevent);
    CUresult (*cuEventDestroy_v2)(CUevent);
    /* Optional driver symbols (loaded via dlsym, non-fatal if absent) */
    CUresult (*cuDeviceGetCount)(int *);
    CUresult (*cuDeviceGetName)(char *, int, CUdevice);
    CUresult (*cuDeviceGetAttribute)(int *, int, CUdevice);
    CUresult (*cuEventElapsedTime)(float *, CUevent, CUevent);
    CUresult (*cuMemsetD8Async)(CUdeviceptr, unsigned char, size_t, CUstream);
    CUresult (*cuMemsetD32Async)(CUdeviceptr, unsigned int, size_t, CUstream);
    CUresult (*cuMemcpyDtoD_v2)(CUdeviceptr, CUdeviceptr, size_t);
    CUresult (*cuMemcpyHtoDAsync_v2)(CUdeviceptr, const void *, size_t, CUstream);
    CUresult (*cuMemcpyDtoHAsync_v2)(void *, CUdeviceptr, size_t, CUstream);
} CudaApi;

/* Minimal cuBLAS ABI typedefs (zero CUDA SDK header dependency) */
typedef int cublasStatus_t;
typedef void *cublasHandle_t;
typedef enum {
    CUBLAS_OP_N = 0,
    CUBLAS_OP_T = 1,
    CUBLAS_OP_C = 2
} cublasOperation_t;

typedef enum {
    CUBLAS_DEFAULT_MATH = 0,
    CUBLAS_PEDANTIC_MATH = 2
} cublasMath_t;

#define CUBLAS_STATUS_SUCCESS 0

typedef struct {
    void *dl_handle;
    bool loaded;
    cublasHandle_t handle;
    cublasStatus_t (*cublasCreate_v2)(cublasHandle_t *);
    cublasStatus_t (*cublasDestroy_v2)(cublasHandle_t);
    cublasStatus_t (*cublasSetStream_v2)(cublasHandle_t, CUstream);
    cublasStatus_t (*cublasSetMathMode)(cublasHandle_t, cublasMath_t);
    cublasStatus_t (*cublasSgemm_v2)(cublasHandle_t, cublasOperation_t, cublasOperation_t,
                                      int, int, int,
                                      const float *,
                                      const float *, int,
                                      const float *, int,
                                      const float *,
                                      float *, int);
    cublasStatus_t (*cublasDgemm_v2)(cublasHandle_t, cublasOperation_t, cublasOperation_t,
                                      int, int, int,
                                      const double *,
                                      const double *, int,
                                      const double *, int,
                                      const double *,
                                      double *, int);
    cublasStatus_t (*cublasSgemmStridedBatched)(cublasHandle_t, cublasOperation_t, cublasOperation_t,
                                                int, int, int,
                                                const float *,
                                                const float *, int, long long int,
                                                const float *, int, long long int,
                                                const float *,
                                                float *, int, long long int,
                                                int);
    cublasStatus_t (*cublasDgemmStridedBatched)(cublasHandle_t, cublasOperation_t, cublasOperation_t,
                                                int, int, int,
                                                const double *,
                                                const double *, int, long long int,
                                                const double *, int, long long int,
                                                const double *,
                                                double *, int, long long int,
                                                int);
} CublasApi;

typedef struct {
    bool in_use;
    uint64_t gen;
    int epoch;
    RtDtype dtype;
    int64_t numel;
    size_t nbytes;
    size_t alloc_bytes;
    bool is_cuda;
    void *host_ptr;
    CUdeviceptr dev_ptr;
} RtSlot;

typedef struct {
    bool in_use;
    uint64_t id;
    char name[64];
    char path[PATH_MAX];
    size_t nbytes;
} RtBlob;

typedef struct {
    int ro_idx;
    int mut_idx;
} RtAlias;

typedef struct {
    bool in_use;
    int id;
    bool is_ptx;
    char name[128];
    char code_sha[65];
    uint32_t bx, by, bz;
    uint32_t smem_bytes;
    int naliases;
    RtAlias aliases[RT_MAX_ALIASES];
    void *dl_handle;
    AlienKernelFn cpu_fn;
    CUmodule cu_mod;
    CUfunction cu_fn;
} RtKernel;

typedef struct {
    size_t alloc_bytes;
    CUdeviceptr dev_ptr;
} CudaPoolEntry;

typedef struct {
    bool is_cuda;
    bool poisoned;
    int epoch_depth;
    int active_handles;
    int active_blobs;
    size_t active_bytes;
    size_t peak_bytes;
    uint64_t next_blob_id;
    uint64_t handle_seed;
    int next_kernel_id;
    char session_dir[PATH_MAX];
    char sock_path[PATH_MAX];
    char cache_dir[PATH_MAX];
    int dir_fd;
    int lock_fd;
    CudaApi cu;
    CublasApi cublas;
    int device_id;
    int device_count;
    char device_name[128];
    char sm_arch[16];
    CudaPoolEntry cu_pool[RT_MAX_POOL];
    int cu_pool_len;
    size_t cu_pool_bytes;
    uint64_t cuda_allocs;
    uint64_t cuda_reuses;
    uint64_t cuda_launches;
    uint64_t cuda_syncs;
    uint64_t cublas_calls;
    double last_batch_ms;
    RtSlot slots[RT_MAX_SLOTS];
    RtBlob blobs[RT_MAX_BLOBS];
    RtKernel kernels[RT_MAX_KERNELS];
} RtState;

static inline size_t rt_dtype_size(RtDtype dt) {
    switch (dt) {
        case DT_F32: case DT_I32: case DT_U32: return 4;
        case DT_F64: case DT_I64: case DT_U64: return 8;
        case DT_F16: case DT_BF16: return 2;
        case DT_BOOL: case DT_U8: return 1;
        default: return 0;
    }
}

static inline bool rt_parse_dtype(const char *s, RtDtype *out) {
    if (strcmp(s, "f32") == 0) { *out = DT_F32; return true; }
    if (strcmp(s, "f64") == 0) { *out = DT_F64; return true; }
    if (strcmp(s, "i32") == 0) { *out = DT_I32; return true; }
    if (strcmp(s, "u32") == 0) { *out = DT_U32; return true; }
    if (strcmp(s, "i64") == 0) { *out = DT_I64; return true; }
    if (strcmp(s, "u64") == 0) { *out = DT_U64; return true; }
    if (strcmp(s, "bool") == 0) { *out = DT_BOOL; return true; }
    if (strcmp(s, "f16") == 0) { *out = DT_F16; return true; }
    if (strcmp(s, "bf16") == 0) { *out = DT_BF16; return true; }
    if (strcmp(s, "u8") == 0) { *out = DT_U8; return true; }
    return false;
}

/* A failed synchronization may leave queued writes or a faulted CUDA context.
 * Do not let a later RPC continue using those allocations. */
static inline CUresult rt_cuda_sync(RtState *st) {
    CUresult r = st->cu.cuStreamSynchronize(st->cu.stream);
    if (r == CUDA_SUCCESS) st->cuda_syncs++;
    else st->poisoned = true;
    return r;
}

static inline uint64_t rt_advance_gen(uint64_t gen) {
    gen = (gen + 1) & RT_HANDLE_GEN_MASK;
    return gen == 0 ? 1 : gen;
}

static inline uint64_t rt_make_handle(int slot, uint64_t gen) {
    return (gen << RT_HANDLE_SLOT_BITS) | (uint64_t)slot;
}

static inline int rt_handle_slot(uint64_t h) {
    return (int)(h & (RT_MAX_SLOTS - 1));
}

static inline uint64_t rt_handle_gen(uint64_t h) {
    return h >> RT_HANDLE_SLOT_BITS;
}

static inline RtSlot *rt_lookup_handle(RtState *st, uint64_t h) {
    int slot = rt_handle_slot(h);
    uint64_t gen = rt_handle_gen(h);
    if (slot <= 0 || slot >= RT_MAX_SLOTS || gen == 0) return NULL;
    RtSlot *s = &st->slots[slot];
    if (!s->in_use || s->gen != gen) return NULL;
    return s;
}

static inline bool rt_parse_u64(const char *s, uint64_t *out) {
    if (!s || s[0] < '0' || s[0] > '9') return false;
    errno = 0;
    char *end = NULL;
    unsigned long long v = strtoull(s, &end, 10);
    if (errno != 0 || !end || *end != '\0') return false;
    *out = (uint64_t)v;
    return true;
}

static inline bool rt_parse_i64(const char *s, int64_t *out) {
    if (!s || !s[0]) return false;
    errno = 0;
    char *end = NULL;
    long long v = strtoll(s, &end, 10);
    if (errno != 0 || !end || *end != '\0') return false;
    *out = (int64_t)v;
    return true;
}

static inline bool rt_parse_int(const char *s, int *out) {
    int64_t n;
    if (!rt_parse_i64(s, &n) || n < INT_MIN || n > INT_MAX) return false;
    *out = (int)n;
    return true;
}

static inline bool rt_parse_hex_u64(const char *s, uint64_t *out) {
    if (!s || !s[0]) return false;
    if (s[0] == '0' && (s[1] == 'x' || s[1] == 'X')) s += 2;
    if (!s[0]) return false;
    for (const char *p = s; *p; ++p) {
        if (!isxdigit((unsigned char)*p)) return false;
    }
    errno = 0;
    char *end = NULL;
    unsigned long long v = strtoull(s, &end, 16);
    if (errno != 0 || !end || *end != '\0') return false;
    *out = (uint64_t)v;
    return true;
}

static inline bool rt_parse_scalar_val(RtDtype dt, const char *tok, AlienArg *arg) {
    memset(&arg->val, 0, sizeof(arg->val));
    arg->kind = 0;
    arg->dtype = (int32_t)dt;
    if (dt == DT_F32) {
        uint64_t bits = 0;
        if (tok[0] == '0' && (tok[1] == 'x' || tok[1] == 'X') &&
            strlen(tok) == 10 && rt_parse_hex_u64(tok, &bits)) {
            uint32_t u = (uint32_t)bits;
            memcpy(&arg->val.f32, &u, 4);
            return true;
        }
        char *end = NULL;
        errno = 0;
        float fv = strtof(tok, &end);
        if (!end || *end != '\0' || (errno == ERANGE && (fv == 0.0f || isinf(fv))) || (errno != 0 && errno != ERANGE)) return false;
        arg->val.f32 = fv;
        return true;
    } else if (dt == DT_F64) {
        uint64_t bits = 0;
        if (tok[0] == '0' && (tok[1] == 'x' || tok[1] == 'X') &&
            strlen(tok) == 18 && rt_parse_hex_u64(tok, &bits)) {
            memcpy(&arg->val.f64, &bits, 8);
            return true;
        }
        char *end = NULL;
        errno = 0;
        double dv = strtod(tok, &end);
        if (!end || *end != '\0' || (errno == ERANGE && (dv == 0.0 || isinf(dv))) || (errno != 0 && errno != ERANGE)) return false;
        arg->val.f64 = dv;
        return true;
    } else if (dt == DT_I32) {
        int64_t iv = 0;
        if (!rt_parse_i64(tok, &iv) || iv < INT32_MIN || iv > INT32_MAX) return false;
        arg->val.i32 = (int32_t)iv;
        return true;
    } else if (dt == DT_U32) {
        uint64_t uv = 0;
        if (!rt_parse_u64(tok, &uv) || uv > UINT32_MAX) return false;
        arg->val.u32 = (uint32_t)uv;
        return true;
    } else if (dt == DT_I64) {
        int64_t iv = 0;
        if (!rt_parse_i64(tok, &iv)) return false;
        arg->val.i64 = iv;
        return true;
    } else if (dt == DT_U64) {
        uint64_t uv = 0;
        if (!rt_parse_u64(tok, &uv)) return false;
        arg->val.u64 = uv;
        return true;
    } else if (dt == DT_BOOL) {
        int64_t iv = 0;
        if (!rt_parse_i64(tok, &iv)) return false;
        arg->val.b = (uint8_t)(iv != 0 ? 1 : 0);
        return true;
    } else if (dt == DT_U8) {
        int64_t iv = 0;
        if (!rt_parse_i64(tok, &iv) || iv < 0 || iv > 255) return false;
        arg->val.b = (uint8_t)iv;
        return true;
    }
    return false;
}

/* Minimal SHA-256 for compiled kernel cache verification */
typedef struct {
    uint32_t h[8];
    uint64_t len;
    uint8_t buf[64];
    size_t pos;
} RtSha256;

static inline uint32_t rt_rotr32(uint32_t x, unsigned n) {
    return (x >> n) | (x << (32u - n));
}

static void rt_sha256_block(RtSha256 *c, const uint8_t b[64]) {
    static const uint32_t K[64] = {
        0x428a2f98u,0x71374491u,0xb5c0fbcfu,0xe9b5dba5u,0x3956c25bu,0x59f111f1u,0x923f82a4u,0xab1c5ed5u,
        0xd807aa98u,0x12835b01u,0x243185beu,0x550c7dc3u,0x72be5d74u,0x80deb1feu,0x9bdc06a7u,0xc19bf174u,
        0xe49b69c1u,0xefbe4786u,0x0fc19dc6u,0x240ca1ccu,0x2de92c6fu,0x4a7484aau,0x5cb0a9dcu,0x76f988dau,
        0x983e5152u,0xa831c66du,0xb00327c8u,0xbf597fc7u,0xc6e00bf3u,0xd5a79147u,0x06ca6351u,0x14292967u,
        0x27b70a85u,0x2e1b2138u,0x4d2c6dfcu,0x53380d13u,0x650a7354u,0x766a0abbu,0x81c2c92eu,0x92722c85u,
        0xa2bfe8a1u,0xa81a664bu,0xc24b8b70u,0xc76c51a3u,0xd192e819u,0xd6990624u,0xf40e3585u,0x106aa070u,
        0x19a4c116u,0x1e376c08u,0x2748774cu,0x34b0bcb5u,0x391c0cb3u,0x4ed8aa4au,0x5b9cca4fu,0x682e6ff3u,
        0x748f82eeu,0x78a5636fu,0x84c87814u,0x8cc70208u,0x90befffau,0xa4506cebu,0xbef9a3f7u,0xc67178f2u
    };
    uint32_t w[64];
    for (int i = 0; i < 16; ++i) {
        w[i] = ((uint32_t)b[i*4] << 24) | ((uint32_t)b[i*4+1] << 16) |
               ((uint32_t)b[i*4+2] << 8) | (uint32_t)b[i*4+3];
    }
    for (int i = 16; i < 64; ++i) {
        uint32_t s0 = rt_rotr32(w[i-15], 7) ^ rt_rotr32(w[i-15], 18) ^ (w[i-15] >> 3);
        uint32_t s1 = rt_rotr32(w[i-2], 17) ^ rt_rotr32(w[i-2], 19) ^ (w[i-2] >> 10);
        w[i] = w[i-16] + s0 + w[i-7] + s1;
    }
    uint32_t a=c->h[0],bb=c->h[1],cc=c->h[2],d=c->h[3],e=c->h[4],f=c->h[5],g=c->h[6],hh=c->h[7];
    for (int i = 0; i < 64; ++i) {
        uint32_t S1 = rt_rotr32(e, 6) ^ rt_rotr32(e, 11) ^ rt_rotr32(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = hh + S1 + ch + K[i] + w[i];
        uint32_t S0 = rt_rotr32(a, 2) ^ rt_rotr32(a, 13) ^ rt_rotr32(a, 22);
        uint32_t maj = (a & bb) ^ (a & cc) ^ (bb & cc);
        uint32_t t2 = S0 + maj;
        hh=g; g=f; f=e; e=d+t1; d=cc; cc=bb; bb=a; a=t1+t2;
    }
    c->h[0]+=a; c->h[1]+=bb; c->h[2]+=cc; c->h[3]+=d;
    c->h[4]+=e; c->h[5]+=f; c->h[6]+=g; c->h[7]+=hh;
}

static inline void rt_sha256_init(RtSha256 *c) {
    c->h[0]=0x6a09e667u; c->h[1]=0xbb67ae85u; c->h[2]=0x3c6ef372u; c->h[3]=0xa54ff53au;
    c->h[4]=0x510e527fu; c->h[5]=0x9b05688cu; c->h[6]=0x1f83d9abu; c->h[7]=0x5be0cd19u;
    c->len = 0; c->pos = 0;
}

static inline void rt_sha256_update(RtSha256 *c, const void *data, size_t n) {
    const uint8_t *p = (const uint8_t *)data;
    c->len += (uint64_t)n;
    while (n > 0) {
        size_t take = 64 - c->pos;
        if (take > n) take = n;
        memcpy(c->buf + c->pos, p, take);
        c->pos += take; p += take; n -= take;
        if (c->pos == 64) { rt_sha256_block(c, c->buf); c->pos = 0; }
    }
}

static inline void rt_sha256_hex(RtSha256 *c, char out[65]) {
    uint64_t bits = c->len * 8ULL;
    uint8_t pad = 0x80;
    rt_sha256_update(c, &pad, 1);
    uint8_t zero = 0;
    while (c->pos != 56) rt_sha256_update(c, &zero, 1);
    uint8_t lenb[8];
    for (int i = 0; i < 8; ++i) lenb[i] = (uint8_t)(bits >> (56 - 8*i));
    rt_sha256_update(c, lenb, 8);
    static const char HEX[] = "0123456789abcdef";
    for (int i = 0; i < 8; ++i) {
        for (int j = 7; j >= 0; --j) {
            out[i*8 + (7-j)] = HEX[(c->h[i] >> (j*4)) & 0xFu];
        }
    }
    out[64] = '\0';
}

/* Forward declarations shared between modules */
static int rt_alloc_slot(RtState *st, RtDtype dt, int64_t numel, uint64_t *out_h, char *errbuf, size_t errsz);
static void rt_free_slot_idx(RtState *st, int slot);
static bool rt_read_file_all(int dirfd, const char *name, uint8_t **out_buf, size_t *out_len);
static bool rt_write_file_all(int fd, const void *buf, size_t len);

/* Fixed C11 prologue prepended before every compiled Alien-S-GPU CPU kernel */
static const char ALIEN_KERNEL_PROLOGUE[] =
"#define _GNU_SOURCE\n"
"#include <stdint.h>\n"
"#include <stddef.h>\n"
"#include <stdbool.h>\n"
"#include <math.h>\n"
"#include <string.h>\n"
"#include <stdatomic.h>\n"
"typedef struct {\n"
"    int32_t kind;\n"
"    int32_t dtype;\n"
"    void *ptr;\n"
"    int64_t len;\n"
"    union {\n"
"        float f32;\n"
"        double f64;\n"
"        int32_t i32;\n"
"        uint32_t u32;\n"
"        int64_t i64;\n"
"        uint64_t u64;\n"
"        uint8_t b;\n"
"    } val;\n"
"} AlienArg;\n"
"static inline uint32_t alien_f32_to_u32(float x) { uint32_t u; memcpy(&u, &x, 4); return u; }\n"
"static inline float alien_u32_to_f32(uint32_t u) { float x; memcpy(&x, &u, 4); return x; }\n"
"static inline uint64_t alien_f64_to_u64(double x) { uint64_t u; memcpy(&u, &x, 8); return u; }\n"
"static inline double alien_u64_to_f64(uint64_t u) { double x; memcpy(&x, &u, 8); return x; }\n"
"static inline float alien_max_nan_f32(float a, float b) { return (isnan(a) || isnan(b)) ? (float)NAN : (a > b ? a : (b > a ? b : ((signbit(a) && !signbit(b)) ? b : a))); }\n"
"static inline float alien_min_nan_f32(float a, float b) { return (isnan(a) || isnan(b)) ? (float)NAN : (a < b ? a : (b < a ? b : ((signbit(a) && !signbit(b)) ? a : b))); }\n"
"static inline double alien_max_nan_f64(double a, double b) { return (isnan(a) || isnan(b)) ? (double)NAN : (a > b ? a : (b > a ? b : ((signbit(a) && !signbit(b)) ? b : a))); }\n"
"static inline double alien_min_nan_f64(double a, double b) { return (isnan(a) || isnan(b)) ? (double)NAN : (a < b ? a : (b < a ? b : ((signbit(a) && !signbit(b)) ? a : b))); }\n"
"static inline float alien_atomic_add_f32(float *addr, float val) {\n"
"    _Atomic uint32_t *ap = (_Atomic uint32_t *)(void *)addr;\n"
"    uint32_t old_u = atomic_load_explicit(ap, memory_order_relaxed);\n"
"    for (;;) {\n"
"        float nv = alien_u32_to_f32(old_u) + val;\n"
"        uint32_t new_u = alien_f32_to_u32(nv);\n"
"        if (atomic_compare_exchange_weak_explicit(ap, &old_u, new_u, memory_order_acq_rel, memory_order_relaxed))\n"
"            return alien_u32_to_f32(old_u);\n"
"    }\n"
"}\n"
"static inline int32_t alien_atomic_add_i32(int32_t *addr, int32_t val) {\n"
"    _Atomic uint32_t *ap = (_Atomic uint32_t *)(void *)addr;\n"
"    return (int32_t)atomic_fetch_add_explicit(ap, (uint32_t)val, memory_order_acq_rel);\n"
"}\n"
"static inline uint32_t alien_atomic_add_u32(uint32_t *addr, uint32_t val) {\n"
"    _Atomic uint32_t *ap = (_Atomic uint32_t *)(void *)addr;\n"
"    return atomic_fetch_add_explicit(ap, val, memory_order_acq_rel);\n"
"}\n"
"static inline int64_t alien_atomic_add_i64(int64_t *addr, int64_t val) {\n"
"    _Atomic uint64_t *ap = (_Atomic uint64_t *)(void *)addr;\n"
"    return (int64_t)atomic_fetch_add_explicit(ap, (uint64_t)val, memory_order_acq_rel);\n"
"}\n"
"static inline uint64_t alien_atomic_add_u64(uint64_t *addr, uint64_t val) {\n"
"    _Atomic uint64_t *ap = (_Atomic uint64_t *)(void *)addr;\n"
"    return atomic_fetch_add_explicit(ap, val, memory_order_acq_rel);\n"
"}\n"
"static inline int32_t alien_sar_i32(int32_t x, uint32_t sh) {\n"
"    uint32_t s = sh & 31u;\n"
"    if (s == 0u) return x;\n"
"    uint32_t ux = (uint32_t)x;\n"
"    uint32_t res = (ux >> s) | ((x < 0) ? (~0u << (32u - s)) : 0u);\n"
"    return (int32_t)res;\n"
"}\n"
"static inline int64_t alien_sar_i64(int64_t x, uint32_t sh) {\n"
"    uint32_t s = sh & 63u;\n"
"    if (s == 0u) return x;\n"
"    uint64_t ux = (uint64_t)x;\n"
"    uint64_t res = (ux >> s) | ((x < 0) ? (~0ull << (64u - s)) : 0ull);\n"
"    return (int64_t)res;\n"
"}\n\n";

#endif /* ALIEN_ML_RT_COMMON_H */
