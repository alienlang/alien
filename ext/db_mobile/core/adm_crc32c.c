/*
 * AlienDB Mobile Native C11 Core: Castagnoli CRC32C, byte-identical ADMK/ADMT/ADMD/ADMF
 * & ADMN slot-header codecs, and name/edition/boot-id/engine-filename validators.
 */
#include "adm_types.h"

#include <string.h>

/* Compute Castagnoli CRC32C (reflected polynomial 0x82F63B78u). */
uint32_t adm_crc32c_update(uint32_t crc, const uint8_t *data, size_t len) {
    uint32_t c = crc ^ 0xFFFFFFFFu;
    for (size_t i = 0; i < len; i++) {
        c ^= (uint32_t)data[i];
        for (int b = 0; b < 8; b++) {
            uint32_t mask = (uint32_t)(-(int32_t)(c & 1u));
            c = (c >> 1) ^ (0x82F63B78u & mask);
        }
    }
    return c ^ 0xFFFFFFFFu;
}

uint32_t adm_crc32c(const uint8_t *data, size_t len) {
    return adm_crc32c_update(0u, data, len);
}

bool adm_durability_valid(uint8_t mode, uint8_t cls) {
    if (mode == ADM_DUR_MODE_NONE && cls == ADM_DUR_CLASS_NONE) {
        return true;
    }
    if ((mode == ADM_DUR_MODE_NORMAL || mode == ADM_DUR_MODE_FULL) &&
        (cls == ADM_DUR_CLASS_TERM || cls == ADM_DUR_CLASS_POWER)) {
        return true;
    }
    return false;
}

static bool is_lower_hex(unsigned char c) {
    return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f');
}

bool adm_edition_id_valid(const char *ed_id) {
    if (ed_id == NULL) {
        return false;
    }
    for (size_t i = 0; i < ADM_EDITION_ID_BYTES; i++) {
        if (!is_lower_hex((unsigned char)ed_id[i])) {
            return false;
        }
    }
    return ed_id[ADM_EDITION_ID_BYTES] == '\0';
}

bool adm_edition_dir_valid(const char *dir_name) {
    if (dir_name == NULL) {
        return false;
    }
    if (dir_name[0] != 'e' || dir_name[1] != 'd' || dir_name[2] != '-') {
        return false;
    }
    return adm_edition_id_valid(dir_name + 3);
}

bool adm_raw_name_valid(const char *name) {
    if (name == NULL) {
        return false;
    }
    size_t n = 0;
    while (name[n] != '\0') {
        unsigned char c = (unsigned char)name[n];
        bool ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                  (c >= '0' && c <= '9') || c == '_' || c == '-';
        if (!ok || n >= ADM_MAX_NAME_BYTES) {
            return false;
        }
        n++;
    }
    return n >= 1;
}

AdmStatus adm_encode_name(const char *raw_name, char *out, size_t out_cap) {
    if (!adm_raw_name_valid(raw_name) || out == NULL || out_cap == 0) {
        return ADM_ERR_BAD_ARG;
    }
    size_t w = 0;
    for (size_t i = 0; raw_name[i] != '\0'; i++) {
        unsigned char c = (unsigned char)raw_name[i];
        if (c >= 'A' && c <= 'Z') {
            if (w + 2 >= out_cap) {
                return ADM_ERR_BAD_ARG;
            }
            out[w++] = '+';
            out[w++] = (char)(c + 32);
        } else {
            if (w + 1 >= out_cap) {
                return ADM_ERR_BAD_ARG;
            }
            out[w++] = (char)c;
        }
    }
    out[w] = '\0';
    return ADM_OK;
}

bool adm_enc_name_valid(const char *enc_name) {
    if (enc_name == NULL) {
        return false;
    }
    size_t n = strlen(enc_name);
    if (n < 1 || n > ADM_MAX_ENC_NAME_BYTES) {
        return false;
    }
    size_t i = 0;
    size_t dec_len = 0;
    while (i < n) {
        if (dec_len >= ADM_MAX_NAME_BYTES) {
            return false;
        }
        unsigned char c = (unsigned char)enc_name[i];
        if (c == '+') {
            if (i + 1 >= n) {
                return false;
            }
            unsigned char c2 = (unsigned char)enc_name[i + 1];
            if (c2 < 'a' || c2 > 'z') {
                return false;
            }
            i += 2;
            dec_len++;
        } else if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '-') {
            i++;
            dec_len++;
        } else {
            return false;
        }
    }
    return dec_len >= 1 && dec_len <= ADM_MAX_NAME_BYTES;
}

static bool ascii_ieq_unknown(const char *s, size_t n) {
    static const char k_unk[7] = {'u', 'n', 'k', 'n', 'o', 'w', 'n'};
    if (n != 7) {
        return false;
    }
    for (size_t i = 0; i < 7; i++) {
        unsigned char c = (unsigned char)s[i];
        if (c >= 'A' && c <= 'Z') {
            c = (unsigned char)(c + 32);
        }
        if ((char)c != k_unk[i]) {
            return false;
        }
    }
    return true;
}

bool adm_boot_id_valid(const char *boot_id) {
    if (boot_id == NULL) {
        return false;
    }
    size_t n = strlen(boot_id);
    if (n < 1 || n > ADM_MAX_BOOT_BYTES) {
        return false;
    }
    if ((n == 1 && boot_id[0] == '.') ||
        (n == 2 && boot_id[0] == '.' && boot_id[1] == '.') ||
        ascii_ieq_unknown(boot_id, n)) {
        return false;
    }
    for (size_t i = 0; i < n; i++) {
        unsigned char c = (unsigned char)boot_id[i];
        bool ok = (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') ||
                  (c >= 'a' && c <= 'z') || c == '-' || c == '.' ||
                  c == ':' || c == '_';
        if (!ok) {
            return false;
        }
    }
    return true;
}

static bool canon_u60_dec(const char *s, size_t off, size_t end, bool allow_zero) {
    static const char k_u60_max[20] = "1152921504606846975";
    if (end <= off) {
        return false;
    }
    size_t n = end - off;
    if (n > 19) {
        return false;
    }
    if (n == 1) {
        unsigned char c = (unsigned char)s[off];
        return c >= (unsigned char)(allow_zero ? '0' : '1') && c <= '9';
    }
    if (s[off] < '1' || s[off] > '9') {
        return false;
    }
    for (size_t i = off + 1; i < end; i++) {
        if (s[i] < '0' || s[i] > '9') {
            return false;
        }
    }
    if (n == 19) {
        return memcmp(s + off, k_u60_max, 19) <= 0;
    }
    return true;
}

static bool any_log_filename_valid(const char *fname, size_t n) {
    if (n < 10 || n > 28) {
        return false;
    }
    if (memcmp(fname, "log-", 4) != 0 || memcmp(fname + n - 5, ".adml", 5) != 0) {
        return false;
    }
    return canon_u60_dec(fname, 4, n - 5, false);
}

static bool any_seg_filename_valid(const char *fname, size_t n) {
    if (n < 12 || n > 32) {
        return false;
    }
    if (memcmp(fname, "seg-", 4) != 0 || memcmp(fname + n - 5, ".adms", 5) != 0) {
        return false;
    }
    size_t dash = 0;
    for (size_t i = 4; i < n - 5; i++) {
        if (fname[i] == '-') {
            dash = i;
            break;
        }
    }
    if (dash <= 4) {
        return false;
    }
    return canon_u60_dec(fname, 4, dash, false) &&
           canon_u60_dec(fname, dash + 1, n - 5, true);
}

bool adm_engine_file_name_valid(const char *fname) {
    if (fname == NULL) {
        return false;
    }
    if (strcmp(fname, "manifest.0") == 0 || strcmp(fname, "manifest.1") == 0 ||
        strcmp(fname, "genesis.adms") == 0) {
        return true;
    }
    size_t n = strlen(fname);
    return any_log_filename_valid(fname, n) || any_seg_filename_valid(fname, n);
}

bool adm_post_create_engine_file(const char *fname) {
    if (!adm_engine_file_name_valid(fname)) {
        return false;
    }
    if (strcmp(fname, "manifest.0") == 0 || strcmp(fname, "manifest.1") == 0 ||
        strcmp(fname, "genesis.adms") == 0 || strcmp(fname, "log-1.adml") == 0) {
        return false;
    }
    return true;
}

AdmStatus adm_intent_failed_filename(bool boot_known, const char *boot_id, char *out, size_t out_cap) {
    if (out == NULL || out_cap == 0) {
        return ADM_ERR_BAD_ARG;
    }
    if (!boot_known) {
        const char *unk = ".intent-failed-unknown";
        size_t need = strlen(unk) + 1;
        if (out_cap < need) {
            return ADM_ERR_BAD_ARG;
        }
        memcpy(out, unk, need);
        return ADM_OK;
    }
    if (!adm_boot_id_valid(boot_id)) {
        return ADM_ERR_BAD_ARG;
    }
    size_t bl = strlen(boot_id);
    if (out_cap < 15 + bl + 1) {
        return ADM_ERR_BAD_ARG;
    }
    memcpy(out, ".intent-failed-", 15);
    memcpy(out + 15, boot_id, bl + 1);
    return ADM_OK;
}

bool adm_intent_failed_active(const char *fname, bool cur_boot_known, const char *cur_boot_id) {
    if (fname == NULL) {
        return false;
    }
    size_t n = strlen(fname);
    if (n < 15 || memcmp(fname, ".intent-failed-", 15) != 0) {
        return false;
    }
    const char *suffix = fname + 15;
    if (!cur_boot_known || !adm_boot_id_valid(cur_boot_id)) {
        return true;
    }
    if (strcmp(suffix, "unknown") == 0) {
        return true;
    }
    if (!adm_boot_id_valid(suffix)) {
        return true;
    }
    return strcmp(suffix, cur_boot_id) == 0;
}

/*
 * ADMK / ADMT layout (lib/db_mobile/store.aln):
 *   magic(4) ver(4) mode(1) cls(1) pad(2) heap_budget(8) name_len(2)
 *   ed_id(16) enc_name(nl) crc32c(4) => total = 42 + nl.
 */
static AdmStatus enc_creation_rec(const char magic[4], const AdmCreationRec *rec,
                                  uint8_t *out, size_t out_cap, size_t *out_len) {
    if (rec == NULL || out == NULL || out_len == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (!adm_durability_valid(rec->mode, rec->cls) ||
        rec->heap_budget < 1 || rec->heap_budget > ADM_U60_MAX ||
        !adm_edition_id_valid(rec->ed_id) || !adm_enc_name_valid(rec->enc_name)) {
        return ADM_ERR_BAD_ARG;
    }
    size_t nl = strlen(rec->enc_name);
    size_t body_len = 38u + nl;
    size_t total = body_len + 4u;
    if (out_cap < total) {
        return ADM_ERR_BAD_ARG;
    }
    memcpy(out, magic, 4);
    adm_put_le32(out + 4, ADM_REC_VERSION);
    out[8] = rec->mode;
    out[9] = rec->cls;
    adm_put_le16(out + 10, 0u);
    adm_put_le64(out + 12, rec->heap_budget);
    adm_put_le16(out + 20, (uint16_t)nl);
    memcpy(out + 22, rec->ed_id, ADM_EDITION_ID_BYTES);
    memcpy(out + 38, rec->enc_name, nl);
    uint32_t crc = adm_crc32c(out, body_len);
    adm_put_le32(out + body_len, crc);
    *out_len = total;
    return ADM_OK;
}

static AdmStatus dec_creation_rec(const char magic[4], const uint8_t *buf, size_t len,
                                  const char *exp_ed, const char *exp_enc_name,
                                  AdmCreationRec *out) {
    if (buf == NULL || exp_ed == NULL || exp_enc_name == NULL || out == NULL) {
        return ADM_ERR_BAD_RECORD;
    }
    if (len < 43u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint16_t nl = adm_get_le16(buf + 20);
    if (len != (size_t)42u + (size_t)nl || nl < 1u || nl > ADM_MAX_ENC_NAME_BYTES) {
        return ADM_ERR_BAD_RECORD;
    }
    if (memcmp(buf, magic, 4) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + 4) != ADM_REC_VERSION) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + len - 4u) != adm_crc32c(buf, len - 4u)) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le16(buf + 10) != 0u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint8_t mode = buf[8];
    uint8_t cls = buf[9];
    uint64_t hb = adm_get_le64(buf + 12);
    if (!adm_durability_valid(mode, cls) || hb < 1u || hb > ADM_U60_MAX) {
        return ADM_ERR_BAD_RECORD;
    }
    char ed[ADM_EDITION_ID_BYTES + 1];
    char nm[ADM_MAX_ENC_NAME_BYTES + 1];
    memcpy(ed, buf + 22, ADM_EDITION_ID_BYTES);
    ed[ADM_EDITION_ID_BYTES] = '\0';
    memcpy(nm, buf + 38, nl);
    nm[nl] = '\0';
    if (!adm_edition_id_valid(ed) || !adm_enc_name_valid(nm)) {
        return ADM_ERR_BAD_RECORD;
    }
    if (strcmp(ed, exp_ed) != 0 || strcmp(nm, exp_enc_name) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    out->mode = mode;
    out->cls = cls;
    out->heap_budget = hb;
    memcpy(out->ed_id, ed, ADM_EDITION_ID_BYTES + 1);
    memcpy(out->enc_name, nm, nl + 1u);
    return ADM_OK;
}

AdmStatus adm_admk_encode(const AdmCreationRec *rec, uint8_t *out, size_t out_cap, size_t *out_len) {
    return enc_creation_rec("ADMK", rec, out, out_cap, out_len);
}

AdmStatus adm_admk_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmCreationRec *out) {
    return dec_creation_rec("ADMK", buf, len, exp_ed, exp_enc_name, out);
}

AdmStatus adm_admt_encode(const AdmCreationRec *rec, uint8_t *out, size_t out_cap, size_t *out_len) {
    return enc_creation_rec("ADMT", rec, out, out_cap, out_len);
}

AdmStatus adm_admt_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmCreationRec *out) {
    return dec_creation_rec("ADMT", buf, len, exp_ed, exp_enc_name, out);
}

/*
 * ADMD layout (lib/db_mobile/store.aln):
 *   magic(4) ver(4) mode(1) cls(1) pad(2) name_len(2) ed_id(16) enc_name(nl) crc32c(4) => 34 + nl.
 */
AdmStatus adm_admd_encode(const AdmDestroyRec *rec, uint8_t *out, size_t out_cap, size_t *out_len) {
    if (rec == NULL || out == NULL || out_len == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (!adm_durability_valid(rec->mode, rec->cls) ||
        !adm_edition_id_valid(rec->ed_id) || !adm_enc_name_valid(rec->enc_name)) {
        return ADM_ERR_BAD_ARG;
    }
    size_t nl = strlen(rec->enc_name);
    size_t body_len = 30u + nl;
    size_t total = body_len + 4u;
    if (out_cap < total) {
        return ADM_ERR_BAD_ARG;
    }
    memcpy(out, "ADMD", 4);
    adm_put_le32(out + 4, ADM_REC_VERSION);
    out[8] = rec->mode;
    out[9] = rec->cls;
    adm_put_le16(out + 10, 0u);
    adm_put_le16(out + 12, (uint16_t)nl);
    memcpy(out + 14, rec->ed_id, ADM_EDITION_ID_BYTES);
    memcpy(out + 30, rec->enc_name, nl);
    uint32_t crc = adm_crc32c(out, body_len);
    adm_put_le32(out + body_len, crc);
    *out_len = total;
    return ADM_OK;
}

AdmStatus adm_admd_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmDestroyRec *out) {
    if (buf == NULL || exp_ed == NULL || exp_enc_name == NULL || out == NULL) {
        return ADM_ERR_BAD_RECORD;
    }
    if (len < 35u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint16_t nl = adm_get_le16(buf + 12);
    if (len != (size_t)34u + (size_t)nl || nl < 1u || nl > ADM_MAX_ENC_NAME_BYTES) {
        return ADM_ERR_BAD_RECORD;
    }
    if (memcmp(buf, "ADMD", 4) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + 4) != ADM_REC_VERSION) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + len - 4u) != adm_crc32c(buf, len - 4u)) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le16(buf + 10) != 0u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint8_t mode = buf[8];
    uint8_t cls = buf[9];
    if (!adm_durability_valid(mode, cls)) {
        return ADM_ERR_BAD_RECORD;
    }
    char ed[ADM_EDITION_ID_BYTES + 1];
    char nm[ADM_MAX_ENC_NAME_BYTES + 1];
    memcpy(ed, buf + 14, ADM_EDITION_ID_BYTES);
    ed[ADM_EDITION_ID_BYTES] = '\0';
    memcpy(nm, buf + 30, nl);
    nm[nl] = '\0';
    if (!adm_edition_id_valid(ed) || !adm_enc_name_valid(nm)) {
        return ADM_ERR_BAD_RECORD;
    }
    if (strcmp(ed, exp_ed) != 0 || strcmp(nm, exp_enc_name) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    out->mode = mode;
    out->cls = cls;
    memcpy(out->ed_id, ed, ADM_EDITION_ID_BYTES + 1);
    memcpy(out->enc_name, nm, nl + 1u);
    return ADM_OK;
}

/*
 * ADMF layout (lib/db_mobile/store.aln):
 *   magic(4) ver(4) boot_known(1) pad(3) name_len(2) boot_len(2)
 *   ed_id(16) enc_name(nl) boot_id(bl) crc32c(4) => 36 + nl + bl.
 */
AdmStatus adm_admf_encode(const AdmWriteFailedRec *rec, uint8_t *out, size_t out_cap, size_t *out_len) {
    if (rec == NULL || out == NULL || out_len == NULL) {
        return ADM_ERR_BAD_ARG;
    }
    if (!adm_edition_id_valid(rec->ed_id) || !adm_enc_name_valid(rec->enc_name)) {
        return ADM_ERR_BAD_ARG;
    }
    size_t bl = strlen(rec->boot_id);
    if (rec->boot_known) {
        if (!adm_boot_id_valid(rec->boot_id)) {
            return ADM_ERR_BAD_ARG;
        }
    } else if (bl != 0u) {
        return ADM_ERR_BAD_ARG;
    }
    size_t nl = strlen(rec->enc_name);
    size_t body_len = 32u + nl + bl;
    size_t total = body_len + 4u;
    if (out_cap < total) {
        return ADM_ERR_BAD_ARG;
    }
    memcpy(out, "ADMF", 4);
    adm_put_le32(out + 4, ADM_REC_VERSION);
    out[8] = rec->boot_known ? 1u : 0u;
    out[9] = 0u;
    out[10] = 0u;
    out[11] = 0u;
    adm_put_le16(out + 12, (uint16_t)nl);
    adm_put_le16(out + 14, (uint16_t)bl);
    memcpy(out + 16, rec->ed_id, ADM_EDITION_ID_BYTES);
    memcpy(out + 32, rec->enc_name, nl);
    if (bl > 0u) {
        memcpy(out + 32 + nl, rec->boot_id, bl);
    }
    uint32_t crc = adm_crc32c(out, body_len);
    adm_put_le32(out + body_len, crc);
    *out_len = total;
    return ADM_OK;
}

AdmStatus adm_admf_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmWriteFailedRec *out) {
    if (buf == NULL || exp_ed == NULL || exp_enc_name == NULL || out == NULL) {
        return ADM_ERR_BAD_RECORD;
    }
    if (len < 37u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint16_t nl = adm_get_le16(buf + 12);
    uint16_t bl = adm_get_le16(buf + 14);
    if (nl < 1u || nl > ADM_MAX_ENC_NAME_BYTES || bl > ADM_MAX_BOOT_BYTES ||
        len != (size_t)36u + (size_t)nl + (size_t)bl) {
        return ADM_ERR_BAD_RECORD;
    }
    if (memcmp(buf, "ADMF", 4) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + 4) != ADM_REC_VERSION) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(buf + len - 4u) != adm_crc32c(buf, len - 4u)) {
        return ADM_ERR_BAD_RECORD;
    }
    if (buf[9] != 0u || buf[10] != 0u || buf[11] != 0u) {
        return ADM_ERR_BAD_RECORD;
    }
    uint8_t bkb = buf[8];
    if (bkb != 0u && bkb != 1u) {
        return ADM_ERR_BAD_RECORD;
    }
    char ed[ADM_EDITION_ID_BYTES + 1];
    char nm[ADM_MAX_ENC_NAME_BYTES + 1];
    char bid[ADM_MAX_BOOT_BYTES + 1];
    memcpy(ed, buf + 16, ADM_EDITION_ID_BYTES);
    ed[ADM_EDITION_ID_BYTES] = '\0';
    memcpy(nm, buf + 32, nl);
    nm[nl] = '\0';
    if (bl > 0u) {
        memcpy(bid, buf + 32 + nl, bl);
    }
    bid[bl] = '\0';
    if (!adm_edition_id_valid(ed) || !adm_enc_name_valid(nm) ||
        strcmp(ed, exp_ed) != 0 || strcmp(nm, exp_enc_name) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    if (bkb == 0u && bl != 0u) {
        return ADM_ERR_BAD_RECORD;
    }
    if (bkb == 1u && !adm_boot_id_valid(bid)) {
        return ADM_ERR_BAD_RECORD;
    }
    out->boot_known = (bkb == 1u);
    memcpy(out->boot_id, bid, bl + 1u);
    memcpy(out->ed_id, ed, ADM_EDITION_ID_BYTES + 1);
    memcpy(out->enc_name, nm, nl + 1u);
    return ADM_OK;
}

/*
 * ADMN 64 KiB manifest slot structural validity & header extraction (lib/db_mobile/segment.aln):
 *   0..3: "ADMN", 4..7: ver=1, 8..15: gen (u60 >= 1), 16: mode, 17: cls, 20..27: heap_budget (u60),
 *   65532..65535: CRC32C over 0..65532.
 */
AdmStatus adm_admn_slot_header(const uint8_t *slot, size_t len, AdmSlotHeader *out) {
    if (slot == NULL || out == NULL || len != ADM_ADMN_SLOT_BYTES) {
        return ADM_ERR_BAD_RECORD;
    }
    if (memcmp(slot, "ADMN", 4) != 0) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(slot + 4) != ADM_ADMN_VERSION) {
        return ADM_ERR_BAD_RECORD;
    }
    if (adm_get_le32(slot + ADM_ADMN_SLOT_BYTES - 4u) !=
        adm_crc32c(slot, ADM_ADMN_SLOT_BYTES - 4u)) {
        return ADM_ERR_BAD_RECORD;
    }
    uint64_t gen = adm_get_le64(slot + 8);
    if (gen < 1u || gen > ADM_U60_MAX) {
        return ADM_ERR_BAD_RECORD;
    }
    uint8_t mode = slot[16];
    uint8_t cls = slot[17];
    if (!adm_durability_valid(mode, cls)) {
        return ADM_ERR_BAD_RECORD;
    }
    uint64_t raw_bud = adm_get_le64(slot + 20);
    out->generation = gen;
    out->dur_mode = mode;
    out->dur_class = cls;
    out->heap_budget = (raw_bud > ADM_U60_MAX) ? INT64_C(-1) : (int64_t)raw_bud;
    return ADM_OK;
}
