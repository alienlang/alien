/*
 * AlienDB Mobile Native C11 Core: POSIX S1-S10 storage adapter interface.
 *
 * Implements the layout, 6-state edition classifier, durability class detection,
 * S4/S7/S8/S9 lifecycle protocols, flock + in-process exclusion, boot-scoped
 * failed-flush quarantines, 16-handle LRU cache with early-flush & 448-entry
 * table, and deterministic fault-injection hooks (docs/ALIEN-DB-MOBILE-STORAGE-DESIGN.md).
 */
#ifndef ADM_STORE_H
#define ADM_STORE_H

#include "adm_types.h"

#include <pthread.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Fault-injection operation kinds for conformance testing. */
typedef enum AdmFaultOp {
    ADM_FAULT_NONE = 0,
    ADM_FAULT_FILE_WRITE,
    ADM_FAULT_FILE_FLUSH,
    ADM_FAULT_DIR_FLUSH,
    ADM_FAULT_REC_READ,
    ADM_FAULT_STAT,
    ADM_FAULT_READDIR,
    ADM_FAULT_UNLINK,
    ADM_FAULT_CREATE,
    ADM_FAULT_BACKUP_EXCLUDE
} AdmFaultOp;

/* Optional step-boundary callback for crash-at-every-step conformance tests. */
typedef void (*AdmStepHookFn)(void *ctx, const char *step_tag, const char *enc_name, const char *ed_id);

/* Deterministic fault-injection & observability hooks (zeroed for production). */
typedef struct AdmFaultHooks {
    int override_class;              /* -1 = auto-detect, else ADM_DUR_CLASS_* */
    int64_t override_free_space;     /* -1 = auto fstatvfs, else forced bytes */
    int override_boot_mode;          /* 0 = auto, 1 = forced known, 2 = forced unknown */
    char override_boot_id[ADM_MAX_BOOT_BYTES + 1];
    const char *override_mountinfo;  /* NULL = /proc/self/mountinfo */

    AdmFaultOp fail_op;              /* operation to fail when countdown hits 0 */
    const char *fail_match_name;     /* NULL = any file/dir, else substring/exact match */
    int fail_errno;                  /* errno to simulate (0 -> EIO) */
    int fail_countdown;              /* fail after N matching calls (0 = next call) */
    bool fail_once;                  /* true = clear fail_op after firing once */

    AdmStepHookFn step_hook;
    void *step_hook_ctx;

    /* Counters observed by conformance tests (e.g., none mode 0-flush / 0-probe). */
    uint64_t flush_file_count;
    uint64_t flush_dir_count;
    uint64_t class_probe_count;
    uint64_t backup_exclude_count;
} AdmFaultHooks;

/* Quarantine entry for one (enc_name, ed_id) edition. */
typedef struct AdmQuarEntry {
    bool used;
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
    char ed_id[ADM_EDITION_ID_BYTES + 1];
} AdmQuarEntry;

/* In-process held name-lock entry (paired with flock on the name directory). */
typedef struct AdmLockEntry {
    bool used;
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
} AdmLockEntry;

#define ADM_MAX_INPROC_LOCKS 128u

/* Shared POSIX storage adapter instance (one per AdmShell). */
typedef struct AdmStore {
    char root_path[1024];
    char container_path[1024];

    bool boot_known;
    char boot_id[ADM_MAX_BOOT_BYTES + 1];
    uint8_t ancestry_flushed_class;

    pthread_mutex_t mu;
    AdmQuarEntry data_quar[ADM_QUAR_CAP];
    bool data_quar_overflow;
    AdmQuarEntry intent_quar[ADM_QUAR_CAP];
    bool intent_quar_overflow;
    AdmQuarEntry unmap_quar[ADM_QUAR_CAP];
    bool unmap_quar_overflow;
    AdmLockEntry locks[ADM_MAX_INPROC_LOCKS];

    /* Reusable 64 KiB + ADMQ headroom buffer for single-slot manifest reads (avoids per-open 16 minflt). */
    uint8_t *slot_scratch;
    bool slot_scratch_in_use;

    AdmFaultHooks faults;
} AdmStore;

/* Classification summary for one ed-<id> edition directory (Storage Design section 3.2). */
typedef struct AdmEdClass {
    AdmEdStateKind state;
    char ed_id[ADM_EDITION_ID_BYTES + 1];
    bool has_destroying;
    bool destroying_unreadable;
    AdmDestroyRec destroy_rec;
    bool has_created;
    bool created_unreadable;
    AdmCreationRec created_rec;
    bool has_stable;
    bool stable_unreadable;
    AdmCreationRec stable_rec;
    bool evidence_of_use;
    bool slot0_valid;
    bool slot0_unreadable;
    AdmSlotHeader slot0_hdr;
    bool slot1_valid;
    bool slot1_unreadable;
    AdmSlotHeader slot1_hdr;
    bool ed_stat_valid;
    uint64_t ed_dev;
    uint64_t ed_ino;
} AdmEdClass;

/* Non-pinned file descriptor cache slot (16-entry LRU, section 3.3). */
typedef struct AdmCacheSlot {
    bool used;
    int fd;
    bool writable;
    bool dirty;
    uint64_t lru_tick;
    char name[64];
} AdmCacheSlot;

/* Succeeded early-flush table entry (448-entry cap, section 3.3). */
typedef struct AdmEarlyFlushEntry {
    bool used;
    uint64_t seq;
    char name[64];
} AdmEarlyFlushEntry;

/* Per-log append/flush LSN ledger owned by the shell for S2 and section 9 trap drain.
 * Only h->active_log_fd is pinned; inactive logs have no dedicated FD (<= 23 FDs invariant). */
typedef struct AdmLogLedger {
    bool active;
    uint64_t log_seq;
    uint64_t end_offset;
    uint64_t appended_lsn;
    uint64_t flushed_lsn;
} AdmLogLedger;

/* Open edition storage handle (at most 23 FDs: 6 pinned + 16 LRU + 1 transient). */
typedef struct AdmStoreHandle {
    AdmStore *store;
    char raw_name[ADM_MAX_NAME_BYTES + 1];
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
    char ed_id[ADM_EDITION_ID_BYTES + 1];

    uint8_t dur_mode;
    uint8_t dur_class;
    uint64_t heap_budget;

    bool writable;
    bool dur_degraded;
    bool was_unstable;
    bool stable_valid;
    uint64_t selected_manifest_gen;
    bool mutation_prepared;
    bool poisoned;
    bool dir_dirty;
    bool lock_held;

    /* 6 pinned FDs: root, name (flock), edition, manifest.0, manifest.1, active log. */
    int root_fd;
    int name_fd;
    int ed_fd;
    int m0_fd;
    int m1_fd;
    int active_log_fd;
    uint64_t active_log_seq;

    /* Pinned edition directory identity captured at open (allows ancestry checks even if ed_fd < 0). */
    bool ed_stat_valid;
    uint64_t ed_dev;
    uint64_t ed_ino;

    /* 16-entry LRU cache + lazily-allocated 448-entry succeeded early-flush table. */
    AdmCacheSlot cache[ADM_HANDLE_CACHE_CAP];
    uint64_t lru_clock;
    AdmEarlyFlushEntry *early_flushed;
    uint64_t early_seq;

    /* Per-log append/flush ledger for S2 and section 9 trap drain. */
    AdmLogLedger logs[ADM_MAX_LOGS];

    /* Optional one-shot cached manifest.0 / manifest.1 buffers captured during open classification.
     * Each non-NULL buffer has size (ADM_SLOT_FRAME_HEAD + ADM_ADMN_SLOT_BYTES + ADM_SLOT_FRAME_TAIL) with
     * manifest bytes at (buf + ADM_SLOT_FRAME_HEAD) so adm_core can frame single-slot ADMQ in place. */
#define ADM_SLOT_FRAME_HEAD 32u
#define ADM_SLOT_FRAME_TAIL 16u
    uint8_t *cached_m0;
    size_t cached_m0_len;
    uint8_t *cached_m1;
    size_t cached_m1_len;

    /* One-shot open metadata & parallel prefetch caches captured under exclusive flock. */
    bool had_diff_boot_wf;
    bool had_garbage_eds;
    bool cached_eng_valid;
    size_t cached_eng_cnt;
    char cached_eng_files[32][64];
    char premmap_name[64];
    void *premmap_base;
    size_t premmap_len;
    bool premmap_adaptive_random;
} AdmStoreHandle;

/* Initial files produced by engine OP-CREATE for S4 creation. */
typedef struct AdmCreateFiles {
    const uint8_t *genesis;
    size_t genesis_len;
    const uint8_t *log1_hdr;
    size_t log1_hdr_len;
    const uint8_t *manifest0;
    size_t manifest0_len;
} AdmCreateFiles;

/* Open options passed into adm_store_open_edition (section 5.2). */
typedef struct AdmStoreOpenOpts {
    bool require_writable;
    bool read_only_requested;
} AdmStoreOpenOpts;

/* Initialize and destroy a POSIX storage adapter. */
AdmStatus adm_store_init(AdmStore *store, const char *root_path, const char *container_path);
void adm_store_destroy(AdmStore *store);
void adm_store_reset_faults(AdmStore *store);

/* Platform durability class detection, mountinfo parser, free space, and CSPRNG. */
uint8_t adm_store_strongest_root_class(void);
uint8_t adm_store_parse_mountinfo_class(const char *mountinfo_text, unsigned long dev_major, unsigned long dev_minor);
uint8_t adm_store_detect_class(AdmStore *store);
uint64_t adm_store_free_space(AdmStore *store);
AdmStatus adm_store_random_bytes(uint8_t *out, size_t len);
bool adm_store_boot_id(const AdmStore *store, char *out, size_t out_cap);

/* Quarantine registry helpers (section 6.4). */
void adm_store_quar_mark(AdmQuarEntry *tab, bool *overflow, const char *enc_name, const char *ed_id);
bool adm_store_quar_has(const AdmQuarEntry *tab, bool overflow, const char *enc_name, const char *ed_id);
void adm_store_mark_data_quarantine(AdmStore *store, const char *enc_name, const char *ed_id);
bool adm_store_is_data_quarantined(AdmStore *store, const char *enc_name, const char *ed_id);
void adm_store_mark_intent_quarantine(AdmStore *store, const char *enc_name, const char *ed_id);
bool adm_store_is_intent_quarantined(AdmStore *store, const char *enc_name, const char *ed_id);
void adm_store_mark_unmap_quarantine(AdmStore *store, const char *enc_name, const char *ed_id);
bool adm_store_is_unmap_quarantined(AdmStore *store, const char *enc_name, const char *ed_id);

/* Classify one edition directory under an open name directory descriptor (section 3.2). */
AdmStatus adm_store_classify_edition(AdmStore *store, int name_fd, const char *enc_name,
                                     const char *ed_dir, AdmEdClass *out);

/* S4 Creation, S7/S8 Open, and S9 Destruction lifecycle protocols (section 5). */
AdmStatus adm_store_create_edition(AdmStore *store, const char *raw_name, uint8_t dur_mode,
                                   uint8_t dur_class, uint64_t heap_budget,
                                   const AdmCreateFiles *files, char *out_ed_id, size_t out_ed_cap);
AdmStatus adm_store_open_edition(AdmStore *store, const char *raw_name, const AdmStoreOpenOpts *opts,
                                 AdmStoreHandle *out);
AdmStatus adm_store_open_edition_v2(AdmStore *store, const char *raw_name, const AdmStoreOpenOpts *opts,
                                    bool hint_lazy_v2, AdmStoreHandle *out);
AdmStatus adm_store_destroy_name(AdmStore *store, const char *raw_name);

/* Reusable single-slot manifest scratch buffer helpers (thread-safe under store->mu). */
uint8_t *adm_store_borrow_slot_buf(AdmStore *store);
void adm_store_release_slot_buf(AdmStore *store, uint8_t *buf);

/* Open handle operations (sections 3.3, 5.2, 6.2, 6.5, 9). */
uint64_t adm_store_handle_free_space(const AdmStoreHandle *h);
AdmStatus adm_store_handle_take_premmap(AdmStoreHandle *h, const char *fname, uint64_t expected_len,
                                        int seg_kind, void **out_base, size_t *out_len,
                                        bool *out_adaptive_random);
void adm_store_handle_discard_premmap(AdmStoreHandle *h);
AdmStatus adm_store_handle_prepare_mutation(AdmStoreHandle *h);
AdmStatus adm_store_handle_read_file(AdmStoreHandle *h, const char *fname, uint64_t off,
                                     uint8_t *buf, size_t len, size_t *out_read);
AdmStatus adm_store_handle_read_small_ro(AdmStoreHandle *h, const char *fname, uint64_t max_bytes,
                                         uint8_t *buf, size_t cap, uint64_t *out_size, size_t *out_read);
AdmStatus adm_store_handle_mmap_segment(AdmStoreHandle *h, const char *fname, uint64_t expected_len,
                                        int seg_kind, void **out_base, size_t *out_len);
AdmStatus adm_store_handle_file_size(AdmStoreHandle *h, const char *fname, uint64_t *out_size);
AdmStatus adm_store_handle_write_file(AdmStoreHandle *h, const char *fname, uint64_t off,
                                      const uint8_t *buf, size_t len, bool create_if_missing);
AdmStatus adm_store_handle_append_log(AdmStoreHandle *h, uint64_t log_seq, uint64_t lsn,
                                      const uint8_t *frame, size_t frame_len);
AdmStatus adm_store_handle_flush_log(AdmStoreHandle *h, uint64_t log_seq, uint64_t *out_flushed_lsn);
AdmStatus adm_store_handle_flush_file(AdmStoreHandle *h, const char *fname);
AdmStatus adm_store_handle_close_file(AdmStoreHandle *h, const char *fname);
AdmStatus adm_store_handle_write_manifest_slot(AdmStoreHandle *h, int slot_idx,
                                               const uint8_t *slot_bytes, size_t len);
void adm_store_handle_set_active_log(AdmStoreHandle *h, uint64_t log_seq);
AdmStatus adm_store_handle_delete_file(AdmStoreHandle *h, const char *fname);
AdmStatus adm_store_handle_list_engine_files(AdmStoreHandle *h, char names[][64], size_t cap, size_t *out_count);
uint32_t adm_store_handle_open_fd_count(const AdmStoreHandle *h);
void adm_store_handle_close(AdmStoreHandle *h);

/* Standalone ADMH v1 vector import/export POSIX helpers (Addendum section 2.5). */
#define ADM_ADMH_MIN_FILE_BYTES     84u
#define ADM_ADMH_MAX_FILE_BYTES     67108864u

/* Both C11 adapters call the same Typed Alien-S store leaves. Pin their shared wire and status values once. */
#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
_Static_assert(ADM_QUAR_CAP == 64u && ADM_EARLY_FLUSH_CAP == 448u && ADM_MAX_LOGS == 16u &&
               ADM_ADMN_SLOT_BYTES == 65536u && ADM_ADME_LOG_HEADER_BYTES == 100u && ADM_MMAP_FLAG_V2_CAP == 0x0100 &&
               ADM_ADMS_MIN_BYTES == 84u && ADM_ADMS_MAX_FILE_BYTES == 67108948u &&
               ADM_ADMS_V2_MAX_FILE_BYTES == 67113060u && ADM_U60_MAX == UINT64_C(1152921504606846975) &&
               ADM_ADMH_MIN_FILE_BYTES == 84u && ADM_ADMH_MAX_FILE_BYTES == 67108864u, "store leaf limits");
_Static_assert(ADM_OK == 0 && ADM_ERR_BAD_ARG == -1 && ADM_ERR_NOT_FOUND == -3 && ADM_ERR_EXISTS == -4 &&
               ADM_ERR_LOCKED == -5 && ADM_ERR_CORRUPT == -6 && ADM_ERR_PERSIST_FAILED == -7 &&
               ADM_ERR_DURABILITY_DEGRADED == -9 && ADM_ERR_QUOTA_FULL == -10 && ADM_ERR_CAPACITY_EXCEEDED == -11 &&
               ADM_ERR_UNSUPPORTED_PLATFORM == -12 && ADM_ERR_POISONED == -13 && ADM_ERR_IO == -16, "store status");
_Static_assert(ADM_ADML_HEADER_BYTES == 36u && ADM_ADMP_VERSION == 1u && ADM_ADME_ROLE_LOG == 2u &&
               ADM_MAX_ENC_NAME_BYTES == 240u && ADM_EDITION_ID_BYTES == 16u && ADM_EDITION_DIR_BYTES == 19u &&
               ADM_DUR_MODE_NONE == 0u && ADM_DUR_MODE_NORMAL == 1u && ADM_DUR_MODE_FULL == 2u &&
               ADM_DUR_CLASS_NONE == 0u && ADM_DUR_CLASS_TERM == 1u && ADM_DUR_CLASS_POWER == 2u, "store protocol");
#endif

AdmStatus adm_store_vec_split_and_check_parent(const AdmStoreHandle *h, const char *path,
                                               bool allow_opath_fallback, uint32_t reserve_fds,
                                               int *out_parent_fd, char *out_leaf, size_t leaf_cap);
AdmStatus adm_store_vec_open_and_stage(AdmStoreHandle *h, const char *path, bool copy_to_staging,
                                       uint64_t seq, int64_t sid, uint64_t *out_size, int *out_fd,
                                       char *out_stage_name, size_t stage_cap);
void adm_store_vec_unlink_staged(AdmStoreHandle *h, const char *stage_name);
AdmStatus adm_store_vec_export_preflight(const AdmStoreHandle *h, const char *out_path,
                                         int *out_parent_fd, char *out_leaf, size_t leaf_cap);
AdmStatus adm_store_vec_export_commit(int parent_fd, const char *leaf,
                                      const uint8_t *data, size_t len);

#ifdef __cplusplus
}
#endif

#endif /* ADM_STORE_H */
