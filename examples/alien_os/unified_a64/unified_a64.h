/* examples/alien_os/unified_a64/unified_a64.h -- Tier-2 freestanding EL1/EL0 AArch64 microkernel
 * ABI. Implements docs/ALIEN-OS-UNIFIED-A64-DESIGN.md (v13, CAPSTONE-A64-V1). */
#ifndef ALIEN_OS_UNIFIED_A64_H
#define ALIEN_OS_UNIFIED_A64_H

#include <stddef.h>
#include <stdint.h>

/* Architectural address map & TCR/MAIR constants (anchors verified by
 * run_os_hal_capstone_a64_test). */
#define A64_PHYS_MAP_BASE 0xffff000000000000ULL
/* clang-format off */
#define A64_KERNEL_VA_BASE   0xffff000040000000ULL
#define A64_GICR_STRIDE_V4   0x00040000ULL
#define A64_GICR_REGION_LEN  ((uint64_t)A64_MAX_CPUS * A64_GICR_STRIDE_V4)
/* clang-format on */
#define A64_RAM_PA_BASE 0x0000000040000000ULL
#define A64_BOOT_INFO_GPA 0x0000000043fff000ULL
#define A64_DMA_PA_BASE 0x0000000044000000ULL
#define A64_U_LO 0x0000000000400000ULL
#define A64_U_ELF_HI 0x0000000000500000ULL
#define A64_U_HEAP_LO 0x0000000000500000ULL
#define A64_U_HEAP_HI 0x00000000005ff000ULL
#define A64_U_STACK_PG_VA 0x00000000005ff000ULL
#define A64_U_HI 0x0000000000600000ULL
#define A64_IPC_SRC_DOM_MASK 0xfffULL
#define A64_IPC_SRC_GEN_SHIFT 12U
#define A64_MAIR_VALUE 0x00000000004400FFULL
#define A64_TCR_VALUE                                                                              \
  ((16ULL << 0) | (1ULL << 8) | (1ULL << 10) | (3ULL << 12) | (16ULL << 16) | (1ULL << 24) |       \
   (1ULL << 26) | (3ULL << 28) | (2ULL << 30))
#define A64_SPSR_EL1H_PAN (0x5ULL | (1ULL << 22))
#define A64_GICD_BASE 0x08000000ULL
#define A64_GICR_BASE 0x080a0000ULL
#define A64_GICR_STRIDE 0x00020000ULL
#define A64_VIRTIO_BASE 0x0a000000ULL
#define A64_VIRTIO_STRIDE 0x00000200ULL
#define A64_VIRTIO_SLOTS 3U
#define A64_VIRTIO_SCAN_MAX 32U
#define A64_OWNER_KERNEL (-1)
#define A64_OWNER_NONE (-2)
#define A64_DOM_NIC 46U
#define A64_DMA_BLK_PA 0x44000000ULL
#define A64_DMA_NET_PA 0x44100000ULL
#define A64_DMA_FLOOR_PA 0x44200000ULL
#define A64_DMA_STAGE1_PA 0x44300000ULL
#define A64_MAX_SNAPS 4U
#define A64_MAX_ELF_BYTES 262144U
#define A64_PG_SZ 4096ULL
#define A64_IPC_Q_CAP 8U
#define A64_CAP_SLOTS 16U
#define ST_ND 16U
#define A64_MAX_CPUS 4U
#define A64_MAX_DOM_GEN ((1ULL << 52) - 1ULL)
#define G_A64_BOOT_INFO_FLAG_CAPSTONE (1ULL << 0)
#define HEALTH_LIVE 1U
#define A64_MLDSA65_PK_BYTES 1952ULL
#define A64_MLDSA65_SCRATCH_MIN 16384ULL
#define A64_MLDSA65_SCRATCH_BYTES 65536ULL
#define A64_SIGBLK_STMT_BYTES 40ULL
#define A64_SIGBLK_PQ_INPUT_BYTES 3353ULL

typedef struct {
  uint64_t sched_lock, permit_lock, frame_lock, vio_blk_lock;
  uint64_t health_state, health_dirty, next_dom_gen, boot_flags;
  uint64_t kernel_snapshot_valid, stage1_dma_quarantined, virtio_topology_ok, floor_advance_busy;
  uint64_t floor_seq, aosu1_svn, blk_cand_cnt, gic_ready;
  uint64_t host_cpu_id, host_ipc_wait_blocked, host_release_resets, host_inject_reset_fail;
  uint64_t host_mmio_count, floor_valid, floor_active_mirror, floor_st_seq, floor_ver, _reserved;
} a64_kstate_t;

typedef struct {
  uint8_t magic[8];
  uint32_t version, _pad;
  uint64_t flags;
  uint8_t kernel_sha256[32];
} a64_boot_info_t;

typedef struct {
  uint64_t x[31], sp_el0, elr_el1, spsr_el1;
} a64_trap_frame_t;

typedef struct {
  uint32_t valid, obj_type, perms, _pad;
  uint64_t owner_gen;
} a64_cap_entry_t;

typedef struct {
  uint64_t msg, src_word;
  uint8_t move_slot_idx, _pad[7];
} a64_ipc_entry_t;

typedef struct {
  uint32_t used, d_state, dom_id, critical, ipc_closed, quarantined;
  uint32_t move_inflight_cnt, ring_reserved, ready_ver, snap_idx;
  uint16_t asid, mapped_pages;
  uint64_t dom_gen, loaded_cpu_mask, ttbr0_pa, entry_va, stack_va, *l3_pt;
  uint32_t move_slot_state[8];
  uint64_t move_slot_owner_gen[8], move_slot_pa[8], move_slot_va[8];
  uint32_t ipc_q_head, ipc_q_cnt;
  a64_ipc_entry_t ipc_q[A64_IPC_Q_CAP];
  uint8_t ipc_rep_valid[ST_ND];
  a64_ipc_entry_t ipc_rep_slot[ST_ND];
  a64_cap_entry_t caps[A64_CAP_SLOTS];
} a64_dom_t;

typedef struct {
  uint32_t occurred, cpu_id;
  uint64_t esr, far, elr;
} a64_el1_fault_info_t;

typedef struct {
  uint32_t loaded_slot, cur_dom_dying;
  uint64_t loaded_gen;
  uint32_t in_dom_syscall, _pad;
} a64_percpu_t;

typedef struct {
  uint64_t mmio_base;
  uint32_t intid, device_id;
  int32_t owner_slot;
  uint32_t dma_quarantined;
  uint64_t owner_gen, dma_pa, dma_gen;
} a64_virtio_slot_t;

typedef struct {
  uint64_t mmio_base;
  uint32_t intid, bound;
} a64_blk_cand_t;

typedef struct {
  uint32_t ready, handed_off;
  uint16_t avail_idx, last_used;
  uint64_t kernel_dma_pa;
} a64_kblk_ring_t;

typedef struct {
  uint8_t sys_blk_bounce[A64_PG_SZ];
  a64_virtio_slot_t vslots[A64_VIRTIO_SLOTS];
  a64_kblk_ring_t kblk_rings[A64_VIRTIO_SLOTS];
  a64_blk_cand_t blk_cands[4];
} a64_vio_state_t;

typedef struct {
  uint32_t valid, active_mirror;
  uint64_t seq, floor_ver;
} a64_floor_state_t;

_Static_assert(
    sizeof(a64_kstate_t) == 208U && A64_MAX_CPUS == 4U &&
        offsetof(a64_kstate_t, sched_lock) == 0U && offsetof(a64_kstate_t, permit_lock) == 8U &&
        offsetof(a64_kstate_t, frame_lock) == 16U && offsetof(a64_kstate_t, vio_blk_lock) == 24U &&
        offsetof(a64_kstate_t, health_state) == 32U &&
        offsetof(a64_kstate_t, health_dirty) == 40U &&
        offsetof(a64_kstate_t, next_dom_gen) == 48U && offsetof(a64_kstate_t, boot_flags) == 56U &&
        offsetof(a64_kstate_t, kernel_snapshot_valid) == 64U &&
        offsetof(a64_kstate_t, stage1_dma_quarantined) == 72U &&
        offsetof(a64_kstate_t, virtio_topology_ok) == 80U &&
        offsetof(a64_kstate_t, floor_advance_busy) == 88U &&
        offsetof(a64_kstate_t, floor_seq) == 96U && offsetof(a64_kstate_t, aosu1_svn) == 104U &&
        offsetof(a64_kstate_t, blk_cand_cnt) == 112U && offsetof(a64_kstate_t, gic_ready) == 120U &&
        offsetof(a64_kstate_t, host_cpu_id) == 128U &&
        offsetof(a64_kstate_t, host_ipc_wait_blocked) == 136U &&
        offsetof(a64_kstate_t, host_release_resets) == 144U &&
        offsetof(a64_kstate_t, host_inject_reset_fail) == 152U &&
        offsetof(a64_kstate_t, host_mmio_count) == 160U &&
        offsetof(a64_kstate_t, floor_valid) == 168U &&
        offsetof(a64_kstate_t, floor_active_mirror) == 176U &&
        offsetof(a64_kstate_t, floor_st_seq) == 184U && offsetof(a64_kstate_t, floor_ver) == 192U &&
        sizeof(a64_boot_info_t) == 56U && offsetof(a64_boot_info_t, magic) == 0U &&
        offsetof(a64_boot_info_t, version) == 8U && offsetof(a64_boot_info_t, flags) == 16U &&
        offsetof(a64_boot_info_t, kernel_sha256) == 24U && sizeof(a64_trap_frame_t) == 272U &&
        offsetof(a64_trap_frame_t, x) == 0U && offsetof(a64_trap_frame_t, sp_el0) == 248U &&
        offsetof(a64_trap_frame_t, elr_el1) == 256U &&
        offsetof(a64_trap_frame_t, spsr_el1) == 264U && sizeof(a64_el1_fault_info_t) == 32U &&
        offsetof(a64_el1_fault_info_t, occurred) == 0U &&
        offsetof(a64_el1_fault_info_t, cpu_id) == 4U && offsetof(a64_el1_fault_info_t, esr) == 8U &&
        offsetof(a64_el1_fault_info_t, far) == 16U && offsetof(a64_el1_fault_info_t, elr) == 24U &&
        sizeof(a64_percpu_t) == 24U && offsetof(a64_percpu_t, loaded_slot) == 0U &&
        offsetof(a64_percpu_t, cur_dom_dying) == 4U && offsetof(a64_percpu_t, loaded_gen) == 8U &&
        offsetof(a64_percpu_t, in_dom_syscall) == 16U && sizeof(a64_floor_state_t) == 24U &&
        offsetof(a64_floor_state_t, valid) == 0U &&
        offsetof(a64_floor_state_t, active_mirror) == 4U &&
        offsetof(a64_floor_state_t, seq) == 8U && offsetof(a64_floor_state_t, floor_ver) == 16U &&
        A64_DMA_BLK_PA == 0x44000000ULL && A64_DMA_NET_PA == 0x44100000ULL &&
        A64_DMA_FLOOR_PA == 0x44200000ULL && A64_DMA_STAGE1_PA == 0x44300000ULL &&
        A64_OWNER_KERNEL == -1 && A64_OWNER_NONE == -2,
    "Kernel struct layouts and DMA/owner constants must match Typed Alien-S leaves");

extern uint8_t a64_pq_scratch[A64_MLDSA65_SCRATCH_BYTES];
extern uint8_t g_s1[];
extern const uint8_t CAP_A64_AOST1_ML_PK[1952];

extern int64_t cap_sha256(const uint8_t *m, uint64_t ml, uint8_t *o, uint64_t ol, uint8_t *s,
                          uint64_t sl);
extern int64_t cap_crc32c(const uint8_t *b, uint64_t bl, int64_t n);
extern int64_t cap_ed25519_verify(const uint8_t *p, uint64_t pl, const uint8_t *m, uint64_t ml,
                                  uint8_t *s, uint64_t sl);
extern int64_t cap_aosc_valid(const uint8_t *b, uint64_t bl);
extern int64_t cap_aosc_check(const uint8_t *b, uint64_t bl);
extern int64_t cap_aosslot1_frame_check(const uint8_t *h, uint64_t hl, int64_t cap);
extern int64_t cap_aosb1_leaf(const uint8_t *c, uint64_t cl, uint8_t *o, uint64_t ol, uint8_t *s,
                              uint64_t sl);
extern int64_t cap_aosb1_node(const uint8_t *c, uint64_t cl, uint8_t *o, uint64_t ol, uint8_t *s,
                              uint64_t sl);
extern int64_t cap_ba_release_admit(const uint8_t *a, uint64_t al);
extern int64_t cap_hybrid_sig_count(const uint8_t *a, uint64_t al);
extern int64_t cap_mldsa65_verify(const uint8_t *pk, uint64_t pkl, const uint8_t *ms, uint64_t msl,
                                  uint8_t *s, uint64_t sl);
extern int64_t elf_hdr_check_a64(const uint8_t *img, uint64_t ilen);
extern int64_t a64_pte_encode(int64_t phys, int64_t flags);
extern int64_t a64_pte_tombstone(void);
extern int64_t a64_pte_classify(int64_t pte);
extern int64_t hal_a64_gic_redist_wake(uint8_t *p, uint64_t l, int64_t aff32);
extern int64_t hal_a64_gic_dist_enable(uint8_t *p, uint64_t l);
extern int64_t hal_a64_gic_spi_enable(uint8_t *p, uint64_t l, int64_t intid);
extern int64_t hal_a64_gic_intid_allowed(const uint8_t *o, uint64_t l, int64_t cs, int64_t id);
extern int64_t hal_a64_gic_cpu_init(void);
extern int64_t hal_a64_gic_send_sgi0(int64_t mask);
extern int64_t hal_a64_gic_ack(void);
extern int64_t hal_a64_gic_eoi(int64_t intid);
extern int64_t hal_a64_gic_mpidr_aff(void);
extern int64_t hal_a64_virtio_probe_slot(const uint8_t *p, uint64_t l);
extern int64_t hal_a64_virtio_role_classify(int64_t magic_le);
extern int64_t hal_a64_virtio_reset_slot(uint8_t *p, uint64_t l);
extern int64_t hal_a64_virtio_io_admit(int64_t cs, int64_t op, int64_t mb, int64_t os, int64_t q);

#endif /* ALIEN_OS_UNIFIED_A64_H */
