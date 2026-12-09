/* examples/alien_os/unified_a64/unified_a64.h -- Tier-2 freestanding EL1/EL0 AArch64 microkernel ABI.
 * Implements docs/ALIEN-OS-UNIFIED-A64-DESIGN.md (v13, CAPSTONE-A64-V1). */
#ifndef ALIEN_OS_UNIFIED_A64_H
#define ALIEN_OS_UNIFIED_A64_H

#include <stdint.h>
#include <stddef.h>

/* Architectural address map & TCR/MAIR constants */
#define A64_KERNEL_VA_BASE   0xffff000040000000ULL
#define A64_RAM_PA_BASE      0x0000000040000000ULL
#define A64_BOOT_INFO_GPA    0x0000000040006200ULL
#define A64_U_LO             0x0000000040000000ULL
#define A64_U_ELF_HI         0x0000000040100000ULL
#define A64_U_HI             0x0000000040200000ULL

/* MAIR_EL1: Attr0=0xFF (Normal WB-WA), Attr1=0x00 (Device-nGnRnE), Attr2=0x44 (Normal NC DMA) */
#define A64_MAIR_VALUE       0x00000000004400FFULL
/* TCR_EL1: T0SZ=16, T1SZ=16, TG0=4K(0), TG1=4K(2), SH0/1=IS(3), ORGN/IRGN=WBWA(1), A1=0, AS=0 (8-bit ASID) */
#define A64_TCR_VALUE        ((16ULL << 0) | (1ULL << 8) | (1ULL << 10) | (3ULL << 12) | (0ULL << 14) | \
                              (16ULL << 16) | (1ULL << 24) | (1ULL << 26) | (3ULL << 28) | (2ULL << 30))

/* Pinned QEMU virt-8.2 MMIO & GICv3 INTIDs (INTID = 32 + SPI) */
#define A64_GICD_BASE        0x08000000ULL
#define A64_GICR_BASE        0x080a0000ULL
#define A64_GICR_STRIDE      0x00020000ULL
#define A64_GICR_STRIDE_V4   0x00040000ULL
#define A64_GICR_REGION_LEN  ((uint64_t)A64_MAX_CPUS * A64_GICR_STRIDE_V4)
#define A64_PL011_BASE       0x09000000ULL
#define A64_VIRTIO_BASE      0x0a000000ULL
#define A64_VIRTIO_STRIDE    0x00000200ULL
#define A64_VIRTIO_SLOTS     3U
#define A64_VIRTIO_SCAN_MAX  32U
#define A64_INTID_BLK        48U  /* SPI 16, AOSC release disk */
#define A64_INTID_NET        49U  /* SPI 17, VirtIO-Net */
#define A64_INTID_FLOOR      50U  /* SPI 18, AOSFLR1 kernel-only floor disk */
#define A64_INTID_SPURIOUS   1023U
#define A64_SGI_TLB_SYNC     0U
#define A64_OWNER_KERNEL     (-1)
#define A64_OWNER_NONE       (-2)

/* Signed AOSI1-A64 manifest domain allowlist */
#define A64_DOM_INIT         2U
#define A64_DOM_FILES        3U
#define A64_DOM_BLK          40U
#define A64_DOM_NIC          46U

/* Exclusive generation-owned DMA apertures (zero overlap with G_A64_POOL) */
#define A64_DMA_BLK_PA       0x44000000ULL
#define A64_DMA_NET_PA       0x44100000ULL
#define A64_DMA_FLOOR_PA     0x44200000ULL
#define A64_DMA_APERTURE_SZ  0x00100000ULL

/* Syscall numbering (exact parity with examples/alien_os/unified_x64/unified_abi.h) */
#define SYS_IPC_SEND_MOVE     6U
#define SYS_IPC_RECV          7U
#define SYS_IPC_WAIT          8U
#define SYS_DOMAIN_SPAWN      9U   /* disabled in CAPSTONE-A64-V1 -> AOS_ENOSYS */
#define SYS_DOMAIN_SPAWN_ELF  18U  /* disabled in CAPSTONE-A64-V1 -> AOS_ENOSYS */
#define SYS_BLK_IO            19U  /* BLK_OP_* + NET_OP_TX_IDX(7)/NET_OP_RX_IDX(8) */
#define SYS_CAP32_OP          20U  /* SpaceEpoch subops for files(3) only */
#define SYS_GPU_COMMIT        21U  /* deferred V1.1 -> AOS_ENOSYS */
#define SYS_INP_RECV          22U  /* deferred V1.1 -> AOS_ENOSYS */
#define SYS_DOM_IDENT         23U
#define SYS_FLOOR_OP          24U
#define SYS_DOMAIN_SPAWN_CERT 25U
#define SYS_SVC_READY         26U
#define SYS_COUNT             27U

#define AOS_OK               0LL
#define AOS_EPERM            (-1LL)
#define AOS_EINVAL           (-22LL)
#define AOS_EBUSY            (-16LL)
#define AOS_EFAULT           (-14LL)
#define AOS_ENOMEM           (-12LL)
#define AOS_ENOSYS           (-38LL)
#define AOS_ESTALE           (-116LL)

#define ST_ND                16U
#define A64_MAX_CPUS         4U
#define A64_MAX_DOM_GEN      ((1ULL << 52) - 1ULL)

#define G_A64_BOOT_INFO_FLAG_CAPSTONE (1ULL << 0)

#define DS_FREE              0U
#define DS_RUNNABLE          1U
#define DS_RUNNING           2U
#define DS_BLOCKED           3U
#define DS_DYING             4U

#define HEALTH_LIVE          1U
#define HEALTH_DEGRADED      2U

#define MOVE_SLOT_FREE       0U
#define MOVE_SLOT_RESERVED   1U
#define MOVE_SLOT_PUBLISHED  2U

#define A64_PTE_TOMBSTONE    (1ULL << 55)

typedef struct {
  uint64_t magic;
  uint64_t flags;
  uint8_t  kernel_sha256[32];
} a64_boot_info_t;

typedef struct {
  uint64_t x[31];
  uint64_t sp_el0;
  uint64_t elr_el1;
  uint64_t spsr_el1;
} a64_trap_frame_t;

typedef struct {
  uint32_t used;
  uint32_t d_state;
  uint32_t critical;
  uint32_t ipc_closed;
  uint32_t quarantined;
  uint32_t move_inflight_cnt;
  uint32_t ring_reserved;
  uint32_t ready_ver;
  uint64_t dom_gen;
  uint64_t loaded_cpu_mask;
  uint64_t ttbr0_pa;
  uint32_t move_slot_state[8];
  uint64_t move_slot_owner_gen[8];
} a64_dom_t;

typedef struct {
  uint32_t loaded_slot;
  uint32_t cur_dom_dying;
  uint64_t loaded_gen;
  uint32_t in_dom_syscall;
  uint32_t _pad;
} a64_percpu_t;

typedef struct {
  uint64_t mmio_base;
  uint32_t intid;
  uint32_t device_id;
  int32_t  owner_slot;
  uint32_t dma_quarantined;
  uint64_t dma_pa;
  uint64_t dma_gen;
} a64_virtio_slot_t;

typedef struct {
  volatile uint32_t locked;
} a64_spinlock_t;

static inline void a64_spin_lock(a64_spinlock_t *lk) {
  while (__atomic_exchange_n(&lk->locked, 1U, __ATOMIC_ACQUIRE) != 0U) {
    __asm__ volatile("yield" ::: "memory");
  }
}

static inline void a64_spin_unlock(a64_spinlock_t *lk) {
  __atomic_store_n(&lk->locked, 0U, __ATOMIC_RELEASE);
}

static inline uint32_t a64_cpu_id(void) {
  uint64_t id = 0ULL;
  __asm__ volatile("mrs %0, tpidr_el1" : "=r"(id));
  if (id >= A64_MAX_CPUS) {
    /* Fail closed on invalid per-CPU ID rather than aliasing CPU 0's domain identity. */
    for (;;) {
      __asm__ volatile("wfe");
    }
  }
  return (uint32_t)id;
}

typedef struct {
  char     magic[8]; /* "AOSFLR1\0" */
  uint64_t seq;
  uint64_t floor_ver;
  uint32_t crc32c;
  uint32_t _pad;
} a64_floor_mirror_t;

/* MMU & Cut A/B quiescence (mmu_a64.c) */
void a64_mmu_init_el1(void);
void a64_bbm_update_pte(volatile uint64_t *pte_ptr, uint64_t va, uint16_t asid, uint64_t new_pte);
void a64_tlbi_asid(uint32_t slot);
int  cut1_end_locked(uint32_t slot, uint64_t expected_gen);
int64_t a64_alloc_dom_gen(void);

/* GICv3 (gicv3_a64.c) */
int  a64_gicv3_init(void);
int  a64_gicv3_init_secondary(void);
int  a64_gicv3_bind_spi(uint32_t intid, int32_t owner_slot);
void a64_gicv3_send_sgi0(uint64_t target_mask);
uint32_t a64_gicv3_ack(void);
void a64_gicv3_eoi(uint32_t intid);
int  a64_gicv3_intid_allowed(uint32_t caller_slot, uint32_t intid);

/* Compiled Typed Alien-S HW-HAL AArch64 leaves (a64_hal_leaves.aln -> a64_hal_leaves.o) */
extern int64_t hal_a64_gic_redist_wake(uint8_t *gicr_ptr, uint64_t gicr_len, int64_t aff32);
extern int64_t hal_a64_gic_dist_enable(uint8_t *gicd_ptr, uint64_t gicd_len);
extern int64_t hal_a64_gic_spi_enable(uint8_t *gicd_ptr, uint64_t gicd_len, int64_t intid);
extern int64_t hal_a64_gic_intid_allowed(const uint8_t *owners_ptr, uint64_t owners_len,
                                         int64_t caller_slot, int64_t intid);
extern int64_t hal_a64_gic_cpu_init(void);
extern int64_t hal_a64_gic_send_sgi0(int64_t target_mask);
extern int64_t hal_a64_gic_ack(void);
extern int64_t hal_a64_gic_eoi(int64_t intid);
extern int64_t hal_a64_gic_mpidr_aff(void);
extern int64_t hal_a64_virtio_probe_slot(const uint8_t *mmio_ptr, uint64_t mmio_len);
extern int64_t hal_a64_virtio_role_classify(int64_t sector0_magic_le);
extern int64_t hal_a64_virtio_reset_slot(uint8_t *mmio_ptr, uint64_t mmio_len);
extern int64_t hal_a64_virtio_io_admit(int64_t caller_slot, int64_t op, int64_t mmio_base,
                                       int64_t owner_slot, int64_t dma_quarantined);

/* VirtIO-MMIO (virtio_mmio_a64.c) */
int  a64_virtio_probe_all(void);
int  a64_virtio_bind_blk_role(uint32_t cand_idx, uint64_t sector0_magic_le);
void a64_virtio_reset_and_quarantine(uint32_t slot_idx);
int64_t a64_virtio_sys_blk_io(uint32_t caller_slot, uint64_t op, uint64_t a1, uint64_t a2);

/* Kernel syscall & exception dispatch (kernel_a64.c) */
void a64_ttbr0_activate(uint64_t pt_pa, uint16_t asid);
void a64_handle_el0_sync(a64_trap_frame_t *tf, uint64_t esr);
void a64_handle_svc(a64_trap_frame_t *tf, uint64_t esr);
void a64_handle_irq(a64_trap_frame_t *tf);
void a64_kernel_main(uint64_t dtb_pa);

extern a64_dom_t g_doms[ST_ND];
extern a64_percpu_t g_percpu[A64_MAX_CPUS];
extern a64_spinlock_t g_sched_lock;
extern a64_spinlock_t g_permit_lock;
extern a64_spinlock_t g_frame_lock;
extern volatile uint32_t g_health_state;
extern volatile uint64_t g_next_dom_gen;
extern volatile uint64_t g_boot_flags;
extern volatile uint32_t g_kernel_snapshot_valid;

#endif /* ALIEN_OS_UNIFIED_A64_H */
