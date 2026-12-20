/*
 * gate_z_preload.c -- Layer 1 LD_PRELOAD Allocation Interposer for Gate Z.
 * Intercepts host allocators (malloc/calloc/realloc/posix_memalign/aligned_alloc/
 * memalign/valloc/pvalloc/mmap), CUDA runtime allocators (cudaMalloc/cudaMallocAsync/
 * cudaHostAlloc/cudaMallocHost/cudaMallocManaged/cudaMallocPitch/cudaHostRegister),
 * and CUDA driver allocators (cuMemAlloc_v2/cuMemAllocAsync/cuMemAllocHost_v2/
 * cuMemAllocManaged/cuMemAllocPitch_v2/cuMemCreate/cuMemMap/cuMemAddressReserve/
 * cuMemHostRegister_v2/cuModuleLoad* + cuGetProcAddress*).
 */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <dlfcn.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stddef.h>
#include <sys/types.h>

static _Atomic int g_gate_z_armed = 0;
static _Atomic uint64_t g_host_allocs = 0;
static _Atomic uint64_t g_app_host_allocs = 0;
static _Atomic uint64_t g_cuda_allocs = 0;
static void* g_host_callers[8];
static size_t g_host_sizes[8];
static __thread int t_in_hook = 0;

void ag_gatez_arm(int on) {
  if (on) {
    atomic_store_explicit(&g_host_allocs, 0, memory_order_release);
    atomic_store_explicit(&g_app_host_allocs, 0, memory_order_release);
    atomic_store_explicit(&g_cuda_allocs, 0, memory_order_release);
  }
  atomic_store_explicit(&g_gate_z_armed, on ? 1 : 0, memory_order_release);
}
uint64_t ag_gatez_host_allocs(void) { return atomic_load_explicit(&g_host_allocs, memory_order_acquire); }
uint64_t ag_gatez_app_host_allocs(void) { return atomic_load_explicit(&g_app_host_allocs, memory_order_acquire); }
uint64_t ag_gatez_cuda_allocs(void) { return atomic_load_explicit(&g_cuda_allocs, memory_order_acquire); }
void* ag_gatez_host_caller(int i) { return (i >= 0 && i < 8) ? g_host_callers[i] : NULL; }
size_t ag_gatez_host_size(int i) { return (i >= 0 && i < 8) ? g_host_sizes[i] : 0; }

static int is_nvidia_driver_or_math_so(const char* fname) {
  if (!fname) return 0;
  /* Check shared-object basename only (NEVER exempt app/engine/libc/libstdc++) */
  const char* base = fname;
  for (const char* p = fname; *p; ++p) if (*p == '/') base = p + 1;
  if (base[0] != 'l' || base[1] != 'i' || base[2] != 'b') return 0;
  /* libcuda.*, libcupti.*, libcublasLt.* (closed-source NVIDIA driver/math scratch) */
  if (base[3] == 'c' && base[4] == 'u' && base[5] == 'd' && base[6] == 'a' && base[7] == '.') return 1;
  if (base[3] == 'c' && base[4] == 'u' && base[5] == 'p' && base[6] == 't' && base[7] == 'i' && base[8] == '.') return 1;
  if (base[3] == 'c' && base[4] == 'u' && base[5] == 'b' && base[6] == 'l' && base[7] == 'a' &&
      base[8] == 's' && base[9] == 'L' && base[10] == 't' && base[11] == '.') return 1;
  return 0;
}

static inline void note_host(void* ra, size_t sz) {
  if (atomic_load_explicit(&g_gate_z_armed, memory_order_acquire) && !t_in_hook) {
    t_in_hook = 1;
    atomic_fetch_add_explicit(&g_host_allocs, 1, memory_order_relaxed);
    Dl_info di;
    int nv = (dladdr(ra, &di) != 0 && is_nvidia_driver_or_math_so(di.dli_fname));
    if (!nv) {
      uint64_t idx = atomic_fetch_add_explicit(&g_app_host_allocs, 1, memory_order_relaxed);
      if (idx < 8) { g_host_callers[idx] = ra; g_host_sizes[idx] = sz; }
    }
    t_in_hook = 0;
  }
}
static inline void note_cuda(void) {
  if (atomic_load_explicit(&g_gate_z_armed, memory_order_acquire) && !t_in_hook) {
    atomic_fetch_add_explicit(&g_cuda_allocs, 1, memory_order_relaxed);
  }
}

/* Host allocator interposers */
void* malloc(size_t n) {
  static void* (*real_fn)(size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "malloc"); t_in_hook = 0; }
  note_host(__builtin_return_address(0), n);
  return real_fn(n);
}
void* calloc(size_t nm, size_t sz) {
  static void* (*real_fn)(size_t, size_t) = NULL;
  static char boot_buf[4096];
  if (!real_fn) {
    if (t_in_hook) return boot_buf;
    t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "calloc"); t_in_hook = 0;
  }
  note_host(__builtin_return_address(0), nm * sz);
  return real_fn(nm, sz);
}
void* realloc(void* p, size_t n) {
  static void* (*real_fn)(void*, size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "realloc"); t_in_hook = 0; }
  note_host(__builtin_return_address(0), n);
  return real_fn(p, n);
}
int posix_memalign(void** memptr, size_t alignment, size_t size) {
  static int (*real_fn)(void**, size_t, size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "posix_memalign"); t_in_hook = 0; }
  note_host(__builtin_return_address(0), size);
  return real_fn(memptr, alignment, size);
}
void* aligned_alloc(size_t alignment, size_t size) {
  static void* (*real_fn)(size_t, size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "aligned_alloc"); t_in_hook = 0; }
  note_host(__builtin_return_address(0), size);
  return real_fn(alignment, size);
}
void* memalign(size_t alignment, size_t size) {
  static void* (*real_fn)(size_t, size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "memalign"); t_in_hook = 0; }
  note_host(__builtin_return_address(0), size);
  return real_fn(alignment, size);
}
void* valloc(size_t size) {
  static void* (*real_fn)(size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "valloc"); t_in_hook = 0; }
  note_host(__builtin_return_address(0), size);
  return real_fn(size);
}
void* pvalloc(size_t size) {
  static void* (*real_fn)(size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "pvalloc"); t_in_hook = 0; }
  note_host(__builtin_return_address(0), size);
  return real_fn(size);
}
void* mmap(void* addr, size_t length, int prot, int flags, int fd, off_t offset) {
  static void* (*real_fn)(void*, size_t, int, int, int, off_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "mmap"); t_in_hook = 0; }
  note_host(__builtin_return_address(0), length);
  return real_fn(addr, length, prot, flags, fd, offset);
}

/* CUDA Runtime allocator interposers */
int cudaMalloc(void** p, size_t n) {
  static int (*real_fn)(void**, size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cudaMalloc"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, n);
}
int cudaMallocAsync(void** p, size_t n, void* st) {
  static int (*real_fn)(void**, size_t, void*) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cudaMallocAsync"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, n, st);
}
int cudaHostAlloc(void** p, size_t n, unsigned int f) {
  static int (*real_fn)(void**, size_t, unsigned int) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cudaHostAlloc"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, n, f);
}
int cudaMallocHost(void** p, size_t n) {
  static int (*real_fn)(void**, size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cudaMallocHost"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, n);
}
int cudaHostRegister(void* p, size_t n, unsigned int f) {
  static int (*real_fn)(void*, size_t, unsigned int) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cudaHostRegister"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, n, f);
}
int cudaMallocManaged(void** p, size_t n, unsigned int f) {
  static int (*real_fn)(void**, size_t, unsigned int) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cudaMallocManaged"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, n, f);
}
int cudaMallocPitch(void** p, size_t* pitch, size_t w, size_t h) {
  static int (*real_fn)(void**, size_t*, size_t, size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cudaMallocPitch"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, pitch, w, h);
}

/* CUDA Driver allocator & VMM interposers */
int cuMemAlloc_v2(uint64_t* p, size_t n) {
  static int (*real_fn)(uint64_t*, size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cuMemAlloc_v2"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, n);
}
int cuMemAllocAsync(uint64_t* p, size_t n, void* st) {
  static int (*real_fn)(uint64_t*, size_t, void*) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cuMemAllocAsync"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, n, st);
}
int cuMemAllocHost_v2(void** p, size_t n) {
  static int (*real_fn)(void**, size_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cuMemAllocHost_v2"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, n);
}
int cuMemHostRegister_v2(void* p, size_t n, unsigned int f) {
  static int (*real_fn)(void*, size_t, unsigned int) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cuMemHostRegister_v2"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, n, f);
}
int cuMemAllocManaged(uint64_t* p, size_t n, unsigned int f) {
  static int (*real_fn)(uint64_t*, size_t, unsigned int) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cuMemAllocManaged"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, n, f);
}
int cuMemAllocPitch_v2(uint64_t* p, size_t* pitch, size_t w, size_t h, unsigned int esz) {
  static int (*real_fn)(uint64_t*, size_t*, size_t, size_t, unsigned int) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cuMemAllocPitch_v2"); t_in_hook = 0; }
  note_cuda();
  return real_fn(p, pitch, w, h, esz);
}
int cuMemCreate(uint64_t* h, size_t n, const void* prop, uint64_t f) {
  static int (*real_fn)(uint64_t*, size_t, const void*, uint64_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cuMemCreate"); t_in_hook = 0; }
  note_cuda();
  return real_fn(h, n, prop, f);
}
int cuMemMap(uint64_t ptr, size_t n, size_t off, uint64_t h, uint64_t f) {
  static int (*real_fn)(uint64_t, size_t, size_t, uint64_t, uint64_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cuMemMap"); t_in_hook = 0; }
  note_cuda();
  return real_fn(ptr, n, off, h, f);
}
int cuMemAddressReserve(uint64_t* ptr, size_t n, size_t align, uint64_t addr, uint64_t f) {
  static int (*real_fn)(uint64_t*, size_t, size_t, uint64_t, uint64_t) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cuMemAddressReserve"); t_in_hook = 0; }
  note_cuda();
  return real_fn(ptr, n, align, addr, f);
}
int cuModuleLoadData(void** m, const void* img) {
  static int (*real_fn)(void**, const void*) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cuModuleLoadData"); t_in_hook = 0; }
  note_cuda();
  return real_fn(m, img);
}
int cuModuleLoadDataEx(void** m, const void* img, unsigned int n, void* o, void** ov) {
  static int (*real_fn)(void**, const void*, unsigned int, void*, void**) = NULL;
  if (!real_fn) { t_in_hook = 1; real_fn = dlsym(RTLD_NEXT, "cuModuleLoadDataEx"); t_in_hook = 0; }
  note_cuda();
  return real_fn(m, img, n, o, ov);
}
