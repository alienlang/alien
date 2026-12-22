/* Private PVH/serial protocol shared by the benchmark VMM and shipped guest. */
#ifndef ALIEN_OS_BOOT_BENCH_PROTOCOL_H
#define ALIEN_OS_BOOT_BENCH_PROTOCOL_H

#include <stdint.h>

#define ALIENFS_DEFER_CMDLINE "alienfs.defer"
/* Do not request packed COM1 on a real UART. */
#define ALIENOS_KVM_BENCH_CMDLINE ALIENFS_DEFER_CMDLINE " alienos.packed-com1"

/* Supervisor-only pages outside PT_LOAD, distinct from the host-written pages. */
#define WARM_GUEST_LOW_GPA UINT64_C(0x7000)
#define WARM_GUEST_HIGH_GPA UINT64_C(0x7fe000)
#define WARM_GUEST_CANARY UINT64_C(0x13579bdf2468ace0)

#endif /* ALIEN_OS_BOOT_BENCH_PROTOCOL_H */
