/* WebAssembly I/O and shared-memory staging for dual-module Pure-Alien ml_mobile test programs
 * (no libc, no WASI): wasm_harness.js copies the input into hx_wasm_buffer() and calls the Alien
 * module's aln_wasm_run_arg; output goes through env.hx_js_write. See harness_io.h. */
#include "harness_io.h"

#define HX_FILE_MAX (32u << 20)
#define HX_SCRATCH_CAP 4718592u
static char g_file[HX_FILE_MAX + 1];
static char g_arg[256];
extern unsigned char __heap_base, __stack_low;

__attribute__((import_module("env"), import_name("hx_js_write"))) void hx_js_write(int fd, const char *p, size_t n);

/* The compiler may emit calls to these four even in freestanding code. */
void *memcpy(void *d, const void *s, size_t n) {
    unsigned char *dp = d;
    const unsigned char *sp = s;
    while (n--) *dp++ = *sp++;
    return d;
}

void *memmove(void *d, const void *s, size_t n) {
    unsigned char *dp = d;
    const unsigned char *sp = s;
    if ((uintptr_t)dp < (uintptr_t)sp) {
        while (n--) *dp++ = *sp++;
    } else {
        while (n--) dp[n] = sp[n];
    }
    return d;
}

void *memset(void *d, int v, size_t n) {
    unsigned char *dp = d;
    while (n--) *dp++ = (unsigned char)v;
    return d;
}

int memcmp(const void *a, const void *b, size_t n) {
    const unsigned char *x = a, *y = b;
    for (size_t i = 0; i < n; i++) {
        if (x[i] != y[i]) return x[i] < y[i] ? -1 : 1;
    }
    return 0;
}

void hx_puts(int fd, const char *s) {
    hx_js_write(fd, s, hx_len(s));
}

int64_t hx_read_file(const char *path, char **out) {
    (void)path;
    (void)out;
    return -1;
}

/* WebAssembly linear memory has no guard pages; harnesses fall back to static/linear buffers. */
void *hx_guarded(uint64_t bytes) {
    (void)bytes;
    return 0;
}

void *hx_guarded_lead(uint64_t bytes) {
    (void)bytes;
    return 0;
}

void hx_guarded_free(void *ptr, uint64_t bytes, int lead) {
    (void)ptr;
    (void)bytes;
    (void)lead;
}

void *hx_buf_alloc(uint32_t bytes) { (void)bytes; return 0; }
void hx_buf_free(void *ptr, uint32_t bytes) { (void)ptr; (void)bytes; }

char *hx_wasm_buffer(void) { return g_file; }
size_t hx_wasm_capacity(void) { return HX_FILE_MAX; }
char *hx_wasm_arg_buffer(void) { return g_arg; }
uint32_t hx_scratch_base(void);
uint32_t hx_scratch_cap(void);
uint32_t hx_stack_low(void);
uint32_t hx_stack_low(void) { return (uint32_t)(uintptr_t)&__stack_low; }
uint32_t hx_scratch_base(void) {
    uintptr_t b = ((uintptr_t)&__heap_base + 16u) & ~(uintptr_t)15u;
    return (uint32_t)b;
}
uint32_t hx_scratch_cap(void) {
    uintptr_t b = hx_scratch_base();
    uintptr_t mem = (uintptr_t)__builtin_wasm_memory_size(0) * 65536u;
    uintptr_t end = mem > 134217728u ? 134217728u : mem;
    if (end <= b) return 0u;
    uintptr_t avail = end - b;
    return (uint32_t)(avail > HX_SCRATCH_CAP ? HX_SCRATCH_CAP : avail);
}
