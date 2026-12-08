/* AlienOS unified x86-64 guest layout shared by the kernel, its Alien-S leaves (kernel_emit.aln K- constants)
 * and the kvm_unified VMM: guest-physical map, devices, scheduler table, shootdown mailbox and trap frame. */
#ifndef ALIENOS_UNIFIED_H
#define ALIENOS_UNIFIED_H

/* ---- Guest physical map (identity-mapped by the kernel) ---- */
#define G_RAM_SIZE 0x4000000ull   /* 64 MiB */
#define G_AP_TRAMP 0x8000ull      /* SIPI vector 0x08 */
#define G_PVH_INFO 0x6000ull
#define G_PVH_MEMMAP 0x6040ull
#define G_PVH_CMDLINE 0x6100ull
#define G_PVH_END 0x7000ull
#define G_POOL 0x1000000ull       /* 4096 frames for page tables and user pages */
#define G_POOL_FRAMES 4096u
#define G_DMA 0x2000000ull        /* the only range either VirtIO device may touch */
#define G_DMA_LEN 0x400000ull
#define G_DMA_BLKQ (G_DMA + 0x0000ull)   /* 1 KiB virtqueue regions */
#define G_DMA_NETRX (G_DMA + 0x0400ull)
#define G_DMA_NETTX (G_DMA + 0x0800ull)
#define G_DMA_GPUQ (G_DMA + 0x0c00ull)
#define G_DMA_INPQ (G_DMA + 0x1000ull)
#define G_DMA_GPU_CMD (G_DMA + 0x1400ull)
#define G_DMA_GPU_RESP (G_DMA + 0x1800ull)
#define G_DMA_INP_EVT (G_DMA + 0x1c00ull)
#define G_DMA_STAGE (G_DMA + 0x10000ull) /* kernel ELF staging buffer */
#define G_DMA_STAGE_LEN 0x40000ull
#define G_DMA_GPU_FB (G_DMA + 0x50000ull)  /* 320x200x4 = 256,000 B client/scanout FB */
#define G_DMA_GPU_OVL (G_DMA + 0x90000ull) /* 320x32x4 = 40,960 B kernel trusted overlay band */
#define G_DMA_USER (G_DMA + 0x100000ull) /* pinned frames handed to domains */
#define G_DMA_USER_FRAMES 768u
#define G_VNET_MMIO 0xd0000000ull
#define G_VBLK_MMIO 0xd0001000ull
#define G_VGPU_MMIO 0xd0002000ull
#define G_VINP_MMIO 0xd0003000ull
#define G_VDEV_MMIO_SIZE 0x200ull
#define G_IOAPIC 0xfec00000ull
#define G_LAPIC 0xfee00000ull
#define G_SHUTDOWN_PORT 0x604
#define G_SHUTDOWN_NMI 0x2002
#define GSI_BLK 16
#define GSI_NET 17
#define GSI_GPU 18
#define GSI_INP 19

#define MAX_CPUS 4
#define VEC_TIMER 0x30
#define VEC_SHOOT 0x40
#define VEC_KICK 0x41
#define VEC_BLK 0x50
#define VEC_NET 0x51
#define VEC_GPU 0x52
#define VEC_INP 0x53
#define VEC_SYSCALL 0x80 /* pseudo vector recorded in SYSCALL frames */
#define VEC_SPURIOUS 0xff

/* ---- VirtIO-GPU 2D (320x200 ARGB8888, rows 168..199 reserved for kernel trusted overlay) ---- */
#define VGPU_W 320u
#define VGPU_H 200u
#define VGPU_CLIENT_H 168u
#define VGPU_OVL_H (VGPU_H - VGPU_CLIENT_H)
#define VGPU_RES_CLIENT 1u
#define VGPU_RES_OVERLAY 2u
#define VGPU_CMD_GET_DISPLAY_INFO 0x0100u
#define VGPU_CMD_RESOURCE_CREATE_2D 0x0101u
#define VGPU_CMD_SET_SCANOUT 0x0103u
#define VGPU_CMD_RESOURCE_FLUSH 0x0104u
#define VGPU_CMD_TRANSFER_TO_HOST_2D 0x0105u
#define VGPU_CMD_RESOURCE_ATTACH_BACKING 0x0106u
#define VGPU_RESP_OK_NODATA 0x1100u
#define VGPU_RESP_OK_DISPLAY_INFO 0x1101u
#define VGPU_RESP_ERR_INVALID_PARAMETER 0x1203u
#define VGPU_FMT_B8G8R8A8_UNORM 1u

/* ---- 32-slot capability flags (virtio_gpu_input.aln) ---- */
#define CAP32_LEN 1024
#define CAP32_FLAG_LIVE 1u
#define CAP32_FLAG_ONESHOT 2u

/* ---- Virtqueue region (kernel_emit.aln vq_* leaves): 8 entries per queue ---- */
#define VQ_N 8
#define VQ_LEN 1024
#define VQ_DESC 0
#define VQ_AVAIL 128
#define VQ_USED 256
#define VQ_LAST 512
#define VQ_BLK_HDR 768
#define VQ_BLK_STATUS 784

/* ---- virtio-mmio v2 registers ---- */
#define VM_MAGIC 0x000
#define VM_VERSION 0x004
#define VM_DEVICE_ID 0x008
#define VM_VENDOR_ID 0x00c
#define VM_DEV_FEAT 0x010
#define VM_DEV_FEAT_SEL 0x014
#define VM_DRV_FEAT 0x020
#define VM_DRV_FEAT_SEL 0x024
#define VM_QUEUE_SEL 0x030
#define VM_QUEUE_NUM_MAX 0x034
#define VM_QUEUE_NUM 0x038
#define VM_QUEUE_READY 0x044
#define VM_QUEUE_NOTIFY 0x050
#define VM_INT_STATUS 0x060
#define VM_INT_ACK 0x064
#define VM_STATUS 0x070
#define VM_QUEUE_DESC 0x080
#define VM_QUEUE_DRIVER 0x090
#define VM_QUEUE_DEVICE 0x0a0
#define VM_CONFIG_GEN 0x0fc
#define VM_CONFIG 0x100
#define VIRTIO_NET_HDR_SIZE 12

/* ---- Scheduler table (sched_* leaves shared with smp_net_x64/net_emit.aln) ---- */
#define ST_LEN 8192
#define ST_ND 16
#define ST_DOM(d) ((d) * 256)
#define ST_CPU(c) (4096 + (c) * 256)
#define ST_STOP 6144
#define D_STATE 0
#define D_AFF 4
#define D_CPU 8
#define D_KIND 12
#define D_RUNS 16
#define D_PREEMPT 24
#define D_MIGR 32
#define D_CR3 40
#define D_FVEC 48
#define D_FCPU 52
#define D_FCR2 56
#define D_FRIP 64
#define D_FERR 72
#define D_CTX 80
#define P_CUR 0
#define P_LAST 8
#define P_TICKS 16
#define P_SWITCH 24
#define P_IDLE 32
#define P_CR2 40
#define P_CTX 80
#define DS_FREE 0
#define DS_RUNNABLE 1
#define DS_RUNNING 2
#define DS_FAULTED 3
#define DS_BLOCKED 4
#define DS_DEAD 5

/* ---- Trap frame: 22 quadwords (r15..rax, vector, error, rip, cs, rflags, rsp, ss) ---- */
#define CTX_BYTES 176
#define F_R15 0
#define F_R14 1
#define F_R13 2
#define F_R12 3
#define F_R11 4
#define F_R10 5
#define F_R9 6
#define F_R8 7
#define F_RBP 8
#define F_RDI 9
#define F_RSI 10
#define F_RDX 11
#define F_RCX 12
#define F_RBX 13
#define F_RAX 14
#define F_VEC 15
#define F_ERR 16
#define F_RIP 17
#define F_CS 18
#define F_RFLAGS 19
#define F_RSP 20
#define F_SS 21

/* ---- Shootdown mailbox ---- */
#define MBOX_LEN 512
#define MB_SEQ 0
#define MB_VA 8
#define MB_APIC 16
#define MB_OTHERS 24
#define MB_ACK(c) (64 + (c) * 64)

/* ---- Selectors (SYSCALL/SYSRET layout: STAR = 0x23 << 48 | 0x18 << 32) ---- */
#define KSEL_CODE 0x18
#define KSEL_DATA 0x20
#define USEL_DATA 0x2b
#define USEL_CODE 0x33
#define TSS_SEL 0x38

/* ---- Wire identities used by the net echo test ---- */
#define GUEST_MAC_BYTES 0x52, 0x54, 0x00, 0x12, 0x34, 0x56
#define HOST_MAC_BYTES 0x02, 0x00, 0x00, 0x00, 0x00, 0x02
#define NET_TEST_ETHERTYPE 0x88b5

#endif
