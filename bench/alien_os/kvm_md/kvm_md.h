/* AlienOS multi-domain /dev/kvm microkernel benchmark: guest layout shared by the VMM (C), the Ring-0
 * entry stubs (kvm_md_stubs.S), the bare-metal C kernel twin and, by value, the Typed Alien-S kernel
 * (kvm_md_kernels.aln). Guest physical == kernel virtual (identity map, 2 MiB global supervisor pages);
 * every domain owns a private PML4/PDPT/PD/PT for its Ring-3 window at 1 GiB (4 KiB user pages).
 * Hot kernel objects use distinct low-12-bit offsets so no store->load pair 4K-aliases. */
#ifndef KVM_MD_H
#define KVM_MD_H

#define G_MEM_SIZE 0x4000000 /* 64 MiB guest RAM */

/* Paging, descriptor tables and per-CPU blocks (one page each unless noted). */
#define G_PML4_BOOT 0x1000
#define G_PDPT_BOOT 0x2000
#define G_KPD 0x3000  /* shared kernel PD: 32 x 2 MiB identity pages, supervisor, global */
#define G_HIPD 0x4000 /* shared PD for 3..4 GiB: virtio-mmio window and the xAPIC page (UC) */
#define G_GDT0 0x5000
#define G_GDT1 0x5800
#define G_IDT0 0x6000
#define G_IDT1 0x7000
#define G_TSS0 0x8000
#define G_TSS1 0x8800
#define G_PCPU0 0x9100
#define G_PCPU1 0xA100
#define G_KTAB_A 0xB600  /* per-domain syscall descriptor tables (16 x 64 B) */
#define G_KTAB_B 0xBA00
#define G_KTAB_A2 0xBE00 /* domain A's second thread (vCPU 1) */
#define G_TCB_A 0xC200
#define G_TCB_B 0xC400
#define G_TCB_A2 0xC600
#define G_XDESC 0xCC00 /* receive-continuation, fault and IRQ descriptors (64 B each) */
#define G_KSTATE 0x10000
#define G_KSTACK0 0x1f0000 /* top of the vCPU 0 kernel stack (also TSS0.RSP0) */
#define G_KSTACK1 0x2f0000
#define G_IMG_LO 0x400000 /* the VMM executable (-no-pie) is mapped at its host addresses */
#define G_IMG_HI 0x800000
#define G_AOS 0x800000 /* Typed Alien-S kernel image */
#define G_AOS_HI 0xc00000
#define G_POOL 0x2000000 /* physical frame pool: 8192 x 4 KiB, tracked by the kernel bitmap */
#define POOL_FRAMES 8192

/* Per-domain paging structures. */
#define G_DOM_A 0x20000 /* PML4 +0, PDPT +0x1000, PD +0x2000, PT +0x3000 */
#define G_DOM_B 0x24000
#define G_META_B 0x28000 /* domain B image record, directly after B's PT (one 8 KiB domain object) */

/* Kernel state block (G_KSTATE + offset). */
#define KS_CAPS_A 0x0000 /* 8 x 32 B CapSlot */
#define KS_CAPS_B 0x0400
#define KS_EP_AB 0x0800 /* endpoint: EpHdr 16 B + IpcRingHdr 16 B + 8 x 24 B IpcDesc */
#define KS_EP_BA 0x0c00
#define KS_BM 0x1000 /* frame bitmap, 1 KiB */
#define KS_MBOX 0x2000 /* SMP shootdown mailbox */
#define KS_CHAN 0x3000 /* SMP request ring (+0) and reply ring (+0x200) */
#define KS_SIZE 0x4000
#define LEN_CAPS 256
#define LEN_EP 232   /* ring, epoch header, then private receive result */
#define EP_RESULT 224
#define CH_RESULT 264 /* per-ring consumer result, separate from dequeue status */
#define LEN_B_RESP_CTX (KS_EP_BA - KS_CAPS_B + LEN_EP)
#define CAP0_A 0x100000000 /* generation 1, slot 0 */
#define LEN_BM 1024
#define LEN_MBOX 256
#define LEN_CHAN 1024

/* Virtio-mmio block device and its queue memory. */
#define G_VIRTIO 0xd0000000ULL
#define G_VQ 0x30000
#define LEN_VQ 0x4000
#define LEN_VIRTIO 0x200
#define G_LAPIC 0xfee00000ULL
/* Virtio queue memory layout (offsets in the vq slice): driver rings, the driver's private avail index
 * and queue GPA, then the request header, status byte and the write and read sector buffers. */
#define VQ_DESC 0
#define VQ_AVAIL 128
#define VQ_USED 256
#define VQ_AI 512
#define VQ_PA 520
#define VQ_HDR 1024
#define VQ_STATUS 1040
#define VQ_WBUF 4096
#define VQ_RBUF 4608

/* Ring-3 window (per-domain PT index = (va >> 12) & 511). */
#define U_BASE 0x40000000
#define U_CODE 0x40000000   /* 2 code pages, R-X, shared read-only image frames */
#define U_STACK 0x40010000  /* PT 16 (A2 uses PT 18) */
#define U_DATA 0x40020000   /* PT 32: same VA, different frame in every domain */
#define U_SECRET 0x40030000 /* PT 48: mapped only in domain B */
#define U_SHOOT 0x40050000  /* PT 80: shootdown target, toggled between two frames */
#define U_QUIT 0x40060000   /* PT 96: read-only flag page polled by the vCPU 1 thread */
#define U_DEMAND 0x40100000 /* PT 256..319: demand-paging window, unmapped at start */
#define U_DEMAND_PAGES 64

/* PTE bits (software bit 9 marks a frame the domain owns and must return on teardown). */
#define PTE_P 1
#define PTE_W 2
#define PTE_U 4
#define PTE_PWT 8
#define PTE_PCD 16
#define PTE_A 0x20
#define PTE_D 0x40
#define PTE_PS 0x80
#define PTE_G 0x100
#define PTE_OWN 0x200
#define PTE_NX 0x8000000000000000ULL

/* Descriptor (64 B): handler, flags, then six ABI words. FLAG_USER replaces w0/w1 by the caller's
 * two arguments (rdi/rsi, or cr2/error for a fault). The kind selects the stub's continuation. */
#define D_FN 0
#define D_KIND 8
#define D_W0 16
#define D_W1 24
#define D_W2 32
#define D_W3 40
#define D_W4 48
#define D_W5 56
#define KIND_USER 0x100 /* flag: w0/w1 come from the caller */
#define K_RET 1         /* return rax to the caller */
#define K_SWITCH 2      /* rax >= 0: switch to the target TCB (w-word aux in the TCB), deliver */
#define K_INVLPG_ARG 3  /* rax >= 0: invlpg the caller's a0 */
#define K_INVLPG_FIX 4  /* invlpg the fixed VA in the descriptor's extra word */
#define K_EXIT 5
#define K_PF 6      /* fault: rax is a reserved frame to zero and publish, or a negative error */
#define K_RESPAWN 7 /* fault: rax is the generation after preparing the replacement domain */
#define K_BP_SKIP 8 /* fault floor: return from int3 (#BP) with iretq */
#define K_SMP_REPLY 9 /* return status in rdx, and the reply in rax on success */

/* TCB (user context saved on every kernel entry, plus scheduling and policy words). */
#define T_RSP 0x00
#define T_RIP 0x08
#define T_RFL 0x10
#define T_RBX 0x18
#define T_RBP 0x20
#define T_R12 0x28
#define T_R13 0x30
#define T_R14 0x38
#define T_R15 0x40
#define T_CR3 0x48
#define T_KTAB 0x50
#define T_RECV 0x58  /* descriptor run when an IPC switches to this TCB (its pending receive) */
#define T_FAULT 0x60 /* descriptor run on a Ring-3 #PF/#GP/#UD of this TCB */
#define T_PEER 0x68  /* TCB resumed after a K_RESPAWN of this TCB */
#define T_PCID 0x70
#define T_ERIP 0x78 /* entry rip/rsp a respawn restores */
#define T_ERSP 0x80
#define T_SWTCB 0x88 /* target TCB of this domain's IPC send */
#define T_CAP0 0x90  /* current boot send handle, supplied in rsi on kernel return */
#define TCB_SIZE 0x100

/* Per-CPU block. */
#define PC_CUR 0x00
#define PC_DESC 0x08
#define PC_ARG0 0x10
#define PC_EXC 0x40 /* vector, error, rip, cs, rflags, rsp, cr2, kind */
#define PC_INVPCID 0x80 /* 1 when the guest may use INVPCID */
#define PC_PCIDE 0x88   /* 1 when this run sets CR4.PCIDE */
#define PC_IRQ 0x100    /* per-vector IRQ descriptor pointers: 0x40, 0x41, 0x42 */

/* Syscall numbers (per-domain descriptor table). */
#define SYS_NULL 0
#define SYS_SEND 1
#define SYS_UNMAP 2
#define SYS_BLK 3
#define SYS_BLK_INIT 4
#define SYS_SHOOT 5
#define SYS_SMP_CALL 6
#define SYS_MMIO_FLOOR 7
#define SYS_PROBE_PTE 8 /* TLB probe: retarget U_SHOOT's PTE without INVLPG */
#define SYS_PROBE_INV 9 /* TLB probe: INVLPG U_SHOOT */
#define SYS_PROBE_PTE_A 10 /* TLB probe: restore U_SHOOT's PTE to frame A without INVLPG */
#define SYS_PROBE_VIO 11   /* virtio probe: a hostile Ring-0 driver submits malformed request `rdi` */
#define NSYS 16
#define SYS_EXIT 0x100
#define SYS_ALIEN_TRAP 60 /* rt_prim_oob re-enters the stub from Ring 0 with rax=60, rdi=99 */

/* Exit reasons reported through port 0xf4 (rax at exit). */
#define EXIT_PORT 0xf4
#define X_FATAL 0x1ff  /* exception record in PC_EXC */
#define X_BADRET 0x1fe /* a return to a non-canonical user rip was refused (rcx holds it) */

#define IPI_TLB 0x40
#define IPI_SMP 0x41
#define IPI_TLB_NOINV 0x42 /* negative control: acknowledge without INVLPG */

/* IPC message flags interpreted by the Ring-3 domain B loop. */
#define MSG_CRASH (1ULL << 40)
#define MSG_SECRET (1ULL << 41)
#define MSG_DATA (1ULL << 42)
#define MSG_MASK ((1ULL << 40) - 1)
#define CAP_SEND 1
#define CAP_RECV 2

#endif
