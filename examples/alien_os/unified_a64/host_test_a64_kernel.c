/* examples/alien_os/unified_a64/host_test_a64_kernel.c -- Executed host unit harness for
 * CAPSTONE-A64-V1 Tier-2 kernel_a64.c + mmu_a64.c + virtio_mmio_a64.c + gicv3_a64.c linked
 * directly against the real compiled Typed Alien-S leaves (x64_leaves.o + x64_hal_leaves.o). */
#include "unified_a64.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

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

void a64_idle_el1_trampoline(void) {}

#define TEST_ASSERT(cond, msg) do { \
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
static int      g_rel_inject_timeout = 0;
static int      g_swap_disks = 0;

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
      if (g_floor_write_cnt > g_floor_flush_cnt) {
        g_floor_write_before_flush++;
      }
      g_floor_flush_cnt++;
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

static int64_t call_svc(uint32_t caller_slot, uint64_t nr, uint64_t a0, uint64_t a1,
                        uint64_t a2, uint64_t a3, uint64_t *out_x1) {
  g_percpu[0].loaded_slot = caller_slot;
  g_percpu[0].loaded_gen = (caller_slot < ST_ND) ? g_doms[caller_slot].dom_gen : 0ULL;
  if (caller_slot < ST_ND && g_doms[caller_slot].d_state == DS_RUNNABLE) {
    g_doms[caller_slot].d_state = DS_RUNNING;
    g_doms[caller_slot].loaded_cpu_mask |= 1ULL;
  }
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
  return (int64_t)tf.x[0];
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
  if (argc < 3) {
    fprintf(stderr, "Usage: %s <packed_a64_disk.img> <kernel_a64.elf>\n", argv[0]);
    return 2;
  }
  size_t disk_sz = 0U, kelf_sz = 0U;
  uint8_t *disk_slot_a = read_whole_file(argv[1], &disk_sz);
  uint8_t *kelf = read_whole_file(argv[2], &kelf_sz);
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

  free(disk_slot_b);
  free(disk_slot_a);
  free(kelf);
  printf("PASS A64 Tier-2 host unit harness: AOSFLR1 (dual/CRC/NEG-3b-512B/flush-before-commit), "
         "Stage-1 Slot A + Slot B, H1 cap/caller auth, H2 dup-EEXIST + Cut-2 reap, H3 quarantine, "
         "M-R2-1 topology fail-closed (0 domains) + probe timeout/reset Stage-1 DMA quarantine\n");
  return 0;
}
