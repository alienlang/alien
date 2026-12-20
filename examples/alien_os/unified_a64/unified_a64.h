/* examples/alien_os/unified_a64/unified_a64.h -- Tier-2 freestanding EL1/EL0 AArch64 microkernel ABI.
 * Implements docs/ALIEN-OS-UNIFIED-A64-DESIGN.md (v13, CAPSTONE-A64-V1). */
#ifndef ALIEN_OS_UNIFIED_A64_H
#define ALIEN_OS_UNIFIED_A64_H

#include <stdint.h>
#include <stddef.h>

#define A64_IPC_ABI_ONLY 1
#include "user_a64_rt.h"
#undef A64_IPC_ABI_ONLY

/* Architectural address map & TCR/MAIR constants. */
#define A64_PHYS_MAP_BASE    0xffff000000000000ULL
#define A64_KERNEL_VA_BASE   0xffff000040000000ULL
#define A64_RAM_PA_BASE      0x0000000040000000ULL
#define A64_BOOT_INFO_GPA    0x0000000043fff000ULL
#define A64_DMA_PA_BASE      0x0000000044000000ULL
#define A64_U_LO             0x0000000000400000ULL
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

#define A64_MAIR_VALUE       0x00000000004400FFULL
#define A64_TCR_VALUE        ((16ULL << 0) | (1ULL << 8) | (1ULL << 10) | (3ULL << 12) | (0ULL << 14) | \
                              (16ULL << 16) | (1ULL << 24) | (1ULL << 26) | (3ULL << 28) | (2ULL << 30))
#define A64_SPSR_EL1H_PAN    (0x5ULL | (1ULL << 22))

/* Pinned QEMU virt-8.2 MMIO & GICv3 INTIDs (INTID = 32 + SPI) */
#define A64_GICD_BASE        0x08000000ULL
#define A64_GICR_BASE        0x080a0000ULL
#define A64_GICR_STRIDE      0x00020000ULL
#define A64_GICR_STRIDE_V4   0x00040000ULL
#define A64_GICR_REGION_LEN  ((uint64_t)A64_MAX_CPUS * A64_GICR_STRIDE_V4)
#define A64_VIRTIO_BASE      0x0a000000ULL
#define A64_VIRTIO_STRIDE    0x00000200ULL
#define A64_VIRTIO_SLOTS     3U
#define A64_VIRTIO_SCAN_MAX  32U
#define A64_VSLOT_RELEASE    0U
#define A64_VSLOT_NET        1U
#define A64_VSLOT_FLOOR      2U
#define A64_INTID_BLK        48U
#define A64_OWNER_KERNEL     (-1)
#define A64_OWNER_NONE       (-2)

#define A64_DOM_INIT         2U
#define A64_DOM_FILES        3U
#define A64_DOM_BLK          40U
#define A64_DOM_NIC          46U

#define A64_DMA_BLK_PA       0x44000000ULL
#define A64_DMA_NET_PA       0x44100000ULL
#define A64_DMA_FLOOR_PA     0x44200000ULL
#define A64_DMA_STAGE1_PA    0x44300000ULL

#define A64_MAX_SNAPS        4U
#define A64_MAX_ELF_BYTES    262144U
#define A64_PG_SZ            4096ULL
#define A64_FLOOR_MMIO_BASE  (A64_VIRTIO_BASE + (2ULL * A64_VIRTIO_STRIDE))
#define A64_FLOOR_MIRROR0_SEC 0ULL
#define A64_FLOOR_MIRROR1_SEC 8ULL

#define A64_PTE_F_W          1LL
#define A64_PTE_F_USER       4LL
#define A64_IPC_F_MOVE_PAGE  1ULL
#define A64_IPC_Q_CAP        8U
#define A64_CAP_SLOTS        16U

#define SYS_IPC_SEND_MOVE    6U
#define AOS_OK               0LL
#define AOS_EPERM            (-1LL)
#define AOS_EIO              (-5LL)
#define AOS_EINVAL           (-22LL)
#define AOS_EBUSY            (-16LL)
#define AOS_EFAULT           (-14LL)
#define AOS_ENOMEM           (-12LL)
#define AOS_ESTALE           (-116LL)

#define A64_MLDSA65_PK_BYTES       1952ULL
#define A64_MLDSA65_SCRATCH_MIN    16384ULL
#define A64_MLDSA65_SCRATCH_BYTES  65536ULL

#define ST_ND                16U
#define A64_MAX_CPUS         4U
#define A64_MAX_DOM_GEN      ((1ULL << 52) - 1ULL)
#define G_A64_BOOT_INFO_FLAG_CAPSTONE (1ULL << 0)

#define DS_FREE              0U
#define DS_RUNNABLE          1U
#define DS_RUNNING           2U
#define DS_BLOCKED           3U
#define DS_DYING             4U

#define HEALTH_LIVE                     1U
#define HEALTH_DEGRADED                 2U
#define HEALTH_ADVANCING                3U
#define HEALTH_COMMITTED                4U

/* Floor advance commit outcomes returned via a64_floor_advance_commit(). */
#define A64_OUTCOME_NOT_ISSUED           0ULL
#define A64_OUTCOME_COMMITTED            1ULL
#define A64_OUTCOME_ISSUED_INDETERMINATE 3ULL

/* Hybrid PQ SigBlock framing & error constants (Section 2.5). */
#define A64_SIGBLK_STMT_BYTES            40ULL
#define A64_SIGBLK_PQ_INPUT_BYTES        3353ULL
#define A64_SIGBLK_ERR_FRAME             (-14LL)
#define CAP_A64_AOST1_KEYS_SLICE         (a64_os_keys_rodata + A64_MLDSA65_PK_BYTES)

/* Unified 8-byte-aligned kernel atomic state & spinlocks operated on by Typed Alien-S atomics. */
typedef struct {
  uint64_t sched_lock;              /*   0 */
  uint64_t permit_lock;             /*   8 */
  uint64_t frame_lock;              /*  16 */
  uint64_t vio_blk_lock;            /*  24 */
  uint64_t health_state;            /*  32 */
  uint64_t health_dirty;            /*  40 */
  uint64_t next_dom_gen;            /*  48 */
  uint64_t boot_flags;              /*  56 */
  uint64_t kernel_snapshot_valid;   /*  64 */
  uint64_t stage1_dma_quarantined;  /*  72 */
  uint64_t virtio_topology_ok;      /*  80 */
  uint64_t floor_advance_busy;      /*  88 */
  uint64_t floor_seq;               /*  96 */
  uint64_t aosu1_svn;               /* 104 */
  uint64_t blk_cand_cnt;            /* 112 */
  uint64_t gic_ready;               /* 120 */
  uint64_t host_cpu_id;             /* 128 */
  uint64_t host_ipc_wait_blocked;   /* 136 */
  uint64_t host_release_resets;     /* 144 */
  uint64_t host_inject_reset_fail;  /* 152 */
  uint64_t host_mmio_count;         /* 160 */
  uint64_t floor_valid;             /* 168 */
  uint64_t floor_active_mirror;     /* 176 */
  uint64_t floor_st_seq;            /* 184 */
  uint64_t floor_ver;               /* 192 */
  uint64_t _reserved;               /* 200 */
} a64_kstate_t;

_Static_assert(sizeof(a64_kstate_t) == 208U && A64_MAX_CPUS == 4U &&
                 offsetof(a64_kstate_t, sched_lock) == 0U &&
                 offsetof(a64_kstate_t, permit_lock) == 8U &&
                 offsetof(a64_kstate_t, frame_lock) == 16U &&
                 offsetof(a64_kstate_t, vio_blk_lock) == 24U &&
                 offsetof(a64_kstate_t, health_state) == 32U &&
                 offsetof(a64_kstate_t, health_dirty) == 40U &&
                 offsetof(a64_kstate_t, next_dom_gen) == 48U &&
                 offsetof(a64_kstate_t, boot_flags) == 56U &&
                 offsetof(a64_kstate_t, kernel_snapshot_valid) == 64U &&
                 offsetof(a64_kstate_t, stage1_dma_quarantined) == 72U &&
                 offsetof(a64_kstate_t, virtio_topology_ok) == 80U &&
                 offsetof(a64_kstate_t, floor_advance_busy) == 88U &&
                 offsetof(a64_kstate_t, floor_seq) == 96U &&
                 offsetof(a64_kstate_t, aosu1_svn) == 104U &&
                 offsetof(a64_kstate_t, blk_cand_cnt) == 112U &&
                 offsetof(a64_kstate_t, gic_ready) == 120U &&
                 offsetof(a64_kstate_t, host_cpu_id) == 128U &&
                 offsetof(a64_kstate_t, host_ipc_wait_blocked) == 136U &&
                 offsetof(a64_kstate_t, host_release_resets) == 144U &&
                 offsetof(a64_kstate_t, host_inject_reset_fail) == 152U &&
                 offsetof(a64_kstate_t, host_mmio_count) == 160U &&
                 offsetof(a64_kstate_t, floor_valid) == 168U &&
                 offsetof(a64_kstate_t, floor_active_mirror) == 176U &&
                 offsetof(a64_kstate_t, floor_st_seq) == 184U &&
                 offsetof(a64_kstate_t, floor_ver) == 192U,
               "a64_kstate_t offsets must match a64_os_{ipc,stage1,virtio}_leaves.aln");

#define KS_SCHED_LOCK   0LL
#define KS_PERMIT_LOCK  8LL
#define KS_FRAME_LOCK   16LL
#define KS_HEALTH_STATE 32LL
#define KS_SNAP_VALID   64LL
#define KS_S1_DMA_QUAR  72LL
#define KS_VIO_TOPO_OK  80LL

typedef struct {
  uint8_t  magic[8];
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
  uint64_t src_word;
  uint8_t  move_slot_idx;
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
  uint64_t mmio_base;
  uint32_t intid;
  uint32_t bound;
} a64_blk_cand_t;

typedef struct {
  uint32_t ready;
  uint32_t handed_off;
  uint16_t avail_idx;
  uint16_t last_used;
  uint64_t kernel_dma_pa;
} a64_kblk_ring_t;

/* Contiguous VirtIO-MMIO state block operated on by Typed Alien-S leaves (a64_os_virtio_leaves.aln). */
typedef struct {
  uint8_t           sys_blk_bounce[A64_PG_SZ];
  a64_virtio_slot_t vslots[A64_VIRTIO_SLOTS];
  a64_kblk_ring_t   kblk_rings[A64_VIRTIO_SLOTS];
  a64_blk_cand_t    blk_cands[4];
} a64_vio_state_t;

typedef struct {
  uint32_t valid;
  uint32_t active_mirror;
  uint64_t seq;
  uint64_t floor_ver;
} a64_floor_state_t;

_Static_assert(sizeof(a64_boot_info_t) == 56U &&
                 offsetof(a64_boot_info_t, magic) == 0U &&
                 offsetof(a64_boot_info_t, version) == 8U &&
                 offsetof(a64_boot_info_t, flags) == 16U &&
                 offsetof(a64_boot_info_t, kernel_sha256) == 24U &&
                 sizeof(a64_trap_frame_t) == 272U &&
                 offsetof(a64_trap_frame_t, x) == 0U &&
                 offsetof(a64_trap_frame_t, sp_el0) == 248U &&
                 offsetof(a64_trap_frame_t, elr_el1) == 256U &&
                 offsetof(a64_trap_frame_t, spsr_el1) == 264U &&
                 sizeof(a64_el1_fault_info_t) == 32U &&
                 offsetof(a64_el1_fault_info_t, occurred) == 0U &&
                 offsetof(a64_el1_fault_info_t, cpu_id) == 4U &&
                 offsetof(a64_el1_fault_info_t, esr) == 8U &&
                 offsetof(a64_el1_fault_info_t, far) == 16U &&
                 offsetof(a64_el1_fault_info_t, elr) == 24U &&
                 sizeof(a64_percpu_t) == 24U &&
                 offsetof(a64_percpu_t, loaded_slot) == 0U &&
                 offsetof(a64_percpu_t, cur_dom_dying) == 4U &&
                 offsetof(a64_percpu_t, loaded_gen) == 8U &&
                 offsetof(a64_percpu_t, in_dom_syscall) == 16U &&
                 sizeof(a64_floor_state_t) == 24U &&
                 offsetof(a64_floor_state_t, valid) == 0U &&
                 offsetof(a64_floor_state_t, active_mirror) == 4U &&
                 offsetof(a64_floor_state_t, seq) == 8U &&
                 offsetof(a64_floor_state_t, floor_ver) == 16U,
               "Boot/trap/fault/percpu/floor struct layouts must match Typed Alien-S leaves");

/* Named leaf dispatcher opcodes (eliminating raw integer literals across C call sites). */
#define A64_KS_OP_LOAD_ACQ       0LL
#define A64_KS_OP_STORE_REL      1LL
#define A64_KS_OP_ALLOC_DOM_GEN  2LL
#define A64_KS_OP_LOCK_PAIR      3LL
#define A64_KS_OP_UNLOCK_PAIR    4LL
#define A64_KS_OP_LOCK_ALL       5LL
#define A64_KS_OP_UNLOCK_ALL     6LL

#define A64_GIC_OP_RESET         0LL
#define A64_GIC_OP_SET_READY     1LL
#define A64_GIC_OP_SET_OWNER     2LL
#define A64_GIC_OP_GET_READY     3LL

#define A64_VIO_CTL_CLEAR        0LL
#define A64_VIO_CTL_PROBE_INIT   1LL
#define A64_VIO_CTL_SLOT_QUAR    2LL
#define A64_VIO_CTL_S1_DMA_QUAR  3LL
#define A64_VIO_CTL_TOPO_VALID   4LL
#define A64_VIO_CTL_MARK_QUAR    5LL
#define A64_VIO_CTL_HANDOFF_PRE  6LL
#define A64_VIO_CTL_HANDOFF_FIN  7LL
#define A64_VIO_CTL_BIND_PRE     8LL
#define A64_VIO_CTL_BIND_POST    9LL
#define A64_VIO_CTL_BOUNCE_EXIT  10LL

#define A64_VIO_OP_PROBE_STEP    1ULL
#define A64_VIO_OP_BIND_ROLE     2ULL
#define A64_VIO_OP_OWNER_SET     3ULL
#define A64_VIO_OP_BLK_ADMIT     4ULL
#define A64_VIO_OP_BOUNCE_ENTER  5ULL
#define A64_VIO_OP_LOAD_OWNER    6ULL

#define A64_FLR_PH_BEGIN         0ULL
#define A64_FLR_PH_GATE          1ULL
#define A64_FLR_PH_FINISH        2ULL

#define A64_S1_OP_CHECK_ENTRY    1ULL
#define A64_S1_OP_FLOOR_LOAD     2ULL
#define A64_S1_OP_MEMEQ32        3ULL
#define A64_S1_OP_DIGESTS_SIZES  5ULL
#define A64_S1_OP_INIT_CID       6ULL

extern a64_kstate_t g_kstate;
extern a64_dom_t g_doms[ST_ND];
extern a64_percpu_t g_percpu[A64_MAX_CPUS];
extern uint8_t a64_pq_scratch[A64_MLDSA65_SCRATCH_BYTES];
extern a64_el1_fault_info_t g_el1_fatal_fault;
extern const uint64_t g_idle_ttbr0_pg[512];
extern const uint8_t a64_os_keys_rodata[2048];
extern const uint8_t CAP_A64_AOST1_ML_PK[1952];
extern const uint8_t CAP_A64_AOST1_PLAT_KEY_ID[32];

static inline uint64_t a64_kva_to_pa(const void *p) {
  uint64_t va = (uint64_t)(uintptr_t)p;
  if (va >= A64_KERNEL_VA_BASE) {
    va -= (A64_KERNEL_VA_BASE - A64_RAM_PA_BASE);
  }
  return va & 0x0000fffffffff000ULL;
}

/* Shared Typed Alien-S atomic kstate/lock helper (a64_os_ipc_leaves.aln). */
extern int64_t aos_a64_kstate_op(uint8_t *ks, uint64_t klen, int64_t op, int64_t off, int64_t val);
extern int64_t aos_a64_memzero_u64(uint8_t *buf, uint64_t len);
#define KS_OP(op, off, val) aos_a64_kstate_op((uint8_t *)&g_kstate, sizeof(g_kstate), (op), (off), (val))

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

static inline uint32_t a64_cpu_id_raw(void) {
#ifdef A64_HOST_TEST
  return (g_kstate.host_cpu_id < A64_MAX_CPUS) ? (uint32_t)g_kstate.host_cpu_id : 0U;
#else
  uint64_t id = 0ULL;
  __asm__ volatile("mrs %0, tpidr_el1" : "=r"(id));
  return (id < A64_MAX_CPUS) ? (uint32_t)id : (uint32_t)A64_MAX_CPUS;
#endif
}

#ifdef A64_HOST_TEST
extern uint32_t g_host_tlbi_asid_cnt[ST_ND];
static inline uint32_t a64_cpu_id(void) {
  return (g_kstate.host_cpu_id < A64_MAX_CPUS) ? (uint32_t)g_kstate.host_cpu_id : 0U;
}
#else
static inline uint32_t a64_cpu_id(void) {
  uint64_t id = 0ULL;
  __asm__ volatile("mrs %0, tpidr_el1" : "=r"(id));
  if (id >= A64_MAX_CPUS) {
    for (;;) {
      __asm__ volatile("wfe");
    }
  }
  return (uint32_t)id;
}
#endif

/* Compiled Typed Alien-S Tier-2 Capstone & Platform AArch64 leaves (a64_tier2_leaves.o) */
extern int64_t cap_sha256(const uint8_t *msg, uint64_t mlen, uint8_t *out, uint64_t olen,
                          uint8_t *scr, uint64_t slen);
extern int64_t cap_crc32c(const uint8_t *buf, uint64_t buf_len, int64_t blen);
extern int64_t cap_ed25519_verify(const uint8_t *pksig, uint64_t plen, const uint8_t *msg, uint64_t mlen,
                                  uint8_t *scr, uint64_t slen);
extern int64_t cap_aosc_valid(const uint8_t *buf, uint64_t buf_len);
extern int64_t cap_aosc_check(const uint8_t *buf, uint64_t buf_len);
extern int64_t cap_aosslot1_frame_check(const uint8_t *hdr, uint64_t hdr_len, int64_t slot_cap);
extern int64_t cap_aosb1_leaf(const uint8_t *chunk, uint64_t clen, uint8_t *out, uint64_t olen,
                              uint8_t *scr, uint64_t slen);
extern int64_t cap_aosb1_node(const uint8_t *ch, uint64_t clen, uint8_t *out, uint64_t olen,
                              uint8_t *scr, uint64_t slen);
extern int64_t cap_ba_release_admit(const uint8_t *args, uint64_t args_len);
extern int64_t cap_hybrid_sig_count(const uint8_t *args, uint64_t args_len);
extern int64_t cap_mldsa65_verify(const uint8_t *pk, uint64_t pklen, const uint8_t *ms, uint64_t tlen,
                                  uint8_t *scr, uint64_t slen);
extern int64_t elf_hdr_check_a64(const uint8_t *img, uint64_t img_len);
extern int64_t a64_pte_encode(int64_t phys, int64_t flags);
extern int64_t a64_pte_tombstone(void);
extern int64_t a64_pte_classify(int64_t pte);

/* Compiled Typed Alien-S HW-HAL AArch64 leaves (a64_hal_leaves.aln -> a64_hal_leaves.o) */
extern int64_t hal_a64_gic_redist_wake(uint8_t *gicr_ptr, uint64_t gicr_len, int64_t aff32);
extern int64_t hal_a64_gic_dist_enable(uint8_t *gicd_ptr, uint64_t gicd_len);
extern int64_t hal_a64_gic_spi_enable(uint8_t *gicd_ptr, uint64_t gicd_len, int64_t intid);
extern int64_t hal_a64_gic_intid_allowed(const uint8_t *owners, uint64_t olen, int64_t cslot, int64_t intid);
extern int64_t hal_a64_gic_cpu_init(void);
extern int64_t hal_a64_gic_send_sgi0(int64_t target_mask);
extern int64_t hal_a64_gic_ack(void);
extern int64_t hal_a64_gic_eoi(int64_t intid);
extern int64_t hal_a64_gic_mpidr_aff(void);
extern int64_t hal_a64_virtio_probe_slot(const uint8_t *mmio_ptr, uint64_t mmio_len);
extern int64_t hal_a64_virtio_role_classify(int64_t sector0_magic_le);
extern int64_t hal_a64_virtio_reset_slot(uint8_t *mmio_ptr, uint64_t mmio_len);
extern int64_t hal_a64_virtio_io_admit(int64_t cslot, int64_t op, int64_t mbase, int64_t oslot, int64_t quar);

/* MMU, GICv3, VirtIO-MMIO, EL0 trampolines, and kernel entry points */
void a64_el1_init_cpu_id(void);
void a64_el1_enable_irq_pan(void);
void a64_el1_wfi(void);
void a64_mmu_init_el1(void);
void a64_mmu_switch_ttbr0_idle(void);
void a64_ttbr0_activate(uint64_t pt_pa, uint16_t asid);
void a64_tlbi_asid(uint32_t slot);
int64_t a64_mmu_map_page(uint64_t *l3_pt, uint64_t va, uint16_t asid, uint64_t phys, int64_t pte_flags);
int64_t a64_mmu_tombstone_page(uint64_t *l3_pt, uint64_t va, uint16_t asid);
int64_t a64_mmu_classify_page(const uint64_t *l3_pt, uint64_t va);
int  a64_mmu_init_dom_tables(uint32_t slot, uint64_t *out_l0_pa, uint64_t **out_l3_pt);
void a64_mmu_clear_dom_tables(uint32_t slot);
int  cut1_end_locked(uint32_t slot, uint64_t expected_gen);
int64_t a64_alloc_dom_gen(void);

void a64_enter_el0(uint64_t entry_va, uint64_t sp_el0);
void a64_idle_el1_trampoline(void);
void a64_el1_psci_system_off(void);
void a64_el1_wfe_halt(void);

int  a64_gicv3_init(void);
int  a64_gicv3_init_secondary(void);
int  a64_gicv3_bind_spi(uint32_t intid, int32_t owner_slot);
void a64_gicv3_send_sgi0(uint64_t target_mask);
uint32_t a64_gicv3_ack(void);
void a64_gicv3_eoi(uint32_t intid);
int  a64_gicv3_intid_allowed(uint32_t caller_slot, uint32_t intid);

int  a64_virtio_probe_all(void);
int  a64_virtio_bind_all_roles(void);
void a64_virtio_bind_owner(uint32_t slot_idx, int32_t owner_slot, uint64_t owner_gen);
int  a64_virtio_stage1_handoff_blk(void);
int  a64_virtio_slot_quarantined(uint32_t slot_idx);
int  a64_virtio_stage1_dma_quarantined(void);
int  a64_virtio_topology_valid(void);
int  a64_virtio_blk_read(uint32_t slot_idx, uint64_t sector, uint8_t *buf, uint32_t len);
int  a64_virtio_blk_write(uint32_t slot_idx, uint64_t sector, const uint8_t *buf, uint32_t len);
int  a64_virtio_blk_flush(uint32_t slot_idx);
int64_t a64_virtio_sys_blk_io(uint32_t cslot, uint32_t cdom, uint64_t cgen, uint64_t op, uint64_t a1, uint64_t a2);

int  a64_cap_permit(const a64_dom_t *caller, uint64_t cap_handle, uint32_t req_obj, uint32_t req_perm);
int  a64_floor_read_dual(a64_floor_state_t *out);
int64_t a64_floor_advance_commit(uint64_t *outcome_out);
int64_t a64_stage1_verify_hybrid_pq(const uint8_t aosu1_hash[32], const uint8_t *sig_buf,
                                    uint64_t sig_buf_len, uint64_t *out_n_valid);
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

#ifdef A64_HOST_TEST
typedef int (*a64_host_blk_fn_t)(uint32_t slot_idx, uint32_t op, uint64_t sector, uint8_t *buf, uint32_t len);
typedef void (*a64_host_hook_fn_t)(void);
void a64_host_virtio_set_blk_cb(a64_host_blk_fn_t fn);
void a64_host_virtio_set_sys_blk_hook(a64_host_hook_fn_t hook);
void a64_host_set_boot_info(const a64_boot_info_t *bi);
void a64_host_set_floor_pre_write_hook(a64_host_hook_fn_t hook);
extern uint8_t g_host_mmio_slots[A64_VIRTIO_SCAN_MAX][A64_VIRTIO_STRIDE];
extern a64_vio_state_t g_vio;
#endif

#endif /* ALIEN_OS_UNIFIED_A64_H */
