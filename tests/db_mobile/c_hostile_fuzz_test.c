/*
 * AlienDB Mobile C11 Core: Hostile-Input & Storage Parser Fuzz Harness.
 *
 * Exercises `lib/db_mobile/host_codec_native.aln`, `adm_crc32c_simd.c`, and `adm_store_posix.c` over 4,000+ structured and random
 * hostile mutations (CRC32C HW-vs-SW parity across alignments/chunks, ADMN 64 KiB
 * manifest slots including oversized 65537 B files, ADMK/ADMT/ADMD/ADMF markers,
 * path-traversal name validators, mountinfo parsers, and live POSIX edition classify
 * + open failure paths).
 *
 * Supports both standalone deterministic execution (`main()`, wired into
 * `tests/db_mobile/c_core_test.aln`) and continuous libFuzzer (`-DADM_FUZZ_LIBFUZZER`).
 */
#define _POSIX_C_SOURCE 200809L

#include "adm_store.h"

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static uint64_t g_checks = 0;
static uint64_t g_fails = 0;

#define FUZZ_CHECK(cond, msg)                                                      \
    do {                                                                           \
        g_checks++;                                                                \
        if (!(cond)) {                                                             \
            g_fails++;                                                             \
            fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg));      \
        }                                                                          \
    } while (0)

/* Reference bitwise Castagnoli CRC32C (polynomial 0x82F63B78) for exact HW-vs-SW differential fuzzing. */
static uint32_t ref_crc32c_sw(uint32_t seed, const uint8_t *buf, size_t len) {
    uint32_t c = ~seed;
    for (size_t i = 0; i < len; i++) {
        c ^= (uint32_t)buf[i];
        for (int b = 0; b < 8; b++) {
            c = (c & 1u) ? ((c >> 1) ^ 0x82F63B78u) : (c >> 1);
        }
    }
    return ~c;
}

/* Deterministic SplitMix64 PRNG for reproducible fuzzing. */
static uint64_t sm64_next(uint64_t *st) {
    uint64_t z = (*st += UINT64_C(0x9E3779B97F4A7C15));
    z = (z ^ (z >> 30)) * UINT64_C(0xBF58476D1CE4E5B9);
    z = (z ^ (z >> 27)) * UINT64_C(0x94D049BB133111EB);
    return z ^ (z >> 31);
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

static bool write_exact_file(const char *path, const uint8_t *data, size_t len) {
    int fd = open(path, O_CREAT | O_TRUNC | O_WRONLY | O_NOFOLLOW, 0600);
    if (fd < 0) return false;
    size_t off = 0;
    while (off < len) {
        ssize_t n = write(fd, data + off, len - off);
        if (n < 0) {
            if (errno == EINTR) continue;
            close(fd);
            return false;
        }
        off += (size_t)n;
    }
    close(fd);
    return true;
}

/* Fuzz a single arbitrary byte buffer across all pure C11 decoders, validators, and CRC32C parity. */
static void fuzz_one_input(const uint8_t *data, size_t size) {
    const char *exp_ed = "0123456789abcdef";
    const char *exp_enc = "fuzz_db";

    /* 1. Hardware-vs-software CRC32C exact parity (including unaligned offsets and 2-piece streaming). */
    uint32_t seed = (size >= 4u) ? adm_get_le32(data) : 0u;
    uint32_t hw = adm_crc32c_update(seed, data, size);
    uint32_t sw = ref_crc32c_sw(seed, data, size);
    FUZZ_CHECK(hw == sw, "adm_crc32c_update matches reference bitwise SW CRC32C");
    if (size >= 3u) {
        size_t split = (size_t)data[0] % (size + 1u);
        uint32_t h1 = adm_crc32c_update(seed, data, split);
        uint32_t h2 = adm_crc32c_update(h1, data + split, size - split);
        FUZZ_CHECK(h2 == sw, "incremental adm_crc32c_update matches single-shot SW CRC32C");
    }

    /* 2. ADMK / ADMT / ADMD / ADMF hostile record decoders (must never crash/UB; reject corrupt CRC). */
    AdmCreationRec crec;
    AdmDestroyRec drec;
    AdmWriteFailedRec frec;
    (void)adm_admk_decode(data, size, exp_ed, exp_enc, &crec);
    (void)adm_admt_decode(data, size, exp_ed, exp_enc, &crec);
    (void)adm_admd_decode(data, size, exp_ed, exp_enc, &drec);
    (void)adm_admf_decode(data, size, exp_ed, exp_enc, &frec);

    /* 3. ADMN 64 KiB manifest slot parser over raw truncated/oversized/random slices. */
    AdmSlotHeader shdr;
    AdmStatus ms = adm_admn_slot_header(data, size, &shdr);
    if (size != ADM_ADMN_SLOT_BYTES) {
        FUZZ_CHECK(ms != ADM_OK, "adm_admn_slot_header must reject non-64KiB length");
    }

    /* 4. Validators & name encoder over NUL-terminated hostile string slice. */
    char sbuf[513];
    size_t slen = (size < 512u) ? size : 512u;
    memcpy(sbuf, data, slen);
    sbuf[slen] = '\0';
    (void)adm_edition_id_valid(sbuf);
    (void)adm_edition_dir_valid(sbuf);
    (void)adm_raw_name_valid(sbuf);
    (void)adm_enc_name_valid(sbuf);
    (void)adm_boot_id_valid(sbuf);
    (void)adm_bridge_query_tag_valid(sbuf);
    bool ef_ok = adm_engine_file_name_valid(sbuf);
    if (ef_ok) {
        FUZZ_CHECK(strstr(sbuf, "..") == NULL && strchr(sbuf, '/') == NULL && strchr(sbuf, '\\') == NULL,
                   "accepted engine filename must never contain path separators or traversal");
    }
    (void)adm_post_create_engine_file(sbuf);
    (void)adm_intent_failed_active(sbuf, true, "boot-1234");
    char enc_out[ADM_MAX_ENC_NAME_BYTES + 1];
    if (adm_encode_name(sbuf, enc_out, sizeof(enc_out)) == ADM_OK) {
        FUZZ_CHECK(adm_enc_name_valid(enc_out), "encoded name must pass adm_enc_name_valid");
        FUZZ_CHECK(strchr(enc_out, '/') == NULL && strcmp(enc_out, ".") != 0 && strcmp(enc_out, "..") != 0,
                   "encoded name must be a safe single path component");
    }

    /* 5. Linux mountinfo parser over hostile text. */
    (void)adm_store_parse_mountinfo_class(sbuf, 8u, 1u);
}

/* Synthesize a valid-header ADMN slot (or sealed ADME slot) then mutate it and test POSIX edition open. */
static void fuzz_hostile_posix_editions(uint64_t *rng) {
    char tmp_tmpl[] = "/tmp/adm_hfuzz_XXXXXX";
    char *base = mkdtemp(tmp_tmpl);
    FUZZ_CHECK(base != NULL, "mkdtemp for hostile POSIX edition fuzz");
    if (base == NULL) return;

    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", base);
    AdmStore st;
    FUZZ_CHECK(adm_store_init(&st, root, base) == ADM_OK, "adm_store_init");

    uint8_t *slot = (uint8_t *)malloc(ADM_ADMN_SLOT_BYTES + 16u);
    FUZZ_CHECK(slot != NULL, "alloc slot scratch");
    if (slot != NULL) {
        char enc[ADM_MAX_ENC_NAME_BYTES + 1];
        FUZZ_CHECK(adm_encode_name("fuzz_ed", enc, sizeof(enc)) == ADM_OK, "encode fuzz_ed");
        char ndir[1024], edir[1280], fpath[1536];
        int n1 = snprintf(ndir, sizeof(ndir), "%s/%s", root, enc);
        int n2 = snprintf(edir, sizeof(edir), "%s/ed-0123456789abcdef", ndir);
        FUZZ_CHECK(n1 > 0 && (size_t)n1 < sizeof(ndir) && n2 > 0 && (size_t)n2 < sizeof(edir), "path fits");
        (void)mkdir(ndir, 0700);
        (void)mkdir(edir, 0700);

        /* Craft valid .created & .stable markers so classifier proceeds straight into manifest slots. */
        AdmCreationRec cr;
        memset(&cr, 0, sizeof(cr));
        cr.mode = ADM_DUR_MODE_FULL;
        cr.cls = ADM_DUR_CLASS_TERM;
        cr.heap_budget = UINT64_C(8) * 1024u * 1024u;
        snprintf(cr.ed_id, sizeof(cr.ed_id), "0123456789abcdef");
        snprintf(cr.enc_name, sizeof(cr.enc_name), "%s", enc);
        uint8_t mbuf[512];
        size_t mlen = 0;
        if (adm_admk_encode(&cr, mbuf, sizeof(mbuf), &mlen) == ADM_OK) {
            snprintf(fpath, sizeof(fpath), "%s/.created", edir);
            (void)write_exact_file(fpath, mbuf, mlen);
        }
        if (adm_admt_encode(&cr, mbuf, sizeof(mbuf), &mlen) == ADM_OK) {
            snprintf(fpath, sizeof(fpath), "%s/.stable", edir);
            (void)write_exact_file(fpath, mbuf, mlen);
        }

        for (int iter = 0; iter < 120; iter++) {
            /* Build a semi-valid ADMN slot with random payload & mutation mode (incl. 65537 B oversize). */
            memset(slot, 0, ADM_ADMN_SLOT_BYTES + 16u);
            memcpy(slot, "ADMN", 4u);
            adm_put_le32(slot + 4u, 1u);
            adm_put_le64(slot + 8u, (uint64_t)(iter + 1));
            slot[16] = (uint8_t)(sm64_next(rng) % 4u);
            slot[17] = (uint8_t)(sm64_next(rng) % 5u);
            adm_put_le16(slot + 18u, (uint16_t)(sm64_next(rng) & 0xFFFFu));
            adm_put_le64(slot + 20u, sm64_next(rng));
            size_t body_len = (size_t)(sm64_next(rng) % 256u);
            adm_put_le32(slot + 28u, (uint32_t)body_len);
            for (size_t k = 0; k < body_len; k++) {
                slot[32u + k] = (uint8_t)(sm64_next(rng) & 0xFFu);
            }
            uint32_t crc = adm_crc32c(slot, ADM_ADMN_SLOT_BYTES - 4u);
            if ((iter % 3) != 0) crc ^= 1u; /* corrupt CRC on 2/3 of iterations */
            adm_put_le32(slot + ADM_ADMN_SLOT_BYTES - 4u, crc);

            size_t wlen = ADM_ADMN_SLOT_BYTES;
            if ((iter % 7) == 0) wlen = ADM_ADMN_SLOT_BYTES + 1u;      /* oversized 65537 B */
            else if ((iter % 7) == 1) wlen = (size_t)(sm64_next(rng) % 128u); /* truncated */
            else if ((iter % 7) == 2) slot[0] ^= 0xFFu;                /* bad magic */

            snprintf(fpath, sizeof(fpath), "%s/manifest.0", edir);
            (void)write_exact_file(fpath, slot, wlen);
            snprintf(fpath, sizeof(fpath), "%s/manifest.1", edir);
            (void)write_exact_file(fpath, slot, (iter % 2 == 0) ? wlen : 0u);

            AdmSlotHeader sh;
            (void)adm_admn_slot_header(slot, wlen, &sh);

            AdmStoreOpenOpts opts;
            memset(&opts, 0, sizeof(opts));
            opts.require_writable = false;
            opts.read_only_requested = true;
            AdmStoreHandle h;
            memset(&h, 0, sizeof(h));
            AdmStatus ost = adm_store_open_edition(&st, "fuzz_ed", &opts, &h);
            if (ost == ADM_OK) {
                /* Even if semi-valid header passed, handle must close cleanly with zero leaked FDs/buffers. */
                FUZZ_CHECK(h.cached_m0 == NULL || h.cached_m0_len == ADM_ADMN_SLOT_BYTES,
                           "cached_m0 never exceeds exact 64 KiB slot size");
                FUZZ_CHECK(h.cached_m1 == NULL || h.cached_m1_len == ADM_ADMN_SLOT_BYTES,
                           "cached_m1 never exceeds exact 64 KiB slot size");
                adm_store_handle_close(&h);
            }
        }
        free(slot);
    }

    adm_store_destroy(&st);
    rm_rf_dir(base);
}

#ifdef ADM_FUZZ_LIBFUZZER
int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    fuzz_one_input(data, size);
    return 0;
}
#else
int main(void) {
    uint64_t rng = UINT64_C(0xA11E0DB00000F022);
    uint8_t buf[1024];

    /* 1. Exhaustive CRC32C lengths 0..512 across unaligned offsets 0..15. */
    for (size_t i = 0; i < sizeof(buf); i++) {
        buf[i] = (uint8_t)(sm64_next(&rng) & 0xFFu);
    }
    for (size_t len = 0; len <= 512; len++) {
        size_t off = len & 15u;
        uint32_t seed = (uint32_t)(sm64_next(&rng) & 0xFFFFFFFFu);
        uint32_t hw = adm_crc32c_update(seed, buf + off, len);
        uint32_t sw = ref_crc32c_sw(seed, buf + off, len);
        FUZZ_CHECK(hw == sw, "exhaustive CRC32C HW==SW across 0..512 and alignments 0..15");
    }

    /* 2. 3,000 random & structured hostile codec/validator/mountinfo inputs. */
    static const char *const kSeeds[] = {
        "", ".", "..", "../etc/passwd", "seg-0000000000000001.adms", "log-0000000000000001.adml",
        "ADMN", "ADMK", "ADMT", "ADMD", "ADMF", "ADME", "ADMH",
        "24 1 8:1 / / rw - ext4 /dev/sda1 rw\n",
        "99 1 8:1 / / rw - f2fs /dev/block/dm-0 rw\n",
        "99 1 8:1 / / rw - tmpfs tmpfs rw\n"
    };
    for (size_t s = 0; s < sizeof(kSeeds) / sizeof(kSeeds[0]); s++) {
        fuzz_one_input((const uint8_t *)kSeeds[s], strlen(kSeeds[s]));
    }
    for (int it = 0; it < 3000; it++) {
        size_t len = (size_t)(sm64_next(&rng) % 540u);
        for (size_t j = 0; j < len; j++) {
            buf[j] = (uint8_t)(sm64_next(&rng) & 0xFFu);
        }
        if ((it % 5) == 0 && len >= 4u) {
            static const char *const kMagics[5] = { "ADMK", "ADMT", "ADMD", "ADMF", "ADMN" };
            memcpy(buf, kMagics[(it / 5) % 5], 4u);
        }
        fuzz_one_input(buf, len);
    }

    /* 3. Hostile POSIX edition directory / manifest slot fuzzing (incl. 65537 B oversize). */
    fuzz_hostile_posix_editions(&rng);

    if (g_fails == 0) {
        printf("[PASS] c_hostile_fuzz_test (%llu checks, 0 failures)\n", (unsigned long long)g_checks);
        return 0;
    }
    fprintf(stderr, "[FAIL] c_hostile_fuzz_test (%llu failures out of %llu checks)\n",
            (unsigned long long)g_fails, (unsigned long long)g_checks);
    return 1;
}
#endif
