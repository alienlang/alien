/* examples/alien_os/unified_a64/user_a64_files.c -- EL0 compatibility TU (-DA64_USER_UNIT_TEST);
 * all EL0 services live in Pure-Alien a64_el0_emit.aln & a64_os_user_leaves.aln. */
#include "unified_a64.h"
_Static_assert(A64_PG_SZ == 4096U && A64_U_LO == 0x00400000ULL && A64_U_HI == 0x00600000ULL,
               "EL0 ABI constants must match a64_el0_emit.aln and a64_os_user_leaves.aln");
typedef int a64_el0_files_ported_to_alien_t;
