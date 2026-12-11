/* examples/alien_os/unified_a64/unified_a64.h -- Tier-2 freestanding EL1/EL0 AArch64 microkernel ABI.
 * Implements docs/ALIEN-OS-UNIFIED-A64-DESIGN.md (v13, CAPSTONE-A64-V1). */
#ifndef ALIEN_OS_UNIFIED_A64_H
#define ALIEN_OS_UNIFIED_A64_H

#include <stdint.h>
#include <stddef.h>

#define A64_IPC_ABI_ONLY 1
#include "user_a64_rt.h"
#undef A64_IPC_ABI_ONLY

/* Architectural address map & TCR/MAIR constants.
 * Low EL0 user window [0x00400000, 0x00600000) is strictly below physical kernel RAM 0x40000000.
 * A64_BOOT_INFO_GPA lives on a dedicated 4 KiB page (0x43fff000) strictly disjoint from kernel
 * .text/.rodata/.data/.bss ([0x40000000, __kernel_pa_end)) and DMA ([0x44000000, 0x44400000)). */
#define A64_PHYS_MAP_BASE    0xffff000000000000ULL
#define A64_KERNEL_VA_BASE   0xffff000040000000ULL
#define A64_RAM_PA_BASE      0x0000000040000000ULL
#define A64_BOOT_INFO_GPA    0x0000000043fff000ULL
#define A64_DMA_PA_BASE      0x0000000044000000ULL
#define A64_DMA_PA_END       0x0000000044400000ULL
#define A64_USER_VA_LO       0x0000000000400000ULL
#define A64_USER_VA_MAX      0x0000000040000000ULL
#define A64_U_LO             A64_USER_VA_LO
#define A64_U_ELF_HI         0x0000000000500000ULL
#ifndef A64_U_HEAP_LO
#define A64_U_HEAP_LO        0x0000000000500000ULL
#define A64_U_HEAP_HI        0x00000000005ff000ULL
#endif
#define A64_U_STACK_PG_VA    0x00000000005ff000ULL
#define A64_U_HI             0x0000000000600000ULL

#ifdef A64_HOST_TEST
#define A64_PA_TO_KVA(pa)    ((uint64_t)(pa))
#else
#define A64_PA_TO_KVA(pa)    (A64_PHYS_MAP_BASE | ((uint64_t)(pa)))
#endif

/* MAIR_EL1: Attr0=0xFF (Normal WB-WA), Attr1=0x00 (Device-nGnRnE), Attr2=0x44 (Normal NC DMA) */
#define A64_MAIR_VALUE       0x00000000004400FFULL
/* TCR_EL1: T0SZ=16, T1SZ=16, TG0=4K(0), TG1=4K(2), SH0/1=IS(3), ORGN/IRGN=WBWA(1), A1=0, AS=0 (8-bit ASID) */
#define A64_TCR_VALUE        ((16ULL << 0) | (1ULL << 8) | (1ULL << 10) | (3ULL << 12) | (0ULL << 14) | \
                              (16ULL << 16) | (1ULL << 24) | (1ULL << 26) | (3ULL << 28) | (2ULL << 30))

/* SPSR_EL1 constants (EL1h + PAN bit 22) */
#define A64_SPSR_EL1H        0x5ULL
#define A64_SPSR_PAN         (1ULL << 22)
#define A64_SPSR_EL1H_PAN    (A64_SPSR_EL1H | A64_SPSR_PAN)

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
#define A64_VSLOT_RELEASE    0U
#define A64_VSLOT_NET        1U
#define A64_VSLOT_FLOOR      2U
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

/* Exclusive generation-owned DMA apertures (zero overlap with kernel RAM or each other).
 * Stage-1 uses dedicated kernel-only A64_DMA_STAGE1_PA and NEVER shares blk_drv's A64_DMA_BLK_PA. */
#define A64_DMA_BLK_PA       0x44000000ULL
#define A64_DMA_NET_PA       0x44100000ULL
#define A64_DMA_FLOOR_PA     0x44200000ULL
#define A64_DMA_STAGE1_PA    0x44300000ULL
#define A64_DMA_APERTURE_SZ  0x00100000ULL

/* CAPSTONE-A64-V1 Stage-1, Slot A/B, AOSFLR1 dual-mirror floor & PTE flag constants */
#define A64_SLOT_A_SECTOR    16ULL
#define A64_SLOT_A_CAP       2097152ULL
#define A64_SLOT_B_SECTOR    (A64_SLOT_A_SECTOR + (A64_SLOT_A_CAP / 512ULL))
#define A64_SLOT_B_CAP       2097152ULL
#define A64_MAX_SNAPS        4U
#define A64_MAX_ELF_BYTES    262144U
#define A64_PG_SZ            4096ULL
#define A64_TRUST_EPOCH      1U
#define A64_DEVICE_CLASS     0x43415031U
#define A64_TIER             6U
#define A64_THR_RELEASE      1U

#define A64_FLOOR_SLOT_IDX    2U
#define A64_FLOOR_MMIO_BASE   (A64_VIRTIO_BASE + ((uint64_t)A64_FLOOR_SLOT_IDX * A64_VIRTIO_STRIDE))
#define A64_FLOOR_MIRROR0_SEC 0ULL
#define A64_FLOOR_MIRROR1_SEC 8ULL
#define A64_FLOOR_OP_READ                0ULL
#define A64_FLOOR_OP_ADVANCE             1ULL
#define A64_OUTCOME_CLEAN_NONE           0ULL
#define A64_OUTCOME_COMMITTED            1ULL
#define A64_OUTCOME_ISSUED_INDETERMINATE 3ULL

#define A64_PTE_F_W          1LL
#define A64_PTE_F_X          2LL
#define A64_PTE_F_USER       4LL
#define A64_PTE_F_DEV        8LL

#define A64_IPC_F_MOVE_PAGE  1ULL
#define A64_IPC_F_REPLY      2ULL
#define A64_IPC_Q_CAP        8U
#define A64_IPC_NO_MOVE_SLOT 0xffU

/* Per-domain capability table (seeded strictly into init(2) at boot for Floor/Spawn). */
#define A64_CAP_SLOTS        16U
#define A64_CAP_FLOOR_SLOT   0U
#define A64_CAP_SPAWN_SLOT   1U

#define A64_OBJ_NONE         0U
#define A64_OBJ_FLOOR        1U
#define A64_OBJ_SPAWN        2U

#define A64_PERM_READ        (1U << 0)
#define A64_PERM_ADVANCE     (1U << 1)
#define A64_PERM_SPAWN       (1U << 2)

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
#define AOS_EIO              (-5LL)
#define AOS_EINVAL           (-22LL)
#define AOS_EEXIST           (-17LL)
#define AOS_EBUSY            (-16LL)
#define AOS_EFAULT           (-14LL)
#define AOS_ENOMEM           (-12LL)
#define AOS_ENOSYS           (-38LL)
#define AOS_ESTALE           (-116LL)
#define AOS_EPQ_SIG          (-122LL)

/* C-PQ1 FIPS 204 ML-DSA-65 Stage-1 verification constants (Section 2.5) */
#define A64_MLDSA65_PK_BYTES       1952ULL
#define A64_MLDSA65_SIG_BYTES      3309ULL
#define A64_MLDSA65_SCRATCH_MIN    16384ULL
#define A64_MLDSA65_SCRATCH_BYTES  65536ULL

#define ST_ND                16U
#define A64_MAX_CPUS         4U
#define A64_EL1_STACK_SIZE   16384ULL
#define A64_MAX_DOM_GEN      ((1ULL << 52) - 1ULL)

#define G_A64_BOOT_INFO_FLAG_CAPSTONE (1ULL << 0)

#define DS_FREE              0U
#define DS_RUNNABLE          1U
#define DS_RUNNING           2U
#define DS_BLOCKED           3U
#define DS_DYING             4U

#define HEALTH_LIVE          1U
#define HEALTH_DEGRADED      2U
#define HEALTH_ADVANCING     3U
#define HEALTH_COMMITTED     4U

#define MOVE_SLOT_FREE       0U
#define MOVE_SLOT_RESERVED   1U
#define MOVE_SLOT_PUBLISHED  2U

#define A64_PTE_TOMBSTONE    (1ULL << 55)

typedef struct {
  uint8_t  magic[8]; /* "AOSBI1\0\0" */
  uint32_t version;
  uint32_t _pad;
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
  uint32_t valid;
  uint32_t obj_type;
  uint32_t perms;
  uint32_t _pad;
  uint64_t owner_gen;
} a64_cap_entry_t;

typedef struct {
  uint64_t msg;
  uint64_t src_word; /* A64_IPC_SRC_PACK(src_dom, src_gen) */
  uint8_t  move_slot_idx; /* 0..7 when carrying a published move page, else A64_IPC_NO_MOVE_SLOT */
  uint8_t  _pad[7];
} a64_ipc_entry_t;

typedef struct {
  uint32_t used;
  uint32_t d_state;
  uint32_t dom_id;
  uint32_t critical;
  uint32_t ipc_closed;
  uint32_t quarantined;
  uint32_t move_inflight_cnt;
  uint32_t ring_reserved;
  uint32_t ready_ver;
  uint32_t snap_idx;
  uint16_t asid;
  uint16_t mapped_pages;
  uint64_t dom_gen;
  uint64_t loaded_cpu_mask;
  uint64_t ttbr0_pa;
  uint64_t entry_va;
  uint64_t stack_va;
  uint64_t *l3_pt;
  uint32_t move_slot_state[8];
  uint64_t move_slot_owner_gen[8];
  uint64_t move_slot_pa[8];
  uint64_t move_slot_va[8];
  uint32_t ipc_q_head;
  uint32_t ipc_q_cnt;
  a64_ipc_entry_t ipc_q[A64_IPC_Q_CAP];
  uint8_t  ipc_rep_valid[ST_ND];
  a64_ipc_entry_t ipc_rep_slot[ST_ND];
  a64_cap_entry_t caps[A64_CAP_SLOTS];
} a64_dom_t;

typedef struct {
  uint32_t occurred;
  uint32_t cpu_id;
  uint64_t esr;
  uint64_t far;
  uint64_t elr;
} a64_el1_fault_info_t;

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
  uint64_t owner_gen;
  uint64_t dma_pa;
  uint64_t dma_gen;
} a64_virtio_slot_t;

typedef struct {
  uint32_t locked;
} a64_spinlock_t;

static inline void a64_spin_lock(a64_spinlock_t *lk) {
  while (__atomic_exchange_n(&lk->locked, 1U, __ATOMIC_ACQUIRE) != 0U) {
#if !defined(A64_HOST_TEST) && defined(__aarch64__)
    __asm__ volatile("yield" ::: "memory");
#endif
  }
}

static inline void a64_spin_unlock(a64_spinlock_t *lk) {
  __atomic_store_n(&lk->locked, 0U, __ATOMIC_RELEASE);
}

static inline void a64_cpu_yield(void) {
#if !defined(A64_HOST_TEST) && defined(__aarch64__)
  __asm__ volatile("yield" ::: "memory");
#endif
}

static inline void a64_cpu_sev(void) {
#if !defined(A64_HOST_TEST) && defined(__aarch64__)
  __asm__ volatile("sev" ::: "memory");
#endif
}

#ifdef A64_HOST_TEST
extern uint32_t g_host_cpu_id;
extern uint32_t g_host_tlbi_asid_cnt[ST_ND];
extern uint32_t g_host_ipc_wait_blocked_cnt;

static inline uint32_t a64_cpu_id(void) {
  return (g_host_cpu_id < A64_MAX_CPUS) ? g_host_cpu_id : 0U;
}
#else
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
#endif

typedef struct {
  char     magic[8]; /* "AOSFLR1\0" */
  uint64_t seq;
  uint64_t floor_ver;
  uint32_t crc32c;
  uint32_t _pad;
} a64_floor_mirror_t;

typedef struct {
  uint32_t valid;
  uint32_t active_mirror; /* 0 or 1 */
  uint64_t seq;
  uint64_t floor_ver;
} a64_floor_state_t;

/* Compiled Typed Alien-S Tier-2 Capstone & Platform AArch64 leaves (a64_tier2_leaves.o) */
extern int64_t cap_sha256(const uint8_t *msg, uint64_t mlen,
                          uint8_t *out, uint64_t out_len,
                          uint8_t *scratch, uint64_t scratch_len);
extern int64_t cap_crc32c(const uint8_t *buf, uint64_t buf_len, int64_t blen);
extern int64_t cap_ed25519_verify(const uint8_t *pksig, uint64_t pksig_len,
                                  const uint8_t *msg, uint64_t mlen,
                                  uint8_t *scratch, uint64_t scratch_len);
extern int64_t cap_aosc_valid(const uint8_t *buf, uint64_t buf_len);
extern int64_t cap_aosc_check(const uint8_t *buf, uint64_t buf_len);
extern int64_t cap_aosslot1_frame_check(const uint8_t *hdr, uint64_t hdr_len,
                                        int64_t slot_cap);
extern int64_t cap_aosb1_leaf(const uint8_t *chunk, uint64_t clen,
                              uint8_t *out, uint64_t out_len,
                              uint8_t *scratch, uint64_t scratch_len);
extern int64_t cap_aosb1_node(const uint8_t *children, uint64_t clen,
                              uint8_t *out, uint64_t out_len,
                              uint8_t *scratch, uint64_t scratch_len);
extern int64_t cap_ba_release_admit(const uint8_t *args, uint64_t args_len);
extern int64_t cap_hybrid_sig_count(const uint8_t *args, uint64_t args_len);
extern int64_t cap_mldsa65_verify(const uint8_t *pk, uint64_t pk_len,
                                  const uint8_t *msg_and_sig, uint64_t total_len,
                                  uint8_t *scratch, uint64_t scratch_len);
extern int64_t elf_hdr_check_a64(const uint8_t *img, uint64_t img_len);
extern int64_t a64_pte_encode(int64_t phys, int64_t flags);
extern int64_t a64_pte_tombstone(void);
extern int64_t a64_pte_classify(int64_t pte);

/* MMU, CPU-ID & Cut A/B quiescence (mmu_a64.c) */
extern const uint64_t g_idle_ttbr0_pg[512];
void a64_el1_init_cpu_id(void);
void a64_el1_enable_irq_pan(void);
void a64_el1_wfi(void);
void a64_mmu_init_el1(void);
void a64_mmu_switch_ttbr0_idle(void);
void a64_ttbr0_activate(uint64_t pt_pa, uint16_t asid);
void a64_bbm_update_pte(uint64_t *pte_ptr, uint64_t va, uint16_t asid, uint64_t new_pte);
void a64_tlbi_asid(uint32_t slot);
int64_t a64_mmu_map_page(uint64_t *l3_pt, uint64_t va, uint16_t asid, uint64_t phys, int64_t pte_flags);
int64_t a64_mmu_tombstone_page(uint64_t *l3_pt, uint64_t va, uint16_t asid);
int64_t a64_mmu_classify_page(const uint64_t *l3_pt, uint64_t va);
int  a64_mmu_init_dom_tables(uint32_t slot, uint64_t *out_l0_pa, uint64_t **out_l3_pt);
void a64_mmu_clear_dom_tables(uint32_t slot);
int  cut1_end_locked(uint32_t slot, uint64_t expected_gen);
int64_t a64_alloc_dom_gen(void);

/* Assembly EL0/idle/shutdown trampolines (entry_a64.S) */
void a64_enter_el0(uint64_t entry_va, uint64_t sp_el0);
void a64_idle_el1_trampoline(void);
void a64_el1_psci_system_off(void);
void a64_el1_wfe_halt(void);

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
int  a64_virtio_bind_all_roles(void);
void a64_virtio_bind_owner(uint32_t slot_idx, int32_t owner_slot, uint64_t owner_gen);
void a64_virtio_reset_and_quarantine(uint32_t slot_idx);
int  a64_virtio_stage1_handoff_blk(void);
int  a64_virtio_slot_quarantined(uint32_t slot_idx);
int  a64_virtio_stage1_dma_quarantined(void);
int  a64_virtio_topology_valid(void);
int  a64_virtio_blk_read(uint32_t slot_idx, uint64_t sector, uint8_t *buf, uint32_t len);
int  a64_virtio_blk_write(uint32_t slot_idx, uint64_t sector, const uint8_t *buf, uint32_t len);
int  a64_virtio_blk_flush(uint32_t slot_idx);
int64_t a64_virtio_sys_blk_io(uint32_t caller_slot, uint32_t caller_dom_id, uint64_t caller_gen,
                              uint64_t op, uint64_t a1, uint64_t a2);

#ifdef A64_HOST_TEST
typedef int (*a64_host_blk_fn_t)(uint32_t slot_idx, uint32_t op, uint64_t sector,
                                 uint8_t *buf, uint32_t len);
typedef void (*a64_host_hook_fn_t)(void);
void a64_host_virtio_install_mock(a64_host_blk_fn_t fn,
                                  const uint8_t *mmio_slots, uint32_t num_slots);
void a64_host_virtio_inject_reset_fail(int fail);
void a64_host_virtio_set_sys_blk_hook(a64_host_hook_fn_t hook);
uint32_t a64_host_virtio_release_reset_count(void);
void a64_host_set_boot_info(const a64_boot_info_t *bi);
void a64_host_set_floor_pre_write_hook(a64_host_hook_fn_t hook);
void a64_host_reset_kernel_state(void);
int  a64_host_dom_ram_is_zero(uint32_t snap_idx);
int  a64_host_get_snapshot(uint32_t dom_id, const uint8_t **out_elf, uint64_t *out_len);
#endif

/* Kernel syscall, capability, AOSFLR1 floor, Stage-1 & exception dispatch (kernel_a64.c) */
int  a64_cap_permit(const a64_dom_t *caller, uint64_t cap_handle, uint32_t req_obj, uint32_t req_perm);
int  a64_floor_mirror_verify(const a64_floor_mirror_t *m);
int  a64_floor_read_dual(a64_floor_state_t *out);
int64_t a64_floor_advance_commit(uint64_t *outcome_out);
int64_t a64_stage1_verify_hybrid_pq(const uint8_t aosu1_hash[32],
                                    const uint8_t *sig_buf, uint64_t sig_buf_len,
                                    uint64_t *out_n_valid);
int  a64_capstone_stage1_verify(void);
int64_t a64_spawn_certified_domain(uint32_t dom_id);
int  a64_domain_reap_cut2(uint32_t slot);
int  a64_boot_or_halt(void);
void a64_idle_el1(void);
void a64_el1_fatal_fault(uint64_t esr, uint64_t far, uint64_t elr);
void a64_handle_el0_sync(a64_trap_frame_t *tf, uint64_t esr);
void a64_handle_svc(a64_trap_frame_t *tf, uint64_t esr);
void a64_handle_irq(a64_trap_frame_t *tf);
void a64_kernel_main(uint64_t dtb_pa);

extern a64_dom_t g_doms[ST_ND];
extern a64_percpu_t g_percpu[A64_MAX_CPUS];
extern a64_spinlock_t g_sched_lock;
extern a64_spinlock_t g_permit_lock;
extern a64_spinlock_t g_frame_lock;
extern uint32_t g_health_state;
extern uint32_t g_health_dirty;
extern uint64_t g_next_dom_gen;
extern uint64_t g_boot_flags;
extern uint32_t g_kernel_snapshot_valid;
extern uint32_t g_stage1_dma_quarantined;
extern uint8_t a64_pq_scratch[A64_MLDSA65_SCRATCH_BYTES];
extern a64_el1_fault_info_t g_el1_fatal_fault;

#endif /* ALIEN_OS_UNIFIED_A64_H */
