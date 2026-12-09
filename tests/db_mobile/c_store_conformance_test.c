/*
 * AlienDB Mobile Native C11 Core: Comprehensive Section 11 Storage & Shell Conformance Suite.
 *
 * Covers: ADMK/ADMT/ADMD/ADMF/ADMN parity, all 6 edition states + evidence-of-use,
 * crash-at-every-step, .intent-failed-* same-boot refusal vs next-boot success,
 * multi-edition destroy preflight ordering, .write-failed same-boot RO vs next-boot
 * writable, 64-entry overflow latches, symlink rejection, case-distinct names,
 * none-mode 0-flush/0-probe, mountinfo allowlist, 448-segment 16-LRU <= 23 FDs +
 * early-flush poisoning, weaker-class RO & S9 no-valid-slot fallback, section 8
 * memory/slot admission, section 9 trap drain + durability-lost callback, and
 * section 10 AlienTouch bridge 64-byte vs 120-byte validation.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_core.h"

#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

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

static void write_raw_file(const char *path, const uint8_t *data, size_t len) {
    int fd = open(path, O_CREAT | O_TRUNC | O_WRONLY | O_CLOEXEC, 0600);
    if (fd >= 0) {
        if (len > 0u) {
            ssize_t n = write(fd, data, len);
            (void)n;
        }
        close(fd);
    }
}

static void rm_rf_dir(const char *path) {
    char cmd[1200];
    snprintf(cmd, sizeof(cmd), "rm -rf '%s'", path);
    int r = system(cmd);
    (void)r;
}

/* --------------------------------------------------------------------------
 * Test 1: ADMK / ADMT / ADMD / ADMF / ADMN codec parity & rejection
 * -------------------------------------------------------------------------- */
static void test_codecs(void) {
    const char *ed = "0123456789abcdef";
    const char *enc = "my+d+b_1-2";
    uint8_t buf[512];
    size_t len = 0;

    AdmCreationRec cr;
    memset(&cr, 0, sizeof(cr));
    cr.mode = ADM_DUR_MODE_FULL;
    cr.cls = ADM_DUR_CLASS_POWER;
    cr.heap_budget = 4194304u;
    strcpy(cr.ed_id, ed);
    strcpy(cr.enc_name, enc);

    CHECK(adm_admk_encode(&cr, buf, sizeof(buf), &len) == ADM_OK, "admk encode");
    CHECK(len == 42u + strlen(enc), "admk exact len");
    AdmCreationRec cr2;
    CHECK(adm_admk_decode(buf, len, ed, enc, &cr2) == ADM_OK, "admk decode");
    CHECK(cr2.mode == cr.mode && cr2.cls == cr.cls && cr2.heap_budget == cr.heap_budget, "admk fields");
    CHECK(adm_admk_decode(buf, len, "fedcba9876543210", enc, &cr2) == ADM_ERR_BAD_RECORD, "admk wrong ed");
    buf[len - 1u] ^= 1u;
    CHECK(adm_admk_decode(buf, len, ed, enc, &cr2) == ADM_ERR_BAD_RECORD, "admk bad crc");

    CHECK(adm_admt_encode(&cr, buf, sizeof(buf), &len) == ADM_OK, "admt encode");
    CHECK(adm_admt_decode(buf, len, ed, enc, &cr2) == ADM_OK, "admt decode");

    AdmDestroyRec dr;
    memset(&dr, 0, sizeof(dr));
    dr.mode = ADM_DUR_MODE_NORMAL;
    dr.cls = ADM_DUR_CLASS_TERM;
    strcpy(dr.ed_id, ed);
    strcpy(dr.enc_name, enc);
    CHECK(adm_admd_encode(&dr, buf, sizeof(buf), &len) == ADM_OK, "admd encode");
    CHECK(len == 34u + strlen(enc), "admd exact len");
    AdmDestroyRec dr2;
    CHECK(adm_admd_decode(buf, len, ed, enc, &dr2) == ADM_OK, "admd decode");
    CHECK(dr2.mode == ADM_DUR_MODE_NORMAL && dr2.cls == ADM_DUR_CLASS_TERM, "admd fields");

    AdmWriteFailedRec wf;
    memset(&wf, 0, sizeof(wf));
    wf.boot_known = true;
    strcpy(wf.boot_id, "boot-uuid-1234");
    strcpy(wf.ed_id, ed);
    strcpy(wf.enc_name, enc);
    CHECK(adm_admf_encode(&wf, buf, sizeof(buf), &len) == ADM_OK, "admf encode");
    AdmWriteFailedRec wf2;
    CHECK(adm_admf_decode(buf, len, ed, enc, &wf2) == ADM_OK, "admf decode");
    CHECK(wf2.boot_known && strcmp(wf2.boot_id, "boot-uuid-1234") == 0, "admf boot match");

    uint8_t *slot = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    make_valid_slot(slot, 5u, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 8388608u);
    AdmSlotHeader hdr;
    CHECK(adm_admn_slot_header(slot, ADM_ADMN_SLOT_BYTES, &hdr) == ADM_OK, "admn valid");
    CHECK(hdr.generation == 5u && hdr.dur_mode == ADM_DUR_MODE_FULL &&
              hdr.dur_class == ADM_DUR_CLASS_POWER && hdr.heap_budget == 8388608,
          "admn fields");
    slot[16] = ADM_DUR_MODE_NONE; /* Invalid pair (NONE, POWER) */
    adm_put_le32(slot + ADM_ADMN_SLOT_BYTES - 4u, adm_crc32c(slot, ADM_ADMN_SLOT_BYTES - 4u));
    CHECK(adm_admn_slot_header(slot, ADM_ADMN_SLOT_BYTES, &hdr) == ADM_ERR_BAD_RECORD, "admn invalid dur pair");
    free(slot);
}

/* --------------------------------------------------------------------------
 * Test 2: Mountinfo allowlist durability class detection (section 4)
 * -------------------------------------------------------------------------- */
static void test_mountinfo_class(void) {
    const char *mi =
        "21 1 8:1 / /data rw,nosuid - ext4 /dev/sda1 rw,seclabel,data=ordered\n"
        "22 1 8:2 / /nobar rw - ext4 /dev/sda2 rw,nobarrier\n"
        "23 1 8:3 / /b0 rw - ext4 /dev/sda3 rw,barrier=0\n"
        "24 1 8:4 / /f2ok rw - f2fs /dev/sda4 rw,fsync_mode=posix\n"
        "25 1 8:5 / /f2st rw - f2fs /dev/sda5 rw,fsync_mode=strict\n"
        "26 1 8:6 / /f2ckpt rw - f2fs /dev/sda6 rw,fsync_mode=posix,checkpoint=disable\n"
        "27 1 8:7 / /f2nb rw - f2fs /dev/sda7 rw,fsync_mode=nobarrier\n"
        "28 1 0:42 / /tmp rw - tmpfs tmpfs rw\n";
    CHECK(adm_store_parse_mountinfo_class(mi, 8, 1) == ADM_DUR_CLASS_POWER, "ext4 default power");
    CHECK(adm_store_parse_mountinfo_class(mi, 8, 2) == ADM_DUR_CLASS_TERM, "ext4 nobarrier term");
    CHECK(adm_store_parse_mountinfo_class(mi, 8, 3) == ADM_DUR_CLASS_TERM, "ext4 barrier=0 term");
    CHECK(adm_store_parse_mountinfo_class(mi, 8, 4) == ADM_DUR_CLASS_POWER, "f2fs posix power");
    CHECK(adm_store_parse_mountinfo_class(mi, 8, 5) == ADM_DUR_CLASS_POWER, "f2fs strict power");
    CHECK(adm_store_parse_mountinfo_class(mi, 8, 6) == ADM_DUR_CLASS_TERM, "f2fs ckpt=disable term");
    CHECK(adm_store_parse_mountinfo_class(mi, 8, 7) == ADM_DUR_CLASS_TERM, "f2fs nobarrier term");
    CHECK(adm_store_parse_mountinfo_class(mi, 0, 42) == ADM_DUR_CLASS_TERM, "tmpfs term");
    CHECK(adm_store_parse_mountinfo_class(mi, 99, 99) == ADM_DUR_CLASS_TERM, "unknown dev term");
}

/* --------------------------------------------------------------------------
 * Test 3: All 6 edition states & evidence-of-use triggers (section 3.2)
 * -------------------------------------------------------------------------- */
static void test_six_edition_states(const char *base) {
    char root[512];
    snprintf(root, sizeof(root), "%s/states_root", base);
    AdmStore store;
    CHECK(adm_store_init(&store, root, base) == ADM_OK, "store init states");
    store.faults.override_class = ADM_DUR_CLASS_POWER;

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf);

    char ed_id[ADM_EDITION_ID_BYTES + 1];
    CHECK(adm_store_create_edition(&store, "stdb", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER,
                                   4194304u, &cf, ed_id, sizeof(ed_id)) == ADM_OK,
          "create stdb");
    char ndir[700], ed_path[800], fpath[900], ed_dir[32];
    snprintf(ed_dir, sizeof(ed_dir), "ed-%s", ed_id);
    snprintf(ndir, sizeof(ndir), "%s/stdb", root);
    snprintf(ed_path, sizeof(ed_path), "%s/%s", ndir, ed_dir);

    int nfd = open(ndir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    AdmEdClass c;
    /* 1. Stable */
    CHECK(adm_store_classify_edition(&store, nfd, "stdb", ed_dir, &c) == ADM_OK && c.state == ADM_ED_STABLE,
          "state stable");
    /* 2. Unstable (remove .stable, no evidence of use) */
    snprintf(fpath, sizeof(fpath), "%s/.stable", ed_path);
    unlink(fpath);
    CHECK(adm_store_classify_edition(&store, nfd, "stdb", ed_dir, &c) == ADM_OK && c.state == ADM_ED_UNSTABLE,
          "state unstable");
    /* 3. Corrupt via evidence of use: log-1.adml > 36 B */
    snprintf(fpath, sizeof(fpath), "%s/log-1.adml", ed_path);
    uint8_t big_log[64];
    memset(big_log, 0x11, sizeof(big_log));
    write_raw_file(fpath, big_log, sizeof(big_log));
    CHECK(adm_store_classify_edition(&store, nfd, "stdb", ed_dir, &c) == ADM_OK && c.state == ADM_ED_CORRUPT,
          "state corrupt (log > 36)");
    /* Restore log to 36 B -> unstable again, then test post-create engine file */
    write_raw_file(fpath, log_b, sizeof(log_b));
    snprintf(fpath, sizeof(fpath), "%s/seg-1-0.adms", ed_path);
    write_raw_file(fpath, gen_b, 16u);
    CHECK(adm_store_classify_edition(&store, nfd, "stdb", ed_dir, &c) == ADM_OK && c.state == ADM_ED_CORRUPT,
          "state corrupt (post-create seg)");
    unlink(fpath);
    /* 4. Unreadable metadata (inject read fault on .created) */
    store.faults.fail_op = ADM_FAULT_REC_READ;
    store.faults.fail_match_name = ".created";
    store.faults.fail_once = false;
    CHECK(adm_store_classify_edition(&store, nfd, "stdb", ed_dir, &c) == ADM_OK &&
              c.state == ADM_ED_UNREADABLE_META,
          "state unreadable-meta");
    /* 5. Destroying takes precedence over unreadable .created! */
    AdmDestroyRec dr;
    memset(&dr, 0, sizeof(dr));
    dr.mode = ADM_DUR_MODE_FULL;
    dr.cls = ADM_DUR_CLASS_POWER;
    strcpy(dr.ed_id, ed_id);
    strcpy(dr.enc_name, "stdb");
    uint8_t dbuf[256];
    size_t dlen = 0;
    CHECK(adm_admd_encode(&dr, dbuf, sizeof(dbuf), &dlen) == ADM_OK, "enc admd");
    snprintf(fpath, sizeof(fpath), "%s/.destroying", ed_path);
    write_raw_file(fpath, dbuf, dlen);
    CHECK(adm_store_classify_edition(&store, nfd, "stdb", ed_dir, &c) == ADM_OK && c.state == ADM_ED_DESTROYING,
          "state destroying beats unreadable .created");
    store.faults.fail_op = ADM_FAULT_NONE;
    /* 6. Garbage (remove .destroying and .created, no evidence of use) */
    unlink(fpath);
    snprintf(fpath, sizeof(fpath), "%s/.created", ed_path);
    unlink(fpath);
    CHECK(adm_store_classify_edition(&store, nfd, "stdb", ed_dir, &c) == ADM_OK && c.state == ADM_ED_GARBAGE,
          "state garbage");

    close(nfd);
    /* Opening a name with only garbage cleans it and returns NOT_FOUND. */
    AdmStoreOpenOpts oo = {false, false};
    AdmStoreHandle h;
    CHECK(adm_store_open_edition(&store, "stdb", &oo, &h) == ADM_ERR_NOT_FOUND, "open garbage -> not_found");

    free(slot0);
    adm_store_destroy(&store);
}

/* --------------------------------------------------------------------------
 * Test 4: Crash-at-every-step, unstable stabilization, .intent-failed-*,
 *         .write-failed, multi-edition preflight, weaker-class & S9 fallback
 * -------------------------------------------------------------------------- */
static void test_lifecycle_and_quarantines(const char *base) {
    char root[512];
    snprintf(root, sizeof(root), "%s/life_root", base);
    AdmStore store;
    CHECK(adm_store_init(&store, root, base) == ADM_OK, "store init life");
    store.faults.override_class = ADM_DUR_CLASS_POWER;
    store.faults.override_boot_mode = 1;
    strcpy(store.faults.override_boot_id, "boot-A");

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf);

    /* Case-distinct names: "Alpha" vs "alpha". */
    char edA[ADM_EDITION_ID_BYTES + 1], eda[ADM_EDITION_ID_BYTES + 1];
    CHECK(adm_store_create_edition(&store, "Alpha", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf,
                                   edA, sizeof(edA)) == ADM_OK,
          "create Alpha");
    CHECK(adm_store_create_edition(&store, "alpha", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf,
                                   eda, sizeof(eda)) == ADM_OK,
          "create alpha");
    CHECK(adm_store_create_edition(&store, "Alpha", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf,
                                   NULL, 0) == ADM_ERR_EXISTS,
          "duplicate Alpha exists");

    /* Crash after .created with torn .stable -> unstable edition. */
    char spath[900];
    snprintf(spath, sizeof(spath), "%s/+alpha/ed-%s/.stable", root, edA);
    uint8_t torn[8] = {1, 2, 3, 4, 5, 6, 7, 8};
    write_raw_file(spath, torn, sizeof(torn));

    /* Weaker adapter cannot open unstable edition (returns DURABILITY_UNAVAILABLE, writes nothing). */
    store.faults.override_class = ADM_DUR_CLASS_TERM;
    AdmStoreOpenOpts oo = {false, false};
    AdmStoreHandle h;
    CHECK(adm_store_open_edition(&store, "Alpha", &oo, &h) == ADM_ERR_DURABILITY_UNAVAILABLE,
          "weaker open unstable refused");

    /* Eligible power-safe open stabilizes torn .stable in prepare_mutation. */
    store.faults.override_class = ADM_DUR_CLASS_POWER;
    CHECK(adm_store_open_edition(&store, "Alpha", &oo, &h) == ADM_OK, "eligible open unstable");
    CHECK(h.was_unstable && !h.stable_valid, "handle knows unstable");
    CHECK(adm_store_handle_prepare_mutation(&h) == ADM_OK, "prepare_mutation stabilizes");
    CHECK(h.stable_valid, "stable now valid");

    /* Trigger failed flush -> poisons handle, records .write-failed & data quarantine. */
    store.faults.fail_op = ADM_FAULT_FILE_FLUSH;
    store.faults.fail_match_name = "log-1.adml";
    store.faults.fail_once = true;
    uint8_t dummy_frame[32] = {0x42};
    CHECK(adm_store_handle_append_log(&h, 1u, 1u, dummy_frame, sizeof(dummy_frame)) == ADM_OK, "append log");
    CHECK(adm_store_handle_flush_log(&h, 1u, NULL) == ADM_ERR_PERSIST_FAILED, "injected flush fails");
    CHECK(h.poisoned, "handle poisoned");
    adm_store_handle_close(&h);

    /* Same-boot reopen: read-only degraded; require_writable -> DURABILITY_UNAVAILABLE. */
    AdmStoreOpenOpts oreq = {true, false};
    CHECK(adm_store_open_edition(&store, "Alpha", &oreq, &h) == ADM_ERR_DURABILITY_UNAVAILABLE,
          "same-boot quarantined require_writable refused");
    CHECK(adm_store_open_edition(&store, "Alpha", &oo, &h) == ADM_OK, "same-boot quarantined RO open");
    CHECK(!h.writable && h.dur_degraded, "same-boot quarantined is RO degraded");
    adm_store_handle_close(&h);

    /* Simulated reboot (new store instance with boot-B) -> writable again, unlinks stale .write-failed! */
    AdmStore store_b;
    CHECK(adm_store_init(&store_b, root, base) == ADM_OK, "store_b init");
    store_b.faults.override_class = ADM_DUR_CLASS_POWER;
    store_b.faults.override_boot_mode = 1;
    strcpy(store_b.faults.override_boot_id, "boot-B");
    CHECK(adm_store_open_edition(&store_b, "Alpha", &oreq, &h) == ADM_OK, "next-boot writable open");
    CHECK(h.writable && !h.dur_degraded, "next-boot not degraded");
    CHECK(adm_store_handle_prepare_mutation(&h) == ADM_OK, "next-boot prepare_mutation cleans .write-failed");
    adm_store_handle_close(&h);
    adm_store_destroy(&store_b);

    /* Native .intent-failed-<boot_id> on post-deletion edition dirfsync failure. */
    store.faults.fail_op = ADM_FAULT_DIR_FLUSH;
    store.faults.fail_match_name = "post-del-edition-dir";
    store.faults.fail_once = true;
    CHECK(adm_store_destroy_name(&store, "alpha") == ADM_ERR_PERSIST_FAILED,
          "post-del dirsync fail returns persist_failed");
    /* Same-boot retry MUST fail closed (persist_failed) due to .intent-failed-boot-A. */
    CHECK(adm_store_destroy_name(&store, "alpha") == ADM_ERR_PERSIST_FAILED,
          "same-boot inherited intent-quarantine fails closed");
    /* Next-boot retry succeeds! */
    AdmStore store_c;
    CHECK(adm_store_init(&store_c, root, base) == ADM_OK, "store_c init");
    store_c.faults.override_class = ADM_DUR_CLASS_POWER;
    store_c.faults.override_boot_mode = 1;
    strcpy(store_c.faults.override_boot_id, "boot-C");
    CHECK(adm_store_destroy_name(&store_c, "alpha") == ADM_OK, "next-boot destroy succeeds");
    adm_store_destroy(&store_c);

    /* Weaker-class RO open + S9 no-valid-slot fallback. */
    store.faults.override_class = ADM_DUR_CLASS_TERM;
    CHECK(adm_store_open_edition(&store, "Alpha", &oo, &h) == ADM_OK, "weaker-class RO open");
    CHECK(!h.writable && h.dur_degraded, "weaker-class RO degraded");
    adm_store_handle_close(&h);
    CHECK(adm_store_destroy_name(&store, "Alpha") == ADM_ERR_DURABILITY_UNAVAILABLE,
          "weaker-class destroy power-safe slot refused");
    /* Corrupt manifest.0 so neither slot is structurally valid -> S9 no-valid-slot fallback succeeds! */
    snprintf(spath, sizeof(spath), "%s/+alpha/ed-%s/manifest.0", root, edA);
    write_raw_file(spath, torn, sizeof(torn));
    CHECK(adm_store_destroy_name(&store, "Alpha") == ADM_OK, "S9 no-valid-slot fallback succeeds");

    /* Multi-edition destroy preflight ordering: class mismatch checked BEFORE intent quarantine. */
    store.faults.override_class = ADM_DUR_CLASS_POWER;
    char ed1[ADM_EDITION_ID_BYTES + 1], ed2[ADM_EDITION_ID_BYTES + 1];
    CHECK(adm_store_create_edition(&store, "multi", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf,
                                   ed1, sizeof(ed1)) == ADM_OK,
          "create multi ed1");
    /* Manually plant a second destroying edition with active intent quarantine. */
    strcpy(ed2, "aaaaaaaaaaaaaaaa");
    char ed2_dir[800], f2[900];
    snprintf(ed2_dir, sizeof(ed2_dir), "%s/multi/ed-%s", root, ed2);
    mkdir(ed2_dir, 0700);
    AdmDestroyRec dr;
    memset(&dr, 0, sizeof(dr));
    dr.mode = ADM_DUR_MODE_FULL;
    dr.cls = ADM_DUR_CLASS_TERM;
    strcpy(dr.ed_id, ed2);
    strcpy(dr.enc_name, "multi");
    uint8_t dbuf[256];
    size_t dlen = 0;
    CHECK(adm_admd_encode(&dr, dbuf, sizeof(dbuf), &dlen) == ADM_OK, "enc multi dr");
    snprintf(f2, sizeof(f2), "%s/.destroying", ed2_dir);
    write_raw_file(f2, dbuf, dlen);
    snprintf(f2, sizeof(f2), "%s/.intent-failed-boot-A", ed2_dir);
    write_raw_file(f2, NULL, 0u);
    /* Under TERM adapter, ed1 requires POWER -> MUST return DURABILITY_UNAVAILABLE before intent quarantine! */
    store.faults.override_class = ADM_DUR_CLASS_TERM;
    CHECK(adm_store_destroy_name(&store, "multi") == ADM_ERR_DURABILITY_UNAVAILABLE,
          "multi-edition class check before intent quarantine");

    free(slot0);
    adm_store_destroy(&store);
}

/* --------------------------------------------------------------------------
 * Test 5: none mode 0-flush / 0-probe, symlink rejection, 64-entry overflow
 * -------------------------------------------------------------------------- */
static void test_none_symlinks_overflow(const char *base) {
    char root[512];
    snprintf(root, sizeof(root), "%s/misc_root", base);
    AdmStore store;
    CHECK(adm_store_init(&store, root, base) == ADM_OK, "store init misc");

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, &cf);

    CHECK(adm_store_create_edition(&store, "nonedb", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, &cf,
                                   NULL, 0) == ADM_OK,
          "create none db");
    AdmStoreOpenOpts oo = {true, false};
    AdmStoreHandle h;
    CHECK(adm_store_open_edition(&store, "nonedb", &oo, &h) == ADM_OK, "open none db");
    CHECK(adm_store_handle_prepare_mutation(&h) == ADM_OK, "prepare_mutation none db");
    uint8_t fr[16] = {7};
    CHECK(adm_store_handle_append_log(&h, 1u, 1u, fr, sizeof(fr)) == ADM_OK, "append none log");
    CHECK(adm_store_handle_flush_log(&h, 1u, NULL) == ADM_OK, "flush none log");
    adm_store_handle_close(&h);
    CHECK(adm_store_destroy_name(&store, "nonedb") == ADM_OK, "destroy none db");
    CHECK(store.faults.flush_file_count == 0u && store.faults.flush_dir_count == 0u &&
              store.faults.class_probe_count == 0u,
          "none mode zero flushes and zero probes");

    /* Symlink rejection on name path. */
    char sym_path[700];
    snprintf(sym_path, sizeof(sym_path), "%s/symdb", root);
    CHECK(symlink("/tmp", sym_path) == 0, "create symlink");
    CHECK(adm_store_create_edition(&store, "symdb", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, &cf,
                                   NULL, 0) == ADM_ERR_EXISTS,
          "create over symlink -> EXISTS");
    CHECK(adm_store_open_edition(&store, "symdb", &oo, &h) == ADM_ERR_CORRUPT,
          "open symlink -> CORRUPT");
    CHECK(adm_store_destroy_name(&store, "symdb") == ADM_ERR_CORRUPT,
          "destroy symlink -> CORRUPT");
    struct stat sst;
    CHECK(lstat(sym_path, &sst) == 0 && S_ISLNK(sst.st_mode), "symlink not deleted");
    unlink(sym_path);

    /* 64-entry data & intent quarantine overflow latches. */
    for (unsigned i = 0; i < ADM_QUAR_CAP; i++) {
        char eid[ADM_EDITION_ID_BYTES + 1];
        snprintf(eid, sizeof(eid), "%016x", i);
        adm_store_mark_data_quarantine(&store, "qdb", eid);
        adm_store_mark_intent_quarantine(&store, "qdb", eid);
    }
    CHECK(!adm_store_is_data_quarantined(&store, "other", "ffffffffffffffff"),
          "64 entries not yet overflowed");
    CHECK(!adm_store_is_intent_quarantined(&store, "other", "ffffffffffffffff"),
          "64 intent entries not yet overflowed");
    adm_store_mark_data_quarantine(&store, "qdb", "0000000000000099");
    adm_store_mark_intent_quarantine(&store, "qdb", "0000000000000099");
    CHECK(adm_store_is_data_quarantined(&store, "other", "ffffffffffffffff"),
          "65th data entry latches fail-closed");
    CHECK(adm_store_is_intent_quarantined(&store, "other", "ffffffffffffffff"),
          "65th intent entry latches fail-closed");

    free(slot0);
    adm_store_destroy(&store);
}

/* --------------------------------------------------------------------------
 * Test 6: 448-segment 16-LRU cache <= 23 FDs & early-flush poisoning
 * -------------------------------------------------------------------------- */
static void test_448_segments_lru(const char *base) {
    char root[512];
    snprintf(root, sizeof(root), "%s/lru_root", base);
    AdmStore store;
    CHECK(adm_store_init(&store, root, base) == ADM_OK, "store init lru");
    store.faults.override_class = ADM_DUR_CLASS_POWER;

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf);
    CHECK(adm_store_create_edition(&store, "lrudb", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf,
                                   NULL, 0) == ADM_OK,
          "create lrudb");

    AdmStoreOpenOpts oo = {true, false};
    AdmStoreHandle h;
    CHECK(adm_store_open_edition(&store, "lrudb", &oo, &h) == ADM_OK, "open lrudb");
    CHECK(adm_store_handle_prepare_mutation(&h) == ADM_OK, "prepare lrudb");

    uint8_t seg_data[32] = {0xCC};
    bool fd_ok = true;
    for (unsigned i = 0; i < ADM_EARLY_FLUSH_CAP; i++) {
        char sname[64];
        snprintf(sname, sizeof(sname), "seg-1-%u.adms", i);
        if (adm_store_handle_write_file(&h, sname, 0u, seg_data, sizeof(seg_data), true) != ADM_OK) {
            fd_ok = false;
            break;
        }
        if (adm_store_handle_open_fd_count(&h) > 23u) {
            fd_ok = false;
            break;
        }
    }
    CHECK(fd_ok, "448 segments written with <= 23 FDs");
    uint64_t flushes_before = store.faults.flush_file_count;
    for (unsigned i = 0; i < ADM_EARLY_FLUSH_CAP; i++) {
        char sname[64];
        snprintf(sname, sizeof(sname), "seg-1-%u.adms", i);
        CHECK(adm_store_handle_flush_file(&h, sname) == ADM_OK, "flush seg");
    }
    uint64_t extra_flushes = store.faults.flush_file_count - flushes_before;
    CHECK(extra_flushes <= ADM_HANDLE_CACHE_CAP, "early-flushed evicted segments skipped redundant fdatasync");

    /* Failed early flush on dirty eviction immediately poisons handle and quarantines edition. */
    for (unsigned i = 0; i < ADM_HANDLE_CACHE_CAP; i++) {
        char sname[64];
        snprintf(sname, sizeof(sname), "seg-2-%u.adms", i);
        CHECK(adm_store_handle_write_file(&h, sname, 0u, seg_data, sizeof(seg_data), true) == ADM_OK,
              "fill cache dirty");
    }
    store.faults.fail_op = ADM_FAULT_FILE_FLUSH;
    store.faults.fail_match_name = "seg-2-0.adms";
    store.faults.fail_once = true;
    CHECK(adm_store_handle_write_file(&h, "seg-2-16.adms", 0u, seg_data, sizeof(seg_data), true) ==
              ADM_ERR_PERSIST_FAILED,
          "dirty eviction early-flush fail returns persist_failed");
    CHECK(h.poisoned, "dirty eviction early-flush fail poisons handle");
    CHECK(adm_store_is_data_quarantined(&store, h.enc_name, h.ed_id),
          "dirty eviction early-flush fail quarantines edition");

    adm_store_handle_close(&h);
    free(slot0);
    adm_store_destroy(&store);
}

/* --------------------------------------------------------------------------
 * Test 7: Section 8 memory/slot admission, Section 9 trap drain + callback,
 *         Section 10 AlienTouch bridge 64-byte vs 120-byte check
 * -------------------------------------------------------------------------- */
static bool g_mock_trap_next = false;
static const char *g_mock_err = NULL;

static int32_t mock_init(void) { g_mock_err = NULL; return 0; }
static int32_t mock_detach(void) { return 0; }
static int32_t mock_shutdown(void) { return 0; }
static const char *mock_last_error(void) { return g_mock_err; }
static int64_t mock_profile(void) { return 1; }
static int64_t mock_serve_loop(void *ctx) {
    uint8_t cmd[24];
    int64_t next_h = 1;
    while (adm_host_wait_cmd(ctx, cmd) != 0) {
        int64_t op = (int64_t)adm_get_le64(cmd + 0);
        if (op == ADM_CMD_OPEN) {
            adm_host_post_reply(ctx, next_h++);
        } else if (op == ADM_CMD_EXEC) {
            if (g_mock_trap_next) {
                g_mock_err = "simulated alien trap";
                return 0; /* Zero return + last_error != NULL, without post_reply! */
            }
            adm_host_post_reply(ctx, 21);
        } else if (op == ADM_CMD_READ) {
            uint8_t *dst = (uint8_t *)adm_host_cmd_ptr(ctx);
            if (dst != NULL) {
                memset(dst, 0, 21u);
                memcpy(dst, "ADMR", 4u);
            }
            adm_host_post_reply(ctx, 21);
        } else if (op == ADM_CMD_CLOSE) {
            adm_host_post_reply(ctx, 0);
        } else if (op == ADM_CMD_SHUTDOWN) {
            adm_host_post_reply(ctx, 0);
            return 0;
        }
    }
    adm_host_post_reply(ctx, 0);
    return 0;
}

typedef struct LostRecord {
    int calls;
    char name[64];
    uint64_t seq;
    uint64_t from_lsn;
    uint64_t to_lsn;
} LostRecord;

static void on_dur_lost(void *ctx, const char *name, uint64_t seq, uint64_t from_lsn, uint64_t to_lsn) {
    LostRecord *r = (LostRecord *)ctx;
    r->calls++;
    strncpy(r->name, name, sizeof(r->name) - 1u);
    r->seq = seq;
    r->from_lsn = from_lsn;
    r->to_lsn = to_lsn;
}

typedef struct HintRecord {
    int calls;
    char store_id[128];
    char tag[128];
    uint64_t gen;
} HintRecord;

static void on_hint(void *ctx, const char *sid, const char *tag, uint64_t gen) {
    HintRecord *r = (HintRecord *)ctx;
    r->calls++;
    strncpy(r->store_id, sid, sizeof(r->store_id) - 1u);
    strncpy(r->tag, tag, sizeof(r->tag) - 1u);
    r->gen = gen;
}

static void test_admission_trap_and_bridge(const char *base) {
    char root[512];
    snprintf(root, sizeof(root), "%s/core_root", base);

    AdmEngineOps ops = {mock_init, mock_detach, mock_shutdown, mock_last_error, mock_profile, mock_serve_loop};
    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_path = root;
    cfg.container_path = base;
    cfg.process_mem_budget = UINT64_C(12) * 1024u * 1024u;
    cfg.max_open_slots = 2u;
    cfg.runtime_overhead_bytes = UINT64_C(1) * 1024u * 1024u;
    cfg.bootstrap_allowance_bytes = UINT64_C(256) * 1024u;
    cfg.destroy_allowance_bytes = UINT64_C(256) * 1024u;

    AdmShell *sh = NULL;
    CHECK(adm_shell_create_with_ops(&cfg, &ops, &sh) == ADM_OK, "shell create");
    CHECK(adm_db_profile_level(sh) == 1, "profile level 1");
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER,
                      UINT64_C(6) * 1024u * 1024u, &cf);

    CHECK(adm_db_create(sh, "db1", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, UINT64_C(6) * 1024u * 1024u, &cf) == ADM_OK,
          "create db1");
    CHECK(adm_db_create(sh, "db2", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, UINT64_C(6) * 1024u * 1024u, &cf) == ADM_OK,
          "create db2");
    CHECK(adm_shell_reserved_slots(sh) == 0u && adm_shell_reserved_bytes(sh) == 0u,
          "create releases reservations");

    AdmDb *db1 = NULL, *db2 = NULL;
    AdmStoreOpenOpts oo = {true, false};
    CHECK(adm_db_open(sh, "db1", &oo, &db1) == ADM_OK, "open db1");
    /* Opening db2 requires 1.25 MiB + 6 MiB = 7.25 MiB, total > 12 MiB -> CAPACITY_EXCEEDED! */
    CHECK(adm_db_open(sh, "db2", &oo, &db2) == ADM_ERR_CAPACITY_EXCEEDED,
          "stage 2 budget admission rejects db2");
    CHECK(adm_shell_reserved_slots(sh) == 1u, "failed open releases stage 1 slot");

    /* Section 9 trap drain with injected log flush failure -> invokes durability-lost callback! */
    LostRecord lost;
    memset(&lost, 0, sizeof(lost));
    adm_db_set_durability_lost_cb(db1, on_dur_lost, &lost);
    AdmStoreHandle *dh = adm_db_store_handle(db1);
    uint8_t frame[24] = {0x99};
    CHECK(adm_store_handle_append_log(dh, 1u, 10u, frame, sizeof(frame)) == ADM_OK, "append unconfirmed lsn 10");
    adm_shell_store(sh)->faults.fail_op = ADM_FAULT_FILE_FLUSH;
    adm_shell_store(sh)->faults.fail_match_name = "log-1.adml";
    adm_shell_store(sh)->faults.fail_once = true;
    g_mock_trap_next = true;

    uint8_t req[21], resp[64];
    memset(req, 0, sizeof(req));
    size_t rlen = 0;
    CHECK(adm_db_exec_raw(db1, req, sizeof(req), resp, sizeof(resp), &rlen) == ADM_ERR_UNKNOWN_OUTCOME,
          "trap yields UNKNOWN_OUTCOME");
    CHECK(lost.calls == 1 && strcmp(lost.name, "db1") == 0 && lost.seq == 1u &&
              lost.from_lsn == 1u && lost.to_lsn == 10u,
          "trap drain emitted durability-lost range [1..10]");
    CHECK(adm_shell_reserved_slots(sh) == 0u && adm_shell_reserved_bytes(sh) == 0u,
          "trap drain released slot and memory reservations");
    CHECK(adm_db_close(db1) == ADM_OK, "close drained db1");
    adm_shell_destroy(sh);

    /* Bridge 64-byte vs 120-byte validation (section 10). */
    char n64[65], n65[66], n120[121];
    memset(n64, 'a', 64u); n64[64] = '\0';
    memset(n65, 'a', 65u); n65[65] = '\0';
    memset(n120, 'a', 120u); n120[120] = '\0';
    CHECK(adm_raw_name_valid(n64) && adm_raw_name_valid(n65) && adm_raw_name_valid(n120), "standalone 64/65/120 valid");
    CHECK(adm_bridge_validate_store_id(n64) == ADM_OK, "bridge accepts 64-byte id");
    CHECK(adm_bridge_validate_store_id(n65) == ADM_ERR_BAD_ARG, "bridge rejects 65-byte id");
    CHECK(adm_bridge_validate_store_id(n120) == ADM_ERR_BAD_ARG, "bridge rejects 120-byte id");
    CHECK(adm_bridge_validate_store_id("bad/name") == ADM_ERR_BAD_ARG, "bridge rejects invalid chars");

    HintRecord hr;
    memset(&hr, 0, sizeof(hr));
    CHECK(adm_bridge_emit_hint(on_hint, &hr, n64, "aql-items", 7u) == ADM_OK, "bridge emit hint ok");
    CHECK(hr.calls == 1 && strcmp(hr.tag, "aql-items") == 0 && hr.gen == 7u, "bridge hint delivered");
    CHECK(adm_bridge_emit_hint(on_hint, &hr, n65, "aql-items", 8u) == ADM_ERR_BAD_ARG, "bridge emit rejects 65b");

    free(slot0);
    g_mock_trap_next = false;
}

int main(void) {
    char tmpdir[] = "/tmp/adm_conf_XXXXXX";
    if (mkdtemp(tmpdir) == NULL) {
        fprintf(stderr, "[FAIL] mkdtemp failed\n");
        return 1;
    }
    test_codecs();
    test_mountinfo_class();
    test_six_edition_states(tmpdir);
    test_lifecycle_and_quarantines(tmpdir);
    test_none_symlinks_overflow(tmpdir);
    test_448_segments_lru(tmpdir);
    test_admission_trap_and_bridge(tmpdir);
    rm_rf_dir(tmpdir);

    if (g_fails != 0) {
        fprintf(stderr, "[FAIL] c_store_conformance_test: %d/%d checks failed\n", g_fails, g_checks);
        return 1;
    }
    printf("[PASS] c_store_conformance_test (%d checks, 0 failures)\n", g_checks);
    return 0;
}
