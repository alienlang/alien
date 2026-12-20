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

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#if defined(__linux__)
#include <sys/sysmacros.h>
#endif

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
    /* Intentional strictness (Sol M3): embedded NUL inside wire enc_name must be rejected even with valid CRC32C. */
    CHECK(adm_admk_encode(&cr, buf, sizeof(buf), &len) == ADM_OK, "admk re-encode for nul check");
    buf[len - 5u] = 0u;
    adm_put_le32(buf + len - 4u, adm_crc32c(buf, len - 4u));
    CHECK(adm_admk_decode(buf, len, ed, enc, &cr2) == ADM_ERR_BAD_RECORD, "admk embedded nul in wire enc_name rejected");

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

    /* Verify HW adm_crc32c_update matches bitwise Castagnoli 0x82F63B78 across all folding boundaries (0..300 + 384/512/4096/65536). */
    {
        uint8_t *cbuf = (uint8_t *)malloc(65536u);
        CHECK(cbuf != NULL, "crc buf alloc");
        for (size_t i = 0u; i < 65536u; i++) {
            cbuf[i] = (uint8_t)((i * 131u + 37u) & 0xFFu);
        }
        bool crc_ok = true;
        static const size_t extra_lens[] = {383u, 384u, 385u, 512u, 4096u, 65536u};
        for (size_t idx = 0u; idx < 301u + 6u; idx++) {
            size_t n = (idx <= 300u) ? idx : extra_lens[idx - 301u];
            uint32_t seed = (uint32_t)((idx + 1u) * 2654435761u);
            uint32_t ref = seed ^ 0xFFFFFFFFu;
            for (size_t j = 0u; j < n; j++) {
                ref ^= (uint32_t)cbuf[j];
                for (int b = 0; b < 8; b++) {
                    ref = (ref >> 1) ^ ((ref & 1u) ? 0x82F63B78u : 0u);
                }
            }
            ref ^= 0xFFFFFFFFu;
            if (adm_crc32c_update(seed, cbuf, n) != ref) {
                crc_ok = false;
                break;
            }
        }
        CHECK(crc_ok, "adm_crc32c_update hw==bitwise 0..300 + 384/512/4096/65536");
        free(cbuf);
    }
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
        "28 1 0:42 / /tmp rw - tmpfs tmpfs rw\n"
        "29 1 8:8 / /f2ckpt0 rw - f2fs /dev/sda8 rw,lazytime,checkpoint=disable:0,fsync_mode=posix\n"
        "30 1 8:9 / /f2ckptp rw - f2fs /dev/sda9 rw,fsync_mode=posix,checkpoint=disable:10%\n"
        "31 1 8:10 / /f2ckptn rw - f2fs /dev/sda10 rw,fsync_mode=strict,checkpoint=disable:1024\n"
        "32 1 8:11 / /f2ckptf6 rw,checkpoint=disable:0 - f2fs /dev/sda11 rw,fsync_mode=posix\n"
        "33 1 8:12 / /f2ckptb6 rw,checkpoint=disable - f2fs /dev/sda12 rw,fsync_mode=posix\n"
        "34 1 8:13 / /f2ckptd rw - f2fs /dev/sda13 rw,fsync_mode=posix,checkpoint=disabled\n"
        "35 1 8:14 / /f2ckptx rw - f2fs /dev/sda14 rw,fsync_mode=posix,xcheckpoint=disable:0\n"
        "36 1 8:15 / /f2ckptf rw - f2fs /dev/sda15 rw,fsync_mode=posix,checkpoint=disablf\n"
        "37 1 8:16 / /f2ckptc rw - f2fs /dev/sda16 rw,fsync_mode=posix,checkpoint=disablx:0\n"
        "38 1 8:17 / /f2ckptm rw - f2fs /dev/sda17 rw,fsync_mode=posix,checkpoint=disabl:0\n"
        "39 1 8:18 / /f2ckpte rw - f2fs /dev/sda18 rw,fsync_mode=posix,checkpoint=disable:\n";
    static const struct { unsigned long maj, min; uint8_t want; const char *lbl; } mi_cases[] = {
        {8, 1, ADM_DUR_CLASS_POWER, "ext4 default power"}, {8, 2, ADM_DUR_CLASS_TERM, "ext4 nobarrier term"},
        {8, 3, ADM_DUR_CLASS_TERM, "ext4 barrier=0 term"}, {8, 4, ADM_DUR_CLASS_POWER, "f2fs posix power"},
        {8, 5, ADM_DUR_CLASS_POWER, "f2fs strict power"}, {8, 6, ADM_DUR_CLASS_TERM, "f2fs ckpt=disable term"},
        {8, 7, ADM_DUR_CLASS_TERM, "f2fs nobarrier term"}, {0, 42, ADM_DUR_CLASS_TERM, "tmpfs term"},
        {99, 99, ADM_DUR_CLASS_TERM, "unknown dev term"}, {8, 8, ADM_DUR_CLASS_TERM, "f2fs ckpt=disable:0 term"},
        {8, 9, ADM_DUR_CLASS_TERM, "f2fs ckpt=disable:10% term"}, {8, 10, ADM_DUR_CLASS_TERM, "f2fs ckpt=disable:1024 term"},
        {8, 11, ADM_DUR_CLASS_TERM, "f2fs mount_opts ckpt=disable:0 term"}, {8, 12, ADM_DUR_CLASS_TERM, "f2fs mount_opts ckpt=disable term"},
        {8, 13, ADM_DUR_CLASS_POWER, "f2fs non-colon checkpoint=disabled power"}, {8, 14, ADM_DUR_CLASS_POWER, "f2fs xcheckpoint=disable:0 power"},
        {8, 15, ADM_DUR_CLASS_POWER, "f2fs near-miss checkpoint=disablf power"}, {8, 16, ADM_DUR_CLASS_POWER, "f2fs near-miss checkpoint=disablx:0 power"},
        {8, 17, ADM_DUR_CLASS_POWER, "f2fs near-miss checkpoint=disabl:0 power"}, {8, 18, ADM_DUR_CLASS_TERM, "f2fs empty-arg checkpoint=disable: term"}
    };
    for (size_t i = 0; i < sizeof(mi_cases) / sizeof(mi_cases[0]); i++) {
        CHECK(adm_store_parse_mountinfo_class(mi, mi_cases[i].maj, mi_cases[i].min) == mi_cases[i].want, mi_cases[i].lbl);
    }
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

    /* 16-log rotation + 448-segment FD-count test (Sol H5: strictly <= 23 FDs). */
    uint8_t log_frame[32] = {0xDD};
    bool rot_fd_ok = true;
    for (uint64_t lseq = 1u; lseq <= ADM_MAX_LOGS; lseq++) {
        if (adm_store_handle_append_log(&h, lseq, lseq * 10u, log_frame, sizeof(log_frame)) != ADM_OK) {
            rot_fd_ok = false;
            break;
        }
        if (adm_store_handle_open_fd_count(&h) > 23u) {
            rot_fd_ok = false;
            break;
        }
        uint64_t fl = 0u;
        if (adm_store_handle_flush_log(&h, lseq, &fl) != ADM_OK || fl != lseq * 10u) {
            rot_fd_ok = false;
            break;
        }
        if (adm_store_handle_open_fd_count(&h) > 23u) {
            rot_fd_ok = false;
            break;
        }
    }
    CHECK(rot_fd_ok, "16 log rotations + 448 segments stay strictly <= 23 FDs");

    /* Verify Sol H3: delete_file rejects pinned/active files, allows obsolete segment. */
    CHECK(adm_store_handle_delete_file(&h, "manifest.0") == ADM_ERR_BAD_ARG, "delete manifest.0 rejected");
    CHECK(adm_store_handle_delete_file(&h, "manifest.1") == ADM_ERR_BAD_ARG, "delete manifest.1 rejected");
    CHECK(adm_store_handle_delete_file(&h, "genesis.adms") == ADM_ERR_BAD_ARG, "delete genesis rejected");
    CHECK(adm_store_handle_delete_file(&h, "log-16.adml") == ADM_ERR_BAD_ARG, "delete active log-16 rejected");
    CHECK(adm_store_handle_delete_file(&h, "seg-1-0.adms") == ADM_OK, "delete obsolete seg-1-0 ok");

    /* Verify Sol M11: checked offset overflow & u60 bounds rejected cleanly. */
    uint8_t tmp_b[8];
    size_t tmp_r = 0u;
    CHECK(adm_store_handle_read_file(&h, "seg-1-1.adms", UINT64_MAX - 2u, tmp_b, 8u, &tmp_r) == ADM_ERR_BAD_ARG,
          "read_file rejects offset overflow");
    CHECK(adm_store_handle_write_file(&h, "seg-1-1.adms", UINT64_MAX - 2u, tmp_b, 8u, false) == ADM_ERR_BAD_ARG,
          "write_file rejects offset overflow");
    CHECK(adm_store_handle_append_log(&h, ADM_U60_MAX + 1u, 1u, log_frame, sizeof(log_frame)) == ADM_ERR_BAD_ARG,
          "append_log rejects log_seq > u60");
    CHECK(adm_store_handle_append_log(&h, 16u, ADM_U60_MAX + 1u, log_frame, sizeof(log_frame)) == ADM_ERR_BAD_ARG,
          "append_log rejects lsn > u60");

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
    CHECK(adm_store_handle_delete_file(&h, "seg-1-1.adms") == ADM_ERR_POISONED,
          "delete_file rejected on poisoned handle");
    CHECK(adm_store_is_data_quarantined(&store, h.enc_name, h.ed_id),
          "dirty eviction early-flush fail quarantines edition");

    adm_store_handle_close(&h);
    free(slot0);
    adm_store_destroy(&store);
}

/* --------------------------------------------------------------------------
 * Test 6B: Additional POSIX storage regressions (Sol H3, H6, M8, M9, M10)
 * -------------------------------------------------------------------------- */
static void test_storage_hardening_regressions(const char *base) {
    /* 1. Sol M8: disagreeing .created vs .stable classified as ADM_ED_CORRUPT. */
    char root_m8[512];
    snprintf(root_m8, sizeof(root_m8), "%s/m8_root", base);
    AdmStore st;
    CHECK(adm_store_init(&st, root_m8, base) == ADM_OK, "m8 store init");
    st.faults.override_class = ADM_DUR_CLASS_POWER;
    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_b[64], log_b[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_b, log_b, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf);
    char ed_id[ADM_EDITION_ID_BYTES + 1];
    CHECK(adm_store_create_edition(&st, "m8db", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf,
                                   ed_id, sizeof(ed_id)) == ADM_OK,
          "m8 create");
    /* Rewrite .stable with a different heap_budget -> classifier MUST return ADM_ED_CORRUPT! */
    char stab_path[768];
    snprintf(stab_path, sizeof(stab_path), "%s/m8db/ed-%s/.stable", root_m8, ed_id);
    AdmCreationRec bad_stab;
    memset(&bad_stab, 0, sizeof(bad_stab));
    bad_stab.mode = ADM_DUR_MODE_FULL;
    bad_stab.cls = ADM_DUR_CLASS_POWER;
    bad_stab.heap_budget = 8388608u; /* Disagrees with .created (4194304)! */
    strcpy(bad_stab.ed_id, ed_id);
    strcpy(bad_stab.enc_name, "m8db");
    uint8_t sbuf[512];
    size_t slen = 0u;
    CHECK(adm_admt_encode(&bad_stab, sbuf, sizeof(sbuf), &slen) == ADM_OK, "encode disagreeing .stable");
    write_raw_file(stab_path, sbuf, slen);
    char name_dir[640], ed_dir[32];
    snprintf(name_dir, sizeof(name_dir), "%s/m8db", root_m8);
    snprintf(ed_dir, sizeof(ed_dir), "ed-%s", ed_id);
    int nfd = open(name_dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    AdmEdClass cls;
    CHECK(nfd >= 0 && adm_store_classify_edition(&st, nfd, "m8db", ed_dir, &cls) == ADM_OK &&
              cls.state == ADM_ED_CORRUPT,
          "disagreeing .created/.stable classified as ADM_ED_CORRUPT (M8)");
    if (nfd >= 0) close(nfd);

    /* 2. Sol M9: name-dir-post-rmdir flush failure returns ADM_ERR_PERSIST_FAILED. */
    CHECK(adm_store_create_edition(&st, "m9db", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf,
                                   NULL, 0u) == ADM_OK,
          "m9 create");
    st.faults.fail_op = ADM_FAULT_DIR_FLUSH;
    st.faults.fail_match_name = "name-dir-post-rmdir";
    st.faults.fail_once = true;
    CHECK(adm_store_destroy_name(&st, "m9db") == ADM_ERR_PERSIST_FAILED,
          "name-dir-post-rmdir flush failure propagates ADM_ERR_PERSIST_FAILED (M9)");

    /* 3. Sol M10: >64 editions under one name fail closed with ADM_ERR_CAPACITY_EXCEEDED. */
    char m10_dir[640];
    snprintf(m10_dir, sizeof(m10_dir), "%s/m10db", root_m8);
    CHECK(mkdir(m10_dir, 0700) == 0, "mkdir m10db");
    for (unsigned i = 0; i < 65u; i++) {
        char edp[768];
        snprintf(edp, sizeof(edp), "%s/ed-%016x", m10_dir, i + 1u);
        CHECK(mkdir(edp, 0700) == 0, "mkdir 65th edition");
    }
    AdmStoreOpenOpts oo = {true, false};
    AdmStoreHandle tmp_h;
    CHECK(adm_store_open_edition(&st, "m10db", &oo, &tmp_h) == ADM_ERR_CAPACITY_EXCEEDED,
          ">64 editions fail closed on open with ADM_ERR_CAPACITY_EXCEEDED (M10)");
    CHECK(adm_store_create_edition(&st, "m10db", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf,
                                   NULL, 0u) == ADM_ERR_CAPACITY_EXCEEDED,
          ">64 editions fail closed on create with ADM_ERR_CAPACITY_EXCEEDED (M10)");
    CHECK(adm_store_destroy_name(&st, "m10db") == ADM_ERR_CAPACITY_EXCEEDED,
          ">64 editions fail closed on destroy with ADM_ERR_CAPACITY_EXCEEDED (M10)");

    /* 4. Sol H6: symlink root_path rejected with ADM_ERR_CORRUPT (never followed!). */
    char real_tgt[512], sym_root[512];
    snprintf(real_tgt, sizeof(real_tgt), "%s/sym_real_target", base);
    snprintf(sym_root, sizeof(sym_root), "%s/sym_root_link", base);
    CHECK(mkdir(real_tgt, 0700) == 0, "mkdir sym target");
    CHECK(symlink(real_tgt, sym_root) == 0, "create symlink root");
    AdmStore sym_st;
    CHECK(adm_store_init(&sym_st, sym_root, base) == ADM_OK, "sym store init");
    sym_st.faults.override_class = ADM_DUR_CLASS_POWER;
    CHECK(adm_store_create_edition(&sym_st, "symdb", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf,
                                   NULL, 0u) == ADM_ERR_CORRUPT,
          "symlink root rejected on create with ADM_ERR_CORRUPT (H6)");
    CHECK(adm_store_open_edition(&sym_st, "symdb", &oo, &tmp_h) == ADM_ERR_CORRUPT,
          "symlink root rejected on open with ADM_ERR_CORRUPT (H6)");
    CHECK(adm_store_destroy_name(&sym_st, "symdb") == ADM_ERR_CORRUPT,
          "symlink root rejected on destroy with ADM_ERR_CORRUPT (H6)");

    /* 5. Sol H3: read-only handle cannot delete files. */
    CHECK(adm_store_create_edition(&st, "rodeldb", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, 4194304u, &cf,
                                   NULL, 0u) == ADM_OK,
          "rodeldb create");
    st.faults.override_class = ADM_DUR_CLASS_TERM; /* Weaker class -> RO */
    AdmStoreOpenOpts ro_oo = {false, false};
    AdmStoreHandle roh;
    CHECK(adm_store_open_edition(&st, "rodeldb", &ro_oo, &roh) == ADM_OK && !roh.writable,
          "rodeldb opened read-only");
    CHECK(adm_store_handle_delete_file(&roh, "log-1.adml") == ADM_ERR_DURABILITY_DEGRADED,
          "read-only handle cannot delete files (H3)");
    adm_store_handle_close(&roh);

    adm_store_destroy(&sym_st);
    adm_store_destroy(&st);
    free(slot0);
}

/* --------------------------------------------------------------------------
 * Test 7: Section 8 memory/slot admission, Section 9 trap drain + callback,
 *         Concurrent multi-thread shell_call_cmd, Undersized response retry,
 *         and Section 10 AlienTouch bridge validation (Opus C1/H1-H3/M1-M6, Sol M12)
 * -------------------------------------------------------------------------- */
static bool g_mock_trap_next = false;
static const char *g_mock_err = NULL;

static int32_t mock_init(void) { g_mock_err = NULL; return 0; }
static int32_t mock_detach(void) { return 0; }
static int32_t mock_shutdown(void) { return 0; }
static const char *mock_last_error(void) { return g_mock_err; }
static int64_t mock_profile(void) { return 1; }

typedef struct MockBuf {
    uint8_t *p;
    size_t len;
    size_t cap;
} MockBuf;

static void mb_put(MockBuf *b, const void *src, size_t n) {
    if (b->len + n > b->cap) {
        b->cap = (b->cap + n) * 2u + 256u;
        b->p = (uint8_t *)realloc(b->p, b->cap);
    }
    memcpy(b->p + b->len, src, n);
    b->len += n;
}
static void mb_u8(MockBuf *b, uint8_t v) { mb_put(b, &v, 1u); }
static void mb_u32(MockBuf *b, uint32_t v) { uint8_t t[4]; adm_put_le32(t, v); mb_put(b, t, 4u); }
static void mb_i64(MockBuf *b, int64_t v) { uint8_t t[8]; adm_put_le64(t, (uint64_t)v); mb_put(b, t, 8u); }
static void mb_bool(MockBuf *b, bool v) { mb_u8(b, v ? 2u : 1u); }
static void mb_int(MockBuf *b, int64_t v) { mb_u8(b, 3u); mb_i64(b, v); }
static void mb_str(MockBuf *b, const char *s) { uint32_t n = (uint32_t)strlen(s); mb_u8(b, 5u); mb_u32(b, n); mb_put(b, s, n); }
static void mb_bytes(MockBuf *b, const uint8_t *d, size_t n) { mb_u8(b, 6u); mb_u32(b, (uint32_t)n); if (n) mb_put(b, d, n); }
static void mb_list(MockBuf *b, uint32_t cnt) { mb_u8(b, 7u); mb_u32(b, cnt); }

static void mb_finish_admr(MockBuf *out, uint32_t status, const MockBuf *body) {
    out->len = 0u;
    uint32_t total = (uint32_t)(16u + body->len + 4u);
    mb_put(out, "ADMR", 4u);
    mb_u32(out, 1u);
    mb_u32(out, total);
    mb_u32(out, status);
    mb_put(out, body->p, body->len);
    uint32_t crc = adm_crc32c(out->p, out->len);
    mb_u32(out, crc);
}

static void mb_finish_admq(MockBuf *out, uint32_t op, const MockBuf *body) {
    out->len = 0u;
    uint32_t total = (uint32_t)(16u + body->len + 4u);
    mb_put(out, "ADMQ", 4u);
    mb_u32(out, 1u);
    mb_u32(out, total);
    mb_u32(out, op);
    mb_put(out, body->p, body->len);
    uint32_t crc = adm_crc32c(out->p, out->len);
    mb_u32(out, crc);
}

typedef struct MockSlot {
    bool in_use;
    bool has_pending;
    MockBuf pending;
    uint64_t budget;
} MockSlot;

static AdmDbHandle *g_cancel_on_manifest_pub_db = NULL;
static uint64_t g_mock_ckpt_mgen = 3u;
static bool g_mock_read_override = false;
static int64_t g_mock_read_override_rc = 0;

static int64_t mock_serve_loop(void *ctx) {
    uint8_t cmd[24];
    MockSlot slots[16];
    memset(slots, 0, sizeof(slots));
    int64_t next_h = 1;
    MockBuf body = {NULL, 0u, 0u};

    while (adm_host_wait_cmd(ctx, cmd) != 0) {
        int64_t op = (int64_t)adm_get_le64(cmd + 0);
        int64_t h = (int64_t)adm_get_le64(cmd + 8);
        int64_t n = (int64_t)adm_get_le64(cmd + 16);

        if (op == ADM_CMD_OPEN) {
            int64_t id = next_h++;
            size_t idx = (size_t)(id % 16);
            slots[idx].in_use = true;
            slots[idx].has_pending = false;
            slots[idx].budget = UINT64_C(6) * 1024u * 1024u;
            adm_host_post_reply(ctx, id);
        } else if (op == ADM_CMD_EXEC) {
            if (g_mock_trap_next) {
                g_mock_err = "simulated alien trap";
                for (size_t i = 0; i < 16; i++) free(slots[i].pending.p);
                free(body.p);
                return 0; /* Zero return + last_error != NULL, without post_reply! */
            }
            size_t idx = (size_t)(h % 16);
            if (slots[idx].has_pending) {
                adm_host_post_reply(ctx, ADM_ABI_ERR_RESP_PENDING);
                continue;
            }
            const uint8_t *req = (const uint8_t *)adm_host_cmd_ptr(ctx);
            uint32_t req_op = (req != NULL && n >= 16) ? adm_get_le32(req + 12) : 0u;
            body.len = 0u;
            if (req_op == 1u) {
                /* OP-CREATE: return [genesis(64B), log1(36B), manifest0(64KiB), rid=1, fp(32B)] */
                uint8_t *m0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
                make_valid_slot(m0, 1u, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, UINT64_C(6) * 1024u * 1024u);
                uint8_t g[64], l[ADM_ADML_HEADER_BYTES], fp[32];
                memset(g, 0xA5, sizeof(g));
                memset(l, 0x5A, sizeof(l));
                memset(fp, 0x11, sizeof(fp));
                mb_list(&body, 5u);
                mb_bytes(&body, g, sizeof(g));
                mb_bytes(&body, l, sizeof(l));
                mb_bytes(&body, m0, ADM_ADMN_SLOT_BYTES);
                mb_int(&body, 1);
                mb_bytes(&body, fp, sizeof(fp));
                free(m0);
            } else if (req_op == 2u) {
                /* OP-OPEN-SELECT: [hdr(8), fp, active_log_seq=1, [], [], []] */
                uint8_t fp[32];
                memset(fp, 0x11, sizeof(fp));
                mb_list(&body, 6u);
                mb_list(&body, 8u);
                  mb_int(&body, 0);
                  mb_int(&body, 1);
                  mb_int(&body, ADM_DUR_MODE_FULL);
                  mb_int(&body, ADM_DUR_CLASS_POWER);
                  mb_int(&body, (int64_t)(UINT64_C(6) * 1024u * 1024u));
                  mb_int(&body, 1);
                  mb_int(&body, 0);
                  mb_int(&body, 0);
                mb_bytes(&body, fp, sizeof(fp));
                mb_int(&body, 1);
                mb_list(&body, 0u);
                mb_list(&body, 0u);
                mb_list(&body, 0u);
            } else if (req_op == 3u) {
                /* OP-OPEN-BEGIN */
                mb_list(&body, 4u);
                mb_bool(&body, true); mb_bool(&body, false); mb_bool(&body, false); mb_list(&body, 0u);
            } else if (req_op == 4u) {
                /* OP-INSPECT: [max_log=1, max_ckpt=0, obs=[], req_files=["genesis.adms"], susp=[], has_more=false] */
                mb_list(&body, 6u);
                mb_int(&body, 1); mb_int(&body, 0);
                mb_list(&body, 0u);
                mb_list(&body, 1u); mb_str(&body, "genesis.adms");
                mb_list(&body, 0u);
                mb_bool(&body, false);
            } else if (req_op == 5u) {
                /* OP-LOAD */
                mb_bool(&body, true);
            } else if (req_op == 6u) {
                /* OP-OPEN-END: return writable=true, degraded=false, target_slot=1 with valid ADMN + log-2.adml */
                uint8_t *m1 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
                make_valid_slot(m1, 2u, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, UINT64_C(6) * 1024u * 1024u);
                uint8_t l2[ADM_ADML_HEADER_BYTES];
                memset(l2, 0x5B, sizeof(l2));
                mb_list(&body, 8u);
                mb_bool(&body, true); mb_bool(&body, false); mb_int(&body, 1);
                mb_bytes(&body, m1, ADM_ADMN_SLOT_BYTES); mb_str(&body, "log-2.adml"); mb_bytes(&body, l2, sizeof(l2));
                mb_list(&body, 0u); mb_bool(&body, false);
                free(m1);
            } else if (req_op == 67u) {
                /* OP-WRITTEN */
                mb_bool(&body, true);
            } else if (req_op == 68u) {
                /* OP-MANIFEST-PUBLISHED: optionally trigger concurrent cancel during post-manifest tail! */
                if (g_cancel_on_manifest_pub_db != NULL) {
                    AdmDbHandle *cdb = g_cancel_on_manifest_pub_db;
                    g_cancel_on_manifest_pub_db = NULL;
                    adm_db_request_ckpt_cancel(cdb);
                }
                mb_list(&body, 1u);
                mb_list(&body, 0u);
            } else if (req_op == 70u) {
                /* OP-MAINTAIN action 1 (ckpt-start): return valid 7-element response with real ADMS v1 + ADRS v2 */
                uint8_t *mslot = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
                uint64_t mg = g_mock_ckpt_mgen++;
                uint8_t sbuf[128];
                memset(sbuf, 0, sizeof(sbuf));
                memcpy(sbuf, "ADMS", 4u);
                adm_put_le32(sbuf + 4u, 1u);
                sbuf[8] = (uint8_t)ADM_SEG_KIND_ROWS; /* SEG-KIND-ROWS */
                adm_put_le64(sbuf + 64u, 44u); /* payload_len */
                memcpy(sbuf + 80u, "ADRS", 4u);
                adm_put_le32(sbuf + 84u, 2u); /* ADRS v2 */
                adm_put_le32(sbuf + 88u, 0u); /* nt = 0 */
                adm_put_le32(sbuf + 92u, 44u); /* dir_off = 24 + 20 */
                adm_put_le32(sbuf + 96u, 44u); /* rows_off */
                adm_put_le32(sbuf + 100u, 20u); /* slen */
                memcpy(sbuf + 104u, "ADSC", 4u);
                adm_put_le32(sbuf + 108u, 1u);
                uint32_t scrc = adm_crc32c(sbuf, sizeof(sbuf) - 4u);
                adm_put_le32(sbuf + sizeof(sbuf) - 4u, scrc);
                char sname[32];
                snprintf(sname, sizeof(sname), "seg-%llu-0.adms", (unsigned long long)mg);
                size_t snlen = strlen(sname);
                make_valid_slot(mslot, mg, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_POWER, UINT64_C(6) * 1024u * 1024u);
                /* Embed 1 SegEntry at offset 96 (ns=0, ng=1) and recompute ADMN CRC32C. */
                adm_put_le16(mslot + 90u, 1u);
                mslot[96u] = (uint8_t)ADM_SEG_KIND_ROWS; /* SEG-KIND-ROWS */
                adm_put_le16(mslot + 96u + 4u, (uint16_t)snlen);
                memcpy(mslot + 96u + 6u, sname, snlen);
                adm_put_le64(mslot + 96u + 40u, (uint64_t)sizeof(sbuf));
                adm_put_le32(mslot + 96u + 48u, scrc);
                uint32_t mcrc = adm_crc32c(mslot, ADM_ADMN_SLOT_BYTES - 4u);
                adm_put_le32(mslot + ADM_ADMN_SLOT_BYTES - 4u, mcrc);
                mb_list(&body, 7u);
                mb_str(&body, sname);
                mb_bytes(&body, sbuf, sizeof(sbuf));
                mb_int(&body, (int64_t)(mg & 1u));
                mb_int(&body, (int64_t)mg);
                mb_bytes(&body, mslot, ADM_ADMN_SLOT_BYTES);
                mb_str(&body, "");
                mb_bytes(&body, sbuf, 0u);
                free(mslot);
            } else {
                /* Echo request tag byte into a 48-byte payload so multi-thread test verifies exact reply routing! */
                uint8_t payload[48];
                uint8_t tag = (req != NULL && n >= 17) ? req[16] : 0x77u;
                memset(payload, tag, sizeof(payload));
                mb_bytes(&body, payload, sizeof(payload));
            }
            mb_finish_admr(&slots[idx].pending, 0u, &body);
            slots[idx].has_pending = true;
            adm_host_post_reply(ctx, (int64_t)slots[idx].pending.len);
        } else if (op == ADM_CMD_READ) {
            if (g_mock_read_override) {
                int64_t orc = g_mock_read_override_rc;
                g_mock_read_override = false;
                adm_host_post_reply(ctx, orc);
                continue;
            }
            size_t idx = (size_t)(h % 16);
            if (!slots[idx].has_pending) {
                adm_host_post_reply(ctx, ADM_ABI_ERR_NO_RESP);
                continue;
            }
            size_t plen = slots[idx].pending.len;
            if (n < (int64_t)plen) {
                /* Preserve ResponsePending and return -plen! */
                adm_host_post_reply(ctx, -(int64_t)plen);
                continue;
            }
            uint8_t *dst = (uint8_t *)adm_host_cmd_ptr(ctx);
            if (dst != NULL) {
                memcpy(dst, slots[idx].pending.p, plen);
            }
            slots[idx].has_pending = false;
            adm_host_post_reply(ctx, (int64_t)plen);
        } else if (op == ADM_CMD_CLOSE) {
            size_t idx = (size_t)(h % 16);
            slots[idx].in_use = false;
            slots[idx].has_pending = false;
            adm_host_post_reply(ctx, 0);
        } else if (op == ADM_CMD_SHUTDOWN) {
            adm_host_post_reply(ctx, 0);
            for (size_t i = 0; i < 16; i++) free(slots[i].pending.p);
            free(body.p);
            return 0;
        }
    }
    adm_host_post_reply(ctx, 0);
    for (size_t i = 0; i < 16; i++) free(slots[i].pending.p);
    free(body.p);
    return 0;
}

typedef struct LostRecord {
    int calls;
    uint64_t from_lsn;
    uint64_t to_lsn;
} LostRecord;

static void on_dur_lost(void *ctx, uint64_t from_lsn, uint64_t to_lsn) {
    LostRecord *r = (LostRecord *)ctx;
    r->calls++;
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
    r->store_id[sizeof(r->store_id) - 1u] = '\0';
    strncpy(r->tag, tag, sizeof(r->tag) - 1u);
    r->tag[sizeof(r->tag) - 1u] = '\0';
    r->gen = gen;
}

typedef struct MtWorkerArg {
    AdmDbHandle *db;
    uint8_t tag;
    bool ok;
} MtWorkerArg;

static void *mt_exec_worker(void *varg) {
    MtWorkerArg *a = (MtWorkerArg *)varg;
    a->ok = true;
    uint8_t req[24];
    memset(req, 0, sizeof(req));
    memcpy(req, "ADMQ", 4u);
    adm_put_le32(req + 4, 1u);
    adm_put_le32(req + 8, (uint32_t)sizeof(req));
    adm_put_le32(req + 12, 99u);
    req[16] = a->tag;
    uint8_t resp[256];
    for (int i = 0; i < 32; i++) {
        size_t rlen = 0u;
        if (adm_db_exec_raw(a->db, req, sizeof(req), resp, sizeof(resp), &rlen) != ADM_OK) {
            a->ok = false;
            return NULL;
        }
        /* Payload byte starts at offset 21 (16 header + 1 tag(6) + 4 len). */
        if (rlen < 69u || resp[21] != a->tag) {
            a->ok = false;
            return NULL;
        }
    }
    return NULL;
}

static void test_admission_trap_and_bridge(const char *base) {
    char root[512];
    snprintf(root, sizeof(root), "%s/core_root", base);

    AdmEngineOps ops = {mock_init, mock_detach, mock_shutdown, mock_last_error, mock_profile, mock_serve_loop};
    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = base;
    cfg.process_budget_bytes = UINT64_C(14) * 1024u * 1024u;
    cfg.max_open_slots = 2u;

    AdmShell *sh = NULL;
    CHECK(adm_db_profile_level(NULL) == -1, "profile level NULL shell returns -1");
    {
        AdmStore bad_st;
        CHECK(adm_store_init(&bad_st, "/tmp/other_root", "/tmp/my_container") == ADM_ERR_BAD_ARG,
              "root outside container rejected with BAD_ARG");
        char link_dir[512], link_root[512];
        snprintf(link_dir, sizeof(link_dir), "%s/link_parent", base);
        snprintf(link_root, sizeof(link_root), "%s/link_parent/escaped_db", base);
        if (symlink("/tmp", link_dir) == 0) {
            AdmStore sym_st;
            CHECK(adm_store_init(&sym_st, link_root, base) == ADM_OK, "init store with intermediate symlink");
            AdmStoreHandle sh_bad;
            AdmStoreOpenOpts oo_bad = {false, false};
            CHECK(adm_store_open_edition(&sym_st, "x", &oo_bad, &sh_bad) == ADM_ERR_CORRUPT,
                  "intermediate symlink between container and root rejected");
            adm_store_destroy(&sym_st);
            unlink(link_dir);
        }
    }
    CHECK(adm_shell_create_with_ops(&cfg, &ops, &sh) == ADM_OK, "shell create");
    CHECK(adm_db_profile_level(sh) == 1, "profile level 1");
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    MockBuf cbody = {NULL, 0u, 0u}, creq = {NULL, 0u, 0u};
    mb_list(&cbody, 1u); mb_int(&cbody, 1);
    mb_finish_admq(&creq, 1u, &cbody);
    uint8_t *resp_big = (uint8_t *)malloc(131072u);
    size_t rlen = 0u;

    CHECK(adm_db_create(sh, "db1", ADM_DUR_MODE_FULL, UINT64_C(6) * 1024u * 1024u,
                        creq.p, creq.len, resp_big, 131072u, &rlen) == ADM_OK,
          "create db1 via engine OP-CREATE + S4");
    CHECK(adm_db_create(sh, "db2", ADM_DUR_MODE_FULL, UINT64_C(6) * 1024u * 1024u,
                        creq.p, creq.len, resp_big, 131072u, &rlen) == ADM_OK,
          "create db2 via engine OP-CREATE + S4");
    CHECK(adm_shell_reserved_slots(sh) == 0u && adm_shell_reserved_bytes(sh) == 0u,
          "create releases reservations");

    AdmDbHandle *db1 = NULL, *db2 = NULL;
    int32_t w1 = 0, deg1 = 0, w2 = 0, deg2 = 0;
    CHECK(adm_db_open(sh, "db1", 1, &db1, &w1, &deg1) == ADM_OK && w1 == 1 && deg1 == 0, "open db1");
    /* Opening db2 requires 2.25 MiB + 6 MiB = 8.25 MiB; 8.25 + 8.25 = 16.5 MiB > 14 MiB -> CAPACITY_EXCEEDED! */
    CHECK(adm_db_open(sh, "db2", 1, &db2, &w2, &deg2) == ADM_ERR_CAPACITY_EXCEEDED,
          "stage 2 budget admission rejects db2");
    CHECK(adm_shell_reserved_slots(sh) == 1u, "failed open releases stage 1 slot");

    /* Opus M3: adm_shell_destroy rejects while db1 is still open! */
    CHECK(adm_shell_destroy(sh) == ADM_ERR_LOCKED, "adm_shell_destroy rejects while DB open (M3)");

    /* Opus H1 / Sol H4: undersized resp_cap returns CAPACITY_EXCEEDED and adm_db_read_response drains cleanly! */
    uint8_t ureq[24];
    memset(ureq, 0, sizeof(ureq));
    memcpy(ureq, "ADMQ", 4u);
    adm_put_le32(ureq + 4, 1u);
    adm_put_le32(ureq + 8, (uint32_t)sizeof(ureq));
    adm_put_le32(ureq + 12, 99u);
    ureq[16] = 0x5Au;
    uint8_t tiny[8];
    size_t need = 0u;
    CHECK(adm_db_exec_raw(db1, ureq, sizeof(ureq), tiny, sizeof(tiny), &need) == ADM_ERR_CAPACITY_EXCEEDED &&
              need >= 69u,
          "undersized resp_cap yields CAPACITY_EXCEEDED with required length (H1)");
    size_t got = 0u;
    CHECK(adm_db_read_response(db1, resp_big, 256u, &got) == ADM_OK && got == need && resp_big[21] == 0x5Au,
          "adm_db_read_response drains pending response without wedging slot (H1)");

    /* INT64_MIN and oversized negative short-buffer returns must not trigger signed-negation UB. */
    {
        size_t need_ovf = 999u;
        g_mock_read_override_rc = INT64_MIN;
        g_mock_read_override = true;
        CHECK(adm_db_read_response(db1, tiny, sizeof(tiny), &need_ovf) == ADM_ERR_CAPACITY_EXCEEDED &&
                  need_ovf == 0u,
              "adm_db_read_response handles INT64_MIN without signed-negation UB");
        need_ovf = 999u;
        g_mock_read_override_rc = -(int64_t)ADM_ADMR_MAX_BYTES - 1;
        g_mock_read_override = true;
        CHECK(adm_db_read_response(db1, tiny, sizeof(tiny), &need_ovf) == ADM_ERR_CAPACITY_EXCEEDED &&
                  need_ovf == 0u,
              "adm_db_read_response clamps negative response lengths above ADM_ADMR_MAX_BYTES to 0");
        size_t list_cnt = 99u;
        CHECK(adm_store_handle_list_engine_files(adm_db_store_handle(db1), NULL, 8u, &list_cnt) ==
                  ADM_ERR_BAD_ARG,
              "adm_store_handle_list_engine_files rejects NULL names with cap > 0");
    }

    /* R319 regression: cancel arriving during post-manifest OP-MANIFEST-PUBLISHED MUST NOT poison next checkpoint! */
    g_cancel_on_manifest_pub_db = db1;
    CHECK(adm_db_maintain_checkpoint(db1, resp_big, 131072u, &rlen) == ADM_OK,
          "R319: checkpoint #1 completes ADM_OK even when cancel fires during OP-MANIFEST-PUBLISHED");
    CHECK(g_cancel_on_manifest_pub_db == NULL,
          "R319: OP-MANIFEST-PUBLISHED hook actually invoked adm_db_request_ckpt_cancel");
    CHECK(adm_db_maintain_checkpoint(db1, resp_big, 131072u, &rlen) == ADM_OK,
          "R319: checkpoint #2 succeeds ADM_OK (post-manifest cancel did not leak into next checkpoint)");
    adm_db_request_ckpt_cancel(db1);
    CHECK(adm_db_maintain_checkpoint(db1, resp_big, 131072u, &rlen) == ADM_ERR_BUSY,
          "R319: idle pre-cancel still causes next checkpoint to return ADM_ERR_BUSY");
    CHECK(adm_db_maintain_checkpoint(db1, resp_big, 131072u, &rlen) == ADM_OK,
          "R319: checkpoint after consumed pre-cancel succeeds ADM_OK");

    /* Opus C1 / Sol H7: 4 concurrent threads hammering shell_call_cmd simultaneously (sanitized!). */
    AdmDbHandle *mt_dbs[4] = {db1, NULL, NULL, NULL};
    /* Re-open a larger budget shell for 4 simultaneous handles to test true concurrent producers! */
    CHECK(adm_db_close(db1) == ADM_OK, "close db1 before MT test");
    CHECK(adm_shell_destroy(sh) == ADM_OK, "destroy first shell");
    cfg.process_budget_bytes = UINT64_C(64) * 1024u * 1024u;
    cfg.max_open_slots = 4u;
    CHECK(adm_shell_create_with_ops(&cfg, &ops, &sh) == ADM_OK, "create MT shell");
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;
    CHECK(adm_db_create(sh, "db3", ADM_DUR_MODE_FULL, UINT64_C(6) * 1024u * 1024u,
                        creq.p, creq.len, resp_big, 131072u, &rlen) == ADM_OK, "create db3");
    CHECK(adm_db_create(sh, "db4", ADM_DUR_MODE_FULL, UINT64_C(6) * 1024u * 1024u,
                        creq.p, creq.len, resp_big, 131072u, &rlen) == ADM_OK, "create db4");
    const char *mtnames[4] = {"db1", "db2", "db3", "db4"};
    for (int i = 0; i < 4; i++) {
        CHECK(adm_db_open(sh, mtnames[i], 1, &mt_dbs[i], &w1, &deg1) == ADM_OK, "open mt db");
    }
    pthread_t th[4];
    MtWorkerArg wargs[4];
    for (int i = 0; i < 4; i++) {
        wargs[i].db = mt_dbs[i];
        wargs[i].tag = (uint8_t)(0x31u + i);
        wargs[i].ok = false;
        CHECK(pthread_create(&th[i], NULL, mt_exec_worker, &wargs[i]) == 0, "spawn mt producer");
    }
    for (int i = 0; i < 4; i++) {
        pthread_join(th[i], NULL);
        CHECK(wargs[i].ok, "mt producer received exact non-corrupted replies (C1/H7)");
    }
    for (int i = 1; i < 4; i++) {
        CHECK(adm_db_close(mt_dbs[i]) == ADM_OK, "close mt db");
    }
    db1 = mt_dbs[0];

    /* Section 9 trap drain with injected log flush failure -> invokes durability-lost callback! */
    LostRecord lost;
    memset(&lost, 0, sizeof(lost));
    CHECK(adm_db_set_durability_lost_cb(db1, on_dur_lost, &lost) == ADM_OK, "set dur lost cb");
    AdmStoreHandle *dh = adm_db_store_handle(db1);
    uint8_t frame[24] = {0x99};
    CHECK(adm_store_handle_append_log(dh, 1u, 10u, frame, sizeof(frame)) == ADM_OK, "append unconfirmed lsn 10");
    adm_shell_store(sh)->faults.fail_op = ADM_FAULT_FILE_FLUSH;
    adm_shell_store(sh)->faults.fail_match_name = "log-1.adml";
    adm_shell_store(sh)->faults.fail_once = true;
    g_mock_trap_next = true;

    uint8_t resp[64];
    rlen = 0u;
    CHECK(adm_db_exec_raw(db1, ureq, sizeof(ureq), resp, sizeof(resp), &rlen) == ADM_ERR_UNKNOWN_OUTCOME,
          "trap yields UNKNOWN_OUTCOME");
    CHECK(lost.calls == 1 && lost.from_lsn == 1u && lost.to_lsn == 10u,
          "trap drain emitted durability-lost range [1..10]");
    CHECK(adm_shell_reserved_slots(sh) == 0u && adm_shell_reserved_bytes(sh) == 0u,
          "trap drain released slot and memory reservations");
    CHECK(adm_db_close(db1) == ADM_OK, "close drained db1");
    CHECK(adm_shell_destroy(sh) == ADM_OK, "destroy shell after drain & close");

    /* Bridge 64-byte vs 120-byte & query_tag character validation (section 10). */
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
    CHECK(adm_bridge_emit_hint(n64, "aql:items.v1", 7u, on_hint, &hr) == ADM_OK, "bridge emit hint ok");
    CHECK(hr.calls == 1 && strcmp(hr.tag, "aql:items.v1") == 0 && hr.gen == 7u, "bridge hint delivered");
    CHECK(adm_bridge_emit_hint(n65, "aql-items", 8u, on_hint, &hr) == ADM_ERR_BAD_ARG, "bridge emit rejects 65b");
    CHECK(adm_bridge_emit_hint(n64, "bad..tag", 9u, on_hint, &hr) == ADM_ERR_BAD_ARG, "bridge rejects .. in query_tag");
    CHECK(adm_bridge_emit_hint(n64, "bad/tag", 10u, on_hint, &hr) == ADM_ERR_BAD_ARG, "bridge rejects / in query_tag");

    free(cbody.p);
    free(creq.p);
    free(resp_big);
    g_mock_trap_next = false;
}

static void test_oversized_manifest_and_dir_binding(const char *base_dir) {
    char root[512];
    snprintf(root, sizeof(root), "%s/oversized_slot", base_dir);

    AdmEngineOps ops = {mock_init, mock_detach, mock_shutdown, mock_last_error, mock_profile, mock_serve_loop};
    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = base_dir;
    cfg.process_budget_bytes = UINT64_C(16) * 1024u * 1024u;
    cfg.max_open_slots = 2u;

    AdmShell *sh = NULL;
    CHECK(adm_shell_create_with_ops(&cfg, &ops, &sh) == ADM_OK, "oversized: create shell");
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    MockBuf cbody = {NULL, 0u, 0u}, creq = {NULL, 0u, 0u};
    mb_list(&cbody, 1u); mb_int(&cbody, 1);
    mb_finish_admq(&creq, 1u, &cbody);
    uint8_t *resp_big = (uint8_t *)malloc(131072u);
    size_t rlen = 0u;
    CHECK(adm_db_create(sh, "ovdb", ADM_DUR_MODE_FULL, UINT64_C(6) * 1024u * 1024u,
                        creq.p, creq.len, resp_big, 131072u, &rlen) == ADM_OK,
          "oversized: create ovdb");

    /* Write an oversized manifest.1 (ADM_ADMN_SLOT_BYTES + 1 bytes) directly inside the edition dir. */
    AdmStoreOpenOpts oo = {false, false};
    AdmStoreHandle h1;
    CHECK(adm_store_open_edition(adm_shell_store(sh), "ovdb", &oo, &h1) == ADM_OK,
          "oversized: initial store open");
    int fd = openat(h1.ed_fd, "manifest.1", O_CREAT | O_TRUNC | O_WRONLY | O_CLOEXEC, 0600);
    CHECK(fd >= 0, "oversized: create manifest.1");
    uint8_t *big = (uint8_t *)calloc(1u, ADM_ADMN_SLOT_BYTES + 1u);
    CHECK(big != NULL, "oversized: alloc 65537B");
    CHECK(write(fd, big, ADM_ADMN_SLOT_BYTES + 1u) == (ssize_t)(ADM_ADMN_SLOT_BYTES + 1u),
          "oversized: write 65537B manifest.1");
    close(fd);
    free(big);
    adm_store_handle_close(&h1);

    /* Re-open via store: valid slot 0 is cached, oversized slot 1 MUST NOT be cached (no 1B heap over-read),
     * and the classified directory stat matches the reopened handle's (dev, ino). */
    AdmStoreHandle h2;
    CHECK(adm_store_open_edition(adm_shell_store(sh), "ovdb", &oo, &h2) == ADM_OK,
          "oversized: open_edition succeeds via valid manifest.0");
    CHECK(h2.cached_m0 != NULL && h2.cached_m0_len == ADM_ADMN_SLOT_BYTES,
          "oversized: valid slot 0 cached cleanly");
    CHECK(h2.cached_m1 == NULL && h2.cached_m1_len == 0u,
          "oversized: oversized slot 1 NOT cached (prevents 1B heap over-read)");
    CHECK(h2.ed_stat_valid, "oversized: handle records reopened edition dir stat");
    adm_store_handle_close(&h2);

    /* Open via adm_db_open (consumes cached slot 0 + bounded read of oversized slot 1) under Valgrind! */
    AdmDbHandle *db = NULL;
    int32_t writable = 0, degraded = 0;
    CHECK(adm_db_open(sh, "ovdb", 1, &db, &writable, &degraded) == ADM_OK,
          "oversized: adm_db_open succeeds with 0 invalid reads on 65537B manifest.1");
    CHECK(adm_db_close(db) == ADM_OK, "oversized: close db");
    CHECK(adm_shell_destroy(sh) == ADM_OK, "oversized: destroy shell");
    free(cbody.p);
    free(creq.p);
    free(resp_big);
}

static void test_stable_evidence_and_unreadable_adme_log(const char *tmpdir) {
    char root[512];
    snprintf(root, sizeof(root), "%s/stable_ev_r466", tmpdir);
    mkdir(root, 0700);
    AdmStore st;
    CHECK(adm_store_init(&st, root, root) == ADM_OK, "stable_ev: init store");

    uint8_t slot0[ADM_ADMN_SLOT_BYTES];
    memset(slot0, 0, sizeof(slot0));
    memcpy(slot0, "ADMN", 4u);
    slot0[4] = 1u;
    slot0[8] = 1u;
    slot0[16] = ADM_DUR_MODE_NONE;
    slot0[17] = ADM_DUR_CLASS_NONE;
    slot0[21] = 0x10u; /* heap_budget = 4096 */
    uint32_t crc = adm_crc32c(slot0, ADM_ADMN_SLOT_BYTES - 4u);
    memcpy(slot0 + ADM_ADMN_SLOT_BYTES - 4u, &crc, 4u);
    uint8_t loghdr[ADM_ADML_HEADER_BYTES];
    memset(loghdr, 0, sizeof(loghdr));
    memcpy(loghdr, "ADML", 4u);
    uint8_t gen[16] = {0};

    AdmCreateFiles cf;
    memset(&cf, 0, sizeof(cf));
    cf.genesis = gen;
    cf.genesis_len = sizeof(gen);
    cf.log1_hdr = loghdr;
    cf.log1_hdr_len = sizeof(loghdr);
    cf.manifest0 = slot0;
    cf.manifest0_len = sizeof(slot0);
    char ed_id[64] = {0};
    CHECK(adm_store_create_edition(&st, "evdb", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4096u,
                                   &cf, ed_id, sizeof(ed_id)) == ADM_OK,
          "stable_ev: create stable edition");

    char enc_name[256], ed_dir[80], name_path[1024];
    adm_encode_name("evdb", enc_name, sizeof(enc_name));
    snprintf(ed_dir, sizeof(ed_dir), "ed-%s", ed_id);
    snprintf(name_path, sizeof(name_path), "%s/%s", root, enc_name);
    int name_fd = open(name_path, O_RDONLY | O_DIRECTORY);
    int ed_fd = openat(name_fd, ed_dir, O_RDONLY | O_DIRECTORY);
    CHECK(name_fd >= 0 && ed_fd >= 0, "stable_ev: open dirs");

    /* Append 64 B to log-1.adml (> 36 B) on a gen-1 stable edition: public classify MUST report evidence_of_use. */
    uint8_t extra[64];
    memset(extra, 0x55, sizeof(extra));
    int wfd = openat(ed_fd, "log-1.adml", O_WRONLY | O_APPEND);
    CHECK(wfd >= 0 && write(wfd, extra, sizeof(extra)) == (ssize_t)sizeof(extra), "stable_ev: append log-1.adml");
    close(wfd);

    AdmEdClass cls;
    memset(&cls, 0, sizeof(cls));
    CHECK(adm_store_classify_edition(&st, name_fd, enc_name, ed_dir, &cls) == ADM_OK, "stable_ev: classify 100B log");
    CHECK(cls.state == ADM_ED_STABLE, "stable_ev: 100B log edition is STABLE");
    CHECK(cls.evidence_of_use, "stable_ev: public classify sets evidence_of_use=true for >36B log-1.adml");

    /* Replace log-1.adml with an unreadable ADM_ADME_LOG_HEADER_BYTES-byte file: MUST classify UNREADABLE_META
     * for both direct classify and open_edition (unless running as root, where chmod 0000 remains readable). */
    unlinkat(ed_fd, "log-1.adml", 0);
    int ufd = openat(ed_fd, "log-1.adml", O_CREAT | O_WRONLY, 0600);
    uint8_t adme_sz[ADM_ADME_LOG_HEADER_BYTES];
    memset(adme_sz, 0xAA, sizeof(adme_sz));
    CHECK(ufd >= 0 && write(ufd, adme_sz, sizeof(adme_sz)) == (ssize_t)sizeof(adme_sz), "stable_ev: write 100B log-1.adml");
    close(ufd);
    if (geteuid() != 0) {
        CHECK(fchmodat(ed_fd, "log-1.adml", 0000, 0) == 0, "stable_ev: chmod 0000 log-1.adml");
        memset(&cls, 0, sizeof(cls));
        CHECK(adm_store_classify_edition(&st, name_fd, enc_name, ed_dir, &cls) == ADM_OK,
              "stable_ev: classify unreadable 100B log");
        CHECK(cls.state == ADM_ED_UNREADABLE_META,
              "stable_ev: unreadable 100B log-1.adml preserves ADM_ED_UNREADABLE_META");
        AdmStoreOpenOpts oo;
        memset(&oo, 0, sizeof(oo));
        AdmStoreHandle oh;
        CHECK(adm_store_open_edition(&st, "evdb", &oo, &oh) == ADM_ERR_PERSIST_FAILED,
              "stable_ev: open_edition refuses unreadable 100B log-1.adml");
        CHECK(fchmodat(ed_fd, "log-1.adml", 0600, 0) == 0, "stable_ev: restore chmod 0600");
    }
    close(ed_fd);
    close(name_fd);
    adm_store_destroy(&st);
}

/* --------------------------------------------------------------------------
 * Test 11: Non-blocking FIFO rejection in cache_get_fd / activate_log_fd / flush_log
 * -------------------------------------------------------------------------- */
static void test_fifo_nonblocking_rejection(const char *tmpdir) {
    char root[512];
    snprintf(root, sizeof(root), "%s/fifo_nonblock", tmpdir);
    mkdir(root, 0700);
    AdmStore st;
    CHECK(adm_store_init(&st, root, root) == ADM_OK, "fifo_nb: init");

    uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
    uint8_t gen_buf[64], log_buf[ADM_ADML_HEADER_BYTES];
    AdmCreateFiles cf;
    make_create_files(slot0, gen_buf, log_buf, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM, 4194304u, &cf);
    char ed_id[32];
    CHECK(adm_store_create_edition(&st, "fifodb", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM, 4194304u,
                                   &cf, ed_id, sizeof(ed_id)) == ADM_OK, "fifo_nb: create edition");
    free(slot0);

    AdmStoreOpenOpts oo;
    memset(&oo, 0, sizeof(oo));
    oo.require_writable = true;
    AdmStoreHandle h;
    CHECK(adm_store_open_edition(&st, "fifodb", &oo, &h) == ADM_OK, "fifo_nb: open edition");

    CHECK(mkfifoat(h.ed_fd, "seg-77-0.adms", 0600) == 0, "fifo_nb: create segment FIFO");
    CHECK(mkfifoat(h.ed_fd, "log-77.adml", 0600) == 0, "fifo_nb: create log FIFO");

    uint8_t buf[16] = {0};
    size_t got = 0;
    CHECK(adm_store_handle_read_file(&h, "seg-77-0.adms", 0, buf, sizeof(buf), &got) == ADM_ERR_CORRUPT,
          "fifo_nb: read_file rejects FIFO non-blocking with ADM_ERR_CORRUPT");
    CHECK(adm_store_handle_write_file(&h, "seg-77-0.adms", 0, buf, sizeof(buf), false) == ADM_ERR_CORRUPT,
          "fifo_nb: write_file rejects FIFO non-blocking with ADM_ERR_CORRUPT");
    CHECK(adm_store_handle_flush_log(&h, 77u, NULL) == ADM_ERR_CORRUPT,
          "fifo_nb: flush_log rejects inactive log FIFO non-blocking with ADM_ERR_CORRUPT");
    CHECK(adm_store_handle_append_log(&h, 77u, 1u, buf, sizeof(buf)) == ADM_ERR_CORRUPT,
          "fifo_nb: append_log rejects log FIFO non-blocking with ADM_ERR_CORRUPT");

    adm_store_handle_close(&h);
    adm_store_destroy(&st);
}

/* --------------------------------------------------------------------------
 * Test 12: Container-bounded ancestry flush, missing inactive manifest slot
 * recovery, multi-line mountinfo fail-closed parsing, and bounded directory
 * cleanup with batched unlink.
 * -------------------------------------------------------------------------- */
static void test_store_boundary_and_recovery_regressions(const char *tmpdir) {
    /* 1. ancestry_flush never climbs above container_path when root_path == container_path. */
    {
        char pdir[512], cdir[600];
        snprintf(pdir, sizeof(pdir), "%s/sealed_parent", tmpdir);
        snprintf(cdir, sizeof(cdir), "%s/container", pdir);
        CHECK(mkdir(pdir, 0700) == 0 && mkdir(cdir, 0700) == 0, "b12: mkdir sealed_parent/container");
        CHECK(chmod(pdir, 0111) == 0, "b12: chmod 0111 parent outside container");

        AdmStore st;
        CHECK(adm_store_init(&st, cdir, cdir) == ADM_OK, "b12: init root==container");
        st.faults.override_class = ADM_DUR_CLASS_TERM;
        uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
        uint8_t gen_buf[64], log_buf[ADM_ADML_HEADER_BYTES];
        AdmCreateFiles cf;
        make_create_files(slot0, gen_buf, log_buf, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM, 4194304u, &cf);
        char eid[32];
        CHECK(adm_store_create_edition(&st, "same_root_db", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM,
                                       4194304u, &cf, eid, sizeof(eid)) == ADM_OK,
              "b12: create_edition succeeds with root==container under 0111 parent");
        /* Expected dir flushes: init-dir + creation_barrier(ed, name, root) + stable-dir = 5 (0 above container). */
        CHECK(st.faults.flush_dir_count == 5u, "b12: ancestry_flush performs 0 dir flushes above container_path");
        CHECK(st.ancestry_flushed_class == ADM_DUR_CLASS_TERM, "b12: root==container records ancestry_flushed_class");
        CHECK(adm_store_destroy_name(&st, "same_root_db") == ADM_OK,
              "b12: destroy_name succeeds with root==container under 0111 parent");
        free(slot0);
        adm_store_destroy(&st);
        CHECK(chmod(pdir, 0700) == 0, "b12: restore parent 0700");
    }

    /* 2. Missing inactive manifest.1 (or manifest.0) is recreated safely on write_manifest_slot; symlink fails CORRUPT. */
    {
        char r2[512];
        snprintf(r2, sizeof(r2), "%s/missing_slot", tmpdir);
        CHECK(mkdir(r2, 0700) == 0, "b12: mkdir missing_slot");
        AdmStore st;
        CHECK(adm_store_init(&st, r2, tmpdir) == ADM_OK, "b12: init missing_slot");
        st.faults.override_class = ADM_DUR_CLASS_TERM;
        uint8_t *slot = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
        uint8_t gen_buf[64], log_buf[ADM_ADML_HEADER_BYTES];
        AdmCreateFiles cf;
        make_create_files(slot, gen_buf, log_buf, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM, 4194304u, &cf);
        char eid[32];
        CHECK(adm_store_create_edition(&st, "m1rec", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM,
                                       4194304u, &cf, eid, sizeof(eid)) == ADM_OK, "b12: create m1rec");

        char m1p[1024];
        snprintf(m1p, sizeof(m1p), "%s/m1rec/ed-%s/manifest.1", r2, eid);
        CHECK(unlink(m1p) == 0, "b12: unlink inactive manifest.1");

        AdmStoreOpenOpts oo;
        memset(&oo, 0, sizeof(oo));
        oo.require_writable = true;
        AdmStoreHandle h;
        CHECK(adm_store_open_edition(&st, "m1rec", &oo, &h) == ADM_OK, "b12: open_edition with missing manifest.1");
        CHECK(h.m0_fd >= 0 && h.m1_fd < 0, "b12: m0 pinned and m1 initially absent");

        make_valid_slot(slot, 2u, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM, 4194304u);
        CHECK(adm_store_handle_write_manifest_slot(&h, 1, slot, ADM_ADMN_SLOT_BYTES) == ADM_OK,
              "b12: write_manifest_slot recreates missing manifest.1");
        CHECK(h.m1_fd >= 0, "b12: m1_fd pinned after recreate");
        adm_store_handle_close(&h);

        /* Re-open after unlinking manifest.0; verify slot 1 wins and slot 0 is recreated on write,
         * and verify a symlink placed at missing manifest.0 fails closed with ADM_ERR_CORRUPT. */
        char m0p[1024];
        snprintf(m0p, sizeof(m0p), "%s/m1rec/ed-%s/manifest.0", r2, eid);
        CHECK(unlink(m0p) == 0, "b12: unlink inactive manifest.0");
        CHECK(adm_store_open_edition(&st, "m1rec", &oo, &h) == ADM_OK, "b12: open_edition with missing manifest.0");
        CHECK(h.m0_fd < 0 && h.m1_fd >= 0, "b12: m1 pinned and m0 initially absent");
        CHECK(symlink("/nonexistent_target", m0p) == 0, "b12: place symlink at missing manifest.0");
        make_valid_slot(slot, 3u, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM, 4194304u);
        CHECK(adm_store_handle_write_manifest_slot(&h, 0, slot, ADM_ADMN_SLOT_BYTES) == ADM_ERR_CORRUPT,
              "b12: write_manifest_slot rejects symlink at missing slot with CORRUPT");
        CHECK(unlink(m0p) == 0, "b12: remove symlink at manifest.0");
        uint64_t df_m0 = st.faults.flush_dir_count;
        CHECK(adm_store_handle_write_manifest_slot(&h, 0, slot, ADM_ADMN_SLOT_BYTES) == ADM_OK,
              "b12: write_manifest_slot recreates missing manifest.0");
        CHECK(h.m0_fd >= 0 && h.m0_fd != h.m1_fd, "b12: m0_fd pinned after recreate");
        CHECK(st.faults.flush_dir_count == df_m0 + 1u && !h.dir_dirty,
              "b12: recreate manifest.0 performs 1 edition dir fsync and clears dir_dirty");
        make_valid_slot(slot, 4u, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM, 4194304u);
        CHECK(adm_store_handle_write_manifest_slot(&h, 0, slot, ADM_ADMN_SLOT_BYTES) == ADM_OK,
              "b12: second write_manifest_slot to slot 0 reuses pinned m0_fd");
        CHECK(st.faults.flush_dir_count == df_m0 + 1u,
              "b12: second write to recreated manifest.0 performs 0 extra dir fsyncs");
        adm_store_handle_close(&h);
        free(slot);
        adm_store_destroy(&st);
    }

    /* 3. mountinfo parser scans all matching device lines and fails closed on any degrading or overlong line. */
    {
        const char *mi_degrade =
            "10 1 8:1 / / rw - ext4 /dev/sda1 rw\n"
            "11 1 8:1 / /mnt rw,nobarrier - ext4 /dev/sda1 rw,nobarrier\n";
        CHECK(adm_store_parse_mountinfo_class(mi_degrade, 8u, 1u) == ADM_DUR_CLASS_TERM,
              "b12: mountinfo second line nobarrier degrades ext4 to TERM");

        const char *mi_all_ok =
            "10 1 8:1 / / rw - ext4 /dev/sda1 rw\n"
            "11 1 8:1 / /mnt rw - ext4 /dev/sda1 rw\n";
        CHECK(adm_store_parse_mountinfo_class(mi_all_ok, 8u, 1u) == ADM_DUR_CLASS_POWER,
              "b12: mountinfo duplicate valid ext4 lines remain POWER");

        const char *mi_malformed_second =
            "10 1 8:1 / / rw - ext4 /dev/sda1 rw\n"
            "11 1 8:1 / /mnt rw no_separator_here\n";
        CHECK(adm_store_parse_mountinfo_class(mi_malformed_second, 8u, 1u) == ADM_DUR_CLASS_TERM,
              "b12: mountinfo malformed second matching line fails closed to TERM");

        char overlong[2400];
        const char *pfx = "10 1 8:1 / / rw - ext4 /dev/sda1 rw\n11 1 8:1 / /";
        size_t plen = strlen(pfx);
        memcpy(overlong, pfx, plen);
        memset(overlong + plen, 'x', 2200u);
        memcpy(overlong + plen + 2200u, " rw - ext4 /dev/sda1 rw,nobarrier\n", 35u);
        CHECK(adm_store_parse_mountinfo_class(overlong, 8u, 1u) == ADM_DUR_CLASS_TERM,
              "b12: mountinfo overlong matching line fails closed to TERM");
    }

    /* 4. delete_edition_contents_except refuses nested vec_staging/vec_staging and cleans >80 files across batches. */
    {
        char r4[512];
        snprintf(r4, sizeof(r4), "%s/bounded_del", tmpdir);
        CHECK(mkdir(r4, 0700) == 0, "b12: mkdir bounded_del");
        AdmStore st;
        CHECK(adm_store_init(&st, r4, tmpdir) == ADM_OK, "b12: init bounded_del");
        uint8_t *slot0 = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
        uint8_t gen_buf[64], log_buf[ADM_ADML_HEADER_BYTES];
        AdmCreateFiles cf;
        make_create_files(slot0, gen_buf, log_buf, ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, &cf);
        char eid[32];
        CHECK(adm_store_create_edition(&st, "vnest", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE,
                                       4194304u, &cf, eid, sizeof(eid)) == ADM_OK, "b12: create vnest");

        char vp1[1024], vp2[1200];
        snprintf(vp1, sizeof(vp1), "%s/vnest/ed-%s/vec_staging", r4, eid);
        snprintf(vp2, sizeof(vp2), "%s/vec_staging", vp1);
        CHECK(mkdir(vp1, 0700) == 0 && mkdir(vp2, 0700) == 0, "b12: create nested vec_staging/vec_staging");
        CHECK(adm_store_destroy_name(&st, "vnest") == ADM_ERR_CORRUPT,
              "b12: destroy refuses nested vec_staging/vec_staging with CORRUPT");
        CHECK(rmdir(vp2) == 0, "b12: remove nested vec_staging");

        /* Populate 85 regular files inside vec_staging to exercise multi-batch deletion (>64 entries). */
        for (int i = 0; i < 85; i++) {
            char fp[1200];
            snprintf(fp, sizeof(fp), "%s/f%03d.tmp", vp1, i);
            int fd = open(fp, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
            CHECK(fd >= 0, "b12: create batch file");
            if (fd >= 0) close(fd);
        }
        CHECK(adm_store_destroy_name(&st, "vnest") == ADM_OK,
              "b12: destroy removes valid vec_staging with 85 files cleanly");
        free(slot0);
        adm_store_destroy(&st);
    }
}

static void test_store_mountinfo_and_guard_regressions(const char *tmpdir) {
    /* 1. Manifest recreate pins: O_EXCL hardlink refusal, dir_dirty fsync, and 0600 permissions. */
    {
        char r1[512];
        snprintf(r1, sizeof(r1), "%s/slot_guards", tmpdir);
        CHECK(mkdir(r1, 0700) == 0, "b13: mkdir slot_guards");
        AdmStore st;
        CHECK(adm_store_init(&st, r1, tmpdir) == ADM_OK, "b13: init slot_guards");
        st.faults.override_class = ADM_DUR_CLASS_TERM;
        uint8_t *slot = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
        uint8_t gen_buf[64], log_buf[ADM_ADML_HEADER_BYTES];
        AdmCreateFiles cf;
        make_create_files(slot, gen_buf, log_buf, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM, 4194304u, &cf);
        char eid[32];
        CHECK(adm_store_create_edition(&st, "m1sec", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM,
                                       4194304u, &cf, eid, sizeof(eid)) == ADM_OK, "b13: create m1sec");

        char m0p[1024], m1p[1024], extp[1024], extp0[1024];
        snprintf(m0p, sizeof(m0p), "%s/m1sec/ed-%s/manifest.0", r1, eid);
        snprintf(m1p, sizeof(m1p), "%s/m1sec/ed-%s/manifest.1", r1, eid);
        snprintf(extp, sizeof(extp), "%s/outside_sentinel.txt", r1);
        snprintf(extp0, sizeof(extp0), "%s/outside_m0_link.txt", r1);
        CHECK(unlink(m1p) == 0, "b13: unlink manifest.1");

        const char *sentinel = "OUTSIDE_KEEP_DATA\n";
        int sfd = open(extp, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
        CHECK(sfd >= 0 && write(sfd, sentinel, strlen(sentinel)) == (ssize_t)strlen(sentinel), "b13: write outside sentinel");
        if (sfd >= 0) close(sfd);
        CHECK(link(extp, m1p) == 0, "b13: hardlink outside sentinel at missing manifest.1");

        AdmStoreOpenOpts oo;
        memset(&oo, 0, sizeof(oo));
        oo.require_writable = true;
        AdmStoreHandle h;
        CHECK(adm_store_open_edition(&st, "m1sec", &oo, &h) == ADM_ERR_CORRUPT,
              "b13: open rejects hardlinked manifest.1 (st_nlink != 1) with CORRUPT");
        CHECK(unlink(m1p) == 0, "b13: unlink hardlinked manifest.1");

        /* Also reject hardlinked manifest.0 (st_nlink == 2) on writable open. */
        CHECK(link(m0p, extp0) == 0, "b13: hardlink manifest.0 to external path");
        CHECK(adm_store_open_edition(&st, "m1sec", &oo, &h) == ADM_ERR_CORRUPT,
              "b13: open rejects hardlinked manifest.0 (st_nlink != 1) with CORRUPT");
        CHECK(unlink(extp0) == 0, "b13: unlink external manifest.0 hardlink");

        CHECK(adm_store_open_edition(&st, "m1sec", &oo, &h) == ADM_OK, "b13: open with absent manifest.1");
        CHECK(h.m0_fd >= 0 && h.m1_fd < 0 && !h.dir_dirty, "b13: m1 absent and dir_dirty clear");
        CHECK(link(extp, m1p) == 0, "b13: place hardlink at absent manifest.1 after open");

        make_valid_slot(slot, 2u, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM, 4194304u);
        CHECK(adm_store_handle_write_manifest_slot(&h, 1, slot, ADM_ADMN_SLOT_BYTES) == ADM_ERR_CORRUPT,
              "b13: O_EXCL rejects hardlink at missing manifest slot with CORRUPT");
        CHECK(h.m1_fd < 0, "b13: m1_fd stays unpinned after hardlink refusal");

        char sbuf[64];
        memset(sbuf, 0, sizeof(sbuf));
        int rfd = open(extp, O_RDONLY | O_CLOEXEC);
        ssize_t nrd = (rfd >= 0) ? read(rfd, sbuf, sizeof(sbuf) - 1u) : -1;
        if (rfd >= 0) close(rfd);
        CHECK(nrd == (ssize_t)strlen(sentinel) && strcmp(sbuf, sentinel) == 0,
              "b13: hardlink target untouched on O_EXCL refusal");
        CHECK(unlink(m1p) == 0 && unlink(extp) == 0, "b13: remove hardlink and sentinel");

        uint64_t df0 = st.faults.flush_dir_count;
        mode_t old_um = umask(0);
        AdmStatus wst = adm_store_handle_write_manifest_slot(&h, 1, slot, ADM_ADMN_SLOT_BYTES);
        umask(old_um);
        CHECK(wst == ADM_OK, "b13: recreate missing manifest.1 succeeds");
        CHECK(st.faults.flush_dir_count == df0 + 1u && !h.dir_dirty,
              "b13: recreate performs exactly 1 edition dir fsync and clears dir_dirty");
        struct stat mst;
        CHECK(stat(m1p, &mst) == 0 && S_ISREG(mst.st_mode) && (mst.st_mode & 0777) == 0600 && mst.st_nlink == 1,
              "b13: recreated manifest slot is private 0600 regular file with nlink 1");

        make_valid_slot(slot, 3u, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM, 4194304u);
        CHECK(adm_store_handle_write_manifest_slot(&h, 1, slot, ADM_ADMN_SLOT_BYTES) == ADM_OK,
              "b13: subsequent slot write reuses pinned fd");
        CHECK(st.faults.flush_dir_count == df0 + 1u, "b13: subsequent write performs 0 extra dir fsyncs");
        adm_store_handle_close(&h);
        free(slot);
        adm_store_destroy(&st);
    }

    /* 2. Mountinfo exact 2047/2048 boundary, overlong token boundaries, truncation, short lines, and 64 KiB cap. */
    {
        const char *pfx = "10 1 8:1 / /";
        const char *sfx = " rw - ext4 /dev/sda1 rw\n";
        size_t plen = strlen(pfx);
        size_t slen = strlen(sfx) - 1u; /* exclude '\n' */

        char l2047[2052];
        size_t pad2047 = 2047u - plen - slen;
        memcpy(l2047, pfx, plen);
        memset(l2047 + plen, 'a', pad2047);
        memcpy(l2047 + plen + pad2047, sfx, strlen(sfx) + 1u);
        CHECK(adm_store_parse_mountinfo_class(l2047, 8u, 1u) == ADM_DUR_CLASS_POWER,
              "b13: mountinfo exact 2047-byte valid ext4 line parses as POWER");

        char l2048[2052];
        size_t pad2048 = 2048u - plen - slen;
        memcpy(l2048, pfx, plen);
        memset(l2048 + plen, 'a', pad2048);
        memcpy(l2048 + plen + pad2048, sfx, strlen(sfx) + 1u);
        CHECK(adm_store_parse_mountinfo_class(l2048, 8u, 1u) == ADM_DUR_CLASS_TERM,
              "b13: mountinfo exact 2048-byte matching line fails closed to TERM");

        /* Overlong non-matching lines with adjacent digits (18:1 left boundary, 8:10 right boundary) keep POWER. */
        char ov_adj[5000];
        const char *ok_head = "10 1 8:1 / / rw - ext4 /dev/sda1 rw\n";
        const char *ov_left = "11 1 18:1 / /";
        const char *ov_right = "12 1 8:10 / /";
        size_t off = 0u;
        memcpy(ov_adj + off, ok_head, strlen(ok_head));
        off += strlen(ok_head);
        memcpy(ov_adj + off, ov_left, strlen(ov_left));
        off += strlen(ov_left);
        memset(ov_adj + off, 'x', 2100u);
        off += 2100u;
        memcpy(ov_adj + off, sfx, strlen(sfx));
        off += strlen(sfx);
        memcpy(ov_adj + off, ov_right, strlen(ov_right));
        off += strlen(ov_right);
        memset(ov_adj + off, 'y', 2100u);
        off += 2100u;
        memcpy(ov_adj + off, sfx, strlen(sfx) + 1u);
        CHECK(adm_store_parse_mountinfo_class(ov_adj, 8u, 1u) == ADM_DUR_CLASS_POWER,
              "b13: overlong 18:1 and 8:10 lines do not falsely match 8:1");

        /* Overlong line starting with "8:1 " at pos==0 and ending with " 8:1" at line end fail closed. */
        char ov_edge[2300];
        memcpy(ov_edge, ok_head, strlen(ok_head));
        off = strlen(ok_head);
        memcpy(ov_edge + off, "8:1 ", 4u);
        off += 4u;
        memset(ov_edge + off, 'z', 2100u);
        off += 2100u;
        ov_edge[off++] = '\n';
        ov_edge[off] = '\0';
        CHECK(adm_store_parse_mountinfo_class(ov_edge, 8u, 1u) == ADM_DUR_CLASS_TERM,
              "b13: overlong line with matching dev at pos 0 fails closed");

        memcpy(ov_edge, ok_head, strlen(ok_head));
        off = strlen(ok_head);
        memset(ov_edge + off, 'z', 2100u);
        off += 2100u;
        memcpy(ov_edge + off, " 8:1\n", 6u);
        CHECK(adm_store_parse_mountinfo_class(ov_edge, 8u, 1u) == ADM_DUR_CLASS_TERM,
              "b13: overlong line with matching dev at line end fails closed");

        /* Truncated final line without newline (single-line and after valid entry) and short line fail closed. */
        CHECK(adm_store_parse_mountinfo_class("10 1 8:1 / / rw - ext4 /dev/sda1 rw", 8u, 1u) == ADM_DUR_CLASS_TERM,
              "b13: mountinfo final line without trailing newline fails closed");
        CHECK(adm_store_parse_mountinfo_class("10 1 8:1 / / rw - ext4 /dev/sda1 rw,nob", 8u, 1u) == ADM_DUR_CLASS_TERM,
              "b13: mountinfo truncated option without newline fails closed");
        CHECK(adm_store_parse_mountinfo_class("10 1 8:1 / / rw - ext4 /dev/sda1 rw\n11 1 8:1 / /mnt rw - ext4 /dev/sda1 rw,nob",
                                              8u, 1u) == ADM_DUR_CLASS_TERM,
              "b13: mountinfo valid line followed by cut nobarrier line fails closed");
        CHECK(adm_store_parse_mountinfo_class("10 1 8:1 / / rw - ext4 /dev/sda1 rw\n99 1 0:42 / /tmp rw - tmpfs tmpfs rw",
                                              8u, 1u) == ADM_DUR_CLASS_TERM,
              "b13: mountinfo valid line followed by unterminated trailing line fails closed");
        CHECK(adm_store_parse_mountinfo_class("10 1 8:1 / / rw - ext4 /dev/sda1 rw\n11 1 8:1 / /\n", 8u, 1u) == ADM_DUR_CLASS_TERM,
              "b13: mountinfo short matching line (<6 fields) fails closed");

#if defined(__linux__)
        /* 64 KiB read-cap fail-closed check through adm_store_detect_class + override_mountinfo. */
        char mr[512], mi_p[5][600];
        snprintf(mr, sizeof(mr), "%s/mi_cap_root", tmpdir);
        CHECK(mkdir(mr, 0700) == 0, "b13: mkdir mi_cap_root");
        struct stat dst;
        CHECK(stat(mr, &dst) == 0, "b13: stat mi_cap_root");
        unsigned long dmaj = (unsigned long)major(dst.st_dev), dmin = (unsigned long)minor(dst.st_dev), omaj = dmaj + 90u;
        char valid_line[160], bad_tail[160], pad_line[128];
        int vlen = snprintf(valid_line, sizeof(valid_line), "10 1 %lu:%lu / / rw - ext4 /dev/d0 rw\n", dmaj, dmin);
        snprintf(bad_tail, sizeof(bad_tail), "11 1 %lu:%lu / /mnt rw,nobarrier - ext4 /dev/d0 rw,nobarrier\n", dmaj, dmin);
        int plen_p = snprintf(pad_line, sizeof(pad_line), "99 1 %lu:1 / /other rw - tmpfs tmpfs rw\n", omaj);
        CHECK(vlen > 0 && plen_p > 0, "b13: format mountinfo lines");
        const struct { const char *fn; size_t pad_to; const char *tail; uint8_t want; const char *lbl; } mi_files[5] = {
            {"mi_ok.txt", 0u, NULL, ADM_DUR_CLASS_POWER, "b13: detect_class valid mountinfo -> POWER"},
            {"mi_65535_ok.txt", 65535u, NULL, ADM_DUR_CLASS_POWER, "b13: detect_class exact 65535B valid -> POWER"},
            {"mi_65535_nl_plus.txt", 65535u, bad_tail, ADM_DUR_CLASS_TERM, "b13: detect_class 65535B+degraded fails closed"},
            {"mi_cap.txt", 65536u, NULL, ADM_DUR_CLASS_TERM, "b13: detect_class exact 65536B fails closed"},
            {"mi_big.txt", 66000u, bad_tail, ADM_DUR_CLASS_TERM, "b13: detect_class >64 KiB fails closed"}
        };
        AdmStore mst_c;
        CHECK(adm_store_init(&mst_c, mr, tmpdir) == ADM_OK, "b13: init mi_cap store");
        for (int fi = 0; fi < 5; fi++) {
            snprintf(mi_p[fi], sizeof(mi_p[fi]), "%s/%s", mr, mi_files[fi].fn);
            FILE *fp = fopen(mi_p[fi], "wb");
            CHECK(fp != NULL, "b13: open mi fixture");
            if (fp != NULL) {
                fwrite(valid_line, 1u, (size_t)vlen, fp);
                size_t wr = (size_t)vlen;
                while (mi_files[fi].pad_to > 0u && wr + (size_t)plen_p < mi_files[fi].pad_to) {
                    fwrite(pad_line, 1u, (size_t)plen_p, fp);
                    wr += (size_t)plen_p;
                }
                if (mi_files[fi].pad_to > 0u && wr < mi_files[fi].pad_to) {
                    for (size_t k = 0u; k + 1u < mi_files[fi].pad_to - wr; k++) fputc('#', fp);
                    fputc('\n', fp);
                }
                if (mi_files[fi].tail != NULL) fputs(mi_files[fi].tail, fp);
                fclose(fp);
            }
            if (fi == 1) {
                struct stat st65535;
                CHECK(stat(mi_p[1], &st65535) == 0 && st65535.st_size == 65535, "b13: mi_65535_ok is exact 65535 bytes");
            }
            mst_c.faults.override_mountinfo = mi_p[fi];
            CHECK(adm_store_detect_class(&mst_c) == mi_files[fi].want, mi_files[fi].lbl);
        }
        adm_store_destroy(&mst_c);
#endif
    }

    /* 3. Open-path vec_staging depth-1 bound, 255-byte name handling, and zero-progress delete guard. */
    {
        char r3[512];
        snprintf(r3, sizeof(r3), "%s/del_guards", tmpdir);
        CHECK(mkdir(r3, 0700) == 0, "b13: mkdir del_guards");
        AdmStore st;
        CHECK(adm_store_init(&st, r3, tmpdir) == ADM_OK, "b13: init del_guards");
        uint8_t *slot = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
        uint8_t gen_buf[64], log_buf[ADM_ADML_HEADER_BYTES];
        AdmCreateFiles cf;
        make_create_files(slot, gen_buf, log_buf, ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE, 4194304u, &cf);
        char eid[32];
        CHECK(adm_store_create_edition(&st, "vopen", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE,
                                       4194304u, &cf, eid, sizeof(eid)) == ADM_OK, "b13: create vopen");

        char vp1[1024], vp2[1100], orph[1200];
        snprintf(vp1, sizeof(vp1), "%s/vopen/ed-%s/vec_staging", r3, eid);
        snprintf(vp2, sizeof(vp2), "%s/vec_staging", vp1);
        snprintf(orph, sizeof(orph), "%s/orphan.tmp", vp2);
        CHECK(mkdir(vp1, 0700) == 0 && mkdir(vp2, 0700) == 0, "b13: mkdir nested vec_staging");
        int ofd = open(orph, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
        CHECK(ofd >= 0, "b13: create nested orphan.tmp");
        if (ofd >= 0) close(ofd);

        AdmStoreOpenOpts oo;
        memset(&oo, 0, sizeof(oo));
        oo.require_writable = true;
        AdmStoreHandle h;
        CHECK(adm_store_open_edition(&st, "vopen", &oo, &h) == ADM_OK, "b13: open_edition with nested vec_staging");
        CHECK(access(orph, F_OK) == 0, "b13: open-path reclamation does not recurse into vec_staging/vec_staging");
        adm_store_handle_close(&h);

        CHECK(unlink(orph) == 0 && rmdir(vp2) == 0, "b13: clean nested vec_staging");
        /* 255-byte regular filename + mixed long/short multi-batch names inside vec_staging delete cleanly. */
        char n255[256];
        memset(n255, 'a', 255u);
        n255[255] = '\0';
        char p255[1400];
        snprintf(p255, sizeof(p255), "%s/%s", vp1, n255);
        int fd255 = open(p255, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
        CHECK(fd255 >= 0, "b13: create 255-byte filename in vec_staging");
        if (fd255 >= 0) close(fd255);
        for (int i = 0; i < 70; i++) {
            char plong[1400], pshort[1400];
            snprintf(plong, sizeof(plong),
                     "%s/long_batch_name_pad_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx_%03d.tmp",
                     vp1, i);
            int fl = open(plong, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
            if (fl >= 0) close(fl);
            snprintf(pshort, sizeof(pshort), "%s/s%02d", vp1, i);
            int fs = open(pshort, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
            if (fs >= 0) close(fs);
        }
        CHECK(adm_store_destroy_name(&st, "vopen") == ADM_OK,
              "b13: destroy cleans 255-byte and mixed-length multi-batch names cleanly");

        /* Zero-progress delete guard: ghost entry whose fstatat returns ENOENT fails cleanly without spinning. */
        CHECK(adm_store_create_edition(&st, "vghost", ADM_DUR_MODE_NONE, ADM_DUR_CLASS_NONE,
                                       4194304u, &cf, eid, sizeof(eid)) == ADM_OK, "b13: create vghost");
        char gp[1024];
        snprintf(gp, sizeof(gp), "%s/vghost/ed-%s/ghost.tmp", r3, eid);
        int gfd = open(gp, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
        CHECK(gfd >= 0, "b13: create ghost.tmp");
        if (gfd >= 0) close(gfd);

        st.faults.fail_op = ADM_FAULT_STAT;
        st.faults.fail_match_name = "ghost.tmp";
        st.faults.fail_errno = EIO;
        st.faults.fail_once = true;
        CHECK(adm_store_destroy_name(&st, "vghost") == ADM_ERR_PERSIST_FAILED,
              "b13: ADM_FAULT_STAT EIO fails destroy cleanly");

        st.faults.fail_op = ADM_FAULT_STAT;
        st.faults.fail_match_name = "ghost.tmp";
        st.faults.fail_errno = ENOENT;
        st.faults.fail_once = false;
        CHECK(adm_store_destroy_name(&st, "vghost") == ADM_ERR_PERSIST_FAILED,
              "b13: zero-progress delete pass returns PERSIST_FAILED instead of looping forever");

        /* Transient ENOENT on ghost.tmp with another file present makes progress on pass 1 and deletes on pass 2. */
        char g2p[1024];
        snprintf(g2p, sizeof(g2p), "%s/vghost/ed-%s/other.tmp", r3, eid);
        int g2fd = open(g2p, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0600);
        CHECK(g2fd >= 0, "b13: create other.tmp alongside ghost.tmp");
        if (g2fd >= 0) close(g2fd);
        st.faults.fail_op = ADM_FAULT_STAT;
        st.faults.fail_match_name = "ghost.tmp";
        st.faults.fail_errno = ENOENT;
        st.faults.fail_once = true;
        CHECK(adm_store_destroy_name(&st, "vghost") == ADM_OK,
              "b13: transient ENOENT on one entry completes cleanly once progress is made");
        st.faults.fail_op = ADM_FAULT_NONE;
        st.faults.fail_match_name = NULL;
        free(slot);
        adm_store_destroy(&st);
    }

    /* 4. ancestry_flush 32-level cap: 32 levels succeeds; 33 levels fails closed without marking flushed. */
    {
        char cdir[512], cur[900], root32[900], root33[900];
        snprintf(cdir, sizeof(cdir), "%s/anc_depth", tmpdir);
        CHECK(mkdir(cdir, 0700) == 0, "b13: mkdir anc_depth container");
        strcpy(cur, cdir);
        root32[0] = '\0';
        root33[0] = '\0';
        for (int lvl = 1; lvl <= 33; lvl++) {
            strcat(cur, "/d");
            CHECK(mkdir(cur, 0700) == 0, "b13: mkdir nested ancestry dir");
            if (lvl == 32) strcpy(root32, cur);
            if (lvl == 33) strcpy(root33, cur);
        }

        uint8_t *slot = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES);
        uint8_t gen_buf[64], log_buf[ADM_ADML_HEADER_BYTES];
        AdmCreateFiles cf;
        make_create_files(slot, gen_buf, log_buf, ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM, 4194304u, &cf);
        char eid[32];

        AdmStore st32;
        CHECK(adm_store_init(&st32, root32, cdir) == ADM_OK, "b13: init 32-level root");
        st32.faults.override_class = ADM_DUR_CLASS_TERM;
        CHECK(adm_store_create_edition(&st32, "ok32", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM,
                                       4194304u, &cf, eid, sizeof(eid)) == ADM_OK,
              "b13: 32-level ancestry climb reaches container and succeeds");
        CHECK(st32.ancestry_flushed_class == ADM_DUR_CLASS_TERM, "b13: 32-level marks ancestry flushed");
        CHECK(adm_store_destroy_name(&st32, "ok32") == ADM_OK, "b13: destroy ok32");
        adm_store_destroy(&st32);

        AdmStore st33;
        CHECK(adm_store_init(&st33, root33, cdir) == ADM_OK, "b13: init 33-level root");
        st33.faults.override_class = ADM_DUR_CLASS_TERM;
        CHECK(adm_store_create_edition(&st33, "deep33a", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM,
                                       4194304u, &cf, eid, sizeof(eid)) == ADM_ERR_PERSIST_FAILED,
              "b13: 33-level ancestry climb hits cap and fails closed with PERSIST_FAILED");
        CHECK(st33.ancestry_flushed_class == 0u, "b13: 33-level failure does not mark ancestry flushed");
        CHECK(adm_store_create_edition(&st33, "deep33b", ADM_DUR_MODE_FULL, ADM_DUR_CLASS_TERM,
                                       4194304u, &cf, eid, sizeof(eid)) == ADM_ERR_PERSIST_FAILED,
              "b13: second 33-level create still fails closed");
        CHECK(st33.ancestry_flushed_class == 0u, "b13: ancestry_flushed_class remains 0");
        adm_store_destroy(&st33);
        free(slot);
    }
}

static void test_wave2a_pure_aln_exports(void) {
    /* Pure-Alien Wave 2A C-ABI fail-closed, 34B OP_MAINTAIN, CRLF/NUL, ADRS bounds & vec-meta extrema checks. */
    const char mi_nul[37] = "10 1 8:1 / / rw - ext4 /dev/sda rw\0\n";
    CHECK(adm_hc_parse_mountinfo_class(NULL, 0u, 8u, 1u) == ADM_DUR_CLASS_TERM &&
          adm_hc_parse_mountinfo_class("10 1 0:0 / / rw - ext4 /dev/sda rw\n", 35u, 0u, 0u) == ADM_DUR_CLASS_POWER &&
          adm_hc_parse_mountinfo_class("10 1 08:1 / / rw - ext4 /dev/sda rw\n", 36u, 8u, 1u) == ADM_DUR_CLASS_TERM &&
          adm_hc_parse_mountinfo_class("10 1 8:1 / / rw - ext4 /dev/sda rw\r\n", 36u, 8u, 1u) == ADM_DUR_CLASS_TERM &&
          adm_hc_parse_mountinfo_class(mi_nul, 36u, 8u, 1u) == ADM_DUR_CLASS_TERM, "w2a: mountinfo NULL/0:0/08:1/CRLF/NUL");
    adm_store_quar_mark(NULL, NULL, "a", "0000000000000001");
    CHECK(adm_store_quar_has(NULL, false, "a", "0000000000000001"), "w2a: quar_has NULL tab fails closed");
    CHECK(adm_hc_classify_edition_state(true, true, 1, 1, 4096, true, 1, 1, 4096, false) == ADM_ED_UNREADABLE_META &&
          adm_hc_classify_edition_state(false, true, 1, 1, 4096, true, 1, 1, 4096, false) == ADM_ED_STABLE &&
          adm_hc_classify_edition_state(false, true, 1, 1, 4096, true, 2, 1, 4096, false) == ADM_ED_CORRUPT &&
          adm_hc_classify_edition_state(false, true, 1, 1, 4096, false, 0, 0, 0, false) == ADM_ED_UNSTABLE &&
          adm_hc_classify_edition_state(false, false, 0, 0, 0, false, 0, 0, 0, false) == ADM_ED_GARBAGE, "w2a: classify states");
    CHECK(adm_hc_parse_seq_name(0, NULL) == 0u && adm_hc_parse_seq_name(0, "log-42.adml") == 42u &&
          adm_hc_parse_seq_name(1, "seg-7-0.adms") == 7u && adm_hc_parse_seq_name(1, "seg-07-0.adms") == 0u &&
          adm_hc_parse_seq_name(1, "seg-7-1.adms") == 0u, "w2a: seq name parsers");
    CHECK(adm_hc_map_err(0, 0) == ADM_OK && adm_hc_map_err(0, 110) == ADM_ERR_QUOTA_FULL &&
          adm_hc_map_err(0, 99999) == ADM_ERR_CORRUPT && adm_hc_map_err(1, 703) == ADM_ERR_BAD_ARG &&
          adm_hc_map_err(1, 705) == ADM_ERR_CAPACITY_EXCEEDED && adm_hc_map_err(1, 706) == ADM_ERR_CORRUPT &&
          adm_hc_map_abi_err(ADM_ABI_ERR_SPAN) == ADM_ERR_BAD_ARG && adm_hc_map_abi_err(ADM_ABI_ERR_POISONED) == ADM_ERR_POISONED &&
          adm_hc_map_abi_err(-9999) == ADM_ERR_IO && adm_hc_map_err(3, -19) == ADM_ERR_WRONG_KEY &&
          adm_hc_map_err(3, -20) == ADM_ERR_AUTH_FAILED && adm_hc_map_err(3, -104) == ADM_ERR_CAPACITY_EXCEEDED, "w2a: err maps");
    CHECK(adm_hc_seal_validate_key_cfg(true, 32u, true, 32u, 0u, false, 0u, 0u) == ADM_OK &&
          adm_hc_seal_validate_key_cfg(true, 32u, true, 32u, 0u, true, 32u, 0u) == ADM_ERR_BAD_ARG &&
          adm_hc_seal_inspect(0, NULL, 65536u) == 0 && adm_hc_seal_inspect(1, NULL, 16u) == 0, "w2a: seal cfg/inspect");
    uint8_t mv_bad[5] = {7u, 99u, 0u, 0u, 0u}, mv_ok[6] = {7u, 1u, 0u, 0u, 0u, 2u};
    uint32_t out_st = 99u;
    CHECK(adm_hc_mv_skip(NULL, 10u, 0u) == -1 && adm_hc_mv_skip(mv_bad, 5u, 0u) == -1 &&
          adm_hc_mv_skip(mv_ok, 6u, 0u) == 6 && adm_hc_admq_policy(0, NULL, 0u, 0u, NULL) == -1 &&
          adm_hc_admr_header(mv_ok, 6u, 0u, &out_st) == 0, "w2a: mv_skip & admq/admr null/short");
    const int64_t acts[4] = {1, 3, 20, 10};
    const int32_t masks[4] = {9, 8, 14, 12};
    for (int ai = 0; ai < 4; ai++) {
        uint8_t f34[34] = {0};
        adm_put_le32(f34, 0x514D4441u); adm_put_le32(f34 + 4, 1u); adm_put_le32(f34 + 8, 34u); adm_put_le32(f34 + 12, 70u);
        f34[16] = 7u; adm_put_le32(f34 + 17, 1u); f34[21] = 3u; adm_put_le64(f34 + 22, (uint64_t)acts[ai]);
        uint32_t fcrc = adm_crc32c(f34, 30u), rop = 0u; adm_put_le32(f34 + 30, fcrc);
        CHECK(adm_hc_admq_policy(3, f34, 34u, fcrc, &rop) == masks[ai] && rop == 70u, "w2a: 34B OP_MAINTAIN policy");
    }
    uint8_t admr21[21] = {0};
    adm_put_le32(admr21, 0x524D4441u); adm_put_le32(admr21 + 4, 1u); adm_put_le32(admr21 + 8, 21u); adm_put_le32(admr21 + 12, 110u);
    uint32_t rcrc = adm_crc32c(admr21, 17u); adm_put_le32(admr21 + 17, rcrc);
    CHECK(adm_hc_admr_header(admr21, 21u, rcrc, &out_st) == 1 && out_st == 110u &&
          adm_hc_admr_header(admr21, 21u, rcrc ^ 1u, &out_st) == 0, "w2a: admr_header valid & bad-CRC");
    uint64_t sl = 0u, dst_neg[6] = {(uint64_t)(int64_t)-5, 64u, 0u, 0u, 0u, 0u};
    uint32_t sc = 0u, prev_o = 100u; int64_t prev_pk = 0;
    uint8_t de0[24] = {0}, pks[16], offs[8], vmeta[64], vexp[41];
    adm_put_le32(de0 + 12, 64u); adm_put_le32(de0 + 16, 64u); adm_put_le32(de0 + 20, 68u);
    adm_put_le64(pks, 10u); adm_put_le64(pks + 8, 20u); adm_put_le32(offs, 100u); adm_put_le32(offs + 4, 120u);
    CHECK(adm_hc_find_manifest_seg_meta(NULL, 65536u, "seg-1-0.adms", &sl, &sc) == 0 &&
          adm_hc_verify_adrs_step(0, NULL, 24u, NULL, 64u, 8u, 0u, 0u, &sl) == 0 &&
          adm_hc_verify_adrs_step(1, de0, 24u, NULL, 68u, 0u, 0u, 0u, dst_neg) == 0 &&
          adm_hc_verify_adrs_step(1, de0, 23u, NULL, 68u, 0u, 0u, 0u, dst_neg) == 0 &&
          adm_hc_verify_adrs_step(2, pks, 15u, NULL, 0u, 2u, 0u, 0u, &prev_pk) == 0 &&
          adm_hc_verify_adrs_step(2, pks, 16u, NULL, 0u, 2u, 0u, 0u, &prev_pk) == 1 && prev_pk == 20, "w2a: adrs step bounds/pk1");
    adm_put_le64(pks, 20u);
    CHECK(adm_hc_verify_adrs_step(2, pks, 8u, NULL, 0u, 1u, 1u, 0u, &prev_pk) == 0 &&
          adm_hc_verify_adrs_step(3, offs, 7u, NULL, 100u, 2u, 150u, 1u, &prev_o) == 0 &&
          adm_hc_verify_adrs_step(3, offs, 8u, NULL, 160u, 2u, 150u, 1u, &prev_o) == 0 &&
          adm_hc_verify_adrs_step(3, offs, 8u, NULL, 100u, 2u, 150u, 1u, &prev_o) == 1 && prev_o == 120u, "w2a: adrs dup-pk/offs1");
    adm_put_le32(offs, 119u);
    CHECK(adm_hc_verify_adrs_step(3, offs, 4u, NULL, 100u, 1u, 150u, 0u, &prev_o) == 0 &&
          adm_hc_verify_sealed_inner_v1(NULL, 84u, 2, 84u, 0u) == 0, "w2a: adrs decr-offs & sealed NULL");
    memset(vmeta, 0xAA, sizeof(vmeta));
    adm_put_le64(vexp, UINT64_MAX); adm_put_le64(vexp + 8, (uint64_t)INT64_MIN); adm_put_le64(vexp + 16, (uint64_t)INT64_MAX);
    adm_put_le64(vexp + 24, UINT64_MAX); adm_put_le32(vexp + 32, UINT32_MAX); memcpy(vexp + 36, "imp-a", 5u);
    CHECK(adm_hc_encode_vec_meta(vmeta, 41u, UINT64_MAX, INT64_MIN, INT64_MAX, UINT64_MAX, UINT32_MAX, "imp-a") == 41u &&
          memcmp(vmeta, vexp, 41u) == 0 && vmeta[41] == 0xAAu &&
          adm_hc_encode_vec_meta(vmeta, 40u, 7u, 2, 1, 1024u, 3u, "imp-a") == 0u, "w2a: vec_meta extrema exact bytes");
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
    test_oversized_manifest_and_dir_binding(tmpdir);
    test_stable_evidence_and_unreadable_adme_log(tmpdir);
    test_448_segments_lru(tmpdir);
    test_storage_hardening_regressions(tmpdir);
    test_admission_trap_and_bridge(tmpdir);
    test_fifo_nonblocking_rejection(tmpdir);
    test_store_boundary_and_recovery_regressions(tmpdir);
    test_store_mountinfo_and_guard_regressions(tmpdir);
    test_wave2a_pure_aln_exports();
    rm_rf_dir(tmpdir);

    if (g_fails != 0) {
        fprintf(stderr, "[FAIL] c_store_conformance_test: %d/%d checks failed\n", g_fails, g_checks);
        return 1;
    }
    printf("[PASS] c_store_conformance_test (%d checks, 0 failures)\n", g_checks);
    return 0;
}
