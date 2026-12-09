/* Minimal I/O for the ml_mobile C test programs, so the same sources build hosted (harness_hosted.c,
 * POSIX) and freestanding on AArch64 under qemu (nolibc_start.c, raw system calls). Every test program
 * defines hx_main; the platform file provides the process entry and these helpers. */
#ifndef HARNESS_IO_H
#define HARNESS_IO_H

#include <stddef.h>
#include <stdint.h>

/* String length and equality (freestanding, no <string.h>). */
static inline size_t hx_len(const char *s) {
    size_t n = 0;
    while (s[n]) n++;
    return n;
}

static inline int hx_streq(const char *a, const char *b) {
    while (*a && *a == *b) {
        a++;
        b++;
    }
    return *a == *b;
}

/* Write a NUL-terminated string to fd 1 (stdout) or 2 (stderr). */
void hx_puts(int fd, const char *s);

/* Write an unsigned decimal or an 8-digit lowercase hex number. */
void hx_put_dec(int fd, uint64_t v);
void hx_put_hex32(int fd, uint32_t v);

/* Read a whole file into a static buffer, NUL-terminated; returns its length, or -1 on any error. */
long hx_read_file(const char *path, char **out);

/* bytes accessible bytes that end exactly where an inaccessible page begins (a guard page), so any access past
 * them faults; a null pointer when the platform cannot provide one. */
void *hx_guarded(size_t bytes);

/* bytes accessible bytes that start exactly where an inaccessible page ends, so any access before them faults; a
 * null pointer when the platform cannot provide one. */
void *hx_guarded_lead(size_t bytes);

/* Allocate untyped workspace storage (no declared C type: mmap on hosted/AArch64, linear memory.grow on wasm32). */
void *hx_alloc_untyped(size_t bytes);

/* The auxiliary vector of the process (AT_HWCAP and friends), or 0 when unknown. */
unsigned long hx_getauxval(unsigned long type);

/* Defined by each test program; its return value is the exit status. */
int hx_main(int argc, char **argv);

/* The vector harness core (kernels_harness.c). */
int harness_run(char *buf, size_t len, const char *tier_name, int hostile);

#endif /* HARNESS_IO_H */
