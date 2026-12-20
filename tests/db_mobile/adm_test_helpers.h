/* Shared compact C11 test helpers for AlienDB Mobile native C tests (zero production footprint). */
#ifndef ADM_TEST_HELPERS_H
#define ADM_TEST_HELPERS_H

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#ifndef ADM_TEST_NO_CHECK_MACRO
static int g_checks = 0, g_fails = 0;
#define CHECK(cond, msg) do { g_checks++; if (!(cond)) { fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg)); g_fails++; } } while (0)
#endif

static inline void adm_test_rm_rf(const char *path) {
    if (path == NULL || path[0] == '\0') return;
    struct stat st; if (lstat(path, &st) != 0) return;
    if (!S_ISDIR(st.st_mode)) { (void)unlink(path); return; }
    DIR *d = opendir(path);
    if (d != NULL) {
        struct dirent *ent;
        while ((ent = readdir(d)) != NULL) {
            if (strcmp(ent->d_name, ".") == 0 || strcmp(ent->d_name, "..") == 0) continue;
            char child[2048]; int n = snprintf(child, sizeof(child), "%s/%s", path, ent->d_name);
            if (n > 0 && (size_t)n < sizeof(child)) adm_test_rm_rf(child);
        }
        closedir(d);
    }
    (void)rmdir(path);
}

static inline bool adm_test_write_file_flags(const char *path, int flags, const uint8_t *data, size_t len) {
    if (path == NULL || (len > 0u && data == NULL)) return false;
    int fd = open(path, flags, 0600);
    if (fd < 0) return false;
    size_t off = 0u;
    while (off < len) {
        ssize_t n = write(fd, data + off, len - off);
        if (n < 0) { if (errno == EINTR) continue; close(fd); return false; }
        if (n == 0) { close(fd); return false; }
        off += (size_t)n;
    }
    return close(fd) == 0;
}

static inline bool adm_test_write_file(const char *path, const uint8_t *data, size_t len) {
    return adm_test_write_file_flags(path, O_CREAT | O_TRUNC | O_WRONLY | O_NOFOLLOW | O_CLOEXEC, data, len);
}

static inline bool adm_test_file_exists(const char *path) { struct stat sb; return stat(path, &sb) == 0; }
static inline int adm_test_count_open_fds(void) { int n = 0; for (int fd = 0; fd < 1024; fd++) if (fcntl(fd, F_GETFD) >= 0) n++; return n; }

static inline bool adm_test_find_ed_dir(const char *name_dir, char *out, size_t cap) {
    DIR *d = opendir(name_dir); if (d == NULL) return false;
    bool found = false; struct dirent *de;
    while ((de = readdir(d)) != NULL) {
        if (strncmp(de->d_name, "ed-", 3u) == 0) {
            int n = snprintf(out, cap, "%s/%s", name_dir, de->d_name);
            found = (n > 0 && (size_t)n < cap); break;
        }
    }
    closedir(d); return found;
}

#ifdef ADM_STORE_H
static inline void adm_test_make_valid_slot(uint8_t *slot, uint64_t gen, uint8_t mode, uint8_t cls, uint64_t budget) {
    memset(slot, 0, ADM_ADMN_SLOT_BYTES); memcpy(slot, "ADMN", 4u);
    adm_put_le32(slot + 4, ADM_ADMN_VERSION); adm_put_le64(slot + 8, gen);
    slot[16] = mode; slot[17] = cls; adm_put_le64(slot + 20, budget);
    adm_put_le32(slot + ADM_ADMN_SLOT_BYTES - 4u, adm_crc32c(slot, ADM_ADMN_SLOT_BYTES - 4u));
}

static inline void adm_test_make_create_files(uint8_t *slot0, uint8_t *gen_buf, uint8_t *log_buf,
                                              uint8_t mode, uint8_t cls, uint64_t budget, AdmCreateFiles *out) {
    adm_test_make_valid_slot(slot0, 1u, mode, cls, budget);
    memset(gen_buf, 0xA5, 64u); memset(log_buf, 0x5A, ADM_ADML_HEADER_BYTES);
    memset(out, 0, sizeof(*out));
    out->genesis = gen_buf; out->genesis_len = 64u;
    out->log1_hdr = log_buf; out->log1_hdr_len = ADM_ADML_HEADER_BYTES;
    out->manifest0 = slot0; out->manifest0_len = ADM_ADMN_SLOT_BYTES;
}

static inline bool adm_test_build_ed_path(const AdmStore *st, const char *raw_name,
                                          const char *ed_id, const char *file_name,
                                          char *out, size_t cap) {
    if (out != NULL && cap > 0u) out[0] = '\0';
    if (st == NULL || raw_name == NULL || ed_id == NULL || out == NULL || cap == 0u) return false;
    char enc[ADM_MAX_ENC_NAME_BYTES + 1];
    if (adm_encode_name(raw_name, enc, sizeof(enc)) != ADM_OK) return false;
    int n = (file_name != NULL && file_name[0] != '\0')
                ? snprintf(out, cap, "%s/%s/ed-%s/%s", st->root_path, enc, ed_id, file_name)
                : snprintf(out, cap, "%s/%s/ed-%s", st->root_path, enc, ed_id);
    return n > 0 && (size_t)n < cap;
}
#endif

#ifdef ADM_TYPES_H
typedef struct AdmTestBuf { uint8_t *data; size_t len; size_t cap; } AdmTestBuf;
typedef struct AdmTestCur { const uint8_t *p; size_t len; size_t pos; } AdmTestCur;

static inline void adm_buf_init(AdmTestBuf *b, size_t cap) {
    size_t alloc_cap = (cap > 0u) ? cap : 1u;
    b->data = (uint8_t *)malloc(alloc_cap);
    if (b->data == NULL) { fprintf(stderr, "[FATAL] adm_buf_init: malloc(%zu) failed\n", alloc_cap); abort(); }
    b->len = 0u; b->cap = alloc_cap;
}
static inline void adm_buf_free(AdmTestBuf *b) { free(b->data); b->data = NULL; b->len = b->cap = 0u; }
static inline void adm_buf_put(AdmTestBuf *b, const void *p, size_t n) {
    if (n == 0u) return;
    if (p == NULL) { fprintf(stderr, "[FATAL] adm_buf_put: NULL source with n=%zu\n", n); abort(); }
    if (n > b->cap - b->len) {
        if (b->len > SIZE_MAX - 256u || n > SIZE_MAX - 256u - b->len) {
            fprintf(stderr, "[FATAL] adm_buf_put: size overflow\n"); abort();
        }
        size_t need = b->len + n + 256u;
        size_t ncap = (b->cap <= SIZE_MAX / 2u && b->cap * 2u >= need) ? (b->cap * 2u) : need;
        uint8_t *nd = (uint8_t *)realloc(b->data, ncap);
        if (nd == NULL) { fprintf(stderr, "[FATAL] adm_buf_put: realloc(%zu) failed\n", ncap); abort(); }
        b->data = nd; b->cap = ncap;
    }
    memcpy(b->data + b->len, p, n);
    b->len += n;
}
static inline void adm_buf_u8(AdmTestBuf *b, uint8_t v) { adm_buf_put(b, &v, 1u); }
static inline void adm_buf_u32(AdmTestBuf *b, uint32_t v) {
    uint8_t t[4]; adm_put_le32(t, v); adm_buf_put(b, t, 4u);
}
static inline void adm_buf_u64(AdmTestBuf *b, uint64_t v) {
    uint8_t t[8]; adm_put_le64(t, v); adm_buf_put(b, t, 8u);
}
static inline void adm_buf_i64(AdmTestBuf *b, int64_t v) { adm_buf_u64(b, (uint64_t)v); }
static inline void adm_mv_null(AdmTestBuf *b) { adm_buf_u8(b, 0u); }
static inline void adm_mv_bool(AdmTestBuf *b, bool v) { adm_buf_u8(b, v ? 2u : 1u); }
static inline void adm_mv_int(AdmTestBuf *b, int64_t v) { adm_buf_u8(b, 3u); adm_buf_i64(b, v); }
static inline void adm_mv_real(AdmTestBuf *b, double v) {
    uint64_t bits = 0u; memcpy(&bits, &v, sizeof(bits));
    adm_buf_u8(b, 4u); adm_buf_u64(b, bits);
}
static inline void adm_mv_str(AdmTestBuf *b, const char *s) {
    size_t slen = strlen(s);
    if (slen > UINT32_MAX) { fprintf(stderr, "[FATAL] adm_mv_str: length overflow\n"); abort(); }
    adm_buf_u8(b, 5u); adm_buf_u32(b, (uint32_t)slen); adm_buf_put(b, s, slen);
}
static inline void adm_mv_bytes(AdmTestBuf *b, const uint8_t *p, size_t n) {
    if (n > UINT32_MAX) { fprintf(stderr, "[FATAL] adm_mv_bytes: length overflow\n"); abort(); }
    adm_buf_u8(b, 6u); adm_buf_u32(b, (uint32_t)n); adm_buf_put(b, p, n);
}
static inline void adm_mv_list(AdmTestBuf *b, uint32_t cnt) { adm_buf_u8(b, 7u); adm_buf_u32(b, cnt); }
static inline void adm_mv_col_def(AdmTestBuf *b, int64_t cid, const char *name, int64_t ty,
                                  bool nullable, bool is_reg, int64_t reg_kind) {
    adm_mv_list(b, 9u); adm_mv_int(b, cid); adm_mv_str(b, name); adm_mv_int(b, ty);
    adm_mv_bool(b, nullable); adm_mv_bool(b, is_reg); adm_mv_int(b, reg_kind);
    adm_mv_bool(b, false); adm_mv_int(b, 0); adm_mv_int(b, 0);
}
static inline void adm_finish_admq(AdmTestBuf *msg, uint32_t op, const AdmTestBuf *body) {
    if (body->len > (size_t)UINT32_MAX - 20u) { fprintf(stderr, "[FATAL] adm_finish_admq: body too large\n"); abort(); }
    msg->len = 0u;
    adm_buf_put(msg, "ADMQ", 4u);
    adm_buf_u32(msg, 1u);
    adm_buf_u32(msg, (uint32_t)(16u + body->len + 4u));
    adm_buf_u32(msg, op);
    adm_buf_put(msg, body->data, body->len);
    adm_buf_u32(msg, adm_crc32c(msg->data, msg->len));
}
static inline bool adm_admr_header_ok(const uint8_t *resp, size_t len, uint32_t *out_status, AdmTestCur *cur) {
    if (resp == NULL || len < 21u || len > (size_t)UINT32_MAX || memcmp(resp, "ADMR", 4u) != 0) return false;
    if (adm_get_le32(resp + 4) != 1u || adm_get_le32(resp + 8) != (uint32_t)len) return false;
    if (adm_get_le32(resp + len - 4u) != adm_crc32c(resp, len - 4u)) return false;
    *out_status = adm_get_le32(resp + 12);
    cur->p = resp + 16; cur->len = len - 20u; cur->pos = 0u;
    return true;
}
static inline bool adm_mv_rd_list(AdmTestCur *c, uint32_t *cnt) {
    if (c->pos > c->len || c->len - c->pos < 5u || c->p[c->pos] != 7u) return false;
    *cnt = adm_get_le32(c->p + c->pos + 1u); c->pos += 5u; return true;
}
static inline bool adm_mv_rd_bool(AdmTestCur *c, bool *v) {
    if (c->pos > c->len || c->len - c->pos < 1u || (c->p[c->pos] != 1u && c->p[c->pos] != 2u)) return false;
    *v = (c->p[c->pos] == 2u); c->pos += 1u; return true;
}
static inline bool adm_mv_rd_int(AdmTestCur *c, int64_t *v) {
    if (c->pos > c->len || c->len - c->pos < 9u || c->p[c->pos] != 3u) return false;
    *v = (int64_t)adm_get_le64(c->p + c->pos + 1u); c->pos += 9u; return true;
}
static inline bool adm_mv_rd_real(AdmTestCur *c, double *v) {
    if (c->pos > c->len || c->len - c->pos < 9u || c->p[c->pos] != 4u) return false;
    uint64_t bits = adm_get_le64(c->p + c->pos + 1u);
    memcpy(v, &bits, sizeof(*v)); c->pos += 9u; return true;
}
static inline bool adm_mv_rd_bytes_or_str(AdmTestCur *c, uint8_t want_tag, const uint8_t **out_p, size_t *out_n) {
    if (c->pos > c->len || c->len - c->pos < 5u || c->p[c->pos] != want_tag) return false;
    uint32_t n = adm_get_le32(c->p + c->pos + 1u); c->pos += 5u;
    if ((size_t)n > c->len - c->pos) return false;
    *out_p = c->p + c->pos; *out_n = n; c->pos += n; return true;
}
static inline void adm_build_create_3col_table(AdmTestBuf *msg, const char *tbl_name, const uint8_t salt[8]) {
    AdmTestBuf body;
    adm_buf_init(&body, 512u);
    adm_mv_list(&body, 9u);
    adm_mv_list(&body, 1u);
    adm_mv_list(&body, 7u);
    adm_mv_int(&body, 1); adm_mv_str(&body, tbl_name); adm_mv_int(&body, 1);
    adm_mv_str(&body, "id"); adm_mv_int(&body, 0); adm_mv_int(&body, 0);
    adm_mv_list(&body, 3u);
    adm_mv_col_def(&body, 1, "id", 0, false, false, 0);
    adm_mv_col_def(&body, 2, "title", 3, false, false, 0);
    adm_mv_col_def(&body, 3, "rank", 0, false, false, 0);
    adm_mv_int(&body, 1); adm_mv_int(&body, ADM_DUR_MODE_FULL); adm_mv_int(&body, ADM_DUR_CLASS_POWER);
    adm_mv_int(&body, INT64_C(8) * 1024 * 1024); adm_mv_int(&body, 0); adm_mv_int(&body, 1);
    adm_mv_bytes(&body, salt, 8u); adm_mv_int(&body, 1);
    adm_finish_admq(msg, 1u, &body);
    adm_buf_free(&body);
}
#endif

#ifdef ADM_CORE_H
static inline bool adm_test_exec_ok(AdmDbHandle *db, uint32_t op, const AdmTestBuf *body,
                                    uint8_t *resp, size_t rcap, size_t *rlen, AdmTestCur *cur) {
    if (body == NULL || body->len > SIZE_MAX - 32u || body->len > (size_t)UINT32_MAX - 20u) return false;
    AdmTestBuf msg;
    adm_buf_init(&msg, body->len + 32u);
    adm_finish_admq(&msg, op, body);
    int32_t st = adm_db_exec_raw(db, msg.data, msg.len, resp, rcap, rlen);
    adm_buf_free(&msg);
    if (st != ADM_OK) return false;
    uint32_t status = 999u;
    if (!adm_admr_header_ok(resp, *rlen, &status, cur)) return false;
    if (status != 0u) { fprintf(stderr, "ADMR op=%u status=%u\n", op, status); return false; }
    return true;
}
#endif

#endif
