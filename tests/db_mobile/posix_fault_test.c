/*
 * AlienDB Mobile Native C11 Core: POSIX Fault-Injection & SIGKILL Crash Suite.
 *
 * Directly tests ext/db_mobile/core/{adm_store_posix,adm_core,adm_crc32c_simd}.c + host_codec_native.o under:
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
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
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
    if (path == NULL || path[0] == '\0') return;
    struct stat st;
    if (lstat(path, &st) != 0) return;
    if (!S_ISDIR(st.st_mode)) {
        (void)unlink(path);
        return;
    }
    DIR *d = opendir(path);
    if (d != NULL) {
        struct dirent *ent = NULL;
        while ((ent = readdir(d)) != NULL) {
            if (strcmp(ent->d_name, ".") == 0 || strcmp(ent->d_name, "..") == 0) continue;
            char child[2048];
            int n = snprintf(child, sizeof(child), "%s/%s", path, ent->d_name);
            if (n > 0 && (size_t)n < sizeof(child)) {
                rm_rf_dir(child);
            }
        }
        closedir(d);
    }
    (void)rmdir(path);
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

static int64_t monotonic_ms(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0;
    return (int64_t)ts.tv_sec * 1000 + (int64_t)(ts.tv_nsec / 1000000L);
}

static bool write_all_eintr(int fd, const void *buf, size_t len) {
    const uint8_t *p = (const uint8_t *)buf;
    size_t done = 0u;
    while (done < len) {
        ssize_t wn = write(fd, p + done, len - done);
        if (wn < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (wn == 0) return false;
        done += (size_t)wn;
    }
    return true;
}

static bool read_exact_deadline(int fd, void *buf, size_t len, int timeout_ms) {
    uint8_t *p = (uint8_t *)buf;
    size_t done = 0u;
    int64_t deadline = monotonic_ms() + (int64_t)timeout_ms;
    while (done < len) {
        int64_t rem = deadline - monotonic_ms();
        if (rem <= 0) return false;
        struct pollfd pfd;
        pfd.fd = fd;
        pfd.events = POLLIN;
        pfd.revents = 0;
        int pr = poll(&pfd, 1u, (int)(rem > 30000 ? 30000 : rem));
        if (pr < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (pr == 0) return false;
        ssize_t rn = read(fd, p + done, len - done);
        if (rn < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (rn == 0) return false;
        done += (size_t)rn;
    }
    return true;
}

static pid_t waitpid_eintr(pid_t pid, int *wst) {
    pid_t r;
    do {
        r = waitpid(pid, wst, 0);
    } while (r < 0 && errno == EINTR);
    return r;
}

static int fault_timeout_ms(void) {
    const char *env = getenv("ADM_FAULT_TIMEOUT_MS");
    if (env != NULL && env[0] != '\0') {
        long v = strtol(env, NULL, 10);
        if (v >= 5000 && v <= 600000) return (int)v;
    }
    return 45000;
}

static bool kill_and_reap(pid_t pid, int read_fd, const char *label) {
    if (pid <= 0) {
        CHECK(0, "fork_sigkill: fork failed (refusing kill on invalid pid)");
        if (read_fd >= 0) close(read_fd);
        return false;
    }
    char sig = 0;
    bool got_k = read_exact_deadline(read_fd, &sig, 1u, fault_timeout_ms()) && sig == 'K';
    close(read_fd);
    CHECK(got_k, label);
    int krc = kill(pid, SIGKILL);
    if (got_k) {
        CHECK(krc == 0, "fork_sigkill: kill(SIGKILL)");
    }
    int wst = 0;
    pid_t wp = waitpid_eintr(pid, &wst);
    CHECK(wp == pid && WIFSIGNALED(wst) && WTERMSIG(wst) == SIGKILL,
          "fork_sigkill: waitpid confirms SIGKILL");
    return got_k && wp == pid && WIFSIGNALED(wst) && WTERMSIG(wst) == SIGKILL;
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
typedef struct PartialWriteReport {
    char name[64];
    uint64_t off;
    size_t written;
    size_t prefix_len;
    uint8_t prefix[16];
} PartialWriteReport;

typedef struct StoreStreamKillCtx {
    int notify_fd;
    const char *match_prefix;
    uint64_t trigger_off;
    size_t partial_bytes;
    int mode; /* 1=partial seg/log write + kill, 2=pre-manifest kill, 3=post-manifest prod sync + kill */
    int report_partial;
    int seen_seg_writes;
    int dir_synced;
    int manifest_written;
    int manifest_synced;
    int manifest_fd;
    int fired;
} StoreStreamKillCtx;

static StoreStreamKillCtx g_sk_ctx;

#if defined(ADM_TEST_WRAP_SYNC)
extern int __real_fdatasync(int fd);
extern int __real_fsync(int fd);

int __wrap_fsync(int fd) {
    int rc = __real_fsync(fd);
    if (rc == 0 && g_sk_ctx.mode == 3 && g_sk_ctx.seen_seg_writes > 0) {
        struct stat st;
        if (fstat(fd, &st) == 0 && S_ISDIR(st.st_mode)) {
            g_sk_ctx.dir_synced = 1;
            if (!g_sk_ctx.fired && g_sk_ctx.manifest_synced) {
                g_sk_ctx.fired = 1;
                char sig = 'K';
                (void)write_all_eintr(g_sk_ctx.notify_fd, &sig, 1u);
                close(g_sk_ctx.notify_fd);
                for (;;) pause();
            }
        }
    }
    return rc;
}

int __wrap_fdatasync(int fd) {
    int rc = __real_fdatasync(fd);
    if (rc == 0 && g_sk_ctx.mode == 3 && !g_sk_ctx.fired &&
        g_sk_ctx.manifest_written && fd == g_sk_ctx.manifest_fd) {
        g_sk_ctx.manifest_synced = 1;
        if (g_sk_ctx.dir_synced) {
            g_sk_ctx.fired = 1;
            char sig = 'K';
            (void)write_all_eintr(g_sk_ctx.notify_fd, &sig, 1u);
            close(g_sk_ctx.notify_fd);
            for (;;) pause();
        }
    }
    return rc;
}
#endif

static ssize_t crash_matrix_pwrite_hook(int fd, const char *name, const uint8_t *buf, size_t len,
                                        uint64_t off, int *out_errno) {
    if (name != NULL && !g_sk_ctx.fired) {
        if (g_sk_ctx.mode == 1 && strncmp(name, g_sk_ctx.match_prefix, strlen(g_sk_ctx.match_prefix)) == 0 &&
            off >= g_sk_ctx.trigger_off) {
            g_sk_ctx.fired = 1;
            size_t part = (g_sk_ctx.partial_bytes > 0u && g_sk_ctx.partial_bytes < len)
                              ? g_sk_ctx.partial_bytes
                              : (len > 1u ? len / 2u : len);
            if (part == 0u) _exit(98);
            size_t done = 0u;
            while (done < part) {
                ssize_t wn = pwrite(fd, buf + done, part - done, (off_t)(off + (uint64_t)done));
                if (wn < 0) {
                    if (errno == EINTR) continue;
                    _exit(99);
                }
                if (wn == 0) _exit(99);
                done += (size_t)wn;
            }
            char sig = 'K';
            if (!write_all_eintr(g_sk_ctx.notify_fd, &sig, 1u)) _exit(97);
            if (g_sk_ctx.report_partial) {
                PartialWriteReport rep;
                memset(&rep, 0, sizeof(rep));
                snprintf(rep.name, sizeof(rep.name), "%s", name);
                rep.off = off;
                rep.written = part;
                rep.prefix_len = (part < sizeof(rep.prefix)) ? part : sizeof(rep.prefix);
                memcpy(rep.prefix, buf, rep.prefix_len);
                if (!write_all_eintr(g_sk_ctx.notify_fd, &rep, sizeof(rep))) _exit(96);
            }
            close(g_sk_ctx.notify_fd);
            for (;;) pause();
        } else if (g_sk_ctx.mode == 2 && strncmp(name, "seg-", 4u) == 0) {
            g_sk_ctx.seen_seg_writes++;
        } else if (g_sk_ctx.mode == 2 && g_sk_ctx.seen_seg_writes > 0 &&
                   strncmp(name, "manifest.", 9u) == 0) {
            /* Pre-manifest kill: segment is fully written & flushed, kill BEFORE writing manifest slot! */
            g_sk_ctx.fired = 1;
            char sig = 'K';
            (void)write_all_eintr(g_sk_ctx.notify_fd, &sig, 1u);
            close(g_sk_ctx.notify_fd);
            for (;;) pause();
        } else if (g_sk_ctx.mode == 3 && strncmp(name, "seg-", 4u) == 0) {
            g_sk_ctx.seen_seg_writes++;
        } else if (g_sk_ctx.mode == 3 && g_sk_ctx.seen_seg_writes > 0 &&
                   strncmp(name, "manifest.", 9u) == 0) {
            /* Post-manifest durable kill: let production pwrite_all + segment dir fsync +
             * manifest flush_file_fd (fdatasync) complete with rc == 0 before signaling 'K'. */
            ssize_t wn = pwrite(fd, buf, len, (off_t)off);
            if (wn < 0) {
                *out_errno = errno;
                return wn;
            }
            if ((uint64_t)off + (uint64_t)wn == ADM_ADMN_SLOT_BYTES) {
                g_sk_ctx.manifest_written = 1;
                g_sk_ctx.manifest_fd = fd;
#if !defined(ADM_TEST_WRAP_SYNC)
                if (fdatasync(fd) != 0) _exit(95);
                g_sk_ctx.fired = 1;
                char sig = 'K';
                (void)write_all_eintr(g_sk_ctx.notify_fd, &sig, 1u);
                close(g_sk_ctx.notify_fd);
                for (;;) pause();
#endif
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

static bool fmv_rd_null(FltCur *c) {
    if (c->pos + 1u > c->len || c->p[c->pos] != 0u) return false;
    c->pos += 1u;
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
static void fmv_null(FltBuf *b) { fbuf_u8(b, 0u); }

static int f_count_open_fds(void) {
    DIR *dp = opendir("/proc/self/fd");
    if (dp == NULL) return -1;
    int cnt = 0;
    struct dirent *de = NULL;
    while ((de = readdir(dp)) != NULL) {
        if (de->d_name[0] == '.') continue;
        cnt++;
    }
    closedir(dp);
    return cnt - 1; /* exclude opendir's own fd */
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
    return cur.pos == cur.len;
}

static bool f_check_row_absent(AdmDbHandle *db, int64_t pk, uint8_t *resp, size_t rcap) {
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
    uint32_t cnt = 0u;
    bool found = true;
    if (!fmv_rd_list(&cur, &cnt) || cnt != 2u || !fmv_rd_bool(&cur, &found) || found) return false;
    if (!fmv_rd_null(&cur)) return false;
    return cur.pos == cur.len;
}

static bool f_count_rows(AdmDbHandle *db, uint8_t *resp, size_t rcap, int64_t *out_count) {
    FltBuf body, req;
    fbuf_init(&body, 192u);
    fbuf_init(&req, 256u);
    /* OP-QUERY (19): [tid=1, [2](AccScan), null(QPredTrue), null, null, null, [max_work, max_heap, max_rows], 1(agg), [[0]](COUNT*)] */
    fmv_list(&body, 9u);
    fmv_int(&body, 1);
    fmv_list(&body, 1u); fmv_int(&body, 2);
    fmv_null(&body);
    fmv_null(&body);
    fmv_null(&body);
    fmv_null(&body);
    fmv_list(&body, 3u);
      fmv_int(&body, INT64_C(256) * 1024 * 1024);
      fmv_int(&body, INT64_C(64) * 1024 * 1024);
      fmv_int(&body, 10000);
    fmv_int(&body, 1);
    fmv_list(&body, 1u);
      fmv_list(&body, 1u); fmv_int(&body, 0);
    f_finish_admq(&req, 19u, &body);
    fbuf_free(&body);
    size_t rlen = 0u;
    int32_t st = adm_db_exec_raw(db, req.data, req.len, resp, rcap, &rlen);
    fbuf_free(&req);
    uint32_t ast = 999u;
    FltCur cur;
    if (st != ADM_OK || !f_admr_ok(resp, rlen, &ast, &cur) || ast != 0u) return false;
    uint32_t ocnt = 0u, rows_cnt = 0u, r0_cnt = 0u, vals_cnt = 0u;
    int64_t hid = 0, lsn = 0, rpk = 0, cnt_val = -1, work = 0, heap = 0;
    if (!fmv_rd_list(&cur, &ocnt) || ocnt != 5u) return false;
    if (!fmv_rd_int(&cur, &hid) || !fmv_rd_int(&cur, &lsn)) return false;
    if (!fmv_rd_list(&cur, &rows_cnt) || rows_cnt != 1u) return false;
    if (!fmv_rd_list(&cur, &r0_cnt) || r0_cnt != 2u || !fmv_rd_int(&cur, &rpk)) return false;
    if (!fmv_rd_list(&cur, &vals_cnt) || vals_cnt != 1u || !fmv_rd_int(&cur, &cnt_val)) return false;
    if (!fmv_rd_int(&cur, &work) || !fmv_rd_int(&cur, &heap)) return false;
    if (cur.pos != cur.len) return false;
    *out_count = cnt_val;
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

static bool f_read_exact_file(const char *path, uint8_t *buf, size_t len) {
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return false;
    size_t done = 0u;
    while (done < len) {
        ssize_t nr = pread(fd, buf + done, len - done, (off_t)done);
        if (nr < 0) {
            if (errno == EINTR) continue;
            close(fd);
            return false;
        }
        if (nr == 0) {
            close(fd);
            return false;
        }
        done += (size_t)nr;
    }
    close(fd);
    return true;
}

static bool f_read_manifest_gens(const char *ed_dir, uint64_t *out_max, uint64_t *out_g0, uint64_t *out_g1) {
    uint8_t *slot = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    if (slot == NULL) return false;
    char p0[1400], p1[1400];
    snprintf(p0, sizeof(p0), "%s/manifest.0", ed_dir);
    snprintf(p1, sizeof(p1), "%s/manifest.1", ed_dir);
    uint64_t g0 = 0u, g1 = 0u;
    AdmSlotHeader sh;
    if (f_read_exact_file(p0, slot, ADM_ADMN_SLOT_BYTES) &&
        adm_admn_slot_header(slot, ADM_ADMN_SLOT_BYTES, &sh) == ADM_OK) {
        g0 = sh.generation;
    }
    if (f_read_exact_file(p1, slot, ADM_ADMN_SLOT_BYTES) &&
        adm_admn_slot_header(slot, ADM_ADMN_SLOT_BYTES, &sh) == ADM_OK) {
        g1 = sh.generation;
    }
    free(slot);
    if (out_g0 != NULL) *out_g0 = g0;
    if (out_g1 != NULL) *out_g1 = g1;
    if (out_max != NULL) *out_max = (g1 >= g0) ? g1 : g0;
    return (g0 > 0u || g1 > 0u);
}

static bool f_find_active_rows_seg_from_manifest(const char *ed_dir, char *out_name, size_t cap,
                                                 uint64_t *out_gen) {
    uint8_t *s0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t *s1 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    if (s0 == NULL || s1 == NULL) {
        free(s0);
        free(s1);
        return false;
    }
    char p0[1400], p1[1400];
    snprintf(p0, sizeof(p0), "%s/manifest.0", ed_dir);
    snprintf(p1, sizeof(p1), "%s/manifest.1", ed_dir);
    AdmSlotHeader h0, h1;
    bool ok0 = f_read_exact_file(p0, s0, ADM_ADMN_SLOT_BYTES) &&
               adm_admn_slot_header(s0, ADM_ADMN_SLOT_BYTES, &h0) == ADM_OK;
    bool ok1 = f_read_exact_file(p1, s1, ADM_ADMN_SLOT_BYTES) &&
               adm_admn_slot_header(s1, ADM_ADMN_SLOT_BYTES, &h1) == ADM_OK;
    const uint8_t *best = NULL;
    uint64_t bgen = 0u;
    if (ok0 && (!ok1 || h0.generation >= h1.generation)) {
        best = s0;
        bgen = h0.generation;
    } else if (ok1) {
        best = s1;
        bgen = h1.generation;
    }
    bool found = false;
    if (best != NULL) {
        uint16_t ns = adm_get_le16(best + 88u);
        uint16_t ng = adm_get_le16(best + 90u);
        size_t seg_off = 96u + (size_t)ns * 12u;
        if (ns <= 64u && ng <= 448u && seg_off + (size_t)ng * 72u <= ADM_ADMN_SLOT_BYTES - 4u) {
            for (uint16_t i = 0u; i < ng; i++) {
                const uint8_t *ent = best + seg_off + (size_t)i * 72u;
                uint8_t kind = ent[0];
                uint16_t nlen = adm_get_le16(ent + 4u);
                if (kind == ADM_SEG_KIND_ROWS && nlen > 0u && nlen <= 32u && (size_t)nlen < cap) {
                    memcpy(out_name, ent + 6u, nlen);
                    out_name[nlen] = '\0';
                    if (out_gen != NULL) *out_gen = bgen;
                    found = true;
                    break;
                }
            }
        }
    }
    free(s0);
    free(s1);
    return found;
}

#if defined(ADM_HAS_SEAL)
static bool f_parse_seg_nums(const char *name, uint64_t *out_a, uint64_t *out_b) {
    if (strncmp(name, "seg-", 4u) != 0) return false;
    const char *p = name + 4u;
    char *end1 = NULL;
    unsigned long long a = strtoull(p, &end1, 10);
    if (end1 == p || *end1 != '-') return false;
    char *end2 = NULL;
    unsigned long long b = strtoull(end1 + 1, &end2, 10);
    if (end2 == end1 + 1 || strcmp(end2, ".adms") != 0) return false;
    *out_a = (uint64_t)a;
    *out_b = (uint64_t)b;
    return true;
}

static bool f_find_latest_seg_numeric(const char *ed_dir, char *out_name, size_t cap) {
    DIR *dp = opendir(ed_dir);
    if (dp == NULL) return false;
    bool found = false;
    uint64_t best_a = 0u, best_b = 0u;
    char best[256];
    best[0] = '\0';
    struct dirent *de = NULL;
    while ((de = readdir(dp)) != NULL) {
        uint64_t a = 0u, b = 0u;
        if (f_parse_seg_nums(de->d_name, &a, &b)) {
            if (!found || a > best_a || (a == best_a && b > best_b)) {
                found = true;
                best_a = a;
                best_b = b;
                snprintf(best, sizeof(best), "%s", de->d_name);
            }
        }
    }
    closedir(dp);
    if (!found) return false;
    snprintf(out_name, cap, "%s", best);
    return true;
}
#endif

static bool f_file_exists(const char *dir, const char *name) {
    char p[1400];
    snprintf(p, sizeof(p), "%s/%s", dir, name);
    struct stat st;
    return stat(p, &st) == 0 && S_ISREG(st.st_mode);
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
            if (errno == EINTR) continue;
            ok = false;
            break;
        }
        if (!write_all_eintr(dfd, buf, (size_t)nr)) {
            ok = false;
            break;
        }
    }
    close(dfd);
    close(sfd);
    return ok;
}

static bool f_copy_dir_tree(const char *src_dir, const char *dst_dir) {
    if (mkdir(dst_dir, 0700) != 0 && errno != EEXIST) return false;
    DIR *dp = opendir(src_dir);
    if (dp == NULL) return false;
    bool ok = true;
    struct dirent *de = NULL;
    while (ok && (de = readdir(dp)) != NULL) {
        if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) continue;
        char sp[1400], dpth[1400];
        snprintf(sp, sizeof(sp), "%s/%s", src_dir, de->d_name);
        snprintf(dpth, sizeof(dpth), "%s/%s", dst_dir, de->d_name);
        struct stat st;
        if (lstat(sp, &st) != 0) {
            ok = false;
            break;
        }
        if (S_ISDIR(st.st_mode)) {
            ok = f_copy_dir_tree(sp, dpth);
        } else if (S_ISREG(st.st_mode)) {
            ok = f_copy_file(sp, dpth);
        }
    }
    closedir(dp);
    return ok;
}

static bool kill_and_reap_partial(pid_t pid, int read_fd, PartialWriteReport *out_pr, const char *label) {
    memset(out_pr, 0, sizeof(*out_pr));
    if (pid <= 0) {
        CHECK(0, "fork_sigkill_partial: fork failed");
        if (read_fd >= 0) close(read_fd);
        return false;
    }
    char sig = 0;
    bool got_k = read_exact_deadline(read_fd, &sig, 1u, fault_timeout_ms()) && sig == 'K';
    bool got_pr = got_k && read_exact_deadline(read_fd, out_pr, sizeof(*out_pr), fault_timeout_ms());
    close(read_fd);
    CHECK(got_k && got_pr, label);
    int krc = kill(pid, SIGKILL);
    if (got_k) {
        CHECK(krc == 0, "fork_sigkill_partial: kill(SIGKILL)");
    }
    int wst = 0;
    pid_t wp = waitpid_eintr(pid, &wst);
    CHECK(wp == pid && WIFSIGNALED(wst) && WTERMSIG(wst) == SIGKILL,
          "fork_sigkill_partial: waitpid confirms SIGKILL");
    return got_k && got_pr && wp == pid && WIFSIGNALED(wst) && WTERMSIG(wst) == SIGKILL;
}

static void f_verify_partial_file(const char *ed_dir, const PartialWriteReport *pr,
                                  uint64_t min_off, size_t expect_written, const char *label) {
    char fpath[1400];
    snprintf(fpath, sizeof(fpath), "%s/%s", ed_dir, pr->name);
    struct stat st;
    bool st_ok = (stat(fpath, &st) == 0 && S_ISREG(st.st_mode));
    CHECK(st_ok && pr->off >= min_off && pr->written == expect_written &&
              (uint64_t)st.st_size == pr->off + (uint64_t)pr->written,
          label);
    if (st_ok && pr->prefix_len > 0u) {
        uint8_t got[16];
        int fd = open(fpath, O_RDONLY | O_CLOEXEC);
        bool rd_ok = false;
        if (fd >= 0) {
            rd_ok = (pread(fd, got, pr->prefix_len, (off_t)pr->off) == (ssize_t)pr->prefix_len &&
                     memcmp(got, pr->prefix, pr->prefix_len) == 0);
            close(fd);
        }
        CHECK(rd_ok, "partial_file: on-disk prefix bytes match exact partial pwrite");
    }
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
        (void)write_all_eintr(pfd[1], &rep, sizeof(rep));
        close(pfd[1]);
        _exit(rep.fails == 0 ? 0 : 1);
    }
    close(pfd[1]);
    ChildPhaseReport rep;
    memset(&rep, 0, sizeof(rep));
    bool got_rep = read_exact_deadline(pfd[0], &rep, sizeof(rep), fault_timeout_ms());
    close(pfd[0]);
    if (!got_rep) {
        (void)kill(pid, SIGKILL);
    }
    int wst = 0;
    pid_t wp = waitpid_eintr(pid, &wst);
    g_checks += rep.checks;
    g_fails += rep.fails;
    CHECK(got_rep && wp == pid && WIFEXITED(wst) && WEXITSTATUS(wst) == 0, label);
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

static AdmShell *f_open_direct_shell_ro(const AdmConfig *cfg, bool enable_mmap) {
    AdmShell *sh = NULL;
    if (adm_shell_create_direct(cfg, &sh) != ADM_OK || sh == NULL) return NULL;
    /* Override durability class to NONE so require_writable=0 opens strictly read-only
     * (w == 0, ZERO stabilization manifest writes) to inspect exact pre-stabilization generation! */
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;
    if (enable_mmap && adm_shell_set_mmap_enabled(sh, true) != ADM_OK) {
        (void)adm_shell_destroy(sh);
        return NULL;
    }
    return sh;
}

/* --------------------------------------------------------------------------
 * 9. Full-engine R2 POSIX mmap streaming checkpoint (>3 MiB multi-chunk)
 *    fork()/SIGKILL process-crash matrix: mid-chunk, pre-manifest, post-manifest
 *    after production fdatasync+fsync pre-publication/pre-unlink.
 *    (Note: SIGKILL exercises process-crash durability after successful fdatasync/fsync;
 *     kernel page-cache eviction on hardware power loss is outside userspace SIGKILL.)
 * -------------------------------------------------------------------------- */
typedef struct R2StreamCtx {
    AdmConfig cfg;
    uint64_t mgen1;
    uint64_t expect_ro_gen;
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
    int fds0 = f_count_open_fds();
    AdmShell *sh = f_open_direct_shell(&c->cfg, true);
    uint64_t mgen1 = 0u;
    CHECK(resp != NULL && big != NULL && sh != NULL, "r2_stream_ckpt: shell after A");
    if (resp != NULL && big != NULL && sh != NULL) {
        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open(sh, "db_r2_stream", 1, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "r2_stream_ckpt: reopen writable after mid-stream SIGKILL (zero orphaned locks)");
        if (db != NULL) {
            int64_t nrows = -1;
            CHECK(f_count_rows(db, resp, ADM_ADMR_MAX_BYTES, &nrows) && nrows == 14,
                  "r2_stream_ckpt: exact row count == 14 after mid-stream SIGKILL");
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
    if (fds0 >= 0) {
        CHECK(f_count_open_fds() == fds0, "r2_stream_ckpt: zero FD leak after A recovery");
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
    int fds0 = f_count_open_fds();
    AdmShell *sh = f_open_direct_shell(&c->cfg, true);
    CHECK(resp != NULL && big != NULL && sh != NULL, "r2_stream_ckpt: shell after B");
    if (resp != NULL && big != NULL && sh != NULL) {
        /* Read-only check BEFORE writable stabilization: generation MUST equal pre-crash gen! */
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;
        AdmDbHandle *ro = NULL;
        int32_t rw = 1, rd = 0;
        CHECK(adm_db_open(sh, "db_r2_stream", 0, &ro, &rw, &rd) == ADM_OK && ro != NULL && rw == 0,
              "r2_stream_ckpt: RO reopen after pre-manifest SIGKILL");
        if (ro != NULL) {
            uint64_t ro_gen = 0u;
            int64_t ro_cnt = -1;
            CHECK(adm_db_manifest_generation(ro, &ro_gen) == ADM_OK && ro_gen == c->expect_ro_gen,
                  "r2_stream_ckpt: RO manifest gen == pre-crash gen after pre-manifest SIGKILL");
            CHECK(adm_db_mapped_segment_count(ro) == 1u,
                  "r2_stream_ckpt: RO mapped_segment_count == 1 after pre-manifest SIGKILL");
            CHECK(f_count_rows(ro, resp, ADM_ADMR_MAX_BYTES, &ro_cnt) && ro_cnt == 16,
                  "r2_stream_ckpt: RO exact row count == 16 after pre-manifest SIGKILL");
            CHECK(adm_db_close(ro) == ADM_OK, "r2_stream_ckpt: close RO after B");
        }
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open(sh, "db_r2_stream", 1, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "r2_stream_ckpt: reopen writable after pre-manifest SIGKILL");
        if (db != NULL) {
            CHECK(adm_db_mapped_segment_count(db) == 1u, "r2_stream_ckpt: R2 mmap attached seg #1 after crash B");
            int64_t nrows = -1;
            CHECK(f_count_rows(db, resp, ADM_ADMR_MAX_BYTES, &nrows) && nrows == 16,
                  "r2_stream_ckpt: exact row count == 16 after pre-manifest SIGKILL");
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
    if (fds0 >= 0) {
        CHECK(f_count_open_fds() == fds0, "r2_stream_ckpt: zero FD leak after B recovery");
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
    int fds0 = f_count_open_fds();
    AdmShell *sh = f_open_direct_shell(&c->cfg, true);
    CHECK(resp != NULL && big != NULL && sh != NULL, "r2_stream_ckpt: shell after C");
    if (resp != NULL && big != NULL && sh != NULL) {
        /* Read-only check BEFORE writable stabilization: generation MUST equal crash-committed gen_pre+1! */
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;
        AdmDbHandle *ro = NULL;
        int32_t rw = 1, rd = 0;
        CHECK(adm_db_open(sh, "db_r2_stream", 0, &ro, &rw, &rd) == ADM_OK && ro != NULL && rw == 0,
              "r2_stream_ckpt: RO reopen after post-manifest pre-unlink SIGKILL");
        if (ro != NULL) {
            uint64_t ro_gen = 0u;
            int64_t ro_cnt = -1;
            CHECK(adm_db_manifest_generation(ro, &ro_gen) == ADM_OK && ro_gen == c->expect_ro_gen,
                  "r2_stream_ckpt: RO manifest gen == crash-committed gen_pre+1 before stabilization");
            CHECK(adm_db_mapped_segment_count(ro) == 1u,
                  "r2_stream_ckpt: RO maps only new manifest segment (orphan excluded)");
            CHECK(f_count_rows(ro, resp, ADM_ADMR_MAX_BYTES, &ro_cnt) && ro_cnt == 16,
                  "r2_stream_ckpt: RO exact row count == 16 after post-manifest SIGKILL");
            CHECK(adm_db_close(ro) == ADM_OK, "r2_stream_ckpt: close RO after C");
        }
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open(sh, "db_r2_stream", 1, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "r2_stream_ckpt: reopen writable after post-manifest pre-unlink SIGKILL");
        if (db != NULL) {
            CHECK(adm_db_mapped_segment_count(db) == 1u, "r2_stream_ckpt: R2 mmap attached new seg after crash C");
            int64_t nrows = -1;
            CHECK(f_count_rows(db, resp, ADM_ADMR_MAX_BYTES, &nrows) && nrows == 16,
                  "r2_stream_ckpt: exact row count == 16 after post-manifest pre-unlink SIGKILL");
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
    if (fds0 >= 0) {
        CHECK(f_count_open_fds() == fds0, "r2_stream_ckpt: zero FD leak after C recovery");
    }
    free(big);
    free(resp);
    return 0u;
}

static void test_r2_mmap_streaming_checkpoint_sigkill_matrix(void) {
    char tmpdir[] = "/tmp/adm_flt_r2ckpt_XXXXXX";
    if (mkdtemp(tmpdir) == NULL) {
        CHECK(0, "r2_stream_ckpt: mkdtemp");
        return;
    }
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", tmpdir);

    R2StreamCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    ctx.cfg.root_dir = root;
    ctx.cfg.container_dir = tmpdir;
    ctx.cfg.process_budget_bytes = UINT64_C(64) * 1024u * 1024u;
    ctx.cfg.max_open_slots = 8u;

    (void)run_phase_in_child(r2_stream_phase0, &ctx, "r2_stream_ckpt: phase0 child exited cleanly");
    char ed_dir[1024];
    bool ed_ok = f_find_edition_dir(root, "db_r2_stream", ed_dir, sizeof(ed_dir));
    CHECK(ed_ok, "r2_stream_ckpt: locate edition dir");
    if (!ed_ok) {
        rm_rf_dir(tmpdir);
        return;
    }

    /* Crash A: fork()/SIGKILL mid-streaming checkpoint on 2nd 1 MiB chunk (off >= 1048576)! */
    uint64_t gen_pre_a = 0u, gen_post_a = 0u;
    CHECK(f_read_manifest_gens(ed_dir, &gen_pre_a, NULL, NULL) && gen_pre_a >= 1u,
          "r2_stream_ckpt: read manifest gen before crash A");
    {
        int pfd[2] = {-1, -1};
        if (pipe(pfd) != 0) {
            CHECK(0, "r2_stream_ckpt: pipe A");
            rm_rf_dir(tmpdir);
            return;
        }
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
            g_sk_ctx.report_partial = 1;
            g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
            size_t clen = 0u;
            (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
            _exit(4);
        }
        close(pfd[1]);
        PartialWriteReport pr_a;
        bool ok_a = kill_and_reap_partial(pid, pfd[0], &pr_a,
                                          "r2_stream_ckpt: child killed mid-streaming chunk #2 (>=1 MiB)");
        if (!ok_a) {
            rm_rf_dir(tmpdir);
            return;
        }
        /* Inspect on-disk partial segment file BEFORE reopen! */
        f_verify_partial_file(ed_dir, &pr_a, 1048576u, 4096u,
                              "r2_stream_ckpt: partial seg file has exact offset>=1MiB and size==off+4096 before reopen");
        CHECK(f_read_manifest_gens(ed_dir, &gen_post_a, NULL, NULL) && gen_post_a == gen_pre_a + 1u,
              "r2_stream_ckpt: crash A did not advance manifest beyond child open stabilization");
    }

    ctx.mgen1 = run_phase_in_child(r2_stream_after_a, &ctx, "r2_stream_ckpt: after-A recovery child exited cleanly");

    /* Crash B: fork()/SIGKILL pre-manifest (after full streamed segment #2 write & flush, BEFORE manifest!). */
    uint64_t gen_pre_b = 0u, gen_post_b = 0u;
    char seg_pre_b[64], seg_post_b[64];
    seg_pre_b[0] = '\0';
    seg_post_b[0] = '\0';
    CHECK(f_find_active_rows_seg_from_manifest(ed_dir, seg_pre_b, sizeof(seg_pre_b), &gen_pre_b),
          "r2_stream_ckpt: read active ROWS seg & manifest gen before crash B");
    {
        int pfd[2] = {-1, -1};
        if (pipe(pfd) != 0) {
            CHECK(0, "r2_stream_ckpt: pipe B");
            rm_rf_dir(tmpdir);
            return;
        }
        pid_t pid = fork();
        if (pid == 0) {
            close(pfd[0]);
            uint8_t *cresp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
            AdmShell *csh = f_open_direct_shell(&ctx.cfg, true);
            if (cresp == NULL || csh == NULL) _exit(2);
            AdmDbHandle *cdb = NULL;
            int32_t cw = 0, cd = 0;
            if (adm_db_open(csh, "db_r2_stream", 1, &cdb, &cw, &cd) != ADM_OK) _exit(3);
            /* Record open-stabilized generation before launching checkpoint, then arm pre-manifest hook! */
            memset(&g_sk_ctx, 0, sizeof(g_sk_ctx));
            g_sk_ctx.notify_fd = pfd[1];
            g_sk_ctx.mode = 2; /* pre-manifest kill */
            g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
            size_t clen = 0u;
            (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
            _exit(4);
        }
        close(pfd[1]);
        if (!kill_and_reap(pid, pfd[0], "r2_stream_ckpt: child killed pre-manifest after full segment write")) {
            rm_rf_dir(tmpdir);
            return;
        }
    }
    /* Inspect manifest slots IMMEDIATELY after crash B (before parent reopen!):
     * Child's writable open bumped gen by +1 (stabilization); checkpoint manifest was NOT written,
     * so active ROWS segment is UNCHANGED (seg_post_b == seg_pre_b) and gen_post_b == gen_pre_b + 1! */
    CHECK(f_find_active_rows_seg_from_manifest(ed_dir, seg_post_b, sizeof(seg_post_b), &gen_post_b) &&
              gen_post_b == gen_pre_b + 1u && strcmp(seg_post_b, seg_pre_b) == 0,
          "r2_stream_ckpt: pre-manifest crash B left active ROWS segment & checkpoint gen unchanged before reopen");
    ctx.expect_ro_gen = gen_post_b;
    (void)run_phase_in_child(r2_stream_after_b, &ctx, "r2_stream_ckpt: after-B recovery child exited cleanly");

    /* Crash C: fork()/SIGKILL post-manifest AFTER production fdatasync+fsync, BEFORE publication ack / unlink! */
    uint64_t gen_pre_c = 0u, gen_post_c = 0u;
    char seg_old_c[64], seg_new_c[64];
    seg_old_c[0] = '\0';
    seg_new_c[0] = '\0';
    CHECK(f_find_active_rows_seg_from_manifest(ed_dir, seg_old_c, sizeof(seg_old_c), &gen_pre_c),
          "r2_stream_ckpt: read active ROWS seg & manifest gen before crash C");
    {
        int pfd[2] = {-1, -1};
        if (pipe(pfd) != 0) {
            CHECK(0, "r2_stream_ckpt: pipe C");
            rm_rf_dir(tmpdir);
            return;
        }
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
            g_sk_ctx.mode = 3; /* post-manifest production fdatasync+fsync, pre-pub/pre-unlink kill */
            g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
            size_t clen = 0u;
            (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
            _exit(4);
        }
        close(pfd[1]);
        if (!kill_and_reap(pid, pfd[0],
                           "r2_stream_ckpt: child killed post-manifest (after prod fdatasync+fsync, pre-unlink)")) {
            rm_rf_dir(tmpdir);
            return;
        }
    }
    /* Immediately after Crash C (BEFORE parent reopen!):
     * Child open bumped +1 (stabilization) AND checkpoint manifest bumped +1 -> gen_post_c == gen_pre_c + 2
     * (i.e. +1 over child's open generation), active manifest points to NEW segment seg_new_c != seg_old_c,
     * AND old segment seg_old_c STILL exists on disk as an unlinked orphan! */
    CHECK(f_find_active_rows_seg_from_manifest(ed_dir, seg_new_c, sizeof(seg_new_c), &gen_post_c) &&
              gen_post_c == gen_pre_c + 2u && strcmp(seg_new_c, seg_old_c) != 0,
          "r2_stream_ckpt: post-manifest crash C advanced manifest generation & switched active ROWS seg before reopen");
    CHECK(f_file_exists(ed_dir, seg_old_c) && f_file_exists(ed_dir, seg_new_c),
          "r2_stream_ckpt: old segment orphan AND new segment both present on disk before reopen");

    ctx.expect_ro_gen = gen_post_c;
    (void)run_phase_in_child(r2_stream_after_c, &ctx, "r2_stream_ckpt: after-C recovery child exited cleanly");
    CHECK(!f_file_exists(ed_dir, seg_old_c), "r2_stream_ckpt: old orphan segment cleaned up on destroy");
    rm_rf_dir(tmpdir);
}

/* --------------------------------------------------------------------------
 * 10. Torn/truncated ADMS v1 segment + flipped CRC + flipped manifest slot under R2 mmap
 *     (each corruption subcase gets its OWN independent clean mapped baseline!)
 * -------------------------------------------------------------------------- */
typedef struct R2CorruptSubACtx {
    AdmConfig cfg;
    uint64_t expect_fallback_gen;
} R2CorruptSubACtx;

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
    R2CorruptSubACtx *c = (R2CorruptSubACtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    int fds0 = f_count_open_fds();
    AdmShell *sh = f_open_direct_shell(&c->cfg, true);
    CHECK(resp != NULL && sh != NULL, "r2_corrupt: shell A");
    if (resp != NULL && sh != NULL) {
        /* First assert fallback generation in strictly READ-ONLY mode BEFORE writable stabilization! */
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;
        AdmDbHandle *ro = NULL;
        int32_t rw = 1, rd = 0;
        CHECK(adm_db_open(sh, "db_r2_cor", 0, &ro, &rw, &rd) == ADM_OK && ro != NULL && rw == 0,
              "r2_corrupt: RO open falls back to prior valid manifest slot under R2 mmap");
        if (ro != NULL) {
            uint64_t fb_gen = 0u;
            int64_t nrows = -1;
            CHECK(adm_db_manifest_generation(ro, &fb_gen) == ADM_OK && fb_gen == c->expect_fallback_gen,
                  "r2_corrupt: RO fallback manifest generation == older valid slot before stabilization");
            CHECK(adm_db_mapped_segment_count(ro) >= 1u,
                  "r2_corrupt: RO prior valid ADMS v1 segment mapped under R2 mmap");
            CHECK(f_count_rows(ro, resp, ADM_ADMR_MAX_BYTES, &nrows) && nrows == 10,
                  "r2_corrupt: RO exact row count == 10 after manifest-slot fallback");
            CHECK(adm_db_close(ro) == ADM_OK, "r2_corrupt: close RO A");
        }
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open(sh, "db_r2_cor", 1, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "r2_corrupt: writable open falls back cleanly to prior valid slot under R2 mmap");
        if (db != NULL) {
            CHECK(adm_db_mapped_segment_count(db) >= 1u, "r2_corrupt: prior valid segment mapped under R2 mmap");
            int64_t nrows = -1;
            CHECK(f_count_rows(db, resp, ADM_ADMR_MAX_BYTES, &nrows) && nrows == 10,
                  "r2_corrupt: exact row count == 10 after manifest-slot fallback");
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
    if (fds0 >= 0) {
        CHECK(f_count_open_fds() == fds0, "r2_corrupt: zero FD leak in subcase A");
    }
    free(resp);
    return 0u;
}

typedef struct R2SingleCorruptCtx {
    AdmConfig cfg;
    const char *seg_path;
    off_t seg_size;
    int mutation_kind; /* 1=CRC byte flip, 2=payload byte flip, 3=truncate 17B */
} R2SingleCorruptCtx;

static uint64_t r2_corrupt_single_case(void *vctx) {
    R2SingleCorruptCtx *c = (R2SingleCorruptCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    AdmShell *sh = f_open_direct_shell(&c->cfg, true);
    CHECK(resp != NULL && sh != NULL, "r2_corrupt_case: shell init");
    if (resp != NULL && sh != NULL) {
        /* Step 1: Prove THIS independent baseline opens cleanly under R2 mmap with mapped_seg_count >= 1! */
        AdmDbHandle *clean = NULL;
        int32_t cw = 0, cd = 0;
        CHECK(adm_db_open(sh, "db_r2_cor", 0, &clean, &cw, &cd) == ADM_OK && clean != NULL,
              "r2_corrupt_case: independent clean baseline opens OK under R2 mmap");
        if (clean != NULL) {
            int64_t nrows = -1;
            CHECK(adm_db_mapped_segment_count(clean) >= 1u,
                  "r2_corrupt_case: clean baseline actively maps ADMS v1 ROWS segment (mapped_seg_count >= 1)");
            CHECK(f_count_rows(clean, resp, ADM_ADMR_MAX_BYTES, &nrows) && nrows == 10,
                  "r2_corrupt_case: clean baseline exact row count == 10");
            CHECK(adm_db_close(clean) == ADM_OK, "r2_corrupt_case: close clean baseline");
        }

        /* Step 2: Record FD baseline, mutate ONLY this baseline's manifest-selected ADMS v1 ROWS segment. */
        int fds_before = f_count_open_fds();
        bool mut_ok = false;
        const char *fail_label = "r2_corrupt_case: mutated ADMS v1 segment fails closed with ADM_ERR_CORRUPT";
        if (c->mutation_kind == 1) {
            mut_ok = f_flip_file_byte(c->seg_path, c->seg_size - 1);
            fail_label = "r2_corrupt_case(B): flipped ADMS v1 CRC byte under R2 mmap fails closed (ADM_ERR_CORRUPT)";
        } else if (c->mutation_kind == 2) {
            mut_ok = f_flip_file_byte(c->seg_path, 90);
            fail_label = "r2_corrupt_case(C): flipped ADMS v1 payload byte under R2 mmap fails closed (ADM_ERR_CORRUPT)";
        } else {
            mut_ok = (truncate(c->seg_path, c->seg_size - 17) == 0);
            fail_label = "r2_corrupt_case(D): truncated ADMS v1 segment (17B) under R2 mmap fails closed (ADM_ERR_CORRUPT)";
        }
        CHECK(mut_ok, "r2_corrupt_case: apply targeted mutation to manifest-selected ROWS segment");

        /* Step 3: Reopen under R2 mmap -> MUST fail closed with ADM_ERR_CORRUPT and db == NULL, 0 FD leaks! */
        AdmDbHandle *bad = NULL;
        int32_t bw = 0, bd = 0;
        int32_t rc = adm_db_open(sh, "db_r2_cor", 0, &bad, &bw, &bd);
        CHECK(rc == ADM_ERR_CORRUPT && bad == NULL, fail_label);
        if (bad != NULL) {
            (void)adm_db_close(bad);
        }
        if (fds_before >= 0) {
            CHECK(f_count_open_fds() == fds_before, "r2_corrupt_case: zero FD leak after failed ADM_ERR_CORRUPT open");
        }
        CHECK(adm_shell_destroy(sh) == ADM_OK, "r2_corrupt_case: destroy shell");
    }
    free(resp);
    return 0u;
}

static void test_r2_mmap_corrupt_seg_and_manifest_fallback(void) {
    char tmpdir[] = "/tmp/adm_flt_r2cor_XXXXXX";
    if (mkdtemp(tmpdir) == NULL) {
        CHECK(0, "r2_corrupt: mkdtemp");
        return;
    }
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", tmpdir);

    AdmConfig cfg = {root, tmpdir, UINT64_C(64) * 1024u * 1024u, 8u, 0u};
    (void)run_phase_in_child(r2_corrupt_phase0, &cfg, "r2_corrupt: phase0 child exited cleanly");

    /* Fork child to write checkpoint #2 manifest and SIGKILL post-manifest (after prod fdatasync+fsync)
     * pre-unlink so BOTH checkpoint #1's segment AND checkpoint #2's segment remain on disk! */
    {
        int pfd[2] = {-1, -1};
        if (pipe(pfd) != 0) {
            CHECK(0, "r2_corrupt: pipe");
            rm_rf_dir(tmpdir);
            return;
        }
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
            g_sk_ctx.mode = 3; /* post-manifest production sync, pre-unlink */
            g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
            size_t clen = 0u;
            (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
            _exit(4);
        }
        close(pfd[1]);
        if (!kill_and_reap(pid, pfd[0], "r2_corrupt: child killed post-manifest pre-unlink")) {
            rm_rf_dir(tmpdir);
            return;
        }
    }

    char ed_dir[1024], m0_path[1400], m1_path[1400];
    if (!f_find_edition_dir(root, "db_r2_cor", ed_dir, sizeof(ed_dir))) {
        CHECK(0, "r2_corrupt: locate edition dir");
        rm_rf_dir(tmpdir);
        return;
    }
    snprintf(m0_path, sizeof(m0_path), "%s/manifest.0", ed_dir);
    snprintf(m1_path, sizeof(m1_path), "%s/manifest.1", ed_dir);

    /* Validate BOTH manifest slots via adm_admn_slot_header, determine newer slot, and corrupt it! */
    uint64_t g0 = 0u, g1 = 0u, gmax = 0u;
    bool gens_ok = f_read_manifest_gens(ed_dir, &gmax, &g0, &g1) && g0 > 0u && g1 > 0u && g0 != g1;
    CHECK(gens_ok, "r2_corrupt: both manifest slots hold distinct CRC-valid live generations");
    if (!gens_ok) {
        rm_rf_dir(tmpdir);
        return;
    }
    const char *newer_slot = (g1 >= g0) ? m1_path : m0_path;
    uint64_t older_gen = (g1 >= g0) ? g0 : g1;
    CHECK(f_flip_file_byte(newer_slot, 40), "r2_corrupt: flip byte in newer manifest slot");

    R2CorruptSubACtx sub_a_ctx = {cfg, older_gen};
    (void)run_phase_in_child(r2_corrupt_subcase_a, &sub_a_ctx, "r2_corrupt: subcase A child exited cleanly");

    /* Extract the EXACT active ROWS segment from the validated manifest (NOT strcmp filename guess)! */
    char active_seg_name[64];
    active_seg_name[0] = '\0';
    uint64_t active_gen = 0u;
    bool seg_ok = f_find_active_rows_seg_from_manifest(ed_dir, active_seg_name, sizeof(active_seg_name), &active_gen);
    CHECK(seg_ok, "r2_corrupt: extract exact active ROWS segment name from validated manifest");
    if (!seg_ok) {
        rm_rf_dir(tmpdir);
        return;
    }

    /* Run Subcases B (CRC flip), C (payload flip), and D (17B truncation) each on its OWN isolated copy! */
    for (int mk = 1; mk <= 3; mk++) {
        char iso_dir[1024], iso_root[1200], iso_ed[1400], iso_seg[1600];
        snprintf(iso_dir, sizeof(iso_dir), "%s/iso_case_%d", tmpdir, mk);
        snprintf(iso_root, sizeof(iso_root), "%s/AlienDB-Mobile-v1", iso_dir);
        bool cp_ok = (mkdir(iso_dir, 0700) == 0) && f_copy_dir_tree(root, iso_root);
        CHECK(cp_ok, "r2_corrupt: clone isolated clean baseline for corruption subcase");
        if (!cp_ok) continue;
        if (!f_find_edition_dir(iso_root, "db_r2_cor", iso_ed, sizeof(iso_ed))) {
            CHECK(0, "r2_corrupt: locate isolated edition dir");
            continue;
        }
        snprintf(iso_seg, sizeof(iso_seg), "%s/%s", iso_ed, active_seg_name);
        struct stat sst;
        if (stat(iso_seg, &sst) != 0 || sst.st_size < (off_t)ADM_ADMS_MIN_BYTES) {
            CHECK(0, "r2_corrupt: stat manifest-selected ADMS v1 ROWS segment in isolated baseline");
            continue;
        }
        AdmConfig iso_cfg = {iso_root, iso_dir, UINT64_C(64) * 1024u * 1024u, 8u, 0u};
        R2SingleCorruptCtx sc_ctx = {iso_cfg, iso_seg, sst.st_size, mk};
        (void)run_phase_in_child(r2_corrupt_single_case, &sc_ctx,
                                 "r2_corrupt: isolated corruption subcase child exited cleanly");
    }
    rm_rf_dir(tmpdir);
}

#if defined(ADM_HAS_SEAL)
/* --------------------------------------------------------------------------
 * 11. ADME v1 Sealed Checkpoint + Sealed Log Append fork()/SIGKILL Crash Matrix
 *     + Real Full-Edition Snapshot minGeneration Rollback Verification
 * -------------------------------------------------------------------------- */
typedef struct SealCrashCtx {
    AdmConfig cfg;
    AdmConfig snap_cfg; /* isolated complete mgen1 edition snapshot! */
    AdmSealKeyConfig scfg;
    uint64_t mgen1;
    uint64_t mgen2;
    uint64_t expect_ro_gen;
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
    int fds0 = f_count_open_fds();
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
            int64_t nrows = -1;
            CHECK(f_count_rows(db, resp, ADM_ADMR_MAX_BYTES, &nrows) && nrows == 8,
                  "seal_crash: exact row count == 8 after mid-sealed-ckpt SIGKILL");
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
    if (fds0 >= 0) {
        CHECK(f_count_open_fds() == fds0, "seal_crash: zero FD leak after A");
    }
    free(resp);
    return 0u;
}

static uint64_t seal_crash_after_b(void *vctx) {
    SealCrashCtx *c = (SealCrashCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    int fds0 = f_count_open_fds();
    AdmShell *sh = f_open_direct_shell(&c->cfg, false);
    uint64_t mgen2 = 0u;
    CHECK(resp != NULL && sh != NULL, "seal_crash: shell after B");
    if (resp != NULL && sh != NULL) {
        /* Strictly read-only verify BEFORE writable stabilization: generation MUST equal crash-committed gen! */
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;
        AdmDbHandle *ro = NULL;
        int32_t rw = 1, rd = 0;
        CHECK(adm_db_open_sealed(sh, "db_seal_crash", 0, &c->scfg, &ro, &rw, &rd) == ADM_OK && ro != NULL && rw == 0,
              "seal_crash: RO reopen after post-sealed-manifest SIGKILL");
        if (ro != NULL) {
            uint64_t ro_gen = 0u;
            int64_t ro_cnt = -1;
            CHECK(adm_db_manifest_generation(ro, &ro_gen) == ADM_OK && ro_gen == c->expect_ro_gen,
                  "seal_crash: RO sealed manifest gen == crash-committed gen before stabilization");
            CHECK(f_count_rows(ro, resp, ADM_ADMR_MAX_BYTES, &ro_cnt) && ro_cnt == 8,
                  "seal_crash: RO exact row count == 8 before writing row 9");
            bool all_ok = true;
            for (int64_t pk = 1; pk <= 8; pk++) {
                char title[32];
                snprintf(title, sizeof(title), "srow-%lld", (long long)pk);
                if (!f_check_row(ro, pk, title, pk * 10, resp, ADM_ADMR_MAX_BYTES)) all_ok = false;
            }
            CHECK(all_ok, "seal_crash: exact row parity on rows 1..8 after post-sealed-manifest SIGKILL");
            CHECK(adm_db_close(ro) == ADM_OK, "seal_crash: close RO after B");
        }
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open_sealed(sh, "db_seal_crash", 1, &c->scfg, &db, &w, &d) == ADM_OK && db != NULL,
              "seal_crash: reopen writable after post-sealed-manifest SIGKILL");
        if (db != NULL) {
            CHECK(adm_db_manifest_generation(db, &mgen2) == ADM_OK && mgen2 > c->mgen1,
                  "seal_crash: sealed manifest generation advanced (mgen2 > mgen1)");
            CHECK(f_write_row(db, 9, "srow-9", 90, 1, resp, ADM_ADMR_MAX_BYTES), "seal_crash: write & flush row 9");
            CHECK(adm_db_close(db) == ADM_OK, "seal_crash: close after B");
        }
        CHECK(adm_shell_destroy(sh) == ADM_OK, "seal_crash: destroy shell after B");
    }
    if (fds0 >= 0) {
        CHECK(f_count_open_fds() == fds0, "seal_crash: zero FD leak after B");
    }
    free(resp);
    return mgen2;
}

static uint64_t seal_crash_after_c_and_rollback(void *vctx) {
    SealCrashCtx *c = (SealCrashCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    int fds0 = f_count_open_fds();
    AdmShell *sh = f_open_direct_shell(&c->cfg, false);
    CHECK(resp != NULL && sh != NULL, "seal_crash: shell after C");
    uint64_t mgen3 = c->mgen2;
    AdmSealKeyConfig min2_cfg = c->scfg;
    min2_cfg.min_generation = c->mgen2;
    if (resp != NULL && sh != NULL) {
        AdmDbHandle *db = NULL;
        int32_t w = 0, d = 0;
        CHECK(adm_db_open_sealed(sh, "db_seal_crash", 1, &min2_cfg, &db, &w, &d) == ADM_OK && db != NULL && w == 1,
              "seal_crash: reopen with min_generation=mgen2 recovers cleanly past torn sealed log tail");
        if (db != NULL) {
            int64_t nrows = -1;
            CHECK(f_count_rows(db, resp, ADM_ADMR_MAX_BYTES, &nrows) && nrows == 9,
                  "seal_crash: exact row count == 9 after torn sealed log recovery");
            bool all_ok = true;
            for (int64_t pk = 1; pk <= 9; pk++) {
                char title[32];
                snprintf(title, sizeof(title), "srow-%lld", (long long)pk);
                if (!f_check_row(db, pk, title, pk * 10, resp, ADM_ADMR_MAX_BYTES)) all_ok = false;
            }
            CHECK(all_ok, "seal_crash: exact row parity on rows 1..9 after torn sealed log recovery");
            CHECK(f_check_row_absent(db, 10, resp, ADM_ADMR_MAX_BYTES),
                  "seal_crash: torn uncommitted row 10 returns explicit ADMR OK found==false");
            CHECK(adm_db_manifest_generation(db, &mgen3) == ADM_OK && mgen3 >= c->mgen2, "seal_crash: record mgen3");
            CHECK(adm_db_close(db) == ADM_OK, "seal_crash: close after C");
        }

        /* Real 3-way matched-mode (strictly read-only, w == 0, ZERO stabilization) ADME v1 rollback proof! */
        adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_NONE;

        /* Control 1 (newer live edition): opens ADM_OK in RO mode at min_generation=mgen2! */
        db = NULL;
        w = 1;
        CHECK(adm_db_open_sealed(sh, "db_seal_crash", 0, &min2_cfg, &db, &w, &d) == ADM_OK &&
                  db != NULL && w == 0,
              "seal_rollback: live newer edition opens ADM_OK in RO mode at min_generation=mgen2");
        if (db != NULL) {
            int64_t live_cnt = -1;
            CHECK(f_count_rows(db, resp, ADM_ADMR_MAX_BYTES, &live_cnt) && live_cnt == 9,
                  "seal_rollback: live newer edition exact row count == 9 at min_generation=mgen2");
            CHECK(adm_db_close(db) == ADM_OK, "seal_rollback: close live control");
        }

        /* Control 2 (live edition, same RO mode): min_generation == mgen3 + 1 fails ADM_ERR_AUTH_FAILED! */
        AdmSealKeyConfig hi_cfg = c->scfg;
        hi_cfg.min_generation = mgen3 + 1u;
        db = NULL;
        int32_t hi_rc = adm_db_open_sealed(sh, "db_seal_crash", 0, &hi_cfg, &db, &w, &d);
        CHECK(hi_rc == ADM_ERR_AUTH_FAILED && db == NULL,
              "seal_rollback: min_generation above live generation fails closed with ADM_ERR_AUTH_FAILED");
        if (db != NULL) (void)adm_db_close(db);

        CHECK(adm_shell_destroy(sh) == ADM_OK, "seal_crash: destroy live shell after C");
        sh = NULL;
    }
    if (sh != NULL) (void)adm_shell_destroy(sh);
    if (fds0 >= 0) {
        CHECK(f_count_open_fds() == fds0, "seal_crash: zero FD leak after C & live rollback controls");
    }
    free(resp);
    return 0u;
}

static uint64_t seal_rollback_on_snapshot(void *vctx) {
    SealCrashCtx *c = (SealCrashCtx *)vctx;
    uint8_t *resp = (uint8_t *)malloc(ADM_ADMR_MAX_BYTES);
    int fds0 = f_count_open_fds();
    AdmShell *snap_ro = f_open_direct_shell_ro(&c->snap_cfg, false);
    CHECK(resp != NULL && snap_ro != NULL, "seal_rollback: create isolated snapshot shell");
    if (resp != NULL && snap_ro != NULL) {
        AdmSealKeyConfig min1_cfg = c->scfg;
        min1_cfg.min_generation = c->mgen1;
        AdmSealKeyConfig min2_cfg = c->scfg;
        min2_cfg.min_generation = c->mgen2;
        AdmDbHandle *db = NULL;
        int32_t w = 1, d = 0;

        /* Control 3 (COMPLETE restored mgen1 edition snapshot, exact same RO mode as live controls):
         * opens ADM_OK with exact rows 1..5 at min_generation=mgen1! */
        CHECK(adm_db_open_sealed(snap_ro, "db_seal_crash", 0, &min1_cfg, &db, &w, &d) == ADM_OK &&
                  db != NULL && w == 0,
              "seal_rollback: complete mgen1 edition snapshot opens ADM_OK in RO mode at min_generation=mgen1");
        if (db != NULL) {
            uint64_t snap_gen = 0u;
            int64_t snap_cnt = -1;
            CHECK(adm_db_manifest_generation(db, &snap_gen) == ADM_OK && snap_gen == c->mgen1,
                  "seal_rollback: complete mgen1 snapshot reports exact generation == mgen1");
            CHECK(f_count_rows(db, resp, ADM_ADMR_MAX_BYTES, &snap_cnt) && snap_cnt == 5,
                  "seal_rollback: complete mgen1 snapshot exact row count == 5");
            bool snap_ok = true;
            for (int64_t pk = 1; pk <= 5; pk++) {
                char title[32];
                snprintf(title, sizeof(title), "srow-%lld", (long long)pk);
                if (!f_check_row(db, pk, title, pk * 10, resp, ADM_ADMR_MAX_BYTES)) snap_ok = false;
            }
            CHECK(snap_ok && f_check_row_absent(db, 6, resp, ADM_ADMR_MAX_BYTES),
                  "seal_rollback: complete mgen1 snapshot has exact rows 1..5 and row 6 absent");
            CHECK(adm_db_close(db) == ADM_OK, "seal_rollback: close mgen1 snapshot control");
        }

        /* Attack (THE EXACT SAME complete mgen1 edition snapshot, EXACT SAME RO mode):
         * MUST fail closed with ADM_ERR_AUTH_FAILED at min_generation=mgen2! */
        int fds_pre_atk = f_count_open_fds();
        db = NULL;
        int32_t atk_rc = adm_db_open_sealed(snap_ro, "db_seal_crash", 0, &min2_cfg, &db, &w, &d);
        CHECK(atk_rc == ADM_ERR_AUTH_FAILED && db == NULL,
              "seal_rollback: exact same valid mgen1 edition rejected at min_generation=mgen2 (ADM_ERR_AUTH_FAILED)");
        if (db != NULL) (void)adm_db_close(db);
        if (fds_pre_atk >= 0) {
            CHECK(f_count_open_fds() == fds_pre_atk, "seal_rollback: zero FD leak on rejected rollback open");
        }
        CHECK(adm_shell_destroy(snap_ro) == ADM_OK, "seal_rollback: destroy snapshot shell");
    }
    if (fds0 >= 0) {
        CHECK(f_count_open_fds() == fds0, "seal_rollback: zero FD leak after snapshot rollback checks");
    }
    free(resp);
    return 0u;
}

static void test_adme_v1_sealed_crash_matrix(void) {
    char tmpdir[] = "/tmp/adm_flt_seal_XXXXXX";
    if (mkdtemp(tmpdir) == NULL) {
        CHECK(0, "seal_crash: mkdtemp");
        return;
    }
    char root[512], snap_dir[512], snap_root[640];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", tmpdir);
    snprintf(snap_dir, sizeof(snap_dir), "%s/snap_mgen1", tmpdir);
    snprintf(snap_root, sizeof(snap_root), "%s/AlienDB-Mobile-v1", snap_dir);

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
    ctx.snap_cfg.root_dir = snap_root;
    ctx.snap_cfg.container_dir = snap_dir;
    ctx.snap_cfg.process_budget_bytes = UINT64_C(64) * 1024u * 1024u;
    ctx.snap_cfg.max_open_slots = 8u;
    ctx.scfg.db_id = db_id;
    ctx.scfg.db_id_len = sizeof(db_id);
    ctx.scfg.dek_atrest = dek_ar;
    ctx.scfg.dek_atrest_len = sizeof(dek_ar);
    ctx.scfg.min_generation = 0u;

    ctx.mgen1 = run_phase_in_child(seal_crash_phase0, &ctx, "seal_crash: phase0 child exited cleanly");

    /* Snapshot the ENTIRE mgen1 edition directory (manifests + segments + logs + markers) for real rollback! */
    char ed_dir[1024];
    bool ed_ok = f_find_edition_dir(root, "db_seal_crash", ed_dir, sizeof(ed_dir));
    bool snap_ok = ed_ok && (mkdir(snap_dir, 0700) == 0) && f_copy_dir_tree(root, snap_root);
    CHECK(snap_ok, "seal_crash: snapshot complete mgen1 edition directory (all manifests, segments, logs)");
    if (!snap_ok) {
        adm_seal_wipe_bytes(db_id, sizeof(db_id));
        adm_seal_wipe_bytes(dek_ar, sizeof(dek_ar));
        rm_rf_dir(tmpdir);
        return;
    }

    /* Crash A: Child writes & flushes sealed rows 6..8, then SIGKILL mid-sealed-checkpoint seg write! */
    {
        int pfd[2] = {-1, -1};
        if (pipe(pfd) != 0) {
            CHECK(0, "seal_crash: pipe A");
            goto cleanup_seal;
        }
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
            g_sk_ctx.report_partial = 1;
            g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
            size_t clen = 0u;
            (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
            _exit(5);
        }
        close(pfd[1]);
        PartialWriteReport pr_a;
        if (!kill_and_reap_partial(pid, pfd[0], &pr_a,
                                   "seal_crash: child killed mid-sealed-checkpoint segment write")) {
            goto cleanup_seal;
        }
        f_verify_partial_file(ed_dir, &pr_a, 0u, 64u,
                              "seal_crash: partial sealed seg file has exact 64B size & prefix before reopen");
    }

    (void)run_phase_in_child(seal_crash_after_a, &ctx, "seal_crash: after-A recovery child exited cleanly");

    /* Crash B: Child completes sealed checkpoint #2 manifest write + production fdatasync+fsync, SIGKILL pre-unlink! */
    uint64_t gen_pre_b = 0u, gen_post_b = 0u;
    char seg_old_b[64];
    seg_old_b[0] = '\0';
    CHECK(f_read_manifest_gens(ed_dir, &gen_pre_b, NULL, NULL) && gen_pre_b >= 2u,
          "seal_crash: read sealed manifest gen before crash B");
    CHECK(f_find_latest_seg_numeric(ed_dir, seg_old_b, sizeof(seg_old_b)),
          "seal_crash: locate active sealed segment before crash B (numeric parse)");
    {
        int pfd[2] = {-1, -1};
        if (pipe(pfd) != 0) {
            CHECK(0, "seal_crash: pipe B");
            goto cleanup_seal;
        }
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
            g_sk_ctx.mode = 3; /* post-manifest production fdatasync+fsync, pre-unlink */
            g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
            size_t clen = 0u;
            (void)adm_db_maintain_checkpoint(cdb, cresp, ADM_ADMR_MAX_BYTES, &clen);
            _exit(4);
        }
        close(pfd[1]);
        if (!kill_and_reap(pid, pfd[0],
                           "seal_crash: child killed post-sealed-manifest (after prod fdatasync+fsync, pre-unlink)")) {
            goto cleanup_seal;
        }
    }
    /* Immediately after Crash B (BEFORE reopen!): manifest gen advanced (+2: open + ckpt),
     * new sealed segment exists, AND old sealed segment orphan still exists on disk! */
    char seg_new_b[64];
    seg_new_b[0] = '\0';
    CHECK(f_read_manifest_gens(ed_dir, &gen_post_b, NULL, NULL) && gen_post_b == gen_pre_b + 2u,
          "seal_crash: post-sealed-manifest crash B advanced manifest generation before reopen");
    CHECK(f_find_latest_seg_numeric(ed_dir, seg_new_b, sizeof(seg_new_b)) && strcmp(seg_new_b, seg_old_b) != 0 &&
              f_file_exists(ed_dir, seg_old_b),
          "seal_crash: new sealed seg AND old sealed seg orphan both present before reopen");

    ctx.expect_ro_gen = gen_post_b;
    ctx.mgen2 = run_phase_in_child(seal_crash_after_b, &ctx, "seal_crash: after-B recovery child exited cleanly");

    /* Crash C: Child SIGKILLed mid-sealed-log append leaving a 19-byte torn ciphertext tail on log-*.adml! */
    {
        int pfd[2] = {-1, -1};
        if (pipe(pfd) != 0) {
            CHECK(0, "seal_crash: pipe C");
            goto cleanup_seal;
        }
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
            g_sk_ctx.report_partial = 1;
            g_adm_test_pwrite_hook = crash_matrix_pwrite_hook;
            (void)f_write_row(cdb, 10, "srow-10-torn", 100, 1, cresp, ADM_ADMR_MAX_BYTES);
            _exit(4);
        }
        close(pfd[1]);
        PartialWriteReport pr_c;
        if (!kill_and_reap_partial(pid, pfd[0], &pr_c,
                                   "seal_crash: child killed mid-sealed-log append (19B torn tail)")) {
            goto cleanup_seal;
        }
        f_verify_partial_file(ed_dir, &pr_c, 0u, 19u,
                              "seal_crash: torn sealed log tail has exact +19B size & prefix before reopen");
    }

    (void)run_phase_in_child(seal_crash_after_c_and_rollback, &ctx,
                             "seal_crash: after-C recovery & live rollback controls exited cleanly");
    (void)run_phase_in_child(seal_rollback_on_snapshot, &ctx,
                             "seal_rollback: complete mgen1 snapshot rollback verification exited cleanly");

cleanup_seal:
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
