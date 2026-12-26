/* Wasm32 staging arena for the Pure-Alien format/plan harness (rt_format_wasm.aln). */
#include <stddef.h>
#include <stdint.h>

#include "ampk_internal.h"

/* The prefix, TENSORS, PLAN and MEMPLAN bytes, then the two structs the validators store with their own types. */
typedef struct { _Alignas(16) uint8_t sec[7390768]; ampk_prefix_info pi; ampk_diag diag; } fh_arena;
_Static_assert(offsetof(fh_arena, pi) == 7390768u && offsetof(fh_arena, diag) == 7391344u, "fh_arena slices");
static fh_arena g_fh_wasm_arena;
void *fh_wasm_arena(void);
void *fh_wasm_arena(void) { return &g_fh_wasm_arena; }
