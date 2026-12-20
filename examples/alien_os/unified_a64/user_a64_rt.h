/* examples/alien_os/unified_a64/user_a64_rt.h -- Razor-thin freestanding EM_AARCH64 EL0 SVC #0 ABI.
 * Matches entry_a64.S (.Lel0_sync: x8 = nr, x0..x5 = args, x0..x2 = ret/aux) and unified_a64.h. */
#ifndef A64_IPC_SRC_PACK
#include <stdint.h>
#define A64_IPC_SRC_DOM_MASK       0xfffULL
#define A64_IPC_SRC_GEN_SHIFT      12U
#define A64_IPC_SRC_PACK(dom, gen) \
  ((((uint64_t)(dom)) & A64_IPC_SRC_DOM_MASK) | (((uint64_t)(gen)) << A64_IPC_SRC_GEN_SHIFT))
#define A64_IPC_SRC_DOM(w)         ((uint32_t)(((uint64_t)(w)) & A64_IPC_SRC_DOM_MASK))
#define A64_IPC_SRC_GEN(w)         (((uint64_t)(w)) >> A64_IPC_SRC_GEN_SHIFT)
#define A64_IPC_MSG_IS_REPLY       (1ULL << 62)
#endif

#ifndef A64_U_HEAP_LO
#define A64_U_HEAP_LO              0x0000000000500000ULL
#define A64_U_HEAP_HI              0x00000000005ff000ULL
#endif

#ifndef A64_REGION3_MIN_LBA
#define A64_REGION3_MIN_LBA        1026U
#endif

#ifndef A64_IPC_ABI_ONLY
#ifndef ALIEN_OS_USER_A64_RT_H
#define ALIEN_OS_USER_A64_RT_H

#include <stdint.h>
#include <stddef.h>

#define A64_AOSKBLK1_SECTOR_BYTES  4096U

static inline void *u_memset(void *dst, int c, size_t n) {
  uint8_t *d = (uint8_t *)dst;
  uint8_t v = (uint8_t)c;
  for (size_t i = 0U; i < n; i++) {
    d[i] = v;
  }
  return dst;
}

#ifdef A64_USER_UNIT_TEST
extern int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                                 uint64_t a3, uint64_t a4, uint64_t a5,
                                 uint64_t *out_x1, uint64_t *out_x2);

static inline int64_t a64_svc6_x2(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                                  uint64_t a3, uint64_t a4, uint64_t a5,
                                  uint64_t *out_x1, uint64_t *out_x2) {
  return a64_unit_svc_hook(nr, a0, a1, a2, a3, a4, a5, out_x1, out_x2);
}
#else
static inline int64_t a64_svc6_x2(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                                  uint64_t a3, uint64_t a4, uint64_t a5,
                                  uint64_t *out_x1, uint64_t *out_x2) {
  register uint64_t x0 __asm__("x0") = a0;
  register uint64_t x1 __asm__("x1") = a1;
  register uint64_t x2 __asm__("x2") = a2;
  register uint64_t x3 __asm__("x3") = a3;
  register uint64_t x4 __asm__("x4") = a4;
  register uint64_t x5 __asm__("x5") = a5;
  register uint64_t x8 __asm__("x8") = nr;
  __asm__ volatile(
    "svc #0"
    : "+r"(x0), "+r"(x1), "+r"(x2), "+r"(x3), "+r"(x4), "+r"(x5), "+r"(x8)
    :
    : "x6", "x7", "x9", "x10", "x11", "x12", "x13", "x14", "x15", "x16", "x17", "x18", "memory"
  );
  if (out_x1 != NULL) {
    *out_x1 = x1;
  }
  if (out_x2 != NULL) {
    *out_x2 = x2;
  }
  return (int64_t)x0;
}
#endif

static inline void u_cpu_yield(void) {
#if !defined(A64_USER_UNIT_TEST) && defined(__aarch64__)
  __asm__ volatile("yield" ::: "memory");
#endif
}

#endif
#endif /* !A64_IPC_ABI_ONLY */
