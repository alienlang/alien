/*
 * AlienDB Mobile Native C11 Core: POSIX Fault-Injection & SIGKILL Crash Suite.
 *
 * Directly tests ext/db_mobile/core/{adm_store_posix,adm_core,adm_crc32c}.c under:
 *   1. ENOSPC during log append and checkpoint segment write
 *   2. Short writes (recoverable partial pwrite loops, mid-frame partial + ENOSPC,
 *      and zero-byte pwrite -> EIO) via compile-time ADM_TEST_FAULT_INJECT hook
 *   3. Failed fsync/flush (EIO) triggering .write-failed quarantine + read-only reopen
 *      + next-boot writable recovery
 *   4. Corrupted manifest slot fallback (manifest.1 corrupt -> manifest.0,
 *      manifest.0 corrupt -> manifest.1, both corrupt -> ADM_ERR_CORRUPT)
 *   5. Orphan and truncated log recovery
 *   6. Real fork() + kill(SIGKILL) during creation, commit, rotation, and destruction
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_core.h"

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

typedef ssize_t (*AdmTestPwriteHookFn)(int fd, const char *name, const uint8_t *buf, size_t len, uint64_t off,
                                       int *out_errno);
extern AdmTestPwriteHookFn g_adm_test_pwrite_hook;

static int g_checks = 0;
static int g_fails = 0;

#define CHECK(cond, msg)                                                                  \
    do {                                                                                  \
        g_checks++;                                                                       \
        if (!(cond)) {                                                                    \
            fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg));             \
            g_fails++;                                                                    \
        }                                                                                 \
    } while (0)

static void make_valid_slot(uint8_t *slot, uint64_t gen, uint8_t mode, uint8_t cls, uint64_t budget) {
    memset(slot, 0, ADM_ADMN_SLOT_BYTES);
    memcpy(slot, "ADMN", 4u);
    adm_put_le32(slot + 4, ADM_ADMN_VERSION);
    adm_put_le64(slot + 8, gen);
    slot[16] = mode;
    slot[17] = cls;
    adm_put_le64(slot + 20, budget);
    uint32_t crc = adm_crc32c(slot, ADM_ADMN_SLOT_BYTES - 4u);
    adm_put_le32(slot + ADM_ADMN_SLOT_BYTES - 4u, crc);
}

static void make_create_files(uint8_t *slot0, uint8_t *gen_buf, uint8_t *log_buf,
                              uint8_t mode, uint8_t cls, uint64_t budget, AdmCreateFiles *out) {
    make_valid_slot(slot0, 1u, mode, cls, budget);
    memset(gen_buf, 0xA5, 64u);
    memset(log_buf, 0x5A, ADM_ADML_HEADER_BYTES);
    out->genesis = gen_buf;
    out->genesis_len = 64u;
    out->log1_hdr = log_buf;
    out->log1_hdr_len = ADM_ADML_HEADER_BYTES;
    out->manifest0 = slot0;
    out->manifest0_len = ADM_ADMN_SLOT_BYTES;
}

static void rm_rf_dir(const char *path) {
    char cmd[1200];
    snprintf(cmd, sizeof(cmd), "rm -rf '%s'", path);
    int r = system(cmd);
    (void)r;
}

static void build_ed_path(const AdmStore *st, const char *raw_name, const char *ed_id,
                          const char *file_name, char *out, size_t cap) {
    char enc[ADM_MAX_ENC_NAME_BYTES + 1];
    adm_encode_name(raw_name, enc, sizeof(enc));
    if (file_name != NULL && file_name[0] != '\0') {
        snprintf(out, cap, "%s/%s/ed-%s/%s", st->root_path, enc, ed_id, file_name);
    } else {
        snprintf(out, cap, "%s/%s/ed-%s", st->root_path, enc, ed_id);
    }
}

static bool file_exists(const char *path) {
    struct stat sb;
    return stat(path, &sb) == 0;
}

static void init_test_store(AdmStore *st, const char *tmpdir, char *root_buf, size_t root_cap) {
    snprintf(root_buf, root_cap, "%s/AlienDB-Mobile-v1", tmpdir);
    CHECK(adm_store_init(st, root_buf, tmpdir) == ADM_OK, "adm_store_init");
    st->faults.override_class = ADM_DUR_CLASS_POWER;
    st->faults.override_boot_mode = 1;
    strcpy(st->faults.override_boot_id, "boot-fault-suite-0001");
}

/* --------------------------------------------------------------------------
 * 1. ENOSPC during log append and checkpoint segment write
 * -------------------------------------------------------------------------- */
static void test_enospc_write_and_checkpoint(void) {
    char tmpdir[] = "/tmp/adm_flt_enospc_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "enospc: mkdtemp");
    char root[512];
    AdmStore st;
    init_test_store(&st, tmpdir, root, sizeof(root));

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf);

    char ed_id[ADM_EDITION_ID_BYTES + 1];
    CHECK(adm_store_create_edition(&st, "db_enospc", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u,
                                   &cf, ed_id, sizeof(ed_id)) == ADM_OK,
          "enospc: create_edition");

    AdmStoreHandle h;
    AdmStoreOpenOpts oo = {true, false};
    CHECK(adm_store_open_edition(&st, "db_enospc", &oo, &h) == ADM_OK, "enospc: open_edition");

    /* Commit one good frame first so we can verify it survives subsequent ENOSPC faults. */
    uint8_t good_frame[64];
    memset(good_frame, 0x33, sizeof(good_frame));
    uint64_t fl = 0u;
    CHECK(adm_store_handle_append_log(&h, 1u, 1u, good_frame, sizeof(good_frame)) == ADM_OK,
          "enospc: append good frame");
    CHECK(adm_store_handle_flush_log(&h, 1u, &fl) == ADM_OK && fl == 1u, "enospc: flush good frame");

    /* Inject ENOSPC on log-1.adml append. */
    st.faults.fail_op = ADM_FAULT_FILE_WRITE;
    st.faults.fail_match_name = "log-1.adml";
    st.faults.fail_errno = ENOSPC;
    st.faults.fail_countdown = 0;
    st.faults.fail_once = true;

    uint8_t bad_frame[64];
    memset(bad_frame, 0x77, sizeof(bad_frame));
    AdmStatus r1 = adm_store_handle_append_log(&h, 1u, 2u, bad_frame, sizeof(bad_frame));
    CHECK(r1 == ADM_ERR_QUOTA_FULL, "enospc: log append returns ADM_ERR_QUOTA_FULL");
    adm_store_handle_close(&h);

    /* Reopen and inject ENOSPC during checkpoint segment write. */
    adm_store_reset_faults(&st);
    st.faults.override_class = ADM_DUR_CLASS_POWER;
    CHECK(adm_store_open_edition(&st, "db_enospc", &oo, &h) == ADM_OK, "enospc: reopen after log ENOSPC");

    st.faults.fail_op = ADM_FAULT_FILE_WRITE;
    st.faults.fail_match_name = "seg-1-1.adms";
    st.faults.fail_errno = ENOSPC;
    st.faults.fail_countdown = 0;
    st.faults.fail_once = true;

    uint8_t seg_data[512];
    memset(seg_data, 0xBB, sizeof(seg_data));
    AdmStatus r2 = adm_store_handle_write_file(&h, "seg-1-1.adms", 0u, seg_data, sizeof(seg_data), true);
    CHECK(r2 == ADM_ERR_QUOTA_FULL, "enospc: checkpoint segment write returns ADM_ERR_QUOTA_FULL");
    adm_store_handle_close(&h);

    /* Reopen cleanly and verify good_frame is still intact byte-for-byte in log-1.adml. */
    adm_store_reset_faults(&st);
    st.faults.override_class = ADM_DUR_CLASS_POWER;
    CHECK(adm_store_open_edition(&st, "db_enospc", &oo, &h) == ADM_OK, "enospc: reopen after seg ENOSPC");
    uint8_t rd[64];
    size_t got = 0u;
    CHECK(adm_store_handle_read_file(&h, "log-1.adml", ADM_ADML_HEADER_BYTES, rd, sizeof(rd), &got) == ADM_OK &&
              got == sizeof(good_frame) && memcmp(rd, good_frame, sizeof(good_frame)) == 0,
          "enospc: committed frame intact after ENOSPC recovery");

    adm_store_handle_close(&h);
    free(slot0);
    adm_store_destroy(&st);
    rm_rf_dir(tmpdir);
}

/* --------------------------------------------------------------------------
 * 2. Short writes via ADM_TEST_FAULT_INJECT pwrite hook
 * -------------------------------------------------------------------------- */
static int g_sw_mode = 0;
static int g_sw_calls = 0;
static int g_sw_partial_done = 0;

static ssize_t short_write_hook(int fd, const char *name, const uint8_t *buf, size_t len, uint64_t off,
                                int *out_errno) {
    (void)name;
    g_sw_calls++;
    if (g_sw_mode == 1) {
        /* Mode 1: recoverable short writes (max 7 bytes per pwrite call). */
        size_t chunk = (len > 7u) ? 7u : len;
        ssize_t n = pwrite(fd, buf, chunk, (off_t)off);
        if (n < 0) *out_errno = errno;
        return n;
    }
    if (g_sw_mode == 2) {
        /* Mode 2: write 19 bytes on first call, then fail with ENOSPC. */
        if (!g_sw_partial_done) {
            g_sw_partial_done = 1;
            size_t chunk = (len > 19u) ? 19u : len;
            ssize_t n = pwrite(fd, buf, chunk, (off_t)off);
            if (n < 0) *out_errno = errno;
            return n;
        }
        *out_errno = ENOSPC;
        return -1;
    }
    if (g_sw_mode == 3) {
        /* Mode 3: return 0 (zero-progress pwrite -> must fail with EIO, never infinite loop). */
        return 0;
    }
    ssize_t n = pwrite(fd, buf, len, (off_t)off);
    if (n < 0) *out_errno = errno;
    return n;
}

static void test_short_writes(void) {
    char tmpdir[] = "/tmp/adm_flt_sw_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "short_write: mkdtemp");
    char root[512];
    AdmStore st;
    init_test_store(&st, tmpdir, root, sizeof(root));

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf);

    char ed_id[ADM_EDITION_ID_BYTES + 1];
    CHECK(adm_store_create_edition(&st, "db_sw", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u,
                                   &cf, ed_id, sizeof(ed_id)) == ADM_OK,
          "short_write: create_edition");

    AdmStoreHandle h;
    AdmStoreOpenOpts oo = {true, false};
    CHECK(adm_store_open_edition(&st, "db_sw", &oo, &h) == ADM_OK, "short_write: open_edition");

    /* (a) Recoverable 7-byte short writes on 256-byte log frame and 512-byte segment. */
    uint8_t payload[256];
    for (size_t i = 0u; i < sizeof(payload); i++) payload[i] = (uint8_t)(i ^ 0x5Au);

    g_sw_mode = 1;
    g_sw_calls = 0;
    g_adm_test_pwrite_hook = short_write_hook;
    uint64_t fl = 0u;
    CHECK(adm_store_handle_append_log(&h, 1u, 1u, payload, sizeof(payload)) == ADM_OK,
          "short_write: 7-byte chunked append_log completes");
    CHECK(g_sw_calls >= 36, "short_write: exercised >= 36 short pwrite loops");
    CHECK(adm_store_handle_flush_log(&h, 1u, &fl) == ADM_OK && fl == 1u, "short_write: flush after short writes");

    uint8_t seg[512];
    for (size_t i = 0u; i < sizeof(seg); i++) seg[i] = (uint8_t)((i * 3u) & 0xFFu);
    g_sw_calls = 0;
    CHECK(adm_store_handle_write_file(&h, "seg-1-1.adms", 0u, seg, sizeof(seg), true) == ADM_OK,
          "short_write: 7-byte chunked segment write completes");
    CHECK(g_sw_calls >= 70, "short_write: segment exercised >= 70 short pwrite loops");
    g_adm_test_pwrite_hook = NULL;

    uint8_t rd_pay[256], rd_seg[512];
    size_t got1 = 0u, got2 = 0u;
    CHECK(adm_store_handle_read_file(&h, "log-1.adml", ADM_ADML_HEADER_BYTES, rd_pay, sizeof(rd_pay), &got1) == ADM_OK &&
              got1 == sizeof(payload) && memcmp(rd_pay, payload, sizeof(payload)) == 0,
          "short_write: log frame bytes exact after short writes");
    CHECK(adm_store_handle_read_file(&h, "seg-1-1.adms", 0u, rd_seg, sizeof(rd_seg), &got2) == ADM_OK &&
              got2 == sizeof(seg) && memcmp(rd_seg, seg, sizeof(seg)) == 0,
          "short_write: segment bytes exact after short writes");

    /* (b) Partial 19-byte write followed by ENOSPC -> ADM_ERR_QUOTA_FULL + truncated tail on disk. */
    uint8_t part_frame[128];
    memset(part_frame, 0xEE, sizeof(part_frame));
    g_sw_mode = 2;
    g_sw_partial_done = 0;
    g_adm_test_pwrite_hook = short_write_hook;
    CHECK(adm_store_handle_append_log(&h, 1u, 2u, part_frame, sizeof(part_frame)) == ADM_ERR_QUOTA_FULL,
          "short_write: partial write + ENOSPC returns ADM_ERR_QUOTA_FULL");
    g_adm_test_pwrite_hook = NULL;

    /* (c) Zero-byte pwrite on a fresh writable handle -> must fail closed with PERSIST_FAILED (never infinite loop). */
    adm_store_handle_close(&h);
    CHECK(adm_store_open_edition(&st, "db_sw", &oo, &h) == ADM_OK, "short_write: reopen fresh handle for zero-byte test");
    g_sw_mode = 3;
    g_sw_calls = 0;
    g_adm_test_pwrite_hook = short_write_hook;
    AdmStatus rz = adm_store_handle_write_file(&h, "seg-2-1.adms", 0u, seg, 32u, true);
    g_adm_test_pwrite_hook = NULL;
    CHECK(rz == ADM_ERR_PERSIST_FAILED && g_sw_calls == 1,
          "short_write: zero-byte pwrite reaches hook once and fails closed with PERSIST_FAILED");
    adm_store_handle_close(&h);

    /* Reopen and verify committed 256-byte prefix survived intact despite partial tail. */
    CHECK(adm_store_open_edition(&st, "db_sw", &oo, &h) == ADM_OK, "short_write: reopen after partial tail");
    memset(rd_pay, 0, sizeof(rd_pay));
    got1 = 0u;
    CHECK(adm_store_handle_read_file(&h, "log-1.adml", ADM_ADML_HEADER_BYTES, rd_pay, sizeof(rd_pay), &got1) == ADM_OK &&
              got1 == sizeof(payload) && memcmp(rd_pay, payload, sizeof(payload)) == 0,
          "short_write: committed prefix intact after partial-tail reopen");

    adm_store_handle_close(&h);
    free(slot0);
    adm_store_destroy(&st);
    rm_rf_dir(tmpdir);
}

/* --------------------------------------------------------------------------
 * 3. Failed fsync/flush (EIO) -> .write-failed quarantine + read-only reopen
 * -------------------------------------------------------------------------- */
static void test_fsync_eio_quarantine_and_ro_reopen(void) {
    char tmpdir[] = "/tmp/adm_flt_fsync_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "fsync_eio: mkdtemp");
    char root[512];
    AdmStore st;
    init_test_store(&st, tmpdir, root, sizeof(root));

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf);

    char ed_id[ADM_EDITION_ID_BYTES + 1];
    CHECK(adm_store_create_edition(&st, "db_fsync", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u,
                                   &cf, ed_id, sizeof(ed_id)) == ADM_OK,
          "fsync_eio: create_edition");

    AdmStoreHandle h;
    AdmStoreOpenOpts oo_rw = {true, false};
    AdmStoreOpenOpts oo_ro = {false, false};
    CHECK(adm_store_open_edition(&st, "db_fsync", &oo_rw, &h) == ADM_OK, "fsync_eio: open_edition");

    uint8_t f1[64];
    memset(f1, 0x41, sizeof(f1));
    uint64_t fl = 0u;
    CHECK(adm_store_handle_append_log(&h, 1u, 1u, f1, sizeof(f1)) == ADM_OK, "fsync_eio: append frame 1");
    CHECK(adm_store_handle_flush_log(&h, 1u, &fl) == ADM_OK && fl == 1u, "fsync_eio: flush frame 1");

    /* Append frame 2, then fail fdatasync/fsync with EIO! */
    uint8_t f2[64];
    memset(f2, 0x42, sizeof(f2));
    CHECK(adm_store_handle_append_log(&h, 1u, 2u, f2, sizeof(f2)) == ADM_OK, "fsync_eio: append frame 2");

    st.faults.fail_op = ADM_FAULT_FILE_FLUSH;
    st.faults.fail_match_name = "log-1.adml";
    st.faults.fail_errno = EIO;
    st.faults.fail_countdown = 0;
    st.faults.fail_once = true;

    CHECK(adm_store_handle_flush_log(&h, 1u, &fl) == ADM_ERR_PERSIST_FAILED,
          "fsync_eio: flush failure returns ADM_ERR_PERSIST_FAILED");
    CHECK(h.poisoned, "fsync_eio: handle is poisoned after failed flush");

    char wf_path[1024];
    build_ed_path(&st, "db_fsync", ed_id, ".write-failed", wf_path, sizeof(wf_path));
    CHECK(file_exists(wf_path), "fsync_eio: .write-failed marker created on disk");

    char enc[ADM_MAX_ENC_NAME_BYTES + 1];
    adm_encode_name("db_fsync", enc, sizeof(enc));
    CHECK(adm_store_is_data_quarantined(&st, enc, ed_id), "fsync_eio: edition is data-quarantined");
    adm_store_handle_close(&h);

    /* Same boot: require_writable=true MUST fail closed with ADM_ERR_DURABILITY_UNAVAILABLE. */
    CHECK(adm_store_open_edition(&st, "db_fsync", &oo_rw, &h) == ADM_ERR_DURABILITY_UNAVAILABLE,
          "fsync_eio: same-boot writable reopen rejected with DURABILITY_UNAVAILABLE");

    /* Same boot: require_writable=false MUST succeed as read-only! */
    CHECK(adm_store_open_edition(&st, "db_fsync", &oo_ro, &h) == ADM_OK && !h.writable,
          "fsync_eio: same-boot non-writable reopen degrades cleanly to read-only");
    uint8_t rd[64];
    size_t got = 0u;
    CHECK(adm_store_handle_read_file(&h, "log-1.adml", ADM_ADML_HEADER_BYTES, rd, sizeof(rd), &got) == ADM_OK &&
              got == sizeof(f1) && memcmp(rd, f1, sizeof(f1)) == 0,
          "fsync_eio: committed frame 1 readable in read-only quarantined mode");
    adm_store_handle_close(&h);

    /* Next boot: fresh AdmStore with a new boot_id clears the boot-scoped quarantine -> writable open succeeds! */
    AdmStore st2;
    CHECK(adm_store_init(&st2, root, tmpdir) == ADM_OK, "fsync_eio: next-boot store_init");
    st2.faults.override_class = ADM_DUR_CLASS_POWER;
    st2.faults.override_boot_mode = 1;
    strcpy(st2.faults.override_boot_id, "boot-fault-suite-0002");
    CHECK(adm_store_open_edition(&st2, "db_fsync", &oo_rw, &h) == ADM_OK && h.writable,
          "fsync_eio: next-boot writable reopen succeeds");
    adm_store_handle_close(&h);

    free(slot0);
    adm_store_destroy(&st2);
    adm_store_destroy(&st);
    rm_rf_dir(tmpdir);
}

/* --------------------------------------------------------------------------
 * 4. Corrupted manifest slot fallback to valid slot
 * -------------------------------------------------------------------------- */
static void test_corrupt_manifest_slot_fallback(void) {
    char tmpdir[] = "/tmp/adm_flt_man_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "manifest: mkdtemp");
    char root[512];
    AdmStore st;
    init_test_store(&st, tmpdir, root, sizeof(root));

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t *slot1 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf);

    char ed_id[ADM_EDITION_ID_BYTES + 1];
    CHECK(adm_store_create_edition(&st, "db_man", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u,
                                   &cf, ed_id, sizeof(ed_id)) == ADM_OK,
          "manifest: create_edition");

    AdmStoreHandle h;
    AdmStoreOpenOpts oo = {true, false};
    CHECK(adm_store_open_edition(&st, "db_man", &oo, &h) == ADM_OK, "manifest: open_edition");
    make_valid_slot(slot1, 2u, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u);
    CHECK(adm_store_handle_write_manifest_slot(&h, 1, slot1, ADM_ADMN_SLOT_BYTES) == ADM_OK,
          "manifest: write valid manifest.1 (gen=2)");
    adm_store_handle_close(&h);

    /* Case A: Corrupt manifest.1 on disk -> falls back cleanly to valid manifest.0 (gen=1). */
    char m0_path[1024], m1_path[1024];
    build_ed_path(&st, "db_man", ed_id, "manifest.0", m0_path, sizeof(m0_path));
    build_ed_path(&st, "db_man", ed_id, "manifest.1", m1_path, sizeof(m1_path));
    {
        int fd = open(m1_path, O_RDWR | O_CLOEXEC);
        CHECK(fd >= 0, "manifest: open manifest.1 for corruption");
        uint8_t junk[16];
        memset(junk, 0xFF, sizeof(junk));
        CHECK(pwrite(fd, junk, sizeof(junk), 32) == (ssize_t)sizeof(junk), "manifest: corrupt manifest.1 bytes");
        close(fd);
    }

    CHECK(adm_store_open_edition(&st, "db_man", &oo, &h) == ADM_OK && h.writable,
          "manifest: open falls back to valid manifest.0 when manifest.1 corrupt");
    uint8_t *rd_slot = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    size_t got = 0u;
    CHECK(adm_store_handle_read_file(&h, "manifest.0", 0u, rd_slot, ADM_ADMN_SLOT_BYTES, &got) == ADM_OK &&
              got == ADM_ADMN_SLOT_BYTES && adm_get_le64(rd_slot + 8) == 1u,
          "manifest: manifest.0 gen=1 intact");
    /* Restore manifest.1 so we can test Case B. */
    CHECK(adm_store_handle_write_manifest_slot(&h, 1, slot1, ADM_ADMN_SLOT_BYTES) == ADM_OK,
          "manifest: restore manifest.1");
    adm_store_handle_close(&h);

    /* Case B: Corrupt manifest.0 on disk -> falls back cleanly to valid manifest.1 (gen=2). */
    {
        int fd = open(m0_path, O_RDWR | O_CLOEXEC);
        CHECK(fd >= 0, "manifest: open manifest.0 for corruption");
        uint8_t junk[16];
        memset(junk, 0x00, sizeof(junk));
        CHECK(pwrite(fd, junk, sizeof(junk), 0) == (ssize_t)sizeof(junk), "manifest: corrupt manifest.0 magic");
        close(fd);
    }
    CHECK(adm_store_open_edition(&st, "db_man", &oo, &h) == ADM_OK && h.writable,
          "manifest: open falls back to valid manifest.1 when manifest.0 corrupt");
    got = 0u;
    CHECK(adm_store_handle_read_file(&h, "manifest.1", 0u, rd_slot, ADM_ADMN_SLOT_BYTES, &got) == ADM_OK &&
              got == ADM_ADMN_SLOT_BYTES && adm_get_le64(rd_slot + 8) == 2u,
          "manifest: manifest.1 gen=2 intact");
    adm_store_handle_close(&h);

    /* Case C: Corrupt BOTH slots -> fails closed with ADM_ERR_CORRUPT! */
    {
        int fd = open(m1_path, O_RDWR | O_CLOEXEC);
        CHECK(fd >= 0, "manifest: open manifest.1 for double corruption");
        uint8_t junk[16];
        memset(junk, 0xAA, sizeof(junk));
        CHECK(pwrite(fd, junk, sizeof(junk), 0) == (ssize_t)sizeof(junk), "manifest: corrupt manifest.1 magic");
        close(fd);
    }
    CHECK(adm_store_open_edition(&st, "db_man", &oo, &h) == ADM_ERR_CORRUPT,
          "manifest: both slots corrupt fails closed with ADM_ERR_CORRUPT");

    free(rd_slot);
    free(slot1);
    free(slot0);
    adm_store_destroy(&st);
    rm_rf_dir(tmpdir);
}

/* --------------------------------------------------------------------------
 * 5. Orphan and truncated log recovery
 * -------------------------------------------------------------------------- */
static void test_orphan_and_truncated_log_recovery(void) {
    char tmpdir[] = "/tmp/adm_flt_trunc_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "trunc: mkdtemp");
    char root[512];
    AdmStore st;
    init_test_store(&st, tmpdir, root, sizeof(root));

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf);

    char ed_id[ADM_EDITION_ID_BYTES + 1];
    CHECK(adm_store_create_edition(&st, "db_trunc", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u,
                                   &cf, ed_id, sizeof(ed_id)) == ADM_OK,
          "trunc: create_edition");

    AdmStoreHandle h;
    AdmStoreOpenOpts oo = {true, false};
    CHECK(adm_store_open_edition(&st, "db_trunc", &oo, &h) == ADM_OK, "trunc: open_edition");

    uint8_t f1[128], f2[128];
    memset(f1, 0x11, sizeof(f1));
    memset(f2, 0x22, sizeof(f2));
    uint64_t fl = 0u;
    CHECK(adm_store_handle_append_log(&h, 1u, 1u, f1, sizeof(f1)) == ADM_OK &&
              adm_store_handle_append_log(&h, 1u, 2u, f2, sizeof(f2)) == ADM_OK &&
              adm_store_handle_flush_log(&h, 1u, &fl) == ADM_OK && fl == 2u,
          "trunc: append & flush 2 valid frames");
    adm_store_handle_close(&h);

    /* Append a 23-byte truncated tail to log-1.adml and drop orphan log-99.adml + orphan seg-99-1.adms. */
    char log1_path[1024], orphan_log[1024], orphan_seg[1024];
    build_ed_path(&st, "db_trunc", ed_id, "log-1.adml", log1_path, sizeof(log1_path));
    build_ed_path(&st, "db_trunc", ed_id, "log-99.adml", orphan_log, sizeof(orphan_log));
    build_ed_path(&st, "db_trunc", ed_id, "seg-99-1.adms", orphan_seg, sizeof(orphan_seg));
    {
        int fd = open(log1_path, O_WRONLY | O_APPEND | O_CLOEXEC);
        CHECK(fd >= 0, "trunc: open log-1.adml for tail");
        uint8_t tail[23];
        memset(tail, 0xCC, sizeof(tail));
        CHECK(write(fd, tail, sizeof(tail)) == (ssize_t)sizeof(tail), "trunc: append 23B truncated tail");
        close(fd);

        fd = open(orphan_log, O_CREAT | O_TRUNC | O_WRONLY | O_CLOEXEC, 0600);
        CHECK(fd >= 0, "trunc: create orphan log-99.adml");
        CHECK(write(fd, tail, 11u) == 11, "trunc: write 11B orphan log");
        close(fd);

        fd = open(orphan_seg, O_CREAT | O_TRUNC | O_WRONLY | O_CLOEXEC, 0600);
        CHECK(fd >= 0, "trunc: create orphan seg-99-1.adms");
        CHECK(write(fd, tail, 7u) == 7, "trunc: write orphan seg");
        close(fd);
    }

    /* Reopen edition cleanly at the store layer, verify committed prefix intact, rotate log-2, and unlink orphan seg. */
    CHECK(adm_store_open_edition(&st, "db_trunc", &oo, &h) == ADM_OK && h.writable,
          "trunc: store reopen succeeds with trailing bytes & orphan files");
    uint8_t rd1[128], rd2[128];
    size_t got1 = 0u, got2 = 0u;
    CHECK(adm_store_handle_read_file(&h, "log-1.adml", ADM_ADML_HEADER_BYTES, rd1, sizeof(rd1), &got1) == ADM_OK &&
              got1 == sizeof(f1) && memcmp(rd1, f1, sizeof(f1)) == 0,
          "trunc: frame 1 intact");
    CHECK(adm_store_handle_read_file(&h, "log-1.adml", ADM_ADML_HEADER_BYTES + sizeof(f1), rd2, sizeof(rd2),
                                     &got2) == ADM_OK &&
              got2 == sizeof(f2) && memcmp(rd2, f2, sizeof(f2)) == 0,
          "trunc: frame 2 intact");

    CHECK(adm_store_handle_prepare_mutation(&h) == ADM_OK, "trunc: prepare_mutation");
    CHECK(adm_store_handle_write_file(&h, "log-2.adml", 0u, log_b, sizeof(log_b), true) == ADM_OK &&
              adm_store_handle_flush_file(&h, "log-2.adml") == ADM_OK,
          "trunc: create & flush fresh log-2.adml after recovery");
    CHECK(adm_store_handle_delete_file(&h, "seg-99-1.adms") == ADM_OK, "trunc: delete orphan seg-99-1.adms");

    adm_store_handle_close(&h);
    free(slot0);
    adm_store_destroy(&st);
    rm_rf_dir(tmpdir);
}

/* --------------------------------------------------------------------------
 * 6. Real fork() + kill(SIGKILL) during creation, commit, rotation & destruction
 * -------------------------------------------------------------------------- */
typedef struct KillHookCtx {
    const char *target_step;
    int notify_fd;
} KillHookCtx;

static void kill_at_step_hook(void *vctx, const char *step_tag, const char *enc_name, const char *ed_id) {
    (void)enc_name;
    (void)ed_id;
    KillHookCtx *kc = (KillHookCtx *)vctx;
    if (kc != NULL && kc->target_step != NULL && strcmp(step_tag, kc->target_step) == 0) {
        char sig = 'K';
        ssize_t wn = write(kc->notify_fd, &sig, 1u);
        (void)wn;
        close(kc->notify_fd);
        for (;;) pause();
    }
}

static void kill_and_reap(pid_t pid, int read_fd, const char *label) {
    if (pid <= 0) {
        CHECK(0, "fork_sigkill: fork failed (refusing kill on invalid pid)");
        if (read_fd >= 0) close(read_fd);
        return;
    }
    char sig = 0;
    CHECK(read(read_fd, &sig, 1u) == 1 && sig == 'K', label);
    close(read_fd);
    CHECK(kill(pid, SIGKILL) == 0, "fork_sigkill: kill(SIGKILL)");
    int wst = 0;
    CHECK(waitpid(pid, &wst, 0) == pid && WIFSIGNALED(wst) && WTERMSIG(wst) == SIGKILL,
          "fork_sigkill: waitpid confirms SIGKILL");
}

static void test_fork_sigkill_lifecycle(void) {
    char tmpdir[] = "/tmp/adm_flt_kill_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "fork_sigkill: mkdtemp");
    char root[512];
    AdmStore st;
    init_test_store(&st, tmpdir, root, sizeof(root));

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t *slot1 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf);

    /* (a) SIGKILL during S4 creation (at create.before_created). */
    {
        int pfd[2] = {-1, -1};
        if (pipe(pfd) != 0) {
            CHECK(0, "sigkill_create: pipe");
            goto cleanup;
        }
        pid_t pid = fork();
        if (pid == 0) {
            close(pfd[0]);
            AdmStore cst;
            if (adm_store_init(&cst, root, tmpdir) != ADM_OK) _exit(2);
            cst.faults.override_class = ADM_DUR_CLASS_POWER;
            KillHookCtx kc = {"create.before_created", pfd[1]};
            cst.faults.step_hook = kill_at_step_hook;
            cst.faults.step_hook_ctx = &kc;
            char ced[ADM_EDITION_ID_BYTES + 1];
            (void)adm_store_create_edition(&cst, "db_kill", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER,
                                           4194304u, &cf, ced, sizeof(ced));
            _exit(3);
        }
        close(pfd[1]);
        kill_and_reap(pid, pfd[0], "sigkill_create: child reached create.before_created");

        /* Parent retries create with the exact same name -> garbage edition cleaned up, create succeeds! */
        char ed_id[ADM_EDITION_ID_BYTES + 1];
        CHECK(adm_store_create_edition(&st, "db_kill", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u,
                                       &cf, ed_id, sizeof(ed_id)) == ADM_OK,
              "sigkill_create: parent creates db_kill cleanly after crashed creation");
    }

    /* (b) Process-crash SIGKILL during active append window (verifies lock release & flushed frame 1 survival). */
    {
        int pfd[2] = {-1, -1};
        if (pipe(pfd) != 0) {
            CHECK(0, "sigkill_commit: pipe");
            goto cleanup;
        }
        pid_t pid = fork();
        if (pid == 0) {
            close(pfd[0]);
            AdmStore cst;
            if (adm_store_init(&cst, root, tmpdir) != ADM_OK) _exit(2);
            cst.faults.override_class = ADM_DUR_CLASS_POWER;
            AdmStoreHandle ch;
            AdmStoreOpenOpts coo = {true, false};
            if (adm_store_open_edition(&cst, "db_kill", &coo, &ch) != ADM_OK) _exit(3);
            uint8_t f1[64], f2[64];
            memset(f1, 0x51, sizeof(f1));
            memset(f2, 0x52, sizeof(f2));
            uint64_t fl = 0u;
            if (adm_store_handle_append_log(&ch, 1u, 1u, f1, sizeof(f1)) != ADM_OK) _exit(4);
            if (adm_store_handle_flush_log(&ch, 1u, &fl) != ADM_OK) _exit(5);
            if (adm_store_handle_append_log(&ch, 1u, 2u, f2, sizeof(f2)) != ADM_OK) _exit(6);
            char sig = 'K';
            ssize_t wn = write(pfd[1], &sig, 1u);
            (void)wn;
            close(pfd[1]);
            for (;;) pause();
            _exit(0);
        }
        close(pfd[1]);
        kill_and_reap(pid, pfd[0], "sigkill_commit: child reached pre-flush window");

        AdmStoreHandle h;
        AdmStoreOpenOpts oo = {true, false};
        CHECK(adm_store_open_edition(&st, "db_kill", &oo, &h) == ADM_OK && h.writable,
              "sigkill_commit: parent reopens db_kill writable after SIGKILL");
        uint8_t rd[64], exp[64];
        memset(exp, 0x51, sizeof(exp));
        size_t got = 0u;
        CHECK(adm_store_handle_read_file(&h, "log-1.adml", ADM_ADML_HEADER_BYTES, rd, sizeof(rd), &got) == ADM_OK &&
                  got == sizeof(exp) && memcmp(rd, exp, sizeof(exp)) == 0,
              "sigkill_commit: flushed frame 1 survived SIGKILL");
        adm_store_handle_close(&h);
    }

    /* (c) SIGKILL during log rotation (new log-2.adml written, killed before manifest.1 published). */
    {
        int pfd[2] = {-1, -1};
        if (pipe(pfd) != 0) {
            CHECK(0, "sigkill_rotate: pipe");
            goto cleanup;
        }
        pid_t pid = fork();
        if (pid == 0) {
            close(pfd[0]);
            AdmStore cst;
            if (adm_store_init(&cst, root, tmpdir) != ADM_OK) _exit(2);
            cst.faults.override_class = ADM_DUR_CLASS_POWER;
            AdmStoreHandle ch;
            AdmStoreOpenOpts coo = {true, false};
            if (adm_store_open_edition(&cst, "db_kill", &coo, &ch) != ADM_OK) _exit(3);
            if (adm_store_handle_write_file(&ch, "log-2.adml", 0u, log_b, sizeof(log_b), true) != ADM_OK) _exit(4);
            if (adm_store_handle_flush_file(&ch, "log-2.adml") != ADM_OK) _exit(5);
            char sig = 'K';
            ssize_t wn = write(pfd[1], &sig, 1u);
            (void)wn;
            close(pfd[1]);
            for (;;) pause();
            _exit(0);
        }
        close(pfd[1]);
        kill_and_reap(pid, pfd[0], "sigkill_rotate: child killed mid-rotation before manifest publish");

        AdmStoreHandle h;
        AdmStoreOpenOpts oo = {true, false};
        CHECK(adm_store_open_edition(&st, "db_kill", &oo, &h) == ADM_OK && h.writable,
              "sigkill_rotate: parent reopens cleanly after mid-rotation SIGKILL");
        make_valid_slot(slot1, 2u, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u);
        CHECK(adm_store_handle_write_manifest_slot(&h, 1, slot1, ADM_ADMN_SLOT_BYTES) == ADM_OK,
              "sigkill_rotate: parent can complete manifest rotation after recovery");
        adm_store_handle_close(&h);
    }

    /* (d) SIGKILL during S9 destruction (at destroy.after_barrier, after .destroying is durable). */
    {
        int pfd[2] = {-1, -1};
        if (pipe(pfd) != 0) {
            CHECK(0, "sigkill_destroy: pipe");
            goto cleanup;
        }
        pid_t pid = fork();
        if (pid == 0) {
            close(pfd[0]);
            AdmStore cst;
            if (adm_store_init(&cst, root, tmpdir) != ADM_OK) _exit(2);
            cst.faults.override_class = ADM_DUR_CLASS_POWER;
            KillHookCtx kc = {"destroy.after_barrier", pfd[1]};
            cst.faults.step_hook = kill_at_step_hook;
            cst.faults.step_hook_ctx = &kc;
            (void)adm_store_destroy_name(&cst, "db_kill");
            _exit(3);
        }
        close(pfd[1]);
        kill_and_reap(pid, pfd[0], "sigkill_destroy: child reached destroy.after_barrier");

        /* Destroying edition MUST NEVER open as live (returns NOT_FOUND), and destroy_name finishes cleanup! */
        AdmStoreHandle h;
        AdmStoreOpenOpts oo = {false, false};
        CHECK(adm_store_open_edition(&st, "db_kill", &oo, &h) == ADM_ERR_NOT_FOUND,
              "sigkill_destroy: interrupted destroying edition refuses open with NOT_FOUND");
        CHECK(adm_store_destroy_name(&st, "db_kill") == ADM_OK,
              "sigkill_destroy: adm_store_destroy_name completes interrupted destruction");
    }

cleanup:
    free(slot1);
    free(slot0);
    adm_store_destroy(&st);
    rm_rf_dir(tmpdir);
}

/* --------------------------------------------------------------------------
 * 7. LRU O_RDONLY -> O_RDWR upgrade, dir-at-file corruption, and failed log rotation rollback
 * -------------------------------------------------------------------------- */

static void test_cache_upgrade_and_log_rotation_recovery(void) {
    char tmpdir[] = "/tmp/adm_flt_cache_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "cache_upgrade: mkdtemp");
    char root[512];
    AdmStore st;
    init_test_store(&st, tmpdir, root, sizeof(root));

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    if (slot0 == NULL) {
        CHECK(0, "cache_upgrade: malloc");
        adm_store_destroy(&st);
        rm_rf_dir(tmpdir);
        return;
    }
    make_valid_slot(slot0, 1u, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u);
    uint8_t gen_b[32], log_b[ADM_ADML_HEADER_BYTES];
    memset(gen_b, 0x33, sizeof(gen_b));
    memset(log_b, 0x44, sizeof(log_b));
    AdmCreateFiles cf = {gen_b, sizeof(gen_b), log_b, sizeof(log_b), slot0, ADM_ADMN_SLOT_BYTES};
    char ed_id[ADM_EDITION_ID_BYTES + 1];
    CHECK(adm_store_create_edition(&st, "db_cache", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u,
                                   &cf, ed_id, sizeof(ed_id)) == ADM_OK,
          "cache_upgrade: create edition");

    AdmStoreHandle h;
    AdmStoreOpenOpts oo = {true, false};
    CHECK(adm_store_open_edition(&st, "db_cache", &oo, &h) == ADM_OK && h.writable,
          "cache_upgrade: open writable");
    CHECK(adm_store_handle_prepare_mutation(&h) == ADM_OK, "cache_upgrade: prepare mutation");

    /* (a) Write seg-1-0.adms, reopen fresh handle, READ first (caches O_RDONLY FD), then WRITE same file! */
    uint8_t p1[64], p2[64], rd[64];
    memset(p1, 0xA1, sizeof(p1));
    memset(p2, 0xB2, sizeof(p2));
    CHECK(adm_store_handle_write_file(&h, "seg-1-0.adms", 0u, p1, sizeof(p1), true) == ADM_OK,
          "cache_upgrade: initial write seg-1-0.adms");
    CHECK(adm_store_handle_flush_file(&h, "seg-1-0.adms") == ADM_OK, "cache_upgrade: flush seg-1-0.adms");
    adm_store_handle_close(&h);

    CHECK(adm_store_open_edition(&st, "db_cache", &oo, &h) == ADM_OK && h.writable,
          "cache_upgrade: reopen writable");
    CHECK(adm_store_handle_prepare_mutation(&h) == ADM_OK, "cache_upgrade: prepare mutation 2");
    size_t got = 0u;
    CHECK(adm_store_handle_read_file(&h, "seg-1-0.adms", 0u, rd, sizeof(rd), &got) == ADM_OK &&
              got == sizeof(p1) && memcmp(rd, p1, sizeof(p1)) == 0,
          "cache_upgrade: read_file caches O_RDONLY fd for seg-1-0.adms");
    uint32_t fds_before_up = adm_store_handle_open_fd_count(&h);
    CHECK(adm_store_handle_write_file(&h, "seg-1-0.adms", 0u, p2, sizeof(p2), false) == ADM_OK && !h.poisoned,
          "cache_upgrade: write_file upgrades cached O_RDONLY fd to O_RDWR without EBADF/poison");
    CHECK(adm_store_handle_open_fd_count(&h) == fds_before_up,
          "cache_upgrade: fd count unchanged after O_RDONLY -> O_RDWR upgrade (0 leaked fds)");
    got = 0u;
    CHECK(adm_store_handle_read_file(&h, "seg-1-0.adms", 0u, rd, sizeof(rd), &got) == ADM_OK &&
              got == sizeof(p2) && memcmp(rd, p2, sizeof(p2)) == 0,
          "cache_upgrade: upgraded write persisted new bytes");

    /* (b) Corrupt directory masquerading as engine file must be rejected as ADM_ERR_CORRUPT (not cached!). */
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
    CHECK(adm_encode_name("db_cache", enc_name, sizeof(enc_name)) == ADM_OK, "cache_upgrade: encode name");
    char dir_as_seg[1024];
    snprintf(dir_as_seg, sizeof(dir_as_seg), "%s/%s/ed-%s/seg-9-0.adms", root, enc_name, ed_id);
    CHECK(mkdir(dir_as_seg, 0700) == 0, "cache_upgrade: create directory at seg-9-0.adms");
    uint32_t fds_before_dir = adm_store_handle_open_fd_count(&h);
    CHECK(adm_store_handle_read_file(&h, "seg-9-0.adms", 0u, rd, sizeof(rd), &got) == ADM_ERR_CORRUPT,
          "cache_upgrade: read_file rejects directory at engine filename as ADM_ERR_CORRUPT");
    CHECK(adm_store_handle_open_fd_count(&h) == fds_before_dir,
          "cache_upgrade: failed directory open does not leak/cache fd");
    (void)rmdir(dir_as_seg);

    /* (c) Failed log rotation (corrupt directory at log-2.adml) must preserve active log-1.adml fd & seq! */
    char dir_as_log2[1024];
    snprintf(dir_as_log2, sizeof(dir_as_log2), "%s/%s/ed-%s/log-2.adml", root, enc_name, ed_id);
    CHECK(mkdir(dir_as_log2, 0700) == 0, "cache_upgrade: create directory at log-2.adml");
    CHECK(h.active_log_fd >= 0 && h.active_log_seq == 1u, "cache_upgrade: log-1.adml active before rotation");
    uint8_t frame[32];
    memset(frame, 0xC3, sizeof(frame));
    AdmStatus rst = adm_store_handle_append_log(&h, 2u, 2u, frame, sizeof(frame));
    CHECK(rst != ADM_OK && !h.poisoned, "cache_upgrade: append_log to corrupt log-2.adml fails cleanly");
    CHECK(h.active_log_fd >= 0 && h.active_log_seq == 1u,
          "cache_upgrade: failed rotation preserves prior active_log_fd & active_log_seq=1");
    CHECK(adm_store_handle_append_log(&h, 1u, 2u, frame, sizeof(frame)) == ADM_OK,
          "cache_upgrade: subsequent append to preserved active log-1.adml succeeds");
    (void)rmdir(dir_as_log2);

    adm_store_handle_close(&h);
    CHECK(adm_store_handle_open_fd_count(&h) == 0u, "cache_upgrade: 0 open fds after close");
    free(slot0);
    adm_store_destroy(&st);
    rm_rf_dir(tmpdir);
}

/* --------------------------------------------------------------------------
 * 8. Store-layer R2 mmap bounds/torn/symlink checks & streaming-chunk SIGKILL
 *    (runs under both -DADM_NO_NATIVE_ENGINE ASan/UBSan/Valgrind and full builds)
 * -------------------------------------------------------------------------- */
typedef struct StoreStreamKillCtx {
    int notify_fd;
    const char *match_prefix;
    uint64_t trigger_off;
    size_t partial_bytes;
    int mode; /* 1=partial seg write + kill, 2=pre-manifest kill, 3=post-manifest fdatasync + kill */
    int seen_seg_writes;
    int fired;
} StoreStreamKillCtx;

static StoreStreamKillCtx g_sk_ctx;

static ssize_t crash_matrix_pwrite_hook(int fd, const char *name, const uint8_t *buf, size_t len,
                                        uint64_t off, int *out_errno) {
    if (name != NULL && !g_sk_ctx.fired) {
        if (g_sk_ctx.mode == 1 && strncmp(name, g_sk_ctx.match_prefix, strlen(g_sk_ctx.match_prefix)) == 0 &&
            off >= g_sk_ctx.trigger_off) {
            g_sk_ctx.fired = 1;
            size_t part = (g_sk_ctx.partial_bytes > 0u && g_sk_ctx.partial_bytes < len)
                              ? g_sk_ctx.partial_bytes
                              : (len > 1u ? len / 2u : len);
            if (part > 0u) {
                ssize_t wn = pwrite(fd, buf, part, (off_t)off);
                (void)wn;
            }
            char sig = 'K';
            ssize_t kn = write(g_sk_ctx.notify_fd, &sig, 1u);
            (void)kn;
            close(g_sk_ctx.notify_fd);
            for (;;) pause();
        } else if (g_sk_ctx.mode == 2 && strncmp(name, "seg-", 4u) == 0) {
            g_sk_ctx.seen_seg_writes++;
        } else if (g_sk_ctx.mode == 2 && g_sk_ctx.seen_seg_writes > 0 &&
                   strncmp(name, "manifest.", 9u) == 0) {
            /* Pre-manifest kill: segment is fully written & flushed, kill BEFORE writing manifest slot! */
            g_sk_ctx.fired = 1;
            char sig = 'K';
            ssize_t kn = write(g_sk_ctx.notify_fd, &sig, 1u);
            (void)kn;
            close(g_sk_ctx.notify_fd);
            for (;;) pause();
        } else if (g_sk_ctx.mode == 3 && strncmp(name, "seg-", 4u) == 0) {
            g_sk_ctx.seen_seg_writes++;
        } else if (g_sk_ctx.mode == 3 && g_sk_ctx.seen_seg_writes > 0 &&
                   strncmp(name, "manifest.", 9u) == 0) {
            /* Post-manifest pre-unlink kill: finish manifest pwrite + fdatasync, then pause for SIGKILL! */
            ssize_t wn = pwrite(fd, buf, len, (off_t)off);
            if (wn < 0) {
                *out_errno = errno;
                return wn;
            }
            if ((size_t)wn == len) {
                (void)fdatasync(fd);
                g_sk_ctx.fired = 1;
                char sig = 'K';
                ssize_t kn = write(g_sk_ctx.notify_fd, &sig, 1u);
                (void)kn;
                close(g_sk_ctx.notify_fd);
                for (;;) pause();
            }
            return wn;
        }
    }
    ssize_t n = pwrite(fd, buf, len, (off_t)off);
    if (n < 0) *out_errno = errno;
    return n;
}

static void test_store_mmap_torn_and_streaming_faults(void) {
    char tmpdir[] = "/tmp/adm_flt_mmap_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "store_mmap: mkdtemp");
    char root[512];
    AdmStore st;
    init_test_store(&st, tmpdir, root, sizeof(root));

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf);

    char ed_id[ADM_EDITION_ID_BYTES + 1];
    CHECK(adm_store_create_edition(&st, "db_mmap", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u,
                                   &cf, ed_id, sizeof(ed_id)) == ADM_OK,
          "store_mmap: create_edition");

    AdmStoreHandle h;
    AdmStoreOpenOpts oo = {true, false};
    CHECK(adm_store_open_edition(&st, "db_mmap", &oo, &h) == ADM_OK && h.writable, "store_mmap: open writable");
    CHECK(adm_store_handle_prepare_mutation(&h) == ADM_OK, "store_mmap: prepare mutation");

    /* Write a 1024-byte synthetic ADMS segment via 4 streaming chunks (0, 256, 512, 768). */
    uint8_t seg[1024];
    for (size_t i = 0u; i < sizeof(seg); i++) seg[i] = (uint8_t)((i * 7u + 13u) & 0xFFu);
    memcpy(seg, "ADMS", 4u);
    adm_put_le32(seg + 4, 1u);
    seg[8] = (uint8_t)ADM_SEG_KIND_ROWS;
    uint32_t seg_crc = adm_crc32c(seg, sizeof(seg) - 4u);
    adm_put_le32(seg + sizeof(seg) - 4u, seg_crc);

    for (size_t off = 0u; off < sizeof(seg); off += 256u) {
        CHECK(adm_store_handle_write_file(&h, "seg-1-1.adms", (uint64_t)off, seg + off, 256u, (off == 0u)) == ADM_OK,
              "store_mmap: write 256B streaming chunk");
    }
    CHECK(adm_store_handle_flush_file(&h, "seg-1-1.adms") == ADM_OK, "store_mmap: flush streamed seg-1-1.adms");
    CHECK(adm_store_handle_close_file(&h, "seg-1-1.adms") == ADM_OK, "store_mmap: close cached fd before mmap");

    /* Map via R2 adm_store_handle_mmap_segment and verify exact byte parity + zero FD retention. */
    uint32_t fds_before = adm_store_handle_open_fd_count(&h);
    void *mbase = NULL;
    size_t mlen = 0u;
    CHECK(adm_store_handle_mmap_segment(&h, "seg-1-1.adms", sizeof(seg), ADM_SEG_KIND_ROWS, &mbase, &mlen) == ADM_OK &&
              mbase != NULL && mlen == sizeof(seg) && memcmp(mbase, seg, sizeof(seg)) == 0,
          "store_mmap: mmap_segment returns exact streamed bytes");
    CHECK(adm_store_handle_open_fd_count(&h) == fds_before, "store_mmap: mmap retains 0 FDs");
    if (mbase != NULL) {
        CHECK(munmap(mbase, mlen) == 0, "store_mmap: munmap clean");
    }

    /* Torn/size-mismatch rejection: expected_len != st.st_size fails closed with ADM_ERR_CORRUPT. */
    mbase = NULL;
    mlen = 0u;
    CHECK(adm_store_handle_mmap_segment(&h, "seg-1-1.adms", sizeof(seg) + 17u, ADM_SEG_KIND_ROWS,
                                        &mbase, &mlen) == ADM_ERR_CORRUPT &&
              mbase == NULL,
          "store_mmap: torn size mismatch rejected with ADM_ERR_CORRUPT");

    /* Undersized (< ADM_ADMS_MIN_BYTES) segment fails closed with ADM_ERR_CORRUPT. */
    uint8_t tiny[32];
    memset(tiny, 0xAB, sizeof(tiny));
    CHECK(adm_store_handle_write_file(&h, "seg-2-1.adms", 0u, tiny, sizeof(tiny), true) == ADM_OK &&
              adm_store_handle_flush_file(&h, "seg-2-1.adms") == ADM_OK &&
              adm_store_handle_close_file(&h, "seg-2-1.adms") == ADM_OK,
          "store_mmap: write tiny 32B seg-2-1.adms");
    CHECK(adm_store_handle_mmap_segment(&h, "seg-2-1.adms", sizeof(tiny), ADM_SEG_KIND_ROWS,
                                        &mbase, &mlen) == ADM_ERR_CORRUPT &&
              mbase == NULL,
          "store_mmap: undersized segment rejected with ADM_ERR_CORRUPT");

    /* Symlink masquerading as segment file fails closed with ADM_ERR_CORRUPT via O_NOFOLLOW. */
    char sym_path[1024], tgt_path[1024];
    build_ed_path(&st, "db_mmap", ed_id, "seg-8-1.adms", sym_path, sizeof(sym_path));
    build_ed_path(&st, "db_mmap", ed_id, "seg-1-1.adms", tgt_path, sizeof(tgt_path));
    CHECK(symlink(tgt_path, sym_path) == 0, "store_mmap: create symlink seg-8-1.adms");
    CHECK(adm_store_handle_mmap_segment(&h, "seg-8-1.adms", sizeof(seg), ADM_SEG_KIND_ROWS,
                                        &mbase, &mlen) == ADM_ERR_CORRUPT &&
              mbase == NULL,
          "store_mmap: symlink segment rejected fail-closed with ADM_ERR_CORRUPT");
    (void)unlink(sym_path);
    adm_store_handle_close(&h);

    /* fork()/SIGKILL mid-streaming chunk write at chunk #2 (off == 256) on seg-3-1.adms. */
    {
        int pfd[2] = {-1, -1};
        CHECK(pipe(pfd) == 0, "store_mmap: pipe for mid-stream SIGKILL");
        if (pfd[0] >= 0) {
            pid_t pid = fork();
            if (pid == 0) {
                close(pfd[0]);
                AdmStore cst;
                if (adm_store_init(&cst, root, tmpdir) != ADM_OK) _exit(2);
                cst.faults.override_class = ADM_DUR_CLASS_POWER;
                AdmStoreHandle ch;
                AdmStoreOpenOpts coo = {true, false};
                if (adm_store_open_edition(&cst, "db_mmap", &coo, &ch) != ADM_OK) _exit(3);
                if (adm_store_handle_prepare_mutation(&ch) != ADM_OK) _exit(4);
                memset(&g_sk_ctx, 0, sizeof(g_sk_ctx));
                g_sk_ctx.notify_fd = pfd[1];
                g_sk_ctx.match_prefix = "seg-3-";
                g_sk_ctx.trigger_off = 256u;
                g_sk_ctx.partial_bytes = 73u;
                g_sk_ctx.mode = 1;
                g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
                for (size_t off = 0u; off < sizeof(seg); off += 256u) {
                    (void)adm_store_handle_write_file(&ch, "seg-3-1.adms", (uint64_t)off, seg + off,
                                                      256u, (off == 0u));
                }
                _exit(5);
            }
            close(pfd[1]);
            kill_and_reap(pid, pfd[0], "store_mmap: child killed mid-streaming chunk #2");
        }
    }

    /* Parent reopens cleanly after SIGKILL: partial seg-3-1.adms is torn (rejected by mmap), seg-1-1.adms intact! */
    CHECK(adm_store_open_edition(&st, "db_mmap", &oo, &h) == ADM_OK && h.writable,
          "store_mmap: parent reopens writable after mid-stream SIGKILL");
    uint64_t torn_sz = 0u;
    CHECK(adm_store_handle_file_size(&h, "seg-3-1.adms", &torn_sz) == ADM_OK && torn_sz == 256u + 73u,
          "store_mmap: partial streamed seg-3-1.adms has exact torn byte length 329");
    CHECK(adm_store_handle_mmap_segment(&h, "seg-3-1.adms", sizeof(seg), ADM_SEG_KIND_ROWS,
                                        &mbase, &mlen) == ADM_ERR_CORRUPT,
          "store_mmap: torn seg-3-1.adms rejected by mmap_segment");
    CHECK(adm_store_handle_mmap_segment(&h, "seg-1-1.adms", sizeof(seg), ADM_SEG_KIND_ROWS,
                                        &mbase, &mlen) == ADM_OK &&
              mbase != NULL && memcmp(mbase, seg, sizeof(seg)) == 0,
          "store_mmap: prior durable seg-1-1.adms intact under mmap after SIGKILL");
    if (mbase != NULL) (void)munmap(mbase, mlen);
    CHECK(adm_store_handle_prepare_mutation(&h) == ADM_OK, "store_mmap: prepare mutation before orphan cleanup");
    CHECK(adm_store_handle_delete_file(&h, "seg-3-1.adms") == ADM_OK, "store_mmap: clean up torn orphan seg-3-1.adms");
    adm_store_handle_close(&h);

    free(slot0);
    adm_store_destroy(&st);
    rm_rf_dir(tmpdir);
}

/* ==========================================================================
 * Full-Engine Crash-Matrix Suites (R2 POSIX mmap streaming checkpoints,
 * torn/flipped ADMS & manifest fallback, and ADME v1 sealed crash + rollback)
 * Compiled when linked with profile_core_native.o (+ profile_seal_native.o)
 * ========================================================================== */
#if !defined(ADM_NO_NATIVE_ENGINE)

typedef struct FltBuf {
    uint8_t *data;
    size_t len;
    size_t cap;
} FltBuf;

static void fbuf_init(FltBuf *b, size_t cap) {
    b->data = (uint8_t *)malloc(cap);
    b->len = 0u;
    b->cap = cap;
}

static void fbuf_free(FltBuf *b) {
    free(b->data);
    b->data = NULL;
    b->len = 0u;
    b->cap = 0u;
}

static void fbuf_put(FltBuf *b, const void *p, size_t n) {
    if (b->len + n > b->cap) {
        size_t ncap = b->cap * 2u + n + 256u;
        b->data = (uint8_t *)realloc(b->data, ncap);
        b->cap = ncap;
    }
    memcpy(b->data + b->len, p, n);
    b->len += n;
}

static void fbuf_u8(FltBuf *b, uint8_t v) { fbuf_put(b, &v, 1u); }
static void fbuf_u32(FltBuf *b, uint32_t v) {
    uint8_t t[4];
    adm_put_le32(t, v);
    fbuf_put(b, t, 4u);
}
static void fbuf_i64(FltBuf *b, int64_t v) {
    uint8_t t[8];
    adm_put_le64(t, (uint64_t)v);
    fbuf_put(b, t, 8u);
}
static void fmv_bool(FltBuf *b, bool v) { fbuf_u8(b, v ? 2u : 1u); }
static void fmv_int(FltBuf *b, int64_t v) { fbuf_u8(b, 3u); fbuf_i64(b, v); }
static void fmv_str(FltBuf *b, const char *s) {
    uint32_t n = (uint32_t)strlen(s);
    fbuf_u8(b, 5u);
    fbuf_u32(b, n);
    fbuf_put(b, s, n);
}
static void fmv_bytes(FltBuf *b, const uint8_t *p, size_t n) {
    fbuf_u8(b, 6u);
    fbuf_u32(b, (uint32_t)n);
    if (n > 0u) fbuf_put(b, p, n);
}
static void fmv_list(FltBuf *b, uint32_t cnt) { fbuf_u8(b, 7u); fbuf_u32(b, cnt); }

static void f_finish_admq(FltBuf *msg, uint32_t op, const FltBuf *body) {
    msg->len = 0u;
    uint32_t total = (uint32_t)(16u + body->len + 4u);
    fbuf_put(msg, "ADMQ", 4u);
    fbuf_u32(msg, 1u);
    fbuf_u32(msg, total);
    fbuf_u32(msg, op);
    fbuf_put(msg, body->data, body->len);
    fbuf_u32(msg, adm_crc32c(msg->data, msg->len));
}

typedef struct FltCur {
    const uint8_t *p;
    size_t len;
    size_t pos;
} FltCur;

static bool f_admr_ok(const uint8_t *resp, size_t len, uint32_t *out_st, FltCur *cur) {
    if (len < 21u || memcmp(resp, "ADMR", 4u) != 0) return false;
    if (adm_get_le32(resp + 4) != 1u || adm_get_le32(resp + 8) != (uint32_t)len) return false;
    if (adm_get_le32(resp + len - 4u) != adm_crc32c(resp, len - 4u)) return false;
    *out_st = adm_get_le32(resp + 12);
    cur->p = resp + 16;
    cur->len = len - 20u;
    cur->pos = 0u;
    return true;
}

static bool fmv_rd_list(FltCur *c, uint32_t *cnt) {
    if (c->pos + 5u > c->len || c->p[c->pos] != 7u) return false;
    *cnt = adm_get_le32(c->p + c->pos + 1u);
    c->pos += 5u;
    return true;
}
static bool fmv_rd_bool(FltCur *c, bool *v) {
    if (c->pos + 1u > c->len || (c->p[c->pos] != 1u && c->p[c->pos] != 2u)) return false;
    *v = (c->p[c->pos] == 2u);
    c->pos += 1u;
    return true;
}
static bool fmv_rd_int(FltCur *c, int64_t *v) {
    if (c->pos + 9u > c->len || c->p[c->pos] != 3u) return false;
    *v = (int64_t)adm_get_le64(c->p + c->pos + 1u);
    c->pos += 9u;
    return true;
}
static bool fmv_rd_str(FltCur *c, const uint8_t **out_p, size_t *out_n) {
    if (c->pos + 5u > c->len || c->p[c->pos] != 5u) return false;
    uint32_t n = adm_get_le32(c->p + c->pos + 1u);
    c->pos += 5u;
    if (c->pos + n > c->len) return false;
    *out_p = c->p + c->pos;
    *out_n = n;
    c->pos += n;
    return true;
}

static void f_build_create_table(FltBuf *msg, const char *tbl_name, int64_t dur_mode,
                                 int64_t heap_budget, const uint8_t salt[8]) {
    FltBuf body;
    fbuf_init(&body, 1024u);
    fmv_list(&body, 9u);
    fmv_list(&body, 1u);
      fmv_list(&body, 7u);
      fmv_int(&body, 1);
      fmv_str(&body, tbl_name);
      fmv_int(&body, 1);
      fmv_str(&body, "id");
      fmv_int(&body, 0);
      fmv_int(&body, 0);
      fmv_list(&body, 3u);
        fmv_list(&body, 9u); fmv_int(&body, 1); fmv_str(&body, "id"); fmv_int(&body, 0);
        fmv_bool(&body, false); fmv_bool(&body, false); fmv_int(&body, 0);
        fmv_bool(&body, false); fmv_int(&body, 0); fmv_int(&body, 0);
        fmv_list(&body, 9u); fmv_int(&body, 2); fmv_str(&body, "title"); fmv_int(&body, 3);
        fmv_bool(&body, false); fmv_bool(&body, false); fmv_int(&body, 0);
        fmv_bool(&body, false); fmv_int(&body, 0); fmv_int(&body, 0);
        fmv_list(&body, 9u); fmv_int(&body, 3); fmv_str(&body, "rank"); fmv_int(&body, 0);
        fmv_bool(&body, false); fmv_bool(&body, false); fmv_int(&body, 0);
        fmv_bool(&body, false); fmv_int(&body, 0); fmv_int(&body, 0);
    fmv_int(&body, 1);
    fmv_int(&body, dur_mode);
    fmv_int(&body, ADM_DUR_CLASS_POWER);
    fmv_int(&body, heap_budget);
    fmv_int(&body, 0);
    fmv_int(&body, 1);
    fmv_bytes(&body, salt, 8u);
    fmv_int(&body, 1);
    f_finish_admq(msg, 1u, &body);
    fbuf_free(&body);
}

static bool f_write_row(AdmDbHandle *db, int64_t pk, const char *title, int64_t rank,
                        int32_t explicit_flush, uint8_t *resp, size_t rcap) {
    FltBuf body, req;
    fbuf_init(&body, strlen(title) + 256u);
    fbuf_init(&req, strlen(title) + 320u);
    fmv_list(&body, 3u);
    fmv_list(&body, 1u);
      fmv_list(&body, 3u);
      fmv_int(&body, 1); /* insert */
      fmv_int(&body, 1); /* tid */
      fmv_list(&body, 2u);
        fmv_int(&body, pk);
        fmv_list(&body, 3u);
          fmv_int(&body, pk);
          fmv_str(&body, title);
          fmv_int(&body, rank);
    fmv_int(&body, INT64_C(64) * 1024 * 1024);
    fmv_int(&body, 2000 + pk);
    f_finish_admq(&req, 16u, &body);
    fbuf_free(&body);
    size_t rlen = 0u;
    int32_t st = adm_db_write_raw(db, req.data, req.len, explicit_flush, resp, rcap, &rlen);
    fbuf_free(&req);
    uint32_t ast = 999u;
    FltCur cur;
    return st == ADM_OK && f_admr_ok(resp, rlen, &ast, &cur) && ast == 0u;
}

static bool f_check_row(AdmDbHandle *db, int64_t pk, const char *expect_title, int64_t expect_rank,
                        uint8_t *resp, size_t rcap) {
    FltBuf body, req;
    fbuf_init(&body, 64u);
    fbuf_init(&req, 96u);
    fmv_list(&body, 2u);
    fmv_int(&body, 1);
    fmv_int(&body, pk);
    f_finish_admq(&req, 18u, &body);
    fbuf_free(&body);
    size_t rlen = 0u;
    int32_t st = adm_db_exec_raw(db, req.data, req.len, resp, rcap, &rlen);
    fbuf_free(&req);
    uint32_t ast = 999u;
    FltCur cur;
    if (st != ADM_OK || !f_admr_ok(resp, rlen, &ast, &cur) || ast != 0u) return false;
    uint32_t cnt = 0u, rcnt = 0u, vcnt = 0u;
    bool found = false;
    int64_t got_pk = 0, got_id = 0, got_rank = 0;
    const uint8_t *tp = NULL;
    size_t tn = 0u;
    if (!fmv_rd_list(&cur, &cnt) || cnt != 2u || !fmv_rd_bool(&cur, &found) || !found) return false;
    if (!fmv_rd_list(&cur, &rcnt) || rcnt != 2u || !fmv_rd_int(&cur, &got_pk) || got_pk != pk) return false;
    if (!fmv_rd_list(&cur, &vcnt) || vcnt != 3u || !fmv_rd_int(&cur, &got_id) || got_id != pk) return false;
    if (!fmv_rd_str(&cur, &tp, &tn) || tn != strlen(expect_title) || memcmp(tp, expect_title, tn) != 0) return false;
    if (!fmv_rd_int(&cur, &got_rank) || got_rank != expect_rank) return false;
    return true;
}

static void f_make_big_title(char *buf, size_t len, int64_t pk) {
    memset(buf, (int)('a' + (pk % 26)), len);
    buf[0] = (char)('A' + ((pk * 3) % 26));
    buf[len - 1u] = (char)('0' + (pk % 10));
    buf[len] = '\0';
}

static bool f_find_edition_dir(const char *root, const char *db_name, char *out_dir, size_t cap) {
    char enc[ADM_MAX_ENC_NAME_BYTES + 1];
    if (adm_encode_name(db_name, enc, sizeof(enc)) != ADM_OK) return false;
    char db_dir[1024];
    snprintf(db_dir, sizeof(db_dir), "%s/%s", root, enc);
    DIR *dp = opendir(db_dir);
    if (dp == NULL) return false;
    bool found = false;
    struct dirent *de = NULL;
    while ((de = readdir(dp)) != NULL) {
        if (strncmp(de->d_name, "ed-", 3u) == 0) {
            snprintf(out_dir, cap, "%s/%s", db_dir, de->d_name);
            found = true;
            break;
        }
    }
    closedir(dp);
    return found;
}

static bool f_find_latest_seg(const char *ed_dir, char *out_path, size_t cap) {
    DIR *dp = opendir(ed_dir);
    if (dp == NULL) return false;
    char best[256];
    best[0] = '\0';
    struct dirent *de = NULL;
    while ((de = readdir(dp)) != NULL) {
        if (strncmp(de->d_name, "seg-", 4u) == 0 && strstr(de->d_name, ".adms") != NULL) {
            if (best[0] == '\0' || strcmp(de->d_name, best) > 0) {
                snprintf(best, sizeof(best), "%s", de->d_name);
            }
        }
    }
    closedir(dp);
    if (best[0] == '\0') return false;
    snprintf(out_path, cap, "%s/%s", ed_dir, best);
    return true;
}

static bool f_flip_file_byte(const char *path, off_t off) {
    int fd = open(path, O_RDWR | O_CLOEXEC);
    if (fd < 0) return false;
    uint8_t b = 0u;
    bool ok = (pread(fd, &b, 1u, off) == 1);
    if (ok) {
        b ^= 0xFFu;
        ok = (pwrite(fd, &b, 1u, off) == 1);
    }
    close(fd);
    return ok;
}

static bool f_copy_file(const char *src, const char *dst) {
    int sfd = open(src, O_RDONLY | O_CLOEXEC);
    if (sfd < 0) return false;
    int dfd = open(dst, O_CREAT | O_TRUNC | O_WRONLY | O_CLOEXEC, 0600);
    if (dfd < 0) {
        close(sfd);
        return false;
    }
    uint8_t buf[4096];
    bool ok = true;
    for (;;) {
        ssize_t nr = read(sfd, buf, sizeof(buf));
        if (nr == 0) break;
        if (nr < 0) {
            ok = false;
            break;
        }
        if (write(dfd, buf, (size_t)nr) != nr) {
            ok = false;
            break;
        }
    }
    close(dfd);
    close(sfd);
    return ok;
}

typedef struct ChildPhaseReport {
    int checks;
    int fails;
    uint64_t out_u64;
} ChildPhaseReport;

static uint64_t run_phase_in_child(uint64_t (*fn)(void *), void *ctx, const char *label) {
    int pfd[2] = {-1, -1};
    if (pipe(pfd) != 0) {
        CHECK(0, label);
        return 0u;
    }
    pid_t pid = fork();
    if (pid < 0) {
        close(pfd[0]);
        close(pfd[1]);
        CHECK(0, label);
        return 0u;
    }
    if (pid == 0) {
        close(pfd[0]);
        g_checks = 0;
        g_fails = 0;
        ChildPhaseReport rep;
        rep.out_u64 = fn(ctx);
        rep.checks = g_checks;
        rep.fails = g_fails;
        ssize_t wn = write(pfd[1], &rep, sizeof(rep));
        (void)wn;
        close(pfd[1]);
        _exit(rep.fails == 0 ? 0 : 1);
    }
    close(pfd[1]);
    ChildPhaseReport rep;
    memset(&rep, 0, sizeof(rep));
    ssize_t rn = read(pfd[0], &rep, sizeof(rep));
    close(pfd[0]);
    int wst = 0;
    pid_t wp = waitpid(pid, &wst, 0);
    g_checks += rep.checks;
    g_fails += rep.fails;
    CHECK(rn == (ssize_t)sizeof(rep) && wp == pid && WIFEXITED(wst) && WEXITSTATUS(wst) == 0, label);
    return rep.out_u64;
}

static AdmShell *f_open_direct_shell(const AdmConfig *cfg, bool enable_mmap) {
    AdmShell *sh = NULL;
    if (adm_shell_create_direct(cfg, &sh) != ADM_OK || sh == NULL) return NULL;
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;
    if (enable_mmap && adm_shell_set_mmap_enabled(sh, true) != ADM_OK) {
        (void)adm_shell_destroy(sh);
        return NULL;
    }
    return sh;
}

/* --------------------------------------------------------------------------
 * 9. Full-engine R2 POSIX mmap streaming checkpoint (>3 MiB multi-chunk)
 *    fork()/SIGKILL crash matrix: mid-chunk, pre-manifest, post-manifest pre-unlink
 * -------------------------------------------------------------------------- */
typedef struct R2StreamCtx {
    AdmConfig cfg;
    uint64_t mgen1;
} R2StreamCtx;

static uint64_t r2_stream_phase0(void *vctx) {
    R2StreamCtx *c = (R2StreamCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    const size_t BIG_LEN = 256000u; /* 14 * 250 KiB = ~3.5 MiB -> triggers >3 MiB streaming checkpoint! */
    char *big = (char *)malloc(BIG_LEN + 1u);
    AdmShell *sh = f_open_direct_shell(&c->cfg, true);
    CHECK(resp != NULL && big != NULL && sh != NULL, "r2_stream_ckpt: phase0 init");
    if (resp != NULL && big != NULL && sh != NULL) {
        FltBuf cre;
        fbuf_init(&cre, 1024u);
        uint8_t salt[8] = {11, 22, 33, 44, 55, 66, 77, 88};
        f_build_create_table(&cre, "stream_tbl", ADM_DUR_MODE_FULL, INT64_C(32) * 1024 * 1024, salt);
        size_t rlen = 0u;
        CHECK(adm_db_create(sh, "db_r2_stream", ADM_DUR_MODE_FULL, UINT64_C(32) * 1024u * 1024u,
                            cre.data, cre.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
              "r2_stream_ckpt: adm_db_create");
        fbuf_free(&cre);

        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open(sh, "db_r2_stream", 1, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "r2_stream_ckpt: open writable");
        if (db != NULL) {
            for (int64_t pk = 1; pk <= 14; pk++) {
                f_make_big_title(big, BIG_LEN, pk);
                CHECK(f_write_row(db, pk, big, pk * 10, 0, resp, ADM_ADMR_MAX_BYTES),
                      "r2_stream_ckpt: insert 250 KiB row");
            }
            uint64_t fl = 0u;
            CHECK(adm_db_flush(db, &fl) == ADM_OK && fl >= 14u, "r2_stream_ckpt: flush 14 rows");
            CHECK(adm_db_close(db) == ADM_OK, "r2_stream_ckpt: close before crash A");
        }
        CHECK(adm_shell_destroy(sh) == ADM_OK, "r2_stream_ckpt: destroy shell phase0");
    }
    free(big);
    free(resp);
    return 0u;
}

static uint64_t r2_stream_after_a(void *vctx) {
    R2StreamCtx *c = (R2StreamCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    const size_t BIG_LEN = 256000u;
    char *big = (char *)malloc(BIG_LEN + 1u);
    AdmShell *sh = f_open_direct_shell(&c->cfg, true);
    uint64_t mgen1 = 0u;
    CHECK(resp != NULL && big != NULL && sh != NULL, "r2_stream_ckpt: shell after A");
    if (resp != NULL && big != NULL && sh != NULL) {
        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open(sh, "db_r2_stream", 1, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "r2_stream_ckpt: reopen writable after mid-stream SIGKILL (zero orphaned locks)");
        if (db != NULL) {
            bool all_ok = true;
            for (int64_t pk = 1; pk <= 14; pk++) {
                f_make_big_title(big, BIG_LEN, pk);
                if (!f_check_row(db, pk, big, pk * 10, resp, ADM_ADMR_MAX_BYTES)) all_ok = false;
            }
            CHECK(all_ok, "r2_stream_ckpt: exact row parity on all 14 rows after mid-stream SIGKILL");
            size_t clen = 0u;
            CHECK(adm_db_maintain_checkpoint(db, resp, ADM_ADMR_MAX_BYTES, &clen) == ADM_OK,
                  "r2_stream_ckpt: streamed checkpoint #1 succeeds after recovery");
            CHECK(adm_db_mapped_segment_count(db) >= 1u, "r2_stream_ckpt: R2 mmap active after checkpoint #1");
            CHECK(adm_db_manifest_generation(db, &mgen1) == ADM_OK && mgen1 >= 2u, "r2_stream_ckpt: record mgen1");
            for (int64_t pk = 15; pk <= 16; pk++) {
                f_make_big_title(big, BIG_LEN, pk);
                CHECK(f_write_row(db, pk, big, pk * 10, 1, resp, ADM_ADMR_MAX_BYTES),
                      "r2_stream_ckpt: write post-ckpt1 row");
            }
            CHECK(adm_db_close(db) == ADM_OK, "r2_stream_ckpt: close before crash B");
        }
        CHECK(adm_shell_destroy(sh) == ADM_OK, "r2_stream_ckpt: destroy shell after A");
    }
    free(big);
    free(resp);
    return mgen1;
}

static uint64_t r2_stream_after_b(void *vctx) {
    R2StreamCtx *c = (R2StreamCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    const size_t BIG_LEN = 256000u;
    char *big = (char *)malloc(BIG_LEN + 1u);
    AdmShell *sh = f_open_direct_shell(&c->cfg, true);
    CHECK(resp != NULL && big != NULL && sh != NULL, "r2_stream_ckpt: shell after B");
    if (resp != NULL && big != NULL && sh != NULL) {
        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open(sh, "db_r2_stream", 1, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "r2_stream_ckpt: reopen writable after pre-manifest SIGKILL");
        if (db != NULL) {
            CHECK(adm_db_mapped_segment_count(db) >= 1u, "r2_stream_ckpt: R2 mmap attached seg #1 after crash B");
            bool all_ok = true;
            for (int64_t pk = 1; pk <= 16; pk++) {
                f_make_big_title(big, BIG_LEN, pk);
                if (!f_check_row(db, pk, big, pk * 10, resp, ADM_ADMR_MAX_BYTES)) all_ok = false;
            }
            CHECK(all_ok, "r2_stream_ckpt: exact row parity on all 16 rows after pre-manifest SIGKILL");
            CHECK(adm_db_close(db) == ADM_OK, "r2_stream_ckpt: close before crash C");
        }
        CHECK(adm_shell_destroy(sh) == ADM_OK, "r2_stream_ckpt: destroy shell after B");
    }
    free(big);
    free(resp);
    return 0u;
}

static uint64_t r2_stream_after_c(void *vctx) {
    R2StreamCtx *c = (R2StreamCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    const size_t BIG_LEN = 256000u;
    char *big = (char *)malloc(BIG_LEN + 1u);
    AdmShell *sh = f_open_direct_shell(&c->cfg, true);
    CHECK(resp != NULL && big != NULL && sh != NULL, "r2_stream_ckpt: shell after C");
    if (resp != NULL && big != NULL && sh != NULL) {
        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open(sh, "db_r2_stream", 1, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "r2_stream_ckpt: reopen writable after post-manifest pre-unlink SIGKILL");
        if (db != NULL) {
            uint64_t mgen2 = 0u;
            CHECK(adm_db_manifest_generation(db, &mgen2) == ADM_OK && mgen2 > c->mgen1,
                  "r2_stream_ckpt: durable manifest generation advanced after crash C");
            CHECK(adm_db_mapped_segment_count(db) >= 1u, "r2_stream_ckpt: R2 mmap attached new seg after crash C");
            bool all_ok = true;
            for (int64_t pk = 1; pk <= 16; pk++) {
                f_make_big_title(big, BIG_LEN, pk);
                if (!f_check_row(db, pk, big, pk * 10, resp, ADM_ADMR_MAX_BYTES)) all_ok = false;
            }
            CHECK(all_ok, "r2_stream_ckpt: exact row parity on all 16 rows after post-manifest pre-unlink SIGKILL");
            CHECK(adm_db_close(db) == ADM_OK, "r2_stream_ckpt: final close");
        }
        CHECK(adm_db_destroy(sh, "db_r2_stream") == ADM_OK, "r2_stream_ckpt: destroy");
        CHECK(adm_shell_destroy(sh) == ADM_OK, "r2_stream_ckpt: destroy shell after C");
    }
    free(big);
    free(resp);
    return 0u;
}

static void test_r2_mmap_streaming_checkpoint_sigkill_matrix(void) {
    char tmpdir[] = "/tmp/adm_flt_r2ckpt_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "r2_stream_ckpt: mkdtemp");
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", tmpdir);

    R2StreamCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    ctx.cfg.root_dir = root;
    ctx.cfg.container_dir = tmpdir;
    ctx.cfg.process_budget_bytes = UINT64_C(64) * 1024u * 1024u;
    ctx.cfg.max_open_slots = 8u;

    (void)run_phase_in_child(r2_stream_phase0, &ctx, "r2_stream_ckpt: phase0 child exited cleanly");

    /* Crash A: fork()/SIGKILL mid-streaming checkpoint on 2nd 1 MiB chunk (off >= 1048576)! */
    {
        int pfd[2] = {-1, -1};
        CHECK(pipe(pfd) == 0, "r2_stream_ckpt: pipe A");
        if (pfd[0] >= 0) {
            pid_t pid = fork();
            if (pid == 0) {
                close(pfd[0]);
                uint8_t *cresp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
                AdmShell *csh = f_open_direct_shell(&ctx.cfg, true);
                if (cresp == NULL || csh == NULL) _exit(2);
                AdmDbHandle *cdb = NULL;
                int32_t cw = 0, cd = 0;
                if (adm_db_open(csh, "db_r2_stream", 1, &cdb, &cw, &cd) != ADM_OK) _exit(3);
                memset(&g_sk_ctx, 0, sizeof(g_sk_ctx));
                g_sk_ctx.notify_fd = pfd[1];
                g_sk_ctx.match_prefix = "seg-";
                g_sk_ctx.trigger_off = 1048576u; /* 2nd streaming 1 MiB chunk! */
                g_sk_ctx.partial_bytes = 4096u;
                g_sk_ctx.mode = 1;
                g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
                size_t clen = 0u;
                (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
                _exit(4);
            }
            close(pfd[1]);
            kill_and_reap(pid, pfd[0], "r2_stream_ckpt: child killed mid-streaming chunk #2 (>=1 MiB)");
        }
    }

    ctx.mgen1 = run_phase_in_child(r2_stream_after_a, &ctx, "r2_stream_ckpt: after-A recovery child exited cleanly");

    /* Crash B: fork()/SIGKILL pre-manifest (after full streamed segment #2 write & flush, BEFORE manifest!). */
    {
        int pfd[2] = {-1, -1};
        CHECK(pipe(pfd) == 0, "r2_stream_ckpt: pipe B");
        if (pfd[0] >= 0) {
            pid_t pid = fork();
            if (pid == 0) {
                close(pfd[0]);
                uint8_t *cresp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
                AdmShell *csh = f_open_direct_shell(&ctx.cfg, true);
                if (cresp == NULL || csh == NULL) _exit(2);
                AdmDbHandle *cdb = NULL;
                int32_t cw = 0, cd = 0;
                if (adm_db_open(csh, "db_r2_stream", 1, &cdb, &cw, &cd) != ADM_OK) _exit(3);
                memset(&g_sk_ctx, 0, sizeof(g_sk_ctx));
                g_sk_ctx.notify_fd = pfd[1];
                g_sk_ctx.mode = 2; /* pre-manifest kill */
                g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
                size_t clen = 0u;
                (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
                _exit(4);
            }
            close(pfd[1]);
            kill_and_reap(pid, pfd[0], "r2_stream_ckpt: child killed pre-manifest after full segment write");
        }
    }

    (void)run_phase_in_child(r2_stream_after_b, &ctx, "r2_stream_ckpt: after-B recovery child exited cleanly");

    /* Crash C: fork()/SIGKILL post-manifest pre-unlink (manifest durable on disk, killed before unlink!). */
    {
        int pfd[2] = {-1, -1};
        CHECK(pipe(pfd) == 0, "r2_stream_ckpt: pipe C");
        if (pfd[0] >= 0) {
            pid_t pid = fork();
            if (pid == 0) {
                close(pfd[0]);
                uint8_t *cresp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
                AdmShell *csh = f_open_direct_shell(&ctx.cfg, true);
                if (cresp == NULL || csh == NULL) _exit(2);
                AdmDbHandle *cdb = NULL;
                int32_t cw = 0, cd = 0;
                if (adm_db_open(csh, "db_r2_stream", 1, &cdb, &cw, &cd) != ADM_OK) _exit(3);
                memset(&g_sk_ctx, 0, sizeof(g_sk_ctx));
                g_sk_ctx.notify_fd = pfd[1];
                g_sk_ctx.mode = 3; /* post-manifest fdatasync, pre-unlink kill */
                g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
                size_t clen = 0u;
                (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
                _exit(4);
            }
            close(pfd[1]);
            kill_and_reap(pid, pfd[0], "r2_stream_ckpt: child killed post-manifest pre-unlink");
        }
    }

    (void)run_phase_in_child(r2_stream_after_c, &ctx, "r2_stream_ckpt: after-C recovery child exited cleanly");
    rm_rf_dir(tmpdir);
}

/* --------------------------------------------------------------------------
 * 10. Torn/truncated ADMS segment + flipped CRC + flipped manifest slot under R2 mmap
 * -------------------------------------------------------------------------- */
static uint64_t r2_corrupt_phase0(void *vctx) {
    AdmConfig *cfg = (AdmConfig *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    AdmShell *sh = f_open_direct_shell(cfg, true);
    CHECK(resp != NULL && sh != NULL, "r2_corrupt: create shell");
    if (resp != NULL && sh != NULL) {
        FltBuf cre;
        fbuf_init(&cre, 1024u);
        uint8_t salt[8] = {1, 3, 5, 7, 9, 11, 13, 15};
        f_build_create_table(&cre, "cor_tbl", ADM_DUR_MODE_FULL, INT64_C(8) * 1024 * 1024, salt);
        size_t rlen = 0u;
        CHECK(adm_db_create(sh, "db_r2_cor", ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                            cre.data, cre.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
              "r2_corrupt: create DB");
        fbuf_free(&cre);

        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open(sh, "db_r2_cor", 1, &db, &w, &d) == ADM_OK && db != NULL, "r2_corrupt: open");
        if (db != NULL) {
            for (int64_t pk = 1; pk <= 6; pk++) {
                char title[32];
                snprintf(title, sizeof(title), "row-%lld", (long long)pk);
                CHECK(f_write_row(db, pk, title, pk * 100, 1, resp, ADM_ADMR_MAX_BYTES), "r2_corrupt: write 1..6");
            }
            size_t clen = 0u;
            CHECK(adm_db_maintain_checkpoint(db, resp, ADM_ADMR_MAX_BYTES, &clen) == ADM_OK, "r2_corrupt: ckpt #1");
            for (int64_t pk = 7; pk <= 10; pk++) {
                char title[32];
                snprintf(title, sizeof(title), "row-%lld", (long long)pk);
                CHECK(f_write_row(db, pk, title, pk * 100, 1, resp, ADM_ADMR_MAX_BYTES), "r2_corrupt: write 7..10");
            }
            CHECK(adm_db_close(db) == ADM_OK, "r2_corrupt: close before fork");
        }
        CHECK(adm_shell_destroy(sh) == ADM_OK, "r2_corrupt: destroy shell phase0");
    }
    free(resp);
    return 0u;
}

static uint64_t r2_corrupt_subcase_a(void *vctx) {
    AdmConfig *cfg = (AdmConfig *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    AdmShell *sh = f_open_direct_shell(cfg, true);
    CHECK(resp != NULL && sh != NULL, "r2_corrupt: shell A");
    if (resp != NULL && sh != NULL) {
        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open(sh, "db_r2_cor", 1, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "r2_corrupt: flipped newer manifest slot falls back cleanly to prior valid slot under R2 mmap");
        if (db != NULL) {
            CHECK(adm_db_mapped_segment_count(db) >= 1u, "r2_corrupt: prior valid segment mapped under R2 mmap");
            bool all_ok = true;
            for (int64_t pk = 1; pk <= 10; pk++) {
                char title[32];
                snprintf(title, sizeof(title), "row-%lld", (long long)pk);
                if (!f_check_row(db, pk, title, pk * 100, resp, ADM_ADMR_MAX_BYTES)) all_ok = false;
            }
            CHECK(all_ok, "r2_corrupt: all 10 rows intact after manifest-slot fallback under R2 mmap");
            size_t clen = 0u;
            CHECK(adm_db_maintain_checkpoint(db, resp, ADM_ADMR_MAX_BYTES, &clen) == ADM_OK,
                  "r2_corrupt: clean checkpoint after fallback");
            CHECK(adm_db_close(db) == ADM_OK, "r2_corrupt: close after fallback");
        }
        CHECK(adm_shell_destroy(sh) == ADM_OK, "r2_corrupt: destroy shell A");
    }
    free(resp);
    return 0u;
}

typedef struct R2CorruptOpenCtx {
    AdmConfig cfg;
    const char *seg_path;
    off_t seg_size;
} R2CorruptOpenCtx;

static uint64_t r2_corrupt_subcases_bcd(void *vctx) {
    R2CorruptOpenCtx *c = (R2CorruptOpenCtx *)vctx;
    AdmShell *sh = f_open_direct_shell(&c->cfg, true);
    CHECK(sh != NULL, "r2_corrupt: shell BCD");
    if (sh != NULL) {
        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        /* Subcase B: Flip final CRC byte in active ADMS segment -> fail-closed ADM_ERR_CORRUPT. */
        CHECK(f_flip_file_byte(c->seg_path, c->seg_size - 1), "r2_corrupt: flip CRC byte in ADMS segment");
        CHECK(adm_db_open(sh, "db_r2_cor", 0, &db, &w, &d) == ADM_ERR_CORRUPT && db == NULL,
              "r2_corrupt: flipped ADMS CRC byte under R2 mmap fails closed with ADM_ERR_CORRUPT");

        /* Subcase C: Restore CRC byte, flip middle payload byte -> fail-closed ADM_ERR_CORRUPT. */
        CHECK(f_flip_file_byte(c->seg_path, c->seg_size - 1), "r2_corrupt: restore CRC byte");
        CHECK(f_flip_file_byte(c->seg_path, 90), "r2_corrupt: flip payload byte in ADMS segment");
        CHECK(adm_db_open(sh, "db_r2_cor", 0, &db, &w, &d) == ADM_ERR_CORRUPT && db == NULL,
              "r2_corrupt: flipped ADMS payload byte under R2 mmap fails closed with ADM_ERR_CORRUPT");

        /* Subcase D: Restore payload byte, truncate active ADMS segment by 17B -> fail-closed ADM_ERR_CORRUPT. */
        CHECK(f_flip_file_byte(c->seg_path, 90), "r2_corrupt: restore payload byte");
        CHECK(truncate(c->seg_path, c->seg_size - 17) == 0, "r2_corrupt: truncate active ADMS segment by 17B");
        CHECK(adm_db_open(sh, "db_r2_cor", 0, &db, &w, &d) == ADM_ERR_CORRUPT && db == NULL,
              "r2_corrupt: truncated ADMS segment under R2 mmap fails closed with ADM_ERR_CORRUPT");

        CHECK(adm_shell_destroy(sh) == ADM_OK, "r2_corrupt: destroy shell BCD");
    }
    return 0u;
}

static void test_r2_mmap_corrupt_seg_and_manifest_fallback(void) {
    char tmpdir[] = "/tmp/adm_flt_r2cor_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "r2_corrupt: mkdtemp");
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", tmpdir);

    AdmConfig cfg = {root, tmpdir, UINT64_C(64) * 1024u * 1024u, 8u, 0u};
    (void)run_phase_in_child(r2_corrupt_phase0, &cfg, "r2_corrupt: phase0 child exited cleanly");

    /* Fork child to write checkpoint #2 manifest and SIGKILL post-manifest pre-unlink
     * so BOTH checkpoint #1's segment AND checkpoint #2's segment remain on disk! */
    {
        int pfd[2] = {-1, -1};
        CHECK(pipe(pfd) == 0, "r2_corrupt: pipe");
        if (pfd[0] >= 0) {
            pid_t pid = fork();
            if (pid == 0) {
                close(pfd[0]);
                uint8_t *cresp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
                AdmShell *csh = f_open_direct_shell(&cfg, true);
                if (cresp == NULL || csh == NULL) _exit(2);
                AdmDbHandle *cdb = NULL;
                int32_t cw = 0, cd = 0;
                if (adm_db_open(csh, "db_r2_cor", 1, &cdb, &cw, &cd) != ADM_OK) _exit(3);
                memset(&g_sk_ctx, 0, sizeof(g_sk_ctx));
                g_sk_ctx.notify_fd = pfd[1];
                g_sk_ctx.mode = 3; /* post-manifest pre-unlink */
                g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
                size_t clen = 0u;
                (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
                _exit(4);
            }
            close(pfd[1]);
            kill_and_reap(pid, pfd[0], "r2_corrupt: child killed post-manifest pre-unlink");
        }
    }

    char ed_dir[1024], m0_path[1400], m1_path[1400];
    CHECK(f_find_edition_dir(root, "db_r2_cor", ed_dir, sizeof(ed_dir)), "r2_corrupt: locate edition dir");
    snprintf(m0_path, sizeof(m0_path), "%s/manifest.0", ed_dir);
    snprintf(m1_path, sizeof(m1_path), "%s/manifest.1", ed_dir);

    /* Determine which manifest slot holds the higher generation and corrupt it! */
    uint64_t g0 = 0u, g1 = 0u;
    {
        uint8_t hdr[16];
        int fd0 = open(m0_path, O_RDONLY | O_CLOEXEC);
        if (fd0 >= 0) {
            if (pread(fd0, hdr, 16u, 0) == 16) g0 = adm_get_le64(hdr + 8);
            close(fd0);
        }
        int fd1 = open(m1_path, O_RDONLY | O_CLOEXEC);
        if (fd1 >= 0) {
            if (pread(fd1, hdr, 16u, 0) == 16) g1 = adm_get_le64(hdr + 8);
            close(fd1);
        }
    }
    const char *newer_slot = (g1 >= g0) ? m1_path : m0_path;
    CHECK(g0 > 0u && g1 > 0u && g0 != g1, "r2_corrupt: both manifest slots hold distinct live generations");
    CHECK(f_flip_file_byte(newer_slot, 40), "r2_corrupt: flip byte in newer manifest slot");

    (void)run_phase_in_child(r2_corrupt_subcase_a, &cfg, "r2_corrupt: subcase A child exited cleanly");

    char seg_path[1400];
    CHECK(f_find_latest_seg(ed_dir, seg_path, sizeof(seg_path)), "r2_corrupt: locate active ADMS segment");
    struct stat sst;
    CHECK(stat(seg_path, &sst) == 0 && sst.st_size >= (off_t)ADM_ADMS_MIN_BYTES, "r2_corrupt: stat active seg");

    R2CorruptOpenCtx bcd_ctx = {cfg, seg_path, sst.st_size};
    (void)run_phase_in_child(r2_corrupt_subcases_bcd, &bcd_ctx, "r2_corrupt: subcases B/C/D child exited cleanly");
    rm_rf_dir(tmpdir);
}

#if defined(ADM_HAS_SEAL)
/* --------------------------------------------------------------------------
 * 11. ADME v1 Sealed Checkpoint + Sealed Log Append fork()/SIGKILL Crash Matrix
 *     + Genuine Saved-Manifest minGeneration Rollback Verification
 * -------------------------------------------------------------------------- */
typedef struct SealCrashCtx {
    AdmConfig cfg;
    AdmSealKeyConfig scfg;
    uint64_t mgen1;
    uint64_t mgen2;
    const char *m0_path;
    const char *m1_path;
    const char *bak0;
    const char *bak1;
} SealCrashCtx;

static uint64_t seal_crash_phase0(void *vctx) {
    SealCrashCtx *c = (SealCrashCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    AdmShell *sh = f_open_direct_shell(&c->cfg, false);
    uint64_t mgen1 = 0u;
    CHECK(resp != NULL && sh != NULL, "seal_crash: create shell");
    if (resp != NULL && sh != NULL) {
        FltBuf cre;
        fbuf_init(&cre, 1024u);
        uint8_t salt[8] = {9, 8, 7, 6, 5, 4, 3, 2};
        f_build_create_table(&cre, "sealed_tbl", ADM_DUR_MODE_FULL, INT64_C(8) * 1024 * 1024, salt);
        size_t rlen = 0u;
        CHECK(adm_db_create_sealed(sh, "db_seal_crash", ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u,
                                   &c->scfg, cre.data, cre.len, resp, ADM_ADMR_MAX_BYTES, &rlen) == ADM_OK,
              "seal_crash: create_sealed");
        fbuf_free(&cre);

        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open_sealed(sh, "db_seal_crash", 1, &c->scfg, &db, &w, &d) == ADM_OK && db != NULL,
              "seal_crash: open_sealed #1");
        if (db != NULL) {
            for (int64_t pk = 1; pk <= 5; pk++) {
                char title[32];
                snprintf(title, sizeof(title), "srow-%lld", (long long)pk);
                CHECK(f_write_row(db, pk, title, pk * 10, 1, resp, ADM_ADMR_MAX_BYTES), "seal_crash: write 1..5");
            }
            size_t clen = 0u;
            CHECK(adm_db_maintain_checkpoint(db, resp, ADM_ADMR_MAX_BYTES, &clen) == ADM_OK,
                  "seal_crash: sealed checkpoint #1");
            CHECK(adm_db_manifest_generation(db, &mgen1) == ADM_OK && mgen1 >= 2u, "seal_crash: record mgen1");
            CHECK(adm_db_close(db) == ADM_OK, "seal_crash: close #1");
        }
        CHECK(adm_shell_destroy(sh) == ADM_OK, "seal_crash: destroy shell #1");
    }
    free(resp);
    return mgen1;
}

static uint64_t seal_crash_after_a(void *vctx) {
    SealCrashCtx *c = (SealCrashCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    AdmShell *sh = f_open_direct_shell(&c->cfg, false);
    CHECK(resp != NULL && sh != NULL, "seal_crash: shell after A");
    if (resp != NULL && sh != NULL) {
        AdmSealKeyConfig min1_cfg = c->scfg;
        min1_cfg.min_generation = c->mgen1;
        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open_sealed(sh, "db_seal_crash", 1, &min1_cfg, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "seal_crash: reopen with min_generation=mgen1 succeeds after mid-sealed-ckpt SIGKILL");
        if (db != NULL) {
            bool all_ok = true;
            for (int64_t pk = 1; pk <= 8; pk++) {
                char title[32];
                snprintf(title, sizeof(title), "srow-%lld", (long long)pk);
                if (!f_check_row(db, pk, title, pk * 10, resp, ADM_ADMR_MAX_BYTES)) all_ok = false;
            }
            CHECK(all_ok, "seal_crash: exact row parity on rows 1..8 after mid-sealed-ckpt SIGKILL");
            CHECK(adm_db_close(db) == ADM_OK, "seal_crash: close after A");
        }
        CHECK(adm_shell_destroy(sh) == ADM_OK, "seal_crash: destroy shell after A");
    }
    free(resp);
    return 0u;
}

static uint64_t seal_crash_after_b(void *vctx) {
    SealCrashCtx *c = (SealCrashCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    AdmShell *sh = f_open_direct_shell(&c->cfg, false);
    uint64_t mgen2 = 0u;
    CHECK(resp != NULL && sh != NULL, "seal_crash: shell after B");
    if (resp != NULL && sh != NULL) {
        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open_sealed(sh, "db_seal_crash", 1, &c->scfg, &db, &w, &d) == ADM_OK && db != NULL,
              "seal_crash: reopen after post-sealed-manifest SIGKILL");
        if (db != NULL) {
            CHECK(adm_db_manifest_generation(db, &mgen2) == ADM_OK && mgen2 > c->mgen1,
                  "seal_crash: sealed manifest generation advanced (mgen2 > mgen1)");
            CHECK(f_write_row(db, 9, "srow-9", 90, 1, resp, ADM_ADMR_MAX_BYTES), "seal_crash: write & flush row 9");
            CHECK(adm_db_close(db) == ADM_OK, "seal_crash: close after B");
        }
        CHECK(adm_shell_destroy(sh) == ADM_OK, "seal_crash: destroy shell after B");
    }
    free(resp);
    return mgen2;
}

static uint64_t seal_crash_after_c_and_rollback(void *vctx) {
    SealCrashCtx *c = (SealCrashCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    AdmShell *sh = f_open_direct_shell(&c->cfg, false);
    CHECK(resp != NULL && sh != NULL, "seal_crash: shell after C");
    if (resp != NULL && sh != NULL) {
        AdmSealKeyConfig min2_cfg = c->scfg;
        min2_cfg.min_generation = c->mgen2;
        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open_sealed(sh, "db_seal_crash", 1, &min2_cfg, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "seal_crash: reopen with min_generation=mgen2 recovers cleanly past torn sealed log tail");
        uint64_t mgen3 = c->mgen2;
        if (db != NULL) {
            bool all_ok = true;
            for (int64_t pk = 1; pk <= 9; pk++) {
                char title[32];
                snprintf(title, sizeof(title), "srow-%lld", (long long)pk);
                if (!f_check_row(db, pk, title, pk * 10, resp, ADM_ADMR_MAX_BYTES)) all_ok = false;
            }
            CHECK(all_ok, "seal_crash: exact row parity on rows 1..9 after torn sealed log recovery");
            CHECK(!f_check_row(db, 10, "srow-10-torn", 100, resp, ADM_ADMR_MAX_BYTES),
                  "seal_crash: torn uncommitted row 10 cleanly discarded");
            CHECK(adm_db_manifest_generation(db, &mgen3) == ADM_OK && mgen3 >= c->mgen2, "seal_crash: record mgen3");
            CHECK(adm_db_close(db) == ADM_OK, "seal_crash: close after C");
        }

        /* Rollback test 1: min_generation above live generation MUST fail closed with ADM_ERR_AUTH_FAILED. */
        AdmSealKeyConfig hi_cfg = c->scfg;
        hi_cfg.min_generation = mgen3 + 1u;
        db = NULL;
        CHECK(adm_db_open_sealed(sh, "db_seal_crash", 0, &hi_cfg, &db, &w, &d) == ADM_ERR_AUTH_FAILED && db == NULL,
              "seal_crash: min_generation above live generation fails closed with ADM_ERR_AUTH_FAILED");

        /* Rollback test 2: Physically replace both manifests with genuine older mgen1 sealed copies ->
         * opening with min_generation = mgen2 MUST fail closed with ADM_ERR_AUTH_FAILED! */
        CHECK(f_copy_file(c->bak0, c->m0_path) && f_copy_file(c->bak1, c->m1_path),
              "seal_crash: simulate storage rollback to genuine mgen1 manifests");
        db = NULL;
        CHECK(adm_db_open_sealed(sh, "db_seal_crash", 0, &min2_cfg, &db, &w, &d) == ADM_ERR_AUTH_FAILED && db == NULL,
              "seal_crash: rolled-back genuine mgen1 manifest rejected by min_generation=mgen2 (ADM_ERR_AUTH_FAILED)");

        CHECK(adm_shell_destroy(sh) == ADM_OK, "seal_crash: destroy final shell");
    }
    free(resp);
    return 0u;
}

static void test_adme_v1_sealed_crash_matrix(void) {
    char tmpdir[] = "/tmp/adm_flt_seal_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "seal_crash: mkdtemp");
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", tmpdir);

    uint8_t db_id[32], dek_ar[32];
    for (size_t i = 0u; i < 32u; i++) {
        db_id[i] = (uint8_t)(0x21u + i);
        dek_ar[i] = (uint8_t)(0x61u + i);
    }

    SealCrashCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    ctx.cfg.root_dir = root;
    ctx.cfg.container_dir = tmpdir;
    ctx.cfg.process_budget_bytes = UINT64_C(64) * 1024u * 1024u;
    ctx.cfg.max_open_slots = 8u;
    ctx.scfg.db_id = db_id;
    ctx.scfg.db_id_len = sizeof(db_id);
    ctx.scfg.dek_atrest = dek_ar;
    ctx.scfg.dek_atrest_len = sizeof(dek_ar);
    ctx.scfg.min_generation = 0u;

    ctx.mgen1 = run_phase_in_child(seal_crash_phase0, &ctx, "seal_crash: phase0 child exited cleanly");

    /* Save genuine mgen1 sealed manifest slots for the post-crash rollback-attack test! */
    char ed_dir[1024], m0_path[1400], m1_path[1400], bak0[1400], bak1[1400];
    CHECK(f_find_edition_dir(root, "db_seal_crash", ed_dir, sizeof(ed_dir)), "seal_crash: locate edition dir");
    snprintf(m0_path, sizeof(m0_path), "%s/manifest.0", ed_dir);
    snprintf(m1_path, sizeof(m1_path), "%s/manifest.1", ed_dir);
    snprintf(bak0, sizeof(bak0), "%s/bak_m0", tmpdir);
    snprintf(bak1, sizeof(bak1), "%s/bak_m1", tmpdir);
    CHECK(f_copy_file(m0_path, bak0) && f_copy_file(m1_path, bak1), "seal_crash: backup genuine mgen1 manifests");
    ctx.m0_path = m0_path;
    ctx.m1_path = m1_path;
    ctx.bak0 = bak0;
    ctx.bak1 = bak1;

    /* Crash A: Child writes & flushes sealed rows 6..8, then SIGKILL mid-sealed-checkpoint seg write! */
    {
        int pfd[2] = {-1, -1};
        CHECK(pipe(pfd) == 0, "seal_crash: pipe A");
        if (pfd[0] >= 0) {
            pid_t pid = fork();
            if (pid == 0) {
                close(pfd[0]);
                uint8_t *cresp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
                AdmShell *csh = f_open_direct_shell(&ctx.cfg, false);
                if (cresp == NULL || csh == NULL) _exit(2);
                AdmDbHandle *cdb = NULL;
                int32_t cw = 0, cd = 0;
                if (adm_db_open_sealed(csh, "db_seal_crash", 1, &ctx.scfg, &cdb, &cw, &cd) != ADM_OK) _exit(3);
                for (int64_t pk = 6; pk <= 8; pk++) {
                    char title[32];
                    snprintf(title, sizeof(title), "srow-%lld", (long long)pk);
                    if (!f_write_row(cdb, pk, title, pk * 10, 1, cresp, ADM_ADMR_MAX_BYTES)) _exit(4);
                }
                memset(&g_sk_ctx, 0, sizeof(g_sk_ctx));
                g_sk_ctx.notify_fd = pfd[1];
                g_sk_ctx.match_prefix = "seg-";
                g_sk_ctx.trigger_off = 0u;
                g_sk_ctx.partial_bytes = 64u;
                g_sk_ctx.mode = 1;
                g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
                size_t clen = 0u;
                (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
                _exit(5);
            }
            close(pfd[1]);
            kill_and_reap(pid, pfd[0], "seal_crash: child killed mid-sealed-checkpoint segment write");
        }
    }

    (void)run_phase_in_child(seal_crash_after_a, &ctx, "seal_crash: after-A recovery child exited cleanly");

    /* Crash B: Child completes sealed checkpoint #2 manifest write + fdatasync, SIGKILL pre-unlink! */
    {
        int pfd[2] = {-1, -1};
        CHECK(pipe(pfd) == 0, "seal_crash: pipe B");
        if (pfd[0] >= 0) {
            pid_t pid = fork();
            if (pid == 0) {
                close(pfd[0]);
                uint8_t *cresp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
                AdmShell *csh = f_open_direct_shell(&ctx.cfg, false);
                if (cresp == NULL || csh == NULL) _exit(2);
                AdmDbHandle *cdb = NULL;
                int32_t cw = 0, cd = 0;
                if (adm_db_open_sealed(csh, "db_seal_crash", 1, &ctx.scfg, &cdb, &cw, &cd) != ADM_OK) _exit(3);
                memset(&g_sk_ctx, 0, sizeof(g_sk_ctx));
                g_sk_ctx.notify_fd = pfd[1];
                g_sk_ctx.mode = 3; /* post-manifest fdatasync, pre-unlink */
                g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
                size_t clen = 0u;
                (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
                _exit(4);
            }
            close(pfd[1]);
            kill_and_reap(pid, pfd[0], "seal_crash: child killed post-sealed-manifest pre-unlink");
        }
    }

    ctx.mgen2 = run_phase_in_child(seal_crash_after_b, &ctx, "seal_crash: after-B recovery child exited cleanly");

    /* Crash C: Child SIGKILLed mid-sealed-log append leaving a 19-byte torn ciphertext tail on log-*.adml! */
    {
        int pfd[2] = {-1, -1};
        CHECK(pipe(pfd) == 0, "seal_crash: pipe C");
        if (pfd[0] >= 0) {
            pid_t pid = fork();
            if (pid == 0) {
                close(pfd[0]);
                uint8_t *cresp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
                AdmShell *csh = f_open_direct_shell(&ctx.cfg, false);
                if (cresp == NULL || csh == NULL) _exit(2);
                AdmDbHandle *cdb = NULL;
                int32_t cw = 0, cd = 0;
                if (adm_db_open_sealed(csh, "db_seal_crash", 1, &ctx.scfg, &cdb, &cw, &cd) != ADM_OK) _exit(3);
                memset(&g_sk_ctx, 0, sizeof(g_sk_ctx));
                g_sk_ctx.notify_fd = pfd[1];
                g_sk_ctx.match_prefix = "log-";
                g_sk_ctx.trigger_off = 0u;
                g_sk_ctx.partial_bytes = 19u;
                g_sk_ctx.mode = 1;
                g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
                (void)f_write_row(cdb, 10, "srow-10-torn", 100, 1, cresp, ADM_ADMR_MAX_BYTES);
                _exit(4);
            }
            close(pfd[1]);
            kill_and_reap(pid, pfd[0], "seal_crash: child killed mid-sealed-log append (19B torn tail)");
        }
    }

    (void)run_phase_in_child(seal_crash_after_c_and_rollback, &ctx,
                             "seal_crash: after-C recovery & rollback child exited cleanly");

    adm_seal_wipe_bytes(db_id, sizeof(db_id));
    adm_seal_wipe_bytes(dek_ar, sizeof(dek_ar));
    rm_rf_dir(tmpdir);
}
#endif /* ADM_HAS_SEAL */
#endif /* !ADM_NO_NATIVE_ENGINE */

int main(void) {
    test_enospc_write_and_checkpoint();
    test_short_writes();
    test_fsync_eio_quarantine_and_ro_reopen();
    test_corrupt_manifest_slot_fallback();
    test_orphan_and_truncated_log_recovery();
    test_fork_sigkill_lifecycle();
    test_cache_upgrade_and_log_rotation_recovery();
    test_store_mmap_torn_and_streaming_faults();
#if !defined(ADM_NO_NATIVE_ENGINE)
    test_r2_mmap_streaming_checkpoint_sigkill_matrix();
    test_r2_mmap_corrupt_seg_and_manifest_fallback();
#if defined(ADM_HAS_SEAL)
    test_adme_v1_sealed_crash_matrix();
#endif
#endif

    if (g_fails != 0) {
        fprintf(stderr, "[FAIL] posix_fault_test: %d/%d checks failed\n", g_fails, g_checks);
        return 1;
    }
    printf("[PASS] posix_fault_test (%d checks, 0 failures)\n", g_checks);
    return 0;
}
