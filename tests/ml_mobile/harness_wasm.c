/* Wasm32 linker symbols and dual-module staging buffers. No WASI, host files or page guards. */
#define HX_FREESTANDING_IMPL
#include "harness_io.h"

#define HX_FILE_MAX (32u << 20)
static char g_file[HX_FILE_MAX + 1], g_arg[256];
extern unsigned char __heap_base, __stack_low;
__attribute__((import_module("env"), import_name("hx_js_write"))) void hx_js_write(int, const char *, size_t);

void hx_puts(int fd, const char *s) { hx_js_write(fd, s, hx_len(s)); }
int64_t hx_read_file(const char *path, char **out) { (void)path; (void)out; return -1; }
void *hx_guarded(uint64_t n) { (void)n; return 0; }
void *hx_guarded_lead(uint64_t n) { (void)n; return 0; }
void hx_guarded_free(void *p, uint64_t n, int lead) { (void)p; (void)n; (void)lead; }
void *hx_buf_alloc(uint32_t n) { (void)n; return 0; }
void hx_buf_free(void *p, uint32_t n) { (void)p; (void)n; }

char *hx_wasm_buffer(void) { return g_file; }
size_t hx_wasm_capacity(void) { return HX_FILE_MAX; }
char *hx_wasm_arg_buffer(void) { return g_arg; }
uint32_t hx_stack_low(void) { return (uint32_t)(uintptr_t)&__stack_low; }
uint32_t hx_scratch_base(void) { return ((uintptr_t)&__heap_base + 16u) & ~(uintptr_t)15u; }
uint32_t hx_scratch_cap(void) {
    uintptr_t b = hx_scratch_base();
    uintptr_t mem = (uintptr_t)__builtin_wasm_memory_size(0) * 65536u;
    uintptr_t end = mem > 134217728u ? 134217728u : mem;
    if (end <= b) return 0u;
    return end - b > 4718592u ? 4718592u : end - b;
}
