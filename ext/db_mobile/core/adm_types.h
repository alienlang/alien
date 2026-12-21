/*
 * AlienDB Mobile Native C11 Core: Public status codes, constants, record structs,
 * and shared CRC32C / little-endian / name-encoding helpers.
 *
 * Binary layouts match lib/db_mobile/store.aln and lib/db_mobile/segment.aln
 * byte-for-byte (docs/ALIEN-DB-MOBILE-STORAGE-DESIGN.md sections 3.2, 5.3, 6.4, 6.6).
 */
#ifndef ADM_TYPES_H
#define ADM_TYPES_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef enum AdmStatus {
    ADM_OK = 0,
    ADM_ERR_BAD_ARG = -1,
    ADM_ERR_BAD_RECORD = -2,
    ADM_ERR_NOT_FOUND = -3,
    ADM_ERR_EXISTS = -4,
    ADM_ERR_LOCKED = -5,
    ADM_ERR_CORRUPT = -6,
    ADM_ERR_PERSIST_FAILED = -7,
    ADM_ERR_DURABILITY_UNAVAILABLE = -8,
    ADM_ERR_DURABILITY_DEGRADED = -9,
    ADM_ERR_QUOTA_FULL = -10,
    ADM_ERR_CAPACITY_EXCEEDED = -11,
    ADM_ERR_UNSUPPORTED_PLATFORM = -12,
    ADM_ERR_POISONED = -13,
    ADM_ERR_UNKNOWN_OUTCOME = -14,
    ADM_ERR_DURABILITY_LOST = -15,
    ADM_ERR_IO = -16,
    ADM_ERR_UNSUPPORTED_PROFILE = -17,
    ADM_ERR_AUTH_FAILED = -18,
    ADM_ERR_WRONG_KEY = -19,
    ADM_ERR_BUSY = -20,
    ADM_ERR_UNMAP_FAILED = -21
} AdmStatus;

/* ADME v1 sealing constants (mirroring lib/db_mobile/seal.aln). */
#define ADM_SEAL_KEY_BYTES          32u
#define ADM_SEAL_DB_ID_BYTES        32u
#define ADM_SEAL_SALT_BYTES         24u
#define ADM_ADME_LOG_HEADER_BYTES   100u
#define ADM_ADME_ROLE_SEGMENT       1u
#define ADM_ADME_ROLE_LOG           2u
#define ADM_ADME_ROLE_SYNC          3u
#define ADM_ADME_SYNC_DIR_REQ       1
#define ADM_ADME_SYNC_DIR_RESP      2
#define ADM_ADMS_MIN_BYTES          84u
#define ADM_ADMS_MAX_FILE_BYTES     67108948u
#define ADM_ADMS_V2_MIN_BYTES       100u
#define ADM_ADMS_V2_MAX_FILE_BYTES  67113060u
#define ADM_ADMN_FEAT_ADMS_V2       1u
#define ADM_MMAP_FLAG_V2_CAP        0x0100
#define ADM_MMAP_FLAG_RANDOM        0x0200
#define ADM_ADME_MAX_SEG_BYTES      67371192u
#define ADM_ADME_MAX_LOG_BYTES      28311552u
#define ADM_ADME_MAX_SYNC_PT_BYTES  3669952u
#define ADM_ADME_MAX_SYNC_CT_BYTES  3670016u
#define ADM_SEG_KIND_GENESIS        1
#define ADM_SEG_KIND_ROWS           2
#define ADM_SEG_KIND_REGISTERS      3
#define ADM_SEG_KIND_SEARCH         4
#define ADM_SEG_KIND_SEARCH_DEL     5
#define ADM_SEG_KIND_VECTOR         6

/* DSE-immune volatile byte zeroization for key material and salts. */
static inline void adm_seal_wipe_bytes(void *ptr, size_t len) {
    if (ptr == NULL || len == 0u) {
        return;
    }
    volatile uint8_t *p = (volatile uint8_t *)ptr;
    for (size_t i = 0u; i < len; i++) {
        p[i] = 0u;
    }
}

/* Format versions and fixed limits (mirroring lib/db_mobile/{store,segment,log,proto}.aln). */
#define ADM_REC_VERSION             1u
#define ADM_ADMN_VERSION            1u
#define ADM_ADMN_SLOT_BYTES         65536u
#define ADM_ADML_HEADER_BYTES       36u
#define ADM_ADMP_VERSION            1u
#define ADM_ADMP_MIN_BYTES          21u
#define ADM_ADMQ_MAX_BYTES          16777216u
#define ADM_ADMR_MAX_BYTES          4194304u

#define ADM_MAX_NAME_BYTES          120u
#define ADM_BRIDGE_MAX_NAME_BYTES   64u
#define ADM_MAX_ENC_NAME_BYTES      240u
#define ADM_EDITION_ID_BYTES        16u
#define ADM_EDITION_DIR_BYTES       19u /* "ed-" + 16 lowercase hex */
#define ADM_MAX_BOOT_BYTES          128u
#define ADM_QUAR_CAP                64u
#define ADM_HANDLE_CACHE_CAP        16u
#define ADM_EARLY_FLUSH_CAP         448u
#define ADM_MAX_LOGS                16u
#define ADM_U60_MAX                 UINT64_C(1152921504606846975)

/* Durability mode constants (ADMN header offset 16). */
#define ADM_DUR_MODE_NONE           0u
#define ADM_DUR_MODE_NORMAL         1u
#define ADM_DUR_MODE_FULL           2u

/* Durability class constants (ADMN header offset 17). */
#define ADM_DUR_CLASS_NONE          0u
#define ADM_DUR_CLASS_TERM          1u
#define ADM_DUR_CLASS_POWER         2u

/* Serve-loop host command opcodes (lib/db_mobile/ffi_slot.aln). */
#define ADM_CMD_SHUTDOWN            INT64_C(0)
#define ADM_CMD_OPEN                INT64_C(1)
#define ADM_CMD_EXEC                INT64_C(2)
#define ADM_CMD_READ                INT64_C(3)
#define ADM_CMD_CLOSE               INT64_C(4)

/* Engine C/Wasm ABI error codes (lib/db_mobile/ffi_slot.aln, disjoint from -(len + 64) <= -65). */
#define ADM_ABI_ERR_BAD_HANDLE      INT64_C(-1)
#define ADM_ABI_ERR_SPAN            INT64_C(-2)
#define ADM_ABI_ERR_RANGE           INT64_C(-4)
#define ADM_ABI_ERR_NO_RESP         INT64_C(-5)
#define ADM_ABI_ERR_RESP_PENDING    INT64_C(-6)
#define ADM_ABI_ERR_POISONED        INT64_C(-7)
#define ADM_ABI_ERR_BUSY            INT64_C(-8)
#define ADM_ABI_ERR_FULL            INT64_C(-9)
#define ADM_ABI_ERR_NOT_FOUND       INT64_C(-10)
#define ADM_ABI_ERR_NOT_OPEN        INT64_C(-11)
#define ADM_ABI_ERR_WORK_LIMIT      INT64_C(-12)
#define ADM_ABI_ERR_TOO_LARGE       INT64_C(-13)
#define ADM_ABI_ERR_CORRUPT         INT64_C(-14)
#define ADM_ABI_SHORT_BUF_BIAS      INT64_C(64)

/* Edition classification states in strict Storage Design section 3.2 priority order. */
typedef enum AdmEdStateKind {
    ADM_ED_DESTROYING = 1,
    ADM_ED_UNREADABLE_META = 2,
    ADM_ED_STABLE = 3,
    ADM_ED_UNSTABLE = 4,
    ADM_ED_CORRUPT = 5,
    ADM_ED_GARBAGE = 6
} AdmEdStateKind;

/* .created (ADMK) and .stable (ADMT) record payload. */
typedef struct AdmCreationRec {
    uint8_t mode;
    uint8_t cls;
    uint64_t heap_budget;
    char ed_id[ADM_EDITION_ID_BYTES + 1];
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
} AdmCreationRec;

/* .destroying (ADMD) record payload. */
typedef struct AdmDestroyRec {
    uint8_t mode;
    uint8_t cls;
    char ed_id[ADM_EDITION_ID_BYTES + 1];
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
} AdmDestroyRec;

/* .write-failed (ADMF) record payload. */
typedef struct AdmWriteFailedRec {
    bool boot_known;
    char boot_id[ADM_MAX_BOOT_BYTES + 1];
    char ed_id[ADM_EDITION_ID_BYTES + 1];
    char enc_name[ADM_MAX_ENC_NAME_BYTES + 1];
} AdmWriteFailedRec;

/* Engine-free ADMN manifest slot header fields (Storage Design sections 3.2 and 5.3). */
typedef struct AdmSlotHeader {
    uint64_t generation;
    uint8_t dur_mode;
    uint8_t dur_class;
    int64_t heap_budget; /* -1 if top 4 bits of the 8-byte lane are non-zero */
} AdmSlotHeader;

/* Little-endian byte helpers (alignment-safe, strict C11). */
static inline uint16_t adm_get_le16(const uint8_t *p) {
    return (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8));
}

static inline void adm_put_le16(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v & 0xFFu);
    p[1] = (uint8_t)((v >> 8) & 0xFFu);
}

static inline uint32_t adm_get_le32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) |
           ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static inline void adm_put_le32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFu);
    p[1] = (uint8_t)((v >> 8) & 0xFFu);
    p[2] = (uint8_t)((v >> 16) & 0xFFu);
    p[3] = (uint8_t)((v >> 24) & 0xFFu);
}

static inline uint64_t adm_get_le64(const uint8_t *p) {
    return (uint64_t)adm_get_le32(p) | ((uint64_t)adm_get_le32(p + 4) << 32);
}

static inline void adm_put_le64(uint8_t *p, uint64_t v) {
    adm_put_le32(p, (uint32_t)(v & 0xFFFFFFFFu));
    adm_put_le32(p + 4, (uint32_t)((v >> 32) & 0xFFFFFFFFu));
}

/* Castagnoli CRC32C (0x82F63B78), backed by Pure-Alien HW ffi-crc32c-update (host_codec_native.aln). */
uint32_t adm_hc_crc32c_update_hw(uint32_t crc, const uint8_t *data, int64_t len);
uint32_t adm_hc_crc32c_hw(const uint8_t *data, int64_t len);
static inline uint32_t adm_crc32c_update(uint32_t crc, const uint8_t *data, size_t len) {
    if (len == 0u || data == NULL) return crc;
    while (len > 268435456u) { crc = adm_hc_crc32c_update_hw(crc, data, 268435456); data += 268435456u; len -= 268435456u; }
    return adm_hc_crc32c_update_hw(crc, data, (int64_t)len);
}
static inline uint32_t adm_crc32c(const uint8_t *data, size_t len) {
    return (len == 0u || data == NULL) ? 0u : (len <= 268435456u ? adm_hc_crc32c_hw(data, (int64_t)len) : adm_crc32c_update(0u, data, len));
}

/* Validators and name encoding (Storage Design sections 3.2, 6.4, 6.6, 10). */
bool adm_durability_valid(uint8_t mode, uint8_t cls);
bool adm_edition_id_valid(const char *ed_id);
bool adm_edition_dir_valid(const char *dir_name);
bool adm_raw_name_valid(const char *name);
bool adm_enc_name_valid(const char *enc_name);
AdmStatus adm_encode_name(const char *raw_name, char *out, size_t out_cap);
bool adm_boot_id_valid(const char *boot_id);
bool adm_bridge_query_tag_valid(const char *query_tag);
bool adm_engine_file_name_valid(const char *fname);
bool adm_post_create_engine_file(const char *fname);

/* Native .intent-failed-* marker helpers (Storage Design section 6.4). */
AdmStatus adm_intent_failed_filename(bool boot_known, const char *boot_id, char *out, size_t out_cap);
bool adm_intent_failed_active(const char *fname, bool cur_boot_known, const char *cur_boot_id);

/* Byte-identical ADMK / ADMT / ADMD / ADMF record codecs. */
AdmStatus adm_admk_encode(const AdmCreationRec *rec, uint8_t *out, size_t out_cap, size_t *out_len);
AdmStatus adm_admk_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmCreationRec *out);
AdmStatus adm_admt_encode(const AdmCreationRec *rec, uint8_t *out, size_t out_cap, size_t *out_len);
AdmStatus adm_admt_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmCreationRec *out);
AdmStatus adm_admd_encode(const AdmDestroyRec *rec, uint8_t *out, size_t out_cap, size_t *out_len);
AdmStatus adm_admd_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmDestroyRec *out);
AdmStatus adm_admf_encode(const AdmWriteFailedRec *rec, uint8_t *out, size_t out_cap, size_t *out_len);
AdmStatus adm_admf_decode(const uint8_t *buf, size_t len, const char *exp_ed, const char *exp_enc_name,
                          AdmWriteFailedRec *out);

/* Shared ADMN 64 KiB manifest slot structural validator & header parser. */
AdmStatus adm_admn_slot_header(const uint8_t *slot, size_t len, AdmSlotHeader *out);

/* Wave 2A pure-Alien core/store helpers (lib/db_mobile/host_codec_native.aln, --lib-prefix adm_hc_). */
uint32_t adm_hc_parse_mountinfo_class(const char *text, uint64_t tlen, uint64_t dev_major, uint64_t dev_minor);
int32_t adm_hc_classify_edition_state(bool any_unreadable, bool has_created, uint32_t cm, uint32_t cc, uint64_t chb,
                                      bool has_stable, uint32_t sm, uint32_t sc, uint64_t shb, bool ev);
uint64_t adm_hc_parse_seq_name(int32_t mode, const char *fname);
int32_t adm_hc_map_err(int32_t kind, int64_t code);
int32_t adm_hc_map_abi_err(int64_t code);
int32_t adm_hc_seal_validate_key_cfg(bool has_did, uint64_t did_len, bool has_ar, uint64_t ar_len,
                                     uint64_t gid, bool has_sy, uint64_t sy_len, uint64_t min_gen);
int64_t adm_hc_seal_inspect(int32_t mode, const uint8_t *buf, uint64_t len);
int64_t adm_hc_mv_skip(const uint8_t *buf, uint64_t len, uint64_t pos);
int32_t adm_hc_admr_header(const uint8_t *buf, uint32_t len, uint32_t crc, uint32_t *out_status);
int32_t adm_hc_admq_policy(int32_t prof, const uint8_t *buf, uint32_t len, uint32_t crc, uint32_t *out_op);
int32_t adm_hc_find_manifest_seg_meta(const uint8_t *slot, uint64_t slen, const char *nm,
                                      uint64_t *out_len, uint32_t *out_crc);
int32_t adm_hc_verify_adrs_step(int32_t mode, const uint8_t *p0, uint64_t in_len, const uint8_t *p1,
                                uint64_t a0, uint32_t a1, uint32_t a2, uint32_t first, void *io);
int32_t adm_hc_verify_sealed_inner_v1(const uint8_t *pt, uint64_t pt_len, int32_t exp_kind,
                                      uint64_t exp_len, uint32_t exp_crc);
uint64_t adm_hc_encode_vec_meta(uint8_t *out, uint64_t cap, uint64_t inc_id, int64_t sid, int64_t tid,
                                uint64_t max_bytes, uint32_t flags, const char *imp_id);

#ifdef __cplusplus
}
#endif

#endif /* ADM_TYPES_H */
