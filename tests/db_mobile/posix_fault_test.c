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

#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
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

int main(void) {
    test_enospc_write_and_checkpoint();
    test_short_writes();
    test_fsync_eio_quarantine_and_ro_reopen();
    test_corrupt_manifest_slot_fallback();
    test_orphan_and_truncated_log_recovery();
    test_fork_sigkill_lifecycle();
    test_cache_upgrade_and_log_rotation_recovery();

    if (g_fails != 0) {
        fprintf(stderr, "[FAIL] posix_fault_test: %d/%d checks failed\n", g_fails, g_checks);
        return 1;
    }
    printf("[PASS] posix_fault_test (%d checks, 0 failures)\n", g_checks);
    return 0;
}
