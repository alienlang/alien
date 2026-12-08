/* WebAssembly entry and I/O for the vector harness (no libc, no WASI): tests/ml_mobile/wasm_harness.js
 * copies the vector file into hx_wasm_buffer() and calls hx_wasm_run; output goes through the imported
 * env.hx_js_write. See harness_io.h. */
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
    size_t n = 0;
    while (s[n]) n++;
    hx_js_write(fd, s, n);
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

long hx_read_file(const char *path, char **out) {
    (void)path;
    (void)out;
    return -1;
}

/* WebAssembly linear memory has no guard pages; the harness falls back to its static buffers. */
void *hx_guarded(size_t bytes) {
    (void)bytes;
    return 0;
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

/* Run the harness over the first len bytes of the buffer with the scalar tier; returns its status. */
int hx_wasm_run(size_t len) {
    if (len > HX_FILE_MAX) return 2;
    g_file[len] = '\0';
    return harness_run(g_file, len, "scalar", 0);
}
