/* AlienOS unified x86-64 kernel: Ring-3 domain tables, frame ownership arrays, and ABI locks.
 * Static ELF64 loader, frame/DMA pools, per-domain CR3 address spaces, moved-page IPC, and
 * Layer-0 SYSCALL trampoline emit from Pure-Alien x64_kdom_emit.aln around MIR-verified Typed
 * Alien-S leaves (kernel_emit.aln + capstone_kcore{,2,3,4,5,6,7}_leaves.aln). */
#include "kernel.h"

struct dom doms[ST_ND];
u8 objs[OBJS_LEN] __attribute__((aligned(64))),
    caps_all[ST_ND * CAPS_DOM] __attribute__((aligned(64)));
u8 frame_owner[G_POOL_FRAMES], dma_owner[G_DMA_USER_FRAMES];
volatile u32 frame_lock;

_Static_assert(
    U_LO == 0x40000000ull && G_POOL == 0x1000000ull && G_DMA_USER == 0x2044000ull &&
        sizeof(struct dom) == 1256 && offsetof(struct dom, pml4) == 0 &&
        offsetof(struct dom, cr3) == 32 && offsetof(struct dom, used) == 72 &&
        offsetof(struct dom, move_slots) == 108 && offsetof(struct dom, pages) == 152 &&
        offsetof(struct dom, dom_id) == 368 && offsetof(struct dom, svc_ready) == 392 &&
        offsetof(struct dom, dom_gen) == 400 && offsetof(struct dom, ring32) == 456 &&
        offsetof(struct dom, move_pa) == 984 && offsetof(struct dom, move_slot_state) == 1112 &&
        offsetof(struct dom, move_slot_owner_gen) == 1128 && offsetof(struct percpu, cr3) == 40,
    "ELF/pool/struct dom/percpu ABI mismatch with capstone_kcore{,2,3,4,5,6,7}_leaves.aln");
