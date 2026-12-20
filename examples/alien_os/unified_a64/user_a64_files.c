/* examples/alien_os/unified_a64/user_a64_files.c -- Freestanding EM_AARCH64 EL0 files service (DOM_FILES=3).
 * Enforces fail-closed AlienFS space/path/caller policy (AOSP1) over blk_drv IPC + SYS_CAP32_OP SpaceEpoch
 * guards, Files-owned per-object IFC metadata & per-domain (dom_id, dom_gen) HWM/sink policy,
 * privileged store-fence & mount-seal control ops, AOSKBLK1 encrypted sector framing (with R9-01(b)
 * fresh-pointer vs retained-block semantics), and AOSN1-A64 connected-UDP export admission to nic_drv (46). */
#include "user_a64_rt.h"

#define FILES_SPACE_SYSTEM   1U
#define FILES_SPACE_PHOTOS   2U
#define FILES_SPACE_LOGS     3U
#define FILES_MAX_PATH_LEN   128U
#define FILES_MAX_UDP_LEN    1400U
#define FILES_EXPORT_PORT_A  4433U
#define FILES_EXPORT_PORT_B  5514U
#define FILES_SINK_NET_EXP   0x02U

typedef struct {
  uint32_t valid;
  uint32_t space_id;
  uint32_t conf_cls;
  uint32_t sinks_mask;
  uint32_t lba;
  uint32_t is_fresh_ptr;
} a64_files_obj_meta_t;

/* Pure AlienFS path validator: rejects empty, > 128 B, leading/trailing '/', "//",
 * '.' or '..' components, and non-printable/control ASCII bytes. */
int a64_files_path_valid(const uint8_t *path, uint32_t len) {
  if (path == NULL || len == 0U || len > FILES_MAX_PATH_LEN) {
    return 0;
  }
  if (path[0] == '/' || path[len - 1U] == '/') {
    return 0;
  }
  uint32_t seg_start = 0U;
  for (uint32_t i = 0U; i <= len; i++) {
    if (i == len || path[i] == '/') {
      uint32_t slen = i - seg_start;
      if (slen == 0U) {
        return 0;
      }
      if (slen == 1U && path[seg_start] == '.') {
        return 0;
      }
      if (slen == 2U && path[seg_start] == '.' && path[seg_start + 1U] == '.') {
        return 0;
      }
      seg_start = i + 1U;
    } else {
      uint8_t ch = path[i];
      if (ch < 0x20U || ch >= 0x7fU || ch == '\\') {
        return 0;
      }
    }
  }
  return 1;
}

/* Pure AOSP1 space/caller/opcode admission check.
 * Space 1 (system) is strictly RO; drivers (blk=40, nic=46) hold ZERO FS grants. */
uint32_t a64_files_space_op_admit(uint32_t src_dom, uint32_t space_id, uint16_t op) {
  if (src_dom == A64_DOM_BLK || src_dom == A64_DOM_NIC) {
    return CAP_ERR_PERM;
  }
  if (src_dom != A64_DOM_INIT && src_dom != A64_DOM_FILES) {
    return CAP_ERR_PERM;
  }
  if (space_id < FILES_SPACE_SYSTEM || space_id > FILES_SPACE_LOGS) {
    return CAP_ERR_ARG;
  }
  int is_mut = (op == OP_FS_CREATE || op == OP_FS_WRITE) ? 1 : 0;
  int is_ro = (op == OP_FS_STAT || op == OP_FS_READ || op == OP_FS_LIST) ? 1 : 0;
  if (!is_mut && !is_ro) {
    return CAP_ERR_NOSYS;
  }
  if (space_id == FILES_SPACE_SYSTEM && is_mut) {
    return CAP_ERR_RO;
  }
  /* init(2) is granted Space 3 (alienpic_logs) operations only per signed AOSP1. */
  if (src_dom == A64_DOM_INIT && space_id != FILES_SPACE_LOGS) {
    return CAP_ERR_PERM;
  }
  return CAP_ERR_OK;
}

/* Pure AOSN1-A64 direct connected-UDP export policy check for files(3).
 * Rejects loopback (127/8), unspecified (0/8), link-local (169.254/16), multicast (224/4),
 * broadcast/reserved (240/4), unpinned ports, and zero/oversized payloads (> 1400 B). */
uint32_t a64_files_udp_export_admit(uint32_t src_dom, uint32_t dst_ipv4_be,
                                    uint16_t dst_port, uint32_t payload_len) {
  if (src_dom != A64_DOM_INIT && src_dom != A64_DOM_FILES) {
    return CAP_ERR_PERM;
  }
  if (payload_len == 0U || payload_len > FILES_MAX_UDP_LEN) {
    return CAP_ERR_SIZE;
  }
  if (dst_port != FILES_EXPORT_PORT_A && dst_port != FILES_EXPORT_PORT_B) {
    return CAP_ERR_PERM;
  }
  uint32_t b0 = (dst_ipv4_be >> 24) & 0xffU;
  uint32_t b1 = (dst_ipv4_be >> 16) & 0xffU;
  uint32_t b3 = dst_ipv4_be & 0xffU;
  if (b0 == 0U || b0 == 127U || b0 >= 224U || b3 == 0U || b3 == 255U) {
    return CAP_ERR_PERM;
  }
  if (b0 == 169U && b1 == 254U) {
    return CAP_ERR_PERM;
  }
  return CAP_ERR_OK;
}

/* Pure Section 2.2 IFC admission check for files(3) client operations:
 * enforces confidentiality class bounds (0..3), sink mask bounds (0..63), store-fence & bitmap
 * readiness gating (-> CAP_ERR_STATE), sink-subset confinement (req_sinks <= dom_sinks_ceil ->
 * CAP_ERR_RIGHTS), write-down prohibition on CREATE/WRITE (conf_cls < dom_hwm -> CAP_ERR_PERM),
 * and monotone HWM taint folding on READ (out_hwm = max(dom_hwm, conf_cls)). */
uint32_t a64_files_ifc_admit(uint16_t op, uint32_t conf_cls, uint32_t dom_hwm,
                             uint32_t dom_sinks_ceil, uint32_t req_sinks,
                             uint32_t store_fenced, uint32_t bitmap_ready,
                             uint32_t *out_hwm, uint32_t *out_sinks) {
  int is_mut = (op == OP_FS_CREATE || op == OP_FS_WRITE) ? 1 : 0;
  int is_ro = (op == OP_FS_STAT || op == OP_FS_READ || op == OP_FS_LIST) ? 1 : 0;
  if (!is_mut && !is_ro) {
    return CAP_ERR_NOSYS;
  }
  if (conf_cls > A64_IFC_MAX_CLS || dom_hwm > A64_IFC_MAX_CLS ||
      dom_sinks_ceil > A64_IFC_MAX_SINKS || req_sinks > A64_IFC_MAX_SINKS) {
    return CAP_ERR_ARG;
  }
  if (store_fenced != 0U || bitmap_ready == 0U) {
    return CAP_ERR_STATE;
  }
  if ((req_sinks & ~dom_sinks_ceil) != 0U) {
    return CAP_ERR_RIGHTS;
  }
  if (is_mut && conf_cls < dom_hwm) {
    return CAP_ERR_PERM;
  }
  uint32_t next_hwm = dom_hwm;
  if (op == OP_FS_READ && conf_cls > next_hwm) {
    next_hwm = conf_cls;
  }
  if (out_hwm != NULL) {
    *out_hwm = next_hwm;
  }
  if (out_sinks != NULL) {
    *out_sinks = req_sinks & dom_sinks_ceil;
  }
  return CAP_ERR_OK;
}

/* Pure AOSKBLK1 encrypted 4 KiB sector header framing validator (Section 2.2 / V2.1 / R9-01(b)):
 * enforces magic == "AOSKBLK1", version == 0x0001, flags reserved bits == 0, AAD tag == "AAD1",
 * reserved == 0, plen <= 4032, fgen < 2^48, bgen < 2^48, bseq < 2^24, wctr < 2^24,
 * and distinguishes current fresh-pointer sector (require_exact_fresh == 1 -> fgen == active_fresh_gen
 * && bgen <= active_fresh_gen) from retained immutable block (require_exact_fresh == 0 ->
 * fgen <= active_fresh_gen && bgen <= active_fresh_gen && bgen <= fgen). */
uint32_t a64_files_aoskblk1_check(const uint8_t *sec, uint32_t sec_len,
                                  uint64_t active_fresh_gen,
                                  uint32_t require_exact_fresh,
                                  uint32_t *out_plen, uint64_t *out_fgen,
                                  uint64_t *out_bgen,
                                  uint32_t *out_bseq, uint32_t *out_wctr) {
  static const uint8_t want_magic[8] = {'A', 'O', 'S', 'K', 'B', 'L', 'K', '1'};
  static const uint8_t want_aad[4] = {'A', 'A', 'D', '1'};
  if (sec == NULL || active_fresh_gen >= A64_AOSKBLK1_MAX_FGEN || require_exact_fresh > 1U) {
    return CAP_ERR_ARG;
  }
  if (sec_len != A64_AOSKBLK1_SECTOR_BYTES) {
    return CAP_ERR_SIZE;
  }
  if (!u_memeq(sec, want_magic, 8U)) {
    return CAP_ERR_CORRUPT;
  }
  if (u_rd16_le(sec, 0x08U) != A64_AOSKBLK1_VERSION) {
    return CAP_ERR_CORRUPT;
  }
  uint16_t flags = u_rd16_le(sec, 0x0aU);
  if ((flags & ~A64_AOSKBLK1_FLAGS_MASK) != 0U) {
    return CAP_ERR_CORRUPT;
  }
  if (!u_memeq(sec + 0x28U, want_aad, 4U) || u_rd32_le(sec, 0x2cU) != 0U) {
    return CAP_ERR_CORRUPT;
  }
  uint32_t plen = u_rd32_le(sec, 0x0cU);
  uint64_t fgen = u_rd64_le(sec, 0x10U);
  uint64_t bgen = u_rd64_le(sec, 0x18U);
  uint32_t bseq = u_rd32_le(sec, 0x20U);
  uint32_t wctr = u_rd32_le(sec, 0x24U);
  if (plen > A64_AOSKBLK1_MAX_PLEN) {
    return CAP_ERR_SIZE;
  }
  if (fgen >= A64_AOSKBLK1_MAX_FGEN || bgen >= A64_AOSKBLK1_MAX_FGEN ||
      bseq >= A64_AOSKBLK1_MAX_BSEQ || wctr >= A64_AOSKBLK1_MAX_WCTR) {
    return CAP_ERR_LIMIT;
  }
  if (require_exact_fresh != 0U) {
    if (fgen != active_fresh_gen || bgen > active_fresh_gen) {
      return CAP_ERR_AOSK_STALE;
    }
  } else {
    if (fgen > active_fresh_gen || bgen > active_fresh_gen || bgen > fgen) {
      return CAP_ERR_AOSK_STALE;
    }
  }
  if (out_plen != NULL) {
    *out_plen = plen;
  }
  if (out_fgen != NULL) {
    *out_fgen = fgen;
  }
  if (out_bgen != NULL) {
    *out_bgen = bgen;
  }
  if (out_bseq != NULL) {
    *out_bseq = bseq;
  }
  if (out_wctr != NULL) {
    *out_wctr = wctr;
  }
  return CAP_ERR_OK;
}

/* ---- Files-owned live metadata, per-domain (dom_id, dom_gen) IFC policy & store-fence state ---- */
static uint64_t g_fs_req_ok __attribute__((used)) = 0ULL;
static uint64_t g_fs_req_deny __attribute__((used)) = 0ULL;
static uint32_t g_fs_mounted = 0U;
static uint32_t g_fs_store_fenced = 1U;
static uint64_t g_fs_active_fresh_gen = 0ULL;
static a64_files_obj_meta_t g_fs_objs[A64_FILES_MAX_OBJS];
static uint32_t g_fs_dom_hwm[A64_FILES_MAX_DOMS];
static uint64_t g_fs_dom_gen[A64_FILES_MAX_DOMS];
static uint32_t g_fs_dom_sinks_ceil[A64_FILES_MAX_DOMS];
static uint32_t g_fs_dom_eff_sinks[A64_FILES_MAX_DOMS];
static uint32_t g_fs_dom_last_sinks[A64_FILES_MAX_DOMS];
static uint32_t g_fs_io_sec_mapped = 1U;
#ifdef A64_USER_UNIT_TEST
static uint8_t  g_fs_io_sec_backing[A64_AOSKBLK1_SECTOR_BYTES] __attribute__((aligned(4096)));
static inline uint8_t *files_io_sec_ptr(void) {
  return g_fs_io_sec_backing;
}
#else
/* On bare-metal EL0, the 4 KiB sector I/O page lives in the kernel-mapped EL0 heap window
 * [A64_U_HEAP_LO, A64_U_HEAP_HI) so SYS_IPC_SEND_MOVE(A64_IPC_F_MOVE_PAGE) moves it cleanly. */
static inline uint8_t *files_io_sec_ptr(void) {
  return (uint8_t *)(uintptr_t)A64_U_HEAP_LO;
}
#endif

static void files_seed_obj(uint32_t obj_id, uint32_t space_id, uint32_t conf_cls,
                           uint32_t sinks_mask, uint32_t lba, uint32_t is_fresh_ptr) {
  if (obj_id >= A64_FILES_MAX_OBJS) {
    return;
  }
  g_fs_objs[obj_id].valid = 1U;
  g_fs_objs[obj_id].space_id = space_id;
  g_fs_objs[obj_id].conf_cls = conf_cls;
  g_fs_objs[obj_id].sinks_mask = sinks_mask;
  g_fs_objs[obj_id].lba = lba;
  g_fs_objs[obj_id].is_fresh_ptr = is_fresh_ptr;
}

/* Initializes Files-owned boot object descriptors, per-domain sink ceilings, and fail-closed
 * initial fenced/unmounted state. */
void a64_files_state_init(void) {
  g_fs_req_ok = 0ULL;
  g_fs_req_deny = 0ULL;
  g_fs_mounted = 0U;
  g_fs_store_fenced = 1U;
  g_fs_active_fresh_gen = 0ULL;
  u_memset(g_fs_objs, 0, sizeof(g_fs_objs));
  u_memset(g_fs_dom_hwm, 0, sizeof(g_fs_dom_hwm));
  u_memset(g_fs_dom_gen, 0, sizeof(g_fs_dom_gen));
  u_memset(g_fs_dom_sinks_ceil, 0, sizeof(g_fs_dom_sinks_ceil));
  u_memset(g_fs_dom_eff_sinks, 0, sizeof(g_fs_dom_eff_sinks));
  u_memset(g_fs_dom_last_sinks, 0, sizeof(g_fs_dom_last_sinks));
  g_fs_io_sec_mapped = 1U;
  u_memset(files_io_sec_ptr(), 0, A64_AOSKBLK1_SECTOR_BYTES);

  /* Fixed boot object descriptors (strictly Files-owned; never supplied by client requests). */
  files_seed_obj(0U, FILES_SPACE_SYSTEM, 0U, 0x01U, A64_REGION3_MIN_LBA + 2U, 1U);
  files_seed_obj(1U, FILES_SPACE_PHOTOS, 2U, 0x03U, A64_REGION3_MIN_LBA + 3U, 0U);
  files_seed_obj(2U, FILES_SPACE_LOGS,   0U, 0x01U, A64_REGION3_MIN_LBA + 4U, 1U);
  files_seed_obj(3U, FILES_SPACE_LOGS,   2U, 0x01U, A64_REGION3_MIN_LBA + 5U, 0U);
  files_seed_obj(4U, FILES_SPACE_LOGS,   3U, 0x05U, A64_REGION3_MIN_LBA + 6U, 1U);
  files_seed_obj(5U, FILES_SPACE_PHOTOS, 3U, 0x07U, A64_REGION3_MIN_LBA + 7U, 1U);

  /* Per-domain sink ceilings (fail-closed 0 for all other domains; never hardcoded 63). */
  g_fs_dom_sinks_ceil[A64_DOM_INIT]  = 0x01U;
  g_fs_dom_sinks_ceil[A64_DOM_FILES] = 0x03U;
  g_fs_dom_eff_sinks[A64_DOM_INIT]   = g_fs_dom_sinks_ceil[A64_DOM_INIT];
  g_fs_dom_eff_sinks[A64_DOM_FILES]  = g_fs_dom_sinks_ceil[A64_DOM_FILES];
}

uint32_t a64_files_get_dom_hwm(uint32_t dom_id) {
  return (dom_id < A64_FILES_MAX_DOMS) ? g_fs_dom_hwm[dom_id] : 0U;
}

uint32_t a64_files_get_dom_eff_sinks(uint32_t dom_id) {
  return (dom_id < A64_FILES_MAX_DOMS) ? g_fs_dom_eff_sinks[dom_id] : 0U;
}

uint32_t a64_files_get_dom_last_sinks(uint32_t dom_id) {
  return (dom_id < A64_FILES_MAX_DOMS) ? g_fs_dom_last_sinks[dom_id] : 0U;
}

uint8_t *a64_files_io_sec_buf(void) {
  return files_io_sec_ptr();
}

uint32_t a64_files_get_io_sec_mapped(void) {
  return g_fs_io_sec_mapped;
}

uint32_t a64_files_get_store_fenced(void) {
  return g_fs_store_fenced;
}

uint32_t a64_files_get_mounted(void) {
  return g_fs_mounted;
}

static int files_blk_roundtrip_sec(uint16_t blk_op, uint32_t lba, uint8_t *io_buf, uint32_t io_len) {
  uint64_t win_va = 0ULL;
  uint64_t send_flags = 0ULL;
  int use_page_move = (blk_op == OP_BLK_READ_4K && io_buf != NULL &&
                       io_len == A64_AOSKBLK1_SECTOR_BYTES) ? 1 : 0;
  if (use_page_move) {
    if (g_fs_io_sec_mapped == 0U) {
      return -1;
    }
    u_memset(io_buf, 0, io_len);
    win_va = (uint64_t)(uintptr_t)io_buf;
    send_flags = A64_IPC_F_MOVE_PAGE;
  }
  uint64_t req = a64_ipc_pack_req(blk_op, 0U, lba);
  if (u_sys_ipc_send_move(A64_DOM_BLK, req, win_va, send_flags) != A64_OK) {
    return -1;
  }
  if (use_page_move) {
    g_fs_io_sec_mapped = 0U;
  }
  uint64_t src_word = 0ULL;
  uint64_t rx_page_va = 0ULL;
  int64_t rep = A64_EBUSY;
  for (uint32_t tries = 0U; tries < 1024U; tries++) {
    src_word = 0ULL;
    rx_page_va = 0ULL;
    rep = u_sys_ipc_wait_reply(A64_DOM_BLK, win_va, &src_word, &rx_page_va);
    if (rep != A64_EBUSY) {
      break;
    }
    u_cpu_yield();
  }
  if (rep < 0LL) {
    return -1;
  }
  if (use_page_move) {
    if (rx_page_va == win_va) {
      g_fs_io_sec_mapped = 1U;
    } else if (rx_page_va != 0ULL) {
      (void)u_sys_ipc_send_move(0ULL, 0ULL, rx_page_va, A64_IPC_F_MOVE_PAGE);
    }
  } else if (rx_page_va != 0ULL) {
    (void)u_sys_ipc_send_move(0ULL, 0ULL, rx_page_va, A64_IPC_F_MOVE_PAGE);
  }
  if (src_word == 0ULL || A64_IPC_SRC_DOM(src_word) != A64_DOM_BLK ||
      A64_IPC_SRC_GEN(src_word) == 0ULL) {
    return -1;
  }
  uint64_t urep = (uint64_t)rep;
  if ((urep & A64_IPC_MSG_IS_REPLY) == 0ULL || a64_ipc_msg_op(urep) != blk_op ||
      a64_ipc_rep_err(urep) != CAP_ERR_OK) {
    return -1;
  }
  if (use_page_move && rx_page_va != win_va) {
    return -1;
  }
  return 0;
}

static int files_blk_roundtrip(uint16_t blk_op, uint32_t lba) {
  return files_blk_roundtrip_sec(blk_op, lba, NULL, 0U);
}

static uint32_t files_finish_reply(uint16_t op, uint32_t err, uint32_t outcome,
                                   uint32_t val24, uint64_t *out_rep) {
  if (err == CAP_ERR_OK) {
    g_fs_req_ok++;
  } else {
    g_fs_req_deny++;
  }
  (void)g_fs_req_ok;
  (void)g_fs_req_deny;
  if (out_rep != NULL) {
    *out_rep = a64_ipc_pack_rep(op, (uint16_t)err, outcome, val24);
  }
  return err;
}

/* Handles privileged KERNEL control operations (object metadata, domain sink policy,
 * mount-seal AOSKBLK1 superblock validation, and store-fence latch/clear). */
static uint32_t files_handle_ctl(uint32_t src_dom, uint16_t op, uint16_t aux, uint32_t arg,
                                 const uint8_t *sec_opt, uint32_t sec_len, uint64_t *out_rep) {
  if (src_dom != A64_DOM_KERNEL) {
    return files_finish_reply(op, CAP_ERR_PERM, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
  }
  if (op == OP_FS_CTL_SET_OBJ_META) {
    uint32_t obj_id = (uint32_t)(aux & 0xffU);
    uint32_t space_id = (uint32_t)((aux >> 8) & 0xffU);
    uint32_t conf_cls = arg & 0x3U;
    uint32_t sinks_mask = (arg >> 2) & A64_IFC_MAX_SINKS;
    uint32_t is_fresh = (arg >> 8) & 1U;
    uint32_t lba_off = (arg >> 12) & 0x3ffU;
    uint32_t target_lba = A64_REGION3_MIN_LBA + 2U + lba_off;
    if (obj_id >= A64_FILES_MAX_OBJS || space_id < FILES_SPACE_SYSTEM ||
        space_id > FILES_SPACE_LOGS || target_lba >= A64_REGION3_MAX_LBA) {
      return files_finish_reply(op, CAP_ERR_ARG, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
    }
    files_seed_obj(obj_id, space_id, conf_cls, sinks_mask, target_lba, is_fresh);
    return files_finish_reply(op, CAP_ERR_OK, A64_OUTCOME_COMMITTED, obj_id, out_rep);
  }
  if (op == OP_FS_CTL_SET_DOM_POLICY) {
    uint32_t target_dom = (uint32_t)aux;
    if (target_dom == 0U || target_dom >= A64_FILES_MAX_DOMS || arg > A64_IFC_MAX_SINKS) {
      return files_finish_reply(op, CAP_ERR_ARG, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
    }
    g_fs_dom_sinks_ceil[target_dom] = arg;
    if (g_fs_dom_gen[target_dom] == 0ULL) {
      g_fs_dom_eff_sinks[target_dom] = arg;
    } else {
      g_fs_dom_eff_sinks[target_dom] &= arg;
    }
    return files_finish_reply(op, CAP_ERR_OK, A64_OUTCOME_COMMITTED, arg, out_rep);
  }
  if (op == OP_FS_CTL_MOUNT_SEAL) {
    uint64_t expected_fgen = (uint64_t)arg;
    uint64_t fgen = 0ULL;
    uint32_t err = a64_files_aoskblk1_check(sec_opt, sec_len, expected_fgen, 1U,
                                            NULL, &fgen, NULL, NULL, NULL);
    if (err != CAP_ERR_OK) {
      return files_finish_reply(op, err, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
    }
    if ((u_rd16_le(sec_opt, 0x0aU) & A64_AOSKBLK1_FLAG_SUPERBLOCK) == 0U) {
      return files_finish_reply(op, CAP_ERR_CORRUPT, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
    }
    g_fs_active_fresh_gen = fgen;
    g_fs_mounted = 1U;
    g_fs_store_fenced = 0U;
    return files_finish_reply(op, CAP_ERR_OK, A64_OUTCOME_COMMITTED, (uint32_t)(fgen & 0xffffffULL), out_rep);
  }
  if (op == OP_FS_CTL_STORE_FENCE) {
    if (arg == 1U) {
      g_fs_store_fenced = 1U;
      return files_finish_reply(op, CAP_ERR_OK, A64_OUTCOME_COMMITTED, 1U, out_rep);
    }
    if (arg == 0U) {
      if (g_fs_mounted == 0U) {
        return files_finish_reply(op, CAP_ERR_STATE, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
      }
      g_fs_store_fenced = 0U;
      return files_finish_reply(op, CAP_ERR_OK, A64_OUTCOME_COMMITTED, 0U, out_rep);
    }
    return files_finish_reply(op, CAP_ERR_ARG, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
  }
  return files_finish_reply(op, CAP_ERR_NOSYS, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
}

/* Live Files IPC request dispatcher called directly by main() and unit/host harnesses.
 * Resolves IFC labels strictly from Files-owned object metadata and per-domain policy tables,
 * tracks per-domain HWM & effective sink mask by kernel-authenticated (src_dom, src_gen) with
 * automatic respawn reset, enforces store-fence & mount-seal gating, and validates the live
 * block-driver-populated heap sector page (files_io_sec_ptr()) on OP_FS_READ.
 * Invariant (L-4): under CAPSTONE-A64-V1 signed AOSP1/AOSN1-A64 policy, files(3) is the sole
 * domain holding FILES_SINK_NET_EXP (0x02) and mediates all storage/network IPC (init=0x01,
 * blk/nic=0x00), so per-domain sink intersection closes cross-domain net-export taint laundering. */
uint32_t a64_files_handle_req(uint32_t src_dom, uint64_t src_gen, uint64_t msg,
                              const uint8_t *sec_opt, uint32_t sec_len,
                              uint64_t *out_rep, uint32_t *out_sinks) {
  uint16_t op = a64_ipc_msg_op(msg);
  uint16_t aux = a64_ipc_msg_aux16(msg);
  uint32_t arg = a64_ipc_msg_arg30(msg);
  if (out_sinks != NULL) {
    *out_sinks = 0U;
  }
  if ((msg & A64_IPC_MSG_IS_REPLY) != 0ULL || src_dom == 0U || src_dom >= A64_FILES_MAX_DOMS ||
      src_gen == 0ULL || src_gen > ((1ULL << 52) - 1ULL)) {
    return files_finish_reply(op, CAP_ERR_PERM, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
  }

  /* 1. Privileged KERNEL control operations. */
  if (op == OP_FS_CTL_SET_OBJ_META || op == OP_FS_CTL_SET_DOM_POLICY ||
      op == OP_FS_CTL_STORE_FENCE  || op == OP_FS_CTL_MOUNT_SEAL) {
    return files_handle_ctl(src_dom, op, aux, arg, sec_opt, sec_len, out_rep);
  }

  /* 2. Per-domain (dom_id, dom_gen) HWM & effective-sink sync: reject stale gen, reset on respawn. */
  if (g_fs_dom_gen[src_dom] == 0ULL || src_gen > g_fs_dom_gen[src_dom]) {
    g_fs_dom_gen[src_dom] = src_gen;
    g_fs_dom_hwm[src_dom] = 0U;
    g_fs_dom_eff_sinks[src_dom] = g_fs_dom_sinks_ceil[src_dom];
    g_fs_dom_last_sinks[src_dom] = 0U;
  } else if (src_gen < g_fs_dom_gen[src_dom]) {
    return files_finish_reply(op, CAP_ERR_STALE, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
  }

  /* 3. Connected-UDP export path (AOSN1-A64), gated on effective accumulated domain sinks. */
  if (op == OP_NET_UDP_DIAL_SEND) {
    uint32_t err = a64_files_udp_export_admit(src_dom, 0x0a000202U, aux, arg);
    if (err == CAP_ERR_OK && (g_fs_mounted == 0U || g_fs_store_fenced != 0U)) {
      err = CAP_ERR_STATE;
    }
    if (err == CAP_ERR_OK &&
        ((g_fs_dom_sinks_ceil[src_dom] & FILES_SINK_NET_EXP) == 0U ||
         (g_fs_dom_eff_sinks[src_dom] & FILES_SINK_NET_EXP) == 0U)) {
      err = CAP_ERR_RIGHTS;
    }
    if (err != CAP_ERR_OK) {
      return files_finish_reply(op, err, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
    }
    int64_t fw = u_sys_ipc_send_move(A64_DOM_NIC, a64_ipc_pack_req(OP_NET_UDP_DIAL_SEND, aux, arg), 0ULL, 0ULL);
    if (fw != A64_OK) {
      return files_finish_reply(op, CAP_ERR_DEV_FAULT, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
    }
    g_fs_dom_last_sinks[src_dom] = FILES_SINK_NET_EXP;
    if (out_sinks != NULL) {
      *out_sinks = FILES_SINK_NET_EXP;
    }
    return files_finish_reply(op, CAP_ERR_OK, A64_OUTCOME_COMMITTED, FILES_SINK_NET_EXP, out_rep);
  }

  /* 4. Filesystem client operations: strictly Files-owned object metadata (never client IFC bits). */
  uint32_t err = a64_files_space_op_admit(src_dom, (uint32_t)aux, op);
  if (err != CAP_ERR_OK) {
    return files_finish_reply(op, err, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
  }

  uint32_t obj_id = arg & 0x3ffU;
  if (obj_id >= A64_FILES_MAX_OBJS || g_fs_objs[obj_id].valid == 0U) {
    return files_finish_reply(op, CAP_ERR_ENOENT, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
  }
  const a64_files_obj_meta_t *obj = &g_fs_objs[obj_id];
  if (obj->space_id != (uint32_t)aux) {
    return files_finish_reply(op, CAP_ERR_PERM, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
  }

  uint32_t next_hwm = g_fs_dom_hwm[src_dom];
  uint32_t resolved_sinks = 0U;
  int is_mut = (op == OP_FS_CREATE || op == OP_FS_WRITE) ? 1 : 0;
  /* Mutating ops (CREATE/WRITE) must respect the domain's effective accumulated sinks
   * (g_fs_dom_eff_sinks[src_dom]), closing taint-laundering writes into wider-sink objects. */
  uint32_t dom_sinks_bound = is_mut ? g_fs_dom_eff_sinks[src_dom] : g_fs_dom_sinks_ceil[src_dom];
  err = a64_files_ifc_admit(op, obj->conf_cls, g_fs_dom_hwm[src_dom],
                            dom_sinks_bound, obj->sinks_mask,
                            g_fs_store_fenced, g_fs_mounted,
                            &next_hwm, &resolved_sinks);
  if (err != CAP_ERR_OK) {
    return files_finish_reply(op, err, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
  }

  uint32_t target_lba = obj->lba;
  int io_ok = 0;
  if (is_mut) {
    if (u_sys_cap32_op(0ULL, A64_CAP32_EPOCH_BEGIN, (uint64_t)aux, 0ULL) == A64_OK &&
        files_blk_roundtrip(OP_BLK_WRITE_4K, target_lba) == 0 &&
        files_blk_roundtrip(OP_BLK_FLUSH, 0U) == 0 &&
        u_sys_cap32_op(0ULL, A64_CAP32_EPOCH_END, (uint64_t)aux, 0ULL) == A64_OK) {
      io_ok = 1;
    }
  } else {
    uint8_t *io_sec = files_io_sec_ptr();
    io_ok = (files_blk_roundtrip_sec(OP_BLK_READ_4K, target_lba,
                                     io_sec, A64_AOSKBLK1_SECTOR_BYTES) == 0) ? 1 : 0;
    if (io_ok && op == OP_FS_READ) {
      uint32_t sec_err = a64_files_aoskblk1_check(io_sec, A64_AOSKBLK1_SECTOR_BYTES,
                                                  g_fs_active_fresh_gen, obj->is_fresh_ptr,
                                                  NULL, NULL, NULL, NULL, NULL);
      if (sec_err != CAP_ERR_OK) {
        u_memset(io_sec, 0, A64_AOSKBLK1_SECTOR_BYTES);
        return files_finish_reply(op, sec_err, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
      }
    } else if (io_ok) {
      u_memset(io_sec, 0, A64_AOSKBLK1_SECTOR_BYTES);
    }
  }

  if (!io_ok) {
    return files_finish_reply(op, CAP_ERR_DEV_FAULT, A64_OUTCOME_CLEAN_NONE, 0U, out_rep);
  }

  g_fs_dom_hwm[src_dom] = next_hwm;
  if (op == OP_FS_READ) {
    g_fs_dom_eff_sinks[src_dom] &= resolved_sinks;
  }
  g_fs_dom_last_sinks[src_dom] = resolved_sinks;
  if (out_sinks != NULL) {
    *out_sinks = resolved_sinks;
  }
  uint32_t val24 = (target_lba & 0xffffU) | ((resolved_sinks & A64_IFC_MAX_SINKS) << 16);
  return files_finish_reply(op, CAP_ERR_OK, A64_OUTCOME_COMMITTED, val24, out_rep);
}

#ifndef A64_USER_UNIT_TEST
int main(void) {
  if (u_sys_dom_ident() != (int64_t)A64_DOM_FILES) {
    return 10;
  }
  a64_files_state_init();
  uint8_t *io_sec = files_io_sec_ptr();

  /* 1. Ping blk_drv & read Region-3 superblock mirrors (LBA 1026/1027) + read SpaceEpoch. */
  if (files_blk_roundtrip(OP_BLK_PING, 1U) != 0 ||
      files_blk_roundtrip_sec(OP_BLK_READ_4K, A64_REGION3_MIN_LBA,
                              io_sec, A64_AOSKBLK1_SECTOR_BYTES) != 0 ||
      files_blk_roundtrip_sec(OP_BLK_READ_4K, A64_REGION3_MIN_LBA + 1U,
                              io_sec, A64_AOSKBLK1_SECTOR_BYTES) != 0) {
    return 11;
  }
  if (u_sys_cap32_op(0ULL, A64_CAP32_EPOCH_READ, 0ULL, 0ULL) != A64_OK) {
    return 12;
  }

  /* 2. Publish readiness once Region-3 probes & SpaceEpoch check succeed.
   * Store remains fenced/unmounted until privileged KERNEL OP_FS_CTL_MOUNT_SEAL succeeds. */
  if (u_sys_svc_ready() <= 0LL) {
    return 13;
  }

  /* 3. Fail-closed AlienFS & AOSN1-A64 IPC dispatch loop routed strictly through a64_files_handle_req.
   * Uses canonical A64_IPC_SRC_DOM / A64_IPC_SRC_GEN with zero gen==0 fallback and drops reply words. */
  for (;;) {
    uint64_t src_word = 0ULL;
    uint64_t rx_page_va = 0ULL;
    int64_t raw = u_sys_ipc_wait_ex(&src_word, &rx_page_va);
    if (raw < 0LL) {
      continue;
    }
    uint64_t msg = (uint64_t)raw;
    uint32_t src_dom = A64_IPC_SRC_DOM(src_word);
    uint64_t src_gen = A64_IPC_SRC_GEN(src_word);
    if ((msg & A64_IPC_MSG_IS_REPLY) != 0ULL || src_dom == 0U || src_gen == 0ULL) {
      if (rx_page_va != 0ULL) {
        (void)u_sys_ipc_send_move(0ULL, 0ULL, rx_page_va, A64_IPC_F_MOVE_PAGE);
      }
      continue;
    }
    const uint8_t *ctl_sec = (rx_page_va != 0ULL) ? (const uint8_t *)(uintptr_t)rx_page_va : io_sec;
    uint64_t rep_msg = 0ULL;
    uint32_t resolved_sinks = 0U;
    (void)a64_files_handle_req(src_dom, src_gen, msg, ctl_sec, A64_AOSKBLK1_SECTOR_BYTES,
                               &rep_msg, &resolved_sinks);
    if (rx_page_va != 0ULL && rx_page_va != (uint64_t)(uintptr_t)io_sec) {
      u_memset((uint8_t *)(uintptr_t)rx_page_va, 0, A64_AOSKBLK1_SECTOR_BYTES);
      (void)u_sys_ipc_send_move(0ULL, 0ULL, rx_page_va, A64_IPC_F_MOVE_PAGE);
    }
    (void)u_sys_ipc_send_move((uint64_t)src_dom, rep_msg, 0ULL, A64_IPC_F_REPLY);
  }
}
#endif
