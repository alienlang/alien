/* WebAssembly entry and I/O for the ml_mobile test programs (no libc, no WASI): tests/ml_mobile/wasm_harness.js
 * copies the input file into hx_wasm_buffer() and calls hx_wasm_run, which runs the program's hx_main with that
 * buffer as the file hx_read_file returns; output goes through the imported env.hx_js_write. See harness_io.h. */
#include "harness_io.h"

#define HX_FILE_MAX (32u << 20)
static char g_file[HX_FILE_MAX + 1];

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

void hx_put_dec(int fd, uint64_t v) {
    char b[24];
    int i = 23;
    b[i] = '\0';
    do {
        b[--i] = (char)('0' + (int)(v % 10u));
        v /= 10u;
    } while (v != 0 && i > 0);
    hx_puts(fd, b + i);
}

void hx_put_hex32(int fd, uint32_t v) {
    char b[9];
    for (int i = 7; i >= 0; i--) {
        b[i] = "0123456789abcdef"[v & 15u];
        v >>= 4;
    }
    b[8] = '\0';
    hx_puts(fd, b);
}

/* The length of the input the driver stored, or -1 before hx_wasm_run. */
static long g_len = -1;

/* The driver's input, whatever the path (the programs read one file each). */
long hx_read_file(const char *path, char **out) {
    (void)path;
    if (g_len < 0) return -1;
    *out = g_file;
    return g_len;
}

/* WebAssembly linear memory has no guard pages; the harnesses fall back to their static buffers. */
void *hx_guarded(size_t bytes) {
    (void)bytes;
    return 0;
}

/* No leading guard either. */
void *hx_guarded_lead(size_t bytes) {
    (void)bytes;
    return 0;
}

void *hx_alloc_untyped(size_t bytes) {
    size_t pages = (bytes + 65535u) / 65536u;
    if (pages == 0u) pages = 1u;
    size_t prev = __builtin_wasm_memory_grow(0, pages);
    if (prev == (size_t)-1) return 0;
    return (void *)(prev * 65536u);
}

unsigned long hx_getauxval(unsigned long type) {
    (void)type;
    return 0;
}

/* The buffer the driver fills, and its capacity in bytes. */
char *hx_wasm_buffer(void) {
    return g_file;
}

size_t hx_wasm_capacity(void) {
    return HX_FILE_MAX;
}

static char g_arg[256];

/* Optional CLI argument buffer filled by wasm_harness.js (for tier selection / dispatch_test / fenv_test). */
char *hx_wasm_arg_buffer(void) {
    return g_arg;
}

/* Run the program over the first len bytes of the buffer (or no file when len == 0xFFFFFFFFu) with an
 * optional NUL-terminated CLI argument of arg_len bytes. Returns the exit status. */
int hx_wasm_run_arg(size_t len, size_t arg_len) {
    static char a0[] = "harness", a1[] = "input";
    static char *argv1[] = {a0, 0};
    static char *argv2[] = {a0, a1, 0};
    static char *argv3[] = {a0, a1, g_arg, 0};
    static char *argv_only[] = {a0, g_arg, 0};
    if (arg_len >= sizeof(g_arg)) return 2;
    g_arg[arg_len] = '\0';
    if (len == (size_t)0xFFFFFFFFu) {
        g_len = -1;
        return hx_main(arg_len > 0u ? 2 : 1, arg_len > 0u ? argv_only : argv1);
    }
    if (len > HX_FILE_MAX) return 2;
    g_file[len] = '\0';
    g_len = (long)len;
    return arg_len > 0u ? hx_main(3, argv3) : hx_main(2, argv2);
}

/* Run the program over the first len bytes of the buffer as hx_main(2, {"harness", "input"}): the vector
 * harness then runs the scalar tier, the format harness prints its verdicts. Returns the exit status. */
int hx_wasm_run(size_t len) {
    return hx_wasm_run_arg(len, 0u);
}
