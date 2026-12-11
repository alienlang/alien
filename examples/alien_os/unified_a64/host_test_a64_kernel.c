/* examples/alien_os/unified_a64/host_test_a64_kernel.c -- Executed host unit harness for
 * CAPSTONE-A64-V1 Tier-2 kernel_a64.c + mmu_a64.c + virtio_mmio_a64.c + gicv3_a64.c linked
 * directly against the real compiled Typed Alien-S leaves (x64_leaves.o + x64_hal_leaves.o). */
#include "unified_a64.h"
#include "capstone_a64_mlpk.h"
#include "capstone_a64_sigblk.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Syscall hook satisfied for linked user_a64_files.c (-DA64_USER_UNIT_TEST).
 * Simulates blk_drv IPC data-window reply population into g_fs_io_sec on OP_BLK_READ_4K. */
static uint32_t g_host_files_svc_cnt = 0U;
static const uint8_t *g_host_blk_reply_sec = NULL;
static uint32_t g_host_blk_reply_err = 0U;
static uint16_t g_host_blk_last_op = 0x0400U;
static uint64_t g_host_blk_last_va = 0ULL;

int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                          uint64_t a3, uint64_t a4, uint64_t a5,
                          uint64_t *out_x1, uint64_t *out_x2) {
  (void)a4; (void)a5;
  g_host_files_svc_cnt++;
  if (out_x1 != NULL) {
    *out_x1 = 0ULL;
  }
  if (out_x2 != NULL) {
    *out_x2 = 0ULL;
  }
  if (nr == SYS_IPC_SEND_MOVE && a0 == (uint64_t)A64_DOM_BLK) {
    uint16_t op = (uint16_t)(a1 & 0xffffU);
    g_host_blk_last_op = op;
    g_host_blk_last_va = 0ULL;
    if (op == 0x0400U && a2 != 0ULL) {
      if ((a3 & A64_IPC_F_MOVE_PAGE) == 0ULL) {
        return AOS_EINVAL;
      }
      g_host_blk_last_va = a2;
      if (g_host_blk_reply_sec != NULL && g_host_blk_reply_err == 0U) {
        memcpy((uint8_t *)(uintptr_t)a2, g_host_blk_reply_sec, 4096U);
      }
    }
    return 0LL;
  }
  if (nr == SYS_IPC_WAIT) {
    if (out_x1 != NULL) {
      *out_x1 = A64_IPC_SRC_PACK(A64_DOM_BLK, 1ULL);
    }
    if (out_x2 != NULL) {
      *out_x2 = g_host_blk_last_va;
    }
    uint64_t oc = (g_host_blk_reply_err == 0U) ? A64_OUTCOME_COMMITTED : A64_OUTCOME_CLEAN_NONE;
    return (int64_t)((1ULL << 62) | (uint64_t)g_host_blk_last_op |
                     ((uint64_t)g_host_blk_reply_err << 16) | ((oc & 0xfULL) << 32));
  }
  return 0LL;
}

/* Linked from user_a64_files.c (-DA64_USER_UNIT_TEST) for host-side Section 2.2 IFC, AOSKBLK1,
 * and live a64_files_handle_req dispatch regression checks. */
extern uint32_t a64_files_ifc_admit(uint16_t op, uint32_t conf_cls, uint32_t dom_hwm,
                                    uint32_t dom_sinks_ceil, uint32_t req_sinks,
                                    uint32_t store_fenced, uint32_t bitmap_ready,
                                    uint32_t *out_hwm, uint32_t *out_sinks);
extern uint32_t a64_files_aoskblk1_check(const uint8_t *sec, uint32_t sec_len,
                                         uint64_t active_fresh_gen,
                                         uint32_t require_exact_fresh,
                                         uint32_t *out_plen, uint64_t *out_fgen,
                                         uint64_t *out_bgen,
                                         uint32_t *out_bseq, uint32_t *out_wctr);
extern void     a64_files_state_init(void);
extern uint32_t a64_files_get_dom_hwm(uint32_t dom_id);
extern uint32_t a64_files_get_dom_eff_sinks(uint32_t dom_id);
extern uint32_t a64_files_get_dom_last_sinks(uint32_t dom_id);
extern uint8_t *a64_files_io_sec_buf(void);
extern uint32_t a64_files_get_store_fenced(void);
extern uint32_t a64_files_get_mounted(void);
extern uint32_t a64_files_handle_req(uint32_t src_dom, uint64_t src_gen, uint64_t msg,
                                     const uint8_t *sec_opt, uint32_t sec_len,
                                     uint64_t *out_rep, uint32_t *out_sinks);

#define HT_DOM_KERNEL          1U
#define HT_OP_FS_STAT          0x0100U
#define HT_OP_FS_READ          0x0101U
#define HT_OP_FS_CREATE        0x0102U
#define HT_OP_FS_WRITE         0x0103U
#define HT_OP_FS_LIST          0x0104U
#define HT_OP_FS_CTL_SET_OBJ   0x0110U
#define HT_OP_FS_CTL_SET_POL   0x0111U
#define HT_OP_FS_CTL_FENCE     0x0112U
#define HT_OP_FS_CTL_MOUNT     0x0113U
#define HT_OP_NET_UDP_SEND     0x0300U
#define HT_ERR_OK              0U
#define HT_ERR_ARG             1U
#define HT_ERR_RIGHTS          3U
#define HT_ERR_STALE           5U
#define HT_ERR_STATE           7U
#define HT_ERR_PERM            9U
#define HT_ERR_SIZE            17U
#define HT_ERR_LIMIT           18U
#define HT_ERR_NOSYS           19U
#define HT_ERR_CORRUPT         21U
#define HT_ERR_DEV_FAULT       24U
#define HT_ERR_AOSK_STALE      31U

static uint64_t ht_pack_req(uint16_t op, uint16_t aux16, uint32_t arg30) {
  return (uint64_t)op | ((uint64_t)aux16 << 16) | ((uint64_t)(arg30 & 0x3fffffffU) << 32);
}

static uint32_t ht_rep_val24(uint64_t rep) {
  return (uint32_t)((rep >> 36) & 0xffffffU);
}

/* Privileged AArch64 D4a GICv3 sysreg leaves are host-stubbed; all 8 unpriv HW-HAL leaves and
 * all 64 Tier-2 Capstone/platform leaves are the real compiled Typed Alien-S objects. */
int64_t hal_a64_gic_cpu_init(void) { return 0LL; }
int64_t hal_a64_gic_send_sgi0(int64_t target_mask) { (void)target_mask; return 0LL; }
int64_t hal_a64_gic_ack(void) { return 1023LL; }
int64_t hal_a64_gic_eoi(int64_t intid) { (void)intid; return 0LL; }
int64_t hal_a64_gic_mpidr_aff(void) { return 0LL; }

void a64_enter_el0(uint64_t entry_va, uint64_t sp_el0) {
  (void)entry_va;
  (void)sp_el0;
}

static uint32_t g_host_psci_off_cnt = 0U;
static uint32_t g_host_wfe_halt_cnt = 0U;

void a64_idle_el1_trampoline(void) {}
void a64_el1_psci_system_off(void) { g_host_psci_off_cnt++; }
void a64_el1_wfe_halt(void) { g_host_wfe_halt_cnt++; }

static uint32_t g_assert_cnt = 0U;

#define TEST_ASSERT(cond, msg) do { \
  g_assert_cnt++; \
  if (!(cond)) { \
    fprintf(stderr, "FAIL [%s:%d]: %s\n", __FILE__, __LINE__, (msg)); \
    return 1; \
  } \
} while (0)

static uint8_t *g_rel_disk = NULL;
static size_t   g_rel_disk_sz = 0U;
static uint8_t  g_floor_disk[16 * 512];
static uint32_t g_floor_write_cnt = 0U;
static uint32_t g_floor_flush_cnt = 0U;
static uint32_t g_floor_write_before_flush = 0U;
static uint32_t g_rel_read_cnt = 0U;
static uint32_t g_floor_read_cnt = 0U;
static int      g_floor_inject_timeout = 0;
static int      g_floor_inject_flush_fail = 0;
static int      g_rel_inject_timeout = 0;
static int      g_swap_disks = 0;
static a64_host_hook_fn_t g_host_floor_flush_hook = NULL;

static uint32_t g_hook_target_slot = ST_ND;
static uint32_t g_hook_saw_advancing = 0U;
static uint32_t g_hook_cut1_rc = 0U;

static uint32_t g_blk_race_slot = ST_ND;
static uint64_t g_blk_race_va = 0ULL;
static uint64_t g_blk_race_pa = 0ULL;
static uint32_t g_blk_race_saw_inflight = 0U;

static void hook_blk_toctou_race(void) {
  if (g_blk_race_slot >= ST_ND) {
    return;
  }
  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_sched_lock);
  g_blk_race_saw_inflight = g_doms[g_blk_race_slot].move_inflight_cnt;
  /* Simulate concurrent SMP page-move stealing g_blk_race_va away mid-I/O and repopulating its PA. */
  (void)a64_mmu_tombstone_page(g_doms[g_blk_race_slot].l3_pt, g_blk_race_va, g_doms[g_blk_race_slot].asid);
  if (g_blk_race_pa != 0ULL) {
    memset((void *)(uintptr_t)A64_PA_TO_KVA(g_blk_race_pa), 0x77, A64_PG_SZ);
  }
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_frame_lock);
}

static void hook_cut1_during_advancing(void) {
  if (__atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST) == HEALTH_ADVANCING) {
    g_hook_saw_advancing = 1U;
  }
  a64_spin_lock(&g_sched_lock);
  if (g_hook_target_slot < ST_ND) {
    g_hook_cut1_rc = (uint32_t)cut1_end_locked(g_hook_target_slot, g_doms[g_hook_target_slot].dom_gen);
  }
  a64_spin_unlock(&g_sched_lock);
}

static void wr32(uint8_t *p, uint32_t off, uint32_t v) {
  p[off] = (uint8_t)(v & 0xffU);
  p[off + 1U] = (uint8_t)((v >> 8) & 0xffU);
  p[off + 2U] = (uint8_t)((v >> 16) & 0xffU);
  p[off + 3U] = (uint8_t)((v >> 24) & 0xffU);
}

static void wr64(uint8_t *p, uint32_t off, uint64_t v) {
  wr32(p, off, (uint32_t)(v & 0xffffffffULL));
  wr32(p, off + 4U, (uint32_t)(v >> 32));
}

static void make_floor_sector(uint8_t sec[512], uint64_t seq, uint64_t ver) {
  memset(sec, 0, 512U);
  sec[0] = 'A'; sec[1] = 'O'; sec[2] = 'S'; sec[3] = 'F';
  sec[4] = 'L'; sec[5] = 'R'; sec[6] = '1'; sec[7] = '\0';
  wr64(sec, 8U, seq);
  wr64(sec, 16U, ver);
  int64_t crc = cap_crc32c(sec, 24ULL, 24LL);
  wr32(sec, 24U, (uint32_t)crc);
}

static int mock_blk_xfer(uint32_t slot_idx, uint32_t op, uint64_t sector,
                         uint8_t *buf, uint32_t len) {
  uint32_t eff_slot = slot_idx;
  if (g_swap_disks) {
    if (slot_idx == A64_VSLOT_RELEASE) {
      eff_slot = A64_VSLOT_FLOOR;
    } else if (slot_idx == A64_VSLOT_FLOOR) {
      eff_slot = A64_VSLOT_RELEASE;
    }
  }
  if (eff_slot == A64_VSLOT_FLOOR) {
    if (g_floor_inject_timeout) {
      return -3;
    }
    if (op == 4U) { /* FLUSH */
      if (g_floor_inject_flush_fail != 0) {
        return g_floor_inject_flush_fail;
      }
      if (g_floor_write_cnt > g_floor_flush_cnt) {
        g_floor_write_before_flush++;
      }
      g_floor_flush_cnt++;
      if (g_host_floor_flush_hook != NULL) {
        g_host_floor_flush_hook();
      }
      return 0;
    }
    uint64_t off = sector * 512ULL;
    if (off + len > sizeof(g_floor_disk)) {
      return -1;
    }
    if (op == 0U) {
      memcpy(buf, g_floor_disk + off, len);
      g_floor_read_cnt++;
    } else if (op == 1U) {
      memcpy(g_floor_disk + off, buf, len);
      g_floor_write_cnt++;
    } else {
      return -1;
    }
    return 0;
  }
  if (eff_slot == A64_VSLOT_RELEASE) {
    if (g_rel_inject_timeout) {
      return -3;
    }
    if (op == 4U) {
      return 0;
    }
    uint64_t off = sector * 512ULL;
    if (g_rel_disk == NULL || off + len > g_rel_disk_sz) {
      return -1;
    }
    if (op == 0U) {
      memcpy(buf, g_rel_disk + off, len);
      g_rel_read_cnt++;
      return 0;
    }
    return -1;
  }
  return -1;
}

static uint32_t count_live_or_used_domains(void) {
  uint32_t n = 0U;
  for (uint32_t s = 0U; s < ST_ND; s++) {
    if (g_doms[s].used != 0U || g_doms[s].d_state != DS_FREE) {
      n++;
    }
  }
  return n;
}

static void setup_mock_virtio_topology(void) {
  static uint8_t mmio[3][A64_VIRTIO_STRIDE];
  memset(mmio, 0, sizeof(mmio));
  /* Slot 0: VirtIO-MMIO v2 Block (release disk, INTID 48) */
  wr32(mmio[0], 0x000U, 0x74726976U);
  wr32(mmio[0], 0x004U, 2U);
  wr32(mmio[0], 0x008U, 2U);
  /* Slot 1: VirtIO-MMIO v2 Net (INTID 49) */
  wr32(mmio[1], 0x000U, 0x74726976U);
  wr32(mmio[1], 0x004U, 2U);
  wr32(mmio[1], 0x008U, 1U);
  /* Slot 2: VirtIO-MMIO v2 Block (kernel-only floor disk, INTID 50) */
  wr32(mmio[2], 0x000U, 0x74726976U);
  wr32(mmio[2], 0x004U, 2U);
  wr32(mmio[2], 0x008U, 2U);
  a64_host_virtio_install_mock(mock_blk_xfer, (const uint8_t *)mmio, 3U);
}

static void setup_mock_virtio_shifted_topology(void) {
  static uint8_t mmio[4][A64_VIRTIO_STRIDE];
  memset(mmio, 0, sizeof(mmio));
  /* Slot 0 empty; Slot 1 Net (INTID 49); Slot 2 Floor (INTID 50); Slot 3 Release (INTID 51 != 48) */
  wr32(mmio[1], 0x000U, 0x74726976U);
  wr32(mmio[1], 0x004U, 2U);
  wr32(mmio[1], 0x008U, 1U);
  wr32(mmio[2], 0x000U, 0x74726976U);
  wr32(mmio[2], 0x004U, 2U);
  wr32(mmio[2], 0x008U, 2U);
  wr32(mmio[3], 0x000U, 0x74726976U);
  wr32(mmio[3], 0x004U, 2U);
  wr32(mmio[3], 0x008U, 2U);
  a64_host_virtio_install_mock(mock_blk_xfer, (const uint8_t *)mmio, 4U);
}

static uint8_t *read_whole_file(const char *path, size_t *out_sz) {
  FILE *f = fopen(path, "rb");
  if (f == NULL) {
    return NULL;
  }
  if (fseek(f, 0, SEEK_END) != 0) {
    fclose(f);
    return NULL;
  }
  long sz = ftell(f);
  if (sz <= 0 || fseek(f, 0, SEEK_SET) != 0) {
    fclose(f);
    return NULL;
  }
  uint8_t *buf = (uint8_t *)malloc((size_t)sz);
  if (buf == NULL) {
    fclose(f);
    return NULL;
  }
  if (fread(buf, 1U, (size_t)sz, f) != (size_t)sz) {
    free(buf);
    fclose(f);
    return NULL;
  }
  fclose(f);
  *out_sz = (size_t)sz;
  return buf;
}

static int64_t call_svc_with_gen_ex(uint32_t caller_slot, uint64_t loaded_gen, uint64_t nr,
                                    uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3,
                                    uint64_t *out_x1, uint64_t *out_x2) {
  g_percpu[0].loaded_slot = caller_slot;
  g_percpu[0].loaded_gen = loaded_gen;
  a64_trap_frame_t tf;
  memset(&tf, 0, sizeof(tf));
  tf.x[8] = nr;
  tf.x[0] = a0;
  tf.x[1] = a1;
  tf.x[2] = a2;
  tf.x[3] = a3;
  a64_handle_el0_sync(&tf, (0x15ULL << 26));
  if (out_x1 != NULL) {
    *out_x1 = tf.x[1];
  }
  if (out_x2 != NULL) {
    *out_x2 = tf.x[2];
  }
  return (int64_t)tf.x[0];
}

static int64_t call_svc_with_gen(uint32_t caller_slot, uint64_t loaded_gen, uint64_t nr,
                                 uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t *out_x1) {
  return call_svc_with_gen_ex(caller_slot, loaded_gen, nr, a0, a1, a2, a3, out_x1, NULL);
}

static int64_t call_svc_ex(uint32_t caller_slot, uint64_t nr, uint64_t a0, uint64_t a1,
                           uint64_t a2, uint64_t a3, uint64_t *out_x1, uint64_t *out_x2) {
  uint64_t lgen = (caller_slot < ST_ND) ? g_doms[caller_slot].dom_gen : 0ULL;
  if (caller_slot < ST_ND && g_doms[caller_slot].d_state == DS_RUNNABLE) {
    g_doms[caller_slot].d_state = DS_RUNNING;
    g_doms[caller_slot].loaded_cpu_mask |= 1ULL;
  }
  return call_svc_with_gen_ex(caller_slot, lgen, nr, a0, a1, a2, a3, out_x1, out_x2);
}

static int64_t call_svc(uint32_t caller_slot, uint64_t nr, uint64_t a0, uint64_t a1,
                        uint64_t a2, uint64_t a3, uint64_t *out_x1) {
  return call_svc_ex(caller_slot, nr, a0, a1, a2, a3, out_x1, NULL);
}

static uint16_t rd16(const uint8_t *p, size_t off) {
  return (uint16_t)((uint16_t)p[off] | ((uint16_t)p[off + 1U] << 8));
}

static uint32_t rd32(const uint8_t *p, size_t off) {
  return (uint32_t)p[off] | ((uint32_t)p[off + 1U] << 8) |
         ((uint32_t)p[off + 2U] << 16) | ((uint32_t)p[off + 3U] << 24);
}

static uint64_t rd64(const uint8_t *p, size_t off) {
  return (uint64_t)rd32(p, off) | ((uint64_t)rd32(p, off + 4U) << 32);
}

/* Locates the absolute byte offset and length of a named SysBundleRef's ELF inside Slot A. */
static int find_slot_a_bundle_elf(const uint8_t *disk, size_t disk_sz, const char *app_id,
                                  size_t *out_elf_off, size_t *out_elf_len) {
  const size_t slot_off = 8192U;
  if (disk_sz < slot_off + A64_SLOT_A_CAP) {
    return 0;
  }
  const uint8_t *slot = disk + slot_off;
  if (memcmp(slot, "AOSSLOT1", 8U) != 0) {
    return 0;
  }
  uint32_t n1 = rd32(slot, 8U);
  if (n1 < 389U || 12U + (size_t)n1 + 4U > A64_SLOT_A_CAP) {
    return 0;
  }
  const uint8_t *u1 = slot + 12U;
  uint32_t n2 = rd32(slot, 12U + (size_t)n1);
  uint32_t n3 = rd32(slot, 16U + (size_t)n1 + (size_t)n2);
  size_t payload_base = 20U + (size_t)n1 + (size_t)n2 + (size_t)n3;
  uint16_t app_cnt = rd16(u1, 387U);
  size_t ap = 389U;
  size_t want_len = strlen(app_id);
  for (uint16_t i = 0U; i < app_cnt; i++) {
    if (ap + 2U > (size_t)n1) {
      return 0;
    }
    uint16_t slen = rd16(u1, ap);
    ap += 2U;
    if (ap + (size_t)slen + 48U > (size_t)n1) {
      return 0;
    }
    const uint8_t *aid = u1 + ap;
    uint64_t boff = rd64(u1, ap + (size_t)slen + 32U);
    uint64_t blen = rd64(u1, ap + (size_t)slen + 40U);
    ap += (size_t)slen + 48U;
    if ((size_t)slen == want_len && memcmp(aid, app_id, want_len) == 0) {
      size_t abs_b = slot_off + payload_base + (size_t)boff;
      if (abs_b + 4U > disk_sz || abs_b + (size_t)blen > disk_sz) {
        return 0;
      }
      uint32_t aosa1_len = rd32(disk, abs_b);
      if (4U + (size_t)aosa1_len >= (size_t)blen) {
        return 0;
      }
      *out_elf_off = abs_b + 4U + (size_t)aosa1_len;
      *out_elf_len = (size_t)blen - 4U - (size_t)aosa1_len;
      return 1;
    }
  }
  return 0;
}

static void convert_aosc_to_slot_b(uint8_t aosc[128]) {
  /* Move Slot A metadata into Slot B, zero Slot A (EMPTY), set active_slot = 1, recompute CRC32C. */
  aosc[24] = 1U;
  aosc[27] = aosc[25]; /* state_b = state_a (GOOD=2) */
  aosc[28] = aosc[26]; /* tries_b = tries_a */
  aosc[25] = 0U;       /* state_a = EMPTY */
  aosc[26] = 0U;       /* tries_a = 0 */
  memcpy(aosc + 64U, aosc + 32U, 32U);
  memset(aosc + 32U, 0, 32U);
  memcpy(aosc + 100U, aosc + 96U, 4U);
  memset(aosc + 96U, 0, 4U);
  memcpy(aosc + 112U, aosc + 104U, 8U);
  memset(aosc + 104U, 0, 8U);
  int64_t crc = cap_crc32c(aosc, 124ULL, 124LL);
  wr32(aosc, 124U, (uint32_t)crc);
}

int main(int argc, char **argv) {
  const char *disk_path = NULL;
  const char *kelf_path = NULL;
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "--disk") == 0 && i + 1 < argc) {
      disk_path = argv[++i];
    } else if (strcmp(argv[i], "--kernel") == 0 && i + 1 < argc) {
      kelf_path = argv[++i];
    } else if (disk_path == NULL) {
      disk_path = argv[i];
    } else if (kelf_path == NULL) {
      kelf_path = argv[i];
    }
  }
  if (disk_path == NULL || kelf_path == NULL) {
    fprintf(stderr, "Usage: %s [--disk <packed_a64_disk.img> --kernel <kernel_a64.elf>]\n", argv[0]);
    return 2;
  }
  size_t disk_sz = 0U, kelf_sz = 0U;
  uint8_t *disk_slot_a = read_whole_file(disk_path, &disk_sz);
  uint8_t *kelf = read_whole_file(kelf_path, &kelf_sz);
  TEST_ASSERT(disk_slot_a != NULL && disk_sz >= 8192U + A64_SLOT_A_CAP + A64_SLOT_B_CAP,
              "failed to load packed AArch64 disk image");
  TEST_ASSERT(kelf != NULL && kelf_sz >= 64U, "failed to load kernel ELF");

  uint8_t ksha[32];
  uint8_t scratch[512];
  TEST_ASSERT(cap_sha256(kelf, (uint64_t)kelf_sz, ksha, 32ULL, scratch, sizeof(scratch)) == 0LL,
              "cap_sha256(kernel_elf) failed");

  a64_boot_info_t bi;
  memset(&bi, 0, sizeof(bi));
  memcpy(bi.magic, "AOSBI1\0\0", 8U);
  bi.version = 1U;
  bi.flags = G_A64_BOOT_INFO_FLAG_CAPSTONE;
  memcpy(bi.kernel_sha256, ksha, 32U);

  /* ---- Test 1: AOSFLR1 dual-mirror read, CRC32C, NEG-3b full-512B mismatch ---- */
  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  make_floor_sector(g_floor_disk + 8U * 512U, 2ULL, 2ULL);

  setup_mock_virtio_topology();
  TEST_ASSERT(a64_gicv3_init() == 0, "a64_gicv3_init failed");
  TEST_ASSERT(a64_virtio_probe_all() == 0, "a64_virtio_probe_all failed");
  TEST_ASSERT(a64_virtio_bind_all_roles() == 0, "a64_virtio_bind_all_roles failed");

  a64_floor_state_t flr;
  memset(&flr, 0, sizeof(flr));
  TEST_ASSERT(a64_floor_read_dual(&flr) == 0, "dual-mirror valid read failed");
  TEST_ASSERT(flr.valid == 1U && flr.active_mirror == 1U && flr.seq == 2ULL && flr.floor_ver == 2ULL,
              "dual-mirror did not select highest valid seq mirror 1");

  /* Corrupt mirror 1 CRC -> fallback to mirror 0 */
  g_floor_disk[8U * 512U + 24U] ^= 0xffU;
  TEST_ASSERT(a64_floor_read_dual(&flr) == 0, "mirror 0 fallback failed");
  TEST_ASSERT(flr.active_mirror == 0U && flr.seq == 1ULL && flr.floor_ver == 1ULL,
              "mirror 0 fallback returned wrong seq/ver");

  /* Corrupt both mirrors -> fail closed (-2) */
  g_floor_disk[24U] ^= 0xffU;
  TEST_ASSERT(a64_floor_read_dual(&flr) == -2, "both-corrupt mirrors must return -2");

  /* NEG-3b (L8): equal seq, identical 32 B header, 1-bit flip in trailing byte 400 -> -3 */
  make_floor_sector(g_floor_disk + 0U, 5ULL, 2ULL);
  make_floor_sector(g_floor_disk + 8U * 512U, 5ULL, 2ULL);
  g_floor_disk[8U * 512U + 400U] ^= 0x01U;
  TEST_ASSERT(a64_floor_read_dual(&flr) == -3,
              "NEG-3b full-512B equal-seq trailing mismatch must return -3");

  /* ---- Test 2: Stage-1 verify on Slot A (active_slot = 0) + pre-handoff blk reset ---- */
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  TEST_ASSERT(a64_capstone_stage1_verify() == 0, "Stage-1 verify (Slot A) failed");
  TEST_ASSERT(g_kernel_snapshot_valid == 1U, "g_kernel_snapshot_valid not set");
  TEST_ASSERT(a64_host_virtio_release_reset_count() == 1U,
              "release VirtIO-Blk was not reset before handoff to blk_drv");
  TEST_ASSERT(g_doms[0].used == 1U && g_doms[0].dom_id == A64_DOM_INIT,
              "init(2) not spawned in slot 0");
  TEST_ASSERT(g_doms[0].entry_va >= A64_USER_VA_LO && g_doms[0].entry_va < A64_U_ELF_HI,
              "init(2) entry_va outside low user window [0x00400000, 0x00500000)");
  TEST_ASSERT(g_doms[0].stack_va == A64_U_HI - 16ULL, "init(2) stack_va wrong");
  TEST_ASSERT(a64_cap_permit(&g_doms[0], A64_CAP_FLOOR_SLOT, A64_OBJ_FLOOR, A64_PERM_ADVANCE) == 1,
              "init(2) missing seeded Floor capability");
  TEST_ASSERT(a64_cap_permit(&g_doms[0], A64_CAP_SPAWN_SLOT, A64_OBJ_SPAWN, A64_PERM_SPAWN) == 1,
              "init(2) missing seeded Spawn capability");

  /* ---- Test 3: H1 capability & caller auth + monotonic floor advance & flush-before-commit ---- */
  uint64_t x1 = 0ULL;
  int64_t h_blk = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_BLK, 0ULL, 0ULL, &x1);
  int64_t h_files = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, &x1);
  int64_t h_nic = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, &x1);
  TEST_ASSERT(h_blk >= 0LL && h_files >= 0LL && h_nic >= 0LL, "init spawn of blk/files/nic failed");

  uint32_t s_blk = (uint32_t)((uint64_t)h_blk >> 52);
  uint32_t s_files = (uint32_t)((uint64_t)h_files >> 52);
  uint32_t s_nic = (uint32_t)((uint64_t)h_nic >> 52);
  uint64_t old_nic_gen = g_doms[s_nic].dom_gen;
  uint32_t nic_snap_idx = g_doms[s_nic].snap_idx;

  /* Verify real EL0 snapshots, SYS_DOM_IDENT, SYS_BLK_IO, SYS_CAP32_OP, and disabled syscalls */
  TEST_ASSERT(call_svc(0U, SYS_DOM_IDENT, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == (int64_t)A64_DOM_INIT,
              "SYS_DOM_IDENT for init(2) wrong");
  TEST_ASSERT(call_svc(s_blk, SYS_DOM_IDENT, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == (int64_t)A64_DOM_BLK,
              "SYS_DOM_IDENT for blk_drv(40) wrong");
  TEST_ASSERT(call_svc(s_files, SYS_DOM_IDENT, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == (int64_t)A64_DOM_FILES,
              "SYS_DOM_IDENT for files(3) wrong");
  TEST_ASSERT(call_svc(s_nic, SYS_DOM_IDENT, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == (int64_t)A64_DOM_NIC,
              "SYS_DOM_IDENT for nic_drv(46) wrong");

  /* SYS_BLK_IO admission: blk_drv owns BLK ops (1..5), nic_drv owns NET ops (7..8), others denied */
  TEST_ASSERT(call_svc(s_blk, SYS_BLK_IO, 0ULL, 1ULL, 0ULL, 0ULL, NULL) == AOS_OK,
              "blk_drv SYS_BLK_IO(BLK_OP_INIT) must succeed");
  TEST_ASSERT(call_svc(s_blk, SYS_BLK_IO, 0ULL, 7ULL, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "blk_drv SYS_BLK_IO(NET_OP_TX_IDX) must fail with -EPERM");
  TEST_ASSERT(call_svc(s_nic, SYS_BLK_IO, 0ULL, 7ULL, 0ULL, 0ULL, NULL) == AOS_OK,
              "nic_drv SYS_BLK_IO(NET_OP_TX_IDX) must succeed");
  TEST_ASSERT(call_svc(s_nic, SYS_BLK_IO, 0ULL, 2ULL, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "nic_drv SYS_BLK_IO(BLK_OP_READ) must fail with -EPERM");
  TEST_ASSERT(call_svc(s_files, SYS_BLK_IO, 0ULL, 2ULL, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "files SYS_BLK_IO(BLK_OP_READ) must fail with -EPERM");
  TEST_ASSERT(call_svc(0U, SYS_BLK_IO, 0ULL, 2ULL, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "init SYS_BLK_IO(BLK_OP_READ) must fail with -EPERM");

  /* SYS_CAP32_OP SpaceEpoch subops (0..2) allowed for files(3) only; disabled syscalls -> AOS_ENOSYS */
  TEST_ASSERT(call_svc(s_files, SYS_CAP32_OP, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == AOS_OK,
              "files SYS_CAP32_OP(0) must succeed");
  TEST_ASSERT(call_svc(s_files, SYS_CAP32_OP, 0ULL, 2ULL, 0ULL, 0ULL, NULL) == AOS_OK,
              "files SYS_CAP32_OP(2) must succeed");
  TEST_ASSERT(call_svc(s_nic, SYS_CAP32_OP, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == AOS_ENOSYS,
              "nic_drv SYS_CAP32_OP must return AOS_ENOSYS");
  TEST_ASSERT(call_svc(0U, SYS_DOMAIN_SPAWN, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == AOS_ENOSYS,
              "SYS_DOMAIN_SPAWN must return AOS_ENOSYS");
  TEST_ASSERT(call_svc(0U, SYS_DOMAIN_SPAWN_ELF, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == AOS_ENOSYS,
              "SYS_DOMAIN_SPAWN_ELF must return AOS_ENOSYS");
  TEST_ASSERT(call_svc(0U, SYS_GPU_COMMIT, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == AOS_ENOSYS,
              "SYS_GPU_COMMIT must return AOS_ENOSYS");
  TEST_ASSERT(call_svc(0U, SYS_INP_RECV, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == AOS_ENOSYS,
              "SYS_INP_RECV must return AOS_ENOSYS");

  /* Verify all 4 verified EL0 snapshots pass elf_hdr_check_a64 and reject e_machine/W+X tampering */
  const uint32_t expected_doms[4] = { A64_DOM_INIT, A64_DOM_BLK, A64_DOM_FILES, A64_DOM_NIC };
  for (uint32_t di = 0U; di < 4U; di++) {
    const uint8_t *sn_elf = NULL;
    uint64_t sn_len = 0ULL;
    TEST_ASSERT(a64_host_get_snapshot(expected_doms[di], &sn_elf, &sn_len) == 1,
                "missing Stage-1 EL0 snapshot");
    TEST_ASSERT(sn_len >= 4096ULL && rd16(sn_elf, 18U) == 183U && rd64(sn_elf, 24U) == A64_USER_VA_LO,
                "Stage-1 EL0 snapshot is not a real compiled EM_AARCH64 ELF at 0x00400000");
    TEST_ASSERT(elf_hdr_check_a64(sn_elf, sn_len) >= 2LL,
                "real EL0 ELF snapshot did not pass elf_hdr_check_a64 (>= 2 PT_LOADs)");
    if (expected_doms[di] == A64_DOM_FILES) {
      uint8_t *tamper_elf = (uint8_t *)malloc((size_t)sn_len);
      TEST_ASSERT(tamper_elf != NULL, "malloc tamper_elf failed");
      memcpy(tamper_elf, sn_elf, (size_t)sn_len);
      /* Corrupt e_machine (183 -> 62 EM_X86_64) -> elf_hdr_check_a64 must reject with -1 */
      tamper_elf[18] = 62U;
      tamper_elf[19] = 0U;
      TEST_ASSERT(elf_hdr_check_a64(tamper_elf, sn_len) == -1LL,
                  "corrupted e_machine on real cap_files_a64.elf must return -1");
      /* Restore e_machine and corrupt first PT_LOAD p_flags to W+X (7) -> must reject with -2 */
      tamper_elf[18] = 183U;
      uint64_t phoff = rd64(tamper_elf, 32U);
      wr32(tamper_elf, (uint32_t)(phoff + 4ULL), 7U);
      TEST_ASSERT(elf_hdr_check_a64(tamper_elf, sn_len) == -2LL,
                  "W+X PT_LOAD on real cap_files_a64.elf must return -2");
      free(tamper_elf);
    }
  }

  /* Mark critical services ready */
  TEST_ASSERT(call_svc(s_blk, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL, "blk SYS_SVC_READY failed");
  TEST_ASSERT(call_svc(s_files, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL, "files SYS_SVC_READY failed");

  /* H1 negative: nic_drv (46) rejected with -EPERM on SYS_FLOOR_OP and SYS_DOMAIN_SPAWN_CERT */
  TEST_ASSERT(call_svc(s_nic, SYS_FLOOR_OP, A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_ADVANCE, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "H1: nic_drv SYS_FLOOR_OP(ADVANCE) must return -EPERM");
  TEST_ASSERT(call_svc(s_nic, SYS_FLOOR_OP, A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_READ, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "H1: nic_drv SYS_FLOOR_OP(READ) must return -EPERM");
  TEST_ASSERT(call_svc(s_nic, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "H1: nic_drv SYS_DOMAIN_SPAWN_CERT must return -EPERM");

  /* H1 negative: init (2) with forged or wrong-object cap handles rejected with -EPERM */
  TEST_ASSERT(call_svc(0U, SYS_FLOOR_OP, 99ULL, A64_FLOOR_OP_ADVANCE, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "H1: forged cap handle on SYS_FLOOR_OP(ADVANCE) must return -EPERM");
  TEST_ASSERT(call_svc(0U, SYS_FLOOR_OP, A64_CAP_SPAWN_SLOT, A64_FLOOR_OP_ADVANCE, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "H1: wrong-object cap handle on SYS_FLOOR_OP(ADVANCE) must return -EPERM");
  TEST_ASSERT(call_svc(0U, SYS_DOMAIN_SPAWN_CERT, 99ULL, A64_DOM_NIC, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "H1: forged cap handle on SYS_DOMAIN_SPAWN_CERT must return -EPERM");
  TEST_ASSERT(call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_FLOOR_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "H1: wrong-object cap handle on SYS_DOMAIN_SPAWN_CERT must return -EPERM");

  /* Legitimate floor advance from init(2) with CAP_FLOOR -> writes mirror 1 + FLUSH before commit */
  g_floor_write_cnt = 0U;
  g_floor_flush_cnt = 0U;
  g_floor_write_before_flush = 0U;
  int64_t adv_ver = call_svc(0U, SYS_FLOOR_OP, A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_ADVANCE, 0ULL, 0ULL, &x1);
  TEST_ASSERT(adv_ver == 2LL && x1 == A64_OUTCOME_COMMITTED,
              "init SYS_FLOOR_OP(ADVANCE) did not commit floor_ver=2");
  TEST_ASSERT(g_floor_write_cnt == 1U && g_floor_flush_cnt == 1U && g_floor_write_before_flush == 1U,
              "floor advance did not write-then-flush before commit");
  TEST_ASSERT(a64_floor_read_dual(&flr) == 0 && flr.active_mirror == 1U && flr.seq == 2ULL && flr.floor_ver == 2ULL,
              "persisted floor mirror 1 did not verify after advance");
  /* Repeat advance must return CLEAN_NONE (NEG-3d, zero overshoot) */
  adv_ver = call_svc(0U, SYS_FLOOR_OP, A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_ADVANCE, 0ULL, 0ULL, &x1);
  TEST_ASSERT(adv_ver == 2LL && x1 == A64_OUTCOME_CLEAN_NONE,
              "repeat floor advance must return CLEAN_NONE without overshoot");
  TEST_ASSERT(call_svc(0U, SYS_FLOOR_OP, A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_READ, 0ULL, 0ULL, &x1) == 2LL,
              "init SYS_FLOOR_OP(READ) must return 2");

  /* ---- Test 4: H2 duplicate live dom_id rejection (-EEXIST) & real Cut-2 reclamation ---- */
  TEST_ASSERT(call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL) == AOS_EEXIST,
              "H2: duplicate live dom_id spawn must return -EEXIST");
  a64_spin_lock(&g_sched_lock);
  TEST_ASSERT(cut1_end_locked(s_nic, old_nic_gen) == 1, "cut1_end_locked on nic_drv failed");
  a64_spin_unlock(&g_sched_lock);
  TEST_ASSERT(call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL) == AOS_EEXIST,
              "H2: duplicate non-reaped DS_DYING dom_id spawn must still return -EEXIST");

  g_doms[s_nic].loaded_cpu_mask = 0ULL;
  uint64_t gen_before = g_next_dom_gen;
  uint32_t tlbi_before = g_host_tlbi_asid_cnt[s_nic];
  TEST_ASSERT(a64_domain_reap_cut2(s_nic) == 0, "H2: a64_domain_reap_cut2 failed");
  TEST_ASSERT(g_host_tlbi_asid_cnt[s_nic] == tlbi_before + 1U, "H2: a64_tlbi_asid not invoked on Cut-2 reap");
  TEST_ASSERT(g_doms[s_nic].used == 0U && g_doms[s_nic].d_state == DS_FREE, "H2: Cut-2 did not free slot");
  TEST_ASSERT(call_svc(s_nic, SYS_BLK_IO, 0ULL, 7ULL, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "Cut-2 reap must unbind nic_drv VirtIO-Net ownership");
  TEST_ASSERT(a64_host_dom_ram_is_zero(nic_snap_idx) == 1, "H2: Cut-2 did not scrub backing pages");
  TEST_ASSERT(g_next_dom_gen > gen_before, "H2: Cut-2 did not advance monotonic g_next_dom_gen");

  int64_t h_nic2 = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h_nic2 >= 0LL, "H2: respawn after Cut-2 reclamation failed");
  uint32_t s_nic2 = (uint32_t)((uint64_t)h_nic2 >> 52);
  uint64_t new_nic_gen = g_doms[s_nic2].dom_gen;
  TEST_ASSERT(s_nic2 == s_nic && new_nic_gen > old_nic_gen,
              "H2: respawn did not reuse reclaimed slot with strictly greater dom_gen");

  /* Verify EL0 sync fault sets EL1h+PAN SPSR and idle trampoline ELR and reaps faulted slot */
  g_percpu[0].loaded_slot = s_nic2;
  g_percpu[0].loaded_gen = new_nic_gen;
  g_doms[s_nic2].d_state = DS_RUNNING;
  g_doms[s_nic2].loaded_cpu_mask = 1ULL;
  a64_trap_frame_t ftf;
  memset(&ftf, 0, sizeof(ftf));
  a64_handle_el0_sync(&ftf, (0x24ULL << 26)); /* Data Abort from lower EL */
  TEST_ASSERT(ftf.elr_el1 == (uint64_t)(uintptr_t)a64_idle_el1_trampoline,
              "L2: EL0 fault redirect must target a64_idle_el1_trampoline");
  TEST_ASSERT(ftf.spsr_el1 == A64_SPSR_EL1H_PAN,
              "L1: EL0 fault redirect must set SPSR_EL1.PAN (EL1h | PAN)");
  TEST_ASSERT(g_doms[s_nic2].used == 0U && g_doms[s_nic2].d_state == DS_FREE,
              "H2: EL0 fault path did not reap quiescent dying slot");

  /* ---- Test 5: M1 Stage-1 verify on Slot B (active_slot = 1, Slot A zeroed!) ---- */
  uint8_t *disk_slot_b = (uint8_t *)malloc(disk_sz);
  TEST_ASSERT(disk_slot_b != NULL, "malloc disk_slot_b failed");
  memcpy(disk_slot_b, disk_slot_a, disk_sz);
  memcpy(disk_slot_b + 8192U + A64_SLOT_A_CAP, disk_slot_a + 8192U, A64_SLOT_A_CAP);
  memset(disk_slot_b + 8192U, 0, A64_SLOT_A_CAP);
  convert_aosc_to_slot_b(disk_slot_b);
  convert_aosc_to_slot_b(disk_slot_b + 4096U);
  TEST_ASSERT(cap_aosc_check(disk_slot_b, 128ULL) == 1LL, "Slot B AOSC must check as active_slot=1");

  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_b;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_gicv3_init() == 0, "Slot B: a64_gicv3_init failed");
  TEST_ASSERT(a64_virtio_probe_all() == 0, "Slot B: a64_virtio_probe_all failed");
  TEST_ASSERT(a64_virtio_bind_all_roles() == 0, "Slot B: a64_virtio_bind_all_roles failed");
  a64_host_set_boot_info(&bi);
  TEST_ASSERT(a64_capstone_stage1_verify() == 0, "M1: Stage-1 verify on Slot B (active_slot=1) failed");
  TEST_ASSERT(g_doms[0].used == 1U && g_doms[0].dom_id == A64_DOM_INIT,
              "M1: Slot B boot did not spawn init(2)");

  /* ---- Test 6: H3 timeout -> permanent VIRTIO_QUARANTINED blocks subsequent FLUSH ---- */
  uint8_t sec_tmp[512];
  make_floor_sector(sec_tmp, 9ULL, 3ULL);
  g_floor_inject_timeout = 1;
  TEST_ASSERT(a64_virtio_blk_write(A64_VSLOT_FLOOR, A64_FLOOR_MIRROR1_SEC, sec_tmp, 512U) == -3,
              "H3: injected timeout must return -3");
  TEST_ASSERT(a64_virtio_slot_quarantined(A64_VSLOT_FLOOR) == 1,
              "H3: timeout must trigger permanent VIRTIO_QUARANTINED");
  g_floor_inject_timeout = 0;
  uint32_t flushes_before = g_floor_flush_cnt;
  TEST_ASSERT(a64_virtio_blk_flush(A64_VSLOT_FLOOR) == (int)AOS_ESTALE,
              "H3: quarantined slot must fail closed on subsequent FLUSH");
  TEST_ASSERT(g_floor_flush_cnt == flushes_before,
              "H3: quarantined slot must never dispatch FLUSH to device");

  /* ---- Test 7 (M-R2-1a): AOSH1 topology / INTID mismatch fails closed with 0 domains ---- */
  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  g_swap_disks = 0;
  g_rel_inject_timeout = 0;
  g_floor_inject_timeout = 0;
  g_rel_read_cnt = 0U;
  g_floor_read_cnt = 0U;
  setup_mock_virtio_shifted_topology();
  TEST_ASSERT(a64_boot_or_halt() == -2,
              "M-R2-1a: shifted INTID (51 != 48) topology mismatch must fail closed with -2");
  TEST_ASSERT(g_health_state == HEALTH_DEGRADED,
              "M-R2-1a: topology mismatch must mark HEALTH_DEGRADED");
  TEST_ASSERT(g_kernel_snapshot_valid == 0U && count_live_or_used_domains() == 0U,
              "M-R2-1a: topology mismatch must refuse Stage-1 and spawn 0 domains");
  TEST_ASSERT(a64_virtio_topology_valid() == 0,
              "M-R2-1a: topology valid latch must remain 0 on INTID mismatch");
  TEST_ASSERT(g_rel_read_cnt == 1U && g_floor_read_cnt == 1U,
              "M-R2-1a: must perform only sector-0 probes and zero Stage-1 disk reads");
  TEST_ASSERT(a64_capstone_stage1_verify() < 0,
              "M-R2-1a: direct Stage-1 call must fail closed when topology is invalid");

  /* Also exercise a64_kernel_main() end-to-end with swapped release/floor roles */
  a64_host_reset_kernel_state();
  a64_host_set_boot_info(&bi);
  g_swap_disks = 1;
  g_rel_read_cnt = 0U;
  g_floor_read_cnt = 0U;
  setup_mock_virtio_topology();
  a64_kernel_main(0ULL);
  g_swap_disks = 0;
  TEST_ASSERT(g_health_state == HEALTH_DEGRADED,
              "M-R2-1a: swapped roles via a64_kernel_main must mark HEALTH_DEGRADED");
  TEST_ASSERT(g_kernel_snapshot_valid == 0U && count_live_or_used_domains() == 0U,
              "M-R2-1a: swapped roles via a64_kernel_main must enter EL1 idle with 0 domains");
  TEST_ASSERT(g_rel_read_cnt == 1U && g_floor_read_cnt == 1U,
              "M-R2-1a: swapped roles must never read Stage-1 release/floor disks beyond probe");

  /* ---- Test 8 (M-R2-1b): Probe timeout & reset failure permanently quarantine A64_DMA_STAGE1_PA ---- */
  /* 8a: Probe-path timeout (-3) latches g_stage1_dma_quarantined = 1 permanently */
  a64_host_reset_kernel_state();
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  g_rel_inject_timeout = 1;
  g_rel_read_cnt = 0U;
  TEST_ASSERT(a64_boot_or_halt() == -2,
              "M-R2-1b: probe-path timeout must fail closed in a64_boot_or_halt");
  TEST_ASSERT(g_stage1_dma_quarantined == 1U && a64_virtio_stage1_dma_quarantined() == 1,
              "M-R2-1b: probe-path timeout must permanently latch g_stage1_dma_quarantined");
  TEST_ASSERT(count_live_or_used_domains() == 0U,
              "M-R2-1b: probe-path timeout must spawn 0 domains");
  /* Even after device recovers, A64_DMA_STAGE1_PA stays permanently quarantined */
  g_rel_inject_timeout = 0;
  g_rel_read_cnt = 0U;
  TEST_ASSERT(a64_virtio_probe_all() == 0, "M-R2-1b: re-probe slots succeeded");
  TEST_ASSERT(a64_virtio_bind_all_roles() == -5,
              "M-R2-1b: bind_all_roles must refuse quarantined A64_DMA_STAGE1_PA");
  TEST_ASSERT(a64_virtio_blk_read(A64_VSLOT_RELEASE, 0ULL, sec_tmp, 512U) == (int)AOS_ESTALE,
              "M-R2-1b: Stage-1 blk read must fail closed with AOS_ESTALE when quarantined");
  TEST_ASSERT(a64_capstone_stage1_verify() < 0,
              "M-R2-1b: Stage-1 verify must fail closed when A64_DMA_STAGE1_PA is quarantined");
  TEST_ASSERT(a64_boot_or_halt() == -2 && count_live_or_used_domains() == 0U,
              "M-R2-1b: subsequent boot attempt must fail closed with 0 domains");
  TEST_ASSERT(g_rel_read_cnt == 0U,
              "M-R2-1b: zero Stage-1 reads may execute after A64_DMA_STAGE1_PA quarantine");

  /* 8b: Probe-path reset failure (hal_a64_virtio_reset_slot != 0) latches g_stage1_dma_quarantined = 1 */
  a64_host_reset_kernel_state();
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  a64_host_virtio_inject_reset_fail(1);
  g_rel_read_cnt = 0U;
  TEST_ASSERT(a64_boot_or_halt() == -2,
              "M-R2-1b: probe-path reset failure must fail closed in a64_boot_or_halt");
  TEST_ASSERT(g_stage1_dma_quarantined == 1U && a64_virtio_stage1_dma_quarantined() == 1,
              "M-R2-1b: probe-path reset failure must permanently latch g_stage1_dma_quarantined");
  TEST_ASSERT(count_live_or_used_domains() == 0U,
              "M-R2-1b: probe-path reset failure must spawn 0 domains");
  a64_host_virtio_inject_reset_fail(0);
  g_rel_read_cnt = 0U;
  TEST_ASSERT(a64_virtio_stage1_dma_quarantined() == 1,
              "M-R2-1b: Stage-1 DMA quarantine must remain latched after reset failure clears");
  TEST_ASSERT(a64_virtio_bind_all_roles() == -5,
              "M-R2-1b: subsequent bind_all_roles must fail closed after reset failure");
  TEST_ASSERT(a64_virtio_blk_read(A64_VSLOT_RELEASE, 0ULL, sec_tmp, 512U) == (int)AOS_ESTALE,
              "M-R2-1b: subsequent Stage-1 read must fail closed after reset failure");
  TEST_ASSERT(a64_capstone_stage1_verify() < 0 && g_rel_read_cnt == 0U,
              "M-R2-1b: subsequent Stage-1 verify must fail closed with 0 reads after reset failure");

  /* ---- Test 9: Negative tamper on real cap_files_a64.elf payload -> AOSB1 Merkle rejection ---- */
  size_t files_elf_off = 0U, files_elf_len = 0U;
  TEST_ASSERT(find_slot_a_bundle_elf(disk_slot_a, disk_sz, "org.alienos.files",
                                     &files_elf_off, &files_elf_len) == 1,
              "failed to locate org.alienos.files ELF inside real packed disk Slot A");
  TEST_ASSERT(files_elf_len >= 4096U && rd16(disk_slot_a, files_elf_off + 18U) == 183U,
              "located org.alienos.files payload is not a real EM_AARCH64 ELF");

  uint8_t *disk_tamper_merkle = (uint8_t *)malloc(disk_sz);
  TEST_ASSERT(disk_tamper_merkle != NULL, "malloc disk_tamper_merkle failed");
  memcpy(disk_tamper_merkle, disk_slot_a, disk_sz);
  /* Flip 1 bit in the last byte of cap_files_a64.elf payload -> AOSB1 Merkle mismatch (-37) */
  disk_tamper_merkle[files_elf_off + files_elf_len - 1U] ^= 0x01U;

  a64_host_reset_kernel_state();
  g_rel_disk = disk_tamper_merkle;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == -3,
              "tampered cap_files_a64.elf payload must fail closed in a64_boot_or_halt (-3)");
  TEST_ASSERT(a64_capstone_stage1_verify() == -37,
              "tampered cap_files_a64.elf payload must fail AOSB1 Merkle check (-37)");
  TEST_ASSERT(g_kernel_snapshot_valid == 0U && count_live_or_used_domains() == 0U,
              "tampered cap_files_a64.elf payload must spawn 0 domains");

  /* Also tamper e_machine on disk at offset +18 (183 -> 62) -> fail closed with 0 domains */
  memcpy(disk_tamper_merkle, disk_slot_a, disk_sz);
  disk_tamper_merkle[files_elf_off + 18U] = 62U;
  a64_host_reset_kernel_state();
  g_rel_disk = disk_tamper_merkle;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == -3 && count_live_or_used_domains() == 0U,
              "tampered e_machine on disk must fail closed with 0 domains");

  /* ---- Test 10: Corrupted Slot A + corrupted AOSC mirror 0 -> clean failover to Slot B ---- */
  uint8_t *disk_failover = (uint8_t *)malloc(disk_sz);
  TEST_ASSERT(disk_failover != NULL, "malloc disk_failover failed");
  memcpy(disk_failover, disk_slot_b, disk_sz);
  /* Actively corrupt Slot A (poison AOSSLOT1 magic + files payload region) and corrupt AOSC mirror 0 CRC */
  memcpy(disk_failover + 8192U, "CORRUPT!", 8U);
  disk_failover[files_elf_off] ^= 0xffU;
  disk_failover[124U] ^= 0xffU; /* corrupt AOSC mirror 0 CRC -> must fall back to valid AOSC mirror 1 */

  a64_host_reset_kernel_state();
  g_rel_disk = disk_failover;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == 0,
              "Slot A corrupted + AOSC mirror 0 corrupted must cleanly fail over to Slot B via mirror 1");
  TEST_ASSERT(g_doms[0].used == 1U && g_doms[0].dom_id == A64_DOM_INIT,
              "Slot B failover did not spawn init(2)");
  TEST_ASSERT(call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_BLK, 0ULL, 0ULL, NULL) >= 0LL &&
              call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, NULL) >= 0LL &&
              call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL) >= 0LL,
              "Slot B failover failed to spawn blk/files/nic from verified Slot B real EL0 snapshots");

  /* ---- Test 11 (H2 + L-8b): Concurrent Cut-1 during HEALTH_ADVANCING & flush failure -> INDETERMINATE ---- */
  /* 11a: Cut-1 critical degradation during HEALTH_ADVANCING sets g_health_dirty and aborts pre-write */
  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  g_floor_inject_timeout = 0;
  g_floor_inject_flush_fail = 0;
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == 0, "Test 11a: clean boot failed");
  int64_t h11_blk = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_BLK, 0ULL, 0ULL, NULL);
  int64_t h11_files = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h11_blk >= 0LL && h11_files >= 0LL, "Test 11a: spawn blk/files failed");
  uint32_t s11_blk = (uint32_t)((uint64_t)h11_blk >> 52);
  uint32_t s11_files = (uint32_t)((uint64_t)h11_files >> 52);
  TEST_ASSERT(call_svc(s11_blk, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL &&
              call_svc(s11_files, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL,
              "Test 11a: critical services ready failed");
  g_hook_target_slot = s11_blk;
  g_hook_saw_advancing = 0U;
  g_hook_cut1_rc = 0U;
  g_floor_write_cnt = 0U;
  g_floor_flush_cnt = 0U;
  a64_host_set_floor_pre_write_hook(hook_cut1_during_advancing);
  x1 = 99ULL;
  int64_t rc11a = call_svc(0U, SYS_FLOOR_OP, A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_ADVANCE, 0ULL, 0ULL, &x1);
  a64_host_set_floor_pre_write_hook(NULL);
  TEST_ASSERT(g_hook_saw_advancing == 1U && g_hook_cut1_rc == 1U,
              "H2: concurrent Cut-1 hook did not observe HEALTH_ADVANCING");
  TEST_ASSERT(g_health_dirty == 1U && g_health_state == HEALTH_DEGRADED,
              "H2: concurrent Cut-1 must latch g_health_dirty=1 and degrade health");
  TEST_ASSERT(rc11a == AOS_EPERM && x1 == A64_OUTCOME_CLEAN_NONE,
              "H2: floor advance aborted pre-write must return AOS_EPERM + CLEAN_NONE");
  TEST_ASSERT(g_floor_write_cnt == 0U && g_floor_flush_cnt == 0U,
              "H2: floor advance must issue ZERO disk writes after concurrent Cut-1 degradation");
  TEST_ASSERT(a64_floor_read_dual(&flr) == 0 && flr.seq == 1ULL && flr.floor_ver == 1ULL,
              "H2: persisted floor must remain at ver=1 after concurrent Cut-1 abort");

  /* 11b: Flush failure (-4) and flush timeout (-3) after write MUST return A64_OUTCOME_ISSUED_INDETERMINATE */
  const int flush_errs[2] = { -4, -3 };
  for (int fi = 0; fi < 2; fi++) {
    a64_host_reset_kernel_state();
    g_rel_disk = disk_slot_a;
    g_rel_disk_sz = disk_sz;
    memset(g_floor_disk, 0, sizeof(g_floor_disk));
    make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
    a64_host_set_boot_info(&bi);
    g_floor_inject_timeout = 0;
    g_floor_inject_flush_fail = 0;
    setup_mock_virtio_topology();
    TEST_ASSERT(a64_boot_or_halt() == 0, "Test 11b: clean boot failed");
    int64_t hb = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_BLK, 0ULL, 0ULL, NULL);
    int64_t hf = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, NULL);
    uint32_t sb = (uint32_t)((uint64_t)hb >> 52);
    uint32_t sf = (uint32_t)((uint64_t)hf >> 52);
    TEST_ASSERT(call_svc(sb, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL &&
                call_svc(sf, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL,
                "Test 11b: critical ready failed");
    g_floor_write_cnt = 0U;
    g_floor_flush_cnt = 0U;
    g_floor_inject_flush_fail = flush_errs[fi];
    x1 = A64_OUTCOME_CLEAN_NONE;
    int64_t rc11b = call_svc(0U, SYS_FLOOR_OP, A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_ADVANCE, 0ULL, 0ULL, &x1);
    g_floor_inject_flush_fail = 0;
    TEST_ASSERT(g_floor_write_cnt == 1U, "L-8b: write must have been issued before flush failure");
    TEST_ASSERT(rc11b == AOS_EIO && x1 == A64_OUTCOME_ISSUED_INDETERMINATE,
                "L-8b: flush failure/timeout after write must return AOS_EIO + A64_OUTCOME_ISSUED_INDETERMINATE");
    TEST_ASSERT(g_health_state == HEALTH_DEGRADED,
                "L-8b: flush failure after write must degrade health");
    if (flush_errs[fi] == -3) {
      TEST_ASSERT(a64_virtio_slot_quarantined(A64_VSLOT_FLOOR) == 1,
                  "L-8b: flush timeout (-3) must permanently quarantine floor VirtIO slot");
    }
  }

  /* ---- Test 12 (M2 + L-8c): SYS_IPC_SEND_MOVE rejects .text/stack/misaligned/closed, moves heap PA ---- */
  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == 0, "Test 12: clean boot failed");
  int64_t h12_blk = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_BLK, 0ULL, 0ULL, NULL);
  int64_t h12_files = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h12_blk >= 0LL && h12_files >= 0LL, "Test 12: spawn blk/files failed");
  uint32_t s12_blk = (uint32_t)((uint64_t)h12_blk >> 52);
  uint32_t s12_files = (uint32_t)((uint64_t)h12_files >> 52);

  /* Reject .text (0x00400000) and EL0 stack page (0x005ff000), leaving their PTEs intact */
  TEST_ASSERT(call_svc(s12_blk, SYS_IPC_SEND_MOVE, A64_DOM_FILES, A64_IPC_MSG_IS_REPLY,
                       0x00400000ULL, A64_IPC_F_MOVE_PAGE | A64_IPC_F_REPLY, NULL) == AOS_EFAULT,
              "M2: SYS_IPC_SEND_MOVE must reject .text VA (0x00400000) with AOS_EFAULT");
  TEST_ASSERT(a64_mmu_classify_page(g_doms[s12_blk].l3_pt, 0x00400000ULL) == 1LL,
              "M2: rejected .text VA must remain validly mapped");
  TEST_ASSERT(call_svc(s12_blk, SYS_IPC_SEND_MOVE, A64_DOM_FILES, A64_IPC_MSG_IS_REPLY,
                       A64_U_STACK_PG_VA, A64_IPC_F_MOVE_PAGE | A64_IPC_F_REPLY, NULL) == AOS_EFAULT,
              "M2: SYS_IPC_SEND_MOVE must reject stack VA (0x005ff000) with AOS_EFAULT");
  TEST_ASSERT(a64_mmu_classify_page(g_doms[s12_blk].l3_pt, A64_U_STACK_PG_VA) == 1LL,
              "M2: rejected stack VA must remain validly mapped");
  TEST_ASSERT(call_svc(s12_blk, SYS_IPC_SEND_MOVE, A64_DOM_FILES, A64_IPC_MSG_IS_REPLY,
                       A64_U_HEAP_LO + 16ULL, A64_IPC_F_MOVE_PAGE | A64_IPC_F_REPLY, NULL) == AOS_EINVAL,
              "M2: SYS_IPC_SEND_MOVE must reject misaligned heap VA with AOS_EINVAL");
  TEST_ASSERT(call_svc(s12_blk, SYS_IPC_SEND_MOVE, A64_DOM_FILES, A64_IPC_MSG_IS_REPLY,
                       A64_U_HEAP_LO + 4ULL * A64_PG_SZ, A64_IPC_F_MOVE_PAGE | A64_IPC_F_REPLY, NULL) == AOS_EFAULT,
              "M2: SYS_IPC_SEND_MOVE must reject unmapped heap VA with AOS_EFAULT");

  /* Valid mapped writable heap page moves cleanly to files(3) and tracks transferred PA */
  TEST_ASSERT(a64_mmu_classify_page(g_doms[s12_blk].l3_pt, A64_U_HEAP_LO) == 1LL,
              "M2: initial heap page A64_U_HEAP_LO must be mapped");
  TEST_ASSERT(call_svc(s12_blk, SYS_IPC_SEND_MOVE, A64_DOM_FILES, A64_IPC_MSG_IS_REPLY,
                       A64_U_HEAP_LO, A64_IPC_F_MOVE_PAGE | A64_IPC_F_REPLY, NULL) == AOS_OK,
              "M2: SYS_IPC_SEND_MOVE must succeed on valid mapped writable heap page");
  TEST_ASSERT(a64_mmu_classify_page(g_doms[s12_blk].l3_pt, A64_U_HEAP_LO) == -2LL,
              "M2: moved heap page must be tombstoned in sender L3 PT");
  TEST_ASSERT(g_doms[s12_files].move_slot_state[0] == MOVE_SLOT_PUBLISHED &&
              g_doms[s12_files].move_slot_pa[0] != 0ULL &&
              g_doms[s12_files].move_slot_va[0] == A64_U_HEAP_LO &&
              g_doms[s12_blk].move_inflight_cnt == 0U,
              "L-8c: moved PA must be tracked/transferred into receiver without leaking");
  TEST_ASSERT(call_svc(s12_blk, SYS_IPC_SEND_MOVE, A64_DOM_FILES, A64_IPC_MSG_IS_REPLY,
                       A64_U_HEAP_LO, A64_IPC_F_MOVE_PAGE | A64_IPC_F_REPLY, NULL) == AOS_ESTALE,
              "M2: double-move of tombstoned heap page must return AOS_ESTALE");

  /* Closed IPC caller must be rejected without tombstoning second heap page */
  g_doms[s12_blk].ipc_closed = 1U;
  TEST_ASSERT(call_svc(s12_blk, SYS_IPC_SEND_MOVE, A64_DOM_FILES, A64_IPC_MSG_IS_REPLY,
                       A64_U_HEAP_LO + A64_PG_SZ, A64_IPC_F_MOVE_PAGE | A64_IPC_F_REPLY, NULL) == AOS_ESTALE,
              "M2: ipc_closed caller must be rejected on SYS_IPC_SEND_MOVE");
  TEST_ASSERT(a64_mmu_classify_page(g_doms[s12_blk].l3_pt, A64_U_HEAP_LO + A64_PG_SZ) == 1LL,
              "M2: second heap page must remain mapped after ipc_closed rejection");
  g_doms[s12_blk].ipc_closed = 0U;
  /* Unaddressed move (dst=0) tombstones & scrubs cleanly */
  TEST_ASSERT(call_svc(s12_blk, SYS_IPC_SEND_MOVE, 0ULL, 0ULL,
                       A64_U_HEAP_LO + A64_PG_SZ, A64_IPC_F_MOVE_PAGE, NULL) == AOS_OK &&
              a64_mmu_classify_page(g_doms[s12_blk].l3_pt, A64_U_HEAP_LO + A64_PG_SZ) == -2LL,
              "L-8c: unaddressed valid heap move must tombstone and scrub cleanly");

  /* ---- Test 13 (C2): owner_slot initializes to A64_OWNER_NONE; unrelated slots 4/5 & stale gen get EPERM ---- */
  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == 0, "Test 13: clean boot failed");

  /* Place unrelated live domains at slots 4 and 5 BEFORE blk_drv/nic_drv are bound -> must get AOS_EPERM */
  g_doms[4].used = 1U;
  g_doms[4].d_state = DS_RUNNING;
  g_doms[4].dom_id = 99U;
  g_doms[4].dom_gen = 777ULL;
  g_doms[5].used = 1U;
  g_doms[5].d_state = DS_RUNNING;
  g_doms[5].dom_id = 100U;
  g_doms[5].dom_gen = 888ULL;
  TEST_ASSERT(call_svc(4U, SYS_BLK_IO, 0ULL, 1ULL, 0ULL, 0ULL, NULL) == AOS_EPERM &&
              call_svc(4U, SYS_BLK_IO, 0ULL, 2ULL, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "C2: unrelated domain at slot 4 must get AOS_EPERM for BLK ops (owner_slot=A64_OWNER_NONE)");
  TEST_ASSERT(call_svc(5U, SYS_BLK_IO, 0ULL, 7ULL, 0ULL, 0ULL, NULL) == AOS_EPERM &&
              call_svc(5U, SYS_BLK_IO, 0ULL, 8ULL, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "C2: unrelated domain at slot 5 must get AOS_EPERM for NET ops (owner_slot=A64_OWNER_NONE)");
  /* Even spoofing dom_id=A64_DOM_BLK at slot 4 without binding must still get AOS_EPERM */
  g_doms[4].dom_id = A64_DOM_BLK;
  TEST_ASSERT(call_svc(4U, SYS_BLK_IO, 0ULL, 1ULL, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "C2: unbound slot 4 spoofing A64_DOM_BLK must still get AOS_EPERM");
  memset(&g_doms[4], 0, sizeof(g_doms[4]));
  memset(&g_doms[5], 0, sizeof(g_doms[5]));

  /* Spawn real blk_drv, confirm exact (slot, dom_id, dom_gen) succeeds while stale gen / wrong dom_id fail */
  int64_t h13_blk = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_BLK, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h13_blk >= 0LL, "Test 13: spawn real blk_drv failed");
  uint32_t s13_blk = (uint32_t)((uint64_t)h13_blk >> 52);
  uint64_t g13_blk = g_doms[s13_blk].dom_gen;
  TEST_ASSERT(a64_virtio_sys_blk_io(s13_blk, A64_DOM_BLK, g13_blk, 1ULL, 0ULL, 0ULL) == AOS_OK,
              "C2: bound blk_drv with matching (slot, dom_id, dom_gen) must succeed");
  TEST_ASSERT(a64_virtio_sys_blk_io(s13_blk, A64_DOM_BLK, g13_blk + 1ULL, 1ULL, 0ULL, 0ULL) == AOS_EPERM,
              "C2: mismatched dom_gen on bound slot must return AOS_EPERM");
  TEST_ASSERT(a64_virtio_sys_blk_io(s13_blk, A64_DOM_FILES, g13_blk, 1ULL, 0ULL, 0ULL) == AOS_EPERM,
              "C2: mismatched dom_id on bound slot must return AOS_EPERM");

  /* ---- Test 14 (Opus L-8a + L1 + C3): lock-free re-entrant a64_el1_fatal_fault & A64_BOOT_INFO_GPA ---- */
  TEST_ASSERT(A64_BOOT_INFO_GPA == 0x0000000043fff000ULL &&
              (A64_BOOT_INFO_GPA & (A64_PG_SZ - 1ULL)) == 0ULL &&
              A64_BOOT_INFO_GPA >= A64_RAM_PA_BASE + 0x01000000ULL &&
              A64_BOOT_INFO_GPA + A64_PG_SZ <= A64_DMA_PA_BASE,
              "C3: A64_BOOT_INFO_GPA must be dedicated 4 KiB page disjoint from kernel RAM and DMA");
  g_host_psci_off_cnt = 0U;
  g_host_wfe_halt_cnt = 0U;
  g_host_cpu_id = 0U;
  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  a64_el1_fatal_fault(0x96000004ULL, 0xffff000043fff000ULL, 0xffff000040001234ULL);
  /* L1: Re-entrant call (e.g. if HVC #0 itself faulted or a second CPU faulted) must preserve
   * the first fault's (esr, far, elr, cpu_id) and halt in pure WFE without re-invoking PSCI HVC. */
  g_host_cpu_id = 2U;
  a64_el1_fatal_fault(0xdeadbeef00000001ULL, 0xbad0000000000002ULL, 0xbad0000000000003ULL);
  g_host_cpu_id = 0U;
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);
  a64_spin_unlock(&g_frame_lock);
  TEST_ASSERT(g_health_state == HEALTH_DEGRADED && g_health_dirty == 1U &&
              g_el1_fatal_fault.occurred == 1U &&
              g_el1_fatal_fault.cpu_id == 0U &&
              g_el1_fatal_fault.esr == 0x96000004ULL &&
              g_el1_fatal_fault.far == 0xffff000043fff000ULL &&
              g_el1_fatal_fault.elr == 0xffff000040001234ULL,
              "L-8a/L1: re-entrant a64_el1_fatal_fault must preserve first ESR/FAR/ELR/cpu_id");
  TEST_ASSERT(g_host_psci_off_cnt == 1U && g_host_wfe_halt_cnt == 1U,
              "L1: re-entrant a64_el1_fatal_fault must halt in pure WFE without re-invoking HVC #0");

  /* ---- Test 15 (M1): Sender Cut-2 reap clears stale receiver move_slot_pa (no respawn aliasing) ---- */
  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == 0, "Test 15: clean boot failed");
  int64_t h15_files = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, NULL);
  int64_t h15_nic = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h15_files >= 0LL && h15_nic >= 0LL, "Test 15: spawn files/nic failed");
  uint32_t s15_files = (uint32_t)((uint64_t)h15_files >> 52);
  uint32_t s15_nic = (uint32_t)((uint64_t)h15_nic >> 52);
  uint64_t g15_nic = g_doms[s15_nic].dom_gen;
  uint32_t heap_l3_idx = (uint32_t)((A64_U_HEAP_LO - A64_U_LO) >> 12);
  uint64_t nic_heap_pa = g_doms[s15_nic].l3_pt[heap_l3_idx] & 0x0000fffffffff000ULL;
  TEST_ASSERT(nic_heap_pa != 0ULL, "M1: nic initial heap page PA must be non-zero");
  memset((void *)(uintptr_t)A64_PA_TO_KVA(nic_heap_pa), 0xa5, A64_PG_SZ);

  /* nic(46) moves heap page X to files(3) via reply page-move */
  TEST_ASSERT(call_svc(s15_nic, SYS_IPC_SEND_MOVE, A64_DOM_FILES, A64_IPC_MSG_IS_REPLY,
                       A64_U_HEAP_LO, A64_IPC_F_MOVE_PAGE | A64_IPC_F_REPLY, NULL) == AOS_OK,
              "M1: nic -> files IPC move page X failed");
  TEST_ASSERT(g_doms[s15_files].move_slot_state[0] == MOVE_SLOT_PUBLISHED &&
              g_doms[s15_files].move_slot_pa[0] == nic_heap_pa,
              "M1: files(3) did not record moved heap page X PA");

  /* Reap nic(46): must scrub page X and clear files(3).move_slot_pa[0] == 0 */
  a64_spin_lock(&g_sched_lock);
  TEST_ASSERT(cut1_end_locked(s15_nic, g15_nic) == 1, "M1: cut1_end_locked on nic failed");
  a64_spin_unlock(&g_sched_lock);
  g_doms[s15_nic].loaded_cpu_mask = 0ULL;
  TEST_ASSERT(a64_domain_reap_cut2(s15_nic) == 0, "M1: Cut-2 reap of nic failed");
  TEST_ASSERT(g_doms[s15_files].move_slot_pa[0] == 0ULL &&
              g_doms[s15_files].move_slot_state[0] == MOVE_SLOT_FREE,
              "M1: sender Cut-2 reap must clear stale receiver move_slot_pa and move_slot_state");

  /* Respawn nic(46), confirming it reuses pool page X, write live data, then reap files(3) */
  int64_t h15_nic2 = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h15_nic2 >= 0LL, "M1: respawn of nic failed");
  uint32_t s15_nic2 = (uint32_t)((uint64_t)h15_nic2 >> 52);
  uint64_t nic_heap_pa2 = g_doms[s15_nic2].l3_pt[heap_l3_idx] & 0x0000fffffffff000ULL;
  TEST_ASSERT(nic_heap_pa2 == nic_heap_pa, "M1: respawned nic should reuse pool page X");
  uint8_t *nic_live_pg = (uint8_t *)(uintptr_t)A64_PA_TO_KVA(nic_heap_pa2);
  memset(nic_live_pg, 0x5a, A64_PG_SZ);

  a64_spin_lock(&g_sched_lock);
  TEST_ASSERT(cut1_end_locked(s15_files, g_doms[s15_files].dom_gen) == 1,
              "M1: cut1_end_locked on files failed");
  a64_spin_unlock(&g_sched_lock);
  g_doms[s15_files].loaded_cpu_mask = 0ULL;
  TEST_ASSERT(a64_domain_reap_cut2(s15_files) == 0, "M1: Cut-2 reap of files failed");
  uint32_t intact_bytes = 0U;
  for (uint32_t bi_idx = 0U; bi_idx < A64_PG_SZ; bi_idx++) {
    if (nic_live_pg[bi_idx] == 0x5aU) {
      intact_bytes++;
    }
  }
  TEST_ASSERT(intact_bytes == A64_PG_SZ,
              "M1: reaping files(3) must NOT zero respawned nic(46)'s live heap page X");

  /* ---- Test 16 (L4): Post-flush g_health_dirty window & COMMITTED -> DEGRADED transition ---- */
  /* 16a: Critical domain dies during floor flush -> floor commits truthfully AND health -> DEGRADED */
  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == 0, "Test 16a: clean boot failed");
  int64_t h16_blk = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_BLK, 0ULL, 0ULL, NULL);
  int64_t h16_files = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h16_blk >= 0LL && h16_files >= 0LL, "Test 16a: spawn blk/files failed");
  uint32_t s16_blk = (uint32_t)((uint64_t)h16_blk >> 52);
  uint32_t s16_files = (uint32_t)((uint64_t)h16_files >> 52);
  TEST_ASSERT(call_svc(s16_blk, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL &&
              call_svc(s16_files, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL,
              "Test 16a: critical services ready failed");
  g_hook_target_slot = s16_blk;
  g_hook_saw_advancing = 0U;
  g_hook_cut1_rc = 0U;
  g_host_floor_flush_hook = hook_cut1_during_advancing;
  x1 = A64_OUTCOME_CLEAN_NONE;
  int64_t rc16a = call_svc(0U, SYS_FLOOR_OP, A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_ADVANCE, 0ULL, 0ULL, &x1);
  g_host_floor_flush_hook = NULL;
  TEST_ASSERT(g_hook_saw_advancing == 1U && g_hook_cut1_rc == 1U,
              "L4a: flush-window Cut-1 hook did not observe HEALTH_ADVANCING");
  TEST_ASSERT(rc16a == 2LL && x1 == A64_OUTCOME_COMMITTED,
              "L4a: floor advance must truthfully report COMMITTED after successful disk flush");
  TEST_ASSERT(a64_floor_read_dual(&flr) == 0 && flr.seq == 2ULL && flr.floor_ver == 2ULL,
              "L4a: persisted floor mirror must record committed ver=2");
  TEST_ASSERT(g_health_dirty == 1U && g_health_state == HEALTH_DEGRADED,
              "L4a: post-flush g_health_dirty must transition g_health_state to HEALTH_DEGRADED");

  /* 16b: Critical domain dies AFTER floor commit -> HEALTH_COMMITTED transitions to HEALTH_DEGRADED */
  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == 0, "Test 16b: clean boot failed");
  int64_t h16b_blk = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_BLK, 0ULL, 0ULL, NULL);
  int64_t h16b_files = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, NULL);
  uint32_t s16b_blk = (uint32_t)((uint64_t)h16b_blk >> 52);
  uint32_t s16b_files = (uint32_t)((uint64_t)h16b_files >> 52);
  TEST_ASSERT(call_svc(s16b_blk, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL &&
              call_svc(s16b_files, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL,
              "Test 16b: critical services ready failed");
  x1 = A64_OUTCOME_CLEAN_NONE;
  TEST_ASSERT(call_svc(0U, SYS_FLOOR_OP, A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_ADVANCE, 0ULL, 0ULL, &x1) == 2LL &&
              x1 == A64_OUTCOME_COMMITTED && g_health_state == HEALTH_COMMITTED,
              "L4b: clean floor advance must reach HEALTH_COMMITTED");
  a64_spin_lock(&g_sched_lock);
  TEST_ASSERT(cut1_end_locked(s16b_files, g_doms[s16b_files].dom_gen) == 1,
              "L4b: cut1_end_locked on critical files(3) after commit failed");
  a64_spin_unlock(&g_sched_lock);
  TEST_ASSERT(g_health_state == HEALTH_DEGRADED,
              "L4b: critical service death after commit must transition HEALTH_COMMITTED -> HEALTH_DEGRADED");

  /* ---- Test 17 (C-PQ1): Real Hybrid ML-DSA-65 Stage-1, 64 KiB scratch zeroization & NEG-13 ---- */
  TEST_ASSERT(sizeof(a64_pq_scratch) == A64_MLDSA65_SCRATCH_BYTES &&
              (((uintptr_t)a64_pq_scratch) & (A64_PG_SZ - 1U)) == 0U,
              "C-PQ1: a64_pq_scratch must be 64 KiB and 4 KiB page-aligned");
  /* Confirm full 64 KiB scratch zeroization after valid Stage-1 hybrid boot */
  a64_host_reset_kernel_state();
  memset(a64_pq_scratch, 0xa5, sizeof(a64_pq_scratch));
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == 0, "C-PQ1: valid hybrid Ed25519+ML-DSA-65 Stage-1 boot failed");
  uint8_t pq_nz = 0U;
  for (size_t zi = 0U; zi < sizeof(a64_pq_scratch); zi++) {
    pq_nz |= a64_pq_scratch[zi];
  }
  TEST_ASSERT(pq_nz == 0U, "C-PQ1: a64_pq_scratch not fully zeroized after valid Stage-1 verification");

  /* Locate Slot A AOSU1_wire and SigBlock on real disk */
  const size_t s17_slot_off = 8192U;
  uint32_t s17_n1 = rd32(disk_slot_a, s17_slot_off + 8U);
  uint32_t s17_n2 = rd32(disk_slot_a, s17_slot_off + 12U + (size_t)s17_n1);
  size_t s17_sigblk_off = s17_slot_off + 16U + (size_t)s17_n1;
  TEST_ASSERT(s17_n2 == 1U + 3405U && disk_slot_a[s17_sigblk_off] == 1U,
              "C-PQ1: unexpected SigBlock framing in real packed CAPSTONE-A64-V1 disk");

  /* 17a: 1-bit flip inside 3,309-byte ML-DSA-65 signature (Ed25519 intact!) -> AOS_EPQ_SIG + 64 KiB zeroized */
  uint8_t *disk_pq_bad = (uint8_t *)malloc(disk_sz);
  TEST_ASSERT(disk_pq_bad != NULL, "malloc disk_pq_bad failed");
  memcpy(disk_pq_bad, disk_slot_a, disk_sz);
  disk_pq_bad[s17_sigblk_off + 1U + 96U + 100U] ^= 0x01U;
  a64_host_reset_kernel_state();
  memset(a64_pq_scratch, 0x5a, sizeof(a64_pq_scratch));
  g_rel_disk = disk_pq_bad;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == -3, "C-PQ1 NEG-13a: 1-bit ML-DSA-65 flip must fail a64_boot_or_halt (-3)");
  TEST_ASSERT(a64_capstone_stage1_verify() == (int)AOS_EPQ_SIG,
              "C-PQ1 NEG-13a: 1-bit ML-DSA-65 flip must return AOS_EPQ_SIG (-122)");
  TEST_ASSERT(g_kernel_snapshot_valid == 0U && count_live_or_used_domains() == 0U,
              "C-PQ1 NEG-13a: ML-DSA-65 failure must spawn 0 domains");
  pq_nz = 0U;
  for (size_t zi = 0U; zi < sizeof(a64_pq_scratch); zi++) {
    pq_nz |= a64_pq_scratch[zi];
  }
  TEST_ASSERT(pq_nz == 0U, "C-PQ1 NEG-13a: a64_pq_scratch must be fully zeroized after ML-DSA-65 rejection");

  /* 17b: 1-bit flip inside 64-byte Ed25519 signature (ML-DSA-65 intact!) -> fail closed (-16) */
  memcpy(disk_pq_bad, disk_slot_a, disk_sz);
  disk_pq_bad[s17_sigblk_off + 1U + 32U] ^= 0x01U;
  a64_host_reset_kernel_state();
  g_rel_disk = disk_pq_bad;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == -3 && a64_capstone_stage1_verify() == -16 &&
              count_live_or_used_domains() == 0U,
              "C-PQ1: 1-bit Ed25519 flip with valid ML-DSA-65 must fail hybrid conjunction (-16)");
  free(disk_pq_bad);

  /* 17c: Direct a64_stage1_verify_hybrid_pq NEG-13d + M3 framing (-14), dup/unsorted (-15),
   * unknown/wrong-role skip, and missed release threshold (-17) on real kernel_a64.c path */
  uint8_t u1_hash17[32];
  TEST_ASSERT(cap_sha256(disk_slot_a + s17_slot_off + 12U, (uint64_t)s17_n1,
                         u1_hash17, 32ULL, scratch, sizeof(scratch)) == 0LL,
              "C-PQ1: sha256(AOSU1_wire) failed");
  uint64_t nv17 = 99ULL;

  /* M3: -14 framing errors (NULL, len=0, sig_cnt=0, sig_cnt=17, truncated, trailing byte) */
  uint8_t bad_cnt0_sb[1] = { 0U };
  uint8_t bad_cnt17_sb[1U + 3405U];
  bad_cnt17_sb[0] = 17U;
  memset(bad_cnt17_sb + 1U, 0, 3405U);
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(NULL, disk_slot_a + s17_sigblk_off, (uint64_t)s17_n2, &nv17) == -14LL,
              "M3: NULL aosu1_hash must return -14");
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, NULL, (uint64_t)s17_n2, &nv17) == -14LL,
              "M3: NULL sig_buf must return -14");
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, bad_cnt0_sb, 0ULL, &nv17) == -14LL,
              "M3: sig_buf_len=0 must return -14");
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, bad_cnt0_sb, 1ULL, &nv17) == -14LL,
              "M3: sig_cnt=0 must return -14");
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, bad_cnt17_sb, sizeof(bad_cnt17_sb), &nv17) == -14LL,
              "M3: sig_cnt=17 must return -14");
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, disk_slot_a + s17_sigblk_off, (uint64_t)s17_n2 - 1ULL, &nv17) == -14LL,
              "M3: truncated sig_buf_len must return -14");
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, disk_slot_a + s17_sigblk_off, (uint64_t)s17_n2 + 1ULL, &nv17) == -14LL,
              "M3: oversized sig_buf_len must return -14");

  /* Duplicate & unsorted key_ids -> -15 */
  uint8_t multi_sb[1U + 3U * 3405U];
  multi_sb[0] = 2U;
  memcpy(multi_sb + 1U, disk_slot_a + s17_sigblk_off + 1U, 3405U);
  memcpy(multi_sb + 1U + 3405U, disk_slot_a + s17_sigblk_off + 1U, 3405U);
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, multi_sb, 1ULL + 2ULL * 3405ULL, &nv17) == -15LL && nv17 == 0ULL,
              "C-PQ1 NEG-13d: duplicate key_id (valid+valid) must return -15 (ERR_CORRUPT)");
  multi_sb[1U + 3405U + 96U] ^= 0x01U;
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, multi_sb, 1ULL + 2ULL * 3405ULL, &nv17) == -15LL,
              "C-PQ1 NEG-13d: duplicate key_id (valid+invalid) must return -15 (ERR_CORRUPT)");
  multi_sb[1U] = 0xffU;
  multi_sb[1U + 3405U] = 0x00U;
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, multi_sb, 1ULL + 2ULL * 3405ULL, &nv17) == -15LL,
              "C-PQ1 NEG-13d: unsorted key_ids must return -15 (ERR_CORRUPT)");

  /* M3: Unknown key_id skip + wrong-role platform key_id skip + missed release threshold (-17) */
  multi_sb[0] = 1U;
  memset(multi_sb + 1U, 0x11, 3405U); /* unknown key_id only -> -17 */
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, multi_sb, 1ULL + 3405ULL, &nv17) == -17LL && nv17 == 0ULL,
              "M3: unknown key_id only must miss release threshold (-17)");
  memcpy(multi_sb + 1U, CAP_A64_AOST1_PLAT_KEY_ID, 32U); /* known wrong-role platform key only -> -17 */
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, multi_sb, 1ULL + 3405ULL, &nv17) == -17LL && nv17 == 0ULL,
              "M3: wrong-role platform key_id only must miss release threshold (-17)");
  multi_sb[0] = 2U; /* [unknown(0x11..), wrong-role platform(0xf2..)] -> both skipped -> -17 */
  memset(multi_sb + 1U, 0x11, 3405U);
  memset(multi_sb + 1U + 3405U, 0x22, 3405U);
  memcpy(multi_sb + 1U + 3405U, CAP_A64_AOST1_PLAT_KEY_ID, 32U);
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, multi_sb, 1ULL + 2ULL * 3405ULL, &nv17) == -17LL && nv17 == 0ULL,
              "M3: unknown + wrong-role without release key must return -17");
  multi_sb[0] = 3U; /* [unknown(0x11..), valid release(0xe7..), wrong-role platform(0xf2..)] -> 0 (nv=1) */
  memset(multi_sb + 1U, 0x11, 3405U);
  memcpy(multi_sb + 1U + 3405U, disk_slot_a + s17_sigblk_off + 1U, 3405U);
  memset(multi_sb + 1U + 2U * 3405U, 0x22, 3405U);
  memcpy(multi_sb + 1U + 2U * 3405U, CAP_A64_AOST1_PLAT_KEY_ID, 32U);
  TEST_ASSERT(a64_stage1_verify_hybrid_pq(u1_hash17, multi_sb, 1ULL + 3ULL * 3405ULL, &nv17) == 0LL && nv17 == 1ULL,
              "M3: mixed sorted [unknown, valid release, wrong-role platform] must skip non-release and succeed");

  /* 17d: Insufficient scratch (16383 B) -> cap_mldsa65_verify returns 2 with scratch untouched */
  uint8_t msg_sig17[4U + 40U + A64_MLDSA65_SIG_BYTES];
  wr32(msg_sig17, 0U, 40U);
  msg_sig17[4] = 'A'; msg_sig17[5] = 'O'; msg_sig17[6] = 'S'; msg_sig17[7] = 'T';
  msg_sig17[8] = 'S'; msg_sig17[9] = '1'; msg_sig17[10] = 0U; msg_sig17[11] = 2U;
  memcpy(msg_sig17 + 12U, u1_hash17, 32U);
  memcpy(msg_sig17 + 44U, disk_slot_a + s17_sigblk_off + 1U + 96U, (size_t)A64_MLDSA65_SIG_BYTES);
  memset(a64_pq_scratch, 0xc3, sizeof(a64_pq_scratch));
  TEST_ASSERT(cap_mldsa65_verify(CAP_A64_AOST1_ML_PK, A64_MLDSA65_PK_BYTES,
                                 msg_sig17, sizeof(msg_sig17),
                                 a64_pq_scratch, 16383ULL) == 2LL,
              "C-PQ1 NEG-13c: scratch_len=16383 must return 2");
  uint32_t untouched17 = 0U;
  for (size_t zi = 0U; zi < sizeof(a64_pq_scratch); zi++) {
    if (a64_pq_scratch[zi] == 0xc3U) {
      untouched17++;
    }
  }
  TEST_ASSERT(untouched17 == sizeof(a64_pq_scratch),
              "C-PQ1 NEG-13c: scratch must remain completely untouched on return 2");

  /* 17e: Direct cap_hybrid_sig_count + L3 monotonic ordinal key_id relation checks */
  uint8_t h_args17[24U + 2U * 40U];
  memset(h_args17, 0, sizeof(h_args17));
  wr64(h_args17, 0U, 1ULL); wr64(h_args17, 8U, 1ULL); wr64(h_args17, 16U, 1ULL);
  wr64(h_args17, 24U, 1ULL); wr64(h_args17, 32U, 1ULL); wr64(h_args17, 40U, 1ULL);
  wr64(h_args17, 48U, 1ULL); wr64(h_args17, 56U, 1ULL);
  TEST_ASSERT(cap_hybrid_sig_count(h_args17, 64ULL) == 1LL, "cap_hybrid_sig_count(ed=1,pq=1) must return 1");
  wr64(h_args17, 56U, 0ULL);
  TEST_ASSERT(cap_hybrid_sig_count(h_args17, 64ULL) == 0LL, "cap_hybrid_sig_count(ed=1,pq=0) must return 0");
  wr64(h_args17, 48U, 0ULL); wr64(h_args17, 56U, 1ULL);
  TEST_ASSERT(cap_hybrid_sig_count(h_args17, 64ULL) == 0LL, "cap_hybrid_sig_count(ed=0,pq=1) must return 0");
  /* L3: verify a64_sigblk_next_ordinal preserves ascending/duplicate/out-of-order into cap_hybrid_sig_count */
  multi_sb[0] = 2U;
  memset(multi_sb + 1U, 0x10, 32U);
  memset(multi_sb + 1U + 3405U, 0x20, 32U);
  uint64_t o0 = a64_sigblk_next_ordinal(multi_sb, 0U, 0ULL);
  uint64_t o1_asc = a64_sigblk_next_ordinal(multi_sb, 1U, o0);
  TEST_ASSERT(o0 == 1ULL && o1_asc == 2ULL, "L3: ascending key_ids must produce ordinals 1, 2");
  memset(multi_sb + 1U + 3405U, 0x10, 32U); /* duplicate */
  uint64_t o1_dup = a64_sigblk_next_ordinal(multi_sb, 1U, o0);
  TEST_ASSERT(o1_dup == 1ULL, "L3: duplicate key_id must preserve prev_ord (1)");
  wr64(h_args17, 8U, 2ULL);
  wr64(h_args17, 24U, o0); wr64(h_args17, 32U, 1ULL); wr64(h_args17, 40U, 1ULL);
  wr64(h_args17, 48U, 1ULL); wr64(h_args17, 56U, 1ULL);
  wr64(h_args17, 64U, o1_dup); wr64(h_args17, 72U, 1ULL); wr64(h_args17, 80U, 1ULL);
  wr64(h_args17, 88U, 1ULL); wr64(h_args17, 96U, 1ULL);
  TEST_ASSERT(cap_hybrid_sig_count(h_args17, 104ULL) == 0LL,
              "L3: duplicate ordinal fed into cap_hybrid_sig_count must return 0");
  memset(multi_sb + 1U + 3405U, 0x05, 32U); /* out-of-order */
  uint64_t o1_ooo = a64_sigblk_next_ordinal(multi_sb, 1U, o0);
  TEST_ASSERT(o1_ooo == 0ULL, "L3: out-of-order key_id must produce ordinal 0");
  wr64(h_args17, 64U, o1_ooo);
  TEST_ASSERT(cap_hybrid_sig_count(h_args17, 104ULL) == 0LL,
              "L3: out-of-order ordinal fed into cap_hybrid_sig_count must return 0");

  /* ---- Test 18: Section 2.2 IFC + AOSKBLK1 (L2) + live a64_files_handle_req dispatch (H1/M1/M2) ---- */
  uint32_t ifc_hwm = 99U, ifc_sinks = 99U;
  TEST_ASSERT(a64_files_ifc_admit(HT_OP_FS_READ, 2U, 0U, 0x1fU, 0x05U, 0U, 1U, &ifc_hwm, &ifc_sinks) == HT_ERR_OK &&
              ifc_hwm == 2U && ifc_sinks == 0x05U,
              "IFC: READ taint fold 0 -> 2 and sink confinement failed");
  TEST_ASSERT(a64_files_ifc_admit(HT_OP_FS_READ, 0U, 2U, 0x1fU, 0x01U, 0U, 1U, &ifc_hwm, &ifc_sinks) == HT_ERR_OK &&
              ifc_hwm == 2U,
              "IFC: READ must never downgrade dom_hwm");
  TEST_ASSERT(a64_files_ifc_admit(HT_OP_FS_WRITE, 2U, 2U, 0x07U, 0x05U, 0U, 1U, &ifc_hwm, &ifc_sinks) == HT_ERR_OK,
              "IFC: WRITE at conf_cls == dom_hwm must succeed");
  TEST_ASSERT(a64_files_ifc_admit(HT_OP_FS_WRITE, 1U, 2U, 0x3fU, 0x01U, 0U, 1U, NULL, NULL) == HT_ERR_PERM,
              "IFC: WRITE write-down (conf_cls < dom_hwm) must return CAP_ERR_PERM");
  TEST_ASSERT(a64_files_ifc_admit(HT_OP_FS_CREATE, 0U, 1U, 0x3fU, 0x01U, 0U, 1U, NULL, NULL) == HT_ERR_PERM,
              "IFC: CREATE write-down (conf_cls < dom_hwm) must return CAP_ERR_PERM");
  TEST_ASSERT(a64_files_ifc_admit(HT_OP_FS_READ, 1U, 0U, 0x05U, 0x07U, 0U, 1U, NULL, NULL) == HT_ERR_RIGHTS,
              "IFC: sink-subset violation must return CAP_ERR_RIGHTS");
  TEST_ASSERT(a64_files_ifc_admit(HT_OP_FS_READ, 0U, 0U, 0x3fU, 0x01U, 1U, 1U, NULL, NULL) == HT_ERR_STATE,
              "IFC: store_fenced=1 must return CAP_ERR_STATE");
  TEST_ASSERT(a64_files_ifc_admit(HT_OP_FS_STAT, 0U, 0U, 0x3fU, 0x00U, 0U, 0U, NULL, NULL) == HT_ERR_STATE,
              "IFC: bitmap_ready=0 must return CAP_ERR_STATE");
  TEST_ASSERT(a64_files_ifc_admit(HT_OP_FS_LIST, 4U, 0U, 0x3fU, 0x00U, 0U, 1U, NULL, NULL) == HT_ERR_ARG &&
              a64_files_ifc_admit(0x9999U, 0U, 0U, 0x3fU, 0x00U, 0U, 1U, NULL, NULL) == HT_ERR_NOSYS,
              "IFC: invalid conf_cls / opcode must return CAP_ERR_ARG / CAP_ERR_NOSYS");

  /* AOSKBLK1 encrypted sector framing (L2: flags, block_gen, R9-01(b) retained vs fresh) */
  uint8_t aosk_sec[4096];
  memset(aosk_sec, 0, sizeof(aosk_sec));
  memcpy(aosk_sec, "AOSKBLK1", 8U);
  aosk_sec[0x08] = 1U; aosk_sec[0x09] = 0U; /* version = 0x0001 */
  aosk_sec[0x0a] = 1U; aosk_sec[0x0b] = 0U; /* flags = SUPERBLOCK (bit 0) */
  wr32(aosk_sec, 0x0cU, 4032U);             /* plen = 4032 */
  wr64(aosk_sec, 0x10U, 77ULL);             /* fgen = 77 */
  wr64(aosk_sec, 0x18U, 77ULL);             /* bgen = 77 */
  wr32(aosk_sec, 0x20U, (1U << 24) - 1U);   /* bseq < 2^24 */
  wr32(aosk_sec, 0x24U, (1U << 24) - 1U);   /* wctr < 2^24 */
  memcpy(aosk_sec + 0x28U, "AAD1", 4U);
  wr32(aosk_sec, 0x2cU, 0U);
  uint32_t out_plen = 0U, out_bseq = 0U, out_wctr = 0U;
  uint64_t out_fgen = 0ULL, out_bgen = 0ULL;
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 1U,
                                       &out_plen, &out_fgen, &out_bgen, &out_bseq, &out_wctr) == HT_ERR_OK &&
              out_plen == 4032U && out_fgen == 77ULL && out_bgen == 77ULL &&
              out_bseq == ((1U << 24) - 1U) && out_wctr == ((1U << 24) - 1U),
              "AOSKBLK1: valid fresh 4 KiB sector framing check failed");
  /* L2 R9-01(b): retained immutable block (fgen < active_fresh_gen, bgen <= fgen) */
  aosk_sec[0x0a] = 0U;
  wr64(aosk_sec, 0x10U, 20ULL);
  wr64(aosk_sec, 0x18U, 15ULL);
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 0U,
                                       &out_plen, &out_fgen, &out_bgen, &out_bseq, &out_wctr) == HT_ERR_OK &&
              out_fgen == 20ULL && out_bgen == 15ULL,
              "L2: retained immutable block must pass when require_exact_fresh=0");
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 1U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_AOSK_STALE,
              "L2: older fgen must fail when require_exact_fresh=1");
  /* L2: reserved flags bits & block_gen checks */
  aosk_sec[0x0a] = 0x02U;
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 0U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_CORRUPT,
              "L2: non-zero reserved flags bits must return CAP_ERR_CORRUPT");
  aosk_sec[0x0a] = 0x00U;
  wr64(aosk_sec, 0x18U, (1ULL << 48));
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 0U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_LIMIT,
              "L2: block_gen >= 2^48 must return CAP_ERR_LIMIT");
  wr64(aosk_sec, 0x18U, 21ULL); /* bgen(21) > fgen(20) */
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 0U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_AOSK_STALE,
              "L2: block_gen > fgen must return CAP_ERR_AOSK_STALE");
  wr64(aosk_sec, 0x10U, 77ULL);
  wr64(aosk_sec, 0x18U, 78ULL); /* bgen > active_fresh_gen */
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 1U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_AOSK_STALE,
              "L2: block_gen > active_fresh_gen must return CAP_ERR_AOSK_STALE");
  wr64(aosk_sec, 0x18U, 77ULL);
  aosk_sec[0] = 'X';
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 1U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_CORRUPT,
              "AOSKBLK1: bad magic must return CAP_ERR_CORRUPT");
  aosk_sec[0] = 'A';
  aosk_sec[0x08] = 2U;
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 1U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_CORRUPT,
              "AOSKBLK1: bad version must return CAP_ERR_CORRUPT");
  aosk_sec[0x08] = 1U;
  wr32(aosk_sec, 0x0cU, 4033U);
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 1U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_SIZE,
              "AOSKBLK1: plen > 4032 must return CAP_ERR_SIZE");
  wr32(aosk_sec, 0x0cU, 4032U);
  wr64(aosk_sec, 0x10U, (1ULL << 48));
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 1U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_LIMIT,
              "AOSKBLK1: fgen >= 2^48 must return CAP_ERR_LIMIT");
  wr64(aosk_sec, 0x10U, 77ULL);
  wr32(aosk_sec, 0x20U, (1U << 24));
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 1U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_LIMIT,
              "AOSKBLK1: bseq >= 2^24 must return CAP_ERR_LIMIT");
  wr32(aosk_sec, 0x20U, 0U);
  wr32(aosk_sec, 0x24U, (1U << 24));
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 1U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_LIMIT,
              "AOSKBLK1: wctr >= 2^24 must return CAP_ERR_LIMIT");
  wr32(aosk_sec, 0x24U, 0U);
  TEST_ASSERT(a64_files_aoskblk1_check(aosk_sec, 512U, 77ULL, 1U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_SIZE &&
              a64_files_aoskblk1_check(NULL, 4096U, 77ULL, 1U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_ARG &&
              a64_files_aoskblk1_check(aosk_sec, 4096U, 77ULL, 2U, NULL, NULL, NULL, NULL, NULL) == HT_ERR_ARG,
              "AOSKBLK1: short sector / NULL / bad require_exact_fresh must return SIZE / ARG");

  /* H1 + M1 + M2: Direct live a64_files_handle_req tests on x86-64 host */
  uint64_t f_rep = 0ULL;
  uint32_t f_sinks = 0U;
  a64_files_state_init();
  TEST_ASSERT(a64_files_get_mounted() == 0U && a64_files_get_store_fenced() == 1U,
              "M2: Files must boot unmounted and fenced");
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 1ULL, ht_pack_req(HT_OP_FS_WRITE, 3U, 2U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_STATE,
              "M2: mutating write before mount-seal must return CAP_ERR_STATE");
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 1ULL, ht_pack_req(HT_OP_FS_CTL_FENCE, 0U, 0U),
                                   NULL, 0U, &f_rep, NULL) == HT_ERR_PERM,
              "H1/M2: unprivileged INIT cannot clear store fence");
  aosk_sec[0x0a] = 1U; /* superblock flag */
  wr64(aosk_sec, 0x10U, 77ULL);
  wr64(aosk_sec, 0x18U, 77ULL);
  TEST_ASSERT(a64_files_handle_req(HT_DOM_KERNEL, 1ULL, ht_pack_req(HT_OP_FS_CTL_MOUNT, 0U, 77U),
                                   aosk_sec, 4096U, &f_rep, NULL) == HT_ERR_OK &&
              a64_files_get_mounted() == 1U && a64_files_get_store_fenced() == 0U,
              "M2: KERNEL OP_FS_CTL_MOUNT_SEAL with valid AOSKBLK1 superblock must open store");
  /* Latch & clear store fence via OP_FS_CTL_STORE_FENCE */
  TEST_ASSERT(a64_files_handle_req(HT_DOM_KERNEL, 1ULL, ht_pack_req(HT_OP_FS_CTL_FENCE, 0U, 1U),
                                   NULL, 0U, &f_rep, NULL) == HT_ERR_OK &&
              a64_files_handle_req(A64_DOM_INIT, 1ULL, ht_pack_req(HT_OP_FS_WRITE, 3U, 2U),
                                   NULL, 0U, &f_rep, NULL) == HT_ERR_STATE &&
              a64_files_handle_req(HT_DOM_KERNEL, 1ULL, ht_pack_req(HT_OP_FS_CTL_FENCE, 0U, 0U),
                                   NULL, 0U, &f_rep, NULL) == HT_ERR_OK,
              "M2: OP_FS_CTL_STORE_FENCE must gate live client ops");
  /* H1: Client-supplied arg30 IFC bits ignored; Files resolves obj 3 (cls=2, sinks=0x01, retained) */
  aosk_sec[0x0a] = 0U;
  wr64(aosk_sec, 0x10U, 20ULL);
  wr64(aosk_sec, 0x18U, 15ULL);
  g_host_blk_reply_sec = aosk_sec;
  g_host_blk_reply_err = HT_ERR_OK;
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 1ULL, ht_pack_req(HT_OP_FS_READ, 3U, 3U | (0U << 28)),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_OK &&
              f_sinks == 0x01U && (ht_rep_val24(f_rep) >> 16) == 0x01U &&
              a64_files_get_dom_last_sinks(A64_DOM_INIT) == 0x01U &&
              a64_files_get_dom_hwm(A64_DOM_INIT) == 2U,
              "H1: live READ must resolve obj metadata, raise INIT hwm=2, and track out_sinks=0x01");
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 1ULL, ht_pack_req(HT_OP_FS_WRITE, 3U, 2U | (3U << 28)),
                                   NULL, 0U, &f_rep, NULL) == HT_ERR_PERM,
              "H1: spoofed client cls=3 must NOT bypass write-down prohibition on cls=0 obj 2");
  wr64(aosk_sec, 0x10U, 77ULL);
  wr64(aosk_sec, 0x18U, 77ULL);
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 1ULL, ht_pack_req(HT_OP_FS_READ, 3U, 4U),
                                   NULL, 0U, &f_rep, NULL) == HT_ERR_RIGHTS,
              "H1: per-domain dom_sinks_ceil[INIT]=0x01 must deny obj 4 (sinks=0x05)");
  /* M1: Per-domain isolation (FILES gen 1 hwm=0) + INIT respawn gen=2 reset + stale gen=1 reject */
  TEST_ASSERT(a64_files_get_dom_hwm(A64_DOM_FILES) == 0U &&
              a64_files_handle_req(A64_DOM_FILES, 1ULL, ht_pack_req(HT_OP_FS_WRITE, 3U, 2U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_OK,
              "M1: FILES gen 1 HWM must be isolated from INIT HWM");
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 2ULL, ht_pack_req(HT_OP_FS_WRITE, 3U, 2U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_OK &&
              a64_files_get_dom_hwm(A64_DOM_INIT) == 0U,
              "M1: INIT respawn (gen 2 > 1) must reset per-domain HWM to 0");
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 1ULL, ht_pack_req(HT_OP_FS_WRITE, 3U, 2U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_STALE,
              "M1: stale INIT gen 1 < 2 must return CAP_ERR_STALE");
  /* M2: Live AOSKBLK1 stale sector rejected by a64_files_handle_req on fresh-ptr obj 2 */
  wr64(aosk_sec, 0x10U, 76ULL);
  wr64(aosk_sec, 0x18U, 76ULL);
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 2ULL, ht_pack_req(HT_OP_FS_READ, 3U, 2U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_AOSK_STALE,
              "M2: live READ of fresh-ptr obj 2 with stale fgen must return CAP_ERR_AOSK_STALE");
  g_host_blk_reply_sec = NULL;

  /* ---- Test 19: 64-bit SYS_DOMAIN_SPAWN_CERT truncation & per-CPU loaded_gen ABA checks ---- */
  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == 0, "Test 19: clean boot failed");
  /* 19a: High-bits-set a1 must NOT truncate to a valid dom_id (e.g. (1ULL << 32) | A64_DOM_BLK). */
  TEST_ASSERT(call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT,
                       (1ULL << 32) | (uint64_t)A64_DOM_BLK, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "19a: SYS_DOMAIN_SPAWN_CERT must reject non-zero high 32 bits in a1");
  TEST_ASSERT(count_live_or_used_domains() == 1U,
              "19a: truncated dom_id spawn must leave only init(2) live");
  /* 19b: Spawn blk_drv and files cleanly, then verify stale per-CPU loaded_gen is rejected across all syscalls. */
  int64_t h19_blk = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_BLK, 0ULL, 0ULL, NULL);
  int64_t h19_files = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h19_blk >= 0LL && h19_files >= 0LL, "19b: spawn blk/files failed");
  uint32_t s19_blk = (uint32_t)((uint64_t)h19_blk >> 52);
  uint32_t s19_files = (uint32_t)((uint64_t)h19_files >> 52);
  TEST_ASSERT(call_svc(s19_blk, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL &&
              call_svc(s19_files, SYS_SVC_READY, 0ULL, 0ULL, 0ULL, 0ULL, NULL) == 1LL,
              "19b: critical ready failed");
  uint64_t init_stale_gen = g_doms[0].dom_gen + 99ULL;
  uint64_t blk_stale_gen = g_doms[s19_blk].dom_gen + 99ULL;
  uint64_t files_stale_gen = g_doms[s19_files].dom_gen + 99ULL;
  TEST_ASSERT(call_svc_with_gen(0U, init_stale_gen, SYS_DOMAIN_SPAWN_CERT,
                                A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "19b: stale loaded_gen must be denied SYS_DOMAIN_SPAWN_CERT");
  TEST_ASSERT(call_svc_with_gen(0U, init_stale_gen, SYS_FLOOR_OP,
                                A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_READ, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "19b: stale loaded_gen must be denied SYS_FLOOR_OP(READ)");
  TEST_ASSERT(call_svc_with_gen(0U, init_stale_gen, SYS_FLOOR_OP,
                                A64_CAP_FLOOR_SLOT, A64_FLOOR_OP_ADVANCE, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "19b: stale loaded_gen must be denied SYS_FLOOR_OP(ADVANCE)");
  TEST_ASSERT(call_svc_with_gen(s19_blk, blk_stale_gen, SYS_BLK_IO,
                                0ULL, 1ULL, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "19b: stale loaded_gen must be denied SYS_BLK_IO");
  TEST_ASSERT(call_svc_with_gen(s19_files, files_stale_gen, SYS_CAP32_OP,
                                0ULL, 0ULL, 0ULL, 0ULL, NULL) == AOS_ENOSYS,
              "19b: stale loaded_gen must be denied SYS_CAP32_OP");
  TEST_ASSERT(call_svc_with_gen(0U, init_stale_gen, SYS_DOM_IDENT,
                                0ULL, 0ULL, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "19b: stale loaded_gen must be denied SYS_DOM_IDENT");
  TEST_ASSERT(call_svc_with_gen(s19_blk, blk_stale_gen, SYS_SVC_READY,
                                0ULL, 0ULL, 0ULL, 0ULL, NULL) == AOS_ESTALE,
              "19b: stale loaded_gen must return AOS_ESTALE on SYS_SVC_READY");
  TEST_ASSERT(call_svc_with_gen(s19_files, 0ULL, SYS_IPC_SEND_MOVE,
                                A64_DOM_BLK, 0ULL, A64_U_HEAP_LO, A64_IPC_F_MOVE_PAGE, NULL) == AOS_ESTALE,
              "19b: zero loaded_gen must return AOS_ESTALE on SYS_IPC_SEND_MOVE");
  TEST_ASSERT(g_frame_lock.locked == 0U && g_sched_lock.locked == 0U && g_permit_lock.locked == 0U,
              "19c: all kernel spinlocks must be unlocked after stale/valid syscall paths");

  /* ---- Test 20 (W28 H1..H3, M1..M3, L1..L5): real kernel IPC route/reply isolation,
   * blocking SYS_IPC_WAIT vs non-blocking SYS_IPC_RECV, live end-to-end heap page-move
   * + SYS_BLK_IO(READ) sector read, and domain taint sink intersection ---- */
  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == 0, "Test 20: clean boot failed");
  int64_t h20_blk = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_BLK, 0ULL, 0ULL, NULL);
  int64_t h20_files = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, NULL);
  int64_t h20_nic = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h20_blk >= 0LL && h20_files >= 0LL && h20_nic >= 0LL, "Test 20: spawn blk/files/nic failed");
  uint32_t s20_blk = (uint32_t)((uint64_t)h20_blk >> 52);
  uint32_t s20_files = (uint32_t)((uint64_t)h20_files >> 52);
  uint32_t s20_nic = (uint32_t)((uint64_t)h20_nic >> 52);
  uint64_t g20_init = g_doms[0].dom_gen;
  uint64_t g20_blk = g_doms[s20_blk].dom_gen;
  uint64_t g20_files = g_doms[s20_files].dom_gen;
  uint64_t g20_nic1 = g_doms[s20_nic].dom_gen;

  /* H-1 & L-5: Empty SYS_IPC_RECV is non-blocking (blocked_cnt unchanged); SYS_IPC_WAIT takes blocking path */
  uint64_t ipc_x1 = 0xdeadbeefULL;
  uint64_t ipc_x2 = 0xdeadbeefULL;
  uint32_t blk_cnt_before = g_host_ipc_wait_blocked_cnt;
  TEST_ASSERT(call_svc_ex(s20_files, SYS_IPC_RECV, 0ULL, 0ULL, 0ULL, 0ULL, &ipc_x1, &ipc_x2) == AOS_EBUSY &&
              ipc_x1 == 0ULL && ipc_x2 == 0ULL && g_host_ipc_wait_blocked_cnt == blk_cnt_before,
              "L-5: empty SYS_IPC_RECV must return AOS_EBUSY without blocking");
  ipc_x1 = 0xdeadbeefULL;
  TEST_ASSERT(call_svc_ex(s20_files, SYS_IPC_WAIT, 0ULL, 0ULL, 0ULL, 0ULL, &ipc_x1, &ipc_x2) == AOS_EBUSY &&
              ipc_x1 == 0ULL && ipc_x2 == 0ULL && g_host_ipc_wait_blocked_cnt == blk_cnt_before + 1U,
              "H-1/L-5: empty SYS_IPC_WAIT must enter blocking path and return AOS_EBUSY with x1=0");

  /* M-3: loaded_gen == 0 rejected with AOS_ESTALE on message-only send and recv */
  uint64_t req20 = ht_pack_req(HT_OP_FS_READ, 3U, 2U);
  TEST_ASSERT(call_svc_with_gen(0U, 0ULL, SYS_IPC_SEND_MOVE, A64_DOM_FILES, req20, 0ULL, 0ULL, NULL) == AOS_ESTALE &&
              call_svc_with_gen(s20_files, 0ULL, SYS_IPC_RECV, 0ULL, 0ULL, 0ULL, 0ULL, &ipc_x1) == AOS_ESTALE,
              "M-3: loaded_gen == 0 must return AOS_ESTALE on a64_ipc_send_msg / a64_ipc_recv_msg");

  /* M-2 & L-3: Closed-world IPC route matrix denies unauthorized requests & self-send with AOS_EPERM */
  TEST_ASSERT(call_svc(s20_nic, SYS_IPC_SEND_MOVE, A64_DOM_FILES, req20, 0ULL, 0ULL, NULL) == AOS_EPERM &&
              call_svc(s20_nic, SYS_IPC_SEND_MOVE, A64_DOM_BLK, req20, 0ULL, 0ULL, NULL) == AOS_EPERM &&
              call_svc(s20_blk, SYS_IPC_SEND_MOVE, A64_DOM_FILES, req20, 0ULL, 0ULL, NULL) == AOS_EPERM &&
              call_svc(s20_blk, SYS_IPC_SEND_MOVE, A64_DOM_NIC, req20, 0ULL, 0ULL, NULL) == AOS_EPERM &&
              call_svc(s20_files, SYS_IPC_SEND_MOVE, A64_DOM_INIT, req20, 0ULL, 0ULL, NULL) == AOS_EPERM &&
              call_svc(s20_files, SYS_IPC_SEND_MOVE, A64_DOM_FILES, req20, 0ULL, 0ULL, NULL) == AOS_EPERM,
              "M-2/L-3: unauthorized IPC request edges and self-send must return AOS_EPERM");

  /* H-2: Mismatched A64_IPC_F_REPLY vs A64_IPC_MSG_IS_REPLY returns AOS_EINVAL; replies never enter ipc_q */
  uint64_t nic_rep20 = A64_IPC_MSG_IS_REPLY | (uint64_t)HT_OP_NET_UDP_SEND;
  TEST_ASSERT(call_svc(s20_nic, SYS_IPC_SEND_MOVE, A64_DOM_FILES, req20, 0ULL, A64_IPC_F_REPLY, NULL) == AOS_EINVAL &&
              call_svc(0U, SYS_IPC_SEND_MOVE, A64_DOM_FILES, nic_rep20, 0ULL, 0ULL, NULL) == AOS_EINVAL,
              "H-2: reply flag / A64_IPC_MSG_IS_REPLY mismatch must return AOS_EINVAL");
  TEST_ASSERT(call_svc(s20_nic, SYS_IPC_SEND_MOVE, A64_DOM_FILES, nic_rep20, 0ULL, A64_IPC_F_REPLY, NULL) == AOS_OK,
              "H-2: nic -> files reply must succeed into per-sender reply slot");
  TEST_ASSERT(call_svc(s20_files, SYS_IPC_RECV, 0ULL, 0ULL, 0ULL, 0ULL, &ipc_x1) == AOS_EBUSY,
              "H-2: nic reply must NEVER appear in files request queue (prevents infinite ping-pong)");
  TEST_ASSERT(call_svc(s20_files, SYS_IPC_RECV, A64_DOM_NIC, 0ULL, 0ULL, 0ULL, &ipc_x1) == (int64_t)nic_rep20 &&
              A64_IPC_SRC_DOM(ipc_x1) == A64_DOM_NIC && A64_IPC_SRC_GEN(ipc_x1) == g20_nic1,
              "H-2: files reply receive from NIC must return exact reply and (A64_DOM_NIC, g20_nic1)");

  /* Real SYS_IPC_SEND_MOVE from init(2) -> files(3) stamps (A64_DOM_INIT, g20_init) on SYS_IPC_WAIT */
  TEST_ASSERT(call_svc(0U, SYS_IPC_SEND_MOVE, A64_DOM_FILES, req20, 0ULL, 0ULL, NULL) == AOS_OK,
              "L-new-1: message-only SYS_IPC_SEND_MOVE init -> files failed");
  ipc_x1 = 0ULL;
  int64_t got20 = call_svc(s20_files, SYS_IPC_WAIT, 0ULL, 0ULL, 0ULL, 0ULL, &ipc_x1);
  TEST_ASSERT(got20 == (int64_t)req20 &&
              A64_IPC_SRC_DOM(ipc_x1) == A64_DOM_INIT &&
              A64_IPC_SRC_GEN(ipc_x1) == g20_init && g20_init >= 1ULL,
              "L-new-1: SYS_IPC_WAIT must return exact msg and canonical A64_IPC_SRC_PACK(src_dom, src_gen)");

  /* Reap & respawn nic(46): reply from respawned nic stamps new higher src_gen > g20_nic1 */
  a64_spin_lock(&g_sched_lock);
  TEST_ASSERT(cut1_end_locked(s20_nic, g20_nic1) == 1, "L-new-1: cut1_end_locked nic failed");
  a64_spin_unlock(&g_sched_lock);
  g_doms[s20_nic].loaded_cpu_mask = 0ULL;
  TEST_ASSERT(a64_domain_reap_cut2(s20_nic) == 0, "L-new-1: Cut-2 reap nic failed");
  int64_t h20_nic2 = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h20_nic2 >= 0LL, "L-new-1: respawn nic failed");
  uint32_t s20_nic2 = (uint32_t)((uint64_t)h20_nic2 >> 52);
  uint64_t g20_nic2 = g_doms[s20_nic2].dom_gen;
  TEST_ASSERT(g20_nic2 > g20_nic1, "L-new-1: respawned nic dom_gen must strictly advance");
  TEST_ASSERT(call_svc(s20_nic2, SYS_IPC_SEND_MOVE, A64_DOM_FILES, nic_rep20, 0ULL, A64_IPC_F_REPLY, NULL) == AOS_OK,
              "L-new-1: SYS_IPC_SEND_MOVE reply respawned nic -> files failed");
  ipc_x1 = 0ULL;
  int64_t got20_nic = call_svc(s20_files, SYS_IPC_WAIT, A64_DOM_NIC, 0ULL, 0ULL, 0ULL, &ipc_x1);
  TEST_ASSERT(got20_nic == (int64_t)nic_rep20 &&
              A64_IPC_SRC_DOM(ipc_x1) == A64_DOM_NIC &&
              A64_IPC_SRC_GEN(ipc_x1) == g20_nic2,
              "L-new-1: SYS_IPC_WAIT after respawn must stamp new higher src_gen");

  /* H-3 & M-1 (REAL KERNEL END-TO-END, ZERO FAKE HOOKS):
   * Write a valid AOSKBLK1 sector at Region-3 LBA 1030 on disk_slot_a, then execute:
   *   files -> SYS_IPC_SEND_MOVE(MOVE_PAGE, 0x500000) -> blk_drv SYS_IPC_WAIT (maps rx_va)
   *   -> blk_drv SYS_BLK_IO(READ, lba*8, rx_va) -> blk_drv SYS_IPC_SEND_MOVE(REPLY|MOVE_PAGE, rx_va)
   *   -> files SYS_IPC_WAIT(reply_from=BLK, rx_va=0x500000) while an init client request sits in files->ipc_q! */
  const uint32_t live_lba = 1030U; /* obj 2 LBA = A64_REGION3_MIN_LBA + 4 */
  aosk_sec[0x0a] = 0U;
  wr32(aosk_sec, 0x0cU, 512U);
  wr64(aosk_sec, 0x10U, 77ULL);
  wr64(aosk_sec, 0x18U, 77ULL);
  TEST_ASSERT((uint64_t)(live_lba + 1U) * 4096ULL <= disk_sz, "H-3: live_lba must fit inside disk_slot_a");
  memcpy(disk_slot_a + (size_t)live_lba * 4096U, aosk_sec, 4096U);

  uint32_t files_h0_idx = (uint32_t)((A64_U_HEAP_LO - A64_U_LO) >> 12);
  uint64_t files_h0_pa = g_doms[s20_files].l3_pt[files_h0_idx] & 0x0000fffffffff000ULL;
  TEST_ASSERT(files_h0_pa != 0ULL, "H-3: files heap page 0 PA must be non-zero");
  memset((void *)(uintptr_t)A64_PA_TO_KVA(files_h0_pa), 0, 4096U);

  uint64_t blk_read_req = ht_pack_req(0x0400U, 0U, live_lba);
  TEST_ASSERT(call_svc(s20_files, SYS_IPC_SEND_MOVE, A64_DOM_BLK, blk_read_req,
                       A64_U_HEAP_LO, A64_IPC_F_MOVE_PAGE, NULL) == AOS_OK &&
              a64_mmu_classify_page(g_doms[s20_files].l3_pt, A64_U_HEAP_LO) == -2LL,
              "H-3: files -> blk page-move request must tombstone files 0x500000");

  uint64_t blk_rx_x1 = 0ULL, blk_rx_va = 0ULL;
  TEST_ASSERT(call_svc_ex(s20_blk, SYS_IPC_WAIT, 0ULL, 0ULL, 0ULL, 0ULL, &blk_rx_x1, &blk_rx_va) ==
                (int64_t)blk_read_req &&
              A64_IPC_SRC_DOM(blk_rx_x1) == A64_DOM_FILES &&
              A64_IPC_SRC_GEN(blk_rx_x1) == g20_files &&
              blk_rx_va >= A64_U_HEAP_LO && blk_rx_va < A64_U_HEAP_HI &&
              a64_mmu_classify_page(g_doms[s20_blk].l3_pt, blk_rx_va) == 1LL,
              "H-3: blk_drv SYS_IPC_WAIT must map moved page into blk_drv L3 PT and return VA in x2");

  /* Real kernel SYS_BLK_IO(READ) populates the moved page directly from disk_slot_a */
  TEST_ASSERT(call_svc(s20_blk, SYS_BLK_IO, 0ULL, 2ULL, (uint64_t)live_lba * 8ULL, blk_rx_va, NULL) == AOS_OK,
              "H-3: real SYS_BLK_IO(READ) into moved page failed");

  /* Meanwhile init(2) enqueues a client request ahead of files reading blk_drv's reply (M-1) */
  TEST_ASSERT(call_svc(0U, SYS_IPC_SEND_MOVE, A64_DOM_FILES, req20, 0ULL, 0ULL, NULL) == AOS_OK,
              "M-1: concurrent init -> files request enqueue failed");

  /* blk_drv moves the populated page back to files via A64_IPC_F_REPLY | A64_IPC_F_MOVE_PAGE */
  uint64_t blk_rep_ok = A64_IPC_MSG_IS_REPLY | 0x0400ULL | (A64_OUTCOME_COMMITTED << 32);
  TEST_ASSERT(call_svc(s20_blk, SYS_IPC_SEND_MOVE, A64_DOM_FILES, blk_rep_ok,
                       blk_rx_va, A64_IPC_F_REPLY | A64_IPC_F_MOVE_PAGE, NULL) == AOS_OK &&
              a64_mmu_classify_page(g_doms[s20_blk].l3_pt, blk_rx_va) == -2LL,
              "H-3: blk_drv reply page-move back to files failed");

  /* files receives blk_drv's reply (with rx_va_hint = A64_U_HEAP_LO) without dropping init's request! */
  uint64_t f_rx_x1 = 0ULL, f_rx_va = 0ULL;
  TEST_ASSERT(call_svc_ex(s20_files, SYS_IPC_WAIT, A64_DOM_BLK, A64_U_HEAP_LO, 0ULL, 0ULL,
                          &f_rx_x1, &f_rx_va) == (int64_t)blk_rep_ok &&
              A64_IPC_SRC_DOM(f_rx_x1) == A64_DOM_BLK &&
              A64_IPC_SRC_GEN(f_rx_x1) == g20_blk &&
              f_rx_va == A64_U_HEAP_LO &&
              a64_mmu_classify_page(g_doms[s20_files].l3_pt, A64_U_HEAP_LO) == 1LL,
              "H-3/M-1: files reply wait must remap moved page at 0x500000 and authenticate blk_drv");
  const uint8_t *live_sec_kva = (const uint8_t *)(uintptr_t)A64_PA_TO_KVA(files_h0_pa);
  uint32_t live_plen = 0U;
  uint64_t live_fgen = 0ULL, live_bgen = 0ULL;
  TEST_ASSERT(a64_files_aoskblk1_check(live_sec_kva, 4096U, 77ULL, 1U,
                                       &live_plen, &live_fgen, &live_bgen, NULL, NULL) == HT_ERR_OK &&
              live_plen == 512U && live_fgen == 77ULL && live_bgen == 77ULL,
              "H-3: kernel-mapped sector page at files 0x500000 must pass real AOSKBLK1 validation");

  /* Verify init's concurrent request is STILL intact in files->ipc_q (M-1) */
  ipc_x1 = 0ULL;
  TEST_ASSERT(call_svc(s20_files, SYS_IPC_RECV, 0ULL, 0ULL, 0ULL, 0ULL, &ipc_x1) == (int64_t)req20 &&
              A64_IPC_SRC_DOM(ipc_x1) == A64_DOM_INIT && A64_IPC_SRC_GEN(ipc_x1) == g20_init,
              "M-1: concurrent init request must remain intact in files->ipc_q after blk reply");

  /* gen == 0 fails closed with CAP_ERR_PERM (no gen==0 -> 1 fallback) */
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 0ULL, ht_pack_req(HT_OP_FS_WRITE, 3U, 2U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_PERM,
              "L-new-1: src_gen == 0 must fail closed with CAP_ERR_PERM");

  /* L-new-2a: Live block-reply g_fs_io_sec population on OP_FS_READ (non-zero sector validation) */
  uint8_t *host_io_sec = a64_files_io_sec_buf();
  memset(host_io_sec, 0, 4096U);
  g_host_blk_reply_sec = aosk_sec;
  g_host_blk_reply_err = HT_ERR_OK;
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 2ULL, ht_pack_req(HT_OP_FS_READ, 3U, 2U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_OK &&
              host_io_sec[0] == 'A' && host_io_sec[7] == '1',
              "L-new-2a: OP_FS_READ must populate g_fs_io_sec from block-driver reply and validate non-zero sector");
  wr64(aosk_sec, 0x10U, 76ULL);
  wr64(aosk_sec, 0x18U, 76ULL);
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 2ULL, ht_pack_req(HT_OP_FS_READ, 3U, 2U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_AOSK_STALE,
              "L-new-2a: stale block-reply sector in g_fs_io_sec must return CAP_ERR_AOSK_STALE");
  g_host_blk_reply_err = HT_ERR_DEV_FAULT;
  TEST_ASSERT(a64_files_handle_req(A64_DOM_INIT, 2ULL, ht_pack_req(HT_OP_FS_READ, 3U, 2U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_DEV_FAULT,
              "L-new-2a: block-reply CAP_ERR_DEV_FAULT must fail OP_FS_READ cleanly");
  g_host_blk_reply_err = HT_ERR_OK;

  /* L-new-2b: Domain taint sink intersection on OP_NET_UDP_DIAL_SEND */
  TEST_ASSERT(a64_files_get_dom_eff_sinks(A64_DOM_FILES) == 0x03U &&
              a64_files_handle_req(A64_DOM_FILES, 1ULL, ht_pack_req(HT_OP_NET_UDP_SEND, 4433U, 64U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_OK,
              "L-new-2b: untainted FILES (eff_sinks=0x03) must admit OP_NET_UDP_DIAL_SEND");
  wr64(aosk_sec, 0x10U, 20ULL);
  wr64(aosk_sec, 0x18U, 15ULL);
  TEST_ASSERT(a64_files_handle_req(A64_DOM_FILES, 1ULL, ht_pack_req(HT_OP_FS_READ, 3U, 3U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_OK &&
              a64_files_get_dom_eff_sinks(A64_DOM_FILES) == 0x01U,
              "L-new-2b: FILES reading obj 3 (sinks=0x01) must intersect eff_sinks to 0x01");
  TEST_ASSERT(a64_files_handle_req(A64_DOM_FILES, 1ULL, ht_pack_req(HT_OP_NET_UDP_SEND, 4433U, 64U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_RIGHTS,
              "L-new-2b: after reading obj 3 (no net-export bit), OP_NET_UDP_DIAL_SEND must be DENIED CAP_ERR_RIGHTS");
  TEST_ASSERT(a64_files_handle_req(A64_DOM_FILES, 2ULL, ht_pack_req(HT_OP_NET_UDP_SEND, 4433U, 64U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_OK &&
              a64_files_get_dom_eff_sinks(A64_DOM_FILES) == 0x03U,
              "L-new-2b: FILES respawn (gen 2 > 1) must reset eff_sinks to ceiling 0x03 and re-admit UDP export");
  g_host_blk_reply_sec = NULL;
  TEST_ASSERT(g_frame_lock.locked == 0U && g_sched_lock.locked == 0U && g_permit_lock.locked == 0U,
              "Test 20: all kernel spinlocks must be unlocked after IPC/blk/taint tests");

  /* ---- Test 21: Live L3 PTE anti-aliasing on sender reap, stale reply/queue purge,
   * EL1 Region-3 sector bounds & SMP TOCTOU mid-I/O pin/race, and WRITE/CREATE taint-laundering close ---- */
  a64_host_reset_kernel_state();
  g_rel_disk = disk_slot_a;
  g_rel_disk_sz = disk_sz;
  memset(g_floor_disk, 0, sizeof(g_floor_disk));
  make_floor_sector(g_floor_disk + 0U, 1ULL, 1ULL);
  a64_host_set_boot_info(&bi);
  setup_mock_virtio_topology();
  TEST_ASSERT(a64_boot_or_halt() == 0, "Test 21: clean boot failed");
  int64_t h21_blk = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_BLK, 0ULL, 0ULL, NULL);
  int64_t h21_files = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_FILES, 0ULL, 0ULL, NULL);
  int64_t h21_nic1 = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h21_blk >= 0LL && h21_files >= 0LL && h21_nic1 >= 0LL, "Test 21: spawn blk/files/nic failed");
  uint32_t s21_blk = (uint32_t)((uint64_t)h21_blk >> 52);
  uint32_t s21_files = (uint32_t)((uint64_t)h21_files >> 52);
  uint32_t s21_nic1 = (uint32_t)((uint64_t)h21_nic1 >> 52);
  uint64_t g21_nic1 = g_doms[s21_nic1].dom_gen;

  /* 21a: CRITICAL: nic1 moves heap page X to files; files RECEIVES & MAPS X into files->l3_pt;
   * nic1 is reaped -> files's live L3 PTE to X MUST be tombstoned before nic2 respawns onto X! */
  uint32_t h21_l3_idx = (uint32_t)((A64_U_HEAP_LO - A64_U_LO) >> 12);
  uint64_t nic1_pa = g_doms[s21_nic1].l3_pt[h21_l3_idx] & 0x0000fffffffff000ULL;
  TEST_ASSERT(nic1_pa != 0ULL, "21a: nic1 heap page 0 PA must be non-zero");
  memset((void *)(uintptr_t)A64_PA_TO_KVA(nic1_pa), 0xcc, A64_PG_SZ);
  TEST_ASSERT(call_svc(s21_nic1, SYS_IPC_SEND_MOVE, A64_DOM_FILES, A64_IPC_MSG_IS_REPLY | 0x0300ULL,
                       A64_U_HEAP_LO, A64_IPC_F_REPLY | A64_IPC_F_MOVE_PAGE, NULL) == AOS_OK,
              "21a: nic1 -> files reply page-move failed");
  uint64_t rx21_x1 = 0ULL, rx21_va = 0ULL;
  TEST_ASSERT(call_svc_ex(s21_files, SYS_IPC_RECV, A64_DOM_NIC, 0ULL, 0ULL, 0ULL, &rx21_x1, &rx21_va) ==
                (int64_t)(A64_IPC_MSG_IS_REPLY | 0x0300ULL) &&
              rx21_va >= A64_U_HEAP_LO && rx21_va < A64_U_HEAP_HI &&
              a64_mmu_classify_page(g_doms[s21_files].l3_pt, rx21_va) == 1LL,
              "21a: files must map nic1 moved page live into files->l3_pt");
  /* Also leave an unread reply from nic1 in files->ipc_rep_slot[s21_nic1] to verify 21b reap purge */
  TEST_ASSERT(call_svc(s21_nic1, SYS_IPC_SEND_MOVE, A64_DOM_FILES, A64_IPC_MSG_IS_REPLY | 0x0302ULL,
                       0ULL, A64_IPC_F_REPLY, NULL) == AOS_OK &&
              g_doms[s21_files].ipc_rep_valid[s21_nic1] == 1U,
              "21b: unread nic1 reply must sit in files->ipc_rep_slot[s21_nic1]");
  a64_spin_lock(&g_sched_lock);
  TEST_ASSERT(cut1_end_locked(s21_nic1, g21_nic1) == 1, "21a: cut1_end_locked nic1 failed");
  a64_spin_unlock(&g_sched_lock);
  g_doms[s21_nic1].loaded_cpu_mask = 0ULL;
  TEST_ASSERT(a64_domain_reap_cut2(s21_nic1) == 0, "21a: Cut-2 reap nic1 failed");
  TEST_ASSERT(a64_mmu_classify_page(g_doms[s21_files].l3_pt, rx21_va) == -2LL,
              "21a: sender Cut-2 reap MUST tombstone receiver's live L3 PTE pointing into reaped RAM pool");
  TEST_ASSERT(g_doms[s21_files].ipc_rep_valid[s21_nic1] == 0U &&
              call_svc(s21_files, SYS_IPC_RECV, A64_DOM_NIC, 0ULL, 0ULL, 0ULL, &rx21_x1) == AOS_EBUSY,
              "21b: sender Cut-2 reap MUST purge stale reply slot so dead-gen reply is never delivered");

  /* Respawn nic2 onto same RAM pool, fill with 0x5a, confirm zero alias and zero clobber */
  int64_t h21_nic2 = call_svc(0U, SYS_DOMAIN_SPAWN_CERT, A64_CAP_SPAWN_SLOT, A64_DOM_NIC, 0ULL, 0ULL, NULL);
  TEST_ASSERT(h21_nic2 >= 0LL, "21a: respawn nic2 failed");
  uint32_t s21_nic2 = (uint32_t)((uint64_t)h21_nic2 >> 52);
  uint64_t nic2_pa = g_doms[s21_nic2].l3_pt[h21_l3_idx] & 0x0000fffffffff000ULL;
  TEST_ASSERT(nic2_pa == nic1_pa, "21a: respawned nic2 should reuse nic RAM pool page");
  memset((void *)(uintptr_t)A64_PA_TO_KVA(nic2_pa), 0x5a, A64_PG_SZ);
  TEST_ASSERT(a64_mmu_classify_page(g_doms[s21_files].l3_pt, rx21_va) == -2LL,
              "21a: files must STILL have no live mapping to respawned nic2 heap page");

  /* 21b extra: invalid unaddressed reply/non-zero msg and self-reply wait rejected with AOS_EINVAL */
  TEST_ASSERT(call_svc(s21_files, SYS_IPC_SEND_MOVE, 0ULL, 0ULL, A64_U_HEAP_LO,
                       A64_IPC_F_MOVE_PAGE | A64_IPC_F_REPLY, NULL) == AOS_EINVAL &&
              call_svc(s21_files, SYS_IPC_SEND_MOVE, 0ULL, 1ULL, A64_U_HEAP_LO,
                       A64_IPC_F_MOVE_PAGE, NULL) == AOS_EINVAL &&
              call_svc(s21_files, SYS_IPC_RECV, A64_DOM_FILES, 0ULL, 0ULL, 0ULL, NULL) == AOS_EINVAL,
              "21b: invalid unaddressed page-move reply/msg and self-reply wait must return AOS_EINVAL");

  /* 21c: EL1 Region-3 sector bounds, sector overflow, write-buf validation & SMP TOCTOU race */
  TEST_ASSERT(call_svc(s21_blk, SYS_BLK_IO, 0ULL, 2ULL, 0ULL, A64_U_HEAP_LO, NULL) == AOS_EPERM &&
              call_svc(s21_blk, SYS_BLK_IO, 0ULL, 2ULL, 1025ULL * 8ULL, A64_U_HEAP_LO, NULL) == AOS_EPERM &&
              call_svc(s21_blk, SYS_BLK_IO, 0ULL, 2ULL, 2048ULL * 8ULL, A64_U_HEAP_LO, NULL) == AOS_EPERM &&
              call_svc(s21_blk, SYS_BLK_IO, 0ULL, 2ULL, (1ULL << 55), A64_U_HEAP_LO, NULL) == AOS_EPERM &&
              call_svc(s21_blk, SYS_BLK_IO, 0ULL, 2ULL, 1026ULL * 8ULL + 1ULL, A64_U_HEAP_LO, NULL) == AOS_EINVAL &&
              call_svc(s21_blk, SYS_BLK_IO, 0ULL, 3ULL, 0ULL, A64_U_HEAP_LO, NULL) == AOS_EPERM &&
              call_svc(s21_blk, SYS_BLK_IO, 0ULL, 3ULL, 1030ULL * 8ULL, A64_U_HEAP_LO + 16ULL, NULL) == AOS_EINVAL &&
              call_svc(s21_blk, SYS_BLK_IO, 0ULL, 3ULL, 1030ULL * 8ULL, A64_U_STACK_PG_VA, NULL) == AOS_EFAULT,
              "21c: EL1 SYS_BLK_IO must reject out-of-Region-3, overflowed, misaligned sectors and bad write VAs");

  uint64_t blk_h0_pa = g_doms[s21_blk].l3_pt[h21_l3_idx] & 0x0000fffffffff000ULL;
  TEST_ASSERT(blk_h0_pa != 0ULL, "21c: blk heap page 0 PA must be non-zero");
  g_blk_race_slot = s21_blk;
  g_blk_race_va = A64_U_HEAP_LO;
  g_blk_race_pa = blk_h0_pa;
  g_blk_race_saw_inflight = 0U;
  a64_host_virtio_set_sys_blk_hook(hook_blk_toctou_race);
  int64_t rc21_race = call_svc(s21_blk, SYS_BLK_IO, 0ULL, 2ULL, 1030ULL * 8ULL, A64_U_HEAP_LO, NULL);
  a64_host_virtio_set_sys_blk_hook(NULL);
  TEST_ASSERT(rc21_race == AOS_ESTALE && g_blk_race_saw_inflight == 1U &&
              g_doms[s21_blk].move_inflight_cnt == 0U,
              "21c: mid-I/O page-move TOCTOU must observe move_inflight_cnt==1, abort with AOS_ESTALE, and unpin");
  const uint8_t *blk_race_kva = (const uint8_t *)(uintptr_t)A64_PA_TO_KVA(blk_h0_pa);
  uint32_t sentinel_ok = 0U;
  for (uint32_t bi_i = 0U; bi_i < A64_PG_SZ; bi_i++) {
    if (blk_race_kva[bi_i] == 0x77U) {
      sentinel_ok++;
    }
  }
  TEST_ASSERT(sentinel_ok == A64_PG_SZ,
              "21c: aborted TOCTOU SYS_BLK_IO must write ZERO bytes into the concurrently moved physical page");

  /* 21d: CRITICAL: Taint-laundering bypass closed on OP_FS_WRITE / OP_FS_CREATE */
  a64_files_state_init();
  aosk_sec[0x0a] = 1U; /* superblock flag */
  wr32(aosk_sec, 0x0cU, 512U);
  wr64(aosk_sec, 0x10U, 77ULL);
  wr64(aosk_sec, 0x18U, 77ULL);
  TEST_ASSERT(a64_files_handle_req(1U, 1ULL, ht_pack_req(HT_OP_FS_CTL_MOUNT, 0U, 77U),
                                   aosk_sec, 4096U, &f_rep, NULL) == HT_ERR_OK,
              "21d: mount seal failed");
  aosk_sec[0x0a] = 0U;
  wr64(aosk_sec, 0x10U, 20ULL);
  wr64(aosk_sec, 0x18U, 15ULL);
  g_host_blk_reply_sec = aosk_sec;
  g_host_blk_reply_err = HT_ERR_OK;
  /* FILES (ceil=0x03) reads obj 3 (cls=2, sinks=0x01) -> eff_sinks=0x01 */
  TEST_ASSERT(a64_files_handle_req(A64_DOM_FILES, 1ULL, ht_pack_req(HT_OP_FS_READ, 3U, 3U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_OK &&
              a64_files_get_dom_eff_sinks(A64_DOM_FILES) == 0x01U,
              "21d: FILES read obj 3 must intersect eff_sinks to 0x01");
  /* Attempting to launder into obj 1 (space=2 PHOTOS, cls=2, sinks=0x03 > eff_sinks=0x01) MUST FAIL */
  TEST_ASSERT(a64_files_handle_req(A64_DOM_FILES, 1ULL, ht_pack_req(HT_OP_FS_WRITE, 2U, 1U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_RIGHTS &&
              a64_files_handle_req(A64_DOM_FILES, 1ULL, ht_pack_req(0x0102U /* CREATE */, 2U, 1U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_RIGHTS,
              "21d: tainted FILES (eff_sinks=0x01) MUST be denied WRITE/CREATE into wider-sink obj 1 (sinks=0x03)");
  /* Writing into obj 3 (cls=2, sinks=0x01 <= eff_sinks=0x01) remains admitted */
  TEST_ASSERT(a64_files_handle_req(A64_DOM_FILES, 1ULL, ht_pack_req(HT_OP_FS_WRITE, 3U, 3U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_OK,
              "21d: tainted FILES write to same-sink obj 3 must remain admitted");
  /* src_dom == 0 must fail closed immediately with CAP_ERR_PERM */
  TEST_ASSERT(a64_files_handle_req(0U, 1ULL, ht_pack_req(HT_OP_FS_READ, 3U, 3U),
                                   NULL, 0U, &f_rep, &f_sinks) == HT_ERR_PERM,
              "21d: src_dom == 0 must fail closed with CAP_ERR_PERM");
  g_host_blk_reply_sec = NULL;
  TEST_ASSERT(g_frame_lock.locked == 0U && g_sched_lock.locked == 0U && g_permit_lock.locked == 0U,
              "Test 21: all kernel spinlocks must be unlocked after IPC/TOCTOU/taint regression tests");

  free(disk_failover);
  free(disk_tamper_merkle);
  free(disk_slot_b);
  free(disk_slot_a);
  free(kelf);
  printf("PASS A64 Tier-2 host unit harness (%u assertions): real CAPSTONE-A64-V1 disk + 4 real EL0 ELFs, "
         "C-PQ1 ML-DSA-65 + cap_hybrid_sig_count (L3 ordinals) + NEG-13 + M3 (-14/-15/-17/skip), "
         "Section 2.2 IFC + AOSKBLK1 (L2 flags/bgen/R9-01(b)) + live a64_files_handle_req (H1/M1/M2), "
         "AOSFLR1 (dual/CRC/NEG-3b-512B/4-state-CAS/TOCTOU/INDETERMINATE/L4-post-flush), Stage-1 Slot A + Slot B failover, "
         "H1 cap/caller auth, C2 owner_slot+dom_id+dom_gen, M1/M2 IPC heap move + reap-clear, L-8a/L1 EL1 fatal fault, "
         "H2 dup-EEXIST + Cut-2 reap, H3 quarantine, M-R2-1 topology/DMA quarantine, tamper rejections\n",
         g_assert_cnt);
  return 0;
}
