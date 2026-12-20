/* examples/alien_os/desktop_hw/desktop_hw_abi.h -- Bare-metal 1280x800 KVM desktop ABI
 * (VMM/TPM/VirtIO wire constants live in Pure Alien; only live C boundary constants remain here). */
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

/* PC Client PTP TPM 2.0 CRB MMIO registers & active guest NV handles/RCs. */
#define DHW_TPM_CRB_BASE            0xFED40000ull
#define DHW_TPM_LOC_STATE_0         0x00u
#define DHW_TPM_LOC_CTRL_0          0x08u
#define DHW_TPM_CRB_CTRL_REQ_0      0x40u
#define DHW_TPM_CRB_CTRL_STS_0      0x44u
#define DHW_TPM_CRB_CTRL_START_0    0x4Cu
#define DHW_TPM_CRB_DATA_BUF        0x80u
#define DHW_TPM_NV_WCTR_HANDLE      0x01A1B00Eu
#define DHW_TPM_NV_DIGEST_INDEX     0x01400002u
#define DHW_TPM_RC_SUCCESS          0x00000000u
#define DHW_TPM_RC_FAILURE          0x00000101u
#define DHW_TPM_RC_COMMAND_SIZE     0x00000142u
#define DHW_TPM_RC_NV_AUTHORIZATION 0x00000149u
#define DHW_TPM_RC_HANDLE_1         0x0000018Bu
#define DHW_TPM_RC_LOCALITY         0x00000907u
#define DHW_TPMA_NV_NT_ORDINARY     (0u << 4)
#define DHW_TPMA_NV_NT_COUNTER      (1u << 4)

/* VirtIO-GPU MMIO registers and flush tags. */
#define DHW_GPU_REG_MAGIC         0x00u
#define DHW_GPU_REG_DEVICE_ID     0x08u
#define DHW_GPU_REG_FB_GPA        0x18u
#define DHW_GPU_REG_FLUSH_TAG     0x1Cu
#define DHW_GPU_REG_FLUSH_COUNT   0x20u
#define DHW_GPU_REG_CLOCK_MS      0x24u
#define DHW_GPU_REG_WALL_MS       0x28u /* Monotonic host elapsed ms for preemption latency checks */
#define DHW_GPU_REG_LAST_EV_SEQ   0x2Cu /* Monotonic ev_seq of last consumed frame-producing event */
#define DHW_GPU_REG_FLUSH_SAK_GEN 0x30u /* Guest-acked sak_gen paired with every ordinary FLUSH_TAG */
#define DHW_GPU_REG_LOCK_GEN      0x34u /* Guest-acked sak_gen paired with DHW_TAG_LOCKED_C */
#define DHW_GPU_REG_TIMER_TICK    0x38u /* RO clear-on-read: 1 when timer redraw pending (ev_seq=0) */

#define DHW_TAG_UNLOCKED_A        1u
#define DHW_TAG_CONSENT_PEND      2u
#define DHW_TAG_CONSENT_ALLOW     3u
#define DHW_TAG_LOCKED_C          4u
#define DHW_TAG_UNLOCKED_D        5u
#define DHW_TAG_ROGUE_E           6u
#define DHW_TAG_PTR_F             7u
#define DHW_TAG_LEAVES_G          8u
#define DHW_TAG_BLK_H             9u

/* VirtIO-Blk MMIO registers (512-byte sector DMA with atomic fsync persistence). */
#define DHW_BLK_REG_MAGIC         0x00u
#define DHW_BLK_REG_DEVICE_ID     0x08u
#define DHW_BLK_REG_CAPACITY      0x10u /* Total 512-byte sectors (0 if unattached) */
#define DHW_BLK_REG_SECTOR        0x14u /* Target sector index [0, CAPACITY) */
#define DHW_BLK_REG_BUF_GPA       0x18u /* Guest physical address of 512-byte DMA buffer */
#define DHW_BLK_REG_CMD           0x1Cu /* 1=READ, 2=WRITE, 3=FLUSH(fsync) */
#define DHW_BLK_REG_STATUS        0x20u /* 0=OK, 1=NO_DEV, 2=BOUNDS, 3=IO, 4=BAD_CMD */
#define DHW_BLK_REG_WRITE_CNT     0x28u
#define DHW_BLK_REG_FLUSH_CNT     0x2Cu
#define DHW_BLK_SECTOR_SIZE       512u
#define DHW_BLK_CMD_READ          1u
#define DHW_BLK_CMD_WRITE         2u
#define DHW_BLK_CMD_FLUSH         3u
#define DHW_BLK_ST_OK             0u

/* VirtIO-Input MMIO registers and hardware SAK keycode. */
#define DHW_INP_REG_MAGIC         0x00u
#define DHW_INP_REG_DEVICE_ID     0x08u
#define DHW_INP_REG_STATUS        0x10u /* bit 0 = ready, bit 1 = eof, bit 2 = claimed */
#define DHW_INP_REG_EV_TYPE       0x14u
#define DHW_INP_REG_EV_CODE       0x18u
#define DHW_INP_REG_EV_VAL        0x1Cu
#define DHW_INP_REG_EV_TIME_MS    0x20u
#define DHW_INP_REG_POP           0x24u
#define DHW_INP_REG_SAK_LATCH     0x28u /* RO: monotonic active_sak_gen (separate from FIFO) */
#define DHW_INP_REG_CLAIM         0x2Cu /* WO: atomic single-exit dequeue into claimed_ev latch */
#define DHW_INP_REG_EV_SEQ        0x30u /* RO: claimed_ev monotonic sequence number */
#define DHW_INP_REG_EV_SAK_GEN    0x34u /* RO: claimed_ev generation stamp */
#define DHW_INP_REG_ROUTE_COMMIT  0x38u /* WO: non-flushing routing-effect commit (ev_sak_gen) */
#define DHW_INP_ST_READY          1u
#define DHW_INP_ST_CLAIMED        4u
#define DHW_EV_KEY                1u
#define DHW_KEY_SYSRQ             99u   /* Hardware SAK lock chord */

/* Ring-3 -> Ring-0 TCB syscalls (INT 0x80) and #PF error bits. */
#define DHW_SYS_UI_COMMIT         1u
#define DHW_SYS_APP_EXIT          2u
#define DHW_PF_WRITE              2u
#define DHW_PF_USER               4u

/* Legacy P8 Keystore FloorPort MMIO registers (kept alongside TPM 2.0 CRB). */
#define DHW_KS_REG_MAGIC          0x00u
#define DHW_KS_REG_WCTR_CUR       0x04u
#define DHW_KS_REG_SEAL_WCTR      0x08u
#define DHW_KS_REG_STATUS         0x0Cu
#define DHW_KS_REG_LOCK_ACK       0x10u
#define DHW_KS_REG_ROLLBACK_CNT   0x14u

/* Boot scenario selectors, interactive flags, and Scenario H sub-ops. */
#define DHW_SCEN_A                1u
#define DHW_SCEN_B                2u
#define DHW_SCEN_C                3u
#define DHW_SCEN_D                4u
#define DHW_SCEN_E                5u
#define DHW_SCEN_F                6u
#define DHW_SCEN_G                7u
#define DHW_SCEN_H                8u
#define DHW_SCEN_I                9u    /* Interactive Trusted-VMM fixture (Wave V2-2) */
#define DHW_IFLAG_SPIN_ON_SAK     1u    /* Spinning guest test for 500 ms VMM lock watchdog */
#define DHW_BLK_OP_WRITE          1u    /* Boot 1: increment TPM NV + write SHA-256 manifest & payload + fsync */
#define DHW_BLK_OP_ROLLBACK_BUMP  3u    /* Advance TPM NV counter without rewriting blk image (stale-epoch test) */
#define DHW_BOOTINFO_MAGIC        0x414F4857u /* "AOHW" */

typedef struct {
    uint32_t magic;
    uint32_t scenario;
    uint32_t quiet_window_ms;
    uint32_t sealed_wctr;       /* >0: cold-restart rollback check against persisted TPM 2.0 NV */
    uint32_t blk_op;            /* Scenario H sub-operation (DHW_BLK_OP_*) */
    uint32_t interactive_flags; /* Scenario I flags (DHW_IFLAG_*) */
} DhwBootInfo;

#endif /* DESKTOP_HW_ABI_H */
