/* examples/alien_os/desktop_hw/desktop_hw_abi.h -- Bare-metal 1280x800 KVM desktop ABI */
#ifndef DESKTOP_HW_ABI_H
#define DESKTOP_HW_ABI_H

#include <stdint.h>

/* Guest physical memory layout (32 MiB identity-mapped 64-bit long mode). */
#define DHW_RAM_SIZE       (32u * 1024u * 1024u)
#define DHW_BOOTINFO_GPA   0x00008000ull
#define DHW_PML4_GPA       0x00010000ull
#define DHW_PDPT_GPA       0x00011000ull
#define DHW_PD_GPA         0x00012000ull
#define DHW_STACK_TOP_GPA  0x00080000ull
#define DHW_KERNEL_GPA     0x00100000ull
#define DHW_KERNEL_MAX_GPA 0x00800000ull
#define DHW_FB_GPA         0x01000000ull

/* Canonical 1280x800 T3-HW scanout geometry (RGBA8 in guest RAM: 4,096,000 B). */
#define DHW_SCREEN_W       1280u
#define DHW_SCREEN_H       800u
#define DHW_STRIP_H        40u
#define DHW_FB_BYTES       (DHW_SCREEN_W * DHW_SCREEN_H * 4u)
#define DHW_APP_PIXELS     (DHW_SCREEN_W * (DHW_SCREEN_H - DHW_STRIP_H))

/* I/O ports handled by VMM via KVM_EXIT_IO. */
#define DHW_COM1_PORT      0x3F8u
#define DHW_SHUTDOWN_PORT  0x604u
#define DHW_SHUTDOWN_VAL   0x2000u

/* MMIO device apertures outside guest RAM (handled via KVM_EXIT_MMIO). */
#define DHW_GPU_MMIO_BASE  0xD0002000ull
#define DHW_GPU_MMIO_SIZE  0x1000ull
#define DHW_INP_MMIO_BASE  0xD0003000ull
#define DHW_INP_MMIO_SIZE  0x1000ull
#define DHW_KS_MMIO_BASE   0xD0004000ull
#define DHW_KS_MMIO_SIZE   0x1000ull

/* VirtIO-GPU MMIO registers. */
#define DHW_GPU_REG_MAGIC       0x00u
#define DHW_GPU_REG_VERSION     0x04u
#define DHW_GPU_REG_DEVICE_ID   0x08u
#define DHW_GPU_REG_SCREEN_W    0x10u
#define DHW_GPU_REG_SCREEN_H    0x14u
#define DHW_GPU_REG_FB_GPA      0x18u
#define DHW_GPU_REG_FLUSH_TAG   0x1Cu
#define DHW_GPU_REG_FLUSH_COUNT 0x20u
#define DHW_GPU_REG_CLOCK_MS    0x24u

#define DHW_VIRTIO_MAGIC        0x74726976u
#define DHW_VIRTIO_DEV_GPU      16u
#define DHW_VIRTIO_DEV_INPUT    18u

/* VirtIO-GPU flush tags distinguishing scanout lifecycle phases. */
#define DHW_TAG_UNLOCKED_A      1u
#define DHW_TAG_CONSENT_PEND    2u
#define DHW_TAG_CONSENT_ALLOW   3u
#define DHW_TAG_LOCKED_C        4u
#define DHW_TAG_UNLOCKED_D      5u

/* VirtIO-Input MMIO registers. */
#define DHW_INP_REG_MAGIC       0x00u
#define DHW_INP_REG_VERSION     0x04u
#define DHW_INP_REG_DEVICE_ID   0x08u
#define DHW_INP_REG_STATUS      0x10u /* bit 0 = event ready, bit 1 = queue eof */
#define DHW_INP_REG_EV_TYPE     0x14u
#define DHW_INP_REG_EV_CODE     0x18u
#define DHW_INP_REG_EV_VAL      0x1Cu
#define DHW_INP_REG_EV_TIME_MS  0x20u
#define DHW_INP_REG_POP         0x24u

#define DHW_INP_ST_READY        1u
#define DHW_INP_ST_EOF          2u

/* Linux evdev event types and keycodes used by VirtIO-Input. */
#define DHW_EV_KEY              1u
#define DHW_EV_CHAR             2u /* ASCII passphrase keycode channel */
#define DHW_KEY_TAB             15u
#define DHW_KEY_E               18u
#define DHW_KEY_ENTER           28u
#define DHW_KEY_SYSRQ           99u /* Hardware SAK lock chord */

/* P8 Keystore monotonic wctr anti-rollback MMIO registers. */
#define DHW_KS_REG_MAGIC        0x00u
#define DHW_KS_REG_WCTR_CUR     0x04u
#define DHW_KS_REG_SEAL_WCTR    0x08u
#define DHW_KS_REG_STATUS       0x0Cu
#define DHW_KS_REG_LOCK_ACK     0x10u
#define DHW_KS_REG_ROLLBACK_CNT 0x14u

#define DHW_KS_MAGIC            0x534B4F41u /* "AOKS" */
#define DHW_KS_OK               0u
#define DHW_KS_ERR_ROLLBACK     1u

/* Boot scenario selectors passed in BootInfo.scenario. */
#define DHW_SCEN_A              1u
#define DHW_SCEN_B              2u
#define DHW_SCEN_C              3u
#define DHW_SCEN_D              4u

#define DHW_BOOTINFO_MAGIC      0x414F4857u /* "AOHW" */

typedef struct {
    uint32_t magic;
    uint32_t scenario;
    uint32_t quiet_window_ms;
    uint32_t reserved;
} DhwBootInfo;

#endif /* DESKTOP_HW_ABI_H */
