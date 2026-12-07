/* AlienOS unified Layer-0 syscall ABI (x86-64). Stable contract shared by the unified_x64 kernel, its Ring-3
 * test programs and the `--target x86-64-alienos` PAL (Track #2).
 *
 * Calling convention: SYSCALL with RAX = number, arguments in RDI, RSI, RDX, R10, R8, R9; RCX and R11 are
 * clobbered. RAX returns a non-negative result or a negative AOS_E* error. IPC receive also returns the sender
 * in RDX and the moved-page address (0 when none) in R8. All capability arguments are CapTable slot indices.
 * At entry a domain gets RDI/RSI/RDX = spawn arguments, R9 = AOS_HW_* feature bits and RSP = U_STACK_TOP. */
#ifndef ALIENOS_UNIFIED_ABI_H
#define ALIENOS_UNIFIED_ABI_H

/* ---- Syscall numbers 0..19 ---- */
#define SYS_MEM_ALLOC_PAGES 0  /* (va, npages) map zeroed RW/NX frames in [U_HEAP, U_HEAP_END) -> npages */
#define SYS_MEM_UNMAP 1        /* (va, npages) unmap heap or received U_MOVE pages -> npages (EBUSY: undelivered) */
#define SYS_DMA_ALLOC_PINNED 2 /* (dma_cap, va) map one pinned DMA-aperture frame in [U_DMA, U_DMA_END) -> 0 */
#define SYS_CAP_DERIVE 3       /* (src_slot, dst_slot, rights_mask) attenuated copy (needs GRANT) -> rights */
#define SYS_CAP_REVOKE 4       /* (slot) drop the slot; as object owner bump the epoch (revoke-all) -> 0 */
#define SYS_CAP_INSPECT 5      /* (slot) -> (object_id << 32) | rights */
#define SYS_IPC_SEND_MOVE 6    /* (dst_cap, msg, page_va) send a word, optionally moving one heap page -> 0 */
#define SYS_IPC_RECV 7         /* (self_cap) non-blocking -> msg (RDX = sender, R8 = moved page VA) */
#define SYS_IPC_WAIT 8         /* (self_cap) blocking receive, same results as SYS_IPC_RECV */
#define SYS_DOMAIN_SPAWN 9     /* (spawn_cap, image_index, cap_mask) spawn from the in-memory image table -> dom */
#define SYS_DOMAIN_KILL 10     /* (dom_cap) kill the domain named by a capability holding AOS_R_KILL -> 0 */
#define SYS_IRQ_REGISTER 11    /* (irq_cap) bind the device IRQ to the caller and unmask it -> 0 */
#define SYS_IRQ_ACK 12         /* (irq_cap) acknowledge: unmask the IOAPIC pin again -> 0 */
#define SYS_CLOCK_NS 13        /* () monotonic nanoseconds since boot */
#define SYS_YIELD 14           /* () give up the rest of the quantum -> 0 */
#define SYS_CONSOLE_WRITE 15   /* (console_cap, va, len <= 256) -> len */
#define SYS_EXIT 16            /* (code) never returns */
#define SYS_IRQ_WAIT 17        /* (irq_cap) block until an interrupt is pending -> pending count consumed */
#define SYS_DOMAIN_SPAWN_ELF 18 /* (spawn_cap, sector, byte_len, cap_mask) load an ELF64 from VirtIO-Blk -> dom */
#define SYS_BLK_IO 19          /* (dev_cap, op, arg, va) VirtIO block or net I/O on a pinned DMA page */
#define SYS_COUNT 20

/* ---- SYS_BLK_IO operations (the capability's object selects the block or net device) ---- */
#define BLK_OP_READ 0     /* arg = sector: read 4 KiB into the pinned page at va (asynchronous) */
#define BLK_OP_WRITE 1    /* arg = sector: write 4 KiB from the pinned page at va (asynchronous) */
#define BLK_OP_STATUS 2   /* -> 1 done, AOS_EAGAIN pending, AOS_EIO device error */
#define NET_OP_RX_POST 3  /* arg = buffer bytes (1526..4096): post the pinned page as the receive buffer */
#define NET_OP_TX 4       /* arg = bytes (26..1526: 12-byte virtio_net_hdr + frame): transmit the pinned page */
#define NET_OP_RX_POLL 5  /* -> received bytes (header + frame) or AOS_EAGAIN */

/* ---- Errors ---- */
#define AOS_EPERM -1
#define AOS_EAGAIN -11
#define AOS_ENOMEM -12
#define AOS_EFAULT -14
#define AOS_EBUSY -16
#define AOS_EINVAL -22
#define AOS_ENOSYS -38
#define AOS_ENOEXEC -8
#define AOS_EIO -5
#define AOS_ERR_MOVED -116 /* linear page already moved away (tombstone) */

/* ---- Capability rights (CapSlot.rights) ---- */
#define AOS_R_USE 1
#define AOS_R_WRITE 2
#define AOS_R_SEND 4
#define AOS_R_RECV 8
#define AOS_R_KILL 16
#define AOS_R_GRANT 32

/* ---- Well-known CapTable slots (cap_mask bit k grants slot k at spawn) ---- */
#define CAP_CONSOLE 0
#define CAP_SPAWN 1
#define CAP_BLK 2
#define CAP_NET 3
#define CAP_IRQ_BLK 4
#define CAP_IRQ_NET 5
#define CAP_DMA 6
#define CAP_SHARED 7
#define CAP_SELF 8   /* own endpoint: RECV */
#define CAP_PARENT 9 /* parent (or shell-chosen peer) endpoint: SEND */
#define CAP_CHILD 10 /* last spawned child: SEND | KILL */
#define CAP_SLOTS 16

/* ---- Feature bits passed in R9 at entry ---- */
#define AOS_HW_AVX 1
#define AOS_HW_XSAVE 2

/* ---- User address window: one 2 MiB leaf page table at 1 GiB ---- */
#define U_LO 0x40000000ull
#define U_ELF_HI 0x40100000ull    /* PT_LOAD segments must lie in [U_LO, U_ELF_HI) */
#define U_CTRL 0x40080000ull      /* first data page of the test programs (counters, results) */
#define U_HEAP 0x40100000ull
#define U_HEAP_END 0x40180000ull
#define U_MOVE 0x40180000ull      /* moved IPC pages arrive in 16 slots here */
#define U_MOVE_END 0x40190000ull
#define U_DMA 0x40190000ull
#define U_DMA_END 0x401a0000ull
#define U_SHARED 0x401a0000ull    /* the shootdown probe page */
#define U_STACK_LO 0x401fc000ull  /* 16 KiB zeroed stack */
#define U_STACK_TOP 0x40200000ull
#define U_HI 0x40200000ull

#endif
