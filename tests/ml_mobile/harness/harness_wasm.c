/* Wasm32 linker symbols and dual-module staging buffers. No WASI, host files or page guards. */
#define HX_FREESTANDING_IMPL
#include "harness_io.h"

#define HX_FILE_MAX (32u << 20)
#ifndef HX_SCRATCH_MAX
#define HX_SCRATCH_MAX 4718592u
#endif
static char g_file[HX_FILE_MAX + 1], g_arg[256];
extern unsigned char __heap_base, __stack_low;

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
    return end - b > HX_SCRATCH_MAX ? HX_SCRATCH_MAX : end - b;
}
