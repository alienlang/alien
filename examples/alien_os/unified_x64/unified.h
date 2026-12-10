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
#define G_BOOT_INFO 0x6200ull
#define G_BOOT_INFO_FLAG_CAPSTONE 1u
#define G_BOOT_INFO_FLAG_FLOOR 2u
#define G_BOOT_INFO_FLAG_TPM 4u
#define G_BOOT_INFO_FLAG_PQ_STAGE1 8u
#define G_PVH_END 0x7000ull
#define G_POOL 0x1000000ull       /* 4096 frames for page tables and user pages */
#define G_POOL_FRAMES 4096u
#define G_DMA 0x2000000ull        /* four strictly disjoint per-device DMA apertures (0x3D9000 < 0x400000) */
#define G_DMA_LEN 0x400000ull
/* 1. VirtIO-Blk: [+0x000000, +0x344000) */
#define G_DMA_BLK_LO (G_DMA + 0x000000ull)
#define G_DMA_BLK_HI (G_DMA + 0x344000ull)
#define G_DMA_BLKQ (G_DMA + 0x000000ull)     /* 4 KiB virtqueue region */
#define G_DMA_STAGE (G_DMA + 0x001000ull)    /* 256 KiB kernel ELF/boot staging buffer */
#define G_DMA_STAGE_LEN 0x40000ull
#define G_DMA_R3_BOUNCE (G_DMA + 0x041000ull) /* 4 KiB kernel-owned Region-3 DMA write bounce page */
#define G_DMA_USER (G_DMA + 0x044000ull)     /* 3 MiB pinned frames handed to domains (ends +0x344000) */
#define G_DMA_USER_FRAMES 768u
/* 2. VirtIO-Net: [+0x344000, +0x385000) */
#define G_DMA_NET_LO (G_DMA + 0x344000ull)
#define G_DMA_NET_HI (G_DMA + 0x385000ull)
#define G_DMA_NETQ (G_DMA + 0x344000ull)     /* dedicated 4 KiB virtqueue page */
#define G_DMA_NETRX (G_DMA_NETQ + 0x000ull)
#define G_DMA_NETTX (G_DMA_NETQ + 0x400ull)
#define G_DMA_NET_POOL (G_DMA + 0x345000ull) /* 256 KiB kernel-owned NIC pool (64 x 4 KiB, ends +0x385000) */
#define G_DMA_NET_POOL_FRAMES 64u
/* 3. VirtIO-GPU: [+0x385000, +0x3D7000) */
#define G_DMA_GPU_LO (G_DMA + 0x385000ull)
#define G_DMA_GPU_HI (G_DMA + 0x3D7000ull)
#define G_DMA_GPUQ (G_DMA + 0x385000ull)     /* 4 KiB virtqueue region */
#define G_DMA_GPU_CMD (G_DMA + 0x386000ull)  /* 2 KiB command buffer */
#define G_DMA_GPU_RESP (G_DMA + 0x386800ull) /* 2 KiB response buffer */
#define G_DMA_GPU_FB (G_DMA + 0x387000ull)   /* 256 KiB client/scanout FB (ends +0x3C7000) */
#define G_DMA_GPU_OVL (G_DMA + 0x3C7000ull)  /* 64 KiB kernel trusted overlay band (ends +0x3D7000) */
/* 4. VirtIO-Input: [+0x3D7000, +0x3D9000) */
#define G_DMA_INP_LO (G_DMA + 0x3D7000ull)
#define G_DMA_INP_HI (G_DMA + 0x3D9000ull)
#define G_DMA_INPQ (G_DMA + 0x3D7000ull)     /* 4 KiB virtqueue region */
#define G_DMA_INP_EVT (G_DMA + 0x3D8000ull)  /* 4 KiB event buffer (ends +0x3D9000) */
#define G_VNET_MMIO 0xd0000000ull
#define G_VBLK_MMIO 0xd0001000ull
#define G_VGPU_MMIO 0xd0002000ull
#define G_VINP_MMIO 0xd0003000ull
#define G_VDEV_MMIO_SIZE 0x200ull
#define G_FLOOR_MMIO 0xd0004000ull
#define G_FLOOR_MMIO_SIZE 0x100ull
#define G_TPM_CRB_MMIO 0xd0005000ull
#define G_TPM_CRB_SIZE 0x1000ull
#define TPM_LOC_STATE_0 0x00u
#define TPM_LOC_CTRL_0 0x08u
#define TPM_CRB_CTRL_REQ_0 0x40u
#define TPM_CRB_CTRL_STS_0 0x44u
#define TPM_CRB_CTRL_START_0 0x4cu
#define TPM_CRB_CTRL_CMD_SIZE_0 0x58u
#define TPM_CRB_CTRL_CMD_LADDR_0 0x5cu
#define TPM_CRB_CTRL_CMD_HADDR_0 0x60u
#define TPM_CRB_CTRL_RSP_SIZE_0 0x64u
#define TPM_CRB_CTRL_RSP_ADDR_0 0x68u
#define TPM_CRB_DATA_BUFFER_0 0x80u
#define TPM_CRB_DATA_BUFFER_SIZE 3968u
#define FLOOR_REG_MAGIC 0x00u
#define FLOOR_REG_VERSION 0x04u
#define FLOOR_REG_CUR_SVN 0x08u
#define FLOOR_REG_STATUS 0x0cu
#define FLOOR_REG_ADVANCE 0x10u
#define FLOOR_MAGIC_LE 0x46534f41u /* "AOSF" */
#define FLOOR_STATUS_OK 0u
#define FLOOR_STATUS_BUSY 1u
#define FLOOR_STATUS_ERR 2u

#ifndef __ASSEMBLER__
#include <stdint.h>
struct boot_info_cap {
    uint8_t magic[8]; /* "AOSBI1\0\0" */
    uint32_t version; /* 1 */
    uint32_t flags;   /* bit 0 = capstone mode, bit 1 = floor_present */
    uint64_t kernel_size;
    uint8_t kernel_sha256[32];
    uint64_t test_mode;
    uint64_t floor_init_svn;
    uint64_t reserved[2];
};
#endif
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
#define VD_S_NEEDS_RESET 0x40u
#define VIRTIO_BLK_F_FLUSH (1ull << 9)
#define VIRTIO_BLK_T_FLUSH 4u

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
#define DS_DYING 6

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
