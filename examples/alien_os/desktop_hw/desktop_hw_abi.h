/* examples/alien_os/desktop_hw/desktop_hw_abi.h -- Bare-metal 1280x800 KVM desktop ABI
 * (VMM/TPM/VirtIO/Scenario constants live in Pure Alien & Typed Alien-S; only live C boundary constants remain). */
#ifndef DESKTOP_HW_ABI_H
#define DESKTOP_HW_ABI_H

#include <stdint.h>

/* Guest physical memory layout (32 MiB 64-bit long mode with Ring-0/Ring-3 CR3 isolation). */
#define DHW_RAM_SIZE       (32u * 1024u * 1024u)
#define DHW_BOOTINFO_GPA   0x00008000ull
#define DHW_PML4_GPA       0x00010000ull
#define DHW_PDPT_GPA       0x00011000ull
#define DHW_PD_GPA         0x00012000ull
#define DHW_STACK_TOP_GPA  0x00080000ull
#define DHW_APP_STACK_VA   0x00500000ull /* Per-domain Ring-3 app stack VA (64 KiB, PTE_U | PTE_W | PTE_NX) */
#define DHW_APP_STACK_SIZE 0x00010000ull
#define DHW_APP_SURF_VA    0x00600000ull /* Per-domain Ring-3 off-screen RGBA surface VA (4 MiB) */
#define DHW_APP_SURF_SIZE  0x00400000ull
#define DHW_MAX_DOM_SLOTS  2u
#define DHW_DOM0_STACK_GPA 0x00500000ull /* Slot 0 (dom=6 AlienPic) physical stack (64 KiB) */
#define DHW_DOM0_SURF_GPA  0x00600000ull /* Slot 0 (dom=6 AlienPic) physical surface (4 MiB) */
#define DHW_DOM1_STACK_GPA 0x00A10000ull /* Slot 1 (dom=4 secondary) physical stack (64 KiB, 64 KiB guard) */
#define DHW_DOM1_SURF_GPA  0x00B00000ull /* Slot 1 (dom=4 secondary) physical surface (4 MiB, < FB) */
#define DHW_FB_GPA         0x01000000ull /* Scanout FB (supervisor-only / unmapped in Ring-3 CR3) */

/* Canonical 1280x800 T3-HW scanout geometry (RGBA8 in guest RAM: 4,096,000 B). */
#define DHW_SCREEN_W       1280u
#define DHW_SCREEN_H       800u
#define DHW_STRIP_H        40u
#define DHW_FB_BYTES       (DHW_SCREEN_W * DHW_SCREEN_H * 4u)

/* I/O ports handled by VMM via KVM_EXIT_IO. */
#define DHW_COM1_PORT      0x3F8u
#define DHW_SHUTDOWN_PORT  0x604u
#define DHW_SHUTDOWN_VAL   0x2000u

/* MMIO device apertures outside guest RAM (handled via KVM_EXIT_MMIO, Ring-0 only). */
#define DHW_GPU_MMIO_BASE  0xD0002000ull
#define DHW_INP_MMIO_BASE  0xD0003000ull
#define DHW_KS_MMIO_BASE   0xD0004000ull
#define DHW_BLK_MMIO_BASE  0xD0005000ull
#define DHW_GPU_REG_FLUSH_TAG 0x1Cu
#define DHW_TAG_UNLOCKED_D    5u

/* Local APIC MMIO aperture (Ring-0 only, mapped in k_pml4, NEVER mapped in u_pml4). */
#define DHW_LAPIC_BASE      0xFEE00000ull
#define DHW_LAPIC_TPR       0x080u
#define DHW_LAPIC_SVR       0x0F0u
#define DHW_LAPIC_IRR_VEC32 0x210u /* bit 0 = vector 0x20 */
#define DHW_LAPIC_LVT_TIMER 0x320u
#define DHW_LAPIC_TICR      0x380u
#define DHW_LAPIC_TDCR      0x3E0u
#define DHW_VEC_PREEMPT     0x20u  /* DPL=0 LAPIC one-shot preemption vector */
#define DHW_VEC_SPURIOUS    0xFFu

/* PC Client PTP TPM 2.0 CRB MMIO registers used by C CRB MMIO transport. */
#define DHW_TPM_CRB_BASE         0xFED40000ull
#define DHW_TPM_LOC_STATE_0      0x00u
#define DHW_TPM_LOC_CTRL_0       0x08u
#define DHW_TPM_CRB_CTRL_REQ_0   0x40u
#define DHW_TPM_CRB_CTRL_STS_0   0x44u
#define DHW_TPM_CRB_CTRL_START_0 0x4Cu
#define DHW_TPM_CRB_DATA_BUF     0x80u
#define DHW_TPM_RC_SUCCESS       0x00000000u
#define DHW_TPM_RC_FAILURE       0x00000101u
#define DHW_TPM_RC_COMMAND_SIZE  0x00000142u
#define DHW_TPM_RC_LOCALITY      0x00000907u

/* VirtIO-Blk MMIO registers used by C DMA sector I/O shim. */
#define DHW_BLK_REG_CAPACITY 0x10u
#define DHW_BLK_REG_SECTOR   0x14u
#define DHW_BLK_REG_BUF_GPA  0x18u
#define DHW_BLK_REG_CMD      0x1Cu
#define DHW_BLK_REG_STATUS   0x20u
#define DHW_BLK_SECTOR_SIZE  512u
#define DHW_BLK_CMD_READ     1u
#define DHW_BLK_CMD_WRITE    2u
#define DHW_BLK_CMD_FLUSH    3u
#define DHW_BLK_ST_OK        0u

/* Ring-3 -> Ring-0 TCB syscalls (INT 0x80), #PF error bits, and BootInfo header. */
#define DHW_SYS_UI_COMMIT  1u
#define DHW_SYS_APP_EXIT   2u
#define DHW_PF_USER        4u
#define DHW_BOOTINFO_MAGIC 0x414F4857u /* "AOHW" */

typedef struct {
    uint32_t magic;
    uint32_t scenario;
    uint32_t quiet_window_ms;
    uint32_t sealed_wctr;       /* >0: cold-restart rollback check against persisted TPM 2.0 NV */
    uint32_t blk_op;            /* Scenario H sub-operation (DHW_BLK_OP_*) */
    uint32_t interactive_flags; /* Scenario I flags (DHW_IFLAG_*) */
} DhwBootInfo;

#endif /* DESKTOP_HW_ABI_H */
