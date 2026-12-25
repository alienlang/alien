/* C ABI of the Typed Alien-S K1 host policy (kvm_policy.aln) for tests/os/kvm_policy_probe.aln. The K3 and K4 builds of
 * that probe include this header without linking or calling the K1 leaves, so the references are weak. */
#ifndef ALIEN_OS_K1_POLICY_H
#define ALIEN_OS_K1_POLICY_H

#include <linux/kvm.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

#pragma weak k1_classify
#pragma weak k1_reason
#pragma weak k1_payload
#pragma weak k1_path_arg
#pragma weak k1_parse_u64
#pragma weak k1_page_down
#pragma weak k1_page_up
int64_t k1_classify(int64_t port, int64_t dir, int64_t size, int64_t count);
int64_t k1_reason(uint8_t *out, int64_t out_len, int64_t pos, int64_t cls);
int64_t k1_payload(const uint8_t *run, int64_t run_len);
int64_t k1_path_arg(const uint8_t *s, int64_t s_len);
int64_t k1_parse_u64(const uint8_t *s, int64_t s_len, int64_t lo, int64_t hi, uint8_t *out, int64_t out_len,
                     int64_t pos);
int64_t k1_page_down(int64_t a);
int64_t k1_page_up(int64_t a);

static inline int64_t k1_len(const char *s) { return s ? (int64_t)strlen(s) : 0; }
static inline int k1_io_classify(uint16_t port, uint8_t dir, uint8_t size, uint32_t count) {
    return (int)k1_classify(port, dir, size, count);
}
static inline int k1_io_allowed(uint16_t port, uint8_t dir, uint8_t size, uint32_t count) {
    return k1_classify(port, dir, size, count) == 0;
}
static inline const char *k1_io_reason(int cls) {
    static uint8_t text[80];
    text[k1_reason(text, sizeof text - 1, 0, cls)] = 0;
    return (const char *)text;
}
static inline int k1_io_payload_valid(const struct kvm_run *run, size_t map_size) {
    return k1_payload((const uint8_t *)run, (int64_t)map_size) >= 0;
}
static inline int k1_path_arg_valid(const char *path) { return (int)k1_path_arg((const uint8_t *)path, k1_len(path)); }
static inline int k1_parse_u64_range(const char *s, uint64_t lo, uint64_t hi, uint64_t *out) {
    return (int)k1_parse_u64((const uint8_t *)s, k1_len(s), (int64_t)lo, (int64_t)hi, (uint8_t *)out, sizeof *out, 0);
}
static inline uint64_t k1_page_floor(uint64_t a) { return (uint64_t)k1_page_down((int64_t)a); }
static inline uint64_t k1_page_ceil(uint64_t a) { return (uint64_t)k1_page_up((int64_t)a); }

#endif /* ALIEN_OS_K1_POLICY_H */
