/* examples/alien_os/unified_a64/kernel_a64.c -- Tier-2 freestanding EL1 microkernel for CAPSTONE-A64-V1:
 *   - AOSFLR1 dual-mirror floor read/verify/atomic commit routed strictly through virtio_mmio_a64.c
 *   - Full Stage-1 verified boot (AOSC Slot A/B selection, AOSSLOT1, SIG-HYBRID-1 Ed25519, AOSU1 +
 *     6 arch-pinned policy digests, AOSB1 chunk Merkle CID, elf_hdr_check_a64) calling the 64 linked
 *     MIR-verified Tier-2 AArch64 leaves, with pre-handoff release blk reset
 *   - Certified EL0 domain bootstrap (init=2, files=3, blk_drv=40, nic_drv=46) in low user VA
 *     [0x00400000, 0x00600000) with strict W^X BBM tables, capability enforcement, duplicate dom_id
 *     rejection (-EEXIST), and real Cut-2 slot reclamation (a64_domain_reap_cut2)
 *   - Syscall 0..26 dispatch (9/18/21/22 disabled), Cut-1/Cut-2 quiescence, and zero FP/SIMD EL1. */
#include "unified_a64.h"
#include "capstone_a64_mlpk.h"
#include "capstone_a64_sigblk.h"

#ifdef A64_HOST_TEST
#include <string.h>
#endif

/* ---- Arch-pinned CAPSTONE-A64-V1 release anchor & 6 policy digests (os_capstone_pack.aln --arch aarch64) ---- */
static const uint8_t CAP_A64_AOST1_ED_PK[32] = {
  0x93, 0xd7, 0x50, 0x01, 0x8a, 0x09, 0xa7, 0xb2, 0x3e, 0x93, 0x09, 0x1e,
  0xd7, 0x8e, 0xe2, 0x59, 0x04, 0x07, 0xd6, 0x49, 0xcc, 0x26, 0x20, 0x14,
  0x31, 0xeb, 0x1d, 0x98, 0x29, 0xca, 0x7a, 0xfd
};

static const uint8_t CAP_A64_AOST1_KEY_ID[32] = {
  0xe7, 0xc1, 0x65, 0x4a, 0x94, 0x08, 0x60, 0x86, 0xa7, 0xa4, 0x81, 0x5b,
  0x80, 0xd1, 0xb0, 0x76, 0x3b, 0xde, 0x39, 0xac, 0xcc, 0xde, 0x91, 0x78,
  0x34, 0xb6, 0x93, 0xaf, 0x04, 0xdb, 0x3b, 0x2e
};

static const uint8_t CAP_A64_DIGEST_AOSP1[32] = {
  0x7f, 0x60, 0x9b, 0x74, 0x67, 0xc6, 0x15, 0x77, 0x94, 0xba, 0x55, 0x3a,
  0x85, 0x11, 0x11, 0xfc, 0xe3, 0x70, 0xd6, 0xd2, 0xe2, 0x32, 0x57, 0xef,
  0x2c, 0x5b, 0xbd, 0xb8, 0x9a, 0xde, 0x55, 0x35
};

static const uint8_t CAP_A64_DIGEST_AOSBS1[32] = {
  0x86, 0x47, 0x57, 0x3e, 0x37, 0x2b, 0x71, 0x49, 0x12, 0x5d, 0x01, 0x39,
  0xf1, 0x76, 0x35, 0x32, 0x71, 0xa1, 0x53, 0xb9, 0xff, 0xce, 0xa9, 0xb4,
  0x49, 0x4a, 0x96, 0x9e, 0xd7, 0x10, 0x74, 0x71
};

static const uint8_t CAP_A64_DIGEST_AOSN1_A64[32] = {
  0x1c, 0xee, 0xc3, 0x38, 0xc3, 0x6a, 0x31, 0x2f, 0x54, 0x07, 0x05, 0xff,
  0x99, 0xf1, 0x2e, 0x51, 0xcd, 0xc3, 0xf7, 0x3e, 0x42, 0x6f, 0x3f, 0x25,
  0x4a, 0xb3, 0x47, 0x97, 0xb7, 0x1e, 0x71, 0x81
};

static const uint8_t CAP_A64_DIGEST_AOSI1_A64[32] = {
  0xe8, 0xc2, 0x60, 0xe6, 0xf5, 0x7a, 0x0d, 0x06, 0x80, 0x5b, 0x81, 0x1e,
  0xbc, 0x91, 0x60, 0xa6, 0x74, 0xbc, 0xa1, 0x99, 0x20, 0x86, 0xe3, 0xe8,
  0x32, 0x9e, 0xcf, 0x96, 0x4c, 0x56, 0x5e, 0xa1
};

static const uint8_t CAP_A64_DIGEST_AOSD1[32] = {
  0x22, 0x7a, 0x5f, 0x41, 0x99, 0x01, 0xe8, 0x1e, 0x09, 0xb7, 0x8e, 0xc1,
  0x41, 0xd0, 0x88, 0x4c, 0x5e, 0x82, 0xca, 0x15, 0x67, 0x41, 0x07, 0xe1,
  0xde, 0x36, 0x4d, 0x95, 0x75, 0x5a, 0x96, 0x2b
};

static const uint8_t CAP_A64_DIGEST_AOSH1_A64[32] = {
  0x93, 0x5d, 0x9a, 0xc5, 0x68, 0xdd, 0xab, 0x77, 0xf4, 0xac, 0x57, 0xad,
  0x74, 0x0b, 0x3c, 0x4c, 0x21, 0x68, 0x19, 0x48, 0xec, 0x48, 0x8a, 0x69,
  0x8d, 0xb5, 0x76, 0x16, 0x01, 0x0a, 0xdc, 0x23
};

typedef struct {
  uint32_t dom_id;
  uint32_t critical;
  const char *app_id;
} a64_svc_desc_t;

static const a64_svc_desc_t g_a64_svc_table[3] = {
  { A64_DOM_BLK,   1U, "org.alienos.blk-drv" },
  { A64_DOM_FILES, 1U, "org.alienos.files"   },
  { A64_DOM_NIC,   0U, "org.alienos.nic-drv" },
};

/* Compile-time layout invariants: A64_BOOT_INFO_GPA is 4 KiB-aligned, strictly above kernel's
 * 16 MiB L3 window and strictly below DMA; EL0 ELF / heap / stack windows are pairwise disjoint. */
_Static_assert((A64_BOOT_INFO_GPA & (A64_PG_SZ - 1ULL)) == 0ULL, "A64_BOOT_INFO_GPA must be 4 KiB aligned");
_Static_assert(A64_BOOT_INFO_GPA >= A64_RAM_PA_BASE + 0x01000000ULL, "A64_BOOT_INFO_GPA overlaps kernel L3 RAM window");
_Static_assert(A64_BOOT_INFO_GPA + A64_PG_SZ <= A64_DMA_PA_BASE, "A64_BOOT_INFO_GPA overlaps DMA aperture");
_Static_assert(A64_U_LO < A64_U_ELF_HI && A64_U_ELF_HI <= A64_U_HEAP_LO &&
               A64_U_HEAP_LO < A64_U_HEAP_HI && A64_U_HEAP_HI <= A64_U_STACK_PG_VA &&
               A64_U_STACK_PG_VA + A64_PG_SZ == A64_U_HI,
               "EL0 ELF, heap, and stack windows must be pairwise disjoint");
_Static_assert(A64_DOM_NIC <= A64_IPC_SRC_DOM_MASK &&
               A64_MAX_DOM_GEN == ((1ULL << (64U - A64_IPC_SRC_GEN_SHIFT)) - 1ULL),
               "IPC source-identity packing must fit all allowed domain IDs and 52-bit generations");

/* ---- Kernel globals & non-DMA Stage-1 verification/snapshot buffers ---- */
uint64_t g_boot_flags = G_A64_BOOT_INFO_FLAG_CAPSTONE;
uint32_t g_kernel_snapshot_valid = 0U;
a64_spinlock_t g_sched_lock = {0U};
a64_spinlock_t g_permit_lock = {0U};
a64_spinlock_t g_frame_lock = {0U};
a64_el1_fault_info_t g_el1_fatal_fault = {0U, 0U, 0ULL, 0ULL, 0ULL};
static uint32_t g_floor_advance_busy = 0U;
uint64_t g_floor_seq = 0ULL;
static a64_floor_state_t g_floor_state = {0U, 0U, 0ULL, 1ULL};
static uint32_t g_aosu1_svn = 0U;

typedef struct {
  uint32_t valid;
  uint32_t dom_id;
  uint64_t len;
  uint8_t  elf[A64_MAX_ELF_BYTES];
} a64_snapshot_t;

static a64_snapshot_t g_snaps[A64_MAX_SNAPS];
static uint8_t g_stage1_verify_buf[A64_MAX_ELF_BYTES + 4100U];
static uint8_t g_stage1_aosu1_buf[65540U];
static uint8_t g_stage1_sig_buf[55296U];
static uint8_t g_stage1_pq_msg_sig[4U + 40U + A64_MLDSA65_SIG_BYTES];
uint8_t a64_pq_scratch[A64_MLDSA65_SCRATCH_BYTES] __attribute__((aligned(4096)));
static uint8_t g_stage1_scratch[8192U];
static uint8_t g_stage1_aosc_buf[8192U];
static uint8_t g_stage1_cids[64][32];

_Static_assert(sizeof(a64_pq_scratch) == A64_MLDSA65_SCRATCH_BYTES,
               "a64_pq_scratch must be exactly 64 KiB");
_Static_assert(A64_MLDSA65_SCRATCH_BYTES >= A64_MLDSA65_SCRATCH_MIN,
               "a64_pq_scratch must satisfy CAP_MLDSA65_SCRATCH_MIN");

/* Dedicated per-domain EL0 backing memory pool (non-DMA, 4 KiB aligned: 64 ELF + 2 heap + 1 stack). */
#define A64_DOM_ELF_MAX_PAGES 64U
#define A64_DOM_HEAP_PAGES    2U
#define A64_DOM_MAX_PAGES     (A64_DOM_ELF_MAX_PAGES + A64_DOM_HEAP_PAGES + 1U)
static uint8_t g_dom_ram_pool[A64_MAX_SNAPS][A64_DOM_MAX_PAGES * A64_PG_SZ] __attribute__((aligned(4096)));

#ifdef A64_HOST_TEST
uint32_t g_host_ipc_wait_blocked_cnt = 0U;
static const a64_boot_info_t *g_host_boot_info = NULL;
static a64_host_hook_fn_t g_host_floor_pre_write_hook = NULL;

void a64_host_set_boot_info(const a64_boot_info_t *bi) {
  g_host_boot_info = bi;
}

void a64_host_set_floor_pre_write_hook(a64_host_hook_fn_t hook) {
  g_host_floor_pre_write_hook = hook;
}

void a64_host_reset_kernel_state(void) {
  memset(g_doms, 0, sizeof(g_doms));
  for (uint32_t c = 0U; c < A64_MAX_CPUS; c++) {
    g_percpu[c].loaded_slot = ST_ND;
    g_percpu[c].cur_dom_dying = 0U;
    g_percpu[c].loaded_gen = 0ULL;
    g_percpu[c].in_dom_syscall = 0U;
  }
  memset(g_snaps, 0, sizeof(g_snaps));
  memset(g_dom_ram_pool, 0, sizeof(g_dom_ram_pool));
  memset(a64_pq_scratch, 0, sizeof(a64_pq_scratch));
  memset(g_host_tlbi_asid_cnt, 0, sizeof(g_host_tlbi_asid_cnt));
  g_host_ipc_wait_blocked_cnt = 0U;
  memset(&g_el1_fatal_fault, 0, sizeof(g_el1_fatal_fault));
  g_health_state = HEALTH_LIVE;
  g_health_dirty = 0U;
  g_next_dom_gen = 1ULL;
  g_boot_flags = G_A64_BOOT_INFO_FLAG_CAPSTONE;
  g_kernel_snapshot_valid = 0U;
  g_sched_lock.locked = 0U;
  g_permit_lock.locked = 0U;
  g_frame_lock.locked = 0U;
  g_floor_advance_busy = 0U;
  g_floor_seq = 0ULL;
  g_floor_state.valid = 0U;
  g_floor_state.active_mirror = 0U;
  g_floor_state.seq = 0ULL;
  g_floor_state.floor_ver = 1ULL;
  g_aosu1_svn = 0U;
  g_host_cpu_id = 0U;
  g_host_floor_pre_write_hook = NULL;
}

int a64_host_dom_ram_is_zero(uint32_t snap_idx) {
  if (snap_idx >= A64_MAX_SNAPS) {
    return 0;
  }
  uint8_t acc = 0U;
  for (uint32_t i = 0U; i < A64_DOM_MAX_PAGES * (uint32_t)A64_PG_SZ; i++) {
    acc |= g_dom_ram_pool[snap_idx][i];
  }
  return acc == 0U;
}

int a64_host_get_snapshot(uint32_t dom_id, const uint8_t **out_elf, uint64_t *out_len) {
  for (uint32_t i = 0U; i < A64_MAX_SNAPS; i++) {
    if (g_snaps[i].valid && g_snaps[i].dom_id == dom_id) {
      if (out_elf != NULL) {
        *out_elf = g_snaps[i].elf;
      }
      if (out_len != NULL) {
        *out_len = g_snaps[i].len;
      }
      return 1;
    }
  }
  return 0;
}

static const a64_boot_info_t *a64_get_boot_info(void) {
  return g_host_boot_info;
}
#else
/* ---- Freestanding zero-FP byte helpers ---- */
void *memcpy(void *dst, const void *src, size_t n) {
  uint8_t *d = (uint8_t *)dst;
  const uint8_t *s = (const uint8_t *)src;
  for (size_t i = 0U; i < n; i++) {
    d[i] = s[i];
  }
  return dst;
}

void *memset(void *dst, int c, size_t n) {
  uint8_t *d = (uint8_t *)dst;
  uint8_t v = (uint8_t)c;
  for (size_t i = 0U; i < n; i++) {
    d[i] = v;
  }
  return dst;
}

static const a64_boot_info_t *a64_get_boot_info(void) {
  return (const a64_boot_info_t *)(uintptr_t)A64_PA_TO_KVA(A64_BOOT_INFO_GPA);
}
#endif

static int a64_mem_eq(const uint8_t *a, const uint8_t *b, uint64_t n) {
  return a64_sigblk_mem_eq(a, b, n);
}

static int a64_str_eq_len(const char *s, const uint8_t *b, uint64_t n) {
  uint64_t i = 0ULL;
  while (i < n && s[i] != '\0') {
    if ((uint8_t)s[i] != b[i]) {
      return 0;
    }
    i++;
  }
  return (i == n && s[i] == '\0') ? 1 : 0;
}

static int a64_is_zero32(const uint8_t *p) {
  uint8_t acc = 0U;
  for (uint32_t i = 0U; i < 32U; i++) {
    acc |= p[i];
  }
  return acc == 0U;
}

/* Alignment-safe little-endian byte readers & writers (zero unaligned pointer casts). */
static uint16_t rd_u16_le(const uint8_t *p, uint64_t off) {
  return (uint16_t)((uint16_t)p[off] | ((uint16_t)p[off + 1ULL] << 8));
}

static uint32_t rd_u32_le(const uint8_t *p, uint64_t off) {
  return (uint32_t)p[off] | ((uint32_t)p[off + 1ULL] << 8) |
         ((uint32_t)p[off + 2ULL] << 16) | ((uint32_t)p[off + 3ULL] << 24);
}

static uint64_t rd_u64_le(const uint8_t *p, uint64_t off) {
  return (uint64_t)rd_u32_le(p, off) | ((uint64_t)rd_u32_le(p, off + 4ULL) << 32);
}

static void wr_u32_le(uint8_t *p, uint64_t off, uint32_t v) {
  p[off] = (uint8_t)(v & 0xffU);
  p[off + 1ULL] = (uint8_t)((v >> 8) & 0xffU);
  p[off + 2ULL] = (uint8_t)((v >> 16) & 0xffU);
  p[off + 3ULL] = (uint8_t)((v >> 24) & 0xffU);
}

static void wr_u64_le(uint8_t *p, uint64_t off, uint64_t v) {
  wr_u32_le(p, off, (uint32_t)(v & 0xffffffffULL));
  wr_u32_le(p, off + 4ULL, (uint32_t)(v >> 32));
}

static inline uint64_t a64_kva_to_pa(const void *p) {
  uint64_t va = (uint64_t)(uintptr_t)p;
  if (va >= A64_KERNEL_VA_BASE) {
    va -= (A64_KERNEL_VA_BASE - A64_RAM_PA_BASE);
  }
  return va & 0x0000fffffffff000ULL;
}

static int a64_dom_id_allowed(uint64_t dom_id) {
  return (dom_id == A64_DOM_INIT || dom_id == A64_DOM_FILES ||
          dom_id == A64_DOM_BLK  || dom_id == A64_DOM_NIC) ? 1 : 0;
}

static const a64_svc_desc_t *a64_find_svc_by_app_id(const uint8_t *aid, uint64_t len) {
  for (uint32_t i = 0U; i < 3U; i++) {
    if (a64_str_eq_len(g_a64_svc_table[i].app_id, aid, len)) {
      return &g_a64_svc_table[i];
    }
  }
  return NULL;
}

static int a64_dom_is_critical(uint32_t dom_id) {
  return (dom_id == A64_DOM_BLK || dom_id == A64_DOM_FILES) ? 1 : 0;
}

static int a64_dom_state_is_live(uint32_t st) {
  return (st == DS_RUNNABLE || st == DS_RUNNING || st == DS_BLOCKED) ? 1 : 0;
}

static int a64_dom_is_live_locked(uint32_t slot) {
  if (slot >= ST_ND || !g_doms[slot].used) {
    return 0;
  }
  return a64_dom_state_is_live(g_doms[slot].d_state);
}

static int a64_all_crit_services_ready_locked(void) {
  int blk_ok = 0;
  int files_ok = 0;
  for (uint32_t s = 0U; s < ST_ND; s++) {
    if (!a64_dom_is_live_locked(s) || g_doms[s].ready_ver == 0U) {
      continue;
    }
    if (g_doms[s].dom_id == A64_DOM_BLK) {
      blk_ok = 1;
    } else if (g_doms[s].dom_id == A64_DOM_FILES) {
      files_ok = 1;
    }
  }
  return (blk_ok && files_ok) ? 1 : 0;
}

/* Generation-pinned capability check under PermitLock: verifies caller is live, matches expected_gen,
 * handle is in bounds (< A64_CAP_SLOTS), entry is valid for expected_gen, matches req_obj,
 * and carries all bits of req_perm. */
static int a64_cap_permit_for_gen(const a64_dom_t *caller, uint64_t expected_gen, uint64_t cap_handle,
                                  uint32_t req_obj, uint32_t req_perm) {
  if (caller == NULL || expected_gen == 0ULL || cap_handle >= (uint64_t)A64_CAP_SLOTS ||
      req_obj == A64_OBJ_NONE) {
    return 0;
  }
  a64_spin_lock(&g_permit_lock);
  int ok = 0;
  if (caller->used && a64_dom_state_is_live(caller->d_state) && caller->dom_gen == expected_gen) {
    const a64_cap_entry_t *e = &caller->caps[(uint32_t)cap_handle];
    if (e->valid != 0U && e->owner_gen == expected_gen &&
        e->obj_type == req_obj && (e->perms & req_perm) == req_perm) {
      ok = 1;
    }
  }
  a64_spin_unlock(&g_permit_lock);
  return ok;
}

/* Explicit generation-bound capability check under PermitLock (uses caller->dom_gen). */
int a64_cap_permit(const a64_dom_t *caller, uint64_t cap_handle,
                   uint32_t req_obj, uint32_t req_perm) {
  if (caller == NULL || caller->dom_gen == 0ULL) {
    return 0;
  }
  return a64_cap_permit_for_gen(caller, caller->dom_gen, cap_handle, req_obj, req_perm);
}

/* Validates per-CPU caller slot liveness and exact loaded_gen match under SchedLock,
 * preventing generation-ABA capability confusion when a slot is reaped and reused. */
static int a64_caller_auth_valid(uint32_t cpu, uint32_t caller_slot,
                                 uint64_t *out_gen, uint32_t *out_dom_id) {
  if (caller_slot >= ST_ND) {
    return 0;
  }
  uint64_t lgen = g_percpu[cpu].loaded_gen;
  if (lgen == 0ULL) {
    return 0;
  }
  a64_spin_lock(&g_sched_lock);
  const a64_dom_t *d = &g_doms[caller_slot];
  int ok = (d->used && a64_dom_state_is_live(d->d_state) && d->dom_gen == lgen) ? 1 : 0;
  if (ok) {
    if (out_gen != NULL) {
      *out_gen = d->dom_gen;
    }
    if (out_dom_id != NULL) {
      *out_dom_id = d->dom_id;
    }
  }
  a64_spin_unlock(&g_sched_lock);
  return ok;
}

/* Reads byte range [rel_off, rel_off + len) from the active release slot (Slot A or Slot B)
 * strictly through virtio_mmio_a64.c (zero direct MMIO in kernel_a64.c). */
static int a64_slot_read_bytes(uint64_t slot_base_sector, uint64_t slot_cap,
                               uint64_t rel_off, uint64_t len, uint8_t *dst) {
  if (len == 0ULL) {
    return 1;
  }
  if (rel_off > slot_cap || len > slot_cap - rel_off) {
    return 0;
  }
  uint64_t end_rel = rel_off + len;
  uint64_t sec_lo = rel_off / 512ULL;
  uint64_t sec_hi = (end_rel + 511ULL) / 512ULL;
  if (sec_hi * 512ULL > slot_cap) {
    return 0;
  }
  uint8_t chunk[4096];
  uint64_t cur_sec = sec_lo;
  uint64_t dst_pos = 0ULL;
  while (cur_sec < sec_hi) {
    uint64_t take_secs = sec_hi - cur_sec;
    if (take_secs > 8ULL) {
      take_secs = 8ULL;
    }
    if (a64_virtio_blk_read(A64_VSLOT_RELEASE, slot_base_sector + cur_sec,
                            chunk, (uint32_t)(take_secs * 512ULL)) != 0) {
      return 0;
    }
    uint64_t chunk_lo = cur_sec * 512ULL;
    uint64_t chunk_hi = (cur_sec + take_secs) * 512ULL;
    uint64_t copy_lo = rel_off > chunk_lo ? rel_off : chunk_lo;
    uint64_t copy_hi = end_rel < chunk_hi ? end_rel : chunk_hi;
    if (copy_hi > copy_lo) {
      memcpy(dst + dst_pos, chunk + (copy_lo - chunk_lo), (size_t)(copy_hi - copy_lo));
      dst_pos += (copy_hi - copy_lo);
    }
    cur_sec += take_secs;
  }
  return (dst_pos == len) ? 1 : 0;
}

/* ---- Real AOSFLR1 dual-mirror floor read, CRC32C verification, and atomic commit via virtio_mmio_a64.c ---- */
static void a64_floor_decode_mirror(const uint8_t sec[512], a64_floor_mirror_t *out) {
  memcpy(out->magic, sec, 8U);
  out->seq = rd_u64_le(sec, 8ULL);
  out->floor_ver = rd_u64_le(sec, 16ULL);
  out->crc32c = rd_u32_le(sec, 24ULL);
  out->_pad = rd_u32_le(sec, 28ULL);
}

static void a64_floor_encode_mirror(const a64_floor_mirror_t *m, uint8_t out[32]) {
  memcpy(out, m->magic, 8U);
  wr_u64_le(out, 8ULL, m->seq);
  wr_u64_le(out, 16ULL, m->floor_ver);
  wr_u32_le(out, 24ULL, m->crc32c);
  wr_u32_le(out, 28ULL, m->_pad);
}

int a64_floor_mirror_verify(const a64_floor_mirror_t *m) {
  static const uint8_t want_magic[8] = {'A', 'O', 'S', 'F', 'L', 'R', '1', 0};
  if (m == NULL) {
    return 0;
  }
  if (!a64_mem_eq((const uint8_t *)m->magic, want_magic, 8ULL)) {
    return 0;
  }
  if (m->floor_ver == 0ULL) {
    return 0;
  }
  uint8_t wire[32];
  a64_floor_encode_mirror(m, wire);
  int64_t crc = cap_crc32c(wire, 24ULL, 24LL);
  return (crc >= 0LL && (uint32_t)crc == m->crc32c) ? 1 : 0;
}

int a64_floor_read_dual(a64_floor_state_t *out) {
  if (out == NULL) {
    return -1;
  }
  uint8_t sec0[512];
  uint8_t sec8[512];
  if (a64_virtio_blk_read(A64_VSLOT_FLOOR, A64_FLOOR_MIRROR0_SEC, sec0, 512U) != 0 ||
      a64_virtio_blk_read(A64_VSLOT_FLOOR, A64_FLOOR_MIRROR1_SEC, sec8, 512U) != 0) {
    return -1;
  }
  a64_floor_mirror_t m0;
  a64_floor_mirror_t m1;
  a64_floor_decode_mirror(sec0, &m0);
  a64_floor_decode_mirror(sec8, &m1);
  int v0 = a64_floor_mirror_verify(&m0);
  int v1 = a64_floor_mirror_verify(&m1);
  if (!v0 && !v1) {
    return -2;
  }
  if (v0 && v1) {
    /* NEG-3b (L8): fail closed on equal seq with ANY differing byte across the full 512 B sector. */
    if (m0.seq == m1.seq && !a64_mem_eq(sec0, sec8, 512ULL)) {
      return -3;
    }
    if (m1.seq > m0.seq) {
      out->valid = 1U;
      out->active_mirror = 1U;
      out->seq = m1.seq;
      out->floor_ver = m1.floor_ver;
    } else {
      out->valid = 1U;
      out->active_mirror = 0U;
      out->seq = m0.seq;
      out->floor_ver = m0.floor_ver;
    }
    return 0;
  }
  const a64_floor_mirror_t *sel = v0 ? &m0 : &m1;
  out->valid = 1U;
  out->active_mirror = v0 ? 0U : 1U;
  out->seq = sel->seq;
  out->floor_ver = sel->floor_ver;
  return 0;
}

int64_t a64_floor_advance_commit(uint64_t *outcome_out) {
  if (outcome_out != NULL) {
    *outcome_out = A64_OUTCOME_CLEAN_NONE;
  }
  if (__atomic_exchange_n(&g_floor_advance_busy, 1U, __ATOMIC_ACQ_REL) != 0U) {
    return AOS_EBUSY;
  }
  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  /* Linearization point under PermitLock -> SchedLock (4-state atomic CAS protocol mirroring
   * x86-64 kcapstone.c: HEALTH_LIVE -> HEALTH_ADVANCING -> HEALTH_COMMITTED / HEALTH_DEGRADED). */
  if (!g_floor_state.valid || !a64_all_crit_services_ready_locked()) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    return AOS_EPERM;
  }
  uint32_t cur_h = __atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST);
  /* NEG-3d: never overshoot g_aosu1_svn; if floor is already >= g_aosu1_svn and healthy/committed,
   * report CLEAN_NONE without issuing any mirror write. */
  if ((uint64_t)g_aosu1_svn <= g_floor_state.floor_ver) {
    uint64_t cur_ver = g_floor_state.floor_ver;
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    return (cur_h == HEALTH_LIVE || cur_h == HEALTH_COMMITTED) ? (int64_t)cur_ver : AOS_EPERM;
  }
  __atomic_store_n(&g_health_dirty, 0U, __ATOMIC_SEQ_CST);
  uint32_t exp_h = HEALTH_LIVE;
  if (!__atomic_compare_exchange_n(&g_health_state, &exp_h, HEALTH_ADVANCING, 0,
                                   __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST)) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    return AOS_EPERM;
  }
  uint32_t target_mirror = g_floor_state.active_mirror ^ 1U;
  uint64_t next_seq = g_floor_state.seq + 1ULL;
  uint64_t next_ver = (uint64_t)g_aosu1_svn;
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);

  uint8_t sec[512];
  memset(sec, 0, sizeof(sec));
  a64_floor_mirror_t rec;
  memset(&rec, 0, sizeof(rec));
  rec.magic[0] = 'A'; rec.magic[1] = 'O'; rec.magic[2] = 'S'; rec.magic[3] = 'F';
  rec.magic[4] = 'L'; rec.magic[5] = 'R'; rec.magic[6] = '1'; rec.magic[7] = '\0';
  rec.seq = next_seq;
  rec.floor_ver = next_ver;
  a64_floor_encode_mirror(&rec, sec);
  int64_t crc = cap_crc32c(sec, 24ULL, 24LL);
  if (crc < 0LL) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    return AOS_EINVAL;
  }
  rec.crc32c = (uint32_t)crc;
  wr_u32_le(sec, 24ULL, rec.crc32c);

#ifdef A64_HOST_TEST
  if (g_host_floor_pre_write_hook != NULL) {
    g_host_floor_pre_write_hook();
  }
#endif

  /* H2 TOCTOU gate: recheck HEALTH_ADVANCING && !g_health_dirty && critical services under lock
   * immediately before issuing a64_virtio_blk_write. */
  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  if (__atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST) != HEALTH_ADVANCING ||
      __atomic_load_n(&g_health_dirty, __ATOMIC_SEQ_CST) != 0U ||
      !a64_all_crit_services_ready_locked()) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    return AOS_EPERM;
  }
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);

  uint64_t target_sec = target_mirror ? A64_FLOOR_MIRROR1_SEC : A64_FLOOR_MIRROR0_SEC;
  int wrc = a64_virtio_blk_write(A64_VSLOT_FLOOR, target_sec, sec, 512U);
  if (wrc != 0) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    if (wrc == (int)AOS_ESTALE || wrc == (int)AOS_EPERM) {
      return (int64_t)wrc;
    }
    if (outcome_out != NULL) {
      *outcome_out = A64_OUTCOME_ISSUED_INDETERMINATE;
    }
    return AOS_EIO;
  }
  if (a64_virtio_blk_flush(A64_VSLOT_FLOOR) != 0) {
    /* Write was already issued to the mirror; flush failure/timeout leaves durability indeterminate. */
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    if (outcome_out != NULL) {
      *outcome_out = A64_OUTCOME_ISSUED_INDETERMINATE;
    }
    return AOS_EIO;
  }

  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  g_floor_state.active_mirror = target_mirror;
  g_floor_state.seq = next_seq;
  g_floor_state.floor_ver = next_ver;
  __atomic_store_n(&g_floor_seq, next_seq, __ATOMIC_RELEASE);
  if (__atomic_load_n(&g_health_dirty, __ATOMIC_SEQ_CST) != 0U ||
      !a64_all_crit_services_ready_locked()) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
  } else {
    uint32_t adv_h = HEALTH_ADVANCING;
    if (!__atomic_compare_exchange_n(&g_health_state, &adv_h, HEALTH_COMMITTED, 0,
                                     __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST)) {
      __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
    }
  }
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);
  __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
  if (outcome_out != NULL) {
    *outcome_out = A64_OUTCOME_COMMITTED;
  }
  return (int64_t)next_ver;
}

/* ---- AOSB1 64-ary chunk Merkle CID using verified cap_aosb1_leaf / cap_aosb1_node leaves ---- */
static int a64_aosb1_merkle_cid(const uint8_t *buf, uint64_t len, uint8_t out[32]) {
  if (len == 0ULL) {
    return cap_aosb1_leaf(buf, 0ULL, out, 32ULL, g_stage1_scratch, 512ULL) == 0LL;
  }
  uint64_t nchunks = (len + 4095ULL) / 4096ULL;
  if (nchunks > 64ULL) {
    return 0;
  }
  for (uint64_t i = 0ULL; i < nchunks; i++) {
    uint64_t off = i * 4096ULL;
    uint64_t clen = (len - off < 4096ULL) ? (len - off) : 4096ULL;
    if (cap_aosb1_leaf(buf + off, clen, g_stage1_cids[i], 32ULL, g_stage1_scratch, 512ULL) != 0LL) {
      return 0;
    }
  }
  if (nchunks == 1ULL) {
    memcpy(out, g_stage1_cids[0], 32U);
    return 1;
  }
  return cap_aosb1_node((const uint8_t *)g_stage1_cids, nchunks * 32ULL,
                        out, 32ULL, g_stage1_scratch, 512ULL) == 0LL;
}

static int a64_parse_aosa1_entry(const uint8_t *w, uint64_t n, uint8_t app_id_out[96],
                                 uint64_t *app_id_len, uint8_t entry_cid[32], uint64_t *entry_sz) {
  if (n < 10ULL || w[0] != 'A' || w[1] != 'O' || w[2] != 'S' || w[3] != 'A' ||
      w[4] != '1' || w[5] != 0U || rd_u16_le(w, 6ULL) != 1U) {
    return 0;
  }
  uint64_t p = 8ULL;
  uint16_t idl = rd_u16_le(w, p);
  p += 2ULL;
  if (idl == 0U || idl > 96U || p + (uint64_t)idl > n) {
    return 0;
  }
  memcpy(app_id_out, w + p, idl);
  *app_id_len = (uint64_t)idl;
  p += (uint64_t)idl;
  if (p + 66ULL > n) {
    return 0;
  }
  p += 64ULL;
  uint16_t nent = rd_u16_le(w, p);
  p += 2ULL;
  if (nent < 1U || p + 43ULL > n || w[p] != 2U) {
    return 0;
  }
  memcpy(entry_cid, w + p + 1ULL, 32U);
  *entry_sz = rd_u64_le(w, p + 33ULL);
  return (*entry_sz > 0ULL && *entry_sz <= A64_MAX_ELF_BYTES) ? 1 : 0;
}

static int a64_store_snapshot(uint32_t dom_id, const uint8_t *img, uint64_t len) {
  if (len == 0ULL || len > A64_MAX_ELF_BYTES) {
    return 0;
  }
  for (uint32_t i = 0U; i < A64_MAX_SNAPS; i++) {
    if (!g_snaps[i].valid) {
      g_snaps[i].dom_id = dom_id;
      g_snaps[i].len = len;
      memcpy(g_snaps[i].elf, img, (size_t)len);
      g_snaps[i].valid = 1U;
      return 1;
    }
  }
  return 0;
}

static const a64_snapshot_t *a64_find_snapshot(uint32_t dom_id, uint32_t *out_idx) {
  for (uint32_t i = 0U; i < A64_MAX_SNAPS; i++) {
    if (g_snaps[i].valid && g_snaps[i].dom_id == dom_id) {
      if (out_idx != NULL) {
        *out_idx = i;
      }
      return &g_snaps[i];
    }
  }
  return NULL;
}

/* ---- Certified EL0 domain bootstrap (init=2, files=3, blk_drv=40, nic_drv=46) & Cut-2 reap ---- */
int64_t a64_spawn_certified_domain(uint32_t dom_id) {
  if (!a64_dom_id_allowed((uint64_t)dom_id) ||
      !__atomic_load_n(&g_kernel_snapshot_valid, __ATOMIC_ACQUIRE)) {
    return AOS_EPERM;
  }
  uint32_t snap_idx = 0U;
  const a64_snapshot_t *sn = a64_find_snapshot(dom_id, &snap_idx);
  if (sn == NULL || elf_hdr_check_a64(sn->elf, sn->len) < 1LL) {
    return AOS_EINVAL;
  }

  a64_spin_lock(&g_sched_lock);
  /* H2: Reject duplicate spawn whenever dom_id already occupies any live or non-reaped slot. */
  for (uint32_t s = 0U; s < ST_ND; s++) {
    if (g_doms[s].used && g_doms[s].dom_id == dom_id) {
      a64_spin_unlock(&g_sched_lock);
      return AOS_EEXIST;
    }
  }
  uint32_t slot = ST_ND;
  for (uint32_t s = 0U; s < ST_ND; s++) {
    if (!g_doms[s].used && g_doms[s].d_state == DS_FREE) {
      slot = s;
      break;
    }
  }
  if (slot >= ST_ND) {
    a64_spin_unlock(&g_sched_lock);
    return AOS_ENOMEM;
  }
  int64_t gen = a64_alloc_dom_gen();
  if (gen < 0LL) {
    a64_spin_unlock(&g_sched_lock);
    return gen;
  }
  uint16_t asid = (uint16_t)(slot + 1U);
  uint64_t l0_pa = 0ULL;
  uint64_t *l3_pt = NULL;
  if (a64_mmu_init_dom_tables(slot, &l0_pa, &l3_pt) != 0) {
    a64_spin_unlock(&g_sched_lock);
    return AOS_ENOMEM;
  }

  /* Map verified EM_AARCH64 PT_LOAD segments in [A64_U_LO=0x00400000, A64_U_ELF_HI=0x00500000). */
  uint64_t phoff = rd_u64_le(sn->elf, 32ULL);
  uint16_t phnum = rd_u16_le(sn->elf, 56ULL);
  uint64_t entry_va = rd_u64_le(sn->elf, 24ULL);
  if (entry_va < A64_USER_VA_LO || entry_va >= A64_U_ELF_HI) {
    a64_mmu_clear_dom_tables(slot);
    a64_spin_unlock(&g_sched_lock);
    return AOS_EINVAL;
  }
  uint32_t page_cursor = 0U;
  for (uint16_t i = 0U; i < phnum; i++) {
    uint64_t poff = phoff + (uint64_t)i * 56ULL;
    if (rd_u32_le(sn->elf, poff) != 1U) {
      continue;
    }
    uint32_t pflags = rd_u32_le(sn->elf, poff + 4ULL);
    uint64_t foff = rd_u64_le(sn->elf, poff + 8ULL);
    uint64_t vaddr = rd_u64_le(sn->elf, poff + 16ULL);
    uint64_t filesz = rd_u64_le(sn->elf, poff + 32ULL);
    uint64_t memsz = rd_u64_le(sn->elf, poff + 40ULL);
    if (memsz == 0ULL) {
      continue;
    }
    int64_t pte_flags = A64_PTE_F_USER;
    if ((pflags & 1U) != 0U) {
      pte_flags |= A64_PTE_F_X;
    } else if ((pflags & 2U) != 0U) {
      pte_flags |= A64_PTE_F_W;
    }
    uint64_t lo = vaddr & ~(A64_PG_SZ - 1ULL);
    uint64_t hi = (vaddr + memsz + (A64_PG_SZ - 1ULL)) & ~(A64_PG_SZ - 1ULL);
    if (lo < A64_USER_VA_LO || hi > A64_U_ELF_HI || hi > A64_USER_VA_MAX) {
      a64_mmu_clear_dom_tables(slot);
      a64_spin_unlock(&g_sched_lock);
      return AOS_EINVAL;
    }
    for (uint64_t pg = lo; pg < hi; pg += A64_PG_SZ) {
      if (page_cursor >= A64_DOM_ELF_MAX_PAGES) {
        a64_mmu_clear_dom_tables(slot);
        a64_spin_unlock(&g_sched_lock);
        return AOS_ENOMEM;
      }
      uint8_t *dst_pg = &g_dom_ram_pool[snap_idx][page_cursor * A64_PG_SZ];
      memset(dst_pg, 0, A64_PG_SZ);
      uint64_t seg_end = vaddr + filesz;
      uint64_t copy_lo = pg > vaddr ? pg : vaddr;
      uint64_t copy_hi = (pg + A64_PG_SZ) < seg_end ? (pg + A64_PG_SZ) : seg_end;
      if (copy_hi > copy_lo) {
        memcpy(dst_pg + (copy_lo - pg), sn->elf + foff + (copy_lo - vaddr), (size_t)(copy_hi - copy_lo));
      }
      uint64_t phys = a64_kva_to_pa(dst_pg);
      if (a64_mmu_map_page(l3_pt, pg, asid, phys, pte_flags) != AOS_OK) {
        a64_mmu_clear_dom_tables(slot);
        a64_spin_unlock(&g_sched_lock);
        return AOS_EINVAL;
      }
      page_cursor++;
    }
  }

  /* Map dedicated writable non-exec EL0 heap pages in [A64_U_HEAP_LO, A64_U_HEAP_HI) for IPC move. */
  for (uint32_t h = 0U; h < A64_DOM_HEAP_PAGES; h++) {
    uint64_t heap_pg_va = A64_U_HEAP_LO + (uint64_t)h * A64_PG_SZ;
    uint8_t *heap_pg = &g_dom_ram_pool[snap_idx][(A64_DOM_ELF_MAX_PAGES + h) * A64_PG_SZ];
    memset(heap_pg, 0, A64_PG_SZ);
    if (a64_mmu_map_page(l3_pt, heap_pg_va, asid, a64_kva_to_pa(heap_pg),
                         A64_PTE_F_USER | A64_PTE_F_W) != AOS_OK) {
      a64_mmu_clear_dom_tables(slot);
      a64_spin_unlock(&g_sched_lock);
      return AOS_EINVAL;
    }
  }

  /* Map dedicated RW non-exec EL0 stack page at top of low user window [A64_U_STACK_PG_VA, A64_U_HI). */
  uint64_t stack_pg_va = A64_U_STACK_PG_VA;
  uint8_t *stack_pg = &g_dom_ram_pool[snap_idx][(A64_DOM_MAX_PAGES - 1U) * A64_PG_SZ];
  memset(stack_pg, 0, A64_PG_SZ);
  if (a64_mmu_map_page(l3_pt, stack_pg_va, asid, a64_kva_to_pa(stack_pg),
                       A64_PTE_F_USER | A64_PTE_F_W) != AOS_OK) {
    a64_mmu_clear_dom_tables(slot);
    a64_spin_unlock(&g_sched_lock);
    return AOS_EINVAL;
  }

  a64_dom_t *d = &g_doms[slot];
  memset(d, 0, sizeof(*d));
  for (uint32_t q = 0U; q < A64_IPC_Q_CAP; q++) {
    d->ipc_q[q].move_slot_idx = A64_IPC_NO_MOVE_SLOT;
  }
  for (uint32_t r = 0U; r < ST_ND; r++) {
    d->ipc_rep_slot[r].move_slot_idx = A64_IPC_NO_MOVE_SLOT;
  }
  d->used = 1U;
  d->d_state = DS_RUNNABLE;
  d->dom_id = dom_id;
  d->critical = (uint32_t)a64_dom_is_critical(dom_id);
  d->snap_idx = snap_idx;
  d->asid = asid;
  d->mapped_pages = (uint16_t)(page_cursor + A64_DOM_HEAP_PAGES + 1U);
  d->dom_gen = (uint64_t)gen;
  d->ttbr0_pa = l0_pa;
  d->entry_va = entry_va;
  d->stack_va = A64_U_HI - 16ULL;
  d->l3_pt = l3_pt;

  /* H1: Seed Floor/Spawn capabilities STRICTLY into init(2)'s capability table. */
  if (dom_id == A64_DOM_INIT) {
    d->caps[A64_CAP_FLOOR_SLOT].valid = 1U;
    d->caps[A64_CAP_FLOOR_SLOT].obj_type = A64_OBJ_FLOOR;
    d->caps[A64_CAP_FLOOR_SLOT].perms = A64_PERM_READ | A64_PERM_ADVANCE;
    d->caps[A64_CAP_FLOOR_SLOT].owner_gen = d->dom_gen;

    d->caps[A64_CAP_SPAWN_SLOT].valid = 1U;
    d->caps[A64_CAP_SPAWN_SLOT].obj_type = A64_OBJ_SPAWN;
    d->caps[A64_CAP_SPAWN_SLOT].perms = A64_PERM_SPAWN;
    d->caps[A64_CAP_SPAWN_SLOT].owner_gen = d->dom_gen;
  } else if (dom_id == A64_DOM_BLK) {
    a64_virtio_bind_owner(A64_VSLOT_RELEASE, (int32_t)slot, d->dom_gen);
  } else if (dom_id == A64_DOM_NIC) {
    a64_virtio_bind_owner(A64_VSLOT_NET, (int32_t)slot, d->dom_gen);
  }

  a64_spin_unlock(&g_sched_lock);
  return (int64_t)(((uint64_t)slot << 52) | (uint64_t)gen);
}

/* H2: Real Cut-2 slot reclamation: requires DS_DYING with zero loaded CPUs and zero inflight moves,
 * clears capabilities & 4-level TTBR0 tables, invalidates ASID via a64_tlbi_asid(slot), scrubs all
 * backing RAM & transferred move pages, advances monotonic g_next_dom_gen, and returns slot to DS_FREE. */
int a64_domain_reap_cut2(uint32_t slot) {
  if (slot >= ST_ND) {
    return (int)AOS_EINVAL;
  }
  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  a64_dom_t *d = &g_doms[slot];
  if (!d->used || d->d_state != DS_DYING) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    a64_spin_unlock(&g_frame_lock);
    return (int)AOS_EINVAL;
  }
  if (d->loaded_cpu_mask != 0ULL || d->move_inflight_cnt != 0U) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    a64_spin_unlock(&g_frame_lock);
    return (int)AOS_EBUSY;
  }
  uint32_t snap_idx = d->snap_idx;
  uint32_t old_dom_id = d->dom_id;
  uint64_t old_dom_gen = d->dom_gen;
  uint32_t cur_cpu = a64_cpu_id();
  uint64_t tlb_sgi_mask = 0ULL;
  if (old_dom_id == A64_DOM_BLK) {
    a64_virtio_bind_owner(A64_VSLOT_RELEASE, A64_OWNER_NONE, 0ULL);
  } else if (old_dom_id == A64_DOM_NIC) {
    a64_virtio_bind_owner(A64_VSLOT_NET, A64_OWNER_NONE, 0ULL);
  }
  for (uint32_t m = 0U; m < 8U; m++) {
    if (d->move_slot_state[m] != MOVE_SLOT_FREE && d->move_slot_pa[m] != 0ULL) {
      memset((void *)(uintptr_t)A64_PA_TO_KVA(d->move_slot_pa[m]), 0, A64_PG_SZ);
    }
    d->move_slot_state[m] = MOVE_SLOT_FREE;
    d->move_slot_owner_gen[m] = 0ULL;
    d->move_slot_pa[m] = 0ULL;
    d->move_slot_va[m] = 0ULL;
  }
  /* Scrub any valid EL0 heap pages exclusively mapped in this dying domain before tearing down L3. */
  if (d->l3_pt != NULL) {
    for (uint64_t va = A64_U_HEAP_LO; va < A64_U_HEAP_HI; va += A64_PG_SZ) {
      uint32_t l3_idx = (uint32_t)((va - A64_U_LO) >> 12);
      uint64_t pte = __atomic_load_n(&d->l3_pt[l3_idx], __ATOMIC_ACQUIRE);
      if (a64_pte_classify((int64_t)pte) == 1LL) {
        uint64_t pa = pte & 0x0000fffffffff000ULL;
        if (pa != 0ULL) {
          memset((void *)(uintptr_t)A64_PA_TO_KVA(pa), 0, A64_PG_SZ);
        }
      }
    }
  }
  d->ipc_q_head = 0U;
  d->ipc_q_cnt = 0U;
  memset(d->ipc_q, 0, sizeof(d->ipc_q));
  memset(d->ipc_rep_valid, 0, sizeof(d->ipc_rep_valid));
  memset(d->ipc_rep_slot, 0, sizeof(d->ipc_rep_slot));
  memset(d->caps, 0, sizeof(d->caps));
  a64_mmu_clear_dom_tables(slot);
  a64_tlbi_asid(slot);

  /* Purge any stale replies (keyed by sender slot) and queued requests left by this reaped domain
   * in other domains so a respawned or slot-reusing domain can never suffer stale-gen reply
   * hijacking, ghost requests, or orphaned move-slot AOS_EBUSY DoS. */
  uint64_t dead_src_word = A64_IPC_SRC_PACK(old_dom_id, old_dom_gen);
  for (uint32_t j = 0U; j < ST_ND; j++) {
    if (j == slot || !g_doms[j].used) {
      continue;
    }
    if (g_doms[j].ipc_rep_valid[slot] != 0U) {
      uint8_t rms = g_doms[j].ipc_rep_slot[slot].move_slot_idx;
      if (rms < 8U) {
        if (g_doms[j].move_slot_state[rms] != MOVE_SLOT_FREE && g_doms[j].move_slot_pa[rms] != 0ULL) {
          memset((void *)(uintptr_t)A64_PA_TO_KVA(g_doms[j].move_slot_pa[rms]), 0, A64_PG_SZ);
        }
        g_doms[j].move_slot_state[rms] = MOVE_SLOT_FREE;
        g_doms[j].move_slot_owner_gen[rms] = 0ULL;
        g_doms[j].move_slot_pa[rms] = 0ULL;
        g_doms[j].move_slot_va[rms] = 0ULL;
      }
      g_doms[j].ipc_rep_valid[slot] = 0U;
      memset(&g_doms[j].ipc_rep_slot[slot], 0, sizeof(g_doms[j].ipc_rep_slot[0]));
      g_doms[j].ipc_rep_slot[slot].move_slot_idx = A64_IPC_NO_MOVE_SLOT;
    }
    if (g_doms[j].ipc_q_cnt > 0U && old_dom_id != 0U && old_dom_gen != 0ULL) {
      a64_ipc_entry_t kept[A64_IPC_Q_CAP];
      uint32_t kept_cnt = 0U;
      uint32_t qcnt = (g_doms[j].ipc_q_cnt <= A64_IPC_Q_CAP) ? g_doms[j].ipc_q_cnt : A64_IPC_Q_CAP;
      for (uint32_t qi = 0U; qi < qcnt; qi++) {
        uint32_t qidx = (g_doms[j].ipc_q_head + qi) % A64_IPC_Q_CAP;
        a64_ipc_entry_t *qe = &g_doms[j].ipc_q[qidx];
        if (qe->src_word == dead_src_word) {
          if (qe->move_slot_idx < 8U) {
            uint8_t qms = qe->move_slot_idx;
            if (g_doms[j].move_slot_state[qms] != MOVE_SLOT_FREE && g_doms[j].move_slot_pa[qms] != 0ULL) {
              memset((void *)(uintptr_t)A64_PA_TO_KVA(g_doms[j].move_slot_pa[qms]), 0, A64_PG_SZ);
            }
            g_doms[j].move_slot_state[qms] = MOVE_SLOT_FREE;
            g_doms[j].move_slot_owner_gen[qms] = 0ULL;
            g_doms[j].move_slot_pa[qms] = 0ULL;
            g_doms[j].move_slot_va[qms] = 0ULL;
          }
        } else {
          kept[kept_cnt++] = *qe;
        }
      }
      memset(g_doms[j].ipc_q, 0, sizeof(g_doms[j].ipc_q));
      for (uint32_t qi = 0U; qi < A64_IPC_Q_CAP; qi++) {
        if (qi < kept_cnt) {
          g_doms[j].ipc_q[qi] = kept[qi];
        } else {
          g_doms[j].ipc_q[qi].move_slot_idx = A64_IPC_NO_MOVE_SLOT;
        }
      }
      g_doms[j].ipc_q_head = 0U;
      g_doms[j].ipc_q_cnt = kept_cnt;
    }
  }

  if (snap_idx < A64_MAX_SNAPS) {
    /* Tombstone any live L3 heap mappings AND clear any pending move_slot_pa references in other
     * domains pointing into this reaped domain's RAM pool so a later respawn can never alias its
     * live physical memory (prevents cross-domain UAF after receiver maps a moved page). */
    uint64_t pool_lo = a64_kva_to_pa(&g_dom_ram_pool[snap_idx][0]);
    uint64_t pool_hi = pool_lo + (uint64_t)A64_DOM_MAX_PAGES * A64_PG_SZ;
    for (uint32_t j = 0U; j < ST_ND; j++) {
      if (j != slot && g_doms[j].used && g_doms[j].l3_pt != NULL) {
        int unmapped_any = 0;
        for (uint64_t va = A64_U_HEAP_LO; va < A64_U_HEAP_HI; va += A64_PG_SZ) {
          uint32_t l3_idx = (uint32_t)((va - A64_U_LO) >> 12);
          uint64_t pte = __atomic_load_n(&g_doms[j].l3_pt[l3_idx], __ATOMIC_ACQUIRE);
          if (a64_pte_classify((int64_t)pte) == 1LL) {
            uint64_t pa = pte & 0x0000fffffffff000ULL;
            if (pa >= pool_lo && pa < pool_hi) {
              (void)a64_mmu_tombstone_page(g_doms[j].l3_pt, va, g_doms[j].asid);
              unmapped_any = 1;
            }
          }
        }
        if (unmapped_any) {
          tlb_sgi_mask |= (g_doms[j].loaded_cpu_mask & ~(1ULL << cur_cpu));
        }
      }
      for (uint32_t m = 0U; m < 8U; m++) {
        uint64_t mpa = g_doms[j].move_slot_pa[m];
        if (mpa != 0ULL && mpa >= pool_lo && mpa < pool_hi) {
          memset((void *)(uintptr_t)A64_PA_TO_KVA(mpa), 0, A64_PG_SZ);
          g_doms[j].move_slot_state[m] = MOVE_SLOT_FREE;
          g_doms[j].move_slot_owner_gen[m] = 0ULL;
          g_doms[j].move_slot_pa[m] = 0ULL;
          g_doms[j].move_slot_va[m] = 0ULL;
          for (uint32_t q = 0U; q < A64_IPC_Q_CAP; q++) {
            if (g_doms[j].ipc_q[q].move_slot_idx == (uint8_t)m) {
              g_doms[j].ipc_q[q].move_slot_idx = A64_IPC_NO_MOVE_SLOT;
            }
          }
          for (uint32_t r = 0U; r < ST_ND; r++) {
            if (g_doms[j].ipc_rep_slot[r].move_slot_idx == (uint8_t)m) {
              g_doms[j].ipc_rep_slot[r].move_slot_idx = A64_IPC_NO_MOVE_SLOT;
            }
          }
        }
      }
    }
    memset(g_dom_ram_pool[snap_idx], 0, A64_DOM_MAX_PAGES * A64_PG_SZ);
  }
  int64_t next_gen = a64_alloc_dom_gen();
  memset(d, 0, sizeof(*d));
  d->used = 0U;
  d->d_state = DS_FREE;
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);
  a64_spin_unlock(&g_frame_lock);
  if (tlb_sgi_mask != 0ULL) {
    a64_gicv3_send_sgi0(tlb_sgi_mask);
  }
  return (next_gen < 0LL) ? (int)AOS_ENOMEM : 0;
}

static void a64_reap_all_dying_slots(void) {
  for (uint32_t s = 0U; s < ST_ND; s++) {
    if (g_doms[s].used && g_doms[s].d_state == DS_DYING &&
        g_doms[s].loaded_cpu_mask == 0ULL && g_doms[s].move_inflight_cnt == 0U) {
      (void)a64_domain_reap_cut2(s);
    }
  }
}

/* ---- Stage-1 C-PQ1 Hybrid Post-Quantum Verification (Ed25519 + FIPS 204 ML-DSA-65 + cap_hybrid_sig_count) ---- */
int64_t a64_stage1_verify_hybrid_pq(const uint8_t aosu1_hash[32],
                                    const uint8_t *sig_buf, uint64_t sig_buf_len,
                                    uint64_t *out_n_valid) {
  if (out_n_valid != NULL) {
    *out_n_valid = 0ULL;
  }
  if (aosu1_hash == NULL) {
    return A64_SIGBLK_ERR_FRAME;
  }
  /* Pre-crypto strict framing & ascending unique 32-byte key_id validation (-14 / -15). */
  int64_t f_rc = a64_sigblk_check_framing_and_order(sig_buf, sig_buf_len);
  if (f_rc != A64_SIGBLK_OK) {
    return f_rc;
  }
  uint8_t sig_cnt = sig_buf[0];

  /* Exact Section 2.5 statement: "AOSTS1\0" || u8(2 = BPK_KIND_RELEASE) || sha256(AOSU1_wire). */
  uint8_t stmt[A64_SIGBLK_STMT_BYTES];
  a64_sigblk_build_stmt(aosu1_hash, stmt);

  /* Pack MIR-verified cap_hybrid_sig_count(args, len) input: 24 B header + sig_cnt * 40 B rows. */
  uint8_t h_args[24U + A64_SIGBLK_MAX_ENTRIES * 40U];
  memset(h_args, 0, sizeof(h_args));
  wr_u64_le(h_args, 0ULL, 1ULL);
  wr_u64_le(h_args, 8ULL, (uint64_t)sig_cnt);
  wr_u64_le(h_args, 16ULL, (uint64_t)A64_THR_RELEASE);

  uint64_t n_valid = 0ULL;
  uint64_t prev_ord = 0ULL;
  int saw_ed_fail = 0;
  int saw_pq_fail = 0;
  for (uint32_t i = 0U; i < (uint32_t)sig_cnt; i++) {
    const uint8_t *ent = sig_buf + 1U + (uint64_t)i * A64_SIGBLK_ENTRY_BYTES;
    uint64_t off = 24ULL + (uint64_t)i * 40ULL;
    uint64_t ord_id = a64_sigblk_next_ordinal(sig_buf, i, prev_ord);
    prev_ord = ord_id;

    uint64_t is_known = 0ULL;
    uint64_t is_rel = 0ULL;
    uint64_t ed_ok = 0ULL;
    uint64_t pq_ok = 0ULL;
    a64_sigblk_classify_key(ent, CAP_A64_AOST1_KEY_ID, CAP_A64_AOST1_PLAT_KEY_ID,
                            &is_known, &is_rel);

    if (is_known == 1ULL && is_rel == 1ULL) {
      uint8_t pksig[96];
      memcpy(pksig, CAP_A64_AOST1_ED_PK, 32U);
      memcpy(pksig + 32U, ent + 32U, 64U);
      if (cap_ed25519_verify(pksig, 96ULL, stmt, A64_SIGBLK_STMT_BYTES,
                             g_stage1_scratch, sizeof(g_stage1_scratch)) == 1LL) {
        ed_ok = 1ULL;
      } else {
        saw_ed_fail = 1;
      }

      /* Section 2.5 ML-DSA-65 input: u32_le(40) || stmt[40] || mldsa65_sig[3309] (3,353 B). */
      a64_sigblk_build_pq_input(stmt, ent + 96U, g_stage1_pq_msg_sig);
      int64_t pq_rc = cap_mldsa65_verify(CAP_A64_AOST1_ML_PK, A64_MLDSA65_PK_BYTES,
                                         g_stage1_pq_msg_sig, sizeof(g_stage1_pq_msg_sig),
                                         a64_pq_scratch, sizeof(a64_pq_scratch));
      if (pq_rc == 0LL) {
        pq_ok = 1ULL;
      } else {
        saw_pq_fail = 1;
      }

      if (ed_ok == 1ULL && pq_ok == 1ULL) {
        n_valid++;
      }
    }

    wr_u64_le(h_args, off + 0ULL, ord_id);
    wr_u64_le(h_args, off + 8ULL, is_known);
    wr_u64_le(h_args, off + 16ULL, is_rel);
    wr_u64_le(h_args, off + 24ULL, ed_ok);
    wr_u64_le(h_args, off + 32ULL, pq_ok);
  }

  uint64_t h_len = 24ULL + (uint64_t)sig_cnt * 40ULL;
  int64_t admit = cap_hybrid_sig_count(h_args, h_len);
  int64_t rc = a64_sigblk_finalize_rc(admit, saw_pq_fail, saw_ed_fail);
  if (rc != A64_SIGBLK_OK) {
    return rc;
  }
  if (out_n_valid != NULL) {
    *out_n_valid = n_valid;
  }
  return A64_SIGBLK_OK;
}

/* ---- Full CAPSTONE-A64-V1 Stage-1 Boot Verification (zero duplicate crypto/parser/MMIO in C) ---- */
int a64_capstone_stage1_verify(void) {
  static const uint8_t bi_magic[8] = {'A', 'O', 'S', 'B', 'I', '1', 0, 0};
  if (!a64_virtio_topology_valid() || a64_virtio_stage1_dma_quarantined()) {
    return -1;
  }
  const a64_boot_info_t *bi = a64_get_boot_info();
  if (bi == NULL || !a64_mem_eq(bi->magic, bi_magic, 8ULL) || bi->version != 1U ||
      (bi->flags & G_A64_BOOT_INFO_FLAG_CAPSTONE) == 0ULL) {
    return -1;
  }
  g_boot_flags = bi->flags;

  /* 1. Read & verify AOSFLR1 dual-mirror floor via virtio_mmio_a64.c (bound slot 2, INTID 50). */
  if (a64_floor_read_dual(&g_floor_state) != 0) {
    return -2;
  }
  __atomic_store_n(&g_floor_seq, g_floor_state.seq, __ATOMIC_RELEASE);

  /* 2. Read dual-mirror AOSC (sectors 0..15) on release slot 0 via virtio_mmio_a64.c and
   *    verify via cap_aosc_valid / cap_aosc_check (0 = Slot A, 1 = Slot B, < 0 = error). */
  if (a64_virtio_blk_read(A64_VSLOT_RELEASE, 0ULL, g_stage1_aosc_buf, 8192U) != 0) {
    return -3;
  }
  int64_t v0 = cap_aosc_valid(g_stage1_aosc_buf, 128ULL);
  int64_t v1 = cap_aosc_valid(g_stage1_aosc_buf + 4096U, 128ULL);
  const uint8_t *aosc = NULL;
  if (v0 == 0LL && v1 == 0LL) {
    uint64_t s0 = rd_u64_le(g_stage1_aosc_buf, 8ULL);
    uint64_t s1 = rd_u64_le(g_stage1_aosc_buf + 4096U, 8ULL);
    if (s0 == s1 && !a64_mem_eq(g_stage1_aosc_buf, g_stage1_aosc_buf + 4096U, 128ULL)) {
      return -4;
    }
    aosc = (s1 > s0) ? (g_stage1_aosc_buf + 4096U) : g_stage1_aosc_buf;
  } else if (v0 == 0LL) {
    aosc = g_stage1_aosc_buf;
  } else if (v1 == 0LL) {
    aosc = g_stage1_aosc_buf + 4096U;
  } else {
    return -5;
  }

  /* M1: Support both Slot A (0 -> A64_SLOT_A_SECTOR, release_a) and Slot B (1 -> A64_SLOT_B_SECTOR, release_b). */
  int64_t active_slot = cap_aosc_check(aosc, 128ULL);
  if (active_slot != 0LL && active_slot != 1LL) {
    return -6;
  }
  uint64_t slot_base_sec = (active_slot == 0LL) ? A64_SLOT_A_SECTOR : A64_SLOT_B_SECTOR;
  uint64_t slot_cap = (active_slot == 0LL) ? A64_SLOT_A_CAP : A64_SLOT_B_CAP;
  uint8_t aosc_release_digest[32];
  memcpy(aosc_release_digest, aosc + ((active_slot == 0LL) ? 32U : 64U), 32U);

  /* 3. Incremental pre-auth AOSSLOT1 frame check via cap_aosslot1_frame_check (zero out-of-slot reads). */
  uint8_t sec0[512];
  if (a64_virtio_blk_read(A64_VSLOT_RELEASE, slot_base_sec, sec0, 512U) != 0) {
    return -7;
  }
  uint32_t n1 = rd_u32_le(sec0, 8ULL);
  uint8_t frame20[20];
  memcpy(frame20, sec0, 8U);
  wr_u32_le(frame20, 8ULL, n1);
  wr_u32_le(frame20, 12ULL, 0U);
  wr_u32_le(frame20, 16ULL, 0U);
  if (cap_aosslot1_frame_check(frame20, 20ULL, (int64_t)slot_cap) < 0LL || n1 == 0U || n1 > 65536U) {
    return -8;
  }
  uint64_t want1 = (uint64_t)n1 + 4ULL;
  uint64_t from_sec0 = want1 < 500ULL ? want1 : 500ULL;
  memcpy(g_stage1_aosu1_buf, sec0 + 12U, (size_t)from_sec0);
  if (want1 > from_sec0 &&
      !a64_slot_read_bytes(slot_base_sec, slot_cap, 12ULL + from_sec0,
                           want1 - from_sec0, g_stage1_aosu1_buf + from_sec0)) {
    return -9;
  }
  uint32_t n2 = rd_u32_le(g_stage1_aosu1_buf, (uint64_t)n1);
  wr_u32_le(frame20, 12ULL, n2);
  if (cap_aosslot1_frame_check(frame20, 20ULL, (int64_t)slot_cap) < 0LL || n2 == 0U || n2 > 54481U) {
    return -10;
  }
  if (!a64_slot_read_bytes(slot_base_sec, slot_cap, 16ULL + (uint64_t)n1,
                           (uint64_t)n2 + 4ULL, g_stage1_sig_buf)) {
    return -11;
  }
  uint32_t n3 = rd_u32_le(g_stage1_sig_buf, (uint64_t)n2);
  wr_u32_le(frame20, 16ULL, n3);
  int64_t payload_base = cap_aosslot1_frame_check(frame20, 20ULL, (int64_t)slot_cap);
  if (payload_base < 0LL || n3 != 0U) {
    return -12;
  }

  /* 4. Verify sha256(AOSU1_wire) == AOSC.release_{a|b} and SIG-HYBRID-1 (Ed25519 + ML-DSA-65 +
   *    cap_hybrid_sig_count) via a64_stage1_verify_hybrid_pq. */
  uint8_t aosu1_hash[32];
  if (cap_sha256(g_stage1_aosu1_buf, (uint64_t)n1, aosu1_hash, 32ULL, g_stage1_scratch, 512ULL) != 0LL ||
      !a64_mem_eq(aosu1_hash, aosc_release_digest, 32ULL)) {
    return -13;
  }
  uint64_t n_valid = 0ULL;
  int64_t sig_rc = a64_stage1_verify_hybrid_pq(aosu1_hash, g_stage1_sig_buf, (uint64_t)n2, &n_valid);
  if (sig_rc != 0LL) {
    return (int)sig_rc;
  }

  /* 5. Parse AOSU1 manifest with alignment-safe byte readers, verify Root-3 cap_ba_release_admit,
   *    rollback floor, kernel_cid, and 6 arch-pinned policy digests. */
  static const uint8_t aosu1_magic[6] = {'A', 'O', 'S', 'U', '1', 0};
  if (n1 < 389U || !a64_mem_eq(g_stage1_aosu1_buf, aosu1_magic, 6ULL) || rd_u16_le(g_stage1_aosu1_buf, 6ULL) != 1U) {
    return -18;
  }
  uint8_t rel_kind = g_stage1_aosu1_buf[8];
  uint8_t rel_tier = g_stage1_aosu1_buf[9];
  uint32_t rel_epoch = rd_u32_le(g_stage1_aosu1_buf, 10ULL);
  uint32_t rel_class = rd_u32_le(g_stage1_aosu1_buf, 14ULL);
  uint32_t rel_svn = rd_u32_le(g_stage1_aosu1_buf, 26ULL);
  uint32_t rel_min_s1 = rd_u32_le(g_stage1_aosu1_buf, 30ULL);
  const uint8_t *kernel_cid = g_stage1_aosu1_buf + 51U;
  uint64_t kernel_sz = rd_u64_le(g_stage1_aosu1_buf, 83ULL);
  const uint8_t *init_cid = g_stage1_aosu1_buf + 91U;
  uint64_t init_sz = rd_u64_le(g_stage1_aosu1_buf, 123ULL);
  const uint8_t *d_aosp1 = g_stage1_aosu1_buf + 131U;
  const uint8_t *d_aosbs1 = g_stage1_aosu1_buf + 163U;
  const uint8_t *d_aosn1 = g_stage1_aosu1_buf + 195U;
  const uint8_t *d_aosi1 = g_stage1_aosu1_buf + 227U;
  const uint8_t *d_aosd1 = g_stage1_aosu1_buf + 259U;
  const uint8_t *d_aosh1 = g_stage1_aosu1_buf + 291U;
  const uint8_t *d_tpkg = g_stage1_aosu1_buf + 323U;
  const uint8_t *d_nrec = g_stage1_aosu1_buf + 355U;

  if (!a64_is_zero32(d_tpkg) || !a64_is_zero32(d_nrec)) {
    return -19;
  }
  if ((uint64_t)rel_svn < g_floor_state.floor_ver) {
    return -20; /* ERR_ROLLBACK */
  }
  uint8_t ba_args_bytes[18U * 8U];
  const uint64_t ba_vals[18] = {
    n_valid, A64_THR_RELEASE, 0ULL, 0ULL, 0ULL,
    (uint64_t)rel_kind, 1ULL, (uint64_t)rel_epoch, (uint64_t)A64_TRUST_EPOCH,
    (uint64_t)rel_svn, g_floor_state.floor_ver, 4294967295ULL,
    (uint64_t)rel_class, (uint64_t)A64_DEVICE_CLASS, (uint64_t)rel_tier, (uint64_t)A64_TIER,
    (uint64_t)rel_min_s1, 1ULL
  };
  for (uint32_t i = 0U; i < 18U; i++) {
    wr_u64_le(ba_args_bytes, (uint64_t)i * 8ULL, ba_vals[i]);
  }
  if (cap_ba_release_admit(ba_args_bytes, sizeof(ba_args_bytes)) != 1LL) {
    return -21;
  }
  if (!a64_mem_eq(kernel_cid, bi->kernel_sha256, 32ULL)) {
    return -22;
  }
  if (!a64_mem_eq(d_aosp1, CAP_A64_DIGEST_AOSP1, 32ULL) ||
      !a64_mem_eq(d_aosbs1, CAP_A64_DIGEST_AOSBS1, 32ULL) ||
      !a64_mem_eq(d_aosn1, CAP_A64_DIGEST_AOSN1_A64, 32ULL) ||
      !a64_mem_eq(d_aosi1, CAP_A64_DIGEST_AOSI1_A64, 32ULL) ||
      !a64_mem_eq(d_aosd1, CAP_A64_DIGEST_AOSD1, 32ULL) ||
      !a64_mem_eq(d_aosh1, CAP_A64_DIGEST_AOSH1_A64, 32ULL)) {
    return -23;
  }

  uint64_t region_len = slot_cap - (uint64_t)payload_base;
  if (kernel_sz == 0ULL || init_sz == 0ULL || init_sz > A64_MAX_ELF_BYTES ||
      kernel_sz > region_len || init_sz > region_len - kernel_sz) {
    return -24;
  }

  /* 6. Verify init (2) ELF via AOSB1 Merkle CID + elf_hdr_check_a64 and store kernel snapshot. */
  memset(g_snaps, 0, sizeof(g_snaps));
  if (!a64_slot_read_bytes(slot_base_sec, slot_cap, (uint64_t)payload_base + kernel_sz,
                           init_sz, g_stage1_verify_buf)) {
    return -25;
  }
  uint8_t got_cid[32];
  if (!a64_aosb1_merkle_cid(g_stage1_verify_buf, init_sz, got_cid) ||
      !a64_mem_eq(got_cid, init_cid, 32ULL)) {
    return -26;
  }
  if (elf_hdr_check_a64(g_stage1_verify_buf, init_sz) < 1LL) {
    return -27;
  }
  if (!a64_store_snapshot(A64_DOM_INIT, g_stage1_verify_buf, init_sz)) {
    return -28;
  }

  /* 7. Verify all CAPSTONE-A64-V1 SysBundleRefs (blk_drv=40, files=3, nic_drv=46). */
  uint16_t app_cnt = rd_u16_le(g_stage1_aosu1_buf, 387ULL);
  uint64_t ap = 389ULL;
  uint64_t expect_off = kernel_sz + init_sz;
  uint64_t seen_mask = 0ULL;
  for (uint16_t i = 0U; i < app_cnt; i++) {
    if (ap + 2ULL > (uint64_t)n1) {
      return -29;
    }
    uint16_t slen = rd_u16_le(g_stage1_aosu1_buf, ap);
    ap += 2ULL;
    if (slen == 0U || slen > 96U || ap + (uint64_t)slen + 48ULL > (uint64_t)n1) {
      return -30;
    }
    const uint8_t *aid = g_stage1_aosu1_buf + ap;
    ap += (uint64_t)slen;
    const uint8_t *aosa1_dig = g_stage1_aosu1_buf + ap;
    uint64_t boff = rd_u64_le(g_stage1_aosu1_buf, ap + 32ULL);
    uint64_t blen = rd_u64_le(g_stage1_aosu1_buf, ap + 40ULL);
    ap += 48ULL;
    if (boff != expect_off || blen < 4ULL || boff > region_len || blen > region_len - boff ||
        blen > sizeof(g_stage1_verify_buf)) {
      return -31;
    }
    expect_off += blen;
    if (!a64_slot_read_bytes(slot_base_sec, slot_cap, (uint64_t)payload_base + boff,
                             blen, g_stage1_verify_buf)) {
      return -32;
    }
    uint32_t aosa1_len = rd_u32_le(g_stage1_verify_buf, 0ULL);
    if (aosa1_len == 0U || aosa1_len > 4096U || 4ULL + (uint64_t)aosa1_len > blen) {
      return -33;
    }
    const uint8_t *aosa1_wire = g_stage1_verify_buf + 4U;
    uint8_t aosa1_hash[32];
    if (cap_sha256(aosa1_wire, (uint64_t)aosa1_len, aosa1_hash, 32ULL, g_stage1_scratch, 512ULL) != 0LL ||
        !a64_mem_eq(aosa1_hash, aosa1_dig, 32ULL)) {
      return -34;
    }
    uint8_t parsed_aid[96];
    uint8_t ent_cid[32];
    uint64_t parsed_aid_len = 0ULL;
    uint64_t ent_sz = 0ULL;
    if (!a64_parse_aosa1_entry(aosa1_wire, (uint64_t)aosa1_len, parsed_aid, &parsed_aid_len, ent_cid, &ent_sz) ||
        parsed_aid_len != (uint64_t)slen || !a64_mem_eq(parsed_aid, aid, (uint64_t)slen) ||
        4ULL + (uint64_t)aosa1_len + ent_sz != blen) {
      return -35;
    }
    const a64_svc_desc_t *sd = a64_find_svc_by_app_id(aid, (uint64_t)slen);
    if (sd == NULL || sd->dom_id >= 64U || (seen_mask & (1ULL << sd->dom_id)) != 0ULL) {
      return -36;
    }
    seen_mask |= (1ULL << sd->dom_id);
    const uint8_t *ent_elf = g_stage1_verify_buf + 4U + aosa1_len;
    if (!a64_aosb1_merkle_cid(ent_elf, ent_sz, got_cid) || !a64_mem_eq(got_cid, ent_cid, 32ULL) ||
        elf_hdr_check_a64(ent_elf, ent_sz) < 1LL || !a64_store_snapshot(sd->dom_id, ent_elf, ent_sz)) {
      return -37;
    }
  }
  if (ap + 2ULL > (uint64_t)n1) {
    return -38;
  }
  uint16_t vlen = rd_u16_le(g_stage1_aosu1_buf, ap);
  if (ap + 2ULL + (uint64_t)vlen != (uint64_t)n1) {
    return -39;
  }
  uint64_t req_mask = (1ULL << A64_DOM_BLK) | (1ULL << A64_DOM_FILES) | (1ULL << A64_DOM_NIC);
  if ((seen_mask & req_mask) != req_mask) {
    return -40;
  }

  /* H3: Reset release VirtIO-Blk device and scrub kernel-only Stage-1 DMA aperture before handoff to blk_drv. */
  if (a64_virtio_stage1_handoff_blk() != 0) {
    return -42;
  }

  g_aosu1_svn = rel_svn;
  __atomic_store_n(&g_kernel_snapshot_valid, 1U, __ATOMIC_RELEASE);
  return (a64_spawn_certified_domain(A64_DOM_INIT) >= 0LL) ? 0 : -41;
}

/* Scheduler dispatch helper: reaps any quiescent DS_DYING slots, then selects a DS_RUNNABLE domain
 * under SchedLock, binds loaded_slot/gen, activates its TTBR0_EL1, and enters EL0. */
static int a64_try_dispatch_next(uint32_t cpu) {
  a64_reap_all_dying_slots();
  a64_spin_lock(&g_sched_lock);
  for (uint32_t s = 0U; s < ST_ND; s++) {
    if (g_doms[s].used && g_doms[s].d_state == DS_RUNNABLE &&
        g_doms[s].ttbr0_pa != 0ULL && g_doms[s].entry_va != 0ULL) {
      g_doms[s].d_state = DS_RUNNING;
      g_doms[s].loaded_cpu_mask |= (1ULL << cpu);
      g_percpu[cpu].loaded_slot = s;
      g_percpu[cpu].loaded_gen = g_doms[s].dom_gen;
      g_percpu[cpu].cur_dom_dying = 0U;
      uint64_t pt_pa = g_doms[s].ttbr0_pa;
      uint64_t entry_va = g_doms[s].entry_va;
      uint64_t stack_va = g_doms[s].stack_va;
      a64_spin_unlock(&g_sched_lock);
      a64_ttbr0_activate(pt_pa, (uint16_t)(s + 1U));
      a64_enter_el0(entry_va, stack_va);
      return 1;
    }
  }
  a64_spin_unlock(&g_sched_lock);
  return 0;
}

void a64_idle_el1(void) {
#ifdef A64_HOST_TEST
  (void)a64_try_dispatch_next(a64_cpu_id());
#else
  a64_el1_enable_irq_pan();
  uint32_t cpu = a64_cpu_id();
  for (;;) {
    if (!a64_try_dispatch_next(cpu)) {
      a64_el1_wfi();
    }
  }
#endif
}

/* EL0 synchronous exception dispatcher: only EC==0x15 with imm16==0 enters a64_handle_svc;
 * all other EL0 sync faults terminate the faulting domain via cut1_end_locked, switch TTBR0_EL1
 * to idle + EPD0=1 + ISB, invalidate the retiring ASID, reap if quiescent, and redirect to
 * a64_idle_el1_trampoline with SPSR_EL1.PAN set (L1+L2). */
void a64_handle_el0_sync(a64_trap_frame_t *tf, uint64_t esr) {
  uint32_t ec = (uint32_t)((esr >> 26) & 0x3fU);
  uint32_t imm = (uint32_t)(esr & 0xffffU);
  if (ec == 0x15U && imm == 0U) {
    a64_handle_svc(tf, esr);
    return;
  }
  uint32_t cpu = a64_cpu_id();
  uint32_t caller_slot = g_percpu[cpu].loaded_slot;
  uint64_t caller_gen = g_percpu[cpu].loaded_gen;
  a64_spin_lock(&g_sched_lock);
  (void)cut1_end_locked(caller_slot, caller_gen);
  if (caller_slot < ST_ND) {
    g_doms[caller_slot].loaded_cpu_mask &= ~(1ULL << cpu);
  }
  g_percpu[cpu].cur_dom_dying = 1U;
  g_percpu[cpu].loaded_slot = ST_ND;
  g_percpu[cpu].loaded_gen = 0ULL;
  a64_spin_unlock(&g_sched_lock);
  a64_mmu_switch_ttbr0_idle();
  if (caller_slot < ST_ND) {
    a64_tlbi_asid(caller_slot);
    (void)a64_domain_reap_cut2(caller_slot);
  }
  tf->elr_el1 = (uint64_t)(uintptr_t)a64_idle_el1_trampoline;
  tf->spsr_el1 = A64_SPSR_EL1H_PAN;
}

/* Lock-free fatal EL1 synchronous fault handler (Opus L-8a): marks HEALTH_DEGRADED atomically
 * without acquiring any spinlocks (zero deadlock), preserves the first fault's (esr, far, elr, cpu_id)
 * against re-entrancy (halting in pure WFE without re-invoking HVC #0 on re-entry), switches
 * TTBR0_EL1 to idle, and halts deterministically via PSCI SYSTEM_OFF on target hardware. */
void a64_el1_fatal_fault(uint64_t esr, uint64_t far, uint64_t elr) {
  __atomic_store_n(&g_health_dirty, 1U, __ATOMIC_SEQ_CST);
  __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_SEQ_CST);
  if (__atomic_exchange_n(&g_el1_fatal_fault.occurred, 1U, __ATOMIC_ACQ_REL) != 0U) {
    a64_el1_wfe_halt();
    return;
  }
  __atomic_store_n(&g_el1_fatal_fault.esr, esr, __ATOMIC_RELAXED);
  __atomic_store_n(&g_el1_fatal_fault.far, far, __ATOMIC_RELAXED);
  __atomic_store_n(&g_el1_fatal_fault.elr, elr, __ATOMIC_RELAXED);
  __atomic_store_n(&g_el1_fatal_fault.cpu_id, a64_cpu_id(), __ATOMIC_RELAXED);
  a64_mmu_switch_ttbr0_idle();
  a64_el1_psci_system_off();
}

/* Closed-world CAPSTONE-A64-V1 IPC route permission matrix (forbids self-send and unauthorized edges). */
static int a64_ipc_route_allowed(uint32_t src_dom, uint64_t dst_dom, int is_reply) {
  if (src_dom == 0U || dst_dom == 0ULL || dst_dom > A64_IPC_SRC_DOM_MASK ||
      (uint64_t)src_dom == dst_dom) {
    return 0;
  }
  uint32_t dst = (uint32_t)dst_dom;
  if (!is_reply) {
    if (src_dom == A64_DOM_INIT) {
      return (dst == A64_DOM_FILES || dst == A64_DOM_BLK || dst == A64_DOM_NIC) ? 1 : 0;
    }
    if (src_dom == A64_DOM_FILES) {
      return (dst == A64_DOM_BLK || dst == A64_DOM_NIC) ? 1 : 0;
    }
    return 0;
  }
  /* Replies strictly follow the reverse of allowed request edges. */
  if (src_dom == A64_DOM_FILES) {
    return (dst == A64_DOM_INIT) ? 1 : 0;
  }
  if (src_dom == A64_DOM_BLK || src_dom == A64_DOM_NIC) {
    return (dst == A64_DOM_INIT || dst == A64_DOM_FILES) ? 1 : 0;
  }
  return 0;
}

static int a64_ipc_src_valid(uint32_t src_dom, uint64_t src_gen) {
  return (src_dom != 0U && src_dom <= A64_IPC_SRC_DOM_MASK &&
          src_gen != 0ULL && src_gen <= A64_MAX_DOM_GEN) ? 1 : 0;
}

static int64_t a64_ipc_enqueue_req_locked(a64_dom_t *dst, uint64_t msg,
                                          uint32_t src_dom, uint64_t src_gen,
                                          uint8_t move_slot_idx) {
  if (dst == NULL || !a64_ipc_src_valid(src_dom, src_gen)) {
    return AOS_EINVAL;
  }
  if (dst->ipc_q_cnt >= A64_IPC_Q_CAP) {
    return AOS_EBUSY;
  }
  uint32_t tail = (dst->ipc_q_head + dst->ipc_q_cnt) % A64_IPC_Q_CAP;
  dst->ipc_q[tail].msg = msg;
  dst->ipc_q[tail].src_word = A64_IPC_SRC_PACK(src_dom, src_gen);
  dst->ipc_q[tail].move_slot_idx = move_slot_idx;
  dst->ipc_q_cnt++;
  return AOS_OK;
}

static int64_t a64_ipc_put_rep_locked(a64_dom_t *dst, uint32_t src_slot, uint64_t msg,
                                      uint32_t src_dom, uint64_t src_gen,
                                      uint8_t move_slot_idx) {
  if (dst == NULL || src_slot >= ST_ND || !a64_ipc_src_valid(src_dom, src_gen)) {
    return AOS_EINVAL;
  }
  if (dst->ipc_rep_valid[src_slot] != 0U &&
      dst->ipc_rep_slot[src_slot].move_slot_idx < 8U) {
    return AOS_EBUSY;
  }
  dst->ipc_rep_slot[src_slot].msg = msg;
  dst->ipc_rep_slot[src_slot].src_word = A64_IPC_SRC_PACK(src_dom, src_gen);
  dst->ipc_rep_slot[src_slot].move_slot_idx = move_slot_idx;
  dst->ipc_rep_valid[src_slot] = 1U;
  return AOS_OK;
}

/* M2 + L-8c: Lock-protected EL0 IPC page move restricted strictly to mapped, writable, non-exec
 * Normal pages in [A64_U_HEAP_LO, A64_U_HEAP_HI), tracking/transferring or scrubbing the moved PA
 * and stamping authenticated (src_dom, src_gen) into the destination request queue or per-sender
 * reply slot. Acquires g_frame_lock -> g_sched_lock (matching Cut-2 lock order). */
static int64_t a64_ipc_send_move_page(uint32_t cpu, uint32_t caller_slot,
                                      uint64_t dst_dom_id, uint64_t msg,
                                      uint64_t page_va, uint64_t flags) {
  if (caller_slot >= ST_ND) {
    return AOS_EFAULT;
  }
  if ((msg >> 63) != 0ULL) {
    return AOS_EINVAL;
  }
  int is_reply = ((flags & A64_IPC_F_REPLY) != 0ULL) ? 1 : 0;
  int msg_is_reply = ((msg & A64_IPC_MSG_IS_REPLY) != 0ULL) ? 1 : 0;
  if (dst_dom_id == 0ULL) {
    if (is_reply || msg != 0ULL) {
      return AOS_EINVAL;
    }
  } else if (is_reply != msg_is_reply) {
    return AOS_EINVAL;
  }
  if ((page_va & (A64_PG_SZ - 1ULL)) != 0ULL) {
    return AOS_EINVAL;
  }
  if (page_va < A64_U_HEAP_LO || page_va >= A64_U_HEAP_HI) {
    return AOS_EFAULT;
  }

  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_sched_lock);
  a64_dom_t *caller = &g_doms[caller_slot];
  if (!caller->used || !a64_dom_state_is_live(caller->d_state) ||
      caller->ipc_closed != 0U || caller->l3_pt == NULL ||
      g_percpu[cpu].loaded_gen == 0ULL || g_percpu[cpu].loaded_gen != caller->dom_gen) {
    int64_t err = (caller->ipc_closed != 0U || !a64_dom_state_is_live(caller->d_state) ||
                   g_percpu[cpu].loaded_gen == 0ULL || g_percpu[cpu].loaded_gen != caller->dom_gen)
                  ? AOS_ESTALE : AOS_EFAULT;
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return err;
  }

  uint32_t l3_idx = (uint32_t)((page_va - A64_U_LO) >> 12);
  uint64_t cur_pte = __atomic_load_n(&caller->l3_pt[l3_idx], __ATOMIC_ACQUIRE);
  int64_t cur_cls = a64_pte_classify((int64_t)cur_pte);
  if (cur_cls == -2LL) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return AOS_ESTALE;
  }
  /* Require valid L3 page with AP=EL0-RW (bits[7:6]==1), Normal memory (AttrIndx==0), and UXN=1. */
  if (cur_cls != 1LL || ((cur_pte >> 6) & 3ULL) != 1ULL ||
      ((cur_pte >> 2) & 7ULL) != 0ULL || (cur_pte & (1ULL << 54)) == 0ULL) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return AOS_EFAULT;
  }

  uint32_t dst_slot = ST_ND;
  uint32_t dst_ms = 8U;
  if (dst_dom_id != 0ULL) {
    if (!a64_ipc_route_allowed(caller->dom_id, dst_dom_id, is_reply)) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EPERM;
    }
    if (!a64_ipc_src_valid(caller->dom_id, caller->dom_gen)) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EINVAL;
    }
    for (uint32_t s = 0U; s < ST_ND; s++) {
      if (s != caller_slot && g_doms[s].used && a64_dom_state_is_live(g_doms[s].d_state) &&
          g_doms[s].ipc_closed == 0U && (uint64_t)g_doms[s].dom_id == dst_dom_id) {
        dst_slot = s;
        break;
      }
    }
    if (dst_slot >= ST_ND) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_ESTALE;
    }
    if (!is_reply && g_doms[dst_slot].ipc_q_cnt >= A64_IPC_Q_CAP) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EBUSY;
    }
    if (is_reply && g_doms[dst_slot].ipc_rep_valid[caller_slot] != 0U &&
        g_doms[dst_slot].ipc_rep_slot[caller_slot].move_slot_idx < 8U) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EBUSY;
    }
    for (uint32_t i = 0U; i < 8U; i++) {
      if (g_doms[dst_slot].move_slot_state[i] == MOVE_SLOT_FREE) {
        dst_ms = i;
        break;
      }
    }
    if (dst_ms >= 8U) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EBUSY;
    }
  }

  uint32_t src_ms = 8U;
  for (uint32_t i = 0U; i < 8U; i++) {
    if (caller->move_slot_state[i] == MOVE_SLOT_FREE) {
      src_ms = i;
      break;
    }
  }
  if (src_ms >= 8U) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return AOS_EBUSY;
  }

  uint64_t moved_pa = cur_pte & 0x0000fffffffff000ULL;
  if (moved_pa == 0ULL) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return AOS_EFAULT;
  }
  caller->move_slot_state[src_ms] = MOVE_SLOT_RESERVED;
  caller->move_slot_owner_gen[src_ms] = caller->dom_gen;
  caller->move_slot_pa[src_ms] = moved_pa;
  caller->move_slot_va[src_ms] = page_va;
  caller->move_inflight_cnt++;

  int64_t rc = a64_mmu_tombstone_page(caller->l3_pt, page_va, caller->asid);
  if (rc != AOS_OK) {
    caller->move_slot_state[src_ms] = MOVE_SLOT_FREE;
    caller->move_slot_owner_gen[src_ms] = 0ULL;
    caller->move_slot_pa[src_ms] = 0ULL;
    caller->move_slot_va[src_ms] = 0ULL;
    caller->move_inflight_cnt--;
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return rc;
  }

  if (dst_slot < ST_ND && dst_ms < 8U) {
    a64_dom_t *dst = &g_doms[dst_slot];
    dst->move_slot_state[dst_ms] = MOVE_SLOT_PUBLISHED;
    dst->move_slot_owner_gen[dst_ms] = dst->dom_gen;
    dst->move_slot_pa[dst_ms] = moved_pa;
    dst->move_slot_va[dst_ms] = page_va;
    if (is_reply) {
      (void)a64_ipc_put_rep_locked(dst, caller_slot, msg, caller->dom_id, caller->dom_gen,
                                   (uint8_t)dst_ms);
    } else {
      (void)a64_ipc_enqueue_req_locked(dst, msg, caller->dom_id, caller->dom_gen,
                                       (uint8_t)dst_ms);
    }
  } else if (moved_pa != 0ULL) {
    /* Unaddressed move: scrub and release immediately so the page is never silently leaked. */
    memset((void *)(uintptr_t)A64_PA_TO_KVA(moved_pa), 0, A64_PG_SZ);
  }

  caller->move_slot_state[src_ms] = MOVE_SLOT_FREE;
  caller->move_slot_owner_gen[src_ms] = 0ULL;
  caller->move_slot_pa[src_ms] = 0ULL;
  caller->move_slot_va[src_ms] = 0ULL;
  caller->move_inflight_cnt--;

  uint64_t others = caller->loaded_cpu_mask & ~(1ULL << cpu);
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_frame_lock);
  if (others != 0ULL) {
    a64_gicv3_send_sgi0(others);
  }
  a64_cpu_sev();
  return AOS_OK;
}

/* Lock-protected message-only IPC send enforcing closed-world route permissions, reply-bit
 * consistency, g_frame_lock -> g_sched_lock serialization, and loaded_gen != 0 ABA checks. */
static int64_t a64_ipc_send_msg(uint32_t cpu, uint32_t caller_slot,
                                uint64_t dst_dom_id, uint64_t msg, uint64_t flags) {
  if (caller_slot >= ST_ND) {
    return AOS_EPERM;
  }
  if (dst_dom_id == 0ULL || (msg >> 63) != 0ULL) {
    return AOS_EINVAL;
  }
  int is_reply = ((flags & A64_IPC_F_REPLY) != 0ULL) ? 1 : 0;
  int msg_is_reply = ((msg & A64_IPC_MSG_IS_REPLY) != 0ULL) ? 1 : 0;
  if (is_reply != msg_is_reply) {
    return AOS_EINVAL;
  }
  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_sched_lock);
  a64_dom_t *caller = &g_doms[caller_slot];
  if (!caller->used || !a64_dom_state_is_live(caller->d_state) ||
      caller->ipc_closed != 0U || g_percpu[cpu].loaded_gen == 0ULL ||
      g_percpu[cpu].loaded_gen != caller->dom_gen) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return AOS_ESTALE;
  }
  if (!a64_ipc_route_allowed(caller->dom_id, dst_dom_id, is_reply)) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return AOS_EPERM;
  }
  uint32_t dst_slot = ST_ND;
  for (uint32_t s = 0U; s < ST_ND; s++) {
    if (s != caller_slot && g_doms[s].used && a64_dom_state_is_live(g_doms[s].d_state) &&
        g_doms[s].ipc_closed == 0U && (uint64_t)g_doms[s].dom_id == dst_dom_id) {
      dst_slot = s;
      break;
    }
  }
  if (dst_slot >= ST_ND) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return AOS_ESTALE;
  }
  int64_t rc = is_reply
                 ? a64_ipc_put_rep_locked(&g_doms[dst_slot], caller_slot, msg,
                                          caller->dom_id, caller->dom_gen, A64_IPC_NO_MOVE_SLOT)
                 : a64_ipc_enqueue_req_locked(&g_doms[dst_slot], msg,
                                              caller->dom_id, caller->dom_gen, A64_IPC_NO_MOVE_SLOT);
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_frame_lock);
  if (rc == AOS_OK) {
    a64_cpu_sev();
  }
  return rc;
}

static uint64_t a64_ipc_pick_rx_va_locked(const a64_dom_t *caller, uint64_t hint_va, uint64_t orig_va) {
  if (caller == NULL || caller->l3_pt == NULL) {
    return 0ULL;
  }
  if (hint_va >= A64_U_HEAP_LO && hint_va < A64_U_HEAP_HI && (hint_va & (A64_PG_SZ - 1ULL)) == 0ULL) {
    int64_t cls = a64_mmu_classify_page(caller->l3_pt, hint_va);
    if (cls == 0LL || cls == -2LL) {
      return hint_va;
    }
  }
  if (orig_va >= A64_U_HEAP_LO && orig_va < A64_U_HEAP_HI && (orig_va & (A64_PG_SZ - 1ULL)) == 0ULL) {
    int64_t cls = a64_mmu_classify_page(caller->l3_pt, orig_va);
    if (cls == 0LL || cls == -2LL) {
      return orig_va;
    }
  }
  for (uint64_t va = A64_U_HEAP_LO; va < A64_U_HEAP_HI; va += A64_PG_SZ) {
    int64_t cls = a64_mmu_classify_page(caller->l3_pt, va);
    if (cls == 0LL || cls == -2LL) {
      return va;
    }
  }
  return 0ULL;
}

/* Lock-protected IPC receive (blocking=0 for SYS_IPC_RECV, blocking=1 for SYS_IPC_WAIT):
 * want_reply_dom == 0 dequeues the next request from ipc_q (never replies);
 * want_reply_dom != 0 dequeues the reply from ipc_rep_slot matching want_reply_dom (never requests).
 * If the entry carries a published move page, maps it into caller->l3_pt and returns its VA in x2. */
static int64_t a64_ipc_recv_msg(uint32_t cpu, uint32_t caller_slot,
                                uint64_t want_reply_dom, uint64_t rx_va_hint,
                                int blocking, uint64_t *out_x1, uint64_t *out_x2) {
  if (out_x1 != NULL) {
    *out_x1 = 0ULL;
  }
  if (out_x2 != NULL) {
    *out_x2 = 0ULL;
  }
  if (caller_slot >= ST_ND) {
    return AOS_EPERM;
  }
  if (want_reply_dom > A64_IPC_SRC_DOM_MASK) {
    return AOS_EINVAL;
  }
  if (rx_va_hint != 0ULL) {
    if ((rx_va_hint & (A64_PG_SZ - 1ULL)) != 0ULL) {
      return AOS_EINVAL;
    }
    if (rx_va_hint < A64_U_HEAP_LO || rx_va_hint >= A64_U_HEAP_HI) {
      return AOS_EFAULT;
    }
  }

#ifdef A64_HOST_TEST
  const uint32_t max_spins = 1U;
#else
  const uint32_t max_spins = blocking ? 4096U : 1U;
#endif
  for (uint32_t spin = 0U; spin < max_spins; spin++) {
    a64_spin_lock(&g_frame_lock);
    a64_spin_lock(&g_sched_lock);
    a64_dom_t *caller = &g_doms[caller_slot];
    if (!caller->used || !a64_dom_state_is_live(caller->d_state) ||
        caller->ipc_closed != 0U || g_percpu[cpu].loaded_gen == 0ULL ||
        g_percpu[cpu].loaded_gen != caller->dom_gen) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_ESTALE;
    }
    if (want_reply_dom != 0ULL && want_reply_dom == (uint64_t)caller->dom_id) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EINVAL;
    }

    int found = 0;
    a64_ipc_entry_t ent;
    memset(&ent, 0, sizeof(ent));
    ent.move_slot_idx = A64_IPC_NO_MOVE_SLOT;
    if (want_reply_dom == 0ULL) {
      if (caller->ipc_q_cnt > 0U) {
        ent = caller->ipc_q[caller->ipc_q_head];
        memset(&caller->ipc_q[caller->ipc_q_head], 0, sizeof(caller->ipc_q[0]));
        caller->ipc_q[caller->ipc_q_head].move_slot_idx = A64_IPC_NO_MOVE_SLOT;
        caller->ipc_q_head = (caller->ipc_q_head + 1U) % A64_IPC_Q_CAP;
        caller->ipc_q_cnt--;
        found = 1;
      }
    } else {
      for (uint32_t s = 0U; s < ST_ND; s++) {
        if (caller->ipc_rep_valid[s] != 0U &&
            (uint64_t)A64_IPC_SRC_DOM(caller->ipc_rep_slot[s].src_word) == want_reply_dom) {
          ent = caller->ipc_rep_slot[s];
          caller->ipc_rep_valid[s] = 0U;
          memset(&caller->ipc_rep_slot[s], 0, sizeof(caller->ipc_rep_slot[0]));
          caller->ipc_rep_slot[s].move_slot_idx = A64_IPC_NO_MOVE_SLOT;
          found = 1;
          break;
        }
      }
    }

    if (found) {
      uint64_t mapped_va = 0ULL;
      if (ent.move_slot_idx < 8U) {
        uint32_t ms = (uint32_t)ent.move_slot_idx;
        if (caller->move_slot_state[ms] == MOVE_SLOT_PUBLISHED &&
            caller->move_slot_owner_gen[ms] == caller->dom_gen &&
            caller->move_slot_pa[ms] != 0ULL) {
          uint64_t dst_va = a64_ipc_pick_rx_va_locked(caller, rx_va_hint, caller->move_slot_va[ms]);
          if (dst_va != 0ULL &&
              a64_mmu_map_page(caller->l3_pt, dst_va, caller->asid, caller->move_slot_pa[ms],
                               A64_PTE_F_USER | A64_PTE_F_W) == AOS_OK) {
            mapped_va = dst_va;
          } else {
            memset((void *)(uintptr_t)A64_PA_TO_KVA(caller->move_slot_pa[ms]), 0, A64_PG_SZ);
          }
          caller->move_slot_state[ms] = MOVE_SLOT_FREE;
          caller->move_slot_owner_gen[ms] = 0ULL;
          caller->move_slot_pa[ms] = 0ULL;
          caller->move_slot_va[ms] = 0ULL;
        }
      }
      if (caller->d_state == DS_BLOCKED) {
        caller->d_state = DS_RUNNING;
      }
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      if (out_x1 != NULL) {
        *out_x1 = ent.src_word;
      }
      if (out_x2 != NULL) {
        *out_x2 = mapped_va;
      }
      return (int64_t)ent.msg;
    }

    if (!blocking) {
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EBUSY;
    }
    caller->d_state = DS_BLOCKED;
#ifdef A64_HOST_TEST
    g_host_ipc_wait_blocked_cnt++;
    caller->d_state = DS_RUNNING;
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    return AOS_EBUSY;
#else
    if (spin + 1U >= max_spins) {
      caller->d_state = DS_RUNNING;
      a64_spin_unlock(&g_sched_lock);
      a64_spin_unlock(&g_frame_lock);
      return AOS_EBUSY;
    }
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_frame_lock);
    a64_cpu_yield();
#endif
  }
  return AOS_EBUSY;
}

void a64_handle_svc(a64_trap_frame_t *tf, uint64_t esr) {
  (void)esr;
  uint64_t nr = tf->x[8];
  uint64_t a0 = tf->x[0];
  uint64_t a1 = tf->x[1];
  uint64_t a2 = tf->x[2];
  uint64_t a3 = tf->x[3];
  uint64_t a4 = tf->x[4];
  uint64_t a5 = tf->x[5];
  (void)a4;
  (void)a5;

  int64_t ret = AOS_ENOSYS;
  uint64_t out_x1 = 0ULL;
  uint64_t out_x2 = 0ULL;
  if (nr < SYS_COUNT) {
    uint32_t cpu = a64_cpu_id();
    uint32_t caller_slot = g_percpu[cpu].loaded_slot;
    a64_dom_t *caller = (caller_slot < ST_ND) ? &g_doms[caller_slot] : NULL;
    uint64_t caller_gen = 0ULL;
    uint32_t caller_dom_id = 0U;
    switch (nr) {
      case SYS_IPC_SEND_MOVE:
        if ((a3 & ~(A64_IPC_F_MOVE_PAGE | A64_IPC_F_REPLY)) != 0ULL) {
          ret = AOS_EINVAL;
        } else if ((a3 & A64_IPC_F_MOVE_PAGE) != 0ULL) {
          ret = a64_ipc_send_move_page(cpu, caller_slot, a0, a1, a2, a3);
        } else {
          ret = a64_ipc_send_msg(cpu, caller_slot, a0, a1, a3);
        }
        break;
      case SYS_IPC_RECV:
        ret = a64_ipc_recv_msg(cpu, caller_slot, a0, a1, 0, &out_x1, &out_x2);
        break;
      case SYS_IPC_WAIT:
        ret = a64_ipc_recv_msg(cpu, caller_slot, a0, a1, 1, &out_x1, &out_x2);
        break;
      case SYS_DOMAIN_SPAWN:
      case SYS_DOMAIN_SPAWN_ELF:
        ret = AOS_ENOSYS;
        break;
      case SYS_BLK_IO:
        if (!a64_caller_auth_valid(cpu, caller_slot, &caller_gen, &caller_dom_id)) {
          ret = AOS_EPERM;
        } else {
          ret = a64_virtio_sys_blk_io(caller_slot, caller_dom_id, caller_gen, a1, a2, a3);
        }
        break;
      case SYS_CAP32_OP:
        /* Only SpaceEpoch subops (0..2) for live generation-matched files(3); others return AOS_ENOSYS. */
        if (a1 <= 2ULL && a64_caller_auth_valid(cpu, caller_slot, &caller_gen, &caller_dom_id) &&
            caller_dom_id == A64_DOM_FILES) {
          ret = AOS_OK;
        } else {
          ret = AOS_ENOSYS;
        }
        break;
      case SYS_GPU_COMMIT:
      case SYS_INP_RECV:
        ret = AOS_ENOSYS;
        break;
      case SYS_FLOOR_OP:
        /* H1: Require live generation-matched init(2) AND explicit capability authorization. */
        if (a1 == A64_FLOOR_OP_READ) {
          if (!a64_caller_auth_valid(cpu, caller_slot, &caller_gen, &caller_dom_id) ||
              caller_dom_id != A64_DOM_INIT ||
              !a64_cap_permit_for_gen(caller, caller_gen, a0, A64_OBJ_FLOOR, A64_PERM_READ)) {
            ret = AOS_EPERM;
          } else {
            a64_spin_lock(&g_permit_lock);
            a64_spin_lock(&g_sched_lock);
            ret = g_floor_state.valid ? (int64_t)g_floor_state.floor_ver : AOS_EPERM;
            a64_spin_unlock(&g_sched_lock);
            a64_spin_unlock(&g_permit_lock);
            out_x1 = A64_OUTCOME_CLEAN_NONE;
          }
        } else if (a1 == A64_FLOOR_OP_ADVANCE) {
          if (!a64_caller_auth_valid(cpu, caller_slot, &caller_gen, &caller_dom_id) ||
              caller_dom_id != A64_DOM_INIT ||
              !a64_cap_permit_for_gen(caller, caller_gen, a0, A64_OBJ_FLOOR, A64_PERM_ADVANCE)) {
            ret = AOS_EPERM;
          } else {
            ret = a64_floor_advance_commit(&out_x1);
          }
        } else {
          ret = AOS_EINVAL;
        }
        break;
      case SYS_DOMAIN_SPAWN_CERT:
        /* H1: Require live generation-matched init(2), SPAWN capability, and un-truncated 64-bit dom_id. */
        if (!a64_caller_auth_valid(cpu, caller_slot, &caller_gen, &caller_dom_id) ||
            caller_dom_id != A64_DOM_INIT ||
            !a64_cap_permit_for_gen(caller, caller_gen, a0, A64_OBJ_SPAWN, A64_PERM_SPAWN) ||
            a1 > 0xffffffffULL || !a64_dom_id_allowed(a1)) {
          ret = AOS_EPERM;
        } else {
          ret = a64_spawn_certified_domain((uint32_t)a1);
        }
        break;
      case SYS_DOM_IDENT:
        ret = a64_caller_auth_valid(cpu, caller_slot, &caller_gen, &caller_dom_id)
              ? (int64_t)caller_dom_id : AOS_EPERM;
        break;
      case SYS_SVC_READY:
        if (caller_slot < ST_ND) {
          uint64_t lgen = g_percpu[cpu].loaded_gen;
          a64_spin_lock(&g_sched_lock);
          if (a64_dom_is_live_locked(caller_slot) && lgen != 0ULL &&
              g_doms[caller_slot].dom_gen == lgen) {
            g_doms[caller_slot].ready_ver++;
            ret = (int64_t)g_doms[caller_slot].ready_ver;
          } else {
            ret = AOS_ESTALE;
          }
          a64_spin_unlock(&g_sched_lock);
        } else {
          ret = AOS_EPERM;
        }
        break;
      default:
        ret = AOS_ENOSYS;
        break;
    }
  }

  tf->x[0] = (uint64_t)ret;
  tf->x[1] = out_x1;
  tf->x[2] = out_x2;
  tf->x[3] = 0ULL;
  tf->x[4] = 0ULL;
}

void a64_handle_irq(a64_trap_frame_t *tf) {
  (void)tf;
  uint32_t intid = a64_gicv3_ack();
  if (intid >= 1020U && intid <= 1023U) {
    return;
  }
  a64_gicv3_eoi(intid);
}

int a64_boot_or_halt(void) {
  if (a64_gicv3_init() != 0) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_RELEASE);
    return -1;
  }
  /* H3 / M-R2-1: Probe VirtIO-MMIO and bind signed AOSH1-A64 block roles BEFORE any Stage-1 or
   * floor I/O. On any probe or topology/slot/INTID mismatch, fail closed immediately: refuse
   * Stage-1 (a64_capstone_stage1_verify) and return to EL1 idle with zero domains spawned. */
  if (a64_virtio_probe_all() != 0 || a64_virtio_bind_all_roles() != 0) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_RELEASE);
    return -2;
  }
  if (a64_capstone_stage1_verify() != 0) {
    __atomic_store_n(&g_health_state, HEALTH_DEGRADED, __ATOMIC_RELEASE);
    return -3;
  }
  return 0;
}

void a64_kernel_main(uint64_t dtb_pa) {
  (void)dtb_pa;
  a64_el1_init_cpu_id();
  a64_mmu_init_el1();
  if (a64_boot_or_halt() != 0) {
    a64_idle_el1();
    return;
  }
  a64_idle_el1();
}
