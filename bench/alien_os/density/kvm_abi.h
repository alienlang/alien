#ifndef ALIEN_OS_K4_ABI_H
#define ALIEN_OS_K4_ABI_H

/* Memory layout shared by the Linux launcher and the freestanding guest. */
#define K4_PAGE       4096
#define K4_RAM        (32 * 1024 * 1024)
#define K4_SHARED     0x1000
#define K4_PML4       0x2000
#define K4_PDPT       0x3000
#define K4_PD         0x4000
#define K4_GDT        0x5000
#define K4_DOMAIN_ROOTS 0x6000
#define K4_ENTRY      0x10000
#define K4_USER_CODE_PAGE 0x11000 /* fixed by kvm_guest.ld */
#define K4_SAMPLES    0x200000
#define K4_RESPONSES  0x280000
#define K4_STACK_BYTES 0x10000
#define K4_IRQ_TOP    0x3e0000
#define K4_STACK_TOP  0x400000
#define K4_FIRST_FREE 0x410000
#define K4_CR3_LOADS_OFFSET 64

#define K4_PORT       0xe9
#define K4_READY      1
#define K4_DONE       2
#define K4_FAIL       3
#define K4_WARM_DONE  4
#define K4_NRPC       50000
#define K4_NDOMAIN    1000
#define K4_NFAULT     100
#define K4_DOMAIN_PAGES 6

#ifndef __ASSEMBLER__
#include <stddef.h>
#include <stdint.h>

#define K4_USER_BASE (UINT64_C(1) << 39)

enum { K4_PROBE, K4_DENSITY, K4_RPC, K4_STORM };

struct k4_shared {
    uint64_t mode, error, detail, allocated_kib;
    uint64_t elapsed_cycles, checksum, recovered, healthy;
    uint64_t cr3_domain_loads;
};
_Static_assert(offsetof(struct k4_shared, cr3_domain_loads) == K4_CR3_LOADS_OFFSET, "CR3 count assembly ABI");
_Static_assert(K4_SHARED + sizeof(struct k4_shared) <= K4_PML4, "shared page fits");
_Static_assert(K4_DOMAIN_ROOTS + K4_NDOMAIN * sizeof(uint64_t) <= K4_ENTRY, "root manifest fits");
_Static_assert(K4_SAMPLES + K4_NRPC * sizeof(uint64_t) <= K4_RESPONSES, "RPC buffers do not overlap");
_Static_assert(K4_RESPONSES + K4_NRPC * sizeof(uint64_t) + K4_STACK_BYTES <= K4_IRQ_TOP - K4_STACK_BYTES,
               "IRQ stack stays 64 KiB beyond RPC buffers");
_Static_assert(K4_IRQ_TOP + K4_STACK_BYTES <= K4_STACK_TOP - K4_STACK_BYTES,
               "stack windows have a 64 KiB gap");
_Static_assert(K4_STACK_TOP + K4_STACK_BYTES <= K4_FIRST_FREE, "supervisor stack stays clear of heap");
#endif
#endif
