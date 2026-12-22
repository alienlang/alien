/* examples/alien_os/unified_a64/host_test_a64_shim.c -- Compatibility TU (g_mc and ht_addr live in
 * Pure-Alien a64_kcore{,2}_spec.aln; ABI locks live in unified_a64.h & kernel_a64.c). */
#include "unified_a64.h"
typedef int a64_host_shim_ported_t;
